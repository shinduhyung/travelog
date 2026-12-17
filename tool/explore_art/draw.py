"""Flat illustrations for the Cultural / Natural / Activities category cards.

Each scene follows the subject of the photo it replaces. Canvas is 100x100;
the bottom quarter stays dark because the card title is printed over it.

    python tool/explore_art/draw.py          # writes assets/explore_art/*.webp
"""
import math
import os
import random
import subprocess
import tempfile

from PIL import Image

from activities import ACTIVITIES

OUT = 'assets/explore_art'
SIZE = 360
CHROME = r'C:\Program Files\Google\Chrome\Application\chrome.exe'


def rect(x, y, w, h, c, rx=0):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{c}"/>'


def circ(x, y, r, c):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>'


def ell(x, y, rx, ry, c):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{c}"/>'


def poly(pts, c):
    return f'<polygon points="{pts}" fill="{c}"/>'


def path(d, c):
    return f'<path d="{d}" fill="{c}"/>'


def stroke(d, c, w):
    return (f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" '
            'stroke-linecap="round" stroke-linejoin="round"/>')


def arch(cx, bottom, w, h, c):
    r = w / 2
    return path(f'M{cx - r} {bottom}V{bottom - h + r}A{r} {r} 0 0 1 {cx + r} {bottom - h + r}V{bottom}Z', c)


def dome(cx, bottom, w, h, c):
    return path(
        f'M{cx - w * .4} {bottom}C{cx - w * .66} {bottom - h * .45} {cx - w * .1} {bottom - h * .62} {cx} {bottom - h}'
        f'C{cx + w * .1} {bottom - h * .62} {cx + w * .66} {bottom - h * .45} {cx + w * .4} {bottom}Z', c)


def sky(c):
    return rect(0, 0, 100, 100, c)


def ground(c, y=78):
    return rect(0, y, 100, 100 - y, c)


def pine(x, base, h, c):
    s = ''
    for i in range(3):
        y = base - h * .24 * i
        half = h * (.28 - .06 * i)
        s += poly(f'{x - half},{y - h * .1} {x},{y - h * .52} {x + half},{y - h * .1}', c)
    return s + rect(x - .8, base - h * .12, 1.6, h * .12 + 1, c)


def tree(x, base, r, crown, trunk='#4A2C1C'):
    return rect(x - 1, base - r, 2, r, trunk) + circ(x, base - r * 1.5, r, crown)


def cloud(x, y, s, c='#FFFFFF'):
    return (circ(x, y, 4 * s, c) + circ(x + 5 * s, y - 2 * s, 5 * s, c)
            + circ(x + 11 * s, y, 4 * s, c) + rect(x, y, 11 * s, 4 * s, c))


def stars(seed, n, ymax, c='#FFF3CF'):
    rnd = random.Random(seed)
    return ''.join(circ(round(rnd.uniform(3, 97), 1), round(rnd.uniform(3, ymax), 1),
                        rnd.choice([.35, .5, .7]), c) for _ in range(n))


def eaves(cx, top, half, ridge, c, h=9):
    return path(
        f'M{cx - ridge} {top}H{cx + ridge}Q{cx + half - 8} {top + h * .75} {cx + half} {top + h * .55}'
        f'L{cx + half - 3} {top + h}H{cx - half + 3}L{cx - half} {top + h * .55}'
        f'Q{cx - half + 8} {top + h * .75} {cx - ridge} {top}Z', c)


# --------------------------------------------------------------- cultural
def ancient_ruins():  # Stonehenge at sunset
    s = sky('#F0A04B') + rect(0, 0, 100, 22, '#C8703A') + circ(76, 40, 11, '#FFE08A')
    s += rect(0, 52, 100, 12, '#F7C983') + ground('#4E5A33', 62) + ground('#2F3A22', 78)
    st, sh = '#6F7A86', '#515B68'
    for x, y, h in [(17, 40, 28), (29, 38, 30), (44, 37, 31), (56, 37, 31), (71, 40, 28), (82, 43, 25)]:
        s += rect(x, y, 7, h, st, 1.5) + rect(x + 4.5, y, 2.5, h, sh)
    s += rect(16, 37, 21, 5, sh, 1) + rect(43, 34, 22, 5, st, 1) + rect(70, 39, 20, 5, sh, 1)
    s += rect(8, 68, 14, 4, st, 2) + rect(62, 70, 18, 4, sh, 2)
    return s


def historical_sites():  # black-and-white: tank and a guard walking past
    s = sky('#D9D9D6') + rect(52, 8, 48, 40, '#A9A9A6') + rect(0, 20, 30, 28, '#B9B9B6')
    for x in range(56, 96, 8):
        for y in range(13, 40, 9):
            s += rect(x, y, 4, 5, '#70706E')
    s += ground('#8B8B88', 56) + ground('#3E3E3D', 78)
    s += rect(4, 52, 54, 16, '#4A4A49', 8) + ''.join(circ(x, 61, 5, '#8F8F8C') for x in (13, 24, 35, 46))
    s += poly('10,52 50,52 46,43 16,43', '#5E5E5C') + rect(20, 35, 22, 10, '#6E6E6B', 4)
    s += stroke('M40 39 L72 29', '#4A4A49', 3.6)
    g = '#1F1F1F'
    s += circ(76, 37, 5, g) + poly('68,44 84,44 82,62 70,62', g)
    s += poly('70,62 76,62 73,79 68,79', g) + poly('76,62 82,62 86,79 81,79', g)
    s += rect(71, 49, 10, 2, '#CFCFCC')
    return s


def archaeological_sites():  # cave paintings on ochre rock
    s = sky('#C99A45') + path('M0 18Q30 8 55 18T100 12V0H0Z', '#A9792F')
    s += ell(30, 40, 26, 14, '#DDB968') + ell(76, 62, 24, 12, '#D3AC58')

    def animal(x, y, k, c):
        return (ell(x, y, 10 * k, 5 * k, c) + circ(x + 11 * k, y - 4 * k, 3.2 * k, c)
                + stroke(f'M{x + 8 * k} {y - 2 * k}L{x + 11 * k} {y - 4 * k}', c, 3 * k)
                + stroke(f'M{x - 7 * k} {y + 3 * k}l{-3 * k} {8 * k}M{x - 3 * k} {y + 3 * k}l{1 * k} {8 * k}'
                         f'M{x + 4 * k} {y + 3 * k}l{-1 * k} {8 * k}M{x + 7 * k} {y + 3 * k}l{3 * k} {8 * k}'
                         f'M{x - 10 * k} {y - 1 * k}l{-4 * k} {5 * k}', c, 1.5 * k)
                + stroke(f'M{x + 11 * k} {y - 7 * k}q{4 * k} {-1 * k} {4 * k} {-5 * k}', c, 1.2 * k))

    def hunter(x, y, c):
        return (circ(x, y, 2.4, c)
                + stroke(f'M{x} {y + 2}v9l-4 7M{x} {y + 11}l4 7M{x - 5} {y + 6}l10-2M{x + 5} {y - 3}l0 17', c, 1.5))

    s += animal(62, 27, 1.15, '#8C3A1D') + animal(30, 53, 1.3, '#5E2410') + animal(72, 60, .75, '#8C3A1D')
    s += animal(27, 25, .65, '#F6E7C1')
    s += hunter(89, 38, '#5E2410') + hunter(52, 45, '#8C3A1D') + hunter(10, 36, '#5E2410')
    s += path('M0 80Q26 72 52 79T100 76V100H0Z', '#6E4A1C')
    return s


