"""Run in Blender with TideChapel.blend open. Build portable model lookup, BOM and picking maps."""
from pathlib import Path
import sys,tempfile,json,base64,bpy
from mathutils import Vector,Matrix
from bl_ext.user_default.wow_housing import illustrate as il, scene,plan,preview,sources
HOME=Path(__file__).resolve().parent
sys.path.insert(0,str(HOME))
import inspect_scene
s=bpy.context.scene
WORK=HOME.parents[3]/".test-output"/"house-ref"
items=scene.ordered(s)
rooms=scene.room_list(s)
bounds=[]
d=scene.snapshot(bpy.context,bounds)
d['architecture']={"floor":"冷灰石砖 · 中轴对缝，两翼错缝","light":"海雾天光","shell":"仅在 TideChapel.blend 中包含完整建筑参考"}
d['areas']=[o["分区"] for o in items]
assert plan.validate(d)
assert len(items)==len(bounds)==len(d["areas"])

# Standard plugin sheets give each decor type its own identifiable picture.
# The room-specific drawings use material colour and the actual ashlar geometry.
art=il.pictures(s)
for idx,room in enumerate(rooms):
    with tempfile.TemporaryDirectory(prefix='chapel-') as folder, il.stage() as v:
        rot=il.orientation((9,-35,34))
        local=rot @ room.matrix_world.inverted()
        src=[(0,room,rot)]
        for o in bpy.data.collections["B1 · 石砖地面"].objects:
            if o.parent==room:src.append((0,o,local@o.matrix_world))
        for n,o in enumerate(items,1):
            if o.parent==room:src.append((n,o,local@o.matrix_world))
        if idx==0:
            for o in bpy.data.collections['B5 · 水面与海平线'].objects:
                if o.name.startswith(('深渊池','沉井')):src.append((0,o,rot@o.matrix_world))
        objects=il.populate(v,src)
        center,span=il.extents(objects)
        v.camera.location=center+Vector((0,0,span.z/2+12))
        v.camera.data.ortho_scale=max(span.x,span.y*1.4)*1.085
        pick=il.picture(v,folder,1400,1000,mask=True)
        v.display.shading.light='STUDIO'
        v.display.shading.studio_light='paint.sl'
        v.display.shading.color_type='MATERIAL'
        v.display.shading.show_shadows=True
        v.display.shading.show_cavity=True
        v.display.shading.show_object_outline=False
        v.display.render_aa='8'
        v.view_settings.view_transform='Standard'
        v.render.image_settings.file_format="WEBP"
        v.render.image_settings.color_mode="RGBA"
        v.render.image_settings.quality=94
        v.render.filepath=str(Path(folder)/"model.webp")
        bpy.ops.render.render(scene=v.name,write_still=True)
        image="data:image/webp;base64,"+base64.b64encode(Path(v.render.filepath).read_bytes()).decode()
        art['rooms'][idx]=dict(src=image,mask=pick)
vendors=sources.merchants(preview.preferences().game_dir,plan.entries(d),{o['id'] for o in d["objects"]})
plan.write_bundle(WORK/'chapel-core.zip', d, {}, bounds, {"TRP3-layout.json":scene.studio_text(d)},art,vendors)
print("Exported",len(items),"items",len(art["sheets"]),"sheets",len(vendors),"merchants")
