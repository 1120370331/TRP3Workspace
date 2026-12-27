-- Native projection drives selection, ground references and transformation handles.
return function(E,G)
    local M={};E.modelSceneMath=M
    function M.add(a,b,k)return {x=a.x+b.x*(k or 1),y=a.y+b.y*(k or 1),z=a.z+b.z*(k or 1)}end
    function M.sub(a,b)return {x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}end
    function M.dot(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end
    function M.length(v)return math.sqrt(M.dot(v,v))end
    function M.unit(v)local n=M.length(v);if n<1e-9 then return nil end;return {x=v.x/n,y=v.y/n,z=v.z/n}end
    function M.cross(a,b)return {x=a.y*b.z-a.z*b.y,y=a.z*b.x-a.x*b.z,z=a.x*b.y-a.y*b.x}end
    function M.atan2(y,x)
        if math.atan2 then return math.atan2(y,x)end
        if x>0 then return math.atan(y/x)elseif x<0 then return math.atan(y/x)+(y>=0 and math.pi or -math.pi)end
        return y>=0 and math.pi/2 or -math.pi/2
    end
    function M.rotate(v,r,inverse)
        local x,y,z=v.x,v.y,v.z
        local function rx(a)local c,s=math.cos(a),math.sin(a);y,z=c*y-s*z,s*y+c*z end
        local function ry(a)local c,s=math.cos(a),math.sin(a);x,z=c*x+s*z,-s*x+c*z end
        local function rz(a)local c,s=math.cos(a),math.sin(a);x,y=c*x-s*y,s*x+c*y end
        if inverse then rz(-r.z);ry(-r.y);rx(-r.x)else rx(r.x);ry(r.y);rz(r.z)end
        return {x=x,y=y,z=z}
    end
    function M.rotateWorldEuler(rotation,axis,angle)
        local delta={x=0,y=0,z=0};delta[axis]=angle
        local x=M.rotate(M.rotate({x=1,y=0,z=0},rotation),delta)
        local y=M.rotate(M.rotate({x=0,y=1,z=0},rotation),delta)
        local z=M.rotate(M.rotate({x=0,y=0,z=1},rotation),delta)
        local pitch=math.asin(E.util.clamp(-x.z,-1,1))
        if math.abs(math.cos(pitch))<.00001 then return {x=0,y=pitch,z=M.atan2(-y.x,y.y)}end
        return {x=M.atan2(y.z,z.z),y=pitch,z=M.atan2(x.y,x.x)}
    end
    local axes={x={x=1,y=0,z=0},y={x=0,y=1,z=0},z={x=0,y=0,z=1}}
    local colors={x={.95,.25,.22,1},y={.35,.86,.35,1},z={.27,.56,1,1},selected={1,.65,.18,1},grid={.40,.48,.54,.3},camera={.65,.79,.93,.8}}
    local edges={{1,2},{1,3},{2,4},{3,4},{5,6},{5,7},{6,8},{7,8},{1,5},{2,6},{3,7},{4,8}}
    local function corners(box)
        local out={};for z=0,1 do for y=0,1 do for x=0,1 do out[#out+1]={x=x==0 and box.min.x or box.max.x,y=y==0 and box.min.y or box.max.y,z=z==0 and box.min.z or box.max.z}end end end
        return out
    end
    local function clip(x1,y1,x2,y2,w,h)
        local dx,dy=x2-x1,y2-y1;local lo,hi=0,1
        for _,v in ipairs({{-dx,x1},{dx,w-x1},{-dy,y1},{dy,h-y1}})do
            local p,q=v[1],v[2]
            if p==0 then if q<0 then return end
            else local r=q/p;if p<0 then lo=math.max(lo,r)else hi=math.min(hi,r)end;if lo>hi then return end end
        end
        return x1+dx*lo,y1+dy*lo,x1+dx*hi,y1+dy*hi
    end
    local function segmentDistance(x,y,a,b,c,d)
        local dx,dy=c-a,d-b;local l=dx*dx+dy*dy
        local t=l>.001 and E.util.clamp(((x-a)*dx+(y-b)*dy)/l,0,1) or 0
        return math.sqrt((x-a-dx*t)^2+(y-b-dy*t)^2)
    end
    function E.attachModelSceneTools(stage,session,cache)
        local overlay=cache.guides or G.CreateFrame("Frame",nil,stage.root);cache.guides=overlay;stage.guidesFrame=overlay
        overlay:SetFrameLevel(stage.inputFrame:GetFrameLevel()-1);overlay:EnableMouse(false)
        local ground=cache.groundGuides or G.CreateFrame("Frame",nil,stage.root);cache.groundGuides=ground;stage.groundGuidesFrame=ground
        ground:SetFrameLevel(stage.frame:GetFrameLevel()-1);ground:EnableMouse(false)
        overlay:Hide();ground:Hide()
        cache.guideLines=cache.guideLines or {};cache.guideLabels=cache.guideLabels or {}
        cache.groundLines=cache.groundLines or {}
        local linePool,labelPool,groundPool=cache.guideLines,cache.guideLabels,cache.groundLines
        local lineCount,labelCount,groundCount,drawingGround=0,0,0,false
        stage.guides={enabled=false};stage.gizmoSegments={}
        function stage.setGuides(options)stage.guides=E.util.copy(options);stage.guidesDirty=true end
        function stage.setReferenceCamera(camera)stage.referenceCamera=E.util.copy(camera);stage.guidesDirty=true end
        function stage.worldPoint(model,p)return M.add(model.position,M.rotate(p,model.rotation),model.scale)end
        function stage.modelBounds(id)
            local h=stage.actors[id];if not h or not h.bounds or not stage.isVisible(id)then return end
            local center={x=(h.bounds.min.x+h.bounds.max.x)/2,y=(h.bounds.min.y+h.bounds.max.y)/2,z=(h.bounds.min.z+h.bounds.max.z)/2}
            return stage.worldPoint(h.model,center),M.length(M.sub(h.bounds.max,h.bounds.min))*h.model.scale*.5
        end
        function stage.ray(x,y)
            if not stage.camera then return end
            local p=M.add(stage.camera,stage.forward,math.max(10,(stage.frame._igNear or .01)*2))
            local px,py=stage.project(p);local rx,ry=stage.project(M.add(p,stage.right));local ux,uy=stage.project(M.add(p,stage.up))
            if not px or not rx or not ux then return end
            rx,ry,ux,uy=rx-px,ry-py,ux-px,uy-py;local det=rx*uy-ry*ux
            if math.abs(det)<1e-9 then return end
            local a=((x-px)*uy-(y-py)*ux)/det;local b=(rx*(y-py)-ry*(x-px))/det
            return stage.camera,M.unit(M.sub(M.add(M.add(p,stage.right,a),stage.up,b),stage.camera))
        end
        function stage.pick(x,y)
            local origin,direction=stage.ray(x,y);if not direction then return end
            local best,nearest
            for id,h in pairs(stage.actors)do if h.ready and not h.occluded and h.bounds and stage.isVisible(id)then
                local model=h.model;local p=M.rotate(M.sub(origin,model.position),model.rotation,true);local d=M.rotate(direction,model.rotation,true)
                for _,k in ipairs({"x","y","z"})do p[k]=p[k]/model.scale;d[k]=d[k]/model.scale end
                local lo,hi=0,math.huge
                for _,k in ipairs({"x","y","z"})do
                    local low,high=h.bounds.min[k],h.bounds.max[k]
                    if math.abs(d[k])<1e-10 then if p[k]<low or p[k]>high then hi=-1;break end
                    else local a,b=(low-p[k])/d[k],(high-p[k])/d[k];if a>b then a,b=b,a end;lo,hi=math.max(lo,a),math.min(hi,b)end
                end
                if hi>=lo and (not nearest or lo<nearest or (lo==nearest and id<best))then best,nearest=id,lo end
            end end
            return best,nearest
        end
        local function screenLine(x1,y1,x2,y2,color,thickness,axis)
            if not x1 or not x2 then return end
            x1,y1,x2,y2=clip(x1,y1,x2,y2,stage.viewport.w,stage.viewport.h);if not x1 then return end
            if lineCount+groundCount>=256 then return end
            if drawingGround then groundCount=groundCount+1 else lineCount=lineCount+1 end
            local pool,index,parent=drawingGround and groundPool or linePool,drawingGround and groundCount or lineCount,drawingGround and ground or overlay
            local line=pool[index]
            if not line then line=parent:CreateLine(nil,"OVERLAY");pool[index]=line end
            line:SetStartPoint("TOPLEFT",x1,-y1);line:SetEndPoint("TOPLEFT",x2,-y2)
            line:SetThickness(thickness or 1);line:SetColorTexture(color[1],color[2],color[3],color[4]);line:Show()
            if axis then stage.gizmoSegments[#stage.gizmoSegments+1]={x1=x1,y1=y1,x2=x2,y2=y2,axis=axis}end
        end
        local function label(text,x,y,color)
            if not x or x<0 or y<0 or x>stage.viewport.w-18 or y>stage.viewport.h-16 then return end
            labelCount=labelCount+1;local f=labelPool[labelCount]
            if not f then f=overlay:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");labelPool[labelCount]=f end
            f:ClearAllPoints();f:SetPoint("TOPLEFT",overlay,"TOPLEFT",x,-y);f:SetSize(math.min(100,stage.viewport.w-x),18);f:SetJustifyH("LEFT")
            f:SetText(text);f:SetTextColor(color[1],color[2],color[3],1);f:Show()
        end
        local function worldLine(a,b,color,width,axis)
            local da=M.dot(M.sub(a,stage.camera),stage.forward);local db=M.dot(M.sub(b,stage.camera),stage.forward)
            local near=math.max(.03,stage.frame._igNear or .03)
            if da<near and db<near then return end
            if da<near then a=M.add(a,M.sub(b,a),(near-da)/(db-da))elseif db<near then b=M.add(b,M.sub(a,b),(near-db)/(da-db))end
            local x1,y1=stage.project(a);local x2,y2=stage.project(b);screenLine(x1,y1,x2,y2,color,width,axis)
        end
        function stage.hitGizmo(x,y)
            stage.renderGuides()
            local best,dist
            for _,line in ipairs(stage.gizmoSegments)do
                local d=segmentDistance(x,y,line.x1,line.y1,line.x2,line.y2)
                if d<=8 and (not dist or d<dist)then best,dist=line.axis,d end
            end
            return best
        end
        function stage.renderGuides()
            if not stage.guidesDirty then return end;stage.guidesDirty=false
            lineCount,labelCount,groundCount=0,0,0;stage.gizmoSegments={}
            local guide=stage.guides
            if not stage.editing or not guide.enabled or not stage.camera then overlay:Hide();ground:Hide();return end
            overlay:ClearAllPoints();overlay:SetPoint("TOPLEFT",stage.root,"TOPLEFT",stage.viewport.x,-stage.viewport.y);overlay:SetSize(stage.viewport.w,stage.viewport.h);overlay:Show()
            ground:ClearAllPoints();ground:SetPoint("TOPLEFT",stage.root,"TOPLEFT",stage.viewport.x,-stage.viewport.y);ground:SetSize(stage.viewport.w,stage.viewport.h);ground:Show()
            local target=guide.target or {x=0,y=0,z=0}
            if guide.grid~=false then
                drawingGround=true
                local distance=M.length(M.sub(stage.camera,target));local step=10^math.floor(math.log(math.max(.01,distance/2))/math.log(10))
                local cx,cy=math.floor(target.x/step)*step,math.floor(target.y/step)*step;local extent=step*10
                for i=-10,10 do
                    worldLine({x=cx+i*step,y=cy-extent,z=0},{x=cx+i*step,y=cy+extent,z=0},colors.grid)
                    worldLine({x=cx-extent,y=cy+i*step,z=0},{x=cx+extent,y=cy+i*step,z=0},colors.grid)
                end
                worldLine({x=cx-extent,y=0,z=0},{x=cx+extent,y=0,z=0},colors.x,2)
                worldLine({x=0,y=cy-extent,z=0},{x=0,y=cy+extent,z=0},colors.y,2)
                worldLine({x=0,y=0,z=0},{x=0,y=0,z=step*3},colors.z,2)
                drawingGround=false
                label("网格 "..string.format("%.2g",step).." 单位",12,stage.viewport.h-25,{.7,.76,.8})
            end
            local c=stage.referenceCamera
            if c and M.length(M.sub(c,stage.camera))>.2 then
                local f={x=math.cos(c.yaw)*math.cos(c.pitch),y=math.sin(c.yaw)*math.cos(c.pitch),z=math.sin(c.pitch)}
                local r={x=math.sin(c.yaw),y=-math.cos(c.yaw),z=0};local u={x=-math.cos(c.yaw)*math.sin(c.pitch),y=-math.sin(c.yaw)*math.sin(c.pitch),z=math.cos(c.pitch)}
                local rawRight=r
                r=M.add({x=r.x*math.cos(c.roll),y=r.y*math.cos(c.roll),z=r.z*math.cos(c.roll)},u,math.sin(c.roll))
                u=M.add({x=u.x*math.cos(c.roll),y=u.y*math.cos(c.roll),z=u.z*math.cos(c.roll)},rawRight,-math.sin(c.roll))
                local center=M.add(c,f,1.2);local h=math.tan(c.fov/2)*1.2;local w=h*(stage.document.width/stage.document.height)
                local points={M.add(M.add(center,r,-w),u,-h),M.add(M.add(center,r,w),u,-h),M.add(M.add(center,r,w),u,h),M.add(M.add(center,r,-w),u,h)}
                for i=1,4 do worldLine(c,points[i],colors.camera);worldLine(points[i],points[i%4+1],colors.camera)end
                local x,y=stage.project(c);if x then label("主摄像机",x,y,colors.camera)end
            end
            local h=stage.actors[guide.selected]
            if h and h.ready and h.bounds and stage.isVisible(guide.selected)then
                local points=corners(h.bounds);for i,p in ipairs(points)do points[i]=stage.worldPoint(h.model,p)end
                for _,e in ipairs(edges)do worldLine(points[e[1]],points[e[2]],colors.selected,1.5)end
                local p=h.model.position;local px,py=stage.project(p);local rx,ry=stage.project(M.add(p,stage.right))
                if px and rx then
                    local length=70/math.max(1,math.sqrt((rx-px)^2+(ry-py)^2));local mode=guide.tool or "move"
                    stage.gizmoOrigin={x=px,y=py};stage.gizmoLength=length
                    for _,axis in ipairs({"x","y","z"})do
                        local color=guide.axis==axis and colors.selected or colors[axis]
                        if mode=="rotate"then
                            local a,b=axis=="x" and axes.y or axes.x,axis=="z" and axes.y or axes.z
                            for i=1,40 do local t1,t2=(i-1)*math.pi/20,i*math.pi/20
                                worldLine(M.add(M.add(p,a,math.cos(t1)*length),b,math.sin(t1)*length),M.add(M.add(p,a,math.cos(t2)*length),b,math.sin(t2)*length),color,2,axis)
                            end
                        else
                            local endpoint=M.add(p,axes[axis],length);worldLine(p,endpoint,color,3,axis)
                            local x,y=stage.project(endpoint)
                            if x then
                                if mode=="scale"then
                                    screenLine(x-4,y-4,x+4,y-4,color,2,axis);screenLine(x+4,y-4,x+4,y+4,color,2,axis)
                                    screenLine(x+4,y+4,x-4,y+4,color,2,axis);screenLine(x-4,y+4,x-4,y-4,color,2,axis)
                                else
                                    local dx,dy=x-px,y-py;local len=math.sqrt(dx*dx+dy*dy)
                                    if len>1 then dx,dy=dx/len,dy/len;screenLine(x,y,x-dx*10+dy*5,y-dy*10-dx*5,color,2,axis);screenLine(x,y,x-dx*10-dy*5,y-dy*10+dx*5,color,2,axis)end
                                end
                                label(axis:upper(),x+6,y+4,color)
                            end
                        end
                    end
                end
            end
            -- Orientation triad is camera-relative and remains in the viewport corner.
            local x,y=stage.viewport.w-49,48
            for _,axis in ipairs({"x","y","z"})do
                local dx,dy=M.dot(axes[axis],stage.right)*28,-M.dot(axes[axis],stage.up)*28
                screenLine(x,y,x+dx,y+dy,colors[axis],2);label(axis:upper(),x+dx+3,y+dy-8,colors[axis])
            end
            for i=lineCount+1,#linePool do linePool[i]:Hide()end
            for i=groundCount+1,#groundPool do groundPool[i]:Hide()end
            for i=labelCount+1,#labelPool do labelPool[i]:Hide()end
            stage.guideLineCount=lineCount+groundCount
        end
    end
end
