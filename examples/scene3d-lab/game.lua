-- Standalone rendering lab. No puzzle state or dependency on the cube item.
return function(ctx,modules)
    local M=ctx.scene3d.math
    local s={schema=1,mode="materials",load=3,yaw=.27,pitch=.24,distance=5.8}
    local saved=ctx.save.data
    if next(saved)then
        assert(saved.schema==1 and (saved.mode=="materials" or saved.mode=="fireworks" or saved.mode=="world"),"试验台存档无效；原数据已保留。")
        assert(saved.load==3 or saved.load==5 or saved.load==7,"invalid lab load")
        for _,key in ipairs({"yaw","pitch","distance"})do assert(type(saved[key])=="number" and saved[key]==saved[key] and math.abs(saved[key])<1000,"invalid lab camera")end
        for _,key in ipairs({"mode","load","yaw","pitch","distance"})do s[key]=saved[key]end
        s.pitch=math.max(-1.35,math.min(1.35,s.pitch));s.distance=math.max(4.5,math.min(12,s.distance))
        assert(type(saved.adaptive)=="boolean" and (saved.intensity==1 or saved.intensity==2 or saved.intensity==3),"invalid lab preference")
    end
    local scene,ui,materials,fireworks,roam,gesture;local nextUI=0;local actions={}
    local function display()
        if not ui then return end
        s.paused=ctx.session.isPaused();s.busy=fireworks.testing;s.materialsOpen=s.mode=="materials";s.fireworksOpen=s.mode=="fireworks";s.worldOpen=s.mode=="world"
        s.materials=materials.snapshot();s.fireworks=fireworks.snapshot();s.world=roam.snapshot();s.nativeFrames=scene.stats().scene3DNativeFrames
        s.input=ctx.input.status()
        ui.draw(s,actions)
    end
    local function camera()scene.orbit(s.yaw,s.pitch,s.distance,M.vec())end
    local function loadGrid()
        scene.clear();scene.create("load_group",{})
        local n=s.load;local cell=3.35/n
        local mesh=ctx.scene3d.boxMesh(.92,{.16,.48,.56,1})
        for x=1,n do for y=1,n do for z=1,n do
            if x==1 or x==n or y==1 or y==n or z==1 or z==n then
                scene.create("load_"..x.."_"..y.."_"..z,{parent="load_group",mesh=mesh,
                    position=M.vec((x-(n+1)/2)*cell,(y-(n+1)/2)*cell,(z-(n+1)/2)*cell),scale=M.vec(cell,cell,cell)})
            end
        end end end
    end
    local function changeMode(mode)
        if ctx.session.isPaused() or fireworks.testing then return end
        gesture=nil;fireworks.stop("scene_change")
        if materials.active then materials.leave()end
        if roam.active then roam.leave()end
        s.mode=mode
        if mode=="world"then roam.enter()
        else
            if mode=="materials"then materials.enter()else loadGrid()end
            s.yaw,s.pitch,s.distance=.27,.24,mode=="materials" and 5.8 or 7.8;camera()
        end
        ctx.save.request("lab_mode");display()
    end
    actions.materials=function()if s.mode~="materials"then changeMode("materials")end end
    actions.fireworks=function()if s.mode~="fireworks"then changeMode("fireworks")end end
    actions.world=function()if s.mode~="world"then changeMode("world")end end
    actions.keyboard=function()
        if ctx.session.isPaused()then return end
        ctx.input.release();ctx.input.acquire();display()
    end
    actions.load=function(n)
        if s.mode~="fireworks" or fireworks.testing or ctx.session.isPaused()then return end
        assert(n==3 or n==5 or n==7);fireworks.stop("load_change");s.load=n;loadGrid();camera();ctx.save.request("lab_load");display()
    end
    actions.camera=function()
        if fireworks.testing then return end
        if s.mode=="world"then roam.resetCamera();display();return end
        s.yaw,s.pitch,s.distance=.27,.24,s.mode=="materials" and 5.8 or 7.8;camera();display()
    end
    local function materialAction(name)
        return function(...)
            if s.mode~="materials" or ctx.session.isPaused()then return end
            materials[name](...);display()
        end
    end
    actions.materialSelect=materialAction("select");actions.materialTexture=materialAction("texture")
    actions.materialUV=materialAction("rotateUV");actions.materialSix=materialAction("sixFaces")
    actions.materialClear=materialAction("removeMaterial");actions.materialSpin=materialAction("toggleSpin")
    actions.materialGroup=materialAction("rotateGroup");actions.materialMotion=materialAction("toggleMotion")
    actions.materialEffects=materialAction("toggleEffects")
    local function worldAction(name)
        return function(...)
            if s.mode~="world" or ctx.session.isPaused()then return end
            roam[name](...);display()
        end
    end
    actions.worldMove=worldAction("nudge");actions.worldInteract=worldAction("interact")
    actions.worldMark=worldAction("mark");actions.worldReset=worldAction("resetChunk");actions.worldTravel=worldAction("travel")
    local function fireworkAction(name)
        return function(...)
            if s.mode~="fireworks" or ctx.session.isPaused() or fireworks.testing then return end
            fireworks[name](...);ctx.save.request("lab_preference");display()
        end
    end
    actions.fireworkKind=fireworkAction("select");actions.fireworkIntensity=fireworkAction("setIntensity")
    actions.fireworkQuality=fireworkAction("toggleQuality");actions.fireworkPreview=fireworkAction("preview")
    actions.fireworkShow=fireworkAction("show");actions.fireworkBenchmark=fireworkAction("benchmark")
    actions.fireworkStop=function()fireworks.stop("cancelled");display()end
    actions.fireworkLog=function()fireworks.stop("log_export");ctx.perf.saveLog();ctx.ui.showLog();display()end
    actions.pause=function()if ctx.session.isPaused()then ctx.session.resume()else ctx.session.pause("lab_pause")end;display()end
    local function pointer(event)
        if ctx.session.isPaused() or fireworks.testing then gesture=nil;return end
        if s.mode=="world"then roam.pointer(event);return end
        if event.phase=="cancel" or event.phase=="up"then gesture=nil
        elseif event.phase=="wheel"then s.distance=math.max(4.5,math.min(12,s.distance-event.delta*.45));camera()
        elseif event.phase=="down"then
            gesture=event.button
            if gesture=="LeftButton" and materials.active then local hit=scene.pick(event.x,event.y);if hit then materials.pick(hit);display()end end
        elseif event.phase=="move" and gesture=="RightButton"then
            s.yaw=(s.yaw-(event.dx or 0)*.008)%(2*math.pi);s.pitch=math.max(-1.35,math.min(1.35,s.pitch+(event.dy or 0)*.008));camera()
        end
    end
    return {
        onStart=function()
            scene=ctx.scene3d.create({viewport={x=20,y=143,w=640,h=355}})
            materials=modules.materials.new(ctx,scene,modules.pixel_art)
            fireworks=modules.fireworks.new(ctx,scene,function()return s.load end)
            roam=modules.world.new(ctx,scene,saved.world)
            if next(saved)then
                assert(fireworks.select(saved.pattern),"invalid lab firework pattern");fireworks.setIntensity(saved.intensity)
                if not saved.adaptive then fireworks.toggleQuality()end
            end
            ui=modules.ui.new(ctx)
            if s.mode=="world"then roam.enter()
            else if s.mode=="materials"then materials.enter()else loadGrid()end;camera()end
            scene.onPointer(pointer);ctx.input.acquire();display()
        end,
        onFixedUpdate=function(dt,input)materials.update(dt);fireworks.update(dt);roam.update(dt,input)end,
        onFrame=function()if ctx.clock.now()>=nextUI then nextUI=ctx.clock.now()+.1;display()end end,
        onPause=function()gesture=nil;fireworks.onPause();display()end,
        onResume=display,
        onCloseRequested=function(reason)
            if reason=="escape"then actions.pause();return end
            if ctx.save.flush("lab_close")then ctx.session.stop(reason,{save=false})
            else s.message="保存失败，窗口已保留。";ctx.session.pause("save_failed");display()end
        end,
        onSave=function()return {schema=1,mode=s.mode,load=s.load,yaw=s.yaw,pitch=s.pitch,distance=s.distance,
            pattern=fireworks.selected,intensity=fireworks.intensity,adaptive=fireworks.adaptive,world=roam.save()}end,
        onStop=function()gesture=nil;if roam and roam.active then roam.leave()end;if fireworks then fireworks.stop("stopped")end end,
    }
end
