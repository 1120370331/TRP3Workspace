"""Blender background regression. Pass -- --client for local CASC geometry checks."""
import json
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import wow_housing as whp
from wow_housing import preview, scene, studio, studio_format as wire

CLIENT = "--client" in sys.argv


def check_geometry():
    ctx, ops = bpy.context, bpy.ops.whp
    target = bpy.data.scenes.new("布景网格测试")
    ctx.window.scene = target
    bpy.ops.mesh.primitive_cube_add()
    original = ctx.active_object
    original.scale = (1, 2, 3)
    original.location = (1, 3, 2)
    target.whp.studio_texture = 131849
    assert ops.studio(action="STATIC") == {"FINISHED"}
    other = original.copy()
    target.collection.objects.link(other)
    other.location.x = 4
    collection = bpy.data.collections.new("家具组合")
    child = bpy.data.objects.new("魔兽家具", original.data.copy())
    child.data["FileDataID"] = 198115
    child.location = (0, 4, 0)
    collection.objects.link(child)
    instance = bpy.data.objects.new("组合实例", None)
    instance.instance_type = "COLLECTION"
    instance.instance_collection = collection
    instance.location = (4, 0, 1)
    instance.rotation_euler.z = 1.57079632679
    target.collection.objects.link(instance)
    data = wire.decode(studio.snapshot(ctx))
    assert data["format"] == wire.GEOMETRY_FORMAT
    obj, = data["scene"]["models"]
    assert obj["source"]["id"] == 198115 and abs(obj["position"]["x"]) < .00001
    assert obj["position"]["z"] == 1
    g = data["scene"]["geometry"]
    assert len(g["meshes"]) == 1 and len(g["instances"]) == 2
    faces = list(wire.triangles(g["meshes"][0]["triangles"]))
    assert len(faces) == 12 and all(face[0] == 131849 for face in faces)
    assert g["instances"][1]["matrix"][3] == 4
    target.whp.studio_geometry = False
    assert wire.decode(studio.snapshot(ctx))["format"] == wire.FORMAT
    target.whp.studio_geometry = True
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3)
    target.whp.studio_faces = 48
    before = len(ctx.active_object.data.polygons)
    stats = {}
    reduced = wire.decode(studio.snapshot(ctx, stats))
    assert stats["reduced"] == 1 and stats["faces"] <= 72
    assert len(ctx.active_object.data.polygons) == before and len(target.objects) == 4
    studio.open_scene(ctx, reduced)
    returned = wire.decode(studio.snapshot(ctx))["scene"]["geometry"]
    assert reduced["scene"]["geometry"]["meshes"] == returned["meshes"]
    assert returned["instances"] == reduced["scene"]["geometry"]["instances"]
    print("PASS: mesh, UVs, decimation, FileDataID and nested collection transform")


