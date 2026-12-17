"""Illustrations for the Top Picks screen. None repeats a scene used elsewhere.

    python tool/explore_art/top_picks.py      # writes assets/explore_art/top_*.webp
"""
import math
import os
import random

from activities import bg, circ, ell, glow, line, linear, path, poly, radial, rect
from draw import OUT, render


def cloud(x, y, k, c='#FFFFFF', op=1):
    return (f'<g opacity="{op}">' + circ(x, y, 4 * k, c) + circ(x + 5 * k, y - 2 * k, 5.4 * k, c)
            + circ(x + 11 * k, y, 4 * k, c) + rect(x, y, 11 * k, 4 * k, c) + '</g>')


def stars(seed, n, w, h):
    rnd = random.Random(seed)
    return ''.join(circ(rnd.uniform(2, w - 2), rnd.uniform(2, h), rnd.choice([.3, .45, .6]), '#FFF6D8', .85) for _ in range(n))


def wonders():  # Chichen Itza
    s = bg('wd_sky', '#F7B35C', '#FCE0A8') + circ(50, 30, 17, '#FFF3C8')
    s += cloud(8, 20, 1.1, '#FFFFFF', .75) + cloud(72, 34, .9, '#FFFFFF', .75)
    s += path('M0 72Q14 62 28 70T56 68T84 66T100 70V100H0Z', '#5E8A4A')
    for i in range(8):
        half = 40 - i * 3.9
        y = 78 - (i + 1) * 5.6
        s += rect(50 - half, y, half * 2, 5.8, '#C9A173') + rect(50, y, half, 5.8, '#A57E54') + rect(50 - half, y, half * 2, 1.2, '#E8C596')
    s += poly([(43, 78), (46, 33), (54, 33), (57, 78)], '#E4C494')
    s += ''.join(line(f'M{43.4 + k * .28} {76 - k * 4}H{56.6 - k * .28}', '#8A6440', .7) for k in range(11))
    s += rect(40, 22, 20, 12, '#C9A173') + rect(50, 22, 10, 12, '#A57E54') + rect(38.5, 19.5, 23, 3.4, '#E8C596') + rect(46, 26, 8, 8, '#4A3020')
    s += rect(0, 77, 100, 23, '#7DA84E') + ell(50, 80, 42, 3, '#4F7A30', .5)
    for x, y, r in [(5, 84, 8), (17, 92, 9), (86, 86, 9), (97, 94, 9)]:
        s += circ(x, y, r, '#3F7A40') + circ(x - 2, y - 2, r * .5, '#5E9A50')
    return s


def cities():  # Paris rooftops at dusk
    s = bg('ci_sky', '#4A3A7A', '#F29A86') + circ(76, 44, 9, '#FFE2B0') + stars(9, 14, 100, 24)
    s += path('M44.500 72Q48.800 46 49.200 12H50.800Q51.200 46 55.500 72H52.800Q50 56 47.200 72Z', '#2E1E4A')
    s += line('M46.500 54H53.500M48 36H52M50 12V6', '#2E1E4A', 1.6)
    for x, y, w, c in [(-2, 58, 26, '#E8CDB0'), (22, 66, 24, '#F2DEC2'), (58, 62, 22, '#E0BFA2'), (78, 54, 26, '#EFD6B8'), (40, 74, 22, '#D9B696')]:
        s += rect(x, y, w, 100 - y, c) + poly([(x - 1, y), (x + 3, y - 9), (x + w - 3, y - 9), (x + w + 1, y)], '#4E5C7A')
        s += rect(x + 4, y - 14, 3, 6, '#B86A4E') + rect(x + w - 8, y - 13, 3, 5, '#B86A4E')
        for k in range(int((w - 3) / 6)):
            wx = x + 3 + k * 6
            s += path(f'M{wx} {y - 1.5}V{y - 5}Q{wx + 1.8} {y - 7.5} {wx + 3.600} {y - 5}V{y - 1.5}Z', '#FFE3A0')
            for r in range(3):
                s += rect(wx, y + 4 + r * 9, 3.4, 5.6, '#FFD27A' if (k + r) % 3 == 0 else '#6A5578', .5)
        s += rect(x, y, w, 1.4, '#FFF2DC')
    return s


