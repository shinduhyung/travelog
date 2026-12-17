"""Google Play listing text v2 (short + full) per locale, built on real Play-search evidence.

  python tool/aso/gen_listings_v2.py phrases     # 1. native search phrases per locale (DeepSeek)
  python tool/aso/gen_listings_v2.py evidence    # 2. scrape Play search for each phrase (rank + top titles)
  python tool/aso/gen_listings_v2.py generate [locale ...]   # 3. write short/full (DeepSeek) / assemble report drafts
  python tool/aso/gen_listings_v2.py check       # 4. validate + summary table

Titles are NOT changed: they are copied from listings.json (what is live in Play Console).
Output: tool/aso/listings_v2.json  {locale: {title, short, full, short_en, keywords}}
"""
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE.parent / 'city_travel'))
import deepseek_city as ds  # noqa: E402

OLD = json.loads((HERE / 'listings.json').read_text(encoding='utf-8'))
OUT = HERE / 'listings_v2.json'
PHRASES = HERE / 'phrases_v2.json'
EVID = HERE / 'evidence_v2.json'
PKG = 'com.ahnlee.jidoapp'

EN_SHORT = "Travel tracker & scratch map: mark visited countries on your own travel map"
EN_FULL = """Travelog is a travel map tracker for every place you've been. Mark your visited countries, cities, flights and landmarks on your travel map and watch the world fill in with each trip. It works as a travel tracker, a digital scratch map and a travel journal in one app.

Whether you have been to 5 countries or 150, Travelog shows how much of the world you have seen and what is still on your bucket list.

Visited Countries Map
- Tap a country to mark it as visited, lived in, or on your wishlist
- See your countries visited count and the share of the world and of each continent you have covered
- Go deeper with visited states, provinces and regions inside each country
- Color in the world like a scratch map that is always in your pocket, with your own map colors and styles

Cities and Places You've Been
- Log visited cities and see each one pinned on your travel map
- Browse capitals, city rankings and facts about the places you have been
- Save cities and countries to a wishlist for your travel bucket list

Flight Log and Flight Map
- Keep a flight log of every flight you have taken
- See all your routes drawn on a flight map
- Flight stats cover total distance, longest and shortest flight, airlines, aircraft and airports

Landmarks and UNESCO World Heritage
- Check off 9,500+ landmarks, from world wonders to museums, mountains and bridges
- Track 1,200+ UNESCO World Heritage sites you have visited on a map
- Earn travel badges as your collection grows

AI Travel Journal
- Add your photos and let AI organize them into a travel journal for each trip
- Keep trip logs and itineraries together as a travel diary
- Look back at past trips on a calendar

Travel Stats
- Countries visited, continents, cities, flights and distance in one overview
- See your travels by geography, climate, population, economy and more
- Find out your traveler type from the places you have been

Games and Friends
- Play a daily quiz, flag quiz, airport code quiz and other geography games
- Add friends, compare visited countries and challenge them to duels
- Share your travel map, flights and badges as images

Who Travelog Is For
- Travelers who want one travel tracker for countries, cities, flights and memories
- Country counters working toward every country in the world
- Frequent flyers who want a simple flight log
- Anyone who has asked "where have I been?" and wanted a map as the answer

Privacy and Permissions
- Photos and camera: used only for the pictures you choose to add to your trips and memos
- Location: optional, used to show nearby places and location-based travel features
- Notifications: optional, and you can turn them off at any time

Call it my travel map, my scratch map or my travel log: it all lives in Travelog. Start with the countries you have visited, add your flights, and see how much of the world you have been to."""

PRIVACY_EN = EN_FULL[EN_FULL.index('Privacy and Permissions'):EN_FULL.index('\n\nCall it my travel map')]

# locale -> (language name, Play gl country, note)
GEN = {
    'de-DE': ('German', 'DE', 'Use informal "du".'),
    'ru-RU': ('Russian', 'RU', ''),
    'id': ('Indonesian', 'ID', ''),
    'th': ('Thai', 'TH', ''),
    'vi': ('Vietnamese', 'VN', ''),
    'pl-PL': ('Polish', 'PL', ''),
    'nl-NL': ('Dutch', 'NL', ''),
    'ms': ('Malay', 'MY', ''),
    'ar': ('Arabic (Modern Standard)', 'SA', ''),
    'el-GR': ('Greek', 'GR', ''),
    'ro': ('Romanian', 'RO', ''),
    'sr': ('Serbian (Cyrillic script)', 'RS', ''),
    'hu-HU': ('Hungarian', 'HU', ''),
    'cs-CZ': ('Czech', 'CZ', ''),
    'bg': ('Bulgarian', 'BG', ''),
}
# locales whose draft comes from the per-language SEO report (outputs/seo_report_<code>_...md)
REPORT = {'ko-KR': ('ko', 'Korean'), 'fr-FR': ('fr', 'French'), 'pt-PT': ('pt', 'European Portuguese'),
          'es-ES': ('es', 'Spanish (Spain)'), 'it-IT': ('it', 'Italian')}
