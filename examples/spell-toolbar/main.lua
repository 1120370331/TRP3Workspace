return function(M, G)
    local pickerName = "TRP3SpellToolbarPointPicker"
    local readyText = "选择要施放的特效"
    local aimText = "左键落点 · 右键或 Esc 取消"
    local snapText = "已吸附导航点 · 左键确认"
    local warning = {1, 0.67, 0.51}
    local scene = M.scene
    local ground = M.ground
    local isSecret = scene.isSecret

    local function isVisible(frame)
        if isSecret(frame) or not frame then return false end
        local ok, visible = G.pcall(frame.IsVisible, frame)
        return ok and not isSecret(visible) and visible == true
    end

    local function nameplate(unit)
        local api = G.C_NamePlate
        if not api then return end
        local ok, plate = G.pcall(api.GetNamePlateForUnit, unit)
        if ok and isVisible(plate) then return plate end
    end

    local function targetPortrait()
        local target = G.TargetFrame
        if not isVisible(target) then return end
        local container = target.TargetFrameContainer
        local portrait = (container and container.Portrait) or G.TargetFramePortrait
        return isVisible(portrait) and portrait or target
    end

    local function cursorPosition(root)
        local x, y = G.GetCursorPosition()
        local scale, width, height = root:GetEffectiveScale(), root:GetWidth(), root:GetHeight()
        local left, bottom = root:GetLeft(), root:GetBottom()
        if not left or not bottom or scale <= 0 or width <= 0 or height <= 0 then return end
        local u = (x / scale - left) / width
        local v = (y / scale - bottom) / height
        if u >= 0 and u <= 1 and v >= 0 and v <= 1 then return u, v end
    end

    local function placeAt(frame, root, u, v)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", root, "BOTTOMLEFT", u * root:GetWidth(), v * root:GetHeight())
    end

    local function aimPoint(root, u, v, nav)
        if nav then
            local dx = (nav.u - u) * root:GetWidth()
            local dy = (nav.v - v) * root:GetHeight()
            if dx * dx + dy * dy <= 36 * 36 then
                return nav.u, nav.v, nav
            end
        end
        return u, v
    end

    local function coordinates(u, v, nav)
        if nav then
            local mapPosition = string.format("地图 %.1f, %.1f", nav.x * 100, nav.y * 100)
            return nav.distance and (mapPosition .. string.format(" · %.0f 码", nav.distance)) or mapPosition
        end
        return string.format("X %.1f%%   Y %.1f%%", u * 100, (1 - v) * 100)
    end

    local function createUI()
        local root = G.UIParent
        local layer = G.CreateFrame("Frame", nil, root)
        layer:SetAllPoints(root)
        layer:SetFrameStrata("HIGH")
        local effects = M.newEffects(layer)

        local picker = G[pickerName]
        if not picker then
            picker = G.CreateFrame("Button", pickerName, root)
            picker:Hide()
            picker:SetAllPoints(root)
            picker:SetFrameStrata("HIGH")
            picker:SetFrameLevel(layer:GetFrameLevel() + 5)
            picker:EnableMouse(true)
            picker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            table.insert(G.UISpecialFrames, pickerName)
        end
        local reticle = M.createReticle(picker)
        local toolbar
        local point, pointLabel
        local aimSample, aimElapsed, wasSnapped = nil, 0, false
        local anchors = {}
        local renderElapsed, anchorElapsed = 0, 0
        local environment, targetDistance

        local function updateAnchor(index, frame)
            local plate = nameplate(index == 2 and "target" or "player")
            local fallback = index == 2 and targetPortrait() or (index == 3 and root or nil)
            local previous = anchors[index]
            if previous and previous.plate == plate and previous.fallback == fallback then return previous.mode end

            -- The client moves the nameplate. Avoid reading its restricted geometry.
            frame:ClearAllPoints()
            local mode
            if plate and G.pcall(frame.SetPoint, frame, "CENTER", plate, "CENTER") then
                mode = "plate"
            elseif fallback then
                frame:ClearAllPoints()
                if G.pcall(frame.SetPoint, frame, "CENTER", fallback, "CENTER") then mode = "fallback" end
            end
            anchors[index] = {plate = plate, fallback = fallback, mode = mode}
            return mode
        end

        local function viewFor(index, frame)
            if index == 1 then
                if point.waypoint then
                    local nav = scene.waypoint(root)
                    local wp = point.waypoint
                    if not nav or nav.map ~= wp.map or nav.x ~= wp.x or nav.y ~= wp.y then return end
                    placeAt(frame, root, nav.u, nav.v)
                    return scene.view(environment, nav.v, nav.distance, false, nav.occluded)
                elseif point.world then
                    local camera = ground.camera(root, point.camera, scene.waypoint(root))
                    if not camera or camera.map ~= point.world.map then return end
                    point.camera = camera
                    local u, v, depth, tilt = ground.project(camera, point.world)
                    if not u then return end
                    placeAt(frame, root, u, v)
                    return scene.view(environment, v, nil, false, false, depth, tilt)
                end
                return scene.view(environment, point.v)
            elseif index == 2 then
                local onPortrait = anchors[2].mode == "fallback"
                return scene.view(environment, 0.46, targetDistance, onPortrait)
            end
            return scene.view(environment, 0.33)
        end

        local function onUpdate(_, elapsed)
            renderElapsed, anchorElapsed = renderElapsed + elapsed, anchorElapsed + elapsed
            if anchorElapsed >= 0.12 then
                anchorElapsed = 0
                environment = scene.environment()
                targetDistance = effects.activeFrame(2) and scene.targetDistance()
                for index = 2, 3 do
                    local frame = effects.activeFrame(index)
                    if frame and not updateAnchor(index, frame) then effects.stop(index) end
                end
            end
            local render = renderElapsed >= 1 / 40
            if render then renderElapsed = 0 end
            if not effects.step(elapsed, render, viewFor) then layer:SetScript("OnUpdate", nil) end
        end

        local function play(index)
            environment = scene.environment()
            if index == 2 then targetDistance = scene.targetDistance() end
            effects.start(index, viewFor)
            layer:SetScript("OnUpdate", onUpdate)
        end

        local function cast(index)
            if index == 1 then
                if picker:IsShown() then
                    picker:Hide()
                else
                    toolbar.select(1)
                    toolbar.setStatus(aimText, M.spells[1].color)
                    aimSample, aimElapsed, wasSnapped = nil, 0.05, false
                    picker:Show()
                end
                return
            end

            picker:Hide()
            toolbar.setCoordinates("")
            if index == 2 then
                local exists = G.UnitExists("target")
                if isSecret(exists) or not exists then
                    toolbar.setStatus("请先选中一个可见的游戏内单位", warning)
                    return
                end
            end
            local frame = effects.prepare(index)
            anchors[index] = nil
            local mode = updateAnchor(index, frame)
            if not mode then
                effects.stop(index)
                toolbar.setStatus("当前画面无法显示此特效", warning)
                return
            end
            play(index)
            local message = M.spells[index].name .. "已施放"
            if mode == "fallback" then
                message = message .. (index == 2 and " · 显示于目标框体" or " · 显示于画面中央")
            end
            toolbar.setStatus(message, M.spells[index].color)
        end

        toolbar = M.createToolbar(root, cast)
        picker:SetScript("OnUpdate", function(_, elapsed)
            aimElapsed = aimElapsed + elapsed
            local u, v = cursorPosition(root)
            if not u or toolbar.frame:IsMouseOver() then
                reticle:Hide()
                if pointLabel then
                    toolbar.setCoordinates("")
                    pointLabel = nil
                end
                return
            end
            if aimElapsed >= 0.05 then
                aimSample, aimElapsed = scene.waypoint(root), 0
            end
            local nav
            u, v, nav = aimPoint(root, u, v, aimSample)
            local snapped = nav ~= nil
            if snapped ~= wasSnapped then
                toolbar.setStatus(snapped and snapText or aimText, M.spells[1].color)
                wasSnapped = snapped
            end
            placeAt(reticle, root, u, v)
            reticle:Show()
            local label = coordinates(u, v, nav)
            if label ~= pointLabel then
                pointLabel = label
                toolbar.setCoordinates(label)
            end
        end)
        picker:SetScript("OnHide", function()
            reticle:Hide()
            pointLabel = nil
            toolbar.select(nil)
            toolbar.setCoordinates("")
            toolbar.setStatus(readyText)
        end)
        picker:SetScript("OnClick", function(_, button)
            if button == "RightButton" then picker:Hide() return end
            local u, v = cursorPosition(root)
            if button ~= "LeftButton" or not u or toolbar.frame:IsMouseOver() then return end
            local navigation = scene.waypoint(root)
            local nav
            u, v, nav = aimPoint(root, u, v, navigation)
            picker:Hide()
            point = {u = u, v = v, waypoint = nav}
            if not nav then
                point.camera = ground.camera(root, nil, navigation)
                point.world = ground.pick(point.camera, u, v)
            end
            local frame = effects.prepare(1)
            placeAt(frame, root, u, v)
            play(1)
            local location = nav and "导航点" or (point.world and "地面估算" or "屏幕落点")
            toolbar.setStatus("风暴漩涡已施放 · " .. location, M.spells[1].color)
            toolbar.setCoordinates(coordinates(u, v, nav))
        end)

        local function clear()
            picker:Hide()
            point = nil
            for index = 1, #M.spells do effects.stop(index) end
            anchors = {}
            layer:SetScript("OnUpdate", nil)
            toolbar.setStatus(readyText)
            toolbar.setCoordinates("")
        end

        toolbar.frame:SetScript("OnHide", function(self)
            self:StopMovingOrSizing()
            clear()
        end)
        layer:SetScript("OnSizeChanged", function()
            local frame = effects.activeFrame(1)
            if frame and point and not point.waypoint and not point.world then placeAt(frame, root, point.u, point.v) end
        end)
        layer:RegisterEvent("PLAYER_TARGET_CHANGED")
        layer:RegisterEvent("PLAYER_LEAVING_WORLD")
        layer:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_TARGET_CHANGED" then
                if effects.activeFrame(2) then
                    effects.stop(2)
                    anchors[2] = nil
                end
            else
                toolbar.frame:Hide()
            end
        end)

        return {
            build = M.BUILD,
            open = function() toolbar.frame:Show() end,
            close = function()
                toolbar.frame:Hide()
                layer:UnregisterAllEvents()
                layer:SetScript("OnSizeChanged", nil)
                layer:Hide()
            end,
        }
    end

    function M.boot()
        if M.state.ui and M.state.ui.build ~= M.BUILD then
            M.state.ui.close()
            M.state.ui = nil
        end
        M.state.ui = M.state.ui or createUI()
        M.state.ui.open()
    end
end
