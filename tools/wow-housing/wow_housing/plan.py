"""Portable design data and the two clipboard protocols. Independent of bpy."""
from collections import Counter
import csv
import hashlib
import io
import json
import math
from pathlib import Path
import re
import time
from zipfile import ZipFile, ZIP_DEFLATED
import zlib

ROOT = Path(__file__).resolve().parent
DATA = json.loads((ROOT / "catalog.json").read_bytes())
KITS = json.loads((ROOT / "room_kits.json").read_bytes())
DECOR, ROOMS, DYES, SUB = ({int(k): v for k, v in DATA[group].items()}
                           for group in ("decor", "rooms", "dyes", "categories"))
PREV = {k: {**d, **DATA["overrides"].get(str(k), {})} for k, d in DECOR.items()}
SEARCH = {k: f"{k} {d['item']} {d['file']} {d['name']} {d['en']} {d['tags']} "
             f"{PREV[k]['name']} {PREV[k]['item']} {PREV[k]['file']}".casefold()
          for k, d in DECOR.items()}
FORMAT = "wow-housing-plan/1"
LIMIT = 8 * 1024 * 1024
STAIRS = (10, 48, 50)
LIMIT_LABELS = ("室内家具", "室外家具", "房间")


def budget_text(text):
    parts = text.strip().split(";")
    require(len(parts) == 4 and parts[0] == "WHB1" and
            all(re.fullmatch(r"[1-9][0-9]{0,7}", p) for p in parts[1:]), "请粘贴 /wplan 的 WHB1 家宅上限")
    return list(map(int, parts[1:]))


def check_link(rooms, a, b):
    require(type(a) is int and type(b) is int and 0 <= a < len(rooms) and 0 <= b < len(rooms)
            and a != b, "通道两端须为两个不同房间")
    first, second = rooms[a], rooms[b]
    require(18 not in (first["id"], second["id"]), "室外地块不参与室内通道连接")
    delta = abs(first.get("floor", 1) - second.get("floor", 1))
    require(delta <= 1, "楼梯只连接相邻楼层")
    require(not delta or first["id"] in STAIRS or second["id"] in STAIRS, "跨层通道至少一端须为楼梯间")
    return "楼梯" if delta else "门洞"


def shared_wall(first, second):
    """Midpoint of the longest shared edge of two approximate floor guides."""
    def segments(room):
        x, y, _ = room["pos"]
        angle = math.radians(room["rot"][2])
        c, s = math.cos(angle), math.sin(angle)
        points = [complex(x + c*u - s*v, y + s*u + c*v) for u, v in room_outline(room)]
        return list(zip(points, points[1:] + points[:1]))

    best, point = .1, None
    side_b = segments(second)
    for a, b in segments(first):
        length = abs(b-a)
        unit = (b-a) / length
        for p, q in side_b:
            left, right = (q-a)/unit, (p-a)/unit
            if max(abs(left.imag), abs(right.imag)) > .1:
                continue
            start, end = max(0, left.real), min(length, right.real)
            if end-start > best:
                best = end-start
                v = a + (start+end)/2 * unit
                point = [round(v.real, 4), round(v.imag, 4)]
    return point


def structure(rooms, links, entry=None):
    inside = [i for i, r in enumerate(rooms) if r["id"] != 18]
    if entry is None:
        entry = next((i for i in inside if rooms[i]["id"] == 46), inside[0] if inside else None)
    require(not inside and entry is None or type(entry) is int and entry in inside, "入口须位于室内")
    require(isinstance(links, list) and len(links) <= len(rooms)**2, "连接列表无效")
    neighbors = [set() for _ in rooms]
    edges, seen, issues = [], set(), []
    for pair in links:
        require(isinstance(pair, list) and len(pair) == 2, "连接端点无效")
        a, b = pair
        kind = check_link(rooms, a, b)
        pair_key = min(a,b), max(a,b)
        require(pair_key not in seen, "请勿重复连接两个房间")
        seen.add(pair_key)
        ra, rb = rooms[a], rooms[b]
        portal = shared_wall(ra, rb)
        dz = rb["pos"][2]-ra["pos"][2]
        reason = ""
        if not portal:
            reason = "没有相邻墙边"
        elif kind == "门洞" and abs(dz) > .1:
            reason = "门洞两侧地面不等高"
        elif kind == "楼梯" and dz * (rb.get("floor", 1)-ra.get("floor", 1)) <= 0:
            reason = "楼层与高度不一致"
        if reason:
            issues.append(f"{ra['name']} ↔ {rb['name']} · {reason}")
        else:
            neighbors[a].add(b)
            neighbors[b].add(a)
        edges.append(dict(a=a, b=b, kind=kind, portal=portal, issue=reason))
    reached, queue = set(), [entry] if entry is not None else []
    while queue:
        i = queue.pop()
        if i not in reached:
            reached.add(i)
            queue.extend(neighbors[i] - reached)
    return dict(entry=entry, edges=edges, issues=issues, disconnected=[i for i in inside if i not in reached])