def traditional_villages():  # Shirakawa-go: steep thatched house, autumn
    s = sky('#9CB6D6') + cloud(66, 16, 1.1, '#E8EEF6') + path('M0 44L22 26L44 42L68 24L100 40V60H0Z', '#5C7B8F')
    s += ground('#6F8B4A', 52)
    for x, y, r, c in [(10, 56, 9, '#C8481F'), (88, 58, 10, '#D9672A'), (76, 52, 7, '#B03A1E'), (22, 50, 6, '#D99A2B')]:
        s += tree(x, y + r * .6, r, c)
    s += rect(32, 48, 36, 16, '#F3E3C3') + poly('50,16 78,54 70,54 50,28 30,54 22,54', '#3E2A1E')
    s += poly('50,28 70,54 30,54', '#7A5536')
    for x, y, w in [(44, 40, 12), (37, 50, 26)]:
        s += rect(x, y, w, 5, '#3E2A1E') + ''.join(rect(x + i, y + .8, 2.6, 3.4, '#F3E3C3') for i in range(1, w - 2, 5))
    s += rect(46, 56, 8, 8, '#3E2A1E')
    s += tree(20, 68, 7, '#B93A20') + tree(80, 70, 8, '#C8481F')
    s += ground('#2E4638', 70) + path('M8 78Q40 70 70 77T96 82Q60 92 20 87Z', '#4F7A70') + ground('#23372C', 86)
    return s


def castles():  # Wernigerode: dark-spired castle above an autumn forest
    s = sky('#F3CFAE') + circ(20, 24, 9, '#FFEBC6') + path('M0 52Q30 40 56 50T100 44V70H0Z', '#9C8B93')
    st, roof = '#6A4A45', '#2F3542'
    s += rect(30, 44, 40, 22, st) + poly('28,45 50,30 72,45', roof)
    s += rect(56, 22, 11, 30, '#7C574E') + poly('54,23 61.5,4 69,23', roof)
    for x, y, w, h in [(24, 38, 9, 26), (68, 40, 8, 24), (39, 34, 7, 14)]:
        s += rect(x, y, w, h, st) + poly(f'{x - 1.5},{y + .5} {x + w / 2},{y - 13} {x + w + 1.5},{y + .5}', roof)
    for x, y in [(27, 46), (37, 52), (46, 52), (55, 52), (64, 52), (60, 30), (70, 48)]:
        s += rect(x, y, 2.6, 4, '#FFD98A')
    rnd = random.Random(4)
    for row, y in enumerate((68, 75, 84)):
        for x in range(-2 + row * 4, 106, 9):
            s += circ(x, y + rnd.uniform(-3, 3), rnd.uniform(6, 8), rnd.choice(['#8E3B17', '#A8551C', '#6E2C14', '#C27A22']))
    return s + ground('#43200F', 82)


def palaces():  # Korean palace gate with a haetae statue
    s = sky('#DDEBF2') + cloud(10, 18, 1)
    roof, green, red, wall = '#3C4A55', '#2F7F6B', '#A8392B', '#EFEAE0'
    s += rect(34, 36, 46, 9, green) + ''.join(rect(x, 36, 2.4, 9, red) for x in range(36, 80, 7))
    s += eaves(57, 22, 34, 18, roof, 14)
    s += rect(30, 52, 54, 10, green) + ''.join(rect(x, 52, 2.6, 10, red) for x in range(33, 83, 8))
    s += eaves(57, 40, 41, 24, roof, 13)
    s += rect(14, 62, 86, 20, wall) + rect(14, 62, 86, 3, '#C9C2B4')
    s += arch(46, 82, 11, 15, '#4A3A33') + arch(62, 82, 13, 17, '#4A3A33') + arch(78, 82, 11, 15, '#4A3A33')
    st = '#B9B1A2'
    s += rect(5, 72, 22, 10, '#9C9486') + ell(16, 65, 8, 9, st) + circ(17, 54, 6, st)
    s += circ(13.5, 50, 2.2, st) + circ(21, 50, 2.2, st) + rect(19, 68, 6, 5, st, 2)
    s += circ(15.2, 53.5, 1, '#4A453D') + circ(19.6, 53.5, 1, '#4A453D')
    return s + ground('#57514A', 81)


def modern_architecture():  # Sydney Opera House sails on the harbour
    s = sky('#7EC3E6') + cloud(10, 16, 1.1) + cloud(70, 26, .9)
    w, sh = '#FBF8F0', '#CFD6DA'

    def sail(x, base, wd, h):
        return (path(f'M{x} {base}Q{x + wd * .1} {base - h * .8} {x + wd * .95} {base - h}Q{x + wd * .8} {base - h * .4} {x + wd} {base}Z', w)
                + path(f'M{x + wd * .95} {base - h}Q{x + wd * .55} {base - h * .45} {x + wd * .6} {base}H{x + wd}Q{x + wd * .8} {base - h * .4} {x + wd * .95} {base - h}Z', sh))

    s += sail(12, 62, 30, 34) + sail(32, 62, 32, 46) + sail(54, 62, 24, 30) + sail(70, 62, 18, 20)
    s += rect(6, 61, 88, 7, '#C79B72') + ''.join(rect(x, 63, 3, 5, '#8E6A4C') for x in range(10, 92, 7))
    s += ground('#1F6F94', 68) + stroke('M8 74h18M46 72h22M76 76h14', '#A9E0EC', 1.3)
    return s + ground('#154C6A', 80)


def towers_skyscrapers():  # Dubai at night with Burj Khalifa
    s = sky('#16213F') + stars(3, 26, 40)
    rnd = random.Random(9)
    for x, w, h in [(2, 9, 30), (12, 8, 42), (22, 11, 26), (34, 8, 34), (60, 9, 38), (70, 8, 28), (79, 10, 46), (90, 9, 32)]:
        y = 78 - h
        s += rect(x, y, w, h, rnd.choice(['#2C4470', '#35507F', '#28406A']))
        for wy in range(int(y) + 3, 75, 5):
            for wx in range(x + 1, x + w - 1, 3):
                if rnd.random() < .5:
                    s += rect(wx, wy, 1.4, 2, rnd.choice(['#FFD46B', '#BFE4FF', '#FFF3CF']))
    c = '#DCE8F7'
    s += stroke('M50 4V16', c, 1)
    for x, y, w, h in [(48.6, 14, 2.8, 64), (46.6, 26, 6.8, 52), (44.6, 40, 10.8, 38), (42.6, 56, 14.8, 22)]:
        s += rect(x, y, w, h, c)
    s += rect(50, 14, 1.4, 64, '#9FB4D6')
    s += ground('#1B1424', 76) + stroke('M0 84Q34 74 62 82T100 78', '#F2A23C', 2.4) + stroke('M0 90Q40 84 100 88', '#D9702A', 1.8)
    return s


