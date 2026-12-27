"""Offline pictures of the design, with a second, flat pass for click selection."""
import base64
from contextlib import contextmanager
import math
from pathlib import Path
import tempfile

import bpy
from mathutils import Matrix, Vector

from . import scene


def orientation(direction):
    return Vector(direction).to_track_quat("Z", "Y").to_matrix().transposed().to_4x4()


def extents(objects):
    corners = [o.matrix_world @ Vector(v) for o in objects for v in o.bound_box]
    a, b = (Vector(f(axis) for axis in zip(*corners)) for f in (min, max))
    return (a + b) * .5, b - a


@contextmanager
def stage():
    """Use only fresh objects in a transient scene, keeping the active render slot intact."""
    render = bpy.data.images.get("Render Result")
    slots = render.render_slots if render else None
    old = slots.active_index if slots else None
    scratch = bpy.data.scenes.new("WHP · 复刻图")
    camera = bpy.data.cameras.new("WHP · 正交")
    try:
        if slots:
            index = next((i for i, slot in enumerate(slots) if slot.name == "WHP · 复刻图"), len(slots))
            if index == len(slots):
                slots.new(name="WHP · 复刻图")
            slots.active_index = index
        scratch.render.engine = "BLENDER_WORKBENCH"
        scratch.render.resolution_percentage = 100
        scratch.render.dither_intensity = 0
        scratch.render.film_transparent = True
        scratch.render.image_settings.color_mode = "RGBA"
        scratch.render.image_settings.color_depth = "8"
        scratch.camera = bpy.data.objects.new("WHP", camera)
        scratch.collection.objects.link(scratch.camera)
        camera.type = "ORTHO"
        camera.clip_end = 100000
        yield scratch
    finally:
        for obj in list(scratch.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.scenes.remove(scratch)
        bpy.data.cameras.remove(camera)
        if slots:
            slots.active_index = old


def populate(s, pairs):
    for o in list(s.objects):
        if o != s.camera:
            bpy.data.objects.remove(o, do_unlink=True)
    result = []
    for number, source, matrix in pairs:
        obj = bpy.data.objects.new("WHP", source.data)
        s.collection.objects.link(obj)
        obj.matrix_world = matrix
        # Three 5-bit channels, leaving headroom for rounding on GPU readback.
        obj.color = [((number >> shift) & 31) * 8 / 255 for shift in (0, 5, 10)] + [1]
        result.append(obj)
    return result


def picture(s, folder, w, h, mask=False, atlas=False):
    sh = s.display.shading
    sh.light = "FLAT" if mask else "STUDIO"
    sh.color_type = "OBJECT" if mask else "TEXTURE"
    if not mask:
        sh.studio_light = "paint.sl"
    sh.show_object_outline = False
    sh.show_cavity = not mask
    sh.show_shadows = not mask and not atlas
    s.view_settings.view_transform = "Raw" if mask else "Standard"
    s.view_settings.exposure = 0 if mask else .42
    s.display.render_aa = "OFF" if mask else "8"
    s.render.resolution_x, s.render.resolution_y = w, h
    ext = "png" if mask else "webp"
    s.render.image_settings.file_format = ext.upper()
    s.render.image_settings.color_mode = "RGBA"
    s.render.image_settings.quality = 91
    path = Path(folder) / ("preview." + ext)
    s.render.filepath = str(path)
    if "FINISHED" not in bpy.ops.render.render(scene=s.name, write_still=True):
        raise RuntimeError("复刻图渲染已取消")
    return "data:image/" + ext + ";base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def pictures(source):
    pieces = scene.ordered(source)
    if not pieces:
        return {}
    rooms = scene.room_list(source)
    grouped = {room: [] for room in rooms}
    meshes = {}
    for i, obj in enumerate(pieces, 1):
        grouped[obj.parent].append((i, obj, obj.parent.matrix_world.inverted() @ obj.matrix_world))
        meshes.setdefault(obj.data, obj)
    art = dict(rooms={}, sheets=[], thumbs=[], slots=[])
    with tempfile.TemporaryDirectory(prefix="whp-") as folder, stage() as s:
        # Orthographic contact sheets cost one render per batch, not per instance.
        rotation = orientation((3, -1.68, 2))
        unique = list(meshes.values())
        index = {obj.data: n for n, obj in enumerate(unique)}
        art["slots"] = [index[obj.data] for obj in pieces]
        for first in range(0, len(unique), 64):
            block = unique[first:first+64]
            cols = math.ceil(math.sqrt(len(block)))
            rows = math.ceil(len(block) / cols)
            size = 320 if len(unique) <= 64 else 192 if len(unique) <= 256 else 128
            objects = populate(s, [(0, obj, rotation) for obj in block])
            for i, o in enumerate(objects):
                center, span = extents([o])
                factor = .89 / max(span.x, span.y, .0001)
                target = Vector((i % cols + .5, rows - i // cols - .5, 0))
                o.matrix_world = Matrix.Translation(target - center * factor) @ Matrix.Scale(factor, 4) @ rotation
                art["thumbs"].append([len(art["sheets"]), i % cols, i // cols])
            s.camera.location = (cols/2, rows/2, 1000)
            s.camera.data.ortho_scale = max(cols, rows)
            art["sheets"].append(dict(cols=cols, rows=rows,
                                      src=picture(s, folder, cols*size, rows*size, atlas=True)))
        for idx, room in enumerate(rooms):
            if not grouped[room]:
                continue
            rotation = orientation((10, -25, 17))
            pairs = [(0, room, rotation)] + [(i, obj, rotation @ m) for i, obj, m in grouped[room]]
            for part in room.children:
                role = part.get("whp_fixture")
                if role and role != "ceiling" and (role=="stairs" or part.location.y>=0 and part.location.x<=0):
                    pairs.append((0,part,rotation @ part.matrix_local))
            objects = populate(s, pairs)
            center, span = extents(objects)
            s.camera.location = center + Vector((0, 0, span.z / 2 + 10))
            s.camera.data.ortho_scale = max(span.x, span.y * 1.4) * 1.09
            w, h = (1400, 1000) if len(rooms) <= 8 else (980, 700)
            art["rooms"][idx] = dict(src=picture(s, folder, w, h), mask=picture(s, folder, w, h, mask=True))
    return art
