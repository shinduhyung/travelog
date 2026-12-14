"""Locks the reviewed list: final names, categories, removals and key layout go
into the app data now. Texts follow later through apply.py.
"""
import json
import re
import sys

from apply import DATA, HERE, NAMES, render, spans
from review import REMOVE
from write import NATURE

sys.stdout.reconfigure(encoding='utf-8')
review = json.loads((HERE / 'review.json').read_text(encoding='utf8'))
source = DATA.read_text(encoding='utf8')
data = json.loads(source)
by_old = {r['old']: r for r in review}
gone = set(REMOVE.values())
out = []
for (a, b), x in reversed(list(zip(spans(source), data))):
    if x['name'] in gone:
        source = re.sub(r',\s*$', '', source[:a]) + source[b:]
        continue
    r = by_old.get(x['name'])
    if r:
        x = {**x, 'name': r['name'], 'attributes': r['attributes']}
        x.pop('locations', None)
        if r['attributes'][0] in NATURE or not x.get('city'):
            x.pop('city', None)
        if r['attributes'][0] in ('Island', 'Jungle', 'Sea'):
            x['locations'] = []
        source = source[:a] + render(x) + source[b:]
    out.append(x)
assert json.loads(source) == out[::-1]
names = [x['name'] for x in out]
assert all(names.count(r['name']) == 1 for r in review)  # older entries do share some names
DATA.write_text(source, encoding='utf8', newline='\n')
NAMES.write_text('[\n' + ',\n'.join(json.dumps(r['name'], ensure_ascii=False) for r in review) + '\n]\n', encoding='utf8', newline='\n')
new = {r['name'] for r in review}
print('entries', len(out), '| new', len(new), '| missing', new - set(names),
      '| countries', len({c for x in out if x['name'] in new for c in x['countriesIsoA3']}))
