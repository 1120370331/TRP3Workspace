-- WHN1 uses decor record IDs. "goal" is the whole design target, not the shortfall.
-- Explicit ADT snapshots carry planned counts only. They never write to ADT.
local _, Guide = ...

local function valid(n)
    return type(n) == "number" and n > 0 and n <= 99999999 and n%1 == 0
end

function Guide.ParseNavigation(raw)
    if type(raw) ~= "string" or #raw > 131072 then return nil end
    raw = raw:match("^%s*(.-)%s*$")
    if raw:sub(1,5) ~= "WHN1;" then return nil end
    local items, seen = {}, {}
    for part in (raw:sub(6)..";"):gmatch("(.-);") do
        local key, qty, missing = part:match("^(%d+),(%d+),([%d?]+)$")
        local id, goal, short = tonumber(key), tonumber(qty), tonumber(missing)
        if #items >= 4096 or not valid(id) or seen[id] or not valid(goal)
            or (missing ~= "?" and (not valid(short) or short > goal)) then return nil end
        items[#items+1] = {id=id, goal=goal, short=short}
        seen[id] = true
    end
    if #items > 0 then return items end
end

function Guide.NavigationFromADT()
    local list = ADT_DB and ADT_DB.ExtraClipboard
    if type(list) ~= "table" or #list == 0 or #list > 4096 then return nil end
    local items, byID = {}, {}
    for _, entry in ipairs(list) do
        if type(entry) ~= "table" then return nil end
        local id, amount = entry.decorID, entry.count or 1
        if not valid(id) or not valid(amount) then return nil end
        if not byID[id] then
            byID[id] = {id=id, planned=0}
            items[#items+1] = byID[id]
        end
        local row = byID[id]
        row.planned = row.planned + amount
        if not valid(row.planned) then return nil end
    end
    return items
end

function Guide.NavigationFromPlan()
    local plan = Guide.activeGuide or (WoWHousingGuideDB and Guide.Parse(WoWHousingGuideDB.text))
    if not plan then return nil end
    local items = {}
    for _, id in ipairs(plan.order) do
        items[#items+1] = {id=id, goal=plan.counts[id]}
    end
    return items
end

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

local function coordinate(n)
    return type(n) == "number" and n >= 0 and n <= 1
end

-- Query a route on the player's current map before looking for a remote destination.
local function waypoint(kind, id)
    local api, result = C_ContentTracking, Enum.ContentTrackingResult
    local function forMap(map)
        if not valid(map) then return end
        local status, info = call(api.GetNextWaypointForTrackable, kind, id, map)
        if status == result.Success and info and info.trackableID == id and info.trackableType == kind
            and coordinate(info.x) and coordinate(info.y) and (info.x > 0 or info.y > 0) then
            return {map=map, x=info.x, y=info.y, text=info.waypointText}
        end
    end
    local here = call(C_Map and C_Map.GetBestMapForUnit, "player")
    local point = forMap(here)
    if point then return point end
    local status, best = call(api.GetBestMapForTrackable, kind, id)
    if status == result.Success and best ~= here then return forMap(best) end
end

function Guide.NewNavigation(report)
    local nav = {}
    local owner = "WoWHousingGuide"
    local serial, target, arrow = 0
    local function removeArrow()
        if arrow and TomTom and arrow.from == owner then
            call(TomTom.RemoveWaypoint, TomTom, arrow)
        end
        arrow = nil
    end

    function nav:Stop()
        serial = serial + 1
        removeArrow()
        local old = target
        target, self.map = nil, nil
        if not old then return end
        local kind, id = call(C_SuperTrack and C_SuperTrack.GetSuperTrackedContent)
        if old.focus and kind == old.kind and id == old.id then
            call(C_SuperTrack.ClearSuperTrackedContent)
        end
        if old.owned and C_ContentTracking and call(C_ContentTracking.IsTracking,old.kind,old.id) then
            call(C_ContentTracking.StopTracking,old.kind,old.id,Enum.ContentTrackingStopType.Manual)
        end
    end

    local function resolve(ticket, attempt)
        if ticket ~= serial or not target then return end
        local kind, id = target.kind, target.id
        local api = C_ContentTracking
        local tracked = call(api.IsTracking,kind,id)
        if tracked then
            local objective, objectiveID = call(api.GetCurrentTrackingTarget,kind,id)
            local hint = objective and call(api.GetObjectiveText,objective,objectiveID,false)
            local point = waypoint(kind,id)
            if point then
                nav.map = point.map
                local info = call(C_Map and C_Map.GetMapInfo,point.map)
                local mapName = info and info.name or ("地图 #"..point.map)
                if target.tomtom and TomTom and TomTom.AddWaypoint then
                    local uid = call(TomTom.AddWaypoint,TomTom,point.map,point.x,point.y,{
                        title="家宅手记 · "..target.name.." #"..id, from=owner, persistent=false,
                        crazy=true, silent=true, world=true, minimap=true
                    })
                    if type(uid)=="table" and uid.from==owner then arrow=uid end
                end
                local provider = arrow and "TomTom" or "游戏追踪"
                local description = (point.text and point.text~="" and point.text) or hint or ""
                report(("%s · %s  %.2f / %.2f\n%s"):format(provider,mapName,point.x*100,point.y*100,description))
                return
            end
            if attempt >= 5 then
                report("已开启游戏追踪，暂时没有地图坐标。\n"..(hint or "请查看下方获取途径。"))
                return
            end
        end
        if attempt < 5 then
            C_Timer.After(.15*attempt,function() resolve(ticket,attempt+1) end)
        else
            report("尚未收到游戏追踪结果，请稍后重试。")
        end
    end

    function nav:Start(id, name, tomtom)
        self:Stop()
        local api = C_ContentTracking
        local kind = Enum and Enum.ContentTrackingType and Enum.ContentTrackingType.Decor
        if not valid(id) or not api or not kind or not Enum.ContentTrackingResult
            or call(api.GetCollectableSourceTrackingEnabled)==false then
            report("当前客户端未启用收藏追踪。")
            return
        end
        local tracked = call(api.IsTracking,kind,id)
        if tracked == nil or not tracked and not call(api.IsTrackable,kind,id) then
            report("游戏暂不支持追踪这件家具，请查看获取途径。")
            return
        end
        if not tracked then
            local ok, err = pcall(api.StartTracking,kind,id)
            if not ok or err ~= nil then
                local full = ok and Enum.ContentTrackingError and err==Enum.ContentTrackingError.MaxTracked
                report(full and "收藏追踪已满，请先取消一项再重试。" or "无法开启追踪，请查看获取途径。")
                return
            end
        end
        local prevType, prevID = call(C_SuperTrack and C_SuperTrack.GetSuperTrackedContent)
        target = {kind=kind, id=id, name=name, tomtom=tomtom, owned=not tracked,
                  focus=(prevType~=kind or prevID~=id)}
        if C_SuperTrack then call(C_SuperTrack.SetSuperTrackedContent,kind,id) end
        report("正在查询下一导航点…")
        resolve(serial,1)
    end

    function nav:Event(event,kind,id,tracked)
        if not target then return end
        if event=="CONTENT_TRACKING_UPDATE" then
            if kind==target.kind and id==target.id and tracked==false then
                target.owned=false
                self:Stop()
                report("游戏已结束本件追踪。")
            end
        elseif event=="ZONE_CHANGED_NEW_AREA" or event=="PLAYER_ENTERING_WORLD" then
            serial=serial+1
            local ticket=serial
            self.map=nil
            removeArrow()
            C_Timer.After(.4,function()resolve(ticket,1)end)
        end
    end
    return nav
end
