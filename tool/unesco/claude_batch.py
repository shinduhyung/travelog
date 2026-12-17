"""Write, fact-check and translate the UNESCO texts on the Claude Batch API.

  python tool/unesco/claude_batch.py write [--limit N]   # Sonnet writes from the official texts
  python tool/unesco/claude_batch.py check [--limit N]   # Haiku checks each against the source; Sonnet redoes failures
  python tool/unesco/claude_batch.py translate [lang ...] [--limit N]   # Haiku, into tool/l10n/<lang>/translated.json

Then `python tool/unesco/update.py apply`. Every step is resumable: finished
sites are skipped, and a batch already submitted is collected, not resent.
The key is ANTHROPIC_API_KEY in .env.
"""
import json
import re
import sys
import time

import anthropic

import update as u

sys.path.insert(0, str(u.ROOT / 'tool/city_travel'))
sys.path.insert(0, str(u.ROOT / 'tool/l10n'))
import deepseek_city  # noqa: E402  (only for reading .env)
from build import SOURCES, languages, load_json, read_reviewed, write_json  # noqa: E402
from translate import validate  # noqa: E402
from translate_landmarks import GUIDE, mixed, norm  # noqa: E402

WRITER = 'claude-sonnet-5-5'
CHEAP = 'claude-haiku-5-5'
PRICE = {WRITER: (2.0, 10.0), CHEAP: (0.10, 0.50)}  # $ per million tokens, before the batch discount
FIELDS = ('overview', 'history_significance', 'highlights')
CHECKED = u.HERE / 'checked.json'  # official id -> problems left after the last check
PENDING = u.HERE / 'batch.json'  # step -> batch id not yet collected
SONNET = False
client = anthropic.Anthropic(api_key=deepseek_city.env('ANTHROPIC_API_KEY'))


def schema(properties):
    return {'type': 'json_schema', 'schema': {'type': 'object', 'properties': properties,
                                              'required': list(properties), 'additionalProperties': False}}


STRING = {'type': 'string'}


def run(step, requests):
    """Submit {custom_id: params} as one batch (or resume it) and return {custom_id: parsed JSON}."""
    pending = u.read(PENDING, {})
    batch_id = pending.get(step)
    if not batch_id:
        if not requests:
            return {}
        batch_id = client.messages.batches.create(
            requests=[{'custom_id': k, 'params': v} for k, v in requests.items()]).id
        u.write_json(PENDING, {**pending, step: batch_id})
    print(step, batch_id, len(requests), 'requests', flush=True)
    while True:
        batch = client.messages.batches.retrieve(batch_id)
        if batch.processing_status == 'ended':
            break
        time.sleep(20)
    out, cost, failed = {}, 0.0, 0
    for result in client.messages.batches.results(batch_id):
        if result.result.type != 'succeeded':
            failed += 1
            if failed == 1:
                print(result.result, flush=True)
            continue
        message = result.result.message
        price_in, price_out = PRICE[message.model] if message.model in PRICE else PRICE[WRITER]
        cost += (message.usage.input_tokens * price_in + message.usage.output_tokens * price_out) / 2e6
        if message.stop_reason != 'end_turn':
            failed += 1
            continue
        try:
            out[result.custom_id] = json.loads(''.join(b.text for b in message.content if b.type == 'text'))
        except ValueError:
            failed += 1
    pending = u.read(PENDING, {})
    pending.pop(step, None)
    u.write_json(PENDING, pending)
    print(f'{step}: {len(out)} ok, {failed} failed, ${cost:.3f}', flush=True)
    return out


def source(i, y, existing):
    data = {'name': u.clean(y['name_en']), 'countries': y['states_names'], 'category': y['category'],
            'inscribed': str(y['date_inscribed'])[:4],
            'description': u.clean(y['description_en'] or y['short_description_en']),
            'evaluation': u.clean(y['justification_en'])[:4500],
            'parts': [u.clean(c['name']) for c in u.components(y)][:25]}
    if i not in existing:
        data['nearby_cities'] = u.near_cities(y)
    return data


def writer_request(data):
    fields = [*FIELDS, *(['city'] if 'nearby_cities' in data else [])]
    return {'model': WRITER, 'max_tokens': 3000, 'system': u.SYSTEM, 'thinking': {'type': 'between_tools'},
            'output_config': {'effort': 'low', 'format': schema({f: STRING for f in fields})},
            'messages': [{'role': 'user', 'content': json.dumps(data, ensure_ascii=False)}]}


def long_enough(texts):
    return all(len(texts.get(f, '')) > 120 for f in FIELDS)


def context():
    sites = u.official()
    u.match(u.read(u.ASSET), sites)
    return sites, set(u.read(u.ORIGINAL)), u.read(u.TEXTS, {})


def write(limit):
    sites, existing, done = context()
    todo = [i for i in sites if i not in done][:limit]
    out = run('write', {i: writer_request(source(i, sites[i], existing)) for i in todo})
    done.update({i: {k: u.clean(v) for k, v in t.items()} for i, t in out.items() if long_enough(t)})
    u.write_json(u.TEXTS, done)
    print(len(done), 'of', len(sites), 'written')


