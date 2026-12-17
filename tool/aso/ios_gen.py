"""App Store Connect metadata per locale: name, subtitle (30), keywords (100), promotional text (170), description.

  python tool/aso/ios_gen.py [locale ...]   # generate (Claude Haiku via deepseek_city.ask fallback)
  python tool/aso/ios_gen.py check          # validate + summary

Description = the reviewed Google Play full description (listings_v3.json if present, else v2).
Name = the Play title for that language. Output: tool/aso/ios_listings.json
"""
import json
import re
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / 'city_travel'))
import deepseek_city as ds  # noqa: E402

PLAY = json.loads((HERE / ('listings_v3.json' if (HERE / 'listings_v3.json').exists() else 'listings_v2.json')).read_text(encoding='utf-8'))
EVID = json.loads((HERE / 'ios_evidence.json').read_text(encoding='utf-8')) if (HERE / 'ios_evidence.json').exists() else {}
OUT = HERE / 'ios_listings.json'
EMOJI = re.compile('[\U0001F000-\U0001FAFF☀-➿⬀-⯿️]')

# App Store Connect locale -> (Play locale, language name)
LOC = {
    'ko': ('ko-KR', 'Korean'), 'fr-FR': ('fr-FR', 'French'), 'de-DE': ('de-DE', 'German'), 'it': ('it-IT', 'Italian'),
    'es-ES': ('es-ES', 'Spanish (Spain)'), 'es-MX': ('es-419', 'Spanish (Mexico / Latin America)'),
    'pt-BR': ('pt-BR', 'Brazilian Portuguese'), 'pt-PT': ('pt-PT', 'European Portuguese'), 'ru': ('ru-RU', 'Russian'),
    'id': ('id', 'Indonesian'), 'th': ('th', 'Thai'), 'vi': ('vi', 'Vietnamese'), 'pl': ('pl-PL', 'Polish'),
    'nl-NL': ('nl-NL', 'Dutch'), 'ms': ('ms', 'Malay'), 'ar-SA': ('ar', 'Arabic'), 'el': ('el-GR', 'Greek'),
    'ro': ('ro', 'Romanian'), 'hu': ('hu-HU', 'Hungarian'), 'cs': ('cs-CZ', 'Czech'),
}

SYSTEM = """You are a senior App Store Optimization specialist and native {name} copywriter for the Apple App Store.
App: "Travelog", a travel map where you mark visited countries, cities, flights and landmarks (also flight log, UNESCO sites, AI travel journal, travel stats, geography quizzes).
Return JSON: {{"subtitle": str, "keywords": str, "promo": str, "whats_new": str, "subtitle_en": English back-translation, "keywords_en": English gloss of the keywords, comma-separated}}.

How App Store search works (follow strictly):
- Apple indexes the app NAME, the SUBTITLE and the hidden KEYWORDS field, and combines single words across the three. The description is not indexed.
- A word that is already in the name or subtitle must NOT be repeated in the keywords (wasted space).

subtitle: MAX 30 characters. The strongest search phrase(s) for this app in {name} that are NOT already covered by the app name: first choice is the native phrase for "visited countries" (as people really search it), plus one more phrase if space allows. Natural wording and capitalisation for the language. No emojis, no "best/#1/free", no app name.
keywords: MAX 100 characters in total, comma-separated with NO spaces after commas. Mostly single words (2-word phrases only when the words make no sense apart). All in {name} unless locals truly search an English word. No word already in the name or subtitle, no duplicates, no singular+plural of the same word, no brand or other app names, no filler words like "app". Cover: places/been, world, scratch map, trip, journal/diary, flight log, city, UNESCO, landmark, bucket list/wishlist, stats, passport. Use as much of the 100 characters as you can (at least 85).
promo: MAX 170 characters. One or two natural sentences about what the user gets. No prices, rankings or other apps, no emojis.
whats_new: one short natural sentence meaning "Bug fixes and performance improvements."
Also return "terms_label": the usual {name} wording for "Terms of Use" (label only, no colon, no URL).{extra}

Use the EVIDENCE: real App Store search phrases in this storefront with our position (0 = not in the first 50) and the top apps with their number of ratings. Phrases whose top apps are the same kind of app and have many ratings are in real demand: put those words in the subtitle/keywords. Avoid words from phrases whose top apps are a different kind of app (lottery/scratch games, booking, navigation, live flight radar)."""


TERMS_URL = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/'
# The US storefront also indexes the Spanish (Mexico) keyword field, so half of it carries extra English words
# that did not fit in the en-US metadata (hidden field: Spanish-speaking users never see it).
EN_EXTRA = 'history,landmark,checklist,atlas,journey,memories,stats'
EXTRA = {'es-MX': '\nSPECIAL RULE for this locale: the keywords field must be at most 100 characters INCLUDING this exact tail, which you must '
                  'append unchanged at the end: ",' + EN_EXTRA + '". Fill the rest (about 35 characters) with the most important Spanish words.'}


PLAY_EVID = json.loads((HERE / 'evidence_v2.json').read_text(encoding='utf-8'))
REPORTS = {'ko': 'ko', 'fr-FR': 'fr', 'pt-PT': 'pt', 'pt-BR': 'pt', 'es-ES': 'es', 'es-MX': 'es', 'it': 'it'}


