"""The 16 Activities illustrations (100x100 canvas, dark ground at the bottom).

Rendered by draw.py. Unlike the category scenes these use soft gradients for
light and shade, real perspective and one large subject each.
"""
import math
import random


def rect(x, y, w, h, c, rx=0, op=1):
    return f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{h:.2f}" rx="{rx}" fill="{c}" opacity="{op}"/>'


def circ(x, y, r, c, op=1):
    return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r:.2f}" fill="{c}" opacity="{op}"/>'


def ell(x, y, rx, ry, c, op=1, rot=0):
    return (f'<ellipse cx="{x:.2f}" cy="{y:.2f}" rx="{rx:.2f}" ry="{ry:.2f}" fill="{c}" opacity="{op}" '
            f'transform="rotate({rot} {x:.2f} {y:.2f})"/>')


def path(d, c, op=1):
    return f'<path d="{d}" fill="{c}" opacity="{op}"/>'


def line(d, c, w, op=1):
    return (f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" opacity="{op}" '
            'stroke-linecap="round" stroke-linejoin="round"/>')


def poly(pts, c, op=1):
    d = ' '.join(f'{x:.2f},{y:.2f}' for x, y in pts)
    return f'<polygon points="{d}" fill="{c}" opacity="{op}"/>'


def _stops(stops):
    return ''.join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a[0] if a else 1}"/>' for o, c, *a in stops)


def linear(name, stops, x1=0, y1=0, x2=0, y2=1):
    return (f'<defs><linearGradient id="{name}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
            f'{_stops(stops)}</linearGradient></defs>'), f'url(#{name})'


def radial(name, stops, cx=.5, cy=.5, r=.5):
    return (f'<defs><radialGradient id="{name}" cx="{cx}" cy="{cy}" r="{r}">'
            f'{_stops(stops)}</radialGradient></defs>'), f'url(#{name})'


def fill(maker, *args, **kw):
    """Returns (defs, url) so scenes can write `s += d` then use the url."""
    return maker(*args, **kw)


def bg(name, top, bottom):
    d, u = linear(name, [(0, top), (1, bottom)])
    return d + rect(0, 0, 100, 100, u)


def glow(name, x, y, r, c, a=.9):
    d, u = radial(name, [(0, c, a), (1, c, 0)])
    return d + circ(x, y, r, u)


# ------------------------------------------------------------------ paintings
def paintings():  # the Mona Lisa in a gilded frame
    s = bg('mo_wall', '#5A1E30', '#2C0C17') + glow('mo_spot', 50, 30, 62, '#F2C9A0', .34)
    d, gold = linear('mo_gold', [(0, '#F6DC94'), (.45, '#C99A3E'), (.6, '#E9C36A'), (1, '#8A6221')], 0, 0, 1, 1)
    s += d + rect(19, 8, 66, 88, '#000000', 1.5, .28)  # shadow on the wall
    s += rect(17, 4, 66, 88, gold, 1.5) + rect(19.6, 6.6, 60.8, 82.8, '#7A551C') + rect(20.8, 7.8, 58.4, 80.4, gold)
    for i in range(14):
        x = 22.6 + i * 4.22
        s += circ(x, 5.4, .75, '#FCEBB4') + circ(x, 90.6, .75, '#8A6221')
    for i in range(18):
        y = 10 + i * 4.5
        s += circ(18.4, y, .75, '#FCEBB4') + circ(81.6, y, .75, '#8A6221')

    # the canvas: x 24..76, y 11..85
    s += '<clipPath id="mo_clip"><rect x="24" y="11" width="52" height="74"/></clipPath><g clip-path="url(#mo_clip)">'
    d, sk = linear('mo_sky', [(0, '#B9C3A0'), (.35, '#9FA98A'), (.55, '#77805C'), (.8, '#5C5233'), (1, '#3A2E1C')])
    s += d + rect(24, 11, 52, 74, sk)
    s += path('M24 36Q28 26 32 31Q35 22 39 34L42 44H24Z', '#6F7E6C', .8)
    s += path('M58 34Q62 24 66 30Q70 22 76 29V44H56Z', '#6F7E6C', .8)
    s += path('M24 42Q32 38 42 46T46 56H24Z', '#6B6240') + path('M76 38Q66 40 60 48T54 58H76Z', '#5E6144')
    s += line('M26 58Q36 50 30 47Q27 45 34 42', '#C2AE78', 1.4, .8)
    s += line('M74 46Q66 46 68 50Q72 54 62 58', '#AFC2B4', 1.6, .75)
    # hair and veil
    s += path('M50 19C39 19 36.5 29 36.5 36C36.5 45 33 52 31 60L40 66H60L69 60C67 52 63.5 45 63.5 36C63.5 29 61 19 50 19Z', '#2E1B10')
    # dress
    d, dress = linear('mo_dress', [(0, '#3E2E1E'), (1, '#181009')])
    s += d + path('M24 85V74C26 63 34 58 42 55L50 60L58 55C66 58 74 63 76 74V85Z', dress)
    s += line('M31 68Q34 76 31 85M69 68Q65 77 70 85M37 62q2 8-1 14', '#6A5232', .7, .7)
    # neck and chest
    d, skin = linear('mo_skin', [(0, '#F0CF98'), (1, '#D5A368')], 0, 0, 1, 1)
    s += d + path('M45.5 40L45.5 49C44 54 40 56 39.5 58C43 66 57 66 60.5 58C60 56 56 54 54.5 49L54.5 40Z', skin)
    s += path('M45.5 44Q50 50 54.5 44V48Q50 52 45.5 48Z', '#B98350', .55)
    s += line('M39.5 58.4C43 66.6 57 66.6 60.5 58.4', '#A98445', 1.1)
    # face
    s += path('M40.6 31C40.6 24.5 44.5 22.5 50 22.5C55.5 22.5 59.4 24.5 59.4 31C59.4 40 55 47.6 50 47.6C45 47.6 40.6 40 40.6 31Z', skin)
    s += path('M55.5 25C59 29 60 38 52 47C57 45 59.4 38 59.4 31Q59.4 26.5 55.5 25Z', '#B98350', .45)
    s += path('M50 22C43 22 40 26 40 33Q41 27 46 25.4Q49 24.4 50 22.6Q51 24.4 54 25.4Q59 27 60 33C60 26 57 22 50 22Z', '#3A2314')
    s += line('M39.5 27.6Q50 24.6 60.5 27.6', '#7A5A34', .45, .8)
    for x in (45.6, 54.4):
        s += ell(x, 32.2, 2.3, 1.05, '#F5E3BE') + circ(x + .2, 32.2, 1.02, '#3B2312')
        s += line(f'M{x - 2.5} 31.9Q{x} 30.5 {x + 2.5} 31.8', '#5A3A20', .55)
        s += line(f'M{x - 2.8} 29.2Q{x} 28.2 {x + 2.6} 29.1', '#B98350', .5, .8)
    s += line('M50.6 32.5Q50.8 36 51.8 38.2Q50.6 39.4 49 38.8', '#A97444', .65)
    s += line('M46.2 42.2Q50 43.6 54.2 41.6', '#8E4A38', .9) + line('M47.8 43.8Q50 44.8 52.2 43.6', '#B06A52', .7)
    s += circ(43.8, 37.4, 1.9, '#D98E6A', .3) + circ(56.2, 37.4, 1.9, '#D98E6A', .25)
    s += line('M39.8 36Q39 46 34.5 57M60.2 36Q61 46 65.5 57M38 42q-1 6-4 10M62 42q1 6 4 10', '#5A3A20', .6, .9)
    # folded hands
    s += path('M27 85C30 76 38 73 46 73L60 78L57 85Z', '#2A1D11')
    s += path('M38 76C44 72.5 52 73.5 58 77.5L63 82Q58 83.6 52 81L40 80.5Q36 78.5 38 76Z', skin)
    s += path('M62 76C55 73 48 74.5 44 78.5L46 81Q52 79 58 80.5L67 80Z', '#E2B578')
    s += line('M46 79.6l8 1.6M45 81.6l8 1.2M51 76.6l8 3.4', '#A97444', .55)
    s += '</g>'
    s += rect(24, 11, 52, 74, 'none') + line('M24 11H76V85H24Z', '#4A3410', 1)
    return s + rect(42, 93.6, 16, 3.6, '#C99A3E', .8) + rect(0, 98, 100, 2, '#1C070E')