def bridges():  # Golden Gate: the suspension bridge everyone recognises
    s = sky('#F6C48E') + circ(50, 30, 9, '#FFE7B5') + cloud(6, 14, 1, '#FCE3C4') + cloud(78, 22, .9, '#FCE3C4')
    s += path('M0 56Q18 42 40 58V66H0Z', '#8A6A78') + path('M100 52Q80 44 62 60V66H100Z', '#8A6A78')
    s += ground('#3D7C93', 62) + stroke('M10 70h16M62 68h20M40 74h14', '#A9D6DE', 1.3)
    red, dk = '#C8412C', '#98301F'
    s += stroke('M-4 50Q12 56 27 14Q50 76 73 14Q88 56 104 50', dk, 1.6)
    for x in (8, 15, 36, 43, 50, 57, 64, 85, 92):
        top = 14 + 34 * (1 - ((x - 50) / 23) ** 2) if 27 < x < 73 else 40 - abs(x - 50) * .2 + (14 if x < 12 or x > 88 else 4)
        s += stroke(f'M{x} {min(top, 56):.1f}V60', dk, .7)
    for x in (24, 70):
        s += rect(x, 12, 2.4, 62, red) + rect(x + 4, 12, 2.4, 62, red)
        s += ''.join(rect(x, y, 6.4, 2.6, red) for y in (14, 26, 40, 52))
        s += rect(x - 2, 70, 10.4, 6, dk)
    s += rect(0, 59, 100, 4, red) + rect(0, 63, 100, 1.4, dk)
    return s + ground('#1F4A5E', 80)


def gates():  # India Gate
    s = sky('#3E7CA8') + cloud(72, 62, 1.1, '#CFE1EE') + cloud(6, 26, .9, '#CFE1EE')
    st, dk, lt = '#C99752', '#8F6530', '#E0B673'
    s += rect(34, 4, 32, 7, st) + rect(29, 10, 42, 6, lt) + rect(24, 16, 52, 14, st)
    s += rect(20, 29, 60, 5, dk) + rect(23, 34, 54, 48, st) + rect(23, 34, 8, 48, lt) + rect(69, 34, 8, 48, dk)
    s += arch(50, 82, 25, 40, dk) + arch(50, 82, 20, 36, '#3E7CA8') + cloud(43, 68, .8, '#CFE1EE')
    s += circ(33, 23, 3, dk) + circ(67, 23, 3, dk) + rect(40, 20, 20, 5, dk)
    return s + rect(17, 80, 66, 4, lt) + ground('#4A3418', 82)


def christian():  # Notre-Dame facade
    s = sky('#7FC0E4') + cloud(4, 18, 1) + cloud(78, 40, 1.1)
    st, lt, dk = '#D8CBB0', '#EFE6D2', '#6F6250'
    for x in (22, 55):
        s += rect(x, 14, 23, 66, st) + rect(x - 1, 13, 25, 3, lt)
        s += arch(x + 7.5, 34, 5, 14, dk) + arch(x + 15.5, 34, 5, 14, dk)
        s += ''.join(rect(x + i, 9, 2, 5, st) for i in (0, 10.5, 21))
    s += rect(40, 36, 20, 44, lt) + rect(22, 38, 56, 3, dk) + rect(22, 58, 56, 3, dk)
    s += circ(50, 49, 7.5, dk) + circ(50, 49, 5.5, '#8AA6C9')
    for i in range(6):
        a = i * math.pi / 6
        s += stroke(f'M{50 - 6 * math.cos(a):.1f} {49 - 6 * math.sin(a):.1f}L{50 + 6 * math.cos(a):.1f} {49 + 6 * math.sin(a):.1f}', lt, .8)
    for x in (31, 50, 69):
        s += arch(x, 80, 13, 18, dk) + arch(x, 80, 8, 13, '#453A2D')
    s += ''.join(rect(x, 44, 3, 10, dk, 1.5) for x in (26, 33, 64, 71))
    return s + ground('#4C4437', 80)


def islamic():  # white domes seen through a keyhole arch
    s = sky('#A9D2EE') + cloud(30, 30, 1.2, '#E4F1FA')
    w, sh, gold = '#FBF7EE', '#E3DACB', '#D9A62E'
    for x, dw, h in [(50, 34, 36), (30, 18, 18), (70, 18, 18)]:
        base = 66 if x == 50 else 74
        s += rect(x - dw * .4, base - 2, dw * .8, 14, sh) + dome(x, base, dw, h, w)
        s += stroke(f'M{x} {base - h}v-6', gold, 1.2) + circ(x, base - h - 3, 1.3, gold)
    s += rect(20, 74, 60, 10, w) + ''.join(arch(x, 82, 4, 6, '#8A7E6B') for x in range(25, 80, 8))
    s += path('M0 0H100V100H0ZM50 4C28 14 12 26 12 48C12 62 18 68 24 72L18 80H82L76 72C82 68 88 62 88 48C88 26 72 14 50 4Z',
              '#2B1C14').replace('<path ', '<path fill-rule="evenodd" ')
    s += stroke('M50 4C28 14 12 26 12 48C12 62 18 68 24 72L18 80M50 4C72 14 88 26 88 48C88 62 82 68 76 72L82 80', '#E9D9B8', 1.6)
    return s + ground('#2B1C14', 80)


def buddhist():  # Tian Tan Buddha
    s = sky('#F3E9D8') + circ(50, 34, 27, '#F6D89A')
    br, dk, lt = '#7A4A2A', '#56311B', '#9A633A'
    s += path('M24 70Q26 46 38 42H62Q74 46 76 70Z', br) + path('M40 42Q50 62 62 70H74Q73 50 62 42Z', lt)
    s += ell(50, 71, 30, 9, br) + ell(50, 68, 16, 4, dk)
    s += circ(50, 28, 11, br) + circ(50, 16, 5, dk) + ''.join(circ(x, y, 2.4, dk) for x, y in [(42, 21), (46, 18.5), (54, 18.5), (58, 21)])
    s += ell(39, 31, 2.4, 6, br) + ell(61, 31, 2.4, 6, br)
    s += stroke('M45 27q2.5 1.5 4 0M51 27q2.5 1.5 4 0M47 33q3 2 6 0', dk, 1)
    s += rect(27, 44, 7, 16, lt, 3.5) + ''.join(rect(27 + i * 1.8, 38, 1.5, 9, lt, .7) for i in range(4))
    s += ell(70, 66, 7, 3, lt)
    s += ''.join(ell(x, 79, 6, 7, lt if i % 2 else dk) for i, x in enumerate(range(18, 90, 8)))
    return s + rect(8, 82, 84, 4, '#D9C9A8') + ground('#4A3424', 83)