def instagram():  # a fan of holiday snapshots with hearts (no brand marks)
    d, c = linear('ig_bg', [(0, '#F6A060'), (.5, '#E0587A'), (1, '#8A48B8')], 0, 1, 1, 0)
    s = d + rect(0, 0, 100, 100, c)

    def snap(x, y, a, scene):
        return (f'<g transform="translate({x} {y}) rotate({a})">' + rect(-22, -25, 44, 52, '#2A0A30', 3, .25).replace('x="-22.00"', 'x="-20.00"')
                + rect(-23, -28, 46, 54, '#FFFDF8', 3) + f'<g transform="translate(-19.500 -24.500)">{scene}</g></g>')

    mountain = rect(0, 0, 39, 37, '#8FD0EC') + circ(30, 9, 4, '#FFF0B0') + poly([(0, 37), (14, 14), (28, 37)], '#3F6A8A') + poly([(14, 14), (10, 21), (14, 20), (18, 21)], '#FFFFFF') + poly([(16, 37), (30, 20), (39, 32), (39, 37)], '#2F5A50')
    beach = rect(0, 0, 39, 20, '#F9C27A') + circ(20, 17, 6, '#FFF3C8') + rect(0, 20, 39, 9, '#2F96B0') + rect(0, 28, 39, 9, '#EBCB93') + line('M8 34Q9 20 13 11', '#5A3A22', 2) + path('M13 11Q6 6 2 12Q8 10 13 11Q12 3 5 3Q12 5 13 11Q19 3 24 7Q18 6 13 11Q21 10 22 17Q18 12 13 11Z', '#1F6A45')
    tower = rect(0, 0, 39, 37, '#F4A8B8') + circ(9, 10, 5, '#FFF3E0') + path('M12 37Q18 26 19 5H21Q22 26 28 37H23.500Q20 29 16.500 37Z', '#5A2A5A') + line('M15.500 26H24.500M17.500 16H22.500', '#5A2A5A', 1.2)
    s += snap(31, 50, -15, beach) + snap(70, 48, 14, mountain) + snap(50, 57, -2, tower)

    def heart(x, y, k, col):
        return path(f'M{x} {y + 3 * k}C{x - 5 * k} {y - .5 * k} {x - 3.5 * k} {y - 5 * k} {x} {y - 2 * k}C{x + 3.5 * k} {y - 5 * k} {x + 5 * k} {y - .5 * k} {x} {y + 3 * k}Z', col)

    return s + heart(18, 16, 1.7, '#FFFFFF') + heart(84, 17, 1.2, '#FFE3EC') + heart(70, 9, .8, '#FFFFFF') + heart(90, 86, 1.4, '#FFFFFF') + heart(10, 82, 1, '#FFE3EC')


