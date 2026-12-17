"""App Store search evidence per locale via the public iTunes Search API (rate limit ~20 requests/minute).

  python tool/aso/ios_evidence.py        # resumable; writes tool/aso/ios_evidence.json
For each phrase: our position in the first 50 results (0 = not found) and the top 5 apps with rating counts.
"""
import json
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

HERE = Path(__file__).parent
OUT = HERE / 'ios_evidence.json'
APP_ID = 6760092556

# App Store Connect locale -> (storefront country, source locale in phrases_v2.json or None)
LOC = {
    'en-US': ('us', None), 'ko': ('kr', None), 'fr-FR': ('fr', None), 'pt-PT': ('pt', None), 'pt-BR': ('br', None),
    'es-ES': ('es', None), 'es-MX': ('mx', None), 'it': ('it', None),
    'de-DE': ('de', 'de-DE'), 'ru': ('ru', 'ru-RU'), 'id': ('id', 'id'), 'th': ('th', 'th'), 'vi': ('vn', 'vi'),
    'pl': ('pl', 'pl-PL'), 'nl-NL': ('nl', 'nl-NL'), 'ms': ('my', 'ms'), 'ar-SA': ('sa', 'ar'), 'el': ('gr', 'el-GR'),
    'ro': ('ro', 'ro'), 'hu': ('hu', 'hu-HU'), 'cs': ('cz', 'cs-CZ'),
}
MANUAL = {
    'en-US': ['travel tracker', 'travel map', 'travel map tracker', 'countries visited', 'visited countries',
              'countries visited map', 'visited countries map', 'country tracker', 'country counter', 'places been',
              'places i have been', 'where i have been', 'been', 'visited', 'scratch map', 'world map visited',
              'world travel map', 'my travel map', 'your travel map', 'map my travels', 'travel pin map',
              'travel journal', 'travel diary', 'trip tracker', 'travel log', 'travelog', 'travel stats',
              'flight log', 'my flights', 'flight map', 'flight history', 'visited cities', 'states visited',
              'unesco world heritage', 'landmark tracker', 'travel bucket list', 'travel badges', 'passport stamps',
              'mark countries visited', 'travel history', 'trip journal', 'world map tracker', 'country checklist',
              'visited places map', 'travel scratch map'],
    'ko': ['여행 지도', '방문 국가', '가본 나라', '여행 기록', '해외여행 기록', '세계 여행 지도', '스크래치 맵', '여행 일기',
           '비행 기록', '세계지도', '여행 트래커', '방문한 나라'],
    'fr-FR': ['carte de voyage', 'pays visités', 'carte pays visités', 'suivi de voyage', 'carnet de voyage',
              'journal de voyage', 'carte du monde voyage', 'carnet de vol', 'mes voyages', 'carte à gratter',
              'villes visitées', 'traceur de voyage'],
    'pt-PT': ['mapa de viagens', 'países visitados', 'mapa países visitados', 'registo de viagens', 'diário de viagem',
              'mapa de raspar', 'registo de voos', 'mapa mundo viagens', 'cidades visitadas', 'as minhas viagens'],
    'pt-BR': ['mapa de viagens', 'países visitados', 'mapa países visitados', 'rastreador de viagens', 'diário de viagem',
              'mapa de raspar', 'registro de voos', 'mapa mundi viagens', 'cidades visitadas', 'minhas viagens'],
    'es-ES': ['mapa de viajes', 'países visitados', 'mapa países visitados', 'registro de viajes', 'diario de viaje',
              'mapa para rascar', 'registro de vuelos', 'mapamundi viajes', 'ciudades visitadas', 'mis viajes'],
    'es-MX': ['mapa de viajes', 'países visitados', 'mapa países visitados', 'registro de viajes', 'diario de viaje',
              'mapa para rascar', 'registro de vuelos', 'mapamundi viajes', 'ciudades visitadas', 'mis viajes'],
    'it': ['mappa dei viaggi', 'paesi visitati', 'mappa paesi visitati', 'tracker viaggi', 'diario di viaggio',
           'mappa da grattare', 'registro voli', 'mappamondo viaggi', 'città visitate', 'i miei viaggi'],
}


def search(term, country):
    url = 'https://itunes.apple.com/search?' + urllib.parse.urlencode(
        {'term': term, 'country': country, 'entity': 'software', 'limit': 50})
    for attempt in range(4):
        try:
            d = json.load(urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'}), timeout=30))
            res = d.get('results', [])
            ids = [r.get('trackId') for r in res]
            return {'rank': ids.index(APP_ID) + 1 if APP_ID in ids else 0, 'n': len(ids),
                    'top': [[r.get('trackName', '')[:45], r.get('userRatingCount', 0)] for r in res[:5]]}
        except Exception as e:  # noqa: BLE001
            err = str(e)
            time.sleep(20 * (attempt + 1))   # 403/429 = rate limited: back off
    return {'rank': -1, 'n': 0, 'top': [], 'err': err}


def main():
    ph = json.loads((HERE / 'phrases_v2.json').read_text(encoding='utf-8'))
    ev = json.loads(OUT.read_text(encoding='utf-8')) if OUT.exists() else {}
    for loc, (country, src) in LOC.items():
        terms = MANUAL.get(loc) or ph.get(src, [])[:13]
        for t in terms:
            if ev.get(loc, {}).get(t, {}).get('rank', -1) >= 0:
                continue
            ev.setdefault(loc, {})[t] = search(t, country)
            OUT.write_text(json.dumps(ev, ensure_ascii=False, indent=1), encoding='utf-8')
            time.sleep(3.2)
        e = ev.get(loc, {})
        sys.stdout.write('%s terms %d ranked %d errors %d\n' % (loc, len(e), sum(1 for v in e.values() if v['rank'] > 0),
                                                              sum(1 for v in e.values() if v['rank'] < 0)))
        sys.stdout.flush()


if __name__ == '__main__':
    main()
