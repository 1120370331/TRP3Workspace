"""Local client display only. Portable plans contain IDs and transforms, never binary assets."""
import math
from pathlib import Path
import struct
import bpy
import numpy as np
from mathutils import Euler
from . import client, plan

_storage = None
_root = None


def detect_root():
    for path in (r"D:\Game Center\Blizzard\World of Warcraft", r"C:\Program Files (x86)\World of Warcraft",
                 r"D:\World of Warcraft", r"C:\Program Files\World of Warcraft"):
        if (Path(path) / ".build.info").is_file():
            return path
    return ""


def preferences():
    addon = bpy.context.preferences.addons.get(__package__)
    return addon.preferences if addon else None


def enabled():
    settings = preferences()
    return settings is not None and settings.local_models


def close():
    global _storage, _root
    if _storage:
        _storage.close()
    _storage, _root = None, None


def storage():
    global _storage, _root
    root = preferences().game_dir
    if not root:
        raise ValueError("请指定魔兽正式服安装目录")
    if _storage is None or root != _root:
        close()
        _storage = client.Storage(root)
        _root = root
    return _storage


def blp_image(tex, cap, blend=False):
    image_name = f"WHP · {tex} · {cap}" + ("" if blend else " · opaque")
    image = bpy.data.images.get(image_name)
    if image is None:
        rgba = client.decode_blp(storage().read(tex), cap)
        # Workbench always displays image alpha. For opaque batches (notably
        # native stone floors), that channel is a material mask, not coverage.
        if not blend:
            rgba = rgba.copy()
            rgba[:, :, 3] = 255
        height, width = rgba.shape[:2]
        image = bpy.data.images.new(image_name, width, height, alpha=True)
        image["whp_blp"] = tex
        image.colorspace_settings.name = "sRGB"
        image.pixels.foreach_set((rgba[::-1].astype(np.float32) / 255).ravel())
        image.update()
        image.pack()
    return image


def material(tex, blend, cap):
    name = f"WHP · BLP {tex} · {cap} · {blend}"
    mat = bpy.data.materials.get(name)
    if mat and mat.get("whp_blp") == tex:
        return mat
    if not tex:  # Dynamic creature skins are supplied by the game at runtime.
        return None
    image = blp_image(tex, cap, blend)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    tex_node = nodes.new("ShaderNodeTexImage")
    tex_node.image = image
    tex_node.location = (-430, 280)
    nodes.active = tex_node
    links = mat.node_tree.links
    links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = .84
    if blend:
        links.new(tex_node.outputs["Alpha"], bsdf.inputs["Alpha"])
        if blend in (3, 4):
            links.new(tex_node.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = .65
    mat["whp_blp"] = tex
    return mat


def mesh(scene, key):
    d = plan.catalog(scene.whp.previous)[key]
    file_id = d["file"]
    cap = int(preferences().texture_cap)
    name = f"WHP · {key} · {file_id} · {cap}"
    return load_mesh(name, d, cap)


def fitting(part):
    """Only use an option and surface from the bundled RoomComponent snapshot."""
    file_id = part["file"]
    cap = int(preferences().texture_cap)
    angle = part["yaw"] if part["role"] == "floor" else 0
    name = f"WHP · Room · {file_id} · {cap} · {angle}"
    surface = {}
    if part["role"] == "floor":
        surface[7535059] = plan.KITS["surfaces"]["3"][1]  # 石板
    elif part["role"] in ("wall", "stairs"):
        surface[5932819] = plan.KITS["surfaces"]["24"][1]  # 粗犷岩石
    elif part["role"] == "ceiling":
        surface[6007809] = plan.KITS["surfaces"]["61"][1]  # 贝拉梅斯木板
    return load_mesh(name, dict(file=file_id, name="房间组件", baseRot=[0,0,angle], baseScale=1), cap, surface)


def load_mesh(name, d, cap, surface=None):
    file_id = d["file"]
    cached = bpy.data.meshes.get(name)
    if cached and cached.get("whp_client") == file_id:
        return cached
    try:
        archive = storage()
        raw = archive.read(file_id)
        verts, uv, normals, triangles, slots, surfaces = client.geometry(
            file_id, lambda key: raw if key == file_id else archive.read(key))
        mats = [material((surface or {}).get(tex,tex), blend, cap) for tex, blend in surfaces]
    except (KeyError, IndexError, struct.error, ValueError, OSError) as exc:
        raise ValueError(f"{d['name']} · 文件 {file_id} 无法读取客户端模型或贴图。{exc}") from exc
    rot = Euler(tuple(map(math.radians, d["baseRot"])), "XYZ").to_matrix()
    rotation = np.array(rot, dtype=np.float32)
    data = bpy.data.meshes.new(name)
    try:
        data.from_pydata((verts @ rotation.T * d["baseScale"]).tolist(), [], triangles.tolist())
        for mat in mats:
            data.materials.append(mat)
        data.polygons.foreach_set("material_index", slots)
        uv_layer = data.uv_layers.new(name="UVMap")
        uv_layer.data.foreach_set("uv", uv[triangles.ravel()].ravel())
        data.update()
        data.normals_split_custom_set_from_vertices((normals @ rotation.T).tolist())
        data["whp_client"] = file_id
        data["whp_wmo"] = raw[:4] == b"REVM"
        data["whp_base_rotation"] = list(d["baseRot"])
        data["whp_base_scale"] = float(d["baseScale"])
        return data
    except Exception:
        bpy.data.meshes.remove(data)
        raise


def show_textures(context):
    if context.area and context.area.type == "VIEW_3D":
        shading = context.space_data.shading
        if shading.type == "SOLID":
            shading.color_type = "TEXTURE"