# -------------------------------------------------------------------- library
def library():  # a long vaulted library hall seen in perspective
    vx, vy = 50, 56

    def p(X, Y, z):
        return vx + X / z, vy + Y / z

    s = bg('li_bg', '#3A2114', '#1E0F08')
    depths = [1, 1.32, 1.76, 2.35, 3.15, 4.3]
    # arched window at the far end
    d, win = linear('li_win', [(0, '#FFF3CF'), (1, '#F2B45C')])
    s += d + path('M41 66V44A9 9 0 0 1 59 44V66Z', win) + line('M50 35V66M45.5 37V66M54.5 37V66M41 47H59M41 56H59', '#8A5A2E', .5)
    s += glow('li_light', 50, 50, 34, '#FFD98A', .55)
    cols = ['#8E2F24', '#2F5C55', '#B5812E', '#3E4A72', '#6E3A24', '#C9A86A', '#5E2A3E', '#4F6236']
    rnd = random.Random(7)
    for i in range(len(depths) - 2, -1, -1):
        za, zb = depths[i], depths[i + 1]
        shade = i * .07
        for side in (-1, 1):
            X = 56 * side
            wall = [p(X, -34, za), p(X, -34, zb), p(X, 34, zb), p(X, 34, za)]
            s += poly(wall, '#4A2916')
            rows = [(-31, -16), (-13, 2), (5, 20)]
            for top, base in rows:
                s += poly([p(X, top, za), p(X, top, zb), p(X, base, zb), p(X, base, za)], '#2A150A')
                z = za * 1.03
                while z < zb * .97:
                    step = z * rnd.uniform(.022, .036)
                    z2 = min(z + step, zb * .97)
                    h = top + rnd.uniform(.5, 4.5)
                    s += poly([p(X, h, z), p(X, h, z2), p(X, base, z2), p(X, base, z)], rnd.choice(cols))
                    s += poly([p(X, h + 2.2, z), p(X, h + 2.2, z2), p(X, h + 3.4, z2), p(X, h + 3.4, z)], '#EBD29A', .75)
                    z = z2 + z * .003
                s += poly([p(X, base, za), p(X, base, zb), p(X, base + 2.2, zb), p(X, base + 2.2, za)], '#8A5328')
            # pillar in front of each bay
            s += poly([p(X * .97, -36, za), p(X * .97, -36, za * 1.06), p(X * .97, 36, za * 1.06), p(X * .97, 36, za)], '#A7672F')
            if shade:
                s += poly(wall, '#F2B45C', round(shade, 2))
        # vault rib
        (lx, ly), (rx, _) = p(-54, -34, za), p(54, -34, za)
        r = (rx - lx) / 2
        s += line(f'M{lx:.2f} {ly:.2f}A{r:.2f} {r * 1.05:.2f} 0 0 1 {rx:.2f} {ly:.2f}', '#A7672F', round(4.2 / za, 2))
        s += line(f'M{lx + 2 / za:.2f} {ly:.2f}A{r - 2 / za:.2f} {r - 1 / za:.2f} 0 0 1 {rx - 2 / za:.2f} {ly:.2f}', '#D99A52', round(.8 / za, 2), .7)
    far = depths[-1]
    d, floor = linear('li_floor', [(0, '#C98A48'), (1, '#4A2412')])
    s += d + poly([p(-56, 34, far), p(56, 34, far), p(56, 34, .8), p(-56, 34, .8)], floor)
    for X in (-36, -18, 0, 18, 36):
        s += line('M{:.2f} {:.2f}L{:.2f} {:.2f}'.format(*p(X, 34, far), *p(X, 34, .8)), '#3A1C0C', .35, .6)
    d, rug = linear('li_rug', [(0, '#C0533A'), (1, '#6E1E18')])
    s += d + poly([p(-14, 34, far), p(14, 34, far), p(14, 34, .8), p(-14, 34, .8)], rug)
    s += line('M{:.2f} {:.2f}L{:.2f} {:.2f}'.format(*p(-11, 34, far), *p(-11, 34, .8)), '#E9C46A', .5)
    s += line('M{:.2f} {:.2f}L{:.2f} {:.2f}'.format(*p(11, 34, far), *p(11, 34, .8)), '#E9C46A', .5)
    # rolling ladder on the right wall
    s += line('M84 92L73 24M94 92L79 24', '#E9B45E', 1.5)
    for k in range(9):
        t = k / 9
        s += line(f'M{73 + 11 * t + .3:.2f} {24 + 68 * t + 3:.2f}L{79 + 15 * t:.2f} {24 + 68 * t + 3:.2f}', '#E9B45E', 1)
    d, dk = linear('li_vig', [(0, '#140A05', 0), (1, '#140A05', .92)])
    return s + d + rect(0, 80, 100, 20, dk)


# ---------------------------------------------------------- filming locations
def filming_locations():  # cinema camera on a ridge at golden hour
    s = bg('fi_sky', '#3B3F72', '#F4A66A') + glow('fi_sun', 30, 56, 34, '#FFF0B8') + circ(30, 56, 9, '#FFF3CF')
    s += path('M0 62L14 50L24 57L40 44L58 60L72 48L86 58L100 50V80H0Z', '#9A5E78')
    s += path('M0 70Q18 58 36 66T70 64T100 62V85H0Z', '#633A62')
    s += path('M0 80Q30 70 56 78T100 74V100H0Z', '#24132C')
    ink = '#160C20'
    s += line('M62 56L50 86M64 56L66 87M66 56L80 84', ink, 2.2) + line('M54 76H76', ink, 1)
    s += rect(58, 52, 12, 5, ink, 1)
    s += rect(48, 34, 30, 19, ink, 3) + path('M48 38L36 32V52L48 47Z', ink) + rect(33.5, 30, 3.4, 24, ink, 1)
    for x in (55, 71):
        s += circ(x, 24, 10.5, ink) + circ(x, 24, 2.2, '#F4A66A')
        for k in range(5):
            a = k * 2 * math.pi / 5 - math.pi / 2
            s += circ(x + 6.2 * math.cos(a), 24 + 6.2 * math.sin(a), 2, '#C96F6A')
    s += rect(52, 39, 12, 8, '#3A2644', 1) + circ(72, 43, 2, '#FF5A4A') + line('M49 35.4H77', '#F4A66A', .6, .8)
    # clapperboard leaning by the tripod
    s += '<g transform="rotate(-8 22 80)">' + rect(9, 73, 26, 18, '#14101C', 1.5) + rect(9, 68, 26, 5.4, '#F6F1E8', .8)
    for x in range(12, 34, 7):
        s += poly([(x, 68), (x + 3.5, 68), (x + .5, 73.4), (x - 3, 73.4)], '#14101C')
    s += line('M12 79H32M12 84H32M22 79V89', '#F6F1E8', .6) + '</g>'
    return s


