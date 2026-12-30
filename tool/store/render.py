#!/usr/bin/env python3
"""Store pictures: the raw screenshots in the evening scene of the header.

    python3 tool/store/render.py [device …]      # needs Pillow and Chrome

What to show stands in store/frames.json, the scene in store/hero/strip.html,
the rest is the werkbank (`werkbank frames`). Also copies the Play icon.
"""
import json
import pathlib
import shutil
import subprocess
import sys
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parents[2]
config = json.loads((ROOT / ".dart_tool/package_config.json").read_text())
horizont = next(p["rootUri"] for p in config["packages"] if p["name"] == "horizont")
icon = pathlib.Path(urllib.parse.unquote(horizont.removeprefix("file://"))).parent / "icons/export/kalkar-kompakt/android/playstore-512.png"

subprocess.run([ROOT / "tool/werkbank/bin/werkbank", "frames", *sys.argv[1:]], cwd=ROOT, check=True)
for store in ("de-DE", "en-US"):
    shutil.copyfile(icon, ROOT / f"store/android/metadata/{store}/images/icon.png")
