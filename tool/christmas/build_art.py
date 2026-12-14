"""Renders the Christmas art (SVG -> PNG via headless Chrome).

    python tool/christmas/build_art.py <temp dir>

Outputs: assets/christmas/*.png and the Android ic_launcher_christmas icons.
"""
import base64, math, pathlib, random, subprocess, sys
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
TMP = pathlib.Path(sys.argv[1]).resolve()
OUT = ROOT / "assets/christmas"
OUT.mkdir(exist_ok=True)
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
PLANE = "data:image/png;base64," + base64.b64encode((HERE / "plane.png").read_bytes()).decode()
PW, PH = Image.open(HERE / "plane.png").size  # 850 x 805

DEFS = """<defs>
<linearGradient id="hat" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FF6B6B"/><stop offset=".5" stop-color="#E5383B"/><stop offset="1" stop-color="#B3191F"/></linearGradient>
<linearGradient id="fur" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#DDE8F5"/></linearGradient>
<radialGradient id="pom" cx=".38" cy=".32" r=".75"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#D5E2F2"/></radialGradient>
<linearGradient id="red" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#F0525A"/><stop offset="1" stop-color="#B5172A"/></linearGradient>
<linearGradient id="tree" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#3FA37C"/><stop offset="1" stop-color="#1F7A5C"/></linearGradient>
<linearGradient id="tree2" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#9FD3CF"/><stop offset="1" stop-color="#7FBFC4"/></linearGradient>
<filter id="sh" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="8" stdDeviation="9" flood-color="#5A2A50" flood-opacity=".25"/></filter>
</defs>"""

# Hat drawn upright with the brim centred on (0,0), about 300 wide.
HAT = """<g filter="url(#sh)">
<path d="M-128,-8 C-118,-120 -50,-215 48,-218 C120,-220 178,-168 196,-92 C160,-128 128,-138 104,-132 C122,-96 130,-50 128,-8 Z" fill="url(#hat)"/>
<path d="M104,-132 C80,-128 62,-112 54,-92" stroke="#9E1219" stroke-width="7" fill="none" stroke-linecap="round" opacity=".55"/>
<rect x="-156" y="-34" width="312" height="72" rx="36" fill="url(#fur)"/>
<circle cx="200" cy="-74" r="40" fill="url(#pom)"/></g>"""


def plane_with_hat():
    # The nose points up-right; the hat sits on the nose, tilted with it.
    return (f'<image href="{PLANE}" width="{PW}" height="{PH}"/>'
            f'<g transform="translate(768,104) rotate(43) scale(.94)">{HAT}</g>')


def flake(x, y, r, color, o=1.0):
    arms = "".join(
        f'<g transform="rotate({k*60})"><path d="M0,0V{-r} M0,{-r*.62}l{r*.24},{-r*.22} M0,{-r*.62}l{-r*.24},{-r*.22}"/></g>'
        for k in range(6))
    return f'<g transform="translate({x},{y})" stroke="{color}" stroke-width="{r*.13}" stroke-linecap="round" fill="none" opacity="{o}">{arms}</g>'


def tree(x, base, h, fill="url(#tree)", snow=True, lights=True):
    w = h * .62
    s = f'<rect x="{x-h*.04}" y="{base-h*.1}" width="{h*.08}" height="{h*.14}" fill="#8A6248"/>'
    for i, (t, ww) in enumerate(((.0, 1.0), (.27, .8), (.52, .58))):
        yb, yt, hw = base - h*.08 - h*t, base - h*.08 - h*(t+.45), w/2*ww
        s += f'<path d="M{x},{yt} L{x+hw},{yb} Q{x},{yb+h*.07} {x-hw},{yb} Z" fill="{fill}"/>'
        if snow:
            s += (f'<path d="M{x},{yt} L{x+hw*.46},{yt+(yb-yt)*.46} q{-hw*.16},{h*.05} {-hw*.3},0 q{-hw*.16},{h*.06} {-hw*.32},0 '
                  f'q{-hw*.15},{h*.05} {-hw*.30},0 Z" fill="#fff" opacity=".95"/>')
        if lights and i < 2:
            for j, c in enumerate(("#FFD166", "#FF6B6B", "#FFF")):
                s += f'<circle cx="{x-hw*.5+j*hw*.5}" cy="{yb-h*.035+(j==1)*h*.02}" r="{h*.022}" fill="{c}"/>'
    if lights:
        cy = base - h*1.05
        pts = " ".join(f"{x+math.sin(math.pi*k/5)*h*(.085 if k%2==0 else .036):.1f},{cy-math.cos(math.pi*k/5)*h*(.085 if k%2==0 else .036):.1f}" for k in range(10))
        s += f'<polygon points="{pts}" fill="#FFC94A"/>'
    return s


