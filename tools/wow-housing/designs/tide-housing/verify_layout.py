"""Re-read the Blender file and check only the visible mesh, never claiming client collision."""
from pathlib import Path
from zipfile import ZipFile
import bpy,json,math,sys
from bl_ext.user_default.wow_housing import scene,plan
from mathutils.bvhtree import BVHTree
from mathutils import Vector

home=Path(__file__).resolve().parent
sys.path.insert(0,str(home))
from residence import EXCLUDED_DECOR
s=bpy.context.scene
data=scene.snapshot(bpy.context)
assert EXCLUDED_DECOR.isdisjoint(o["id"] for o in data["objects"])
assert {plan.PREV[k]["file"] for k in EXCLUDED_DECOR}.isdisjoint(
    ob.data.get("whp_client") for ob in s.objects if ob.type=="MESH")
assert all(o.type=='CAMERA' or o.type=='MESH' and o.data.get('whp_client') for o in s.objects)
assert len(scene.ordered(s))==len(data["objects"])
assert not plan.structure(data["rooms"],data["links"],data["entry"])["issues"]
def tree(objects):
    verts=[];polys=[]
    for ob in objects:
        start=len(verts)
        verts.extend(ob.matrix_world@v.co for v in ob.data.vertices)
        polys.extend([tuple(start+i for i in face.vertices) for face in ob.data.polygons])
    return BVHTree.FromPolygons(verts,polys)
model=tree([o for o in s.objects if o.type=='MESH' and not o.hide_viewport])
rooms=scene.room_list(s)
for i,r in enumerate(rooms):
    shell=plan.KITS["kits"][data["rooms"][i]["kit"]]
    expected=sorted(p["file"] for p in shell["parts"])
    actual=sorted(o.data["whp_client"] for o in [r]+[obj for obj in r.children if "whp_fixture" in obj])
    assert actual==expected
    assert any(m.get("whp_blp")==7535056 for m in r.data.materials)
for edge in plan.structure(data["rooms"],data["links"],data["entry"])["edges"]:
    a,b=rooms[edge["a"]],rooms[edge["b"]]
    height=max(a.location.z,b.location.z)
    x,y=edge["portal"]
    along=(a.location-b.location);along.z=0;along.normalize()
    for h in (.4,1.6):
        hit=model.ray_cast(Vector((x,y,height+h))-along*1.15,along,2.3)
        if hit[0]:print('blocked',a.name,b.name,hit[0])
        assert not hit[0]
def walk(x,lo,hi):
    last=0;worst=0
    for j in range(round((hi-lo)*100)):
        p=model.ray_cast(Vector((x,lo+j*.01,5.3)),Vector((0,0,-1)),6)[0]
        assert p is not None
        if abs(p.z-last)>worst:
            worst=abs(p.z-last);at=(lo+j*.01,last,p.z)
        last=p.z
    print('walk X',x,round(last,3),round(worst,3),at)
    return worst
for x in (-11,-9.75,-8.5,8.5,9.75,11):
    assert walk(x,1,14)<.32
for x in (-1.4,0,1.4):
    assert walk(x,-22,5)<.32
    a=Vector((x,-21,1.84));b=Vector((0,6.52,3.59))
    hit=model.ray_cast(a,(b-a).normalized(),(a-b).length)
    assert not hit[0],hit
# The aisle through the front choir row must actually reach the second tier.
for side in (-1,1):
    for dx in (-.44,0,.44):
        x=side*17.43+dx
        heights=[]
        for i in range(380):
            p=model.ray_cast(Vector((x,4.72+i*.01,3.2)),Vector((0,0,-1)),4)[0]
            assert p is not None and p.z<.8,(x,i,p)
            heights.append(p.z)
        assert heights[0]<.1 and heights[-1]>.58
        assert max(abs(x-y) for x,y in zip(heights,heights[1:]))<.42
    # Keep both transepts open between the nave and the two side chambers.
    for y in (-1.4,-.7,0):
        for height in (.45,1.62):
            assert model.ray_cast(Vector((0,y,height)),Vector((side,0,0)),25.5)[0] is None
    # Each wing must lead to the real stairwell through the middle of its north wall.
    for lane in (-.68,.68):
        for height in (.45,1.62):
            assert model.ray_cast(Vector((side*36+lane,.97,height)),Vector((0,1,0)),12.9)[0] is None
print("Verified client records, 7 door axes, stairs, aisle and line of sight",len(data['rooms']),len(data['objects']),plan.budgets(data))
