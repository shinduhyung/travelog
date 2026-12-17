"""Art for the Landmark Stats screen: the night panorama, the Cultural, Natural
and Activities cards, one poster per continent and the type silhouettes that
fill up as places are visited.

    python tool/explore_art/landmark_stats.py   # writes assets/explore_art/stats_*.webp
"""
import re
import sys

sys.dont_write_bytecode = True

from PIL import Image, ImageOps

import draw

CRM, SUN, NAVY, RUST, RUSTD, TEAL = '#FFF6E6', '#FFD27A', '#1D2A57', '#C9501F', '#8E2F10', '#1F6F68'


def R(x, y, w, h, f, r=0, ex=''):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}" {ex}/>'


def P(d, f, ex=''):
    return f'<path d="{d}" fill="{f}" {ex}/>'


def C(x, y, r, f, ex=''):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" {ex}/>'


def L(d, c, w=2, ex=''):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {ex}/>'


def g(x, y, s, body):
    return f'<g transform="translate({x} {y}) scale({s})">{body}</g>'


def cloud(x, y, s=1, f='#fff'):
    return g(x, y, s, P('M0 14Q0 6 9 7Q13 -2 23 2Q33 -3 37 7Q48 6 48 14Z', f))


# ── Landmarks, each drawn on a 100×100 box with the ground at y=100 ──
def colosseum():
    o = P('M6 100V34Q34 22 62 26L66 40L76 42L80 56L90 58V100Z', '#F1DDB8') + R(6, 56, 78, 4, '#D3B483') + R(6, 78, 84, 4, '#D3B483')
    for x in range(13, 84, 12):
        for y, hh in ((100, 15), (76, 14), (54, 13)):
            if not (y == 54 and x > 62):
                o += P(f'M{x} {y}v{-hh + 4}a4 4 0 0 1 8 0v{hh - 4}Z', '#8E4A2B')
    return o


def pagoda(roof='#3C4652', wall='#B5432F'):
    o = R(48, 4, 4, 16, roof)
    for i, (y, half) in enumerate([(20, 20), (42, 27), (66, 34)]):
        o += R(50 - half * .55, y + 6, half * 1.1, 18, CRM) + R(50 - half * .4, y + 10, 5, 14, wall) + R(50 + half * .4 - 5, y + 10, 5, 14, wall)
        o += P(f'M{50 - half * .5} {y}H{50 + half * .5}Q{50 + half * .8} {y + 9} {50 + half + 4} {y + 6}L{50 + half - 3} {y + 12}H{50 - half + 3}L{50 - half - 4} {y + 6}Q{50 - half * .8} {y + 9} {50 - half * .5} {y}Z', roof)
    return o + R(16, 90, 68, 10, '#C9BBA6')


def torii(c='#D4432B'):
    return P('M6 22Q50 34 94 22L90 34Q50 44 10 34Z', '#3A1D16') + R(14, 36, 72, 8, c) + R(20, 52, 60, 6, c) + R(24, 36, 9, 64, c) + R(67, 36, 9, 64, c) + R(47, 44, 6, 10, c)


def eiffel(c='#5B3A29'):
    return P('M47 4h6l3 28 7 30 17 38H66Q50 72 34 100H20L37 62l7-30Z', c) + R(38, 34, 24, 5, c) + R(31, 60, 38, 6, c) + L('M43 40L57 58M57 40L43 58', c, 1.6)


def pyramids():
    return P('M2 100L36 40L70 100Z', '#E8B766') + P('M36 40L70 100H44Z', '#C28D42') + P('M46 100L72 58L98 100Z', '#F0C57A') + P('M72 58L98 100H78Z', '#CD9A4F')


def machu():
    o = P('M42 100Q48 26 66 8Q76 24 96 100Z', '#2F6B4C') + P('M66 8Q76 24 96 100H74Q72 44 66 8Z', '#24563D') + P('M0 100Q14 52 30 46Q46 62 62 100Z', '#4E8A5A')
    for i in range(4):
        o += R(6 + i * 3, 70 + i * 8, 58 - i * 2, 5, '#E3D2AC') + R(6 + i * 3, 75 + i * 8, 58 - i * 2, 3, '#9C865F')
    return o + R(20, 58, 9, 10, '#E3D2AC') + P('M18 58L24.500 51L31 58Z', '#8E4A2B') + R(34, 61, 12, 8, '#E3D2AC')


def bridge(c='#C9432C'):
    o = L('M-4 58Q14 66 27 18Q50 92 73 18Q86 66 104 58', c, 2.400)
    for x in range(4, 100, 8):
        o += L(f'M{x} 72V{52 if x in (28, 68) else 60}', c, .8)
    for x in (24, 70):
        o += R(x, 14, 3.500, 82, c) + R(x + 6, 14, 3.500, 82, c) + R(x, 26, 9.500, 3, c) + R(x, 48, 9.500, 3, c)
    return o + R(-6, 72, 112, 7, c) + R(-6, 88, 112, 12, '#2F6F86') + L('M8 93h18M54 95h24', '#9FD3E0', 1.500)


