-- Entry point. The item's onUse workflow runs: secure_macro -> 0.1s delay ->
-- this bundle, so args._G exists only for this root item and only once.
return function(M, G)
    local function say(message) M.util.say(message) end

    -- Display coordinator: real models first, drawn overlay as the fallback.
    M.display = {}
    function M.display.start(config, origin)
        if (config.mode or 1) == 1 and M.scene then
            M.filter.stop(true)
            local ok = M.scene.start(config, origin)
            if ok then return true, "model" end
        end
        if M.scene then M.scene.stop(true) end
        M.filter.start(config, origin)
        return true, "drawn"
    end
    function M.display.stop(immediate)
        if M.scene then M.scene.stop(immediate) end
        M.filter.stop(immediate)
    end
    function M.display.isActive()
        if M.scene and M.scene.isActive() then return true end
        return M.filter.isActive()
    end
    function M.display.remaining()
        if M.scene and M.scene.isActive() then return M.scene.remaining() end
        return M.filter.remaining()
    end
    function M.display.sync(config)
        if not M.display.isActive() then return end
        local modelActive = M.scene and M.scene.isActive()
        if (config.mode or 1) == 1 then
            if not modelActive then
                M.filter.stop(true)
                M.scene.start(config, "panel")
            elseif M.state.scene and M.state.scene.signature ~= M.scene.signature(config) then
                M.scene.start(config, "panel")
            else
                M.scene.apply(config)
            end
        else
            if modelActive then M.scene.stop(true) end
            M.filter.start(config, "panel")
        end
    end
    function M.display.status()
        if (M.state.cfg.mode or 1) == 1 then
            return M.scene.status()
        end
        return "自绘"
    end

    function M.saveConfig()
        local args = M.state.args
        if not args or type(setVar) ~= "function" then return end
        local text = M.util.encodeConfig(M.state.cfg)
        if text == M.state.saved then return end
        M.state.saved = text
        G.pcall(setVar, args, "o", "TTFL_CFG", text)
    end

    function M.resetConfig()
        local defaults = M.util.defaultConfig()
        local config = M.state.cfg
        for key in pairs(config) do config[key] = nil end
        for key, value in pairs(defaults) do config[key] = value end
        M.saveConfig()
        M.display.sync(config)
        say("参数已重置：" .. M.util.describe(config))
    end

    local function loadConfig(args)
        local text
        if args and args.object and args.object.vars then text = args.object.vars.TTFL_CFG end
        local config = M.util.defaultConfig()
        if type(text) == "string" then M.util.decodeConfig(text, config) end
        return config, text
    end

    local function status()
        say("接收：" .. M.protocol.status())
        say("参数：" .. M.util.describe(M.state.cfg))
        say("显示：" .. M.display.status())
        if M.display.isActive() then
            local remaining = M.display.remaining()
            say("本机状态：运行中" .. (remaining > 0 and ("（剩余 " .. math.floor(remaining + 0.5) .. " 秒）") or "（直到关闭）"))
        else
            say("本机状态：未开启")
        end
    end

    local function handleSlash(command)
        local text = string.lower(command or "")
        local word, rest = string.match(text, "^(%S*)%s*(.-)$")
        local config = M.state.cfg
        if word == "" or word == "panel" then
            M.panel.toggle()
        elseif word == "on" then
            M.display.start(config, "panel")
            say("已开启：" .. M.util.describe(config))
        elseif word == "off" then
            M.display.stop()
            say("已关闭本机滤镜。")
        elseif word == "send" then
            local ok, reason = M.protocol.send(rest == "off" and "off" or "on", config)
            say(reason or (ok and "已发送" or "发送失败"))
        elseif word == "stop" then
            local ok, reason = M.protocol.send("off", config)
            say(reason or (ok and "已发送" or "发送失败"))
        elseif word == "mode" then
            if rest == "drawn" or rest == "自绘" or rest == "0" then
                config.mode = 0
            elseif rest == "model" or rest == "模型" or rest == "1" then
                config.mode = 1
            else
                config.mode = (config.mode or 1) == 1 and 0 or 1
            end
            M.saveConfig()
            M.display.sync(config)
            say("显示模式：" .. ((config.mode or 1) == 1 and "真实模型" or "自绘"))
        elseif word == "pack" then
            local count = #M.scene.PACKS
            local index = tonumber(rest)
            if index then
                config.pack = M.util.integer(index, 1, 1, count)
            else
                config.pack = ((config.pack or 1) % count) + 1
            end
            M.saveConfig()
            M.display.sync(config)
            say("模型组 " .. tostring(config.pack) .. "：" .. M.scene.pack(config.pack).name)
        elseif word == "size" then
            config.scale = M.util.clamp(tonumber(rest) or 1, 0.5, 2.5)
            M.saveConfig()
            M.display.sync(config)
            say(string.format("模型大小 ×%.2f", config.scale))
        elseif word == "spin" then
            config.spin = M.util.clamp(tonumber(rest) or 0, -180, 180)
            M.saveConfig()
            M.display.sync(config)
            say("模型额外旋转 " .. tostring(math.floor(config.spin)) .. "°")
        elseif word == "kit" then
            config.kit = M.util.integer(rest, 0, 0, 9999999)
            M.saveConfig()
            say("原版视觉 Kit ID = " .. tostring(config.kit) .. "（0 表示不尝试）")
        elseif word == "original" then
            config.original = (rest == "on" or rest == "1") and 1 or 0
            M.saveConfig()
            say("原版视觉优先：" .. (config.original == 1 and "开" or "关"))
        elseif word == "reset" then
            M.resetConfig()
        elseif word == "status" then
            status()
        else
            say("命令：/ttfl [面板|on|off|send|stop|mode model/drawn|pack <n>|size <x>|spin <deg>|kit <id>|original on/off|reset|status]")
        end
    end

    local function installSlash()
        if M.state.slash then return end
        M.state.slash = true
        G.SLASH_TRP3TENTACLEFILTER1 = "/ttfl"
        G.SLASH_TRP3TENTACLEFILTER2 = "/tentaclefilter"
        G.SlashCmdList = G.SlashCmdList or {}
        G.SlashCmdList["TRP3TENTACLEFILTER"] = function(command)
            G.pcall(handleSlash, command)
        end
    end

    function M.teardown()
        local st = M.state
        if M.scene and M.scene.stop then M.scene.stop(true) end
        if M.filter and M.filter.stop then M.filter.stop(true) end
        if st.panel and st.panel.frame then st.panel.frame:Hide() end
        if st.filter and st.filter.root then st.filter.root:Hide() end
        if st.scene and st.scene.root then st.scene.root:Hide() end
        st.panel, st.filter, st.scene = nil, nil, nil
    end

    function M.boot(args)
        if type(args) ~= "table" then return end
        local st = M.state
        st.args = args
        if st.build and st.build ~= M.BUILD then M.teardown() end
        st.build = M.BUILD
        if not st.cfg then
            local config, text = loadConfig(args)
            st.cfg = config
            st.saved = text
        end
        if args.classID and args.classID ~= M.ROOT then
            say("道具上下文不匹配（期望 " .. M.ROOT .. "，实际 " .. tostring(args.classID) .. "）。")
            return
        end
        if M.scene and not st.sceneHook then
            st.sceneHook = true
            M.scene.onFail = function()
                M.util.say("真实模型加载失败，已回退自绘触手；可用 /ttfl pack 换一组模型。")
                M.scene.stop(true)
                M.filter.start(M.state.cfg, "fallback")
            end
        end
        M.protocol.arm()
        installSlash()
        M.panel.open()
        if not st.greeted then
            st.greeted = true
            say("控制台已打开。远程接收：" .. M.protocol.status())
            say("默认使用游戏内真实触手模型（ModelScene）；模型不加载时自动回退自绘。时长可设为“直到关闭”。")
        end
        if not args.object then
            say("当前不是背包使用上下文：请把道具添加到 TRP3 背包后右键使用。")
        end
    end
end
