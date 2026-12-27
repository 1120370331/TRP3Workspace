"""Mapping between Blender objects and portable room-relative transforms."""
import json
import math
import bpy
from mathutils import Euler, Vector
from . import plan, preview, shapes


def furniture(scene):
    return (o for o in scene.objects if "whp_decor" in o)


def ordered(scene):
    return sorted(furniture(scene), key=lambda o: (o.whp_step, o.name))


def room_list(scene):
    return [o for o in scene.objects if "whp_room" in o]


def mesh_for(scene, key, dyes):
    binding = scene.whp.bindings.get(str(key))
    if binding and binding.mesh:
        return binding.mesh
    if preview.enabled():
        return preview.mesh(scene, key)
    return shapes.proxy(key, dyes)


def create_room(scene, key, position, name=None, angle=0, kit=None):
    parts = plan.KITS["kits"][kit]["parts"] if kit and preview.enabled() else []
    floor = next((p for p in parts if p["role"] == "floor"), None)
    room = bpy.data.objects.new(name or plan.ROOMS[key]["name"],
                                preview.fitting(floor) if floor else shapes.floor(key))
    scene.collection.objects.link(room)
    room["whp_room"] = key
    if kit:
        room["whp_kit"] = kit
    for part in parts:
        if part is floor:
            continue
        role = part["role"]
        label = dict(wall="墙", door="门洞", stairs="楼梯", ceiling="顶", pier="角柱")[role]
        obj = bpy.data.objects.new(f"{label} · 组件 {part['component']} · 选项 {part['option']}", preview.fitting(part))
        scene.collection.objects.link(obj)
        obj["whp_fixture"] = role
        obj.parent = room
        obj.location = part["pos"]
        obj.rotation_euler.z = math.radians(part["yaw"])
        obj.hide_select = True
        if role == "ceiling":
            obj.hide_viewport = True
    room.whp_floor = scene.whp.level
    room.location = position
    room.rotation_euler.z = math.radians(angle)
    room.lock_scale = (True,) * 3
    room.lock_rotation = (True, True, False)
    scene.whp.room = room
    return room


def create_piece(scene, room, key, position, step, rotation=(0, 0, 0), scale=1, dyes=(0, 0, 0)):
    d = plan.catalog(scene.whp.previous)[key]
    piece = bpy.data.objects.new(d["name"] + " · " + str(key), mesh_for(scene, key, dyes))
    scene.collection.objects.link(piece)
    piece.parent = room
    piece.location = position
    piece.rotation_euler = [math.radians(x) for x in rotation]
    piece.scale = (scale,) * 3
    piece["whp_decor"] = key
    piece["whp_dyes"] = list(dyes)
    piece.whp_step = step
    return piece


def activate(context, obj):
    context.view_layer.update()
    for old in context.selected_objects:
        old.select_set(False)
    obj.select_set(True)
    context.view_layer.objects.active = obj


def transform(obj, matrix, room=False):
    pos, quaternion, scales = matrix.decompose()
    error = f"{obj.name} 含镜像、倾斜或非等比缩放，请还原后重试"
    plan.require(min(scales) > 0 and max(scales)-min(scales) <= 1e-5 * max(scales), error)
    if room:
        plan.require(abs(scales.x-1) < 1e-5, f"{obj.name} 的房间缩放必须为 1")
    # A non-orthogonal basis cannot be represented by XYZ angles and one scale.
    expected = quaternion.to_matrix() * scales.x
    plan.require(all(abs(matrix[i][j] - expected[i][j]) < 1e-5 * scales.x
                     for i in range(3) for j in range(3)), error)
    result = dict(pos=[round(v, 5) for v in pos],
                  rot=[round(math.degrees(v), 5) for v in quaternion.to_euler("XYZ")])
    if not room:
        result["scale"] = round(scales.x, 6)
    return result


def room_data(scene):
    rooms = room_list(scene)
    indices = {o: i for i, o in enumerate(rooms)}
    pairs = [[indices.get(edge.a), indices.get(edge.b)] for edge in scene.whp.links]
    rows = [dict(id=r["whp_room"], floor=r.whp_floor, name=r.name,
                 pos=list(r.matrix_world.translation), rot=[0, 0, math.degrees(r.matrix_world.to_euler("XYZ").z)])
            for r in rooms]
    for r, row in zip(rooms, rows):
        if r.get("whp_kit"):
            row["kit"] = r["whp_kit"]
    return rooms, rows, pairs, indices.get(scene.whp.entry)


