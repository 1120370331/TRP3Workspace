-- Nameplate Model Clone (prototype 0.1.0)
--
-- Hypothesis under test: the client already knows where a nameplated unit is
-- on screen. Instead of reconstructing that position from camera/world data,
-- create a PlayerModel for the unit and parent it to the nameplate. The client
-- then moves the child frame together with the plate; this addon only controls
-- the model, its size, anchor offset and animation.
--
-- This is deliberately a probe, not a finished visual replacement. See
-- README.md for the test matrix and NAMEPLATE-MODEL-CLONE.md for the API
-- constraints (secret unit identity, protected nameplate anchors, ...).

local ADDON_NAME = ... or "NameplateModelClone"
local VERSION = "0.1.0"

local type, pcall, tostring, tonumber = type, pcall, tostring, tonumber
local pairs, ipairs = pairs, ipairs
local math_floor, math_max = math.floor, math.max
local string_format, string_lower, string_match = string.format, string.lower, string.match
local table_insert, table_remove, table_concat = table.insert, table.remove, table.concat
local GetTime = GetTime

local function isSecret(value)
    if type(issecretvalue) ~= "function" then return false end
    local ok, result = pcall(issecretvalue, value)
    return ok and result == true or false
end

-- Wrap every frame/model call. Besides ordinary Lua errors this catches the
-- "secret value" failures that appear when a unit identity is protected.
local function safeCall(fn, ...)
    if type(fn) ~= "function" then return false, "missing function" end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if not ok then return false, tostring(a) end
    if isSecret(a) or isSecret(b) or isSecret(c) or isSecret(d) or isSecret(e) then
        return false, "secret value"
    end
    return true, a, b, c, d, e
end

local function msg(text)
    text = "|cff66ccff[NMC]|r " .. tostring(text)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text)
    else
        print(text)
    end
end

local function after(seconds, fn)
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(seconds, fn)
    else
        fn()
    end
end

local function clampNumber(value, low, high, fallback)
    value = tonumber(value)
    if not value or value ~= value then return fallback end
    if value < low then return low end
    if value > high then return high end
    return value
end

local function clampInteger(value, low, high, fallback)
    return math_floor(clampNumber(value, low, high, fallback) + 0.5)
end

-- "above"  : a small model floating above the nameplate (safest to see).
-- "body"   : the frame starts at the nameplate top and extends down over the
--            NPC. This is the experimental pixel-overlay mode.
-- "follow" : the model is a normal UIParent child and its position is copied
--            from plate:GetCenter() every 0.1s. Fallback if parenting fails.
local MODE_ORDER = { "above", "body", "follow" }
local MODE_PRESETS = {
    above  = { width = 100, height = 130, offsetX = 0, offsetY = 8 },
    body   = { width = 150, height = 230, offsetX = 0, offsetY = -6 },
    follow = { width = 150, height = 230, offsetX = 0, offsetY = -40 },
}
local MODE_LABELS = { above = "上方悬浮", body = "覆盖身体", follow = "屏幕跟随" }

local DEFAULTS = {
    -- Opt-in: installing a visual experiment should not immediately draw
    -- models over every NPC.
    enabled = false,
    mode = "above",
    width = MODE_PRESETS.above.width,
    height = MODE_PRESETS.above.height,
    offsetX = MODE_PRESETS.above.offsetX,
    offsetY = MODE_PRESETS.above.offsetY,
    scale = 1.0,
    yaw = 0,
    alpha = 1.0,
    animation = 0,
    paused = false,
    cameraDistance = 2.6,
    camScale = 1.0,
    maxClones = 12,
    includePlayers = false,
    includeDead = false,
    instances = false,
    combat = false,
}

local db
local state = {
    initialized = false,
    enabled = false,
    canModel = false,
    modelError = nil,
    testModel = nil,
    poolRoot = nil,
    pool = {},
    trash = {},
    clones = {},    -- [plate frame] = clone
    byUnit = {},    -- [unit token] = clone
    failed = {},    -- [unit token] = retry timestamp
    count = 0,
    queue = {},
    queued = {},
    errors = 0,
    lastError = nil,
    created = 0,
    removed = 0,
    skipped = 0,
    plateCount = 0,
    capped = false,
    warned = false,
    inCombat = false,
    inInstance = false,
    instanceType = "none",
    acc = 0,
    nextScan = 0,
    nextPanel = 0,
    panel = nil,
    probe = nil,
    probeRoot = nil,
    probeModel = nil,
    clipWarning = false,
    followRestricted = false,
}

-- Forward declarations for mutually recursive helpers. These must be in scope
-- before the driver closure is created, otherwise that closure would resolve
-- the names as globals.
local ensureDB, fullScan, processQueue, updateFollow, updatePanel
local rebuild, start, stop, refreshVisuals, setMode, cycleMode, resetConfig
local destroyProbe, toggleProbe, buildPanel, togglePanel, printStatus, printHelp
local statusLines, installSlash, initialize, handleSlash

local driver = CreateFrame("Frame", nil, UIParent)
driver:SetSize(1, 1)
driver:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
driver:SetScript("OnUpdate", function(_, elapsed)
    local ok, err = pcall(function()
        if not state.enabled or not db or not db.enabled then return end
        state.acc = state.acc + (elapsed or 0)
        if state.acc < 0.1 then return end
        state.acc = 0
        if #state.queue > 0 then processQueue() end
        local follow = false
        for _, clone in pairs(state.clones) do
            if clone.follow or db.mode == "follow" then follow = true; break end
        end
        if follow then updateFollow() end
        if GetTime() >= state.nextScan then
            state.nextScan = GetTime() + 10
            fullScan("periodic")
        end
        if state.panel and state.panel:IsShown() and GetTime() >= state.nextPanel then
            state.nextPanel = GetTime() + 0.5
            updatePanel()
        end
    end)
    if not ok then
        state.errors = state.errors + 1
        state.lastError = tostring(err)
    end
end)
driver:Hide()