def opera():
    o = ''
    for x, s in ((12, 1), (34, 1.25), (60, .95)):
        o += P(f'M{x} 84Q{x + 2 * s} {84 - 50 * s} {x + 28 * s} {84 - 58 * s}Q{x + 20 * s} {84 - 26 * s} {x + 32 * s} 84Z', '#FFF9EC') + P(f'M{x + 28 * s} {84 - 58 * s}Q{x + 20 * s} {84 - 26 * s} {x + 32 * s} 84H{x + 22 * s}Q{x + 14 * s} {84 - 30 * s} {x + 28 * s} {84 - 58 * s}Z', '#D9D2C2')
    return o + R(4, 84, 92, 9, '#B98A5A') + R(-6, 93, 112, 7, '#2E7C9A')


def castle():
    o = R(22, 48, 56, 52, '#C7B7A6') + R(10, 36, 18, 64, '#D8C9B6') + R(72, 36, 18, 64, '#D8C9B6') + R(40, 24, 20, 40, '#E4D6C3')
    for x, y, w in ((10, 36, 18), (72, 36, 18), (40, 24, 20)):
        o += P(f'M{x - 3} {y}L{x + w / 2} {y - 24}L{x + w + 3} {y}Z', '#3E4A6B')
    for x, y in ((17, 50), (79, 50), (48, 38), (32, 62), (62, 62)):
        o += R(x, y, 5, 9, '#5A3A2C', 2.500)
    return o + P('M42 100V82a8 8 0 0 1 16 0v18Z', '#5A3A2C')


def mountain(a='#46586E', b='#33445A'):
    return P('M-4 100L36 26L58 62L70 46L104 100Z', a) + P('M36 26L58 62L70 46L104 100H52Z', b) + P('M36 26L49 48L42 44L36 52L30 44L24 48Z', '#fff') + P('M70 46L80 62L73 59L68 65L62 57Z', '#fff')


def fuji():
    return P('M-6 100Q28 68 42 28H58Q72 68 106 100Z', '#4A5E8C') + P('M42 28H58Q62 40 67 49L60 44L55 52L49 43L42 51L38 43L33 49Q38 40 42 28Z', '#FFF9F0')


def museum():
    o = P('M8 40L50 16L92 40Z', '#EADBBD') + R(10, 40, 80, 7, '#D9C39A')
    for x in range(15, 86, 14):
        o += R(x, 49, 7, 41, '#FBF2DF') + R(x + 4, 49, 3, 41, '#D9C39A')
    return o + R(8, 90, 84, 5, '#EADBBD') + R(2, 95, 96, 5, '#D9C39A')


def church():
    o = R(30, 44, 40, 56, '#E8DCC3') + R(16, 26, 18, 74, '#D9CBAE') + R(66, 26, 18, 74, '#D9CBAE') + P('M14 26L25 4L36 26Z', '#4A6B78') + P('M64 26L75 4L86 26Z', '#4A6B78') + P('M28 44L50 26L72 44Z', '#C7B694') + C(50, 56, 8, '#3F6E9E') + C(50, 56, 3, SUN)
    for x in (21, 71):
        o += P(f'M{x} 58v-14a4 4 0 0 1 8 0v14Z', '#5A4634')
    return o + P('M42 100V82a8 8 0 0 1 16 0v18Z', '#5A4634')


def palm(x=50, s=1):
    return g(x - 50 * s, 100 - 100 * s, s, L('M50 100Q46 66 58 36', '#6B4226', 6) + ''.join(P(f'M58 36Q{a} {b} {c} {d}Q{e} {f} 58 36Z', '#1F6B45') for a, b, c, d, e, f in [(40, 14, 20, 30, 40, 28), (60, 6, 40, 8, 52, 20), (84, 10, 92, 28, 74, 26), (84, 34, 86, 54, 70, 42)]))


def pine(x, y, s=1, c='#1C4E3C'):
    return g(x, y, s, R(-1.500, -5, 3, 6, '#5A3A26') + P('M0 -34L10 -18H5L13 -4H-13L-5 -18H-10Z', c))


def falls():
    return P('M0 100V30Q20 22 38 30V100Z', '#5E5340') + P('M62 100V30Q80 20 100 30V100Z', '#6E604A') + R(38, 30, 24, 62, '#DDF3F8') + L('M45 34v52M53 36v54', '#8FCFDC', 2) + P('M0 30Q18 16 40 30Z', '#5C8F45') + P('M60 30Q82 14 100 30Z', '#4C7F3C') + ''.join(C(x, 92, r, '#fff') for x, r in ((34, 7), (44, 9), (56, 10), (66, 7))) + R(0, 94, 100, 6, '#2F8C9B')


