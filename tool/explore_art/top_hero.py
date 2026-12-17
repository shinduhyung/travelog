"""The ten most iconic sights, taking turns on the Global Top Attractions card.

Every picture is built from the same six rainbow colours, so the card keeps its
rainbow theme without drawing a rainbow.

    python tool/explore_art/top_hero.py      # writes assets/explore_art/top_hero_*.webp
"""
import math
import random
import sys

sys.dont_write_bytecode = True

import draw
from activities import circ, ell, line, path, poly, rect

PINK, ORANGE, AMBER, GREEN, BLUE, VIOLET = RB = ['#EC4899', '#F97316', '#F59E0B', '#22C55E', '#0EA5E9', '#8B5CF6']
DK = ['#BE2A76', '#CE520A', '#C67C04', '#158F45', '#0A7AAE', '#6A3BD0']
NAVY = '#1F2556'
CREAM = '#FFF6E6'


def stroke(d, c, w, op=1):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" opacity="{op}"/>'


def clip(i, shape, body):
    return f'<clipPath id="{i}">{shape}</clipPath><g clip-path="url(#{i})">{body}</g>'


def bands(colors, top=0, bottom=100):
    """Flat horizontal colour bands, listed from the top."""
    h = (bottom - top) / len(colors)
    return ''.join(rect(0, top + i * h, 200, h + .3, c) for i, c in enumerate(colors))


def cloud(x, y, k, c='#FFFFFF', op=1):
    return (f'<g opacity="{op}">' + circ(x, y, 4 * k, c) + circ(x + 5 * k, y - 2 * k, 5.4 * k, c)
            + circ(x + 11 * k, y, 4 * k, c) + rect(x, y, 11 * k, 4 * k, c) + '</g>')


def stars(seed, n, h, c='#FFFFFF'):
    rnd = random.Random(seed)
    return ''.join(circ(rnd.uniform(2, 198), rnd.uniform(2, h), rnd.choice([.35, .5, .7]), c, .85) for _ in range(n))


def bird(x, y, c=NAVY):
    return stroke(f'M{x - 3} {y - 1.5}Q{x - 1.5} {y - 3} {x} {y}Q{x + 1.5} {y - 3} {x + 3} {y - 1.5}', c, .7)


def burst(x, y, r, c, n=12):
    o = ''
    for i in range(n):
        a = math.tau * i / n
        cs, sn = math.cos(a), math.sin(a)
        o += stroke(f'M{x + cs * r * .38:.2f} {y + sn * r * .38:.2f}L{x + cs * r * .8:.2f} {y + sn * r * .8:.2f}', c, 1.1)
        o += circ(x + cs * r, y + sn * r, .8, c)
    return o + circ(x, y, r * .14, '#FFFFFF')


