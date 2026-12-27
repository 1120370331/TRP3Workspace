-- Shared helpers: chat output, numbers, configuration codec and the wire payload.
-- Everything WoW-specific is reached through G (= args._G); the TRP3 script
-- sandbox does not provide pcall/error/print, so they are taken from G as well.
return function(M, G)
    local U = {}
    M.util = U

    local CHAT_PREFIX = "|cffb14bff[触手滤镜]|r "

    function U.say(message)
        local text = CHAT_PREFIX .. tostring(message)
        local ok = G.pcall(function()
            local frame = G.DEFAULT_CHAT_FRAME
            if frame and frame.AddMessage then
                frame:AddMessage(text)
            elseif G.print then
                G.print(text)
            end
        end)
        return ok
    end

    function U.now()
        local ok, value = G.pcall(G.GetTime)
        if ok and type(value) == "number" then
            return value
        end
        return 0
    end

    function U.clamp(value, low, high)
        if value < low then return low end
        if value > high then return high end
        return value
    end

    function U.integer(value, fallback, low, high)
        local number = tonumber(value)
        if not number or number ~= number then return fallback end
        number = U.clamp(math.floor(number + 0.5), low, high)
        return number
    end

    function U.playerID()
        local ok, value = G.pcall(function()
            return G.TRP3_API.globals.player_id
        end)
        if ok and type(value) == "string" then return value end
        return nil
    end

    function U.unitLabel(unit)
        local ok, name = G.pcall(G.UnitName, unit)
        if ok and type(name) == "string" and name ~= "" then return name end
        return nil
    end

    local DEFAULT = {
        intensity = 2,  -- 1 = light, 2 = normal, 3 = heavy
        duration = 0,   -- seconds; 0 = keep until the filter is closed
        count = 4,      -- tentacles; 2..6
        kit = 0,        -- optional native spell visual kit id (0 = drawn only)
        original = 0,   -- 1 = try the native visual first
        mode = 1,       -- 1 = real models (ModelScene), 0 = drawn fallback
        pack = 1,       -- model pack index
        scale = 1,      -- model scale multiplier, 0.5..2.5
        spin = 0,       -- extra yaw in degrees, -180..180
        px = 0,
        py = 0,
        hasPos = false,
    }

    function U.defaultConfig()
        local config = {}
        for key, value in pairs(DEFAULT) do config[key] = value end
        return config
    end

    function U.encodeConfig(config)
        return table.concat({
            "v1",
            "i=" .. tostring(config.intensity or DEFAULT.intensity),
            "d=" .. tostring(config.duration or 0),
            "n=" .. tostring(config.count or DEFAULT.count),
            "k=" .. tostring(config.kit or 0),
            "o=" .. tostring(config.original or 0),
            "m=" .. tostring(config.mode or 1),
            "g=" .. tostring(config.pack or 1),
            "s=" .. tostring(math.floor((config.scale or 1) * 100 + 0.5)),
            "r=" .. tostring(math.floor((config.spin or 0) + 0.5)),
            "px=" .. tostring(math.floor((config.px or 0) + 0.5)),
            "py=" .. tostring(math.floor((config.py or 0) + 0.5)),
        }, ";")
    end

    local function applyPair(config, key, value)
        local number = tonumber(value)
        if not number then return end
        if key == "i" then
            config.intensity = U.integer(number, 2, 1, 3)
        elseif key == "d" then
            config.duration = (number <= 0) and 0 or U.integer(number, 20, 1, 120)
        elseif key == "n" then
            config.count = U.integer(number, 4, 2, 6)
        elseif key == "k" then
            config.kit = U.integer(number, 0, 0, 9999999)
        elseif key == "o" then
            config.original = (number == 1) and 1 or 0
        elseif key == "m" then
            config.mode = (number == 0) and 0 or 1
        elseif key == "g" then
            config.pack = U.integer(number, 1, 1, 9)
        elseif key == "s" then
            config.scale = U.clamp(number / 100, 0.5, 2.5)
        elseif key == "r" then
            config.spin = U.clamp(number, -180, 180)
        elseif key == "px" then
            config.px = number
            config.hasPos = true
        elseif key == "py" then
            config.py = number
            config.hasPos = true
        end
    end

    function U.decodeConfig(text, base)
        local config = base or U.defaultConfig()
        if type(text) ~= "string" then return config end
        for token in string.gmatch(text, "[^;]+") do
            local key, value = string.match(token, "^(%a+)=(%-?%d+)$")
            if key then applyPair(config, key, value) end
        end
        return config
    end

    -- Wire format is a short, human readable string so campaign authors can
    -- compose it by hand inside a "Send signal" effect.
    function U.payload(config, action)
        return table.concat({
            "v1 " .. tostring(action),
            "i=" .. tostring(config.intensity),
            "d=" .. tostring(config.duration),
            "n=" .. tostring(config.count),
            "k=" .. tostring(config.kit),
            "m=" .. tostring(config.mode or 1),
            "g=" .. tostring(config.pack or 1),
        }, " ")
    end

    function U.parsePayload(text)
        if type(text) ~= "string" then return nil end
        local tokens = {}
        for token in string.gmatch(text, "%S+") do tokens[#tokens + 1] = token end
        if #tokens < 1 then return nil end
        if tokens[1] == "v1" then table.remove(tokens, 1) end
        local action = tokens[1]
        if action ~= "on" and action ~= "off" and action ~= "ping" then return nil end
        local config = U.defaultConfig()
        for index = 2, #tokens do
            local key, value = string.match(tokens[index], "^(%a+)=(%-?%d+)$")
            if key then applyPair(config, key, value) end
        end
        return action, config
    end

    function U.describe(config)
        local intensity = ({ "弱", "中", "强" })[config.intensity] or "中"
        local duration = (config.duration or 0) <= 0 and "直到关闭" or (tostring(config.duration) .. " 秒")
        local mode = (config.mode or 1) == 1 and "真实模型" or "自绘"
        return string.format("%s / 强度 %s / 时长 %s / 触手 %d", mode, intensity, duration, config.count or 4)
    end
end
