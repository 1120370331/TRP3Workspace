"""Read-only local CASC viewer for the static display data referenced by HouseDecor."""
import ctypes as c
from pathlib import Path
import struct
import numpy as np


class Storage:
    def __init__(self, root):
        root = Path(root).resolve()
        if root.name.lower() == "_retail_":
            root = root.parent
        if not (root / "Data").is_dir() or not (root / ".build.info").is_file():
            raise ValueError("请指定包含 Data 和 .build.info 的魔兽世界安装目录")
        self.dll = lib = c.WinDLL(str(Path(__file__).with_name("CascLib.dll")), use_last_error=True)
        h, u, ptr = c.c_void_p, c.c_uint32, c.POINTER
        lib.CascOpenStorage.argtypes = [c.c_wchar_p, u, ptr(h)]
        lib.CascOpenFile.argtypes = [h, h, u, u, ptr(h)]
        lib.CascGetFileSize64.argtypes = [h, ptr(c.c_uint64)]
        lib.CascReadFile.argtypes = [h, h, u, ptr(u)]
        lib.CascCloseFile.argtypes = [h]
        lib.CascCloseStorage.argtypes = [h]
        for fn in (lib.CascOpenStorage, lib.CascOpenFile, lib.CascGetFileSize64,
                   lib.CascReadFile, lib.CascCloseFile, lib.CascCloseStorage):
            fn.restype = c.c_bool
        self.handle = h()
        if not lib.CascOpenStorage(str(root) + "*wow", 0x42, c.byref(self.handle)):
            raise OSError(f"无法打开正式服本地数据，CASC 错误 {c.get_last_error()}")

    def close(self):
        if self.handle:
            self.dll.CascCloseStorage(self.handle)
            self.handle = None

    def read(self, key):
        lib, f = self.dll, c.c_void_p()
        if not self.handle or not 0 < key <= 0xffffffff or not lib.CascOpenFile(self.handle, int(key), 0, 3, c.byref(f)):
            raise OSError(f"本机缺少文件 {key}")
        try:
            size, got = c.c_uint64(), c.c_uint32()
            if not lib.CascGetFileSize64(f, c.byref(size)) or not 0 < size.value <= 128 * 1024**2:
                raise OSError(f"文件 {key} 大小异常")
            buf = c.create_string_buffer(size.value)
            if not lib.CascReadFile(f, buf, size.value, c.byref(got)) or got.value != size.value:
                raise OSError(f"文件 {key} 读取失败")
            return buf.raw
        finally:
            lib.CascCloseFile(f)


def chunks(raw, pos=0):
    data = memoryview(raw)
    while pos + 8 <= len(data):
        tag, size = struct.unpack_from("<4sI", data, pos)
        pos += 8
        if pos + size > len(data):
            raise ValueError("模型数据截断")
        yield tag, data[pos:pos+size]
        pos += size


def u32(data, offset=0):
    return struct.unpack_from("<I", data, offset)[0]


def array(data, offset, dtype, stride=1):
    count, start = struct.unpack_from("<II", data, offset)
    return np.frombuffer(data, dtype, count*stride, start).reshape(count, stride)


def m2(parts, read):
    md = parts[b"MD21"]
    if md[:4] != b"MD20":
        raise ValueError("不支持的 M2 版本")
    skin = read(u32(parts[b"SFID"]))
    if skin[:4] != b"SKIN":
        raise ValueError("缺少首级 SKIN")
    vertex = array(md, 60, "<f4", 12)
    materials = array(md, 112, "<u2", 2)
    lookup = array(md, 128, "<u2").ravel()
    textures = np.frombuffer(parts.get(b"TXID", b""), "<u4")
    remap = array(skin, 4, "<u2").ravel()
    indices = array(skin, 12, "<u2").ravel()
    sections = array(skin, 28, "<u2", 24)
    batches = array(skin, 36, "<u2", 12)
    v = vertex[remap]
    draws = {}
    for batch in batches:
        section, material, n, base = map(int, batch[[2, 5, 7, 8]])
        blend = int(materials[material, 1])
        tex = int(textures[lookup[base]]) if n and base < len(lookup) and lookup[base] < len(textures) else 0
        # Overlay passes reference the same triangles as the base layer.
        if section not in draws or blend < draws[section][1]:
            draws[section] = (tex, blend)
    # Light shafts / glow billboards become solid sheets in Blender's solid view.
    # Suppress additive overlays when the model has a non-additive body.
    has_body = any(b < 3 for _, b in draws.values())
    for index, block in enumerate(sections):
        high, start, length = map(int, block[[1, 4, 5]])
        start |= high << 16
        faces = indices[start:start+length].reshape(-1, 3)
        if len(faces) and index in draws and (not has_body or draws[index][1] < 3):
            yield v[:, :3], v[:, 8:10], faces, draws[index], v[:, 5:8]


def wmo(parts, read):
    materials = np.frombuffer(parts[b"TMOM"], "<u4").reshape(-1, 16)
    groups = np.frombuffer(parts[b"DIFG"], "<u4")[:u32(parts[b"DHOM"], 4)]
    for group in groups:
        if not group:
            continue
        raw = dict(chunks(read(int(group))))[b"PGOM"]
        blocks = {}
        for key, data in chunks(raw, 68):
            blocks.setdefault(key, data)
        if not blocks.get(b"ABOM"):
            continue
        v = np.frombuffer(blocks[b"TVOM"], "<f4").reshape(-1, 3)
        uv = np.frombuffer(blocks[b"VTOM"], "<f4").reshape(-1, 2)
        normals = np.frombuffer(blocks[b"RNOM"], "<f4").reshape(-1, 3)
        indices = np.frombuffer(blocks[b"IVOM"], "<u2")
        for alt, start, length, flags, index in struct.iter_unpack("<10xHIH4xBB", blocks[b"ABOM"]):
            mat = materials[alt if flags & 2 else index]
            tex = int(mat[3] or mat[6])
            if length:
                yield v, uv, indices[start:start+length].reshape(-1, 3), (tex, int(mat[2])), normals


