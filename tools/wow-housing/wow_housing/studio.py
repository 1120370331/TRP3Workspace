"""Blender objects, cameras and backgrounds for the TRP3 photography editor."""
import json
import math
import struct

import bpy
from mathutils import Euler, Matrix, Vector

from . import plan, preview, scene, studio_format as wire, studio_mesh

DEFAULT_CAMERA = dict(x=-8.1, y=-6.15, z=5.55, yaw=.65, pitch=-.42, roll=0, fov=.65)
DEFAULT_FILTER = dict(tint=[1, 1, 1], exposure=1, desaturation=0)
PREVIEW_ERRORS = (ValueError, OSError, RuntimeError, KeyError, IndexError, struct.error, OverflowError)


def basis(yaw, pitch):
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    return Vector((sy, -cy, 0)), Vector((-cy*sp, -sy*sp, cp)), Vector((cy*cp, sy*cp, sp))


def make_camera(target, name, c):
    right, up, forward = basis(c["yaw"], c["pitch"])
    # Blender looks down local -Z. Positive roll raises the right edge in world space.
    rot = Matrix((right, up, -forward)).transposed() @ Matrix.Rotation(c["roll"], 3, "Z")
    data = bpy.data.cameras.new(name)
    data.sensor_fit = "VERTICAL"
    data.lens = data.sensor_height / (2 * math.tan(c["fov"]/2))
    data.clip_start, data.clip_end = .01, 30000
    obj = bpy.data.objects.new(name, data)
    obj["trp3_name"], obj["trp3_label"] = name, obj.name
    target.collection.objects.link(obj)
    obj.rotation_euler = rot.to_euler()
    obj.location = [c[k] for k in "xyz"]
    return obj


def camera_data(target, obj, depsgraph):
    obj = obj.evaluated_get(depsgraph)
    data = obj.data
    wire.require(data.type == "PERSP" and not (data.shift_x or data.shift_y),
                 f"{obj.name} 仅支持无偏移的透视机位")
    frame = data.view_frame(scene=target)
    fov = 2 * math.atan(abs(frame[0].y / frame[0].z))
    matrix = obj.matrix_world
    orient = matrix.to_quaternion()
    forward = orient @ Vector((0, 0, -1))
    right = orient @ Vector((1, 0, 0))
    yaw = math.atan2(forward.y, forward.x)
    pitch = math.atan2(forward.z, math.hypot(forward.x, forward.y))
    r, u, _ = basis(yaw, pitch)
    roll = math.atan2(right.dot(u), right.dot(r))
    return dict(**scene.studio_xyz(matrix.translation), yaw=yaw, pitch=pitch, roll=roll,
                fov=round(fov, 6))


def load_model(target, m, files):
    src = m["source"]
    file_id = src["id"] if src["kind"] == "fileID" else files.get(str(src["id"]))
    mesh = None
    label = m["name"] or f"{src['kind']} {src['id']}"
    if file_id and preview.enabled():
        cap = int(preview.preferences().texture_cap)
        spec = dict(file=file_id, name=label, baseRot=[0]*3, baseScale=1)
        try:
            mesh = preview.load_mesh(f"TRP3 · {file_id} · {cap}", spec, cap)
        except PREVIEW_ERRORS:
            pass  # Keep the source and transform editable even without this client file.
    obj = bpy.data.objects.new(label, mesh)
    target.collection.objects.link(obj)
    if mesh is None:
        obj.empty_display_type = "CUBE"
        obj.empty_display_size = .5
        obj.show_name = True
    obj.location = [m["position"][k] for k in "xyz"]
    obj.rotation_euler = [m["rotation"][k] for k in "xyz"]
    obj.scale = (m["scale"],)*3
    obj["trp3_kind"], obj["trp3_id"] = src["kind"], src["id"]
    obj["trp3_name"], obj["trp3_label"] = m["name"], obj.name
    obj["trp3_equipment"] = wire.compact(m["equipment"])
    obj["trp3_animation"], obj["trp3_pose"] = m["animation"], float(m["poseTime"])
    if file_id and src["kind"] == "creatureDisplayID":
        obj["trp3_preview"] = file_id
    return obj


def set_background(target):
    file_id = target.whp.studio_background
    image = preview.blp_image(file_id, int(preview.preferences().texture_cap)) if file_id else None
    for obj in target.objects:
        if obj.type != "CAMERA":
            continue
        data = obj.data
        for old in list(data.background_images):
            if old.image and old.image.get("trp3_background"):
                data.background_images.remove(old)
        if image:
            image["trp3_background"] = file_id
            data.show_background_images = True
            layer = data.background_images.new()
            layer.image = image
            layer.alpha = 1
            layer.frame_method = "STRETCH"
            layer.display_depth = "BACK"


