"""Fetch the plans Airalo really sells right now, one country page each, into live_packages.json.

    python tool/city_travel/airalo/refresh_live.py            (countries missing or older than today)
    python tool/city_travel/airalo/refresh_live.py --all      (every country again)

Why not the Impact catalog alone: its rows can point to Airalo's internal hosts
(revamp.airalo.com, *.elb.amazonaws.com), which block visitors, and it keeps plans that are
no longer sold. The country page is what a buyer sees. It is opened WITHOUT our tracking link,
so a refresh never counts as affiliate clicks. Airalo answers 429 when asked too fast: keep it slow.
"""
import json
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import date
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
OUT = HERE / "live_packages.json"
TRACKING = "https://airalo.pxf.io/c/7592796/1268485/15608"
# Our country name -> Airalo's page, where the plain slug is not the right one. None = not sold.
SLUGS = {"Czechia": "czech-republic", "Macau": "macao", "Russia": None}
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36"
BUDGET = 55  # seconds per run; run again to continue


def country_slug(country):
    if country in SLUGS:
        return SLUGS[country]
    return re.sub(r"[^a-z0-9]+", "-", country.lower()).strip("-")


def tracked(page_url):
    return TRACKING + "?u=" + urllib.parse.quote(page_url, safe="")


def parse(html, slug):
    m = re.search(r'<script[^>]*id="__NUXT_DATA__"[^>]*>(.*?)</script>', html, re.S)
    if not m:
        raise ValueError("no __NUXT_DATA__")
    data = json.loads(m.group(1))
    val = lambda i: data[i] if isinstance(i, int) and 0 <= i < len(data) else None
    plans = {}
    for o in data:
        if not (isinstance(o, dict) and {"slug", "price", "day", "amount", "is_unlimited", "is_stock", "operator"} <= o.keys()):
            continue
        s, price, op = val(o["slug"]), val(o["price"]), val(o["operator"])
        if not isinstance(price, dict) or not isinstance(op, dict) or val(o["is_stock"]) is False:
            continue
        cur = val(price["currency"])
        cur = val(cur["code"]) if isinstance(cur, dict) else cur
        if cur != "USD":
            raise ValueError(f"currency {cur}")
        # A plan is openable on this page only when the page itself links to it.
        unlimited = bool(val(o["is_unlimited"]))
        page = f"https://www.airalo.com/{slug}-esim/{s}?currency=USD"
        plans[s] = {
            "sku": s, "region_of": None,
            "gb": None if unlimited else round(float(val(o["amount"])) / 1024, 2),
            "days": int(val(o["day"])), "price": float(val(price["amount"])), "currency": "USD",
            "operator_type": val(op.get("type")), "url": tracked(page), "updated": date.today().isoformat(),
        }
    return list(plans.values())


def main():
    html_countries = json.loads((HERE / "countries.json").read_text(encoding="utf-8"))
    live = json.loads(OUT.read_text(encoding="utf-8")) if OUT.exists() else {}
    today = date.today().isoformat()
    todo = [c for c in html_countries if country_slug(c)
            and ("--all" in sys.argv or live.get(c, {}).get("checked") != today)]
    start, lock, gate, stop = time.time(), threading.Lock(), threading.Lock(), threading.Event()

    def one(c):
        with gate:  # at most one request started per 0.55 s
            if stop.is_set() or time.time() - start > BUDGET:
                return
            time.sleep(0.55)
        s = country_slug(c)
        try:
            req = urllib.request.Request(f"https://www.airalo.com/{s}-esim?currency=USD", headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=30) as r:
                plans = parse(r.read().decode("utf-8"), s)
            with lock:
                live[c] = {"slug": s, "checked": today, "packages": plans}
        except urllib.error.HTTPError as e:
            print(c, e.code)
            if e.code in (403, 429):
                stop.set()  # asked to slow down: stop, run again later
        except Exception as e:  # noqa: BLE001
            print(c, repr(e))

    with ThreadPoolExecutor(3) as ex:
        list(ex.map(one, todo))
    OUT.write_text(json.dumps(dict(sorted(live.items())), ensure_ascii=False, indent=1), encoding="utf-8")
    left = [c for c in html_countries if country_slug(c) and live.get(c, {}).get("checked") != today]
    print(f"{len(live)} countries, {sum(len(v['packages']) for v in live.values())} plans; left {len(left)}: {left}")


if __name__ == "__main__":
    main()
