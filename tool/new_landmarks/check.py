"""Second opinion on written.json: a stronger model names wrong facts and gives corrected fields -> issues.json."""
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import write

HERE = Path(__file__).resolve().parent
import deepseek_city  # noqa: E402

SYSTEM = """You fact-check short landmark entries of a travel app. Most are fine. Report an entry only if you are confident that something in it is factually wrong, about a different place, misleading to a visitor (a thing that is not there or no longer possible), self-repeating (a highlight repeats the overview or another highlight), or awkward/unnatural English. Also check "city": it must be the real city or nearest town of the place, in its usual English name. Do not report matters of taste or missing information.
For each problem return the corrected text of only the fields that change, same length and style as before, plain and calm, without adding new numbers. highlights is always all 3 items, each ending with a full stop.
Return {"issues": [{"name": ..., "problem": "<short>", "fix": {"<field>": ...}}]}; an empty list if all are fine."""


def ask(user):
    return deepseek_city.ask_claude(SYSTEM, user, 8000)


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    done = json.loads((HERE / 'written.json').read_text(encoding='utf8'))
    data = {x['name']: x for x in json.loads((write.ROOT / 'assets/all_landmarks.json').read_text(encoding='utf8'))}
    rows = [{'name': n, 'country': data[n]['countriesIsoA3'], **{k: v[k] for k in ('overview', 'history_significance', 'highlights', 'city') if v.get(k)}}
            for n, v in done.items() if v]
    original = deepseek_city.urllib.request.Request
    batches = [rows[i:i + 20] for i in range(0, len(rows), 20)]

    failed = []

    def one(batch):
        known = {r['name'] for r in batch}
        for _ in range(3):
            try:
                out = ask(json.dumps(batch, ensure_ascii=False))
            except SystemExit:
                continue
            if isinstance(out, dict) and isinstance(out.get('issues'), list):
                found = out['issues']
            elif isinstance(out, dict) and 'fix' in out:  # a single bare issue
                found = [out]
            elif isinstance(out, list):  # bare issues, or several {"issues": []}
                found = [i for o in out if isinstance(o, dict) for i in (o.get('issues') if 'issues' in o else [o])]
            else:
                continue
            return [i for i in found if isinstance(i, dict) and i.get('name') in known and i.get('fix')]
        failed.extend(known)
        return []

    # ask_claude always names the small model; swap it on the way out

    def stronger(url, data=None, headers=None, **kw):
        if data:
            data = json.dumps({**json.loads(data), 'model': 'claude-sonnet-5-5'}).encode()
        return original(url, data=data, headers=headers or {}, **kw)

    deepseek_city.urllib.request.Request = stronger
    with ThreadPoolExecutor(5) as pool:
        issues = [i for part in pool.map(one, batches) for i in part]
    (HERE / 'issues.json').write_text(json.dumps(issues, ensure_ascii=False, indent=1), encoding='utf8')
    print(len(rows), 'checked,', len(issues), 'issues | not checked:', failed)
