"""Run with Blender --background --factory-startup --python-exit-code 1 --python ..."""
import csv
import io
import json
from pathlib import Path
import sys
import tempfile
from zipfile import ZipFile

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import wow_housing as whp
from wow_housing import scene, plan


def check():
    ctx, ops = bpy.context, bpy.ops.whp
    assert len(plan.find("", 0, True, False, False)) == 2406
    assert len(plan.find("", 0, False, False, False)) == 2561
    assert plan.PREV[3983]["file"] == 1366196 and plan.DECOR[3983]["file"] == 7579482
    assert plan.find("235523", 1, True, False, True)[0] == 494
    assert 494 in plan.find("人类 chair", 1, True, False, True)
    assert ops.new() == {"FINISHED"}
    assert len(ctx.scene.objects) == 1 and ctx.scene.whp.room["whp_room"] == 7
    assert ops.example() == {"FINISHED"}
    orig = scene.snapshot(ctx)
    assert len(orig["objects"]) == 34 and len(plan.counts(orig, {})) == 12
    assert json.loads(scene.studio_text(orig))["scene"]["models"][0]["source"]["id"] == 7834746
    tea = ctx.scene.whp.room
    tea.location = (10, 20, 3)
    tea.rotation_euler.z = 1.57079632679
    ctx.view_layer.update()
    ctx.scene.cursor.location = (10, 24, 5)
    ctx.scene.whp.cursor = True
    assert ops.pick(key=494, add=True) == {"FINISHED"}
    obj = ctx.active_object
    assert (obj.location - Vector((4, 0, 2))).length < 1e-4
    obj.rotation_euler = (.15, .25, .35)
    obj.scale = (1.25,) * 3
    ctx.scene.whp.dye = "3"
    ops.edit(action="DYE", channel=0)
    assert obj["whp_dyes"][0] == 3
    preview = json.loads(scene.studio_text(scene.snapshot(ctx)))["scene"]["models"][-1]
    assert abs(preview["position"]["y"]-24) < 1e-4 and abs(preview["rotation"]["z"]-1.9207963) < 1e-4
    ops.room()
    scene.activate(ctx, obj)
    before = obj.matrix_world.copy()
    ops.edit(action="MOVE")
    ctx.view_layer.update()
    assert (before.translation - obj.matrix_world.translation).length < 1e-4
    assert obj.parent == ctx.scene.whp.room
    obj.scale.x = 2
    try:
        scene.snapshot(ctx)
        raise AssertionError("Nonuniform scale accepted")
    except ValueError:
        pass
    ops.edit(action="RESET")
    ops.edit(action="SNAP")
    ops.edit(action="GROUND")
    bpy.ops.mesh.primitive_cube_add()
    custom = ctx.active_object
    ops.mesh()
    assert obj.data == custom.data
    ops.mesh(clear=True)
    assert obj.data != custom.data and obj.data.get("whp_proxy")
    ctx.scene.whp.stock = "WHI1;494,2;373,4"
    ctx.scene.whp.indoor = 21
    state = scene.snapshot(ctx)
    with tempfile.TemporaryDirectory() as folder:
        package = Path(folder) / "test.zip"
        assert ops.export(filepath=str(package)) == {"FINISHED"}
        with ZipFile(package) as z:
            contents = list(csv.DictReader(io.StringIO(z.read("家具清单.csv").decode("utf-8-sig"))))
            rows = {r["家具ID"]: r for r in contents}
            assert rows["494"]["需求"] == "5" and rows["494"]["缺少"] == "3"
            assert rows["373"]["缺少"] == "0" and rows["498"]["缺少"] == "未知"
            assert "TRP3-layout.json" in z.namelist()
            assert len(z.read("WHP1-游戏复刻指引.txt").split(b";")) == 36
        assert ops.load(filepath=str(package)) == {"FINISHED"}
        result = scene.snapshot(ctx)
        assert result["limits"] == [21, 0, 0] and result["build"] == plan.DATA["previous"]
        assert len(result["objects"]) == len(state["objects"])
        for a, b in zip(result["objects"], state["objects"]):
            assert all(a[k] == b[k] for k in ("room", "id", "dyes", "scale"))
            for k in ("pos", "rot"):
                assert (Vector(a[k]) - Vector(b[k])).length < .0002
        result["objects"][0]["pos"][0] = float("nan")
        try:
            plan.validate(result)
            raise AssertionError("NaN accepted")
        except ValueError:
            pass
    # Every catalog record must produce usable geometry and supported dye channels.
    for k, data in plan.DECOR.items():
        assert all(c in (0, 1, 2) for c in data["slots"])
        mesh = whp.shapes.proxy(k, [0] * 3)
        assert len(mesh.polygons) and not mesh.validate()
        if not mesh.users:
            bpy.data.meshes.remove(mesh)
    for k in plan.ROOMS:
        mesh = whp.shapes.floor(k)
        assert len(mesh.polygons) and not mesh.validate()
        bpy.data.meshes.remove(mesh)
    assert ops.connect(action="DEMO") == {"FINISHED"}
    state = scene.snapshot(ctx)
    assert plan.budgets(state) == [sum(plan.PREV[o["id"]]["cost"] for o in state["objects"]), 0, 14]
    graph = plan.structure(state["rooms"], state["links"], state["entry"])
    assert not graph["disconnected"] and not graph["issues"]
    assert [e["kind"] for e in graph["edges"]] == ["门洞", "门洞", "楼梯"]
    assert graph["edges"][0]["portal"] == [5.5, 0]
    assert ops.connect(action="SOLO", index=2) == {"FINISHED"}
    assert len(ctx.visible_objects) == 25 and len(scene.snapshot(ctx)["objects"]) == 63
    assert ops.connect(action="SHOW") == {"FINISHED"}
    assert len(ctx.visible_objects) == 67
    for links in ([[0, 3]], [[1, 1]], [[0, 1], [1, 0]]):
        try:
            plan.structure(state["rooms"], links)
        except ValueError:
            continue
        raise AssertionError("Invalid link accepted")
    state["rooms"][0]["pos"][1] += 25
    broken = plan.structure(state["rooms"], state["links"], 0)
    assert broken["issues"] and broken["disconnected"] == [1, 2, 3]
    assert ops.new() == {"FINISHED"}
    p = ctx.scene.whp
    p.room_type = "2"
    assert ops.connect(action="EXTEND") == {"FINISHED"}
    p.room_type = "50"
    assert ops.connect(action="EXTEND") == {"FINISHED"}
    p.room_type, p.level, p.direction = "7", 2, "W"
    assert ops.connect(action="EXTEND") == {"FINISHED"}
    built = scene.snapshot(ctx)
    assert not plan.structure(built["rooms"], built["links"])["disconnected"]
    assert built["rooms"][3]["pos"] == [23, 0, 7]
    assert ops.connect(action="REMOVE", index=2) == {"FINISHED"}
    assert len(p.links) == 2
    print("PASS: Blender scene, proxy catalog, inventory, transforms, export and reimport")


whp.register()
try:
    check()
finally:
    whp.unregister()
