-- Transport for remote activation.
--   * direct addon channel (prefix TTFL) for an immediate command + ack
--   * native TRP3 signal ("TTFL") so campaign workflows can send the same
--     command through a "Send signal" effect without knowing the transport
-- Both carry the compact payload produced by M.util.payload.
return function(M, G)
    local P = {}
    M.protocol = P

    local PREFIX = "TTFL"
    local SIGNAL = "TTFL"
    local MIN_INTERVAL = 1.5

    local function state()
        local root = M.state
        root.protocol = root.protocol or {}
        return root.protocol
    end

    function P.apply(action, config, origin)
        if action == "off" then
            M.display.stop()
            return
        end
        if action == "ping" then
            return
        end
        M.display.start(config, origin)
    end

    function P.receive(text, sender, viaSignal)
        local action, config = M.util.parsePayload(text)
        if not action then return false, "bad_payload" end
        local s = state()
        local now = M.util.now()
        -- "off" always applies: a stuck overlay must never be rate-limited.
        if action ~= "off" and now - (s.lastApply or -100) < MIN_INTERVAL then return false, "rate_limited" end
        s.lastApply = now
        s.lastSender = sender
        s.lastSignal = viaSignal
        if action == "on" and M.state.cfg then
            local current = M.state.cfg
            current.intensity = config.intensity
            current.duration = config.duration
            current.count = config.count
            current.kit = config.kit
            current.mode = config.mode
            current.pack = config.pack
        end
        P.apply(action, config, sender or "remote")
        if M.panel and M.panel.refresh then G.pcall(M.panel.refresh) end
        return true
    end

    function P.arm()
        local s = state()
        if s.armed then return true end
        local signalOK = G.pcall(function()
            G.TRP3_API.RegisterCallback(G.TRP3_Extended, "TRP3_SIGNAL", function(id, value, sender)
                if type(id) ~= "string" or string.upper(id) ~= SIGNAL then return end
                if type(value) ~= "string" then return end
                P.receive(value, sender or "?", true)
            end)
        end)
        local communications = G.AddOn_TotalRP3 and G.AddOn_TotalRP3.Communications
        local prefixOK = false
        if communications and communications.registerSubSystemPrefix then
            prefixOK = G.pcall(function()
                communications.registerSubSystemPrefix(PREFIX, function(message, sender)
                    if type(message) ~= "table" then return end
                    if message.k == "cmd" and type(message.p) == "string" then
                        local applied = P.receive(message.p, sender or "?", false)
                        if applied and sender and sender ~= M.util.playerID() and communications.sendObject then
                            G.pcall(communications.sendObject, PREFIX, { k = "ack", p = message.p }, sender)
                        end
                    elseif message.k == "ack" then
                        local pending = s.pending
                        if pending and (not pending.id or pending.id == sender) then
                            s.pending = nil
                            M.util.say("目标已响应，滤镜信号已送达。")
                        end
                    end
                end)
            end)
        end
        s.armed = signalOK or prefixOK
        s.signal = signalOK
        s.prefix = prefixOK
        return s.armed
    end

    function P.status()
        local s = state()
        if not s.armed then return "未待命" end
        local parts = {}
        if s.signal then parts[#parts + 1] = "TRP3 信号" end
        if s.prefix then parts[#parts + 1] = "直连通道" end
        return "已待命（" .. table.concat(parts, " + ") .. "，本次登录有效）"
    end

    function P.send(action, config)
        local target = "target"
        local exists, isPlayer = G.UnitExists(target), G.UnitIsPlayer(target)
        if not exists then return false, "请先选中一个玩家" end
        if not isPlayer then return false, "目标不是玩家" end
        local id
        G.pcall(function()
            id = G.TRP3_API.utils.str.getUnitID(target)
        end)
        local payload = M.util.payload(config, action)
        if G.UnitIsUnit("player", target) then
            P.receive(payload, id or M.util.playerID() or "self", false)
            return true, "已在本机应用"
        end
        local delivered = false
        local communications = G.AddOn_TotalRP3 and G.AddOn_TotalRP3.Communications
        if communications and communications.sendObject and id then
            local ok = G.pcall(communications.sendObject, PREFIX, { k = "cmd", p = payload }, id)
            delivered = ok and true or delivered
        end
        local signalled = G.pcall(G.TRP3_API.extended.sendSignal, SIGNAL, payload)
        if not delivered and not signalled then return false, "发送失败" end
        state().pending = { id = id, at = M.util.now(), action = action }
        return true, "已发送，等待目标响应…"
    end

    function P.tick()
        local s = state()
        local pending = s.pending
        if pending and M.util.now() - (pending.at or 0) > 2.5 then
            s.pending = nil
            M.util.say("未收到目标回应：对方可能未待命（需在本次登录内使用过本道具），或不在插件消息范围内。")
        end
    end
end