def hindu():  # Ulun Danu temple on a Balinese lake
    s = sky('#A7C3D4') + cloud(8, 18, 1.3, '#E9EFF3') + cloud(70, 32, 1, '#E9EFF3')
    s += path('M0 54Q24 44 50 56T100 50V66H0Z', '#5E7F86') + ground('#6F9AA6', 62)
    roof = '#2B2530'
    y = 52
    for i in range(7):
        half = 5 + i * 2.1
        top = 8 + i * 6.2
        s += path(f'M{56 - half * .45} {top}H{56 + half * .45}L{56 + half} {top + 4.6}H{56 - half}Z', roof)
        s += rect(54, top + 4.4, 4, 2.2, '#8A4B36')
    s += rect(49, 51, 14, 11, '#A8573A') + rect(54, 54, 4, 8, roof)
    for i in range(3):
        top = 36 + i * 6
        half = 3 + i * 2
        s += path(f'M{24 - half * .45} {top}H{24 + half * .45}L{24 + half} {top + 4}H{24 - half}Z', roof)
    s += rect(22, 53, 4, 9, '#A8573A') + ell(52, 63, 40, 5, '#3F6B46')
    for x in (20, 34, 74, 84):
        s += circ(x, 61, 4, '#2F5437')
    s += path('M12 74Q34 82 62 73L56 80Q36 86 20 80Z', '#C0432E') + stroke('M16 83H58', '#E5B93F', 1.6)
    return s + ground('#2F5560', 82)


def other_religion():  # golden-roofed temple hall
    s = sky('#A9CFF0') + cloud(8, 14, .9)
    gold, dk, red, deep = '#E0A030', '#9C6416', '#B23A2A', '#5A1F18'
    s += rect(32, 36, 36, 12, red) + ''.join(rect(x, 36, 2, 12, deep) for x in range(36, 66, 7))
    s += eaves(50, 17, 34, 20, gold, 20) + rect(29, 15.5, 42, 3, dk) + circ(29, 15, 2.4, dk) + circ(71, 15, 2.4, dk)
    s += rect(22, 58, 56, 24, red) + ''.join(rect(x, 58, 3, 24, deep) for x in (26, 38, 59, 71))
    s += eaves(50, 43, 44, 30, gold, 16)
    for x in range(24, 80, 5):
        s += stroke(f'M{x} {46}L{x - 1 if x < 50 else x + 1} {55}', dk, .8)
    s += rect(44, 66, 12, 16, deep) + rect(42, 61, 16, 4, gold)
    s += circ(12, 68, 9, '#3F7346') + circ(90, 66, 10, '#3F7346') + circ(6, 76, 8, '#2E5A37') + circ(94, 76, 8, '#2E5A37')
    return s + rect(16, 80, 68, 3, '#D9D0C0') + ground('#4F4438', 82)


def tombs():  # mossy stone cross among autumn leaves
    s = sky('#C9A13C') + rect(0, 0, 100, 20, '#8D8A3E')
    for x, w in [(4, 12), (80, 7), (92, 10), (66, 3)]:
        s += rect(x, 0, w, 66, '#3B3220')
    s += circ(10, 8, 14, '#33492A') + circ(92, 6, 14, '#4E5E2E') + circ(30, 2, 9, '#6A7030')
    s += rect(26, 46, 10, 22, '#6E6A52', 5) + rect(70, 50, 8, 18, '#5F5B47', 4)
    s += ground('#C98A1E', 64)
    st, moss = '#A7A58E', '#6E7A45'
    s += poly('40,76 60,76 57,58 43,58', st) + rect(45.5, 20, 9, 40, st) + rect(34, 30, 32, 9, st)
    s += circ(50, 34.5, 6.5, st) + circ(50, 34.5, 2.6, moss) + circ(36, 31, 3, moss) + rect(45.5, 50, 9, 3, moss)
    s += rect(37, 74, 26, 6, '#8C8A75')
    rnd = random.Random(12)
    for _ in range(60):
        x, y = rnd.uniform(0, 100), rnd.uniform(68, 84)
        s += ell(round(x, 1), round(y, 1), 2.6, 1.4, rnd.choice(['#E3AA2B', '#B86D16', '#F0C24A', '#8F4F10']))
    return s + ground('#5A3A0E', 82)


def museums():  # Louvre pyramid
    s = sky('#BFE6EE') + rect(0, 28, 100, 40, '#D9CDB4') + rect(0, 24, 100, 5, '#6F7F8C') + rect(4, 18, 18, 8, '#6F7F8C', 3) + rect(80, 18, 16, 8, '#6F7F8C', 3)
    for x in range(4, 100, 8):
        s += arch(x + 2, 46, 4, 9, '#8A7A60') + arch(x + 2, 62, 4, 10, '#8A7A60')
    s += poly('50,16 88,70 12,70', '#5FB3C4') + poly('50,16 88,70 56,70', '#3F8FA6')
    for i in range(1, 8):
        s += stroke(f'M{12 + i * 9.5} 70L{50 + i * 4.75 - 0} {16 + i * 6.75}', '#D8F4F8', .7)
        s += stroke(f'M{88 - i * 9.5} 70L{50 - i * 4.75} {16 + i * 6.75}', '#D8F4F8', .7)
    s += rect(0, 68, 100, 4, '#E7DECB') + ground('#1F6274', 72) + poly('12,72 88,72 50,100', '#2E7F93') + ground('#14434F', 84)
    return s


def historical_squares():  # Dam Square: monument, gabled houses, tram
    s = sky('#C6DCE8')
    for i, (x, h, c) in enumerate([(0, 30, '#8E4A38'), (13, 36, '#C9B79C'), (26, 28, '#6F5A4E'), (61, 33, '#A65B43'), (74, 27, '#D8C9AE'), (87, 35, '#7C4535')]):
        y = 52 - h
        s += rect(x, y, 13, h, c) + poly(f'{x},{y} {x + 6.5},{y - 8} {x + 13},{y}', c)
        for wy in range(y + 3, 48, 7):
            s += rect(x + 2.5, wy, 3, 4, '#F4EEE0') + rect(x + 7.5, wy, 3, 4, '#F4EEE0')
    s += ground('#B7B0A6', 52) + ell(50, 66, 28, 8, '#9A938A') + ell(50, 65, 20, 5.5, '#C9C3BA')
    s += poly('45,62 55,62 52.5,12 47.5,12', '#F5F1E8') + rect(38, 58, 24, 7, '#E3DDD0') + poly('47.5,12 50,7 52.5,12', '#F5F1E8')
    for x, c in [(35, '#4F7A45'), (64, '#4F7A45')]:
        s += tree(x, 60, 6, c)
    rnd = random.Random(5)
    for _ in range(22):
        s += circ(round(rnd.uniform(4, 96), 1), round(rnd.uniform(66, 76), 1), 1.1, rnd.choice(['#3C3A45', '#A8392B', '#2F5A8C', '#FFFFFF']))
    s += ground('#4D4A46', 79) + rect(60, 70, 36, 11, '#1E5FA8', 3) + ''.join(rect(x, 72, 5, 4, '#E8F2FB') for x in range(63, 92, 7))
    return s