def buildings():  # the tallest towers rising above the clouds
    s = bg('bu_sky', '#1F4E96', '#A8D8F6') + circ(16, 18, 6, '#FFF6D0')
    d, gl = linear('bu_glass', [(0, '#F2FAFF'), (.5, '#9CC4E8'), (1, '#4A78B0')], 0, 0, 1, 0)
    s += d
    # stepped needle tower
    for x, y, w in [(48.4, 8, 3.2), (46.6, 20, 6.8), (44.6, 34, 10.8), (42.4, 50, 15.2)]:
        s += rect(x, y, w, 80, gl)
    s += line('M50 1V10', '#F2FAFF', .9)
    # twisting tower
    s += path('M63 82C60 60 70 44 66 26Q72 20 77 27C80 46 74 62 78 82Z', gl) + line('M66 28C76 44 66 62 74 82', '#FFFFFF', .9, .7)
    # tiered pagoda-style tower
    for k in range(7):
        y = 30 + k * 7.4
        s += poly([(20.5, y), (35.5, y), (33, y + 7.4), (23, y + 7.4)], '#5E9C9A') + rect(20.5, y, 15, 1, '#CDEDEA')
    s += rect(26.6, 20, 2.8, 10, '#5E9C9A') + line('M28 12V20', '#5E9C9A', .8)
    s += rect(6, 54, 11, 30, '#3E6AA0') + rect(83, 46, 11, 36, '#3E6AA0')
    for x in (8, 12, 85, 89):
        s += ''.join(rect(x, y, 2, 3, '#CDE6FA', .4, .8) for y in range(58, 80, 6))
    for y in range(14, 78, 5):
        s += rect(43, y if y > 50 else max(y, 36), 14, .5, '#2F5A90', 0, .35)
    for x, y, k, o in [(-4, 74, 2.2, .95), (26, 80, 2.6, 1), (58, 78, 2, .95), (80, 80, 2.4, 1), (6, 88, 3, 1), (44, 90, 3, 1), (78, 92, 3, 1)]:
        s += cloud(x, y, k, '#FFFFFF' if y > 82 else '#E4F2FD', o)
    return s + rect(0, 91, 100, 9, '#FFFFFF')


def museums():  # a columned museum front with hanging banners
    s = bg('mu_sky', '#2F7F86', '#BFE6DE') + cloud(8, 16, 1, '#FFFFFF', .7) + cloud(74, 12, .9, '#FFFFFF', .7)
    s += poly([(8, 34), (50, 13), (92, 34)], '#F6EEDD') + poly([(17, 32), (50, 17), (83, 32)], '#D9C9A8') + circ(50, 26, 4, '#B89A6A')
    s += rect(8, 33, 84, 7, '#EDE2C8') + rect(8, 39, 84, 2, '#C4AE88') + rect(12, 41, 76, 36, '#8A6E52')
    for x in (14, 27, 40, 55, 68, 81):
        s += rect(x, 41, 6, 36, '#F9F3E6') + rect(x + 3.8, 41, 2.2, 36, '#D9CBB0') + rect(x - 1, 41, 8, 2.6, '#FFFFFF') + rect(x - 1, 74.4, 8, 2.6, '#FFFFFF')
    s += rect(46.5, 56, 7.5, 21, '#3A2418', 3.5)
    for x, c in [(20.6, '#C8412C'), (73.6, '#E0A030')]:
        s += path(f'M{x} 43H{x + 6}V66L{x + 3} 62.500L{x} 66Z', c) + circ(x + 3, 50, 1.6, '#FFF3D8')
    for k, (y, x, w) in enumerate([(77, 8, 84), (81, 5, 90), (85, 2, 96)]):
        s += rect(x, y, w, 4, ['#EDE2C8', '#DCCDAD', '#C9B691'][k])
    return s + rect(0, 89, 100, 11, '#2E5A52') + circ(8, 86, 6, '#3F7A55') + circ(92, 86, 6, '#3F7A55')