def geometry(file_id, read):
    raw = read(file_id)
    parts = dict(chunks(raw))
    provider = m2 if b"MD21" in parts else wmo
    verts, uvs, normals, triangles, slots, surfaces = [], [], [], [], [], []
    offset = 0
    for v, uv, faces, surface, ns in provider(parts, read):
        # Compact each section to the subset actually referenced by its render batches.
        used, remap = np.unique(faces.ravel(), return_inverse=True)
        verts.append(v[used])
        normals.append(ns[used])
        uvs.append(uv[used])
        triangles.append(remap.reshape(-1, 3) + offset)
        if surface not in surfaces:
            surfaces.append(surface)
        slots.extend([surfaces.index(surface)] * len(faces))
        offset += len(used)
    if not triangles:
        raise ValueError(f"模型 {file_id} 没有可显示的三角面")
    vertices, texcoords, normal = map(np.concatenate, (verts, uvs, normals))
    if not all(np.isfinite(a).all() for a in (vertices, texcoords, normal)):
        raise ValueError("顶点数据无效")
    texcoords[:, 1] = 1 - texcoords[:, 1]
    return vertices, texcoords, normal, np.concatenate(triangles), slots, surfaces


def decode_blp(data, cap=1024):
    """BLP2 diffuse maps. Decode DXT1, DXT3 and DXT5 directly into RGBA rows."""
    magic, codec, depth, alpha, _, w, h = struct.unpack_from("<4s4x4BII", data)
    if magic != b"BLP2" or not 0 < w <= 16384 or not 0 < h <= 16384:
        raise ValueError("不支持的 BLP")
    level = 0
    while max(w, h) > cap and level < 15 and u32(data, 24 + level*4):
        level += 1
        w, h = max(1, w//2), max(1, h//2)
    if w*h > 4096**2:
        raise ValueError("纹理过大")
    start, length = u32(data, 20 + level*4), u32(data, 84 + level*4)
    buf = memoryview(data)[start:start+length]
    if codec == 3:
        return np.frombuffer(buf, "u1", w*h*4).reshape(h, w, 4)[:, :, [2, 1, 0, 3]]
    if codec == 1:
        table = np.frombuffer(data, "u1", 1024, 148).reshape(256, 4)
        rgba = table[np.frombuffer(buf, "u1", w*h)][:, [2, 1, 0, 3]]
        rgba[:, 3] = 255
        if depth in (1, 4, 8):
            x = np.arange(w*h) * depth
            rgba[:, 3] = (np.frombuffer(buf[w*h:], "u1")[x//8] >> (x%8) & ((1<<depth)-1)) * (255//((1<<depth)-1))
        return rgba.reshape(h, w, 4)
    if codec != 2 or alpha not in (0, 1, 7):
        raise ValueError("未知 BLP 压缩")
    nx, ny = (w+3)//4, (h+3)//4
    n = nx*ny
    stride = 8 if alpha == 0 else 16
    blocks = np.frombuffer(buf, "u1", n*stride).reshape(n, stride)
    colors = blocks[:, -8:-4].copy().view("<u2").astype(np.int32)
    lut = np.empty((n, 4, 4), dtype=np.int32)
    lut[:, :2, 0] = (colors >> 11)*255//31
    lut[:, :2, 1] = ((colors >> 5) & 63)*255//63
    lut[:, :2, 2] = (colors & 31)*255//31
    lut[:, :2, 3] = 255
    lut[:, 2] = (2*lut[:, 0]+lut[:, 1])//3
    lut[:, 3] = (lut[:, 0]+2*lut[:, 1])//3
    if alpha == 0:
        mask = colors[:, 0] <= colors[:, 1]
        lut[mask, 2] = (lut[mask, 0]+lut[mask, 1])//2
        lut[mask, 3] = (0, 0, 0, 0 if depth else 255)
    codes = blocks[:, -4:].copy().view("<u4")
    indexes = (codes >> (np.arange(16, dtype=np.uint32)*2)) & 3
    rgba = lut[np.arange(n)[:, None], indexes].astype("u1")
    if alpha == 1:
        bits = blocks[:, :8].copy().view("<u8")
        rgba[:, :, 3] = ((bits >> (np.arange(16, dtype=np.uint64)*4)) & 15) * 17
    if alpha == 7:
        a, b = blocks[:, 0].astype(np.int32), blocks[:, 1].astype(np.int32)
        alphas = np.empty((n, 8), np.int32)
        alphas[:, 0], alphas[:, 1] = a, b
        for i in range(1, 7):
            low = ((5-i)*a+i*b)//5 if i < 5 else (0 if i == 5 else 255)
            alphas[:, i+1] = np.where(a > b, ((7-i)*a+i*b)//7, low)
        bits = blocks[:, :8].copy().view("<u8") >> 16
        indexes = (bits >> (np.arange(16, dtype=np.uint64)*3)) & 7
        rgba[:, :, 3] = alphas[np.arange(n)[:, None], indexes]
    return rgba.reshape(ny, nx, 4, 4, 4).transpose(0, 2, 1, 3, 4).reshape(ny*4, nx*4, 4)[:h, :w]
