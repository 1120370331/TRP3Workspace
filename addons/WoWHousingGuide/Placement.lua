-- The player confirms every position in the native editor. This queue only picks up decor.
local _, Guide = ...

local function call(api, ...)
    if type(api) == "function" then
        local ok, value = pcall(api, ...)
        if ok then return value end
    end
end

local function roomGUID()
    return call(C_HousingLayout and C_HousingLayout.GetRoomPlayerIsIn)
end

local function environment()
    local mode = Enum and Enum.HouseEditorMode and Enum.HouseEditorMode.BasicDecor
    if not mode or not C_HouseEditor or not C_HousingBasicMode or not C_HousingDecor
        or not C_HousingCatalog or not C_Housing then
        return "当前客户端缺少家宅接口。"
    end
    if call(InCombatLockdown) then return "请脱离战斗后重试。" end
    if call(IsControlKeyDown) then return "请松开 Ctrl，避免与 ADT 的同款连放冲突。" end
    if not call(C_HouseEditor.IsHouseEditorModeActive, mode) then
        return "请先进入家宅的基础装饰模式。"
    end
    if call(C_HousingDecor.IsPreviewState) ~= false then return "请退出家宅预览模式。" end
end

local function matchingDyes(slots, target)
    local wanted, total = {}, 0
    for channel, name in target:gmatch("(%d+)·([^ ]+)") do
        wanted[tonumber(channel)-1] = name
        total = total + 1
    end
    if total == 0 then return false end
    for _, slot in ipairs(slots or {}) do
        if slot.dyeColorID and slot.dyeColorID > 0 then
            if not slot.dyeColorName or wanted[slot.channel] ~= slot.dyeColorName then return false end
            total = total - 1
        end
    end
    return total == 0
end

local function variantFor(step, entry)
    local kind = Enum.HousingCatalogEntryType.Decor
    local base = {entryType=kind, recordID=step.id, variantIdentifier=0}
    local variants = call(C_HousingCatalog.GetAllVariantInfosForEntry, {entryType=kind,recordID=step.id})
    local undyed = call(C_HousingCatalog.GetCatalogEntryVariantInfo, base)
    local available = entry.remainingRedeemable > 0 or (undyed and (undyed.numStored or 0) > 0)
    for _, variant in ipairs(variants or {}) do
        local id = variant.entryVariantID
        if id and id.recordID == step.id and id.entryType == kind and (variant.numStored or 0) > 0 then
            if id.variantIdentifier == 0 then
                available = true
            elseif matchingDyes(variant.dyeSlots,step.dyes) then
                return id, false
            end
        end
    end
    if available then return base, step.dyes ~= "-" end
    return nil
end

local function prepare(step)
    local reason = environment()
    if reason then return nil, reason end
    local basic, decor = C_HousingBasicMode, C_HousingDecor
    if call(basic.IsPlacingNewDecor) ~= false or call(basic.IsDecorSelected)
        or call(basic.IsHouseExteriorSelected) then
        return nil, "已有编辑操作，请先放下或按 Esc 取消。"
    end
    local entry, stock = Guide.Lookup(step.id)
    if not entry or not stock then return nil, "目录未就绪，请打开家宅目录后再试。" end
    if stock <= 0 then return nil, "库存不足，可补货或按下一件跳过。" end
    local inside = call(C_Housing.IsInsideHouse)
    if inside == nil or (inside and not entry.isAllowedIndoors)
        or (not inside and not entry.isAllowedOutdoors) then
        return nil, "当前区域无法使用这件家具。"
    end
    if (step.label:match("^室外 ") and inside) or (step.label:match("^%-?%d+F ") and not inside) then
        return nil, "室内外区域与蓝图不符，请前往目标区域。"
    end
    local used, limit = call(decor.GetSpentPlacementBudget), call(decor.GetMaxPlacementBudget)
    local capped = call(decor.HasMaxPlacementBudget)
    if not used or not limit or capped == nil or not entry.placementCost then
        return nil, "无法核对当前家宅预算。"
    end
    if capped and used + entry.placementCost > limit then return nil, "本件超出剩余预算。" end
    local id, fallback = variantFor(step,entry)
    if not id then return nil, "未找到对应库存变体，请手动核对染色。" end
    return id, fallback and "原色家具，需另行染色。" or ""
