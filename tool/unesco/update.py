"""Bring assets/unesco_landmarks.json up to the official World Heritage List.

  python tool/unesco/update.py write      # DeepSeek: detailed texts from the official ones (resumable)
  python tool/unesco/update.py apply      # rebuild the asset and assets/social/unesco.json

Official data: data.unesco.org dataset whc001, saved as tool/unesco/whc001.json
(downloaded when missing; delete it to refresh).

Visit records are keyed by site NAME. Every rename goes into RENAMES here and
into lib/models/unesco_renames.dart, or users lose their records.
"""
import collections
import difflib
import html
import json
import math
import pathlib
import re
import sys
import threading
import unicodedata
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parents[2]
HERE = ROOT / 'tool/unesco'
ASSET = ROOT / 'assets/unesco_landmarks.json'
OFFICIAL = HERE / 'whc001.json'
TEXTS = HERE / 'texts.json'  # official id -> {overview, history_significance, highlights, city}
SHORT_NAMES = HERE / 'short_names.json'  # name -> on-screen name, only for long names
IDS = HERE / 'ids.json'  # app name -> official id
ORIGINAL = HERE / 'original_ids.json'  # sites listed before 2026-12; the others get a city from TEXTS
URL = 'https://data.unesco.org/api/explore/v2.1/catalog/datasets/whc001/exports/json'
MERGED = 'Archaeological Site of Panamá Viejo and Historic District of Panamá'
# Official ids of sites the old list carries under a name too different to match.
KNOWN = {"K'gari (Fraser Island)": '630', 'Tsingy de Bemaraha Strict Nature Reserve': '494',
         'Jesuit Missions of the Guaranis': '275'}


def read(path, default=None):
    return json.loads(path.read_text(encoding='utf8')) if path.exists() else default


def write_json(path, data, indent=1):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=indent) + '\n', encoding='utf8', newline='\n')


def clean(text):
    text = re.sub('[\u200b-\u200f\ufeff]', '', html.unescape(text or ''))
    text = ' '.join(re.sub('<[^>]+>', ' ', text).split())
    return re.sub(r"(?<=[.!?])[\s'\"{}\]`]{2,}$|(?<=[.!?])[{}\]`]$", '', text)  # stray JSON tail


def renames():
    source = (ROOT / 'lib/models/unesco_renames.dart').read_text(encoding='utf8')
    body = source[source.index('unescoRenames = {') + len('unescoRenames = {'):source.index('\n};')]
    body = re.sub(r'//[^\n]*', '', body)
    strings = [a or b for a, b in re.findall(r"'((?:[^'\\]|\\.)*)'|\"((?:[^\"\\]|\\.)*)\"", body)]
    return dict(zip(strings[::2], strings[1::2]))


def official():
    if not OFFICIAL.exists():
        urllib.request.urlretrieve(URL, OFFICIAL)
    return {str(s['id_no']): s for s in read(OFFICIAL)}


def norm(text):
    text = unicodedata.normalize('NFKD', clean(text)).encode('ascii', 'ignore').decode().lower()
    return ' '.join(t for t in re.sub(r'[^a-z0-9]+', ' ', text).split()
                    if t not in ('the', 'of', 'and', 'in', 'its'))


def point(site):
    p = site.get('geo_point_2d') or site.get('coordinates')
    return (p['lat'], p['lon']) if p else None


def km(p, q):
    if not p or not q:
        return 1e9
    a, b, c, d = map(math.radians, (*p, *q))
    return 6371 * math.acos(max(-1, min(1, math.sin(a) * math.sin(c) + math.cos(a) * math.cos(c) * math.cos(d - b))))


def match(app, sites):
    """App name -> official id, one to one. Saved so later runs don't depend on names."""
    ids = read(IDS, {})
    if ids:
        return ids
    pairs = []
    for x in app:
        if x['name'] == MERGED:
            continue
        nx = norm(x['name'])
        tx = set(nx.split())
        for i, y in sites.items():
            ny = norm(y['name_en'])
            ty = set(ny.split())
            r = max(difflib.SequenceMatcher(None, nx, ny).ratio() if tx & ty else 0,
                    len(tx & ty) / len(tx | ty))
            d = km((x['latitude'], x['longitude']), point(y))
            score = (r * 2 + (0.6 if str(y['date_inscribed'])[:4] == x['inscription'] else 0)
                     + (0.6 if d < 50 else 0.3 if d < 300 else 0))
            if x['name'] in KNOWN:
                score = 99 if KNOWN[x['name']] == i else 0
            if r > 0.95 or score > 1.5:
                pairs.append((score, x['name'], i))
    taken = set()
    for _, name, i in sorted(pairs, reverse=True):
        if name not in ids and i not in taken:
            ids[name] = i
            taken.add(i)
    missing = [x['name'] for x in app if x['name'] not in ids and x['name'] != MERGED]
    assert not missing, missing
    write_json(IDS, ids)
    return ids