# ------------------------------------------------------------------- theaters
def theaters():  # red-and-gold opera house tiers under a chandelier
    s = bg('th_bg', '#3A0E14', '#1C0508')
    d, gold = linear('th_gold', [(0, '#F8DA8A'), (1, '#A9741F')])
    s += d
    s += ell(50, 6, 46, 16, '#6E1C24') + ell(50, 5, 34, 11, '#8E2A30') + line('M8 8Q50 30 92 8', gold, 1)
    for n, (y, half, dip) in enumerate([(28, 56, 9), (45, 58, 11), (62, 60, 13)]):
        top = f'M{50 - half} {y - 10}Q50 {y - 10 + dip * 2} {50 + half} {y - 10}'
        s += path(f'{top}V{y + 3}Q50 {y + 3 + dip * 2} {50 - half} {y + 3}Z', '#22070B')
        for i in range(11):
            t = (i + .5) / 11
            x = 50 - half + 2 * half * t
            yy = y - 10 + dip * 4 * t * (1 - t)
            s += path(f'M{x - 3.2} {yy + 12}V{yy + 5}Q{x} {yy + 1} {x + 3.2} {yy + 5}V{yy + 12}Z', '#F2A65A', .8 - n * .08)
            s += rect(x - 4.9, yy + 1, 1.5, 12, gold)
        rail = f'M{50 - half} {y + 2}Q50 {y + 2 + dip * 2} {50 + half} {y + 2}'
        s += line(rail, '#A8242E', 6) + line(f'M{50 - half} {y - 1}Q50 {y - 1 + dip * 2} {50 + half} {y - 1}', gold, 1.4)
        s += line(f'M{50 - half} {y + 5}Q50 {y + 5 + dip * 2} {50 + half} {y + 5}', gold, .7)
        for i in range(1, 16):
            t = i / 16
            s += circ(50 - half + 2 * half * t, y + 2 + dip * 4 * t * (1 - t), .9, '#F8DA8A')
    # chandelier
    s += glow('th_glow', 50, 22, 30, '#FFE4A0', .75) + line('M50 0V12', gold, .9)
    for w, y in [(7, 16), (13, 22), (8, 28)]:
        s += line(f'M{50 - w} {y - 3}Q50 {y + 5} {50 + w} {y - 3}', gold, 1.1)
        for i in range(7):
            t = i / 6
            x = 50 - w + 2 * w * t
            yy = y - 3 + 16 * t * (1 - t)
            s += circ(x, yy - 1.6, .9, '#FFF8E0') + path(f'M{x} {yy}l1 2.4l-1 1.6l-1-1.6Z', '#FFEDB8')
    s += circ(50, 33, 1.8, gold)
    # front seats
    for row, (y, r, c) in enumerate([(83, 4.6, '#8E1E28'), (91, 5.6, '#72141E'), (100, 6.6, '#560C15')]):
        x = -2 + row * 4
        while x < 106:
            s += rect(x - r, y - r, r * 2 - 1, 14, c, r * .8) + line(f'M{x - r + 2} {y - r + 2}Q{x} {y - r - .4} {x + r - 3} {y - r + 2}', '#D9545A', .7, .7)
            x += r * 2
    return s + rect(0, 96, 100, 4, '#2A0509')


# ----------------------------------------------------------------------- food
def food():  # overhead spread: pizza, ramen, sushi and tacos
    s = bg('fo_bg', '#2F6456', '#163A32')
    for y in range(8, 100, 12):
        s += line(f'M0 {y}H100', '#FFFFFF', .3, .06)

    def shadow(x, y, rx, ry):
        return ell(x + 1.6, y + 2.6, rx, ry, '#06140F', .35)

    # pizza
    s += shadow(29, 29, 26, 26) + circ(29, 29, 26, '#A9713F') + circ(29, 29, 23.4, '#E0A24C') + circ(29, 29, 20.4, '#C8402A') + circ(29, 29, 19.2, '#D9553A')
    for x, y, r in [(22, 20, 5), (36, 22, 4.4), (20, 34, 4.6), (33, 37, 5.2), (39, 31, 3.2), (29, 27, 3.6)]:
        s += ell(x, y, r, r * .86, '#FBF1D8', 1, x * 7 % 90) + circ(x - 1, y - 1, r * .4, '#FFFBEF')
    for x, y, a in [(28, 17, 30), (17, 27, -50), (27, 36, 10), (38, 27, 70), (27, 43, -20)]:
        s += ell(x, y, 3.4, 1.7, '#3F8A3E', 1, a) + line(f'M{x - 2} {y}h4', '#8CC46A', .4)
    for k in range(3):
        a = k * math.pi / 3 + .2
        s += line(f'M{29 - 23 * math.cos(a):.1f} {29 - 23 * math.sin(a):.1f}L{29 + 23 * math.cos(a):.1f} {29 + 23 * math.sin(a):.1f}', '#8A4A22', .45, .65)
    # ramen
    s += shadow(73, 36, 23, 23) + circ(73, 36, 23, '#1F2A44') + circ(73, 36, 20.6, '#F6EBD2') + circ(73, 36, 18.4, '#D99036')
    for k in range(7):
        s += line(f'M{60 + k * 1.2} {28 + k * 2.6}q6-4 12 0t12-1', '#FBE29A', 1)
    s += ell(66, 30, 6, 5, '#FFFFFF') + circ(66, 30, 2.7, '#F59A24') + ell(81, 29, 6, 5.4, '#B9684A') + line('M77 29q4-3 8 0M78 32q3-2 6 0', '#F3D2B8', .8)
    s += rect(75, 42, 9, 11, '#14301F', 1) + line('M77 45h5M77 48h5', '#2F5C3E', .5)
    for x, y in [(68, 45), (71, 48), (66, 50), (72, 40), (84, 39)]:
        s += circ(x, y, 1.4, '#6FB04A') + circ(x, y, .5, '#D9F0B8')
    s += line('M58 58L96 16M63 61L99 22', '#8A4B28', 1.8) + line('M58 58l5-5.5M63 61l5-5.4', '#C0432E', 1.9)
    # sushi board
    s += '<g transform="rotate(-9 30 72)">' + rect(8, 62, 48, 22, '#06140F', 2.5, .35) + rect(6, 59, 48, 22, '#2A2A30', 2.5)
    for i, c in enumerate(['#F2744A', '#C8324A', '#F2744A']):
        x = 10 + i * 14
        s += rect(x, 65, 11, 12, '#FBF8F0', 5) + rect(x - .4, 62.6, 11.8, 9.4, c, 4)
        s += line(f'M{x + 2} 64l3 6M{x + 6} 64l3 6', '#FFD9C4', .8, .8)
    s += '</g>'
    # tacos
    for x, y, a in [(70, 76, -12), (84, 84, 14)]:
        s += f'<g transform="rotate({a} {x} {y})">' + ell(x + 1.5, y + 7, 15, 3.4, '#06140F', .35)
        s += path(f'M{x - 14} {y + 5}A14 14 0 0 1 {x + 14} {y + 5}Z', '#E8A93E')
        for k, c in zip(range(-10, 12, 4), ['#5E9E3C', '#C8402A', '#7A3A20', '#5E9E3C', '#F6E6B0', '#C8402A']):
            s += circ(x + k, y - 6 + abs(k) * .55, 2.8, c)
        s += path(f'M{x - 14} {y + 7}A14 12.6 0 0 1 {x + 14} {y + 7}Z', '#F6C65A')
        s += ''.join(circ(x + dx, y + dy, .6, '#B9842A') for dx, dy in [(-7, 4), (-2, -1), (4, 2), (8, 5), (0, 4)]) + '</g>'
    return s + rect(0, 96, 100, 4, '#10291F')


