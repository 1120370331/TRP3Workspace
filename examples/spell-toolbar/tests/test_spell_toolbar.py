"""Exercise the exported item through TRP3's workflow compiler on a mock UI."""

import importlib.util
import json
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[3]
ITEM = ROOT / 'examples/spell-toolbar'
spec = importlib.util.spec_from_file_location('engine_checks', ROOT / 'tools/test-engine.py')
engine = importlib.util.module_from_spec(spec)
spec.loader.exec_module(engine)


class SpellToolbarTests(unittest.TestCase):
    item_dir = ITEM.name
    native_package = engine.EngineTests.native_package
    native_startup = engine.EngineTests.native_startup
    advance = engine.EngineTests.advance

    def setUp(self):
        self.lua = engine.LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute((ROOT / 'tests/support/mock-wow.lua').read_text('utf-8'))
        self.manifest = self.lua.table_from(json.loads((ITEM / 'item.json').read_text('utf-8')))
        self.lua.globals().manifest = self.manifest
        self.lua.execute(r'''
item = {id = manifest.rootId, vars = {}}
Mock.inventory.content['1'] = item
local Frame = getmetatable(UIParent)
local create = CreateFrame
function CreateFrame(kind, name, ...)
    local frame = create(kind, name, ...)
    if name then _G[name] = frame end
    return frame
end
function Frame:CreateLine() return CreateFrame('Line', nil, self) end
function Frame:SetStartPoint(...) self.startPoint = {...} end
function Frame:SetEndPoint(...) self.endPoint = {...} end
function Frame:SetThickness(width) self.thickness = width end
function Frame:IsMouseOver() return self == Mock.hover end
function Frame:GetLeft() return self.left or 0 end
function Frame:GetBottom() return self.bottom or 0 end
function Frame:GetCenter() return self.centerX, self.centerY end
local setPoint = Frame.SetPoint
function Frame:SetPoint(point, relative, ...)
    if relative and relative.rejectAnchor then error('restricted anchor') end
    setPoint(self, point, relative, ...)
end
function GetCursorPosition() return Mock.x or 0, Mock.y or 0 end
function UnitExists(unit) return unit == 'player' or Mock.hasTarget end
local secret = {}
function issecretvalue(value) return value == secret end
Mock.secret = secret
Mock.plates = {}
C_NamePlate = {GetNamePlateForUnit = function(unit) return Mock.plates[unit] end}
function GetCameraZoom() return Mock.cameraZoom end
function GetPlayerFacing() return Mock.facing end
function UnitPosition() return Mock.north, Mock.west, Mock.elevation, Mock.instance end
function GetGameTime() return Mock.hour, 0 end
function IsOutdoors() return Mock.outdoors end
function UnitDistanceSquared() return Mock.distanceSquared, Mock.distanceChecked end
Enum = {NavigationState = {Invalid = 0, Occluded = 1, InRange = 2, Disabled = 3}}
C_Map = {
    GetUserWaypoint = function() return Mock.waypoint end,
    GetWorldPosFromMapPos = function()
        if not Mock.markerNorth then return end
        return Mock.markerInstance, {GetXY = function() return Mock.markerNorth, Mock.markerWest end}
    end,
}
C_SuperTrack = {IsSuperTrackingUserWaypoint = function() return Mock.tracked == true end}
C_Navigation = {
    GetFrame = function() return Mock.nav end,
    HasValidScreenPosition = function() return Mock.valid == true end,
    WasClampedToScreen = function() return Mock.clamped == true end,
    GetTargetState = function() return Mock.navState end,
    GetDistance = function() return Mock.navDistance end,
}
function Mock.getLabel(label)
    for _, widget in ipairs(Mock.frames) do
        if widget.kind == 'FontString' and widget.text == label and widget:IsShown() then return widget end
    end
end
function Mock.press(label)
    local caption = assert(Mock.getLabel(label), label)
    caption.parent.scripts.OnClick(caption.parent, 'LeftButton')
end
function Mock.children(parent, kind)
    local found = {}
    for _, widget in ipairs(Mock.frames) do
        if widget.kind == kind and widget.parent == parent and widget:IsShown() then found[#found+1] = widget end
    end
    return found
end
''')
        self.native_startup()

    def use_item(self):
        mock = self.lua.globals().Mock
        mock.executeMacro(mock.prepareUse())
        self.advance(0.11)

    def open_palette(self):
        self.use_item()
        self.lua.execute(r'''
palette = assert(Mock.getLabel('施法工具栏')).parent
picker = assert(TRP3SpellToolbarPointPicker)
for _, frame in ipairs(Mock.frames) do
    if frame.events.PLAYER_TARGET_CHANGED then layer = frame end
end
assert(layer and not picker:IsShown())
''')

    def test_on_use_waits_for_secure_click_and_reopens_existing_palette(self):
        self.lua.globals().Mock.prepareUse()
        self.advance(0.11)
        self.lua.execute(r'''
assert(not Mock.getLabel('施法工具栏'))
assert(Mock.messages[1]:find('[风暴施法器]', 1, true))
assert(not TRP3_TentacleFilter)
''')
        self.open_palette()
        self.lua.execute(r'''
assert(TRP3_API.script.runLuaScriptEffect == Mock.originalExecutor)
assert(#UISpecialFrames == 1)
assert(Mock.getLabel('风暴漩涡') and Mock.getLabel('奥术印记') and Mock.getLabel('晨曦光环'))
firstCount = #Mock.frames
Mock.press('×')
assert(not palette:IsShown())
''')
        self.use_item()
        self.lua.execute('assert(palette:IsShown() and #Mock.frames == firstCount and #UISpecialFrames == 1)')

    def test_ground_picker_scales_coordinates_and_restores_mouse_input(self):
        self.open_palette()
        self.lua.execute(r'''
Mock.uiScale = 0.8
UIParent:SetSize(1000, 700)
UIParent.left, UIParent.bottom = 10, 12
Mock.x, Mock.y = 208, 233.6
Mock.press('风暴漩涡')
''')
        self.advance(0.05)
        self.lua.execute(r'''
local reticle = assert(Mock.children(picker, 'Frame')[1])
assert(math.abs(reticle.point[4] - 250) < 0.001 and math.abs(reticle.point[5] - 280) < 0.001)
assert(Mock.getLabel('X 25.0%   Y 60.0%'))
Mock.hover = palette
picker.scripts.OnClick(picker, 'LeftButton')
assert(picker:IsShown() and #Mock.children(layer, 'Frame') == 0)
Mock.hover = nil
Mock.x, Mock.y = -100, -100
picker.scripts.OnClick(picker, 'LeftButton')
assert(picker:IsShown())
picker.scripts.OnClick(picker, 'RightButton')
assert(not picker:IsShown() and #Mock.children(layer, 'Frame') == 0)
Mock.press('风暴漩涡')
Mock.pressEscape()
assert(not picker:IsShown() and palette:IsShown())
Mock.press('风暴漩涡')
Mock.x, Mock.y = 408, 289.6
picker.scripts.OnClick(picker, 'LeftButton')
assert(not picker:IsShown() and Mock.getLabel('X 50.0%   Y 50.0%'))
storm = assert(Mock.children(layer, 'Frame')[1])
assert(math.abs(storm.point[4] - 500) < 0.001 and math.abs(storm.point[5] - 350) < 0.001)
UIParent:SetSize(800, 600)
layer.scripts.OnSizeChanged(layer)
assert(math.abs(storm.point[4] - 400) < 0.001 and math.abs(storm.point[5] - 300) < 0.001)
originalArc = Mock.children(storm, 'Line')[1].startPoint[3]
''')
        self.advance(0.3)
        self.lua.execute("assert(Mock.children(storm, 'Line')[1].startPoint[3] ~= originalArc)")
        self.advance(3.0)
        self.lua.execute('assert(not storm:IsShown() and not layer.scripts.OnUpdate)')

    def test_object_cast_tracks_nameplate_falls_back_and_stops_on_target_change(self):
        self.open_palette()
        self.lua.execute(r'''
Mock.press('奥术印记')
assert(Mock.getLabel('请先选中一个可见的游戏内单位'))
Mock.hasTarget = Mock.secret
Mock.press('奥术印记')
assert(#Mock.children(layer, 'Frame') == 0)
Mock.hasTarget = true
TargetFrame = CreateFrame('Frame', nil, UIParent)
TargetFramePortrait = TargetFrame:CreateTexture()
targetPlate = CreateFrame('Frame', nil, UIParent)
Mock.plates.target = targetPlate
Mock.press('奥术印记')
seal = assert(Mock.children(layer, 'Frame')[1])
assert(seal.point[2] == targetPlate)
targetPlate:Hide()
''')
        self.advance(0.14)
        self.lua.execute(r'''
assert(seal.point[2] == TargetFramePortrait)
Mock.fire('PLAYER_TARGET_CHANGED')
assert(not seal:IsShown() and not seal.point)
targetPlate.rejectAnchor = true
targetPlate:Show()
Mock.press('奥术印记')
assert(seal:IsShown() and seal.point[2] == TargetFramePortrait)
assert(Mock.getLabel('奥术印记已施放 · 显示于目标框体'))
''')

    def test_waypoint_cast_snaps_tracks_world_projection_and_respects_occlusion(self):
        self.open_palette()
        self.lua.execute(r'''
UIParent:SetSize(1000, 800)
Mock.tracked, Mock.valid, Mock.navState, Mock.navDistance = true, true, 2, 20
Mock.nav = CreateFrame('Frame', nil, UIParent)
Mock.nav:SetScale(0.5)
Mock.nav.centerX, Mock.nav.centerY = 720, 500
Mock.mapX, Mock.mapY = 0.4, 0.6
Mock.waypoint = {uiMapID = 84, position = {GetXY = function() return Mock.mapX, Mock.mapY end}}
Mock.x, Mock.y = 336, 254
Mock.press('风暴漩涡')
''')
        self.advance(0.06)
        self.lua.execute(r'''
assert(Mock.getLabel('已吸附导航点 · 左键确认') and Mock.getLabel('地图 40.0, 60.0 · 20 码'))
local reticle = assert(Mock.children(picker, 'Frame')[1])
assert(math.abs(reticle.point[4] - 360) < 0.001 and math.abs(reticle.point[5] - 250) < 0.001)
picker.scripts.OnClick(picker, 'LeftButton')
storm = assert(Mock.children(layer, 'Frame')[1])
assert(math.abs(storm.point[4] - 360) < 0.001 and math.abs(storm.point[5] - 250) < 0.001)
Mock.nav.centerX, Mock.nav.centerY = 1110, 440
''')
        self.advance(0.22)
        self.lua.execute(r'''
assert(math.abs(storm.point[4] - 555) < 0.001 and math.abs(storm.point[5] - 220) < 0.001 and storm.alpha == 1)
Mock.navState = Enum.NavigationState.Occluded
''')
        self.advance(0.05)
        self.lua.execute('assert(storm:IsShown() and storm.alpha < 0.25); Mock.clamped = true')
        self.advance(0.05)
        self.lua.execute('assert(not storm:IsShown()); Mock.clamped = false; Mock.navState = Enum.NavigationState.InRange')
        self.advance(0.05)
        self.lua.execute('assert(storm:IsShown()); Mock.mapX = 0.41')
        self.advance(0.05)
        self.lua.execute('assert(not storm:IsShown()); Mock.nav.centerX = Mock.secret; Mock.press("风暴漩涡")')
        self.advance(0.05)
        self.lua.execute(r'''
assert(not Mock.getLabel('已吸附导航点 · 左键确认'))
picker.scripts.OnClick(picker, 'LeftButton')
assert(storm:IsShown() and math.abs(storm.point[4] - 336) < 0.001)
assert(Mock.mapX == 0.41 and Mock.tracked)
''')

    def test_perspective_changes_with_zoom_and_light_follows_the_game_clock(self):
        self.open_palette()
        self.lua.execute(r'''
Mock.x, Mock.y = 620, 410
Mock.cameraZoom, Mock.hour, Mock.outdoors = 10, 12, true
local function castStorm()
    Mock.press('风暴漩涡')
    picker.scripts.OnClick(picker, 'LeftButton')
    return assert(Mock.children(layer, 'Frame')[1])
end
local storm = castStorm()
local edge = Mock.children(storm, 'Line')[1]
local noonRadius, noonLight = edge.startPoint[3], edge.alpha
local shadow, glow
for _, texture in ipairs(Mock.children(storm, 'Texture')) do
    if texture.blend == 'BLEND' then shadow = texture end
    if texture.blend == 'ADD' and texture.width > 100 then glow = texture end
end
assert(shadow and glow and shadow.width > shadow.height and glow.width > glow.height)
local noonRed = glow.vertexColor[1]
Mock.cameraZoom, Mock.hour = 34, 0
assert(storm == castStorm())
assert(edge.startPoint[3] < noonRadius * 0.7)
assert(edge.alpha < noonLight and glow.vertexColor[1] < noonRed)
assert(storm.point[4] == 620 and storm.point[5] == 410)

Mock.press('×')
''')
        self.use_item()
        self.lua.execute(r'''
Mock.hasTarget, Mock.distanceChecked = true, true
Mock.plates.target = CreateFrame('Frame', nil, UIParent)
Mock.distanceSquared = 100
Mock.press('奥术印记')
local seal = assert(Mock.children(layer, 'Frame')[1])
local ring = Mock.children(seal, 'Line')[1]
local closeRadius = ring.startPoint[3]
Mock.distanceSquared = 1600
Mock.press('奥术印记')
assert(ring.startPoint[3] < closeRadius * 0.75)
''')

    def test_ground_reprojects_anchor_when_walking_turning_and_zooming(self):
        self.open_palette()
        self.lua.execute(r'''
UIParent:SetSize(1000, 800)
Mock.north, Mock.west, Mock.elevation, Mock.instance = 100, 200, 20, 1
Mock.facing, Mock.cameraZoom = 0, 12
Mock.x, Mock.y = 500, 370
Mock.press('风暴漩涡')
picker.scripts.OnClick(picker, 'LeftButton')
storm = assert(Mock.children(layer, 'Frame')[1])
assert(Mock.getLabel('风暴漩涡已施放 · 地面估算'))
assert(math.abs(storm.point[4] - 500) < 0.001 and math.abs(storm.point[5] - 370) < 0.001)
Mock.north, Mock.west = 102, 202
''')
        self.advance(0.08)
        self.lua.execute(r'''
assert(storm.point[4] > 530 and storm.point[5] < 355)
movedX, movedY = storm.point[4], storm.point[5]
Mock.cameraZoom = 24
''')
        self.advance(0.08)
        self.lua.execute(r'''
assert(storm.point[4] < movedX and storm.point[5] > movedY)
zoomedX = storm.point[4]
Mock.facing = 0.2
''')
        self.advance(0.08)
        self.lua.execute(r'''
assert(storm.point[4] > zoomedX)
Mock.facing = math.pi
Mock.cameraZoom = 0
''')
        self.advance(0.08)
        self.lua.execute('assert(not storm:IsShown()); Mock.facing, Mock.cameraZoom = 0, 12')
        self.advance(0.08)
        self.lua.execute('assert(storm:IsShown()); Mock.instance = 2')
        self.advance(0.08)
        self.lua.execute('assert(not storm:IsShown())')

    def test_visible_marker_calibrates_free_camera_without_moving_the_player(self):
        self.open_palette()
        self.lua.execute(r'''
UIParent:SetSize(1000, 800)
Mock.north, Mock.west, Mock.elevation, Mock.instance = 100, 200, 20, 1
Mock.facing, Mock.cameraZoom = 0, 14
Mock.markerNorth, Mock.markerWest, Mock.markerInstance = 144, 196, 1
Mock.tracked, Mock.valid, Mock.navState = true, true, Enum.NavigationState.InRange
Mock.nav = CreateFrame('Frame', nil, UIParent)
Mock.waypoint = {uiMapID = 84, position = {GetXY = function() return 0.4, 0.6 end}}

-- Independent fixture camera. Its world origin and axes define the marker and
-- the expected location of another point on the same horizontal plane.
function fixtureProjection(north, west, yaw, pitch)
    local cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    local cameraN = Mock.north - Mock.cameraZoom * cy * cp
    local cameraW = Mock.west - Mock.cameraZoom * sy * cp
    local dn, dw, dz = north - cameraN, west - cameraW, -1.65 - Mock.cameraZoom * sp
    local right = dn * sy - dw * cy
    local up = dn * cy * sp + dw * sy * sp + dz * cp
    local depth = dn * cy * cp + dw * sy * cp - dz * sp
    local pixels = 400 / math.tan(math.pi / 8)
    return 500 + right * pixels / depth, 400 + up * pixels / depth
end

Mock.nav.centerX, Mock.nav.centerY = fixtureProjection(144, 196, 0.14, 0.30)
Mock.x, Mock.y = fixtureProjection(114, 197, 0.14, 0.30)
Mock.press('风暴漩涡')
picker.scripts.OnClick(picker, 'LeftButton')
storm = assert(Mock.children(layer, 'Frame')[1])
assert(Mock.getLabel('风暴漩涡已施放 · 地面估算'))
Mock.nav.centerX, Mock.nav.centerY = fixtureProjection(144, 196, -0.20, 0.22)
expectedX, expectedY = fixtureProjection(114, 197, -0.20, 0.22)
''')
        self.advance(0.08)
        self.lua.execute(r'''
assert(math.abs(storm.point[4] - expectedX) < 0.001)
assert(math.abs(storm.point[5] - expectedY) < 0.001)
assert(Mock.facing == 0 and Mock.north == 100)
Mock.valid = false
''')
        self.advance(0.08)
        self.lua.execute(r'''
assert(storm:IsShown())
assert(math.abs(storm.point[4] - expectedX) < 0.001)
assert(math.abs(storm.point[5] - expectedY) < 0.001)
''')

    def test_sky_and_restricted_position_fall_back_to_screen(self):
        self.open_palette()
        self.lua.execute(r'''
UIParent:SetSize(1000, 800)
Mock.north, Mock.west, Mock.elevation, Mock.instance = 100, 200, 20, 1
Mock.facing, Mock.cameraZoom = 0, 12
Mock.x, Mock.y = 500, 798
Mock.press('风暴漩涡')
picker.scripts.OnClick(picker, 'LeftButton')
assert(Mock.getLabel('风暴漩涡已施放 · 屏幕落点'))
Mock.elevation = Mock.secret
Mock.x, Mock.y = 500, 340
Mock.press('风暴漩涡')
picker.scripts.OnClick(picker, 'LeftButton')
assert(Mock.getLabel('风暴漩涡已施放 · 屏幕落点'))
''')

    def test_aura_uses_player_anchor_and_reuses_effect_regions(self):
        self.open_palette()
        self.lua.execute(r'''
Mock.plates.player = CreateFrame('Frame', nil, UIParent)
Mock.press('晨曦光环')
aura = assert(Mock.children(layer, 'Frame')[1])
assert(aura.point[2] == Mock.plates.player)
''')
        self.advance(1.2)
        self.lua.execute(r'''
assert(#Mock.children(aura, 'Line') == 72)
Mock.plates.player = nil
''')
        self.advance(0.15)
        self.lua.execute(r'''
assert(aura.point[2] == UIParent and aura.point[3] == 'CENTER')
firstCount = #Mock.frames
Mock.press('晨曦光环')
assert(Mock.getLabel('晨曦光环已施放 · 显示于画面中央'))
''')
        self.advance(1.4)
        self.lua.execute(r'''
assert(#Mock.frames == firstCount)
Mock.press('风暴漩涡')
Mock.press('×')
assert(not picker:IsShown() and not aura:IsShown() and not layer.scripts.OnUpdate)
''')


if __name__ == '__main__':
    unittest.main(verbosity=2)
