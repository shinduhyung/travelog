"""Emblems for the seven wonders, bold enough to read inside a small circle.

    python tool/explore_art/wonders.py      # writes assets/explore_art/wonder_*.webp
"""
import math
import random

from activities import bg, circ, ell, glow, line, path, poly, rect
from draw import render


def stars(seed, n, ymax):
    rnd = random.Random(seed)
    return ''.join(circ(rnd.uniform(6, 94), rnd.uniform(6, ymax), rnd.choice([.6, .9, 1.2]), '#FFF6D8') for _ in range(n))


def great_wall():  # the wall snaking over ridges, watchtowers along it
    s = bg('gw_sky', '#F58A5C', '#FFD9A0') + circ(72, 28, 12, '#FFF3C8')
    s += path('M0 58L18 40L34 52L52 34L72 54L88 42L100 50V100H0Z', '#A7738A')
    s += path('M0 62Q20 44 40 60T74 50T100 56V100H0Z', '#4F7A50') + path('M0 82Q30 66 58 80T100 74V100H0Z', '#2F5A3C')
    s += line('M-4 86C20 84 46 88 48 74C50 62 26 66 30 57C34 50 56 60 68 52C74 47 66 44 72 42', '#E9D3A6', 8)
    s += line('M-4 89C20 87 46 91 49 77M31 60C36 54 56 63 69 55', '#B89A6A', 3)

    def tower(x, y, k):
        t = rect(x - 7 * k, y - 14 * k, 14 * k, 17 * k, '#E9D3A6') + rect(x, y - 14 * k, 7 * k, 17 * k, '#C9AE7C')
        for i in range(3):
            t += rect(x - 8 * k + i * 6 * k, y - 18 * k, 4 * k, 5 * k, '#E9D3A6')
        return t + path(f'M{x - 2.4 * k} {y - 2 * k}V{y - 7 * k}Q{x} {y - 10 * k} {x + 2.4 * k} {y - 7 * k}V{y - 2 * k}Z', '#6A4A34')

    return s + tower(73, 43, .75) + tower(31, 58, 1.05) + tower(45, 82, 1.5)


def petra():  # the Treasury seen through the rose-red canyon
    s = bg('pe_sky', '#E9906A', '#B8553F')
    face, lit, dk = '#F2B184', '#FBC99C', '#8A4030'
    s += rect(22, 8, 56, 84, '#C9735A')
    s += poly([(27, 34), (50, 23), (73, 34)], lit) + rect(27, 34, 46, 4, face)
    s += rect(43, 12, 14, 15, lit) + path('M42 12Q50 2 58 12Z', face) + circ(50, 6, 2.4, lit)
    for x in (30, 62):
        s += rect(x, 15, 9, 12, face) + poly([(x - 1, 15), (x + 8, 10), (x + 10, 15)], lit)
    for x in (30, 39, 57, 66):
        s += rect(x, 38, 4.4, 17, lit) + rect(x + 3, 38, 1.4, 17, dk)
    s += rect(46, 40, 8, 15, dk) + rect(25, 55, 50, 5, face)
    for x in (29, 38, 48 - 3, 57, 66):
        s += rect(x, 60, 5, 28, lit) + rect(x + 3.4, 60, 1.6, 28, dk)
    s += rect(46.5, 68, 8, 20, '#4A1E18')
    s += path('M0 0H34C24 18 30 34 18 48C10 62 26 80 16 100H0Z', '#6A2A24') + path('M100 0H64C76 16 70 36 82 50C90 66 76 82 86 100H100Z', '#7A3228')
    s += path('M0 0H20C10 20 18 40 6 56L0 62Z', '#4A1A18') + path('M100 0H80C92 22 84 40 96 58L100 62Z', '#4A1A18')
    return s + path('M0 90Q50 82 100 90V100H0Z', '#E9A56E')


