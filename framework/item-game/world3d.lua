-- Optional chunk streaming and bounded persistent edits. Providers return local
-- node descriptions; this component owns creation, rollback and unloading.
return function(E,G)
    local M,pcall=E.math3d,G.pcall
    local function integer(v,lo,hi)return E.util.finite(v) and v%1==0 and v>=lo and v<=hi end
    function E.newWorld3D(scene,options)
        options=options or {};assert(not scene.closed,"scene_closed")
        local size=options.chunkSize or 10;local radius=options.radius or 1;local keep=options.keepRadius or radius+1
        local maxChunks=options.maxChunks or (2*keep+1)^2;local operations=options.operationsPerStep or 2
        local maxNodes,maxFaces=options.maxChunkNodes or 8,options.maxChunkFaces or 96
        local maxEdits,maxStateBytes=options.maxEdits or 128,options.maxStateBytes or 256
        local bounds=E.util.copy(options.bounds or {minX=-64,maxX=63,minZ=-64,maxZ=63})
        local prefix=options.id or "streamed_world";local provider=options.loadChunk
        assert(type(prefix)=="string" and #prefix>0 and #prefix<=32 and not scene.get(prefix),"invalid world ID")
        assert(type(provider)=="function" and E.util.finite(size) and size>=1 and size<=1024,"invalid chunk provider/size")
        assert(integer(radius,0,3) and integer(keep,radius,5) and integer(maxChunks,(2*radius+1)^2,81) and integer(operations,1,8),"invalid streaming budget")
        assert(integer(maxNodes,1,128) and integer(maxFaces,1,4096) and integer(maxEdits,1,256) and integer(maxStateBytes,16,1024),"invalid chunk/state budget")
        for _,a in ipairs({"X","Z"})do assert(integer(bounds["min"..a],-32768,32767) and integer(bounds["max"..a],bounds["min"..a],32767),"invalid world bounds")end
        local self={closed=false};local active,wanted,order,edits,errors={},{},{},{},{}
        local focusX,focusZ;local count,editCount,generation,loaded,unloaded,lastOps=0,0,0,0,0,0
        local lastFrame,frameOps
        local function key(x,z)return x..","..z end
        local function inside(x,z)return x>=bounds.minX and x<=bounds.maxX and z>=bounds.minZ and z<=bounds.maxZ end
        local function validCell(x,z)return integer(x,-32768,32767) and integer(z,-32768,32767) and inside(x,z)end
        local function distance(x,z)return math.max(math.abs(x-focusX),math.abs(z-focusZ))end
        local function state(data)
            assert(type(data)=="table","chunk state must be a table")
            local encoded=E.JSON.encode(data);assert(#encoded<=maxStateBytes,"chunk state byte budget exceeded")
            return {data=E.util.copy(data),encoded=encoded}
        end
        function self.getState(x,z)
            if not validCell(x,z)then return nil,"world_bounds" end
            local e=edits[key(x,z)];return e and E.util.copy(e.data) or nil
        end
        function self.setState(x,z,data)
            if self.closed then return false,"world_closed" end
            if not validCell(x,z)then return false,"world_bounds" end
            assert(data==nil or type(data)=="table","chunk state must be a table or nil")
            local k=key(x,z);local value=data and state(data) or nil
            if value and not edits[k] and editCount>=maxEdits then return false,"world_edit_budget" end
            if (not value and not edits[k]) or (value and edits[k] and value.encoded==edits[k].encoded)then return true end
            if edits[k]then editCount=editCount-1 end
            if value then value.x,value.z=x,z;editCount=editCount+1 end
            edits[k]=value;errors[k]=nil;if active[k]then active[k].dirty=true end;return true
        end
        function self.snapshot()
            local out={};for _,v in pairs(edits)do out[#out+1]={x=v.x,z=v.z,data=E.util.copy(v.data)}end
            table.sort(out,function(a,b)return a.x==b.x and a.z<b.z or a.x<b.x end)
            return {schema=1,edits=out}
        end
        function self.restore(saved)
            assert(not self.closed and count==0 and focusX==nil,"restore world before setting focus")
            assert(type(saved)=="table" and saved.schema==1 and type(saved.edits)=="table" and #saved.edits<=maxEdits,"invalid world save")
            local nextEdits,n={},0
            for i,v in pairs(saved.edits)do
                assert(integer(i,1,#saved.edits) and type(v)=="table" and validCell(v.x,v.z),"invalid saved chunk")
                local k=key(v.x,v.z);assert(not nextEdits[k],"duplicate saved chunk")
                local value=state(v.data);value.x,value.z=v.x,v.z;nextEdits[k]=value;n=n+1
            end
            assert(n==#saved.edits,"sparse world save");edits,editCount=nextEdits,n
        end
        function self.setFocus(position)
            if self.closed then return false,"world_closed" end
            assert(M.finite(position),"invalid streaming focus")
            local x,z=math.floor(position.x/size),math.floor(position.z/size)
            if not validCell(x,z)then return false,"world_bounds" end
            if focusX==x and focusZ==z then return true end
            focusX,focusZ=x,z;wanted={};order={}
            for cx=x-radius,x+radius do for cz=z-radius,z+radius do if inside(cx,cz)then
                local k=key(cx,cz);wanted[k]=true;order[#order+1]={x=cx,z=cz,key=k}
            end end end
            table.sort(order,function(a,b)
                local da,db=math.abs(a.x-x)+math.abs(a.z-z),math.abs(b.x-x)+math.abs(b.z-z)
                if da==db then return a.x==b.x and a.z<b.z or a.x<b.x end;return da<db
            end)
            for k in pairs(errors)do if not wanted[k]then errors[k]=nil end end;return true
        end
        local function remove(k)
            local c=active[k];if not c then return end
            scene.remove(c.root);active[k]=nil;count=count-1;unloaded=unloaded+1
        end
        local function load(c)
            generation=generation+1;local root=prefix..":"..c.x..":"..c.z..":"..generation
            local old=active[c.key];local faces=0
            local ok,why=pcall(function()
                local descriptions=provider(c.x,c.z,self.getState(c.x,c.z))
                assert(type(descriptions)=="table" and #descriptions<=maxNodes,"chunk node budget exceeded")
                local n=0;for i in pairs(descriptions)do assert(integer(i,1,#descriptions),"chunk nodes must be a dense array");n=n+1 end
                assert(n==#descriptions,"sparse chunk nodes")
                scene.create(root,{parent=prefix,position=M.vec(c.x*size,0,c.z*size),visible=false})
                for i,description in ipairs(descriptions)do
                    assert(type(description)=="table" and not description.parent,"chunk owns node parents")
                    assert(description.velocity==nil,"streamed nodes are static; keep moving actors outside chunks")
                    local spec={};for k,v in pairs(description)do spec[k]=v end;spec.parent=root
                    local id=root..":"..i;local node=scene.create(id,spec)
                    if description.pixelMaterials then local painted,reason=scene.setPixelMaterials(id,description.pixelMaterials);assert(painted,reason)end
                    if description.effect then assert(scene.effects,"surface-effects3d package is required");scene.effects.set(id,description.effect)end
                    if description.tint then scene.setTint(id,description.tint)end
                    faces=faces+node.faceCount;assert(faces<=maxFaces,"chunk face budget exceeded")
                    if node.collider then
                        scene.worldPoint(id,M.vec());local b=assert(node.bounds,"chunk collider needs a mesh")
                        assert(b.min.x>=c.x*size-1e-7 and b.max.x<=(c.x+1)*size+1e-7 and
                            b.min.z>=c.z*size-1e-7 and b.max.z<=(c.z+1)*size+1e-7,"collider crosses chunk boundary")
                    end
                end
            end)
            if not ok then scene.remove(root);errors[c.key]=tostring(why):sub(1,180);return end
            if old then scene.remove(old.root)else count=count+1 end
            scene.setVisible(root,true);active[c.key]={root=root,x=c.x,z=c.z,dirty=false};errors[c.key]=nil;loaded=loaded+1
        end
        function self.step(frame)
            lastOps=0;if self.closed or focusX==nil then return end
            if frame~=nil then
                assert(integer(frame,0,1e15),"invalid streaming frame")
                if frame~=lastFrame then lastFrame,frameOps=frame,0 end
            end
            local budget=frame~=nil and math.max(0,operations-frameOps) or operations
            for _=1,budget do
                local needed
                for _,c in ipairs(order)do if (not active[c.key] or active[c.key].dirty) and not errors[c.key]then needed=c;break end end
                local drop,far
                for k,c in pairs(active)do local d=distance(c.x,c.z)
                    if d>keep or (needed and not active[needed.key] and count>=maxChunks and not wanted[k])then
                        if not far or d>far or d==far and k<drop then drop,far=k,d end
                    end
                end
                if drop then remove(drop)
                elseif needed and (active[needed.key] or count<maxChunks)then load(needed)
                else break end
                lastOps=lastOps+1
                if frame~=nil then frameOps=frameOps+1 end
            end
        end
        function self.isAreaReady(box)
            if self.closed then return false end
            assert(M.finite(box.min) and M.finite(box.max) and box.min.x<=box.max.x and box.min.z<=box.max.z,"invalid streamed area")
            local x1,x2,z1,z2=math.floor(box.min.x/size),math.floor(box.max.x/size),math.floor(box.min.z/size),math.floor(box.max.z/size)
            if not validCell(x1,z1) or not validCell(x2,z2) or (x2-x1+1)*(z2-z1+1)>maxChunks then return false end
            for x=x1,x2 do for z=z1,z2 do local c=active[key(x,z)];if not c or c.dirty then return false end end end;return true
        end
        function self.isReadyAt(position,margin)
            margin=margin or 0;assert(M.finite(position) and E.util.finite(margin) and margin>=0,"invalid ready position")
            return self.isAreaReady({min=M.vec(position.x-margin,position.y,position.z-margin),max=M.vec(position.x+margin,position.y,position.z+margin)})
        end
        function self.move(id,delta)
            if self.closed then return nil,"world_closed" end
            assert(M.finite(delta),"invalid world movement")
            scene.worldPoint(id,M.vec());local box=assert(scene.get(id).bounds,"world body needs a mesh")
            if not self.isAreaReady(E.sweptBounds3D(box,delta))then return nil,"stream_pending" end
            return scene.moveAndSlide(id,delta)
        end
        function self.retry(x,z)if validCell(x,z)then errors[key(x,z)]=nil end end
        function self.stats()
            local pending,failed=0,0;local message
            for _,c in ipairs(order)do
                if not active[c.key] or active[c.key].dirty then pending=pending+1 end
                if errors[c.key]then failed=failed+1;message=message or errors[c.key]end
            end
            return {world3DChunks=count,world3DChunkLimit=maxChunks,world3DPending=pending,world3DFailed=failed,world3DLastError=message,
                world3DLoaded=loaded,world3DUnloaded=unloaded,world3DEdits=editCount,world3DOperations=lastOps,world3DFrameOperations=frameOps or lastOps}
        end
        function self.dispose()
            if self.closed then return end;self.closed=true;scene.remove(prefix);active={};wanted={};order={};errors={};count=0;lastOps=0;frameOps=0
        end
        if options.savedState then self.restore(options.savedState)end
        scene.setSpatialIndex(options.spatialCellSize or 4)
        scene.create(prefix,{});return self
    end
end