def evidence_text(loc):
    if len([r for r in EVID.get(loc, {}).values() if r['rank'] >= 0]) < 6:
        play = LOC[loc][0]
        if play in PLAY_EVID:   # Google Play search data for the same language
            return '(from Google Play search in this language)\n' + '\n'.join(
                '"%s": our rank %s; top apps: %s' % (q, r['rank'] or 'not in top 30', ' | '.join(r['titles'][:5]))
                for q, r in PLAY_EVID[play].items() if r['rank'] >= 0)
        if loc in REPORTS:      # keyword research notes (in Korean) from the per-language SEO report
            s = (HERE.parent.parent / 'outputs' / ('seo_report_%s_2026-11-12.md' % REPORTS[loc])).read_text(encoding='utf-8')
            return '(keyword research notes for Google Play in this language, written in Korean)\n' + s[s.index('## 2.'):s.index('## 4.')][:3500]
    lines = []
    for q, r in EVID.get(loc, {}).items():
        if r['rank'] < 0:
            continue
        lines.append('"%s": our position %s; top apps: %s' % (q, r['rank'] or 'not in first 50',
                                                           ' | '.join('%s (%s ratings)' % (a, b) for a, b in r['top'][:4])))
    return '\n'.join(lines) or '(no evidence collected)'


def words(s):
    return set(w for w in re.split(r'[\s,:&\-–·/]+', s.lower()) if len(w) > 1)


def problems(name, sub, kw, promo):
    errs = []
    if not 8 <= len(sub) <= 30:
        errs.append('subtitle is %d characters, must be <= 30: "%s"' % (len(sub), sub))
    if len(kw) > 100:
        errs.append('keywords are %d characters, must be <= 100' % len(kw))
    if len(kw) < 70:
        errs.append('keywords use only %d of 100 characters: add more relevant words' % len(kw))
    if ', ' in kw or ' ,' in kw:
        errs.append('keywords must not have spaces after commas')
    dup = (words(name) | words(sub)) & set(k.strip().lower() for k in kw.split(','))
    if dup:
        errs.append('keywords repeat words already in name/subtitle: ' + ', '.join(sorted(dup)))
    ks = [k.strip().lower() for k in kw.split(',') if k.strip()]
    if len(ks) != len(set(ks)):
        errs.append('duplicate keywords')
    if 'travelog' in (sub + kw).lower():
        errs.append('do not use the app name in subtitle or keywords')
    if not 30 <= len(promo) <= 170:
        errs.append('promo is %d characters, must be <= 170' % len(promo))
    if EMOJI.search(sub + kw + promo):
        errs.append('no emojis')
    return errs


def gen(loc):
    play, name = LOC[loc]
    title = PLAY[play]['title']
    user = 'App name in this language (fixed): %s\nGoogle Play short description for reference: %s\n\nEVIDENCE (%s App Store):\n%s' % (
        title, PLAY[play]['short'], name, evidence_text(loc))
    problem = ''
    for _ in range(5):
        r = ds.ask(SYSTEM.format(name=name, extra=EXTRA.get(loc, '')), user + problem, max_tokens=4000)
        sub, kw, promo = (str(r.get(k, '')).strip() for k in ('subtitle', 'keywords', 'promo'))
        kw = re.sub(r'\s*,\s*', ',', kw).strip(',')
        errs = problems(title, sub, kw, promo)
        if not errs:
            break
        problem = '\n\nYour previous answer broke the rules: ' + '; '.join(errs) + '. Fix it and return the full JSON again.'
    item = {'name': title, 'subtitle': sub, 'keywords': kw, 'promo': promo, 'whats_new': str(r.get('whats_new', '')).strip(),
            'description': PLAY[play]['full'] + '\n\n' + (str(r.get('terms_label', '')).strip(' :') or 'Terms of Use') + ': ' + TERMS_URL,
            'subtitle_en': r.get('subtitle_en', ''), 'keywords_en': r.get('keywords_en', '')}
    if errs:
        item['errors'] = errs
    return loc, item


def check():
    data = json.loads(OUT.read_text(encoding='utf-8'))
    out = []
    for loc, v in data.items():
        errs = problems(v['name'], v['subtitle'], v['keywords'], v['promo'])
        if len(v['name']) > 30:
            errs.append('NAME>30')
        if len(v['description']) > 4000:
            errs.append('DESC>4000')
        out.append('%-6s name %2d | sub %2d | kw %3d | promo %3d | desc %4d | %s\n       sub: %s  [%s]\n       kw : %s\n       EN : %s' % (
            loc, len(v['name']), len(v['subtitle']), len(v['keywords']), len(v['promo']), len(v['description']),
            '; '.join(errs) or 'ok', v['subtitle'], v.get('subtitle_en', ''), v['keywords'], v.get('keywords_en', '')))
    sys.stdout.buffer.write(('\n'.join(out) + '\n').encode('utf-8'))


def main():
    if sys.argv[1:2] == ['check']:
        return check()
    data = json.loads(OUT.read_text(encoding='utf-8')) if OUT.exists() else {}
    todo = sys.argv[1:] or [l for l in LOC if l not in data]
    with ThreadPoolExecutor(8) as pool:
        for loc, item in pool.map(gen, todo):
            data[loc] = item
            OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding='utf-8')
            sys.stdout.write('%s %d/%d/%d %s\n' % (loc, len(item['subtitle']), len(item['keywords']), len(item['promo']),
                                                   ('!! ' + '; '.join(item['errors'])) if item.get('errors') else 'ok'))
            sys.stdout.flush()


if __name__ == '__main__':
    main()
