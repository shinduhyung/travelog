"""The type silhouettes of the Landmark Stats screen, one for every landmark type
that landmark_stats.py does not already draw.

Each stands on the bottom edge of a 100x100 box. Black is the shape that fills
with colour as places are visited; white cuts a detail out of it.

    python tool/explore_art/landmark_stats_types.py
"""
import math
import sys

sys.dont_write_bytecode = True

from PIL import Image, ImageOps

import draw
from draw import arch, circ, dome, ell, path, pine, poly, rect, stroke

K, W = '#000', '#fff'


def box(x, y, w, h, rx=0):
    return rect(x, y, w, h, K, rx)


def cut(x, y, w, h, rx=0):
    return rect(x, y, w, h, W, rx)


def grid(x, y, cols, rows, w, h, dx, dy):
    return ''.join(cut(x + i * dx, y + j * dy, w, h) for i in range(cols) for j in range(rows))


def shape(pts, c=K):
    return poly(pts, c)


def line(d, w=5, c=K):
    return stroke(d, c, w)


def dot(x, y, r, c=K):
    return circ(x, y, r, c)


def star(x, y, r, c=K):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        d = r if i % 2 == 0 else r * .45
        pts.append(f'{x + d * math.cos(a):.1f},{y + d * math.sin(a):.1f}')
    return poly(' '.join(pts), c)


def base(h=6):
    return box(6, 100 - h, 88, h)


# ── Cultural ────────────────────────────────────────────────────────────────
def modern_history():
    """A memorial obelisk with flags."""
    return (shape('44,88 47,14 50,6 53,14 56,88') + box(36, 86, 28, 8) + base() +
            line('M22 94V44', 3) + shape('22,44 40,50 22,57') + line('M78 94V44', 3) + shape('78,44 60,50 78,57'))


def archaeological_site():
    """Two broken columns, a fallen drum and an amphora."""
    o = box(16, 30, 14, 64) + box(12, 24, 22, 7) + shape('42,52 56,46 56,94 42,94') + base()
    o += cut(20, 34, 2, 56) + cut(26, 34, 2, 56) + cut(46, 54, 2, 36)
    return o + ell(76, 78, 13, 16, K) + box(71, 56, 10, 10) + box(66, 52, 20, 5, 2) + line('M66 58Q58 66 66 76', 3) + line('M86 58Q94 66 86 76', 3)


def traditional_village():
    """Thatched roofs side by side."""
    o = shape('4,62 30,26 56,62') + box(11, 60, 38, 36) + cut(24, 74, 11, 22) + cut(15, 68, 6, 8)
    o += shape('48,70 72,42 96,70') + box(55, 68, 34, 28) + cut(67, 80, 10, 16)
    return o + base(5)


def modern_architecture():
    """A shell roof sweeping over a glass front."""
    o = path('M6 94C10 40 40 14 94 18C70 34 62 60 66 94Z', K) + box(62, 56, 30, 38) + base()
    o += ''.join(line(f'M{x} 94Q{x + 4} 62 {x + 22} 40', 2.4, W) for x in (18, 32, 46))
    return o + grid(68, 62, 3, 3, 5, 7, 8, 11)


def skyscraper():
    o = box(38, 18, 24, 80) + line('M50 18V4', 3) + box(12, 44, 22, 54) + box(66, 32, 22, 66) + base()
    o += grid(43, 24, 2, 9, 5, 4, 9, 8) + grid(17, 50, 2, 6, 4, 4, 9, 8) + grid(71, 38, 2, 8, 4, 4, 9, 8)
    return o


def gate():
    """A triumphal arch."""
    o = box(14, 24, 72, 72) + box(10, 16, 80, 9) + box(20, 10, 60, 7) + base()
    o += arch(50, 100, 30, 56, W) + arch(24, 92, 9, 24, W) + arch(76, 92, 9, 24, W)
    return o + ''.join(cut(x, 30, 8, 3) for x in (20, 34, 58, 72))


def islamic():
    """A dome between two minarets."""
    o = dome(50, 56, 48, 44, K) + box(28, 54, 44, 42) + line('M50 13V4', 3) + base()
    for x in (8, 82):
        o += box(x, 26, 10, 70) + dome(x + 5, 28, 14, 18, K) + box(x - 2, 46, 14, 5)
    return o + arch(50, 100, 16, 30, W) + arch(36, 82, 7, 16, W) + arch(64, 82, 7, 16, W)