def open_scene(context, payload):
    d, old = payload["scene"], context.window.scene
    new = bpy.data.scenes.new("摄影 · " + d["title"])
    missing, background_missing = 0, False
    try:
        new.whp.studio_title = d["title"]
        new.whp.studio_background = d["background"]["fileID"]
        new.whp.studio_color = d["background"]["color"]
        new["trp3_filter"] = wire.compact(d["filter"])
        new.render.resolution_x, new.render.resolution_y = d["width"], d["height"]
        new.render.resolution_percentage = 100
        new.camera = make_camera(new, "主摄像机", d["camera"])
        for row in payload["cameras"]:
            make_camera(new, row["name"], row["camera"])
        for m in d["models"]:
            obj = load_model(new, m, payload["previewFiles"])
            missing += int(obj.data is None)
        missing_textures = studio_mesh.restore(new, d.get("geometry"))
        if new.whp.studio_background:
            background_missing = True
            if preview.enabled():
                try:
                    set_background(new)
                    background_missing = False
                except PREVIEW_ERRORS:
                    pass
        context.window.scene = new
        scene.activate(context, new.camera)
        preview.show_textures(context)
        if context.area and context.area.type == "VIEW_3D":
            context.space_data.region_3d.view_perspective = "CAMERA"
    except Exception:
        context.window.scene = old
        for obj in list(new.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.scenes.remove(new)
        raise
    return missing, background_missing, missing_textures


def dimensions(target):
    r = target.render
    wire.require(abs(r.pixel_aspect_x-r.pixel_aspect_y) < 1e-5, "请使用方形像素")
    w, h = r.resolution_x, r.resolution_y
    factor = max(240/w, 180/h, min(r.resolution_percentage / 100, 1600/w, 1000/h))
    return round(w*factor), round(h*factor)


def placements(target, depsgraph):
    # Keep hidden-in-viewport ceilings. The render flag controls inclusion.
    for obj in target.objects:
        if not obj.hide_render and obj.type in ("MESH", "EMPTY"):
            yield obj, obj.evaluated_get(depsgraph).matrix_world.copy()
    for inst in depsgraph.object_instances:
        if inst.is_instance and inst.parent and not inst.parent.original.hide_render:
            obj = inst.object.original
            if obj.type in ("MESH", "EMPTY") and not obj.hide_render:
                yield obj, inst.matrix_world.copy()


def model_source(obj):
    if "trp3_id" in obj:
        return dict(kind=obj["trp3_kind"], id=obj["trp3_id"])
    for data in (obj, obj.data):
        if data is None:
            continue
        for key in ("whp_client", "FileDataID", "fileDataID", "ModelFileDataID"):
            if data.get(key):
                return dict(kind="fileID", id=wire.number(data[key], 1, wire.MAX_ID, "模型文件", True))
        if data.get("creatureDisplayID"):
            return dict(kind="creatureDisplayID", id=data["creatureDisplayID"])
    return None


def snapshot(context, stats=None):
    context.view_layer.update()
    target = context.scene
    depsgraph = context.evaluated_depsgraph_get()
    w, h = dimensions(target)
    main = target.camera
    models, cameras, files = [], [], {}
    environment = studio_mesh.Environment(context)
    for obj in target.objects:
        if obj.type == "CAMERA" and obj != main:
            label = obj["trp3_name"] if obj.get("trp3_label") == obj.name else obj.name
            cameras.append(dict(name=label, camera=camera_data(target, obj, depsgraph)))
    # Snapshot evaluated instance matrices before temporary modifiers change the dependency graph.
    for obj, matrix in list(placements(target, depsgraph)):
        label = obj["trp3_name"] if obj.get("trp3_label") == obj.name else obj.name
        mesh = obj.data if obj.type == "MESH" else None
        source = model_source(obj)
        role = "floor" if "whp_room" in obj else obj.get("whp_fixture", "")
        if role and not source:
            continue  # An approximate room guide has no native geometry.
        decor = plan.catalog(target.whp.previous)[obj["whp_decor"]] if "whp_decor" in obj else None
        static = role or obj.get("trp3_static") or (mesh and (mesh.get("whp_wmo") or
                    ("trp3_static_file" in mesh and not source)))
        if static or (decor and decor["modelType"] != 1) or (not source and not decor and mesh):
            if target.whp.studio_geometry:
                file_id = mesh.get("trp3_static_file", 0) if mesh else 0
                if source and source["kind"] == "fileID":
                    file_id = source["id"]
                wire.require(not decor or (mesh and mesh.get("whp_client")), f"{obj.name} 请先加载客户端模型")
                environment.add(obj, matrix, file_id, role)
            continue
        if not source and not decor:
            continue
        if not decor and mesh and mesh.get("whp_client") and "whp_base_rotation" in mesh:
            angles = Euler(tuple(math.radians(v) for v in mesh["whp_base_rotation"]), "XYZ")
            matrix = matrix @ angles.to_matrix().to_4x4() @ Matrix.Scale(mesh["whp_base_scale"], 4)
        tr = scene.transform(obj, matrix)
        index = len(models)+1
        if decor:
            wire.require(not obj.data or obj.data.get("whp_client", decor["file"]) == decor["file"],
                         "请先更新家宅模型版本")
            models.append(scene.studio_piece(decor, index, matrix.translation,
                                             matrix.to_quaternion().to_matrix(), tr["scale"]))
            continue
        if source["kind"] == "creatureDisplayID" and obj.get("trp3_preview"):
            files[str(source["id"])] = obj["trp3_preview"]
        models.append(dict(id=f"model_{index}", name=label, source=source,
                           position=scene.studio_xyz(matrix.translation),
                           rotation=scene.studio_xyz(matrix.to_euler("XYZ")), scale=tr["scale"],
                           animation=obj.get("trp3_animation", 0), poseTime=obj.get("trp3_pose", 0),
                           equipment=json.loads(obj.get("trp3_equipment", "[]"))))
    wire.require(models or main or environment.instances, "请添加魔兽模型、布景网格或设置主摄像机")
    doc = dict(schema=1, title=target.whp.studio_title, width=w, height=h, models=models,
               camera=camera_data(target, main, depsgraph) if main else DEFAULT_CAMERA,
               background=dict(color=list(target.whp.studio_color), fileID=target.whp.studio_background),
               filter=json.loads(target.get("trp3_filter", wire.compact(DEFAULT_FILTER))))
    environment.finish(doc)
    if stats is not None:
        stats.update(models=len(models), meshes=len(environment.instances), faces=environment.placed,
                     reduced=environment.reduced)
    version = wire.GEOMETRY_FORMAT if environment.instances else wire.FORMAT
    return wire.encode(dict(format=version, scene=doc, cameras=cameras, previewFiles=files))
