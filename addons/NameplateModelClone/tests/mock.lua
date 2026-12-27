-- Minimal WoW host double for the NameplateModelClone prototype.
-- This is not a renderer and not client evidence. It only exercises the
-- scanner/clone/queue/config state machine under a controlled fake API.

local Mock = {
    frames = {}, messages = {}, units = {}, plates = {}, time = 0,
    setUnitCalls = 0, setDisplayInfoCalls = 0, unitLoadFails = {},
    combat = false, inInstance = false, instanceType = "none",
}

local Frame = {}
Frame.__index = Frame

function Frame:SetParent(parent) self.parent = parent end
function Frame:GetParent() return self.parent end
function Frame:SetPoint(...) self.points = { ... } end
function Frame:ClearAllPoints() self.points = nil end
function Frame:SetAllPoints(parent) self.allPoints = parent or self.parent end
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:SetWidth(w) self.width = w end
function Frame:SetHeight(h) self.height = h end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:SetFrameStrata(strata) self.strata = strata end
function Frame:GetFrameStrata() return self.strata end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:GetFrameLevel() return self.level end
function Frame:SetAlpha(alpha) self.alpha = alpha end
function Frame:GetAlpha() return self.alpha or 1 end
function Frame:SetScale(scale) self.scale = scale end
function Frame:GetEffectiveScale() return 1 end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown()
    if not self.shown then return false end
    if self.parent then return self.parent:IsShown() end
    return true
