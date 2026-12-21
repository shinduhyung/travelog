"""Corrections after the cross-check with Gemini and GPT (2026-12-21).

Applies straight to the three assets, so it does not need the work folder.
Run from the repo root: python tool/visa/fix_2026-12-21b.py
Sources for each change are in tool/visa/README.md.
"""
import json
import time

A = 'assets/'
S = str.split


def load(name):
    return json.load(open(A + name, encoding='utf-8'))


def save(path, obj):
    compact = path.endswith('visa_data.json')
    text = json.dumps(obj, ensure_ascii=False,
                      **({'separators': (',', ':')} if compact else {'indent': 1})) + '\n'
    for _ in range(120):
        try:
            open(path, 'w', encoding='utf-8', newline='').write(text)
            return
        except OSError:
            time.sleep(.5)
    raise SystemExit('locked ' + path)


data = load('visa_data.json')
P = data['passports']
terr = load('territory_rules.json')
notes = load('visa_notes.json')
N = notes['notes']


def rule(p, d):
    return P[p]['rules'].get(d)


def setr(p, d, v):
    if p in P and d in P[p]['rules'] and p != d:
        P[p]['rules'][d] = v


# Israel: B-2 e-visa only for the 63 nationalities announced 13 Dec 2026;
# EU visa-exempt states need ETA-IL; everyone else applies at an embassy.
ISR_EVISA = set(S('BTN BRN KHM IND KAZ KGZ LAO MDV SGP LKA TJK THA TLS UZB VNM '
                  'AGO BEN BWA BFA BDI CMR CPV CAF CIV COD DJI GNQ SWZ ETH GAB GMB GHA '
                  'GIN GNB KEN LSO LBR MDG MWI MLI MUS MOZ NAM COG RWA STP SEN SYC SLE '
                  'SML ZAF SSD TZA TGO UGA ZMB ZWE CAN COL CRI CUB NIC VEN'))
ISR_EXEMPT = set(S('CYP DEU DNK ESP FRA GRC HUN MLT POL ROU'))
for p in P:
    s = rule(p, 'ISR') or ''
    if s.startswith('eta') or s.startswith('no') or p == 'ISR':
        continue
    if p in ISR_EXEMPT:
        setr(p, 'ISR', 'eta:90')
    elif p in ISR_EVISA:
        setr(p, 'ISR', s if s.startswith('evisa') else 'evisa')
    else:
        setr(p, 'ISR', 'req')
    if p != 'PSE' and (rule(p, 'PSE') or '') != 'no':
        setr(p, 'PSE', rule(p, 'ISR'))

# Thailand, 15 Sep 2026: 21 countries lost the exemption, VOA only for 3.
for p in S('ALB AND CUB DOM ECU GTM JAM MEX MCO PNG SMR LKA TON URY'):
    setr(p, 'THA', 'evisa:60')
for p in S('CHE ISL LIE NOR'):
    setr(p, 'THA', 'free:30')
for p in S('AZE BLR SRB'):
    setr(p, 'THA', 'voa:15')
for p in S('BOL CRI NAM NRU PRY SLV TUN VEN VUT'):
    setr(p, 'THA', 'evisa:60')

# Russia: unified e-visa stay is 30 days since 23 Aug 2025.
for p in P:
    if rule(p, 'RUS') == 'evisa:16':
        setr(p, 'RUS', 'evisa:30')

# Qatar.
for p in S('GBR JPN CHN'):
    setr(p, 'QAT', 'free:30')
setr('IND', 'QAT', 'voa:30')

# Ghana: 90 days is validity, the stay is up to 60.
for p in P:
    if rule(p, 'GHA') == 'evisa:90':
        setr(p, 'GHA', 'evisa:60')

# Djibouti: stay is chosen, 15 to 90 days.
for p in P:
    if (rule(p, 'DJI') or '').startswith('evisa:'):
        setr(p, 'DJI', 'evisa')

