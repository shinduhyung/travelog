"""Apply the GetYourGuide and Bounce link rules to the already built guides, without rebuilding them.

    python tool/city_travel/fix_links.py [out|web|app|json]      (no argument = all)

 * GetYourGuide: partner links to one tour carry mkt_cmp=true. Without it phones are sent to the
   city's search list instead of the tour. Official switch:
   https://partner.getyourguide.support/hc/en-us/articles/13980961435293-Integration-s-landing-page
 * Bounce: cities in assets/bounce_city_pages.json open their own page, not the world search.
"""
import gzip
import json
import re
import sys
from pathlib import Path

CT = Path(__file__).resolve().parent
ROOT = CT.parent.parent
REF = "TRAVELOG999083578969"
TOUR = re.compile(r"(getyourguide\.com/[^\"'\s<>\\?]*-t\d+/\?partner_id=EMZVISH(&amp;|&)utm_medium=online_publisher)(?!&(?:amp;)?mkt_cmp)")
PAGES = json.loads((ROOT / "assets/bounce_city_pages.json").read_text(encoding="utf-8"))
CITY = {s: c for c, s in json.loads((ROOT / "assets/city_reports/index.json").read_text(encoding="utf-8")).items()}


def fix(text, guide=None):
    text = TOUR.sub(r"\1\2mkt_cmp=true", text)
    page = PAGES.get(CITY.get(guide))
    if page:
        text = text.replace(f"https://go.bounce.com/{REF}",
                            f"https://bounce.com/luggage-storage/{page}?ref={REF}&amp;utm_source=affiliates&amp;utm_medium=link")
    return text


def run(what):
    n = 0
    if what == "json":
        files = [ROOT / "assets/city_tour_links.json"]
    elif what == "app":
        files = sorted((ROOT / "assets/city_reports").glob("*.html.gz"))
    else:
        files = sorted((CT / {"out": "out", "web": "web/public/city"}[what]).glob("*.html"))
    for f in files:
        raw = f.read_bytes()
        old = (gzip.decompress(raw) if what == "app" else raw).decode("utf-8")
        new = fix(old, f.name.split(".")[0] if what != "json" else None)
        if new != old:
            data = new.encode("utf-8")
            f.write_bytes(gzip.compress(data, 9, mtime=0) if what == "app" else data)
            n += 1
    print(what, n)


if __name__ == "__main__":
    for w in sys.argv[1:] or ["json", "out", "web", "app"]:
        run(w)
