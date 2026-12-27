-- Encoder-only snapshot packing and LZSS; not included in independent photo roots.
return function(E,G)
    local floor,char,byte=math.floor,string.char,string.byte
    local alphabet="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()"
    local checksum=E.snapshotCodec.checksum
    local function printable(raw)
        local out,acc,bits={},0,0
        for i=1,#raw do acc=acc+byte(raw,i)*2^bits;bits=bits+8
            while bits>=6 do out[#out+1]=alphabet:sub(acc%64+1,acc%64+1);acc=floor(acc/64);bits=bits-6 end
        end
        if bits>0 then out[#out+1]=alphabet:sub(acc+1,acc+1)end
        return table.concat(out)
    end
    local function writer()
        local chunks={};local w={}
        function w.bytes(s)chunks[#chunks+1]=s end
        function w.var(n)
            assert(n>=0 and n==floor(n) and n<=4294967295,"invalid integer")
            repeat local b=n%128;n=floor(n/128);w.bytes(char(b+(n>0 and 128 or 0)))until n==0
        end
        function w.word(n)w.bytes(char(floor(n/16777216)%256,floor(n/65536)%256,floor(n/256)%256,n%256))end
        function w.num(n)
            if n==floor(n) and math.abs(n)<=2147483647 then w.var((n>=0 and n*2 or -n*2-1)+1);return end
            w.var(0)
            local sign=n<0 and 2147483648 or 0;n=math.abs(n)
            local m,e=G.math.frexp(n);local exponent=e+1022;local fraction
            if exponent<=0 then exponent=0;fraction=n/2^-1074 else fraction=(m*2-1)*4503599627370496 end
            w.word(sign+exponent*1048576+floor(fraction/4294967296));w.word(fraction%4294967296)
        end
        function w.text(s)w.var(#s);w.bytes(s)end
        function w.result()return table.concat(chunks)end
        return w
    end
    local function compress(raw)
        local out,last,previous={}, {}, {};local pos=1
        while pos<=#raw do
            local flags,index=0,#out+1;out[index]=""
            for bit=0,7 do
                if pos>#raw then break end
                local length,distance=0,0;local candidate=last[raw:sub(pos,pos+2)];local tries=0
                while candidate and pos-candidate<=4096 and tries<12 do
                    local n=0;while n<18 and pos+n<=#raw and byte(raw,candidate+n)==byte(raw,pos+n)do n=n+1 end
                    if n>length then length,distance=n,pos-candidate end
                    if n==18 then break end;candidate=previous[candidate];tries=tries+1
                end
                if length>=3 then
                    flags=flags+2^bit;local code=(distance-1)*16+length-3;out[#out+1]=char(floor(code/256),code%256)
                else length=1;out[#out+1]=raw:sub(pos,pos)end
                for p=pos,pos+length-1 do local key=raw:sub(p,p+2);previous[p]=last[key];last[key]=p end
                pos=pos+length
            end
            out[index]=char(flags)
        end
        return table.concat(out)
    end
    local function pack(d)
        local w=writer();w.text(d.title);w.var(d.width);w.var(d.height)
        for _,k in ipairs({"x","y","z","yaw","pitch","roll","fov"})do w.num(d.camera[k])end
        for _,n in ipairs(d.background.color)do w.num(n)end;w.var(d.background.fileID)
        for _,n in ipairs(d.filter.tint)do w.num(n)end;w.num(d.filter.exposure);w.num(d.filter.desaturation)
        local prototypes,keys,indices={},{},{}
        for _,m in ipairs(d.models)do
            local key=E.JSON.encode({m.source,m.animation,m.poseTime,m.equipment})
            if not keys[key]then prototypes[#prototypes+1]=m;keys[key]=#prototypes end
            indices[#indices+1]=keys[key]
        end
        w.var(#prototypes)
        for _,m in ipairs(prototypes)do
            w.var(m.source.kind=="fileID" and 1 or 0);w.var(m.source.id);w.var(m.animation);w.num(m.poseTime);w.var(#m.equipment)
            for _,e in ipairs(m.equipment)do for _,k in ipairs({"slot","appearanceID","secondaryAppearanceID","illusionID"})do w.var(e[k])end end
        end
        w.var(#d.models)
        for i,m in ipairs(d.models)do
            w.var(indices[i]);local v={m.position.x,m.position.y,m.position.z,m.rotation.x,m.rotation.y,m.rotation.z,m.scale-1};local flags=0
            for j,n in ipairs(v)do if n~=0 then flags=flags+2^(j-1)end end;w.var(flags)
            -- Store scale directly: subtracting 1 would lose low bits on tiny scales.
            for j,n in ipairs(v)do if n~=0 then w.num(j==7 and m.scale or n)end end
        end
        if d.geometry then w.text(E.JSON.encode(d.geometry))end
        return w.result()
    end
    function E.snapshotCodec.encode(document)
        local d,why=E.validateSceneDocument(document);if not d then return nil,why end
        local ok,payload,stats=G.pcall(function()
            local raw=pack(d);assert(#raw<=E.SCENE_DATA_LIMIT,"snapshot limit");local compressed=compress(raw)
            local useCompressed=#compressed<#raw;local envelope=writer();envelope.var(#raw);envelope.word(checksum(raw));envelope.bytes(useCompressed and compressed or raw)
            local result=(d.geometry and "S3" or "S2")..(useCompressed and "z" or "r")..printable(envelope.result())
            return result,{jsonBytes=#E.JSON.encode(d),binaryBytes=#raw,payloadBytes=#result,compression=useCompressed and "LZSS" or "raw"}
        end)
        if ok then return payload,stats end;return nil,tostring(payload)
    end
end
