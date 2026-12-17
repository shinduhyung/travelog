"""Second pass over listings_v2.json: natural short descriptions without the brand name, and no English words left
in non-Latin listings.  python tool/aso/fix_shorts_v2.py [locale ...]"""
import re
import sys
from concurrent.futures import ThreadPoolExecutor

import gen_listings_v2 as g

SYS = """You are a native {name} App Store copywriter. Return JSON {{"short": str, "short_en": literal English back-translation}}.
Write the Google Play SHORT description (MAX 80 characters, count every character) for the travel app Travelog.
- Do NOT include the app name "Travelog" (it is already shown right above as the title).
- One natural, grammatical phrase or sentence a native marketer would write. One consistent voice (address the user, or neutral) - never mix "I" and "you".
- It must contain, in natural native form: (1) the phrase people search for "visited countries", (2) the phrase for "travel map" exactly as used in the app title words given, and if space allows (3) one more benefit (cities, flights, or watching your world map fill in).
- Most important phrase within the first 30 characters.
- No emojis, no ALL CAPS, no "best/#1/free", no call to download, no other app names, no English words.
""" + g.RULES

FULLFIX = """You are a native {name} editor. Return JSON {{"full": str}}.
The store listing below still contains English words ({words}). Replace each with the natural {name} expression, changing nothing else
(same sections, bullets, facts, length). Only "Travelog", "UNESCO" and "AI" may stay in Latin letters."""


def fix(loc):
    name = g.GEN[loc][0]
    data = g.load(g.OUT)[loc]
    user = 'App title: %s\nCurrent draft (improve it): %s\n\nEVIDENCE (real Play search phrases, our rank, top apps):\n%s' % (
        data['title'], data['short'], g.evidence_text(loc))
    problem = ''
    for _ in range(4):
        r = g.ds.ask(SYS.format(name=name), user + problem, max_tokens=3000)
        s = str(r.get('short', '')).strip()
        errs = []
        if not 25 <= len(s) <= 80:
            errs.append('short is %d characters, must be 25-80: "%s"' % (len(s), s))
        if 'travelog' in s.lower():
            errs.append('must not contain the app name')
        if g.EMOJI.search(s):
            errs.append('no emojis')
        if not errs:
            break
        problem = '\n\nPrevious answer broke the rules: ' + '; '.join(errs) + '. Fix and return JSON again.'
    out = {'short': s, 'short_en': r.get('short_en', '')}
    latin = sorted(set(w for w in re.findall(r'[A-Za-z]{4,}', data['full']) if w not in ('Travelog', 'UNESCO')))
    if latin and loc.split('-')[0] in ('ru', 'th', 'ar', 'el', 'sr', 'bg'):
        r2 = g.ds.ask(FULLFIX.format(name=name, words=', '.join(latin)), data['full'], max_tokens=10000)
        f = str(r2.get('full', '')).strip()
        if 0.85 * len(data['full']) <= len(f) <= 4000 and not g.EMOJI.search(f):
            out['full'] = f
    return loc, out


def main():
    todo = sys.argv[1:] or list(g.GEN)
    data = g.load(g.OUT)
    with ThreadPoolExecutor(8) as pool:
        for loc, out in pool.map(fix, todo):
            data[loc].update(out)
            data[loc].pop('errors', None)
            g.save(g.OUT, data)
    # Brazilian Portuguese: "raspadinha" is a lottery scratch card; use the neutral wording
    for loc in ('pt-BR',):
        for k in ('short', 'full'):
            data[loc][k] = data[loc][k].replace('de raspadinha', 'de raspar').replace('raspadinha', 'de raspar')
    g.save(g.OUT, data)


if __name__ == '__main__':
    main()