def universities():  # a domed rotunda library on a college lawn
    s = bg('un_sky', '#5A6FB0', '#F6CBA0') + cloud(10, 22, 1, '#FFE8D6', .8) + cloud(76, 18, 1.1, '#FFE8D6', .8)
    st, sh, lead = '#E4BE7E', '#B88E52', '#5E6E86'
    s += path('M24 42C24 22 36 14 50 14S76 22 76 42Z', lead) + path('M50 14C64 14 76 22 76 42H62C62 28 58 18 50 14Z', '#47556C')
    s += rect(45.5, 7, 9, 8, st) + path('M45.500 7Q50 1 54.500 7Z', lead) + line('M50 3V0', lead, .8)
    for x in (36, 43, 57, 64):
        s += line(f'M{x} 41Q{x + (50 - x) * .12} 24 50 15', '#8696AE', .6)
    s += rect(20, 41, 60, 4, st) + rect(22, 45, 56, 20, st) + rect(62, 45, 16, 20, sh)
    for x in range(26, 76, 8):
        s += path(f'M{x} 62V52Q{x + 2} 47 {x + 4} 52V62Z', '#5A4030') + rect(x - 2, 45, 1.6, 20, '#FFF0CE')
    s += rect(18, 65, 64, 3, '#F2D7A4') + rect(20, 68, 60, 14, sh)
    for x in range(24, 78, 9):
        s += path(f'M{x} 82V75Q{x + 2.500} 70 {x + 5} 75V82Z', '#4A3224')
    s += rect(0, 81, 100, 19, '#4F8A45') + poly([(44, 82), (56, 82), (68, 100), (32, 100)], '#D9C39A')
    for x, y, r in [(7, 72, 10), (16, 80, 7), (93, 70, 11), (84, 80, 7)]:
        s += rect(x - 1, y, 2, r + 5, '#4A2C1C') + circ(x, y, r, '#2F6B40') + circ(x - 3, y - 3, r * .5, '#4A8A50')
    return s


def squares():  # a Venetian piazza with its bell tower and pigeons
    s = bg('sq_sky', '#6AB4E4', '#DDF0FA') + cloud(6, 20, 1.2) + cloud(72, 30, 1)
    for x0, x1, c in [(0, 30, '#F1E2C4'), (100, 70, '#E3D0AC')]:
        s += poly([(x0, 30), (x1, 48), (x1, 68), (x0, 84)], c) + poly([(x0, 28), (x1, 47), (x1, 49), (x0, 31)], '#A8593E')
        for i in range(5):
            t = (i + .5) / 5
            x = x0 + (x1 - x0) * t
            top, bot = 30 + 18 * t, 84 - 16 * t
            h = bot - top
            for f in (.14, .42, .72):
                s += path(f'M{x - 1.8 + t * .5} {top + h * (f + .2)}V{top + h * (f + .06)}Q{x} {top + h * (f - .02)} {x + 1.8 - t * .5} {top + h * (f + .06)}V{top + h * (f + .2)}Z', '#7A5A48')
    s += rect(43, 24, 14, 46, '#C2654A') + rect(52, 24, 5, 46, '#A04C36') + rect(41.5, 17, 17, 8, '#F4EAD6')
    s += ''.join(path(f'M{x} 24V20.500Q{x + 1.600} 17.500 {x + 3.200} 20.500V24Z', '#6A5040') for x in (43, 48.4, 53.8))
    s += rect(43, 13, 14, 4.5, '#C2654A') + poly([(43, 13), (50, 2), (57, 13)], '#4F9A82') + circ(50, 2.4, 1.3, '#E9C46A')
    s += rect(34, 56, 32, 14, '#EBDDBE') + ''.join(path(f'M{x} 70V63Q{x + 2.500} 58 {x + 5} 63V70Z', '#8A6A50') for x in (36, 43, 52, 59))
    s += poly([(30, 68), (70, 68), (100, 84), (100, 100), (0, 100), (0, 84)], '#D8CFC0')
    for k in range(-5, 6):
        s += line(f'M{50 + k * 4} 68L{50 + k * 17} 100', '#B8AD9C', .6)
    for y in (73, 80, 89):
        s += line(f'M0 {y}H100', '#B8AD9C', .6, .7)

    def pigeon(x, y, k, flip=1):
        return (ell(x, y, 3.4 * k, 2.2 * k, '#6A7488') + circ(x + 3 * k * flip, y - 2 * k, 1.4 * k, '#4A5468')
                + poly([(x - 3 * k * flip, y - .6 * k), (x - 6 * k * flip, y + .4 * k), (x - 3 * k * flip, y + 1.2 * k)], '#4A5468') + line(f'M{x} {y + 2 * k}v{1.8 * k}', '#D9723A', .6 * k))

    def flying(x, y, k):
        return line(f'M{x - 4 * k} {y}Q{x - 2 * k} {y - 3 * k} {x} {y}Q{x + 2 * k} {y - 3 * k} {x + 4 * k} {y}', '#5A6478', 1.1 * k)

    s += pigeon(22, 86, 1.3) + pigeon(34, 93, 1.6, -1) + pigeon(74, 90, 1.4, -1) + pigeon(63, 83, .9)
    return s + flying(24, 46, 1) + flying(70, 14, 1.2) + flying(80, 22, .8)


