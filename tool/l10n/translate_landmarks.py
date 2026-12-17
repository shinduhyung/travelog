"""Translate landmark descriptions that a language is still missing.

  python tool/l10n/translate_landmarks.py ko [ja ...] [--limit N]   # no names: all languages

translate.py only picks up strings some language already has, so texts of newly
added landmarks need this first. Results are validated and saved per batch into
<lang>/translated.json; rerun to fill whatever failed.
"""
import json
import re
import sys
import threading
from concurrent.futures import ThreadPoolExecutor

from build import ROOT, SOURCES, languages, load_json, read_reviewed, write_json
from translate import validate

sys.path.insert(0, str(ROOT / 'tool/city_travel'))
import deepseek_city  # noqa: E402
from deepseek_city import ask  # noqa: E402


def no_fallback(*_):
    sys.exit('DeepSeek is out of balance or refused the key')


deepseek_city.ask_claude = no_fallback  # thousands of texts: stop rather than pay for the dearer model

BATCH_CHARS = 4500
GUIDE = (SOURCES / 'GUIDE.md').read_text(encoding='utf8').split('## Rules')[1].split('## Procedure')[0]
lock = threading.Lock()


SCRIPTS = {'han': '一-龥', 'kana': 'ぁ-んァ-ヺ', 'hangul': '가-힣', 'cyrillic': 'А-Яа-яЁёЂ-ћђ-џ', 'arabic': 'ء-ي',
           'greek': 'Α-Ωα-ωά-ώ', 'thai': 'ก-๛', 'hebrew': 'א-ת', 'devanagari': 'ऀ-ॿ'}
OWN = {'ja': ('han', 'kana'), 'ko': ('hangul',), 'zh-Hans': ('han',), 'zh-Hant': ('han',), 'ru': ('cyrillic',),
       'bg': ('cyrillic',), 'sr': ('cyrillic',), 'ar': ('arabic',), 'el': ('greek',), 'th': ('thai',)}


def mixed(lang, source, value):
    """The translator sometimes slips into another script mid-word: 'شenyang', '米ombo林地'."""
    own = OWN.get(lang, ())
    if lang == 'ko':  # hanja in brackets explains a word
        value = re.sub(r'\([^)]*\)', '', value)
    for name, chars in SCRIPTS.items():
        if name not in own and re.search(f'[{chars}]', value) and not re.search(f'[{chars}]', source):
            return True
    if not own:
        return False
    letters = ''.join(SCRIPTS[name] for name in own)
    latin = 'A-Za-zÀ-ɏ'
    known = set(re.findall(f'[{latin}]+', source))
    for word in re.findall(f'[{latin}]+', value):
        glued = re.search(f'[{letters}]{word}|{word}[{letters}]', value)
        if not glued:
            continue
        # Units and names written in Latin are fine in text without spaces; half words are not.
        if word not in known and not re.fullmatch('k?m|[cm]m|kg|ha|[A-Z]+|m', word):
            return True
        if lang in ('ru', 'bg', 'sr', 'ar', 'el') and word.islower() and len(word) > 2:
            return True
    return False


def norm(text):
    return text.strip().lower()


def texts():
    seen = {}
    newest_first = reversed(load_json(ROOT / 'assets/all_landmarks.json'))
    heritage = load_json(ROOT / 'assets/unesco_landmarks.json')
    for item in [*newest_first, *heritage]:
        for field in ('overview', 'history_significance', 'highlights'):
            value = item.get(field)
            if isinstance(value, str) and value.strip():
                seen.setdefault(value, item['name'])
    for item in heritage:  # site names are shown through tr() too
        seen.setdefault(item['name'], item['name'])
    return seen


def run(lang, limit):
    folder = SOURCES / lang
    path = folder / 'translated.json'
    done = load_json(path, {})
    have = {norm(s) for s in done} | {norm(s) for s in read_reviewed(folder / 'reviewed.tsv')}
    todo = [(s, n) for s, n in texts().items() if norm(s) not in have][:limit]
    batches, size = [[]], 0
    for pair in todo:
        if size > BATCH_CHARS:
            batches.append([])
            size = 0
        batches[-1].append(pair)
        size += len(pair[0])
    meta = load_json(folder / 'meta.json')
    style = folder / 'style.md'
    system = (
        f"You translate English texts of a travel app into {meta['english_name']} ({meta['name']}, {lang}).\n"
        f"Rules:{GUIDE}\n{style.read_text(encoding='utf8') if style.exists() else ''}\n"
        'Input: a JSON array of {id, landmark, en}. "landmark" is context only. '
        'Return one JSON object mapping every id (as a string) to the translation of "en".'
    )
    failed = 0

    def one(batch):
        nonlocal failed
        rest = batch
        for _ in range(3):
            items = [{'id': i, 'landmark': n, 'en': s} for i, (s, n) in enumerate(rest)]
            try:
                out = ask(system, json.dumps(items, ensure_ascii=False), 8000)
            except (Exception, SystemExit) as e:
                print(f'{lang}: {str(e)[:150]}', flush=True)
                continue
            if not isinstance(out, dict):
                continue
            good = {}
            for item in items:
                value = out.get(str(item['id']))
                if isinstance(value, str) and not validate(item, value) and not mixed(lang, item['en'], value):
                    good[item['en']] = value
            with lock:
                done.update(good)
                write_json(path, done)
            rest = [pair for pair in rest if pair[0] not in good]
            if not rest:
                return
        failed += len(rest)

    with ThreadPoolExecutor(10) as pool:
        list(pool.map(one, [b for b in batches if b]))
    print(f'{lang}: {len(todo) - failed}/{len(todo)} translated', flush=True)


if __name__ == '__main__':
    args = sys.argv[1:]
    limit = None
    if '--limit' in args:
        i = args.index('--limit')
        limit = int(args[i + 1])
        del args[i:i + 2]
    for lang in args or languages():
        run(lang, limit)
