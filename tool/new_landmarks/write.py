"""Rewrites overview / history_significance / highlights / city for the added
landmarks in the app's house style, from Wikipedia -> written.json (resumes).

    python tool/new_landmarks/write.py [limit]
"""
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from threading import Lock

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'tool/city_travel'))
from deepseek_city import ask_claude  # noqa: E402

OUT = HERE / 'written.json'
# What the existing entries of each category carry, measured on assets/all_landmarks.json:
# built places always have city and history; nature has neither (falls and beaches have a city).
NATURE = {'Mountain', 'Volcano', 'Desert', 'Island', 'Lake', 'River', 'Sea', 'Canyon', 'Cave', 'Geothermal', 'Glacier',
          'Jungle', 'Unique Landscape'}
COMMON = """You write short landmark entries for a travel app, in plain English, so that they cannot be told apart from the entries already in it.
The source text tells you which place it is and gives the facts; take every date, number and name from it. It is often short, so you may add what any good guidebook says about this famous place (what you see there, what people do there), but no number, date or person that is not in the source. If you do not know the place well enough for that, or the source is about a different place, return null for that id.
Write for someone deciding whether to go. Skip trivia: spellings, word origins, translations of the name, rankings in magazines, hectares, administrative units, legal status, TV shows. No claims about safety, prices or opening times. Never comment on the source, the category, or how much is known.

Style: factual and calm. No marketing words, no "nestled", "stunning", "breathtaking", "must-see". No mention of Wikipedia or "the source". Never repeat an official World Heritage title or World Heritage wording ("outstanding universal value", "serial property", "inscribed", "cultural landscape of...").
If the name is a local word that does not say what the place is, the overview must make that clear in plain English.

Fields:
- overview: 1-2 sentences, 90-190 characters. Start with the thing itself ("A medieval fortress in Gwynedd, Wales."), not "X is a ...".
"""
BUILT = COMMON + """- history_significance: required, 1-2 sentences, 90-200 characters: when and by whom it was built or founded, and why it matters.
- highlights: exactly 3 items, each 20-50 characters, noun phrases naming concrete things a visitor sees there (a room, a view, an object, a part of the building), each ending with a full stop. Three different things, none already said in the overview.
- city: required. Only the name of the city or town it is in, or the nearest town or municipality, in its usual English form, without region or country.

Example: {"overview": "A medieval fortress in Gwynedd, Wales. It is famous for its polygonal towers and color-banded masonry.", "history_significance": "Built by Edward I in the late 13th century to control Wales. It is the traditional site for the investiture of the Prince of Wales.", "highlights": ["The Eagle Tower.", "The polygonal towers inspired by Constantinople.", "The Royal Welsh Fusiliers Museum."], "city": "Caernarfon"}

Return {"<id>": {"overview":..., "history_significance":..., "highlights":[...], "city":...}, ...} for every id."""
NATURAL = COMMON + """- highlights: exactly 3 items, each 25-65 characters: activities, views, wildlife or natural features a visitor goes for, each ending with a full stop. Three different things, none already said in the overview.
- city: only for type Falls or Beach: the nearest town, in its usual English form, without region or country. Otherwise null.
- height_m: only for type Falls: the total drop in metres as a whole number if the source gives it. Otherwise null.

Examples:
{"overview": "A volcano in Flores, Indonesia, famous for its three summit crater lakes that periodically change colors independently of each other.", "highlights": ["Sunrise trekking to see all three lakes.", "Observing the distinct turquoise, black and red colors.", "Local myths of spirits residing in the lakes."], "city": null, "height_m": null}
{"overview": "A massive active stratovolcano and the highest mountain in the U.S. state of Washington.", "highlights": ["The most glaciated peak in the contiguous USA.", "Dominates the Seattle skyline.", "Considered dangerous because of its lahars."], "city": null, "height_m": null}
{"overview": "The Pulpit Rock, a steep cliff which rises 604 meters above Lysefjorden. It has an almost flat top creating a famous viewing platform.", "highlights": ["Hiking the moderate trail to the cliff.", "Looking down the sheer drop into the fjord.", "Taking a fjord cruise to see the cliff from below."], "city": null, "height_m": null}
{"overview": "A dense tropical rainforest on the Indonesian island of Sumatra, known for its volcanic mountains and rare wildlife.", "highlights": ["Sumatran tigers and elephants.", "Misty mountain rainforests.", "Remote jungle trekking."], "city": null, "height_m": null}

Return {"<id>": {"overview":..., "highlights":[...], "city":..., "height_m":...}, ...} for every id."""


