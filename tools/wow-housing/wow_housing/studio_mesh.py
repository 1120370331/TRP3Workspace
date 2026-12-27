"""Static set geometry. Native actors stay separate from the textured environment."""
from contextlib import contextmanager
import struct

import bmesh
import bpy
from mathutils import Matrix

from . import preview, studio_format as wire

# Room meshes have many decorative bevels, and are repeated throughout a house.
ROOM_FACES = {"floor": 24, "wall": 100, "ceiling": 160, "door": 60, "pier": 26, "stairs": 300}


@contextmanager
def reduced(context, mesh, limit):
    if len(mesh.loop_triangles) <= limit:
        yield mesh
        return
    # Use a disposable copy, including for fixtures hidden in the working viewport.
    data = bpy.data.meshes.new("TRP3 · 临时简化")
    obj = bpy.data.objects.new(data.name, data)
    try:
        bm = bmesh.new()
        try:
            bm.from_mesh(mesh)
            bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.00001)
            bm.to_mesh(data)
        finally:
            bm.free()
        context.scene.collection.objects.link(obj)
        modifier = obj.modifiers.new("TRP3", "DECIMATE")
        modifier.ratio = min(1, limit / max(1, len(data.loop_triangles)))
        modifier.use_collapse_triangulate = True
        simplified = obj.evaluated_get(context.evaluated_depsgraph_get()).data
        wire.require(len(simplified.loop_triangles), f"{mesh.name} 无法自动简化，请手动减面")
        yield simplified
    finally:
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.meshes.remove(data)


def material_code(mat, override):
    if override:
        return wire.number(override, 1, wire.MAX_ID, "贴图 ID", True)
    if mat:
        for key in ("whp_blp", "FileDataID", "fileDataID"):
            if mat.get(key):
                return wire.number(mat[key], 1, wire.MAX_ID, "贴图 ID", True)
        if mat.use_nodes:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    for key in ("whp_blp", "FileDataID", "fileDataID"):
                        if node.image.get(key):
                            return wire.number(node.image[key], 1, wire.MAX_ID, "贴图 ID", True)
    color = mat.diffuse_color if mat else (.52, .52, .52)
    rgb = [round(255*min(1, max(0, v))**(1/2.2)) for v in color[:3]]
    return -1 - ((rgb[0] << 16) + (rgb[1] << 8) + rgb[2])


def pack_faces(mesh, materials):
    uv = mesh.uv_layers.active
    result = []
    for tri in mesh.loop_triangles:
        if tri.area < 1e-10:
            continue
        code = materials[min(tri.material_index, len(materials)-1)]
        row = [code]
        for index, loop in zip(tri.vertices, tri.loops):
            p = mesh.vertices[index].co
            if uv:
                u, v = uv.data[loop].uv
            else:
                axis = max(range(3), key=lambda k: abs(tri.normal[k]))
                u, v = p[(axis+1) % 3], p[(axis+2) % 3]
            row.extend(round(x*1000) for x in p)
            row.extend((round(u*1024), round((1-v)*1024)) if code > 0 else (0, 0))
        result.append(",".join(map(str, row)))
    wire.require(result, f"{mesh.name} 没有可绘制的面")
    return ";".join(result)


