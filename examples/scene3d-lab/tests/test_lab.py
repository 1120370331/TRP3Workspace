"""Standalone lab paths; uses actual Lua, never claims native WoW FPS."""
import unittest
from harness import LabHarness, ROOT

class LabTests(LabHarness):
    def test_native_wasd_events_work_without_matching_poll_state(self):
        self.lua.execute('IsKeyDown=function()return false end')
        self.boot();self.click('world');self.advance(.3)
        before=self.serial(self.state())['world']['position']
        self.lua.execute('''
local f=session.view.frame;assert(f.keyboard and session.input.mode=="capture")
f:GetScript("OnKeyDown")(f,"W")
''')
        self.advance(.2)
        moved=self.serial(self.state())['world']['position'];self.assertNotEqual(moved,before)
        self.lua.execute('''
assert(session.input.status().source=="event" and session.input.status().lastKey=="W")
local f=session.view.frame;f:GetScript("OnKeyUp")(f,"W")
''')
        self.advance(.2);self.assertEqual(self.serial(self.state())['world']['position'],moved)
        self.click('keyboard');self.assertEqual(self.lua.eval('session.input.mode'),'capture')

    def test_text_entry_does_not_move_world_and_capture_restores(self):
        self.boot();self.click('world');self.advance(.3)
        self.lua.execute('Mock.focus={};Mock.keys.W=true')
        before=self.serial(self.state())['world']['position'];self.advance(.1)
        self.assertEqual(self.serial(self.state())['world']['position'],before)
        self.lua.execute('Mock.keys.W=false;Mock.focus=nil');self.advance(.3)
        self.lua.execute('''
assert(session.input.mode=="capture")
local f=session.view.frame;f:GetScript("OnKeyDown")(f,"W")
''')
        self.advance(.2);self.assertNotEqual(self.serial(self.state())['world']['position'],before)

    def test_world_travel_persistent_marker_and_return_to_materials(self):
        self.boot();self.click('world');self.advance(.3)
        self.assertEqual(self.state().mode,'world')
        self.click('world-mark');self.advance(.1)
        self.assertEqual(len(self.serial(self.state())['world']['edits']['edits']),1)
        self.click('world-remote');self.advance(.6)
        self.assertEqual(self.state().world.position.x,405)
        self.lua.execute('assert(session.scene3d.stats().scene3DNodes<140)')
        self.click('world-home');self.advance(.6)
        self.assertEqual(self.state().world.position.x,5)
        self.assertEqual(len(self.serial(self.state())['world']['edits']['edits']),1)
        self.restart();self.advance(.2)
        self.assertEqual(self.state().mode,'world')
        self.lua.execute('assert(session.scene3d.get("roam_player") and session.scene3d.stats().scene3DNodes>3)')
        self.click('materials')
        self.assertEqual(self.lua.eval('session.scene3d.stats().scene3DNodes'),4)
        self.assertIsNone(self.lua.eval('session.scene3d.get("roam_player")'))

    def test_world_keyboard_pause_interaction_and_frame_budget(self):
        self.boot();self.click('world')
        self.advance(.1,step=.1)
        self.lua.execute('''
local roots=0
for _,n in ipairs(session.scene3d.order)do if n.parent=="roaming_world"then roots=roots+1 end end
assert(roots==2,"one slow host frame loaded too many chunks")
''')
        self.advance(.3)
        self.lua.execute('Mock.keys.W=true')
        self.advance(.2)
        self.lua.execute('Mock.keys.W=false')
        self.assertNotEqual(self.state().world.position.x,5)
        self.click('pause');before=self.serial(self.state());self.advance(.3)
        self.assertEqual(self.serial(self.state()),before)
        self.click('resume');self.click('world-home');self.advance(.3)
        self.click('world-back');self.click('world-back');self.click('world-interact');self.advance(.2)
        data=self.serial(self.state())['world']['edits']['edits']
        self.assertTrue(data[0]['data']['collected'])
        self.click('world-reset');self.advance(.1)
        self.assertEqual(self.serial(self.state())['world']['edits']['edits'],{})

    def test_material_binding_uv_unbind_and_mode_cleanup(self):
        self.boot();self.advance(.05)
        self.assertEqual(self.lua.eval('session.scene3d.stats().scene3DNodes'),4)
        self.assertLess(self.lua.eval('session.scene3d.stats().scene3DNativeFrames'),20)
        self.click('mat-subject2');self.click('mat-texture6');self.click('mat-uv');self.click('mat-group')
        self.click('mat-spin');self.advance(.1);self.click('mat-spin')
        self.lua.execute('''
local n=session.scene3d.get("material_obelisk")
assert(n.pixelBindings[1].texture=="moon" and n.pixelBindings[1].rotation==1)
for _,h in ipairs(session.scene3d.cache.pool)do if h.texture:IsShown()then assert(h.texture.texture:find("WHITE8X8",1,true))end end
''')
        self.click('mat-clear');self.assertIsNone(self.lua.eval('session.scene3d.get("material_obelisk").paintMesh'))
        self.click('mat-six');self.click('fireworks');self.advance(.1)
        self.lua.execute('''
assert(not session.scene3d.get("material_cube"))
local draws=0;for _,h in ipairs(session.scene3d.cache.pool)do if h.texture:IsShown()then draws=draws+1 end end
assert(draws==session.scene3d.stats().scene3DDraws)
''')

    def test_motion_effects_grid_loads_and_independent_preferences(self):
        self.boot();self.click('mat-effects');self.click('mat-motion');self.advance(2)
        self.lua.execute('assert(session.scene3d.stats().scene3DCulledNodes>0 and session.scene3d.particles.stats().particles3D>0)')
        self.click('mat-motion');self.advance(.2)
        self.assertNotEqual(self.lua.eval('session.scene3d.getCamera().target.x'),0)
        self.click('fireworks');self.click('load7');self.click('fx-kind-willow');self.click('fx-level3');self.click('fx-quality')
        self.assertEqual(self.lua.eval('session.scene3d.stats().scene3DNodes'),219)
        self.assertEqual(self.lua.eval('session.scene3d.particles.stats().particles3D'),0)
        before=self.serial(self.state());self.restart();after=self.serial(self.state())
        self.assertEqual(after,before);self.assertNotIn('history',after)
        self.assertEqual(self.lua.eval('session.scene3d.particles.stats().particles3D'),0)
        self.click('materials');self.assertEqual(self.lua.eval('session.scene3d.stats().scene3DNodes'),4)

    def test_four_phase_benchmark_uses_fixed_policy_and_preserves_preferences(self):
        self.lua.execute('content.fireworksLab={duration=.8,warmup=.1}')
        self.boot();self.click('fireworks');self.click('load5')
        before=self.serial(self.state());self.click('fx-benchmark')
        self.assertFalse(self.lua.eval('session.scene3d.particles.getRenderPolicy().adaptive'))
        self.advance(4.2)
        self.assertEqual(self.serial(self.state()),before)
        self.lua.execute('''
local n=0
for _,r in ipairs(session.perf.records)do if r.type=="phase.end" and r.data.name:find("fireworks.",1,true)then
 n=n+1;assert(r.data.status=="complete" and r.data.metrics.frameMs.count>0)
 assert(r.data.resources.particles3DPeak~=nil)
end end
assert(n==4 and not session.ctx.perf.isRunning())
assert(session.scene3d.particles.stats().particles3D==0 and session.scene3d.particles.getRenderPolicy().adaptive)
''')
        self.click('fx-benchmark');self.advance(.2);self.click('pause')
        self.assertTrue(self.lua.eval('session.scene3d.particles.getRenderPolicy().adaptive'))

    def test_packaged_lab_boots_without_cube_and_can_switch_to_particles(self):
        self.native_startup();self.lua.globals().Mock.executeMacro(self.lua.globals().Mock.prepareUse());self.advance(.15)
        self.lua.execute('''
local s=assert(TRP3_ItemGame.current)
assert(s.callbacks.onSave().mode=="materials" and s.scene3d.get("material_cube").paintMesh and s.scene3d.effects)
assert(not TRP3_ItemGame.games.arcane_cube)
assert(TRP3_API.script.runLuaScriptEffect==Mock.originalExecutor)
local button
for _,f in ipairs(Mock.frames)do if f.text=="粒子与烟花" and f.parent and f.parent.scripts.OnClick then button=f.parent;break end end
assert(button);button:GetScript("OnClick")(button,"LeftButton")
assert(s.callbacks.onSave().mode=="fireworks" and s.scene3d.get("load_group"))
for _,f in ipairs(Mock.frames)do if f.text=="箱庭漫游" and f.parent and f.parent.scripts.OnClick then button=f.parent;break end end
button:GetScript("OnClick")(button,"LeftButton")
assert(TRP3_ItemGame.packages.world3d and s.callbacks.onSave().mode=="world")
''')
        self.advance(.3)
        self.lua.execute('''
local s=TRP3_ItemGame.current
assert(s.scene3d.get("roam_player") and s.scene3d.stats().world3DChunks>0 and s.scene3d.stats().world3DChunks<=25)
packagedPosition=s.callbacks.onSave().world.position.x
IsKeyDown=function()return false end
local f=s.view.frame;assert(f.keyboard);f:GetScript("OnKeyDown")(f,"W")
''')
        self.advance(.2)
        self.lua.execute('''
local s=TRP3_ItemGame.current
assert(s.callbacks.onSave().world.position.x~=packagedPosition,"packaged native W event did not move the player")
local f=s.view.frame;f:GetScript("OnKeyUp")(f,"W")
assert(s.input.status().lastKey=="W" and s.input.status().source=="event")
s.requestClose("window_closed");assert(not TRP3_ItemGame.current)
''')

    def test_close_active_motion_cleans_up_and_never_saves_live_effects(self):
        self.boot();self.click('mat-effects');self.click('mat-motion');self.advance(.3);self.restart()
        self.lua.execute('assert(session.scene3d.get("material_group").position.x==0 and session.scene3d.particles.stats().particles3D==0)')
        self.assertEqual(self.state().mode,'materials')

    def test_surface_pulse_submits_only_color_changes_to_native_textures(self):
        self.boot()
        self.lua.execute('''
local scene=session.scene3d
scene.effects.set("material_cube",{color={.2,.8,1},pulse=.3,speed=1,rim=.5})
scene.render(1);local count=scene.stats().scene3DPooledQuads
local mt=getmetatable(scene.cache.root).__index;local vertices,colors=0,0
local originalVertex,originalColor=mt.SetVertexOffset,mt.SetVertexColor
mt.SetVertexOffset=function(self,...)vertices=vertices+1;return originalVertex(self,...)end
mt.SetVertexColor=function(self,...)colors=colors+1;return originalColor(self,...)end
scene.step(.1);scene.render(1)
assert(colors>0 and vertices==0,"pulse must not re-submit geometry")
assert(scene.stats().scene3DProjectedVertices==0 and scene.stats().scene3DPooledQuads==count)
''')


    def test_firework_preview_stop_pause_and_native_material_reuse(self):
        self.boot();self.click('fireworks');self.click('fx-preview');self.advance(.9)
        self.assertGreater(self.lua.eval('session.scene3d.particles.stats().particles3D'),0)
        self.lua.execute('''
local found=false
for _,h in ipairs(E.viewCache.scene3D.pool)do
 if h.texture:IsShown() and h.texture.blend=="ADD"then found=true;assert(h.texture.texture:find("star4",1,true))end
end
assert(found);savedParticles=E.JSON.encode(session.scene3d.particles.particles)
''')
        self.click('pause');self.advance(.5)
        self.lua.execute('assert(E.JSON.encode(session.scene3d.particles.particles)==savedParticles)')
        self.click('resume');self.click('fx-stop');self.advance(3)
        self.assertEqual(self.lua.eval('session.scene3d.particles.stats().particles3D'),0)
        self.lua.execute('for _,h in ipairs(E.viewCache.scene3D.pool)do if h.texture:IsShown()then assert(h.texture.blend=="BLEND")end end')

if __name__=='__main__':unittest.main(verbosity=2)