def check():
    ctx, ops = bpy.context, bpy.ops.whp
    if CLIENT:
        settings = SimpleNamespace(game_dir=preview.detect_root(), local_models=True, texture_cap="256")
        preview.preferences = lambda: settings
    assert ops.example() == {"FINISHED"}
    target = ctx.scene
    room = target.whp.room
    room.location = (4, -5, 2)
    room.rotation_euler.z = .63
    old = json.loads(scene.studio_text(scene.snapshot(ctx)))["scene"]
    target.whp.studio_title = '壁炉 "试拍" 茶室'
    target.whp.studio_background = 131849
    target.render.resolution_x, target.render.resolution_y = 1280, 720
    main = dict(x=-12, y=8, z=6.5, yaw=-.68, pitch=-.31, roll=.18, fov=.77)
    target.camera = studio.make_camera(target, "主摄像机", main)
    second = dict(main, pitch=1.13, roll=-1.7, yaw=2.21)
    studio.make_camera(target, "逆光侧面", second)
    target.cursor.location = (1, 2, 3)
    target.whp.studio_id = 198115
    assert ops.studio(action="ADD") == {"FINISHED"}
    chair = ctx.active_object
    assert chair["trp3_id"] == 198115 and chair.location[:] == (1, 2, 3)
    if CLIENT:
        assert chair.data["whp_client"] == 198115 and chair.data.polygons
    bpy.ops.mesh.primitive_cube_add()
    target.whp.studio_kind = "creatureDisplayID"
    target.whp.studio_id = 28449
    assert ops.studio(action="BIND") == {"FINISHED"}
    obj = ctx.active_object
    obj.parent = room
    obj.rotation_euler = (.42, -.3, .9)
    obj.scale = (1.25,)*3
    obj["trp3_animation"], obj["trp3_pose"] = 3, 2.75
    obj["trp3_equipment"] = '[{"slot":16,"appearanceID":421}]'
    obj.scale.x = 2
    try:
        studio.snapshot(ctx)
        raise AssertionError("nonuniform scale accepted")
    except ValueError:
        pass
    obj.scale.x = 1.25
    text = studio.snapshot(ctx)
    data = wire.decode(text)
    d = data["scene"]
    assert len(d["models"]) == len(old["models"])+2
    assert all(abs(d["camera"][k]-v) < 1e-5 for k, v in main.items())
    assert all(abs(data["cameras"][0]["camera"][k]-v) < 1e-5 for k, v in second.items())
    assert d["width"] == 1280 and d["height"] == 720
    for a, b in zip(d["models"], old["models"]):
        assert a["source"] == b["source"] and abs(a["scale"]-b["scale"]) < .0001
        for key in ("position", "rotation"):
            assert all(abs(a[key][k]-b[key][k]) < .0001 for k in "xyz")
    last = obj.matrix_world.copy()
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "_retail_/Interface/AddOns").mkdir(parents=True)
        folder = wire.write_inbox(root, text)
        assert json.loads((folder/"Inbox.lua").read_text("utf-8").split(" = ", 1)[1]) == text
        wire.write_inbox(root, "")
        assert wire.ADDON in str(folder)
        path = root / "TRP3StudioBridge.lua"
        path.write_text("TRP3StudioOutbox = " + wire.compact(text) + "\n", "utf-8")
        assert ops.studio_load(filepath=str(path)) == {"FINISHED"}
        assert ctx.scene != target and target.name in bpy.data.scenes
        current = ctx.scene
        if CLIENT:
            assert current.camera.data.background_images[0].image["trp3_background"] == 131849
            assert len([o for o in current.objects if o.type == "MESH"]) == len(d["models"])-1
        actor = next(o for o in current.objects if o.get("trp3_id") == 28449)
        assert max(abs(a-b) for x, y in zip(actor.matrix_world, last) for a, b in zip(x,y)) < .0001
        actor.location.x += 2
        result = root / "scene.json"
        assert ops.studio_save(filepath=str(result)) == {"FINISHED"}
        returned = wire.read(result)
        assert returned["cameras"][0]["name"] == "逆光侧面"
        back = returned["scene"]
        assert all(abs(back["camera"][k]-v) < 1e-5 for k,v in main.items())
        model = back["models"][-1]
        assert model["source"] == dict(kind="creatureDisplayID", id=28449)
        assert model["equipment"][0]["appearanceID"] == 421 and model["poseTime"] == 2.75
        assert abs(model["position"]["x"]-last.translation.x-2) < .0001
        assert back["background"]["fileID"] == 131849
        path.write_text("print(1)\nTRP3StudioOutbox = " + wire.compact(text), "utf-8")
        try:
            wire.read(path)
            raise AssertionError("accepted non-data Lua file")
        except ValueError:
            pass
    print(f"PASS: studio interchange, furniture, transforms, two cameras, bridge, CASC={CLIENT}")


whp.register()
try:
    check()
    check_geometry()
finally:
    whp.unregister()
