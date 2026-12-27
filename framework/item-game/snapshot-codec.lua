-- S2: lossless visual records, prototype sharing, sparse transforms, bounded LZSS.
-- Object editor IDs/names are deliberately absent from an immutable photograph.
return function(E,G)
    local floor,char,byte=math.floor,string.char,string.byte
    local alphabet="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()"
    local inverse={};for i=1,64 do inverse[alphabet:sub(i,i)]=i-1 end
    local function unprint(text)
        local out,acc,bits={},0,0
        for i=1,#text do local v=inverse[text:sub(i,i)];assert(v,"invalid snapshot encoding")
            acc=acc+v*2^bits;bits=bits+6
            if bits>=8 then out[#out+1]=char(acc%256);acc=floor(acc/256);bits=bits-8 end
        end
        assert(acc==0 and bits<6,"invalid snapshot padding");return table.concat(out)
    end
    local function reader(raw)
        local r={pos=1}
        function r.bytes(n)assert(n>=0 and r.pos+n-1<=#raw,"truncated snapshot");local s=raw:sub(r.pos,r.pos+n-1);r.pos=r.pos+n;return s end
        function r.var()
            local n,m=0,1
            for i=1,5 do local b=byte(r.bytes(1));n=n+(b%128)*m
                if b<128 then assert(n<=4294967295,"integer overflow");return n end;m=m*128
            end
            error("invalid varint")
        end
        function r.word()local a,b,c,d=byte(r.bytes(4),1,4);return a*16777216+b*65536+c*256+d end
        function r.num()
            local tag=r.var()
            if tag>0 then tag=tag-1;return tag%2==0 and tag/2 or -(tag+1)/2 end
            local hi,lo=r.word(),r.word();local sign=hi>=2147483648 and -1 or 1
            local exponent=floor(hi/1048576)%2048;assert(exponent<2047,"nonfinite snapshot")
            local fraction=(hi%1048576)*4294967296+lo
            return sign*(exponent==0 and fraction*2^-1074 or (1+fraction/4503599627370496)*2^(exponent-1023))
        end
        function r.text()local n=r.var();assert(n<=120,"snapshot text limit");return r.bytes(n)end
        return r
    end
    local function checksum(raw)
        local a,b=1,0;for i=1,#raw do a=(a+byte(raw,i))%65521;b=(b+a)%65521 end;return b*65536+a
    end
    local function decompress(raw,size)
        local r=reader(raw);local out={}
        while #out<size do
            local flags=byte(r.bytes(1))
            for bit=0,7 do
                if #out==size then assert(floor(flags/2^bit)==0,"trailing flags");break end
                if floor(flags/2^bit)%2==1 then
                    local a,b=byte(r.bytes(2),1,2);local code=a*256+b;local distance,length=floor(code/16)+1,code%16+3
                    assert(distance<=#out and #out+length<=size,"invalid snapshot reference")
                    for _=1,length do out[#out+1]=out[#out-distance+1]end
                else out[#out+1]=r.bytes(1)end
            end
        end
        assert(r.pos==#raw+1,"trailing compressed data");return table.concat(out)
    end
    local function unpackDocument(raw,hasGeometry)
        local r=reader(raw);local d={schema=1,title=r.text(),width=r.var(),height=r.var(),camera={},background={color={}},filter={tint={}},models={}}
        for _,k in ipairs({"x","y","z","yaw","pitch","roll","fov"})do d.camera[k]=r.num()end
        for i=1,3 do d.background.color[i]=r.num()end;d.background.fileID=r.var()
        for i=1,3 do d.filter.tint[i]=r.num()end;d.filter.exposure=r.num();d.filter.desaturation=r.num()
        local count=r.var();assert(count<=E.SCENE_MODEL_LIMIT,"prototype limit");local prototypes={}
        for i=1,count do
            local kind=r.var();assert(kind<=1,"invalid source")
            local p={source={kind=kind==1 and "fileID" or "creatureDisplayID",id=r.var()},animation=r.var(),poseTime=r.num(),equipment={}}
            local n=r.var();assert(n<=19,"equipment limit")
            for j=1,n do p.equipment[j]={slot=r.var(),appearanceID=r.var(),secondaryAppearanceID=r.var(),illusionID=r.var()}end;prototypes[i]=p
        end
        count=r.var();assert(count<=E.SCENE_MODEL_LIMIT,"model limit")
        for i=1,count do
            local p=prototypes[r.var()];assert(p,"unknown prototype");local m=E.util.copy(p)
            local flags=r.var();assert(flags<=127,"invalid transform flags");local v={0,0,0,0,0,0,1}
            for j=1,7 do if floor(flags/2^(j-1))%2==1 then v[j]=r.num()end end
            m.id="photo_"..i;m.name="";m.position={x=v[1],y=v[2],z=v[3]};m.rotation={x=v[4],y=v[5],z=v[6]};m.scale=v[7];d.models[i]=m
        end
        if hasGeometry then d.geometry=E.JSON.decode(r.bytes(r.var()),E.SCENE_DATA_LIMIT)end
        assert(r.pos==#raw+1,"trailing snapshot data");return d
    end
    E.snapshotCodec={checksum=checksum}
    function E.snapshotCodec.decode(payload)
        local ok,document=G.pcall(function()
            assert(type(payload)=="string" and #payload<=E.SCENE_PAYLOAD_LIMIT,"snapshot size limit")
            local mode=payload:sub(1,3);assert(mode:match("^S[23][zr]$"),"unknown snapshot version")
            local decoded=unprint(payload:sub(4));local r=reader(decoded);local size=r.var();assert(size<=E.SCENE_DATA_LIMIT,"decoded snapshot limit")
            local sum=r.word();local body=decoded:sub(r.pos)
            local raw=mode:sub(3)=="z" and decompress(body,size) or body
            assert(#raw==size and checksum(raw)==sum,"snapshot checksum mismatch")
            return unpackDocument(raw,mode:sub(2,2)=="3")
        end)
        if not ok then return nil,tostring(document)end
        return E.validateSceneDocument(document)
    end
end