def budgets(data):
    rooms = data["rooms"]
    costs = [0, 0, sum(ROOMS[r["id"]]["cost"] for r in rooms)]
    for o in data["objects"]:
        outside = rooms[o["room"]]["id"] == 18
        costs[int(outside)] += entries(data)[o["id"]]["cost"]
    return costs


def catalog(previous):
    return PREV if previous else DECOR


def entries(data):
    return catalog(data.get("build") == DATA["previous"])


def find(query, sub, previous, extra, dyeable):
    tokens = query.casefold().split()
    matches = [key for key, d in catalog(previous).items()
               if (not previous or d["previous"]) and (extra or not d["extra"])
               and (not sub or sub in d["sub"]) and (not dyeable or d["slots"])
               and all(t in SEARCH[key] for t in tokens)]
    return sorted(matches, key=lambda k: (str(k) != query and str(catalog(previous)[k]["item"]) != query, k))


def require(test, message):
    if not test:
        raise ValueError(message)


def vector(v, n):
    return (isinstance(v, list) and len(v) == n and
            all(type(x) in (int, float) and -100000 <= x <= 100000 and math.isfinite(x) for x in v))


def validate(plan):
    require(isinstance(plan, dict) and plan.get("format") == FORMAT, "请选择本插件的设计文件或复刻包")
    require(plan.get("build", DATA["build"]) in (DATA["build"], DATA["previous"]), "不支持此目录版本")
    limits = plan.get("limits", [0, 0, 0])
    require(isinstance(limits, list) and len(limits) == 3 and
            all(type(x) is int and 0 <= x < 2**31 for x in limits), "预算上限无效")
    rooms, objects = plan.get("rooms"), plan.get("objects")
    require(isinstance(rooms, list) and 1 <= len(rooms) <= 256, "请先添加房间或地块，最多 256 个")
    require(isinstance(objects, list) and len(objects) <= 4096, "家具列表无效或超过 4096 件")
    for r in rooms:
        require(isinstance(r, dict) and type(r.get("floor", 1)) is int and
                -32768 <= r.get("floor", 1) <= 32767, "楼层编号无效")
        if "kit" in r:
            require(isinstance(r["kit"], str) and r["kit"] in KITS["kits"] and
                    KITS["kits"][r["kit"]]["room"] == r.get("id"), "原生组件和房型不匹配")
        require(isinstance(r, dict) and type(r.get("id")) is int and r["id"] in ROOMS
                and vector(r.get("pos"), 3) and vector(r.get("rot"), 3)
                and max(abs(a) for a in r["rot"][:2]) < 0.001
                and isinstance(r.get("name"), str) and 1 <= len(r["name"].encode("utf8")) <= 255
                and all(c.isprintable() for c in r["name"]), "房间编号、名称或变换无效，房间只支持绕 Z 轴旋转")
    structure(rooms, plan.get("links", []), plan.get("entry"))
    for i, o in enumerate(objects, 1):
        require(isinstance(o, dict) and type(o.get("id")) is int and o["id"] in DECOR
                and type(o.get("room")) is int and 0 <= o["room"] < len(rooms)
                and vector(o.get("pos"), 3) and vector(o.get("rot"), 3)
                and type(o.get("scale")) in (float, int) and 0 < o["scale"] <= 1000,
                f"第 {i} 件家具的目录编号、房间或变换无效")
        d = entries(plan)[o["id"]]
        require(plan.get("build") != DATA["previous"] or d["previous"],
                f"{d['name']} 不在旧目录中，请取消“仅 12.1.5”")
        colors = o.get("dyes")
        require(isinstance(colors, list) and len(colors) == 3 and
                all(type(color) is int and (color == 0 or (color in DYES and c in d["slots"]))
                    for c, color in enumerate(colors)), f"第 {i} 件家具的染色槽无效，请核对目录版本")
    return plan


def counts(plan, inventory):
    required = Counter(o["id"] for o in plan["objects"])
    rows = []
    for k, n in required.items():
        stock = inventory.get(k)
        d = entries(plan)[k]
        rows.append(dict(id=k, name=d["name"], item=d["item"], quantity=n, cost=d["cost"] * n,
                         stock=stock, missing=None if stock is None else max(0, n - stock)))
    return rows


