return function(M, G)
    local function fill(frame, layer, r, g, b, a)
        local texture = frame:CreateTexture(nil, layer)
        texture:SetAllPoints(frame)
        texture:SetColorTexture(r, g, b, a)
        return texture
    end

    local function caption(frame, font, point, x, y, text)
        local label = frame:CreateFontString(nil, "OVERLAY", font)
        label:SetPoint(point, frame, point, x, y)
        label:SetText(text)
        return label
    end

    function M.createToolbar(root, cast)
        local panel = G.CreateFrame("Frame", nil, root)
        panel:Hide()
        panel:SetSize(376, 124)
        panel:SetPoint("BOTTOM", root, "BOTTOM", 0, 176)
        panel:SetFrameStrata("DIALOG")
        panel:SetClampedToScreen(true)
        panel:SetMovable(true)
        panel:EnableMouse(true)
        panel:RegisterForDrag("LeftButton")
        panel:SetScript("OnDragStart", panel.StartMoving)
        panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
        fill(panel, "BACKGROUND", 0.28, 0.37, 0.44, 1)
        local inside = fill(panel, "BORDER", 0.057, 0.078, 0.11, 0.98)
        inside:ClearAllPoints()
        inside:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -1)
        inside:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -1, 1)

        local title = caption(panel, "GameFontNormalLarge", "TOPLEFT", 14, -11, "施法工具栏")
        title:SetTextColor(0.87, 0.94, 0.99)
        local close = G.CreateFrame("Button", nil, panel)
        close:SetSize(25, 25)
        close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, -5)
        close:RegisterForClicks("LeftButtonUp")
        local closeLabel = caption(close, "GameFontNormalLarge", "CENTER", 0, 0, "×")
        closeLabel:SetTextColor(0.65, 0.74, 0.81)
        close:SetScript("OnEnter", function() closeLabel:SetTextColor(1, 1, 1) end)
        close:SetScript("OnLeave", function() closeLabel:SetTextColor(0.65, 0.74, 0.81) end)
        close:SetScript("OnClick", function() panel:Hide() end)

        local status = caption(panel, "GameFontHighlightSmall", "BOTTOMLEFT", 14, 12, "选择要施放的特效")
        local coordinates = caption(panel, "GameFontHighlightSmall", "BOTTOMRIGHT", -14, 12, "")
        coordinates:SetTextColor(unpack(M.spells[1].color))
        local buttons = {}
        local active
        for index, spell in ipairs(M.spells) do
            local button = G.CreateFrame("Button", nil, panel)
            button:SetSize(112, 48)
            button:SetPoint("TOPLEFT", panel, "TOPLEFT", 14 + (index - 1) * 118, -39)
            button:RegisterForClicks("LeftButtonUp")
            local background = fill(button, "BACKGROUND", 0.10, 0.14, 0.19, 1)
            local bar = button:CreateTexture(nil, "OVERLAY")
            bar:SetHeight(2)
            bar:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
            bar:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
            bar:SetColorTexture(unpack(spell.color))
            local icon = button:CreateTexture(nil, "ARTWORK")
            icon:SetSize(28, 28)
            icon:SetPoint("LEFT", button, "LEFT", 8, 0)
            icon:SetTexture("Interface\\Icons\\" .. spell.icon)
            icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            caption(button, "GameFontHighlight", "TOPLEFT", 43, -9, spell.name)
            local kind = caption(button, "GameFontHighlightSmall", "BOTTOMLEFT", 43, 8, spell.kind)
            kind:SetTextColor(unpack(spell.color))

            local function paint()
                local selected = active == index
                local highlighted = selected or button:IsMouseOver()
                local r, g, b = unpack(spell.color)
                background:SetColorTexture(0.085 + r * (highlighted and 0.17 or 0.035),
                    0.115 + g * (highlighted and 0.17 or 0.035), 0.16 + b * (highlighted and 0.17 or 0.035), 1)
                bar:SetAlpha(selected and 1 or (highlighted and 0.74 or 0.4))
            end

            button:SetScript("OnEnter", paint)
            button:SetScript("OnLeave", paint)
            button:SetScript("OnClick", function() cast(index) end)
            buttons[index] = paint
            paint()
        end

        return {
            frame = panel,
            setStatus = function(text, color)
                status:SetText(text)
                status:SetTextColor(unpack(color or {0.69, 0.77, 0.84}))
            end,
            setCoordinates = function(text) coordinates:SetText(text) end,
            select = function(index)
                active = index
                for _, paint in ipairs(buttons) do paint() end
            end,
        }
    end
end
