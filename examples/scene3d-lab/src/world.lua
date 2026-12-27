-- Box-world prototype: finite virtual map, nearby residency and persistent edits.
local W={}
function W.new(ctx,scene,saved)
    local M=ctx.scene3d.math;local self={active=false,message="WASD 漫游；靠近晶石后按 E 点亮。"}
    local size=10;local position=M.vec(5,.65,5);local yaw,pitch,distance=.7,.6,12.5
    local stored={schema=1,edits={}};local stream,pending,previousCamera;local movedDirty,nextSave=false,0
    if saved then
        assert(saved.schema==1 and M.finite(saved.position) and saved.position.x>=-640 and saved.position.x<640 and
            saved.position.z>=-640 and saved.position.z<640 and math.abs(saved.position.y-.65)<1e-7,"invalid roaming save")
        for _,k in ipairs({"yaw","pitch","distance"})do assert(type(saved[k])=="number" and saved[k]==saved[k] and math.abs(saved[k])<1000,"invalid roaming camera")end
        position=M.vec(saved.position.x,.65,saved.position.z);yaw=saved.yaw;pitch=math.max(.3,math.min(1.15,saved.pitch));distance=math.max(8,math.min(18,saved.distance))
        stored=saved.edits
    end
    local grounds={};local rock=ctx.scene3d.boxMesh(1,{.25,.32,.35,1});local marker=ctx.scene3d.boxMesh(1,{.85,.68,.25,1})
    local crystal={vertices={M.vec(0,1,0),M.vec(0,-.4,0),M.vec(.45,0,0),M.vec(0,0,.45),M.vec(-.45,0,0),M.vec(0,0,-.45)},
        faces={{1,4,3},{1,5,4},{1,6,5},{1,3,6},{2,3,4},{2,4,5},{2,5,6},{2,6,3}}}
    for _,f in ipairs(crystal.faces)do f.color={.24,.72,.83,1}end
    for biome,color in ipairs({{.14,.29,.25,1},{.18,.28,.32,1},{.22,.26,.3,1},{.2,.3,.24,1}})do
        local mesh={vertices={},faces={}}
        for x=0,8 do for z=0,8 do mesh.vertices[#mesh.vertices+1]=M.vec(x*size/8,0,z*size/8)end end
        for x=0,7 do for z=0,7 do
            local a=x*9+z+1;mesh.faces[#mesh.faces+1]={a,a+1,a+10,a+9,color=(x==3 or x==4 or z==3 or z==4) and {.31,.36,.3,1} or color}
        end end;grounds[biome]=mesh
    end
    local function cell()return math.floor(position.x/size),math.floor(position.z/size)end
    local function provider(x,z,data)
        data=data or {};local biome=math.abs(x*31+z*17)%4+1
        assert(data.collected==nil or type(data.collected)=="boolean","invalid crystal state")
        local out={{mesh=grounds[biome],tag="ground",pickable=false},
            {mesh=rock,position=M.vec(2,.7,2),scale=M.vec(1.4,1.4,1.4),collider=true,tag="rock"}}
        if not data.collected then out[#out+1]={mesh=crystal,position=M.vec(7.5,.8,7.5),tag="crystal",
            effect={color={.12,.75,1},rim=.25,pulse=.08,speed=.6,phase=biome}}end
        if data.marker then
            assert(type(data.marker)=="table" and type(data.marker.x)=="number" and data.marker.x>=0 and data.marker.x<10 and
                type(data.marker.z)=="number" and data.marker.z>=0 and data.marker.z<10,"invalid map marker")
            out[#out+1]={mesh=marker,position=M.vec(data.marker.x,.9,data.marker.z),scale=M.vec(.12,1.8,.12),tag="marker"}
        end
        return out
    end
    local function camera()
        scene.orbit(yaw,pitch,distance,M.vec(position.x,.8,position.z))
    end
    function self.save()
        return {schema=1,position=M.vec(position.x,position.y,position.z),yaw=yaw,pitch=pitch,distance=distance,edits=stream and stream.snapshot() or stored}
    end
    function self.enter()
        previousCamera=scene.getCamera();scene.clear();self.active=true
        stream=scene.createWorld({id="roaming_world",chunkSize=size,radius=1,keepRadius=2,maxChunks=25,
            operationsPerStep=2,maxChunkNodes=4,maxChunkFaces=96,maxEdits=64,loadChunk=provider,savedState=stored})
        local mesh=ctx.scene3d.boxMesh(.6,{.68,.88,.85,1});for _,v in ipairs(mesh.vertices)do v.y=v.y*1.7 end
        scene.create("roam_player",{mesh=mesh,position=position,pickable=false,visible=false})
        scene.create("roam_head",{parent="roam_player",mesh=ctx.scene3d.boxMesh(.45,{.91,.83,.54,1}),position=M.vec(0,.7,0),pickable=false})
        scene.setCamera({near=.1,far=40});scene.effects.setFog({near=10,far=27,color={.055,.061,.078}})
        pending=M.vec(position.x,.65,position.z);stream.setFocus(pending);camera();self.message="正在载入周围地块…"
    end
    function self.leave()
        if not self.active then return end
        stored=stream.snapshot();stream.dispose();stream=nil;pending=nil;self.active=false
        scene.remove("roam_player");scene.effects.setFog(nil);scene.setSpatialIndex(nil)
        if previousCamera then scene.setCamera(previousCamera)end
    end
    local function walk(x,z,amount)
        if not self.active or pending then return end
        local delta=M.vec((x*math.cos(yaw)-z*math.sin(yaw))*amount,0,(-x*math.sin(yaw)-z*math.cos(yaw))*amount)
        local result=stream.move("roam_player",delta)
        if result then
            position=scene.worldPoint("roam_player",M.vec());stream.setFocus(position)
            movedDirty=movedDirty or M.length(result.delta)>0
            self.message=result.blocked and "前方有岩石；沿边缘可以继续移动。" or "WASD 漫游；E 点亮晶石，M 标记脚下。"
        else self.message="周围地块尚未就绪，等待加载后再移动。"end
    end
    function self.nudge(x,z)walk(x,z,1)end
    function self.canInteract()
        if not self.active or pending then return false end
        local x,z=cell();local data=stream.getState(x,z) or {}
        return not data.collected and (position.x-x*10-7.5)^2+(position.z-z*10-7.5)^2<2.5^2
    end
    function self.interact()
        if not self.canInteract()then self.message="靠近当前地块的蓝色晶石后再点亮。";return end
        local x,z=cell();local data=stream.getState(x,z) or {};data.collected=true
        local ok=stream.setState(x,z,data)
        if ok then
            scene.particles.burst("peony",{position=M.vec(x*10+7.5,1.4,z*10+7.5),count=32,seed=math.abs(x*7919+z*31)})
            self.message="晶石已点亮；离开此地再返回，改动仍会保留。";ctx.save.request("world_interact")
        else self.message="地图改动已达上限，可还原部分地块后继续。"end
    end
    function self.mark()
        if not self.active or pending then return end
        local x,z=cell();local data=stream.getState(x,z) or {};data.marker={x=position.x-x*10,z=position.z-z*10}
        if stream.setState(x,z,data)then self.message="已在脚下设置金色标记。";ctx.save.request("world_marker")
        else self.message="地图改动已达上限，可还原部分地块后继续。"end
    end
    function self.resetChunk()
        if not self.active or pending then return end
        local x,z=cell();stream.setState(x,z,nil);self.message="当前地块已还原。";ctx.save.request("world_reset")
    end
    function self.travel(remote)
        if not self.active then return end
        pending=remote and M.vec(405,.65,-295) or M.vec(5,.65,5);stream.setFocus(pending)
        scene.setVisible("roam_player",false);self.message="正在载入目的地…"
    end
    function self.resetCamera()yaw,pitch,distance=.7,.6,12.5;if self.active then camera()end end
    function self.pointer(event)
        if event.phase=="move" and event.button=="RightButton"then
            yaw=(yaw-(event.dx or 0)*.008)%(2*math.pi);pitch=math.max(.3,math.min(1.15,pitch+(event.dy or 0)*.008))
        elseif event.phase=="wheel"then distance=math.max(8,math.min(18,distance-event.delta*.5))end
        camera()
    end
    function self.update(dt,input)
        if not self.active then return end
        stream.setFocus(pending or position);stream.step(ctx.clock.frame())
        if pending then
            if stream.isReadyAt(pending,.3)then
                position=pending;pending=nil;scene.setTransform("roam_player",{position=position});scene.setVisible("roam_player",true)
                movedDirty=true
                self.message="周边已就绪。WASD 漫游，E 点亮晶石，M 标记脚下。"
            end
        elseif input then
            local held=input.held or {};local x=(held.right and 1 or 0)-(held.left and 1 or 0)
            local z=(held.forward and 1 or 0)-(held.backward and 1 or 0)
            if x~=0 or z~=0 then local length=math.sqrt(x*x+z*z);walk(x/length,z/length,dt*5)end
            if input.pressed.interact then self.interact()end
            if input.pressed.mark then self.mark()end
        end
        if movedDirty and ctx.clock.now()>=nextSave then ctx.save.request("world_position");nextSave=ctx.clock.now()+5;movedDirty=false end
        camera()
    end
    function self.snapshot()
        local x,z=cell();local stats=stream and stream.stats() or {}
        if stats.world3DFailed and stats.world3DFailed>0 then self.message="地块加载失败："..tostring(stats.world3DLastError)end
        return {position=position,chunkX=x,chunkZ=z,ready=self.active and not pending,canInteract=self.canInteract(),stats=stats,scene=scene.stats(),message=self.message}
    end
    return self
end
return W
