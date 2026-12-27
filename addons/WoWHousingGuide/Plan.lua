local _, Guide = ...

local function integer(s, limit)
    local n = tonumber(s)
    if n and n >= 1 and n <= limit and n % 1 == 0 then return n end
end

function Guide.Budgets()
    local budgets = C_HousingDecor and C_HousingDecor.GetAllMaxPlacementBudgets
    local layout = C_HousingLayout and C_HousingLayout.GetRoomPlacementBudget
    local kind = Enum and Enum.HousingBudgetType
    if not budgets or not kind then return end
    local ok, inside, outside = pcall(budgets)
    if not ok or not inside or not outside then return end
    local room = inside[kind.RoomPlacement]
    if not room or room == 0 then
        if not layout then return end
        ok, room = pcall(layout)
        if not ok then return end
    end
    local a, b = inside[kind.DecorPlacement], outside[kind.DecorPlacement]
    if integer(a,99999999) and integer(b,99999999) and integer(room,99999999) then
        return ("WHB1;%d;%d;%d"):format(a,b,room)
    end
end

-- WHP1 contains only a bounded list of literal fields. No Lua deserialization.
function Guide.Parse(raw)
    if type(raw) ~= "string" or #raw > 2097152 then return nil end
    raw = raw:match("^%s*(.-)%s*$")
    if raw:sub(1, 5) ~= "WHP1;" or raw:find("[|%c]") then return nil end
    local steps, counts, order = {}, {}, {}
    for line in (raw:sub(6) .. ";"):gmatch("(.-);") do
        if #line > 1024 or #steps >= 4096 then return nil end
        local v = {}
        for field in (line .. ","):gmatch("(.-),") do
            if field == "" then return nil end
            v[#v+1] = field
        end
        if #v ~= 12 then return nil end
        local room, id = integer(v[1], 256), integer(v[2], 10000000)
        if not room or not id then return nil end
        for i = 3, 9 do
            local n = tonumber(v[i])
            if not n or n ~= n or math.abs(n) > 100000 then return nil end
            v[i] = n
        end
        if v[9] <= 0 or v[9] > 1000 then return nil end
        if not counts[id] then order[#order+1] = id end
        counts[id] = (counts[id] or 0) + 1
        steps[#steps+1] = {room=room, id=id, x=v[3], y=v[4], z=v[5], rx=v[6], ry=v[7],
            rz=v[8], scale=v[9], label=v[10], name=v[11], dyes=v[12]}
    end
    if #steps == 0 then return nil end
    return {steps=steps, counts=counts, order=order}
end

function Guide.Lookup(id)
    local get = C_HousingCatalog and C_HousingCatalog.GetCatalogEntryInfoByRecordID
    if type(get) ~= "function" then return end
    local kind = Enum and Enum.HousingCatalogEntryType and Enum.HousingCatalogEntryType.Decor or 1
    local ok, entry = pcall(get, kind, id)
    if not ok or not entry or entry.recordID ~= id then return end
    local stored, unclaimed = entry.totalNumStored, entry.remainingRedeemable
    if type(stored) == "number" and type(unclaimed) == "number" and stored >= 0 and unclaimed >= 0 then
        return entry, stored + unclaimed
    end
    return entry
end

-- Query only the distinct entries in this plan. A superseded scan cannot update the panel.
local generation = 0
function Guide.Scan(plan, finish)
    generation = generation + 1
    local ticket, index, result, missing = generation, 1, {"WHI1"}, 0
    local function batch()
        if ticket ~= generation then return end
        for i = index, math.min(index + 15, #plan.order) do
            local id = plan.order[i]
            local _, n = Guide.Lookup(id)
            if n then
                result[#result+1] = id .. "," .. n
                missing = missing + math.max(0, plan.counts[id] - n)
            end
        end
        index = index + 16
        if index <= #plan.order then
            C_Timer.After(0.05, batch)
        else
            finish(table.concat(result, ";"), missing, #plan.order - #result + 1)
        end
    end
    batch()
end