local eventFrame = CreateFrame("Frame")

local function boolCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if not ok or type(value) ~= "boolean" or isSecret(value) then return nil end
    return value
end

local function updateInstance()
    if type(IsInInstance) ~= "function" then
        state.inInstance, state.instanceType = false, "unknown"
        return
    end
    local ok, inInstance, instanceType = pcall(IsInInstance)
    if not ok or isSecret(inInstance) or isSecret(instanceType) then
        state.inInstance, state.instanceType = false, "unknown"
        return
    end
    state.inInstance = inInstance == true
    state.instanceType = type(instanceType) == "string" and instanceType or "none"
end

local function updateCombat()
    if type(InCombatLockdown) ~= "function" then
        state.inCombat = false
        return
    end
    local ok, value = pcall(InCombatLockdown)
    state.inCombat = ok and not isSecret(value) and value == true or false
end

local function plateUnit(plate)
    if not plate then return nil end
    -- 12.x exposes unitToken on NamePlateFrame; older clients/addons used
    -- namePlateUnitToken, and some wrappers expose unit. Try all three.
    for _, field in ipairs({ "unitToken", "namePlateUnitToken", "unit" }) do
        local ok, unit = pcall(function() return plate[field] end)
        if ok and type(unit) == "string" and not isSecret(unit) then return unit end
    end
    return nil
end

local function hasPlateLookup()
    return type(C_NamePlate) == "table" and type(C_NamePlate.GetNamePlateForUnit) == "function"
end

local function getPlateForUnit(unit)
    if not hasPlateLookup() then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or isSecret(plate) or not plate then return nil end
    return plate
end

local function plateShown(plate)
    if not plate then return false end
    local ok, shown = pcall(function() return plate:IsShown() end)
    if not ok or isSecret(shown) then return false end
    return shown == true
end

local function eligible(unit, plate)
    if not unit or not plate then return false end
    if state.inCombat and not db.combat then return false end
    if not db.instances and state.inInstance then return false end
    if unit == "player" then return false end

    local same = boolCall(UnitIsUnit, unit, "player")
    if same ~= false then return false end -- true = self, nil = secret/unreadable

    local exists = boolCall(UnitExists, unit)
    if exists ~= true then return false end

    local isPlayer = boolCall(UnitIsPlayer, unit)
    if isPlayer == nil then return false end
    if isPlayer and not db.includePlayers then return false end

    local dead = boolCall(UnitIsDeadOrGhost, unit)
    if dead == nil then return false end
    if dead and not db.includeDead then return false end

    -- A nameplate already means the client currently considers the unit
    -- visible enough to draw a plate. UnitIsVisible is intentionally not
    -- required: it can be false for nameplated units behind geometry, and
    -- would silently drop candidates.
    return true
end

local function clearQueue()
    state.queue = {}
    state.queued = {}
end

local function releaseModel(model)
    if not model then return end
    pcall(model.Hide, model)
    safeCall(model.ClearModel, model)
    pcall(model.ClearAllPoints, model)
    pcall(model.SetScript, model, "OnUpdate", nil)
    local ok = pcall(model.SetParent, model, state.poolRoot)
    if ok and #state.pool < 48 then
        table_insert(state.pool, model)
    else
        pcall(model.Hide, model)
        if #state.trash < 64 then table_insert(state.trash, model) end
    end
end

local function destroyClone(clone)
    if not clone then return end
    local registered = state.clones[clone.plate] == clone
    if registered then
        state.clones[clone.plate] = nil
        state.count = math_max(0, state.count - 1)
    end
    if state.byUnit[clone.unit] == clone then state.byUnit[clone.unit] = nil end
    if clone.frame then
        releaseModel(clone.frame)
        clone.frame = nil
    end
    state.removed = state.removed + 1
end