CHECKER = """You fact-check the texts of a travel app against their source.
Input: {"source": {...}, "texts": {...}}. List every statement in "texts" that the source
contradicts or does not support: wrong or added dates, numbers, names, places, superlatives
or causes. Report only material errors that would mislead a traveller. Harmless wording, summary,
mild adjectives ("smaller", "clifftop"), reasonable paraphrase and obvious geography are fine.
Ignore the "city" field: it is the traveller's base and need not appear in the source.
Return {"problems": [...]}, each problem one short sentence quoting the claim. Empty if all is supported."""


def check(limit):
    sites, existing, done = context()
    checked = u.read(CHECKED, {})
    todo = [i for i in done if i not in checked][:limit]
    out = run('check', {i: {
        'model': CHEAP, 'max_tokens': 6000, 'system': CHECKER,
        'output_config': {'effort': 'low', 'format': schema({'problems': {'type': 'array', 'items': STRING}})},
        'messages': [{'role': 'user', 'content': json.dumps(
            {'source': source(i, sites[i], existing), 'texts': done[i]}, ensure_ascii=False)}],
    } for i in todo})
    bad = {i: r['problems'] for i, r in out.items() if r['problems']}
    checked.update({i: [] for i, r in out.items() if not r['problems']})
    u.write_json(CHECKED, checked)
    print(f'{len(bad)} of {len(out)} flagged', flush=True)
    redo = {}
    for i, problems in bad.items():
        data = source(i, sites[i], existing)
        data['previous_draft'] = done[i]
        data['fix_these_unsupported_claims'] = problems
        redo[i] = writer_request(data)
    for i, texts in run('redo', redo).items():
        if long_enough(texts):
            done[i] = {k: u.clean(v) for k, v in texts.items()}
            checked[i] = bad[i]  # kept for review: these were rewritten
    u.write_json(u.TEXTS, done)
    u.write_json(CHECKED, checked)


JUNK = re.compile(r"[{}\[\]|]|'''|\*\*|(\. ){4}|(\b\S+[.!] )\2\2|[\"']city[\"']")


def translate(langs, limit):
    """One request per site and language: its name and three texts, whichever are missing."""
    sites = u.read(u.ASSET)[::-1][:limit]  # newest sites first
    requests, asked = {}, {}
    for lang in langs:
        folder = SOURCES / lang
        have = {norm(s) for s in load_json(folder / 'translated.json', {})}
        have |= {norm(s) for s in read_reviewed(folder / 'reviewed.tsv')}
        meta = load_json(folder / 'meta.json')
        style = folder / 'style.md'
        system = (f"You translate English texts of a travel app into {meta['english_name']} "
                  f"({meta['name']}, {lang}).\nRules:{GUIDE}\n"
                  f"{style.read_text(encoding='utf8') if style.exists() else ''}\n"
                  'Input: {"site": context only, "texts": {key: English}}. Return the same keys translated. '
                  "Use the established names of places and World Heritage sites in the target language. "
                  "Each value is one paragraph: never add line breaks or lists. Write every proper noun "
                  "wholly in the target script; never switch script inside a word.")
        for n, site in enumerate(sites):
            texts = {f: site[f] for f in ('name', *FIELDS) if site.get(f) and norm(site[f]) not in have}
            if not texts:
                continue
            key = f'{lang}_{n}'
            asked[key] = (lang, texts)
            # --sonnet: for what Haiku keeps getting wrong (mostly Latin letters inside Cyrillic).
            strong = {'model': WRITER, 'thinking': {'type': 'between_tools'}} if SONNET else {'model': CHEAP}
            requests[key] = {
                **strong, 'max_tokens': 8000, 'system': system,
                # Haiku slips into Latin letters in Arabic at low effort.
                'output_config': {'effort': 'medium' if lang == 'ar' else 'low',
                                  'format': schema({f: STRING for f in texts})},
                'messages': [{'role': 'user', 'content': json.dumps(
                    {'site': site['name'], 'texts': texts}, ensure_ascii=False)}],
            }
    out = run('translate', requests)
    good, rejected = {}, 0
    for key, values in out.items():
        if key not in asked:
            continue
        lang, texts = asked[key]
        for field, english in texts.items():
            value = values.get(field, '')
            if '\n' not in english:
                value = ' '.join(value.split()) if lang not in ('ja', 'zh-Hans', 'zh-Hant') else value.replace('\n', '')
            item = {'id': 0, 'en': english}
            # A site name may rightly stay as it is (proper nouns); a sentence may not.
            junk = (JUNK.search(value) and not JUNK.search(english)) or len(value) > 3 * len(english) + 40
            ok = not mixed(lang, english, value) and (field == 'name' or not validate(item, value))
            if value and not junk and ok:
                good.setdefault(lang, {})[english] = value
            else:
                rejected += 1
    for lang, values in good.items():
        path = SOURCES / lang / 'translated.json'
        write_json(path, {**load_json(path, {}), **values})
    print(f'translated {sum(map(len, good.values()))}, rejected {rejected} (rerun to retry them)')


if __name__ == '__main__':
    args = sys.argv[1:]
    limit = None
    if '--limit' in args:
        at = args.index('--limit')
        limit = int(args[at + 1])
        del args[at:at + 2]
    if '--sonnet' in args:
        args.remove('--sonnet')
        SONNET = True
    step = args.pop(0)
    if step == 'translate':
        translate(args or languages(), limit)
    else:
        {'write': write, 'check': check}[step](limit)
