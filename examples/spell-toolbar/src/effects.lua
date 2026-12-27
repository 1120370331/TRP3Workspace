return function(M, G)
    local cos, sin, pi = math.cos, math.sin, math.pi
    local max, min = math.max, math.min
    local tau = 2 * pi
    local sparkTexture = "Interface\\Cooldown\\star4"
    local project = M.scene.project

    M.spells = {
        {name = "风暴漩涡", kind = "选点施法", icon = "spell_nature_cyclone", color = {0.42, 0.87, 1}, duration = 3.2},
        {name = "奥术印记", kind = "对象施法", icon = "spell_arcane_arcanetorrent", color = {0.79, 0.65, 1}, duration = 2.4},
        {name = "晨曦光环", kind = "范围施法", icon = "spell_holy_holyprotection", color = {1, 0.79, 0.39}, duration = 3.8},
    }

    local function canvas(parent, color)
        local frame = G.CreateFrame("Frame", nil, parent)
        frame:SetSize(1, 1)
        frame:Hide()
        return {frame = frame, color = color, lines = {}, sparks = {}, lineCount = 0, sparkCount = 0}
    end

    local function stroke(c, x1, y1, x2, y2, width, alpha)
        local index = c.lineCount + 1
        c.lineCount = index
        local line = c.lines[index]
        if not line then
            line = c.frame:CreateLine(nil, "ARTWORK")
            line:SetColorTexture(unpack(c.color))
            c.lines[index] = line
        end
        line:SetStartPoint("CENTER", c.frame, x1, y1)
        line:SetEndPoint("CENTER", c.frame, x2, y2)
        line:SetThickness(width)
        line:SetAlpha(alpha)
        line:Show()
    end

    local function ring(c, rx, ry, angle, segments, coverage, width, alpha)
        local step = tau / segments
        for i = 0, segments - 1 do
            local a = angle + i * step
            local b = a + step * coverage
            stroke(c, rx * cos(a), ry * sin(a), rx * cos(b), ry * sin(b), width, alpha)
        end
    end

    local function spark(c, x, y, size, alpha)
        local index = c.sparkCount + 1
        c.sparkCount = index
        local texture = c.sparks[index]
        if not texture then
            texture = c.frame:CreateTexture(nil, "OVERLAY")
            texture:SetTexture(sparkTexture)
            texture:SetBlendMode("ADD")
            texture:SetVertexColor(unpack(c.color))
            c.sparks[index] = texture
        end
        texture:ClearAllPoints()
        texture:SetPoint("CENTER", c.frame, "CENTER", x, y)
        texture:SetSize(size, size)
        texture:SetAlpha(alpha)
        texture:Show()
    end

    local function lit(view, nx, ny)
        local env = view.environment
        local diffuse = max(0, nx * env.lightX + ny * env.lightY)
        local facing = 0.78 - 0.22 * ny
        return min(1, (env.ambient + 0.56 * diffuse) * facing)
    end

    local function groundRing(c, view, radius, angle, segments, coverage, width, alpha)
        local step = tau / segments
        for i = 0, segments - 1 do
            local a = angle + i * step
            local b = a + step * coverage
            local nx, ny = cos(a), sin(a)
            local x1, y1, scale = project(view, radius * nx, radius * ny, 0)
            local x2, y2 = project(view, radius * cos(b), radius * sin(b), 0)
            stroke(c, x1, y1, x2, y2, max(0.8, width * scale), alpha * lit(view, nx, ny))
        end
    end

    local function worldSpark(c, view, x, y, z, size, alpha)
        local sx, sy, scale = project(view, x, y, z)
        spark(c, sx, sy, size * scale, alpha)
    end

    local function softTexture(c, blur, blend, sublevel)
        local texture = c[blur]
        if not texture then
            texture = c.frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
            texture:SetTexture(sparkTexture)
            texture:SetBlendMode(blend)
            c[blur] = texture
        end
        return texture
    end

    local function groundLight(c, view, size, intensity)
        local env = view.environment
        local x, y, scale = project(view, -env.lightX * size * 0.22, -env.lightY * size * 0.22, 0)
        local shadow = softTexture(c, "shadow", "BLEND", -1)
        shadow:ClearAllPoints()
        shadow:SetPoint("CENTER", c.frame, "CENTER", x, y)
        shadow:SetSize(size * 1.42 * scale, size * 1.42 * scale * view.sinTilt)
        shadow:SetVertexColor(0.025, 0.025, 0.045)
        shadow:SetAlpha(intensity * 0.36)

        local glow = softTexture(c, "glow", "ADD", 0)
        glow:SetPoint("CENTER", c.frame, "CENTER", 0, 0)
        glow:SetSize(size * view.scale, size * view.scale * view.sinTilt)
        glow:SetVertexColor(c.color[1] * env.glowR, c.color[2] * env.glowG, c.color[3] * env.glowB)
        glow:SetAlpha(intensity * 0.55)
    end

    local function storm(c, age, progress, view)
        local growth = min(1, age * 4)
        groundLight(c, view, 146 + 30 * progress, 0.68 + 0.17 * sin(age * 10))
        groundRing(c, view, 51 + 36 * progress, age * 1.2, 28, 0.84, 2, 0.95)
        for arm = 0, 2 do
            local phase = arm * tau / 3 + 7 * age
            local x1, y1 = project(view, 18 * cos(phase), 18 * sin(phase), 0)
            for i = 1, 16 do
                local height = i / 16
                local radius = 18 + 49 * height
                local angle = phase - 9 * height
                local nx, ny = cos(angle), sin(angle)
                local x2, y2, scale = project(view, radius * nx, radius * ny, height * 110 * growth)
                stroke(c, x1, y1, x2, y2, max(0.85, (1.2 + 1.8 * height) * scale), lit(view, nx, ny))
                x1, y1 = x2, y2
            end
        end
        for i = 1, 13 do
            local height = (i / 13 + age * 0.89) % 1
            local angle = i * 2.4 + age * 7
            local radius = 24 + 55 * height
            local nx, ny = cos(angle), sin(angle)
            worldSpark(c, view, radius * nx, radius * ny, height * 111 * growth, 14, (1 - height) * lit(view, nx, ny))
        end
        worldSpark(c, view, 0, 0, 14, 56, 0.56 + 0.15 * sin(age * 14))
    end

    local function seal(c, age, progress, view)
        local radius = (35 + 14 * progress) * view.scale
        ring(c, radius, radius, age * 1.1, 24, 0.78, 2, 0.83)
        ring(c, radius * 0.58, radius * 0.58, pi / 2 - age, 4, 1, 2, 0.74)
        for i = 0, 3 do
            local angle = i * pi / 2 + age * 1.1
            local x, y = cos(angle), sin(angle)
            stroke(c, radius * x, radius * y, (radius + 7) * x, (radius + 7) * y, 2, 0.95)
            spark(c, radius * x, radius * y, 20 * view.scale, 0.45 + lit(view, x, -y) * 0.5)
        end
        spark(c, 0, 0, (32 + 42 * max(0, 1 - age * 3)) * view.scale, 0.65)
    end

    local function aura(c, age, _, view)
        groundLight(c, view, 205, 0.57 + 0.13 * sin(age * 5))
        for i = 0, 2 do
            local phase = age * 0.68 - i * 0.34
            if phase > 0 then
                phase = phase % 1
                local radius = 26 + 139 * phase
                groundRing(c, view, radius, i * pi / 24, 24, 0.92, 1.5 + 2 * (1 - phase), sin(pi * phase))
            end
        end
        for i = 1, 12 do
            local phase = (i / 12 + age * 0.6) % 1
            local angle = i * 2.4 + age * 0.38
            local radius = 36 + phase * 108
            local nx, ny = cos(angle), sin(angle)
            worldSpark(c, view, radius * nx, radius * ny, 25 * phase, 17, sin(pi * phase) * lit(view, nx, ny))
        end
        worldSpark(c, view, 0, 0, 6, 46, 0.34 + 0.16 * sin(age * 6))
    end

    local drawSpell = {storm, seal, aura}

    function M.newEffects(parent)
        local casts = {}
        local effects = {}

        function effects.prepare(index)
            local c = casts[index]
            if not c then
                c = canvas(parent, M.spells[index].color)
                casts[index] = c
            end
            return c.frame
        end

        local function draw(index, c, view)
            local duration = M.spells[index].duration
            local oldLines, oldSparks = c.lineCount, c.sparkCount
            c.lineCount, c.sparkCount = 0, 0
            c.frame:SetAlpha(min(1, c.age * 9 + 0.25, (duration - c.age) / 0.56) * view.visibility)
            drawSpell[index](c, c.age, c.age / duration, view)
            for i = c.lineCount + 1, oldLines do c.lines[i]:Hide() end
            for i = c.sparkCount + 1, oldSparks do c.sparks[i]:Hide() end
        end

        local function update(index, c, viewFor)
            local view = viewFor(index, c.frame)
            if view then
                draw(index, c, view)
                c.frame:Show()
            else
                c.frame:Hide()
            end
        end

        function effects.start(index, viewFor)
            local c = casts[index]
            c.age = 0
            update(index, c, viewFor)
        end

        function effects.stop(index)
            local c = casts[index]
            if c then
                c.age = nil
                c.frame:Hide()
                c.frame:ClearAllPoints()
            end
        end

        function effects.activeFrame(index)
            local c = casts[index]
            return c and c.age and c.frame
        end

        function effects.step(elapsed, render, viewFor)
            local active = false
            for index, c in pairs(casts) do
                if c.age then
                    c.age = c.age + elapsed
                    if c.age >= M.spells[index].duration then
                        effects.stop(index)
                    else
                        active = true
                        if render then update(index, c, viewFor) end
                    end
                end
            end
            return active
        end

        return effects
    end

    function M.createReticle(parent)
        local c = canvas(parent, M.spells[1].color)
        ring(c, 55, 24, 0, 24, 0.67, 1.6, 0.85)
        stroke(c, -8, 0, 8, 0, 1.5, 1)
        stroke(c, 0, -6, 0, 6, 1.5, 1)
        for side = -1, 1, 2 do
            stroke(c, side * 46, 0, side * 61, 0, 2, 1)
            stroke(c, 0, side * 18, 0, side * 29, 2, 1)
        end
        return c.frame
    end
end
