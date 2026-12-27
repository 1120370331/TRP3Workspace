"""Optional Home Bound data adapter. Match public IDs only. Never execute addon Lua."""
from pathlib import Path
import re


def merchants(root, catalog, ids):
    if not root or not ids:
        return []
    path = Path(root)
    if path.name.lower() != "_retail_":
        path /= "_retail_"
    path /= "Interface/AddOns/HomeBound/db.lua"
    try:
        if path.stat().st_size > 8 * 1024**2:
            return []
        data = path.read_text("utf-8-sig")
    except (OSError, UnicodeError):
        return []

    # The v1.44 database uses individual numeric item lists and named NPC records.
    # Skip unknown table formats, cross-version item mismatches and commented records.
    data = re.sub(r"--\[\[.*?\]\]", "", data, flags=re.S)
    section = None
    listings, verified, vendors = {}, {}, []
    for line in data.splitlines():
        header = re.match(r"^db\.(\w+)\s*=", line)
        if header:
            section = header[1]
            continue
        if section == "vendorItems":
            row = re.match(r"^\s*\[(\d+)\]\s*=\s*\{([\d,\s]+)\}", line)
            if row:
                listings[int(row[1])] = [int(x) for x in re.findall(r"\d+", row[2])]
        elif section == "decorItem":
            row = re.match(r"^\s*\[(\d+)\]\s*=\s*\{\s*decorID\s*=\s*(\d+)\b", line)
            if row:
                item, decor = map(int, row.groups())
                if decor in ids and catalog[decor]["item"] == item:
                    verified[item] = decor
        elif section == "vendors" and line.lstrip().startswith("{"):
            fields = dict(re.findall(r"\b(id|x|y|mapID|mapIDWaypoint)\s*=\s*(\d{1,9}(?:\.\d+)?)\s*[,}]", line))
            title = re.search(r'\btitle\s*=\s*"([^"\\|/\r\n]{1,80})"', line)
            if not title or not all(k in fields for k in ("id", "mapID", "x", "y")):
                continue
            zone = fields.get("mapIDWaypoint", fields["mapID"])
            if not (fields["id"].isdigit() and zone.isdigit() and int(zone) > 0):
                continue
            npc = int(fields["id"])
            x, y = float(fields["x"]), float(fields["y"])
            if not (0 < x < 100 and 0 < y < 100 and title[1].isprintable()):
                continue
            faction = "部落" if "HORDE_ICON_TEXTURE" in line else "联盟" if "ALLIANCE_ICON_TEXTURE" in line else ""
            vendors.append(dict(npc=npc, name=title[1], zone=int(zone), x=x, y=y, faction=faction))

    result = []
    for vendor in vendors:
        items = listings.get(vendor["npc"], ())
        matches = list(dict.fromkeys(verified[item] for item in items if item in verified))
        if matches:
            result.append(dict(vendor, ids=matches))
    return result