def statues():  # Christ the Redeemer above the clouds at sunrise
    s = bg('st_sky', '#3E4C8E', '#F8B07A') + glow('st_sun', 50, 36, 48, '#FFF0C0', .95)
    for k in range(14):
        a = k * math.pi / 7
        s += poly([(50, 34), (50 + 80 * math.cos(a), 34 + 80 * math.sin(a)), (50 + 80 * math.cos(a + .12), 34 + 80 * math.sin(a + .12))], '#FFF0C0', .1)
    s += path('M0 80Q16 60 30 72Q40 52 50 62Q62 52 72 74Q88 62 100 78V100H0Z', '#4A3A62')
    s += path('M26 100Q38 72 45 68H55Q64 74 76 100Z', '#2E2444')
    w, sh = '#F7F4EE', '#CBC6D4'
    s += path('M14 32Q14 29 17 29L44 30Q50 26 56 30L83 29Q86 29 86 32V35L66 37L57 40L60 64H40L43 40L34 37L14 35Z', w)
    s += path('M50 29Q53 29 56 30L83 29Q86 29 86 32V35L66 37L57 40L60 64H50Z', sh)
    s += circ(50, 24, 5.6, w) + path('M50 18.400Q56 19 55.600 24Q55 29 50 29.600Z', sh)
    s += line('M46 44L44.500 62M50 46V62M54 44L55.500 62', '#A9A4B8', .7, .8)
    s += rect(42, 64, 16, 6, '#8A8498') + rect(44, 70, 12, 4, '#6E687E')
    for x, y, k in [(-6, 82, 2.6), (20, 88, 2.4), (62, 84, 2.8), (84, 90, 2.4), (40, 94, 3)]:
        s += cloud(x, y, k, '#FBDCC8' if y < 86 else '#FFEFE4', .96)
    return s + rect(0, 94, 100, 6, '#FFEFE4')


def mountains():  # the summit of Everest with prayer flags
    s = bg('mt_sky', '#123A86', '#7CC0EE') + circ(82, 16, 6, '#FFF6D0') + glow('mt_sun', 82, 16, 18, '#FFF6D0', .7)
    s += poly([(-10, 90), (16, 46), (44, 90)], '#4A6AA0') + poly([(16, 46), (8, 60), (14, 57), (18, 63), (25, 60)], '#E8F1FC')
    s += poly([(2, 100), (30, 52), (40, 56), (54, 16), (70, 44), (78, 40), (108, 100)], '#5A6E96')
    s += poly([(54, 16), (70, 44), (78, 40), (108, 100), (64, 100), (58, 58)], '#3E4E74')
    s += poly([(54, 16), (63, 32), (58, 31), (56, 42), (51, 34), (46, 46), (44, 38), (48, 31)], '#FFFFFF')
    s += poly([(54, 16), (70, 44), (66, 42), (62, 50), (59, 36)], '#BCD4F0')
    s += poly([(30, 52), (40, 56), (44, 44), (38, 58), (34, 62), (28, 64), (22, 66)], '#F4F8FF') + poly([(78, 40), (90, 62), (83, 58), (80, 66), (74, 52)], '#D6E4F6')
    s += path('M0 84Q26 68 50 82T100 76V100H0Z', '#F2F7FF') + path('M34 100Q62 82 100 92V100Z', '#CDDDF2')
    # flags on a line down to the snow
    x0, y0, x1, y1 = -2, 52, 70, 90
    s += line(f'M{x0} {y0}Q28 80 {x1} {y1}', '#2A2A36', .6)
    for i, c in enumerate(['#2F6FD0', '#F4F4F4', '#E0442E', '#3FA050', '#F5C93B'] * 2):
        t = (i + .6) / 11
        x = (1 - t) ** 2 * x0 + 2 * t * (1 - t) * 28 + t * t * x1
        y = (1 - t) ** 2 * y0 + 2 * t * (1 - t) * 80 + t * t * y1
        s += poly([(x, y), (x + 5.4, y + 2.6), (x + 4.4, y + 9), (x - 1, y + 6.6)], c)
    return s


