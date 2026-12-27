"""Data-only interchange with the TRP3 ModelScene editor. No Lua evaluation."""
import json
import math
from pathlib import Path
import re
import tempfile

FORMAT = "trp3-studio/1"
GEOMETRY_FORMAT = "trp3-studio/2"
MAX_ID = 2147483647
LIMIT = 1048576
TRANSFER_LIMIT = LIMIT + 131072
ADDON = "TRP3StudioBridge"
TOC = """## Interface: 120105, 120107
## Title: TRP3 Studio Bridge
## Title-zhCN: 摄影工坊 · Blender 文件交换
## Notes: Local scene inbox and outbox for the TRP3 Studio item
## Version: 1.0.0
## SavedVariables: TRP3StudioOutbox

Inbox.lua
"""


def require(ok, label):
    if not ok:
        raise ValueError("摄影工坊 · " + label)


def number(value, low, high, label, integer=False):
    require(type(value) in (float, int) and low <= value <= high and
            (not integer or int(value) == value), f"{label} 需要在 {low} 到 {high} 之间")
    return int(value) if integer else value


def name(value, limit=80):
    require(isinstance(value, str) and len(value.encode()) <= limit and
            not re.search(r"[\x00-\x1f|]", value), f"名称不能含控制符或竖线，最多 {limit} 字节")
    return value


def rows(value, limit):
    # ItemGame's JSON encoder represents an empty Lua table as {}.
    if value == {}:
        return []
    require(isinstance(value, list) and len(value) <= limit, f"需要列表，最多 {limit} 项")
    return value


def vector(value, bound):
    return {k: number(value[k], -bound, bound, k) for k in "xyz"}


def camera(c):
    return dict(**vector(c, 10000), **{k: number(c[k], -math.tau, math.tau, k)
                                      for k in ("yaw", "pitch", "roll")},
                fov=number(c["fov"], .15, 1.8, "垂直视场角（弧度）"))


def model(m):
    source = m["source"]
    require(source["kind"] in ("fileID", "creatureDisplayID"), "模型类型无效")
    equipment = []
    for e in rows(m["equipment"], 19):
        slot = number(e["slot"], 1, 19, "装备槽", True)
        require(all(r["slot"] != slot for r in equipment), "重复装备槽")
        equipment.append(dict(slot=slot, appearanceID=number(e["appearanceID"], 0, MAX_ID, "外观", True),
                              secondaryAppearanceID=number(e.get("secondaryAppearanceID", 0), 0, MAX_ID, "副外观", True),
                              illusionID=number(e.get("illusionID", 0), 0, MAX_ID, "附魔", True)))
    return dict(id=name(m["id"], 40), name=name(m["name"]),
                source=dict(kind=source["kind"], id=number(source["id"], 1, MAX_ID, "模型 ID", True)),
                position=vector(m["position"], 1000), rotation=vector(m["rotation"], math.tau),
                scale=number(m["scale"], .01, 100, "等比缩放"),
                animation=number(m["animation"], 0, 2000, "动画", True),
                poseTime=number(m["poseTime"], 0, 60, "定格时间"), equipment=equipment)


