"""Build an editable, still architectural study using the locally enabled WoW planner."""
from pathlib import Path
import sys, time, bpy
from mathutils import Vector
HOME=Path(__file__).resolve().parent
sys.path.insert(0,str(HOME))
from bl_ext.user_default.wow_housing import plan,scene,preview
from design import design
import stonework,finish,ocean

WORK=HOME.parents[3]/".test-output"/"house-ref"
WORK.mkdir(exist_ok=True,parents=True)
args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
s=bpy.data.scenes.new("静潮礼拜堂")
ctx=bpy.context
ctx.window.scene=s
for old in list(bpy.data.scenes):
    if old!=s:bpy.data.scenes.remove(old)
for o in list(bpy.data.objects):
    if not o.users:bpy.data.objects.remove(o)
data,zones=design(plan.DATA["previous"])
plan.validate(data)
assert preview.enabled()
preview.preferences().texture_cap='1024'
scene.populate(s,data)
ctx.view_layer.update()
pieces=scene.ordered(s)
room_list=scene.room_list(s)
assert len(pieces)==len(zones) and all(o.data.get("whp_client") for o in pieces)
for i,(o,zone) in enumerate(zip(pieces,zones)):
    o["分区"]=zone
    o.name=f"{i+1:03d} · "+plan.PREV[o['whp_decor']]['name']
groups={}
for obj,zone in zip(pieces,zones):
    if zone not in groups:
        groups[zone]=stonework.coll(s,'A · '+zone)
    groups[zone].objects.link(obj)
    s.collection.objects.unlink(obj)
ctx.view_layer.update()
m,sea,floors,shell=stonework.architecture(s,room_list)
finish.grade_game(s)
ocean.build_sea(s,sea,m)
lights=ocean.lighting(s,m)
shots=ocean.cameras(s)
ctx.view_layer.update()
print("build",len(pieces),len(set(o['whp_decor'] for o in pieces)),plan.budgets(data),flush=True)
s.render.engine="CYCLES"
s.cycles.samples=24
s.cycles.use_denoising=True
s.cycles.max_bounces=5
s.cycles.diffuse_bounces=2
s.cycles.glossy_bounces=3
s.cycles.transparent_max_bounces=10
s.cycles.volume_bounces=1
s.cycles.use_adaptive_sampling=True
s.cycles.adaptive_threshold=.034
s.render.resolution_percentage=100
s.render.resolution_x=1680
s.render.resolution_y=1050
s.render.image_settings.file_format='PNG'
s.render.image_settings.color_mode='RGB'
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.view_settings.exposure=-1.53
s.render.filepath="//静潮礼拜堂.png"
s.cycles.device='CPU'

def render(shotsWanted,full):
    s.cycles.adaptive_threshold=.065 if full else .10
    for key in shotsWanted:
        start=time.time()
        s.camera=shots[key]
        isOpen=key in ('plan','axon')
        for c in shell:c.hide_render=(c==shell[2] and isOpen) or (c==shell[0] and key=='axon')
        for obj in sea.objects:
            if obj.name.startswith(("远景","海面")):obj.hide_render=isOpen
        for obj in lights.objects:
            if obj.name.startswith("薄雾"):obj.hide_render=isOpen
        s.render.film_transparent=isOpen
        s.render.image_settings.color_mode="RGBA" if isOpen else "RGB"
        s.view_settings.exposure=-.86 if isOpen else -1.53
        hero=key in ("nave","threshold")
        s.render.resolution_x=(1536 if hero or isOpen else 1280) if full else 1056
        s.render.resolution_y=s.render.resolution_x*5//8
        s.cycles.samples=(20 if hero else 14) if full else 10
        s.render.filepath=str((HOME if full else WORK)/(key+'.png'))
        bpy.ops.render.render(write_still=True,scene=s.name)
        print('OK',key,'seconds',round(time.time()-start,2),flush=True)
def save_model():
    s["设计"]="静潮礼拜堂 · 海眼向北，入门在南"
    s["分层"]="A 为家具。B 为石砖地面、建筑与海景参考。C 为布光和相机。"
    s.render.fps=24
    s.camera=shots["nave"]
    for name,cam in shots.items():
        cam.hide_select=False
    for screen in (ctx.window.screen,):
        for a in screen.areas:
            if a.type!='VIEW_3D':continue
            view=a.spaces.active
            view.shading.type='SOLID'
            view.shading.light='STUDIO'
            view.shading.color_type='MATERIAL'
            view.shading.studio_light='paint.sl'
            view.shading.show_object_outline=False
            view.shading.show_cavity=True
            view.shading.show_shadows=True
            view.overlay.show_overlays=False
            view.region_3d.view_perspective='CAMERA'
            view.region_3d.view_camera_zoom=10
            view.region_3d.view_distance=22
            view.region_3d.view_location=Vector((0,0,3.7))
            view.clip_end=550
    s.whp.room=room_list[0]
    ctx.preferences.filepaths.save_version=0
    bpy.data.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(HOME/"TideChapel.blend"),compress=True)

if args and args[0] in ('draft','final'):
    if args[0]=='final':
        save_model()
        import inspect_scene
    render(args[1:] or ['nave'],args[0]=='final')