def snapshot(context, bounds=None):
    context.view_layer.update()
    scene = context.scene
    rooms, rows, pairs, entry = room_data(scene)
    indices = {o: i for i, o in enumerate(rooms)}
    p = scene.whp
    result = dict(format=plan.FORMAT, build=plan.DATA["previous" if p.previous else "build"],
                  limits=[p.indoor, p.outdoor, p.room_budget], rooms=rows, objects=[], links=pairs, entry=entry)
    for r, row in zip(rooms, rows):
        row.update(transform(r, r.matrix_world, True))
    for o in ordered(scene):
        plan.require(o.parent in indices, f"{o.name} 未关联房间，请选中并转入目标房间")
        if o.data and o.data.get("whp_client"):
            plan.require(o.data["whp_client"] == plan.entries(result)[o["whp_decor"]]["file"],
                         "版本已切换，请先更新场景模型")
        local = o.parent.matrix_world.inverted() @ o.matrix_world
        if bounds is not None:
            bounds.append([[round(x, 4) for x in local @ Vector(v)] for v in o.bound_box])
        result["objects"].append(dict(id=o["whp_decor"], room=indices[o.parent],
                                      dyes=list(o["whp_dyes"]), **transform(o, local)))
    return plan.validate(result)


def studio_xyz(v):
    return dict(zip("xyz", [round(x, 7) for x in v]))


def studio_piece(d, index, pos, orientation, scale):
    """The planner bakes the HouseDecor basis into mesh vertices. WoW needs it in the transform."""
    plan.require(d["modelType"] == 1 and d["file"] > 0, d["name"] + " 没有可用的 M2 模型")
    rot = orientation @ Euler(tuple(map(math.radians, d["baseRot"])), "XYZ").to_matrix()
    scale *= d["baseScale"]
    plan.require(all(abs(v) <= 1000 for v in pos) and .01 <= scale <= 100,
                 d["name"] + " 超出摄影工坊坐标或缩放范围")
    return dict(id=f"whp_{index}", name=d["name"][:24], source=dict(kind="fileID", id=d["file"]),
                position=studio_xyz(pos), rotation=studio_xyz(rot.to_euler("XYZ")), scale=scale,
                animation=0, poseTime=0, equipment=[])


def studio_text(data):
    """Optional, synthetic ModelScene preview. Never remove unsupported records silently."""
    def orientation(degrees):
        return Euler(tuple(map(math.radians, degrees)), "XYZ").to_matrix()

    models = []
    plan.require(0 < len(data["objects"]) <= 2048, "摄影工坊仅支持 1 到 2048 个模型")
    for i, row in enumerate(data["objects"], 1):
        r = data["rooms"][row["room"]]
        d = plan.entries(data)[row["id"]]
        pos = Vector(r["pos"]) + orientation(r["rot"]) @ Vector(row["pos"])
        rot = orientation(r["rot"]) @ orientation(row["rot"])
        models.append(studio_piece(d, i, pos, rot, row["scale"]))
    document = dict(schema=1, title="Blender 家宅设计预览", width=800, height=500,
                    camera=dict(x=-12, y=-12, z=10, yaw=.785, pitch=-.45, roll=0, fov=.65),
                    background=dict(color=[.23]*3, fileID=0),
                    filter=dict(tint=[1]*3, exposure=1, desaturation=0), models=models)
    text = json.dumps(dict(format="trp3-housing-layout/1", evidenceKind="synthetic-fixture",
                           origin="blender-design", completeHouse=False, scene=document),
                      ensure_ascii=False, separators=(",", ":"))
    plan.require(len(text.encode("utf8")) <= 1048576, "摄影工坊预览超过 1 MiB")
    return text


