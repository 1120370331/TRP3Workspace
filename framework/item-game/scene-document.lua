-- Portable, data-only ModelScene documents. No unit tokens or executable fields.
return function(E,G)
    E.SCENE_MODEL_LIMIT=2048
    E.SCENE_LOADS_PER_FRAME=4
    E.SCENE_DATA_LIMIT=1048576
    E.SCENE_PAYLOAD_LIMIT=math.ceil((E.SCENE_DATA_LIMIT+16)*4/3)+3
    local function number(v,lo,hi,label,integer)
        assert(E.util.finite(v) and v>=lo and v<=hi and (not integer or v==math.floor(v)),"invalid "..label)
        return v
    end
    local function vector(v,lo,hi,label)
        assert(type(v)=="table","invalid "..label)
        return {x=number(v.x,lo,hi,label),y=number(v.y,lo,hi,label),z=number(v.z,lo,hi,label)}
    end
    local function text(v,max,label)
        assert(type(v)=="string" and #v<=max and not v:find("[%z\1-\31|]"),"invalid "..label)
        return v
    end
    local function array(v,max,label)
        assert(type(v)=="table" and #v<=max,"invalid "..label)
        for k in pairs(v)do assert(type(k)=="number" and k>=1 and k<=#v and k==math.floor(k),"invalid "..label)end
        return v
    end
    local function color(v)
        array(v,3,"color");assert(#v==3,"invalid color")
        return {number(v[1],0,1,"color"),number(v[2],0,1,"color"),number(v[3],0,1,"color")}
    end
    -- Static textured triangles are stored once per mesh, separate from native actors.
    -- Material > 0 is a BLP file, negative numbers encode -1 - RGB. Corners are
    -- millimetres and UVs in 1/1024 units. No filenames or executable payloads.
    local counts={}
    function E.sceneFaces(raw,emit)
        if not emit and counts[raw]then return counts[raw]end
        assert(type(raw)=="string" and #raw>0 and #raw<=640000 and not raw:find("[^%d,;%-]"),"invalid mesh data")
        local count=0
        for row in (raw..";"):gmatch("([^;]*);")do
            count=count+1;assert(count<=6000 and #row<=192,"mesh triangle limit")
            local face={}
            for field in (row..","):gmatch("([^,]*),")do
                assert(#field<=11 and field:match("^%-?%d+$") and #face<16,"invalid mesh number")
                local n=tonumber(field)
                if #face==0 then assert(n~=0 and n>=-16777216 and n<=2147483647,"invalid material")
                else assert(math.abs(n)<=1000000,"invalid mesh coordinate")end
                face[#face+1]=n
            end
            assert(#face==16,"invalid triangle")
            if emit then emit(face)end
        end
        return count
    end
    local function geometry(g)
        assert(type(g)=="table","invalid geometry")
        local result={meshes={},instances={}};local nextCounts,total,placed={},0,0
        for i,m in ipairs(array(g.meshes,256,"meshes"))do
            local n=E.sceneFaces(m.triangles)
            total=total+n;assert(total<=6000,"mesh triangle limit")
            nextCounts[m.triangles]=n
            result.meshes[i]={fileID=number(m.fileID,0,2147483647,"mesh ID",true),triangles=m.triangles}
        end
        for i,o in ipairs(array(g.instances,512,"instances"))do
            local id=number(o.mesh,1,#result.meshes,"mesh index",true)
            placed=placed+nextCounts[result.meshes[id].triangles];assert(placed<=12000,"instance triangle limit")
            local matrix=array(o.matrix,12,"matrix");assert(#matrix==12,"incomplete matrix")
            local row={name=text(o.name,80,"mesh name"),mesh=id,matrix={}}
            for k=1,12 do row.matrix[k]=number(matrix[k],-1000,1000,"matrix")end
            result.instances[i]=row
        end
        assert(placed>0,"empty geometry")
        counts=nextCounts
        return result
    end
    function E.validateSceneDocument(value)
        local ok,result=G.pcall(function()
            assert(type(value)=="table" and value.schema==1,"unsupported scene schema")
            local d={schema=1,title=text(value.title,120,"title"),width=number(value.width,240,1600,"width",true),height=number(value.height,180,1000,"height",true),models={}}
            local c=value.camera;assert(type(c)=="table","invalid camera")
            d.camera=vector(c,-10000,10000,"camera")
            for _,k in ipairs({"yaw","pitch","roll"})do d.camera[k]=number(c[k],-math.pi*2,math.pi*2,"camera "..k)end
            d.camera.fov=number(c.fov,.15,1.8,"fov")
            assert(type(value.background)=="table" and type(value.filter)=="table","invalid appearance")
            d.background={color=color(value.background.color),fileID=number(value.background.fileID,0,2147483647,"background ID",true)}
            d.filter={tint=color(value.filter.tint),exposure=number(value.filter.exposure,0,2,"exposure"),desaturation=number(value.filter.desaturation,0,1,"desaturation")}
            local seen={}
            for _,m in ipairs(array(value.models,E.SCENE_MODEL_LIMIT,"models"))do
                assert(type(m)=="table" and type(m.source)=="table","invalid model")
                local id=text(m.id,40,"model id");assert(id~="" and not seen[id],"duplicate model id");seen[id]=true
                assert(m.source.kind=="fileID" or m.source.kind=="creatureDisplayID","nonportable model source")
                local o={id=id,name=text(m.name,80,"model name"),source={kind=m.source.kind,id=number(m.source.id,1,2147483647,"model ID",true)},
                    position=vector(m.position,-1000,1000,"position"),rotation=vector(m.rotation,-math.pi*2,math.pi*2,"rotation"),
                    scale=number(m.scale,.01,100,"scale"),animation=number(m.animation,0,2000,"animation",true),poseTime=number(m.poseTime,0,60,"pose time"),equipment={}}
                local slots={}
                for _,e in ipairs(array(m.equipment,19,"equipment"))do
                    local slot=number(e.slot,1,19,"slot",true);assert(not slots[slot],"duplicate equipment slot");slots[slot]=true
                    o.equipment[#o.equipment+1]={slot=slot,appearanceID=number(e.appearanceID,0,2147483647,"appearanceID",true),
                        secondaryAppearanceID=number(e.secondaryAppearanceID or 0,0,2147483647,"secondaryAppearanceID",true),illusionID=number(e.illusionID or 0,0,2147483647,"illusionID",true)}
                end
                d.models[#d.models+1]=o
            end
            if value.geometry~=nil then d.geometry=geometry(value.geometry)end
            assert(#E.JSON.encode(d)<=E.SCENE_DATA_LIMIT,"scene size limit")
            return d
        end)
        if ok then return result end
        return nil,tostring(result)
    end
end