# ---------------------------------------------------------------- restaurants
def restaurants():  # a lit bistro front with a table out on the pavement
    s = bg('re_sky', '#1E2850', '#4A4470')
    s += rect(6, 6, 88, 80, '#2E4A46')
    for x in (13, 41, 69):
        s += path(f'M{x} 26V13q9-7 18 0V26Z', '#F4C879') + line(f'M{x + 9} 9.6V26M{x} 18h18', '#2E4A46', .9)
        s += rect(x - 1.5, 26, 21, 2.2, '#E3D3B0') + ''.join(circ(x + 2 + k * 3.4, 25.4, 1.7, '#5E8A44') for k in range(5)) + circ(x + 5, 24.6, 1, '#E8604A') + circ(x + 13, 24.6, 1, '#E8604A')
    s += rect(9, 30, 82, 7, '#172C2A', 1)
    for k, x in enumerate(range(30, 72, 7)):
        s += rect(x, 32.4, 4.4, 2.2, '#E9C46A', .6)
    d, aw = linear('re_aw', [(0, '#C8392E'), (1, '#8E1F1C')])
    s += d + poly([(12, 37), (88, 37), (96, 50), (4, 50)], aw)
    for x in range(4, 96, 9):
        w = min(9.2, 96 - x)
        s += path(f'M{x} 50h{w}q-{w / 2} 7-{w} 0Z', '#A82A24')
    s += line('M20 37L14 50M35 37L32 50M50 37V50M65 37L68 50M80 37L86 50', '#F6D9C0', .5, .5)
    d, warm = linear('re_warm', [(0, '#FFE3A0'), (1, '#E8923E')])
    s += d + rect(10, 54, 50, 30, warm) + rect(66, 54, 22, 32, warm)
    s += line('M10 54H60V84H10ZM35 54V84M10 62H60M66 54H88V86H66ZM77 54V86', '#172C2A', 1.6)
    for x in (22, 48):
        s += line(f'M{x} 54v7', '#3A2410', .5) + path(f'M{x - 4} 65q4-7 8 0Z', '#7A3A1E') + glow(f're_l{x}', x, 68, 11, '#FFF6D0')
        s += rect(x - 9, 76, 18, 1.6, '#8A4B22') + line(f'M{x} 77.6V84', '#8A4B22', 1)
    s += circ(73, 70, .9, '#172C2A')
    s += glow('re_pool', 50, 90, 46, '#FFC870', .35) + rect(0, 86, 100, 14, '#2A2038')
    s += glow('re_pool2', 34, 90, 30, '#FFC870', .4)
    ink = '#140E1E'
    s += ell(34, 76, 15, 2.6, '#F6F0E4') + path('M20 77Q34 84 48 77L46 88Q34 84 22 88Z', '#E3DACB') + line('M34 80V95M26 96H42', ink, 1.6)
    s += rect(33, 67, 2, 8, '#FBF3E2') + path('M34 62q2.6 3 0 5q-2.6-2 0-5Z', '#FFB83A') + glow('re_candle', 34, 65, 9, '#FFD98A', .8)
    for x in (26, 42):
        s += path(f'M{x - 2.8} 67q0 5.6 2.8 5.6t2.8-5.6Z', '#FFFFFF', .5) + path(f'M{x - 2.4} 69.4q2.4 4 4.8 0Z', '#A8243C') + line(f'M{x} 72.6V75.6', '#F6F0E4', .6)
    for x, side in ((12, 1), (56, -1)):  # bentwood chairs facing the table
        back = x - 6 * side
        s += path(f'M{back - 4.6} 80V68Q{back - 4.6} 62 {back} 62T{back + 4.6} 68V80Z', 'none')
        s += line(f'M{back - 4} 82V69Q{back - 4} 63 {back} 63T{back + 4} 69V82', ink, 1.8)
        s += line(f'M{back - 1.4} 82V70Q{back} 67 {back + 1.4} 70V82', ink, 1)
        s += ell(x - 2 * side, 82.6, 8, 2, '#3A2A44') + line(f'M{x - 10 * side} 82.6Q{x - 2 * side} 86 {x + 6 * side} 82.6', ink, 1.6)
        s += line(f'M{x - 9 * side} 83L{x - 10 * side} 95M{x + 5 * side} 84L{x + 6 * side} 95', ink, 1.6)
    return s + rect(0, 96, 100, 4, '#1A1228')


# -------------------------------------------------------------------- brewery
def brewery():  # oak barrels in a cellar with a pint and a glass of wine
    s = bg('br_bg', '#4A2E22', '#221310')
    s += path('M4 100V42A46 40 0 0 1 96 42V100', 'none') + line('M4 90V44A46 38 0 0 1 96 44V90', '#7A4C36', 5)
    for k in range(13):
        a = math.pi * (1 + k / 12)
        s += line(f'M{50 + 43 * math.cos(a):.1f} {44 + 35 * math.sin(a):.1f}L{50 + 49 * math.cos(a):.1f} {44 + 41 * math.sin(a):.1f}', '#2E1A12', .7)
    s += glow('br_light', 50, 30, 46, '#FFC870', .35)
    d, wood = radial('br_wood', [(0, '#C98A4E'), (.75, '#9A5C2C'), (1, '#6A3A18')], .38, .34, .72)
    s += d
    for x, y in [(28, 56), (72, 56), (50, 30)]:
        s += circ(x + 1.6, y + 2.2, 21, '#0E0604', .4) + circ(x, y, 21, '#4A2812') + circ(x, y, 19, wood)
        s += line(f'M{x - 18} {y - 6}H{x + 18}M{x - 19} {y + 1}H{x + 19}M{x - 17} {y + 9}H{x + 17}M{x - 12} {y - 14}H{x + 12}', '#6A3A18', .6)
        s += f'<circle cx="{x}" cy="{y}" r="15.4" fill="none" stroke="#3A3A42" stroke-width="2.2"/>'
        s += f'<circle cx="{x}" cy="{y}" r="20" fill="none" stroke="#55555F" stroke-width="1.6"/>'
        s += circ(x, y + 8, 2, '#2E1A0C') + rect(x - .8, y + 8, 1.6, 4, '#C9A86A')
    s += rect(0, 80, 100, 20, '#2A1710') + rect(0, 80, 100, 2.4, '#8A5A36')
    # pint
    d, beer = linear('br_beer', [(0, '#FFC640'), (1, '#C8771A')])
    s += d + ell(31, 93, 15, 2.6, '#000000', .35)
    s += line('M41 70q10 0 8 9t-10 8', '#F2E8D8', 2.8, .85)
    s += path('M20 63H42L40 92Q31 95 22 92Z', '#FFF6E0', .35) + path('M21.6 67H40.4L38.8 90Q31 92 23.2 90Z', beer)
    s += line('M25.6 71V87M31 72V88', '#FFE9A8', 1.6, .6)
    for x, y, r in [(22.5, 66, 4.6), (28, 62.6, 5.6), (35, 62, 5.4), (40, 66, 4.4), (31, 66, 5)]:
        s += circ(x, y, r, '#FFF8E8')
    s += path('M22.6 68v7q1.8 2 3 0v-7Z', '#FFF8E8')
    for x, y in [(35, 80), (28, 76), (33, 86), (36, 73)]:
        s += circ(x, y, .7, '#FFF3CF', .8)
    # wine
    s += ell(72, 93, 11, 2.2, '#000000', .35)
    s += path('M61 62H83Q85 80 72 81Q59 80 61 62Z', '#FFFFFF', .22) + path('M60.8 69Q72 73 83.4 68Q83 80 72 80Q61 80 60.8 69Z', '#9A1F3C')
    s += ell(72.1, 68.8, 11.2, 1.6, '#C2456E') + line('M72 81V91M65 92H79', '#E8E0D8', 1.3) + line('M64.4 65Q63.6 73 68 77', '#FFFFFF', 1.1, .65)
    return s + rect(0, 96, 100, 4, '#180C08')