local function destroyAll()
    local list = {}
    for _, clone in pairs(state.clones) do list[#list + 1] = clone end
    for i = 1, #list do destroyClone(list[i]) end
    state.clones = {}
    state.byUnit = {}
    state.count = 0
end

local function hideAll()
    for _, clone in pairs(state.clones) do
        if clone.frame then safeCall(clone.frame.Hide, clone.frame) end
    end
end

local function cleanupTrash()
    for i = #state.trash, 1, -1 do
        local model = state.trash[i]
        state.trash[i] = nil
        if model then
            local ok = pcall(model.SetParent, model, state.poolRoot)
            if ok and #state.pool < 48 then table_insert(state.pool, model) end
        end
    end
end

local function setModelAlpha(model, alpha)
    if type(model.SetModelAlpha) == "function" then
        safeCall(model.SetModelAlpha, model, alpha)
    elseif type(model.SetAlpha) == "function" then
        safeCall(model.SetAlpha, model, alpha)
    end
end

-- Apply the settings that PlayerModel exposes. Every call is optional so a
-- client that removed one of the legacy methods does not break the probe.
local function configureModel(model)
    if not model then return end
    safeCall(model.ClearFog, model)
    safeCall(model.SetModelScale, model, db.scale)
    safeCall(model.SetPortraitZoom, model, 0)
    if type(model.SetCameraDistance) == "function" then
        safeCall(model.SetCameraDistance, model, db.cameraDistance)
    end
    if type(model.SetCamDistanceScale) == "function" then
        safeCall(model.SetCamDistanceScale, model, db.camScale)
    end
    if type(model.SetRotation) == "function" then
        safeCall(model.SetRotation, model, math.rad(db.yaw))
    elseif type(model.SetFacing) == "function" then
        safeCall(model.SetFacing, model, math.rad(db.yaw))
    end
    if type(model.UseModelCenterToTransform) == "function" then
        safeCall(model.UseModelCenterToTransform, model, true)
    end
    setModelAlpha(model, db.alpha)
    safeCall(model.SetAnimation, model, db.animation or 0)
    safeCall(model.SetPaused, model, db.paused and true or false)
    safeCall(model.RefreshCamera, model)
end

local function applyAnchor(clone)
    local model, plate = clone.frame, clone.plate
    if not model or not plate then return end
    safeCall(model.ClearAllPoints, model)
    if clone.follow or db.mode == "follow" then
        local ok = pcall(model.SetPoint, model, "CENTER", UIParent, "BOTTOMLEFT", 0, 0)
        clone.follow = true
        if not ok then safeCall(model.Hide, model) end
    elseif db.mode == "body" then
        local ok = pcall(model.SetPoint, model, "TOP", plate, "TOP", db.offsetX, db.offsetY)
        if not ok then
            state.lastError = "SetPoint 失败（姓名板锚点受限）"
            clone.follow = true
            applyAnchor(clone)
        end
    else
        local ok = pcall(model.SetPoint, model, "BOTTOM", plate, "TOP", db.offsetX, db.offsetY)
        if not ok then
            state.lastError = "SetPoint 失败（姓名板锚点受限）"
            clone.follow = true
            applyAnchor(clone)
        end
    end
end

local function applyVisual(clone)
    if not clone or not clone.frame then return end
    safeCall(clone.frame.SetSize, clone.frame, db.width, db.height)
    configureModel(clone.frame)
    applyAnchor(clone)
end

refreshVisuals = function()
    for _, clone in pairs(state.clones) do applyVisual(clone) end
    if state.probe and state.probe.model then configureModel(state.probe.model) end
end

local function acquireModel()
    local model = table_remove(state.pool)
    if model then
        if state.poolRoot then pcall(model.SetParent, model, state.poolRoot) end
        pcall(model.ClearAllPoints, model)
        pcall(model.SetAlpha, model, 1)
        pcall(model.EnableMouse, model, false)
        return model
    end
    if not state.canModel or not state.poolRoot then return nil, state.modelError or "unsupported" end
    local ok, created = pcall(CreateFrame, "PlayerModel", nil, state.poolRoot)
    if not ok or not created then return nil, tostring(created) end
    pcall(created.EnableMouse, created, false)
    return created
end

local function loadUnit(model, unit)
    local ok, success = safeCall(model.SetUnit, model, unit, true)
    if not ok or success == false then
        ok, success = safeCall(model.SetUnit, model, unit, false)
    end
    return ok and success ~= false
end

local function createClone(unit, plate)
    if not unit or not plate then return nil end
    if state.count >= db.maxClones then
        state.capped = true
        return nil, "cap"
    end
    local old = state.clones[plate]
    if old then destroyClone(old) end

    local model, why = acquireModel()
    if not model then
        state.errors = state.errors + 1
        state.lastError = "无法创建 PlayerModel：" .. tostring(why)
        if not state.warned then
            state.warned = true
            msg("无法创建 PlayerModel，模型复制已停用：" .. tostring(why))
        end
        return nil, why
    end

    local follow = db.mode == "follow"
    if follow then
        -- Explicit follow mode never touches the protected nameplate parent.
        pcall(model.SetParent, model, UIParent)
        local parentOk, actualParent = safeCall(model.GetParent, model)
        if not parentOk or actualParent ~= UIParent then
            releaseModel(model)
            state.errors = state.errors + 1
            state.lastError = "无法把模型挂到 UIParent"
            return nil, "parent"
        end
    else
        pcall(model.SetParent, model, plate)
        local parentOk, actualParent = safeCall(model.GetParent, model)
        if not parentOk or actualParent ~= plate then
            pcall(model.SetParent, model, UIParent)
            local fallbackOk, fallbackParent = safeCall(model.GetParent, model)
            if not fallbackOk or fallbackParent ~= UIParent then
                releaseModel(model)
                state.errors = state.errors + 1
                state.lastError = "SetParent 失败（姓名板受保护）"
                return nil, "parent"
            end
            follow = true
        end
    end

    pcall(model.ClearAllPoints, model)
    pcall(model.SetSize, model, db.width, db.height)
    pcall(model.SetAlpha, model, 1)
    pcall(model.EnableMouse, model, false)

    if follow then
        pcall(model.SetFrameStrata, model, "MEDIUM")
        pcall(model.SetFrameLevel, model, 50)
        pcall(model.SetPoint, model, "CENTER", UIParent, "BOTTOMLEFT", 0, 0)
    else
        local strataOk, strata = safeCall(plate.GetFrameStrata, plate)
        if strataOk and type(strata) == "string" then
            pcall(model.SetFrameStrata, model, strata)
        end
        local levelOk, level = safeCall(plate.GetFrameLevel, plate)
        if levelOk and type(level) == "number" then
            local offset = db.mode == "body" and -1 or 3
            pcall(model.SetFrameLevel, model, math_max(0, level + offset))
        end
        local clipOk, clips = safeCall(plate.DoesClipChildren, plate)
        if clipOk and clips == true then state.clipWarning = true end
    end

    pcall(model.Show, model)
    configureModel(model)

    local loaded = loadUnit(model, unit)
    if not loaded and not follow then
        -- A protected nameplate can reject SetUnit on a child even when the
        -- same model works as a normal UIParent frame. Retry once in follow
        -- mode so the probe reports which half failed.
        pcall(model.SetParent, model, UIParent)
        local reparentOk, reparentedTo = safeCall(model.GetParent, model)
        if reparentOk and reparentedTo == UIParent then
            pcall(model.SetFrameStrata, model, "MEDIUM")
            pcall(model.SetFrameLevel, model, 50)
            pcall(model.SetPoint, model, "CENTER", UIParent, "BOTTOMLEFT", 0, 0)
            follow = true
            loaded = loadUnit(model, unit)
        end
    end

    if not loaded then
        releaseModel(model)
        state.failed[unit] = GetTime() + 30
        state.errors = state.errors + 1
        state.lastError = "SetUnit 失败（单位身份可能受秘密值限制）"
        if not state.warned and state.errors >= 3 and state.count == 0 then
            state.warned = true
            msg("模型复制连续失败：当前场景可能受秘密值限制。可先 /nmc test 验证 PlayerModel，再查看 /nmc status。")
        end
        return nil, "setunit"
    end

    state.failed[unit] = nil
    configureModel(model)
    local clone = {
        unit = unit,
        plate = plate,
        frame = model,
        follow = follow,
        created = GetTime(),
    }
    applyAnchor(clone)
    state.clones[plate] = clone
    state.byUnit[unit] = clone
    state.count = state.count + 1
    state.created = state.created + 1
    if follow then updateFollow() end
    return clone
end

local function queueUnit(unit, plate)
    if not db or not db.enabled or not state.enabled then return end
    if not unit or not plate then return end
    if state.count >= db.maxClones then state.capped = true; return end
    if state.failed[unit] and GetTime() < state.failed[unit] then return end
    if state.byUnit[unit] then
        local clone = state.byUnit[unit]
        if clone.plate == plate then return end
        destroyClone(clone)
    end
    if state.queued[unit] then return end
    if #state.queue >= 100 then return end
    state.queued[unit] = true
    state.queue[#state.queue + 1] = { unit = unit, plate = plate, at = GetTime() }
end

processQueue = function()
    if not db or not db.enabled or not state.enabled then return end
    if state.inCombat and not db.combat then clearQueue(); return end
    if state.count >= db.maxClones then
        clearQueue()
        state.capped = true
        return
    end
    local item = table_remove(state.queue, 1)
    if not item then return end
    state.queued[item.unit] = nil
    local plate = item.plate
    if not plate or not plateShown(plate) then return end
    if plateUnit(plate) ~= item.unit then return end
    if hasPlateLookup() then
        local current = getPlateForUnit(item.unit)
        if not current or current ~= plate then return end
    end
    if not eligible(item.unit, plate) then return end
    createClone(item.unit, plate)
end

local function removeStaleClones(seen)
    local stale = {}
    local lookup = hasPlateLookup()
    for plate, clone in pairs(state.clones) do
        local current = lookup and getPlateForUnit(clone.unit) or nil
        if (lookup and (not current or current ~= plate)) or plateUnit(plate) ~= clone.unit or not seen[clone.unit] then
            stale[#stale + 1] = clone
        end
    end
    for i = 1, #stale do destroyClone(stale[i]) end
end

fullScan = function(reason)
    if not db or not db.enabled or not state.enabled then return end
    if state.inCombat and not db.combat then return end
    if not db.instances and state.inInstance then state.plateCount = 0; return end
    if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then
        state.lastError = "客户端没有 C_NamePlate.GetNamePlates"
        return
    end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then
        state.lastError = "C_NamePlate.GetNamePlates 失败"
        return
    end
    state.plateCount = #plates
    clearQueue()
    state.capped = false
    local seen = {}
    for i = 1, #plates do
        local plate = plates[i]
        local okUnit, unit = pcall(plateUnit, plate)
        if okUnit and unit then
            seen[unit] = true
            local okEligible, allowed = pcall(eligible, unit, plate)
            if okEligible and allowed then queueUnit(unit, plate) else state.skipped = state.skipped + 1 end
        end
    end
    removeStaleClones(seen)
    state.nextScan = GetTime() + 10
end

updateFollow = function()
    for _, clone in pairs(state.clones) do
        if clone.follow or db.mode == "follow" then
            local plate, model = clone.plate, clone.frame
            if plate and model then
                local ok, x, y = safeCall(plate.GetCenter, plate)
                if not ok then state.followRestricted = true end
                if ok and type(x) == "number" and type(y) == "number" then
                    pcall(model.ClearAllPoints, model)
                    local pointed = pcall(model.SetPoint, model, "CENTER", UIParent, "BOTTOMLEFT", x + db.offsetX, y + db.offsetY)
                    if pointed and plateShown(plate) then
                        safeCall(model.Show, model)
                    else
                        safeCall(model.Hide, model)
                    end
                else
                    safeCall(model.Hide, model)
                end
            end
        end
    end
end

rebuild = function(reason)
    if not db or not db.enabled or not state.enabled or not state.canModel then return end
    updateInstance()
    updateCombat()
    if state.inCombat and not db.combat then return end
    state.failed = {}
    state.clipWarning = false
    state.followRestricted = false
    destroyAll()
    clearQueue()
    state.nextScan = GetTime() + 10
    fullScan(reason or "rebuild")
end

start = function(silent)
    ensureDB()
    if not state.canModel then
        db.enabled = false
        state.enabled = false
        msg("客户端不支持 PlayerModel，无法进行模型复制：" .. tostring(state.modelError or "未知原因"))
        updatePanel()
        return false
    end
    if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then
        db.enabled = false
        state.enabled = false
        msg("客户端没有 C_NamePlate.GetNamePlates，无法扫描姓名板。")
        updatePanel()
        return false
    end
    db.enabled = true
    state.enabled = true
    updateInstance()
    updateCombat()
    driver:Show()
    if state.inCombat and not db.combat then
        msg("当前在战斗中：已启用，脱战后自动扫描。")
        updatePanel()
        return true
    end
    if state.inInstance and not db.instances then
        msg("当前在副本内：默认不创建；/nmc instances on 可允许（可能受保护帧限制）。")
    end
    rebuild("start")
    if not silent then
        msg("已开启（v" .. VERSION .. "）：姓名板模型" .. (db.mode == "follow" and "跟随" or "挂载") .. "，上限 " .. db.maxClones .. " 个。")
        msg("提示：姓名板只覆盖可见单位；战斗中/副本内可能受秘密值或保护帧限制。")
    end
    updatePanel()
    return true
end

stop = function()
    ensureDB()
    db.enabled = false
    state.enabled = false
    destroyAll()
    clearQueue()
    destroyProbe()
    driver:Hide()
    updatePanel()
end

local function parseOnOff(text)
    text = string_lower(text or "")
    if text == "on" or text == "1" or text == "开" or text == "true" then return true end
    if text == "off" or text == "0" or text == "关" or text == "false" then return false end
    return nil
end

setMode = function(mode)
    if not MODE_PRESETS[mode] then return false end
    ensureDB()
    db.mode = mode
    local preset = MODE_PRESETS[mode]
    db.width, db.height = preset.width, preset.height
    db.offsetX, db.offsetY = preset.offsetX, preset.offsetY
    if db.enabled then rebuild("mode") end
    updatePanel()
    msg("模式：" .. MODE_LABELS[mode] .. "（尺寸 " .. db.width .. "x" .. db.height .. "，偏移 " .. db.offsetX .. "," .. db.offsetY .. "）")
    if mode == "follow" then
        msg("注意：姓名板是受限帧，GetCenter() 通常不可用；follow 只用于确认该限制。")
    end
    return true
end

cycleMode = function()
    ensureDB()
    local index = 1
    for i, mode in ipairs(MODE_ORDER) do
        if mode == db.mode then index = i; break end
    end
    setMode(MODE_ORDER[(index % #MODE_ORDER) + 1])
end

resetConfig = function()
    ensureDB()
    local enabled = db.enabled
    local keys = {}
    for key in pairs(db) do keys[#keys + 1] = key end
    for i = 1, #keys do db[keys[i]] = nil end
    for key, value in pairs(DEFAULTS) do db[key] = value end
    db.enabled = enabled
    if db.enabled then rebuild("reset") end
    refreshVisuals()
    updatePanel()
    msg("参数已恢复默认。")
end

statusLines = function()
    ensureDB()
    local lines = {}
    lines[#lines + 1] = string_format(
        "状态：%s  模式：%s  克隆：%d/%d  队列：%d",
        db.enabled and "开" or "关", MODE_LABELS[db.mode] or db.mode, state.count, db.maxClones, #state.queue)
    lines[#lines + 1] = string_format(
        "姓名板：%d  战斗：%s  副本：%s  裁剪子控件：%s",
        state.plateCount, state.inCombat and "是" or "否",
        state.inInstance and tostring(state.instanceType) or "否",
        state.clipWarning and "是" or "否")
    if db.mode == "follow" then
        lines[#lines + 1] = "follow 读姓名板坐标：" .. (state.followRestricted and "受限（预期）" or "尚未判定")
    end
    lines[#lines + 1] = "尺寸 " .. db.width .. "x" .. db.height ..
        "  缩放 " .. string_format("%.2f", db.scale) ..
        "  偏移 " .. db.offsetX .. "," .. db.offsetY ..
        "  透明 " .. string_format("%.2f", db.alpha)
    lines[#lines + 1] = string_format(
        "相机 %.2f/%.2f  动画 %d  错误 %d  创建 %d  移除 %d  跳过 %d",
        db.cameraDistance, db.camScale, db.animation, state.errors, state.created, state.removed, state.skipped)
    local model = state.testModel
    local setUnit = model and type(model.SetUnit) == "function" and "有" or "无"
    local namePlates = type(C_NamePlate) == "table" and type(C_NamePlate.GetNamePlates) == "function" and "有" or "无"
    lines[#lines + 1] = "API：PlayerModel=" .. (state.canModel and "有" or "无") ..
        "  SetUnit=" .. setUnit .. "  C_NamePlate=" .. namePlates ..
        "  SecretValue=" .. (type(issecretvalue) == "function" and "有" or "无")
    if state.capped then
        lines[#lines + 1] = "已达克隆上限；提高 /nmc max 或减少姓名板。"
    end
    if state.lastError then lines[#lines + 1] = "最近错误：" .. tostring(state.lastError) end
    return lines
end

printStatus = function()
    for _, line in ipairs(statusLines()) do msg(line) end
end

printHelp = function()
    msg("命令：/nmc on|off|scan|status|panel|test [显示ID]|reset")
    msg("/nmc mode above|body|follow  切换上方悬浮/覆盖身体/屏幕跟随")
    msg("/nmc size <宽> <高>  /nmc offset <x> <y>  /nmc scale <倍率>")
    msg("/nmc alpha <0-1>  /nmc yaw <角度>  /nmc anim <动画ID>  /nmc pause on|off")
    msg("/nmc cam <距离> <相机缩放>  /nmc max <1-40>")
    msg("/nmc players on|off  /nmc dead on|off  /nmc combat on|off  /nmc instances on|off")
    msg("/nmc plates  列出姓名板 token、可见/裁剪/资格；/nmc dump 列出克隆")
    msg("先用 /nmc test 验证 PlayerModel 能否复制当前目标，再看姓名板挂载。")
end

destroyProbe = function()
    local probe = state.probe
    state.probe = nil
    if not probe then return end
    pcall(probe.Hide, probe)
    if probe.model then safeCall(probe.model.ClearModel, probe.model) end
    if probe.errorText then probe.errorText:Hide() end
end

local function setProbeError(probe, text)
    if not probe or not probe.errorText then return end
    probe.errorText:SetText(text)
    probe.errorText:Show()
end

-- Create the probe frame once and reuse it. Re-creating a frame with the same
-- global name after hiding the old one is avoidable churn (and can collide).
local function ensureProbeFrame()
    if state.probeRoot then return state.probeRoot, state.probeModel end
    local root = CreateFrame("Frame", "NameplateModelCloneProbe", UIParent, "BackdropTemplate")
    root:SetSize(380, 560)
    root:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    root:SetFrameStrata("DIALOG")
    root:SetMovable(true)
    root:EnableMouse(true)
    root:SetClampedToScreen(true)
    root:RegisterForDrag("LeftButton")
    root:SetScript("OnDragStart", function(self) self:StartMoving() end)
    root:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    root:SetScript("OnHide", function(self)
        if state.probe == self then state.probe = nil end
    end)
    if root.SetBackdrop then
        root:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
    local title = root:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    root.title = title
    local close = CreateFrame("Button", nil, root, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -5, -5)
    close:SetScript("OnClick", function() destroyProbe() end)

    local model = CreateFrame("PlayerModel", nil, root)
    model:SetPoint("TOPLEFT", 10, -36)
    model:SetPoint("BOTTOMRIGHT", -10, 10)
    model:EnableMouse(false)
    pcall(model.Show, model)
    root.model = model

    local errorText = root:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    errorText:SetPoint("CENTER", root, "CENTER", 0, 0)
    errorText:SetWidth(320)
    errorText:SetJustifyH("CENTER")
    errorText:Hide()
    root.errorText = errorText

    state.probeRoot, state.probeModel = root, model
    root:Hide()
    if type(UISpecialFrames) == "table" then
        local found = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "NameplateModelCloneProbe" then found = true; break end
        end
        if not found then table_insert(UISpecialFrames, "NameplateModelCloneProbe") end
    end
    return root, model
end

toggleProbe = function(displayID)
    if state.probe and not displayID then
        destroyProbe()
        msg("测试模型已关闭。")
        return
    end
    if not displayID then
        if boolCall(UnitExists, "target") ~= true then
            msg("请先选中一个目标，或使用 /nmc test <显示ID>。")
            return
        end
    end

    ensureDB()
    local root, model = ensureProbeFrame()
    root:Show()
    root.displayID = displayID
    root.title:SetText(displayID and ("测试模型 DisplayID " .. tostring(displayID)) or "测试模型：当前目标")
    root.errorText:Hide()
    state.probe = root
    pcall(model.ClearModel, model)
    configureModel(model)

    local ok, accepted = true, true
    if displayID then
        local called, result = safeCall(model.SetDisplayInfo, model, displayID)
        ok, accepted = called, result ~= false
    else
        ok = loadUnit(model, "target")
    end
    if not ok or not accepted then
        setProbeError(root, "模型加载失败。\n可尝试 /nmc test <显示ID>，\n或检查客户端是否限制该模型接口。")
    else
        configureModel(model)
        if type(model.GetModelFileID) == "function" then
            after(1.0, function()
                if state.probe ~= root then return end
                local got, fileID = safeCall(model.GetModelFileID, model)
                if got and (not fileID or fileID == 0) then
                    setProbeError(root, "模型文件 ID 为 0：SetUnit 可能没有真正加载模型。")
                end
            end)
        end
    end
    msg("测试模型已打开：拖动标题可移动，右上角关闭。调整 /nmc scale、/nmc cam、/nmc yaw 可立即看到效果。")
end

buildPanel = function()
    if state.panel then return state.panel end
    local panel = CreateFrame("Frame", "NameplateModelClonePanel", UIParent, "BackdropTemplate")
    panel:SetSize(400, 330)
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    panel:SetFrameStrata("DIALOG")
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if panel.SetBackdrop then
        panel:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText("姓名板模型克隆 · v" .. VERSION)
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -5, -5)
    close:SetScript("OnClick", function() panel:Hide() end)

    local status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", 16, -38)
    status:SetPoint("TOPRIGHT", -16, -38)
    status:SetHeight(112)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")
    panel.statusText = status

    local function button(text, x, y, width, onClick)
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(width, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(text)
        b:SetScript("OnClick", onClick)
        return b
    end

    panel.toggleButton = button("关闭克隆", 16, -158, 112, function()
        if db and db.enabled then stop() else start() end
        updatePanel()
    end)
    panel.scanButton = button("重新扫描", 136, -158, 112, function()
        rebuild("panel")
        msg("重新扫描完成：姓名板 " .. state.plateCount .. " 个，克隆 " .. state.count .. " 个。")
        updatePanel()
    end)
    panel.modeButton = button("模式：上方悬浮", 256, -158, 128, function() cycleMode() end)
    panel.testButton = button("测试目标", 16, -194, 112, function() toggleProbe() end)
    panel.resetButton = button("恢复默认", 136, -194, 112, function() resetConfig() end)
    panel.hideButton = button("隐藏面板", 256, -194, 128, function() panel:Hide() end)

    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("TOPLEFT", 16, -238)
    hint:SetPoint("TOPRIGHT", -16, -238)
    hint:SetHeight(60)
    hint:SetJustifyH("LEFT")
    hint:SetJustifyV("TOP")
    hint:SetText("命令：/nmc mode above|body|follow 切换；/nmc size 100 130、/nmc offset 0 8、/nmc scale 1.2、/nmc cam 2.6 1 微调。\n战斗中或副本内不创建；先用 /nmc test 验证模型。")
    panel.hint = hint
    panel:SetScript("OnShow", function() updatePanel() end)
    state.panel = panel
    -- New frames are shown by default; togglePanel expects a hidden panel on
    -- its first open.
    panel:Hide()
    if type(UISpecialFrames) == "table" then
        for _, name in ipairs(UISpecialFrames) do
            if name == "NameplateModelClonePanel" then return panel end
        end
        table_insert(UISpecialFrames, "NameplateModelClonePanel")
    end
    return panel
end

updatePanel = function()
    local panel = state.panel
    if not panel or not panel:IsShown() then return end
    panel.statusText:SetText(table_concat(statusLines(), "\n"))
    panel.toggleButton:SetText(db and db.enabled and "关闭克隆" or "开启克隆")
    panel.modeButton:SetText("模式：" .. (MODE_LABELS[db and db.mode] or "上方悬浮"))
    panel.testButton:SetText(state.probe and "关闭测试" or "测试目标")
end

togglePanel = function()
    ensureDB()
    local panel = buildPanel()
    if panel:IsShown() then
        panel:Hide()
    else
        panel:Show()
        updatePanel()
    end
end

handleSlash = function(input)
    ensureDB()
    local command, rest = string_match(string_lower(input or ""), "^(%S*)%s*(.-)%s*$")
    command = command or ""
    rest = rest or ""

    if command == "" or command == "panel" then
        togglePanel()
    elseif command == "on" then
        start()
    elseif command == "off" then
        stop()
        msg("已关闭。")
    elseif command == "toggle" then
        if db.enabled then stop(); msg("已关闭。") else start() end
    elseif command == "scan" or command == "rescan" then
        rebuild("slash")
        msg("扫描完成：姓名板 " .. state.plateCount .. " 个，克隆 " .. state.count .. " 个。")
    elseif command == "status" then
        printStatus()
    elseif command == "help" then
        printHelp()
    elseif command == "mode" then
        if MODE_PRESETS[rest] then
            setMode(rest)
        else
            msg("当前模式：" .. (MODE_LABELS[db.mode] or db.mode) .. "；可选 above（上方悬浮）、body（覆盖身体）、follow（屏幕跟随）。")
        end
    elseif command == "size" then
        local w, h = string_match(rest, "^(%S+)%s+(%S+)$")
        db.width = clampInteger(w, 24, 512, db.width)
        db.height = clampInteger(h, 24, 512, db.height)
        refreshVisuals()
        msg("尺寸：" .. db.width .. "x" .. db.height)
    elseif command == "offset" then
        local x, y = string_match(rest, "^(%S+)%s+(%S+)$")
        db.offsetX = clampNumber(x, -600, 600, db.offsetX)
        db.offsetY = clampNumber(y, -600, 600, db.offsetY)
        refreshVisuals()
        msg("偏移：" .. db.offsetX .. "," .. db.offsetY)
    elseif command == "scale" then
        db.scale = clampNumber(rest, 0.1, 5, db.scale)
        refreshVisuals()
        msg("模型缩放：" .. string_format("%.2f", db.scale))
    elseif command == "alpha" then
        db.alpha = clampNumber(rest, 0.05, 1, db.alpha)
        refreshVisuals()
        msg("透明度：" .. string_format("%.2f", db.alpha))
    elseif command == "yaw" then
        db.yaw = clampNumber(rest, -360, 360, db.yaw)
        refreshVisuals()
        msg("模型朝向：" .. string_format("%.0f", db.yaw) .. "°")
    elseif command == "cam" then
        local distance, scale = string_match(rest, "^(%S+)%s+(%S+)$")
        db.cameraDistance = clampNumber(distance, 0.5, 12, db.cameraDistance)
        db.camScale = clampNumber(scale, 0.1, 5, db.camScale)
        refreshVisuals()
        msg("相机：" .. string_format("%.2f", db.cameraDistance) .. " / " .. string_format("%.2f", db.camScale))
    elseif command == "anim" then
        db.animation = clampInteger(rest, 0, 500, db.animation)
        refreshVisuals()
        msg("动画 ID：" .. db.animation)
    elseif command == "pause" then
        local value = parseOnOff(rest)
        if value ~= nil then db.paused = value end
        refreshVisuals()
        msg("动画暂停：" .. (db.paused and "是" or "否"))
    elseif command == "max" then
        db.maxClones = clampInteger(rest, 1, 40, db.maxClones)
        while state.count > db.maxClones do
            local first
            for _, clone in pairs(state.clones) do first = clone; break end
            if not first then break end
            destroyClone(first)
        end
        msg("克隆上限：" .. db.maxClones)
    elseif command == "players" then
        local value = parseOnOff(rest)
        if value ~= nil then db.includePlayers = value end
        if db.enabled then rebuild("players") end
        msg("包含玩家：" .. (db.includePlayers and "是" or "否"))
    elseif command == "dead" then
        local value = parseOnOff(rest)
        if value ~= nil then db.includeDead = value end
        if db.enabled then rebuild("dead") end
        msg("包含死亡单位：" .. (db.includeDead and "是" or "否"))
    elseif command == "combat" then
        local value = parseOnOff(rest)
        if value ~= nil then db.combat = value end
        if db.combat and db.enabled then
            rebuild("combat")
        elseif state.inCombat then
            hideAll()
        end
        msg("战斗中创建：" .. (db.combat and "允许" or "禁止"))
    elseif command == "instances" then
        local value = parseOnOff(rest)
        if value ~= nil then db.instances = value end
        if db.enabled then rebuild("instances") end
        msg("副本内创建：" .. (db.instances and "允许" or "禁止"))
    elseif command == "test" or command == "probe" then
        toggleProbe(rest ~= "" and tonumber(rest) or nil)
    elseif command == "reset" then
        resetConfig()
    elseif command == "dump" then
        local n = 0
        for _, clone in pairs(state.clones) do
            n = n + 1
            if n <= 20 then
                msg(tostring(clone.unit) .. "  模式=" .. db.mode .. "  跟随=" .. tostring(clone.follow) .. "  错误=" .. tostring(clone.error or "无"))
            end
        end
        if n == 0 then msg("当前没有克隆。") end
    elseif command == "plates" then
        if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then
            msg("客户端没有 C_NamePlate.GetNamePlates。")
            return
        end
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if not ok or type(plates) ~= "table" then
            msg("读取姓名板失败。")
            return
        end
        msg("姓名板 " .. #plates .. " 个：")
        for i = 1, #plates do
            local plate = plates[i]
            local unit = plateUnit(plate)
            local clipOk, clips = safeCall(plate.DoesClipChildren, plate)
            local allowedOk, allowed = pcall(eligible, unit, plate)
            msg(string_format("%s  shown=%s  clip=%s  eligible=%s",
                tostring(unit or "?"), tostring(plateShown(plate)),
                tostring(clipOk and clips == true), tostring(allowedOk and allowed == true)))
        end
    else
        msg("未知命令：" .. tostring(command))
        printHelp()
    end
end

installSlash = function()
    SLASH_NAMEPLATEMODELCLONE1 = "/nmc"
    SLASH_NAMEPLATEMODELCLONE2 = "/nameplateclone"
    SlashCmdList = SlashCmdList or {}
    SlashCmdList["NAMEPLATEMODELCLONE"] = function(input)
        local ok, err = pcall(handleSlash, input)
        if not ok then msg("命令失败：" .. tostring(err)) end
    end
end

ensureDB = function()
    if type(NameplateModelCloneDB) ~= "table" then NameplateModelCloneDB = {} end
    db = NameplateModelCloneDB
    for key, value in pairs(DEFAULTS) do
        if db[key] == nil then db[key] = value end
    end
    if not MODE_PRESETS[db.mode] then db.mode = DEFAULTS.mode end
    if type(db.enabled) ~= "boolean" then db.enabled = false end
    for _, key in ipairs({ "includePlayers", "includeDead", "instances", "combat", "paused" }) do
        if type(db[key]) ~= "boolean" then db[key] = DEFAULTS[key] end
    end
    db.width = clampInteger(db.width, 24, 512, DEFAULTS.width)
    db.height = clampInteger(db.height, 24, 512, DEFAULTS.height)
    db.offsetX = clampNumber(db.offsetX, -600, 600, DEFAULTS.offsetX)
    db.offsetY = clampNumber(db.offsetY, -600, 600, DEFAULTS.offsetY)
    db.scale = clampNumber(db.scale, 0.1, 5, DEFAULTS.scale)
    db.yaw = clampNumber(db.yaw, -360, 360, DEFAULTS.yaw)
    db.alpha = clampNumber(db.alpha, 0.05, 1, DEFAULTS.alpha)
    db.animation = clampInteger(db.animation, 0, 500, DEFAULTS.animation)
    db.cameraDistance = clampNumber(db.cameraDistance, 0.5, 12, DEFAULTS.cameraDistance)
    db.camScale = clampNumber(db.camScale, 0.1, 5, DEFAULTS.camScale)
    db.maxClones = clampInteger(db.maxClones, 1, 40, DEFAULTS.maxClones)
end

initialize = function()
    if state.initialized then return end
    ensureDB()
    state.poolRoot = CreateFrame("Frame", nil, UIParent)
    state.poolRoot:Hide()
    local ok, model = pcall(CreateFrame, "PlayerModel", nil, state.poolRoot)
    if ok and model then
        state.canModel = true
        state.testModel = model
        state.pool[1] = model
    else
        state.canModel = false
        state.modelError = tostring(model)
    end
    installSlash()
    state.initialized = true
end

local function handleEvent(event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName == ADDON_NAME or addonName == "NameplateModelClone" then
            initialize()
        end
        return
    end

    if not state.initialized then return end
    ensureDB()

    if event == "PLAYER_LOGIN" then
        if not state.initialized then initialize() end
        updateInstance()
        updateCombat()
        if db.enabled then
            local started = start(true)
            if started then
                msg("v" .. VERSION .. " 已启用；/nmc 打开面板，/nmc status 查看状态。")
            else
                msg("v" .. VERSION .. " 启动失败；输入 /nmc status 查看原因。")
            end
        else
            msg("v" .. VERSION .. " 已加载（未启用）；输入 /nmc on 开始。")
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        updateInstance()
        updateCombat()
        if db.enabled then after(1.0, function() rebuild("entering_world") end) end
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        updateInstance()
        if db.enabled then after(1.0, function() rebuild("zone") end) end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if not db.enabled then return end
        if state.inCombat and not db.combat then return end
        if not db.instances and state.inInstance then return end
        local unit = ...
        local plate = getPlateForUnit(unit)
        if plate then
            local ok, allowed = pcall(eligible, unit, plate)
            if ok and allowed then queueUnit(unit, plate) else state.skipped = state.skipped + 1 end
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local unit = ...
        local clone = state.byUnit[unit]
        if clone then destroyClone(clone) end
        state.queued[unit] = nil
    elseif event == "PLAYER_REGEN_DISABLED" then
        state.inCombat = true
        if not db.combat then
            hideAll()
            clearQueue()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        state.inCombat = false
        cleanupTrash()
        if db.enabled then after(0.5, function() rebuild("combat_end") end) end
    elseif event == "CVAR_UPDATE" then
        local cvar = ...
        if type(cvar) == "string" and string_lower(cvar):find("nameplate", 1, true) and db.enabled then
            after(0.5, function() rebuild("cvar") end)
        end
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        refreshVisuals()
    elseif event == "PLAYER_TARGET_CHANGED" then
        if state.probe and not state.probe.displayID then
            local model = state.probe.model
            if model then
                local loaded = loadUnit(model, "target")
                if loaded then
                    configureModel(model)
                    if state.probe.errorText then state.probe.errorText:Hide() end
                elseif state.probe.errorText then
                    state.probe.errorText:SetText("目标模型加载失败。")
                    state.probe.errorText:Show()
                end
            end
        end
    end
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local ok, err = pcall(handleEvent, event, ...)
    if not ok then
        state.errors = state.errors + 1
        state.lastError = tostring(err)
    end
end)

for _, event in ipairs({
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "ZONE_CHANGED_NEW_AREA",
    "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "CVAR_UPDATE",
    "UI_SCALE_CHANGED",
    "DISPLAY_SIZE_CHANGED",
    "PLAYER_TARGET_CHANGED",
}) do
    pcall(eventFrame.RegisterEvent, eventFrame, event)
end
