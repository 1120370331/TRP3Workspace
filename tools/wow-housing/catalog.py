"""Build the offline zhCN index. Only numeric references and names, no art."""
import argparse
import csv
import io
import json
from collections import defaultdict
from pathlib import Path
import re
import urllib.request

HERE = Path(__file__).resolve().parent
BUILD = "12.1.7.71423"
PREVIOUS = "12.1.5.70961"


def generate(cache):
    def rows(table, locale="zhCN", build=BUILD):
        path = cache / (build + table + locale)
        if not path.exists():
            url = f"https://wago.tools/db2/{table}/csv?build={build}&locale={locale}"
            with urllib.request.urlopen(url, timeout=45) as response:
                if build not in response.headers.get("Content-Disposition", ""):
                    raise ValueError(f"Unexpected version for {url}")
                path.write_bytes(response.read())
        return list(csv.DictReader(io.StringIO(path.read_text("utf-8-sig"))))

    categories = {int(r["ID"]): r["Name_lang"] for r in rows("DecorSubcategory")}
    language = {int(r["ID"]): r["Name_lang"] for r in rows("HouseDecor", "enUS")}
    tags = {int(r["DataTag"]): r["Description_lang"] for r in rows("DataTagInfo")}
    links = defaultdict(list)
    keywords = defaultdict(list)
    channels = defaultdict(list)
    for r in rows("DecorXDecorSubcategory"):
        links[int(r["HouseDecorID"])].append(int(r["DecorSubcategoryID"]))
    for r in rows("DataTagXHouseDecorRecord"):
        keywords[int(r["HouseDecorID"])].append(int(r["DataTagID"]))
    for r in rows("DecorDyeSlot"):
        channels[int(r["HouseDecorID"])].append((int(r["OrderIndex"]), int(r["Channel"])))
    old = {int(r["ID"]): r for r in rows("HouseDecor", build=PREVIOUS) if not int(r["Flags"]) & 128}
    decor = {}
    for r in rows("HouseDecor"):
        key = int(r["ID"])
        name = r["Name_lang"].strip()
        if not name or re.search("DNT|DEPRECATED|DO NOT USE|DONT USE|AUTOGEN|UNUSED", name + language[key], re.I):
            continue
        ids = set(keywords[key])
        decor[key] = dict(name=name, en=language[key], item=int(r["ItemID"]),
                          file=int(r["ModelFileDataID"]), cost=int(r["WeightCost"]),
                          modelType=int(r["ModelType"]), baseScale=round(float(r["InitialScale"]), 6),
                          baseRot=[float(r[f"InitialRotation_{i}"]) for i in range(3)],
                          sub=sorted(set(links[key])), size=next((n - 64 for n in range(65, 70) if n in ids), 0),
                          tags=" ".join(tags[t] for t in sorted(ids) if tags.get(t)),
                          slots=[c for _, c in sorted(channels[key])],
                          extra=bool(int(r["Flags"]) & 128), previous=key in old)
    if not old.keys() <= decor.keys() or len(decor) < 2500:
        raise ValueError("Incomplete HouseDecor snapshot")
    old_slots, old_sub = defaultdict(list), defaultdict(list)
    for r in rows("DecorDyeSlot", build=PREVIOUS):
        old_slots[int(r["HouseDecorID"])].append((int(r["OrderIndex"]), int(r["Channel"])))
    for r in rows("DecorXDecorSubcategory", build=PREVIOUS):
        old_sub[int(r["HouseDecorID"])].append(int(r["DecorSubcategoryID"]))
    overrides = {}
    for key, r in old.items():
        fields = dict(name=r["Name_lang"], file=int(r["ModelFileDataID"]), item=int(r["ItemID"]),
                      cost=int(r["WeightCost"]), slots=[c for _, c in sorted(old_slots[key])],
                      sub=sorted(set(old_sub[key])))
        diff = {f: v for f, v in fields.items() if decor[key][f] != v}
        if diff:
            overrides[key] = diff
    dyes = {int(r["ID"]): dict(name=r["Name_lang"], item=int(r["ItemID"]),
                               color=f'{int(r["SwatchColorStart"]) & 0xffffff:06x}')
            for r in rows("DyeColor")}
    wmo = {r["ID"]: r for r in rows("RoomWmoData")}
    rooms = {}
    for r in rows("HouseRoom"):
        box = wmo.get(r["RoomWmoDataID"])
        if not box or r["Name_lang"].startswith("Full_Layout"):
            continue
        dims = [round(float(box[f"BoundingBox_{a + 3}"]) - float(box[f"BoundingBox_{a}"]), 3)
                for a in range(2)] + [round(float(box["Height"]), 3)]
        if min(dims) > 0:
            rooms[int(r["ID"])] = dict(name=r["Name_lang"], size=dims, cost=int(r["WeightCost"]))
    print(f"{len(decor)} named entries, {sum(not d['extra'] for d in decor.values())} primary, "
          f"{len(old)} previous, {len(rooms)} room/plot guides, {len(dyes)} dyes")
    maps = {int(r["ID"]): r["Name_lang"] for r in rows("UiMap")
            if r["Name_lang"] and r["System"] == "0" and r["Type"] in ("2", "3", "5")}
    return dict(build=BUILD, previous=PREVIOUS, overrides=overrides, categories=categories,
                decor=decor, rooms=rooms, dyes=dyes, maps=maps)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("cache", type=Path, help="CSV cache outside the extension")
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    data = generate(args.cache)
    target = HERE / "wow_housing" / "catalog.json"
    target.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace('},"', '},\n"') + "\n",
                      encoding="utf-8", newline="\n")
