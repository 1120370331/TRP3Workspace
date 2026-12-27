"""Build the 12.1.5 house from the installed client only. No supplemental mesh or tint."""
import sys,math,os,bpy,json
from mathutils import Vector
from pathlib import Path
from bl_ext.user_default.wow_housing import plan,scene,preview,sources,illustrate
folder=Path(__file__).resolve().parent
sys.path.insert(0,str(folder))
from residence import BASE_COUNT,design

mode=sys.argv[-1]
draft=mode!="publish"
out=folder.parents[3]/".test-output"/"house-ref" if draft else folder
data,zones=design()
ctx=bpy.context
s=bpy.data.scenes.new("静潮礼拜堂 · 12级魔兽住宅")
ctx.window.scene=s
for old in list(bpy.data.scenes):
    if old!=s:bpy.data.scenes.remove(old)
assert preview.enabled()
preview.preferences().texture_cap="512" if draft else "1024"
scene.populate(s,data)
ctx.view_layer.update()
items=scene.ordered(s)
rooms=scene.room_list(s)
assert len(items)==len(data["objects"])
assert all(o.type=="MESH" and o.data.get("whp_client") for o in s.objects)
assert all(any(m.get("whp_blp")==7535056 for m in r.data.materials) for r in rooms)
for idx,(o,z) in enumerate(zip(items,zones),1):
    o.name=f"{idx:03} · {plan.PREV[o['whp_decor']]['name']}"
    o["分区"]=z
    assert o.data["whp_client"]==plan.PREV[o["whp_decor"]]["file"]
for i,r in enumerate(rooms):
    group=bpy.data.collections.new(f"{r.whp_floor}F · {r.name}")
    s.collection.children.link(group)
    for o in [r]+list(r.children):
        group.objects.link(o)
        s.collection.objects.unlink(o)
ctx.view_layer.update()
bounds=[]
snapshot=scene.snapshot(ctx,bounds)
assert not plan.structure(snapshot["rooms"],snapshot["links"],snapshot["entry"])["disconnected"]
assert all(a['room']==b['room'] and a['id']==b['id'] for a,b in zip(data['objects'],snapshot['objects']))
print('Complete:',len(items),len(set(o['whp_decor']for o in items)),plan.budgets(snapshot),len(s.objects),flush=True)
s.render.engine="BLENDER_WORKBENCH"
s.render.resolution_percentage=100
s.render.resolution_x=1072 if draft else 1664
s.render.resolution_y=670 if draft else 1040
s.display.render_aa="5" if draft else "16"
sh=s.display.shading
sh.color_type="TEXTURE"
sh.studio_light="paint.sl"
sh.show_object_outline=False
sh.show_cavity=True
sh.show_shadows=False
s.view_settings.view_transform="Standard"
s.view_settings.exposure=0
c=bpy.data.objects.new("预览相机",bpy.data.cameras.new("预览"))
s.collection.objects.link(c);s.camera=c;c.data.clip_end=500
shots=[
 ("gallery",(0,-21.36,4.28),(0,3.65,3.14),20),
 ("prayer",(0,-22.25,2.78),(0,3.4,3.33),21),
 ("aisle",(0,-13.43,2.52),(0,5,3.28),24),
 ("rostrum",(-4.87,-5.81,3.66),(.46,6.20,2.72),22),
 ("choir",(13.5,-.3,3.75),(17.57,7.4,1.44),23),
 ("remembrance",(-16.82,-3.81,3.05),(-19.90,-9.7,1.87),20),
 ("hearth",(-16.25,-13.19,2.76),(-17.95,-22.45,3.12),23),
 ("voyage",(32.32,-7.98,2.49),(33.68,-4.51,1.64),31),
 ("bell",(17.01,13.75,5.88),(20.30,15.69,4.96),24),
 ("transept",(-3.26,-4.58,4.21),(13.91,7.30,2.02),19),
 ("basin",(2.74,8.02,6.91),(0,15.7,1.85),20),
 ("rear",(-1,19.0,4.6),(0,3.8,2.21),22),
 ("side",(-25.75,1.16,3.0),(-37.4,-3.95,1.58),18),
 ("oratory",(-35.91,3.41,2.44),(-42.55,8.37,1.79),22),
 ("vestry",(24.99,-.50,2.25),(35,-1.73,2.77),17),
 ("archive",(35.3,3.88,2.73),(42.35,7.5,1.74),24),
 ("stairs",(-36,13.65,2.15),(-36,24,5.3),18),
 ("upper",(36,10.51,2.31+12),(36,4.4,14.25),18),
 ("foyer",(0,-26.36,2.01),(0,-15.2,2.22),23),
]
def camera(shot):
    _,pos,aim,lens=shot
    c.location=pos;c.data.lens=lens
    c.rotation_euler=(Vector(aim)-Vector(pos)).to_track_quat("-Z","Y").to_euler()
    ctx.view_layer.update()
for shot in shots:
    camera(shot)
    s.render.filepath=str(out/("wow_"+shot[0]+".png"))
    bpy.ops.render.render(write_still=True,scene=s.name)
# The two survey views differ only in the incremental set of game furnishings.
if not draft:
    old_resolution=(s.render.resolution_x,s.render.resolution_y)
    s.render.resolution_x,s.render.resolution_y=1800,1224
    c.data.type="ORTHO"
    c.data.ortho_scale=100
    c.location=(0,3,55);c.rotation_euler=(0,0,0)
    hide=[o for o in s.objects if o.type=="MESH" and
          (o.get("whp_fixture")=="ceiling" or (o.parent or o).whp_floor!=1)]
    previous={o:o.hide_render for o in hide+items[BASE_COUNT:]}
    for name,increment in [("before",False),("after",True)]:
        for o in previous:o.hide_render=(o in hide or not increment)
        s.render.filepath=str(out/("wow_"+name+".png"))
        bpy.ops.render.render(write_still=True,scene=s.name)
    for o,hidden in previous.items():o.hide_render=hidden
    s.render.resolution_x,s.render.resolution_y=old_resolution
    c.data.type="PERSP"
camera(shots[0])
if not draft:
    for area in ctx.window.screen.areas:
        if area.type!="VIEW_3D":continue
        v=area.spaces.active
        v.shading.type='SOLID';v.shading.light='STUDIO';v.shading.studio_light='paint.sl'
        v.shading.color_type='TEXTURE';v.shading.show_object_outline=False;v.shading.show_cavity=True
        v.overlay.show_overlays=False;v.region_3d.view_perspective='CAMERA';v.region_3d.view_camera_zoom=15
    s.render.filepath="//WOW.png"
    s.whp.room=rooms[0]
    ctx.preferences.filepaths.save_version=0
    bpy.data.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/"Stilltide-WoW.blend"),compress=True)
    vendors=sources.merchants(preview.preferences().game_dir,plan.entries(snapshot),{o['id'] for o in snapshot['objects']})
    bundle=folder.parents[3]/".test-output"/"house-ref"/"retail-core.zip"
    plan.write_bundle(bundle,snapshot,{},bounds,{"TRP3-layout.json":scene.studio_text(snapshot)},illustrate.pictures(s),vendors)