def urban_hubs():  # Times Square billboards
    s = sky('#BCD3DE') + rect(40, 14, 20, 66, '#59708A') + stroke('M50 2V14', '#59708A', 1.6)
    s += poly('0,0 30,10 34,80 0,86', '#2A3142') + poly('100,6 70,16 66,80 100,86', '#343B4E')
    for pts, c in [('4,8 24,14 25,28 5,24', '#E23B55'), ('6,30 26,33 27,50 7,48', '#F2C230'), ('4,54 14,55 15,72 5,73', '#27B36A'),
                   ('17,56 29,56 30,70 18,71', '#3AA7E0'), ('94,14 74,20 74,34 94,30', '#3A6FE0'), ('96,36 76,39 76,52 96,51', '#E23B55'),
                   ('92,56 72,56 72,70 92,72', '#8E4BD1'), ('43,20 57,20 57,34 43,34', '#F2F2F2'), ('44,38 56,38 56,52 44,52', '#E2572B'),
                   ('43,56 57,56 57,68 43,68', '#2F4FA8')]:
        s += poly(pts, c)
    s += circ(50, 27, 4, '#2F4FA8') + rect(9, 37, 14, 3, '#2A3142') + rect(78, 43, 14, 3, '#FFFFFF')
    s += ground('#3A3A45', 76)
    rnd = random.Random(8)
    for _ in range(34):
        x, y = round(rnd.uniform(2, 98), 1), round(rnd.uniform(74, 82), 1)
        s += circ(x, y, 1.6, '#17171F') + rect(x - 1.8, y + 1.2, 3.6, 6, '#17171F', 1.5)
    return s + ground('#17171F', 85)


def universities():  # Cornell clock tower over slate roofs
    s = sky('#D4E4EE') + path('M0 46Q30 38 60 46T100 40V60H0Z', '#7C9AAE') + ground('#48704C', 52)
    for x, y, r in [(6, 56, 7), (18, 52, 6), (86, 52, 8), (96, 58, 7), (74, 58, 6)]:
        s += circ(x, y, r, '#3E6A45')
    s += rect(66, 42, 22, 18, '#B5553C') + poly('64,43 77,32 90,43', '#5E6B7C')
    st, roof = '#D2AE74', '#515E72'
    s += rect(36, 24, 17, 48, st) + rect(34.5, 22, 20, 3, '#B9945A') + poly('35,22 44.5,2 54,22', roof)
    s += arch(40.5, 36, 4, 8, '#5A4327') + arch(48.5, 36, 4, 8, '#5A4327')
    s += circ(44.5, 45, 5, '#FFFDF5') + stroke('M44.5 45V42M44.5 45H47', '#3A3A3A', .9)
    s += rect(12, 66, 76, 16, '#BF9A63') + poly('8,68 24,52 72,52 92,68', roof) + poly('54,68 68,50 82,68', '#46536A') + rect(58, 68, 20, 14, st)
    for x in range(16, 56, 9):
        s += arch(x, 80, 4, 9, '#5A4327')
    s += arch(68, 80, 7, 10, '#5A4327')
    return s + ground('#2F3A2A', 81)


def markets():  # a market street: striped stalls, lanterns and shoppers
    s = sky('#2E3A66') + stars(41, 16, 24)
    s += rect(36, 26, 28, 40, '#4A567F') + ''.join(rect(x, y, 4, 5, '#FFD98A') for x in (40, 48, 56) for y in (31, 41))
    s += stroke('M0 8Q50 30 100 8', '#1B2340', .8)
    for x, y in [(12, 14), (27, 18), (43, 20.5), (59, 20.5), (74, 18), (89, 13)]:
        s += ell(x, y + 3, 3.4, 4, '#E8503A') + rect(x - 1.6, y - 1.6, 3.2, 1.6, '#FFC640')

    def stall(x, a, goods):
        t = rect(x, 42, 40, 30, '#F7E3BC') + rect(x + 1, 30, 2, 44, '#5A3A26') + rect(x + 37, 30, 2, 44, '#5A3A26')
        for i in range(5):
            c = '#FFF6E6' if i % 2 else a
            t += rect(x - 1 + i * 8.4, 31, 8.4, 10, c) + circ(x + 3.2 + i * 8.4, 41, 4.2, c)
        t += rect(x, 58, 40, 14, '#A9774A', 1) + rect(x, 63, 40, 1.6, '#7A5232')
        for i, col in enumerate(goods):
            cx = x + 6 + i * 9.5
            t += circ(cx - 2.4, 56.5, 2.8, col) + circ(cx + 2.4, 56.5, 2.8, col) + circ(cx, 53, 2.8, col)
        return t

    s += stall(2, '#D8432F', ['#D3302F', '#F29422', '#6FA83A', '#F5C93B'])
    s += stall(58, '#2F8F6B', ['#8E3B7A', '#F5C93B', '#D9542B', '#6FA83A'])
    s += ground('#6B5040', 72)
    for x, c, h in [(44, '#D9542B', 20), (54, '#3A8FB0', 23), (33, '#1B1B28', 16), (70, '#1B1B28', 15)]:
        s += circ(x, 82 - h, 3.2, '#1B1B28') + rect(x - 3.6, 85 - h, 7.2, h - 5, c, 3)
    return s + ground('#2A1E1C', 80)


def statues():  # Statue of Liberty
    s = sky('#4FA9BC') + cloud(8, 58, 1, '#9FD2DC')
    g, dk = '#8FBFA8', '#5F9682'
    s += poly('42,66 58,66 55,34 46,34', g) + poly('50,66 58,66 55,34 51,38', dk)
    s += circ(50, 28, 5.4, g)
    for x, y in [(42, 19), (45, 16), (50, 15), (55, 16), (58, 19)]:
        s += stroke(f'M50 24L{x} {y}', g, 1.4)
    s += stroke('M47 37L38 24L37 14', g, 4) + rect(34.4, 10, 5.4, 4, dk) + path('M37 2q5 5 0 8q-5-3 0-8Z', '#FFC640')
    s += stroke('M54 39q8 4 4 13', g, 3.6) + rect(54, 46, 7, 10, dk, 1)
    br, br2 = '#B8653F', '#8E4A2E'
    s += rect(40, 66, 20, 4, '#D9A27C') + poly('36,88 64,88 60,70 40,70', br) + rect(34, 86, 32, 6, br2)
    s += ''.join(arch(x, 84, 3, 7, br2) for x in (45, 50, 55))
    return s + ground('#35566A', 88)


def parks():  # garden path lined with blooming bushes
    s = sky('#8FC4EC') + cloud(10, 16, 1)
    for x, y, r, c in [(8, 40, 13, '#3F7D3A'), (26, 36, 15, '#2F6A34'), (44, 44, 12, '#4C8A3C'), (66, 40, 15, '#8A7A2E'), (86, 32, 18, '#B07A2A'), (98, 50, 12, '#6E6A28')]:
        s += circ(x, y, r, c)
    s += ground('#7DA83E', 52)
    s += path('M58 54C40 62 30 74 24 100H74C66 76 66 64 66 54Z', '#C9B79A')
    for x, y, r in [(16, 60, 6), (33, 57, 4.4), (45, 55, 3.4)]:
        s += rect(x - .7, y, 1.4, r + 4, '#5A3A22') + circ(x, y, r, '#D9481F') + circ(x - r * .3, y - r * .3, r * .5, '#F28A2E')
    for x, y, r in [(80, 64, 7), (90, 72, 9), (76, 76, 7), (96, 60, 7), (86, 82, 8)]:
        s += circ(x, y, r, '#D43F86') + circ(x - 2, y - 2, r * .45, '#F27AB0')
    return s + path('M0 76Q20 70 30 84L27 100H0Z', '#3F6B2C') + path('M100 82Q80 78 70 100H100Z', '#8E2A5C') + rect(0, 90, 24, 10, '#33591F')