# ------------------------------------------------------------------ starbucks
def starbucks():  # pour-over coffee on a reserve bar (no brand marks)
    s = bg('co_bg', '#245247', '#0F2B25')
    for x in range(6, 100, 11):
        s += line(f'M{x} 0V72', '#06120F', .7, .35)
    d, copper = linear('co_cu', [(0, '#8A4520'), (.3, '#F0B078'), (.55, '#C4713A'), (1, '#7A3A1A')], 0, 0, 1, 0)
    s += d
    s += line('M76 0V16', '#1A1A1A', .8) + path('M66 26Q66 16 76 16T86 26Z', copper) + ell(76, 26, 10, 1.6, '#FFE9B0')
    s += path('M67 27L52 74H100L85 27Z', '#FFE4A8', .12)
    s += rect(0, 74, 100, 26, '#5A3620') + rect(0, 74, 100, 2.6, '#B98A5A') + line('M4 84h30M48 90h40M14 94h24', '#3E2412', .7)
    # chemex with its wooden collar
    s += ell(62, 85, 19, 3, '#000000', .3)
    s += path('M51 32H73L65.5 53L77 80Q78 84 73 84H51Q46 84 47 80L58.5 53Z', '#DDF2F0', .26)
    s += path('M49.4 72.6L47 80Q46 84 51 84H73Q78 84 77 80L74.6 72.6Q62 76 49.4 72.6Z', '#5A2A14')
    s += ell(62, 72.8, 12.6, 1.8, '#8A4A26')
    s += path('M53 33H71L63.4 50H60.6Z', '#E9D8B8') + ell(62, 33.4, 9, 2, '#4A2814')
    s += rect(55.4, 49.6, 13.2, 9, '#B5763E', 2) + line('M55.4 54H68.6', '#7A4A22', .8) + circ(68, 56, 1.6, '#7A4A22')
    s += line('M51.6 33.6L59 49M50.4 78L58 60', '#FFFFFF', 1, .55)
    s += line('M62 58.6v5M62 66.6v2.6', '#6A3418', .9)
    # gooseneck kettle pouring
    s += '<g transform="rotate(20 30 34)">' + path('M17 26H39L42 46Q28 50 14 46Z', copper) + ell(28, 26, 11, 2.2, '#8A4520')
    s += rect(24, 21, 8, 4, '#2A1A12', 1.6) + line('M17 30Q4 28 7 40Q9 46 16 43', '#2A1A12', 2.6)
    s += line('M40 42Q48 41 47 31Q47 25 53 24', '#C4713A', 1.9) + '</g>'
    s += line('M62.4 20.6Q63 28 62 33', '#BFE4F0', 1.1)
    # cup
    s += ell(22, 86, 15, 2.8, '#000000', .3) + ell(22, 83, 14, 2.8, '#E3D9C6')
    s += path('M13 68H31Q31 82 22 82T13 68Z', '#FBF6EC') + line('M31 70q7 0 5 5t-7 4', '#FBF6EC', 2)
    s += ell(22, 68, 9, 2.2, '#C9955E') + path('M22 69.6q-4.6-1.8-2.6-2.8q1.6-.6 2.6.6q1-1.200 2.600-.6q2 1-2.600 2.800Z', '#FBEBD0')
    s += line('M19 62q-3-4 0-8M25 63q-3-4 0-8', '#FBEBD0', 1.2, .6)
    for x, y, a in [(40, 92, 30), (46, 89, -40), (84, 90, 15), (90, 94, -20), (80, 95, 60)]:
        s += ell(x, y, 2.8, 2, '#3A1C0C', 1, a) + line(f'M{x - 1.8} {y}q1.8 1 3.6 0', '#8A5A36', .5)
    return s


# ------------------------------------------------------------------ fast food
def fast_food():  # a tall burger with fries and a drink
    s = bg('ff_bg', '#F0A93A', '#C9631E')
    for k in range(16):
        a, b = k * math.pi / 8, k * math.pi / 8 + math.pi / 16
        s += poly([(50, 48), (50 + 90 * math.cos(a), 48 + 90 * math.sin(a)), (50 + 90 * math.cos(b), 48 + 90 * math.sin(b))], '#FFD46B', .16)
    s += rect(0, 80, 100, 20, '#6A2416') + rect(0, 80, 100, 2.2, '#A84028')
    # drink
    s += line('M80 24L87 8H94', '#FBF6EC', 2.4) + path('M67 30H93L89 82H71Z', '#B02A2A') + rect(65.5, 25, 29, 6, '#FBF6EC', 1.6)
    s += path('M68.6 48H91.4L90.4 62H69.6Z', '#FBF6EC') + line('M72 34L74.6 78', '#FFFFFF', 1.6, .3)
    # fries
    for x, t, a in [(9, 34, -9), (13, 28, -5), (17, 36, -2), (21, 26, 1), (25, 32, 4), (29, 29, 8), (15, 40, -7), (24, 40, 5)]:
        s += f'<g transform="rotate({a} {x} 62)">' + rect(x, t, 3.6, 40, '#F8CE48', .8) + rect(x + 2.3, t, 1.3, 40, '#D99A22') + '</g>'
    s += path('M5 52Q19 62 34 52L30 83H9Z', '#C8322A') + path('M8.4 64Q19 70 31.6 64L31 70Q19 76 9 70Z', '#F8CE48')
    # burger
    s += ell(56, 89, 30, 3.6, '#2A0C06', .45)
    d, bun = linear('ff_bun', [(0, '#F6B958'), (1, '#C47424')])
    s += d
    s += path('M30 78H82Q83 89 72 89H40Q29 89 30 78Z', bun)
    s += rect(29, 69, 54, 10, '#5A2A16', 5) + ''.join(circ(x, y, 1, '#7E3E20') for x, y in [(36, 73), (45, 75), (58, 73), (68, 76), (76, 72), (52, 77)])
    s += path('M29 68H83L84 71L74 72L69 80L63 72L30 72Z', '#FFC93C')
    s += rect(31, 62, 50, 6.6, '#D8402E', 3) + rect(34, 63, 16, 1.6, '#F27A5A', .8) + rect(58, 63, 14, 1.6, '#F27A5A', .8)
    s += path('M27 60Q32 55 38 60T50 60T62 60T74 60T85 59Q86 66 79 65Q73 69 66 65Q59 69 52 65Q45 69 38 65Q28 68 27 60Z', '#72B23C')
    s += path('M28 59C28 40 41 34 56 34S84 40 84 59Q56 64 28 59Z', bun)
    s += path('M35 50C38 41 46 38 56 37.6', 'none') + line('M34 51Q39 40 53 38.6', '#FFE0A0', 2.2, .8)
    for x, y, a in [(46, 44, -30), (56, 41, 10), (66, 44, 35), (52, 50, 0), (72, 50, 50), (62, 52, -20), (40, 53, -50)]:
        s += ell(x, y, 1.9, 1.1, '#FFF3D0', 1, a)
    return s + rect(0, 96, 100, 4, '#3E120A')