def compact(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"), allow_nan=False)


def triangles(text):
    # Each record stores one material and three local XYZ (mm), UV (1/1024) corners.
    require(isinstance(text, str) and 0 < len(text) <= 640000, "无效的网格数据")
    for row in text.split(";"):
        values = row.split(",")
        require(len(values) == 16 and all(re.fullmatch(r"-?[0-9]{1,10}", x) for x in values),
                "三角面记录损坏")
        face = list(map(int, values))
        number(face[0], -16777216, MAX_ID, "材质", True)
        require(face[0] != 0 and all(abs(n) <= 1000000 for n in face[1:]), "网格坐标或 UV 超界")
        yield face


def geometry(data):
    require(isinstance(data, dict), "布景网格格式无效")
    meshes, instances, sizes = [], [], []
    total = placed = 0
    for mesh in rows(data["meshes"], 256):
        count = sum(1 for _ in triangles(mesh["triangles"]))
        sizes.append(count)
        total += count
        require(total <= 6000, "不同网格合计超过 6000 面，请降低面数或分场景导出")
        meshes.append(dict(fileID=number(mesh["fileID"], 0, MAX_ID, "模型文件", True),
                           triangles=mesh["triangles"]))
    for obj in rows(data["instances"], 512):
        index = number(obj["mesh"], 1, len(meshes), "网格序号", True)
        placed += sizes[index-1]
        require(placed <= 12000, "实例展开后超过 12000 面，请减少重复物体或降低面数")
        matrix = rows(obj["matrix"], 12)
        require(len(matrix) == 12, "需要完整的网格世界矩阵")
        instances.append(dict(name=name(obj["name"]), mesh=index,
                              matrix=[number(v, -1000, 1000, "世界矩阵") for v in matrix]))
    require(instances, "网格列表不能为空")
    return dict(meshes=meshes, instances=instances)


def normalize(data):
    def color(rgb):
        require(isinstance(rgb, list) and len(rgb) == 3, "颜色需要三个通道")
        return [number(v, 0, 1, "颜色") for v in rgb]

    require(isinstance(data, dict) and data.get("format") in (FORMAT, GEOMETRY_FORMAT), "请使用完整的摄影工坊场景码")
    d = data["scene"]
    require(type(d["schema"]) is int and d["schema"] == 1, "不支持的场景版本")
    models = [model(m) for m in rows(d["models"], 2048)]
    require(len({m["id"] for m in models if m["id"]}) == len(models), "对象 ID 重复或为空")
    b, f = d["background"], d["filter"]
    scene = dict(schema=1, title=name(d["title"], 120), width=number(d["width"], 240, 1600, "宽", True),
                 height=number(d["height"], 180, 1000, "高", True), camera=camera(d["camera"]),
                 background=dict(color=color(b["color"]), fileID=number(b["fileID"], 0, MAX_ID, "背景 ID", True)),
                 filter=dict(tint=color(f["tint"]), exposure=number(f["exposure"], 0, 2, "曝光"),
                             desaturation=number(f["desaturation"], 0, 1, "去色")), models=models)
    require(("geometry" in d) == (data["format"] == GEOMETRY_FORMAT), "场景与网格版本不匹配")
    if "geometry" in d:
        scene["geometry"] = geometry(d["geometry"])
    cameras = [dict(name=name(r["name"], 60), camera=camera(r["camera"])) for r in rows(data["cameras"], 32)]
    require(all(r["name"].strip() for r in cameras), "机位名称不能为空")
    files = data.get("previewFiles", {})
    require(isinstance(files, dict) and len(files) <= 2048, "模型预览索引无效")
    files = {k: number(v, 1, MAX_ID, "预览文件 ID", True) for k, v in files.items() if k.isdecimal()}
    require(len(compact(scene).encode()) <= LIMIT, "场景超过 1 MiB，请分批导出")
    return dict(format=data["format"], scene=scene, cameras=cameras, previewFiles=files)


def encode(data):
    text = compact(normalize(data))
    require(len(text.encode()) <= TRANSFER_LIMIT, "场景交换数据过大")
    return text


def decode(text):
    def unique(pairs):
        result = dict(pairs)
        require(len(result) == len(pairs), "重复的 JSON 字段")
        return result

    require(len(text.encode()) <= TRANSFER_LIMIT, "场景交换数据过大")
    try:
        return normalize(json.loads(text, object_pairs_hook=unique))
    except (KeyError, TypeError, AttributeError, json.JSONDecodeError, RecursionError) as exc:
        raise ValueError(f"摄影工坊场景码不完整或格式错误 · {exc}") from exc


def read(path):
    path = Path(path)
    require(path.stat().st_size <= TRANSFER_LIMIT * 2 + 1024, "文件过大")
    text = path.read_text("utf-8-sig")
    if path.suffix.lower() == ".lua":
        # The bridge owns one account-wide SavedVariables string. Only parse
        # that assignment, never execute or import any other addon source.
        match = re.fullmatch(r'\s*TRP3StudioOutbox\s*=\s*(".*")\s*;?\s*', text, re.S)
        require(match, "请选择 SavedVariables 中已导出的 TRP3StudioBridge.lua")
        text = json.loads(match[1])
    return decode(text)


def write_inbox(root, text):
    """Write only our generated inbox. The payload is a quoted Lua string."""
    root = Path(root)
    retail = root if root.name.lower() == "_retail_" else root / "_retail_"
    addons = retail / "Interface" / "AddOns"
    require(addons.is_dir(), "请在扩展偏好中指定正式服魔兽目录")
    folder = addons / ADDON
    require(folder.resolve().parent == addons.resolve(), "插件路径无效")
    folder.mkdir(exist_ok=True)
    toc, inbox = folder / (ADDON + ".toc"), folder / "Inbox.lua"
    prefix = "TRP3StudioInbox = "
    if toc.exists():
        require(toc.read_text("utf-8-sig") == TOC, "已有同名插件，请检查安装目录")
    if inbox.exists():
        require(inbox.read_text("utf-8-sig").startswith(prefix), "已有其他 Inbox.lua，未覆盖")
    if text:
        decode(text)
    if not toc.exists():
        toc.write_text(TOC, encoding="utf-8")
    if text or not inbox.exists():
        with tempfile.NamedTemporaryFile(mode="w", dir=folder, encoding="utf-8", delete=False) as tmp:
            tmp.write(prefix + compact(text) + "\n")
        Path(tmp.name).replace(inbox)
    return folder
