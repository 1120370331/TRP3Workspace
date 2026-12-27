-- Compact control console: local preview, remote activation and the four
-- parameters shared by both paths. Stored on the item instance when possible.
return function(M, G)
    local P = {}
    M.panel = P

    local WIDTH, HEIGHT = 348, 508
    local PANEL_NAME = "TRP3TentacleFilterPanel"
    local DURATIONS = { 10, 30, 60, 0 }
    local INTENSITIES = { "弱", "中", "强" }

    local function state()
        local root = M.state
        root.panel = root.panel or {}
        return root.panel
    end

    local function border(parent, thickness, r, g, b, a)
        local top = parent:CreateTexture(nil, "BORDER")
        top:SetColorTexture(r, g, b, a)
        top:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        top:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
        top:SetHeight(thickness)
        local bottom = parent:CreateTexture(nil, "BORDER")
        bottom:SetColorTexture(r, g, b, a)
        bottom:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
        bottom:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
        bottom:SetHeight(thickness)
        local left = parent:CreateTexture(nil, "BORDER")
        left:SetColorTexture(r, g, b, a)
        left:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
        left:SetWidth(thickness)
        local right = parent:CreateTexture(nil, "BORDER")
        right:SetColorTexture(r, g, b, a)
        right:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
        right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
        right:SetWidth(thickness)
    end

    local function applyFont(line, font)
        local object = G[font] or G.GameFontNormal
        if object then G.pcall(line.SetFontObject, line, object) end
    end

    local function label(parent, text, font, x, y, width, color)
        local line = parent:CreateFontString(nil, "ARTWORK")
        applyFont(line, font)
        line:SetJustifyH("LEFT")
        if width then line:SetWidth(width) end
        line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        if color then line:SetTextColor(color[1], color[2], color[3]) end
        line:SetText(text)
        return line
    end

    local function buttonFrame(parent)
        local templates = { "UIPanelButtonTemplate", "UIPanelButtonTemplate2" }
        for index = 1, #templates do
            local ok, frame = G.pcall(G.CreateFrame, "Button", nil, parent, templates[index])
            if ok and frame then return frame, true end
        end
        local frame = G.CreateFrame("Button", nil, parent)
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints(frame)
        background:SetColorTexture(0.16, 0.07, 0.28, 0.92)
        local caption = frame:CreateFontString(nil, "OVERLAY")
        applyFont(caption, "GameFontNormalSmall")
        caption:SetPoint("CENTER", frame, "CENTER", 0, 0)
        frame.caption = caption
        return frame, false
    end

    local function button(parent, text, x, y, width, onClick)
        local control, hasTemplate = buttonFrame(parent)
        if hasTemplate then
            G.pcall(control.SetText, control, text)
        elseif control.caption then
            control.caption:SetText(text)
        end
        control:SetSize(width or 152, 24)
        control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        control:SetScript("OnClick", onClick)
        return control
    end

    local function closeButton(parent)
        local ok, control = G.pcall(G.CreateFrame, "Button", nil, parent, "UIPanelCloseButton")
        if ok and control then
            control:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -4)
            control:SetScript("OnClick", function() P.close() end)
            return control
        end
        local plain = G.CreateFrame("Button", nil, parent)
        plain:SetSize(20, 20)
        plain:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -4)
        local caption = plain:CreateFontString(nil, "OVERLAY")
        applyFont(caption, "GameFontNormalSmall")
        caption:SetPoint("CENTER", plain, "CENTER", 0, 0)
        caption:SetText("X")
        plain:SetScript("OnClick", function() P.close() end)
        return plain
    end

    local function durationIndex(config)
        for index = 1, #DURATIONS do
            if DURATIONS[index] == (config.duration or 0) then return index end
        end
        return 2
    end

    local function create()
        local root = G.CreateFrame("Frame", PANEL_NAME, G.UIParent)
        root:SetSize(WIDTH, HEIGHT)
        P.skin(root)
        return root
    end

    function P.skin(root)
        root:SetFrameStrata("FULLSCREEN_DIALOG")
        root:SetFrameLevel(500)
        root:SetClampedToScreen(true)
        root:SetMovable(true)
        root:EnableMouse(true)
        root:RegisterForDrag("LeftButton")
        root:SetScript("OnDragStart", function(self) self:StartMoving() end)
        root:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            P.savePosition()
        end)
        local background = root:CreateTexture(nil, "BACKGROUND")
        background:SetColorTexture(0.055, 0.025, 0.100, 0.950)
        background:SetAllPoints(root)
        border(root, 1, 0.520, 0.240, 0.860, 0.450)
        border(root, 1, 0.000, 0.000, 0.000, 0.600)
    end

    function P.savePosition()
        local s = state()
        if not s.frame then return end
        local frame = s.frame
        local left, top = frame:GetLeft(), frame:GetTop()
        local screenWidth, screenHeight = G.UIParent:GetWidth(), G.UIParent:GetHeight()
        if left and top and screenWidth and screenHeight then
            local config = M.state.cfg
            config.px = left + frame:GetWidth() * 0.5 - screenWidth * 0.5
            config.py = top - frame:GetHeight() * 0.5 - screenHeight * 0.5
            config.hasPos = true
            if M.saveConfig then M.saveConfig() end
        end
    end

    function P.refresh()
        local s = state()
        if not s.frame or not s.frame:IsShown() then return end
        local config = M.state.cfg
        s.receive:SetText("接收：" .. M.protocol.status())
        local target = "无"
        if G.UnitExists("target") then
            local name = M.util.unitLabel("target") or "未知"
            target = name .. (G.UnitIsPlayer("target") and "（玩家）" or "（非玩家）")
        end
        s.target:SetText("目标：" .. target)
        local status
        if M.display.isActive() then
            local remaining = M.display.remaining()
            status = remaining > 0 and ("运行中，剩余 " .. math.floor(remaining + 0.5) .. " 秒") or "运行中（直到关闭）"
        else
            status = "未开启"
        end
        s.status:SetText("状态：" .. status .. " · " .. M.display.status())
        s.intensity:SetText(INTENSITIES[config.intensity] or "中")
        local duration = config.duration or 0
        s.duration:SetText(duration <= 0 and "直到关闭" or (tostring(duration) .. " 秒"))
        s.count:SetText(tostring(config.count or 4))
        s.mode:SetText((config.mode or 1) == 1 and "真实模型" or "自绘")
        local pack = M.scene and M.scene.pack(config.pack or 1)
        s.pack:SetText(pack and pack.name or "—")
    end

    function P.change(key, direction)
        local config = M.state.cfg
        if key == "intensity" then
            config.intensity = ((config.intensity or 2) - 1 + direction) % 3 + 1
        elseif key == "count" then
            config.count = M.util.integer((config.count or 4) + direction, 4, 2, 6)
        elseif key == "duration" then
            local index = durationIndex(config)
            index = (index - 1 + direction) % #DURATIONS + 1
            config.duration = DURATIONS[index]
        elseif key == "mode" then
            config.mode = (direction > 0) and 1 or 0
        elseif key == "pack" then
            local count = M.scene and #M.scene.PACKS or 1
            config.pack = ((config.pack or 1) - 1 + direction) % count + 1
        end
        if M.saveConfig then M.saveConfig() end
        M.display.sync(config)
        P.refresh()
    end

    function P.open()
        if not G.UIParent then return nil end
        local s = state()
        if not s.frame then
            s.frame = create()
            local frame = s.frame
            label(frame, "虚空触手滤镜", "GameFontNormal", 16, -12)
            label(frame, "默许宝石风格 · 屏幕滤镜", "GameFontNormalSmall", 16, -31, nil, { 0.62, 0.48, 0.82 })
            closeButton(frame)
            s.receive = label(frame, "接收：未待命", "GameFontNormalSmall", 16, -54, 318)
            s.target = label(frame, "目标：无", "GameFontNormalSmall", 16, -72, 318)
            s.status = label(frame, "状态：未开启", "GameFontNormalSmall", 16, -90, 318, { 0.72, 0.62, 0.92 })
            local divider = frame:CreateTexture(nil, "ARTWORK")
            divider:SetColorTexture(0.42, 0.20, 0.72, 0.45)
            divider:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -110)
            divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -110)
            divider:SetHeight(1)
            button(frame, "本机开启", 16, -126, 152, function()
                M.display.start(M.state.cfg, "panel")
                M.util.say("已在本机开启：" .. M.util.describe(M.state.cfg))
                P.refresh()
            end)
            button(frame, "本机停止", 176, -126, 152, function()
                M.display.stop()
                P.refresh()
            end)
            button(frame, "对目标开启", 16, -158, 152, function()
                local ok, reason = M.protocol.send("on", M.state.cfg)
                M.util.say(reason or (ok and "已发送" or "发送失败"))
                P.refresh()
            end)
            button(frame, "对目标停止", 176, -158, 152, function()
                local ok, reason = M.protocol.send("off", M.state.cfg)
                M.util.say(reason or (ok and "已发送" or "发送失败"))
                P.refresh()
            end)
            label(frame, "参数", "GameFontNormal", 16, -200, nil, { 0.72, 0.62, 0.92 })
            local rows = {
                { key = "intensity", text = "强度", y = -222 },
                { key = "duration", text = "时长", y = -250 },
                { key = "count", text = "触手", y = -278 },
                { key = "mode", text = "显示", y = -306 },
                { key = "pack", text = "模型组", y = -334 },
            }
            for index = 1, #rows do
                local row = rows[index]
                label(frame, row.text, "GameFontNormalSmall", 16, row.y + 4, 80, { 0.80, 0.74, 0.94 })
                button(frame, "<", 116, row.y, 24, function() P.change(row.key, -1) end)
                local value = frame:CreateFontString(nil, "ARTWORK")
                applyFont(value, "GameFontNormalSmall")
                value:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, row.y + 4)
                value:SetWidth(74)
                value:SetJustifyH("CENTER")
                button(frame, ">", 230, row.y, 24, function() P.change(row.key, 1) end)
                s[row.key] = value
            end
            button(frame, "使用说明", 16, -370, 100, function()
                if type(effect) == "function" then
                    G.pcall(effect, "document_show", M.state.args, M.ROOT .. " help")
                end
            end)
            button(frame, "重置参数", 176, -370, 100, function()
                if M.resetConfig then M.resetConfig() end
                P.refresh()
            end)
            label(frame, "默认使用真实触手模型；模型不加载时自动回退自绘，也可用“显示”切换。时长可选“直到关闭”。选中玩家后点“对目标开启”，对方需在本次登录内使用过本道具（已待命）。剧本可用“发送信号”：ID 填 TTFL，值填 v1 on i=2 d=0 n=4 k=0 m=1 g=1。", "GameFontNormalSmall", 16, -402, 316, { 0.62, 0.58, 0.72 })
            local tick = 0
            frame:SetScript("OnUpdate", function(_, elapsed)
                tick = tick + (elapsed or 0)
                if tick > 0.25 then
                    tick = 0
                    P.refresh()
                    M.protocol.tick()
                end
            end)
            if G.UISpecialFrames then
                local listed = false
                for index = 1, #G.UISpecialFrames do
                    if G.UISpecialFrames[index] == PANEL_NAME then listed = true end
                end
                if not listed then table.insert(G.UISpecialFrames, PANEL_NAME) end
            end
        end
        local frame = s.frame
        local config = M.state.cfg
        frame:ClearAllPoints()
        if config.hasPos then
            frame:SetPoint("CENTER", G.UIParent, "CENTER", config.px or 0, config.py or 0)
        else
            frame:SetPoint("CENTER", G.UIParent, "CENTER", math.min(380, (G.UIParent:GetWidth() or 1200) * 0.28), 0)
        end
        frame:Show()
        P.refresh()
        return frame
    end

    function P.close()
        local s = state()
        if s.frame then s.frame:Hide() end
    end

    function P.toggle()
        local s = state()
        if s.frame and s.frame:IsShown() then
            P.close()
        else
            P.open()
        end
    end
end