def harbors():  # Trondheim waterfront in pink evening light
    s = sky('#C39BCB') + rect(0, 22, 100, 20, '#E5A8C2') + cloud(10, 14, 1.4, '#D9A9CF') + cloud(68, 20, 1.2, '#E8B8D0')
    hs = [(0, 22, '#B0455A'), (13, 26, '#E7DCD0'), (26, 30, '#6F8F78'), (39, 22, '#E2B45C'), (51, 25, '#D9D3E2'), (63, 28, '#A8506E'), (76, 23, '#E07A4E'), (88, 26, '#7C8FB8')]
    for x, h, c in hs:
        y = 60 - h
        s += rect(x, y, 12, h, c) + poly(f'{x - .5},{y} {x + 6},{y - 8} {x + 12.5},{y}', '#4E3A52')
        for wy in range(y + 3, 55, 7):
            s += rect(x + 2, wy, 2.8, 3.6, '#FFF2D8') + rect(x + 7, wy, 2.8, 3.6, '#FFF2D8')
    s += rect(0, 59, 100, 4, '#4E3A52') + ground('#C9759C', 63)
    for x, h, c in hs:
        s += rect(x + 1, 64, 10, h * .45, c).replace('fill=', 'opacity=".45" fill=')
    for x in (10, 34, 60, 84):
        s += path(f'M{x - 8} 68H{x + 8}L{x + 5} 73H{x - 5}Z', '#F7EFF3') + stroke(f'M{x} 68V55', '#4E3A52', .9)
    return s + ground('#63385A', 80)


# ----------------------------------------------------------------- natural
def seas():  # moored boat on a violet sunset
    s = sky('#5A55A8') + rect(0, 24, 100, 14, '#B066B0') + rect(0, 38, 100, 14, '#F08A9A') + circ(70, 50, 8, '#FFD29A')
    s += cloud(14, 18, 1, '#3E3470') + cloud(62, 28, .7, '#3E3470')
    s += ground('#6B4A88', 52) + stroke('M60 60H82M66 66H78', '#F2A0A8', 1.6)
    s += stroke('M20 62L30 40M62 62L55 42', '#2A1C3C', 2)
    s += path('M16 62Q40 58 68 60Q64 74 46 76Q24 76 16 62Z', '#1F4A63') + path('M16 62Q40 58 68 60L67 64Q40 62 18 66Z', '#E8E0D0')
    s += stroke('M66 63L100 86', '#2A1C3C', .9)
    return s + ground('#3B2858', 80)


def beaches():  # palms, sand and surf
    s = sky('#4FB3CF') + cloud(52, 20, 1.5) + cloud(70, 34, 1) + circ(24, 30, 9, '#FFF0B8')
    s += rect(0, 46, 100, 16, '#1F8FA8') + path('M0 60Q30 54 58 62T100 66V70H0Z', '#F4FBFB')
    s += path('M0 62Q34 56 60 66T100 74V100H0Z', '#EBCB93')

    def palm(x, y, tx, ty):
        t = stroke(f'M{x} {y}Q{x + 2} {(y + ty) / 2} {tx} {ty}', '#5A3A22', 2.6)
        for dx, dy, cx, cy in [(-15, 6, -10, -5), (15, 5, 9, -6), (-10, -9, -9, -8), (11, -9, 10, -8), (1, -13, -3, -9)]:
            t += path(f'M{tx} {ty}Q{tx + cx} {ty + cy} {tx + dx} {ty + dy}Q{tx + cx * .5} {ty + cy * .3} {tx} {ty}Z', '#1F5A3A')
        return t

    s += palm(8, 66, 16, 22) + palm(2, 70, 36, 34)
    s += path('M62 74L70 66L80 70L82 76Z', '#4A4650') + path('M22 80L30 73L40 79Z', '#4A4650') + ell(88, 82, 8, 4, '#4A4650')
    return s + path('M0 82Q40 76 100 90V100H0Z', '#9C7442')


def rivers():  # karst peaks and a bamboo raft
    s = sky('#9FB8CC') + cloud(10, 14, 1.6, '#72899F') + cloud(56, 10, 2, '#72899F')
    s += path('M0 52Q6 30 14 34Q20 20 28 52Q34 34 40 40Q46 30 52 52Z', '#8AA6B0')
    s += path('M56 52Q62 26 70 38Q76 14 86 26Q94 12 100 22V52Z', '#4A6E66')
    s += path('M0 52Q4 36 12 38Q18 30 22 52Z', '#3F6158')
    s += rect(0, 50, 100, 6, '#6F9A52') + ground('#7FB0B8', 54)
    s += ell(16, 58, 20, 5, '#4F7F45') + ell(84, 59, 22, 6, '#4F7F45') + circ(62, 54, 5, '#3F6B3A') + circ(68, 55, 4, '#3F6B3A')
    s += stroke('M34 62h18M56 68h22M20 74h16', '#D6EEF0', 1.4)
    s += stroke('M36 72L60 77', '#7A5A32', 3) + circ(47, 63, 2.6, '#2B3A55') + rect(45, 65, 4, 8, '#2B6F9A') + stroke('M52 60L40 80', '#5A4326', 1)
    return s + path('M0 82Q30 76 56 84T100 80V100H0Z', '#3F6F78')


def lakes():  # still lake beside a pine forest
    s = sky('#3E8FD8') + cloud(14, 26, 1.5) + cloud(44, 14, 1) + cloud(70, 8, 1.3)
    for i, x in enumerate(range(44, 106, 6)):
        s += pine(x, 56, 16 + i * 1.8, '#1F4F32')
    s += ''.join(pine(x, 56, 11, '#2F6A40') for x in range(2, 44, 6))
    s += ground('#2A6FA8', 55) + rect(44, 55, 56, 9, '#1C466B') + stroke('M12 64h20M22 70h24M58 72h16', '#BFE0F5', 1.4)
    s += path('M0 76Q30 70 60 78T100 74V100H0Z', '#4F8A34')
    for x in range(3, 100, 6):
        s += stroke(f'M{x} 80l-2-7M{x} 80l2-8', '#3C6E26', 1.1)
    return s + ground('#24461A', 84)


def falls():  # wide waterfall dropping off a green plateau
    s = sky('#E4E6F0') + path('M40 30Q60 22 80 32L100 24V70H40Z', '#8FA896')
    s += poly('100,16 82,30 78,48 68,66 70,100 100,100', '#7A5A46') + circ(92, 18, 8, '#4F7340') + circ(98, 26, 7, '#3F6134')
    s += path('M0 24Q20 18 40 28T66 36L60 44H0Z', '#9DB04A') + circ(42, 26, 8, '#3F6B38') + circ(52, 30, 6, '#4F7D40') + circ(8, 20, 6, '#4F7D40')
    s += poly('0,42 60,42 54,100 0,100', '#5F5A48') + rect(0, 40, 62, 4, '#CFC3A8')
    w = '#F4F8FC'
    for x, top, width, drift in [(4, 56, 5, -3), (13, 52, 7, -4), (24, 46, 4, -3), (32, 50, 3, -2), (50, 40, 8, -1)]:
        s += poly(f'{x},{top} {x + width},{top} {x + width + drift + 3},100 {x + drift},100', w)
    s += poly('58,80 78,70 70,100 52,100', '#2F5238')
    s += ell(22, 82, 26, 9, '#DCE8F0').replace('fill=', 'opacity=".75" fill=')
    return s + ground('#24382C', 84)