# ------------------------------------------------------------------- festival
def festival():  # sky lanterns rising over a river at night
    s = bg('fe_sky', '#0D1234', '#3A2A66')

    def burst(x, y, r, c):
        t = glow(f'fe_b{int(x)}', x, y, r * 1.3, c, .4)
        for k in range(18):
            a = k * math.pi / 9
            t += line(f'M{x + r * .34 * math.cos(a):.2f} {y + r * .34 * math.sin(a):.2f}L{x + r * .86 * math.cos(a):.2f} {y + r * .86 * math.sin(a):.2f}', c, .7)
            t += circ(x + r * math.cos(a), y + r * math.sin(a), .75, '#FFFFFF')
        return t

    s += burst(21, 22, 15, '#FF7AA8') + burst(80, 30, 12, '#7FE6D2') + burst(66, 8, 7, '#FFD46B')
    d, paper = linear('fe_paper', [(0, '#D8502A'), (.55, '#F59A3C'), (1, '#FFE9A0')])
    s += d

    def lantern(x, y, k, n):
        return (glow(f'fe_l{n}', x, y, 13 * k, '#FFB04A', .65)
                + path(f'M{x - 5.4 * k} {y - 6 * k}Q{x - 5 * k} {y - 9.6 * k} {x} {y - 9.6 * k}T{x + 5.4 * k} {y - 6 * k}'
                       f'L{x + 3.8 * k} {y + 6 * k}H{x - 3.8 * k}Z', paper)
                + line(f'M{x} {y - 9.4 * k}V{y + 6 * k}', '#C8481F', .3 * k, .6)
                + rect(x - 3.8 * k, y + 5.6 * k, 7.6 * k, 1.2 * k, '#7A2E15', .4) + circ(x, y + 5 * k, 1.5 * k, '#FFFBE0'))

    for n, (x, y, k) in enumerate([(12, 50, .5), (90, 54, .55), (37, 14, .45), (30, 40, .9), (70, 48, 1.05), (50, 34, 1.75), (18, 62, .7), (56, 60, .6), (86, 10, .4)]):
        s += lantern(x, y, k, n)
    s += path('M0 74L8 70V66H14V70L22 68L28 72L36 66L40 62L44 66L52 72L60 68H66V63H70V68L80 72L88 66L100 72V78H0Z', '#12102A')
    for x in (10, 19, 39, 63, 68, 90):
        s += rect(x, 72, 1.2, 1.6, '#FFD46B')
    s += rect(0, 77, 100, 23, '#141034')
    for x, y, w, o in [(50, 80, 12, .85), (50, 84, 8, .6), (50, 88, 5, .45), (70, 82, 8, .6), (70, 87, 5, .4), (30, 81, 7, .55), (30, 86, 4, .35), (18, 90, 3, .3), (84, 91, 5, .25)]:
        s += rect(x - w / 2, y, w, 1.1, '#F59A3C', .5, o)
    return s


# ------------------------------------------------------------ amusement parks
def amusement_parks():  # a roller coaster train cresting its loop
    s = bg('am_sky', '#2FA7D8', '#BDE9F2')
    for x, y, k in [(8, 16, 1), (70, 10, .8), (80, 46, .6)]:
        s += circ(x, y, 4 * k, '#FFFFFF') + circ(x + 5 * k, y - 2 * k, 5.4 * k, '#FFFFFF') + circ(x + 11 * k, y, 4 * k, '#FFFFFF') + rect(x, y, 11 * k, 4 * k, '#FFFFFF')
    white = '#F6FBFF'
    track = 'M-6 80C12 80 22 70 30 54C36 40 40 16 56 14C74 13 82 30 80 46C78 62 62 68 52 60C42 50 48 34 60 34C70 34 70 46 70 54C72 72 86 80 106 70'
    for x, y in [(4, 80), (14, 77), (24, 66), (33, 47), (42, 25), (56, 15), (72, 20), (80, 40), (90, 75), (99, 73)]:
        s += line(f'M{x} {y}V90M{x} {y + 8}L{x + 6} 90', white, 1, .85)
    s += line(track, '#A82418', 4.6) + line(track, '#F0503A', 2.8) + line(track, '#FFC9B8', .5)

    def car(x, y, a, c):
        t = f'<g transform="translate({x} {y}) rotate({a})">' + rect(-6, -8, 12, 7, c, 2.6) + rect(-6, -3.4, 12, 1.4, '#2A2A36', .4, .4)
        t += circ(-3.4, -.4, 1.5, '#2A2A36') + circ(3.4, -.4, 1.5, '#2A2A36')
        for dx in (-2.8, 2.8):
            t += circ(dx, -11.4, 2.2, '#3A2418') + rect(dx - 1.8, -10, 3.6, 3.4, '#FBEBD0', 1) + line(f'M{dx - 1.4} -9L{dx - 3} -14M{dx + 1.4} -9L{dx + 3} -14', '#FBEBD0', .9)
        return t + '</g>'

    s += car(38.5, 27, -63, '#FFC93C') + car(48.5, 16.4, -24, '#FFD96A') + car(61.5, 13.6, 7, '#FFC93C')
    # tents and trees along the bottom
    s += rect(0, 84, 100, 16, '#2F6B4A')
    for x, c in [(16, '#E6486A'), (80, '#7A4AB8')]:
        s += poly([(x - 14, 82), (x, 66), (x + 14, 82)], c) + poly([(x - 5, 82), (x, 66), (x + 5, 82)], '#FBF3E2')
        s += rect(x - 11, 82, 22, 9, '#FBF3E2') + rect(x - 8, 82, 5, 9, c) + rect(x + 3, 82, 5, 9, c) + line(f'M{x} 66v-6', '#2A2A36', .7) + poly([(x, 60), (x + 7, 62), (x, 64.4)], '#FFC93C')
    for x, y, r in [(2, 88, 7), (38, 89, 7), (48, 91, 6), (60, 88, 8), (98, 89, 7)]:
        s += circ(x, y, r, '#3F8A56') + circ(x - 2, y - 2, r * .45, '#62A86A')
    return s + rect(0, 93, 100, 7, '#1C4A34')