end
function Frame:IsVisible() return self:IsShown() end
function Frame:EnableMouse(value) self.mouse = value end
function Frame:EnableMouseWheel(value) self.mouseWheel = value end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:RegisterEvent(name) self.events = self.events or {}; self.events[name] = true end
function Frame:UnregisterEvent(name) if self.events then self.events[name] = nil end end
function Frame:RegisterForDrag(...) self.drag = { ... } end
function Frame:SetMovable(value) self.movable = value end
function Frame:SetClampedToScreen(value) self.clamped = value end
function Frame:StartMoving() self.moving = true end
function Frame:StopMovingOrSizing() self.moving = false end
function Frame:SetToplevel(value) self.toplevel = value end
function Frame:Raise() end
function Frame:SetBackdrop(value) self.backdrop = value end
function Frame:SetBackdropColor(...) end
function Frame:SetBackdropBorderColor(...) end
function Frame:SetText(text) self.text = text end
function Frame:GetText() return self.text end
function Frame:SetJustifyH(value) self.justifyH = value end
function Frame:SetJustifyV(value) self.justifyV = value end
function Frame:SetTextColor(...) end
function Frame:SetFont(...) end
function Frame:SetWidth(w) self.width = w end
function Frame:SetHeight(h) self.height = h end
function Frame:DoesClipChildren() return self.clipsChildren == true end
function Frame:GetCenter() return 100, 200 end
function Frame:GetName() return self.name end
function Frame:GetObjectType() return self.kind end
function Frame:IsObjectType(kind) return self.kind == kind end
function Frame:CreateFontString()
    local f = setmetatable({
        kind = "FontString", parent = self, shown = true, scripts = {}, points = {},
        width = 100, height = 12, level = 1, strata = "MEDIUM", text = "",
    }, Frame)
    Mock.frames[#Mock.frames + 1] = f
    return f
end
function Frame:CreateTexture()
    local f = setmetatable({
        kind = "Texture", parent = self, shown = true, scripts = {}, points = {},
        width = 16, height = 16, level = 1, strata = "MEDIUM",
    }, Frame)
    Mock.frames[#Mock.frames + 1] = f
    return f
end

local function newFrame(kind, name, parent, template)
    local f = setmetatable({
        kind = kind, name = name, parent = parent, template = template,
        shown = true, scripts = {}, points = {}, width = 100, height = 100,
        level = 1, strata = "MEDIUM", alpha = 1, children = {},
    }, Frame)
    Mock.frames[#Mock.frames + 1] = f
    return f
end

Mock.NewFrame = newFrame

function CreateFrame(kind, name, parent, template)
    local f = newFrame(kind, name, parent, template)
    if name then _G[name] = f end
    if kind == "PlayerModel" then
        function f:SetUnit(unit, blend, native)
            Mock.setUnitCalls = Mock.setUnitCalls + 1
            if Mock.unitLoadFails[unit] then return false end
            self.unit = unit
            return true
        end
        function f:SetDisplayInfo(id)
            Mock.setDisplayInfoCalls = Mock.setDisplayInfoCalls + 1
            if Mock.displayLoadFails then return false end
            self.displayID = id
            return true
        end
        function f:ClearModel() self.unit = nil end
        function f:GetModelFileID() return self.unit and 12345 or 0 end
        function f:SetModelScale(v) self.modelScale = v end
        function f:SetCameraDistance(v) self.cameraDistance = v end
        function f:SetCamDistanceScale(v) self.camScale = v end
        function f:SetPortraitZoom(v) self.portraitZoom = v end
        function f:SetRotation(v) self.rotation = v end
        function f:SetFacing(v) self.facing = v end
        function f:UseModelCenterToTransform(v) self.centerTransform = v end
        function f:SetModelAlpha(v) self.modelAlpha = v end
        function f:SetAnimation(v) self.animation = v end
        function f:SetPaused(v) self.paused = v end
        function f:RefreshCamera() self.refreshed = true end
        function f:ClearFog() self.fog = nil end
    end
    return f
end

UIParent = newFrame("Frame", "UIParent", nil)
UIParent.width, UIParent.height = 1920, 1080

DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, text) Mock.messages[#Mock.messages + 1] = text end,
}

C_Timer = {
    After = function(_, fn) fn() end,
}

function GetTime() return Mock.time end
function InCombatLockdown() return Mock.combat end
function IsInInstance() return Mock.inInstance, Mock.instanceType end
function issecretvalue() return false end

function UnitExists(unit) local u = Mock.units[unit]; return u and u.exists == true or false end
function UnitIsUnit(unit, other) return unit == other end
function UnitIsPlayer(unit) local u = Mock.units[unit]; return u and u.player == true or false end
function UnitIsDeadOrGhost(unit) local u = Mock.units[unit]; return u and u.dead == true or false end
function UnitIsVisible(unit) local u = Mock.units[unit]; return u and u.visible == true or false end

C_NamePlate = {}
function C_NamePlate.GetNamePlates() return Mock.plates end
function C_NamePlate.GetNamePlateForUnit(unit)
    for _, plate in ipairs(Mock.plates) do
        if plate.unitToken == unit or plate.namePlateUnitToken == unit then return plate end
    end
    return nil
end

SlashCmdList = {}
UISpecialFrames = {}

function Mock.AddUnit(unit, options)
    options = options or {}
    Mock.units[unit] = {
        exists = options.exists ~= false,
        player = options.player == true,
        dead = options.dead == true,
        visible = options.visible ~= false,
    }
    local plate = newFrame("NamePlate", nil)
    plate.unitToken = unit
    plate.namePlateUnitToken = unit
    plate.clipsChildren = options.clipsChildren == true
    Mock.plates[#Mock.plates + 1] = plate
    return plate
end

function Mock.RemoveUnit(unit)
    Mock.units[unit] = nil
    for i = #Mock.plates, 1, -1 do
        if Mock.plates[i].namePlateUnitToken == unit then table.remove(Mock.plates, i) end
    end
end

function Mock.Fire(event, ...)
    local eventFrame
    for _, frame in ipairs(Mock.frames) do
        if frame.scripts.OnEvent then eventFrame = frame end
    end
    assert(eventFrame, "event frame not found")
    eventFrame.scripts.OnEvent(eventFrame, event, ...)
end

function Mock.Tick(dt)
    Mock.time = Mock.time + dt
    for _, frame in ipairs(Mock.frames) do
        if frame.shown and frame.scripts.OnUpdate then
            frame.scripts.OnUpdate(frame, dt)
        end
    end
end

function Mock.ModelsFor(unit)
    local found = {}
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "PlayerModel" and frame.unit == unit and frame:IsShown() then
            found[#found + 1] = frame
        end
    end
    return found
end

function Mock.Command(input)
    assert(type(SlashCmdList["NAMEPLATEMODELCLONE"]) == "function", "slash command missing")
    SlashCmdList["NAMEPLATEMODELCLONE"](input)
end

-- Load the addon under test, resolved relative to this test file.
local source = debug.getinfo(1, "S").source
local dir = source:match("^@(.*[/\\])") or "./"
dofile(dir .. "../Core.lua")

Mock.Fire("ADDON_LOADED", "NameplateModelClone")
assert(NameplateModelCloneDB ~= nil, "SavedVariables table was not created")
assert(type(SlashCmdList["NAMEPLATEMODELCLONE"]) == "function", "slash command was not installed")

Mock.AddUnit("nameplate1")
Mock.AddUnit("nameplate2")
NameplateModelCloneDB.enabled = true
Mock.Fire("PLAYER_LOGIN")
Mock.Tick(0.2)
Mock.Tick(0.2)
Mock.Tick(0.2)

local first = Mock.ModelsFor("nameplate1")
assert(#first == 1, "expected one shown PlayerModel for nameplate1, got " .. #first)
assert(first[1].parent == Mock.plates[1], "nameplate1 model was not parented to its plate")
assert(first[1].animation == 0, "animation was not applied")

local second = Mock.ModelsFor("nameplate2")
assert(#second == 1, "expected one shown PlayerModel for nameplate2, got " .. #second)

Mock.AddUnit("nameplatePlayer", { player = true })
Mock.Fire("NAME_PLATE_UNIT_ADDED", "nameplatePlayer")
Mock.Tick(0.2)
assert(#Mock.ModelsFor("nameplatePlayer") == 0, "player nameplate should be filtered by default")

Mock.Command("status")
Mock.Command("dump")
Mock.Command("plates")
Mock.Command("")
local panel = NameplateModelClonePanel
assert(panel and panel:IsShown(), "the /nmc panel was not created")
Mock.Command("")
assert(not panel:IsShown(), "the second /nmc did not hide the panel")

Mock.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
Mock.RemoveUnit("nameplate2")
Mock.Tick(0.2)
assert(#Mock.ModelsFor("nameplate2") == 0, "nameplate2 model was not released on removal")

Mock.AddUnit("nameplate3")
Mock.unitLoadFails["nameplate3"] = true
Mock.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
Mock.Tick(0.2)
assert(#Mock.ModelsFor("nameplate3") == 0, "failed unit should not show a model")
Mock.unitLoadFails["nameplate3"] = nil

Mock.AddUnit("nameplate4", { clipsChildren = true })
Mock.Fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
Mock.Tick(0.2)
local fourth = Mock.ModelsFor("nameplate4")
assert(#fourth == 1, "clipped nameplate should still create a model for diagnosis")
assert(fourth[1].parent == Mock.plates[#Mock.plates], "clipped model parent mismatch")

Mock.Command("mode follow")
for i = 1, 6 do Mock.Tick(0.2) end
local follow = Mock.ModelsFor("nameplate4")
assert(#follow == 1, "follow mode did not create a model")
assert(follow[1].parent == UIParent, "follow mode should parent to UIParent, got " .. tostring(follow[1].parent and follow[1].parent.name))
assert(follow[1].points and follow[1].points[1] == "CENTER", "follow mode did not update the anchor")

Mock.Command("mode body")
for i = 1, 6 do Mock.Tick(0.2) end
local body = Mock.ModelsFor("nameplate4")
assert(#body == 1, "body mode did not create a model")
assert(body[1].points[1] == "TOP", "body mode should anchor TOP")

Mock.Command("size 120 200")
Mock.Command("offset 3 -12")
Mock.Command("scale 1.25")
Mock.Command("alpha 0.6")
Mock.Command("yaw 180")
Mock.Command("anim 0")
Mock.Command("pause on")
Mock.Command("cam 3.1 1.2")
assert(body[1].width == 120 and body[1].height == 200, "size command was not applied")
assert(body[1].points[4] == 3 and body[1].points[5] == -12, "offset command was not applied")
assert(body[1].modelScale == 1.25, "scale command was not applied")
assert(body[1].modelAlpha == 0.6, "alpha command was not applied")
assert(body[1].paused == true, "pause command was not applied")

-- Combat: existing models hide, and a rebuild happens after combat.
Mock.combat = true
Mock.Fire("PLAYER_REGEN_DISABLED")
assert(#Mock.ModelsFor("nameplate1") == 0, "nameplate1 should hide in combat")
assert(#Mock.ModelsFor("nameplate4") == 0, "nameplate4 should hide in combat")
Mock.combat = false
Mock.Fire("PLAYER_REGEN_ENABLED")
for i = 1, 6 do Mock.Tick(0.2) end
assert(#Mock.ModelsFor("nameplate1") == 1, "nameplate1 should return after combat")

-- Instances: default is to skip; back to open world restores.
Mock.inInstance = true
Mock.instanceType = "party"
Mock.Fire("ZONE_CHANGED_NEW_AREA")
for i = 1, 6 do Mock.Tick(0.2) end
assert(#Mock.ModelsFor("nameplate1") == 0, "instances should be skipped by default")
Mock.inInstance = false
Mock.instanceType = "none"
Mock.Fire("ZONE_CHANGED_NEW_AREA")
for i = 1, 6 do Mock.Tick(0.2) end
assert(#Mock.ModelsFor("nameplate1") == 1, "open world should restore after leaving an instance")

Mock.AddUnit("target")
Mock.Command("test")
local probe
for _, frame in ipairs(Mock.frames) do
    if frame.name == "NameplateModelCloneProbe" then probe = frame end
end
assert(probe and probe:IsShown(), "probe was not shown")
local probeModels = Mock.ModelsFor("target")
assert(#probeModels == 1, "probe did not load the target model")
Mock.Command("test")
assert(not probe:IsShown(), "second /nmc test did not close the probe")

Mock.Command("max 1")
Mock.Tick(0.2)
Mock.Command("off")
for _, unit in ipairs({ "nameplate1", "nameplate4", "target" }) do
    assert(#Mock.ModelsFor(unit) == 0, "model still shown after /nmc off: " .. unit)
end
Mock.Command("on")
for i = 1, 6 do Mock.Tick(0.2) end
assert(#Mock.ModelsFor("nameplate1") == 1, "model was not recreated after /nmc on")

Mock.Command("reset")
Mock.Command("status")

print("MOCK OK")
print("frames=" .. #Mock.frames)
print("setUnitCalls=" .. Mock.setUnitCalls)
print("messages=" .. #Mock.messages)