end

function Guide.NewPlacement(notify)
    local self = {active=false}
    local plan, index, serial, continuous, rotate, room, inside, awaiting, seen
    serial = 0

    function self:Stop(message, finished)
        serial = serial + 1
        self.active, awaiting = false, false
        if message then notify(index, message, false, finished) end
    end

    local function later(seconds, action)
        local ticket = serial
        C_Timer.After(seconds, function()
            if self.active and serial == ticket then action() end
        end)
    end

    local function sameRoom()
        return (not room or roomGUID() == room) and C_Housing and call(C_Housing.IsInsideHouse) == inside
    end

    local function take()
        if not sameRoom() then self:Stop("位置已切换，请在目标房间重新启动。"); return end
        local step = plan.steps[index]
        local id, message = prepare(step)
        if not id then self:Stop(message); return end
        local mode = C_HousingBasicMode
        awaiting = true
        local ticket = serial
        local ok, result = pcall(mode.StartPlacingNewDecor, id)
        if ticket ~= serial then return end
        if not ok or result == false then self:Stop("游戏未允许拿取，请手动选择本件。"); return end
        notify(index,"点击游戏场景确认位置。"..message,true)
        later(.22, function()
            if not call(mode.IsPlacingNewDecor) then self:Stop("未进入拿取状态，当前步骤已保留。"); return end
            local selected = call(mode.GetSelectedDecorInfo)
            if selected and selected.decorID ~= step.id then self:Stop("已切换家具，进度未变。"); return end
            if rotate and math.abs(step.rz) > .001 then
                if not selected or not pcall(mode.RotateDecor, step.rz) then
                    notify(index,"未应用相对转角，请手动旋转。",true)
                else
                    notify(index,"已请求相对转向，请核对朝向并点击放置。"..message,true)
                end
            end
        end)
    end

    function self:Start(data, at, batch, turn)
        if self.active or not data or not data.steps[at] then return end
        plan, index, continuous, rotate, seen = data, at, batch, turn, {}
        local reason = environment()
        if reason then self:Stop(reason); return end
        room, inside = roomGUID(), call(C_Housing.IsInsideHouse)
        self.active = true
        serial = serial + 1
        notify(index,"正在从储藏中拿取…",true)
        later(.06,take)
    end

    function self:Event(event, ...)
        if not self.active then return end
        if event == "HOUSE_EDITOR_MODE_CHANGED" or event == "PLAYER_LEAVING_WORLD"
            or event == "PLAYER_REGEN_DISABLED" then
            self:Stop("编辑状态改变，已暂停。")
        elseif event == "HOUSING_DECOR_PLACE_FAILURE" then
            self:Stop("游戏未确认放置，请检查后重试。")
        elseif event == "HOUSING_BASIC_MODE_SELECTED_TARGET_CHANGED" then
            local selected, _, preview = ...
            if preview then self:Stop("进入预览，已暂停。")
            elseif awaiting and not selected then
                -- Deselection may arrive just before a real success event.
                later(.25,function()
                    if not call(C_HousingBasicMode.IsPlacingNewDecor) then self:Stop("拿取已取消。") end
                end)
            end
        elseif event == "HOUSING_DECOR_PLACE_SUCCESS" and awaiting then
            local guid, _, isNew, preview = ...
            if not isNew or preview or not guid or seen[guid] then return end
            local step = plan.steps[index]
            local info = call(C_HousingDecor.GetDecorInstanceInfoForGUID, guid)
            if not info or info.decorID ~= step.id or not sameRoom() then
                self:Stop("放置对象或房间无法核对，请手动检查当前步。")
                return
            end
            seen[guid] = true
            awaiting = false
            serial = serial + 1
            if index == #plan.steps then self:Stop("已放置最后一件。",true); return end
            index = index + 1
            if not continuous then self:Stop("已放置，已切到下一件。"); return end
            if step.room ~= plan.steps[index].room then self:Stop("进入下一房间后请重新启动。"); return end
            if call(IsControlKeyDown) then self:Stop("检测到 Ctrl，已暂停以免与 ADT 冲突。"); return end
            notify(index,"已确认，准备拿取下一件…",true)
            later(.15,take)
        end
    end
    return self
end
