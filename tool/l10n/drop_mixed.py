"""Remove this run's landmark translations with stray scripts so translate_landmarks.py redoes them.
Only texts that are not in git HEAD are touched."""
import json
import subprocess
import sys

from build import ROOT, SOURCES, languages, load_json, write_json
from translate_landmarks import mixed, texts

sys.stdout.reconfigure(encoding='utf-8')
wanted = texts()
for lang in languages():
    path = SOURCES / lang / 'translated.json'
    head = json.loads(subprocess.run(['git', 'show', f'HEAD:tool/l10n/{lang}/translated.json'], cwd=ROOT, capture_output=True).stdout)
    done = load_json(path)
    bad = [s for s in done if s in wanted and s not in head and mixed(lang, s, done[s])]
    for s in bad:
        if '-v' in sys.argv:
            print(lang, '|', wanted[s], '|', done[s][:160].replace('\n', ' / '))
        if '-n' not in sys.argv:
            del done[s]
    if bad and '-n' not in sys.argv:
        write_json(path, done)
    print(lang, len(bad))