def render(name, w, h, body, scale=1):
    f = TMP / f"{name}.html"
    f.write_text(f'<body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block">{DEFS}{body}</svg>', encoding="utf-8")
    png = TMP / f"{name}.png"
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", f"--screenshot={png}", f"--window-size={w},{h}",
                    f"--force-device-scale-factor={scale}", "--default-background-color=00000000", "--hide-scrollbars",
                    f"--user-data-dir={TMP/'chrome'}", f.as_uri()], check=True, capture_output=True)
    return Image.open(png).convert("RGBA")


# 1) Header plane (same box ratio as header_plane.png, extra room for the hat)
pad_t, pad_r = 170, 190
p = render("plane", PW + pad_r, PH + pad_t, f'<g transform="translate(0,{pad_t})">{plane_with_hat()}</g>')
p.resize((int(p.width*.5), int(p.height*.5)), Image.LANCZOS).save(OUT / "plane_santa.png")

# 2) Header landscape, 1134x520 at 1x -> same width as header_clouds.png
rnd = random.Random(7)
W, H = 1134, 520
back = '<path d="M0,300 C140,235 270,250 410,315 C560,385 700,345 830,280 C950,222 1050,232 1134,262 V520 H0 Z" fill="#DCEBFB"/>'
mid = '<path d="M0,372 C150,318 300,340 470,392 C650,446 830,372 960,338 C1040,318 1100,326 1134,338 V520 H0 Z" fill="#EEF5FD"/>'
front = '<path d="M0,438 C190,392 390,430 567,452 C760,474 960,412 1134,424 V520 H0 Z" fill="#F8F9FA"/>'
far = "".join(tree(x, b, h, "url(#tree2)", True, False) for x, b, h in
              ((300, 285, 70), (352, 300, 92), (700, 345, 74), (752, 325, 96), (1010, 250, 72)))
near = "".join(tree(x, b, h) for x, b, h in ((62, 392, 190), (170, 372, 128), (905, 372, 142), (1030, 360, 208), (1118, 366, 120)))
dots = "".join(f'<circle cx="{rnd.uniform(0,W):.0f}" cy="{rnd.uniform(0,330):.0f}" r="{rnd.uniform(1.8,4.2):.1f}" fill="#fff" opacity="{rnd.uniform(.6,1):.2f}"/>' for _ in range(46))
moon = '<circle cx="846" cy="104" r="46" fill="#FFF6DC"/><circle cx="846" cy="104" r="70" fill="#FFF6DC" opacity=".35"/>'
sky = '<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A9CDF3"/><stop offset=".55" stop-color="#D8E3FB"/><stop offset="1" stop-color="#FBE6F1"/></linearGradient>'
render("header", W, H, f'<defs>{sky}</defs><rect width="{W}" height="{H}" fill="url(#sky)"/>{moon}{back}{far}{mid}{near}{front}{dots}').convert("RGB").save(OUT / "header_winter.png", optimize=True)


# 3) App icon. 1080 canvas = adaptive icon 108dp; launchers show the middle ~66%.
def icon(fg_only, variant):
    sc = .47 if fg_only else .66
    cx, cy = 540 - PW*sc/2 - 18, 540 - PH*sc/2 + 34
    plane = f'<g transform="translate({cx},{cy}) scale({sc})">{plane_with_hat()}</g>'
    if variant == "light":
        bgc, fl = '<rect width="1080" height="1080" fill="#FFFFFF"/>', "#A8CDF0"
    else:
        bgc, fl = '<rect width="1080" height="1080" fill="url(#red)"/>', "#FFFFFF"
    k = 1 if fg_only else 1.38
    fls = "".join(flake(540+dx*k, 540+dy*k, r*k, fl, o) for dx, dy, r, o in
                  ((-205, -190, 44, .95), (-60, -262, 24, .7), (235, 110, 34, .85), (150, 235, 22, .65), (-250, 30, 20, .6), (-20, 258, 30, .8)))
    return bgc, fls + plane

RES = ROOT / "android/app/src/main/res"
for v in ("light", "red"):
    bgc, fg = icon(True, v)
    render(f"icon_{v}", 1080, 1080, bgc + fg).save(TMP / f"icon_{v}_full.png")

VARIANT = sys.argv[2] if len(sys.argv) > 2 else "light"
bgc, fg = icon(True, VARIANT)
fg_img = render("icon_fg", 1080, 1080, fg)
full = render("icon_full", 1080, 1080, bgc + fg)
for d, k in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
    n = int(108 * k)
    fg_img.resize((n, n), Image.LANCZOS).save(RES / f"drawable-{d}/ic_launcher_christmas_foreground.png")
    m = int(48 * k)  # pre-Android 8 square icon
    full.crop((190, 190, 890, 890)).resize((m, m), Image.LANCZOS).save(RES / f"mipmap-{d}/ic_launcher_christmas.png")
