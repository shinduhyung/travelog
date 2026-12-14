"""Wikipedia text and Wikidata facts for the newly added landmarks -> wiki.json (resumes).

The article is matched by name and must lie near the landmark's coordinates, so
a namesake elsewhere is never used. Unmatched names are listed for review.
"""
import json
import math
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = HERE / 'wiki.json'
API = 'https://en.wikipedia.org/w/api.php?'


def get(params):
    """One polite request: a pause every time, and the server's own wait on 429."""
    for attempt in range(8):
        time.sleep(5)
        try:
            url = API + urllib.parse.urlencode(dict(params, format='json', formatversion=2, maxlag=5))
            request = urllib.request.Request(url, headers={'User-Agent': 'landmark-data-script/1.0'})
            data = json.load(urllib.request.urlopen(request, timeout=40))
            if 'error' not in data:
                return data
            error = RuntimeError(data['error'])
            time.sleep(10)
        except urllib.error.HTTPError as e:
            error = e
            time.sleep(max(30, int(e.headers.get('Retry-After') or 0)) * (attempt + 1))
        except OSError as e:
            error = e
            time.sleep(10)
    raise error


def km(a, b, c, d):
    p = math.pi / 180
    h = math.sin((c - a) * p / 2) ** 2 + math.cos(a * p) * math.cos(c * p) * math.sin((d - b) * p / 2) ** 2
    return 12742 * math.asin(math.sqrt(min(1, h)))


def near(page, row, limit):
    c = (page.get('coordinates') or [None])[0]
    return c and km(row['latitude'], row['longitude'], c['lat'], c['lon']) <= limit


def usable(page):
    return not page.get('missing') and 'disambiguation' not in page.get('pageprops', {})


def limit(row):
    big = {'Sea', 'River', 'Desert', 'Jungle', 'Mountain', 'Lake', 'Unique Landscape', 'Island', 'Canyon'}
    return 250 if big & set(row['attributes']) else 40


def by_title(rows):
    """Exact-name articles, 50 per request."""
    out = {}
    for i in range(0, len(rows), 50):
        part = rows[i:i + 50]
        q = get(dict(action='query', redirects=1, prop='coordinates|pageprops', colimit=500,
                     titles='|'.join(r['name'] for r in part)))['query']
        step = {x['from']: x['to'] for k in ('normalized', 'redirects') for x in q.get(k, [])}
        found = {p['title']: p for p in q['pages']}
        for r in part:
            t = r['name']
            for _ in range(3):
                t = step.get(t, t)
            if t in found and usable(found[t]):
                out[r['name']] = found[t]
    return out


def by_search(row):
    q = get(dict(action='query', generator='search', gsrsearch=row['name'], gsrlimit=5,
                 prop='coordinates|pageprops', colimit=500)).get('query', {})
    for p in sorted(q.get('pages', []), key=lambda p: p['index']):
        if usable(p) and near(p, row, limit(row)):
            return p


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    review = json.loads((HERE / 'review.json').read_text(encoding='utf8'))
    data = {x['name']: x for x in json.loads((ROOT / 'assets/all_landmarks.json').read_text(encoding='utf8'))}
    # looked up by the first list's name, which follows the article titles more closely
    rows = [{**data[r['name']], 'name': r['old'], 'new': r['name']} for r in review]
    done = json.loads(OUT.read_text(encoding='utf8')) if OUT.exists() else {}
    todo = [r for r in rows if not (done.get(r['name']) or {}).get('text')]
    exact = by_title(todo)
    print('exact titles', len(exact), 'of', len(todo), flush=True)
    for n, row in enumerate(todo):
        page, how = exact.get(row['name']), 'near'
        if not page or not near(page, row, limit(row)):
            other = by_search(row)
            if other:
                page = other
            elif page:
                how = 'far' if page.get('coordinates') else 'no-coordinates'
        if n % 10 == 0:
            OUT.write_text(json.dumps(done, ensure_ascii=False, indent=1), encoding='utf8')
        done[row['name']] = page and {'title': page['title'], 'match': how,
                                      'qid': page.get('pageprops', {}).get('wikibase_item')}
    print('matched, reading introductions', flush=True)
    need = sorted({v['title'] for v in done.values() if v and len(v.get('text', '')) < 80})
    intro = {}
    for i in range(0, len(need), 20):
        q = get(dict(action='query', prop='extracts', exintro=1, explaintext=1, exlimit=20,
                     titles='|'.join(need[i:i + 20])))['query']
        intro.update({p['title']: p.get('extract', '') for p in q['pages']})
    for v in done.values():
        if v and v['title'] in intro:
            v['text'] = intro[v['title']][:5000]
    OUT.write_text(json.dumps(done, ensure_ascii=False, indent=1), encoding='utf8')
    print('short text:', [n for n, v in done.items() if v and len(v.get('text', '')) < 250])
    print('matched', sum(bool(v) for v in done.values()), 'of', len(done))
    print('no article:', [n for n, v in done.items() if not v])
    print('check:', [(n, v['title'], v['match']) for n, v in done.items() if v and (v['title'] != n or v['match'] != 'near')])
