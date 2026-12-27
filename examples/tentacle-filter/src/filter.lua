-- The drawn overlay: a full-screen, click-through frame that paints soft violet
-- ribbons along the screen edges. Geometry is computed once per configuration
-- and animated by a single OnUpdate (alpha breathing, per-tentacle sway).
return function(M, G)
    local F = {}
    M.filter = F

    local WHITE = "Interface\\Buttons\\WHITE8X8"
    local SPARK = "Interface\\Cooldown\\star4"
    local MAX_QUADS = 560

    -- Base/curve/tip of up to six ribbons in half-screen normalized coordinates
    -- (x right, y up, screen centre = 0,0). Shapes start off-screen so the thick
    -- base is never visible.
    local SHAPES = {
        { -1.25, -0.10, -0.70, 0.55, -0.30, 0.70, 0.20, 0.32 },
        { 0.35, 1.30, 0.72, 0.66, 0.52, 0.10, 0.04, -0.30 },
        { 1.25, 0.10, 0.75, -0.45, 0.40, -0.62, -0.10, -0.36 },
        { -0.25, -1.30, -0.56, -0.66, -0.30, -0.22, 0.12, 0.06 },
        { -1.20, -0.75, -0.65, -0.30, -0.10, 0.28, 0.30, 0.05 },
        { 1.20, 0.75, 0.60, 0.30, 0.15, -0.25, -0.24, -0.10 },
    }

    local function state()
        local root = M.state
        root.filter = root.filter or {}
        local f = root.filter
        f.tentacles = f.tentacles or {}
        f.sparkles = f.sparkles or {}
        return f
    end

    local gradientMode
    local function paint(tex, r, g, b, fromAlpha, toAlpha)
        if gradientMode == "none" then
            tex:SetVertexColor(r, g, b, (fromAlpha + toAlpha) * 0.5)
            return
        end
        if gradientMode == "color" then
            tex:SetGradient("HORIZONTAL", G.CreateColor(r, g, b, fromAlpha), G.CreateColor(r, g, b, toAlpha))
            return
        end
        if gradientMode == "alpha" then
            tex:SetGradientAlpha("HORIZONTAL", r, g, b, fromAlpha, r, g, b, toAlpha)
            return
        end
        local color = G.CreateColor
        if color then
            local ok = G.pcall(function()
                tex:SetGradient("HORIZONTAL", color(r, g, b, fromAlpha), color(r, g, b, toAlpha))
            end)
            if ok then gradientMode = "color" return end
        end
        local ok = G.pcall(function()
            tex:SetGradientAlpha("HORIZONTAL", r, g, b, fromAlpha, r, g, b, toAlpha)
        end)
        if ok then gradientMode = "alpha" return end
        gradientMode = "none"
        tex:SetVertexColor(r, g, b, (fromAlpha + toAlpha) * 0.5)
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

    local function newQuad(parent, spec)
        local tex = parent:CreateTexture(nil, spec.layer or "ARTWORK")
        tex:SetTexture(WHITE)
        tex:SetSize(spec.w, spec.h)
        tex:SetPoint("CENTER", parent, "CENTER", spec.x, spec.y)
        tex:SetBlendMode(spec.blend or "BLEND")
        if spec.rot and spec.rot ~= 0 then G.pcall(tex.SetRotation, tex, spec.rot) end
        paint(tex, spec.r, spec.g, spec.b, spec.a1, spec.a2)
        return tex
    end

    local function clear(f)
        for index = 1, #f.tentacles do
            local tentacle = f.tentacles[index]
            if tentacle.frame then
                tentacle.frame:Hide()
                tentacle.frame:SetParent(nil)
            end
        end
        f.tentacles = {}
    end

    -- Sparkles live directly on the root and are reused across rebuilds so that
    -- switching intensity/count never accumulates orphan textures.
    local function ensureSparkles(width, height)
        local f = state()
        if #f.sparkles == 0 then
            for spark = 1, 8 do
                local texture = f.root:CreateTexture(nil, "OVERLAY")
                texture:SetTexture(SPARK)
                texture:SetBlendMode("ADD")
                texture:SetVertexColor(0.78, 0.36, 1.00, 0.24)
                f.sparkles[#f.sparkles + 1] = texture
            end
        end
        for index = 1, #f.sparkles do
            local texture = f.sparkles[index]
            local size = 5 + (index * 7) % 14
            local angle = (index / #f.sparkles) * math.pi * 2
            local radius = math.min(width, height) * (0.30 + 0.06 * (index % 3))
            texture:SetSize(size, size)
            texture:ClearAllPoints()
            texture:SetPoint("CENTER", f.root, "CENTER", math.cos(angle) * radius * 1.5, math.sin(angle) * radius)
            texture:Show()
        end
    end

    local function ensureRoot()
        local f = state()
        if f.root then return f.root end
        local root = G.CreateFrame("Frame", nil, G.UIParent)
        G.pcall(root.SetFrameStrata, root, "FULLSCREEN_DIALOG")
        G.pcall(root.SetFrameLevel, root, 100)
        root:SetAllPoints(G.UIParent)
        root:EnableMouse(false)
        root:SetAlpha(0)
        root:Hide()

        local tint = root:CreateTexture(nil, "BACKGROUND")
        tint:SetColorTexture(0.09, 0.02, 0.18, 0.16)
        tint:SetAllPoints(root)
        tint:SetBlendMode("BLEND")
        f.tint = tint

        f.edges = {}
        local width, height = screenSize()
        local edges = {
            { "BOTTOM", width, height * 0.30, 0, -height * 0.35, 0.52 },
            { "TOP", width, height * 0.30, 0, height * 0.35, 0.52 },
            { "LEFT", height, width * 0.24, -width * 0.38, 0, 0.40 },
            { "RIGHT", height, width * 0.24, width * 0.38, 0, 0.40 },
        }
        for index = 1, #edges do
            local edge = edges[index]
            local tex = root:CreateTexture(nil, "BACKGROUND")
            tex:SetTexture(WHITE)
            tex:SetSize(edge[2], edge[3])
            tex:SetPoint("CENTER", root, "CENTER", edge[4], edge[5])
            tex:SetBlendMode("BLEND")
            local vertical = (index <= 2)
            local ok = G.pcall(function()
                if vertical then
                    tex:SetGradient("VERTICAL", G.CreateColor(0.20, 0.02, 0.36, edge[6]), G.CreateColor(0.20, 0.02, 0.36, 0))
                else
                    tex:SetGradient("HORIZONTAL", G.CreateColor(0.20, 0.02, 0.36, edge[6]), G.CreateColor(0.20, 0.02, 0.36, 0))
                end
            end)
            if not ok then tex:SetVertexColor(0.20, 0.02, 0.36, edge[6] * 0.35) end
            f.edges[index] = tex
        end

        root:SetScript("OnUpdate", function(_, elapsed)
            F.update(elapsed)
        end)
        f.root = root
        return root
    end

    local function radiusAt(base, t, phase, intensity)
        local taper = 0.10 + 0.90 * ((1 - t) ^ 0.70)
        return base * taper * (0.96 + 0.04 * math.sin(t * 3.1 + phase)) * (0.90 + 0.10 * intensity)
    end

    local function buildQuads(spec, quads)
        local samples = spec.samples
        local points = {}
        for index = 1, samples do
            local t = (index - 1) / (samples - 1)
            local u = 1 - t
            local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
            points[index] = {
                x = a * spec.p0x + b * spec.p1x + c * spec.p2x + d * spec.p3x,
                y = a * spec.p0y + b * spec.p1y + c * spec.p2y + d * spec.p3y,
                t = t,
            }
        end
        for index = 1, samples - 1 do
            local here, nextPoint = points[index], points[index + 1]
            local dx, dy = nextPoint.x - here.x, nextPoint.y - here.y
            local length = math.sqrt(dx * dx + dy * dy)
            if length > 0.5 then
                local angle = math.atan2(dy, dx)
                local nx, ny = -dy / length, dx / length
                local radius = radiusAt(spec.base, (here.t + nextPoint.t) * 0.5, spec.phase, spec.intensity)
                -- Pieces abut instead of overlapping: additive layers would
                -- otherwise double up and read as bright beads along the body.
                local pieceLength = length + 0.6
                local function strip(width, r, g, b, alpha, blend, layer)
                    local half = width * 0.5
                    local offset = half * 0.5
                    quads[#quads + 1] = {
                        x = here.x + nx * offset, y = here.y + ny * offset, w = half + 1, h = pieceLength,
                        rot = angle, r = r, g = g, b = b, a1 = 0, a2 = alpha, blend = blend, layer = layer,
                    }
                    quads[#quads + 1] = {
                        x = here.x - nx * offset, y = here.y - ny * offset, w = half + 1, h = pieceLength,
                        rot = angle, r = r, g = g, b = b, a1 = alpha, a2 = 0, blend = blend, layer = layer,
                    }
                end
                strip(radius * 2.0, 0.26, 0.06, 0.50, 0.68, "BLEND", "BORDER")
                if spec.intensity >= 2 then
                    strip(radius * 1.30, 0.52, 0.15, 0.88, 0.52, "ADD", "ARTWORK")
                end
                strip(radius * 0.60, 0.90, 0.34, 1.00, 0.42, "ADD", "OVERLAY")
                if spec.intensity >= 3 then
                    strip(radius * 0.16, 1.00, 0.60, 1.00, 0.30, "ADD", "OVERLAY")
                end
            end
        end
        -- Irregular dark blotches along the body. Soft, gradient-ended ovals;
        -- hard bands read as stripes instead of stains.
        local marks = { 0.20, 0.46, 0.72 }
        for index = 1, #marks do
            local centre = math.max(1, math.min(samples - 1, math.floor((samples - 1) * marks[index]) + 1))
            local sample = points[centre]
            local previous = points[math.max(1, centre - 1)]
            if sample and previous then
                local radius = radiusAt(spec.base, sample.t, spec.phase, spec.intensity) * 0.90
                local dx, dy = sample.x - previous.x, sample.y - previous.y
                local length = math.sqrt(dx * dx + dy * dy)
                if length < 0.5 then dx, dy, length = 1, 0, 1 end
                local angle = math.atan2(dy, dx) + math.pi * 0.5
                local w, h = radius * 1.50, radius * 0.50
                local tx, ty = -math.sin(angle), math.cos(angle)
                quads[#quads + 1] = {
                    x = sample.x + tx * w * 0.25, y = sample.y + ty * w * 0.25, w = w * 0.5 + 1, h = h,
                    rot = angle, r = 0.01, g = 0.00, b = 0.03, a1 = 0, a2 = 0.32, blend = "BLEND", layer = "ARTWORK",
                }
                quads[#quads + 1] = {
                    x = sample.x - tx * w * 0.25, y = sample.y - ty * w * 0.25, w = w * 0.5 + 1, h = h,
                    rot = angle, r = 0.01, g = 0.00, b = 0.03, a1 = 0.32, a2 = 0, blend = "BLEND", layer = "ARTWORK",
                }
            end
        end
    end

    -- Which ribbons to use per count so two tentacles still frame the screen
    -- instead of both growing from the same edge.
    local SHAPE_PLAN = {
        [2] = { 1, 3 },
        [3] = { 1, 2, 3 },
        [4] = { 1, 2, 3, 4 },
        [5] = { 1, 2, 3, 4, 5 },
        [6] = { 1, 2, 3, 4, 5, 6 },
    }

    function F.signature(config, width, height)
        width, height = width or 0, height or 0
        return table.concat({ config.count or 4, config.intensity or 2, math.floor(width), math.floor(height) }, ":")
    end

    function F.build(config)
        local f = state()
        ensureRoot()
        clear(f)
        local width, height = screenSize()
        f.width, f.height = width, height
        local count = M.util.integer(config.count, 4, 2, 6)
        local intensity = M.util.integer(config.intensity, 2, 1, 3)
        local plan = SHAPE_PLAN[count] or SHAPE_PLAN[4]
        local strips = intensity >= 3 and 8 or (intensity >= 2 and 6 or 4)
        local baseSamples = 10 + 4 * intensity
        local samples = math.min(baseSamples, math.max(8, math.floor(MAX_QUADS / (count * strips))))
        for shape = 1, count do
            local raw = SHAPES[plan[shape]]
            local frame = G.CreateFrame("Frame", nil, f.root)
            frame:SetAllPoints(f.root)
            frame:SetAlpha(1)
            frame:SetScale(1)
            local spec = {
                samples = samples,
                intensity = intensity,
                phase = shape * 0.83,
                base = math.min(width, height) * (0.165 + 0.014 * intensity) * (0.86 + 0.07 * (shape % 3)),
                p0x = raw[1] * width * 0.5, p0y = raw[2] * height * 0.5,
                p1x = raw[3] * width * 0.5, p1y = raw[4] * height * 0.5,
                p2x = raw[5] * width * 0.5, p2y = raw[6] * height * 0.5,
                p3x = raw[7] * width * 0.5, p3y = raw[8] * height * 0.5,
            }
            local quads = {}
            buildQuads(spec, quads)
            for quad = 1, #quads do
                newQuad(frame, quads[quad])
            end
            f.tentacles[#f.tentacles + 1] = { frame = frame, phase = spec.phase }
        end
        ensureSparkles(width, height)
        f.built = true
        f.signature = F.signature({ count = count, intensity = intensity }, width, height)
        return count
    end

    function F.tryOriginal(config)
        local kit = tonumber(config.kit) or 0
        if kit <= 0 then return false, "未设置 Kit ID" end
        local api = G.PlaySpellVisualKit
        if type(api) == "function" then
            local ok = G.pcall(api, kit, "player")
            if ok then return true, "PlaySpellVisualKit" end
        end
        local spell = G.C_Spell
        if type(spell) == "table" and type(spell.PlaySpellVisualKit) == "function" then
            local ok = G.pcall(spell.PlaySpellVisualKit, kit, "player")
            if ok then return true, "C_Spell.PlaySpellVisualKit" end
        end
        return false, "客户端未暴露可调用的视觉包接口"
    end

    function F.start(config, origin)
        local f = state()
        ensureRoot()
        local width, height = screenSize()
        local signature = F.signature(config, width, height)
        if not f.built or f.signature ~= signature then F.build(config) end
        local native, reason = false, nil
        if (config.original or 0) == 1 then native, reason = F.tryOriginal(config) end
        f.native = native
        f.nativeReason = reason
        if native then
            f.root:Hide()
            f.active = false
            f.nativeOnly = true
            return true
        end
        f.nativeOnly = false
        f.root:Show()
        f.active = true
        f.target = 1
        if (f.alpha or 0) <= 0 then f.alpha = 0 end
        f.remaining = (config.duration or 0) > 0 and config.duration or 0
        f.origin = origin or "local"
        f.clock = f.clock or 0
        return true
    end

    function F.stop(immediate)
        local f = state()
        if not f.root then return end
        f.remaining = 0
        f.target = 0
        if immediate then
            f.alpha = 0
            f.active = false
            f.root:SetAlpha(0)
            f.root:Hide()
        end
    end

    function F.isActive()
        local f = state()
        return f.active == true and (f.target or 0) > 0
    end

    function F.remaining()
        local f = state()
        return f.remaining or 0
    end

    function F.nativeStatus()
        local f = state()
        if f.native then return "原版视觉：已调用（" .. tostring(f.nativeReason) .. "）" end
        if f.nativeReason then return "原版视觉：不可用（" .. tostring(f.nativeReason) .. "），使用自绘滤镜" end
        return "原版视觉：未尝试（自绘滤镜）"
    end

    function F.update(dt)
        local f = state()
        if not f.root then return end
        if not f.active and (f.alpha or 0) <= 0.001 then return end
        if type(dt) ~= "number" or dt ~= dt then dt = 0 end
        if dt > 0.1 then dt = 0.1 elseif dt < 0 then dt = 0 end
        f.clock = (f.clock or 0) + dt
        if (f.remaining or 0) > 0 then
            f.remaining = f.remaining - dt
            if f.remaining <= 0 then
                f.remaining = 0
                f.target = 0
            end
        end
        local target = f.target or 0
        local alpha = f.alpha or 0
        local speed = target > alpha and 1.15 or 0.72
        local step = speed * dt
        local delta = target - alpha
        if math.abs(delta) <= step then
            alpha = target
        else
            alpha = alpha + (delta > 0 and step or -step)
        end
        f.alpha = alpha
        f.root:SetAlpha(alpha)
        if alpha <= 0.001 and target == 0 then
            f.active = false
            f.root:Hide()
            return
        end
        local clock = f.clock
        local breath = 0.86 + 0.14 * math.sin(clock * 1.6)
        for index = 1, #f.tentacles do
            local tentacle = f.tentacles[index]
            if tentacle.frame then
                tentacle.frame:SetAlpha(breath * (0.78 + 0.22 * math.sin(clock * 0.9 + tentacle.phase)))
                tentacle.frame:SetScale(1 + 0.02 * math.sin(clock * 0.55 + tentacle.phase))
            end
        end
        for index = 1, #f.sparkles do
            local spark = f.sparkles[index]
            if spark then spark:SetAlpha(0.55 + 0.45 * math.sin(clock * 1.4 + index)) end
        end
    end
end