bg = ('<solid android:color="#FFFFFF"/>' if VARIANT == "light" else
      '<gradient android:angle="315" android:startColor="#F0525A" android:endColor="#B5172A"/>')
(RES / "drawable/ic_launcher_christmas_background.xml").write_text(
    f'<?xml version="1.0" encoding="utf-8"?>\n<shape xmlns:android="http://schemas.android.com/apk/res/android">{bg}</shape>\n')
(RES / "mipmap-anydpi-v26/ic_launcher_christmas.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
  <background android:drawable="@drawable/ic_launcher_christmas_background"/>
  <foreground android:drawable="@drawable/ic_launcher_christmas_foreground"/>
</adaptive-icon>
""")


# 4) Rudolph avatar, one per premium plan (colours match PremiumTheme).
def rudolph(c1, c2, c3):
    antler = ('<path d="M0,0 C-10,-38 -34,-62 -30,-112 M-14,-40 C-40,-46 -60,-62 -66,-92 M-30,-78 C-14,-88 -6,-100 -4,-120" '
              'fill="none" stroke="#FFE3B0" stroke-width="15" stroke-linecap="round" stroke-linejoin="round"/>')
    return f"""<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{c1}"/><stop offset=".55" stop-color="{c2}"/><stop offset="1" stop-color="{c3}"/></linearGradient>
<linearGradient id="fa" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#C58A5C"/><stop offset="1" stop-color="#A66B41"/></linearGradient>
<radialGradient id="no" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#FF9A93"/><stop offset=".4" stop-color="#F23B3B"/><stop offset="1" stop-color="#BE1522"/></radialGradient>
<radialGradient id="gl"><stop offset="0" stop-color="#FF5A4F" stop-opacity=".55"/><stop offset="1" stop-color="#FF5A4F" stop-opacity="0"/></radialGradient>
<clipPath id="c"><circle cx="240" cy="240" r="240"/></clipPath></defs>
<g clip-path="url(#c)"><rect width="480" height="480" fill="url(#bg)"/>
{flake(66,150,20,"#fff",.55)}{flake(420,170,17,"#fff",.5)}{flake(240,54,15,"#fff",.45)}
<g transform="translate(196,176)">{antler}</g><g transform="translate(284,176) scale(-1,1)">{antler}</g>
<path d="M150,480 C150,400 190,372 240,372 C290,372 330,400 330,480 Z" fill="#8F5A36"/>
<path d="M146,222 C104,196 78,206 66,226 C86,262 122,268 152,252 Z" fill="#A66B41"/><path d="M134,228 C112,216 96,218 88,228 C102,246 122,248 138,242 Z" fill="#F0BFA0"/>
<path d="M334,222 C376,196 402,206 414,226 C394,262 358,268 328,252 Z" fill="#A66B41"/><path d="M346,228 C368,216 384,218 392,228 C378,246 358,248 342,242 Z" fill="#F0BFA0"/>
<path d="M240,160 C306,160 344,206 340,264 C337,330 298,382 240,382 C182,382 143,330 140,264 C136,206 174,160 240,160 Z" fill="url(#fa)"/>
<ellipse cx="240" cy="324" rx="72" ry="56" fill="#EBCBA6"/>
<circle cx="196" cy="246" r="17" fill="#2B1B17"/><circle cx="284" cy="246" r="17" fill="#2B1B17"/><circle cx="202" cy="239" r="6" fill="#fff"/><circle cx="290" cy="239" r="6" fill="#fff"/>
<circle cx="240" cy="300" r="66" fill="url(#gl)"/><circle cx="240" cy="300" r="34" fill="url(#no)"/><ellipse cx="229" cy="288" rx="9" ry="6" fill="#fff" opacity=".75"/>
<path d="M212,348 Q240,370 268,348" fill="none" stroke="#7A4A2C" stroke-width="7" stroke-linecap="round"/>
<path d="M138,404 C190,436 290,436 342,404 L350,444 C290,474 190,474 130,444 Z" fill="{c1}" stroke="#fff" stroke-width="6"/></g>"""


for plan, colors in {"monthly": ("#10B981", "#34D399", "#7BE7BC"), "yearly": ("#00A39F", "#3DDAD7", "#9BF0EC"),
                     "lifetime": ("#6D28D9", "#A855F7", "#EC4899")}.items():
    render(f"rudolph_{plan}", 480, 480, rudolph(*colors)).resize((240, 240), Image.LANCZOS).save(OUT / f"rudolph_{plan}.png", optimize=True)
