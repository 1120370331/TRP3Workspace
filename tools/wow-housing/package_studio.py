"""Assemble the already built Blender extension, Studio item and optional WoW inbox."""
import json
from pathlib import Path
import re
import sys
import tempfile
import tomllib
from zipfile import ZipFile, ZIP_DEFLATED

HERE = Path(__file__).resolve().parent
SOURCE = HERE / "wow_housing"
DIST = HERE / "dist"
ITEM = HERE.parents[1] / "examples" / "blender-studio"
sys.path.insert(0, str(SOURCE))
import studio_format as wire


def package():
    report = json.loads((ITEM / "dist/build-report.json").read_bytes())
    version = tomllib.loads((SOURCE / "blender_manifest.toml").read_text("utf8"))["version"]
    addon = DIST / f"wow_housing-{version}.zip"
    sample = ITEM / "examples/Stilltide.studio.json"
    text = sample.read_text("utf8")
    with ZipFile(addon) as z:
        for path in SOURCE.iterdir():
            if path.is_file() and z.read(path.name) != path.read_bytes():
                raise ValueError(f"请重新构建扩展 · {path.name}")
    bridge = DIST / "TRP3StudioBridge-1.0.0-Stilltide.zip"
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "_retail_/Interface/AddOns").mkdir(parents=True)
        folder = wire.write_inbox(root, text)
        with ZipFile(bridge, "w", ZIP_DEFLATED) as z:
            for path in sorted(folder.iterdir()):
                z.write(path, f"{wire.ADDON}/{path.name}")
    item = ITEM / "dist/item.t3e.txt"
    package_file = DIST / f"TRP3-Studio-{report['releaseVersion']}.zip"
    guide = (ITEM / "README.md").read_text("utf8").split("## 旧版布局")[0]
    guide = re.sub(r"\[([^]]+)\]\((?!https?://)([^)]+)\)",
                   lambda m: f"{m[1]}（{Path(m[2]).name}）", guide)
    with ZipFile(package_file, "w", ZIP_DEFLATED) as z:
        for path in (item, addon, bridge, sample, ITEM / "examples/teahouse.studio.json"):
            z.write(path, path.name)
        z.writestr("快速开始.txt", ("先解压本总包。Blender 扩展 ZIP 保持原样，魔兽中转插件 ZIP 按需解压。\n\n"+guide).encode("utf-8-sig"))
    print(package_file)


if __name__ == "__main__":
    package()