class Environment:
    def __init__(self, context):
        self.context = context
        self.meshes = []
        self.instances = []
        self.index = {}
        self.reduced = 0
        self.total = 0
        self.placed = 0

    def add(self, obj, matrix, file_id, role):
        wire.require(obj.type == "MESH", f"{obj.name} 需要实际网格，请启用本机魔兽模型")
        limit = ROOM_FACES.get(role, self.context.scene.whp.studio_faces)
        override = obj.get("trp3_texture", 0)
        materials = tuple(material_code(slot.material, override) for slot in obj.material_slots) or (material_code(None, override),)
        key = (obj if obj.modifiers or obj.data.shape_keys else obj.data, materials, file_id, limit)
        if key not in self.index:
            # Evaluated meshes can expire when adding the temporary decimation object.
            evaluated = obj.evaluated_get(self.context.evaluated_depsgraph_get())
            mesh = evaluated.to_mesh()
            try:
                original = len(mesh.loop_triangles)
                if not original:
                    return
                if original > limit:
                    copy = mesh.copy()
                else:
                    text = pack_faces(mesh, materials)
            finally:
                evaluated.to_mesh_clear()
            if original > limit:
                try:
                    with reduced(self.context, copy, limit) as small:
                        text = pack_faces(small, materials)
                finally:
                    bpy.data.meshes.remove(copy)
                self.reduced += 1
            self.total += text.count(";")+1
            wire.require(self.total <= 6000 and len(self.meshes) < 256,
                         "不同网格超过 256 种或 6000 面，请降低面数或分场景导出")
            self.meshes.append(dict(fileID=file_id, triangles=text))
            self.index[key] = len(self.meshes)
        index = self.index[key]
        self.placed += self.meshes[index-1]["triangles"].count(";")+1
        wire.require(self.placed <= 12000 and len(self.instances) < 512, "布景超过 512 个实例或 12000 面")
        name = obj["trp3_name"] if obj.get("trp3_label") == obj.name else obj.name
        self.instances.append(dict(mesh=index, name=name,
                                   matrix=[round(n, 7) for row in list(matrix)[:3] for n in row]))

    def finish(self, doc):
        if self.instances:
            doc["geometry"] = dict(meshes=self.meshes, instances=self.instances)


def unpack_material(code, missing):
    if code > 0 and preview.enabled() and code not in missing:
        try:
            return preview.material(code, 0, int(preview.preferences().texture_cap))
        except (ValueError, OSError, RuntimeError, KeyError, IndexError, struct.error, OverflowError):
            missing.add(code)
    mat = bpy.data.materials.new(f"TRP3 · {code}")
    if code > 0:
        mat["whp_blp"] = code
        missing.add(code)
    else:
        rgb = -1-code
        mat.diffuse_color = [(((rgb >> bit) & 255)/255)**2.2 for bit in (16, 8, 0)] + [1]
    return mat


def restore(target, geometry):
    if not geometry:
        return 0
    meshes, materials, missing = [], {}, set()
    for record in geometry["meshes"]:
        vertices, faces, uvs, indices, slots = [], [], [], [], {}
        for row in wire.triangles(record["triangles"]):
            code = row[0]
            if code not in materials:
                materials[code] = unpack_material(code, missing)
            indices.append(slots.setdefault(code, len(slots)))
            start = len(vertices)
            faces.append((start, start+1, start+2))
            for i in (1, 6, 11):
                vertices.append(tuple(n/1000 for n in row[i:i+3]))
                uvs.append((row[i+3]/1024, 1-row[i+4]/1024))
        mesh = bpy.data.meshes.new("TRP3 · 布景网格")
        mesh.from_pydata(vertices, [], faces)
        for code in slots:
            mesh.materials.append(materials[code])
        mesh.polygons.foreach_set("material_index", indices)
        layer = mesh.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", [x for uv in uvs for x in uv])
        mesh["trp3_static_file"] = record["fileID"]
        target.whp.studio_faces = max(target.whp.studio_faces, len(faces))
        mesh.update()
        meshes.append(mesh)
    for instance in geometry["instances"]:
        mesh = meshes[instance["mesh"]-1]
        obj = bpy.data.objects.new(instance["name"], mesh)
        obj["trp3_name"], obj["trp3_label"] = instance["name"], obj.name
        target.collection.objects.link(obj)
        a = instance["matrix"]
        world = Matrix((a[:4], a[4:8], a[8:12], (0, 0, 0, 1)))
        # Parenting can introduce shear. Bake the world matrix if Blender cannot
        # express the matrix as a stand-alone object's location/rotation/scale.
        pos, rot, scale = world.decompose()
        basis = Matrix.LocRotScale(pos, rot, scale)
        if max(abs(a-b) for r,t in zip(world,basis) for a,b in zip(r,t)) > 1e-5:
            obj.data = mesh.copy()
            obj.data.transform(world)
        else:
            obj.matrix_world = world
    return len(missing)