def rivers():  # a great river winding through rainforest at sunset
    s = bg('rv_sky', '#7A4A8E', '#FFB26A') + circ(50, 33, 11, '#FFF0B8') + glow('rv_sun', 50, 34, 34, '#FFE0A0', .7)
    s += path('M0 40Q14 34 26 39T52 40T76 36T100 40V50H0Z', '#4E5A62')
    s += rect(0, 43, 100, 57, '#1F5A3A')
    d, water = linear('rv_water', [(0, '#FFD58A'), (.4, '#E89A78'), (1, '#3E78A8')])
    s += d + path('M47 43C56 47 70 49 66 55C62 62 28 60 26 70C24 80 74 76 80 88Q84 96 76 100H26Q52 94 46 87C38 79 8 82 10 68C13 54 50 58 53 53C56 49 49 46 45 43Z', water)
    s += line('M58 52q4 2 1 4M36 66q-6 2-4 6M56 82q8 2 12 6', '#FFF2D0', .8, .8)
    rnd = random.Random(41)

    def crown(x, y, r):
        return circ(x, y, r, rnd.choice(['#2F7A46', '#276A3E', '#358650'])) + circ(x - r * .3, y - r * .35, r * .5, '#57A45E', .85)

    for y, r in [(46, 2.4), (50, 3)]:
        for x in range(-2, 46 if y < 50 else 44, 5):
            s += crown(x + rnd.uniform(-1, 1), y + rnd.uniform(-1, 1), r)
        for x in range(72 if y > 46 else 58, 104, 5):
            s += crown(x + rnd.uniform(-1, 1), y + rnd.uniform(-1, 1), r)
    for x, y, r in [(4, 58, 6), (14, 55, 5), (86, 58, 7), (97, 56, 6), (78, 64, 7), (92, 68, 8), (99, 80, 8), (90, 76, 6),
                    (2, 84, 9), (12, 92, 10), (24, 96, 7), (-2, 98, 9), (94, 94, 11), (40, 67, 3), (48, 70, 3.4), (55, 68, 3)]:
        s += crown(x, y, r)
    # a canoe on the water
    return s + path('M42 93Q50 96 60 92L57 96Q50 98 45 96Z', '#3A2014') + circ(51, 90.5, 1.6, '#241410') + line('M51 92v3M47 89L57 98', '#241410', .8)