# adapted from a report draft
ADAPT = {'pt-BR': ('pt-PT', 'Brazilian Portuguese'), 'es-419': ('es-ES', 'neutral Latin American Spanish')}

CONCEPTS = ['visited countries / countries visited', 'visited countries map', 'travel map', 'my travel map',
            'scratch map (scratch-off world map)', 'travel tracker', 'places I have been', 'flight log / my flights',
            'travel journal / travel diary', 'visited cities']

EMOJI = re.compile('[\U0001F000-\U0001FAFF☀-➿⬀-⯿️]')


def load(p):
    return json.loads(p.read_text(encoding='utf-8')) if p.exists() else {}


def save(p, d):
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding='utf-8')


# ---------- 1. phrases
def phrases_one(loc):
    name = GEN[loc][0]
    r = ds.ask(
        'You are a native ' + name + ' speaker who knows how people search app stores. Return JSON {"phrases": [..]}.',
        'For a travel app that colors visited countries on a world map, list the short search queries (1-3 words, '
        'lowercase, the way people really type them into Google Play in ' + name + ') for these concepts, 2 natural '
        'variants each where they exist: ' + '; '.join(CONCEPTS) + '. Only ' + name + ' queries, no English unless '
        'locals really search the English word. 14-18 phrases total, no duplicates.', max_tokens=3000)
    return loc, [str(x).strip().lower() for x in r.get('phrases', []) if str(x).strip()][:18]


def cmd_phrases():
    d = load(PHRASES)
    with ThreadPoolExecutor(8) as pool:
        for loc, ph in pool.map(phrases_one, [l for l in GEN if l not in d]):
            d[loc] = ph
            save(PHRASES, d)
            print(loc, len(ph), flush=True)


# ---------- 2. evidence
UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36'


def search(q, hl, gl):
    url = 'https://play.google.com/store/search?q=%s&c=apps&hl=%s&gl=%s' % (urllib.parse.quote(q), hl, gl)
    for attempt in range(3):
        try:
            h = urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': UA}), timeout=25).read().decode('utf-8', 'replace')
            ids = []
            for m in re.finditer(r'/store/apps/details\?id=([A-Za-z0-9_.]+)', h):
                if m.group(1) not in ids:
                    ids.append(m.group(1))
            titles = re.findall(r'class="(?:DdYX5|vWM94c)"[^>]*>([^<]+)<', h)[:6]
            return {'rank': ids.index(PKG) + 1 if PKG in ids else 0, 'n': len(ids), 'titles': titles}
        except Exception as e:  # noqa: BLE001
            err = str(e)
            time.sleep(2 + attempt * 2)
    return {'rank': -1, 'n': 0, 'titles': [], 'err': err}


def cmd_evidence():
    ph = load(PHRASES)
    ev = load(EVID)
    jobs = [(loc, q) for loc in GEN for q in ph.get(loc, []) if q not in ev.get(loc, {})]

    def run(job):
        loc, q = job
        time.sleep(0.3)
        return loc, q, search(q, loc.split('-')[0], GEN[loc][1])

    with ThreadPoolExecutor(5) as pool:
        for i, (loc, q, r) in enumerate(pool.map(run, jobs)):
            ev.setdefault(loc, {})[q] = r
            if i % 25 == 0:
                save(EVID, ev)
    save(EVID, ev)
    for loc in GEN:
        e = ev.get(loc, {})
        print(loc, 'phrases', len(e), 'ranked', sum(1 for v in e.values() if v['rank'] > 0),
              'errors', sum(1 for v in e.values() if v['rank'] < 0), 'with titles', sum(1 for v in e.values() if v['titles']), flush=True)


# ---------- 3. generate
RULES = """Rules (from Google's own store listing policy and our keyword research):
- Write like a native marketer, not a translator. Natural, fluent, correct grammar.
- NO emojis at all. NO ALL-CAPS words or headings (normal capitalisation only). No special characters used for decoration.
- No "best", "#1", "top", "free", prices, discounts, "download now", rankings, awards. Do not name or compare with other apps.
- Do not invent features; keep every fact (9,500+ landmarks, 1,200+ UNESCO sites).
- Keep only "Travelog", "UNESCO" and "AI" (or the usual native form) in Latin/original form; every feature name must be in the target language.
- Never write a list of keywords. Every keyword sits inside a natural sentence or bullet.
- Plain text only: no markdown, no HTML. Section heading on its own line, bullets start with "- ", blank line between sections."""