def inventory_from_text(text):
    parts = text.strip().split(";")
    require(parts[0] == "WHI1" and 1 < len(parts) <= len(DECOR) + 1, "请粘贴 /wplan 生成的 WHI1 库存")
    result = {}
    for entry in parts[1:]:
        require(re.fullmatch(r"[0-9]{1,8},[0-9]{1,8}", entry), "库存格式无效")
        k, n = map(int, entry.split(","))
        require(k in DECOR and k not in result, "库存中有未知或重复的家具")
        result[k] = n
    return result


def dye_text(o):
    return " ".join(f"{c + 1}·{DYES[k]['name']}" for c, k in enumerate(o["dyes"]) if k)


def guide_text(plan):
    lines = ["WHP1"]
    for o in plan["objects"]:
        room = plan["rooms"][o["room"]]
        label = ("室外" if room["id"] == 18 else str(room.get("floor", 1)) + "F") + " " + re.sub(r"[,;|\r\n]", " ", room["name"])
        values = [o["room"] + 1, o["id"], *o["pos"], *o["rot"], o["scale"], label,
                  entries(plan)[o["id"]]["name"], dye_text(o) or "-"]
        lines.append(",".join(str(v) for v in values))
    return ";".join(lines)


def adt_text(rows):
    """ADT v2 clipboard manifest, raw DEFLATE, LibDeflate low-bit-first print alphabet."""
    entries = ";".join(f"{r['id']},{r['quantity']}" for r in rows)
    payload = f"v=2|t=clipboard|ts={int(time.time())}|e={entries}".encode("ascii")
    encoder = zlib.compressobj(wbits=-15)
    data = encoder.compress(payload) + encoder.flush()
    alphabet = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()"
    encoded = []
    for pos in range(0, len(data), 3):
        block = data[pos:pos + 3]
        bits = int.from_bytes(block, "little")
        encoded.extend(alphabet[(bits >> shift) & 63] for shift in range(0, 8 * len(block), 6))
    return "ADT:" + "".join(encoded)


def csv_bytes(header, rows):
    f = io.StringIO(newline="")
    out = csv.writer(f)
    out.writerow(header)
    for row in rows:
        out.writerow("'" + x if isinstance(x, str) and x.lstrip().startswith(("=", "+", "-", "@"))
                     else x for x in row)
    return f.getvalue().encode("utf-8-sig")


def room_outline(room):
    if room.get("kit"):
        # The grid is centred on the dividing walls. Interior WMO bounds
        # end half a unit short on each side of these rectangular rooms.
        w, d, _ = ROOMS[room["id"]]["size"]
        a, b = (round(w)+1)/2, (round(d)+1)/2
        return [[-a,-b],[a,-b],[a,b],[-a,b]]
    return outline(room["id"])


def outline(key):
    """Approximate XY floor guides, centred at local origin."""
    w, d, _ = ROOMS[key]["size"]
    a, b = w / 2, d / 2
    if key in (9, 14, 15, 223, 233):
        n = 8 if key in (9, 14, 15) else 32
        return [[round(a * math.cos(t) / math.cos(math.pi / n), 4),
                 round(b * math.sin(t) / math.cos(math.pi / n), 4)]
                for t in [(2 * i + 1) * math.pi / n for i in range(n)]]
    if key == 6:
        return [[-a, 0], [-a, -b], [a, -b], [a, 0], [a / 2, 0], [a / 2, b], [-a / 2, b], [-a / 2, 0]]
    if key == 8:
        return [[-a, -b], [a, -b], [a, 0], [0, 0], [0, b], [-a, b]]
    if key == 13:
        x, y = a / 3, b / 3
        return [[-x, -b], [x, -b], [x, -y], [a, -y], [a, y], [x, y],
                [x, b], [-x, b], [-x, y], [-a, y], [-a, -y], [-x, -y]]
    return [[-a, -b], [a, -b], [a, b], [-a, b]]