def lakes():  # a red canoe on a turquoise mountain lake
    s = bg('lk_sky', '#4F9ADC', '#CDEBFA') + cloud(8, 14, 1) + cloud(70, 10, .9)
    s += poly([(-6, 56), (14, 22), (26, 38), (40, 16), (60, 46), (74, 26), (106, 56)], '#5E708C')
    for pts in [[(14, 22), (9, 31), (13, 29), (16, 34), (20, 30)], [(40, 16), (33, 27), (38, 25), (41, 33), (45, 26), (49, 29)], [(74, 26), (68, 34), (73, 33), (77, 37), (82, 33)]]:
        s += poly(pts, '#FFFFFF')
    d, water = linear('lk_water', [(0, '#1C8E9C'), (.5, '#2EC4C4'), (1, '#146C7E')])
    s += d + rect(0, 52, 100, 48, water)
    for x in range(-2, 104, 5):
        h = 9 + (x * 7) % 6
        s += poly([(x - 3, 53), (x, 53 - h), (x + 3, 53)], '#1F5A48') + poly([(x - 3, 53), (x, 53 + h * .7), (x + 3, 53)], '#135E66', .7)
    s += line('M10 66h16M62 63h22M72 74h18M8 80h12M40 61h10', '#CFF6F2', .8, .75)
    # canoe seen from behind, bow pointing up the lake
    s += ell(50, 93, 25, 4, '#06343C', .45)
    s += path('M50 58C62 66 70 80 66 94Q50 99 34 94C30 80 38 66 50 58Z', '#D8432F') + path('M50 62C59 69 65 80 62.500 91Q50 94.500 37.500 91C35 80 41 69 50 62Z', '#C58A52')
    s += path('M50 62C59 69 65 80 62.500 91Q56 93 50 93Z', '#A86E3E') + line('M41 74H59M38 84H62', '#6A3E1E', 2) + line('M50 63V92', '#8A5A30', .6)
    s += line('M31 72L69 90', '#8A5A2A', 1.8) + ell(28, 70.5, 6, 2.6, '#E3B06A') + ell(72, 91.4, 6, 2.6, '#E3B06A')
    return s


def falls():  # a very tall thin fall off a table mountain
    s = bg('fa_sky', '#7FB8E0', '#E8F4F6') + cloud(6, 12, 1.1) + cloud(76, 20, 1)
    s += path('M-4 30L10 20H40L44 24H58L62 18H92L104 28V100H-4Z', '#9A6A50')
    s += path('M58 24L62 18H92L104 28V100H66L60 60Z', '#7A4E3C') + path('M-4 30L10 20H18L14 58L22 100H-4Z', '#B5805E')
    for x, y, h in [(8, 30, 30), (26, 26, 40), (34, 40, 24), (68, 28, 34), (80, 24, 46), (90, 34, 28)]:
        s += line(f'M{x} {y}l1 {h * .5}l-1.500 {h * .5}', '#6A4032', 1, .7)
    s += path('M-4 30L10 20H40L44 24H46V27H38L34 25H12L-4 36Z', '#4F8A46') + path('M54 24H58L62 18H92L104 28V34L90 22H64L60 27H54Z', '#4F8A46')
    d, w = linear('fa_w', [(0, '#FFFFFF'), (1, '#DDF0F8')])
    s += d + path('M46.500 23H53.500C53 40 57 58 60 82H40C43 58 47 40 46.500 23Z', w)
    s += line('M49 28Q48.500 52 45 76M51.500 30Q52.500 54 55 74', '#A8D4EC', .8)
    for x, y, r, o in [(38, 80, 8, .8), (50, 82, 11, .9), (62, 80, 8, .8), (44, 74, 6, .6), (57, 73, 6, .6), (30, 85, 6, .6), (70, 85, 6, .6)]:
        s += circ(x, y, r, '#FFFFFF', o)
    rnd = random.Random(8)
    for y, col, r in [(86, '#2F6E42', 7), (93, '#245A38', 8), (101, '#1A452C', 9)]:
        for x in range(-4, 110, 9):
            s += circ(x + rnd.uniform(-2, 2), y + rnd.uniform(-2.500, 2.500), r + rnd.uniform(-1.500, 1.500), col)
    return s


SQUARE = [wonders, cities, instagram, buildings, museums, universities, squares, statues, mountains, rivers, lakes, falls]


def main():
    os.makedirs(OUT, exist_ok=True)
    render(SQUARE, 360, 360, '0 0 100 100', 4, prefix='top_')


if __name__ == '__main__':
    main()
