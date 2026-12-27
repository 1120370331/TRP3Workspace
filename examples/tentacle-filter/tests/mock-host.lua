-- Offline WoW UI/TRP3 host used by tests/test_tentacle_filter.py.
-- It implements only what the item touches, and records every interaction so a
-- Python test can assert behaviour without a game client.
local M = {}

M.__chat = {}
M.__sent = {}
M.__effects = {}
M.__counts = { frames = 0, textures = 0, fontstrings = 0 }
M.__errors = {}
M.__actors = {}
M.__failModels = false
M.__named = {}
M.__timers = {}
M.__signal = {}
M.__prefix = {}
M.__clock = 100
M.__units = { player = { name = "Tester", id = "Tester-Realm", self = true } }

local Frame = {}
local Texture = {}
local FontString = {}
local Actor = {}
Frame.__index = Frame

function Frame.new(name, parent, kind)
    local self = setmetatable({
        kind = kind or "Frame", name = name, parent = parent,
        width = 0, height = 0, alpha = 1, shown = true,
        points = {}, scripts = {}, strata = "MEDIUM", level = 1,
        left = 0, top = 1080,
    }, Frame)
    if parent and parent.width then
        self.width, self.height = parent.width, parent.height
    end
    return self
end

function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:SetWidth(w) self.width = w end
function Frame:SetHeight(h) self.height = h end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetAllPoints(target)
    self.allPoints = target or true
    local source = (type(target) == "table") and target or self.parent
    if source then self.width, self.height = source.width, source.height end
end
function Frame:SetAlpha(a) self.alpha = a end
function Frame:GetAlpha() return self.alpha end
function Frame:SetScale(scale) self.scale = scale end
function Frame:GetScale() return self.scale or 1 end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown end
function Frame:SetFrameStrata(s) self.strata = s end
function Frame:GetFrameStrata() return self.strata end
function Frame:SetFrameLevel(l) self.level = l end
function Frame:EnableMouse() end
function Frame:SetMovable() end
function Frame:SetClampedToScreen() end
function Frame:SetToplevel() end
function Frame:RegisterForDrag() end
function Frame:RegisterEvent() end
function Frame:UnregisterAllEvents() end
function Frame:StartMoving() end
function Frame:StopMovingOrSizing() end
function Frame:SetParent(parent) self.parent = parent end
function Frame:GetParent() return self.parent end
function Frame:GetName() return self.name end
function Frame:GetLeft() return self.left end
function Frame:GetTop() return self.top end
function Frame:SetScript(kind, fn) self.scripts[kind] = fn end
function Frame:GetScript(kind) return self.scripts[kind] end
function Frame:HookScript(kind, fn) self.scripts[kind] = fn end
function Frame:SetText(text) self.text = text end
function Frame:GetText() return self.text end
function Frame:SetBackdrop() end
function Frame:SetID() end
function Frame:GetID() return 0 end

