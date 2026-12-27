"""Read each non-flagged decor entry against a local client. Output diagnostic CSV only."""
import argparse
import csv
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent / "wow_housing"))
import client
import plan


def scan(root, output, previous):
    catalog = plan.catalog(previous)
    archive = client.Storage(root)
    texture_errors, errors, models = {}, [], {}
    try:
        for key, d in catalog.items():
            if d["extra"] or previous and not d["previous"]:
                continue
            try:
                v, uv, normals, faces, slots, surfaces = client.geometry(d["file"], archive.read)
                assert len(v) == len(uv) == len(normals) and len(faces) == len(slots)
                assert faces.min() >= 0 and faces.max() < len(v) and slots and max(slots) < len(surfaces)
                for tex, blend in surfaces:
                    if tex not in texture_errors:
                        try:
                            client.decode_blp(archive.read(tex), 32)
                            texture_errors[tex] = None
                        except Exception as e:
                            texture_errors[tex] = str(e)
                    if texture_errors[tex]:
                        raise ValueError(f"贴图 {tex} 未读取。{texture_errors[tex]}")
                models[d["modelType"]] = models.get(d["modelType"], 0) + 1
            except Exception as e:
                errors.append((key, d["name"], d["item"], d["file"], str(e)))
    finally:
        archive.close()
    with output.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["家具ID", "名称", "物品ID", "模型文件ID", "错误"])
        writer.writerows(errors)
    print("Catalog", plan.DATA["previous" if previous else "build"], "readable by model type", models,
          "failed entries", len(errors), "tested textures", len(texture_errors),
          "failed textures", sum(bool(err) for err in texture_errors.values()))


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("root", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--newer", action="store_true", help="Use the 12.1.7 catalog")
    a = p.parse_args()
    scan(a.root, a.output, not a.newer)