def populate(scene, data):
    plan.validate(data)
    scene.whp.previous = data.get("build") == plan.DATA["previous"]
    scene.whp.indoor, scene.whp.outdoor, scene.whp.room_budget = data.get("limits", [0]*3)
    rooms = [create_room(scene, r["id"], r["pos"], r["name"], r["rot"][2],r.get("kit")) for r in data["rooms"]]
    for room, row in zip(rooms, data["rooms"]):
        room.whp_floor = row.get("floor", 1)
    scene.whp.level = rooms[0].whp_floor
    if data.get("entry") is not None:
        scene.whp.entry = rooms[data["entry"]]
    for a, b in data.get("links", []):
        link = scene.whp.links.add()
        link.a, link.b = rooms[a], rooms[b]
    for i, row in enumerate(data["objects"], 1):
        create_piece(scene, rooms[row["room"]], row["id"], row["pos"], i,
                     row["rot"], row["scale"], row["dyes"])
    scene.whp.room = rooms[0]
    return rooms[0]


def example():
    objects = []
    def place(k, x, y, z=0, angle=0, scale=1, colors=(0, 0, 0)):
        objects.append(dict(id=k, room=0, pos=[x, y, z], rot=[0, 0, angle],
                            scale=scale, dyes=list(colors)))
    for i in range(3):
        start = -5.5 + 11*i/3
        for j in range(3):
            place(23554, 5.5-11*j/3, start, -.395, scale=.915)
        place(23708, start, 5.48, 0, -90, .915)
        place(23708, -5.48, start, 0, 0, .915)
    place(498, 0, -.9, .025, scale=1.44, colors=(0, 0, 788))
    place(373, -3.72, 4.9, 0, -90)
    place(373, 3.72, 4.9, 0, -90)
    place(80, 0, 4, .02, -90, .72)
    place(389, -5.43, 1, .92)
    place(389, -5.43, -2.8, .92)
    place(497, 0, -.9, .16, -90, colors=(3, 7, 0))
    for x in (-.76, .76):
        place(494, x, .56, .14, -90, colors=(3, 7, 788))
        place(494, x, -2.36, .14, 90, colors=(3, 7, 788))
    place(934, -.4, -.75, 1.11)
    place(379, .44, -.95, 1.11, scale=1.33)
    for x in (-.97, .97):
        place(751, x, -1.48, 1.11, scale=.8)
        place(751, x, -.32, 1.11, 180, .8)
    place(4167, -4.22, 2.9, .03, scale=.68)
    place(4167, 4.22, 2.9, .03, scale=.68)
    return dict(format=plan.FORMAT, build=plan.DATA["previous"],
                rooms=[dict(id=7, name="壁炉茶室", pos=[0, 0, 0], rot=[0, 0, 0])], objects=objects)


def townhouse():
    data = example()
    data["rooms"][0]["floor"] = 1
    data["rooms"].extend([
        dict(id=2, name="东廊", floor=1, pos=[17, 0, 0], rot=[0, 0, 0]),
        dict(id=50, name="回旋梯", floor=1, pos=[40, 0, 0], rot=[0, 0, 0]),
        dict(id=7, name="楼上书房", floor=2, pos=[23, 0, 7], rot=[0, 0, 0]),
    ])
    data["links"] = [[0, 1], [1, 2], [2, 3]]
    data["entry"] = 0
    def add(room, key, x, y, z=0, yaw=0, scale=1):
        data["objects"].append(dict(room=room, id=key, pos=[x, y, z], rot=[0, 0, yaw], scale=scale, dyes=[0]*3))

    for x in (-8, 0, 8):
        add(1, 4167, x, 4, scale=.72)
    add(2, 23710, 0, 0, scale=.947)
    add(2, 23710, 0, 0, 3.5, 180, .947)
    for surface in data["objects"][:15]:
        add(3, surface["id"], *surface["pos"], surface["rot"][2], surface["scale"])
    for x in (-3.6, 0, 3.6):
        add(3, 373, x, 4.8, .02, -90)
    add(3, 389, -5.43, 0, .92)
    add(3, 498, 0, 0, .02, scale=1.3)
    add(3, 497, 0, 0, .16, -90)
    add(3, 494, 0, -1.55, .14, 90)
    add(3, 934, -.75, 0, 1.11)
    add(3, 751, .75, -.21, 1.11, scale=.8)
    return data