def eiffel():  # the tower under six colours of fireworks
    s = rect(0, 0, 200, 100, '#1C2456') + stars(2, 60, 70)
    for x, y, r, c in [(46, 26, 19, PINK), (158, 22, 17, BLUE), (24, 56, 11, AMBER), (142, 52, 12, GREEN), (68, 52, 9, VIOLET), (182, 48, 10, ORANGE)]:
        s += burst(x, y, r, c)
    # skyline of roofs
    rnd = random.Random(9)
    x = -4
    while x < 204:
        w, h = rnd.uniform(10, 18), rnd.uniform(8, 17)
        s += rect(x, 90 - h, w, h + 10, '#323B78') + poly([(x - .6, 90 - h), (x + 2, 90 - h - 3.6), (x + w - 2, 90 - h - 3.6), (x + w + .6, 90 - h)], '#46509A')
        for k in range(int(w // 4)):
            s += rect(x + 1.6 + k * 4, 93 - h, 1.6, 2.6, '#FFD877', .3, .9)
        x += w + .6
    gold, shade = '#FFC531', '#E09B12'
    body = 'M99 14H101L103 40Q106 62 126 96H114Q108 76 100 76Q92 76 86 96H74Q94 62 97 40Z'
    s += path(body, gold) + path('M100 14H101L103 40Q106 62 126 96H114Q108 76 100 76Z', shade)
    for y, w in [(40, 11), (60, 17), (78, 32)]:
        s += rect(100 - w / 2, y, w, 3, '#FFE29A', 1)
    for y in range(45, 58, 4):
        s += stroke(f'M96.600 {y}L103.400 {y + 4}M103.400 {y}L96.600 {y + 4}', shade, .6)
    s += rect(97.8, 10, 4.4, 5, '#FFE29A', 1) + line('M100 10V3', gold, 1)
    s += rect(0, 95, 200, 5, '#141A40')
    for x in [14, 34, 52, 148, 168, 188]:
        s += circ(x, 94, 5, '#1F7A58') + circ(x + 4, 95, 3.6, '#2A9468')
    return s


def great_wall():  # the wall riding ridges that turn colour with distance
    s = bands(['#FFD9C2', '#FFE3C6', '#FFEDD0']) + circ(154, 26, 13, '#FFF6D2')
    s += cloud(20, 18, 1.3, '#FFFFFF', .9) + cloud(98, 12, .9, '#FFFFFF', .9) + bird(52, 30) + bird(61, 26) + bird(70, 32)
    s += path('M0 52L28 30L50 46L80 24L112 50L138 36L166 52L188 38L200 46V100H0Z', VIOLET)
    s += path('M0 64Q22 44 46 56T96 50Q120 40 146 58T200 54V100H0Z', BLUE)
    s += path('M0 72Q30 56 62 68T128 62Q160 52 200 70V100H0Z', GREEN)
    s += path('M0 88Q40 70 84 84T160 78Q184 76 200 84V100H0Z', AMBER)
    # the wall
    d = 'M-6 98C30 96 52 74 78 76S108 90 128 76S140 56 160 56S180 66 206 46'
    s += stroke(d, '#8A4A2C', 8.6) + stroke(d, '#F2C79A', 5.6)
    s += f'<path d="{d}" fill="none" stroke="#8A4A2C" stroke-width="2.400" stroke-dasharray="1.800 2.200" transform="translate(0 -4.600)"/>'

    def tower(x, y, k):
        o = rect(-7, -13, 14, 17, '#F2C79A') + rect(2, -13, 5, 17, '#D9A26E') + rect(-8.5, -15, 17, 3, '#8A4A2C')
        o += ''.join(rect(a, -18, 2.8, 3.4, '#F2C79A') for a in (-8, -3.4, 1.2, 5.4))
        o += path('M-4.500 -6Q-2.600 -10 -.700 -6V-3H-4.500Z', '#5A2E1E') + path('M1.400 -6Q3.200 -10 5 -6V-3H1.400Z', '#5A2E1E')
        o += line('M0 -18V-27', '#5A2E1E', .7) + path('M0 -27L9 -24.500L0 -22Z', PINK)
        return f'<g transform="translate({x} {y}) scale({k})">{o}</g>'

    s += tower(78, 76, 1.15) + tower(160, 56, .85) + tower(20, 92, 1.3)
    s += path('M0 100Q30 90 66 96T140 94Q176 86 200 92V100Z', ORANGE)
    for x, y in [(96, 95), (110, 98), (132, 96), (184, 93), (174, 97), (52, 97)]:
        s += circ(x, y, 3.4, PINK) + circ(x - 1, y - 1, 1.2, '#FFD3E8')
    return s


def pyramids():  # Giza against a sunset in bands
    s = bands([VIOLET, '#B75FD6', PINK, '#F8617A', ORANGE, AMBER], 0, 72) + rect(0, 71.5, 200, 28.5, AMBER)
    s += circ(100, 66, 27, '#FFE9A0') + stars(4, 24, 18)

    def pyramid(x, base, w, h):
        return (poly([(x - w, base), (x, base - h), (x + w * .34, base)], '#F6C667') + poly([(x + w * .34, base), (x, base - h), (x + w, base)], '#B9742F')
                + ''.join(stroke(f'M{x - w * (1 - k / 7) + 1:.2f} {base - h * k / 7:.2f}H{x + w * .34 * (1 - k / 7):.2f}', '#D99F47', .5) for k in range(1, 6)))

    s += pyramid(52, 76, 38, 40) + pyramid(116, 78, 46, 52) + pyramid(166, 75, 28, 30)
    s += path('M0 72Q50 66 104 76T200 72V100H0Z', '#F2B44C') + path('M0 88Q56 76 116 88T200 86V100H0Z', '#D98A2E')

    def camel(x, y, k, saddle):
        c = '#3A2350'
        o = path('M-9 0Q-9 -6 -4 -6Q-2 -12 2 -6Q6 -7 8 -3L11 -10Q11 -13 14 -12.500L16 -11L13 -9.500L10.500 -1Q8 3 2 2H-6Z', c)
        o += line('M-7 1L-8 9M-3 2L-2 9M3 2L2 9M7 1L9 9', c, 1.4) + path('M-4 -5Q0 -9 4 -5L5 0H-5Z', saddle)
        o += circ(0, -12, 1.9, c) + path('M-2 -10H2L3 -5H-3Z', saddle)
        return f'<g transform="translate({x} {y}) scale({k})">{o}</g>'

    return s + camel(34, 84, 1.05, PINK) + camel(62, 86, .95, BLUE) + camel(88, 87, .85, GREEN)


def liberty():  # Liberty before rays in six colours, ferry on the harbour
    s = rect(0, 0, 200, 100, CREAM)
    cx, cy = 100, 30
    for i in range(24):
        a, b = math.tau * i / 24, math.tau * (i + .62) / 24
        s += poly([(cx, cy), (cx + 170 * math.cos(a), cy + 170 * math.sin(a)), (cx + 170 * math.cos(b), cy + 170 * math.sin(b))], RB[i % 6], .8)
    s += circ(cx, cy, 25, CREAM)
    s += rect(0, 80, 200, 20, '#1F6FA8')
    for x, y in [(10, 85), (38, 93), (150, 87), (176, 94), (66, 97)]:
        s += rect(x, y, 14, 1, '#9FD8F2', .5)
    s += path('M74 86Q82 78 100 78T126 86Z', '#3C8C5A') + poly([(84, 81), (87, 70), (113, 70), (116, 81)], '#D8C29A') + rect(89, 60, 22, 11, '#EAD7B0') + rect(89, 60, 22, 2, '#B99C70') + rect(104, 62, 7, 9, '#C7AD80')
    teal, deep, light = '#5CC2AC', '#35978A', '#8FDCCB'
    s += path('M92 60L95 38Q96 34 100 34Q105 34 106 38L110 60Z', teal) + path('M101 34Q105 34 106 38L110 60H101L103 44Z', deep)
    s += stroke('M96 40L93 58M99 42L98 58', light, .9)
    s += circ(100, 29, 4.6, teal) + path('M101 25Q105 27 104 32L101 33Z', deep)
    for a in range(-72, 73, 24):
        r = math.radians(a)
        s += poly([(100 + 4 * math.sin(r - .22), 27 - 4 * math.cos(r - .22)), (100 + 11 * math.sin(r), 27 - 11 * math.cos(r)), (100 + 4 * math.sin(r + .22), 27 - 4 * math.cos(r + .22))], teal)
    s += path('M95 38L88 27L86.500 14H90.500L92 25L99 34Z', teal) + rect(85, 11.5, 7, 3, deep, 1) + path('M88.500 11.500Q83 6 88.500 0Q90 5 92.500 6Q93 10 88.500 11.500Z', AMBER) + path('M88.500 10.500Q86.500 8 88.500 5Q91 8 88.500 10.500Z', '#FFE680')
    s += poly([(103, 40), (112, 42), (110, 53), (101, 51)], deep) + line('M104 44H110M103.500 47H109', light, .6)
    s += path('M28 88H62L57 95H32Z', '#FFFFFF') + rect(35, 82, 20, 6, ORANGE, 1) + rect(40, 77, 9, 5, '#FFFFFF', 1) + ''.join(rect(37 + i * 4.5, 83.5, 2.4, 2.4, NAVY) for i in range(4))
    return s + stroke('M62 94Q70 92 80 95', '#FFFFFF', 1, .7)


def taj_mahal():  # the white tomb in a flower garden of six colours
    s = bands(['#8ED3F5', '#A9DEF7', '#C6EAF9', '#FFE1E8']) + cloud(14, 16, 1.4) + cloud(166, 24, 1.2) + bird(40, 34) + bird(50, 30) + bird(150, 14)
    for x in [4, 16, 28, 172, 184, 196]:
        s += ell(x, 56, 4.5, 14, '#2E9462') + ell(x + 2, 58, 2.4, 11, '#1F7A50')
    white, shade, pale = '#FFFDF7', '#DDD6EA', '#F1ECF6'
    s += rect(54, 62, 92, 7, pale) + rect(54, 68, 92, 2, shade)
    for x in (58, 134):
        s += rect(x, 20, 8, 43, white) + rect(x + 5, 20, 3, 43, shade) + ''.join(rect(x - 1, y, 10, 1.6, shade) for y in (32, 46))
        s += path(f'M{x - .5} 20Q{x - .5} 13 {x + 4} 11Q{x + 8.5} 13 {x + 8.5} 20Z', white) + line(f'M{x + 4} 11V7', AMBER, .8)
    s += rect(72, 38, 56, 24, white) + rect(112, 38, 16, 24, pale)
    s += path('M84 38C76 26 86 16 100 9C114 16 124 26 116 38Z', white) + path('M100 9C114 16 124 26 116 38H106C112 28 110 18 100 9Z', shade) + line('M100 9V2', AMBER, 1.1) + circ(100, 4.5, 1.4, AMBER)
    for x in (76, 116):
        s += rect(x + 1, 32, 6, 6, white) + path(f'M{x} 32Q{x} 27 {x + 4} 25Q{x + 8} 27 {x + 8} 32Z', white) + line(f'M{x + 4} 25V22', AMBER, .6)
    s += rect(90, 41, 20, 21, pale) + path('M93 62V50Q94 45 100 43Q106 45 107 50V62Z', '#7A6AA8')
    for x in (74.5, 82, 111.5, 119):
        for y in (43, 53):
            s += path(f'M{x} {y + 7}V{y + 2.5}Q{x + 3.2} {y - 1.5} {x + 6.4} {y + 2.5}V{y + 7}Z', '#A99CCB')
    s += rect(0, 69, 200, 31, '#3FA66B')
    s += poly([(92, 69), (108, 69), (136, 100), (64, 100)], '#F3E4C8') + poly([(95, 69), (105, 69), (124, 100), (76, 100)], '#5CC4E8')
    s += poly([(97, 70), (103, 70), (108, 88), (92, 88)], '#FFFDF7', .35) + ell(100, 71, 3, 1, '#FFFFFF', .7)
    rnd = random.Random(6)
    for side in (-1, 1):
        for row, c in enumerate(RB):
            y = 72 + row * 5.2
            x = 100 + side * (16 + row * 5)
            while 0 < x < 200:
                s += circ(x, y + rnd.uniform(-.6, .6), 1.3 + row * .28, c) + circ(x, y - .3, .5, CREAM)
                x += side * (4.4 + row * .7)
    return s


def colosseum():  # every arch lit in its own colour at dusk
    s = bands(['#2B2A66', '#47378A', '#6E469E', '#A4569C', '#DB6C8A', '#F59A7A']) + stars(7, 34, 36) + circ(170, 18, 8, '#FFF0C0') + circ(173.4, 16, 7, '#2B2A66')
    stone, shade, edge = '#F2D3A0', '#D4AA70', '#FBE5BC'
    outline = 'M26 88V30Q62 16 112 22L118 30L126 29L131 40L144 42L149 52Q166 54 174 60V88Z'
    s += path(outline, stone) + clip('col', f'<path d="{outline}"/>', rect(128, 0, 70, 100, shade, 0, .8))
    s += rect(26, 44, 122, 3, edge) + rect(26, 63, 148, 3, edge) + rect(26, 84, 148, 4, shade)

    def arches(y, h, xs, offset):
        o = ''
        for i, x in enumerate(xs):
            c = RB[(i + offset) % 6]
            o += path(f'M{x - 1.2} {y + h}V{y + 4}Q{x + 4} {y - 3.4} {x + 9.2} {y + 4}V{y + h}Z', edge)
            o += path(f'M{x} {y + h}V{y + 4.5}Q{x + 4} {y - 1.4} {x + 8} {y + 4.5}V{y + h}Z', c)
            o += path(f'M{x + 2} {y + h}V{y + 6}Q{x + 4} {y + 3} {x + 6} {y + 6}V{y + h}Z', '#FFFFFF', .35)
        return o

    xs = [31 + i * 12.6 for i in range(11)]
    s += arches(70, 14, xs, 0) + arches(50, 13, xs[:10], 2) + arches(32, 12, xs[:8], 4)
    s += ''.join(rect(33 + i * 12.6, 24.5 - (1.5 if 1 < i < 6 else 0), 3.4, 4, '#8A5A48', .6) for i in range(7))
    s += rect(0, 88, 200, 12, '#3B2F62') + rect(0, 88, 200, 1.4, '#7A5E92')
    for x in (10, 188):
        s += rect(x - .9, 74, 1.8, 16, '#3A2430') + ell(x, 68, 9, 7, '#1F6E54') + ell(x - 3, 66, 5, 3.6, '#2C8C68')
    for i, x in enumerate([54, 66, 120, 140, 152]):
        s += rect(x - 1.4, 91, 2.8, 5, RB[(i * 2) % 6], 1.2) + circ(x, 89.6, 1.6, '#E9B98C')
    return s


def machu_picchu():  # terraces stepping down in six colours below the peak
    s = bands(['#7FCBF0', '#9DD8F4', '#BEE6F7', '#DCF2FA']) + circ(34, 20, 9, '#FFF0AE')
    s += path('M0 56L22 36L48 58L60 46L80 62V100H0Z', '#7C8FD0') + path('M140 56L170 28L200 50V100H140Z', '#7C8FD0')
    s += path('M76 70Q94 58 100 30Q106 4 116 8Q124 10 128 28Q134 48 150 56Q162 62 170 76H76Z', '#2F8F68')
    s += path('M116 8Q124 10 128 28Q134 48 150 56Q162 62 170 76H128Q132 50 120 30Z', '#22704F')
    s += cloud(58, 46, 1.8, '#FFFFFF', .85) + cloud(142, 40, 1.2, '#FFFFFF', .8) + bird(150, 18) + bird(160, 14)
    s += path('M0 62Q40 54 90 62T200 60V100H0Z', '#4FAE6E')
    steps = [(RB[5], 30, 104), (RB[4], 24, 116), (RB[3], 18, 130), (RB[2], 12, 146), (RB[1], 6, 164), (RB[0], -4, 186)]
    for i, (c, x0, x1) in enumerate(steps):
        y = 62 + i * 6.4
        s += path(f'M{x0} {y}H{x1}L{x1 + 7} {y + 6.4}H{x0 - 3}Z', c) + rect(x0 - 3, y + 4.6, x1 - x0 + 10, 1.8, DK[5 - i])

    def house(x, y, w, h):
        o = rect(x, y - h, w, h, '#E9D9BE') + poly([(x - 1, y - h), (x + w / 2, y - h - 6), (x + w + 1, y - h)], '#C9B394')
        return o + rect(x + w / 2 - 1.2, y - 4.6, 2.4, 4.6, '#6A5040') + rect(x + 1.6, y - h + 2, 2, 2.4, '#6A5040')

    s += house(46, 62, 13, 9) + house(62, 62, 10, 7) + house(34, 68.4, 11, 7) + house(80, 62, 9, 8)
    # llama
    w = '#FFF7EA'
    s += ell(172, 89, 10, 6, w) + path('M177 87L179 72Q180 69 184 70L188 72L187 75L183 75L182 90Z', w)
    s += poly([(179.5, 71), (180, 66), (182, 70)], w) + poly([(182.5, 70.5), (184.5, 66), (185, 71)], w) + circ(184, 73, .8, NAVY)
    s += line('M166 93V99M170 94V99M176 94V99M180 92V99', w, 2) + rect(167, 82.6, 9, 7, VIOLET, 1.4) + rect(167, 85, 9, 1.8, AMBER)
    return s


def parthenon():  # marble columns on the hill under a sky of broad colour sweeps
    s = rect(0, 0, 200, 100, '#FFE6B8') + circ(100, 46, 30, '#FFF3CF')
    for c, y in [(VIOLET, 0), (BLUE, 9), (GREEN, 18), (AMBER, 27), (ORANGE, 36), (PINK, 45)]:
        s += path(f'M0 {y}H200V{y + 6}Q150 {y + 22} 100 {y + 10}T0 {y + 16}Z', c)
    s += path('M0 66Q50 56 100 64T200 62V100H0Z', '#FFE6B8')
    marble, shade, edge = '#FFFDF6', '#D8CCE0', '#B7A6C6'
    s += path('M14 100Q30 74 52 74H150Q172 76 188 100Z', '#C98A62') + path('M122 74H150Q172 76 188 100H140Z', '#A86E4E')
    for i, (x, w) in enumerate([(42, 116), (46, 108), (50, 100)]):
        s += rect(x, 72 - i * 3, w, 3.2, marble if i % 2 == 0 else shade)
    for i in range(8):
        x = 54 + i * 12.4
        s += poly([(x, 66), (x + .8, 40), (x + 5.4, 40), (x + 6.2, 66)], marble) + rect(x + 4, 40, 1.8, 26, shade) + stroke(f'M{x + 2.4} 42V64', edge, .6)
        s += rect(x - .8, 37.6, 7.8, 2.6, marble)
    s += rect(50, 31, 100, 7, marble) + rect(50, 36, 100, 2, shade)
    s += ''.join(rect(54 + i * 6.2, 32, 2.4, 3.6, edge) for i in range(16))
    s += poly([(48, 31), (100, 14), (152, 31)], marble) + poly([(58, 29), (100, 17.6), (142, 29)], shade)
    s += circ(100, 25, 2.4, marble) + rect(84, 25.6, 8, 2.6, marble, 1) + rect(108, 25.6, 8, 2.6, marble, 1)
    # olive trees
    for x, y, k in [(20, 82, 1.2), (176, 80, 1.1), (36, 90, .8)]:
        o = stroke('M0 14Q-2 6 1 0', '#6A4A38', 2.4) + circ(-5, -2, 6, '#3F9A6A') + circ(4, -4, 7, '#4FB07C') + circ(1, 3, 5, '#2F845A')
        s += f'<g transform="translate({x} {y}) scale({k})">{o}</g>'
    return s


def sydney():  # the opera house sails lit up in colour for a night festival
    s = rect(0, 0, 200, 100, '#171F4F') + stars(12, 60, 52) + circ(170, 17, 7, '#FFF0C0')
    for x, y, r, c in [(30, 20, 11, PINK), (58, 34, 7, AMBER), (180, 42, 8, GREEN)]:
        s += burst(x, y, r, c, 10)
    s += stroke('M-10 66Q34 24 82 66', '#4B57A0', 2.4) + stroke('M-10 66H82', '#4B57A0', 1.6) + ''.join(stroke(f'M{x} 66V{y}', '#4B57A0', .7) for x, y in [(4, 53), (18, 47), (32, 45), (46, 45), (60, 50), (72, 58)])

    def sail(x, base, w, h, c, d):
        o = path(f'M{x} {base}Q{x + w * .18} {base - h * .86} {x + w} {base - h}Q{x + w * .92} {base - h * .42} {x + w * .62} {base}Z', c)
        o += path(f'M{x + w} {base - h}Q{x + w * .92} {base - h * .42} {x + w * .62} {base}H{x + w * .46}Q{x + w * .78} {base - h * .5} {x + w} {base - h}Z', d)
        return o + stroke(f'M{x + w * .12} {base - 3}Q{x + w * .34} {base - h * .7} {x + w * .9} {base - h * .93}', '#FFFFFF', .7, .6)

    s += sail(58, 72, 36, 36, VIOLET, DK[5]) + sail(78, 72, 42, 52, BLUE, DK[4]) + sail(102, 72, 40, 44, GREEN, DK[3])
    s += sail(128, 72, 34, 34, AMBER, DK[2]) + sail(148, 72, 28, 26, ORANGE, DK[1]) + sail(166, 72, 20, 18, PINK, DK[0])
    s += rect(52, 70, 140, 7, '#E9DCC4') + rect(52, 74, 140, 3, '#BCA98C') + ''.join(rect(x, 71, 3, 2.4, '#FFD877') for x in range(58, 188, 9))
    s += rect(0, 77, 200, 23, '#1D3A78')
    for i, (x, w) in enumerate([(68, 22), (90, 26), (112, 24), (136, 20), (155, 16), (172, 12)]):
        c = [VIOLET, BLUE, GREEN, AMBER, ORANGE, PINK][i]
        for j in range(5):
            s += rect(x + j * 1.4, 79.5 + j * 4, w - j * 3, 1.4, c, .7, .75 - j * .11)
    s += path('M14 86H46L41 92H18Z', '#FFFFFF') + rect(21, 81, 18, 5, ORANGE, 1) + ''.join(rect(23 + i * 4, 82.4, 2.2, 2.2, NAVY) for i in range(4))
    return s


def big_ben():  # the clock tower, the bridge and a red bus under a bright sky
    s = rect(0, 0, 200, 100, '#BFE7FA')
    for x, y, c, k in [(26, 20, PINK, 1), (48, 40, AMBER, .8), (66, 14, GREEN, .7), (160, 16, VIOLET, 1.05), (182, 40, BLUE, .8), (140, 38, ORANGE, .65), (14, 46, BLUE, .6)]:
        o = path('M0 -10C9 -10 11 3 0 10C-11 3 -9 -10 0 -10Z', c) + ell(-3.5, -4, 2, 3.4, '#FFFFFF', .45) + poly([(-1.6, 11.8), (0, 9.6), (1.6, 11.8)], c) + stroke('M0 12Q3 18 0 23T1 33', '#5A6A9A', .5)
        s += f'<g transform="translate({x} {y}) scale({k})">{o}</g>'
    s += cloud(72, 36, 1.3) + cloud(128, 14, 1)
    gold, shade, light, roof = '#E9C27A', '#C2985A', '#F7DCA4', '#3E5A78'
    # parliament
    for x in range(108, 196, 7):
        s += rect(x, 52, 7.2, 22, shade) + rect(x + 1.6, 56, 1.6, 14, '#7A5C38') + rect(x + 4.2, 56, 1.6, 14, '#7A5C38') + poly([(x, 52), (x + 1.5, 45), (x + 3, 52)], shade)
    s += rect(108, 50, 88, 3, light)
    s += rect(91, 30, 20, 46, gold) + rect(104, 30, 7, 46, shade) + ''.join(rect(x, 46, 1.4, 28, '#8A6A40') for x in (94, 97.5, 101, 106, 108.5))
    s += rect(88.5, 18, 25, 15, light) + rect(88.5, 31, 25, 2.4, shade)
    s += circ(101, 25, 6.6, roof) + circ(101, 25, 5.4, '#FFFDF5') + stroke('M101 25V21M101 25H104', NAVY, .9)
    s += rect(92, 11, 18, 7, gold) + ''.join(rect(x, 12.6, 2.2, 4, '#5A4228', 1) for x in (94.5, 99.9, 105.3))
    s += poly([(90, 11), (101, -2), (112, 11)], roof) + line('M101 -1V5', light, .8)
    # bridge and river
    s += rect(0, 73, 200, 6, '#3F9A72') + rect(0, 73, 200, 1.6, '#69BE96') + rect(0, 79, 200, 21, '#3D86C6')
    for x in range(-6, 200, 34):
        s += path(f'M{x} 100V89Q{x + 14} 76 {x + 28} 89V100Z', '#1F5C94') + rect(x + 28, 79, 6, 21, '#3F9A72')
    for x, y in [(6, 95), (40, 92), (108, 96), (142, 93), (176, 97)]:
        s += rect(x, y, 12, 1, '#BFE7FA', .5)
    # double-decker
    s += rect(34, 49, 40, 23, '#E5383B', 4) + rect(34, 60, 40, 1.6, '#FFF1D0')
    s += ''.join(rect(37 + i * 7, 52.5, 5.4, 6, '#CDEBFA', 1) for i in range(5)) + ''.join(rect(37 + i * 7, 63.5, 5.4, 5.4, '#CDEBFA', 1) for i in range(4)) + rect(66, 63.5, 5.4, 8.5, '#7A1E28', 1)
    for x in (43, 64):
        s += circ(x, 72, 4, NAVY) + circ(x, 72, 1.6, '#C9CCD8')
    return s


SCENES = [eiffel, great_wall, pyramids, liberty, taj_mahal, colosseum, machu_picchu, parthenon, sydney, big_ben]


def main():
    draw.render(SCENES, 720, 360, '0 0 200 100', 2, prefix='top_hero_')


if __name__ == '__main__':
    main()
