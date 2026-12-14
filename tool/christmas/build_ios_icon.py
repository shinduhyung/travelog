"""Christmas iOS app icon (iOS cannot switch icons silently, so it is the main icon).

    python tool/christmas/build_ios_icon.py <temp dir>   # santa icon
    python tool/christmas/build_ios_icon.py restore      # normal icon, for the January release
"""
import json, pathlib, re, sys
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SET = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"

if sys.argv[1] == "restore":
    img = Image.open(ROOT / "assets/icons/apple_icon.png")
else:
    # Only the drawing helpers: everything above "# 1)" in build_art.py.
    src = (HERE / "build_art.py").read_text(encoding="utf-8")
    tmp = pathlib.Path(sys.argv[1]).resolve()
    ns = {"__file__": str(HERE / "build_art.py")}
    exec(src.split("# 1) Header plane")[0], ns)
    exec("def icon" + src.split("def icon", 1)[1].split("\nRES =")[0], ns)
    bg, fg = ns["icon"](False, "light")
    img = ns["render"]("ios_icon", 1080, 1080, bg + fg)

flat = Image.new("RGB", img.size, "white")  # Apple rejects icons with transparency
flat.paste(img, mask=img.getchannel("A") if img.mode == "RGBA" else None)
for e in json.loads((SET / "Contents.json").read_text())["images"]:
    px = round(float(e["size"].split("x")[0]) * int(re.match(r"\d+", e["scale"])[0]))
    flat.resize((px, px), Image.LANCZOS).save(SET / e["filename"], optimize=True)
