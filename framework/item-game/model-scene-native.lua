-- Shared visual contract for the editor and the small standalone photo reader.
return function(E,G)
    local function call(o,k,...)
        assert(o and type(o[k])=="function","unsupported model API: "..k)
        local result=o[k](o,...);assert(result~=false,"model API failed: "..k);return result
    end
    E.nativeScene={}
    function E.nativeScene.camera(frame,c)
        local cy,sy,cp,sp=math.cos(c.yaw),math.sin(c.yaw),math.cos(c.pitch),math.sin(c.pitch)
        local f={x=cy*cp,y=sy*cp,z=sp};local r={x=sy,y=-cy,z=0};local u={x=-cy*sp,y=-sy*sp,z=cp}
        local cr,sr=math.cos(c.roll),math.sin(c.roll)
        local right={x=r.x*cr+u.x*sr,y=r.y*cr+u.y*sr,z=r.z*cr+u.z*sr}
        local up={x=u.x*cr-r.x*sr,y=u.y*cr-r.y*sr,z=u.z*cr-r.z*sr}
        call(frame,"SetCameraPosition",c.x,c.y,c.z);call(frame,"SetCameraFieldOfView",c.fov)
        -- Match Blizzard's OrbitCameraMixin. Its pitch has the opposite sign
        -- to our document's elevation. Native Euler construction preserves the
        -- renderer's handedness/culling convention; query its actual basis.
        call(frame,"SetCameraOrientationByYawPitchRoll",c.yaw,-c.pitch,c.roll)
        local function basis(method,fallback)
            if not frame[method]then return fallback end
            local ok,x,y,z=G.pcall(frame[method],frame)
            if ok and E.util.finite(x) and E.util.finite(y) and E.util.finite(z)then return {x=x,y=y,z=z}end
            return fallback
        end
        f,right,up=basis("GetCameraForward",f),basis("GetCameraRight",right),basis("GetCameraUp",up)
        return f,right,up
    end
    function E.nativeScene.clipping(frame,c,models,bounds,visible)
        local far,nearest=50,math.huge
        for _,m in ipairs(models or {})do
            if not visible or visible(m.id)then
            local box=bounds and bounds(m.id);local radius=10*m.scale
            if box then
                local x=math.max(math.abs(box.min.x),math.abs(box.max.x));local y=math.max(math.abs(box.min.y),math.abs(box.max.y));local z=math.max(math.abs(box.min.z),math.abs(box.max.z))
                radius=math.sqrt(x*x+y*y+z*z)*m.scale
            end
            local p=m.position;local distance=math.sqrt((p.x-c.x)^2+(p.y-c.y)^2+(p.z-c.z)^2)
            far=math.max(far,distance+radius+20);nearest=math.min(nearest,distance-radius)
            end
        end
        local near=nearest==math.huge and .1 or math.max(.01,math.min(100,nearest*.02))
        if frame._igNear~=near then call(frame,"SetCameraNearClip",near);frame._igNear=near end
        if frame._igFar~=far then call(frame,"SetCameraFarClip",far);frame._igFar=far end
    end
    function E.nativeScene.transform(actor,m)
        call(actor,"SetScale",m.scale);call(actor,"SetPosition",m.position.x/m.scale,m.position.y/m.scale,m.position.z/m.scale)
        call(actor,"SetYaw",m.rotation.z);call(actor,"SetPitch",m.rotation.y);call(actor,"SetRoll",m.rotation.x)
    end
    function E.nativeScene.pose(actor,m)
        for _,item in ipairs(m.equipment)do
            if item.appearanceID==0 then call(actor,"UndressSlot",item.slot)
            else
                local reason=call(actor,"SetItemTransmogInfo",{appearanceID=item.appearanceID,secondaryAppearanceID=item.secondaryAppearanceID,illusionID=item.illusionID},item.slot,true)
                if type(reason)=="number" and reason~=0 then error("装备外观不兼容："..reason)end
            end
        end
        call(actor,"SetAnimation",m.animation,0,0,m.poseTime)
    end
    function E.nativeScene.light(frame,filter)
        local t,e=filter.tint,filter.exposure
        call(frame,"SetLightVisible",true);call(frame,"SetLightDirection",-1,-1,-1)
        call(frame,"SetLightAmbientColor",t[1]*e*.7,t[2]*e*.7,t[3]*e*.7)
        call(frame,"SetLightDiffuseColor",t[1]*e*.3,t[2]*e*.3,t[3]*e*.3)
    end
    -- Static environment layer. The same projection is used in the editor and
    -- independent reader. Native actors draw above this layer in their own buffer.
    local function buildEnvironment(g)
        local meshes,world={},{}
        for i,m in ipairs(g.meshes)do
            local list={};meshes[i]=list
            E.sceneFaces(m.triangles,function(face)list[#list+1]=face end)
        end
        for _,obj in ipairs(g.instances)do
            local m=obj.matrix
            local function corner(row,i)
                local x,y,z=row[i]/1000,row[i+1]/1000,row[i+2]/1000
                return {m[1]*x+m[2]*y+m[3]*z+m[4],m[5]*x+m[6]*y+m[7]*z+m[8],
                    m[9]*x+m[10]*y+m[11]*z+m[12],row[i+3]/1024,row[i+4]/1024}
            end
            for _,row in ipairs(meshes[obj.mesh])do
                local a,b,c=corner(row,2),corner(row,7),corner(row,12)
                local x,y,z=b[1]-a[1],b[2]-a[2],b[3]-a[3]
                local u,v,w=c[1]-a[1],c[2]-a[2],c[3]-a[3]
                local nx,ny,nz=y*w-z*v,z*u-x*w,x*v-y*u
                local length=math.sqrt(nx*nx+ny*ny+nz*nz)
                if length>1e-10 then
                    local shade=.64+.36*math.abs(.36*nx-.48*ny+.8*nz)/length
                    world[#world+1]={a,b,c,row[1],shade}
                end
            end
        end
        return world
    end

    -- Clip homogeneous screen coordinates before division, interpolating UVs
    -- at all five boundaries so a wall crossing the eye plane cannot explode.
    local function clip(poly,axis,sign,limit)
        local a=poly[#poly]
        local da=a[axis]*sign+(axis==3 and -.03 or a[3]*limit)
        local out={}
        for _,b in ipairs(poly)do
            local db=b[axis]*sign+(axis==3 and -.03 or b[3]*limit)
            if (da>=0)~=(db>=0)then
                local p,t={},da/(da-db)
                for i=1,5 do p[i]=a[i]+(b[i]-a[i])*t end
                out[#out+1]=p
            end
            if db>=0 then out[#out+1]=b end
            a,da=b,db
        end
        return out
    end
    local function projectEnvironment(world,c,f,r,u,w,h,frame)
        local hw,hh=w/2,h/2
        local focal=hh/math.tan(c.fov/2)
        -- Calibrate against native projection (some hosts interpret FOV differently).
        local depth=math.max(10,(frame._igNear or .01)*2)
        if frame.Project3DPointTo2D then
            local x,y,z=c.x+f.x*depth,c.y+f.y*depth,c.z+f.z*depth
            local ok,center=G.pcall(frame.Project3DPointTo2D,frame,x,y,z)
            local valid,side=G.pcall(frame.Project3DPointTo2D,frame,x+r.x,y+r.y,z+r.z)
            if ok and valid and E.util.finite(center) and E.util.finite(side) and side>center then
                focal=(side-center)*depth/frame:GetEffectiveScale()
            end
        end
        local function camera(p)
            local x,y,z=p[1]-c.x,p[2]-c.y,p[3]-c.z
            return {(r.x*x+r.y*y+r.z*z)*focal,-(u.x*x+u.y*y+u.z*z)*focal,
                f.x*x+f.y*y+f.z*z,p[4],p[5]}
        end
        local list={}
        local function append(a,b,d,face)
            local cross=(b[1]-a[1])*(d[2]-a[2])-(b[2]-a[2])*(d[1]-a[1])
            if math.abs(cross)<.4 then return end
            if cross<0 then b,d=d,b end
            list[#list+1]={a,b,d,face[4],face[5],(a[3]+b[3]+d[3])/3,#list}
        end
        for _,face in ipairs(world)do
            local a,b,d=camera(face[1]),camera(face[2]),camera(face[3])
            if a[3]>.03 or b[3]>.03 or d[3]>.03 then
                local poly={a,b,d}
                if a[3]<.03 or b[3]<.03 or d[3]<.03 then poly=clip(poly,3,1,0)end
                for axis=1,2 do
                    local half=axis==1 and hw or hh
                    for sign=-1,1,2 do
                        if #poly<3 then break end
                        local inside,outside=false,false
                        for _,p in ipairs(poly)do
                            if p[axis]*sign < -half*p[3]then outside=true else inside=true end
                        end
                        if not inside then poly={};break end
                        if outside then poly=clip(poly,axis,sign,half)end
                    end
                end
                if #poly>=3 then
                    for _,p in ipairs(poly)do p[1],p[2]=hw+p[1]/p[3],hh+p[2]/p[3]end
                    for i=2,#poly-1 do append(poly[1],poly[i],poly[i+1],face)end
                end
            end
        end
        table.sort(list,function(a,b)if a[6]==b[6]then return a[7]<b[7]end;return a[6]>b[6]end)
        return list,focal
    end
    local function drawFace(parent,pool,i,face,filter)
        local slot=pool[i]
        if not slot then
            local t=parent:CreateTexture(nil,"OVERLAY")
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false)end
            slot={region=t};pool[i]=slot
        end
        local t,code=slot.region,face[4]
        local a,b,c=face[1],face[2],face[3]
        local x,y=math.min(a[1],b[1],c[1]),math.min(a[2],b[2],c[2])
        local w,h=math.max(a[1],b[1],c[1])-x,math.max(a[2],b[2],c[2])-y
        t:ClearAllPoints();t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);t:SetSize(w,h)
        t:SetVertexOffset(1,a[1]-x,y-a[2]);t:SetVertexOffset(2,c[1]-x,y+h-c[2])
        t:SetVertexOffset(3,b[1]-x-w,y-b[2]);t:SetVertexOffset(4,c[1]-x-w,y+h-c[2])
        if code~=slot.code then
            slot.failed=false;slot.code=code
            if code>0 then
                local ok,loaded=G.pcall(t.SetTexture,t,code,"REPEAT","REPEAT")
                slot.failed=not ok or loaded==false
            end
            if code<0 or slot.failed then t:SetColorTexture(1,1,1,1)end
        end
        local red,green,blue=1,1,1
        if code>0 and not slot.failed then
            t:SetTexCoord(a[4],a[5],c[4],c[5],b[4],b[5],c[4],c[5])
        else
            t:SetTexCoord(0,1,0,1)
            local rgb=slot.failed and 8421504 or -1-code
            red,green,blue=math.floor(rgb/65536)/255,math.floor(rgb/256)%256/255,rgb%256/255
        end
        local shade=face[5]*filter.exposure;local tint=filter.tint
        if t.SetDesaturation then t:SetDesaturation(filter.desaturation)end
        t:SetVertexColor(math.min(1,red*tint[1]*shade),math.min(1,green*tint[2]*shade),math.min(1,blue*tint[3]*shade),1)
        t:Show()
        return slot.failed
    end
    -- Index projected triangles by screen cell. An actor is culled only when
    -- samples across its bounding sphere all lie behind opaque set geometry.
    -- The two UI layers do not expose a shared per-pixel depth buffer.
    local function depthIndex(list,w,h)
        local cells={}
        for i=#list,1,-1 do
            local tri=list[i];local a,b,c=tri[1],tri[2],tri[3]
            local left=math.floor(math.min(a[1],b[1],c[1])*16/w)
            local right=math.floor(math.max(a[1],b[1],c[1])*16/w)
            local top=math.floor(math.min(a[2],b[2],c[2])*12/h)
            local bottom=math.floor(math.max(a[2],b[2],c[2])*12/h)
            for y=math.max(0,top),math.min(11,bottom)do
                for x=math.max(0,left),math.min(15,right)do
                    local index=y*16+x;local cell=cells[index] or {}
                    cell[#cell+1]=tri;cells[index]=cell
                end
            end
        end
        return cells
    end
    local function blocked(env,x,y,depth)
        if x<0 or y<0 or x>=env.w or y>=env.h then return false end
        local cell=env.cells[math.floor(y*12/env.h)*16+math.floor(x*16/env.w)]
        if not cell then return false end
        for _,tri in ipairs(cell)do
            local a,b,c=tri[1],tri[2],tri[3]
            local s=(b[1]-x)*(c[2]-y)-(c[1]-x)*(b[2]-y)
            local t=(c[1]-x)*(a[2]-y)-(a[1]-x)*(c[2]-y)
            local u=(a[1]-x)*(b[2]-y)-(b[1]-x)*(a[2]-y)
            if s>=0 and t>=0 and u>=0 and (s/a[3]+t/b[3]+u/c[3])*depth>s+t+u then return true end
        end
        return false
    end
    function E.nativeScene.occluded(cache,m,box)
        local env=cache.environment
        if not env or not env.cells or not box then return false end
        local lo,hi=box.min,box.max;local radius=0
        for _,k in ipairs({"x","y","z"})do radius=radius+math.max(math.abs(lo[k]),math.abs(hi[k]))^2 end
        radius=math.sqrt(radius)*m.scale
        local x,y,z=m.position.x-env.c.x,m.position.y-env.c.y,m.position.z-env.c.z
        local f,r,u=env.f,env.r,env.u
        local depth=f.x*x+f.y*y+f.z*z
        if depth<=radius+.04 then return false end
        local cx=env.w/2+env.focal*(r.x*x+r.y*y+r.z*z)/depth
        local cy=env.h/2-env.focal*(u.x*x+u.y*y+u.z*z)/depth
        local edge=radius*env.focal/(depth-radius)
        for j=-1,1 do for i=-1,1 do
            if not blocked(env,cx+i*edge,cy+j*edge,depth-radius-.03)then return false end
        end end
        return true
    end
    function E.nativeScene.clearEnvironment(cache)
        local env=cache.environment
        if not env then return end
        for i=1,env.drawn do env.pool[i].region:Hide()end
        cache.environment={pool=env.pool,drawn=0}
    end
    function E.nativeScene.environment(cache,parent,frame,d,c,f,r,u,w,h)
        local g=d.geometry
        if not cache.environment and not g then return end
        local env=cache.environment or {pool={},drawn=0}
        cache.environment=env
        if env.source~=g then
            local key=g and E.JSON.encode(g)
            if env.key~=key then
                env.world=g and buildEnvironment(g);env.key=key;env.view=nil
            end
            env.source=g
        end
        local view=g and E.JSON.encode({c,w,h,d.filter})
        if view and view==env.view then return env.warning end
        local list,focal={}
        if g then list,focal=projectEnvironment(env.world,c,f,r,u,w,h,frame)end
        env.focal,env.c,env.f,env.r,env.u,env.w,env.h=focal,c,f,r,u,w,h
        local count=math.min(#list,4096)
        env.cells=count>0 and count==#list and depthIndex(list,w,h) or nil
        local missing=false
        for i=1,count do
            if drawFace(parent,env.pool,i,list[#list-count+i],d.filter)then missing=true end
        end
        for i=count+1,env.drawn do env.pool[i].region:Hide()end
        env.drawn,env.view,env.total=count,view,#list
        env.warning=#list>count and "可见布景超过 4096 面，请在 Blender 减面" or missing and "部分布景贴图不可用，已显示灰色" or nil
        return env.warning
    end
    function E.modelSceneReadBounds(actor)
        for _,method in ipairs({"GetActiveBoundingBox","GetMaxBoundingBox"})do
            local ok,a,b,c,d,e,f=G.pcall(function()return actor[method](actor)end)
            if ok and type(a)~="number"then
                ok,a,b,c,d,e,f=G.pcall(function()
                    local function xyz(v)if v.GetXYZ then return v:GetXYZ()end;return v.x,v.y,v.z end
                    local x,y,z=xyz(a);local xx,yy,zz=xyz(b);return x,y,z,xx,yy,zz
                end)
            end
            if ok and E.util.finite(a) and E.util.finite(b) and E.util.finite(c) and E.util.finite(d) and E.util.finite(e) and E.util.finite(f) and d>=a and e>=b and f>=c and d-a+e-b+f-c>1e-5 then
                return {min={x=a-.005,y=b-.005,z=c-.005},max={x=d+.005,y=e+.005,z=f+.005}}
            end
        end
    end
end
