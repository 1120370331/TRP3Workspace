return function(M, G)
    local sin, cos, sqrt, pi = math.sin, math.cos, math.sqrt, math.pi
    local max, min = math.max, math.min
    local scene = {}
    M.scene = scene

    function scene.isSecret(value)
        return G.issecretvalue and G.issecretvalue(value)
    end

    function scene.finite(value)
        return not scene.isSecret(value) and type(value) == "number" and value == value and math.abs(value) < math.huge
    end

    function scene.read(reader, ...)
        if type(reader) ~= "function" then return end
        local ok, a, b, c, d = G.pcall(reader, ...)
        if ok and not (scene.isSecret(a) or scene.isSecret(b) or scene.isSecret(c) or scene.isSecret(d)) then
            return a, b, c, d
        end
    end

    local read, finite = scene.read, scene.finite

    function scene.zoom()
        local zoom = read(G.GetCameraZoom)
        if finite(zoom) and zoom >= 0 then return zoom end
    end

    function scene.environment()
        local zoom = scene.zoom()
        local hour, minute = read(G.GetGameTime)
        local worldLight = read(G.IsOutdoors) ~= false and finite(hour) and finite(minute)
        local daylight, warm, lightX, lightY = 0.62, 0, -0.65, -0.4
        if worldLight then
            local angle = (hour + minute / 60 - 12) * pi / 12
            local elevation = cos(angle)
            daylight = max(0, min(1, (elevation + 0.14) / 0.65))
            warm = max(0, 1 - math.abs(elevation - 0.1) * 3) * 0.18
            lightX, lightY = sin(angle), -0.48
        end
        return {
            zoom = zoom or 14,
            ambient = 0.52 + 0.18 * daylight,
            lightX = lightX,
            lightY = lightY,
            glowR = min(1, 0.82 + 0.18 * daylight + warm),
            glowG = 0.88 + 0.1 * daylight,
            glowB = 1 - warm,
        }
    end

    function scene.targetDistance()
        local squared, checked = read(G.UnitDistanceSquared, "target")
        if checked == true and finite(squared) and squared >= 0 then return sqrt(squared) end
    end

    function scene.waypoint(root)
        local map, track, nav = G.C_Map, G.C_SuperTrack, G.C_Navigation
        if not (map and track and nav and read(track.IsSuperTrackingUserWaypoint) == true) then return end
        if read(nav.HasValidScreenPosition) ~= true or read(nav.WasClampedToScreen) ~= false then return end
        local wp = read(map.GetUserWaypoint)
        local region = read(nav.GetFrame)
        if not (wp and finite(wp.uiMapID) and region) then return end
        local position = wp.position
        if scene.isSecret(position) or not position then return end
        local mx, my = read(position.GetXY, position)
        local x, y = read(region.GetCenter, region)
        local rootScale = root:GetEffectiveScale()
        local scale = read(region.GetEffectiveScale, region) or rootScale
        local width, height = root:GetWidth(), root:GetHeight()
        local left, bottom = root:GetLeft(), root:GetBottom()
        if not (finite(mx) and finite(my) and finite(x) and finite(y) and finite(scale) and scale > 0
            and left and bottom and width > 0 and height > 0 and rootScale > 0) then return end
        scale = scale / rootScale
        local u, v = (x * scale - left) / width, (y * scale - bottom) / height
        if u < 0 or u > 1 or v < 0 or v > 1 then return end
        local state = read(nav.GetTargetState)
        local states = G.Enum and G.Enum.NavigationState
        if states and state ~= nil and (state == states.Invalid or state == states.Disabled) then return end
        local distance = read(nav.GetDistance)
        return {
            map = wp.uiMapID, x = mx, y = my, u = u, v = v, position = position,
            distance = finite(distance) and distance >= 0 and distance or nil,
            occluded = states and state == states.Occluded,
        }
    end

    function scene.view(environment, v, distance, hud, occluded, cameraDepth, sinPitch)
        local zoomScale = hud and 1 or 26 / (12 + environment.zoom)
        local distanceScale = distance and 24 / (11 + distance) or (1.14 - 0.45 * v)
        local scale = cameraDepth and max(0.28, min(1.6, 28 / (8 + cameraDepth)))
            or (hud and 1 or max(0.38, min(1.48, zoomScale * distanceScale)))
        local tilt = sinPitch and min(0.85, sinPitch) or (0.55 - 0.32 * v)
        return {
            scale = scale, depth = 290 / sqrt(scale), sinTilt = tilt, cosTilt = sqrt(1 - tilt * tilt),
            environment = environment, visibility = occluded and 0.21 or 1,
        }
    end

    -- x is right, y is away along the local ground plane, and z is height above it.
    function scene.project(view, x, y, z)
        local forward = y * view.cosTilt - z * view.sinTilt
        local scale = view.scale * view.depth / max(view.depth * 0.32, view.depth + forward)
        return x * scale, (y * view.sinTilt + z * view.cosTilt) * scale, scale
    end
end
