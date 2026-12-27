"""Run in Blender with the packaged extension enabled and a local 12.1.5 client configured."""
from pathlib import Path
import tempfile
from zipfile import ZipFile
import bpy

ctx, ops = bpy.context, bpy.ops.whp
assert ops.example() == {"FINISHED"}
items = [o for o in ctx.scene.objects if o.get("whp_decor")]
assert len(items) == 34 and len({o.data for o in items}) == 12
for obj in items:
    assert obj.data.get("whp_client") and len(obj.data.uv_layers) and obj.data.polygons
    for mat in obj.data.materials:
        image = mat.node_tree.nodes.active.image
        assert mat["whp_blp"] and image.size[0] > 0 and image.packed_file
chair = next(o for o in items if o["whp_decor"] == 494)
assert chair.data["whp_client"] == 6372825 and len(chair.data.polygons) == 557
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "sample.zip"
    assert ops.export(filepath=str(path)) == {"FINISHED"}
    assert ops.load(filepath=str(path)) == {"FINISHED"}
    assert sum(1 for o in ctx.scene.objects if o.data.get("whp_client")) == 34
    assert ops.pick(key=529, add=True) == {"FINISHED"}
    wall = ctx.active_object
    assert wall.data["whp_client"] == 6426477 and wall.data.uv_layers
    assert ops.export(filepath=str(path)) == {"FINISHED"}
    with ZipFile(path) as z:
        assert "TRP3-layout.json" not in z.namelist() and "TRP3-未生成预览.txt" in z.namelist()
    try:
        ops.pick(key=26878, add=True)
    except RuntimeError as e:
        assert "8117126" in str(e)
        print("Missing model explicitly reported")
    assert sum(1 for o in ctx.scene.objects if o.get("whp_decor") and not o.data.get("whp_client")) == 0
print("PASS: installed extension, M2 and WMO, textures, shared meshes and data-only reimport")
