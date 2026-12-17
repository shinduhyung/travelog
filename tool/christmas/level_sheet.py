"""python tool/christmas/level_sheet.py <out.png>: originals (top) vs Christmas (bottom), on light and dark."""
import sys
from pathlib import Path
from PIL import Image
R = Path(__file__).resolve().parents[2]
N = ['rookie','explorer','adventurer','nomad','globetrotter','worldmaster','legend']
W = 220
s = Image.new('RGBA', (W*7, W*4), (245,245,245,255))
for k, n in enumerate(N):
    for row, p in enumerate([R/f'assets/badge_levels/{n}.png', R/f'assets/christmas/level_{n}.png']*2):
        if row >= 2: s.paste((40,40,50,255), (k*W, row*W, k*W+W, row*W+W))
        if p.exists(): s.alpha_composite(Image.open(p).convert('RGBA').resize((W,W), Image.LANCZOS), (k*W, row*W))
s.save(sys.argv[1])
