"""Nicaragua, Disposicion Migratoria 002-2026 (16 Feb 2026): 67 visa-exempt
nationalities (Category A), everyone else needs a visa, most of them one
approved in advance by Managua (Category C). Lists from Prensa Latina
(prensa-latina.cu/?p=1707570) and travel-buddy.ai; the official MINT PDF is
image-only. Run from the repo root."""
import json, time
A = set('ALB DEU AGO SAU DZA ARG AUS AUT BHR BLR BEL BLZ BOL BRA BRN BGR CAN QAT CHL CYP CRI DNK DMA ECU SLV ESP USA RUS PHL FIN FRA GRC GTM HND HUN IRL SLB ISR ITA JPN KAZ KWT LVA LUX MYS MLT MDA NOR HKG NLD PSE PAN PRY POL PRT GBR CZE KOR DOM ROU VAT SGP ZAF SWE CHE TUR URY'.split())
def save(p, s):
    for _ in range(120):
        try: open(p, 'w', encoding='utf-8', newline='').write(s); return
        except OSError: time.sleep(.5)
    raise SystemExit('locked ' + p)
d = json.load(open('assets/visa_data.json', encoding='utf-8'))
for p, v in d['passports'].items():
    s = v['rules'].get('NIC')
    if s is None or p == 'NIC': continue
    v['rules']['NIC'] = (s if s.startswith('free') else 'free:90') if p in A else 'req'
save('assets/visa_data.json', json.dumps(d, ensure_ascii=False, separators=(',', ':')) + '\n')
n = json.load(open('assets/visa_notes.json', encoding='utf-8'))
n['notes']['NIC'] = [{'for': ['req'], 'text': 'Since 16 Feb 2026, most visas must be approved in advance by Nicaraguan immigration.'}]
save('assets/visa_notes.json', json.dumps(n, ensure_ascii=False, indent=1) + '\n')
print('ok')