def components(site):
    raw = site.get('components_list') or []
    if isinstance(raw, str):
        try:
            raw = json.loads(raw)
        except ValueError:
            return []
    return [c for c in raw if c.get('name') and c.get('latitude') is not None and c.get('longitude') is not None]


CITIES = None


def near_cities(site):
    global CITIES
    CITIES = CITIES or read(ROOT / 'assets/cities15000.json')
    here = point(site)
    close = sorted(((km(here, (c['latitude'], c['longitude'])), c['name'], c['population'])
                    for c in CITIES if abs(c['latitude'] - here[0]) < 8
                    and (not site['iso_codes'] or c['country_code'] in site['iso_codes'])), key=lambda t: t[0])
    big = sorted(close[:60], key=lambda t: -t[2])[:5]
    return list(dict.fromkeys(t[1] for t in close[:4] + big))


SYSTEM = """You write the texts of a UNESCO World Heritage site page in a travel app.
Use ONLY facts found in the input. Never add dates, numbers or names from memory.
Plain, vivid English for a curious traveller. No bureaucratic wording: never mention
criteria, "Outstanding Universal Value", "State Party", inscription or protection law.
Do not start with "This site". No markdown.

Return one JSON object with:
"overview": 4-5 sentences (450-650 characters): what it is, where it is, what you see there.
"history_significance": 4-6 sentences (500-750 characters): who made or shaped it, when,
  how it developed and why it matters in the world. For natural sites: geology, species, ecology.
"highlights": 3-4 sentences (250-400 characters) naming the concrete places, structures,
  landscapes or species worth seeing.
"city": only when "nearby_cities" is given: the one a traveller would use as the base,
  written exactly as listed; if the site is far from all of them, the region or province name."""


def write_texts():
    sys.path.insert(0, str(ROOT / 'tool/city_travel'))
    import deepseek_city
    deepseek_city.ask_claude = lambda *_: sys.exit('DeepSeek is out of balance or refused the key')

    sites = official()
    app = read(ASSET)
    match(app, sites)
    existing = set(read(ORIGINAL))
    done = read(TEXTS, {})
    lock = threading.Lock()

    def one(item):
        i, y = item
        data = {'name': clean(y['name_en']), 'countries': y['states_names'], 'category': y['category'],
                'inscribed': str(y['date_inscribed'])[:4],
                'description': clean(y['description_en'] or y['short_description_en']),
                'evaluation': clean(y['justification_en'])[:4500],
                'parts': [clean(c['name']) for c in components(y)][:25]}
        if i not in existing:
            data['nearby_cities'] = near_cities(y)
        for _ in range(4):
            try:
                out = deepseek_city.ask(SYSTEM, json.dumps(data, ensure_ascii=False), 2000)
            except (Exception, SystemExit) as e:
                print(i, str(e)[:120], flush=True)
                continue
            fields = ('overview', 'history_significance', 'highlights')
            if (all(isinstance(out.get(f), str) and len(out[f]) > 120 for f in fields)
                    and ('nearby_cities' not in data or out.get('city'))):
                with lock:
                    done[i] = {f: clean(out[f]) for f in (*fields, 'city') if out.get(f)}
                    write_json(TEXTS, done)
                return
        print('FAILED', i, data['name'], flush=True)

    todo = [(i, y) for i, y in sites.items() if i not in done]
    print(len(todo), 'to write', flush=True)
    with ThreadPoolExecutor(12) as pool:
        list(pool.map(one, todo))
    print(len(done), 'of', len(sites), 'written')


def iso3_table(app, ids, sites):
    seen = collections.defaultdict(collections.Counter)
    for x in app:
        y = sites.get(ids.get(x['name']))
        if y and len(x['countriesIsoA3']) == 1 and len(y['iso_codes'] or []) == 1:
            seen[y['iso_codes'][0]][x['countriesIsoA3'][0]] += 1
    table = {k: v.most_common(1)[0][0] for k, v in seen.items()}
    for f in read(ROOT / 'assets/custom.geo.json')['features']:
        p = f['properties']
        if p.get('iso_a2_eh') not in (None, '-99'):
            table.setdefault(p['iso_a2_eh'], p.get('iso_a3_eh'))
    return table