SYSTEM = """You are a senior App Store Optimization copywriter and native-level localizer for Google Play.
You localize the store listing of the travel app "Travelog" (visited countries map / travel map tracker / flight log / landmarks).
Return JSON: {"short": str, "full": str, "short_en": literal English back-translation of short, "keywords": [the 6-8 search phrases you prioritised]}.

""" + RULES + """
- short: MAX 80 characters (count every character). One natural sentence or phrase. It must contain the main words of the app TITLE given below (so title and short reinforce each other) plus the strongest "visited countries" phrase, and say what the user gets. Put the most important phrase in the first 30 characters.
- full: 2300-3200 characters. Same sections and order as the English source (including "Who Travelog Is For" and "Privacy and Permissions"). The first paragraph must NOT repeat the short description word for word, and must contain the 3-4 most important search phrases because users only read the first sentences.
- Keyword use: the 2 primary phrases 3-5 times each across the full text (use both natural word orders/inflections when the language has them), secondary phrases 1-3 times. Spread them; never repeat unnaturally.
- Use the EVIDENCE: it lists real Google Play search phrases in this language with our current rank (0 = not in top 30) and the titles of the top apps. Prioritise phrases whose top apps are the same kind of app (travel maps, visited-countries trackers). AVOID phrases whose top results are a different kind of app (lottery/scratch games, booking, navigation, live flight radar) - do not use those phrases as keywords."""


def evidence_text(loc):
    ev = load(EVID).get(loc, {})
    lines = []
    for q, r in ev.items():
        if r['rank'] < 0:
            continue
        lines.append('"%s": our rank %s; top apps: %s' % (q, r['rank'] or 'not in top 30', ' | '.join(r['titles'][:5]) or '(titles unavailable)'))
    return '\n'.join(lines)


def ask_checked(system, user, lo=1500, hi=4000):
    problem = ''
    for _ in range(4):
        r = ds.ask(system, user + problem, max_tokens=10000)
        s, f = str(r.get('short', '')).strip(), str(r.get('full', '')).strip()
        errs = []
        if not 25 <= len(s) <= 80:
            errs.append('short is %d characters, must be <= 80: "%s"' % (len(s), s))
        if not lo <= len(f) <= hi:
            errs.append('full is %d characters, must be %d-%d' % (len(f), lo, hi))
        if EMOJI.search(s + f):
            errs.append('contains emojis: remove every emoji')
        if '**' in f or '<b>' in f or re.search(r'^#+ ', f, re.M):
            errs.append('contains markdown/HTML: plain text only')
        if not errs:
            return r, []
        problem = '\n\nYour previous answer broke the rules: ' + '; '.join(errs) + '. Fix it and return the full JSON again.'
    return r, errs


def gen_new(loc):
    name, _, note = GEN[loc]
    user = ('Target language: %s. %s\nApp TITLE in this language (do not change it): %s\n\nEVIDENCE (real Play search data, %s store):\n%s\n\n'
            'English source listing:\nSHORT: %s\nFULL:\n%s' % (name, note, OLD[loc]['title'], name, evidence_text(loc), EN_SHORT, EN_FULL))
    r, errs = ask_checked(SYSTEM, user, 2300, 3400)
    return loc, r, errs


def report_draft(code):
    s = (ROOT / 'outputs' / ('seo_report_%s_2026-11-12.md' % code)).read_text(encoding='utf-8')
    b = re.findall(r'```\n(.*?)\n```', s, re.S)
    return b[0].strip(), b[1].strip()


def gen_report(loc):
    code, name = REPORT[loc]
    short, full = report_draft(code)
    r = ds.ask('You are a native ' + name + ' localizer for Google Play store listings. Return JSON {"privacy": str, "short_en": str}.\n' + RULES,
               'Translate this short store-listing section into ' + name + ', same 4 lines (heading + 3 bullets starting with "- "), '
               'matching the tone of the listing excerpt below. Also give "short_en": a literal English back-translation of the SHORT line.\n\n'
               'SECTION:\n' + PRIVACY_EN + '\n\nSHORT: ' + short + '\n\nLISTING EXCERPT:\n' + full[:700], max_tokens=3000)
    priv = str(r.get('privacy', '')).strip()
    paras = full.split('\n\n')
    full2 = '\n\n'.join(paras[:-1] + [priv, paras[-1]])   # privacy section before the closing line
    errs = [] if priv.count('\n- ') == 3 and not EMOJI.search(priv) else ['privacy section malformed']
    return loc, {'short': short, 'full': full2, 'short_en': r.get('short_en', ''), 'keywords': ['(from SEO report)']}, errs


