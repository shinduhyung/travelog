"""Upload QA-passed images to Firebase Storage new_countrydex/ (never replaces an existing object).

    python upload.py          # every qa.json pass not yet in uploaded.json

raw/<stem>.jpg -> webp/<stem>.webp (1024x1024, quality 90) -> gs://.../new_countrydex/<stem>.webp with
`gcloud storage cp --no-clobber`, the same command and bucket as tool/city_travel/images/publish_images.py.
"""
import os
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
BUCKET = "gs://proboscis-2025.firebasestorage.app/new_countrydex/"
WEBP = HERE / "webp"
WEBP.mkdir(exist_ok=True)
PRE = {"paint": "paint_", "miss": "miss_", "new": "new_"}.get(os.environ.get("LEO_SET"), "")  # other sets read their own qa.json
DONE = HERE / "uploaded.json"

if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    qa = json.loads((HERE / f"{PRE}qa.json").read_text(encoding="utf-8"))
    done = json.loads(DONE.read_text(encoding="utf-8")) if DONE.exists() else {}
    todo = [f for f, d in qa.items() if d.get("pass") and f not in done]
    if PRE == "new_":  # only landmarks still on the list
        from new_prompts import rows
        keep = {r["file"] for r in rows()}
        todo, qa = [f for f in todo if f in keep], {f: d for f, d in qa.items() if f in keep}
    files = []
    for f in todo:
        img = Image.open(HERE / "raw" / (Path(f).stem + ".jpg")).convert("RGB")
        if img.size != (1024, 1024):
            print("skip size", f, img.size)
            continue
        out = WEBP / f
        img.save(out, "WEBP", quality=90, method=6)
        files.append(out)
    for i in range(0, len(files), 50):
        chunk = files[i:i + 50]
        r = subprocess.run(["gcloud.cmd", "storage", "cp", "--no-clobber", "--content-type=image/webp",
                            *[str(p) for p in chunk], BUCKET], capture_output=True, text=True)
        if r.returncode:
            sys.exit("upload failed: " + (r.stderr or r.stdout)[-400:])
        for p in chunk:
            done[p.name] = BUCKET + p.name
        DONE.write_text(json.dumps(done, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"uploaded {len(files)} (total {len(done)})")
    # 160px copies for the small cards (thumb_new_countrydex/), same names.
    if PRE == "new_":
        TH = HERE / "webp_thumb"
        TH.mkdir(exist_ok=True)
        tdone = HERE / "new_thumbs_uploaded.json"
        td = set(json.loads(tdone.read_text(encoding="utf-8"))) if tdone.exists() else set()
        new = [f for f in qa if f in done and f not in td]
        for f in new:
            Image.open(WEBP / f).convert("RGB").resize((160, 160), Image.LANCZOS).save(TH / f, "WEBP", quality=80, method=6)
        for i in range(0, len(new), 50):
            r = subprocess.run(["gcloud.cmd", "storage", "cp", "--no-clobber", "--content-type=image/webp",
                                *[str(TH / f) for f in new[i:i + 50]], BUCKET.replace("/new_countrydex/", "/thumb_new_countrydex/")],
                               capture_output=True, text=True)
            if r.returncode:
                sys.exit("thumb upload failed: " + (r.stderr or r.stdout)[-400:])
            td |= set(new[i:i + 50])
            tdone.write_text(json.dumps(sorted(td), indent=1), encoding="utf-8")
        print(f"thumbs uploaded {len(new)} (total {len(td)})")
