-- Optional broad phase: bounded grid memberships and stable candidate order.
return function(E,G)
    local M=E.math3d
    function E.sweptBounds3D(box,delta)
        local lo,hi={},{}
        for _,a in ipairs({"x","y","z"})do lo[a]=math.min(box.min[a],box.min[a]+delta[a]);hi[a]=math.max(box.max[a],box.max[a]+delta[a])end
        return {min=lo,max=hi}
    end
    function E.newSpatialIndex3D(size)
        assert(E.util.finite(size) and size>=.25 and size<=1024,"invalid spatial cell size")
        local self={};local entries,cells,large={},{},{};local cellCount,lastCandidates=0,0
        local function span(box)
            if not M.finite(box.min) or not M.finite(box.max)then return nil,nil,math.huge end
            local lo,hi={},{}
            for _,a in ipairs({"x","y","z"})do
                lo[a]=math.floor(box.min[a]/size);hi[a]=math.floor(box.max[a]/size)
                -- At huge floating-point coordinates, adding 1 may no longer
                -- advance a Lua numeric loop. Such entries use the broad fallback.
                if math.abs(lo[a])>1e9 or math.abs(hi[a])>1e9 then return nil,nil,math.huge end
            end
            return lo,hi,(hi.x-lo.x+1)*(hi.y-lo.y+1)*(hi.z-lo.z+1)
        end
        local function key(x,y,z)return x..":"..y..":"..z end
        function self.remove(id)
            local e=entries[id];if not e then return end
            for _,k in ipairs(e.keys)do local c=cells[k];c[id]=nil;if not next(c)then cells[k]=nil;cellCount=cellCount-1 end end
            entries[id]=nil;large[id]=nil
        end
        function self.set(node)
            self.remove(node.id)
            local e={node=node,keys={}};entries[node.id]=e
            local lo,hi,count=span(node.bounds)
            if count>64 then large[node.id]=e;return end
            for x=lo.x,hi.x do for y=lo.y,hi.y do for z=lo.z,hi.z do
                local k=key(x,y,z);local c=cells[k]
                if not c then c={};cells[k]=c;cellCount=cellCount+1 end
                c[node.id]=e;e.keys[#e.keys+1]=k
            end end end
        end
        function self.query(box)
            local out,seen={},{}
            local function add(e)if not seen[e.node.id]then seen[e.node.id]=true;out[#out+1]=e.node end end
            local lo,hi,count
            if box then lo,hi,count=span(box)end
            if not box or count>512 then for _,e in pairs(entries)do add(e)end
            else
                for _,e in pairs(large)do add(e)end
                for x=lo.x,hi.x do for y=lo.y,hi.y do for z=lo.z,hi.z do
                    for _,e in pairs(cells[key(x,y,z)] or {})do add(e)end
                end end end
            end
            table.sort(out,function(a,b)return a.ordinal<b.ordinal end);lastCandidates=#out;return out
        end
        function self.ray(origin,direction,limit)
            if not E.util.finite(limit)then return self.query()end
            return self.query(E.sweptBounds3D({min=origin,max=origin},M.mul(direction,limit)))
        end
        function self.clear()entries={};cells={};large={};cellCount=0;lastCandidates=0 end
        function self.stats()return {scene3DIndexCells=cellCount,scene3DQueryCandidates=lastCandidates}end
        return self
    end
    function E.moveAndSlide3D(scene,id,delta,options)
        options=options or {};local iterations=options.iterations or 3;local skin=options.skin or .001
        assert(M.finite(delta) and M.length(delta)<=10000 and iterations%1==0 and iterations>=1 and iterations<=6 and
            E.util.finite(skin) and skin>=0 and skin<=.1,"invalid kinematic movement")
        if scene.closed then return nil,"scene_closed" end
        scene.worldPoint(id,M.vec());local n=assert(scene.get(id),"unknown 3D body");assert(n.bounds,"kinematic body needs a mesh")
        local box=E.util.copy(n.bounds);local moved=M.vec();local remaining=M.vec(delta.x,delta.y,delta.z);local hits={}
        for _=1,iterations do
            local length=M.length(remaining);if length<1e-9 then break end
            local hit=scene.sweepAABB(box,remaining,id)
            local t=hit and math.max(0,hit.time-skin/length) or 1
            local part=M.mul(remaining,t);moved=M.add(moved,part);box={min=M.add(box.min,part),max=M.add(box.max,part)}
            if not hit then break end
            hits[#hits+1]=hit
            if M.length(hit.normal)<.5 then break end -- initial overlap: do not tunnel through it
            remaining=M.mul(remaining,1-t);local into=M.dot(remaining,hit.normal)
            if into<0 then remaining=M.sub(remaining,M.mul(hit.normal,into))end
        end
        local localDelta=moved
        if n.parent then localDelta=M.vector(M.inverse(scene.get(n.parent).matrix),moved)end
        scene.setTransform(id,{position=M.add(n.position,localDelta)})
        return {delta=moved,hits=hits,blocked=#hits>0}
    end
end