def islands():  # Lake Bled church island
    s = sky('#6E879C') + cloud(8, 14, 1.8, '#B9C8D4') + cloud(62, 12, 2.2, '#AFC0CE')
    s += path('M0 40L18 24L34 36L56 18L78 34L90 26L100 32V52H0Z', '#3F5A6A')
    s += path('M0 46Q30 38 60 46T100 42V54H0Z', '#2F5648') + ground('#2FA9B8', 52)
    s += ell(52, 64, 22, 7, '#1F5A46') + ''.join(circ(x, y, 5, '#2F6E4A') for x, y in [(38, 62), (45, 58), (60, 60), (67, 62)])
    s += rect(47, 48, 12, 12, '#F7F1E4') + poly('46,49 53,42 60,49', '#C9542E') + rect(57, 36, 6, 18, '#F7F1E4') + poly('56,37 60,26 64,37', '#8E3B22')
    s += stroke('M12 70h16M70 72h18', '#BDEBF0', 1.3)
    for x in range(-2, 106, 8):
        s += circ(x, 86 - (6 if x < 26 or x > 76 else 0), 7, '#1F4A32')
    for x, h in [(6, 26), (16, 20), (88, 22), (96, 28)]:
        s += pine(x, 86, h, '#163824')
    return s + ground('#122E1E', 86)


def mountains():  # snowy massif under a pale grey sky
    s = sky('#C9CBD2') + rect(0, 12, 100, 6, '#B4B9C2') + rect(20, 26, 80, 4, '#B4B9C2')
    s += poly('0,70 14,48 24,56 40,34 50,42 64,30 80,50 88,44 100,56 100,80 0,80', '#59606E')
    s += poly('40,34 50,42 64,30 72,40 66,44 60,38 56,52 48,48 42,56 36,46 28,52', '#F4F5F7')
    s += poly('14,48 24,56 18,60 14,56 8,62', '#F4F5F7') + poly('88,44 100,56 94,58 90,52 84,56', '#F4F5F7')
    s += poly('64,30 80,50 100,80 70,80 62,52', '#454B58')
    s += path('M0 66Q24 58 46 70T100 68V82H0Z', '#E7E9EE') + path('M0 78Q30 70 58 80T100 76V100H0Z', '#3A404C')
    return s


def deserts():  # night dunes under stars
    s = sky('#3A2A3E') + stars(21, 80, 46)
    s += path('M0 62Q20 56 38 42Q46 36 52 38Q70 52 100 58V100H0Z', '#A8481F')
    s += path('M52 38Q46 52 54 62Q66 72 58 100H100V58Q70 52 52 38Z', '#6A2812')
    s += path('M0 66Q30 60 56 72T100 70V100H0Z', '#8E3816')
    s += path('M0 78Q22 68 44 80Q70 92 100 78V100H0Z', '#54200F')
    return s + path('M0 88Q40 80 100 92V100H0Z', '#321309')


def volcanoes():  # night eruption with glowing lava
    s = sky('#111733') + stars(31, 46, 52)
    s += circ(50, 46, 18, '#5A1F35') + circ(50, 46, 11, '#A8322A')
    rnd = random.Random(2)
    for _ in range(46):
        a, d = rnd.uniform(-math.pi * .86, -math.pi * .14), rnd.uniform(6, 34)
        x, y = 50 + d * math.cos(a) * .9, 48 + d * math.sin(a)
        s += circ(round(x, 1), round(y, 1), rnd.choice([.6, .9, 1.2]), rnd.choice(['#FF5A2A', '#FF8A2A', '#FFC23C']))
    s += poly('8,84 44,48 56,48 94,84', '#1D1420') + ell(50, 48, 6.5, 2.4, '#FFD45A')
    s += stroke('M47 49L40 58L36 66L24 76', '#FF6A2A', 2.2) + stroke('M51 49L53 60L49 70L52 80', '#FFA02A', 2) + stroke('M54 49L62 58L66 70L78 78', '#E8452A', 2.2)
    return s + ground('#0E0A10', 80)


def canyons():  # red mesas to the horizon
    s = sky('#2F9FC0') + cloud(12, 14, 1.1) + cloud(62, 24, .9) + cloud(40, 34, .6)
    s += rect(0, 40, 100, 8, '#B98A9A') + ground('#D9844E', 47)
    s += path('M0 52H14V46H28V54H40V49H52V56H66V47H82V52H100V62H0Z', '#B9582F')
    s += path('M0 64H18V54H24V60H36V66H50V58H62V68H78V56H90V62H100V76H0Z', '#98401F')
    for x in (20, 55, 81):
        s += stroke(f'M{x} 60v9M{x + 4} 62v8', '#7A2E15', 1)
    s += path('M0 70L22 72L30 86L42 100H0Z', '#C4652F') + path('M100 68L78 74L72 86L58 100H100Z', '#A84F25')
    s += poly('42,100 30,86 46,78 56,82 52,90 72,86 58,100', '#5E2412')
    return s + ground('#4A1C0E', 86)


def caves():  # stalactites above a turquoise pool
    s = sky('#6E2F22') + path('M20 60Q30 24 56 26T86 60Z', '#A8553A') + ell(56, 52, 18, 14, '#C9784E')
    rnd = random.Random(6)
    for x in range(-2, 104, 7):
        length = rnd.uniform(14, 40) if x < 40 or x > 76 else rnd.uniform(8, 20)
        s += poly(f'{x - 4},0 {x + 5},0 {x + rnd.uniform(-1, 1):.1f},{length:.1f}', rnd.choice(['#8E3F2A', '#B0603E', '#7A3322', '#C4744A']))
    s += poly('4,0 30,0 22,40 16,62 12,38', '#94452E')
    s += ground('#1F8E9C', 62) + rect(0, 61, 100, 3, '#BDE9E6') + stroke('M24 70h20M54 74h26M34 80h14', '#7FE0DE', 1.6)
    s += poly('15,64 20,64 18,74', '#3F6F72') + path('M58 92L66 76L76 80L84 94Z', '#14525C')
    return s + path('M0 80Q20 76 30 92L34 100H0Z', '#4A1D14') + ground('#0F3B45', 88)


