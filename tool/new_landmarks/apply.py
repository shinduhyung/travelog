"""Puts review.json and written.json into assets/all_landmarks.json and the
new-landmark name list. Landmarks without a checked text are listed, not guessed.
"""
import json
import re
import sys
import time
import urllib.request
from pathlib import Path

from review import REMOVE
from write import NATURE, natural

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DATA = ROOT / 'assets/all_landmarks.json'
NAMES = ROOT / 'assets/new_landmarks_2026_12.json'
UNITS = {'Q11573': 1, 'Q828224': 1000, 'Q3710': .3048, 'Q253276': 1609.344,
         'Q712226': 1, 'Q35852': .01, 'Q25343': 1e-6, 'Q232291': 2.58999, 'Q81292': .00404686}
MEASURE = {'height': ('P2044', {'Mountain'}, 1), 'area': ('P2046', {'Lake'}, 1), 'length': ('P2043', {'River'}, 1000)}

SHARED = {'High Tatras': ['SVK', 'POL'], 'Beagle Channel': ['ARG', 'CHL']}
# Checked by hand. None: the claim covers a park or a whole range, not this mountain or lake.
BY_HAND = {
    **{n: None for n in ('Durmitor National Park', 'High Tatras', 'Abisko National Park', 'Flinders Ranges', 'Khyber Pass',
                         'Jungfraujoch', 'Waterton Lakes National Park', 'Lake District', 'Masurian Lakes', 'Ounianga Lakes',
                         'Kolsai Lakes', 'Sete Cidades')},
    'The Pitons': ('height', '798'), 'Pico Cão Grande': ('height', '663'), 'Ouzoud Falls': ('height', '110'),
    "Dunn's River Falls": ('height', '55'), 'Krka National Park': ('height', '46'), 'Tumpak Sewu Waterfall': ('height', '120'),
    'Düden Waterfalls': ('height', '40'), 'Huka Falls': ('height', '11'),
}


def facts(qids):
    """Height, area and length claims from Wikidata, cached."""
    cache = HERE / 'wikidata.json'
    have = json.loads(cache.read_text(encoding='utf8')) if cache.exists() else {}
    need = [q for q in qids if q not in have]
    for i in range(0, len(need), 50):
        url = ('https://www.wikidata.org/w/api.php?action=wbgetentities&format=json&props=claims&ids='
               + '|'.join(need[i:i + 50]))
        data = json.load(urllib.request.urlopen(
            urllib.request.Request(url, headers={'User-Agent': 'landmark-data-script/1.0'}), timeout=60))
        for q, e in data['entities'].items():
            have[q] = {p: [c['mainsnak']['datavalue']['value'] for c in e.get('claims', {}).get(p, [])
                           if c['rank'] != 'deprecated' and 'datavalue' in c['mainsnak']]
                       for p in ('P2044', 'P2046', 'P2043')}
        time.sleep(2)
    cache.write_text(json.dumps(have), encoding='utf8')
    return have


def measure(values, scale):
    for v in values:
        unit = UNITS.get(v['unit'].rsplit('/', 1)[-1])
        if unit:
            n = float(v['amount']) * unit / scale
            return str(round(n)) if n >= 10 else f'{n:.2f}'.rstrip('0').rstrip('.')


def spans(text):
    """Start and end of every entry, so the other entries keep their bytes."""
    decoder, at, out = json.JSONDecoder(), text.index('[') + 1, []
    while True:
        at = text.find('{', at)
        if at < 0:
            return out
        _, end = decoder.raw_decode(text, at)
        out.append((at, end))
        at = end


def render(entry):
    return '{\n' + ',\n'.join(f'    {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}' for k, v in entry.items()) + '\n  }'


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    review = json.loads((HERE / 'review.json').read_text(encoding='utf8'))
    written = json.loads((HERE / 'written.json').read_text(encoding='utf8'))
    wiki = json.loads((HERE / 'wiki.json').read_text(encoding='utf8'))
    source = DATA.read_text(encoding='utf8')
    data, where, changed = json.loads(source), spans(source), {}
    assert len(data) == len(where)
    at = {x['name']: i for i, x in enumerate(data)}
    numbers = facts([wiki[r['old']]['qid'] for r in review if (wiki.get(r['old']) or {}).get('qid')
                     and any(set(r['attributes']) & kinds for _, kinds, _ in MEASURE.values())])
    left = []
    for r in review:
        i = at[r['old']] if r['old'] in at else at[r['name']]
        old, text = data[i], written.get(r['name'])
        if not text:
            left.append(r['name'])
            continue
        new = {k: old[k] for k in ('latitude', 'longitude', 'global_rank', 'local_rank', 'attribute_rank', 'countriesIsoA3')}
        new = {'name': r['name'], **new}
        for key, (prop, kinds, scale) in MEASURE.items():
            if set(r['attributes']) & kinds:
                value = measure(numbers.get((wiki.get(r['old']) or {}).get('qid'), {}).get(prop, []), scale)
                if value:
                    new[key] = value
        kind = r['attributes'][0]
        if kind == 'Falls' and text.get('height_m'):
            new['height'] = str(round(float(text['height_m'])))
        if r['name'] in BY_HAND:
            for key in MEASURE:
                new.pop(key, None)
            if BY_HAND[r['name']]:
                new[BY_HAND[r['name']][0]] = BY_HAND[r['name']][1]
        if kind not in NATURE:
            new['city'] = re.sub(r'\s*[,(].*', '', text['city']).strip()
        if r['name'] in SHARED:
            new['countriesIsoA3'] = SHARED[r['name']]
        new['attributes'] = r['attributes']
        new['overview'] = text['overview'].strip()
        if not natural(r['attributes']):
            new['history_significance'] = text['history_significance'].strip()
        new['highlights'] = '\n'.join(h.strip().rstrip('.') + '.' for h in text['highlights'])
        if kind in ('Island', 'Jungle', 'Sea'):
            new['locations'] = []
        if old.get('hideFromCountryDetail'):
            new['hideFromCountryDetail'] = True
        data[i] = changed[i] = new
    for i in sorted(changed, reverse=True):
        a, b = where[i]
        source = source[:a] + render(changed[i]) + source[b:]
    assert json.loads(source) == data
    gone = set(REMOVE.values())
    for (a, b), x in sorted(zip(spans(source), data), key=lambda p: -p[0][0]):
        if x['name'] in gone:
            source = re.sub(r',\s*$', '', source[:a]) + source[b:]
    data = [x for x in data if x['name'] not in gone]
    assert json.loads(source) == data
    tmp = DATA.with_suffix('.tmp')
    tmp.write_text(source, encoding='utf8', newline='\n')
    for attempt in range(30):
        try:
            tmp.replace(DATA)
            break
        except OSError:  # another program is reading it
            time.sleep(1)
    else:
        sys.exit('all_landmarks.json stayed locked')
    NAMES.write_text(json.dumps([r['name'] for r in review], ensure_ascii=False, indent=2) + '\n', encoding='utf8', newline='\n')
    print('applied', len(review) - len(left), '| no checked text yet:', left)
