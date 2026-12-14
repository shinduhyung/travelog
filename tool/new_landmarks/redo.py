"""Forgets texts written from a source that was corrected afterwards, and refused ones."""
import json

from fetch_wiki import HERE
from fix_sources import TITLES

path = HERE / 'written.json'
done = json.loads(path.read_text(encoding='utf8'))
fixed = set(TITLES) | set(json.loads((HERE / 'web_notes.json').read_text(encoding='utf8')))
stale = {r['name'] for r in json.loads((HERE / 'review.json').read_text(encoding='utf8')) if r['old'] in fixed}
path.write_text(json.dumps({k: v for k, v in done.items() if v and k not in stale}, ensure_ascii=False, indent=1), encoding='utf8')
print('kept', sum(bool(v) and k not in stale for k, v in done.items()))
