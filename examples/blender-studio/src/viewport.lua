-- Editor gestures. One transaction per transform, regardless of pointer frame count.
local V={}
local function copy(v)if type(v)~="table"then return v end;local out={};for k,n in pairs(v)do out[k]=copy(n)end;return out end
local function clamp(n,a,b)return math.max(a,math.min(b,n))end
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end
local function wrap(n)return (n+math.pi)%(2*math.pi)-math.pi end
function V.new(ctx,stage,s,redraw,layout)
    local self={};local drag,nav;local cameraMoving=false
    local M=ctx.modelScene.math
    s.tool=s.tool or "move";s.navigation="object";s.grid=true;s.snap=false;s.axis="screen";s.cameraView=false
    s.orbitTarget=s.orbitTarget or {x=0,y=0,z=1}
    function self.guides()
        stage.setGuides({enabled=not s.preview,grid=s.grid,selected=s.selected,tool=s.tool,axis=s.axis,target=s.orbitTarget})
        stage.setReferenceCamera(s.document.camera)
    end
    local function leaveLocal()
        if s.localReturn then
            s.workingCamera=copy(s.localReturn.camera);s.orbitTarget=copy(s.localReturn.target);s.cameraView=s.localReturn.cameraView
            layout()
        end
        s.localID=nil;s.localReturn=nil
    end
    function self.exitLocal()
        if s.localID then leaveLocal();stage.setCamera(s.workingCamera)end
    end
    function self.visibility()
        if s.localID then
            local exists=false;for _,m in ipairs(s.document.models)do if m.id==s.localID then exists=true;break end end
            if not exists then leaveLocal();stage.setCamera(s.workingCamera)end
        end
        local hidden={}
        if not s.preview then
            for _,m in ipairs(s.document.models)do
                if s.hidden[m.id] or (s.localID and m.id~=s.localID)then hidden[m.id]=true end
            end
        end
        stage.setHidden(hidden);self.guides()
    end
    function self.hide(id)
        self.finish(false)
        id=id or s.selected;if not stage.actors[id]then s.message="请先选择对象";redraw(true);return end
        local wasHidden=s.hidden[id] or (s.localID and s.localID~=id)
        if s.localID then leaveLocal();stage.setCamera(s.workingCamera)end
        s.hidden[id]=not wasHidden or nil
        s.message=s.hidden[id] and "已在工作视口隐藏；截图仍包含此对象。" or "已恢复对象显示。"
        self.visibility();ctx.save.request("viewport_visibility");redraw(true)
    end
    function self.showAll()
        self.finish(false);leaveLocal();s.hidden={};stage.setCamera(s.workingCamera);self.visibility()
        s.message="已恢复所有对象显示。";ctx.save.request("viewport_visibility");redraw(true)
    end
    function self.localView()
        self.finish(false)
        if s.localID then leaveLocal();stage.setCamera(s.workingCamera);self.visibility();s.message="已返回全局视图。"
        else
            local m=s.selectedModel()
            if not m or s.hidden[m.id]then s.message="请先选择可见对象，再进入独立查看。";redraw(true);return end
            s.localReturn={camera=copy(s.workingCamera),target=copy(s.orbitTarget),cameraView=s.cameraView};s.localID=m.id
            self.visibility();self.focus(false);s.message="独立查看：仅显示当前对象；再次点击退出，截图仍包含完整场景。"
        end
        redraw(true)
    end
    local function cameraChanged()
        if s.cameraView then s.cameraView=false;layout()end
        stage.setCamera(s.workingCamera);self.guides();redraw(false)
    end
    local function setOrbit(yaw,pitch,radius)
        local c=s.workingCamera;c.yaw=wrap(yaw);c.pitch=clamp(pitch,-math.pi/2+.001,math.pi/2-.001);c.roll=0
        local cp=math.cos(c.pitch)
        c.x=clamp(s.orbitTarget.x-math.cos(c.yaw)*cp*radius,-9999,9999);c.y=clamp(s.orbitTarget.y-math.sin(c.yaw)*cp*radius,-9999,9999);c.z=clamp(s.orbitTarget.z-math.sin(c.pitch)*radius,-9999,9999)
        cameraChanged()
    end
    function self.focus(all,ids)
        local center,radius
        if not all and s.selected and not stage.isVisible(s.selected)then s.message="对象在当前视口中隐藏，请先恢复显示。";redraw(true);return end
        if not all and s.selected then center,radius=stage.modelBounds(s.selected)end
        if not center then
            center={x=0,y=0,z=0};local count=0
            for _,m in ipairs(s.document.models)do local p=(not ids or ids[m.id]) and stage.modelBounds(m.id);if p then count=count+1;for _,k in ipairs({"x","y","z"})do center[k]=center[k]+p[k]end end end
            if count>0 then for _,k in ipairs({"x","y","z"})do center[k]=center[k]/count end end
            radius=2
            for _,m in ipairs(s.document.models)do if not ids or ids[m.id]then local p,r=stage.modelBounds(m.id);if p then radius=math.max(radius,distance(center,p)+r)end end end
        end
        s.orbitTarget=center;setOrbit(s.workingCamera.yaw,s.workingCamera.pitch,clamp(radius*1.3/math.sin(s.workingCamera.fov/2),1,2000));ctx.save.request("frame_selection")
    end
    function self.view(kind)
        self.finish(false)
        local yaw,pitch=.65,-.42
        if kind=="front"then yaw,pitch=0,0 elseif kind=="right"then yaw,pitch=math.pi/2,0 elseif kind=="top"then yaw,pitch=0,-math.pi/2+.001 end
        setOrbit(yaw,pitch,math.max(1,distance(s.workingCamera,s.orbitTarget)));ctx.save.request("view_preset")
    end
    function self.finish(commit)
        if drag then
            ctx.perf.note("studio.transform_end",{id=drag.id,tool=s.tool,axis=s.axis,commit=commit,changed=drag.changed,dx=drag.totalX,dy=drag.totalY})
            local m=s.selectedModel()
            if m and m.id==drag.id then
                if commit and drag.changed then
                    s.checkpoint(drag.before);ctx.save.request("transform")
                elseif not commit then m.position=copy(drag.original.position);m.rotation=copy(drag.original.rotation);m.scale=drag.original.scale;stage.setTransform(m.id,m)end
            end
        end
        local active=drag~=nil or nav~=nil;drag=nil;nav=nil;stage.trackPointer(false);self.guides();redraw(true);return active
    end
    local function begin(x,y,modal)
        local m=s.selectedModel();if not m or not stage.isVisible(m.id)then return false end
        drag={id=m.id,original=copy(m),before=s.snapshot(),startX=x,startY=y,totalX=0,totalY=0,changed=false,modal=modal}
        ctx.perf.note("studio.transform_begin",{id=m.id,tool=s.tool,axis=s.axis,modal=modal,position=copy(m.position),x=x,y=y})
        if modal then stage.trackPointer(true)end
        return true
    end
    function self.tool(mode,modal)
        self.finish(false);s.tool=mode;s.navigation="object"
        if modal then local x,y=stage.pointerPosition();if not x or not begin(x,y,true)then s.message="请先选择可见的场景对象"end end
        self.guides();redraw(true)
    end
    function self.navigation(mode)
        self.finish(false);s.navigation=s.navigation==mode and "object" or mode
        s.message=s.navigation=="object" and "左键选择并变换物体" or (s.navigation=="fly" and "漫游：WASD 移动，Q/E 升降，Shift 加速，右键看向；Esc 退出。" or s.navigation=="orbit" and "左键拖动：围绕目标旋转视角" or s.navigation=="pan" and "左键拖动：平移视角" or "左键上下拖动：推近 / 拉远视角")
        redraw(true)
    end
    function self.stepCamera(dt,held)
        local x=(held.walkRight and 1 or 0)-(held.walkLeft and 1 or 0)
        local y=(held.walkForward and 1 or 0)-(held.walkBack and 1 or 0)
        local z=(held.walkUp and 1 or 0)-(held.walkDown and 1 or 0)
        if s.preview or s.menu or s.navigation~="fly" or drag or (x==0 and y==0 and z==0)then
            if cameraMoving then cameraMoving=false;ctx.save.request("camera_walk")end;return
        end
        local f,r=stage.forward,stage.right
        local delta=M.unit({x=f.x*y+r.x*x,y=f.y*y+r.y*x,z=f.z*y+r.z*x+z});if not delta then return end
        local fast=ctx.input.readKey("SHIFT") or ctx.input.readKey("LSHIFT") or ctx.input.readKey("RSHIFT")
        local speed=clamp(distance(s.workingCamera,s.orbitTarget)*.3,3,120)*(fast and 4 or 1)*math.min(dt,.1)
        for _,axis in ipairs({"x","y","z"})do
            local movement=clamp(delta[axis]*speed,math.max(-9999-s.workingCamera[axis],-9999-s.orbitTarget[axis]),math.min(9999-s.workingCamera[axis],9999-s.orbitTarget[axis]))
            s.workingCamera[axis]=s.workingCamera[axis]+movement;s.orbitTarget[axis]=s.orbitTarget[axis]+movement
        end
        cameraMoving=true;cameraChanged()
    end
    function self.axis(axis)
        s.axis=axis
        if drag then -- Constraints always recompute from the gesture's initial transform.
            self.transform({dx=0,dy=0,shift=false,ctrl=false})
        end
        self.guides();redraw(true)
    end
    local function snap(value,step)return math.floor(value/step+.5)*step end
    local function planeVector(x,y,p,axis)
        local origin,direction=stage.ray(x,y);if not direction or math.abs(direction[axis])<.0001 then return nil end
        local t=(p[axis]-origin[axis])/direction[axis];if t<=0 then return nil end
        return M.unit(M.sub(M.add(origin,direction,t),p))
    end
    function self.transform(event)
        if not drag then return end
        local m=s.selectedModel();if not m or m.id~=drag.id then self.finish(false);return end
        local speed=event.shift and .1 or 1
        drag.totalX=drag.totalX+(event.dx or 0)*speed;drag.totalY=drag.totalY+(event.dy or 0)*speed
        if not drag.modal and not drag.changed and drag.totalX^2+drag.totalY^2<9 then return end
        local original=drag.original;local rounding=s.snap or event.ctrl
        if s.tool=="move"then
            local delta=stage.dragDelta(original.position,drag.totalX,drag.totalY,s.axis)
            for _,k in ipairs({"x","y","z"})do local value=original.position[k]+delta[k];m.position[k]=clamp(rounding and snap(value,.25) or value,-1000,1000)end
        elseif s.tool=="rotate"then
            local axis=s.axis=="screen" and "z" or s.axis
            local start=planeVector(drag.startX,drag.startY,original.position,axis)
            local finish=planeVector(drag.startX+drag.totalX,drag.startY+drag.totalY,original.position,axis)
            local angle=(drag.totalX-drag.totalY)*.01
            if start and finish then angle=M.atan2(M.cross(start,finish)[axis],M.dot(start,finish))end
            if rounding then angle=snap(angle,math.pi/12)end
            m.rotation=M.rotateWorldEuler(original.rotation,axis,angle)
        else
            local factor=math.exp(clamp((drag.totalX-drag.totalY)*.008,-8,8));local value=original.scale*factor
            m.scale=clamp(rounding and snap(value,.1) or value,.01,100)
        end
        local ok=stage.setTransform(m.id,m);if not ok then self.finish(false);return end
        drag.changed=true;self.guides();redraw(false)
    end
    function self.pointer(event)
        if s.preview or ctx.session.isPaused()then self.finish(false);return end
        if event.phase=="cancel"then self.finish(false);return end
        if event.phase=="down"then
            s.catalogMenu=false
            ctx.ui.forms.close();ctx.ui.surface().blurInputs()
            ctx.input.acquire()
            if drag and drag.modal then if event.button=="LeftButton"then self.finish(true)elseif event.button=="RightButton"then self.finish(false)end;return end
            if event.button=="MiddleButton" or event.button=="RightButton"then nav=s.navigation=="fly" and event.button=="RightButton" and "fly" or event.shift and "pan" or "orbit";return end
            if event.button=="LeftButton" and s.navigation~="object" and s.navigation~="fly"then nav=s.navigation;return end
            if event.button=="LeftButton"then
                local axis=stage.hitGizmo(event.x,event.y)
                if axis and s.selectedModel()then s.axis=axis else s.select(stage.pick(event.x,event.y),true)end
                ctx.perf.note("studio.select",{id=s.selected,x=event.x,y=event.y,gizmo=axis,tool=s.tool})
                self.guides();redraw(true);if s.navigation~="fly"then begin(event.x,event.y,false)end
            end
        elseif event.phase=="up"then
            if not (drag and drag.modal)then if nav then ctx.save.request("navigation")end;self.finish(true)end
        elseif event.phase=="wheel"then
            if drag then return end
            setOrbit(s.workingCamera.yaw,s.workingCamera.pitch,clamp(distance(s.workingCamera,s.orbitTarget)*math.exp(-event.delta*.14),.15,2000));ctx.save.request("zoom")
        elseif event.phase=="move"then
            if drag then self.transform(event)
            elseif nav=="fly"then
                local c=s.workingCamera;local radius=math.max(1,distance(c,s.orbitTarget))
                c.yaw=wrap(c.yaw-event.dx*.006);c.pitch=clamp(c.pitch-event.dy*.006,-math.pi/2+.001,math.pi/2-.001)
                local cp=math.cos(c.pitch)
                s.orbitTarget={x=clamp(c.x+math.cos(c.yaw)*cp*radius,-9999,9999),y=clamp(c.y+math.sin(c.yaw)*cp*radius,-9999,9999),z=clamp(c.z+math.sin(c.pitch)*radius,-9999,9999)}
                cameraChanged()
            elseif nav=="orbit"then setOrbit(s.workingCamera.yaw-event.dx*.006,s.workingCamera.pitch-event.dy*.006,distance(s.workingCamera,s.orbitTarget))
            elseif nav=="dolly"then setOrbit(s.workingCamera.yaw,s.workingCamera.pitch,clamp(distance(s.workingCamera,s.orbitTarget)*math.exp(event.dy*.012),.15,2000))
            elseif nav=="pan"then
                local delta=stage.dragDelta(s.orbitTarget,event.dx,event.dy,"screen")
                for _,k in ipairs({"x","y","z"})do
                    local movement=clamp(-delta[k],math.max(-9999-s.orbitTarget[k],-9999-s.workingCamera[k]),math.min(9999-s.orbitTarget[k],9999-s.workingCamera[k]))
                    s.orbitTarget[k]=s.orbitTarget[k]+movement;s.workingCamera[k]=s.workingCamera[k]+movement
                end
                cameraChanged()
            end
        end
    end
    function self.active()return drag~=nil or nav~=nil end
    function self.nudge(axis,direction)
        self.finish(false)
        local ok,why=s.updateSelected(function(m)
            if s.tool=="move"then m.position[axis]=clamp(m.position[axis]+direction*.25,-1000,1000)
            elseif s.tool=="rotate"then m.rotation[axis]=wrap(m.rotation[axis]+direction*math.pi/12)
            else m.scale=clamp(m.scale+direction*.1,.01,100)end
        end)
        local m=s.selectedModel();if ok and m then stage.setTransform(m.id,m);ctx.save.request("nudge")elseif why then s.message=why end
        self.guides();redraw(true)
    end
    function self.key(pressed)
        if s.preview then return end
        if pressed.focus and (ctx.input.readKey("SHIFT") or ctx.input.readKey("LSHIFT") or ctx.input.readKey("RSHIFT"))then self.navigation("fly");return end
        if s.navigation=="fly"then return end
        if pressed.move then self.tool("move",true)elseif pressed.rotate then self.tool("rotate",true)elseif pressed.scale then self.tool("scale",true)end
        if pressed.axisX then self.axis("x")elseif pressed.axisY then self.axis("y")elseif pressed.axisZ then self.axis("z")end
        if pressed.confirm then self.finish(true)end
        if pressed.focus then self.finish(true);self.focus(false)end
        if pressed.home then self.finish(true);self.focus(true)end
        if pressed.front then self.view("front")elseif pressed.rightView then self.view("right")elseif pressed.top then self.view("top")end
    end
    return self
end
return V
