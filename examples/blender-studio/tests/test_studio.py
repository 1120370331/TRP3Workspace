"""Real Lua and upstream workflow compiler; labelled WoW API double, not a GPU test."""
from pathlib import Path
import importlib.util
import json
import unittest

ROOT = Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location('engine_checks', ROOT / 'tools/test-engine.py')
engine = importlib.util.module_from_spec(spec)
spec.loader.exec_module(engine)


class StudioTests(unittest.TestCase):
    item_dir = 'blender-studio'
    start = engine.EngineTests.start
    advance = engine.EngineTests.advance
    native_package = engine.EngineTests.native_package
    def native_startup(self):
        root=engine.EngineTests.native_startup(self)
        self.lua.execute('TRP3_DB.my={};TRP3_DB.global=Mock.classes')
        return root

    def setUp(self):
        engine.EngineTests.setUp(self)
        for name in ['scene-document', 'model-scene-native', 'model-scene-tools', 'model-scene', 'snapshot-codec', 'snapshot-pack', 'snapshot-viewer', 'snapshot-items', 'forms', 'window', 'housing-blueprints']:
            self.lua.execute((ROOT / f'framework/item-game/{name}.lua').read_text('utf-8'))(self.E, self.lua.globals())
        self.lua.execute('''
local Frame=getmetatable(CreateFrame("Frame"))
-- Model the studio's real TOPLEFT(12,-44)/BOTTOMRIGHT(-12,34) anchors.
-- The shared mock defaults to the older performance-lab canvas margins.
local point,height=Frame.SetPoint,Frame.GetHeight
function Frame:SetPoint(...)
 local a={...};if a[1]=="TOPLEFT" and a[2]==12 and a[3]==-44 then self.studioCanvas=true end
 return point(self,...)
end
function Frame:GetHeight()if self.studioCanvas then return self.parent:GetHeight()-78 end;return height(self)end
TRP3_DB={my={},global=Mock.classes}
function TRP3_API.extended.registerObject(id,definition)Mock.classes[id]=definition end
function TRP3_API.security.computeSecurity(id,definition)definition.securityLevel=1 end
function Frame:SetResizable(value)self.resizable=value end
function Frame:SetResizeBounds(...)self.resizeBounds={...}end
function Frame:StartSizing(corner)self.sizing=corner end
function Frame:StopMovingOrSizing()self.sizing=nil end
function Frame:CreateLine()return CreateFrame("Line",nil,self)end
function Frame:SetStartPoint(_,x,y)self.start={x=x,y=y}end
function Frame:SetEndPoint(_,x,y)self.finish={x=x,y=y}end
function Frame:SetThickness(value)self.thickness=value end
function Frame:Project3DPointTo2D(x,y,z)
 local c,a=self.cameraPosition,self.cameraAxes;if not c or not a then return end
 x,y,z=x-c.x,y-c.y,z-c.z
 local depth=x*a[1]+y*a[2]+z*a[3];if depth<=.01 then return end
 local right=x*a[4]+y*a[5]+z*a[6];local up=x*a[7]+y*a[8]+z*a[9]
 local h,w=self:GetHeight(),self:GetWidth();local scale=self:GetEffectiveScale();local factor=h/(2*depth*math.tan(self.fov/2))
 return (w/2+right*factor)*scale,(h/2+up*factor)*scale,depth
end
function IsShiftKeyDown()return Mock.shift==true end
function IsControlKeyDown()return Mock.ctrl==true end
function Frame:EnableMouseWheel(value)self.wheel=value end
function Frame:SetUnit(unit)self:SetDisplayInfo(49)end
function Frame:GetDisplayInfo()return self.displayID end
function Frame:SetModelByUnit(unit)self:SetDisplayInfo(49);return true end
function Frame:GetItemTransmogInfo(slot)return {appearanceID=slot*10,secondaryAppearanceID=0,illusionID=0}end
function Frame:SetItemTransmogInfo(info,slot)self.equipment=self.equipment or {};self.equipment[slot]=info;return Mock.equipmentFailure and 1 or 0 end
function Frame:UndressSlot(slot)self.equipment=self.equipment or {};self.equipment[slot]={appearanceID=0}end
function Frame:SetDesaturation(v)self.desaturation=v end
function Frame:SetPitch(v)self.pitch=v end
function Frame:SetRoll(v)self.roll=v end
function Frame:SetAutoDress(v)self.autoDress=v end
function Frame:SetUseCenterForOrigin()end
function Frame:SetLightVisible(v)self.lightVisible=v end
function Frame:SetLightAmbientColor(...)self.ambient={...}end
function Frame:SetLightDiffuseColor(...)self.diffuse={...}end
function Frame:SetLightDirection(...)self.lightDirection={...}end
function visibleText(text)
 for _,f in ipairs(Mock.frames)do
  if f.text==text and f.parent and f.parent:IsShown() and f.parent.scripts.OnClick then
   return f.parent
  end
 end
 if session and session.view and session.view.gameSurface then
  for _,pool in pairs(session.view.gameSurface.cache.pools)do for _,n in ipairs(pool)do
   if n.tooltip==text and n.object:IsShown()then return n.object end
  end end
 end
end
function clickText(text)
 local button=visibleText(text)
 if button then button.scripts.OnClick(button,"LeftButton");return end
 error("missing visible button: "..text)
end
function inputText(text)
 local cache=session.forms.cache;local tokens={};for t in text:gmatch("[^,%s]+")do tokens[#tokens+1]=t end
 for i,row in ipairs(cache.rows)do if row.edit:IsShown()then row.edit:SetText(tokens[i] or "")end end
 cache.apply:GetScript("OnClick")()
 assert(not session.stopping,"session stopped after input")
end
function fillForm(values)
 local cache=session.forms.cache
 for _,row in ipairs(cache.rows)do if row.edit:IsShown() and values[row.id]~=nil then row.edit:SetText(tostring(values[row.id]))end end
 cache.apply:GetScript("OnClick")()
 assert(not session.stopping,"session stopped after form")
end
Mock.nodes={}
local newSurface=E.newSurface
E.newSurface=function(...)
 local surface=newSurface(...);local draw=surface.draw
 surface.draw=function(id,spec)local node=draw(id,spec);node.previewSpec=spec;Mock.nodes[id]=node;return node end
 return surface
end
function ensureNode(id)
 if Mock.nodes[id] and Mock.nodes[id].object:IsShown()then return end
 local function raw(key)local n=assert(Mock.nodes[key],key);assert(n.object:IsShown(),key);n.object:GetScript("OnClick")(n.object,"LeftButton")end
 if Mock.nodes.focus_view and Mock.nodes.focus_view.text=="还原"then raw("focus_view")end
 if id:find("axis_value_",1,true)==1 or id:find("rotation_value_",1,true)==1 or id:find("scale_value_",1,true)==1 then raw("properties_object")
 elseif id=="search" or id=="category" or id:find("result_",1,true)==1 then raw("menu_add")
 elseif id=="show_all" then raw("menu_select")
 elseif id=="local_view" or id:find("view_",1,true)==1 or id=="focus"then raw("menu_view")
 elseif id=="capture"then raw("menu_render")
 elseif id=="transform" or id=="duplicate" or id=="delete" or id=="equipment" or id=="pose"then raw("menu_object")end
end
function clickNode(id)
 ensureNode(id)
 local n=assert(Mock.nodes[id],id);assert(n.object:IsShown() and n.enabled,id)
 n.object:GetScript("OnClick")(n.object,"LeftButton")
 assert(not session.stopping,"game stopped")
end
function editNode(id,text)
 ensureNode(id)
 local e=assert(Mock.nodes[id],id).object;assert(e:IsShown())
 e:SetFocus();e:GetScript("OnEditFocusGained")();e:SetText(text);e:GetScript("OnEnterPressed")()
end
''')

    def boot(self):
        project = ROOT / 'examples/blender-studio'
        manifest = json.loads((project / 'item.json').read_text('utf-8'))
        self.manifest.logPolicy = self.E.JSON.decode(json.dumps(manifest['build']['logs']))
        self.manifest.sceneItems = self.lua.table_from(['photo'])
        reader=(project/'dist/snapshot-reader.json').read_text('utf-8')
        self.lua.globals().readerTemplateText=reader
        self.lua.execute('Mock.classes[manifest.rootId].IN={ig_snapshot_reader={PA={{TX=readerTemplateText}}}}')
        parts = ['local G=_G;local modules={}']
        for name, path in manifest['modules'].items():
            parts.append('modules[' + json.dumps(name) + ']=(function()\n' + (project / path).read_text('utf-8') + '\nend)()')
        parts.append('local game=(function()\n' + (project / 'game.lua').read_text('utf-8') + '\nend)()\nreturn function(ctx)return game(ctx,modules)end')
        self.start('\n'.join(parts))
        self.advance(.05)

    def click(self, text):
        if not self.lua.globals().visibleText(text):
            if text in ('截图 / 预览', '截图尺寸'):
                self.lua.globals().clickText('渲染')
            elif text in ('背景颜色 / 贴图', '滤镜 / 曝光'):
                self.lua.globals().clickText('世界属性')
            elif text in ('摄像机位置 / 焦距', '设为主摄像机'):
                self.lua.globals().clickText('输出属性')
            elif text in ('精确变换', 'NPC / 角色装备', '动画与定格时间', '复制对象', '删除对象', '对象名称'):
                self.lua.globals().clickText('物体')
            elif text in ('回到主镜头','透视','前视 1','右视 3','顶视 7','聚焦 F','独立查看 /','退出独立查看 /'):
                self.lua.globals().clickText('视图')
            elif text == '显示全部':self.lua.globals().clickText('选择')
            elif text == '诊断日志':self.lua.globals().clickText('帮助')
            elif text in ('重命名','保存项目'):self.lua.globals().clickText('文件')
            elif text in ('撤销','重做'):self.lua.globals().clickText('编辑')
            else:self.lua.globals().clickText('添加')
        self.lua.globals().clickText(text)
        self.assertFalse(self.lua.eval('session.stopping'))

    def pointer_fixture(self):
        self.lua.execute('''
local scene=session.modelScene
scene.frame.GetLeft=function()return 0 end;scene.frame.GetTop=function()return 700 end
Mock.cursorX,Mock.cursorY=scene.project(scene.modelBounds("model_1"));Mock.mouse={}
GetCursorPosition=function()local scale=scene.frame:GetEffectiveScale();return Mock.cursorX*scale,(700-Mock.cursorY)*scale end
IsMouseButtonDown=function(button)return Mock.mouse[button]==true end
function pointerEvent(phase,x,y,button)
 Mock.cursorX,Mock.cursorY=x,y;local input=scene.inputFrame
 if phase=="down"then Mock.mouse[button]=true;input:GetScript("OnMouseDown")(input,button)
 elseif phase=="up"then Mock.mouse[button]=false;input:GetScript("OnMouseUp")(input,button)
 else scene.update()end
 assert(not session.stopping,table.concat(Mock.messages," / "))
end
''')

    def test_edit_capture_export_is_detached_idempotent_and_portable(self):
        self.boot()
        self.click('憎恶')
        self.click('精确变换')
        self.lua.globals().inputText('1 2 3 0 0 90 2')
        self.click('NPC / 角色装备')
        self.lua.execute('fillForm({slot=1,appearance=123,secondary=0,illusion=0})')
        self.click('NPC / 角色装备')
        self.lua.execute('fillForm({slot=16,appearance=456,secondary=0,illusion=7})')
        self.click('截图尺寸')
        self.lua.globals().inputText('640 360')
        self.advance(.1)
        self.lua.execute('''
local h=session.modelScene.actors.model_1
assert(h.actor.position.x==.5 and h.actor.position.y==1 and h.actor.position.z==1.5)
assert(h.actor.equipment[16].appearanceID==456 and h.ready)
''')
        self.click('截图 / 预览')
        self.click('导出截图道具')
        self.lua.execute('''
photo=session.host.findItem(function(o)return o.vars and o.vars.IG_SCENE_RECEIPT end)
assert(photo and not photo.id:find(" ") and photo.id~=manifest.rootId)
local d=E.snapshotCodec.decode(Mock.classes[photo.id].IN.image.PA[1].TX)
assert(d.width==640 and d.height==360 and d.models[1].position.x==1)
local original=session.callbacks.onSave().document
local r=session.ctx.snapshots.publish("photo",original,"photo_1")
assert(r.status=="complete" and session.host.itemCount(photo.id)==1)
local changed=E.util.copy(original);changed.title="different"
assert(session.ctx.snapshots.publish("photo",changed,"photo_1").reason=="operation_id_conflict")
''')
        self.click('返回编辑')
        self.click('删除对象')
        self.lua.execute('''
assert(#session.callbacks.onSave().document.models==0)
assert(#E.snapshotCodec.decode(Mock.classes[photo.id].IN.image.PA[1].TX).models==1)
session.stop("close")
-- Simulate receipt by a different owner: no editor instance and no live player source.
Mock.inventory.content={receipt=photo};item=photo;args={object=photo,container=Mock.inventory}
''')
        self.lua.execute('Mock.classes[manifest.rootId]=nil;viewer=E.openSnapshot({object=photo,classID=photo.id})')
        self.advance(.3)
        self.lua.execute('''
assert(not viewer.closed and viewer.frozen)
assert(viewer.document.width==640 and viewer.document.height==360)
assert(not viewer.scene.mouseEnabled)
assert(viewer.models[1].model.source.kind=="creatureDisplayID")
assert(photo.vars.IG_SAVE_V1==nil and photo.vars.IG_BOOT_STATUS_V1==nil)
''')

    def test_failed_validation_preserves_project_and_close_save(self):
        self.boot()
        self.click('憎恶')
        self.click('精确变换')
        self.lua.globals().inputText('0 0 0 0 0 0 -2')
        self.lua.execute('assert(session.callbacks.onSave().document.models[1].scale==1)')
        self.click('撤销')
        self.lua.execute('assert(#session.callbacks.onSave().document.models==0)')
        self.click('重做')
        self.lua.execute('''
assert(#session.callbacks.onSave().document.models==1)
assert(session.ctx.save.flush("test"))
local original=session.host.write
session.host.write=function()return false,"write_fail"end
session.requestClose("window_closed");assert(not session.stopping)
session.host.write=original;session.requestClose("window_closed");assert(session.stopping)
''')
        self.boot()
        self.lua.execute('assert(#session.callbacks.onSave().document.models==1)')

    def test_unready_and_equipment_failure_prevent_capture(self):
        self.boot()
        self.lua.execute('Mock.modelsNeverLoad=true')
        self.click('憎恶')
        self.click('截图 / 预览')
        self.lua.execute('assert(session.content.viewport.width==1100)')
        self.advance(8.2)
        self.lua.execute('assert(#session.modelScene.status().errors==1)')
        self.click('删除对象')
        self.lua.execute('Mock.modelsNeverLoad=false;Mock.equipmentFailure=true')
        self.click('通灵师')
        self.click('NPC / 角色装备')
        self.lua.execute('fillForm({slot=1,appearance=123,secondary=0,illusion=0})')
        self.click('截图 / 预览')
        self.lua.execute('assert(session.content.viewport.width==1100 and #session.modelScene.status().errors==1)')

    def test_full_bag_pending_receipt_and_trade_do_not_duplicate(self):
        self.boot()
        self.lua.execute('''
local doc=session.callbacks.onSave().document
local add=TRP3_API.inventory.addItem
TRP3_API.inventory.addItem=function()return 1,0 end
assert(session.ctx.snapshots.publish("photo",doc,"full").status=="failed")
TRP3_API.inventory.addItem=add
assert(session.ctx.snapshots.publish("photo",doc,"full").status=="failed")
session.operations.pending={operation="snapshot",item="photo",payload=E.JSON.encode(doc)}
assert(session.ctx.snapshots.publish("photo",doc,"pending").status=="unknown")
item.inTrade=true
assert(session.ctx.snapshots.publish("photo",doc,"trade").status=="failed")
item.inTrade=nil
assert(session.host.itemCount(manifest.rootId.." photo")==0)
''')

    def test_document_rejects_nonportable_sources_and_limits(self):
        self.boot()
        self.click('憎恶')
        self.lua.execute('''
local d=session.callbacks.onSave().document
d.models[1].source={kind="unit",id="player"};assert(not E.validateSceneDocument(d))
d=session.callbacks.onSave().document;d.camera.fov=0;assert(not E.validateSceneDocument(d))
d=session.callbacks.onSave().document;d.models[2]=E.util.copy(d.models[1]);assert(not E.validateSceneDocument(d))
d=session.callbacks.onSave().document;d.width=20000;assert(not E.validateSceneDocument(d))
''')

    def test_pointer_movement_main_camera_freeze_and_pool_reuse(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.pointer_fixture()
        self.lua.execute('''
local scene=session.modelScene
assert(scene.pick(Mock.cursorX,Mock.cursorY)=="model_1")
pointerEvent("down",Mock.cursorX,Mock.cursorY,"LeftButton")
pointerEvent("move",Mock.cursorX+30,Mock.cursorY,"LeftButton")
pointerEvent("up",Mock.cursorX,Mock.cursorY,"LeftButton")
assert(session.callbacks.onSave().document.models[1].position.y~=0)
pointerEvent("down",Mock.cursorX,Mock.cursorY,"RightButton")
pointerEvent("move",Mock.cursorX+50,Mock.cursorY,"RightButton")
pointerEvent("up",Mock.cursorX,Mock.cursorY,"RightButton")
assert(session.callbacks.onSave().workingCamera.yaw~=session.callbacks.onSave().document.camera.yaw)
''')
        self.click('设为主摄像机')
        self.click('截图 / 预览')
        self.lua.execute('''
assert(session.modelScene.camera.yaw==session.callbacks.onSave().document.camera.yaw)
assert(not session.modelScene.inputFrame.mouseEnabled)
''')
        self.advance(.1)
        self.lua.execute('assert(session.modelScene.frame.paused)')
        self.click('返回编辑')
        self.click('截图尺寸')
        self.lua.execute('Mock.pressEscape();assert(not session.paused)')
        self.lua.execute('oldFrame=session.modelScene.frame;oldActor=session.modelScene.actors.model_1.actor;session.stop("close")')
        self.boot()
        self.lua.execute('assert(session.modelScene.frame==oldFrame and session.modelScene.actors.model_1.actor==oldActor)')

    def test_player_capture_and_transform_updates_do_not_reload_models(self):
        self.boot()
        self.click('导入自身模型')
        self.advance(.1)
        self.lua.execute('''
local m=session.callbacks.onSave().document.models[1]
assert(m.source.kind=="creatureDisplayID" and m.source.id==49 and #m.equipment==19)
local h=session.modelScene.actors.model_1;Mock.loadCount=h.actor.modelSetCalls
local doc=session.callbacks.onSave().document;doc.models[1].position.y=2
assert(session.modelScene.setDocument(doc));assert(h.actor.modelSetCalls==Mock.loadCount)
assert(h.actor.equipment[16].appearanceID==160)
''')

    def test_drag_has_bounded_dispatch_no_document_reload_and_one_undo(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.pointer_fixture()
        self.lua.execute('''
local stage=session.modelScene;local documents=stage.counters.documents;local loads=stage.actors.model_1.actor.modelSetCalls
local start=E.util.copy(session.callbacks.onSave().document.models[1].position)
pointerEvent("down",Mock.cursorX,Mock.cursorY,"LeftButton")
for i=1,30 do pointerEvent("move",Mock.cursorX+1,Mock.cursorY,"LeftButton")end
pointerEvent("up",Mock.cursorX,Mock.cursorY,"LeftButton")
assert(stage.counters.pointerMoves==30)
assert(stage.counters.documents==documents and stage.actors.model_1.actor.modelSetCalls==loads)
assert(not session.stopping and stage.guideLineCount>20 and stage.guideLineCount<=256)
Mock.beforeDrag=start
''')
        self.click('撤销')
        self.lua.execute('assert(E.JSON.encode(session.callbacks.onSave().document.models[1].position)==E.JSON.encode(Mock.beforeDrag))')

    def test_keyboard_transform_cancel_axis_lock_and_scale_commit(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.pointer_fixture()
        def key(name):
            self.lua.globals().session.view.frame.GetScript(self.lua.globals().session.view.frame, 'OnKeyDown')(self.lua.globals().session.view.frame, name)
            self.advance(.04)
            self.lua.globals().session.view.frame.GetScript(self.lua.globals().session.view.frame, 'OnKeyUp')(self.lua.globals().session.view.frame, name)
        key('G'); key('X')
        self.lua.execute('''
pointerEvent("move",Mock.cursorX+40,Mock.cursorY,"LeftButton")
local m=session.callbacks.onSave().document.models[1]
assert(m.position.x~=0 and m.position.y==0 and m.position.z==0)
session.requestClose("escape");assert(not session.stopping)
assert(session.callbacks.onSave().document.models[1].position.x==0)
''')
        key('R'); key('Z')
        self.lua.execute('pointerEvent("move",Mock.cursorX+35,Mock.cursorY,"LeftButton")')
        key('ENTER')
        self.lua.execute('assert(session.callbacks.onSave().document.models[1].rotation.z~=0)')
        key('S')
        self.lua.execute('pointerEvent("move",Mock.cursorX+35,Mock.cursorY,"LeftButton")')
        key('ENTER')
        self.lua.execute('assert(session.callbacks.onSave().document.models[1].scale>1 and not session.stopping)')

    def test_bounds_ray_pick_empty_space_orbit_pan_and_hidden_photo_guides(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.pointer_fixture()
        self.lua.execute('''
local stage=session.modelScene
assert(stage.pick(2,2)==nil)
local before=E.util.copy(stage.camera);local target=session.callbacks.onSave().orbitTarget
local M=E.modelSceneMath;local radius=M.length(M.sub(before,target))
pointerEvent("down",Mock.cursorX,Mock.cursorY,"MiddleButton")
pointerEvent("move",Mock.cursorX+70,Mock.cursorY+20,"MiddleButton")
pointerEvent("up",Mock.cursorX,Mock.cursorY,"MiddleButton")
assert(math.abs(M.length(M.sub(stage.camera,target))-radius)<.00001)
assert(stage.camera.x~=before.x and stage.camera.yaw~=before.yaw)
Mock.shift=true;local camera=E.util.copy(stage.camera)
pointerEvent("down",Mock.cursorX,Mock.cursorY,"MiddleButton")
pointerEvent("move",Mock.cursorX+25,Mock.cursorY+10,"MiddleButton")
pointerEvent("up",Mock.cursorX,Mock.cursorY,"MiddleButton");Mock.shift=false
assert(stage.camera.yaw==camera.yaw and M.length(M.sub(stage.camera,camera))>0)
''')
        self.click('截图 / 预览')
        self.advance(.1)
        self.lua.execute('assert(not session.modelScene.guidesFrame:IsShown() and not session.modelScene.groundGuidesFrame:IsShown())')

    def test_reload_persists_bounded_diagnostic_and_previous_log_is_exportable(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.pointer_fixture()
        self.lua.execute('''
pointerEvent("down",Mock.cursorX,Mock.cursorY,"LeftButton")
pointerEvent("move",Mock.cursorX+20,Mock.cursorY,"LeftButton")
pointerEvent("up",Mock.cursorX,Mock.cursorY,"LeftButton")
''')

    def test_compact_forms_keep_scene_visible_and_reject_bad_fields(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.click('截图尺寸')
        self.lua.execute('''
assert(session.forms.isOpen() and not session.paused)
assert(not session.view.cache.logFrame:IsShown() and session.modelScene.frame:IsShown())
assert(session.forms.cache.frame:GetWidth()<session.view.frame:GetWidth()/2)
local width=session.callbacks.onSave().document.width
fillForm({width=0,height=360})
assert(session.forms.isOpen() and session.forms.cache.error:GetText()~="")
assert(session.callbacks.onSave().document.width==width)
fillForm({width=640,height=360})
assert(not session.forms.isOpen() and session.callbacks.onSave().document.width==640)
''')
        self.click('背景颜色 / 贴图')
        self.lua.execute('''
session.forms.cache.rows[1].edit:SetText("0.8")
Mock.pressEscape();assert(not session.forms.isOpen())
assert(session.callbacks.onSave().document.background.color[1]==.23)
''')
        self.click('顶视 7')
        self.click('摄像机位置 / 焦距')
        self.lua.execute('''
local before=session.callbacks.onSave().workingCamera.pitch
session.forms.cache.apply:GetScript("OnClick")()
assert(not session.forms.isOpen() and math.abs(session.callbacks.onSave().workingCamera.pitch-before)<1e-12)
''')

    def test_inline_transform_focus_preserves_draft_and_commits_only_enter(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.lua.execute('''
ensureNode("axis_value_x");Mock.inline=Mock.nodes.axis_value_x
local e=assert(Mock.inline).object;e:SetFocus();e:GetScript("OnEditFocusGained")()
e:SetText("4.25")
session.view.frame:GetScript("OnKeyDown")(session.view.frame,"G")
assert(session.callbacks.onSave().document.models[1].position.x==0)
''')
        self.advance(.5)
        self.lua.execute('''
local e=Mock.inline.object
assert(e:GetText()=="4.25")
e:GetScript("OnEnterPressed")()
assert(session.callbacks.onSave().document.models[1].position.x==4.25)
e:SetFocus();e:GetScript("OnEditFocusGained")();e:SetText("bad")
e:GetScript("OnEnterPressed")();assert(session.callbacks.onSave().document.models[1].position.x==4.25)
e:GetScript("OnEscapePressed")();assert(e:GetText()=="4.250" and not session.stopping)
session.stop("close")
''')
        self.boot()
        self.lua.execute('assert(session.callbacks.onSave().document.models[1].position.x==4.25)')

    def test_scenery_category_search_and_file_model_import(self):
        self.boot()
        self.click('全部模型 ▾')
        self.click('自然 / 植物')
        self.click('艾尔文松树')
        self.advance(.15)
        self.lua.execute('''
local m=session.callbacks.onSave().document.models[1]
assert(m.source.kind=="fileID" and m.source.id==189924)
assert(session.modelScene.actors.model_1.actor.modelSourceKind=="fileID")
assert(not session.forms.isOpen() and not session.view.cache.logFrame:IsShown())
''')
        self.click('自然 / 植物 ▾')
        self.click('家具 / 室内')
        self.click('下一组')
        self.click('矮人书架')
        self.advance(.1)
        self.lua.execute('assert(#session.callbacks.onSave().document.models==2 and session.callbacks.onSave().document.models[2].source.id==197284)')
        self.lua.execute('''
editNode("search","197238")
''')
        self.click('矮人木桶')
        self.lua.execute('assert(session.callbacks.onSave().document.models[3].source.kind=="fileID")')

    def test_left_drag_view_tools_do_not_transform_selected_model(self):
        self.boot()
        self.click('憎恶')
        self.advance(.15)
        self.pointer_fixture()
        self.click('平移视角')
        self.lua.execute('''
Mock.cameraBefore=E.util.copy(session.modelScene.camera)
pointerEvent("down",Mock.cursorX,Mock.cursorY,"LeftButton")
pointerEvent("move",Mock.cursorX+30,Mock.cursorY+20,"LeftButton")
pointerEvent("up",Mock.cursorX,Mock.cursorY,"LeftButton")
assert(E.modelSceneMath.length(E.modelSceneMath.sub(Mock.cameraBefore,session.modelScene.camera))>0)
assert(session.callbacks.onSave().document.models[1].position.x==0)
''')
        self.click('环绕视角')
        self.lua.execute('''
local yaw=session.modelScene.camera.yaw
pointerEvent("down",Mock.cursorX,Mock.cursorY,"LeftButton")
pointerEvent("move",Mock.cursorX+30,Mock.cursorY,"LeftButton")
pointerEvent("up",Mock.cursorX,Mock.cursorY,"LeftButton")
assert(session.modelScene.camera.yaw~=yaw)
''')
        self.click('旋转 R')
        self.lua.execute('''
local stage=session.modelScene;stage.renderGuides()
local x,y
for _,l in ipairs(stage.gizmoSegments)do
 local xx,yy=(l.x1+l.x2)/2,(l.y1+l.y2)/2
 if l.axis=="z" and stage.hitGizmo(xx,yy)=="z"then x,y=xx,yy;break end
end
assert(x,"rotation ring missing")
pointerEvent("down",x,y,"LeftButton")
pointerEvent("move",x+25,y+20,"LeftButton")
pointerEvent("up",x+25,y+20,"LeftButton")
assert(session.callbacks.onSave().document.models[1].rotation.z~=0 and not session.stopping)
''')
        self.advance(10.1)
        self.lua.execute('''
assert(item.vars.IG_PERF_LOG_V1:find("studio.diagnostic",1,true))
Mock.fire("PLAYER_LOGOUT")
assert(session.stopping)
Mock.reloadLog=item.vars.IG_PERF_LOG_V1
assert(#Mock.reloadLog<=64000 and Mock.reloadLog:find("studio.transform_end",1,true) and Mock.reloadLog:find("PLAYER_LOGOUT",1,true))
''')
        self.boot()
        self.lua.execute('''
session.ctx.ui.showLog(true)
assert(session.view.cache.logEdit:GetText()==Mock.reloadLog)
Mock.pressEscape();assert(not session.paused and not session.stopping)
''')

    def test_shipped_root_launch_uses_upstream_compiler_without_editor_definition(self):
        root = self.native_startup()
        self.lua.execute('Mock.executeMacro(Mock.prepareUse())')
        self.advance(.2)
        self.lua.execute('session=assert(TRP3_ItemGame.current)')
        self.click('憎恶')
        self.advance(.1)
        self.click('截图 / 预览')
        self.click('导出截图道具')
        self.lua.execute('''
local photo=session.host.findItem(function(o)return o.vars and o.vars.IG_SCENE_RECEIPT end)
assert(photo)
session.stop("reload");TRP3_ItemGame=nil;item={id=photo.id,vars={}};Mock.inventory.content={receipt=item}
Mock.classes[manifest.rootId]=nil;root=nil
local photoClass=Mock.classes[photo.id];assert(photoClass and TRP3_DB.my[photo.id]==photoClass)
Mock.enclave:StartCollectingSecureCommands()
TRP3_API.script.executeClassScript("onUse",photoClass.SC,{object=item,container=Mock.inventory},item.id)
Mock.executeMacro(Mock.enclave:GetSecureCommands())
''')
        self.advance(.3)
        self.lua.execute('''
local viewer=assert(TRP3_ScenePhoto,table.concat(Mock.messages," / "))
assert(viewer.models[1].ready and not viewer.closed)
assert(TRP3_API.script.runLuaScriptEffect==Mock.originalExecutor)
assert(viewer.item==item and TRP3_ItemGame==nil)
assert(item.vars.IG_SAVE_V1==nil and item.vars.IG_BOOT_STATUS_V1==nil)
viewer.close();assert(TRP3_ScenePhoto==nil)
''')

    def test_fullscreen_drag_resize_restore_and_preferences_survive_preview(self):
        self.boot()
        self.lua.execute('''
local w=session.ctx.ui.window;local f=session.view.frame
assert(w.setSize(920,600));assert(f:GetWidth()==920 and f:GetHeight()==600)
w.toggleFullscreen();assert(w.state().fullscreen and f:GetWidth()==UIParent:GetWidth() and f:GetHeight()==UIParent:GetHeight())
w.toggleFullscreen();assert(f:GetWidth()==920 and f:GetHeight()==600)
local grip=session.view.cache.windowGrip
grip:GetScript("OnMouseDown")(grip,"LeftButton");assert(f.sizing=="BOTTOMRIGHT")
f:SetSize(1000,650);f:GetScript("OnSizeChanged")(f,1000,650)
grip:GetScript("OnMouseUp")(grip,"LeftButton");assert(not f.sizing)
assert(w.state().width==1000 and w.state().height==650)
w.toggleFullscreen()
''')
        self.click('截图 / 预览')
        self.lua.execute('assert(not session.ctx.ui.window.active and not session.view.cache.windowGrip:IsShown())')
        self.click('返回编辑')
        self.lua.execute('assert(session.ctx.ui.window.state().fullscreen and session.view.frame:GetWidth()==UIParent:GetWidth());session.stop("reload")')
        self.boot()
        self.lua.execute('''
assert(session.ctx.ui.window.state().fullscreen)
session.ctx.ui.window.toggleFullscreen();assert(session.view.frame:GetWidth()==1000 and session.view.frame:GetHeight()==650)
''')

    def test_same_scene_reuses_root_definition_and_conflict_never_overwrites(self):
        self.boot()
        self.click('憎恶');self.advance(.15)
        self.lua.execute('''
local doc=session.callbacks.onSave().document
local one=session.ctx.snapshots.publish("photo",doc,"one");assert(one.status=="complete")
local definition=Mock.classes[one.classID];assert(definition and definition.IN.image and not definition.IN.ig_game)
local two=session.ctx.snapshots.publish("photo",doc,"two");assert(two.status=="complete" and one.classID==two.classID)
assert(Mock.classes[one.classID]==definition)
local modified=E.util.copy(doc);modified.camera.x=modified.camera.x+1
local three=session.ctx.snapshots.publish("photo",modified,"three");assert(three.status=="complete" and three.classID~=one.classID)
definition.IN.image.PA[1].TX="tampered"
local bad=session.ctx.snapshots.publish("photo",doc,"bad");assert(bad.status=="failed")
assert(definition.IN.image.PA[1].TX=="tampered")
''')

    def test_legacy_child_json_photo_still_opens_without_rewriting_scene(self):
        self.boot()
        self.click('憎恶');self.advance(.1)
        self.lua.execute('''
local doc=session.callbacks.onSave().document;session.stop("legacy")
local legacy={id=manifest.rootId.." photo",vars={IG_SCENE_V1=E.JSON.encode(doc)}}
Mock.inventory.content={photo=legacy};item=legacy;args={object=legacy,container=Mock.inventory}
''')
        self.boot()
        self.lua.execute('assert(session.ctx.snapshots.isViewer and session.modelScene.actors.model_1 and item.vars.IG_SCENE_V1)')

    def test_viewport_hiding_preserves_capture_project_and_actor_pool(self):
        self.boot();self.click('憎恶');self.advance(.15);self.pointer_fixture()
        self.lua.execute('''
local stage=session.modelScene;Mock.hiddenActor=stage.actors.model_1.actor
Mock.loads=Mock.hiddenActor.modelSetCalls
Mock.document=E.JSON.encode(session.callbacks.onSave().document)
clickNode("visibility_1");stage.renderGuides()
assert(not Mock.hiddenActor:IsShown() and not stage.isVisible("model_1"))
assert(stage.pick(Mock.cursorX,Mock.cursorY)==nil and stage.modelBounds("model_1")==nil)
assert(#stage.gizmoSegments==0 and session.callbacks.onSave().hidden.model_1)
assert(E.JSON.encode(session.callbacks.onSave().document)==Mock.document)
''')
        self.click('截图 / 预览');self.advance(.1)
        self.lua.execute('assert(Mock.hiddenActor:IsShown() and session.modelScene.status().hidden==0)')
        self.click('导出截图道具')
        self.lua.execute('''
local photo=session.host.findItem(function(o)return o.vars and o.vars.IG_SCENE_RECEIPT end)
local doc=E.snapshotCodec.decode(Mock.classes[photo.id].IN.image.PA[1].TX)
assert(#doc.models==1 and doc.hidden==nil)
''')
        self.click('返回编辑')
        self.lua.execute('assert(not Mock.hiddenActor:IsShown() and Mock.hiddenActor.modelSetCalls==Mock.loads);session.stop("reload")')
        self.boot();self.advance(.1)
        self.lua.execute('assert(session.callbacks.onSave().hidden.model_1 and not session.modelScene.isVisible("model_1"))')
        self.click('显示全部')
        self.lua.execute('assert(session.modelScene.actors.model_1.actor:IsShown() and not next(session.callbacks.onSave().hidden))')

    def test_local_view_restores_camera_and_hidden_mask_after_preview(self):
        self.boot();self.click('憎恶');self.click('通灵师');self.click('朴素木椅');self.advance(.15)
        self.click('回到主镜头')
        self.lua.execute('''
clickNode("visibility_1");clickNode("object_2")
Mock.beforeLocal=session.callbacks.onSave()
Mock.beforeLocalViewport=E.JSON.encode(session.modelScene.viewport)
clickNode("local_view")
assert(session.modelScene.viewport.h==session.content.viewport.height-124)
assert(session.modelScene.isVisible("model_2") and not session.modelScene.isVisible("model_1") and not session.modelScene.isVisible("model_3"))
assert(E.JSON.encode(session.callbacks.onSave().workingCamera)==E.JSON.encode(Mock.beforeLocal.workingCamera))
''')
        self.click('截图 / 预览');self.advance(.1)
        self.lua.execute('assert(session.modelScene.status().hidden==0 and #session.modelScene.document.models==3)')
        self.click('返回编辑')
        self.lua.execute('''
assert(session.modelScene.status().hidden==2)
clickNode("local_view")
assert(session.modelScene.status().hidden==1 and not session.modelScene.isVisible("model_1"))
assert(E.JSON.encode(session.modelScene.camera)==E.JSON.encode(Mock.beforeLocal.workingCamera))
assert(E.JSON.encode(session.modelScene.viewport)==Mock.beforeLocalViewport)
clickNode("local_view");clickNode("visibility_3")
assert(session.modelScene.isVisible("model_3") and session.modelScene.status().hidden==1)
''')
        self.click('独立查看 /');self.click('复制对象');self.advance(.1)
        self.lua.execute('assert(#session.modelScene.document.models==4 and session.modelScene.isVisible("model_4"))')
        self.click('独立查看 /');self.click('删除对象')
        self.lua.execute('assert(session.modelScene.status().hidden==1 and #session.modelScene.document.models==3)')
        self.click('撤销')
        self.lua.execute('assert(#session.modelScene.document.models==4 and session.modelScene.isVisible("model_4"))')

    def test_outliner_search_paging_and_selection_use_stable_object_ids(self):
        self.boot();self.click('憎恶')
        for _ in range(7):self.click('复制对象')
        self.lua.execute('''
ensureNode("object_search");assert(Mock.nodes.object_page.text=="2 / 2")
editNode("object_search","model_2");assert(Mock.nodes.object_page.text=="1 / 1")
clickNode("object_1");editNode("axis_value_x","7.25")
assert(session.callbacks.onSave().document.models[2].position.x==7.25)
assert(session.callbacks.onSave().document.models[1].position.x==0)
clickNode("visibility_1");assert(session.callbacks.onSave().hidden.model_2)
editNode("object_search","no such object");assert(not Mock.nodes.object_1.object:IsShown())
editNode("object_search","");clickNode("next");clickNode("object_2")
ensureNode("axis_value_x")
assert(Mock.nodes.axis_value_x.binding:find("model_8",1,true))
''')
        self.click('删除对象')
        self.lua.execute('clickNode("menu_object");assert(#session.callbacks.onSave().document.models==7 and not Mock.nodes.delete.enabled)')

    def test_scene_diff_and_idle_do_not_repeat_native_resource_work(self):
        self.boot();self.click('憎恶');self.advance(.15)
        self.lua.execute('''
local stage=session.modelScene;local actor=stage.actors.model_1.actor
local before=E.util.copy(stage.counters);local loads=actor.modelSetCalls
local lightCalls,desaturationCalls,layoutCalls,pauseCalls=0,0,0,0
local light,desaturation,layout,pause=stage.frame.SetLightAmbientColor,actor.SetDesaturation,stage.frame.SetSize,stage.frame.SetPaused
stage.frame.SetLightAmbientColor=function(...)lightCalls=lightCalls+1;return light(...)end
actor.SetDesaturation=function(...)desaturationCalls=desaturationCalls+1;return desaturation(...)end
stage.frame.SetSize=function(...)layoutCalls=layoutCalls+1;return layout(...)end
stage.frame.SetPaused=function(...)pauseCalls=pauseCalls+1;return pause(...)end
for i=1,20 do
 local doc=session.callbacks.onSave().document;doc.title="title "..i
 assert(stage.setDocument(doc));stage.setViewport(stage.viewport);stage.setInteractive(true)
end
for i=1,120 do stage.update()end
assert(lightCalls==0 and desaturationCalls==0 and layoutCalls==0 and pauseCalls==0)
assert(stage.counters.resourcePolls==before.resourcePolls and actor.modelSetCalls==loads)
local doc=session.callbacks.onSave().document;doc.filter.exposure=.5;doc.filter.desaturation=.3
assert(stage.setDocument(doc));assert(lightCalls==1 and desaturationCalls==1)
assert(actor.modelSetCalls==loads and actor.desaturation==.3)
doc.models[1].animation=2;assert(stage.setDocument(doc));assert(next(stage.pending))
''')
        self.advance(.15)
        self.lua.execute('assert(not next(session.modelScene.pending) and session.modelScene.status().ready==1)')

    def test_hide_loading_error_cleanup_and_mask_validation(self):
        self.boot();self.lua.execute('Mock.modelsNeverLoad=true');self.click('憎恶')
        self.lua.execute('clickNode("visibility_1")')
        self.advance(8.2)
        self.lua.execute('''
local stage=session.modelScene
assert(not next(stage.pending) and #stage.status().errors==1)
assert(not stage.actors.model_1.actor:IsShown())
stage.setHidden({unknown=true,model_1=false});assert(not next(stage.hidden))
assert(not stage.actors.model_1.actor:IsShown())
''')
        self.click('截图 / 预览')
        self.lua.execute('assert(session.content.viewport.width==1100)')
        self.click('删除对象');self.lua.execute('Mock.modelsNeverLoad=false')
        self.click('通灵师');self.advance(.15)
        self.lua.execute('assert(session.modelScene.status().ready==1 and not next(session.modelScene.pending))')

    def test_keyboard_hiding_and_local_view_respect_text_focus(self):
        self.boot();self.click('憎恶');self.advance(.15)
        self.lua.execute('''
function studioKey(key,alt)
 Mock.keys.LALT=alt
 local f=session.view.frame;f:GetScript("OnKeyDown")(f,key)
 session.input.poll();session.callbacks.onFixedUpdate(0,session.input.snapshot())
 f:GetScript("OnKeyUp")(f,key);session.input.poll();Mock.keys.LALT=nil
end
studioKey("H");assert(not session.modelScene.isVisible("model_1"))
studioKey("H",true);assert(session.modelScene.isVisible("model_1"))
studioKey("NUMPADDIVIDE");assert(Mock.nodes.viewport_heading.text=="用户透视（局部）")
studioKey("/");assert(Mock.nodes.viewport_heading.text=="用户透视")
ensureNode("object_search");local e=Mock.nodes.object_search.object;e:SetFocus();e:GetScript("OnEditFocusGained")()
studioKey("H");assert(session.modelScene.isVisible("model_1"))
''')

    def test_blender_layout_resize_and_maximize_restore_editors(self):
        self.boot()
        self.lua.execute('''
local stage=session.modelScene
assert(Mock.nodes.object_search.object:IsShown() and Mock.nodes.axis_value_x.object:IsShown())
assert(Mock.nodes.frame_current.object:IsShown())
local normal=E.JSON.encode(stage.viewport)
assert(stage.viewport.w*stage.viewport.h/(1100*640)>.63)
clickNode("focus_view")
assert(not Mock.nodes.object_search.object:IsShown() and not Mock.nodes.frame_current.object:IsShown())
assert(stage.viewport.w==1100 and Mock.nodes.tool_move.object:IsShown())
clickNode("focus_view");assert(E.JSON.encode(stage.viewport)==normal)
session.ctx.ui.window.setSize(1400,900)
''')
        self.advance(.04)
        self.lua.execute('''
assert(session.modelScene.viewport.w>880 and session.modelScene.viewport.h>516)
assert(math.abs(session.content.viewport.width/session.content.viewport.height-session.view.canvas:GetWidth()/session.view.canvas:GetHeight())<1e-9)
session.ctx.ui.window.toggleFullscreen()
''')
        self.advance(.04)
        self.lua.execute('assert(math.abs(session.content.viewport.width/session.content.viewport.height-session.view.canvas:GetWidth()/session.view.canvas:GetHeight())<1e-9)')

    def test_minimum_window_properties_and_preview_restore_maximized_view(self):
        self.boot();self.click('憎恶');self.advance(.1)
        self.lua.execute('session.ctx.ui.window.setSize(760,480)');self.advance(.04)
        self.lua.execute('''
local w,h=session.content.viewport.width,session.content.viewport.height
for id,n in pairs(Mock.nodes)do if n.object:IsShown() then local s=n.previewSpec
 assert(s.x>=0 and s.y>=0 and s.w>0 and s.h>0 and s.x+s.w<=w+.01 and s.y+s.h<=h+.01,id)
end end
clickNode("focus_view");Mock.focusViewport=E.JSON.encode(session.modelScene.viewport)
''')
        self.click('截图 / 预览');self.advance(.1);self.click('返回编辑')
        self.lua.execute('''
assert(E.JSON.encode(session.modelScene.viewport)==Mock.focusViewport)
assert(not Mock.nodes.object_search.object:IsShown())
assert(session.view.frame:GetWidth()==760 and session.view.frame:GetHeight()==480)
clickNode("focus_view");assert(Mock.nodes.object_search.object:IsShown())
''')

    def test_all_transform_groups_and_timeline_apply_independently(self):
        self.boot();self.click('憎恶');self.advance(.1)
        self.lua.execute('''
editNode("axis_value_x","4.5");editNode("rotation_value_z","90");editNode("scale_value_x","2")
local m=session.callbacks.onSave().document.models[1]
assert(m.position.x==4.5 and math.abs(m.rotation.z-math.pi/2)<1e-10 and m.scale==2)
editNode("frame_current","48");assert(session.callbacks.onSave().document.models[1].poseTime==2)
clickNode("frame_next");assert(math.abs(session.callbacks.onSave().document.models[1].poseTime-49/24)<1e-10)
''')
        self.click('撤销')
        self.lua.execute('assert(session.callbacks.onSave().document.models[1].poseTime==2)')
        self.advance(.1);self.pointer_fixture()
        self.lua.execute('''
assert(session.modelScene.pick(Mock.cursorX,Mock.cursorY)=="model_1")
local e=Mock.nodes.axis_value_x.object;e:SetFocus();e:GetScript("OnEditFocusGained")();e:SetText("7.5")
local f=session.view.frame;Mock.keys.LCTRL=true;f:GetScript("OnKeyDown")(f,"SPACE");session.input.poll()
session.callbacks.onFixedUpdate(0,session.input.snapshot());f:GetScript("OnKeyUp")(f,"SPACE");Mock.keys.LCTRL=nil
assert(Mock.nodes.object_search.object:IsShown() and e:GetText()=="7.5")
assert(session.callbacks.onSave().document.models[1].position.x==4.5)
''')

    def test_blender_shortcuts_and_popup_hit_targets(self):
        self.boot()
        self.lua.execute('''
clickNode("menu_add")
for id,n in pairs(Mock.nodes)do if n.kind=="button" and n.object:IsShown()then assert(type(n.fn)=="function",id)end end
assert(Mock.nodes.asset_popup.enabled)
Mock.nodes.asset_popup.object:GetScript("OnClick")(Mock.nodes.asset_popup.object,"LeftButton")
assert(Mock.nodes.search.object:IsShown())
session.requestClose("escape");assert(not Mock.nodes.search.object:IsShown() and not session.stopping)
function studioShortcut(key,ctrl)
 Mock.keys.LCTRL=ctrl;local f=session.view.frame
 f:GetScript("OnKeyDown")(f,key);session.input.poll();session.callbacks.onFixedUpdate(0,session.input.snapshot())
 f:GetScript("OnKeyUp")(f,key);session.input.poll();Mock.keys.LCTRL=nil
end
studioShortcut("SPACE",true);assert(not Mock.nodes.object_search.object:IsShown())
studioShortcut("SPACE",true);assert(Mock.nodes.object_search.object:IsShown())
studioShortcut("T");assert(not Mock.nodes.tool_move.object:IsShown())
studioShortcut("T");assert(Mock.nodes.tool_move.object:IsShown())
studioShortcut("N");assert(Mock.nodes.sidebar_axis_value_x.object:IsShown() and Mock.nodes.sidebar_block.enabled)
studioShortcut("N");assert(not Mock.nodes.sidebar_axis_value_x.object:IsShown())
''')

    def test_blueprint_manifest_ui_add_arrange_undo_and_saved_code(self):
        self.lua.execute((ROOT/'tests/support/mock-housing.lua').read_text('utf-8'))
        self.boot()
        self.lua.execute('''
code="AgAAAAAAAAAAAAAAAAAAAAAA"
local before=E.JSON.encode(session.callbacks.onSave().document)
clickNode("menu_add");clickNode("asset_tab_blueprint");clickNode("blueprint_query")
fillForm({code=code});assert(not session.forms.isOpen())
assert(#Mock.housing.requests==1 and E.JSON.encode(session.callbacks.onSave().document)==before)
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",Mock.blueprintPayload(code))
''')
        self.advance(.2)
        self.lua.execute('''
assert(Mock.nodes.blueprint_add_1.enabled)
clickNode("blueprint_all")
assert(not Mock.nodes.blueprint_add_1.enabled and Mock.nodes.blueprint_add_2.enabled)
assert(not Mock.nodes.blueprint_add_4.enabled)
clickNode("blueprint_add_2")
local d=session.callbacks.onSave().document
assert(#d.models==1 and d.models[1].source.id==198115)
assert(not Mock.nodes.asset_popup.object:IsShown())
clickNode("menu_add");clickNode("blueprint_models");clickNode("blueprint_quantity");clickNode("blueprint_arrange")
assert(#session.callbacks.onSave().document.models==3 and Mock.housing.mutations==0)
''')
        self.advance(.15);self.click('撤销')
        self.lua.execute('assert(#session.callbacks.onSave().document.models==1);session.stop("reload")')
        self.boot()
        self.lua.execute('''
assert(session.callbacks.onSave().blueprintCode==code)
clickNode("menu_add");clickNode("asset_tab_blueprint");clickNode("blueprint_query")
assert(session.forms.cache.rows[1].edit:GetText()==code)
assert(#Mock.housing.requests==1 and Mock.housing.mutations==0)
''')

    def test_blueprint_without_native_api_keeps_editor_usable(self):
        self.boot()
        self.lua.execute('''
clickNode("menu_add");clickNode("asset_tab_blueprint");clickNode("blueprint_query")
fillForm({code="AgAAAAAAAAAAAAAAAAAAAAAA"})
assert(session.forms.isOpen() and session.forms.cache.error:GetText()~="")
assert(#session.callbacks.onSave().document.models==0 and not session.stopping)
session.requestClose("escape");assert(not session.forms.isOpen())
clickNode("asset_tab_catalog");clickNode("result_1")
assert(#session.callbacks.onSave().document.models==1)
''')

    def test_blueprint_batch_is_atomic_at_capacity_and_minimum_window(self):
        self.lua.execute((ROOT/'tests/support/mock-housing.lua').read_text('utf-8'))
        self.boot()
        self.lua.execute('''
session.ctx.ui.window.setSize(760,480)
assert(session.ctx.save.flush("fixture"));local saved=E.JSON.decode(item.vars.IG_SAVE_V1)
for i=1,2047 do saved.game.document.models[i]={id="model_"..i,name=string.rep("House",12),source={kind="fileID",id=198115},
 position={x=0,y=0,z=0},rotation={x=0,y=0,z=0},scale=1,animation=0,poseTime=0,equipment={}}end
saved.game.serial=2047;session.stop("fixture",{save=false});item.vars.IG_SAVE_V1=E.JSON.encode(saved)
''')
        self.boot();self.advance(.1)
        self.lua.execute('''
code="AgAAAAAAAAAAAAAAAAAAAAAA";clickNode("menu_add");clickNode("asset_tab_blueprint");clickNode("blueprint_query");fillForm({code=code})
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",Mock.blueprintPayload(code))
''')
        self.advance(.2)
        self.lua.execute('''
local before=E.JSON.encode(session.callbacks.onSave().document)
clickNode("blueprint_arrange")
assert(E.JSON.encode(session.callbacks.onSave().document)==before)
assert(session.callbacks.onSave().serial==2047 and Mock.housing.mutations==0)
assert(Mock.nodes.blueprint_status.text:find("场景仅剩 1",1,true))
clickNode("blueprint_all")
for id,n in pairs(Mock.nodes)do if n.object:IsShown()then local spec=n.previewSpec
 assert(spec.x+spec.w<=session.content.viewport.width+.01 and spec.y+spec.h<=session.content.viewport.height+.01,id)
end end
assert(Mock.nodes.blueprint_page.text=="1 / 2")
clickNode("blueprint_next");assert(Mock.nodes.blueprint_page.text=="2 / 2")
''')

    def test_197_object_blueprint_generates_focuses_undoes_and_opens_portable_photo(self):
        self.lua.execute((ROOT/'tests/support/mock-housing.lua').read_text('utf-8'))
        self.boot();self.click('憎恶');self.advance(.15)
        self.lua.execute('''
code="AgAAAAAAAAAAAAAAAAAAAAAA"
clickNode("menu_add");clickNode("asset_tab_blueprint");clickNode("blueprint_query");fillForm({code=code})
local p=Mock.blueprintPayload(code);p.contentGroups={{contentType=4,entries={}},{contentType=3,entries={}}}
for i=1,5 do p.contentGroups[1].entries[i]={recordID=i,name="测试染料",total=1}end
for i=1,71 do
 p.contentGroups[2].entries[i]={recordID=2000+i,name="测试布景 "..i,total=i<=55 and 3 or 2,numMissing=0}
 Mock.housing.catalog[2000+i]={asset=700000+i}
end
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",p)
''')
        self.advance(.8)
        self.lua.execute('''
assert(Mock.nodes.blueprint_summary.text=="装饰 197 件 · 可预览 71 种")
assert(Mock.nodes.blueprint_add_1.enabled)
Mock.original=E.JSON.encode(session.callbacks.onSave().document.models[1])
local stage=session.modelScene;Mock.loads=stage.counters.loads
clickNode("blueprint_arrange")
assert(#session.callbacks.onSave().document.models==198)
assert(stage.counters.loads-Mock.loads<=4 and stage.status().pending>0)
assert(not Mock.nodes.asset_popup.object:IsShown() and Mock.nodes.generation_progress.object:IsShown())
Mock.loads=stage.counters.loads
''')
        for _ in range(90):
            self.advance(1/60)
            self.lua.execute('assert(session.modelScene.counters.loads-Mock.loads<=4);Mock.loads=session.modelScene.counters.loads')
        self.lua.execute('''
local stage=session.modelScene
assert(stage.status().ready==198 and stage.status().pending==0 and #stage.status().errors==0)
assert(E.JSON.encode(session.callbacks.onSave().document.models[1])==Mock.original)
assert(not Mock.nodes.generation_progress.object:IsShown())
for i=2,198 do
 local p=stage.modelBounds("model_"..i);local x,y=stage.project(p)
 assert(x and x>=0 and x<=stage.viewport.w and y>=0 and y<=stage.viewport.h,"not framed "..i)
end
assert(Mock.housing.mutations==0)
''')
        self.click('撤销')
        self.lua.execute('assert(#session.callbacks.onSave().document.models==1 and E.util.count(session.modelScene.actors)==1)')
        self.click('重做');self.advance(1.8)
        self.lua.execute('assert(session.modelScene.status().ready==198 and #session.modelScene.pool==198)')
        self.click('截图 / 预览');self.advance(.15);self.click('导出截图道具')
        self.lua.execute('''
local photo=session.host.findItem(function(o)return o.vars and o.vars.IG_SCENE_RECEIPT end);assert(photo)
assert(#E.snapshotCodec.decode(Mock.classes[photo.id].IN.image.PA[1].TX).models==198)
session.stop("photo");item=photo;args={object=item,container=Mock.inventory}
viewer=E.openSnapshot({object=item,classID=item.id});assert(viewer and #viewer.models==198)
Mock.photoLoads=0
''')
        for _ in range(90):
            self.advance(1/60)
            self.lua.execute('local n=0;for _,h in ipairs(viewer.models)do n=n+(h.actor and h.actor.modelSetCalls or 0)end;assert(n-Mock.photoLoads<=4);Mock.photoLoads=n')
        self.lua.execute('assert(viewer.frozen and not viewer.closed and Mock.housing.mutations==0);viewer.close()')

    def test_undo_cancels_queued_model_loads_without_late_reappearance(self):
        self.boot();self.click('憎恶');self.advance(.1)
        self.lua.execute('''
local stage=session.modelScene;local doc=session.callbacks.onSave().document
for i=2,71 do doc.models[i]=E.util.copy(doc.models[1]);doc.models[i].id="queued_"..i end
local before=stage.counters.loads;assert(stage.setDocument(doc))
assert(stage.counters.loads-before<=4 and next(stage.pending))
assert(stage.setDocument(session.callbacks.onSave().document))
Mock.cancelledLoads=stage.counters.loads
''')
        self.advance(.5)
        self.lua.execute('assert(session.modelScene.counters.loads==Mock.cancelledLoads and session.modelScene.status().ready==1 and not next(session.modelScene.pending))')

    def test_native_euler_camera_and_adaptive_clipping_are_shared_with_photo(self):
        self.boot();self.click('憎恶');self.advance(.15)
        self.lua.execute('''
local stage=session.modelScene;local c=stage.camera;local native=stage.frame.cameraOrientation
assert(native and native[1]==c.yaw and native[2]==-c.pitch and native[3]==c.roll)
assert(stage.frame.nearClip>=.01 and stage.frame.farClip<20000)
local x,y,z=stage.frame:GetCameraRight();assert(stage.right.x==x and stage.right.y==y and stage.right.z==z)
local near,far=stage.frame.nearClip,stage.frame.farClip
assert(near>0 and far>near and far/near<10000)
''')
        self.click('截图 / 预览');self.advance(.1)
        self.lua.execute('assert(session.modelScene.frame.cameraOrientation and session.modelScene.frame.farClip<20000)')

    def test_wasd_fly_mode_moves_camera_not_models_and_stops_in_text_fields(self):
        self.boot();self.click('憎恶');self.advance(.15);self.pointer_fixture()
        self.lua.execute('''
function keyDown(key)local f=session.view.frame;f:GetScript("OnKeyDown")(f,key)end
function keyUp(key)local f=session.view.frame;f:GetScript("OnKeyUp")(f,key)end
Mock.originalModel=E.JSON.encode(session.callbacks.onSave().document.models[1])
Mock.keys.LSHIFT=true;keyDown("F")
''');self.advance(.04)
        self.lua.execute('keyUp("F");Mock.keys.LSHIFT=nil;assert(Mock.nodes.viewport_heading.text=="漫游 · WASD / QE");Mock.before=E.util.copy(session.modelScene.camera);keyDown("W")')
        self.advance(.3)
        self.lua.execute('''
keyUp("W");local c=session.modelScene.camera
local delta=E.modelSceneMath.sub(c,Mock.before);assert(E.modelSceneMath.dot(delta,session.modelScene.forward)>0)
Mock.before=E.util.copy(c);keyDown("S")
''');self.advance(.3)
        self.lua.execute('''
keyUp("S");assert(E.modelSceneMath.dot(E.modelSceneMath.sub(session.modelScene.camera,Mock.before),session.modelScene.forward)<0)
assert(E.JSON.encode(session.callbacks.onSave().document.models[1])==Mock.originalModel)
Mock.before=E.util.copy(session.modelScene.camera);keyDown("D")
''');self.advance(.2)
        self.lua.execute('keyUp("D");assert(E.modelSceneMath.dot(E.modelSceneMath.sub(session.modelScene.camera,Mock.before),session.modelScene.right)>0);Mock.before=E.util.copy(session.modelScene.camera);keyDown("E")')
        self.advance(.2)
        self.lua.execute('''
keyUp("E");assert(session.modelScene.camera.z>Mock.before.z)
Mock.before=E.util.copy(session.modelScene.camera)
pointerEvent("down",Mock.cursorX,Mock.cursorY,"RightButton");pointerEvent("move",Mock.cursorX+30,Mock.cursorY,"RightButton");pointerEvent("up",Mock.cursorX,Mock.cursorY,"RightButton")
assert(session.modelScene.camera.x==Mock.before.x and session.modelScene.camera.y==Mock.before.y and session.modelScene.camera.yaw~=Mock.before.yaw)
local e=Mock.nodes.axis_value_x.object;e:SetFocus();e:GetScript("OnEditFocusGained")()
Mock.before=E.JSON.encode(session.modelScene.camera);keyDown("W")
''');self.advance(.2)
        self.lua.execute('''
keyUp("W");assert(E.JSON.encode(session.modelScene.camera)==Mock.before)
Mock.nodes.axis_value_x.object:GetScript("OnEscapePressed")()
session.requestClose("escape");assert(not session.stopping and Mock.nodes.viewport_heading.text~="漫游 · WASD / QE")
''')

    def test_generated_item_imports_extracted_layout_without_grid_and_undoes_as_one_edit(self):
        spec=importlib.util.spec_from_file_location('housing_extract',ROOT/'tools/extract-housing-layout.py')
        extractor=importlib.util.module_from_spec(spec);spec.loader.exec_module(extractor)
        fixture=(ROOT/'tests/fixtures/housing/synthetic-parent-chain.wpp.txt').read_text('utf-8')
        data,report=extractor.convert(fixture,69214,'synthetic-fixture')
        self.assertEqual(report['status'],'candidate')
        self.native_startup();self.lua.execute('Mock.executeMacro(Mock.prepareUse())');self.advance(.2)
        self.lua.execute('session=assert(TRP3_ItemGame.current);E=TRP3_ItemGame')
        self.click('憎恶');self.advance(.1)
        self.lua.globals().layoutText=json.dumps(data,ensure_ascii=False)
        self.lua.execute('''
Mock.originalModel=E.JSON.encode(session.callbacks.onSave().document.models[1])
clickText("文件");clickText("导入实验布局")
session.view.cache.logEdit:SetText(layoutText)
session.view.cache.apply:GetScript("OnClick")()
assert(not session.stopping and not session.paused)
''');self.advance(.25)
        self.lua.execute('''
local d=session.callbacks.onSave().document;assert(#d.models==4)
assert(E.JSON.encode(d.models[1])==Mock.originalModel)
local expected={{10,20,3,2},{10,24,5,1},{8,24,5,.75}}
for i,p in ipairs(expected)do
 local m=d.models[i+1];local a=session.modelScene.actors[m.id].actor
 assert(math.abs(m.position.x-p[1])<1e-6 and math.abs(m.position.y-p[2])<1e-6 and math.abs(m.position.z-p[3])<1e-6)
 assert(math.abs(m.scale-p[4])<1e-6 and math.abs(m.rotation.z-math.pi/2)<1e-6)
 assert(math.abs(a.position.x*a.scale-p[1])<1e-6 and math.abs(a.position.y*a.scale-p[2])<1e-6)
end
assert(session.ctx.save.flush("layout_smoke"))
assert(#E.JSON.decode(item.vars.IG_SAVE_V1,2097152).game.document.models==4)
''')
        self.click('撤销');self.lua.execute('assert(#session.callbacks.onSave().document.models==1)')
        self.click('重做');self.advance(.2)
        self.click('截图 / 预览');self.advance(.1);self.click('导出截图道具')
        self.lua.execute('''
local photo=session.host.findItem(function(o)return o.vars and o.vars.IG_SCENE_RECEIPT end);assert(photo)
local d=E.snapshotCodec.decode(Mock.classes[photo.id].IN.image.PA[1].TX)
assert(#d.models==4 and math.abs(d.models[4].position.x-8)<1e-6 and math.abs(d.models[4].rotation.x-math.pi/2)<1e-6)
''')

    def test_layout_import_rejects_missing_transform_without_changing_project(self):
        self.boot();self.click('憎恶');self.advance(.1)
        self.lua.execute('''
local before=E.JSON.encode(session.callbacks.onSave().document)
local function submit(text)
 clickText("文件");clickText("导入实验布局")
 session.view.cache.logEdit:SetText(text);session.view.cache.apply:GetScript("OnClick")()
 assert(not session.stopping and not session.paused)
 assert(E.JSON.encode(session.callbacks.onSave().document)==before)
end
submit("AgAAAAAAAAAAAAAAAAAAAAAA")
local d=session.callbacks.onSave().document;d.models[1].position=nil
submit(E.JSON.encode({format="trp3-housing-layout/1",evidenceKind="synthetic-fixture",completeHouse=false,scene=d}))
''')

    def test_asset_store_drag_drop_and_reload(self):
        self.boot()
        self.click('憎恶')
        self.advance(.2)
        self.pointer_fixture()
        self.lua.execute('''
clickNode("menu_add");editNode("search","file 198115");clickNode("store_1");fillForm({name="拍摄用椅"})
local function saved()return session.callbacks.onSave()end
assert(#saved().assets==1 and #saved().document.models==1)
assert(Mock.nodes.result_1.text=="拍摄用椅")
local row=Mock.nodes.result_1.object
local function drop(x,y)
 row:GetScript("OnMouseDown")()
 row:GetScript("OnDragStart")()
 Mock.cursorX,Mock.cursorY=x,y
 row:GetScript("OnDragStop")()
end
drop(-10,15);assert(#saved().document.models==1)
local c=E.JSON.encode(saved().workingCamera)
drop(session.modelScene.project({x=1.4,y=2.5,z=0}))
local model=saved().document.models[2]
assert(model.source.id==198115 and model.source.kind=="fileID" and model.name=="拍摄用椅")
assert(math.abs(model.position.x-1.4)<.0001 and math.abs(model.position.y-2.5)<.0001)
assert(math.abs(model.position.z)<.0001 and E.JSON.encode(saved().workingCamera)==c)
clickText("编辑");clickText("撤销");assert(#saved().document.models==1 and #saved().assets==1)
assert(session.ctx.save.flush("library"))
session.stop("reload",{save=false});assert(not row:GetScript("OnDragStop"))
''')
        self.boot()
        self.lua.execute('''
clickNode("menu_add");clickNode("asset_mine");editNode("search","拍摄")
assert(Mock.nodes.result_1.text=="拍摄用椅")
clickNode("forget_1");assert(#session.callbacks.onSave().assets==0)
assert(#session.callbacks.onSave().document.models==1)
''')

    def test_gallery_preview_camera_bookmarks_and_undo(self):
        self.boot()
        self.lua.execute('''
local function saved()return session.callbacks.onSave()end
clickNode("menu_gallery");editNode("bg_search","翡翠梦境")
assert(Mock.nodes.bg_preview.object.texture==5344997)
assert(saved().document.background.fileID==0)
clickNode("bg_close");assert(saved().document.background.fileID==0)
clickNode("menu_gallery");editNode("bg_search","Karazhan")
clickNode("bg_apply");assert(saved().document.background.fileID==131849)
clickText("编辑");clickText("撤销");assert(saved().document.background.fileID==0)
clickNode("menu_gallery");editNode("bg_search","9999999")
assert(Mock.nodes.bg_preview.object.texture==9999999);clickNode("bg_close")
clickNode("menu_cameras");clickNode("lens_edit");fillForm({x=-9,y=1,z=3,roll=30,fov=45})
clickNode("lens_add");fillForm({name="反打"})
assert(#saved().cameras==1 and saved().document.camera.x~=-9)
clickNode("lens_recall");assert(saved().workingCamera.x~=-9)
clickNode("menu_cameras");clickNode("lens_view_1")
assert(saved().workingCamera.x==-9 and saved().document.camera.x~=-9)
clickNode("menu_cameras");clickNode("lens_use_1")
assert(saved().document.camera.x==-9 and math.abs(saved().document.camera.roll-math.pi/6)<.0001)
clickNode("menu_cameras");clickNode("lens_remove_1");assert(#saved().cameras==0)
clickText("编辑");clickText("撤销");assert(saved().cameras[1].name=="反打")
assert(session.ctx.save.flush("cameras"));session.stop("reload",{save=false})
''')
        self.boot()
        self.lua.execute('assert(session.callbacks.onSave().cameras[1].name=="反打")')

    def test_teahouse_camera_aim_and_guides_are_workspace_only(self):
        self.boot()
        self.lua.globals().TRP3StudioInbox = (ROOT / "examples/blender-studio/examples/teahouse.studio.json").read_text('utf-8')
        self.lua.execute('clickNode("menu_file");clickNode("read_scene");clickNode("incoming_replace")')
        self.advance(.6)
        self.lua.execute('''
local state=session.callbacks.onSave()
assert(#state.document.models==34 and #state.cameras==2)
assert(state.document.background.fileID==7377860 and session.modelScene.status().pending==0)
local doc=E.JSON.encode(state.document)
clickNode("object_1");clickNode("menu_cameras");clickNode("lens_aim")
local stage=session.modelScene;local M=session.ctx.modelScene.math
local delta=M.sub(stage.modelBounds("model_1"),stage.camera)
assert(M.dot(M.unit(delta),stage.forward)>.9999 and stage.camera.x==state.document.camera.x)
clickNode("menu_cameras");clickNode("lens_thirds")
assert(Mock.nodes.thirds_x1.object:IsShown() and Mock.nodes.thirds_y2.object:IsShown())
assert(doc==E.JSON.encode(session.callbacks.onSave().document))
clickNode("menu_render");clickNode("capture")
assert(not Mock.nodes.thirds_x1.object:IsShown() and stage.camera.x==state.document.camera.x)
''')

    def test_geometry_import_projection_occlusion_and_independent_photo(self):
        self.native_startup()
        self.lua.execute('Mock.executeMacro(Mock.prepareUse())')
        self.advance(.2)
        self.lua.execute('session=assert(TRP3_ItemGame.current);E=TRP3_ItemGame')
        self.click('憎恶')
        self.advance(.2)
        self.lua.execute('''
local d=session.callbacks.onSave().document
d.camera={x=-15,y=0,z=1,yaw=0,pitch=0,roll=0,fov=.8}
-- A full-frame wall at X=-5, plus a triangle crossing the eye plane.
local faces={
 "131849,0,10000,10000,0,0,0,-10000,10000,1024,0,0,-10000,-10000,1024,1024",
 "131849,0,10000,10000,0,0,0,-10000,-10000,1024,1024,0,10000,-10000,0,1024",
 "-1,-11000,0,0,0,0,0,3000,0,0,0,0,0,3000,0,0"}
d.geometry={meshes={{fileID=6426459,triangles=table.concat(faces,";")}},
 instances={{mesh=1,name="测试墙",matrix={1,0,0,-5,0,1,0,0,0,0,1,0}}}}
local function send(doc)
 TRP3StudioInbox=E.JSON.encode({format="trp3-studio/2",scene=doc,cameras={}})
 clickText("文件");clickText("从插件收件箱导入")
 assert(not session.stopping)
end
local bad=E.util.copy(d);bad.geometry.instances[1].mesh=2;send(bad)
assert(not session.callbacks.onSave().document.geometry)
bad=E.util.copy(d);bad.geometry.meshes[1].triangles="1,22,not data";send(bad)
assert(not session.callbacks.onSave().document.geometry)
send(d);clickText("替换整个场景")
''')
        self.advance(.25)
        self.lua.execute('''
local env=assert(E.modelSceneCache.environment)
local stage=session.modelScene
assert(#env.world==3 and env.drawn>=3 and env.drawn==env.total)
local found=false
for i=1,env.drawn do
 local t=env.pool[i].region
 if t.texture==131849 then found=true;assert(#t.texCoord==8 and t.wrapX=="REPEAT")end
 assert(t.vertices[4] and t.point[4]>=-.001 and -t.point[5]>=-.001)
 assert(t.point[4]+t.width<=stage.viewport.w+.001 and -t.point[5]+t.height<=stage.viewport.h+.001)
end
assert(found)
local model=stage.document.models[1];local actor=stage.actors[model.id]
assert(actor.occluded and not actor.actor:IsShown())
clickText("世界属性");clickText("布景网格 (1)");clickText("变换");fillForm({x=12})
assert(not actor.occluded and actor.actor:IsShown())
clickText("删除");assert(env.drawn==0 and not env.pool[1].region:IsShown())
clickText("编辑");clickText("撤销");clickText("编辑");clickText("撤销")
assert(actor.occluded and session.callbacks.onSave().document.geometry.instances[1].matrix[4]==-5)
clickText("文件");clickText("从插件收件箱导入");clickText("追加模型与布景")
local geometry=session.callbacks.onSave().document.geometry
assert(#geometry.meshes==1 and #geometry.instances==2)
clickText("编辑");clickText("撤销")
clickText("文件");clickText("导出到插件发件箱")
assert(E.JSON.decode(TRP3StudioOutbox).format=="trp3-studio/2")
clickText("渲染");clickText("截图 / 预览")
''')
        self.advance(.2)
        self.lua.execute('''
clickText("导出截图道具")
local photo=assert(session.host.findItem(function(o)return o.vars and o.vars.IG_SCENE_RECEIPT end))
local cls=Mock.classes[photo.id]
assert(cls.IN.image.PA[1].TX:sub(1,2)=="S3")
session.stop("reload");TRP3_ItemGame=nil;item={id=photo.id,vars={}};Mock.inventory.content={receipt=item}
Mock.classes[manifest.rootId]=nil;root=nil
Mock.enclave:StartCollectingSecureCommands()
TRP3_API.script.executeClassScript("onUse",cls.SC,{object=item,container=Mock.inventory},item.id)
Mock.executeMacro(Mock.enclave:GetSecureCommands())
''')
        self.advance(.4)
        self.lua.execute('''
local viewer=assert(TRP3_ScenePhoto,table.concat(Mock.messages," / "))
assert(viewer.frozen and not viewer.models[1].actor:IsShown())
assert(TRP3_ScenePhotoCache.environment.drawn>=3)
assert(viewer.document.geometry.instances[1].name=="测试墙")
viewer.close()
''')

    def test_generated_scene_code_file_bridge_and_transactional_replace(self):
        self.native_startup()
        self.lua.execute('Mock.executeMacro(Mock.prepareUse())')
        self.advance(.2)
        self.lua.execute('session=assert(TRP3_ItemGame.current);E=TRP3_ItemGame')
        self.click('憎恶')
        self.advance(.2)
        self.lua.execute('''
local cache=session.view.cache
local function saved()return session.callbacks.onSave()end
clickText("文件");clickText("复制场景到 Blender")
local text=cache.logEdit:GetText()
cache.logEdit:GetScript("OnEscapePressed")()
local data=E.JSON.decode(text)
assert(data.format=="trp3-studio/1" and data.previewFiles["28449"]==29449)
local before=E.JSON.encode(saved().document)
local d=data.scene;d.camera.roll=.45;d.camera.x=-17;d.width=1234;d.height=876
d.filter.exposure=.56;d.background.fileID=131849;d.models[1].position.x=13
d.models[1].equipment={{slot=16,appearanceID=432}}
local function paste(value)
 clickText("文件");clickText("粘贴 Blender 场景")
 cache.logEdit:SetText(value);cache.apply:GetScript("OnClick")()
 assert(not session.stopping and not session.paused)
end
data.cameras={{name="错误机位",camera={}}}
paste(E.JSON.encode(data));assert(E.JSON.encode(saved().document)==before)
data.cameras={{name="备用机位",camera=d.camera}}
paste(E.JSON.encode(data));clickText("取消");assert(E.JSON.encode(saved().document)==before)
paste(E.JSON.encode(data));clickText("仅追加模型")
assert(#saved().document.models==2 and saved().document.width==800 and #saved().cameras==0)
clickText("编辑");clickText("撤销")
TRP3StudioInbox=E.JSON.encode(data)
clickText("文件");clickText("从插件收件箱导入");clickText("替换整个场景")
assert(#saved().document.models==1 and saved().document.models[1].equipment[1].appearanceID==432)
assert(saved().workingCamera.x==-17 and saved().document.width==1234 and saved().document.background.fileID==131849)
assert(saved().document.filter.exposure==.56 and saved().cameras[1].name=="备用机位")
clickText("编辑");clickText("撤销")
assert(#saved().cameras==0 and saved().workingCamera.x~=-17 and E.JSON.encode(saved().document)==before)
clickText("编辑");clickText("重做")
clickText("文件");clickText("导出到插件发件箱")
local result=E.JSON.decode(TRP3StudioOutbox)
assert(result.scene.camera.roll==.45 and result.cameras[1].camera.x==-17)
assert(result.scene.models[1].position.x==13 and result.scene.models[1].source.kind=="creatureDisplayID")
''')

    def test_large_project_save_roundtrip_and_native_allocation_is_incremental(self):
        self.boot();self.click('憎恶');self.advance(.1)
        self.lua.execute('''
local stage=session.modelScene;local d=session.callbacks.onSave().document
for i=2,2048 do d.models[i]=E.util.copy(d.models[1]);d.models[i].id="model_"..i;d.models[i].name=string.rep("Decor",14)end
Mock.largeDocument=d;assert(stage.setDocument(d));assert(#stage.pool<=5)
assert(stage.status().pending>2000)
assert(session.ctx.save.flush("large_fixture"));local saved=E.JSON.decode(item.vars.IG_SAVE_V1)
saved.game.document=d;saved.game.serial=2048;Mock.largeSave=E.JSON.encode(saved)
assert(#Mock.largeSave>524288)
session.stop("reload",{save=false});item.vars.IG_SAVE_V1=Mock.largeSave
''')
        self.boot()
        self.lua.execute('''
assert(#session.callbacks.onSave().document.models==2048)
assert(session.ctx.save.flush("large_saved"))
local saved=E.JSON.decode(item.vars.IG_SAVE_V1,2097152);assert(#saved.game.document.models==2048)
assert(not session.host.write("unrelated",string.rep("x",220001)))
assert(not session.stopping and #session.modelScene.pool<32)
TRP3StudioInbox=""
clickNode("menu_file");clickNode("write_scene")
assert(#TRP3StudioOutbox>524288)
TRP3StudioInbox=TRP3StudioOutbox
clickNode("menu_file");clickNode("read_scene");clickNode("incoming_replace")
local game=session.callbacks.onSave()
assert(#game.document.models==2048 and #session.modelScene.pool<32)
assert(game.document.models[2048].id=="model_4096" and session.ctx.save.flush("import_large"))
''')


if __name__ == '__main__':
    unittest.main(verbosity=2)