def swap(path, text):
    """Replaces the file whole: Windows may refuse to truncate one another process has mapped."""
    temp = path.with_suffix('.tmp')
    temp.write_text(text, encoding='utf8', newline='\n')
    temp.replace(path)


def apply():
    """Sites without a written text keep their old one (new sites: the official description)."""
    sites = official()
    app = read(ASSET)
    ids = match(app, sites)
    texts = read(TEXTS, {})
    original = set(read(ORIGINAL))
    renamed = renames()
    iso3 = iso3_table(app, ids, sites)
    old = {x['name']: x for x in app}
    new_ids = {**ids, **{renamed.get(n, n): i for n, i in ids.items()}}
    merged_places = old.get(MERGED, {}).get('locations') or []

    out = []
    for x in app:
        if x['name'] == MERGED:
            continue
        x = dict(x)
        x['name'] = renamed.get(x['name'], x['name'])
        i = new_ids[x['name']]
        y = sites[i]
        x['inscription'] = str(y['date_inscribed'])[:4]
        x['type'] = y['category']
        # Codes are only added: the app also tags territories UNESCO does not list.
        x['countriesIsoA3'] += [c for c in (iso3[k] for k in y['iso_codes'] or []) if c not in x['countriesIsoA3']
                                and x['name'] in ('iSimangaliso Wetland Park – Maputo National Park',
                                                  'Phong Nha-Ke Bang National Park and Hin Nam No National Park')]
        if x['name'] == 'The Colonial Transisthmian Route of Panamá':
            have = {p['name'] for p in x.get('locations') or []}
            extra = merged_places or [{'name': 'Panamá Viejo', 'latitude': 9.0067, 'longitude': -79.4855}]
            x['locations'] = (x.get('locations') or []) + [p for p in extra if p['name'] not in have]
        out.append(x)

    used = set(new_ids[x['name']] for x in out)
    for i, y in sites.items():
        if i in used:
            continue
        lat, lon = point(y)
        parts = components(y)
        places = []
        if len(parts) > 1:
            seen = set()
            for c in parts[:30]:
                name = clean(c['name'])
                if name not in seen:
                    seen.add(name)
                    places.append({'name': name, 'latitude': round(c['latitude'], 5),
                                   'longitude': round(c['longitude'], 5)})
        out.append({'name': clean(y['name_en']), 'type': y['category'], 'latitude': round(lat, 4),
                    'longitude': round(lon, 4), 'countriesIsoA3': [iso3[k] for k in y['iso_codes']],
                    'city': near_cities(y)[0], 'overview': clean(y['short_description_en']), 'inscription': str(y['date_inscribed'])[:4],
                    'locations': places})
        new_ids[out[-1]['name']] = i

    for x in out:
        i = new_ids[x['name']]
        t = texts.get(i, {})
        for field in ('overview', 'history_significance', 'highlights'):
            if field in t:
                x[field] = t[field]
        if t.get('city') and i not in original:
            x['city'] = t['city']
    short = read(SHORT_NAMES, {})
    stale = set(short) - {x['name'] for x in out}
    assert not stale, ('short_names.json has names no site uses', stale)
    for x in out:
        x.pop('short_name', None)
        if x['name'] in short:
            x['short_name'] = short[x['name']]

    missing = sum(i not in texts for i in sites)
    if missing:
        print(missing, 'sites still without detailed texts: run "write", then "apply" again')

    names = [x['name'] for x in out]
    assert len(out) == len(sites) == len(set(names)), (len(out), len(sites), len(set(names)))
    text = json.dumps(out, ensure_ascii=False, indent=2)
    # Country codes and component places stay on one line each, as the file always had them.
    text = re.sub(r'\[\s+("[A-Z]{3}"(?:,\s+"[A-Z]{3}")*)\s+\]', lambda m: '[' + re.sub(r',\s+', ', ', m[1]) + ']', text)
    text = re.sub(r'\{\s+("name": .*?),\s+("latitude": [^,\n]+),\s+("longitude": [^\n]+?)\s+\}', r'{ \1, \2, \3 }', text)
    swap(ASSET, text + '\n')
    write_json(IDS, {x['name']: new_ids[x['name']] for x in out})
    social = {x['name']: [x['countriesIsoA3'][0], x['type'], round(x['latitude'], 2),
                          round(x['longitude'], 2), x['inscription']] for x in out}
    swap(ROOT / 'assets/social/unesco.json',
         json.dumps(social, ensure_ascii=False, separators=(',', ':')))
    print(len(out), 'sites written')


if __name__ == '__main__':
    {'write': write_texts, 'apply': apply}[sys.argv[1]]()
