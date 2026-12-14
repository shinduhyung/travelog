"""Second look at the translations of the landmarks in assets/new_landmarks_2026_12.json.
Only clear errors are corrected; every correction is logged in build/l10n_review.json."""
import json
import sys
from concurrent.futures import ThreadPoolExecutor

from build import ROOT, SOURCES, languages, load_json, write_json
from translate import validate
from translate_landmarks import ask, mixed

sys.stdout.reconfigure(encoding='utf-8')
new = set(load_json(ROOT / 'assets/new_landmarks_2026_12.json'))
TEXTS = {x[f]: x['name'] for x in load_json(ROOT / 'assets/all_landmarks.json') if x['name'] in new
         for f in ('overview', 'history_significance', 'highlights') if x.get(f)}


def run(lang):
    meta = load_json(SOURCES / lang / 'meta.json')
    path = SOURCES / lang / 'translated.json'
    done = load_json(path)
    rows = [(s, n) for s, n in TEXTS.items() if s in done]
    system = (
        f"You are a strict native {meta['english_name']} proofreader of a travel app. Each item has a landmark, the English text and its {meta['english_name']} translation. "
        'Almost all are fine. Report an item only for a clear error: wrong meaning, a wrong number or unit, a well-known place or person not written the way '
        f'{meta["english_name"]} speakers write it, an untranslated ordinary English word, broken grammar, or a wrong character. Never report matters of style. '
        'Keep the number of lines and the final punctuation as they are. '
        'Return one JSON object: {"<id>": {"why": "<short English reason>", "fixed": "<whole corrected translation>"}}; return {} if everything is fine.')

    def one(batch):
        items = [{'id': i, 'landmark': n, 'en': s, 'translation': done[s]} for i, (s, n) in enumerate(batch)]
        try:
            out = ask(system, json.dumps(items, ensure_ascii=False), 8000)
        except (Exception, SystemExit) as e:
            print(lang, 'FAILED', str(e)[:100], flush=True)
            return []
        found = []
        for i, (s, n) in enumerate(batch):
            fix = out.get(str(i)) if isinstance(out, dict) else None
            value = fix.get('fixed') if isinstance(fix, dict) else None
            if isinstance(value, str) and value != done[s] and not validate({'en': s}, value) and not mixed(lang, s, value):
                found.append({'lang': lang, 'landmark': n, 'en': s, 'old': done[s], 'new': value, 'why': fix.get('why')})
        return found

    with ThreadPoolExecutor(10) as pool:
        found = [f for part in pool.map(one, [rows[i:i + 25] for i in range(0, len(rows), 25)]) for f in part]
    write_json(ROOT / f'build/l10n_review_{lang}.json', found)
    print(f'REVIEW {lang}: {len(found)} corrections', flush=True)


if __name__ == '__main__':
    for lang in sys.argv[1:] or languages():
        run(lang)