# ---------------------------------------------------------- football stadiums
def football_stadiums():  # the ball on the spot in front of goal under floodlights
    s = bg('fb_sky', '#0E1838', '#2C4A7A')
    for x in (12, 88):
        s += glow(f'fb_f{x}', x, 11, 24, '#FFF6D0', .75) + rect(x - 1, 14, 2, 22, '#8E9AB8') + rect(x - 8, 6, 16, 9, '#C9D2E6', 1)
        s += ''.join(circ(x - 5 + i * 5, y, 1.7, '#FFFFFF') for i in range(3) for y in (8.8, 12.4))
    s += path('M0 30Q50 12 100 30V62H0Z', '#26304F') + path('M0 30Q50 12 100 30', 'none') + line('M0 30Q50 12 100 30', '#C9D2E6', 1.6)
    rnd = random.Random(19)
    for row in range(7):
        for k in range(48):
            x = k * 2.15 + rnd.uniform(-.6, .6)
            y = 34 + row * 3.9 - 10 * (1 - ((x - 50) / 52) ** 2) * (1 - row / 7)
            s += circ(x, y, .9, rnd.choice(['#E8506A', '#F5C93B', '#FFFFFF', '#5A8AD8', '#E8506A', '#3A4670']), .85)
    s += rect(0, 56, 100, 6, '#D8432F') + ''.join(rect(x, 57.6, 10, 2.6, '#FBF6EC', .6, .9) for x in range(4, 100, 16))
    d, grass = linear('fb_grass', [(0, '#2F8F48'), (1, '#1C6A34')])
    s += d + rect(0, 62, 100, 38, grass)
    for x in range(-60, 160, 24):
        s += poly([(50 + (x - 50) * .45, 62), (50 + (x - 38) * .45, 62), (50 + (x - 38) * 1.5, 100), (50 + (x - 50) * 1.5, 100)], '#FFFFFF', .08)
    s += line('M0 68H100', '#EAF6EA', .8, .9)
    for x in range(20, 81, 5):
        s += line(f'M{x} 42V66', '#FFFFFF', .25, .55)
    for y in range(44, 66, 4):
        s += line(f'M20 {y}H80', '#FFFFFF', .25, .55)
    s += line('M19 68V41H81V68', '#FFFFFF', 2.2)
    # ball
    s += ell(52, 91, 15, 3, '#06220F', .5)
    d, ball = radial('fb_ball', [(0, '#FFFFFF'), (.7, '#EDF0F6'), (1, '#AEB6C8')], .36, .32, .72)
    s += d + circ(50, 77, 15, ball)
    s += '<clipPath id="fb_clip"><circle cx="50" cy="77" r="15"/></clipPath><g clip-path="url(#fb_clip)">'

    def penta(x, y, r, rot):
        return poly([(x + r * math.cos(rot + i * 2 * math.pi / 5), y + r * math.sin(rot + i * 2 * math.pi / 5)) for i in range(5)], '#171B2A')

    s += penta(50, 77, 5.4, -math.pi / 2)
    for i in range(5):
        a = -math.pi / 2 + i * 2 * math.pi / 5
        s += line(f'M{50 + 5.4 * math.cos(a):.2f} {77 + 5.4 * math.sin(a):.2f}L{50 + 10.6 * math.cos(a):.2f} {77 + 10.6 * math.sin(a):.2f}', '#171B2A', .7)
        s += penta(50 + 14.4 * math.cos(a), 77 + 14.4 * math.sin(a), 4.8, a + math.pi)
    return s + '</g>' + rect(0, 96, 100, 4, '#10401F')


# ------------------------------------------------------------------------ zoo
def zoo():  # a giant panda eating bamboo
    s = bg('zo_bg', '#BFE3B4', '#5E9A66')
    for x, w in [(6, 3.4), (18, 2.4), (80, 3), (93, 4)]:
        s += rect(x, 0, w, 100, '#4F8A55', 1, .6) + ''.join(rect(x - .5, y, w + 1, 1.2, '#3A6E42', .5, .6) for y in range(12, 100, 20))
    for x, y, a in [(14, 14, 35), (24, 26, -30), (76, 18, -40), (90, 30, 30), (8, 44, -35), (86, 52, -20), (30, 8, 10), (70, 6, -15)]:
        s += ell(x, y, 8, 2.2, '#3F8048', .75, a)
    black, white = '#1E2024', '#FAF8F2'
    s += ell(50, 96, 40, 6, '#14301E', .45)
    s += path('M20 98C16 66 30 56 50 56S84 66 80 98Z', white) + path('M20 80C24 62 34 57 50 57S76 62 80 80C68 70 32 70 20 80Z', black)
    s += ell(22, 92, 13, 9, black, 1, -18) + ell(78, 92, 13, 9, black, 1, 18)
    for x, y in [(30, 20), (70, 20)]:
        s += circ(x, y, 10.5, black) + circ(x, y + 1, 5, '#3A3D44')
    s += path('M50 14C68 14 79 27 79 41C79 57 66 65 50 65S21 57 21 41C21 27 32 14 50 14Z', white)
    s += path('M70 22C79 32 82 50 66 60C74 50 74 34 70 22Z', '#DCD8CE', .8)
    for x, a in [(38, 38), (62, -38)]:
        s += ell(x, 39, 7.4, 10, black, 1, a) + circ(x + (1 if x < 50 else -1), 37.6, 3, '#FFFFFF') + circ(x + (1.4 if x < 50 else -1.4), 38, 2, black) + circ(x + (2 if x < 50 else -.8), 37, .8, '#FFFFFF')
    s += ell(50, 52, 11, 8.4, '#FFFFFF') + path('M45.6 47.6Q50 45.8 54.4 47.6Q53 52 50 52.4Q47 52 45.6 47.6Z', black)
    s += line('M50 52.4V55M50 55q-3 3-6 .6M50 55q3 3 6 .6', black, .9)
    s += circ(31, 51, 3.6, '#F2A0A0', .55) + circ(69, 51, 3.6, '#F2A0A0', .55)
    # bamboo held in both paws
    s += line('M28 92L74 56', '#3F7A2E', 5.4) + line('M28 92L74 56', '#7CB342', 3.6) + line('M39 83.4l2.400 2.800M55 70.8l2.400 2.800', '#3F7A2E', 1.4)
    for x, y, a in [(76, 49, -52), (82, 56, -8), (70, 47, -80)]:
        s += ell(x, y, 8, 2.4, '#6FA83A', 1, a) + line(f'M{x - 5 * math.cos(math.radians(a)):.1f} {y - 5 * math.sin(math.radians(a)):.1f}l{10 * math.cos(math.radians(a)):.1f} {10 * math.sin(math.radians(a)):.1f}', '#C5E1A5', .5)
    s += ell(36, 82, 11, 9, black, 1, -35) + ell(62, 70, 11, 9, black, 1, -35)
    s += line('M33 76l3 4M38 75l2 4M62 63l2 4M67 64l1 4', '#4A4D55', .8)
    return s + rect(0, 95, 100, 5, '#1F4A2C')


# ------------------------------------------------------------------- aquarium
def aquarium():  # whale shark and rays behind a huge viewing window
    s = bg('aq_frame', '#08182C', '#030A14')
    d, sea = linear('aq_sea', [(0, '#5FD4E8'), (.45, '#1E8AB8'), (1, '#0B3A66')])
    win = 'M6 84V36C6 14 26 5 50 5S94 14 94 36V84Z'
    s += d + path(win, sea) + f'<clipPath id="aq_clip"><path d="{win}"/></clipPath><g clip-path="url(#aq_clip)">'
    for x, w in [(16, 7), (36, 4), (58, 9), (80, 5)]:
        s += poly([(x, 0), (x + w, 0), (x + w + 18, 86), (x + 8, 86)], '#FFFFFF', .09)
    # whale shark
    d, skin = linear('aq_skin', [(0, '#22486E'), (.65, '#3A6C94'), (1, '#BFDCE8')])
    s += d
    s += path('M14 40C20 30 34 28 50 31C64 34 76 40 84 40L97 26Q95 40 89 45Q94 52 94 62L82 49C70 53 58 58 42 58C28 58 14 52 14 40Z', skin)
    s += path('M50 31L60 20Q60 29 66 36Z', '#22486E') + path('M38 56Q42 70 56 72Q48 62 50 56Z', '#2E5A82')
    s += path('M14 42C20 50 30 54 44 54Q36 60 26 55Q17 50 14 42Z', '#DCEFF5')
    s += line('M15 42Q22 46 30 45', '#10263E', .9) + circ(24, 39, 1.4, '#06121F') + line('M33 40q2 4 0 8M36 40q2 4 0 8M39 41q2 4 0 7', '#10263E', .5, .8)
    rnd = random.Random(31)
    for _ in range(46):
        x, y = rnd.uniform(26, 78), rnd.uniform(32, 47)
        s += circ(x, y, rnd.uniform(.4, .95), '#D8F0FA', .85)
    # manta
    s += path('M62 70Q72 60 78 64Q84 60 95 68Q84 68 81 73Q78 76 75 73Q72 68 62 70Z', '#0D2C4E') + line('M78 74Q80 80 86 82', '#0D2C4E', .6)
    for x, y in [(14, 18), (20, 21), (17, 25), (26, 18), (23, 26), (30, 23), (72, 18), (78, 15), (82, 21), (75, 23), (69, 25)]:
        s += ell(x, y, 2.2, 1, '#FFD46B') + poly([(x + 1.8, y), (x + 3.8, y - 1.4), (x + 3.8, y + 1.4)], '#FFD46B')
    s += path('M6 74Q18 66 28 74T52 76T76 72T94 76V86H6Z', '#0A2C48')
    for x, h, c in [(12, 16, '#E8647A'), (19, 10, '#F2A24A'), (84, 14, '#B86AD8'), (90, 9, '#E8647A')]:
        s += line(f'M{x} 80V{80 - h}M{x} {80 - h * .5}q-5-1-4-7M{x} {80 - h * .3}q5-1 4-6', c, 1.8)
    for x, y, r in [(40, 68, 1.2), (43, 63, .8), (39, 59, .5), (66, 14, 1)]:
        s += circ(x, y, r, '#E8FBFF', .8)
    s += '</g>' + f'<path d="{win}" fill="none" stroke="#2A4460" stroke-width="2.6"/>' + line('M28 9V84M72 9V84', '#2A4460', 1.2, .8)
    s += rect(0, 84, 100, 16, '#061320') + rect(10, 85.4, 80, 1.2, '#3FB8D8', .6, .7)
    for x, w, o in [(50, 70, .16), (50, 46, .14)]:
        s += ell(x, 92, w / 2, 3.4, '#3FB8D8', o)
    return s


