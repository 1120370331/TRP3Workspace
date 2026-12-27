"""Check the actual saved room graph, unobstructed centre aisle and the top surfaces of the two stair runs."""
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from bl_ext.user_default.wow_housing import scene,plan

ctx=bpy.context
s=ctx.scene
data=scene.snapshot(ctx)
pieces=scene.ordered(s)
assert len(pieces)==96 and len(scene.room_list(s))==3
assert len({o['whp_decor'] for o in pieces})==20
assert all(o.data.get('whp_client') for o in pieces)
assert len([o for o in pieces if o['whp_decor']==859 and o.parent == s.whp.room])==10
assert not plan.structure(data['rooms'],data['links'],data['entry'])['issues']
assert all(i.packed_file for i in bpy.data.images if i.name.startswith("WHP"))
assert not any(o['whp_decor']==23554 for o in pieces)
assert len([o for o in s.objects if o.name.startswith("冷灰错缝石砖")])==3
assert plan.budgets(data)==[244,0,16]
vertices,polys=[],[]
for o in list(pieces)+scene.room_list(s)+[o for o in s.objects if o.name.startswith("冷灰错缝石砖")]:
    base=len(vertices)
    vertices.extend(o.matrix_world@v.co for v in o.data.vertices)
    polys.extend([[base+i for i in p.vertices] for p in o.data.polygons])
bvh=BVHTree.FromPolygons(vertices,polys)
def measure(x,start,stop):
    prev=0
    worst=0
    for sample in range(round((stop-start)*100)+1):
        y=start+sample/100
        point=bvh.ray_cast((x,y,8.5),(0,0,-1),10)[0]
        assert point is not None,(x,y)
        delta=point.z-prev
        if abs(delta)>worst:
            worst=abs(delta); peak=(round(y,3),round(prev,3),round(point.z,3))
        prev=point.z
    print('line',x,round(prev,3),'largest step',round(worst,3),'at',peak)
    return prev,worst
for direction in (-1,1):
    for offset in [-1.52,0,1.52]:
        z,dz=measure(direction*8.31+offset,1,13.07)
        assert 3.85<z<4.1 and dz<.30
for x in [-1.4,0,1.4]:
    z,dz=measure(x,-16.6,3.35)
    assert 1.42<z<1.53 and dz<.32
for x in (-1.32,0,1.32):
    a=Vector((x,-15.25,1.80))
    b=Vector((0,4.89,3.34))
    loc=bvh.ray_cast(a,(b-a).normalized(),(b-a).length-.001)[0]
    print("pulpit sightline",x,loc)
    assert loc is None
print('PASS',len(data['objects']),'budget',plan.budgets(data))
