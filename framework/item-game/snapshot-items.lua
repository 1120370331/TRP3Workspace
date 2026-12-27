-- Immutable scene data travels in the instance vars copied by native TRP3 trade.
return function(E,G)
    -- A bounded content fingerprint for accidental operation-ID reuse, not authentication.
    local function fingerprint(value)
        local a,b=1,7
        for i=1,#value do local byte=value:byte(i);a=(a*131+byte)%2147483647;b=(b*137+byte)%2147483629 end
        return #value..":"..string.format("%.0f:%.0f",a,b),string.format("%08x%08x",a,b)
    end
    function E.installSnapshotContext(ctx,s)
        local host,API=s.host,G.TRP3_API
        local isPhoto=host.item.id~=s.manifest.rootId
        ctx.snapshots={isViewer=isPhoto}
        local template
        local function readerDefinition()
            if template then return template end
            local root=API.extended.getClass(s.manifest.rootId)
            local doc=root and root.IN and root.IN.ig_snapshot_reader
            if not doc or not doc.PA or not doc.PA[1] then return nil,"独立截图查看器定义缺失，请重新导入工坊"end
            local ok,value=G.pcall(E.JSON.decode,doc.PA[1].TX,180000)
            if not ok or type(value)~="table" or type(value.rootId)~="string" or not value.rootId:match("^P%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x$") or type(value.definition)~="table"then return nil,"截图查看器定义损坏"end
            template=value;return template
        end
        local function registerReader(t)
            local old=API.extended.getClass(t.rootId)
            local db=G.TRP3_DB
            local exists=(API.extended.classExists and API.extended.classExists(t.rootId)) or (db and db.global and db.global[t.rootId]~=nil) or (old and not old.missing)
            if exists then
                if old.TY~="IT" or (old.BA and old.BA.ST) or E.JSON.encode(old.SC)~=E.JSON.encode(t.definition.SC) or E.JSON.encode(old.IN)~=E.JSON.encode(t.definition.IN)then return false,"独立截图定义 ID 冲突，已保留原定义"end
                return true
            end
            if not db or not db.my or not API.extended.registerObject or not API.security.computeSecurity then return false,"TRP3 对象数据库尚未就绪"end
            if db.my[t.rootId]then return false,"截图数据库存在未注册定义，已保留原数据"end
            local definition=E.util.copy(t.definition)
            local ok,why=G.pcall(function()
                -- This is the same persistent DB and registration path used by createItem.
                db.my[t.rootId]=definition
                API.security.computeSecurity(t.rootId,definition)
                API.extended.registerObject(t.rootId,definition,0)
            end)
            if not ok then
                if db.my[t.rootId]==definition then db.my[t.rootId]=nil end
                if db.global and db.global[t.rootId]==definition then db.global[t.rootId]=nil end
                return false,tostring(why)
            end
            return true
        end
        local function photoDefinition(t,payload,title)
            local _,key=fingerprint(t.readerHash..":"..payload)
            local id="S"..key;local definition=E.util.copy(t.definition)
            for _,wf in pairs(definition.SC)do for _,step in pairs(wf.ST)do for _,effect in ipairs(step.e or {})do
                if effect.id=="secure_macro" or effect.id=="script"then effect.args[1]=effect.args[1]:gsub(t.rootId,id)end
            end end end
            definition.BA.NA="三维截图 · "..title
            definition.IN={image={TY="DO",MD={MO="NO"},BA={NA="画面数据"},BT=true,PA={{TX=payload}},SC={},LI={},HA={}}}
            return {rootId=id,definition=definition}
        end
        function ctx.snapshots.read()
            if not isPhoto then return nil,"not_snapshot_item"end
            if host.read("IG_SCENE_V2")then return E.snapshotCodec.decode(host.read("IG_SCENE_V2"))end
            local raw=host.read("IG_SCENE_V1")
            if type(raw)~="string" or #raw>60000 then return nil,"截图数据缺失或过大"end
            local ok,d=G.pcall(E.JSON.decode,raw,60000)
            if not ok then return nil,"截图数据损坏"end
            return E.validateSceneDocument(d)
        end
        function ctx.snapshots.publish(id,document,operationId)
            local function fail(reason)return {status="failed",reason=reason}end
            if isPhoto or s.stopping or s.saving then return fail("session_busy")end
            local owned,reason=host.owned();if not owned then return fail(reason)end
            local def=s.content.items[id]
            if not def or def.viewer~="scene" or def.stack then return fail("invalid_snapshot_item")end
            if type(operationId)~="string" or #operationId<1 or #operationId>100 then return fail("invalid_operation_id")end
            local d,why=E.validateSceneDocument(document);if not d then return fail(why)end
            local canonical=E.JSON.encode(d)
            local signature=fingerprint(canonical)
            local op=s.operations[operationId]
            if op then
                if op.operation~="snapshot" or op.item~=id or (op.payload and op.payload~=canonical) or (not op.payload and op.signature~=signature) then return fail("operation_id_conflict")end
                return op.result or {status="unknown",reason="pending_operation_not_retried"}
            end
            if E.util.count(s.operations)>=128 then return fail("operation_journal_full")end
            local payload,storage=E.snapshotCodec.encode(d);if not payload then return fail(storage)end
            local t,templateError=readerDefinition();if not t then return fail(templateError)end
            t=photoDefinition(t,payload,d.title)
            local registered,registerError=registerReader(t);if not registered then return fail(registerError)end
            op={operation="snapshot",item=id,signature=signature,receipt=s.id..":"..operationId};s.operations[operationId]=op
            local saved,saveError=s.save("snapshot_pending")
            if not saved then s.operations[operationId]=nil;return fail(saveError)end
            local classID=t.rootId
            local called,code,count=G.pcall(API.inventory.addItem,nil,classID,{count=1,vars={IG_SCENE_RECEIPT=op.receipt}},false)
            local found=host.findItem(function(o)return o.id==classID and o.vars and o.vars.IG_SCENE_RECEIPT==op.receipt end)
            local result
            if found then result={status="complete",applied=1,classID=classID,storage=storage}
            elseif called and type(code)=="number" and code~=0 and (count or 0)==0 then result=fail("背包已满或容器不接受截图道具")
            else result={status="unknown",reason="发放结果不确定，请检查背包；不会自动重试"}end
            op.result=result
            s.perf.note("snapshot.publish",{classID=classID,status=result.status,storage=storage})
            if not s.save("snapshot_receipt")then op.result=nil;return {status="unknown",reason="道具可能已发放，但回执保存失败；请检查背包"}end
            return result
        end
    end
end
