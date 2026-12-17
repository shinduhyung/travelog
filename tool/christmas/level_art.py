"""Christmas versions of the 7 travel-level icons (assets/badge_levels -> assets/christmas/level_<name>.png).

    python tool/christmas/level_art.py <name> [<name> ...]   # rookie explorer adventurer nomad globetrotter worldmaster legend
    python tool/christmas/level_art.py finish <name> [...]   # background removal + 250x250 from the saved raw image only

Each image: Leonardo gpt-image-2, LOW, 1024x1024, quantity 1, private, the original icon as the only reference.
Stops if a stated cost is above the approved per-image limit (tool/landmark_images/new_budget.json).
Raw images are kept in tool/christmas/_level_raw/ so a re-run never pays twice.
"""
import io, json, sys, time
from pathlib import Path

import requests
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SRC, OUT, RAW = ROOT / "assets/badge_levels", ROOT / "assets/christmas", HERE / "_level_raw"
API = "https://cloud.leonardo.ai/api/rest"
LIMIT = json.loads((ROOT / "tool/landmark_images/new_budget.json").read_text())

WHAT = {
    "rookie": "a pair of brown sneakers",
    "explorer": "a yellow bicycle",
    "adventurer": "a mint-green sports car",
    "nomad": "a green sport motorcycle",
    "globetrotter": "a white and blue high-speed bullet train",
    "worldmaster": "a purple and white passenger airliner",
    "legend": "a pink private business jet",
}


def head():
    f = Path.home() / "Desktop" / "레오나르도_API키.txt"
    text = f.read_text(encoding="utf-8-sig") if f.exists() else ""
    key = next((l.split("=", 1)[-1].strip().strip("\"'") for l in text.splitlines() if l.strip()), "")
    if not key:
        sys.exit("STOP: no key")
    return {"accept": "application/json", "authorization": "Bearer " + key}


def upload(p):
    r = requests.post(API + "/v1/init-image", json={"extension": "png"}, headers=head(), timeout=60)
    r.raise_for_status()
    u = r.json()["uploadInitImage"]
    # Reference on white, as the generation is asked for on white.
    im = Image.open(p).convert("RGBA")
    bg = Image.new("RGBA", im.size, "white")
    bg.alpha_composite(im)
    buf = io.BytesIO()
    bg.convert("RGB").resize((512, 512), Image.NEAREST).save(buf, "PNG")
    requests.post(u["url"], data=json.loads(u["fields"]), files={"file": buf.getvalue()}, timeout=120).raise_for_status()
    return u["id"]


def cost_of(d):
    c = d.get("cost")
    if isinstance(c, dict) and c.get("amount") is not None:
        return {"amount": float(c["amount"]), "unit": str(c.get("unit"))}
    return None


def generate(name):
    raw = RAW / f"{name}.png"
    if raw.exists():
        return
    prompt = (f"The exact same pixel-art icon of {WHAT[name]} as the reference image: same object, same angle, same "
              "colors, same pixel-art style with dark outlines, same size and position. Add a Christmas touch only: "
              "a small red Santa hat with white fur placed naturally on top of it, a little white snow resting on its "
              "upper edges, and two or three small red and gold Christmas ornaments or a sprig of holly. "
              "Plain pure white background, no ground, no shadow, no text, no frame. Single object centered.")
    body = {"model": "gpt-image-2", "public": False, "parameters": {
        "prompt": prompt, "quality": "LOW", "width": 1024, "height": 1024, "quantity": 1,
        "prompt_enhance": "OFF",
        "guidances": {"image_reference": [{"image": {"id": upload(SRC / f"{name}.png"), "type": "UPLOADED"}}]}}}
    r = requests.post(API + "/v2/generations", json=body, headers=head(), timeout=90)
    d = r.json() if r.ok else {}
    d = d.get("generate") or d
    if not d.get("generationId"):
        sys.exit(f"STOP: {name} not accepted ({r.status_code}): {r.text[:300]}")
    gid, cost = d["generationId"], cost_of(d)
    print(name, "submitted", gid, cost, flush=True)
    for _ in range(90):
        time.sleep(4)
        g = requests.get(f"{API}/v1/generations/{gid}", headers=head(), timeout=60).json().get("generations_by_pk") or {}
        cost = cost or cost_of(g)
        if g.get("status") == "FAILED":
            sys.exit(f"STOP: {name} failed")
        if g.get("status") == "COMPLETE" and g.get("generated_images"):
            break
    else:
        sys.exit(f"STOP: {name} not finished; generation id {gid}")
    imgs = g["generated_images"]
    img = Image.open(io.BytesIO(requests.get(imgs[0]["url"], timeout=120).content))
    RAW.mkdir(exist_ok=True)
    img.convert("RGB").save(raw)
    print(name, "made", img.size, len(imgs), "cost", cost, flush=True)
    if len(imgs) != 1 or img.size != (1024, 1024):
        sys.exit(f"STOP: {name} came back {img.size} x{len(imgs)}")
    if not cost or cost["unit"] != LIMIT["unit"] or cost["amount"] > LIMIT["amount"]:
        sys.exit(f"STOP: {name} cost {cost}, limit {LIMIT}")


def finish(name):
    """White background (connected to the edges) -> transparent, crop, 250x250 like the originals."""
    im = Image.open(RAW / f"{name}.png").convert("RGBA")
    # Key out magenta everywhere (also inside wheels and frames), then remove the pink fringe.
    import numpy as np
    arr = np.asarray(im).astype(np.int16)
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    key = (r > 150) & (b > 150) & (g < 120) & (abs(r - b) < 100)
    alpha = np.where(key, 0, 255).astype(np.uint8)
    # Pixels next to the key that are still pinkish: fade out, and pull the pink out of the rest.
    from PIL import ImageFilter
    near = np.asarray(Image.fromarray(np.where(key, 255, 0).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    pinkish = near & ~key & (r > g + 40) & (b > g + 40)
    alpha[pinkish] = 0
    edge = near & ~key & ~pinkish
    out = arr.copy()
    m = np.minimum(r, b)
    spill = np.clip(m - g, 0, None)
    out[..., 0] = np.where(edge, r - spill // 2, r)
    out[..., 2] = np.where(edge, b - spill // 2, b)
    out[..., 3] = alpha
    im = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")
    box = im.getbbox()
    im = im.crop(box)
    # Same footprint as the original icon: fit into the original's own bounding box size.
    orig = Image.open(SRC / f"{name}.png").convert("RGBA")
    ob = orig.getbbox()
    side = 250
    scale = min(side * 0.96 / im.width, side * 0.96 / im.height,
                max(ob[2] - ob[0], ob[3] - ob[1]) * 1.08 / max(im.width, im.height))
    im = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
    out = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    cx, cy = (ob[0] + ob[2]) / 2, (ob[1] + ob[3]) / 2
    x = int(min(max(cx - im.width / 2, 0), side - im.width))
    y = int(min(max(cy - im.height / 2, 0), side - im.height))
    out.alpha_composite(im, (x, y))
    out.save(OUT / f"level_{name}.png", optimize=True)
    print(name, "->", OUT / f"level_{name}.png", im.size)


if __name__ == "__main__":
    args = sys.argv[1:]
    only_finish = args and args[0] == "finish"
    for n in (args[1:] if only_finish else args):
        if n not in WHAT:
            sys.exit(f"unknown {n}")
        if not only_finish:
            generate(n)
        finish(n)