-- ModelScene surface + actors (only what src/scene.lua touches).
function Frame:SetClipsChildren() end
function Frame:SetAllowOverlappedModels() end
function Frame:ClearFog() end
function Frame:SetPaused() end
function Frame:SetCameraPosition(x, y, z) self.camera = { x, y, z } end
function Frame:SetCameraOrientationByYawPitchRoll(yaw, pitch, roll) self.cameraOrientation = { yaw, pitch, roll } end
function Frame:GetCameraForward() return 1, 0, 0 end
function Frame:GetCameraRight() return 0, -1, 0 end
function Frame:GetCameraUp() return 0, 0, 1 end
function Frame:SetCameraFieldOfView(fov) self.fov = fov end
function Frame:SetCameraNearClip(near) self.nearClip = near end
function Frame:SetCameraFarClip(far) self.farClip = far end
function Frame:SetLightVisible(visible) self.lightVisible = visible end
function Frame:SetLightDirection(x, y, z) self.lightDirection = { x, y, z } end
function Frame:SetLightAmbientColor(r, g, b) self.lightAmbient = { r, g, b } end
function Frame:SetLightDiffuseColor(r, g, b) self.lightDiffuse = { r, g, b } end
function Frame:CreateActor(_, name)
    local actor = Actor.new(name, self)
    M.__actors[#M.__actors + 1] = actor
    self.actors = self.actors or {}
    self.actors[#self.actors + 1] = actor
    return actor
end

function Frame:CreateTexture(_, layer)
    M.__counts.textures = M.__counts.textures + 1
    return Texture.new(self, layer)
end

function Frame:CreateFontString(_, layer)
    M.__counts.fontstrings = M.__counts.fontstrings + 1
    return FontString.new(self, layer)
end

function Frame:CreateMaskTexture()
    M.__counts.textures = M.__counts.textures + 1
    return Texture.new(self, "MASK")
end

Texture.__index = Texture
function Texture.new(parent, layer)
    return setmetatable({ parent = parent, layer = layer, alpha = 1, shown = true, points = {} }, Texture)
end
function Texture:SetTexture(path) self.path = path end
function Texture:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function Texture:SetSize(w, h) self.width, self.height = w, h end
function Texture:SetWidth(w) self.width = w end
function Texture:SetHeight(h) self.height = h end
function Texture:GetWidth() return self.width or 0 end
function Texture:GetHeight() return self.height or 0 end
function Texture:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Texture:ClearAllPoints() self.points = {} end
function Texture:SetAllPoints() end
function Texture:SetBlendMode(mode) self.blend = mode end
function Texture:SetRotation(rotation) self.rotation = rotation end
function Texture:SetGradient(orientation, from, to) self.gradient = { orientation, from, to } end
function Texture:SetGradientAlpha(orientation, ...) self.gradientAlpha = { orientation, ... } end
function Texture:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
function Texture:SetAlpha(a) self.alpha = a end
function Texture:Show() self.shown = true end
function Texture:Hide() self.shown = false end
function Texture:SetParent(parent) self.parent = parent end
function Texture:AddMaskTexture() end
function Texture:RemoveMaskTexture() end
function Texture:SetTexCoord() end

FontString.__index = FontString
function FontString.new(parent, layer)
    return setmetatable({ parent = parent, layer = layer, text = "" }, FontString)
end
function FontString:SetText(text) self.text = text end
function FontString:GetText() return self.text end
function FontString:SetFontObject(object) self.font = object end
function FontString:SetFont() end
function FontString:SetJustifyH() end
function FontString:SetJustifyV() end
function FontString:SetWidth(w) self.width = w end
function FontString:GetWidth() return self.width or 0 end
function FontString:SetTextColor(r, g, b) self.color = { r, g, b } end
function FontString:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
function FontString:SetAllPoints() end
function FontString:Show() end
function FontString:Hide() end

Actor.__index = Actor
function Actor.new(name, scene)
    return setmetatable({
        name = name, scene = scene, shown = false, alpha = 0.01,
        scale = 1, x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0,
        modelID = nil, loaded = false, animation = nil,
    }, Actor)
end
function Actor:SetUseCenterForOrigin() end
function Actor:SetAutoDress() end
function Actor:SetModelByFileID(id)
    self.modelID = id
    if M.__failModels then
        self.loaded = false
        self.box = nil
    else
        self.loaded = true
        self.box = { min = { x = -0.5, y = -0.5, z = 0 }, max = { x = 0.5, y = 0.5, z = 6 } }
    end
    return true
end
function Actor:SetModelByCreatureDisplayID(id) return self:SetModelByFileID(id) end
function Actor:IsLoaded() return self.loaded == true and self.modelID ~= nil end
function Actor:GetModelFileID() return self.modelID or 0 end
function Actor:GetActiveBoundingBox()
    local box = self.box
    if not box then return nil end
    return box.min.x, box.min.y, box.min.z, box.max.x, box.max.y, box.max.z
end
function Actor:GetMaxBoundingBox() return self:GetActiveBoundingBox() end
function Actor:SetScale(scale) self.scale = scale end
function Actor:SetPosition(x, y, z) self.x, self.y, self.z = x, y, z end
function Actor:SetYaw(yaw) self.yaw = yaw end
function Actor:SetPitch(pitch) self.pitch = pitch end
function Actor:SetRoll(roll) self.roll = roll end
function Actor:SetAlpha(alpha) self.alpha = alpha end
function Actor:SetAnimation(animation) self.animation = animation end
function Actor:Show() self.shown = true end
function Actor:Hide() self.shown = false end

function M.buildHost()
    local G = {}
    G.__mock = M
    G.pcall = function(fn, ...)
        local pack = { ... }
        local results = { xpcall(function() return fn(unpack(pack)) end, function(err)
            M.__errors[#M.__errors + 1] = debug.traceback(tostring(err), 1)
            return err
        end) }
        return unpack(results)
    end
    G.tostring, G.error, G.assert = tostring, error, assert
    G.type = type
    G.UIParent = Frame.new("UIParent", nil, "Frame")
    G.UIParent.width, G.UIParent.height = 1920, 1080
    G.UISpecialFrames = {}
    G.SlashCmdList = {}
    G.GameFontNormal = { name = "GameFontNormal" }
    G.GameFontNormalSmall = { name = "GameFontNormalSmall" }
    G.GameFontHighlight = { name = "GameFontHighlight" }
    G.GameFontHighlightSmall = { name = "GameFontHighlightSmall" }
    G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) M.__chat[#M.__chat + 1] = text end }
    G.print = function(...)
        local parts = {}
        for index = 1, select("#", ...) do parts[#parts + 1] = tostring(select(index, ...)) end
        M.__chat[#M.__chat + 1] = table.concat(parts)
    end
    G.CreateFrame = function(kind, name, parent, template)
        M.__counts.frames = M.__counts.frames + 1
        local frame = Frame.new(name, parent, kind)
        frame.template = template
        if name then M.__named[name] = frame end
        return frame
    end
    G.CreateColor = function(r, g, b, a) return { r = r or 0, g = g or 0, b = b or 0, a = a or 1 } end
    G.GetTime = function() return M.__clock end
    G.time = function() return math.floor(M.__clock) end
    G.C_Timer = {
        After = function(delay, fn) M.__timers[#M.__timers + 1] = { at = M.__clock + delay, fn = fn } end,
    }
    G.UnitExists = function(unit) return M.__units[unit] ~= nil end
    G.UnitIsPlayer = function(unit) local u = M.__units[unit]; return u ~= nil and u.player == true end
    G.UnitIsUnit = function(a, b)
        if a == b then return true end
        local u = M.__units[b]
        return u ~= nil and u.self == true
    end
    G.UnitName = function(unit) local u = M.__units[unit]; return u and u.name end
    G.TRP3_API = {
        globals = { player_id = "Tester-Realm" },
        RegisterCallback = function(registry, event, callback)
            M.__signal[#M.__signal + 1] = { registry = registry, event = event, callback = callback }
            return { unregister = function() end }
        end,
        utils = { str = { getUnitID = function(unit) local u = M.__units[unit]; return u and u.id end } },
        extended = {
            sendSignal = function(id, value)
                M.__sent[#M.__sent + 1] = { kind = "signal", id = id, value = value }
                return true
            end,
        },
        script = {},
    }
    G.TRP3_Extended = { name = "TRP3_Extended" }
    G.AddOn_TotalRP3 = {
        Communications = {
            registerSubSystemPrefix = function(prefix, callback)
                M.__prefix[#M.__prefix + 1] = { prefix = prefix, callback = callback }
                return { unregister = function() end }
            end,
            sendObject = function(prefix, object, target)
                M.__sent[#M.__sent + 1] = { kind = "object", prefix = prefix, object = object, target = target }
                return true
            end,
        },
    }
    return G
end

local ENV = {
    string = string, table = table, math = math,
    pairs = pairs, ipairs = ipairs, next = next, select = select, unpack = unpack,
    type = type, tonumber = tonumber, tostring = tostring, date = os.date,
}

function M.run(code, args)
    local G = M.__host or M.buildHost()
    M.__host = G
    local env = {}
    for key, value in pairs(ENV) do env[key] = value end
    env.effect = function(...) M.__effects[#M.__effects + 1] = { ... } end
    env.op = function() return nil end
    env.getVar = function() return nil end
    env.setVar = function(target, source, key, value)
        if target and target.object then
            target.object.vars = target.object.vars or {}
            target.object.vars[key] = value
        end
    end
    local chunk = assert(loadstring("return function(args)\n" .. code .. "\nend"))
    setfenv(chunk, env)
    local fn = chunk()
    setfenv(fn, env)
    local callArgs = args or { classID = "0905170116Tnt1", object = { id = "0905170116Tnt1", vars = {} }, custom = {} }
    callArgs._G = G
    local ok, err = xpcall(function() return fn(callArgs) end, function(reason) return debug.traceback(tostring(reason), 1) end)
    if not ok then M.__errors[#M.__errors + 1] = err end
    return G, callArgs
end

function M.host() return M.__host or M.buildHost() end
function M.state() return M.host().TRP3_TentacleFilter end

function M.advance(seconds, step)
    steps = math.max(1, math.floor(seconds / (step or 0.05)))
    for _ = 1, steps do
        M.__clock = M.__clock + (step or 0.05)
        local state = M.state()
        if state and state.filter and state.filter.root and state.filter.root.shown then
            local script = state.filter.root.scripts and state.filter.root.scripts.OnUpdate
            if script then script(state.filter.root, step or 0.05) end
        end
        if state and state.scene and state.scene.root and state.scene.root.shown then
            local script = state.scene.root.scripts and state.scene.root.scripts.OnUpdate
            if script then script(state.scene.root, step or 0.05) end
        end
        if state and state.panel and state.panel.frame and state.panel.frame.shown then
            local script = state.panel.frame.scripts and state.panel.frame.scripts.OnUpdate
            if script then script(state.panel.frame, step or 0.05) end
        end
        for index = #M.__timers, 1, -1 do
            local timer = M.__timers[index]
            if timer.at <= M.__clock then
                table.remove(M.__timers, index)
                timer.fn()
            end
        end
    end
end

function M.signal(id, value, sender)
    for index = 1, #M.__signal do
        local registration = M.__signal[index]
        if registration.event == "TRP3_SIGNAL" then registration.callback(id, value, sender or "Other-Realm") end
    end
end

function M.prefixMessage(message, sender)
    for index = 1, #M.__prefix do
        M.__prefix[index].callback(message, sender or "Other-Realm")
    end
end

function M.ack(sender, payload)
    M.prefixMessage({ k = "ack", p = payload or "v1 on" }, sender or "Other-Realm")
end

function M.textures(frame)
    local total = 0
    if frame and frame.CreateTexture then
        -- Frames are not enumerable; the counter difference is used instead.
    end
    return total
end

function M.target(name, id, isPlayer, isSelf)
    if name == nil then
        M.__units.target = nil
        return
    end
    M.__units.target = { name = name, id = id or (name .. "-Realm"), player = isPlayer ~= false, self = isSelf == true }
end

function M.slash(command)
    local handler = M.host().SlashCmdList["TRP3TENTACLEFILTER"]
    assert(handler, "slash command is not installed")
    handler(command)
end

function M.chat() return M.__chat end
function M.errors() return M.__errors end
function M.sent() return M.__sent end
function M.counts() return M.__counts end
function M.count(kind) return M.__counts[kind] or 0 end
function M.signalCount() return #M.__signal end
function M.prefixCount() return #M.__prefix end
function M.named(name) return M.__named[name] end
function M.installNativeProbe()
    M.host().PlaySpellVisualKit = function(kit, unit) M.__native = { kit, unit } end
end
function M.native() return M.__native end
function M.actors() return M.__actors end
function M.actorCount() return #M.__actors end
function M.failModels(value) M.__failModels = value ~= false end
function M.modelIDs()
    local ids = {}
    for index = 1, #M.__actors do ids[index] = M.__actors[index].modelID end
    return ids
end
function M.reset()
    M.__chat, M.__sent, M.__effects, M.__timers = {}, {}, {}, {}
    M.__signal, M.__prefix = {}, {}
    M.__counts = { frames = 0, textures = 0, fontstrings = 0 }
    M.__errors = {}
    M.__actors = {}
    M.__failModels = false
    M.__named = {}
    M.__units = { player = { name = "Tester", id = "Tester-Realm", self = true } }
    M.__clock = 100
    M.__host = nil
end

return M