def island():
    return R(-6, 74, 112, 26, '#1E93A8') + P('M18 76Q50 52 84 76Z', '#E9C98D') + palm(52, .62).replace('', '') + L('M6 86h18M62 90h26', '#9FE0E6', 2)


def opera_city():
    return opera()


def named(name, body):
    def scene():
        return body()
    scene.__name__ = name
    return scene


def panorama():
    o = R(0, 0, 358, 210, NAVY) + C(292, 44, 22, '#FFE3A3') + C(282, 38, 20, NAVY)
    o += ''.join(C(x, y, 1.3, '#FFE3A3') for x, y in [(30, 24), (80, 46), (140, 20), (200, 40), (250, 18), (334, 86), (20, 80)])
    o += P('M0 168Q60 112 130 160Q210 100 270 148Q320 120 358 140V210H0Z', '#35477F')
    o += g(10, 86, 1.0, pyramids()) + g(96, 52, 1.35, eiffel('#F1C27A')) + g(206, 84, 1.02, colosseum())
    return o + g(290, 100, .86, pagoda('#C9432C', '#8E2F10')) + R(0, 184, 358, 26, '#111A3A')


def card(sky, ground, body):
    return lambda: R(0, 0, 174, 108, sky) + C(146, 24, 13, SUN) + g(38, 4, 1, body()) + R(0, 102, 174, 6, ground)


def activities_body():
    """A striped big top with a Ferris wheel behind it."""
    o = C(70, 44, 34, 'none', 'stroke="#FFE3A3" stroke-width="3"')
    o += ''.join(L(f'M70 44L{x} {y}', '#FFE3A3', 1.4) + C(x, y, 5, c) for x, y, c in [
        (70, 10, '#FF9F68'), (94, 20, '#7FD1C7'), (104, 44, '#FF9F68'), (94, 68, '#7FD1C7'),
        (46, 20, '#7FD1C7'), (36, 44, '#FF9F68'), (46, 68, '#7FD1C7')])
    o += P('M20 100V70H76V100Z', CRM) + P('M14 72L48 44L82 72Z', '#E4572E')
    o += P('M48 44L37 72H29Z', CRM) + P('M48 44L67 72H59Z', CRM) + L('M48 44V34', CRM, 2) + P('M48 34l12 4-12 4Z', '#FFD27A')
    return o + ''.join(R(x, 72, 8, 28, '#E4572E') for x in (28, 60)) + P('M40 100V84q8-10 16 0v16Z', '#4B2A63')


def poster(body, sky, ground):
    return lambda: R(0, 0, 132, 104, sky) + C(100, 20, 13, SUN) + g(16, 4, 1, body()) + R(0, 98, 132, 6, ground)


CARDS = [
    named('cultural', card('#F3CFAE', '#7C3A1C', castle)),
    named('natural', card('#CDE9F0', '#21483C', falls)),
    named('activities', card('#8A5BA8', '#2E1840', activities_body)),
]

CONTINENTS = [
    named('europe', poster(colosseum, '#F2A35C', '#6E3A24')),
    named('asia', poster(lambda: fuji() + g(58, 40, .6, torii()), '#F7C6C0', '#3E5A46')),
    named('north_america', poster(bridge, '#F6C58E', '#1F4C62')),
    named('south_america', poster(machu, '#8FD0D8', '#2C5B40')),
    named('africa', poster(pyramids, '#E9775A', '#B9793B')),
    named('oceania', poster(opera, '#6FB7DE', '#215E78')),
]


def silhouette(name, body):
    def black():
        s = re.sub(r'fill="#[0-9A-Fa-f]{3,8}"', 'fill="#000"', body())
        s = re.sub(r'stroke="#[0-9A-Fa-f]{3,8}"', 'stroke="#000"', s)
        return R(0, 0, 100, 100, '#fff') + s
    return named(name, black)


SILHOUETTES = [silhouette(n, f) for n, f in [
    ('castle', castle), ('palace', pagoda), ('museum', museum), ('tower', eiffel), ('christian', church),
    ('ancient', colosseum), ('bridge', bridge), ('mountain', mountain), ('falls', falls)]]


def main():
    draw.render([named('panorama', panorama)], 1074, 630, '0 0 358 210', 1, prefix='stats_')
    draw.render(CARDS, 522, 324, '0 0 174 108', 3, prefix='stats_')
    draw.render(CONTINENTS, 396, 312, '0 0 132 104', 3, prefix='stats_')
    draw.render(SILHOUETTES, 300, 300, '0 0 100 100', 3, prefix='stats_sil_')
    # Black on white becomes a mask the app can tint.
    for scene in SILHOUETTES:
        path = f'{draw.OUT}/stats_sil_{scene.__name__}.webp'
        alpha = ImageOps.invert(Image.open(path).convert('L'))
        mask = Image.new('RGBA', alpha.size, (255, 255, 255, 0))
        mask.putalpha(alpha)
        mask.save(path, lossless=True)


if __name__ == '__main__':
    main()