def gen_adapt(loc):
    src, name = ADAPT[loc]
    base = load(OUT)[src]
    sysm = ('You are a native ' + name + ' localizer for Google Play. Return JSON {"short": str, "full": str, "short_en": str, "keywords": []}.\n' + RULES +
            '\n- Adapt the given listing to ' + name + ': change only spelling, vocabulary and grammar that differ in this variant. '
            'Keep the structure, sections, facts, keywords and length. short stays <= 80 characters.')
    r, errs = ask_checked(sysm, 'SHORT: %s\nFULL:\n%s' % (base['short'], base['full']), 1200, 4000)
    return loc, r, errs


def cmd_generate(args):
    data = load(OUT)
    data['en-US'] = {'title': OLD['en-US']['title'], 'short': EN_SHORT, 'full': EN_FULL, 'short_en': EN_SHORT, 'keywords': []}
    save(OUT, data)
    todo = args or [l for l in list(REPORT) + list(GEN) if l not in data]

    def run(loc):
        return gen_report(loc) if loc in REPORT else gen_new(loc)

    with ThreadPoolExecutor(8) as pool:
        for loc, r, errs in pool.map(run, [l for l in todo if l in REPORT or l in GEN]):
            data[loc] = {'title': OLD[loc]['title'], 'short': str(r['short']).strip(), 'full': str(r['full']).strip(),
                         'short_en': r.get('short_en', ''), 'keywords': r.get('keywords', [])}
            if errs:
                data[loc]['errors'] = errs
            save(OUT, data)
            print(loc, len(data[loc]['short']), len(data[loc]['full']), ('!! ' + '; '.join(errs)) if errs else 'ok', flush=True)
    for loc in [l for l in ADAPT if (not args and l not in data) or l in args]:
        loc, r, errs = gen_adapt(loc)
        data[loc] = {'title': OLD[loc]['title'], 'short': str(r['short']).strip(), 'full': str(r['full']).strip(),
                     'short_en': r.get('short_en', ''), 'keywords': r.get('keywords', [])}
        if errs:
            data[loc]['errors'] = errs
        print(loc, len(data[loc]['short']), len(data[loc]['full']), ('!! ' + '; '.join(errs)) if errs else 'ok', flush=True)
    if 'es-419' in data:
        data['es-US'] = dict(data['es-419'], title=OLD['es-US']['title'])
    save(OUT, data)


# ---------- 4. check
def cmd_check():
    data = load(OUT)
    out = []
    for loc, v in data.items():
        s, f = v['short'], v['full']
        flags = []
        if len(s) > 80:
            flags.append('SHORT>80')
        if len(f) > 4000:
            flags.append('FULL>4000')
        if EMOJI.search(s + f):
            flags.append('EMOJI')
        caps = [w for w in re.findall(r'\b[A-Z]{4,}\b', f) if w not in ('UNESCO',)]
        if caps:
            flags.append('CAPS:' + ','.join(sorted(set(caps))[:3]))
        if s.rstrip('.') in f:
            flags.append('SHORT-IN-FULL')
        if re.search(r'[A-Za-z]{4,}', f) and loc.split('-')[0] in ('ru', 'th', 'ar', 'el', 'sr', 'bg', 'ko'):
            latin = sorted(set(w for w in re.findall(r'[A-Za-z]{4,}', f) if w not in ('Travelog', 'UNESCO')))
            if latin:
                flags.append('LATIN:' + ','.join(latin[:5]))
        heads = len([l for l in f.split('\n') if l and not l.startswith('- ') and len(l) < 60])
        out.append('%-7s short %2d | full %4d | bullets %2d | heads %2d | %s\n        %s\n        EN: %s' % (
            loc, len(s), len(f), f.count('\n- '), heads, ' '.join(flags) or 'ok', s, v.get('short_en', '')))
    (HERE / 'check_v2.txt').write_text('\n'.join(out), encoding='utf-8')
    sys.stdout.buffer.write(('\n'.join(out) + '\n').encode('utf-8'))


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else ''
    if cmd == 'phrases':
        cmd_phrases()
    elif cmd == 'evidence':
        cmd_evidence()
    elif cmd == 'generate':
        cmd_generate(sys.argv[2:])
    elif cmd == 'check':
        cmd_check()
    else:
        print(__doc__)