def buddhist():
    """A stupa with its spire."""
    o = base(8) + box(14, 82, 72, 11) + path('M22 82C20 52 34 42 50 42S80 52 78 82Z', K) + box(39, 30, 22, 14)
    o += shape('41,31 50,6 59,31') + dot(50, 6, 4) + cut(39, 43, 22, 3)
    return o + cut(44, 34, 4, 4) + cut(52, 34, 4, 4) + arch(50, 82, 14, 20, W)


def hindu():
    """A tiered temple tower."""
    o = base()
    for i, w in enumerate((76, 64, 52, 40, 30)):
        o += box(50 - w / 2, 80 - i * 14, w, 12, 3)
    o += dome(50, 26, 26, 18, K) + line('M50 10V3', 3) + arch(50, 92, 14, 18, W)
    return o + ''.join(cut(50 - w / 2 + 6 + j * 10, 69 - i * 14, 4, 6) for i, w in enumerate((64, 52, 40, 30)) for j in range(int((w - 6) // 10)))


def other_religion():
    """A shrine gate and its lantern."""
    o = shape('4,20 96,20 90,32 10,32') + box(12, 40, 68, 7) + box(20, 30, 9, 66) + box(63, 30, 9, 66) + box(42, 30, 8, 12)
    o += base() + box(83, 70, 9, 26) + shape('78,70 87.500,58 97,70') + box(80, 70, 15, 4)
    return o


def tomb():
    """A stepped mausoleum."""
    o = base(8) + box(16, 82, 68, 11) + box(26, 70, 48, 13) + box(32, 40, 36, 30) + shape('28,42 50,16 72,42')
    o += dot(50, 14, 5) + arch(50, 70, 14, 22, W) + cut(36, 48, 5, 18) + cut(59, 48, 5, 18)
    return o


def historical_square():
    """A fountain in front of a row of gables."""
    o = shape('6,52 20,36 34,52') + box(8, 50, 24, 46) + shape('66,52 80,36 94,52') + box(68, 50, 24, 46) + base()
    o += grid(13, 58, 2, 3, 5, 7, 10, 12) + grid(73, 58, 2, 3, 5, 7, 10, 12)
    o += box(47, 50, 6, 40) + dot(50, 48, 5) + box(38, 68, 24, 5, 2) + box(34, 86, 32, 10, 3)
    return o + line('M50 46Q40 34 38 56', 2.6) + line('M50 46Q60 34 62 56', 2.6)


def old_town():
    """Gabled houses of different heights."""
    o = shape('4,48 18,30 32,48') + box(6, 46, 24, 50) + shape('30,32 48,10 66,32') + box(32, 30, 32, 66)
    o += shape('64,52 80,36 96,52') + box(66, 50, 28, 46) + base()
    o += grid(11, 54, 2, 3, 5, 7, 9, 12) + grid(39, 38, 3, 4, 4, 7, 8, 12) + grid(71, 58, 2, 2, 6, 8, 11, 13)
    return o + arch(48, 100, 10, 18, W)


def urban_hub():
    """A scramble of signs, blocks and a street lamp."""
    o = box(8, 30, 30, 66) + box(42, 46, 22, 50) + box(68, 20, 24, 76) + base()
    o += cut(13, 36, 20, 16, 2) + box(17, 40, 12, 3) + box(17, 46, 8, 3) + grid(13, 58, 3, 3, 4, 6, 8, 10)
    o += cut(46, 52, 14, 20, 2) + dot(53, 62, 4) + grid(73, 26, 2, 6, 5, 5, 10, 10)
    return o + line('M40 96V26Q40 16 50 18', 3) + dot(50, 21, 4)


def university():
    """A mortarboard over a hall."""
    o = shape('50,6 92,24 50,42 8,24') + path('M28 34V46Q50 60 72 46V34L50 44Z', K) + line('M84 27V46', 3) + dot(84, 49, 4)
    o += box(12, 60, 76, 36) + box(8, 56, 84, 6) + base() + grid(18, 68, 7, 1, 5, 20, 10, 0)
    return o


def market():
    """A stall with a scalloped awning."""
    o = shape('10,22 90,22 96,44 4,44') + ''.join(dot(x, 44, 7.700) for x in (11.500, 27, 42.500, 57.500, 73, 88.500))
    o += ''.join(shape(f'{x},22 {x + 6},22 {x + 7},44 {x},44', W) for x in (22, 46, 70))
    o += box(12, 50, 6, 46) + box(82, 50, 6, 46) + box(16, 72, 68, 24, 2) + base()
    return o + ''.join(dot(x, 68, 6) for x in (28, 40, 52, 64, 74)) + cut(24, 78, 52, 3)


def statue():
    """A torch bearer on a plinth."""
    o = shape('32,96 36,70 64,70 68,96') + base() + path('M40 70L44 40Q50 34 56 40L62 70Z', K) + dot(50, 30, 8)
    o += line('M55 42L68 20', 6) + box(63, 15, 11, 5) + path('M68.500 14Q62 6 70 1Q75 8 68.500 14Z', K)
    o += ''.join(line(f'M50 24L{x} {y}', 2.4) for x, y in [(36, 22), (40, 14), (50, 11), (59, 14)])
    return o + line('M45 44L34 56', 6) + cut(38, 80, 24, 5)


def park():
    """A tree and a bench."""
    o = dot(30, 32, 22) + dot(16, 48, 14) + dot(46, 46, 16) + box(26, 46, 8, 50) + base()
    o += line('M60 72H92', 5) + line('M60 82H94', 5) + line('M64 82V96', 4) + line('M90 82V96', 4) + line('M62 72V66', 3) + line('M90 72V66', 3)
    return o


def garden():
    """A tulip between two clipped bushes."""
    o = path('M34 16L42 28L50 12L58 28L66 16V36Q66 52 50 52T34 36Z', K) + box(47, 50, 6, 44)
    o += path('M48 82Q28 80 24 58Q44 62 48 82Z', K) + path('M52 74Q72 72 76 50Q56 54 52 74Z', K) + base()
    return o + dot(14, 82, 12) + dot(86, 82, 12)


def harbor():
    """A lighthouse and a moored boat."""
    o = shape('18,96 24,30 40,30 46,96') + box(22, 20, 20, 10) + shape('20,20 32,8 44,20') + base()
    o += cut(23, 46, 18, 8) + cut(21, 68, 22, 8) + cut(28, 23, 8, 5)
    o += line('M70 84V30', 3) + shape('72,32 92,72 72,72') + shape('68,42 54,72 68,72') + path('M52 78H96L88 92H60Z', K)
    return o


# ── Natural ─────────────────────────────────────────────────────────────────
def waves(y, c=K, w=6):
    return line(f'M6 {y}q11-9 22 0t22 0t22 0t22 0', w, c)


def sea():
    """A sail on the swell."""
    o = line('M48 58V8', 4) + shape('52,10 84,54 52,54') + shape('44,22 22,54 44,54') + path('M14 58H86L74 70H28Z', K)
    return o + path('M0 80q12.500-10 25 0t25 0t25 0t25 0V100H0Z', K) + waves(88, W, 3)


def beach():
    """A parasol over the sand."""
    o = path('M8 46Q14 12 46 10T84 36Q72 32 66 42Q56 30 46 40Q34 30 27 44Q18 36 8 46Z', K) + line('M46 38L56 88', 4)
    o += path('M0 88Q30 72 62 84T100 82V100H0Z', K) + dot(84, 68, 8) + line('M10 76H34L42 66', 4)
    return o


def river():
    """A river winding down between banks."""
    o = path('M0 40Q18 24 34 34Q50 16 70 30Q88 22 100 36V100H0Z', K)
    return o + path('M46 36C70 46 30 58 46 70C60 80 36 88 22 100H70C66 88 92 80 74 68C60 58 86 46 54 36Z', W)


def lake():
    """A lake below two hills, with a pine."""
    o = shape('0,66 28,24 56,66') + shape('38,66 62,34 90,66') + box(0, 64, 100, 36)
    o += ell(50, 82, 40, 11, W) + line('M28 80H50', 2.4) + line('M52 86H74', 2.4)
    return o + pine(90, 68, 44, K)


def island():
    """A palm on its own island."""
    o = line('M48 82Q44 52 56 30', 6)
    for d in ('Q34 18 18 34', 'Q40 4 24 8', 'Q62 2 74 6', 'Q80 16 88 34', 'Q70 26 70 50'):
        o += path(f'M56 30{d} Q46 26 56 30Z', K)
        o += line(f'M56 30{d}', 5)
    return o + dot(52, 36, 5) + path('M10 90Q50 66 90 90Z', K) + box(0, 90, 100, 10) + waves(94, W, 2.6)


def desert():
    """A cactus on the dunes."""
    o = box(42, 18, 14, 72, 7) + line('M44 52H28V34', 10) + line('M54 62H72V42', 10) + dot(82, 16, 10)
    return o + path('M0 84Q24 68 48 82T100 76V100H0Z', K)


def volcano():
    """A cone with smoke."""
    o = shape('4,100 38,40 62,40 96,100') + dot(46, 24, 9) + dot(58, 16, 11) + dot(70, 8, 7)
    return o + path('M38 40Q44 62 48 46Q52 72 58 48Q60 56 62 40Z', W)


def canyon():
    """Stepped walls above a river."""
    o = shape('0,22 26,22 30,42 38,44 40,66 46,70 50,100 0,100')
    o += shape('100,12 76,12 72,34 62,36 60,62 54,68 50,100 100,100')
    o += ''.join(line(f'M0 {y}H{x}', 2.2, W) for x, y in [(28, 36), (38, 56), (44, 78)])
    return o + ''.join(line(f'M{x} {y}H100', 2.2, W) for x, y in [(74, 28), (62, 52), (54, 76)])


def cave():
    o = path('M2 100Q4 18 50 12T98 100Z', K) + path('M24 100Q26 50 50 46T76 100Z', W)
    return o + shape('36,52 40,66 44,48') + shape('52,46 57,70 62,50') + shape('34,100 40,84 46,100') + shape('56,100 63,88 70,100')


def geothermal():
    """A geyser."""
    o = path('M44 84C40 58 30 50 34 34C26 30 30 16 40 18C40 4 60 4 60 18C72 14 76 30 66 34C70 50 60 58 56 84Z', K)
    o += dot(22, 40, 6) + dot(80, 46, 7) + dot(76, 14, 4)
    return o + path('M6 100Q20 76 40 82H60Q80 76 94 100Z', K)


def glacier():
    """An ice wall breaking into the sea."""
    o = shape('4,80 8,34 24,42 34,16 48,36 62,20 72,44 88,30 96,80') + box(0, 84, 100, 16)
    o += ''.join(line(d, 2.6, W) for d in ('M24 44L20 76', 'M48 40L44 56L50 76', 'M72 48L76 78'))
    return o + waves(91, W, 2.6)


def jungle():
    """Broad leaves."""
    leaf = 'M0 0C18-14 40-12 50 6C34 4 16 8 0 0Z'
    o = base(8)
    for x, y, a, s in [(48, 92, -150, 1.0), (52, 92, -30, 1.0), (50, 92, -112, 1.5), (50, 92, -68, 1.5), (50, 92, -90, 1.7)]:
        o += f'<g transform="translate({x} {y}) rotate({a}) scale({s})">{path(leaf, K)}{line("M4 0Q24-4 42 2", 1.4, W)}</g>'
    return o


def unique_landscape():
    """A rock arch."""
    o = path('M8 96L14 40Q22 14 50 16T86 36L94 96H70Q72 48 50 48T30 96Z', K) + base()
    return o + line('M18 46L26 44', 2.4, W) + line('M76 40L84 46', 2.4, W) + line('M14 70H24', 2.4, W) + line('M78 74H90', 2.4, W)


# ── Activities ──────────────────────────────────────────────────────────────
def painting():
    """A framed landscape on an easel."""
    o = box(12, 8, 76, 60, 3) + cut(20, 16, 60, 44) + shape('22,58 40,34 52,50 62,40 78,58') + dot(68, 27, 6)
    return o + line('M30 66L18 98', 5) + line('M70 66L82 98', 5) + line('M50 68V90', 4)


def artwork():
    """A palette and a brush."""
    o = path('M46 14C74 12 96 30 94 54C92 74 76 66 68 74C60 82 74 92 56 96C28 100 6 80 8 56C10 32 24 16 46 14Z', K)
    o += ''.join(dot(x, y, 6.500, W) for x, y in [(28, 42), (46, 30), (68, 34), (26, 66)]) + ell(42, 78, 7, 6, W)
    return o + line('M62 60L94 14', 5) + dot(62, 60, 5)


def library():
    """Books on two shelves."""
    o = box(6, 8, 88, 88, 3) + cut(12, 14, 76, 34) + cut(12, 56, 76, 34)
    for y0, hs in ((48, (28, 32, 24, 30, 30, 22, 28)), (90, (30, 24, 32, 26, 22, 30, 28))):
        x = 15
        for h, w in zip(hs, (9, 8, 10, 7, 9, 8, 9)):
            o += box(x, y0 - h, w, h) + cut(x + 2, y0 - h + 5, w - 4, 2)
            x += w + 1.6
    return o


def bookstore():
    """An open book under a shop sign."""
    o = line('M50 6V14', 3) + box(24, 14, 52, 20, 4) + cut(32, 22, 36, 4)
    o += path('M6 52Q30 42 48 54V96Q30 84 6 92Z', K) + path('M94 52Q70 42 52 54V96Q70 84 94 92Z', K)
    return o + ''.join(line(f'M14 {y}Q28 {y - 6} 40 {y + 1}', 2.4, W) + line(f'M86 {y}Q72 {y - 6} 60 {y + 1}', 2.4, W) for y in (62, 72))


def filming_location():
    """A clapperboard."""
    o = box(10, 40, 80, 56, 4) + shape('10,24 86,8 90,24 14,40')
    o += ''.join(shape(f'{x},{y} {x + 8},{y - 1.700} {x + 14},{y + 12} {x + 6},{y + 13.700}', W) for x, y in [(22, 22.500), (42, 18.200), (62, 14)])
    return o + cut(10, 50, 80, 3) + cut(20, 64, 40, 4) + cut(20, 76, 56, 4)


def theater():
    """A stage with its curtains."""
    o = box(6, 8, 88, 16, 3) + path('M10 22H38Q36 58 14 82H10Z', K) + path('M90 22H62Q64 58 86 82H90Z', K)
    o += ''.join(dot(x, 24, 8) for x in (20, 35, 50, 65, 80)) + box(4, 82, 92, 14, 3) + star(50, 58, 14)
    return o + cut(14, 14, 72, 3)


def performing_art():
    """Comedy and tragedy."""
    def mask(x, y, smile):
        o = path(f'M{x - 23} {y - 24}Q{x} {y - 34} {x + 23} {y - 24}Q{x + 24} {y + 22} {x} {y + 34}Q{x - 24} {y + 22} {x - 23} {y - 24}Z', K)
        o += ell(x - 9, y - 8, 6, 3.600, W) + ell(x + 9, y - 8, 6, 3.600, W)
        mouth = f'M{x - 11} {y + 8}Q{x} {y + 26} {x + 11} {y + 8}Z' if smile else f'M{x - 11} {y + 20}Q{x} {y + 2} {x + 11} {y + 20}Z'
        return o + path(mouth, W)

    return mask(70, 40, False) + line('M34 66Q26 82 32 98', 3) + stroke('M10 30Q36 22 60 30Q61 76 36 88Q9 76 10 30Z', W, 6) + mask(34, 60, True)


def food():
    """A steaming bowl with chopsticks."""
    o = path('M6 56H94Q90 90 66 92H34Q10 90 6 56Z', K) + box(34, 90, 32, 8, 2) + cut(10, 64, 80, 4)
    o += line('M48 52L86 10', 4) + line('M60 52L94 22', 4) + path('M18 54Q30 40 46 46Q58 36 72 54Z', K)
    return o + line('M26 34Q18 24 26 14', 4) + line('M42 30Q34 20 42 8', 4)


def restaurant():
    """A fork, a plate and a knife."""
    o = dot(50, 58, 28) + dot(50, 58, 19, W) + dot(50, 58, 14)
    o += box(9, 40, 6, 58, 3) + ''.join(box(x, 12, 3, 26, 1.500) for x in (4, 10.500, 17)) + path('M4 34H20Q20 46 12 46T4 34Z', K)
    return o + path('M84 98V14Q96 22 96 40T90 58V98Z', K)


def brewery():
    """A foaming mug."""
    o = box(18, 34, 48, 62, 6) + line('M68 46H78Q88 46 88 58V66Q88 78 78 78H68', 8)
    o += ''.join(dot(x, y, r) for x, y, r in [(24, 30, 11), (39, 21, 13), (55, 27, 12), (65, 33, 8)])
    return o + cut(18, 40, 48, 4) + ''.join(cut(x, 52, 6, 36, 3) for x in (28, 39, 50))


def winery():
    """A bottle and a glass."""
    o = box(20, 36, 28, 60, 6) + box(28, 8, 12, 30, 2) + box(26, 4, 16, 8, 2) + cut(24, 56, 20, 22, 2)
    o += path('M60 40H92Q92 66 76 68T60 40Z', K) + box(73.500, 66, 5, 28) + box(62, 92, 28, 5, 2)
    return o + cut(63, 45, 26, 3) + base(4)


def cafe():
    """A cup on its saucer."""
    o = path('M16 46H74V62Q74 84 45 84T16 62Z', K) + line('M74 54Q92 52 88 66T70 70', 6) + path('M6 86H86Q78 98 46 98T6 86Z', K)
    return o + line('M32 36Q24 26 32 16', 4.500) + line('M46 36Q38 24 46 8', 4.500) + line('M60 36Q52 26 60 16', 4.500)


def fast_food():
    """A burger."""
    o = path('M10 42Q12 12 50 12T90 42Z', K) + ''.join(ell(x, y, 3, 1.800, W) for x, y in [(34, 24), (50, 20), (66, 26), (44, 32), (60, 34)])
    o += path('M8 48Q18 58 28 50T48 50T68 50T92 48V54H8Z', K) + box(8, 60, 84, 14, 7) + shape('30,74 46,74 38,84', K)
    return o + path('M10 80H90V84Q90 96 78 96H22Q10 96 10 84Z', K)


def festival():
    """Bunting over two lanterns."""
    o = line('M4 14Q50 34 96 14', 2.600)
    o += ''.join(shape(f'{x},{y} {x + 14},{y + 2} {x + 6},{y + 18}') for x, y in [(8, 16), (28, 22), (50, 24), (72, 19)])
    for x, y, r in [(30, 68, 18), (72, 74, 15)]:
        o += line(f'M{x} {y - r - 14}V{y - r}', 2) + ell(x, y, r, r * 1.05, K) + box(x - 7, y - r - 5, 14, 6) + box(x - 7, y + r - 1, 14, 6)
        o += line(f'M{x - r + 5} {y}H{x + r - 5}', 2.400, W) + line(f'M{x} {y + r + 4}V98', 2)
    return o


def event():
    """A calendar with a star."""
    o = box(10, 18, 80, 78, 7) + box(24, 6, 8, 22, 4) + box(68, 6, 8, 22, 4) + cut(16, 40, 68, 50, 3)
    return o + star(50, 66, 22) + cut(27, 18, 2, 8) + cut(71, 18, 2, 8)


def amusement_park():
    """A Ferris wheel."""
    o = stroke(f'M50 8A36 36 0 1 0 50.100 8Z', K, 4.500)
    for i in range(8):
        a = i * math.pi / 4
        x, y = 50 + 36 * math.cos(a), 44 + 36 * math.sin(a)
        o += line(f'M50 44L{x:.1f} {y:.1f}', 2.400) + box(x - 7, y - 4, 14, 11, 4)
    return o + dot(50, 44, 8) + line('M50 44L30 96', 5) + line('M50 44L70 96', 5) + base(5)


def football_stadium():
    """A bowl with floodlights, and a ball."""
    o = path('M6 58Q50 38 94 58V96H6Z', K) + ell(50, 58, 36, 9, W) + ell(50, 60, 26, 5, K)
    o += ''.join(arch(x, 90, 9, 18, W) for x in (20, 35, 65, 80))
    for x in (12, 88):
        o += line(f'M{x} 58V16', 3) + box(x - 9, 8, 18, 11, 2) + cut(x - 5, 11, 3, 3) + cut(x + 2, 11, 3, 3)
    return o + dot(50, 24, 13) + star(50, 24, 7, W)


def zoo():
    """A giraffe."""
    o = shape('44,62 56,18 68,20 60,66') + path('M56 20Q58 6 72 10L84 20Q82 28 68 26Z', K) + line('M60 10V3', 3) + line('M68 10V3', 3)
    o += ell(40, 66, 24, 14, K) + ''.join(line(f'M{x} 70V97', 5.500) for x in (22, 34, 48, 58)) + line('M18 62Q8 70 10 84', 3)
    o += ''.join(dot(x, y, r, W) for x, y, r in [(30, 62, 4), (43, 70, 4.500), (53, 61, 3.500), (55, 44, 3), (60, 30, 2.600)])
    return o + dot(70, 15, 1.800, W) + pine(88, 100, 46, K)


def aquarium():
    """A fish in a tank."""
    o = box(6, 14, 88, 82, 8) + cut(13, 28, 74, 60, 4) + line('M13 28q9-6 18 0t19 0t19 0t18 0', 3)
    o += ell(46, 56, 20, 13, K) + shape('62,56 78,43 78,69') + dot(36, 52, 3, W)
    o += dot(68, 38, 3) + dot(74, 32, 2) + line('M24 88Q18 78 26 70', 3.600) + line('M74 88Q68 80 76 72', 3.600)
    return o


def cruise_tour():
    """An ocean liner."""
    o = path('M4 62H96L82 86H16Z', K) + box(22, 46, 54, 16) + box(32, 32, 34, 14) + box(38, 16, 9, 18) + box(52, 16, 9, 18)
    o += grid(27, 51, 6, 1, 5, 5, 8, 0) + grid(37, 36, 4, 1, 4, 5, 7, 0) + ''.join(dot(x, 72, 3, W) for x in (28, 42, 56, 70))
    return o + path('M0 90q12.500-8 25 0t25 0t25 0t25 0V100H0Z', K) + dot(48, 7, 4) + dot(60, 5, 3)


def cable_car():
    """A gondola on its cable."""
    o = line('M2 26L98 6', 3) + dot(50, 16, 5) + line('M50 16V36', 4) + box(24, 36, 52, 46, 12)
    o += cut(30, 44, 17, 20, 4) + cut(53, 44, 17, 20, 4) + cut(24, 70, 52, 3)
    return o + shape('0,100 26,84 44,100') + shape('54,100 78,86 100,100') + box(0, 97, 100, 3)


SCENES = [
    modern_history, archaeological_site, traditional_village, modern_architecture, skyscraper, gate, islamic,
    buddhist, hindu, other_religion, tomb, historical_square, old_town, urban_hub, university, market, statue,
    park, garden, harbor,
    sea, beach, river, lake, island, desert, volcano, canyon, cave, geothermal, glacier, jungle, unique_landscape,
    painting, artwork, library, bookstore, filming_location, theater, performing_art, food, restaurant, brewery,
    winery, cafe, fast_food, festival, event, amusement_park, football_stadium, zoo, aquarium, cruise_tour, cable_car,
]
SIZE = 240


def on_white(body):
    def scene():
        return rect(0, 0, 100, 100, W) + body()
    scene.__name__ = body.__name__
    return scene


def to_mask(names):
    """Black on white becomes a mask the app can tint."""
    for name in names:
        path_ = f'{draw.OUT}/stats_sil_{name}.webp'
        alpha = ImageOps.invert(Image.open(path_).convert('L'))
        mask = Image.new('RGBA', alpha.size, (255, 255, 255, 0))
        mask.putalpha(alpha)
        mask.save(path_, lossless=True)


def main():
    draw.render([on_white(s) for s in SCENES], SIZE, SIZE, '0 0 100 100', 8, prefix='stats_sil_')
    to_mask([s.__name__ for s in SCENES])
    # A contact sheet for checking, outside the assets.
    if len(sys.argv) > 1:
        sheet = Image.new('RGB', (9 * 150, 6 * 150), '#fff')
        for i, s in enumerate(SCENES):
            mask = Image.open(f'{draw.OUT}/stats_sil_{s.__name__}.webp').convert('RGBA').resize((130, 130))
            sheet.paste('#1D2A57', (i % 9 * 150 + 10, i // 9 * 150 + 10), mask.split()[3])
        sheet.save(sys.argv[1])


if __name__ == '__main__':
    main()