def colosseum():  # the broken outer ring against a blue afternoon
    s = bg('co_sky', '#3A8AD0', '#BDE4F6') + circ(20, 22, 8, '#FFF3C0')
    st, lt, dk, hole = '#E0AE6E', '#F2CB8E', '#B9824A', '#5E3A24'
    s += path('M6 84V30Q34 20 58 24L62 34L70 36L74 46L94 50V84Z', st)
    s += path('M58 24L62 34L70 36L74 46L94 50V84H58Z', dk)
    for y, h, xs in [(32, 11, range(11, 56, 11)), (50, 13, range(11, 90, 11)), (69, 15, range(11, 90, 11))]:
        for x in xs:
            s += path(f'M{x} {y + h}V{y + 4}Q{x + 3.5} {y - 1} {x + 7} {y + 4}V{y + h}Z', hole)
    s += line('M6 46Q34 40 58 42L94 57M6 66Q40 63 94 68', lt, 2.4)
    s += line('M6 30Q34 20 58 24', lt, 2.6)
    s += rect(0, 84, 100, 16, '#C9995E') + ell(50, 85, 46, 3, '#8A6234', .6)
    for x, h in [(5, 24), (95, 20)]:
        s += rect(x - 1, 82, 2, 8, '#4A2C1C') + ell(x, 82 - h / 2, 5, h / 2, '#2F5A3C')
    return s


def chichen_itza():  # El Castillo from its corner under a starry sky
    s = bg('cz_sky', '#141C48', '#3E5A8E') + stars(4, 34, 52) + glow('cz_moon', 78, 22, 20, '#FFF6D0', .7) + circ(78, 22, 7, '#FFF6D0')
    for i in range(7):
        half = 46 - i * 5.2
        y = 84 - (i + 1) * 7.4
        s += poly([(50 - half, y + 7.4), (50 - half + 3, y), (50, y), (50, y + 7.4)], '#E8C088')
        s += poly([(50, y), (50 + half - 3, y), (50 + half, y + 7.4), (50, y + 7.4)], '#9A7650')
        s += rect(50 - half + 3, y, half - 3, 1.4, '#FFE0AC') + rect(50, y, half - 3, 1.4, '#C29A6A')
    s += poly([(33, 84), (43, 32), (51, 32), (48, 84)], '#FBDDA8')
    s += ''.join(line(f'M{34 + k * .9} {81 - k * 4.9}l{13 - k * .2} 0', '#B08A58', .8) for k in range(10))
    s += rect(39, 19, 22, 13.4, '#E8C088') + rect(50, 19, 11, 13.4, '#9A7650') + rect(37, 16, 26, 4, '#FFE0AC') + rect(44, 23, 8, 9.4, '#2A1C24')
    return s + rect(0, 84, 100, 16, '#24503E') + ell(50, 85, 48, 2.6, '#10291F', .6)


def machu_picchu():  # stone terraces below the sharp green peak
    s = bg('mp_sky', '#6AC0DC', '#E2F5F4')
    s += path('M46 70C50 40 56 16 65 14C74 16 76 36 92 52L104 70Z', '#2F6E52') + path('M65 14C74 16 76 36 92 52L104 70H70C72 48 70 26 65 14Z', '#245840')
    s += path('M-4 70C6 50 14 40 22 42C32 44 36 58 50 70Z', '#3E8660')
    s += ell(24, 34, 15, 4, '#FFFFFF', .85) + ell(36, 37, 11, 3.4, '#FFFFFF', .75) + ell(84, 30, 13, 3.6, '#FFFFFF', .7)
    s += rect(0, 66, 100, 34, '#6FA84A')
    for i, (y, x0, x1) in enumerate([(66, 26, 78), (73, 16, 88), (81, 6, 96), (90, -4, 104)]):
        s += rect(x0, y, x1 - x0, 3.6, '#B9AE94') + rect(x0, y + 3.6, x1 - x0, 1.6, '#8A8070') + rect(x0, y - 2, x1 - x0, 2.4, '#8CC25A')

    def house(x, y, w):
        return (rect(x, y, w, 9, '#D8CCB0') + poly([(x - 1, y), (x + w / 2, y - 6), (x + w + 1, y)], '#A89A80')
                + rect(x + w * .25, y + 3, 2.6, 4, '#4A4030') + rect(x + w * .65, y + 3, 2.6, 4, '#4A4030'))

    s += house(31, 57, 12) + house(47, 55, 14) + house(65, 58, 11) + house(20, 66, 10) + house(74, 68, 10)
    return s + circ(10, 86, 4, '#2F6E42') + circ(92, 87, 5, '#2F6E42')