# --------------------------------------------------------------- cruise tours
def cruise_tours():  # a liner at sunset with its reflection
    s = bg('cr_sky', '#3A4E8C', '#F8B878') + glow('cr_sun', 76, 56, 30, '#FFF3C0') + circ(76, 56, 9, '#FFF0C0')
    for x, y, w in [(6, 14, 26), (18, 19, 30), (60, 26, 28), (68, 31, 18)]:
        s += rect(x, y, w, 2.6, '#F6C8C0', 1.3, .55)
    d, sea = linear('cr_sea', [(0, '#C9787C'), (.3, '#4A5A8E'), (1, '#152448')])
    s += d + rect(0, 62, 100, 38, sea) + path('M62 62Q74 52 86 58T100 56V62Z', '#6A4A70')
    d, hull = linear('cr_hull', [(0, '#24365E'), (1, '#101A34')])
    s += d
    for x in (38, 50):
        s += poly([(x, 32), (x + 8, 32), (x + 6.6, 22), (x + 1.4, 22)], '#D8432F') + rect(x + 1, 20, 6, 3, '#1A1A28')
    s += line('M45 19Q34 12 20 15', '#F6E8E0', 3.4, .55) + line('M58 19Q50 13 40 13', '#F6E8E0', 2.4, .4)
    for x, y, w, h in [(30, 32, 38, 7), (24, 39, 52, 7), (18, 46, 66, 8)]:
        s += rect(x, y, w, h, '#FBF8F2', 2) + rect(x + 1, y + h - 1.6, w - 2, 1.6, '#C9CCD8')
        s += ''.join(rect(x + 3 + k * 4.4, y + 2, 2.6, 2.8, '#FFC85A' if k % 3 else '#4A6E9A', .6) for k in range(int((w - 5) / 4.4)))
    s += line('M34 32V27M63 32l3-6', '#FBF8F2', .8)
    s += path('M5 53H95Q92 58 88 66Q86 69 80 69H20Q12 62 5 53Z', hull)
    s += line('M6 53.6H94', '#FBF8F2', 1.4) + line('M16 65H88', '#D8432F', 2) + ''.join(circ(x, 59, 1, '#FFD98A') for x in range(18, 86, 6))
    for y, x0, w, o in [(72, 12, 76, .55), (76, 20, 56, .4), (80, 28, 44, .3), (85, 34, 28, .22)]:
        s += line(f'M{x0} {y}h{w}', '#101A34', 2.2, o + .2)
    for y, w in [(66, 20), (70, 14), (74, 18), (79, 9), (84, 12)]:
        s += rect(76 - w / 2, y, w, 1.1, '#FFE4A8', .5, .8)
    s += line('M2 72q4-2 8 0M10 86q5-2.400 10 0M58 90q5-2.400 10 0M84 78q4-2 8 0', '#BFD4F0', .8, .7)
    return s + rect(0, 94, 100, 6, '#10193A')


# ------------------------------------------------------------------ cable car
def cable_car():  # a red gondola gliding past snow peaks
    s = bg('cc_sky', '#2C6CC0', '#C4E6F8') + circ(84, 18, 6, '#FFF6D0') + glow('cc_sun', 84, 18, 18, '#FFF6D0', .7)

    def peak(x, y, half, lit, dark, snow):
        base = 90
        t = poly([(x - half, base), (x, y), (x + half, base)], lit) + poly([(x, y), (x + half, base), (x + half * .2, base)], dark)
        h = (base - y) * .34
        k = half * .34
        t += poly([(x - k, y + h), (x, y), (x + k, y + h), (x + k * .55, y + h * .78), (x + k * .2, y + h * 1.18), (x - k * .15, y + h * .8), (x - k * .55, y + h * 1.12)], snow)
        t += poly([(x, y), (x + k, y + h), (x + k * .55, y + h * .78), (x + k * .2, y + h * 1.18)], '#BFD6EC')
        return t

    s += peak(16, 48, 36, '#8FAAD0', '#7894C0', '#F4F8FF') + peak(92, 52, 30, '#8FAAD0', '#7894C0', '#F4F8FF')
    s += peak(62, 30, 46, '#5A77A6', '#43608E', '#FFFFFF')
    s += path('M0 78Q22 66 44 76T100 70V100H0Z', '#E8F1FB') + path('M30 100Q60 76 100 82V100Z', '#C9DCF0')
    for x, y, h in [(4, 92, 22), (13, 95, 17), (22, 93, 12), (76, 90, 13), (86, 94, 19), (96, 93, 24)]:
        for k in range(3):
            yy = y - h * .25 * k
            w = h * (.26 - .05 * k)
            s += poly([(x - w, yy), (x, yy - h * .5), (x + w, yy)], '#1F4A46')
    s += line('M-4 8L104 33', '#1E2430', 1.3) + line('M-4 13L104 38', '#1E2430', .6, .7)
    s += rect(42, 17, 11, 4.4, '#1E2430', 1.6) + circ(44.4, 18.6, 1.4, '#C9D2E0') + circ(50.6, 20, 1.4, '#C9D2E0')
    s += line('M47.5 21V29Q47.5 33 44 34', '#1E2430', 2)
    d, red = linear('cc_red', [(0, '#F0583E'), (1, '#B02418')])
    s += d + rect(25, 33, 40, 36, red, 9) + rect(28, 31.4, 34, 4.4, '#8E1C12', 2.2)
    d, glass = linear('cc_glass', [(0, '#1F3A5E'), (1, '#7FB4DC')], 0, 0, 1, 1)
    s += d + rect(28.5, 39, 33, 17, glass, 4)
    s += line('M39.5 39V56M50.5 39V56', '#B02418', 1.4) + line('M31 53L37 41M42 50l4-8', '#FFFFFF', 1.2, .55)
    s += rect(28.5, 59, 33, 2, '#FFD46B', .8) + rect(31, 68.4, 28, 2.6, '#6A140C', 1.2)
    return s + rect(0, 96, 100, 4, '#2A5A66')


ACTIVITIES = [paintings, library, filming_locations, theaters, food, restaurants, brewery, starbucks, fast_food,
              festival, amusement_parks, football_stadiums, zoo, aquarium, cruise_tours, cable_car]