def geothermal():  # Champagne Pool: steam, green water, orange rim
    s = sky('#8FBDE4') + cloud(14, 14, 1.4) + cloud(60, 20, 1.7)
    s += path('M0 46Q22 30 44 44Q68 34 100 40V58H0Z', '#56725E') + ground('#D9CDB6', 52)
    s += path('M-10 56Q40 50 70 62Q84 72 52 100H-10Z', '#E2741F')
    s += path('M-10 58Q34 54 60 64Q72 72 40 100H-10Z', '#F0B23A')
    s += path('M-10 60Q28 56 50 66Q58 74 26 100H-10Z', '#4F9A72')
    s += ell(14, 70, 18, 7, '#6FB48A')
    for x, y, r in [(10, 50, 8), (20, 44, 7), (30, 49, 9), (44, 45, 6), (38, 38, 5), (54, 52, 5)]:
        s += circ(x, y, r, '#FFFFFF').replace('fill=', 'opacity=".78" fill=')
    s += stroke('M72 66l8 4M78 78l10 3M64 88l12 2', '#A99C84', 2)
    return s + path('M0 84Q34 76 60 90L66 100H0Z', '#245240') + path('M100 80Q74 84 56 100H100Z', '#6E5B3E')


def glaciers():  # blue ice block on a frozen plain
    s = sky('#2E4A7A') + rect(0, 26, 100, 12, '#5F7FAE') + rect(0, 38, 100, 10, '#B7C8DF')
    s += ground('#DCE6F2', 46)
    for x, y, w in [(2, 52, 16), (78, 50, 18), (62, 56, 10), (6, 64, 10), (84, 66, 14)]:
        s += path(f'M{x} {y}h{w}l-3 3h-{w - 6}Z', '#8FA6C4')
    s += poly('20,72 26,48 38,42 62,18 74,40 80,70 58,78', '#6FD3E4') + poly('62,18 74,40 80,70 58,78 54,46', '#2FA3C4')
    s += poly('26,48 38,42 54,46 40,58', '#BDF0F6') + poly('62,18 54,46 38,42', '#DDF8FB') + stroke('M46 62l8 8M30 60l6 10', '#E9FCFF', 1.4)
    s += poly('4,74 20,60 30,74 24,80 8,82', '#3FB0C8') + poly('72,72 90,62 100,74 96,82 76,82', '#2F8FB4')
    return s + path('M0 78Q24 72 46 80T100 77V100H0Z', '#4F6F96') + ground('#2B4266', 86)


def forests():  # dense jungle around an amber stream
    s = sky('#0F2A1E')
    rnd = random.Random(17)
    for y, col in [(10, ['#3F7A48', '#54925A', '#2F6238']), (26, ['#2A5A34', '#3F7A48']), (42, ['#1F4A2C', '#2F6238'])]:
        for x in range(0, 106, 9):
            s += circ(x + rnd.uniform(-3, 3), y + rnd.uniform(-6, 6), rnd.uniform(6, 10), rnd.choice(col))
    s += stroke('M20 0Q26 34 18 72M74 0Q62 30 80 70M50 0Q46 24 54 56M88 4Q96 36 90 68', '#2B1C12', 3)
    s += ground('#4A2E16', 62) + path('M52 56Q74 66 58 76Q40 86 56 100H86Q76 86 90 76Q100 68 70 56Z', '#C98A1E')
    s += stroke('M62 66h10M58 78h14M64 90h12', '#F2C453', 1.6)
    for x, y, r in [(10, 66, 9), (24, 72, 8), (38, 66, 10), (94, 62, 9)]:
        s += circ(x, y, r, '#2F6238')
    for x, y, a in [(12, 84, -30), (26, 90, 25), (40, 86, -12), (86, 90, -35), (96, 82, 20)]:
        s += f'<ellipse cx="{x}" cy="{y}" rx="12" ry="4.4" fill="#123524" transform="rotate({a} {x} {y})"/>'
    return s + ground('#0A1F15', 90)


def unique_landscapes():  # Mauritius "underwater waterfall"
    s = sky('#BFE0EE') + cloud(52, 8, .9) + ground('#1D4F8C', 20)
    s += path('M14 24Q50 18 92 30Q96 56 70 66Q40 74 16 58Q4 40 14 24Z', '#49C6C8')
    s += path('M30 30Q58 26 80 36Q80 52 62 58Q42 62 30 50Z', '#8FE3D8')
    s += path('M46 28Q56 42 50 56Q42 76 36 100H74Q60 74 62 56Q66 40 56 28Z', '#1D4F8C')
    s += path('M50 34Q56 46 52 58Q48 72 46 86Q58 70 56 56Q60 44 50 34Z', '#0F3366')
    s += stroke('M38 36q10 10 6 24M68 34q-8 12-4 24M30 46q10 6 10 18', '#E6FBF8', 1.1)
    s += path('M0 20Q16 16 30 26Q34 36 22 42Q10 46 0 40Z', '#3F7A4A') + path('M4 26L14 12Q20 10 22 18L28 28Z', '#5A5A4A')
    s += stroke('M0 41Q12 47 23 43Q35 36 31 26', '#F2E2B4', 2) + path('M64 20Q84 16 100 24V30Q82 28 64 20Z', '#4F8A56')
    return s + path('M0 80Q24 74 36 100H0Z', '#143A6B') + ground('#0F2F5C', 90)


CULTURAL = [ancient_ruins, historical_sites, archaeological_sites, traditional_villages, castles, palaces,
            modern_architecture, towers_skyscrapers, bridges, gates, christian, islamic, buddhist, hindu,
            other_religion, tombs, museums, historical_squares, urban_hubs, universities, markets, statues,
            parks, harbors]
NATURAL = [seas, beaches, rivers, lakes, falls, islands, mountains, deserts, volcanoes, canyons, caves,
           geothermal, glaciers, forests, unique_landscapes]


def render(scenes, w, h, viewbox, cols, prefix=''):
    """Screenshots the scenes in one headless Chrome page and saves each as webp."""
    rows = math.ceil(len(scenes) / cols)
    body = ''.join(
        f'<svg width="{w}" height="{h}" viewBox="{viewbox}" style="position:absolute;overflow:hidden;'
        f'left:{i % cols * w}px;top:{i // cols * h}px">{scene()}</svg>' for i, scene in enumerate(scenes))
    os.makedirs(OUT, exist_ok=True)
    tmp = tempfile.mkdtemp()
    page, shot = os.path.join(tmp, 'art.html'), os.path.join(tmp, 'art.png')
    with open(page, 'w', encoding='utf-8') as f:
        f.write(f'<!doctype html><meta charset="utf-8"><body style="margin:0">{body}</body>')
    # Chrome refuses very small windows, so never ask for less than 800x600.
    subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
                    f'--user-data-dir={os.path.join(tmp, "profile")}',
                    f'--window-size={max(cols * w, 800)},{max(rows * h, 600)}',
                    f'--screenshot={shot}', 'file:///' + page.replace('\\', '/')],
                   check=True, capture_output=True, timeout=180)
    sheet = Image.open(shot).convert('RGB')
    for i, scene in enumerate(scenes):
        x, y = i % cols * w, i // cols * h
        sheet.crop((x, y, x + w, y + h)).save(f'{OUT}/{prefix}{scene.__name__}.webp', quality=92, method=6)
    print(len(scenes), 'scenes rendered')


def main():
    render(CULTURAL + NATURAL + ACTIVITIES, SIZE, SIZE, '0 0 100 100', 6)


if __name__ == '__main__':
    main()
