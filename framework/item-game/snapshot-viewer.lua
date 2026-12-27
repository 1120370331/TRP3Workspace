-- Minimal reader: no editor, game runtime, inventory journal, catalog or save data.
return function(E,G)
    function E.openSnapshot(args)
        local item=args.object;local API=G.TRP3_API
        assert(item and item.id==args.classID,"请从背包打开截图")
        local class=API.extended.getClass(item.id)
        local data=class and class.IN and class.IN.image
        local document,why=E.snapshotCodec.decode(data and data.PA and data.PA[1] and data.PA[1].TX);assert(document,why)
        local function owned()
            if API.inventory.isInTransaction and API.inventory.isInTransaction(item)then return false end
            local visited,seen=0,{}
            local function find(container,depth)
                if type(container)~="table" or seen[container] or depth>32 then return false end;seen[container]=true
                for _,o in pairs(container.content or {})do visited=visited+1;if visited>20000 then return false end;if o==item or find(o,depth+1)then return true end end
                return false
            end
            return find(API.inventory.getInventory(),0)
        end
        local function allowed()
            if G.InCombatLockdown()then return false end
            local inside,kind=G.IsInInstance();return not inside or kind=="none" or kind=="neighborhood" or kind=="interior"
        end
        assert(owned() and allowed(),"截图不在背包中、正在交易或当前环境不可打开")
        if G.TRP3_ScenePhoto then G.TRP3_ScenePhoto.close()end
        local cache=G.TRP3_ScenePhotoCache or {actors={}};G.TRP3_ScenePhotoCache=cache
        if not cache.frame then
            local f=G.CreateFrame("Frame",nil,G.UIParent);cache.frame=f;f:SetFrameStrata("DIALOG");f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true)
            local bg=f:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(f);bg:SetColorTexture(.025,.035,.045,1)
            cache.title=f:CreateFontString(nil,"OVERLAY","GameFontNormal");cache.title:SetPoint("TOPLEFT",12,-10);cache.title:SetJustifyH("LEFT")
            cache.close=G.CreateFrame("Button",nil,f,"UIPanelButtonTemplate");cache.close:SetPoint("TOPRIGHT",-8,-6);cache.close:SetSize(28,24);cache.close:SetText("X")
            cache.drag=G.CreateFrame("Frame",nil,f);cache.drag:SetPoint("TOPLEFT");cache.drag:SetPoint("TOPRIGHT",f,"TOPRIGHT",-45,0);cache.drag:SetHeight(32);cache.drag:EnableMouse(true);cache.drag:RegisterForDrag("LeftButton")
            cache.drag:SetScript("OnDragStart",function()f:StartMoving()end);cache.drag:SetScript("OnDragStop",function()f:StopMovingOrSizing()end)
            cache.canvas=G.CreateFrame("Frame",nil,f);cache.canvas:SetPoint("TOPLEFT",f,"TOPLEFT",10,-38);cache.canvas:EnableMouse(false)
            cache.color=cache.canvas:CreateTexture(nil,"BACKGROUND");cache.color:SetAllPoints(cache.canvas)
            cache.texture=cache.canvas:CreateTexture(nil,"ARTWORK");cache.texture:SetAllPoints(cache.canvas)
            cache.scene=G.CreateFrame("ModelScene",nil,cache.canvas);cache.scene:SetAllPoints(cache.canvas);cache.scene:SetFrameLevel(f:GetFrameLevel()+5);cache.scene:EnableMouse(false)
            cache.message=f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");cache.message:SetPoint("BOTTOMLEFT",12,1);cache.message:SetHeight(16)
        end
        local frame,scene=cache.frame,cache.scene
        local self={frame=frame,scene=scene,document=document,item=item,models={},closed=false};G.TRP3_ScenePhoto=self
        function self.close()
            if self.closed then return end;self.closed=true
            E.nativeScene.clearEnvironment(cache)
            frame:SetScript("OnUpdate",nil);frame:SetScript("OnEvent",nil);frame:SetScript("OnHide",nil);frame:UnregisterAllEvents();frame:StopMovingOrSizing()
            for _,a in ipairs(cache.actors)do a:Hide();a:ClearModel()end
            scene:SetPaused(true,false);frame:Hide();cache.close:SetScript("OnClick",nil)
            if G.TRP3_ScenePhoto==self then G.TRP3_ScenePhoto=nil end
        end
        local ok,err=G.pcall(function()
            frame:ClearAllPoints();frame:SetPoint("CENTER");frame:SetSize(document.width+20,document.height+58)
            frame:SetScale(math.min(1,(G.UIParent:GetWidth()-20)/(document.width+20),(G.UIParent:GetHeight()-20)/(document.height+58)))
            cache.title:SetText(document.title.." · 三维截图");cache.title:SetWidth(document.width-35);cache.message:SetWidth(document.width);cache.message:SetText("载入场景…")
            cache.canvas:SetSize(document.width,document.height)
            scene:SetSize(document.width,document.height)
            cache.color:SetColorTexture(document.background.color[1],document.background.color[2],document.background.color[3],1)
            if document.background.fileID>0 then assert(cache.texture:SetTexture(document.background.fileID)~=false,"背景贴图无法加载");cache.texture:Show()else cache.texture:Hide()end
            scene:SetPaused(false,false);scene:ClearFog();scene:SetAllowOverlappedModels(true)
            local f,r,u=E.nativeScene.camera(scene,document.camera);E.nativeScene.light(scene,document.filter)
            local warning=E.nativeScene.environment(cache,cache.canvas,scene,document,document.camera,f,r,u,document.width,document.height)
            for i,m in ipairs(document.models)do
                self.models[i]={model=m,index=i}
            end
            local nextWatch,freezeAt=0,nil
            local waiting,bounds,nextModel,ready,clipDirty={},{},1,0,true
            local function update()
                local now=G.GetTime()
                if now>=nextWatch then nextWatch=now+.25;if not owned() or not allowed()then self.close();return end end
                if self.frozen then return end
                for _=1,E.SCENE_LOADS_PER_FRAME do
                    local h=self.models[nextModel];if not h then break end;nextModel=nextModel+1
                        h.started=now
                        local a=cache.actors[h.index] or scene:CreateActor("IGPhotoActor"..h.index);cache.actors[h.index]=a
                        h.actor=a;a:ClearModel();local m=h.model
                        a:SetUseCenterForOrigin(false,false,false);a:SetAutoDress(false);a:SetScale(1);a:SetPosition(0,0,0);a:SetYaw(0);a:SetPitch(0);a:SetRoll(0);a:SetAlpha(.01);a:Show()
                        local accepted
                        if m.source.kind=="fileID"then accepted=a:SetModelByFileID(m.source.id)else accepted=a:SetModelByCreatureDisplayID(m.source.id)end
                        assert(accepted~=false,"无法加载模型 "..m.source.id);a:SetDesaturation(document.filter.desaturation)
                        waiting[h]=true
                end
                for h in pairs(waiting)do
                        if h.actor:IsLoaded() and not h.posedAt then E.nativeScene.pose(h.actor,h.model);h.posedAt=now
                        elseif h.posedAt and now>h.posedAt then
                            local box=E.modelSceneReadBounds(h.actor)
                            if box then
                                bounds[h.model.id]=box;E.nativeScene.transform(h.actor,h.model);h.actor:SetAlpha(1)
                                if E.nativeScene.occluded(cache,h.model,box)then h.actor:Hide()end
                                h.ready=true;freezeAt=now+.1;clipDirty=true
                            end
                        end
                        assert(h.ready or now-h.started<8,"场景模型加载失败或超时，请检查客户端资源")
                    if h.ready then ready=ready+1;waiting[h]=nil end
                end
                if clipDirty then E.nativeScene.clipping(scene,document.camera,document.models,function(id)return bounds[id]end);clipDirty=false end
                if ready==#self.models then
                    if not freezeAt then freezeAt=now+.1 end
                    if now>=freezeAt and not self.frozen then scene:SetPaused(true,false);cache.message:SetText(warning or "");self.frozen=true end
                else cache.message:SetText("载入场景："..ready.." / "..#self.models)end
            end
            frame:SetScript("OnUpdate",function()local worked,message=G.pcall(update);if not worked then self.close();G.print("[三维截图] "..tostring(message))end end)
            frame:SetScript("OnEvent",self.close);frame:SetScript("OnHide",self.close);cache.close:SetScript("OnClick",self.close)
            for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_LEAVING_WORLD","PLAYER_LOGOUT"})do frame:RegisterEvent(event)end
            G.TRP3_ScenePhotoWindow=frame
            if G.UISpecialFrames then local found=false;for _,name in ipairs(G.UISpecialFrames)do if name=="TRP3_ScenePhotoWindow"then found=true end end;if not found then G.UISpecialFrames[#G.UISpecialFrames+1]="TRP3_ScenePhotoWindow"end end
            frame:Show()
        end)
        if not ok then self.close();error(err)end
        return self
    end
end
