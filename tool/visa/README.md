# Visa data

`assets/visa_data.json`, `assets/territory_rules.json` and `assets/visa_notes.json`
drive the Visa Map. Last full review: 2026-12-21 (199 passports × 198
destinations, 45 territories, 120 condition notes).

## Format

Status is `code` or `code:days`: `free`, `voa` (on arrival), `eta`, `evisa`,
`req` (embassy visa), `no` (refused or suspended). `free:0` means no fixed
limit. Days are left out when sources do not agree on them.
Kosovo is `KOS`, as in `assets/custom.geo.json`.

Notes apply to the statuses in `for`, optionally only to the passports in
`only` or to all but those in `except`.

## Sources and how they are combined

1. Passport Index scrape (`src/imorte.csv`)
2. Wikipedia "Visa requirements for X citizens" (one page per passport)
3. Wikipedia "Visa policy of X" (one page per destination)
4. Recent changes from VisasNews, government sites and press

Where 1 and 2 agree, that value is used. Otherwise the destination's policy
page decides (`policy.py`, `resolve.py`). Confirmed recent changes are written
out in `final.py`, territories in `terr.py`, notes in `notes.py`.

## Cross-check, 2026-12-21

Gemini and GPT each reviewed a sample. Disagreements were settled on official
pages where possible; `fix_2026-12-21b.py` and `fix_nicaragua.py` apply the
outcome to the assets. Main sources: PIBA/VisasNews (Israel's 63 e-visa
nationalities), TAT News (Thailand, 15 Sep 2026), Qatar MOFA (US 90 days) and
the Brazil–Qatar agreement (art. 2: 90 days), gov.cv (China 30 days visa-free),
rijksdienstcn.com (US 180 days in the Dutch Caribbean), zimimmigration.gov.zw
(Category B), Federal Register 91 FR 67595 (CNMI EVS-TAP), gov.uk (Gibraltar,
Saudi ETA, Niue), jordanpass.jo (2 nights), Prensa Latina (Nicaragua lists).

## Updating

The scripts expect a work folder with `src/imorte.csv`, `src/ilyankou.csv`,
`wiki/pages.json` (title → `{"text": wikitext}`), `terr_old.json` and
`visa_old.json` (the previous assets, for names only; `visa_old.json` in the
format before December 2026). Copy them there and run `python build.py`, then
`python l10n_visa.py` for new notes, and finally:

    flutter test test/visa_map_test.dart

For a single rule change, edit the asset directly and bump `updated` in
`visa_data.json` and `visa_notes.json`.

## Check these dates

- 2026-12-31: Mongolia's waiver for 34 countries ends; Malaysia's for India ends
- 2027-01-01: Aruba starts an electronic travel authorisation
- 2027-07-01: Kazakhstan's QazETA becomes mandatory
- 2027, no date yet: EU ETIAS
- 2027-12-31: K-ETA exemption and Belarus's waiver for Europe end
- 2028-12-31: China's waiver for Russia and 48 other countries ends
