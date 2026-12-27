return function(M, G)
    local sin, cos, sqrt = math.sin, math.cos, math.sqrt
    local asin, atan2, pi = math.asin, math.atan2, math.pi
    local abs, max = math.abs, math.max
    local scene = M.scene
    local ground = {}
    M.ground = ground

    local pivotHeight = 1.65
    local defaultPitch = 0.36
    local halfVerticalFOV = math.tan(pi / 8)
    local maxPlacementDistance = 65

    local function wrap(angle)
        return (angle + pi) % (2 * pi) - pi
    end

    local function markerWorld(nav)
        local map = G.C_Map
        if not nav or nav.occluded or not map or type(map.GetWorldPosFromMapPos) ~= "function" then return end
        local id, pos = scene.read(map.GetWorldPosFromMapPos, nav.map, nav.position)
        if not scene.finite(id) or not pos then return end
        local n, w = scene.read(pos.GetXY, pos)
        if scene.finite(n) and scene.finite(w) then return id, n, w end
    end

    -- For the orbit camera model, a marker on the ray at depth t has camera
    -- coordinates (rx*t, ry*t, t). Relative to the pivot, its depth is t-zoom.
    -- Its distance from the pivot is known if the marker is at the player's height.
    local function calibrate(camera, nav, markerN, markerW)
        local dn, dw = markerN - camera.n, markerW - camera.w
        local horizontalSquared = dn * dn + dw * dw
        if horizontalSquared < 8 * 8 or horizontalSquared > 100 * 100 then return end

        local rx = (2 * nav.u - 1) * camera.halfWidth
        local ry = (2 * nav.v - 1) * camera.halfHeight
        local raySquared = 1 + rx * rx + ry * ry
        local dz = -pivotHeight
        local zoom = camera.zoom
        local disc = zoom * zoom - raySquared * (zoom * zoom - horizontalSquared - dz * dz)
        if disc < 0 then return end

        local bearing = atan2(dw, dn)
        local spread = sqrt(disc)
        local bestError, bestYaw, bestPitch = math.huge
        for sign = -1, 1, 2 do
            local t = (zoom + sign * spread) / raySquared
            if t > 1 then
                local f, up = t - zoom, t * ry
                local r = sqrt(f * f + up * up)
                if r > abs(dz) then
                    local zAngle = asin(dz / r)
                    for side = 1, 2 do
                        local rollFreeAngle = side == 1 and zAngle or pi - zAngle
                        local pitch = wrap(atan2(up, f) - rollFreeAngle)
                        if pitch > -1.15 and pitch < 1.45 then
                            local ahead = f * cos(pitch) + up * sin(pitch)
                            local yaw = wrap(bearing + atan2(t * rx, ahead))
                            local error = abs(wrap(yaw - camera.yaw)) + 0.65 * abs(pitch - camera.pitch)
                            if error < bestError then bestError, bestYaw, bestPitch = error, yaw, pitch end
                        end
                    end
                end
            end
        end
        return bestYaw, bestPitch
    end

    function ground.camera(root, previous, navigation)
        local n, w, z, map = scene.read(G.UnitPosition, "player")
        local facing = scene.read(G.GetPlayerFacing)
        local zoom = scene.zoom()
        local width, height = root:GetWidth(), root:GetHeight()
        if not (scene.finite(n) and scene.finite(w) and scene.finite(z) and scene.finite(map)
            and scene.finite(facing) and zoom and width > 0 and height > 0) then return end

        local matching = previous and previous.map == map and previous or nil
        local camera = {
            n = n, w = w, z = z, map = map, zoom = zoom,
            halfWidth = halfVerticalFOV * width / height, halfHeight = halfVerticalFOV,
            yaw = facing + (matching and matching.offset or 0), pitch = matching and matching.pitch or defaultPitch,
        }
        local id, markerN, markerW = markerWorld(navigation)
        if id == map then
            local yaw, pitch = calibrate(camera, navigation, markerN, markerW)
            if yaw then camera.yaw, camera.pitch = yaw, pitch end
        end
        camera.offset = wrap(camera.yaw - facing)
        camera.fn, camera.fw = cos(camera.yaw), sin(camera.yaw)
        camera.cp, camera.sp = cos(camera.pitch), sin(camera.pitch)
        return camera
    end

    function ground.pick(camera, u, v)
        if not camera then return end
        local rx = (2 * u - 1) * camera.halfWidth
        local ry = (2 * v - 1) * camera.halfHeight
        local down = camera.sp - ry * camera.cp
        local height = pivotHeight + camera.zoom * camera.sp
        if down <= 0.001 or height <= 0.1 then return end
        local depth = height / down
        local ahead = (depth - camera.zoom) * camera.cp + depth * ry * camera.sp
        local right = depth * rx
        if ahead * ahead + right * right > maxPlacementDistance * maxPlacementDistance then return end
        return {
            n = camera.n + ahead * camera.fn + right * camera.fw,
            w = camera.w + ahead * camera.fw - right * camera.fn,
            z = camera.z, map = camera.map,
        }
    end

    function ground.project(camera, point)
        if not camera or camera.map ~= point.map then return end
        local dn, dw, dz = point.n - camera.n, point.w - camera.w, point.z - camera.z - pivotHeight
        local ahead = dn * camera.fn + dw * camera.fw
        local right = dn * camera.fw - dw * camera.fn
        local depth = ahead * camera.cp - dz * camera.sp + camera.zoom
        if depth <= 0.2 then return end
        local u = 0.5 + right / (2 * depth * camera.halfWidth)
        local v = 0.5 + (ahead * camera.sp + dz * camera.cp) / (2 * depth * camera.halfHeight)
        if u < 0 or u > 1 or v < 0 or v > 1 then return end
        return u, v, depth, max(0.12, camera.sp)
    end
end