# Samoa: free 90-day visitor permit on arrival.
for p in P:
    s = rule(p, 'WSM') or ''
    if s in ('voa', 'voa:90'):
        setr(p, 'WSM', 'free:90')
    elif s == 'voa:60':
        setr(p, 'WSM', 'free:60')

# Turkmenistan: tourist e-visa portal opened 1 Oct 2026.
for p in P:
    if rule(p, 'TKM') == 'req':
        setr(p, 'TKM', 'evisa')

# South Africa: ETA covers visa-required nationals on the 53-country list.
for p in S('DZA CMR COM CIV COD EGY ETH GHA GIN KEN LBR MLI MAR NER NGA SEN UGA '
           'COL CUB MEX USA ARM BGD CHN GEO IND IDN IRN ISR JPN MYS OMN PAK PSE '
           'PHL SAU SGP ALB BLR BGR HRV FRA DEU LTU MDA NLD ROU RUS SRB SVK CHE '
           'UKR GBR'):
    if rule(p, 'ZAF') == 'req':
        setr(p, 'ZAF', 'eta')

setr('CHN', 'IND', 'req')
setr('IND', 'MNG', 'evisa:30')
setr('CHN', 'CPV', 'free:30')
setr('MKD', 'ZWE', 'voa')

# Territories.
T = lambda d: terr[d]['exceptions']
T('MNP')['CHN'] = 'req'
T('GIB')['GBR'] = 'free:90'
T('NIU')['GBR'] = 'free:30'
for d in ('BES', 'CUW', 'SXM'):
    T(d)['USA'] = 'free:180'
for p, s in list(T('ABW').items()):
    if s == 'free:90' and p != 'USA':
        T('ABW')[p] = 'free:30'

# Notes.
CARIB = ('Holders of a valid multiple-entry US, Canadian, Schengen, UK or Irish '
         'visa or residence permit may enter without a Caribbean visa.')
OLD_CARIB = 'Holders of a valid Schengen, UK or Irish visa may enter without a Caribbean visa.'
NEW = {
    OLD_CARIB: CARIB,
    'The visa waiver for Russian citizens runs until 31 Dec 2027.':
        'The visa waiver for Russian citizens runs until 31 Dec 2028.',
    'The Jordan Pass waives the visa fee for stays of 3 nights or more.':
        'The Jordan Pass waives the visa fee for stays of 2 nights or more.',
    'An electronic visa waiver is needed before each trip.':
        'Get a multiple-entry ETA or a single-trip electronic visa waiver before travel.',
    'Available at Hargeisa and Berbera airports only.':
        'Available at Hargeisa and Berbera airports only. Airlines may still ask for a Somali federal e-Visa.',
    'A letter of invitation from a licensed travel agency is needed.':
        'Tourist e-Visas are available online since 1 Oct 2026. Some sources say a travel agency is still needed.',
}
for d, lst in N.items():
    keep = []
    for n in lst:
        n['text'] = NEW.get(n['text'], n['text'])
        if d == 'MNP' and 'EVS-TAP' in n['text']:
            continue
        if d == 'MYS' and 'except' in n:
            n['except'] = [x for x in n['except'] if x != 'IND']
        if d == 'TKM':
            n['for'] = ['evisa']
        keep.append(n)
    N[d] = keep
N['MNP'][0].pop('except', None)
N['MNP'].append({'for': ['req'], 'text': 'The CNMI travel authorisation for this nationality was suspended on 30 Oct 2026. A US visa is needed.', 'only': ['CHN']})
N.setdefault('GIB', []).append({'for': ['free'], 'text': 'Since 15 Jul 2026, days in Gibraltar count towards the Schengen 90/180-day limit.', 'only': ['GBR']})

save(A + 'visa_data.json', data)
save(A + 'territory_rules.json', terr)
save(A + 'visa_notes.json', notes)
print('ok')
