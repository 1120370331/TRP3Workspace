-- Completion-only reward player. Trial controls and benchmarks live in scene3d-lab.
local F={}
function F.new(ctx,scene,getOrder)
    local M,fx=ctx.scene3d.math,scene.particles
    local self={};local queue,time,serial,rewards={},0,0,0
    local function schedule(delay,fn)queue[#queue+1]={at=time+delay,fn=fn}end
    local function launch(kind,index)
        serial=serial+1;local seed=serial*7919
        local camera=scene.getCamera();local toward=M.unit(M.sub(camera.position,camera.target))
        local right=M.unit(M.cross(M.vec(0,1,0),toward))
        local start=M.add(camera.target,M.add(M.mul(right,(index%2==0 and -2.15 or 2.15)*1.25),M.mul(toward,serial%3==0 and -.5 or 1.6)))
        start.y=-1.35
        if kind=="fountain"then fx.start(kind,{position=start,seed=seed});return end
        local flight=.65;local rise=M.vec(0,3.5,0);local acceleration=M.vec(0,-2,0)
        fx.start("rocket_trail",{position=start,emitterVelocity=rise,emitterAcceleration=acceleration,duration=flight,seed=seed})
        local center=M.add(start,M.add(M.mul(rise,flight),M.mul(acceleration,.5*flight*flight)))
        schedule(flight,function()
            fx.burst(kind,{position=center,seed=seed+1});fx.burst("flash",{position=center,seed=seed+2})
            if kind=="crackle"then for i=1,7 do
                local theta=i*2*math.pi/7;local p=M.add(center,M.vec(math.cos(theta)*.65,math.sin(theta)*.65,(i%3-1)*.5))
                schedule(.16+i*.065,function()fx.burst("crackle",{position=p,countScale=.6,seed=seed+i*17})end)
            end end
        end)
    end
    function self.stop()
        queue={};fx.clear();fx.setRenderPolicy({adaptive=true,minPixels=.5,maxScreenArea=4})
    end
    function self.celebrate(reason)
        self.stop();fx.resetStats();rewards=rewards+1
        for i,kind in ipairs({"peony","ring","willow","fountain","crackle"})do
            schedule((i-1)*.55,function()launch(kind,i)end)
        end
        ctx.perf.note("fireworks.reward",{reason=reason,sequence=rewards,order=getOrder()})
    end
    function self.update(dt)
        time=time+dt;local ready={}
        for i=#queue,1,-1 do if queue[i].at<=time then ready[#ready+1]=table.remove(queue,i)end end
        for i=#ready,1,-1 do ready[i].fn()end
    end
    self.stop();return self
end
return F
