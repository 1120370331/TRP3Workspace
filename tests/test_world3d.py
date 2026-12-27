"""Broad-phase equivalence, streaming rollback, movement and durable edits."""
from pathlib import Path
import sys
import unittest
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'.local-tools/python'))
from lupa.lua51 import LuaRuntime

class World3DTests(unittest.TestCase):
    def setUp(self):
        self.lua=LuaRuntime(unpack_returned_tuples=True);self.lua.execute('E={}')
        for name in ['core','math3d','spatial3d','world3d','scene3d']:
            self.lua.execute((ROOT/f'framework/item-game/{name}.lua').read_text('utf-8'))(self.lua.globals().E,self.lua.globals())
        self.lua.execute('''
M=E.math3d;s=E.newScene3D({maxNodes=512,maxFaces=4096})
function provider(x,z,data)
 return {{mesh=E.boxMesh(),position=M.vec(2,.5,2),collider=true,tag="rock"}}
end
function options()return {chunkSize=10,radius=1,keepRadius=2,maxChunks=25,operationsPerStep=2,loadChunk=provider}end
''')

    def test_index_matches_full_queries_after_motion_reparent_and_removal(self):
        self.lua.execute('''
local ref=E.newScene3D({maxNodes=512,maxFaces=4096});s.setSpatialIndex(4)
for _,scene in ipairs({s,ref})do
 scene.create("group",{})
 for i=1,400 do scene.create("b"..i,{mesh=E.boxMesh(),position=M.vec((i-1)%20*5,0,math.floor((i-1)/20)*5),collider=true})end
end
local box={min=M.vec(-1,-1,-1),max=M.vec(1,1,1)}
assert(E.JSON.encode(s.queryAABB(box))==E.JSON.encode(ref.queryAABB(box)))
assert(s.stats().scene3DQueryCandidates<5)
for i=1,12 do
 for _,scene in ipairs({s,ref})do
  scene.setTransform("group",{position=M.vec(-i*3,0,-i),rotation=M.vec(0,i*.1,0),scale=M.vec(2,1,3)})
  scene.setParent("b1","group");scene.setTransform("b2",{position=M.vec(-i,0,0)})
 end
 local q={min=M.vec(-30,-2,-20),max=M.vec(3,2,3)}
 assert(E.JSON.encode(s.queryAABB(q))==E.JSON.encode(ref.queryAABB(q)))
 assert(E.JSON.encode(s.sweepAABB(box,M.vec(-40,0,-4)))==E.JSON.encode(ref.sweepAABB(box,M.vec(-40,0,-4))))
 for _,limit in ipairs({50,math.huge})do
  assert(E.JSON.encode(s.raycast(M.vec(0,0,8),M.vec(0,0,-1),limit))==E.JSON.encode(ref.raycast(M.vec(0,0,8),M.vec(0,0,-1),limit)))
 end
end
s.clear();assert(#s.queryAABB(box)==0 and s.stats().scene3DIndexCells==0)
''')

    def test_large_bounds_and_long_queries_fall_back_without_missing_colliders(self):
        self.lua.execute('''
s.setSpatialIndex(1);s.create("large",{mesh=E.boxMesh(100),collider=true})
local b={min=M.vec(-.1,-.1,-.1),max=M.vec(.1,.1,.1)}
assert(s.queryAABB(b)[1]=="large" and s.stats().scene3DIndexCells==0)
assert(s.sweepAABB({min=M.vec(-100,-1,-1),max=M.vec(-99,1,1)},M.vec(200,0,0)).id=="large")
s.remove("large");assert(#s.queryAABB(b)==0)
s.create("extreme",{mesh=E.boxMesh(),position=M.vec(1e20,0,0),collider=true})
assert(s.queryAABB({min=M.vec(1e20-1e6,-1,-1),max=M.vec(1e20+1e6,1,1)})[1]=="extreme")
''')

    def test_chunk_operations_and_resident_set_remain_bounded_during_travel(self):
        self.lua.execute('''
local w=s.createWorld(options());assert(w.setFocus(M.vec(5,0,5)))
w.step();assert(w.stats().world3DChunks==2 and w.stats().world3DOperations==2)
assert(w.isReadyAt(M.vec(5,0,5),.5))
for i=1,80 do
 local p=M.vec(i*10-350,0,5);w.setFocus(p)
 for j=1,6 do w.step();assert(w.stats().world3DChunks<=25 and w.stats().world3DOperations<=2)end
 assert(w.isReadyAt(p,.5))
end
assert(w.stats().world3DUnloaded>0 and s.stats().scene3DNodes<80)
assert(not w.setFocus(M.vec(10000,0,0)))
w.dispose();assert(s.stats().scene3DNodes==0 and w.closed)
''')

    def test_catchup_steps_share_one_host_frame_loading_budget(self):
        self.lua.execute('''
local w=s.createWorld(options());w.setFocus(M.vec(5,0,5))
for _=1,5 do w.step(1)end
assert(w.stats().world3DChunks==2,"catchup fixed steps exceeded one host frame budget")
w.step(2);assert(w.stats().world3DChunks==4)
''')

    def test_unloaded_path_blocks_movement_and_negative_cells_are_ready(self):
        self.lua.execute('''
local o=options();o.radius=0;o.keepRadius=1;o.maxChunks=9
local w=s.createWorld(o);w.setFocus(M.vec(-5,0,-5))
s.create("body",{mesh=E.boxMesh(.5),position=M.vec(-5,.5,-5)})
assert(w.move("body",M.vec(.1,0,0))==nil)
w.step();assert(w.isReadyAt(M.vec(-5,.5,-5),.3))
assert(w.move("body",M.vec(1,0,0)).delta.x==1)
assert(w.move("body",M.vec(30,0,0))==nil and s.get("body").position.x==-4)
''')

    def test_failed_replacement_rolls_back_nodes_and_can_retry(self):
        self.lua.execute('''
local o=options();o.radius=0;o.loadChunk=function(x,z,data)
 if data and data.bad then return {provider(x,z)[1],{mesh={vertices={},faces={}}}}end
 return provider(x,z)
end
local w=s.createWorld(o);w.setFocus(M.vec(5,0,5));w.step()
local before=s.stats().scene3DNodes
assert(w.setState(0,0,{bad=true}));w.step()
assert(w.stats().world3DFailed==1 and w.stats().world3DPending==1 and s.stats().scene3DNodes==before)
assert(not w.isReadyAt(M.vec(5,0,5)))
assert(#s.queryAABB({min=M.vec(1,0,1),max=M.vec(3,1,3)})==1,"old collider was lost or staged collider leaked")
w.setState(0,0,{bad=false});w.step()
assert(w.isReadyAt(M.vec(5,0,5)) and w.stats().world3DFailed==0 and s.stats().scene3DNodes==before)
''')

    def test_chunk_colliders_cannot_extend_into_unloaded_neighbors(self):
        self.lua.execute('''
local o=options();o.radius=0;o.loadChunk=function()return {{mesh=E.boxMesh(4),collider=true,position=M.vec(0,0,0)}}end
local w=s.createWorld(o);w.setFocus(M.vec(5,0,5));w.step()
assert(w.stats().world3DFailed==1 and w.stats().world3DChunks==0 and s.stats().scene3DNodes==1)
w.dispose()
o.loadChunk=function()return {{mesh=E.boxMesh(),position=M.vec(5,0,5),velocity=M.vec(1,0,0)}}end
local moving=s.createWorld(o);moving.setFocus(M.vec(5,0,5));moving.step()
assert(moving.stats().world3DFailed==1 and moving.stats().world3DChunks==0)
''')

    def test_persistent_edits_survive_unload_and_reject_partial_invalid_restore(self):
        self.lua.execute('''
local o=options();o.maxEdits=2;local w=s.createWorld(o)
assert(w.setState(-1,2,{collected=true}));assert(w.setState(3,-2,{marker={x=1,z=2}}))
assert(not w.setState(4,4,{}));local save=w.snapshot()
local bad=E.util.copy(save);bad.edits[2]=bad.edits[1]
assert(not pcall(w.restore,bad) and E.JSON.encode(w.snapshot())==E.JSON.encode(save))
w.setFocus(M.vec(-5,0,25));for i=1,6 do w.step()end
w.setFocus(M.vec(405,0,-295));for i=1,12 do w.step()end
assert(w.getState(-1,2).collected);w.dispose()
local next=s.createWorld(o);next.restore(save);assert(next.getState(3,-2).marker.x==1)
assert(next.setState(-1,2,nil));assert(next.setState(4,4,{}))
s.clear();assert(next.closed and s.stats().scene3DNodes==0)
''')

    def test_move_and_slide_does_not_tunnel_and_preserves_parent_space(self):
        self.lua.execute('''
s.setSpatialIndex(4)
s.create("wall",{mesh=E.boxMesh(),position=M.vec(3,0,0),scale=M.vec(.1,4,20),collider=true})
s.create("parent",{rotation=M.vec(0,.3,0),scale=M.vec(1.2,1,1.2)})
s.create("body",{parent="parent",mesh=E.boxMesh(.5)})
local r=s.moveAndSlide("body",M.vec(100,0,2));local p=s.worldPoint("body",M.vec())
assert(r.blocked and p.x<2.95 and math.abs(p.z-2)<1e-7)
local away=s.moveAndSlide("body",M.vec(-1,0,0));assert(not away.blocked and away.delta.x==-1)
''')

if __name__=='__main__':unittest.main(verbosity=2)
