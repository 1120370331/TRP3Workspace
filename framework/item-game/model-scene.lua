-- Native actors share one depth buffer and camera. Retained, bounded and idle-stable.
return function(E,G)
    local function call(o,k,...)
        if not o or type(o[k])~="function"then return false,"unsupported: "..k end
        return G.pcall(o[k],o,...)
    end
    local function required(o,k,...)
        local ok,result=call(o,k,...);if not ok or result==false then error("model API: "..k.." / "..tostring(result))end
        return result
    end
    function E.newModelScene(session,parent)
        local cache=E.modelSceneCache or {pool={}};E.modelSceneCache=cache
        local self={actors={},pool=cache.pool,pending={},hidden={},errors={},disposed=false,frozen=true,counters={pointerEvents=0,pointerMoves=0,documents=0,transforms=0,resourcePolls=0,backgrounds=0,lights=0,visibility=0,loads=0}}
        local loadFrame,loadBudget;local loadQueue,loadHead={},1
        local root=cache.root or G.CreateFrame("Frame",nil,parent);cache.root=root;self.root=root;root:SetParent(parent);root:Show()
        root:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0);root:SetSize(session.content.viewport.width,session.content.viewport.height);root:EnableMouse(false)
        local frame=cache.frame or G.CreateFrame("ModelScene",nil,root);cache.frame=frame;self.frame=frame;frame:Show()
        frame:SetFrameLevel(parent:GetFrameLevel()+20);frame:EnableMouse(false)
        call(frame,"SetClipsChildren",true);call(frame,"SetAllowOverlappedModels",true)
        call(frame,"ClearFog")
        local bg=cache.bg or G.CreateFrame("Frame",nil,root);cache.bg=bg;bg:SetFrameLevel(parent:GetFrameLevel()+18);bg:EnableMouse(false)
        local color=cache.color or bg:CreateTexture(nil,"BACKGROUND");cache.color=color;color:SetAllPoints(bg)
        local texture=cache.texture or bg:CreateTexture(nil,"ARTWORK");cache.texture=texture;texture:SetAllPoints(bg)
        local input=cache.input or G.CreateFrame("Frame",nil,root);cache.input=input;self.inputFrame=input;input:SetFrameLevel(parent:GetFrameLevel()+25);input:Show()
        input:EnableMouse(true);call(input,"EnableMouseWheel",true)
        local gesture,lastX,lastY,handler,dispatching
        local function cursor()
            if not G.GetCursorPosition or not frame.GetLeft or not frame:GetLeft()then return end
            local x,y=G.GetCursorPosition();local scale=frame:GetEffectiveScale()
            return x/scale-frame:GetLeft(),frame:GetTop()-y/scale
        end
        local function emit(phase,button,delta)
            local x,y=cursor();if not x then return end
            local event={phase=phase,button=button,x=x,y=y,dx=x-(lastX or x),dy=y-(lastY or y),delta=delta,
                shift=G.IsShiftKeyDown and G.IsShiftKeyDown() or false,ctrl=G.IsControlKeyDown and G.IsControlKeyDown() or false}
            -- Commit cursor state BEFORE callbacks. A callback may refresh the scene.
            lastX,lastY=x,y
            if handler and not dispatching then
                self.counters.pointerEvents=self.counters.pointerEvents+1
                if phase=="move"then self.counters.pointerMoves=self.counters.pointerMoves+1 end
                dispatching=true;session.safe("model_pointer",handler,event);dispatching=false
            end
        end
        input:SetScript("OnMouseDown",function(_,button)lastX,lastY=cursor();gesture=button;emit("down",button)end)
        input:SetScript("OnMouseUp",function(_,button)gesture=nil;emit("up",button)end)
        input:SetScript("OnMouseWheel",function(_,delta)emit("wheel",nil,delta)end)
        function self.cancelPointer()local old,active=gesture,gesture or self.freePointer;gesture=nil;self.freePointer=false;if active then emit("cancel",old)end;lastX,lastY=nil,nil end
        input:SetScript("OnHide",self.cancelPointer)
        function self.onPointer(fn)handler=fn end
        self.pointerPosition=cursor
        function self.trackPointer(enabled)self.freePointer=enabled;lastX,lastY=cursor()end
        function self.setInteractive(enabled)
            if self.editing==enabled then return end
            self.editing=enabled;input:EnableMouse(enabled);call(input,"EnableMouseWheel",enabled)
            if enabled then call(frame,"SetPaused",false,false);self.frozen=false
            else
                self.cancelPointer();self.freePointer=false;self.freezeAt=session.host.now()+.05
                if self.guidesFrame then self.guidesFrame:Hide()end
                if self.groundGuidesFrame then self.groundGuidesFrame:Hide()end
            end
            self.guidesDirty=true
        end
        local function invalidateFrame()
            if self.frozen then call(frame,"SetPaused",false,false);self.frozen=false end
            self.freezeAt=session.host.now()+.05
        end
        function self.setViewport(v)
            assert(v.w>0 and v.h>0,"invalid viewport")
            local old=self.viewport
            if old and old.x==v.x and old.y==v.y and old.w==v.w and old.h==v.h then return end
            invalidateFrame()
            self.viewport=E.util.copy(v);self.environmentDirty=true
            self.guidesDirty=true
            for _,f in ipairs({frame,bg,input})do f:ClearAllPoints();f:SetPoint("TOPLEFT",root,"TOPLEFT",v.x,-v.y);f:SetSize(v.w,v.h)end
        end
        function self.setCamera(c)
            local key=E.JSON.encode(c);if key==self.cameraKey then return end;self.cameraKey=key
            invalidateFrame()
            self.camera=E.util.copy(c);self.environmentDirty=true
            self.guidesDirty=true
            self.forward,self.right,self.up=E.nativeScene.camera(frame,c)
            self.clipDirty=true
        end
        local function release(h)
            if h.model and not self.disposed then invalidateFrame()end
            self.pending[h]=nil
            h.occluded=false
            if h.actor then h.actor:Hide();call(h.actor,"ClearModel")end
            if h.lease then h.lease.owner=nil end
            h.actor=nil;h.lease=nil;h.key=nil;h.ready=false;h.error=nil;h.model=nil;h.transformKey=nil;h.bounds=nil;h.posedAt=nil;h.desaturation=nil;h.shown=false;h.queued=nil;h.started=nil
        end
        local function showActor(h)
            if not h.actor then return end
            local shown=not h.queued and not h.error and not h.occluded and not self.hidden[h.model.id]
            if h.shown==shown then return end
            h.shown=shown;self.counters.visibility=self.counters.visibility+1
            invalidateFrame()
            if shown then h.actor:Show()else h.actor:Hide()end
        end
        -- Viewport-only masks never enter portable scene documents or screenshots.
        function self.setHidden(ids)
            local hidden={}
            for id,value in pairs(ids or {})do if value==true and self.actors[id]then hidden[id]=true end end
            self.hidden=hidden
            for _,h in pairs(self.actors)do showActor(h)end
            self.guidesDirty=true;self.clipDirty=true
        end
        function self.isVisible(id)
            return self.actors[id]~=nil and not self.hidden[id]
        end
        local function applyTransform(h)
            local a,m=h.actor,h.model
            local key=table.concat({m.position.x,m.position.y,m.position.z,m.rotation.x,m.rotation.y,m.rotation.z,m.scale},":")
            if key==h.transformKey then return end
            invalidateFrame()
            E.nativeScene.transform(a,m)
            if not self.environmentDirty then
                h.occluded=E.nativeScene.occluded(cache,m,h.bounds);showActor(h)
            end
            h.transformKey=key;self.guidesDirty=true;self.clipDirty=true
            self.counters.transforms=self.counters.transforms+1
        end
        function self.setTransform(id,transform)
            local h=self.actors[id];if not h then return false,"unknown_model"end
            for _,key in ipairs({"position","rotation"})do
                local v=transform[key];local limit=key=="position" and 1000 or math.pi*2
                if type(v)~="table"then return false,"invalid_transform"end
                for _,axis in ipairs({"x","y","z"})do if not E.util.finite(v[axis]) or math.abs(v[axis])>limit then return false,"invalid_transform"end end
            end
            if not E.util.finite(transform.scale) or transform.scale<.01 or transform.scale>100 then return false,"invalid_scale"end
            h.model.position=E.util.copy(transform.position);h.model.rotation=E.util.copy(transform.rotation);h.model.scale=transform.scale
            if h.ready then applyTransform(h)end;return true
        end
        function self.setDocument(doc)
            if self.disposed then return false,"session_stopped"end
            local d,why=E.validateSceneDocument(doc);if not d then return false,why end
            self.counters.documents=self.counters.documents+1
            self.document=d;self.errors={};self.setCamera(d.camera);self.guidesDirty=true;self.clipDirty=true;self.environmentDirty=true
            local backgroundKey=E.JSON.encode(d.background)
            if backgroundKey~=self.backgroundKey then
                invalidateFrame()
                self.backgroundKey=backgroundKey;self.backgroundError=nil;self.counters.backgrounds=self.counters.backgrounds+1
                color:SetColorTexture(d.background.color[1],d.background.color[2],d.background.color[3],1)
                if d.background.fileID>0 then
                    local ok,accepted=call(texture,"SetTexture",d.background.fileID)
                    if not ok or accepted==false then self.backgroundError="背景贴图无法加载；请检查 FileDataID"end
                    texture:Show()
                else texture:Hide()end
            end
            local lightKey=E.JSON.encode({d.filter.tint,d.filter.exposure})
            if lightKey~=self.lightKey then invalidateFrame();E.nativeScene.light(frame,d.filter);self.lightKey=lightKey;self.counters.lights=self.counters.lights+1 end
            local keep={};for _,m in ipairs(d.models)do keep[m.id]=true end
            for id,h in pairs(self.actors)do if not keep[id]then release(h);self.actors[id]=nil;self.hidden[id]=nil end end
            loadQueue={};loadHead=1
            for _,m in ipairs(d.models)do
                local h=self.actors[m.id]
                if not h then
                    h={}
                    self.actors[m.id]=h
                end
                local key=E.JSON.encode({source=m.source,equipment=m.equipment,animation=m.animation,poseTime=m.poseTime})
                if key~=h.key then
                    release(h);h.key=key;h.queued=true
                end
                if h.queued then loadQueue[#loadQueue+1]=h end
                h.model=m;local a=h.actor
                showActor(h)
                if h.ready then applyTransform(h)end
                if not h.queued and h.desaturation~=d.filter.desaturation then invalidateFrame();call(a,"SetDesaturation",d.filter.desaturation);h.desaturation=d.filter.desaturation end
            end
            -- Document writes never poll input or recurse into pointer callbacks.
            self.updateResources();return true
        end
        function self.update()
            if self.disposed then return end
            local scale=math.max(.1,math.min(parent:GetWidth()/session.content.viewport.width,parent:GetHeight()/session.content.viewport.height))
            if self.scale~=scale then root:SetScale(scale);self.scale=scale end
            if self.width~=session.content.viewport.width or self.height~=session.content.viewport.height then
                self.width,self.height=session.content.viewport.width,session.content.viewport.height;root:SetSize(self.width,self.height)
            end
            if session.paused then self.cancelPointer()end
            if (gesture or self.freePointer) and not session.paused and not dispatching then
                if gesture and G.IsMouseButtonDown and not G.IsMouseButtonDown(gesture)then local old=gesture;gesture=nil;emit("up",old)
                else local x,y=cursor();if x and (x~=lastX or y~=lastY)then emit("move",gesture)end end
            end
            self.updateResources()
            if self.renderGuides then self.renderGuides()end
        end
        function self.updateResources()
            if self.disposed then return end
            local serial=session.frameSerial or 0
            if loadFrame~=serial then loadFrame=serial;loadBudget=E.SCENE_LOADS_PER_FRAME end
            while loadBudget>0 and loadHead<=#loadQueue do
                local h=loadQueue[loadHead];loadHead=loadHead+1
                if h.model and h.queued then
                    loadBudget=loadBudget-1;h.queued=nil;h.started=session.host.now();self.counters.loads=self.counters.loads+1
                    local lease
                    for _,p in ipairs(self.pool)do if not p.owner then lease=p;break end end
                    if not lease then
                        assert(#self.pool<E.SCENE_MODEL_LIMIT,"model budget")
                        lease={actor=frame:CreateActor("IGStageActor"..(#self.pool+1))};self.pool[#self.pool+1]=lease
                    end
                    lease.owner=h;h.lease=lease;h.actor=lease.actor;self.pending[h]=true
                    local a,m=h.actor,h.model;invalidateFrame()
                    call(a,"SetUseCenterForOrigin",false,false,false);call(a,"SetAutoDress",false)
                    call(a,"SetScale",1);call(a,"SetPosition",0,0,0);call(a,"SetYaw",0);call(a,"SetPitch",0);call(a,"SetRoll",0);call(a,"SetAlpha",.01);a:Show();h.shown=true
                    local ok,result=call(a,m.source.kind=="fileID" and "SetModelByFileID" or "SetModelByCreatureDisplayID",m.source.id)
                    if not ok or result==false then h.error="模型 ID 无法加载"end
                    call(a,"SetDesaturation",self.document.filter.desaturation);h.desaturation=self.document.filter.desaturation
                    showActor(h)
                end
            end
            for h in pairs(self.pending)do
                self.counters.resourcePolls=self.counters.resourcePolls+1
                if not h.queued and not h.ready and not h.error then
                    local ok,loaded=call(h.actor,"IsLoaded")
                    if ok and loaded and not h.posedAt then
                        local a,m=h.actor,h.model
                        local applied,err=G.pcall(E.nativeScene.pose,a,m)
                        if applied then h.posedAt=session.host.now()else h.error=tostring(err)end
                    elseif h.posedAt and session.host.now()>h.posedAt then
                        h.bounds=E.modelSceneReadBounds(h.actor)
                        if h.bounds then h.ready=true;applyTransform(h);call(h.actor,"SetAlpha",1);self.guidesDirty=true;self.freezeAt=session.host.now()+.1
                            session.perf.note("model_scene.ready",{id=h.model.id,source=E.util.copy(h.model.source),bounds=E.util.copy(h.bounds),seconds=session.host.now()-h.started})
                        elseif session.host.now()-h.started>8 then h.error="模型边界未就绪，请检查 ID"end
                    elseif session.host.now()-h.started>8 then h.error="模型加载超时；检查 ID 后重试"end
                end
                if h.error then showActor(h);session.perf.note("model_scene.error",{id=h.model.id,reason=h.error})end
                if h.ready or h.error then self.pending[h]=nil end
            end
            if self.clipDirty and self.camera then
                E.nativeScene.clipping(frame,self.camera,self.document and self.document.models,function(id)local h=self.actors[id];return h and h.bounds end,self.isVisible)
                self.clipDirty=false
            end
            if self.environmentDirty and self.document then
                self.environmentDirty=false
                self.environmentError=E.nativeScene.environment(cache,bg,frame,self.document,self.camera,
                    self.forward,self.right,self.up,self.viewport.w,self.viewport.h)
                for _,h in pairs(self.actors)do
                    if h.ready then h.occluded=E.nativeScene.occluded(cache,h.model,h.bounds);showActor(h)end
                end
            end
            if not self.editing and not self.frozen and self.freezeAt and session.host.now()>=self.freezeAt then
                if not next(self.pending) and loadHead>#loadQueue then call(frame,"SetPaused",true,false);self.frozen=true end
            end
        end
        function self.status()
            local out={ready=0,pending=0,hidden=0,errors={}}
            if self.backgroundError then out.errors[1]=self.backgroundError end
            if self.environmentError then out.errors[#out.errors+1]=self.environmentError end
            for id,h in pairs(self.actors)do
                if self.hidden[id]then out.hidden=out.hidden+1 end
                if h.error then out.errors[#out.errors+1]=h.model.name..": "..h.error
                elseif h.ready then out.ready=out.ready+1 else out.pending=out.pending+1 end
            end
            return out
        end
        function self.diagnostics()
            local function native(object,method)
                local ok,a,b,c=call(object,method);if not ok then return nil end
                local out={};for _,value in ipairs({a,b,c})do if E.util.finite(value) or type(value)=="boolean"then out[#out+1]=value end end
                return out
            end
            local out={camera=E.util.copy(self.camera),viewport=E.util.copy(self.viewport),editing=self.editing,frozen=self.frozen,
                counters=E.util.copy(self.counters),status=self.status(),actors={},actorsOmitted=0,clip={near=frame._igNear,far=frame._igFar},guideLines=self.guideLineCount or 0,
                hostFPS=session.host.fps(),nativeCamera={position=native(frame,"GetCameraPosition"),forward=native(frame,"GetCameraForward"),right=native(frame,"GetCameraRight"),up=native(frame,"GetCameraUp")},
                frame={width=frame:GetWidth(),height=frame:GetHeight(),scale=frame:GetEffectiveScale(),shown=frame:IsShown()}}
            for id,h in pairs(self.actors)do
                if #out.actors>=64 then out.actorsOmitted=out.actorsOmitted+1 else
                local ok,fileID=call(h.actor,"GetModelFileID");local loaded,ready=call(h.actor,"IsLoaded")
                local p=h.model.position;local x,y,depth=self.project(p)
                out.actors[#out.actors+1]={id=id,source=E.util.copy(h.model.source),position=E.util.copy(p),scale=h.model.scale,
                    ready=h.ready,hidden=self.hidden[id]==true,error=h.error,bounds=E.util.copy(h.bounds),fileID=ok and E.util.finite(fileID) and fileID or nil,
                    nativeLoaded=loaded and ready==true,nativePosition=native(h.actor,"GetPosition"),nativeScale=native(h.actor,"GetScale"),nativeAlpha=native(h.actor,"GetAlpha"),screen={x=x,y=y,depth=depth}}
                end
            end
            out.status.errorCount=#out.status.errors;for i=#out.status.errors,17,-1 do out.status.errors[i]=nil end
            local env=cache.environment
            if env and env.world then out.geometry={triangles=#env.world,visible=env.total,drawn=env.drawn}end
            return out
        end
        function self.project(p)
            local ok,x,y,depth=call(frame,"Project3DPointTo2D",p.x,p.y,p.z)
            if not ok or not E.util.finite(x) or not E.util.finite(y) or not E.util.finite(depth) or depth<=0 then return end
            local scale=frame:GetEffectiveScale();return x/scale,self.viewport.h-y/scale,depth
        end
        function self.dragDelta(position,dx,dy,axis)
            local depth=(position.x-self.camera.x)*self.forward.x+(position.y-self.camera.y)*self.forward.y+(position.z-self.camera.z)*self.forward.z
            local factor=2*math.max(.1,depth)*math.tan(self.camera.fov/2)/self.viewport.h
            local px,py=self.project(position)
            local v={x=0,y=0,z=0}
            if axis and axis~="screen"then
                local p=E.util.copy(position);p[axis]=p[axis]+1;local ax,ay=self.project(p)
                local length=px and ax and ((ax-px)^2+(ay-py)^2) or 0
                v[axis]=length>.01 and (dx*(ax-px)+dy*(ay-py))/length or -dy*factor
            else
                local function offset(b)return {x=position.x+b.x,y=position.y+b.y,z=position.z+b.z}end
                local rx,ry=self.project(offset(self.right));local ux,uy=self.project(offset(self.up))
                local horizontal,vertical=dx*factor,-dy*factor
                if px and rx and ux then
                    rx,ry,ux,uy=rx-px,ry-py,ux-px,uy-py
                    local determinant=rx*uy-ux*ry
                    if math.abs(determinant)>.001 then horizontal=(dx*uy-ux*dy)/determinant;vertical=(rx*dy-dx*ry)/determinant end
                end
                for _,k in ipairs({"x","y","z"})do v[k]=self.right[k]*horizontal+self.up[k]*vertical end
            end
            return v
        end
        function self.capturePlayer()
            -- Capture the portable display and worn appearances, never a live unit token.
            self.probe=self.probe or cache.probe
            if not self.probe then self.probe=G.CreateFrame("PlayerModel",nil,root);cache.probe=self.probe;self.probe:SetSize(32,32);self.probe:SetAlpha(0)end
            local probe=self.probe
            if not self.playerRequested then
                probe:Show()
                local ok,why=call(probe,"SetUnit","player");if not ok or why==false then return nil,"当前客户端不能读取自身模型"end
                self.playerProbe=self.playerProbe or cache.playerProbe or frame:CreateActor("IGStagePlayerProbe");cache.playerProbe=self.playerProbe
                local a=self.playerProbe;call(frame,"SetPaused",false,false);self.frozen=false;self.freezeAt=nil
                call(a,"SetAlpha",0);local loaded,accepted=call(a,"SetModelByUnit","player",false,true)
                if not loaded or accepted==false then return nil,"当前客户端不能读取自身装备"end
                a:Show();self.playerRequested=true
            end
            local got,display=call(probe,"GetDisplayInfo")
            if not got or not E.util.finite(display) or display<=0 then return nil,"自身模型尚未载入，请稍后重试"end
            local a=self.playerProbe
            local loaded,ready=call(a,"IsLoaded");if not loaded or not ready then return nil,"正在读取自身装备，请稍后再次点击导入"end
            local equipment={}
            for slot=1,19 do
                local read,info=call(a,"GetItemTransmogInfo",slot)
                if not read then return nil,"客户端不支持保存装备外观"end
                equipment[#equipment+1]={slot=slot,appearanceID=info and info.appearanceID or 0,secondaryAppearanceID=info and info.secondaryAppearanceID or 0,illusionID=info and info.illusionID or 0}
            end
            a:Hide();probe:Hide();self.playerRequested=false;self.freezeAt=session.host.now()+.05
            return {source={kind="creatureDisplayID",id=display},equipment=equipment}
        end
        function self.dispose()
            if self.disposed then return end;self.disposed=true;gesture=nil;handler=nil
            E.nativeScene.clearEnvironment(cache)
            for _,h in pairs(self.actors)do release(h)end;loadQueue={};loadHead=1
            if self.playerProbe then self.playerProbe:Hide();call(self.playerProbe,"ClearModel")end
            if self.probe then self.probe:Hide();call(self.probe,"ClearModel")end
            for _,event in ipairs({"OnMouseDown","OnMouseUp","OnMouseWheel","OnHide"})do input:SetScript(event,nil)end
            root:Hide();frame:Hide();input:Hide()
            if self.guidesFrame then self.guidesFrame:Hide()end
            if self.groundGuidesFrame then self.groundGuidesFrame:Hide()end
        end
        session.scope.add(self.dispose)
        self.setViewport({x=0,y=0,w=640,h=480})
        E.attachModelSceneTools(self,session,cache)
        return self
    end
    function E.installModelSceneContext(ctx,session,view)
        ctx.modelScene={validate=E.validateSceneDocument,math=E.modelSceneMath,maxModels=E.SCENE_MODEL_LIMIT,create=function()
            if session.stopping then return nil,"session_stopped"end
            if not session.modelScene then session.modelScene=E.newModelScene(session,view.canvas)end
            return session.modelScene
        end}
    end
end
