-- Real-model overlay: one full-screen ModelScene with tentacle actors placed
-- around the camera. Model IDs are fileDataIDs taken from the client's own
-- model list (WeakAurasModelPaths); a pack can be switched in-game.
--
-- The drawn fallback (src/filter.lua) stays available and is used when the
-- client has no ModelScene support or every actor fails to load.
return function(M, G)
    local S = {}
    M.scene = S

    local FOV = 1.05
    local DISTANCE = 9.0
    local RING_SIZE = 2.0
    local LOAD_TIMEOUT = 4.0

    -- rank 1 = closest to the reference look, later packs are alternates the
    -- user can cycle with /ttfl pack <n> if a model does not fit the table.
    local PACKS = {
        { key = "nzoth-mental", name = "N'Zoth 巨触手", ring = true, models = { 3197070 } },
        { key = "void-grasp", name = "虚空之握", models = { 2972530, 2972526 } },
        { key = "kultiras", name = "库尔提拉斯血肉触手", models = { 2005304, 2005308, 2005319 } },
        { key = "blackempire", name = "黑帝国触手", models = { 3189616, 2981916, 2997792 } },
        { key = "nzoth-worm", name = "恩佐斯触须", models = { 3071318, 1689811 } },
        { key = "oldgod", name = "上古之神触手", models = { 531316, 402659, 463997 } },
    }
    S.PACKS = PACKS

    -- Upright tentacles are placed around the lower half of the view and grow
    -- up into frame; side/height are fractions of the half width/height at
    -- DISTANCE. No model rotation is applied, so the result does not depend on
    -- the client's yaw/pitch/roll conventions.
    local SLOTS = {
        { side = -0.85, height = -0.55 },
        { side = 0.85, height = -0.55 },
        { side = 0.00, height = -0.95 },
        { side = -0.45, height = -0.95 },
        { side = 0.45, height = -0.95 },
        { side = 0.00, height = -0.60 },
    }

    local function state()
        local root = M.state
        root.scene = root.scene or {}
        local s = root.scene
        s.actors = s.actors or {}
        s.pool = s.pool or {}
        return s
    end

    local function now()
        return M.util.now()
    end

    local function screenSize()
        local width, height = 1920, 1080
        local ok, measuredWidth, measuredHeight = G.pcall(function()
            return G.UIParent:GetWidth(), G.UIParent:GetHeight()
        end)
        if ok and type(measuredWidth) == "number" and measuredWidth > 200 and type(measuredHeight) == "number" and measuredHeight > 200 then
            width, height = measuredWidth, measuredHeight
        end
        return width, height
    end

    function S.pack(index)
        return PACKS[index] or PACKS[1]
    end

    function S.signature(config)
        local pack = PACKS[config.pack or 1] or PACKS[1]
        return table.concat({ config.pack or 1, config.count or 4, pack.ring and 1 or 0 }, ":")
    end

    local function ensureScene()
        local s = state()
        if s.root then return s.root, s.scene end
        if s.unsupported then return nil end
        local root = G.CreateFrame("Frame", nil, G.UIParent)
        G.pcall(root.SetFrameStrata, root, "FULLSCREEN_DIALOG")
        G.pcall(root.SetFrameLevel, root, 90)
        root:SetAllPoints(G.UIParent)
        root:EnableMouse(false)
        root:SetAlpha(0)
        root:Hide()
        local tint = root:CreateTexture(nil, "BACKGROUND")
        tint:SetColorTexture(0.16, 0.05, 0.30, 0.12)
        tint:SetAllPoints(root)
        s.tint = tint
        local ok, scene = G.pcall(G.CreateFrame, "ModelScene", nil, root)
        if not ok or not scene then
            s.unsupported = true
            return nil
        end
        scene:SetAllPoints(root)
        scene:EnableMouse(false)
        G.pcall(scene.SetFrameLevel, scene, 91)
        G.pcall(scene.SetClipsChildren, scene, true)
        G.pcall(scene.SetAllowOverlappedModels, scene, true)
        G.pcall(scene.ClearFog, scene)
        G.pcall(scene.SetCameraPosition, scene, 0, 0, 0)
        G.pcall(scene.SetCameraOrientationByYawPitchRoll, scene, 0, 0, 0)
        G.pcall(scene.SetCameraFieldOfView, scene, FOV)
        G.pcall(scene.SetCameraNearClip, scene, 0.05)
        G.pcall(scene.SetCameraFarClip, scene, 200)
        G.pcall(scene.SetLightVisible, scene, true)
        G.pcall(scene.SetLightDirection, scene, -1, -0.7, -1)
        G.pcall(scene.SetLightAmbientColor, scene, 0.55, 0.38, 0.78)
        G.pcall(scene.SetLightDiffuseColor, scene, 0.30, 0.18, 0.45)
        root:SetScript("OnUpdate", function(_, elapsed)
            S.update(elapsed)
        end)
        s.root, s.scene = root, scene
        return root, scene
    end

    local function readBox(actor)
        local names = { "GetActiveBoundingBox", "GetMaxBoundingBox" }
        for index = 1, #names do
            local method = names[index]
            if type(actor[method]) == "function" then
                local ok, a1, a2, a3, a4, a5, a6 = G.pcall(actor[method], actor)
                local minx, miny, minz, maxx, maxy, maxz
                if ok then
                    if type(a1) == "number" and type(a6) == "number" then
                        minx, miny, minz, maxx, maxy, maxz = a1, a2, a3, a4, a5, a6
                    elseif a1 and a2 then
                        local okv, x1, y1, z1, x2, y2, z2 = G.pcall(function()
                            local function xyz(v)
                                if v.GetXYZ then return v:GetXYZ() end
                                return v.x, v.y, v.z
                            end
                            local x, y, z = xyz(a1)
                            local xx, yy, zz = xyz(a2)
                            return x, y, z, xx, yy, zz
                        end)
                        if okv then minx, miny, minz, maxx, maxy, maxz = x1, y1, z1, x2, y2, z2 end
                    end
                end
                if minx and maxx and maxx >= minx and maxy >= miny and maxz >= minz then
                    return { min = { x = minx, y = miny, z = minz }, max = { x = maxx, y = maxy, z = maxz } }
                end
            end
        end
        return nil
    end

    local function readBasis(scene)
        local function vec(name, fx, fy, fz)
            if type(scene[name]) == "function" then
                local ok, x, y, z = G.pcall(scene[name], scene)
                if ok and type(x) == "number" and type(y) == "number" and type(z) == "number" then
                    return { x = x, y = y, z = z }
                end
            end
            return { x = fx, y = fy, z = fz }
        end
        return vec("GetCameraForward", 1, 0, 0),
            vec("GetCameraRight", 0, -1, 0),
            vec("GetCameraUp", 0, 0, 1)
    end

    function S.place(a, config)
        local box = readBox(a.actor)
        if not box then return false end
        a.box = box
        local ex = box.max.x - box.min.x
        local ey = box.max.y - box.min.y
        local ez = box.max.z - box.min.z
        local longest = math.max(ex, ey, ez, 0.001)
        local st = state()
        local size = M.util.clamp(config.scale or 1, 0.5, 2.5)
        local yaw = 0
        if a.slot.ring then
            -- Surround model: keep the camera inside it, no placement rotation.
            local scale = RING_SIZE * size
            G.pcall(a.actor.SetScale, a.actor, scale)
            G.pcall(a.actor.SetPosition, a.actor, 0, 0, 0)
            yaw = math.rad(config.spin or 0)
            G.pcall(a.actor.SetYaw, a.actor, yaw)
            G.pcall(a.actor.SetPitch, a.actor, 0)
            G.pcall(a.actor.SetRoll, a.actor, 0)
        else
            local halfHeight = DISTANCE * math.tan(FOV * 0.5)
            local aspect = (st.width or 16) / (st.height or 9)
            local halfWidth = halfHeight * aspect
            local spin = math.rad(config.spin or 0)
            local cs, sn = math.cos(spin), math.sin(spin)
            local side = a.slot.side * cs - a.slot.height * sn
            local height = a.slot.side * sn + a.slot.height * cs
            local offsetSide = side * halfWidth
            local offsetHeight = height * halfHeight
            local f, r, u = st.forward, st.right, st.up
            local wx = f.x * DISTANCE + r.x * offsetSide + u.x * offsetHeight
            local wy = f.y * DISTANCE + r.y * offsetSide + u.y * offsetHeight
            local wz = f.z * DISTANCE + r.z * offsetSide + u.z * offsetHeight
            -- Longest side ~= 1.75 screen heights at DISTANCE; positions are
            -- world units (SetPosition is not multiplied by actor scale).
            local scale = (1.75 * 2 * halfHeight * size) / longest
            G.pcall(a.actor.SetScale, a.actor, scale)
            G.pcall(a.actor.SetPosition, a.actor, wx, wy, wz)
            G.pcall(a.actor.SetYaw, a.actor, 0)
            G.pcall(a.actor.SetPitch, a.actor, 0)
            G.pcall(a.actor.SetRoll, a.actor, 0)
        end
        G.pcall(a.actor.SetAnimation, a.actor, 0, 0, 1, 0)
        a.baseYaw = yaw
        local intensity = M.util.integer(config.intensity, 2, 1, 3)
        a.baseAlpha = math.min(1, math.max(0.2, 0.72 + 0.08 * intensity))
        G.pcall(a.actor.SetAlpha, a.actor, a.baseAlpha * 0.6)
        return true
    end

    function S.apply(config)
        local s = state()
        for index = 1, #s.actors do
            local a = s.actors[index]
            if a.loaded then S.place(a, config) end
        end
    end

    function S.build(config)
        local root, scene = ensureScene()
        if not root then return false, "no_scene" end
        local s = state()
        s.width, s.height = screenSize()
        s.forward, s.right, s.up = readBasis(scene)
        local pack = PACKS[config.pack or 1] or PACKS[1]
        local count = M.util.integer(config.count, 4, 2, 6)
        local slots = {}
        if pack.ring then
            slots[1] = { ring = true, side = 0, height = 0 }
        else
            for index = 1, count do
                slots[index] = SLOTS[((index - 1) % #SLOTS) + 1]
            end
        end
        s.actors = {}
        s.ready = 0
        s.failed = false
        s.pack = config.pack or 1
        for index = 1, #slots do
            local slot = slots[index]
            local modelID = pack.models[((index - 1) % #pack.models) + 1]
            local actor = s.pool[index]
            if not actor then
                local ok, created = G.pcall(scene.CreateActor, scene, "TTFLActor" .. index, "ModelSceneActorTemplate")
                if ok and created then
                    actor = created
                    s.pool[index] = actor
                end
            end
            if actor then
                G.pcall(actor.SetUseCenterForOrigin, actor, false, false, false)
                G.pcall(actor.SetAutoDress, actor, false)
                G.pcall(actor.SetAlpha, actor, 0.01)
                G.pcall(actor.Show, actor)
                G.pcall(actor.SetModelByFileID, actor, modelID)
                s.actors[#s.actors + 1] = {
                    actor = actor, slot = slot, id = modelID, index = index,
                    requestedAt = now(), phase = index * 0.9, loaded = false, failed = false,
                }
            end
        end
        for index = #slots + 1, #s.pool do
            local actor = s.pool[index]
            if actor then G.pcall(actor.Hide, actor) end
        end
        s.built = true
        s.signature = S.signature(config)
        s.firstLoadAt = now()
        s.poll = 0
        return #s.actors > 0, "no_actors"
    end

    function S.start(config, origin)
        local root = ensureScene()
        if not root then return false, "no_scene" end
        local s = state()
        if not s.built or s.signature ~= S.signature(config) then
            local ok, why = S.build(config)
            if not ok then return false, why end
        else
            -- Retry actors that failed last time and let pack changes re-request.
            for index = 1, #s.actors do
                local a = s.actors[index]
                if a.failed then
                    a.failed, a.requestedAt = false, now()
                    G.pcall(a.actor.SetModelByFileID, a.actor, a.id)
                    G.pcall(a.actor.SetAlpha, a.actor, 0.01)
                end
            end
        end
        s.failed = false
        s.firstLoadAt = now()
        s.poll = 0
        s.root:Show()
        if s.tint then
            s.tint:SetColorTexture(0.16, 0.05, 0.30, 0.06 + 0.03 * M.util.integer(config.intensity, 2, 1, 3))
        end
        G.pcall(s.scene.SetPaused, s.scene, false, false)
        s.active = true
        s.target = 1
        if (s.alpha or 0) <= 0 then s.alpha = 0 end
        s.remaining = (config.duration or 0) > 0 and config.duration or 0
        s.origin = origin or "local"
        s.clock = s.clock or 0
        S.apply(config)
        return true
    end

    function S.stop(immediate)
        local s = state()
        if not s.root then return end
        s.remaining = 0
        s.target = 0
        if immediate then
            s.alpha = 0
            s.active = false
            s.root:SetAlpha(0)
            s.root:Hide()
        end
    end

    function S.isActive()
        local s = state()
        return s.active == true and (s.target or 0) > 0
    end

    function S.remaining()
        local s = state()
        return s.remaining or 0
    end

    function S.readyCount()
        local s = state()
        return s.ready or 0, #s.actors
    end

    function S.status()
        local s = state()
        if s.unsupported then return "模型：客户端不支持 ModelScene" end
        if s.failed then return "模型：加载失败，已回退自绘" end
        if not s.built then return "模型：未启动" end
        local pack = S.pack(s.pack or 1)
        return "模型：" .. pack.name .. "（" .. tostring(s.ready or 0) .. "/" .. tostring(#s.actors) .. " 已加载）"
    end

    local function poll(s, config)
        local allFailed = #s.actors > 0
        for index = 1, #s.actors do
            local a = s.actors[index]
            if not a.loaded and not a.failed then
                local ok, loaded = G.pcall(a.actor.IsLoaded, a.actor)
                local ready
                if ok and type(loaded) == "boolean" then
                    ready = loaded
                else
                    local okID, id = G.pcall(a.actor.GetModelFileID, a.actor)
                    ready = okID and type(id) == "number" and id > 0
                end
                if ready then
                    a.loadedAt = a.loadedAt or now()
                    if S.place(a, config) then
                        a.loaded = true
                        s.ready = (s.ready or 0) + 1
                    elseif now() - a.loadedAt > 1.5 then
                        -- Geometry never produced usable bounds: skip this slot.
                        a.failed = true
                    end
                elseif now() - (a.requestedAt or 0) > LOAD_TIMEOUT then
                    a.failed = true
                end
            end
            if not a.failed then allFailed = false end
        end
        if allFailed and (s.ready or 0) == 0 and not s.failed then
            s.failed = true
            if S.onFail then G.pcall(S.onFail) end
        end
    end

    function S.update(dt)
        local s = state()
        if not s.root then return end
        if not s.active and (s.alpha or 0) <= 0.001 then return end
        if type(dt) ~= "number" or dt ~= dt then dt = 0 end
        if dt > 0.1 then dt = 0.1 elseif dt < 0 then dt = 0 end
        local config = M.state.cfg or {}
        s.clock = (s.clock or 0) + dt
        if not s.failed and (s.ready or 0) < #s.actors then
            s.poll = (s.poll or 0) + dt
            if s.poll >= 0.2 then
                s.poll = 0
                poll(s, config)
            end
        end
        if (s.remaining or 0) > 0 then
            s.remaining = s.remaining - dt
            if s.remaining <= 0 then
                s.remaining = 0
                s.target = 0
            end
        end
        local target = s.target or 0
        local alpha = s.alpha or 0
        local speed = target > alpha and 1.15 or 0.72
        local step = speed * dt
        local delta = target - alpha
        if math.abs(delta) <= step then
            alpha = target
        else
            alpha = alpha + (delta > 0 and step or -step)
        end
        s.alpha = alpha
        s.root:SetAlpha(alpha)
        if alpha <= 0.001 and target == 0 then
            s.active = false
            s.root:Hide()
            return
        end
        local clock = s.clock
        local breath = 0.86 + 0.14 * math.sin(clock * 1.25)
        for index = 1, #s.actors do
            local a = s.actors[index]
            if a.loaded then
                G.pcall(a.actor.SetAlpha, a.actor, (a.baseAlpha or 0.9) * breath * (0.85 + 0.15 * math.sin(clock * 0.8 + a.phase)))
                G.pcall(a.actor.SetYaw, a.actor, (a.baseYaw or 0) + 0.05 * math.sin(clock * 0.45 + a.phase))
            end
        end
    end
end