def taj_mahal():  # white dome and minarets mirrored in the long pool
    s = bg('tm_sky', '#7A5AA8', '#FFC0A0') + circ(50, 36, 26, '#FFE4C0', .7)
    w, sh, deep = '#FFFDF8', '#E4D8E8', '#8A7098'
    for x in (7, 17, 80, 90):
        h = 44 if x in (7, 90) else 34
        s += rect(x, 66 - h, 3.4, h, w) + circ(x + 1.7, 66 - h - 1.4, 2.6, sh) + rect(x - .6, 66 - h * .6, 4.6, 1.4, sh)
    s += rect(24, 45, 52, 21, w) + rect(62, 45, 14, 21, sh)
    s += path('M33 40C25 28 40 24 50 12C60 24 75 28 67 40Z', w) + path('M50 12C60 24 75 28 67 40H58C64 30 56 22 50 12Z', sh)
    s += rect(34, 40, 32, 5, sh) + line('M50 12V4', '#E9C46A', 1.4) + circ(50, 6, 1.4, '#E9C46A')
    for x in (29, 71):
        s += path(f'M{x - 6} 45C{x - 7} 38 {x - 1} 37 {x} 33C{x + 1} 37 {x + 7} 38 {x + 6} 45Z', w)
    s += path('M43 66V55Q44 49 50 47Q56 49 57 55V66Z', deep)
    for x in (28, 36, 60, 68):
        s += path(f'M{x} 63V58Q{x + 2} 55 {x + 4} 58V63Z', deep) + path(f'M{x} 53V49Q{x + 2} 46 {x + 4} 49V53Z', deep)
    s += rect(4, 66, 92, 4, '#F2E6E0') + rect(0, 70, 100, 30, '#3F7A58')
    s += poly([(39, 70), (61, 70), (72, 100), (28, 100)], '#7FA8D8')
    s += path('M42 72C38 80 48 82 50 90C52 82 62 80 58 72Z', '#F4ECF6', .75) + rect(36, 74, 28, 2, '#FFFDF8', 1, .55)
    for x, y, r in [(32, 76, 2.6), (26, 84, 3.4), (18, 94, 4.4)]:
        s += circ(x, y, r, '#1F5038') + circ(100 - x, y, r, '#1F5038')
    return s


def christ_redeemer():  # seen from below, arms wide against a clear sky
    s = bg('cr7_sky', '#1F6AC8', '#A8DCF8') + glow('cr7_sun', 50, 28, 40, '#FFFFFF', .75)
    w, sh, ln = '#F4F1EA', '#C4BFCC', '#9C97AC'
    s += path('M10 36Q10 32 14 31L40 30Q50 25 60 30L86 31Q90 32 90 36L88 42L68 44L61 49L66 80H34L39 49L32 44L12 42Z', w)
    s += path('M50 28Q56 28 60 30L86 31Q90 32 90 36L88 42L68 44L61 49L66 80H50Z', sh)
    s += line('M42 54L39 78M47 52L46 79M55 52L56 79M59 54L62 78M16 38H30M70 38H84', ln, .9, .9)
    s += ell(50, 20, 7, 8.6, w) + path('M50 11.400Q58 13 57 20Q56 28 50 28.600Z', sh) + line('M46 19h2.600M51.500 19h2.600M48.500 24q1.500 .8 3 0', ln, .9)
    s += path('M44 39q6 5 12 0l-2 6h-8Z', sh, .8)
    s += rect(30, 80, 40, 6, '#8E899C') + rect(34, 86, 32, 8, '#6E697E')
    for x, y, r in [(6, 92, 14), (20, 98, 12), (82, 96, 13), (96, 90, 14), (50, 104, 12)]:
        s += circ(x, y, r, '#2F6E4A') + circ(x - 3, y - 4, r * .45, '#4A8A5C')
    return s


WONDERS = [great_wall, petra, colosseum, chichen_itza, machu_picchu, taj_mahal, christ_redeemer]

if __name__ == '__main__':
    render(WONDERS, 360, 360, '0 0 100 100', 4, prefix='wonder_')
