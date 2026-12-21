"""Put the current eSIM plans into every built city guide, without rebuilding the pages.

    python tool/city_travel/airalo/refresh_live.py     (repeat until "left 0")
    python tool/city_travel/airalo/apply_to_pages.py

Replaces only the eSIM section in out/ (source), web/public/city/ (site) and
assets/city_reports/*.html.gz (app). A country Airalo does not sell loses the section.
"""
import gzip
import html
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CT = HERE.parent
sys.path.insert(0, str(CT))
import esim  # noqa: E402
from airalo.refresh_live import country_slug, tracked  # noqa: E402

SECTION = re.compile(r'<section aria-labelledby="h-esim">.*?</section>', re.S)
CARD = re.compile(r'(<h2 id="h-esim">eSIM</h2>\s*<a class="row-card accent" href=")[^"]*(".*?</a>)', re.S)
COUNTRY = re.compile(r"Stay connected in (.*?) from day one")
_made = {}


def new_section(old):
    country = html.unescape(COUNTRY.search(old).group(1))
    s = country_slug(country)
    if s is None:
        return None
    if country not in _made:
        body = esim.render(country)
        if not body:
            raise SystemExit(f"no live plans for {country}; run refresh_live.py")
        _made[country] = body
    m = CARD.search(old)
    url = html.escape(tracked(f"https://www.airalo.com/{s}-esim"), quote=True)
    return '<section aria-labelledby="h-esim">' + m.group(1) + url + m.group(2) + _made[country] + "</section>"


def fix(page):
    m = SECTION.search(page)
    if not m:
        return page
    sec = new_section(m.group(0).replace("\r\n", "\n"))
    page = page[:m.start()] + (sec or "") + page[m.end():]
    if sec is None:
        page = re.sub(r'<a href="#h-esim"[^>]*>eSIM</a>', "", page)
    return page


def main():
    n = {"out": 0, "web": 0, "app": 0}
    for key, folder in (("out", CT / "out"), ("web", CT / "web/public/city")):
        for f in sorted(folder.glob("*.html")):
            old = f.read_bytes().decode("utf-8")
            new = fix(old)
            if new != old:
                f.write_bytes(new.encode("utf-8"))
                n[key] += 1
    for f in sorted((CT.parent.parent / "assets/city_reports").glob("*.html.gz")):
        old = gzip.decompress(f.read_bytes()).decode("utf-8")
        new = fix(old)
        if new != old:
            f.write_bytes(gzip.compress(new.encode("utf-8"), 9, mtime=0))
            n["app"] += 1
    print(n)


if __name__ == "__main__":
    main()
