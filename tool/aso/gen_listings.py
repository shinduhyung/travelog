"""Generate Google Play store listing text (title / short / full) per language.

  python tool/aso/gen_listings.py            # all missing languages
  python tool/aso/gen_listings.py fr-FR ja-JP  # (re)generate these

Output: tool/aso/listings.json  {locale: {title, short, full}}
Limits: title 30, short 80, full 4000 characters.
"""
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / 'city_travel'))
import deepseek_city as ds  # noqa: E402

OUT = HERE / 'listings.json'

EN = {
    'title': 'Travelog: Travel Map Tracker',
    'short': 'Travel tracker & travel map: log countries visited, flights, and landmarks',
    'full': """Travelog is a beautifully designed travel tracker and travel map for logging the countries you've visited, cities, flights, landmarks and trip memories — all in one place. Build your personal world travel map, follow your travel stats, and relive every adventure.

Whether you have been to 5 countries or 150, Travelog shows everywhere you've been at a glance and gives you a reason to plan the next trip.

🚀 Core Features

🌍 Travel Map Tracker
See your global footprint on a clean, minimalist world map.
Color in the countries you've visited, pick your own map colors and styles, and watch your map fill up trip by trip.
Large countries such as the United States, China or Japan can be tracked down to states, provinces and regions.

📍 Countries Visited & City Tracker
Keep an accurate count of every country and city you have visited.
See what percentage of the world and of each continent you have covered.
Perfect for travelers who want a scratch map that is always in their pocket.

✈️ Flight Tracker & Flight Log
Add your flights and see every route drawn on the map.
Check total distance, hours in the air, and your most used airlines, airports and aircraft.
Turn years of boarding passes into one clear flight history.

🏛️ Landmark & UNESCO Tracker
Check off more than 9,500 landmarks and 1,200+ UNESCO World Heritage Sites worldwide.
Browse by country or category — museums, castles, national parks, stadiums, viewpoints and more — and build your bucket list.
Earn special badges as your collection grows.

🤖 AI Travel Journal
Add your photos and let AI organize them into a personal travel journal.
Each trip becomes a neat diary with dates, places and memories that you can look back on anytime.

📊 Travel Stats
Detailed statistics on countries, cities, continents, flights and landmarks.
Understand your travel patterns year by year and compare where you have been with where you still want to go.

🏅 Badges & Achievements
Unlock achievements for new countries, continents, flights and landmarks.
Turn travel into a collection challenge and reach new milestones.

🎮 Travel Games & Quizzes
Test your geography with flag quizzes and country games, and learn about the world between trips.

👥 Share Your Map
Share your travel map and stats as an image with friends, or compare your travels with other travelers.

Who is Travelog for?
• Travelers who want to track countries visited and count them accurately
• Frequent flyers who want a complete flight log
• Explorers collecting UNESCO sites and famous landmarks
• Anyone who wants a travel diary that organizes itself

Download Travelog and start filling in your world travel map today.""",
}

# Play Console locale -> (language name for the prompt, extra note)
LOCALES = {
    'ko-KR': ('Korean', 'Brand in title is written 트래블로그.'),
    'ja-JP': ('Japanese', ''),
    'zh-CN': ('Simplified Chinese', ''),
    'zh-TW': ('Traditional Chinese (Taiwan usage)', ''),
    'es-419': ('Spanish (neutral Latin American)', ''),
    'es-ES': ('Spanish (Spain)', ''),
    'pt-BR': ('Brazilian Portuguese', ''),
    'pt-PT': ('European Portuguese (Portugal)', ''),
    'fr-FR': ('French', ''),
    'de-DE': ('German', 'Use informal "du".'),
    'it-IT': ('Italian', ''),
    'ru-RU': ('Russian', ''),
    'id': ('Indonesian', ''),
    'th': ('Thai', ''),
    'vi': ('Vietnamese', ''),
    'pl-PL': ('Polish', ''),
    'nl-NL': ('Dutch', ''),
    'ms': ('Malay', ''),
    'ar': ('Arabic (Modern Standard)', ''),
    'el-GR': ('Greek', ''),
    'ro': ('Romanian', ''),
    'sr': ('Serbian (Cyrillic script)', ''),
    'hu-HU': ('Hungarian', ''),
    'cs-CZ': ('Czech', ''),
    'bg': ('Bulgarian', ''),
}

SYSTEM = """You are a senior App Store Optimization copywriter and native-level localizer for Google Play.
You localize a store listing for the travel app "Travelog" (a travel map / countries-visited / flight / landmark tracker).
Return JSON: {"title": str, "short": str, "full": str, "keywords": [the 6-8 search terms you targeted]}.

Rules:
- Write like a native marketer, not a translator. Natural, fluent, correct grammar. No machine-translation feel.
- title: MAX 30 characters (count every character incl. spaces). Must start with the brand (Travelog, or the given native brand) followed by ": " and the strongest native search phrase for this app category (e.g. travel map, countries visited, travel tracker). No emojis.
- short: MAX 80 characters. One benefit-led sentence with 2-3 top keywords. No emojis, no ALL CAPS, no "best/#1/free" claims.
- full: 1800-3200 characters, same structure, sections and emojis as the English source, every feature kept, facts unchanged (9,500 landmarks, 1,200+ UNESCO sites). Plain text only, no markdown, no HTML. Keep line breaks between sections.
- Keywords: use the words real users in this language type into the store, each main keyword 3-6 times across the full text, spread naturally. NEVER stuff or repeat a keyword unnaturally. "UNESCO" (or its native form) at most 6 times.
- Keep "Travelog", "UNESCO" and "AI" (or the usual native form of AI) recognisable. Do not invent features. Do not mention prices, rankings, or other apps."""


def generate(locale):
    name, note = LOCALES[locale]
    user = (f"Target language: {name}. {note}\n\nEnglish source listing:\n"
            f"TITLE: {EN['title']}\nSHORT: {EN['short']}\nFULL:\n{EN['full']}")
    problem = ''
    for _ in range(4):
        r = ds.ask(SYSTEM, user + problem, max_tokens=6000)
        t, s, f = (str(r.get(k, '')).strip() for k in ('title', 'short', 'full'))
        errs = []
        if not 8 <= len(t) <= 30:
            errs.append(f'title is {len(t)} characters, must be <= 30: "{t}"')
        if not 30 <= len(s) <= 80:
            errs.append(f'short is {len(s)} characters, must be <= 80: "{s}"')
        if not 1200 <= len(f) <= 4000:
            errs.append(f'full is {len(f)} characters, must be 1800-3200')
        if not errs:
            return locale, {'title': t, 'short': s, 'full': f, 'keywords': r.get('keywords', [])}
        problem = '\n\nYour previous answer broke the limits: ' + '; '.join(errs) + '. Fix it and return the full JSON again.'
    return locale, {'title': t, 'short': s, 'full': f, 'keywords': r.get('keywords', []), 'errors': errs}


def main():
    data = json.loads(OUT.read_text(encoding='utf-8')) if OUT.exists() else {}
    data['en-US'] = EN
    todo = sys.argv[1:] or [l for l in LOCALES if l not in data]
    with ThreadPoolExecutor(8) as pool:
        for locale, item in pool.map(generate, todo):
            data[locale] = item
            flag = ' !! ' + '; '.join(item['errors']) if item.get('errors') else ''
            print(f"{locale}: {len(item['title'])}/{len(item['short'])}/{len(item['full'])} {item['title']}{flag}", flush=True)
            OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding='utf-8')
    data['es-US'] = data.get('es-419', data.get('es-US'))
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding='utf-8')


if __name__ == '__main__':
    main()
