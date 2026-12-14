"""Replaces sources that matched the town or region instead of the landmark itself -> wiki.json."""
import json
import sys

from fetch_wiki import HERE, OUT, get, usable

TITLES = {
 'To Sua Ocean Trench': 'To Sua Ocean Trench', 'Takachiho Gorge': 'Takachiho Gorge', 'Hikone Castle': 'Hikone Castle',
 'Suncheon Bay Wetland': 'Suncheon Bay', 'Brâncuși Monumental Ensemble of Târgu Jiu': 'Endless Column',
 'Angkor Thom': 'Angkor Thom', 'Daocheng Yading': 'Yading Nature Reserve', 'Dunedin Railway Station': 'Dunedin railway station',
 'Depot Boijmans Van Beuningen': 'Depot Boijmans Van Beuningen', 'Abu Mena': 'Abu Mena', 'Litomyšl Castle': 'Litomyšl Castle',
 'Gochang Dolmen Site': 'Gochang, Hwasun and Ganghwa Dolmen Sites', 'Nyungwe National Park': 'Nyungwe Forest',
 'Laurisilva of Madeira': 'Laurisilva of Madeira', 'Instituto Inhotim': 'Inhotim', 'Chittorgarh Fort': 'Chittor Fort',
 'Matsushima Bay': 'Matsushima', 'Belogradchik Rocks': 'Belogradchik Rocks', 'Takayama Old Town': 'Takayama, Gifu',
 'Shirogane Blue Pond': 'Blue Pond (Biei)', 'Wadi Shab': 'Wadi Shab', 'Diamond Beach': 'Diamond Beach (Iceland)',
 'Consuegra Windmills': 'Windmills of Consuegra', 'Otaru Canal': 'Otaru Canal',
 'Jingdezhen Imperial Kiln Site': 'Jingdezhen Imperial Kiln Museum', 'Citadelle of Quebec': 'Citadelle of Quebec',
 'Hierve el Agua': 'Hierve el Agua', 'Blue Lagoon, Comino': 'Blue Lagoon (Malta)', 'Sedona Red Rocks': 'Red Rock State Park',
 'Blue Hole, Dahab': 'Blue Hole (Red Sea)', 'Ginzan Onsen': 'Ginzan Onsen', 'Higashi Chaya District': 'Higashi Chaya District',
 'Walls of Ston': 'Walls of Ston', 'Douaumont Ossuary': 'Douaumont Ossuary',
 'Early Christian Necropolis of Pécs': 'Early Christian Necropolis of Pécs', 'Huka Falls': 'Huka Falls',
 'Khongoryn Els': 'Khongoryn Els', 'Jatiluwih Rice Terraces': 'Jatiluwih', 'Río Celeste': 'Río Celeste',
 'Sossusvlei and Deadvlei': 'Sossusvlei', 'Lauterbrunnen Valley': 'Lauterbrunnen', 'Skeleton Coast': 'Skeleton Coast',
 'Abbey of Monte Cassino': 'Monte Cassino Abbey', 'Monte Fort': 'Fortaleza do Monte', 'Joggins Fossil Cliffs': 'Joggins Fossil Cliffs',
 'Rovinj Old Town': 'Rovinj', 'Glacier Bay National Park & Preserve': 'Glacier Bay National Park and Preserve',
 'Murujuga Cultural Landscape': 'Murujuga', 'Kedarnath Temple': 'Kedarnath Temple', 'Musandam Fjords': 'Musandam Peninsula',
 'El Yunque National Forest': 'El Yunque National Forest', 'Oirase Gorge': 'Oirase Gorge', 'Durmitor National Park': 'Durmitor National Park',
 'Residence of Bukovinian and Dalmatian Metropolitans': 'Residence of Bukovinian and Dalmatian Metropolitans',
 'Agua Azul Waterfalls': 'Cascadas de Agua Azul', 'Aitutaki Lagoon': 'Aitutaki', 'Imperial War Museum London': 'Imperial War Museum',
}

if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    done = json.loads(OUT.read_text(encoding='utf8'))
    titles, found = sorted(set(TITLES.values())), {}
    for i in range(0, len(titles), 20):
        q = get(dict(action='query', redirects=1, prop='extracts|pageprops', exintro=1, explaintext=1, exlimit=20,
                     titles='|'.join(titles[i:i + 20])))['query']
        step = {x['from']: x['to'] for k in ('normalized', 'redirects') for x in q.get(k, [])}
        pages = {p['title']: p for p in q['pages']}
        for t in titles[i:i + 20]:
            end = t
            for _ in range(3):
                end = step.get(end, end)
            if end in pages and usable(pages[end]) and pages[end].get('extract'):
                found[t] = pages[end]
    for old, title in TITLES.items():
        page = found.get(title)
        print(old, '->', page and (page['title'], len(page['extract'])))
        if page:
            done[old] = {'title': page['title'], 'match': 'near', 'qid': page.get('pageprops', {}).get('wikibase_item'),
                         'text': page['extract'][:5000]}
    OUT.write_text(json.dumps(done, ensure_ascii=False, indent=1), encoding='utf8')
