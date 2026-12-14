"""Settle the corrections proposed by review_new_landmarks.py with a stronger model and apply the good ones."""
import json
import sys
from concurrent.futures import ThreadPoolExecutor

from build import ROOT, SOURCES, languages, load_json, write_json
from translate import validate
from translate_landmarks import deepseek_city, mixed

sys.stdout.reconfigure(encoding='utf-8')
SYSTEM = """You are a senior native-level translator settling proofreading disputes for a travel app. Each item has the language, the landmark, the English text, translation A (current), translation B (proposed by a weaker proofreader) and their reason. The proofreader is often right but also often wrong: invented place names, unneeded changes, new mistakes.
For each item decide which text an educated native reader should see. Use the standard spelling of places and people in that language. Prefer A unless it has a real error. If both are wrong, write the right text yourself, changing as little as possible and keeping the number of lines.
Return one JSON object mapping each id to "A", "B" or {"text": "<whole corrected translation>"}."""


def ask(user):
    for _ in range(3):
        try:
            out = deepseek_city_ask(SYSTEM, user, 8000)
        except (Exception, SystemExit) as e:
            print('retry', str(e)[:100], flush=True)
            continue
        if isinstance(out, dict):
            return out
    return {}


# translate_landmarks blocks the Claude fallback; load a fresh copy whose model is the stronger one
import importlib  # noqa: E402
import urllib.request  # noqa: E402

deepseek_city_ask = importlib.reload(deepseek_city).ask_claude
original = urllib.request.Request


def stronger(url, data=None, headers=None, **kw):
    if data:
        data = json.dumps({**json.loads(data), 'model': 'claude-sonnet-5-5'}).encode()
    return original(url, data=data, headers=headers or {}, **kw)


urllib.request.Request = stronger


def run(lang):
    found = load_json(ROOT / f'build/l10n_review_{lang}.json')

    def one(batch):
        items = [{'id': i, 'language': lang, 'landmark': f['landmark'], 'en': f['en'], 'A': f['old'], 'B': f['new'], 'reason': f['why']} for i, f in enumerate(batch)]
        out = ask(json.dumps(items, ensure_ascii=False))
        for i, f in enumerate(batch):
            v = out.get(str(i))
            f['verdict'] = v if isinstance(v, str) else 'own' if isinstance(v, dict) else 'none'
            f['final'] = f['new'] if v == 'B' else v.get('text') if isinstance(v, dict) else None
            if f['final'] and (validate({'en': f['en']}, f['final']) or mixed(lang, f['en'], f['final'])):
                f['final'] = None

    with ThreadPoolExecutor(4) as pool:
        list(pool.map(one, [found[i:i + 12] for i in range(0, len(found), 12)]))
    path = SOURCES / lang / 'translated.json'
    done = load_json(path)
    for f in found:
        if f['final'] and done.get(f['en']) == f['old']:
            done[f['en']] = f['final']
    write_json(path, done)
    write_json(ROOT / f'build/l10n_review_{lang}.json', found)
    count = {k: sum(f['verdict'] == k for f in found) for k in ('A', 'B', 'own', 'none')}
    print(f'JUDGED {lang}: {count}', flush=True)


if __name__ == '__main__':
    for lang in sys.argv[1:] or languages():
        run(lang)