def natural(attributes):
    return attributes[0] in NATURE or attributes[0] in ('Falls', 'Beach')


def problems(v, attributes):
    if not isinstance(v, dict) or not isinstance(v.get('overview'), str) or not isinstance(v.get('highlights'), list):
        return 'shape'
    if attributes[0] not in NATURE and not isinstance(v.get('city'), str):
        return 'city'
    if not natural(attributes) and not 50 <= len(v.get('history_significance') or '') <= 300:
        return 'history'
    if not 60 <= len(v['overview']) <= 300 or len(v['highlights']) != 3:
        return 'length'
    if any(not isinstance(h, str) or not 6 <= len(h) <= 90 for h in v['highlights']):
        return 'highlights'
    text = ' '.join([v['overview'], v.get('history_significance') or '', *v['highlights']]).lower()
    for bad in ('wikipedia', 'source text', 'outstanding universal', 'serial property', 'inscribed', 'nestled', 'stunning',
                'breathtaking', 'must-see', 'further details', 'recorded', 'classed', 'spelled', 'hectares', 'its name', 'the name ',
                'literally'):
        if bad in text:
            return bad


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    review = json.loads((HERE / 'review.json').read_text(encoding='utf8'))
    wiki = json.loads((HERE / 'wiki.json').read_text(encoding='utf8'))
    rows = {x['name']: x for x in json.loads((ROOT / 'assets/all_landmarks.json').read_text(encoding='utf8'))}
    done = json.loads(OUT.read_text(encoding='utf8')) if OUT.exists() else {}
    todo = [r for r in review if r['name'] not in done and (wiki.get(r['old']) or {}).get('text')
            and wiki[r['old']]['match'] != 'far']
    if len(sys.argv) > 1:
        todo = todo[:int(sys.argv[1])]
    lock = Lock()

    def one(batch):
        system = NATURAL if natural(batch[0]['attributes']) else BUILT
        ask = {}
        for i, r in enumerate(batch):
            w = wiki[r['old']]
            row = rows.get(r['old']) or rows.get(r['name'])
            ask[str(i)] = {'landmark': r['name'], 'country': row['countriesIsoA3'][0], 'type': r['attributes'],
                           'article': w['title'], 'source': w['text'][:3500]}
        for _ in range(3):
            if not ask:
                return
            out = ask_claude(system, json.dumps(ask, ensure_ascii=False))
            if not isinstance(out, dict):
                continue
            with lock:
                for k in list(ask):
                    if k in out and (out[k] is None or not problems(out[k], batch[int(k)]['attributes'])):
                        done[batch[int(k)]['name']] = out[k]
                        del ask[k]
                OUT.write_text(json.dumps(done, ensure_ascii=False, indent=1), encoding='utf8')

    with ThreadPoolExecutor(4) as pool:
        groups = [[r for r in todo if natural(r['attributes']) == kind] for kind in (True, False)]
        list(pool.map(one, [g[i:i + 8] for g in groups for i in range(0, len(g), 8)]))
    print('written', sum(bool(v) for v in done.values()), 'of', len(review),
          '| wrong article:', [n for n, v in done.items() if not v],
          '| left:', [r['name'] for r in review if not done.get(r['name'])][:60])