def write_bundle(path, plan, inventory, bounds=None, preview=None, art=None, vendors=None):
    validate(plan)
    items = plan["objects"]
    rows = counts(plan, inventory)
    for row in rows:
        d = entries(plan)[row["id"]]
        row["category"] = SUB.get(next(iter(d["sub"]), 0), "其他")
        row["order"] = next(iter(d["sub"]), 99)
    steps = [dict(o, number=i, name=entries(plan)[o["id"]]["name"], tint=dye_text(o))
             for i, o in enumerate(items, 1)]
    if bounds:
        for s, box in zip(steps, bounds):
            s["box"] = box
    rooms = [dict(r, title=ROOMS[r["id"]]["name"], outline=room_outline(r),
                  size=ROOMS[r["id"]]["size"], cost=ROOMS[r["id"]]["cost"]) for r in plan["rooms"]]
    for r in rooms:
        r.setdefault("floor", 1)
    graph = structure(rooms, plan.get("links", []), plan.get("entry"))
    costs, limits = budgets(plan), plan.get("limits", [0]*3)
    identity = json.dumps(plan, sort_keys=True, separators=(",", ":")).encode()
    web = json.dumps(dict(rooms=rooms, steps=steps, rows=rows, limits=limits, costs=costs, graph=graph,
                          collectionKey=hashlib.sha256(identity).hexdigest(),
                          placement=guide_text(plan).split(";")[1:], art=art or {},
                          vendors=[dict(v, zoneName=DATA["maps"].get(str(v["zone"]))) for v in vendors or []]),
                     ensure_ascii=False).replace("<", "\\u003c")
    html = (ROOT / "guide.html").read_text("utf-8")
    for source in ("collection.css", "adt.js", "collection.js"):
        html = html.replace(f"/*{source}*/", (ROOT / source).read_text("utf-8"))
    html = html.replace("/*PLAN_DATA*/", web)
    dyes = Counter(d for o in items for d in o["dyes"] if d)
    parts = {
        "通道连接.csv": csv_bytes(["楼层 A", "房间 A", "连接", "楼层 B", "房间 B", "参考 X", "参考 Y", "检查提示"],
                              ([rooms[e["a"]]["floor"], rooms[e["a"]]["name"], e["kind"],
                                rooms[e["b"]]["floor"], rooms[e["b"]]["name"], *(e["portal"] or ["",""]),
                                e["issue"]] for e in graph["edges"])),
        "整宅预算.csv": csv_bytes(["预算", "设计用量", "上限", "剩余（负数表示超出）"],
                              ([label, n, limit or "未设", limit-n if limit else "未知"]
                               for label, n, limit in zip(LIMIT_LABELS, costs, limits))),
        "房间.csv": csv_bytes(["序号", "楼层", "房间", "房型", "X", "Y", "Z", "旋转 Z", "房间预算", "连通情况"],
                            ([i+1, "室外" if r["id"] == 18 else r["floor"], r["name"], r["title"],
                              *r["pos"], r["rot"][2], r["cost"], "室外" if r["id"] == 18 else
                              "入口" if graph["entry"] == i else "未连通" if i in graph["disconnected"] else "已连接"]
                             for i, r in enumerate(rooms))),
        "plan.json": json.dumps(plan, indent=2, ensure_ascii=False),
        "复刻图.html": html,
        "家具清单.csv": csv_bytes(["家具ID", "名称", "物品ID", "需求", "可用", "缺少", "预算合计"],
                              ([r[k] if r[k] is not None else "未知" for k in
                                ("id", "name", "item", "quantity", "stock", "missing", "cost")] for r in rows)),
        "摆放步骤.csv": csv_bytes(["序号", "房间序号", "房间", "家具ID", "名称", "X", "Y", "Z",
                                "X角度", "Y角度", "Z角度", "缩放倍率", "染色槽"],
                               ([s["number"], s["room"] + 1, rooms[s["room"]]["name"], s["id"], s["name"],
                                 *s["pos"], *s["rot"], s["scale"], s["tint"]] for s in steps)),
        "染色方案.csv": csv_bytes(["颜色ID", "名称", "物品ID", "使用槽次（非消耗量）"],
                               ([d, DYES[d]["name"], DYES[d]["item"], n] for d, n in dyes.items())),
    }
    if items:
        parts["WHP1-游戏复刻指引.txt"] = guide_text(plan)
        parts["ADT-临时板清单.txt"] = adt_text(rows)
        pending = [r for r in rows if r["missing"] != 0]
        if pending:
            parts["WHN1-收集导航.txt"] = "WHN1;" + ";".join(
                f"{r['id']},{r['quantity']},{r['missing'] or '?'}" for r in pending)
        if preview:
            parts.update(preview)
    buffer = io.BytesIO()
    with ZipFile(buffer, "w", ZIP_DEFLATED) as archive:
        for name, data in parts.items():
            archive.writestr(name, data)
    Path(path).write_bytes(buffer.getvalue())


def read_plan(path):
    path = Path(path)
    if path.suffix.lower() == ".zip":
        with ZipFile(path) as archive:
            require("plan.json" in archive.namelist() and archive.getinfo("plan.json").file_size <= LIMIT,
                    "复刻包内缺少有效的 plan.json")
            raw = archive.read("plan.json")
    else:
        require(path.stat().st_size <= LIMIT, "设计文件过大")
        raw = path.read_bytes()
    return validate(json.loads(raw))
