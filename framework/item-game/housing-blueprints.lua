-- Read-only bridge: never imports, places, deletes or exports native housing.
return function(E,G)
    local function integer(v,lo,hi)return E.util.finite(v) and v==math.floor(v) and v>=lo and v<=hi end
    local function name(v)
        local s=type(v)=="string" and v:sub(1,256):gsub("[%z\1-\31|]"," ") or "未命名条目"
        if #s>76 then s=s:sub(1,76):gsub("[\128-\191]+$",""):gsub("[\194-\244]$","").."…"end
        return s
    end
    local function array(v,limit)
        assert(type(v)=="table" and #v<=limit,"invalid_list")
        local count=0
        for k in pairs(v)do count=count+1;assert(count<=limit and integer(k,1,#v),"invalid_list")end
        assert(count==#v,"invalid_list");return v
    end
    function E.newHousingBlueprints(session)
        local self={};local frame,listener,closed,code,deadline,queue,head,tail,nextTick,lastRequest
        local state={phase="idle",message="输入家宅蓝图分享码，读取家具清单。",entries={}}
        local labels={[1]="房屋",[2]="房间",[3]="装饰",[4]="染料",[5]="配件",[6]="其他"}
        local function notify()
            if listener and not closed and not session.stopping then session.safe("housing_blueprint",listener,E.util.copy(state))end
        end
        local function stopWork()deadline=nil;queue=nil;if frame then frame:SetScript("OnUpdate",nil)end end
        local function fail(reason,message)
            stopWork();code=nil;state={phase="failed",reason=reason,message=message,entries={}};notify()
            session.perf.note("housing_blueprint.failed",{reason=reason})
        end
        function self.snapshot()return E.util.copy(state)end
        function self.onChange(fn)listener=fn end
        function self.available()
            local api=G.C_HousingBlueprint
            if not api or type(api.RequestBlueprintContents)~="function" or type(api.IsShareCodeValid)~="function"then return false,"当前客户端没有家宅蓝图查询接口。"end
            if api.GetFeatureAvailability then
                local ok,value=G.pcall(api.GetFeatureAvailability)
                local success=G.Enum and G.Enum.HousingResult and G.Enum.HousingResult.Success or 0
                if not ok or value~=success then return false,"家宅蓝图功能当前不可用，请在支持该功能的客户端重试。"end
            end
            return true
        end
        local function parse(info)
            assert(type(info)=="table","invalid_contents")
            local out={phase="resolving",message="清单已收到，正在查询可预览模型。",entries={},decorQuantity=0,missingDecor=0,previewable=0,budgets={}}
            for _,group in ipairs(array(info.contentGroups,32))do
                assert(type(group)=="table" and integer(group.contentType,0,255),"invalid_group")
                for _,entry in ipairs(array(group.entries,4096))do
                    assert(#out.entries<4096 and type(entry)=="table","entry_limit")
                    assert(integer(entry.recordID,1,2147483647) and integer(entry.total,0,100000) and integer(entry.numMissing or 0,0,100000),"invalid_entry")
                    local kind=entry.contentType or group.contentType;assert(kind==group.contentType,"invalid_type")
                    local row={recordID=entry.recordID,kind=kind,kindName=labels[kind] or "其他",name=name(entry.name),quantity=entry.total,missing=entry.numMissing or 0,invalid=entry.invalid==true}
                    row.reason=entry.total==0 and "此条目数量为零" or kind==3 and "模型目录待查询" or "此类条目暂不支持预览"
                    out.entries[#out.entries+1]=row
                    if kind==3 then out.decorQuantity=out.decorQuantity+row.quantity;out.missingDecor=out.missingDecor+row.missing end
                end
            end
            if type(info.budgetInfo)=="table"then
                for _,scope in ipairs({"interiorBudgets","exteriorBudgets"})do
                    local budgets=info.budgetInfo[scope]
                    if type(budgets)=="table"then
                        local seen=0
                        for key,b in pairs(budgets)do
                            seen=seen+1;assert(seen<=16,"budget_limit")
                            local kind=type(b)=="table" and (b.budgetType or key)
                            if integer(kind,0,255) and E.util.finite(b.cost) and b.cost>=0 then
                                out.budgets[#out.budgets+1]={scope=scope,kind=kind,cost=b.cost,max=E.util.finite(b.max) and b.max or nil}
                            end
                        end
                    end
                end
            end
            out.unmetFlags=integer(info.unmetRequirementFlags,0,2147483647) and info.unmetRequirementFlags or nil
            return out
        end
        local function ready()
            stopWork();code=nil;state.phase="ready";state.message="已读取清单；原始位置、旋转和缩放未提供。";notify()
            session.perf.note("housing_blueprint.ready",{entries=#state.entries,decorQuantity=state.decorQuantity,previewable=state.previewable})
        end
        local function update()
            if closed or session.stopping then stopWork();return end
            local now=session.host.now()
            if deadline and now>=deadline then
                if state.phase=="requesting"then fail("timeout","蓝图查询超时；请检查分享码、网络或其他家宅插件的查询，再重试。")
                else
                    for _,row in ipairs(state.entries)do if row.reason=="模型目录待查询"then row.reason="模型目录查询超时"end end;ready()
                end
                return
            end
            if state.phase~="resolving" or now<(nextTick or 0)then return end;nextTick=now+.05
            local catalog=G.C_HousingCatalog;local decor=G.Enum and G.Enum.HousingCatalogEntryType and G.Enum.HousingCatalogEntryType.Decor or 1
            for i=1,16 do
                if head>tail then ready();return end
                local job=queue[head];queue[head]=nil;head=head+1
                local row=job.row
                if now<(job.at or 0)then tail=tail+1;queue[tail]=job
                elseif not catalog or type(catalog.GetCatalogEntryInfoByRecordID)~="function"then row.reason="当前客户端没有家宅模型目录接口"
                else
                    local ok,info=G.pcall(catalog.GetCatalogEntryInfoByRecordID,decor,row.recordID)
                    if not ok then row.reason="模型目录查询失败"
                    elseif info==nil then
                        job.at=now+.5;job.attempts=(job.attempts or 0)+1
                        if job.attempts<3 then tail=tail+1;queue[tail]=job else row.reason="模型目录未就绪或条目不存在"end
                    elseif type(info)~="table"then row.reason="模型目录返回格式不支持"
                    elseif info.recordID and info.recordID~=row.recordID then row.reason="模型目录条目不匹配"
                    elseif integer(info.asset,1,2147483647)then
                        row.source={kind="fileID",id=info.asset};row.reason=nil;state.previewable=state.previewable+1
                    else row.reason="此条目没有可用的界面预览模型"end
                end
            end
            if head>tail then ready()end
        end
        local function receive(_,event,payload,result)
            if closed or session.stopping or state.phase~="requesting"then return end
            if event=="HOUSING_BLUEPRINT_CONTENTS_FAILURE"then
                if payload==code then fail("server_failure","蓝图读取失败（"..tostring(type(result)=="number" and result or "未知").."）；分享码可能失效或不适用于当前区域。")end
            elseif event=="HOUSING_BLUEPRINT_CONTENTS_RECEIVED" and type(payload)=="table" and payload.shareCode==code then
                local ok,value=G.pcall(parse,payload)
                if not ok then fail("invalid_contents","蓝图清单格式异常或超过 4096 条限制，未导入任何物体。");return end
                state=value;queue={};head=1;tail=0;nextTick=0;deadline=session.host.now()+45
                for _,row in ipairs(state.entries)do if row.kind==3 and row.quantity>0 then tail=tail+1;queue[tail]={row=row}end end
                notify();if tail==0 then ready()end
            end
        end
        function self.request(raw)
            if closed or session.stopping then return false,"会话已关闭。"end
            if state.phase=="requesting" or state.phase=="resolving"then return false,"查询进行中，请等待或取消。"end
            local supported,why=self.available();if not supported then fail("unavailable",why);return false,why end
            if type(raw)~="string" or #raw>1024 then return false,"分享码过长或无效。"end
            local input=raw:match("^%s*(.-)%s*$");local api=G.C_HousingBlueprint
            if api.UpdateBlueprintStringFromInput then
                local ok,normalized=G.pcall(api.UpdateBlueprintStringFromInput,input)
                if not ok then return false,"无法读取分享码，请粘贴原生蓝图分享码。"end
                if type(normalized)=="string"then input=normalized end
            end
            if #input==0 or #input>128 or input:find("[%z\1-\32|]")then return false,"请粘贴完整的家宅蓝图分享码。"end
            local ok,valid=G.pcall(api.IsShareCodeValid,input)
            if not ok or valid~=true then return false,"客户端未识别此蓝图码；请检查复制是否完整。"end
            local now=session.host.now();if lastRequest and now-lastRequest<1 then return false,"请稍候一秒再查询。"end
            if not frame then
                frame=G.CreateFrame("Frame");frame:SetScript("OnEvent",receive)
                local registered=G.pcall(function()frame:RegisterEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED");frame:RegisterEvent("HOUSING_BLUEPRINT_CONTENTS_FAILURE")end)
                if not registered then frame:UnregisterAllEvents();frame:SetScript("OnEvent",nil);frame:Hide();frame=nil;fail("unsupported_events","客户端不支持蓝图查询事件。");return false,state.message end
            end
            lastRequest=now;code=input;deadline=now+20;state={phase="requesting",message="正在向客户端查询蓝图清单…",entries={}}
            frame:SetScript("OnUpdate",update);notify()
            local called,accepted=G.pcall(api.RequestBlueprintContents,input)
            if not called or accepted==false then fail("request_failed","客户端未能发起蓝图查询，请稍后重试。");return false,state.message end
            return true
        end
        function self.cancel()
            stopWork();code=nil;state={phase="idle",message="查询已取消，未改变场景。",entries={}};notify()
        end
        session.scope.add(function()
            closed=true;listener=nil;code=nil;stopWork()
            if frame then frame:UnregisterAllEvents();frame:SetScript("OnEvent",nil);frame:Hide()end
        end)
        return self
    end
    function E.installHousingBlueprintContext(ctx,session)
        session.housingBlueprints=E.newHousingBlueprints(session);ctx.housingBlueprints=session.housingBlueprints
    end
end
