"""World and creature art in the characters' style (docs/PARALLEL.md 3.B).

    python3 tools/world_art.py sample      writes docs/world-art/sample.png (step B0)
    python3 tools/world_art.py creatures-sample   one of each creature shape, docs/world-art/creatures-sample.png (B2)
    python3 tools/world_art.py creatures [id ...]  every creature's frames into assets/world/creatures/ (B2)
    python3 tools/world_art.py river-sample        a sample of the bridge and ford (docs/world-art/river-sample.png)
    python3 tools/world_art.py town-ground         paving, street and plank tiles into assets/world/, then docs/world-art/town-ground-sample.png
    python3 tools/world_art.py first-town [kind ...]  the first town buildings redrawn (DECISIONS 56), then docs/world-art/first-town-sample.png
    python3 tools/world_art.py ground-edges        soft edge overlays into assets/world/edges/, then docs/world-art/ground-edges-sample.png
    python3 tools/world_art.py river-pieces        every bridge and ford look into assets/world/props/, then the sample
    python3 tools/world_art.py props-extra [kind ...]   the Gear art line's props (tools/world_props.py) merged into props/
    python3 tools/world_art.py trees-props every tree (assets/world/<kind>_<v>.png, trees.json) and town prop (assets/world/props/)
    python3 tools/world_art.py skins       every region skin in its own colour into assets/world/creatures/<template>@<landmass>/
    python3 tools/world_art.py creatures-index    only assets/world/creatures/index.json, from the frames on disk
    python3 tools/world_art.py tiles       every tile, 64 by 64, into assets/world/, docs/world-art/tiles.png and TILES.md (B1 v2)
    python3 tools/world_art.py tiles-v1    the first, 32-pixel tile set (kept for comparison)

Step B0 only: one sheet for the owner to judge. Nothing here is used by the
game yet.

The art line is the gear line's (docs/GEAR_ART.md 3 and 4): light from the
upper left, every colour from a seven-tone material, the 4 by 4 dither of
tools/gear_sample.py. Props and creatures are forms drawn with that file's
`render`, so they get the same lighting and the same outline in the darkest
tone of their own material. Soft ground (grass, dirt, sand, water) has no
outlines: it is a height field lit by the same light and snapped to the same
tones with the same dither, so it reads as ground and not as objects.

Every tile repeats seamlessly: forms wrap round the tile's edges, and the
textures repeat every 32 pixels.

Sizes: a tile is 32 by 32. A creature frame is 56 wide, the same as a
character frame, and bottom-anchored the same way (feet on row 72 of an
80-high frame, i.e. 7 rows above the bottom), so the view can place both with
one rule. Low beasts (wolf, spider) use 56 by 56; a biped (skeleton) uses the
character's 56 by 80. Trees are props over their tile: 48 by 64.

The world materials are added to the library's table at run time, under names
starting with "w_"; tools/gear_sample.py itself is not changed.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import gear_sample as g                                   # noqa: E402
from gear_sample import ramp, ell, tube, bar, path, cut, Part   # noqa: E402
from PIL import Image, ImageChops, ImageDraw              # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "docs", "world-art")
T = 32                     # a tile
SCALE = 3                  # how large the sheet shows a pixel
BAYER = g.BAYER
LIGHT = g.LIGHT

# name: (seven tones dark to light, shine, dither strength, texture). Muted and
# earthy (docs/ART.md 3.1 rule 2): strong colour is kept for gear and magic.
WMAT = {
    "w_grass":  (ramp("0c160e", "142417", "1d331f", "284427", "345530", "47683a", "5e7e46"), 0.0, 0.9, None),
    "w_tuft":   (ramp("0c160e", "142417", "1d331f", "2c4a29", "3e6234", "557a3e", "70924c"), 0.0, 0.6, None),
    "w_flower": (ramp("3a2e3c", "5a4660", "7a6284", "9a80a6", "b8a0c2", "d2c0d8", "ece0f0"), 0.0, 0.0, None),
    "w_bloom":  (ramp("4a3a14", "6a5420", "8c7030", "ae8c40", "c8a852", "dcc272", "ecdc9c"), 0.0, 0.0, None),
    "w_dirt":   (ramp("140e0a", "221812", "33251a", "453223", "59422e", "6e543a", "866a4a"), 0.0, 0.9, None),
    "w_sand":   (ramp("3a3022", "52452f", "6c5c40", "857254", "9c8866", "b29e7a", "c8b692"), 0.0, 0.8, None),
    "w_pebble": (ramp("16161a", "26262a", "38383c", "4c4b4e", "636164", "7c797a", "989494"), 0.4, 0.5, None),
    "w_shell":  (ramp("4a4038", "6a5e52", "8a7e70", "a89c8c", "c4b8a8", "dcd2c4", "f0eae0"), 0.3, 0.3, None),
    "w_cobble": (ramp("141518", "202226", "2e3136", "3e424a", "51565e", "676c74", "80868e"), 0.35, 0.8, None),
    "w_cobble2": (ramp("16140f", "24211b", "34302a", "46403a", "5a534a", "6f685e", "888076"), 0.35, 0.8, None),
    "w_mortar": (ramp("0a0908", "121010", "1a1816", "24211e", "2e2a26", "38332e", "433d36"), 0.0, 0.6, None),
    "w_moss":   (ramp("0c160c", "142212", "1c3018", "263f1e", "324e24", "40602c", "507236"), 0.0, 0.8, None),
    "w_stone":  (ramp("121110", "1e1c1a", "2c2926", "3c3834", "4e4944", "625c56", "79726a"), 0.35, 0.8, None),
    "w_water":  (ramp("08141c", "0c1e2a", "122a38", "193848", "22485a", "305c70", "4a7a8c"), 0.0, 0.6, None),
    "w_foam":   (ramp("2a4a58", "3a5e6e", "4e7484", "668c9a", "82a4b0", "a2bec6", "c6dade"), 0.0, 0.0, None),
    "w_leaf":   (ramp("08120c", "0e1e12", "152b17", "1d3a1d", "284b24", "355e2c", "487436"), 0.0, 1.0, None),
    "w_pine":   (ramp("06100e", "0b1a16", "11261f", "183429", "204234", "2b5240", "3a6650"), 0.0, 1.0, None),
    "w_bark":   (ramp("0e0a08", "1a130e", "281e16", "382a1e", "4a3828", "5e4834", "765c44"), 0.1, 0.9, None),
    "w_wolf":   (ramp("121214", "202024", "323234", "47464a", "5f5d5e", "7a7774", "97938c"), 0.05, 0.3, None),
    "w_wolfpale": (ramp("2e2c2a", "4a4744", "68645e", "88837a", "a69f94", "c2bbae", "dcd6ca"), 0.05, 0.3, None),
    "w_spider": (ramp("120c0a", "1e1410", "2c1e16", "3c2a1e", "4e3828", "644a34", "7c5e42"), 0.3, 0.6, None),
    "w_spiderfar": (ramp("0a0606", "120c0a", "1c140e", "261a12", "322218", "402c1e", "503826"), 0.2, 0.6, None),
    "w_spidermark": (ramp("3a2c18", "5a4422", "7a5e30", "967640", "ae8e52", "c4a668", "d8be86"), 0.2, 0.4, None),
}
g.MAT.update(WMAT)
g.MAT["_white"] = ([(240, 240, 236)] * 7, 0, 0, None)


# --- helpers -----------------------------------------------------------------

def quant(mat, s, px, py):
    """A shade 0..1 to one of the material's seven tones, with the library's dither."""
    tones, _, dstr, _ = g.MAT[mat]
    f = max(0.0, min(0.999, s)) * (len(tones) - 1)
    k = int(f)
    if f - k > 0.5 + ((BAYER[py % 4][px % 4] + 0.5) / 16.0 - 0.5) * dstr:
        k += 1
    return tones[min(k, len(tones) - 1)]


def lit(dhx, dhy, shine=0.0, k=2.2):
    """The library's lighting for a surface of slope (dhx, dhy)."""
    nx, ny = -dhx * k, -dhy * k
    ln = math.sqrt(nx * nx + ny * ny + 1.0)
    d = max(0.0, (nx * LIGHT[0] + ny * LIGHT[1] + LIGHT[2]) / ln)
    return 0.16 + 0.70 * d + shine * 0.55 * d ** 9


def wd(a, c):
    """The shortest way from c to a round a tile's repeat."""
    return ((a - c + T / 2) % T) - T / 2


def wsin(x, y, a, b, ph=0.0):
    """A wave that repeats every tile: a and b whole numbers of waves across it."""
    return math.sin(2 * math.pi * (a * x + b * y) / T + ph)


def toroid(form, cx, cy, off):
    """A library form made to wrap round the tile, on a canvas `off` pixels larger each side."""
    def f(x, y):
        return form(cx + wd(x - off, cx), cy + wd(y - off, cy))
    return f


def render_at(part, w, h, seed=1):
    """The library's render on a canvas of another size."""
    ow, oh = g.W, g.H
    g.W, g.H = w, h
    try:
        return g.render(part, seed)
    finally:
        g.W, g.H = ow, oh


def render_tile(part, off=4, seed=1):
    """Render a wrapping tile on a larger canvas and keep the middle: no outline at the tile's edge."""
    im = render_at(part, T + 2 * off, T + 2 * off, seed)
    return im.crop((off, off, off + T, off + T))


def flat(hm=0.2):
    return lambda x, y: hm


def bumps(rnd, n, rmin, rmax, amp):
    """Wrapping soft bumps, as (x, y, r, a)."""
    return [(rnd.uniform(0, T), rnd.uniform(0, T), rnd.uniform(rmin, rmax), rnd.uniform(-amp, amp)) for _ in range(n)]


def bump_h(bs, x, y):
    h = 0.0
    for (bx, by, r, a) in bs:
        d2 = (wd(x, bx) ** 2 + wd(y, by) ** 2) / (r * r)
        if d2 < 1:
            h += a * (1 - d2) ** 2
    return h


def field(hfn, mfn, texfn=None):
    """Soft ground: a height field lit and snapped to tones, no outlines."""
    im = Image.new("RGBA", (T, T))
    e = 0.5
    for py in range(T):
        for px in range(T):
            x, y = px + 0.5, py + 0.5
            h = hfn(x, y)
            dhx = (hfn(x + e, y) - hfn(x - e, y)) / (2 * e)
            dhy = (hfn(x, y + e) - hfn(x, y - e)) / (2 * e)
            mat = mfn(x, y, h)
            s = lit(dhx, dhy, g.MAT[mat][1])
            if texfn:
                s += texfn(px, py)
            im.putpixel((px, py), quant(mat, s, px, py) + (255,))
    return im


def put(im, x, y, mat, tone):
    im.putpixel((int(x) % T, int(y) % T), g.MAT[mat][0][tone] + (255,))


def tuft(im, x, y, rnd, mat="w_tuft"):
    """A small clump of blades, lit on the left; its shadow falls to the lower right."""
    n = rnd.choice((2, 3, 3))
    for i in range(n):
        bx = x + i - n // 2
        hgt = rnd.choice((2, 3, 3, 4)) - abs(i - n // 2)
        for k in range(max(1, hgt)):
            put(im, bx + (1 if (k == hgt - 1 and i == n - 1) else 0), y - k, mat, 5 if i == 0 else 4)
        put(im, bx + 1, y + 1, "w_grass", 1)


# --- ground ------------------------------------------------------------------

def grass(v):
    rnd = random.Random(100 + v)
    bs = bumps(rnd, 9, 4, 9, 0.5)
    ph = 1.3          # the same for every variation, so they meet without a seam

    def h(x, y):
        return bump_h(bs, x, y) + 0.08 * wsin(x, y, 2, 1, ph) + 0.06 * wsin(x, y, -1, 3, ph * 2)
    im = field(h, lambda x, y, hh: "w_grass", lambda px, py: 0.06 * wsin(px, py, 5, 2, ph) * wsin(px, py, 1, 4))
    for _ in range(rnd.randint(5, 8)):
        tuft(im, rnd.randrange(T), rnd.randrange(T), rnd)
    if v == 3:     # a few flowers on one variation in four
        for _ in range(3):
            x, y = rnd.randrange(T), rnd.randrange(T)
            mat = rnd.choice(("w_flower", "w_bloom"))
            for dx, dy, t in ((0, 0, 5), (1, 0, 3), (0, 1, 3), (-1, 0, 4), (0, -1, 6)):
                put(im, x + dx, y + dy, mat, t)
            put(im, x + 1, y + 1, "w_grass", 1)
    return im


def pebble(im, x, y, rnd, mat="w_pebble"):
    w = rnd.choice((1, 2, 2, 3))
    for dx in range(w):
        put(im, x + dx, y, mat, 4 if dx == 0 else 3)
        put(im, x + dx, y + 1, mat, 2)
    put(im, x, y, mat, 5)
    put(im, x + w, y + 1, "w_dirt", 1)


def dirt(v):
    rnd = random.Random(200 + v)
    bs = bumps(rnd, 14, 2.5, 6, 0.7)

    def h(x, y):
        return bump_h(bs, x, y) + 0.05 * wsin(x, y, 3, 1)
    im = field(h, lambda x, y, hh: "w_dirt", lambda px, py: rnd.uniform(-0.05, 0.05))
    for _ in range(rnd.randint(3, 6)):
        pebble(im, rnd.randrange(T), rnd.randrange(T), rnd)
    if v == 2:     # a rut
        for x in range(T):
            y = 20 + int(2.5 * math.sin(2 * math.pi * x / T + 0.7))
            put(im, x, y, "w_dirt", 1)
            put(im, x, y + 1, "w_dirt", 4)
    if v == 3:     # a stray tuft or two
        for _ in range(2):
            tuft(im, rnd.randrange(T), rnd.randrange(T), rnd)
    return im


def sand(v):
    rnd = random.Random(300 + v)
    bs = bumps(rnd, 6, 6, 11, 0.35)
    ph = 0.7          # the same for every variation, so the ripples run on from tile to tile

    def h(x, y):    # wind ripples running across, softened by low dunes
        return bump_h(bs, x, y) + 0.10 * wsin(x, y, 1, 4, ph) + 0.04 * wsin(x, y, 3, 7, ph)
    im = field(h, lambda x, y, hh: "w_sand", lambda px, py: rnd.uniform(-0.03, 0.03))
    for _ in range(rnd.randint(1, 3)):
        pebble(im, rnd.randrange(T), rnd.randrange(T), rnd)
    if v == 1:
        x, y = rnd.randrange(T), rnd.randrange(T)
        for dx, dy, t in ((0, 0, 5), (1, 0, 4), (2, 0, 3), (0, 1, 3), (1, 1, 2), (1, -1, 6)):
            put(im, x + dx, y + dy, "w_shell", t)
    return im


def cobbles(v):
    """Rounded stones set in dark earth: forms drawn by the library's render."""
    rnd = random.Random(400 + v)
    off = 4
    p = Part()
    p.add("mortar", "w_mortar", flat(0.1))
    n = 4
    for row in range(n):
        for col in range(n):
            cx = (col + 0.5) * T / n + (row % 2) * T / (2 * n) + rnd.uniform(-0.8, 0.8)
            cy = (row + 0.5) * T / n + rnd.uniform(-0.6, 0.6)
            rx, ry = rnd.uniform(3.3, 3.9), rnd.uniform(2.9, 3.5)
            mat = "w_cobble2" if rnd.random() < (0.35 if v != 1 else 0.6) else "w_cobble"
            if v == 2 and rnd.random() < 0.2:      # a few stones missing: earth shows
                continue
            p.add("stone", mat, toroid(ell(cx, cy, rx, ry, 0.9), cx, cy, off))
    im = render_tile(p, off)
    if v == 3:     # moss in the joints
        for _ in range(9):
            x, y = rnd.randrange(T), rnd.randrange(T)
            if im.getpixel((x, y))[:3] in [c for c in g.MAT["w_mortar"][0]] or rnd.random() < 0.3:
                put(im, x, y, "w_moss", rnd.choice((3, 4, 5)))
    return im


# --- wall and water -----------------------------------------------------------

def block(x0, y0, x1, y1, hm=0.8, r=1.6):
    """A dressed stone: a rectangle with rounded edges, its face slightly domed."""
    def f(x, y):
        if x < x0 or x > x1 or y < y0 or y > y1:
            return -1
        e = min(x - x0, x1 - x, y - y0, y1 - y)
        return hm * (0.55 + 0.45 * min(1.0, e / r))
    return f


def wall(v=0):
    """Three courses of dressed stone, the joints staggered; it repeats both ways."""
    rnd = random.Random(500 + v)
    off = 4
    p = Part()
    p.add("mortar", "w_mortar", flat(0.1))
    course = T / 3.0
    for row in range(3):
        y0 = row * course + 0.6
        shift = (row % 2) * 8 + rnd.uniform(-1, 1)
        x = shift - 16
        while x < T + 16:
            w = rnd.choice((10, 12, 14))
            bx0, bx1 = x + 0.6, x + w - 0.6
            cx, cy = (bx0 + bx1) / 2, y0 + course / 2 - 0.6
            mat = "w_stone" if rnd.random() < 0.8 else "w_cobble2"
            p.add("block", mat, toroid(block(bx0, y0, bx1, y0 + course - 1.2), cx, cy, off))
            x += w
    return render_tile(p, off)


def water(frame, v=0):
    """Slow swell and two sets of ripples; the second frame is half a wave on."""
    ph = math.pi * frame

    def h(x, y):
        return (0.09 * wsin(x, y, 1, 2, ph) + 0.07 * wsin(x, y, -2, 3, ph * 0.5 + 1.0)
                + 0.04 * wsin(x, y, 3, 5, -ph))
    im = field(h, lambda x, y, hh: "w_water", lambda px, py: -0.06)
    rnd = random.Random(7 + v)
    for i in range(3):     # glints on the crests, moved along each frame
        x, y = rnd.randrange(T), rnd.randrange(T)
        x += frame * 3
        n = rnd.choice((2, 3, 4))
        for dx in range(n):
            put(im, x + dx, y, "w_foam", 4 if 0 < dx < n - 1 else 2)
    return im


# --- props: trees -------------------------------------------------------------

def tree():
    """A broad leafy tree, its trunk on the tile: 48 by 64."""
    w, h = 48, 64
    cx, base = w / 2, h - 5
    p = Part()
    p.add("root", "w_bark", ell(cx, base - 1, 5.5, 2.2, 0.6))
    p.add("trunk", "w_bark", tube(cx, cx + 0.5, base - 22, base, 3.0, 4.0, 1.3))
    p.add("branch", "w_bark", bar(cx + 1, base - 16, cx + 8, base - 26, 1.6, 1.2, 0.5))
    lobes = [(-10, -30, 9, 8), (10, -31, 9, 8), (0, -27, 11, 8), (-7, -40, 9, 8.5), (8, -41, 9, 8.5),
             (0, -48, 9, 7.5), (-14, -37, 6, 6), (15, -36, 6, 6)]
    for (dx, dy, rx, ry) in lobes:
        p.add("leaves", "w_leaf", ell(cx + dx, base + dy, rx, ry, 1.0))
    im = render_at(p, w, h, seed=3)
    return im


def cone(cx, y0, y1, w, hm=1.0):
    """A pine's tier: narrow at the top, a ragged skirt at the bottom."""
    def f(x, y):
        if y < y0 or y > y1:
            return -1
        t = (y - y0) / (y1 - y0)
        ww = w * t ** 0.85 * (1 - 0.12 * abs(math.sin((x - cx) * 1.4))) if t > 0.86 else w * t ** 0.85
        d = abs(x - cx) / max(ww, 0.01)
        return hm * (1 - 0.7 * d * d) if d < 1 else -1
    return f


def pine():
    w, h = 48, 64
    cx, base = w / 2, h - 5
    p = Part()
    p.add("trunk", "w_bark", tube(cx, cx, base - 14, base, 2.2, 2.8, 1.2))
    tiers = [(base - 34, base - 6, 13.5), (base - 43, base - 17, 11.0), (base - 51, base - 28, 8.5), (base - 58, base - 39, 5.5)]
    for (y0, y1, ww) in tiers:
        p.add("tier", "w_pine", cone(cx, y0, y1, ww))
    return render_at(p, w, h, seed=4)


# --- creatures ----------------------------------------------------------------

def eye(p, x, y, big=False):
    """A plain dark eye with a glint, as the characters have."""
    dark = ("hair_brown", 0)
    for dx in range(2):
        for dy in range(3 if big else 2):
            p.px(x + dx, y + dy, *dark)
    p.px(x, y, "_white", 0)


CW, CH = 56, 56
G = 48.6            # the ground line in a 56-high frame: feet end on row 48, as a character's on row 72 of 80


def wolf(facing):
    p = Part()
    cx = CW / 2.0
    pale = lambda x, y, h: None
    if facing == "right":
        cx -= 2
        belly = lambda x, y, h: "w_wolfpale" if y > G - 13.2 else None
        p.add("tail", "w_wolf", path([(cx - 11, G - 19), (cx - 16, G - 17), (cx - 19.5, G - 12)], 2.6, 1.0, 0.55))
        p.add("legfb", "w_wolf", tube(cx - 7.5, cx - 8.5, G - 14, G - 1, 2.2, 1.6, 1.0))
        p.add("legff", "w_wolf", tube(cx + 7.5, cx + 8, G - 14, G - 1, 2.0, 1.5, 1.0))
        p.add("body", "w_wolf", ell(cx - 1.5, G - 16, 12.0, 6.6, 1.3), belly)
        p.add("chest", "w_wolf", ell(cx + 7.5, G - 18, 5.8, 7.2, 1.3), lambda x, y, h: "w_wolfpale" if x > cx + 9.5 and y > G - 19 else None)
        p.add("leghb", "w_wolf", tube(cx - 10, cx - 10.5, G - 15, G - 1, 2.8, 1.7, 1.2))
        p.add("leghf", "w_wolf", tube(cx + 9.5, cx + 10, G - 13, G - 1, 2.3, 1.7, 1.2))
        for x in (cx - 10.5, cx + 10.2):
            p.add("paw", "w_wolf", ell(x + 1.0, G - 1.0, 2.6, 1.5, 1.2))
        p.add("earb", "w_wolf", bar(cx + 11, G - 27, cx + 9.5, G - 33.5, 2.0, 1.5, 0.85))
        p.add("head", "w_wolf", ell(cx + 13, G - 24, 5.6, 5.0, 1.4))
        p.add("snout", "w_wolf", ell(cx + 18.3, G - 22.2, 4.2, 2.6, 1.3), lambda x, y, h: "w_wolfpale" if y > G - 21.6 else None)
        p.add("ear", "w_wolf", bar(cx + 13.5, G - 27, cx + 13, G - 34, 2.0, 1.5, 0.85))
        p.px(cx + 22, G - 23, "hair_brown", 0)
        p.px(cx + 21, G - 23, "hair_brown", 0)
        eye(p, int(cx + 14), int(G - 26))
        return p
    if facing == "down":
        p.add("tail", "w_wolf", path([(cx + 5, G - 12), (cx + 10, G - 9), (cx + 12.5, G - 4)], 2.4, 1.0, 0.55),
              lambda x, y, h: "w_wolfpale" if y > G - 6 else None)
        p.add("back", "w_wolf", ell(cx, G - 17, 8.6, 8.0, 1.2))
        for sign in (-1, 1):
            p.add("hind", "w_wolf", tube(cx + sign * 7.0, cx + sign * 7.4, G - 13, G - 3, 2.4, 1.8, 1.0))
        p.add("chest", "w_wolfpale", ell(cx, G - 13, 5.8, 5.6, 1.3))
        for sign in (-1, 1):
            p.add("leg", "w_wolf", tube(cx + sign * 3.6, cx + sign * 3.8, G - 12, G - 1, 2.3, 1.8, 1.2))
            p.add("paw", "w_wolf", ell(cx + sign * 3.8, G - 1.0, 2.4, 1.5, 1.2))
        for sign in (-1, 1):
            p.add("ear", "w_wolf", bar(cx + sign * 3.8, G - 24, cx + sign * 6.2, G - 31.5, 2.2, 1.5, 0.85))
        p.add("head", "w_wolf", ell(cx, G - 21.5, 6.6, 5.8, 1.4))
        p.add("snout", "w_wolfpale", ell(cx, G - 17.6, 3.4, 2.8, 1.5))
        p.px(cx - 1, G - 19, "hair_brown", 0)
        p.px(cx, G - 19, "hair_brown", 0)
        eye(p, int(cx - 4), int(G - 23))
        eye(p, int(cx + 2), int(G - 23))
        return p
    # up: walking away; the head beyond the back, the tail hanging over the rump
    p.add("head", "w_wolf", ell(cx, G - 27, 6.0, 5.2, 1.4))
    for sign in (-1, 1):
        p.add("ear", "w_wolf", bar(cx + sign * 3.8, G - 29, cx + sign * 6.0, G - 36, 2.2, 1.5, 0.85))
        p.add("fore", "w_wolf", tube(cx + sign * 4.8, cx + sign * 5.0, G - 16, G - 5, 2.0, 1.6, 0.9))
    p.add("back", "w_wolf", ell(cx, G - 17, 8.4, 9.4, 1.3))
    for sign in (-1, 1):
        p.add("hind", "w_wolf", tube(cx + sign * 5.0, cx + sign * 5.4, G - 12, G - 1, 2.8, 1.8, 1.2))
        p.add("paw", "w_wolf", ell(cx + sign * 5.4, G - 1.0, 2.4, 1.4, 1.2))
    p.add("tail", "w_wolf", path([(cx, G - 15), (cx + 0.8, G - 9), (cx + 2.5, G - 4)], 2.6, 1.2, 0.5),
          lambda x, y, h: "w_wolfpale" if y > G - 6 else None)
    return p


def skeleton_part(facing):
    """A walking skeleton on the characters' tall body: the same height and joints."""
    s = g.pose("tall", facing, None)
    p = Part()
    cx, hy, r = s["cx"], s["head"], s["hr"] - 0.4
    if facing == "right":
        p.add("spine", "bone", bar(cx - 1.2, s["neck"], cx - 0.8, s["hip"], 1.0, 1.0))
        for (name, kx, ky, fx, fy) in s["side_legs"]:
            hx = cx - 0.3
            p.add("thigh", "bone", bar(hx, s["hip"] - 1, kx, ky, 1.2, 1.0))
            p.add("shin", "bone", bar(kx, ky, fx, fy - 0.8, 1.1, 1.0))
            p.add("foot", "bone", ell(fx + 1.6, fy - 0.4, 2.6, 1.2, 1.1))
        p.add("pelvis", "bone", ell(cx - 0.2, s["hip"] - 1.5, 3.4, 2.6, 1.2))
        ribs = ell(cx + 0.4, s["sh"] + 5.5, 4.4, 6.8, 1.2)
        for yy in (s["sh"] + 3.2, s["sh"] + 6.4, s["sh"] + 9.4):
            ribs = cut(ribs, ell(cx + 0.2, yy, 2.8, 0.7))
        p.add("ribs", "bone", ribs)
        ex, ey = s["elbow"]
        hx, hy2 = s["main"]
        p.add("upper", "bone", bar(cx + 0.2, s["sh"] + 1, ex, ey, 1.1, 1.1))
        p.add("fore", "bone", bar(ex, ey, hx, hy2, 1.0, 1.1))
        p.add("hand", "bone", ell(hx, hy2 + 0.5, 1.6, 1.6, 1.2))
        p.add("skull", "bone", ell(cx + 0.6, hy, r * 0.96, r, 1.4))
        p.add("jaw", "bone", ell(cx + 2.8, hy + r * 0.72, r * 0.46, r * 0.34, 1.3))
        eye(p, int(cx + r * 0.36), int(hy - 0.5), big=True)
        p.px(int(cx + r * 0.8), int(hy + r * 0.4), "hair_brown", 0)
        return p
    sign_up = facing == "up"
    for (name, lx, fy) in s["legs"]:
        p.add("leg", "bone", bar(lx, s["hip"] - 1, lx, fy - 1.2, 1.15, 1.0))
        p.add("foot", "bone", ell(lx, fy - 0.6, 2.2, 1.3, 1.1))
    p.add("spine", "bone", bar(cx, s["neck"], cx, s["hip"], 1.0, 1.0))
    p.add("pelvis", "bone", ell(cx, s["hip"] - 1.6, 4.8, 2.6, 1.2))
    ribs = ell(cx, s["sh"] + 5.5, s["sh_w"] - 1.6, 7.0, 1.2)
    for yy in (s["sh"] + 3.0, s["sh"] + 6.2, s["sh"] + 9.3):
        for sg in (-1, 1):
            ribs = cut(ribs, ell(cx + sg * 3.3, yy, 2.4, 0.7))
    p.add("ribs", "bone", ribs)
    if sign_up:
        for sg in (-1, 1):
            p.add("blade", "bone", ell(cx + sg * 3.4, s["sh"] + 2.4, 2.6, 2.2, 1.3))
    for (name, ax, hx, hy2) in s["arms"]:     # a skeleton is narrow: the arms hang closer than an armoured body's
        ax, hx = cx + (ax - cx) * 0.78, cx + (hx - cx) * 0.8
        p.add("arm", "bone", bar(ax, s["sh"] + 1.2, hx, hy2 - 1, 1.1, 1.1))
        p.add("hand", "bone", ell(hx, hy2, 1.7, 1.7, 1.2))
    p.add("collar", "bone", ell(cx, s["sh"] + 0.2, s["sh_w"] - 0.4, 1.2, 1.3))
    p.add("skull", "bone", ell(cx, hy, r, r, 1.4))
    if not sign_up:
        p.add("jaw", "bone", ell(cx, hy + r * 0.78, r * 0.55, r * 0.36, 1.3))
        eye(p, int(cx - r * 0.5), int(hy - 1), big=True)
        eye(p, int(cx + r * 0.22), int(hy - 1), big=True)
        p.px(int(cx), int(hy + r * 0.38), "hair_brown", 0)
    return p


def spider(facing):
    p = Part()
    cx = CW / 2.0
    mark = lambda ax, ay: (lambda x, y, h: "w_spidermark"
                           if (abs(abs(x - ax) - (y - ay) * 0.7) < 0.8 and y > ay) or (abs(x - ax) < 0.8 and y < ay + 0.5) else None)
    if facing == "right":
        cx -= 2
        hx, hy = cx + 7, G - 9
        legs = [(-3.0, -7, -15), (-1.0, -1, -6), (1.0, 6, 9), (3.0, 12, 19)]
        for (dx, kx, fx) in legs:     # far legs, darker and a little higher
            p.add("legf", "w_spiderfar", path([(hx + dx, hy - 1), (hx + kx + 1.5, G - 19), (hx + fx + 2, G - 3)], 1.1, 1.0, 0.3))
        p.add("abdomen", "w_spider", ell(cx - 6, G - 12.5, 9.5, 7.8, 1.3),
              lambda x, y, h: "w_spidermark" if abs(y - (G - 15.5 + (x - (cx - 6)) * 0.12)) < 0.8 and h > 0.5 else None)
        p.add("head", "w_spider", ell(hx, hy, 5.6, 4.6, 1.3))
        for (dx, kx, fx) in legs:
            p.add("legn", "w_spider", path([(hx + dx, hy + 1), (hx + kx, G - 16), (hx + fx, G - 1)], 1.3, 1.2, 0.3))
        eye(p, int(hx + 2), int(hy - 2))
        p.px(hx + 5, hy + 2, "w_spidermark", 5)
        return p
    if facing == "down":
        hy = G - 9
        for sg in (-1, 1):
            for (sy, kx, ky, fx, fy) in ((-2.5, 10, -20, 19, -13), (-0.5, 12, -15, 20, -6), (1.0, 12, -10, 18, -1), (2.5, 9, -6, 13, 0)):
                p.add("leg", "w_spider", path([(cx + sg * 3, hy + sy), (cx + sg * kx, G + ky), (cx + sg * fx, G + fy - 1)], 1.3, 1.2, 0.3))
        p.add("abdomen", "w_spider", ell(cx, G - 17, 8.8, 7.6, 1.2), mark(cx, G - 21))
        p.add("head", "w_spider", ell(cx, hy, 6.2, 4.8, 1.4))
        eye(p, int(cx - 3.5), int(hy - 1.5))
        eye(p, int(cx + 1.5), int(hy - 1.5))
        p.px(cx - 1, hy + 3, "w_spidermark", 5)
        p.px(cx + 1, hy + 3, "w_spidermark", 5)
        return p
    hy = G - 21
    for sg in (-1, 1):
        for (sy, kx, ky, fx, fy) in ((-1.5, 10, -27, 17, -22), (0.0, 12, -21, 20, -14), (1.5, 12, -14, 19, -6), (3.0, 10, -8, 14, -1)):
            p.add("leg", "w_spider", path([(cx + sg * 3, hy + sy + 3), (cx + sg * kx, G + ky), (cx + sg * fx, G + fy - 1)], 1.3, 1.2, 0.3))
    p.add("head", "w_spider", ell(cx, hy, 5.6, 4.4, 1.3))
    p.add("abdomen", "w_spider", ell(cx, G - 11, 9.4, 8.4, 1.3), mark(cx, G - 16))
    return p


def creature(kind, facing):
    if kind == "wolf":
        return render_at(wolf(facing), CW, CH, seed=5)
    if kind == "spider":
        return render_at(spider(facing), CW, CH, seed=6)
    return render_at(skeleton_part(facing), g.W, g.H, seed=7)


# --- the character, from the gear line's stored frames -------------------------

def character(d="d"):
    """A finished character as the game stacks it (tools/gear_art.py ORDER)."""
    parts = {"armor": "mail_plain", "head": "human_m_0", "helmet": "helm_iron", "shield": "round_wood", "weapon": "sword_iron"}
    order = {"d": ["armor", "head", "helmet", "shield", "weapon"]}[d]
    out = Image.new("RGBA", (g.W, g.H), (0, 0, 0, 0))
    for slot in order:
        f = os.path.join(ROOT, "assets", "gear", slot, parts[slot], "tall_%s_0.png" % d)
        if os.path.exists(f):
            out.alpha_composite(Image.open(f).convert("RGBA"))
    return out


# --- the sheet ----------------------------------------------------------------

def vary(x, y):
    """The variation a map position gets: the game's own position hash (view/main.gd)."""
    return ((x * 73856093) ^ (y * 19349663)) & 0x7fffffff


def tiled(tiles, cols, rows):
    im = Image.new("RGBA", (cols * T, rows * T))
    for y in range(rows):
        for x in range(cols):
            im.paste(tiles[vary(x, y) % len(tiles)], (x * T, y * T))
    return im


def shadow(im, cx, cy, rx, ry, k=0.45):
    """Darken the ground under a figure, as the gear sheets do."""
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if 0 <= x < im.width and 0 <= y < im.height:
                d = math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
                if d < 1:
                    r_, g_, b_, a = im.getpixel((x, y))
                    m = 1 - k * min(1.0, (1 - d) * 2.0)
                    im.putpixel((x, y), (int(r_ * m), int(g_ * m), int(b_ * m), a))


def stand(bg, fig, tile_x, tile_y, sh=(9, 2.6)):
    """Put a frame on a tile as the game places a character: the feet end 4 rows above the tile's bottom."""
    x = tile_x * T + T // 2 - fig.width // 2
    y = (tile_y + 1) * T - 4 - fig.getbbox()[3]
    shadow(bg, tile_x * T + T / 2, (tile_y + 1) * T - 4.5, sh[0], sh[1])
    bg.alpha_composite(fig, (x, y))


def sample():
    os.makedirs(OUT, exist_ok=True)
    print("drawing ground")
    kinds = [("grass", [grass(v) for v in range(4)]), ("cobbles", [cobbles(v) for v in range(4)]),
             ("dirt", [dirt(v) for v in range(4)]), ("sand", [sand(v) for v in range(4)])]
    print("drawing wall, water, trees")
    walls = [wall(0), wall(1)]
    waters = [[water(0, v) for v in range(2)], [water(1, v) for v in range(2)]]
    oak, fir = tree(), pine()
    print("drawing creatures")
    beasts = {k: {f: creature(k, f) for f in ("down", "right", "up")} for k in ("wolf", "skeleton", "spider")}
    hero = character()

    blocks = []     # (true-size picture, label)
    for name, tiles in kinds:
        strip = Image.new("RGBA", (6 * T, T + 6 + 4 * T), (12, 11, 13, 255))
        for i, t in enumerate(tiles):
            strip.paste(t, (i * (T + 6) + 12, 0))
        strip.paste(tiled(tiles, 6, 4), (0, T + 6))
        blocks.append((strip, "%s: the four variations, then 6 by 4" % name))

    # a wall run and water, set in grass
    g_t = kinds[0][1]
    for fr in (0, 1):
        sc = tiled(g_t, 6, 4)
        for y in range(1, 4):
            for x in range(2, 6):
                sc.paste(waters[fr][vary(x, y) % 2], (x * T, y * T))
        for x in range(0, 6):
            sc.paste(walls[x % 2], (x * T, 0))
        blocks.append((sc, "wall along the top; water, frame %d" % (fr + 1)))

    # trees on grass
    sc = tiled(g_t, 6, 4)
    for (pic, tx, ty) in ((oak, 1, 2), (fir, 4, 2), (fir, 3, 3)):
        shadow(sc, tx * T + T / 2 + 1, (ty + 1) * T - 4, 12, 3.5)
        sc.alpha_composite(pic, (tx * T + T // 2 - pic.width // 2, (ty + 1) * T - pic.height))
    blocks.append((sc, "a tree and pines (props, 48 by 64)"))

    # the creatures, down / right / up, each on grass
    for k in ("wolf", "skeleton", "spider"):
        sc = tiled(kinds[0 if k != "skeleton" else 2][1], 6, 3)
        for i, f in enumerate(("down", "right", "up")):
            fig = beasts[k][f]
            stand(sc, fig, i * 2, 1, (8 if k == "skeleton" else 13, 2.6))
        blocks.append((sc, "%s: facing down, right, up (frame %dx%d)" % (k, beasts[k]["down"].width, beasts[k]["down"].height)))

    # a character beside the wolf, for scale
    sc = tiled(g_t, 6, 3)
    stand(sc, hero, 1, 1, (9, 2.6))
    stand(sc, beasts["wolf"]["right"], 3, 1, (13, 2.6))
    stand(sc, beasts["spider"]["down"], 5, 1, (13, 2.6))
    blocks.append((sc, "together: a character, the wolf, the spider"))

    # lay out: two columns of blocks at SCALE, labels above each
    pad, lab = 10, 16
    cols = 3
    big = [(b.resize((b.width * SCALE, b.height * SCALE), Image.NEAREST), t) for b, t in blocks]
    cw = max(b.width for b, _ in big)
    rows = []
    for i in range(0, len(big), cols):
        rows.append(big[i:i + cols])
    hts = [max(b.height for b, _ in r) + lab for r in rows]
    sheet = Image.new("RGB", (cols * (cw + pad) + pad, sum(hts) + pad * (len(rows) + 1) + 24), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 6), "World and creature sample (B0). Tiles 32x32, shown %dx. Light from the upper left; materials in seven tones." % SCALE,
           fill=(232, 220, 190))
    y = 24 + pad
    for r, rh in zip(rows, hts):
        for c, (b, t) in enumerate(r):
            x = pad + c * (cw + pad)
            d.text((x, y), t, fill=(210, 198, 170))
            sheet.paste(b, (x, y + lab))
        y += rh + pad
    out = os.path.join(OUT, "sample.png")
    sheet.save(out)
    print("wrote", os.path.relpath(out, ROOT), sheet.size)

    # the water moving, and the creature frames at true size, for a closer look
    shots = []
    for fr in (0, 1):
        sc = tiled(waters[fr], 4, 3).resize((4 * T * 4, 3 * T * 4), Image.NEAREST)
        shots.append(sc.convert("RGB"))
    shots[0].save(os.path.join(OUT, "water.gif"), save_all=True, append_images=shots[1:], duration=450, loop=0)
    print("wrote docs/world-art/water.gif")

# --- B1: every tile the game draws ----------------------------------------------

B1MAT = {
    "w_road":   (ramp("1a140e", "2a2118", "3b3023", "4e412f", "63543d", "7a684d", "93805f"), 0.0, 0.8, None),
    "w_snow":   (ramp("3e4858", "5a6676", "7a8696", "9aa6b6", "b6c2d0", "ced8e2", "e6ecf2"), 0.1, 0.7, None),
    "w_ice":    (ramp("4a6678", "60808e", "7a9aa6", "96b4bc", "b2ccd2", "cee2e6", "eef8fa"), 0.6, 0.3, None),
    "w_ash":    (ramp("0c0b0c", "171516", "221f20", "2e2a2b", "3b3637", "4b4546", "5f5858"), 0.0, 0.8, None),
    "w_crust":  (ramp("0a0606", "160c0a", "22120e", "2e1a14", "3c221a", "4c2c22", "60382a"), 0.2, 0.7, None),
    "w_rust":   (ramp("2a1006", "4a1e0a", "6e2e10", "924218", "b05a24", "c87a3a", "dc9c5a"), 0.4, 0.4, None),
    "w_copper": (ramp("2a1408", "4a240e", "6e3816", "944e20", "b8682e", "d48a46", "e8ae6c"), 0.9, 0.4, None),
    "w_gold":   (ramp("2e1e04", "5a3c08", "8a5e10", "b8861a", "dcae30", "f0d060", "fcf0a8"), 1.0, 0.4, None),
    "w_herb":   (ramp("06120a", "0c2010", "143218", "1e4622", "2a5c2c", "3a7438", "508e46"), 0.0, 0.6, None),
}
g.MAT.update(B1MAT)


def snow(v):
    rnd = random.Random(600 + v)
    bs = bumps(rnd, 8, 4, 10, 0.45)

    def h(x, y):
        return bump_h(bs, x, y) + 0.05 * wsin(x, y, 2, 1, 0.4)
    im = field(h, lambda x, y, hh: "w_snow", lambda px, py: rnd.uniform(-0.03, 0.03))
    for _ in range(rnd.randint(3, 6)):      # glints of ice
        put(im, rnd.randrange(T), rnd.randrange(T), "w_ice", 6)
    if v == 2:                             # a buried stone
        x, y = rnd.randrange(T), rnd.randrange(T)
        for dx, t in ((0, 4), (1, 3), (2, 2)):
            put(im, x + dx, y, "w_pebble", t)
        for dx in range(3):
            put(im, x + dx, y - 1, "w_snow", 5)
    if v == 3:                             # a dead tuft through the snow
        for i in range(3):
            put(im, 12 + i, 18 - (i % 2), "w_dirt", 4)
            put(im, 12 + i, 19 - (i % 2), "w_dirt", 2)
    return im


def ash(v):
    rnd = random.Random(700 + v)
    bs = bumps(rnd, 12, 3, 8, 0.55)

    def h(x, y):
        return bump_h(bs, x, y) + 0.05 * wsin(x, y, 1, 3, 1.1)
    im = field(h, lambda x, y, hh: "w_ash", lambda px, py: rnd.uniform(-0.05, 0.05))
    for _ in range(rnd.randint(2, 5)):
        pebble(im, rnd.randrange(T), rnd.randrange(T), rnd, "w_crust")
    for _ in range(1 if v % 2 else 3):      # a live ember or two: the one bright thing
        x, y = rnd.randrange(T), rnd.randrange(T)
        put(im, x, y, "ember", 5)
        put(im, x + 1, y, "ember", 3)
    return im


def road(v):
    """Packed earth, smoother and paler than dirt, set with small stones."""
    rnd = random.Random(800 + v)
    bs = bumps(rnd, 10, 4, 8, 0.3)

    def h(x, y):
        return bump_h(bs, x, y) + 0.03 * wsin(x, y, 2, 3, 0.2)
    im = field(h, lambda x, y, hh: "w_road", lambda px, py: rnd.uniform(-0.035, 0.035))
    for _ in range(rnd.randint(6, 10)):
        pebble(im, rnd.randrange(T), rnd.randrange(T), rnd)
    if v == 3:
        for _ in range(4):
            x, y = rnd.randrange(T), rnd.randrange(T)
            put(im, x, y, "w_road", 1)
            put(im, x + 1, y, "w_road", 2)
    return im


def lava(frame, v=0):
    """Dark crust floating on a glowing flow; the flow moves a step each frame."""
    rnd = random.Random(900 + v)
    bs = bumps(rnd, 7, 4, 7, 1.0)
    ph = math.pi * frame

    def h(x, y):
        return bump_h(bs, x, y) + 0.25 * wsin(x, y, 1, 2, ph * 0.5) + 0.12 * wsin(x, y, 2, -1, ph)

    def m(x, y, hh):
        return "w_crust" if hh > 0.12 else "ember"
    return field(h, m, lambda px, py: 0.05 * wsin(px, py, 3, 4, ph))


def stone_rock(cx, cy, mat, fleck, rnd, scale=1.0):
    """A boulder of a few lumps, with flecks of its metal on the lit faces."""
    p = Part()
    lumps = [(0, 1.5, 9.5, 7.0), (-4.5, -2.5, 6.0, 5.5), (4.0, -1.5, 6.5, 6.0), (1.0, -5.0, 5.0, 4.5)]
    for (dx, dy, rx, ry) in lumps:
        dx += rnd.uniform(-0.8, 0.8)
        p.add("lump", mat, ell(cx + dx * scale, cy + dy * scale, rx * scale, ry * scale, 1.4),
              (lambda x, y, h: fleck if fleck and (int(x * 3.1 + y * 7.7) % 9 == 0) and h > 0.7 else None))
    return p


def ore(fleck, ground, v=0):
    """A rock that holds metal, on its own ground."""
    rnd = random.Random(1000 + v + len(fleck or ""))
    base = ground.copy()
    shadow(base, 16.5, 25.5, 12, 3.2)
    rock = render_at(stone_rock(16, 18, "w_stone", None, rnd), T, T, seed=8 + v)
    # the metal: small lit nuggets set by hand, a light pixel over a dark one
    for (x, y) in ((11, 13), (18, 11), (21, 17), (14, 19), (9, 18), (17, 22)):
        if rock.getpixel((x, y))[3] and rock.getpixel((x + 1, y + 1))[3]:
            rock.putpixel((x, y), g.MAT[fleck][0][5] + (255,))
            rock.putpixel((x + 1, y), g.MAT[fleck][0][4] + (255,))
            rock.putpixel((x, y + 1), g.MAT[fleck][0][3] + (255,))
            rock.putpixel((x + 1, y + 1), g.MAT[fleck][0][1] + (255,))
    base.alpha_composite(rock)
    return base


def herb(v):
    """A herb patch: low leaves with a red and a blue flower, on grass."""
    rnd = random.Random(1100 + v)
    p = Part()
    for (x, y) in ((10, 22), (16, 18), (22, 22), (13, 26), (19, 26), (16, 23)):
        x += rnd.uniform(-1, 1)
        p.add("leaf", "w_herb", ell(x, y, 3.6, 2.8, 1.3))
    p.add("stem", "w_herb", bar(12, 21, 12, 16, 0.6, 1.5))
    p.add("stem", "w_herb", bar(21, 21, 21, 15, 0.6, 1.5))
    p.add("bloom", "gem_red", ell(12, 15.5, 2.2, 2.0, 1.6))
    p.add("bloom", "blue", ell(21, 14.5, 2.2, 2.0, 1.6))
    im = grass(v)
    shadow(im, 16.5, 27, 10, 2.5, 0.3)
    im.alpha_composite(render_at(p, T, T, seed=9))
    return im


def stairs(up, v=0):
    """Steps into the ground (down) or out of it (up), framed in dressed stone."""
    off = 4
    p = Part()
    p.add("pit", "w_mortar", flat(0.05))
    rim = "w_stone"
    # the frame round the steps
    p.add("rimT", rim, block(off + 1, off + 1, off + 31, off + 6))
    p.add("rimL", rim, block(off + 1, off + 1, off + 6, off + 31))
    p.add("rimR", rim, block(off + 26, off + 1, off + 31, off + 31))
    n = 4
    for i in range(n):
        # going down, the far steps sink into the dark; going up, they climb to the light
        k = i if up else n - 1 - i
        mat = ("w_cobble2", "w_stone", "w_stone", "w_cobble")[k] if up else ("w_mortar", "w_cobble2", "w_stone", "w_stone")[k]
        y0 = off + 7 + i * 6
        p.add("step", mat, block(off + 7, y0, off + 25, y0 + 5.2, 0.8 if up else 0.6, 1.2))
    im = render_at(p, T + 2 * off, T + 2 * off, seed=10)
    im = im.crop((off, off, off + T, off + T))
    if up:      # a pale chevron says "up" at a glance, as the old tile did
        for i, dx in enumerate(range(-3, 4)):
            put(im, 16 + dx, 10 + abs(dx), "pale", 5)
    return im


def tree_v(v):
    if v == 0:
        return tree()
    w, h = 48, 64
    cx, base = w / 2, h - 5
    rnd = random.Random(1200 + v)
    p = Part()
    p.add("root", "w_bark", ell(cx, base - 1, 5.0, 2.0, 0.6))
    p.add("trunk", "w_bark", tube(cx, cx - 0.5, base - 20, base, 2.8, 3.8, 1.3))
    p.add("branch", "w_bark", bar(cx - 1, base - 15, cx - 8, base - 24, 1.5, 1.2, 0.5))
    lobes = [(-9, -29, 8, 7.5), (9, -29, 8.5, 7.5), (0, -33, 11, 9), (-5, -43, 9, 8), (7, -44, 8, 7.5), (1, -51, 7, 6)]
    for (dx, dy, rx, ry) in lobes:
        p.add("leaves", "w_leaf", ell(cx + dx + rnd.uniform(-1, 1), base + dy, rx, ry, 1.0))
    return render_at(p, w, h, seed=11)


def pine_snow(v):
    """The northern pine (Tiles.PINE): snow lying along each tier."""
    w, h = 48, 64
    cx, base = w / 2, h - 5
    p = Part()
    p.add("trunk", "w_bark", tube(cx, cx, base - 14, base, 2.2, 2.8, 1.2))
    sh = 1.5 if v else 0.0
    tiers = [(base - 34 + sh, base - 6, 13.5), (base - 43 + sh, base - 17, 11.0), (base - 51, base - 28, 8.5), (base - 58, base - 39, 5.5)]
    for (y0, y1, ww) in tiers:
        def snowy(x, y, hh, y0=y0, y1=y1):
            t = (y - y0) / (y1 - y0)
            band = 0.62 + 0.08 * math.sin(x * 1.3 + v)
            return "w_snow" if (abs(t - band) < 0.11 or t < 0.12) and hh > 0.25 else None
        p.add("tier", "w_pine", cone(cx, y0, y1, ww), snowy)
    return render_at(p, w, h, seed=12 + v)


# file name: (tile ids it serves, how the game should use the files)
LISTING = []


def tiles():
    """Every tile the game draws, into assets/world/, a sheet and a listing in docs/world-art/."""
    dest = os.path.join(ROOT, "assets", "world")
    os.makedirs(dest, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    files = []       # (file name, picture)
    rows = []        # (label, [pictures], note for the listing)

    def save(name, im):
        im.save(os.path.join(dest, name + ".png"))
        files.append(name)

    def ground_set(tile, fn, note, n=4):
        pics = []
        for v in range(n):
            im = fn(v)
            save("%s_%d" % (tile, v), im)
            pics.append(im)
        rows.append((tile, pics, note, ["%s_%d" % (tile, v) for v in range(n)]))
        return pics

    print("drawing ground")
    gr = ground_set("grass", grass, "Tiles.GRASS; a variation by the position hash")
    ground_set("dirt", dirt, "Tiles.DIRT")
    ground_set("road", road, "Tiles.ROAD: packed earth, paler and smoother than dirt")
    ground_set("sand", sand, "Tiles.SAND")
    sn = ground_set("snow", snow, "Tiles.SNOW")
    ground_set("ash", ash, "Tiles.ASH")
    fl = ground_set("floor", cobbles, "Tiles.FLOOR: the cobbles of the sample")
    ground_set("wall", wall, "Tiles.WALL", 2)
    print("drawing water and lava")
    for name, fn, note in (("water", water, "Tiles.WATER"), ("lava", lava, "Tiles.LAVA")):
        pics, names = [], []
        for fr in (0, 1):
            for v in (0, 1):
                im = fn(fr, v)
                save("%s_%d_%d" % (name, fr, v), im)
                pics.append(im)
                names.append("%s_%d_%d" % (name, fr, v))
        rows.append((name, pics, note + ": <frame>_<variation>; the frame by the clock, the variation by the position hash", names))
    print("drawing stairs, ore, herbs")
    pics = [stairs(False), stairs(True)]
    save("stairs", pics[0])
    save("stairs_up", pics[1])
    rows.append(("stairs", pics, "Tiles.STAIRS (down) and Tiles.STAIRS_UP", ["stairs", "stairs_up"]))
    pics, names = [], []
    for (name, fleck, ground) in (("ore", "w_rust", gr[1]), ("bronze_ore", "w_copper", fl[0]),
                                  ("silver_ore", "silver", fl[1]), ("gold_ore", "w_gold", fl[2])):
        im = ore(fleck, ground)
        save(name, im)
        pics.append(im)
        names.append(name)
    rows.append(("ore", pics, "Tiles.ORE (iron, in the fields), BRONZE_ORE, SILVER_ORE, GOLD_ORE (mines): rock and ground in one", names))
    ground_set("herb", herb, "Tiles.HERB: the patch and its grass in one", 2)
    print("drawing trees")
    pics, names = [], []
    for v in (0, 1):
        im = tree_v(v)
        save("tree_%d" % v, im)
        pics.append(im)
        names.append("tree_%d" % v)
    for v in (0, 1):
        im = pine_snow(v)
        save("pine_%d" % v, im)
        pics.append(im)
        names.append("pine_%d" % v)
    rows.append(("trees", pics, "Tiles.TREE (on grass) and Tiles.PINE (on snow): props of 48 by 64; draw the ground, then the prop, its bottom centre on the tile's bottom centre", names))

    # the sheet: each set on a strip of its own ground, then a small scene
    z, pad, lab = SCALE, 10, 16
    blocks = []
    for (label, pics, note, names) in rows:
        wmax = max(p_.width for p_ in pics)
        hmax = max(p_.height for p_ in pics)
        strip = Image.new("RGBA", (len(pics) * (wmax + 6), hmax), (12, 11, 13, 255))
        for i, p_ in enumerate(pics):
            if label == "trees":
                bgt = tiled(gr if i < 2 else sn, 2, 2).crop((8, 0, 56, 64))
                bgt.alpha_composite(p_)
                p_ = bgt
            strip.paste(p_, (i * (wmax + 6), hmax - p_.height))
        blocks.append((strip, "%s: %s" % (label, ", ".join(names))))
    big = [(b.resize((b.width * z, b.height * z), Image.NEAREST), t) for b, t in blocks]
    wsheet = max(b.width for b, _ in big) + 2 * pad
    # a scene with everything in its place
    scene = tiled(gr, 10, 6)
    lay = {(0, 0): "wall_0", (1, 0): "wall_1", (2, 0): "wall_0", (3, 0): "wall_1", (4, 0): "stairs",
           (5, 1): "road_0", (5, 2): "road_1", (5, 3): "road_2", (5, 4): "road_3", (5, 5): "road_0",
           (0, 1): "floor_0", (1, 1): "floor_1", (2, 1): "floor_2", (3, 1): "floor_3", (4, 1): "floor_0",
           (7, 3): "water_0_0", (8, 3): "water_0_1", (9, 3): "water_0_0", (7, 4): "water_0_1", (8, 4): "water_0_0", (9, 4): "water_0_1",
           (7, 5): "sand_0", (8, 5): "sand_1", (9, 5): "sand_2", (2, 4): "ore", (3, 3): "herb_0", (8, 0): "snow_0", (9, 0): "snow_1",
           (8, 1): "snow_2", (9, 1): "snow_3"}
    for (x, y), name in lay.items():
        scene.paste(Image.open(os.path.join(dest, name + ".png")), (x * T, y * T))
    for (pic, x, y) in ((Image.open(os.path.join(dest, "pine_0.png")), 9, 1), (Image.open(os.path.join(dest, "tree_0.png")), 1, 3),
                        (Image.open(os.path.join(dest, "tree_1.png")), 7, 1)):
        shadow(scene, x * T + T / 2 + 1, (y + 1) * T - 4, 12, 3.5)
        scene.alpha_composite(pic, (x * T + T // 2 - pic.width // 2, (y + 1) * T - pic.height))
    hero = character()
    stand(scene, hero, 5, 3)
    wolf_r = creature("wolf", "right")
    stand(scene, wolf_r, 3, 5, (13, 2.6))
    big.append((scene.resize((scene.width * z, scene.height * z), Image.NEAREST), "the tiles in place (a made-up corner, not a real map)"))
    wsheet = max(wsheet, max(b.width for b, _ in big) + 2 * pad)
    hsheet = 24 + sum(b.height + lab + pad for b, _ in big) + pad
    sheet = Image.new("RGB", (wsheet, hsheet), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 6), "B1: every tile the game draws, %d files in assets/world/, shown %dx" % (len(files), z), fill=(232, 220, 190))
    y = 24
    for b, t in big:
        d.text((pad, y), t, fill=(210, 198, 170))
        sheet.paste(b, (pad, y + lab))
        y += b.height + lab + pad
    sheet.save(os.path.join(OUT, "tiles.png"))
    print("wrote docs/world-art/tiles.png", sheet.size)

    # the listing
    lines = ["# World tiles (B1)", "",
             "Written by `python3 tools/world_art.py tiles` into `assets/world/`. Not used by the game yet:",
             "switching the view to them is step B3 (`docs/PARALLEL.md` 3.B).", "",
             "Every tile is 32 by 32 and repeats without a seam. Where a kind has variations, the view picks one by",
             "its position hash, `((x * 73856093) ^ (y * 19349663))` as today; water and lava pick the frame by the",
             "clock and the variation by the hash. Trees are props of 48 by 64.", "",
             "| Set | Files | How the game uses them |", "|---|---|---|"]
    for (label, pics, note, names) in rows:
        lines.append("| %s | %s | %s |" % (label, ", ".join("`%s.png`" % n for n in names), note))
    lines += ["", "%d files in all." % len(files), ""]
    open(os.path.join(OUT, "TILES.md"), "w").write("\n".join(lines))
    print("wrote docs/world-art/TILES.md; %d files in assets/world/" % len(files))


# --- B2: creatures ---------------------------------------------------------------
#
# A creature is one of a few shapes (beast, biped, crawler, serpent, drake, blob,
# wisp), each a recipe written once at true size in a 56-wide frame around its
# ground point, then grown or shrunk by `scaled` for its size. Its colours come
# from its own colour in the game data (Data.NPCS "color"), turned into a
# seven-tone material by `ramp_from`. Frames: four directions (left is right
# mirrored), standing and two steps of the walk.

STEPS3 = (None, 0, 1)


def _mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def ramp_from(hexcol):
    """Seven tones from one colour: it sits at tone 4; shadows go cool, lights go warm."""
    c = tuple(int(hexcol[i:i + 2], 16) for i in (0, 2, 4))
    dark, light = (16, 12, 26), (255, 246, 222)
    return [_mix(c, dark, 0.84), _mix(c, dark, 0.66), _mix(c, dark, 0.46), _mix(c, dark, 0.24), c,
            _mix(c, light, 0.30), _mix(c, light, 0.58)]


def cmat(name, hexcol, shine=0.2, dither=0.4, tex=None):
    """A creature's own material, registered once."""
    if name not in g.MAT:
        g.MAT[name] = (ramp_from(hexcol), shine, dither, tex)
    return name


def _darker(hexcol, t):
    c = tuple(int(hexcol[i:i + 2], 16) for i in (0, 2, 4))
    return "%02x%02x%02x" % _mix(c, (16, 12, 26), t)


def _lighter(hexcol, t):
    c = tuple(int(hexcol[i:i + 2], 16) for i in (0, 2, 4))
    return "%02x%02x%02x" % _mix(c, (240, 232, 214), t)


def scaled(part, k, ax, ay, bx, by):
    """`part`, drawn around (ax, ay), placed at (bx, by) and made k times larger."""
    if k == 1 and ax == bx and ay == by:
        return part
    q = Part()
    for (name, mat, form, trim) in part.shapes:
        def f(x, y, form=form):
            h = form(ax + (x - bx) / k, ay + (y - by) / k)
            return h * k if h >= 0 else -1
        t = None
        if trim is not None:
            def t(x, y, h, trim=trim):
                return trim(ax + (x - bx) / k, ay + (y - by) / k, h / k)
        q.add(name, mat, f, t)
    n = max(1, int(round(k)))
    for (x, y, mat, tone) in part.pixels:
        X, Y = bx + (x - ax) * k, by + (y - ay) * k
        for dx in range(n):
            for dy in range(n):
                q.px(X + dx, Y + dy, mat, tone)
    return q


def frame_size(k, w0=56, h0=56):
    w = max(56, int(math.ceil(w0 * k / 8.0)) * 8)
    h = max(h0 if k >= 1 else 56, int(math.ceil(h0 * k / 8.0)) * 8)
    return w, h


# -- beasts on four legs ------------------------------------------------------------

BEAST = dict(L=12.0, bh=6.6, legh=9.4, legr=2.2, hrx=5.6, hry=5.0, sn=4.2, ear="point", tail="brush",
             tusk=False, horn=None, mane=False, pale=True, neck=1.0)


def beast(P, facing, step, main, pale):
    """Four legs: wolves, dogs, cats, bears, boars, rats, goats."""
    B = dict(BEAST)
    B.update(P)
    p = Part()
    cx = CW / 2.0
    L, bh, legh, lr = B["L"], B["bh"], B["legh"], B["legr"]
    sw = {None: 0.0, 0: 2.4, 1: -2.4}[step]
    lift = {None: (0, 0), 0: (1.3, 0), 1: (0, 1.3)}[step]
    bob = 0 if step is None else -0.5
    cy = G - legh - bh + bob
    under = pale if B["pale"] else main
    belly = (lambda x, y, h: pale if y > cy + bh * 0.45 else None) if B["pale"] else None
    hrx, hry, sn = B["hrx"], B["hry"], B["sn"]
    dark = ("hair_brown", 0)

    def ears(hx, hy, spread, up):
        for sign in ((-1, 1) if spread else (0,)):
            ex = hx + sign * spread
            if B["ear"] == "point":
                p.add("ear", main, bar(ex, hy - hry * 0.4, ex + sign * 1.6, hy - hry - 4.5, 2.0, 1.5, 0.85))
            elif B["ear"] == "round":
                p.add("ear", main, ell(ex + sign * 0.8, hy - hry * 0.75, 2.2, 2.0, 1.3), lambda x, y, h: under if h > 1.0 else None)
            elif B["ear"] == "big":
                p.add("ear", main, ell(ex + sign * 1.4, hy - hry * 0.8, 3.0, 2.8, 1.2), lambda x, y, h: under if h > 0.8 else None)

    def horns(hx, hy, sign_list):
        if B["horn"] == "goat":
            for sign in sign_list:
                p.add("horn", "bone", path([(hx + sign * 1.5, hy - hry + 1), (hx + sign * 3.5, hy - hry - 4), (hx + sign * 6.5, hy - hry - 3)], 1.4, 1.6, 0.7))

    if facing == "right":
        cx -= 2
        hx, hy = cx + L * 0.85 + 2.0, cy - bh * 0.55 - 2.5 * B["neck"]
        # tail, behind everything
        tx = cx - L + 1
        if B["tail"] == "brush":
            p.add("tail", main, path([(tx, cy - bh * 0.4), (tx - 5, cy - bh * 0.1), (tx - 8, cy + bh * 0.6)], 2.6, 1.0, 0.55))
        elif B["tail"] == "long":
            p.add("tail", main, path([(tx, cy - bh * 0.3), (tx - 6, cy + 1), (tx - 9, cy - 4), (tx - 8, cy - 8)], 1.6, 1.0, 0.3))
        elif B["tail"] == "thin":
            p.add("tail", under, path([(tx, cy), (tx - 6, cy + 3), (tx - 12, cy + 4), (tx - 15, cy + 2)], 1.0, 1.0, 0.6))
        elif B["tail"] == "stub":
            p.add("tail", main, ell(tx - 1, cy - bh * 0.3, 2.0, 1.8, 1.2))
        legs = [("far", cx - L * 0.62, -1, lift[1]), ("far", cx + L * 0.6, 1, lift[0]),
                ("near", cx - L * 0.82, 1, lift[0]), ("near", cx + L * 0.78, -1, lift[1])]
        shapes = []
        for (which, lx, d, up) in legs:
            fx = lx + d * sw
            r = lr * (0.92 if which == "far" else 1.0)
            shapes.append((which, tube(lx, fx, cy + bh * 0.2, G - 1 - up, r, r * 0.75, 1.0 if which == "far" else 1.2),
                           ell(fx + 1.0, G - 1.0 - up, r + 0.4, 1.5, 1.2)))
        for (which, leg, paw) in shapes[:2]:
            p.add("legf", main, leg)
            p.add("pawf", main, paw)
        p.add("body", main, ell(cx - 1.0, cy, L, bh, 1.3), belly)
        p.add("chest", main, ell(cx + L * 0.6, cy - bh * 0.3, bh * 0.85, bh * 1.05, 1.3),
              (lambda x, y, h: under if x > cx + L * 0.75 and y > cy - bh * 0.2 else None) if B["pale"] else None)
        if B["mane"]:
            p.add("mane", main, ell(cx + L * 0.55, cy - bh * 0.6, bh * 1.0, bh * 0.9, 1.5))
        for (which, leg, paw) in shapes[2:]:
            p.add("legn", main, leg)
            p.add("pawn", main, paw)
        if B["ear"] in ("point",):
            p.add("earb", main, bar(hx - 2, hy - hry * 0.4, hx - 3.0, hy - hry - 4.0, 2.0, 1.5, 0.85))
        horns(hx - 1, hy, (-1,))
        p.add("head", main, ell(hx, hy, hrx, hry, 1.4))
        if sn > 0:
            p.add("snout", main, ell(hx + hrx * 0.6 + sn * 0.6, hy + hry * 0.36, sn, hry * 0.52, 1.3),
                  (lambda x, y, h: under if y > hy + hry * 0.5 else None) if B["pale"] else None)
        nose_x = hx + hrx * 0.6 + sn * 1.5
        if B["horn"] == "rhino":
            p.add("horn", "bone", bar(nose_x - 2, hy, nose_x + 1, hy - 6, 1.8, 2.0, 0.9))
        ears(hx + 0.5, hy, 0, True)
        horns(hx + 0.5, hy, (1,))
        p.px(nose_x - 0.5, hy + hry * 0.2, *dark)
        p.px(nose_x - 1.5, hy + hry * 0.2, *dark)
        if B["tusk"]:
            p.px(nose_x - 2.5, hy + hry * 0.6, "bone", 5)
            p.px(nose_x - 2.5, hy + hry * 0.6 - 1, "bone", 6)
        eye(p, int(hx + hrx * 0.25), int(hy - hry * 0.35))
        return p
    if facing == "down":
        hy = cy - bh * 0.2 - 2.0 * B["neck"]
        if B["tail"] in ("brush", "long"):
            p.add("tail", main, path([(cx + 4, cy + 3), (cx + 8.5, cy + 5), (cx + 10.5, G - 4)], 2.2, 1.0, 0.55),
                  lambda x, y, h: under if y > G - 6 else None)
        elif B["tail"] == "thin":
            p.add("tail", under, path([(cx + 4, cy + 4), (cx + 10, cy + 7), (cx + 14, G - 2)], 1.0, 1.0, 0.6))
        p.add("back", main, ell(cx, cy - 1.0, L * 0.72, bh + 1.4, 1.2))
        for sign in (-1, 1):
            p.add("hind", main, tube(cx + sign * L * 0.58, cx + sign * L * 0.6, cy + 3, G - 3, lr * 1.05, lr * 0.8, 1.0))
        p.add("chest", under, ell(cx, cy + 3.0, L * 0.48, bh * 0.85, 1.3))
        for i, sign in enumerate((-1, 1)):
            up = lift[i]
            fx = cx + sign * L * 0.3
            p.add("leg", main, tube(fx, fx + sign * 0.2, cy + 4, G - 1 - up, lr, lr * 0.8, 1.2))
            p.add("paw", main, ell(fx + sign * 0.2, G - 1.0 - up, lr + 0.1, 1.5, 1.2))
        if B["mane"]:
            p.add("mane", main, ell(cx, hy + 1.0, hrx * 1.45, hry * 1.25, 1.3))
        ears(cx, hy, hrx * 0.68, True)
        horns(cx, hy, (-1, 1))
        p.add("head", main, ell(cx, hy, hrx * 1.15, hry * 1.12, 1.4))
        if sn > 0:
            p.add("snout", under, ell(cx, hy + hry * 0.75, max(2.6, sn * 0.8), hry * 0.55, 1.5))
        if B["horn"] == "rhino":
            p.add("horn", "bone", bar(cx, hy + hry * 0.4, cx, hy - 3.5, 1.8, 2.2, 0.9))
        p.px(cx - 1, hy + hry * 0.55, *dark)
        p.px(cx, hy + hry * 0.55, *dark)
        if B["tusk"]:
            for x in (cx - 3, cx + 2):
                p.px(x, hy + hry * 0.95, "bone", 5)
                p.px(x, hy + hry * 0.95 - 1, "bone", 6)
        eye(p, int(cx - hrx * 0.68), int(hy - hry * 0.3))
        eye(p, int(cx + hrx * 0.68) - 1, int(hy - hry * 0.3))
        return p
    # up
    hy = cy - bh * 0.9 - 2.5 * B["neck"]
    ears(cx, hy, hrx * 0.66, True)
    horns(cx, hy, (-1, 1))
    p.add("head", main, ell(cx, hy, hrx * 1.05, hry * 1.0, 1.4))
    for i, sign in enumerate((-1, 1)):
        p.add("fore", main, tube(cx + sign * L * 0.38, cx + sign * L * 0.4, cy, G - 5 - lift[1 - i], lr * 0.9, lr * 0.7, 0.9))
    if B["mane"]:
        p.add("mane", main, ell(cx, hy + 3.0, hrx * 1.4, hry * 1.0, 1.3))
    p.add("back", main, ell(cx, cy, L * 0.7, bh + 2.6, 1.3))
    for i, sign in enumerate((-1, 1)):
        up = lift[i]
        fx = cx + sign * L * 0.42
        p.add("hind", main, tube(fx, fx + sign * 0.3, cy + 3, G - 1 - up, lr * 1.25, lr * 0.8, 1.2))
        p.add("paw", main, ell(fx + sign * 0.3, G - 1.0 - up, lr + 0.1, 1.4, 1.2))
    if B["tail"] == "brush":
        p.add("tail", main, path([(cx, cy + 1), (cx + 0.8 + sw * 0.2, cy + 6), (cx + 2.5 + sw * 0.4, G - 4)], 2.6, 1.2, 0.5),
              lambda x, y, h: under if y > G - 6 else None)
    elif B["tail"] == "long":
        p.add("tail", main, path([(cx, cy + 1), (cx + 2, cy + 6), (cx + 5 + sw * 0.4, G - 3)], 1.6, 1.2, 0.3))
    elif B["tail"] == "thin":
        p.add("tail", under, path([(cx, cy + 3), (cx + 1 + sw * 0.4, cy + 9), (cx + 4, G + 1)], 1.0, 1.2, 0.5))
    elif B["tail"] == "stub":
        p.add("tail", main, ell(cx, cy + bh * 0.5, 2.0, 1.8, 1.5))
    return p


# -- crawlers: spiders, beetles, crabs, scorpions ----------------------------------------

def crawler(P, facing, step, main, mark):
    """Many legs: spiders, beetles, crabs and scorpions."""
    kind = P.get("kind", "spider")
    lf = P.get("leg", 1.0)
    p = Part()
    cx = CW / 2.0
    wig = {None: 0.0, 0: 1.4, 1: -1.4}[step]
    nlegs = 3 if kind == "beetle" else 4
    lr = 1.3 if kind != "crab" else 1.6
    far = cmat(main + "_far", "000000") if False else main
    shell = P.get("shell", None)

    def legpaths(hx, hy, side_dirs, ground_y, spread, up_view=False):
        out = []
        for sg in side_dirs:
            for i in range(nlegs):
                t = i / (nlegs - 1) - 0.5           # -0.5 front .. 0.5 back
                w = wig * (1 if (i + (sg > 0)) % 2 else -1)
                ky = hy - 6 * lf + t * 10 * lf * (1 if not up_view else 1)
                fy = ground_y - (3.0 - abs(t) * 4) * lf + t * 9 * lf + w * 0.6
                out.append(path([(cx + sg * 3, hy + t * 4), (cx + sg * (spread * 0.6 + 4) * lf, ky + w),
                                 (cx + sg * (spread + 6) * lf + w, min(G - 1, fy))], lr, 1.2, 0.3))
        return out

    if facing == "right":
        cx -= 2
        hx, hy = cx + 7, G - 9
        legs = [(-3.0, -7, -15), (-1.0, -1, -6), (1.0, 6, 9), (3.0, 12, 19)][:nlegs] if kind != "beetle" else [(-2.0, -4, -9), (0.0, 2, 3), (2.0, 7, 12)]
        for j, (dx, kx, fx) in enumerate(legs):
            w = wig * (1 if j % 2 else -1)
            p.add("legf", main, path([(hx + dx - 2, hy - 1), (hx + (kx + 1.5) * lf - 2, G - 19 * lf * 0.8), (hx + (fx + 2 + w) * lf - 2, G - 3)], lr * 0.85, 0.9, 0.3))
        if kind == "scorpion":
            seg = [(cx - 10, G - 9), (cx - 15, G - 13), (cx - 17, G - 19), (cx - 14, G - 24), (cx - 9 + wig * 0.3, G - 25)]
            p.add("tail", main, path(seg, 2.6, 1.3, 0.35), lambda x, y, h: mark if h < 0.5 else None)
            for j, (sx, sy) in enumerate(seg[1:-1]):
                p.add("joint", main, ell(sx, sy, 2.4 - j * 0.2, 2.3 - j * 0.2, 1.4))
            p.add("sting", mark, bar(cx - 9, G - 25, cx - 6, G - 21, 1.2, 1.5, 0.9))
        ab = {"spider": (cx - 6, G - 12.5, 9.5, 7.8), "beetle": (cx - 2, G - 9.5, 10.5, 6.6),
              "crab": (cx - 1, G - 9.0, 8.5, 5.6), "scorpion": (cx - 3, G - 7.5, 9.0, 4.4)}[kind]
        p.add("abdomen", main, ell(*ab, hm=1.3),
              (lambda x, y, h: mark if abs(y - (ab[1] - ab[3] * 0.4 + (x - ab[0]) * 0.12)) < 0.8 and h > 0.5 else None))
        if kind in ("spider", "beetle"):
            p.add("head", main, ell(hx if kind == "spider" else hx + 3, hy if kind == "spider" else G - 9.5, 5.0, 4.2, 1.3))
        if kind in ("crab", "scorpion"):
            p.add("arm", main, path([(cx + 5, G - 8), (cx + 10, G - 12), (cx + 14, G - 10)], 1.6, 1.1))
            p.add("claw", main, ell(cx + 16 + wig * 0.3, G - 10.5, 3.4, 2.6, 1.4), lambda x, y, h: mark if h > 1.3 else None)
        for j, (dx, kx, fx) in enumerate(legs):
            w = wig * (1 if j % 2 else -1)
            p.add("legn", main, path([(hx + dx, hy + 1), (hx + kx * lf, G - 16 * lf * 0.85), (hx + (fx - w) * lf, G - 1)], lr, 1.2, 0.3))
        ex = int(hx + 2) if kind == "spider" else int(cx + 8)
        ey = int(hy - 2) if kind == "spider" else int(G - 12)
        if kind == "crab":
            p.add("stalk", main, bar(cx + 4, G - 12, cx + 5, G - 16, 0.8, 1.2))
            ey = int(G - 18)
            ex = int(cx + 4)
        eye(p, ex, ey)
        if kind == "beetle":
            p.add("antenna", main, path([(cx + 11, G - 11), (cx + 15, G - 15), (cx + 17, G - 14)], 0.6, 1.2))
        return p

    if facing == "down":
        hy = G - 9
        legpaths_l = []
        for sg in (-1, 1):
            rows = ((-2.5, 10, -20, 19, -13), (-0.5, 12, -15, 20, -6), (1.0, 12, -10, 18, -1), (2.5, 9, -6, 13, 0))
            if kind == "beetle":
                rows = ((-1.5, 9, -14, 13, -9), (0.5, 11, -9, 14, -3), (2.0, 9, -5, 11, 0))
            if kind in ("crab", "scorpion"):
                rows = ((-1.0, 12, -16, 17, -9), (0.5, 13, -12, 18, -4), (1.5, 12, -8, 16, -1), (2.5, 9, -5, 12, 0))
            for j, (sy, kx, ky, fx, fy) in enumerate(rows):
                w = wig * (1 if (j + (sg > 0)) % 2 else -1)
                p.add("leg", main, path([(cx + sg * 3, hy + sy), (cx + sg * kx * lf, G + ky * lf), (cx + sg * (fx * lf + w * 0.5), G + fy * lf - 1 + w * 0.4)], lr, 1.2, 0.3))
        if kind == "scorpion":
            p.add("tail", main, path([(cx, G - 17), (cx + 0.5, G - 23), (cx, G - 28), (cx - 0.5, G - 30)], 2.6, 1.3, 0.3))
            p.add("sting", mark, bar(cx, G - 31, cx, G - 27, 1.2, 1.5, 0.9))
        ab = {"spider": (cx, G - 17, 8.8, 7.6), "beetle": (cx, G - 15, 8.0, 8.4),
              "crab": (cx, G - 12, 10.5, 6.6), "scorpion": (cx, G - 13, 7.0, 6.5)}[kind]
        if kind == "beetle":
            p.add("shell", main, ell(*ab, hm=1.4), lambda x, y, h: mark if abs(x - cx) < 0.7 or (h > 1.25) else None)
        elif kind == "crab":
            p.add("shell", main, ell(*ab, hm=1.4), lambda x, y, h: mark if h > 1.25 else None)
        else:
            p.add("abdomen", main, ell(*ab, hm=1.2), (lambda ax, ay: (lambda x, y, h: mark
                  if (abs(abs(x - ax) - (y - ay) * 0.7) < 0.8 and y > ay) or (abs(x - ax) < 0.8 and y < ay + 0.5) else None))(cx, ab[1] - 4))
        if kind in ("crab", "scorpion"):
            for sg in (-1, 1):
                p.add("arm", main, path([(cx + sg * 4, G - 9), (cx + sg * 9, G - 6), (cx + sg * 8, G - 3)], 1.5, 1.1))
                p.add("claw", main, ell(cx + sg * 7.5, G - 2.5 + (wig * 0.3 * sg), 3.2, 2.6, 1.4), lambda x, y, h: mark if h > 1.3 else None)
        if kind in ("spider", "beetle"):
            p.add("head", main, ell(cx, hy if kind == "spider" else G - 7, 6.2 if kind == "spider" else 5.0, 4.8 if kind == "spider" else 3.8, 1.4))
        if kind == "crab":
            for sg in (-1, 1):
                p.add("stalk", main, bar(cx + sg * 3, G - 10, cx + sg * 3.5, G - 15, 0.8, 1.2))
            eye(p, int(cx - 4), int(G - 17))
            eye(p, int(cx + 3), int(G - 17))
            return p
        ey = int(hy - 1.5) if kind == "spider" else int(G - 8.5)
        eye(p, int(cx - 3.5), ey)
        eye(p, int(cx + 1.5), ey)
        if kind == "beetle":
            for sg in (-1, 1):
                p.add("antenna", main, path([(cx + sg * 2, G - 4), (cx + sg * 4, G - 1), (cx + sg * 6, G - 1)], 0.6, 1.2))
        return p
    # up
    hy = G - 21
    rows = ((-1.5, 10, -27, 17, -22), (0.0, 12, -21, 20, -14), (1.5, 12, -14, 19, -6), (3.0, 10, -8, 14, -1))
    if kind == "beetle":
        rows = ((-1.5, 9, -20, 13, -16), (0.5, 11, -13, 14, -8), (2.0, 9, -7, 11, -1))
    for sg in (-1, 1):
        for j, (sy, kx, ky, fx, fy) in enumerate(rows):
            w = wig * (1 if (j + (sg > 0)) % 2 else -1)
            p.add("leg", main, path([(cx + sg * 3, hy + sy + 3), (cx + sg * kx * lf, G + ky * lf), (cx + sg * (fx * lf + w * 0.5), G + fy * lf - 1 + w * 0.4)], lr, 1.2, 0.3))
    if kind in ("crab", "scorpion"):
        for sg in (-1, 1):
            p.add("claw", main, ell(cx + sg * 8, G - 24, 3.0, 2.5, 1.4))
    p.add("head", main, ell(cx, hy, 5.6, 4.4, 1.3))
    ab = {"spider": (cx, G - 11, 9.4, 8.4), "beetle": (cx, G - 11, 8.0, 8.8),
          "crab": (cx, G - 12, 10.5, 6.6), "scorpion": (cx, G - 12, 7.0, 7.0)}[kind]
    if kind == "beetle":
        p.add("shell", main, ell(*ab, hm=1.4), lambda x, y, h: mark if abs(x - cx) < 0.7 or (h > 1.25) else None)
    else:
        p.add("abdomen", main, ell(*ab, hm=1.3), (lambda ax, ay: (lambda x, y, h: mark
              if (abs(abs(x - ax) - (y - ay) * 0.7) < 0.8 and y > ay) or (abs(x - ax) < 0.8 and y < ay + 0.5) else None))(cx, ab[1] - 5))
    if kind == "scorpion":
        for j, (sx, sy) in enumerate(((0, -6), (0.5, -3), (0, 0))):
            p.add("tail", main, ell(cx + sx, G - 6 + sy * 0.5 - j * 0.0 + j * 2.2, 2.6, 2.4, 1.3))
        p.add("sting", mark, bar(cx, G - 1, cx + 1, G + 1, 1.0, 1.5, 0.9))
    return p


# -- serpents and lizards -------------------------------------------------------------------

def serpent(P, facing, step, main, mark):
    """A snake reared from its coils; with legs, a lizard."""
    p = Part()
    cx = CW / 2.0
    ph = {None: 0.0, 0: 0.8, 1: -0.8}[step]
    r = P.get("r", 3.0)
    band = lambda x, y, h: mark if int((x + y * 0.5) / 2.6) % 3 == 0 and h > 0.6 else None
    dark = ("hair_brown", 0)
    if P.get("legs"):
        # a lizard: a long low body on four short legs
        if facing == "right":
            cx -= 1
            pts = [(cx - 18, G - 4 + ph), (cx - 10, G - 6 - ph * 0.5), (cx - 2, G - 7), (cx + 7, G - 7.5), (cx + 12, G - 8.5)]
            for (lx, d) in ((cx - 5, 1), (cx + 6, -1)):
                p.add("legf", main, path([(lx, G - 7), (lx + 2 * d * ph + 2, G - 3), (lx + 2 * d * ph + 3, G - 1)], 1.3, 1.0, 0.2))
            p.add("body", main, path(pts, r, 1.3, 0.7), band)
            p.add("head", main, ell(cx + 14, G - 9, 4.4, 3.0, 1.4))
            for (lx, d) in ((cx - 7, -1), (cx + 4, 1)):
                p.add("legn", main, path([(lx, G - 6), (lx + 2 * d * ph + 1, G - 2), (lx + 2 * d * ph + 3, G - 1)], 1.5, 1.2, 0.2))
            eye(p, int(cx + 14), int(G - 11))
            return p
        if facing == "down":
            pts = [(cx + ph, G - 30), (cx - ph, G - 24), (cx + ph * 0.5, G - 17), (cx, G - 10)]
            for sg in (-1, 1):
                for (ly, d) in ((G - 20, 1), (G - 11, -1)):
                    p.add("leg", main, path([(cx + sg * 2, ly), (cx + sg * 6, ly + 1 + sg * d * ph), (cx + sg * 7, ly + 3 + sg * d * ph)], 1.4, 1.2, 0.2))
            p.add("body", main, path(pts, r * 1.5, 1.3, 0.75), band)
            p.add("head", main, ell(cx, G - 7, 4.8, 4.2, 1.4))
            eye(p, int(cx - 3), int(G - 8))
            eye(p, int(cx + 1), int(G - 8))
            return p
        pts = [(cx + ph, G - 1), (cx - ph, G - 7), (cx + ph * 0.5, G - 14), (cx, G - 21)]
        for sg in (-1, 1):
            for (ly, d) in ((G - 18, 1), (G - 9, -1)):
                p.add("leg", main, path([(cx + sg * 2, ly), (cx + sg * 6, ly + 1 + sg * d * ph), (cx + sg * 7, ly + 3 + sg * d * ph)], 1.4, 1.2, 0.2))
        p.add("head", main, ell(cx, G - 24, 4.6, 4.0, 1.4))
        p.add("body", main, path(pts, r * 1.5, 1.3, 0.0), band)
        return p
    # a snake
    if facing == "right":
        cx -= 2
        coil = [(cx - 14, G - 3), (cx - 9 + ph, G - 6), (cx - 3, G - 3), (cx + 2 - ph, G - 6), (cx + 5, G - 11), (cx + 6, G - 17)]
        p.add("tail", main, path([(cx - 20 + ph, G - 2), (cx - 14, G - 3)], r * 0.6, 1.0, 0.8))
        p.add("body", main, path(coil, r, 1.3, 0.15), band)
        p.add("head", main, ell(cx + 9, G - 19, 4.6, 3.0, 1.4), lambda x, y, h: mark if y > G - 18 else None)
        if P.get("hood"):
            p.add("hood", main, ell(cx + 5.5, G - 15, 2.6, 5.0, 1.2), band)
        if P.get("crest"):
            p.add("crest", mark, bar(cx + 6, G - 21, cx + 9, G - 25, 1.2, 1.5, 0.9))
        eye(p, int(cx + 9), int(G - 21))
        p.px(cx + 14, G - 18, "gem_red", 3)
        return p
    if facing == "down":
        p.add("coil", main, ell(cx, G - 5, 9.5, 4.6, 1.0), lambda x, y, h: mark if h < 0.55 else band(x, y, h))
        p.add("coil2", main, ell(cx + ph * 0.5, G - 8, 6.5, 3.4, 1.1), band)
        p.add("neck", main, path([(cx + 2, G - 9), (cx - 1 + ph, G - 15), (cx, G - 20)], r, 1.3, 0.1), band)
        if P.get("hood"):
            p.add("hood", main, ell(cx, G - 19, 6.0, 4.5, 1.2), lambda x, y, h: mark if h > 0.9 else None)
        if P.get("crest"):
            p.add("crest", mark, bar(cx, G - 24, cx, G - 30, 1.4, 1.5, 0.9))
        p.add("head", main, ell(cx, G - 22, 4.2, 3.6, 1.4))
        eye(p, int(cx - 3), int(G - 23))
        eye(p, int(cx + 1), int(G - 23))
        p.px(cx, G - 18, "gem_red", 3)
        return p
    p.add("head", main, ell(cx, G - 24, 4.0, 3.4, 1.4))
    if P.get("hood"):
        p.add("hood", main, ell(cx, G - 21, 6.0, 4.5, 1.2), band)
    p.add("neck", main, path([(cx, G - 21), (cx + 1 - ph, G - 15), (cx - 2, G - 9)], r, 1.3, 0.1), band)
    p.add("coil", main, ell(cx, G - 5, 9.5, 4.6, 1.0), lambda x, y, h: mark if h < 0.55 else band(x, y, h))
    p.add("tail", main, path([(cx + 8, G - 3), (cx + 13 + ph, G - 1), (cx + 17, G - 2)], r * 0.6, 1.0, 0.8))
    return p


# -- drakes -----------------------------------------------------------------------------

def wing(root, tip, back, scallops=3):
    """A membrane: the triangle root-tip-back with a scalloped trailing edge."""
    (ax, ay), (bx, by), (qx, qy) = root, tip, back

    def f(x, y):
        # barycentric inside test
        d = (by - qy) * (ax - qx) + (qx - bx) * (ay - qy)
        if d == 0:
            return -1
        l1 = ((by - qy) * (x - qx) + (qx - bx) * (y - qy)) / d
        l2 = ((qy - ay) * (x - qx) + (ax - qx) * (y - qy)) / d
        l3 = 1 - l1 - l2
        if min(l1, l2, l3) < 0:
            return -1
        # bite scallops out of the edge between tip and back (where l1 is small)
        bite = 0.12 * abs(math.sin(l2 * math.pi * scallops))
        if l1 < bite:
            return -1
        return 0.35 + 0.4 * min(1.0, l1 * 3)
    return f


def drake(P, facing, step, main, wingm, belly):
    p = Part()
    cx = 40.0
    Gd = DH - 7.4
    sw = {None: 0.0, 0: 2.6, 1: -2.6}[step]
    lift = {None: (0, 0), 0: (1.4, 0), 1: (0, 1.4)}[step]
    flap = {None: 0.0, 0: -2.0, 1: 1.5}[step]
    cy = Gd - 17
    dark = ("hair_brown", 0)
    horn = P.get("horn", "bone")
    scales = lambda x, y, h: belly if y > cy + 4 else None
    if facing == "right":
        cx -= 4
        p.add("wingf", wingm, wing((cx + 2, cy - 5), (cx - 4, cy - 30 + flap), (cx - 20, cy - 10 + flap * 0.4)))
        p.add("bonef", main, bar(cx + 2, cy - 5, cx - 4, cy - 30 + flap, 1.0, 1.2))
        p.add("tail", main, path([(cx - 12, cy), (cx - 22, cy + 4), (cx - 30, cy + 9), (cx - 35, cy + 6)], 3.6, 1.2, 0.85), scales)
        for (lx, d, up) in ((cx - 8, -1, lift[1]), (cx + 8, 1, lift[0])):
            p.add("legf", main, tube(lx, lx + d * sw, cy + 3, Gd - 1 - up, 2.6, 2.0, 1.0))
        p.add("body", main, ell(cx, cy, 15, 8.5, 1.3), scales)
        p.add("neck", main, path([(cx + 10, cy - 2), (cx + 16, cy - 10), (cx + 19, cy - 17)], 3.6, 1.3, 0.2),
              lambda x, y, h: belly if x > cx + 16 and h < 1.0 else None)
        for (lx, d, up) in ((cx - 10, 1, lift[0]), (cx + 10, -1, lift[1])):
            p.add("legn", main, tube(lx, lx + d * sw, cy + 3, Gd - 1 - up, 3.2, 2.2, 1.2))
            p.add("claw", main, ell(lx + d * sw + 1.5, Gd - 1.0 - up, 3.4, 1.6, 1.2))
        p.add("hornb", horn, bar(cx + 18, cy - 21, cx + 13, cy - 27, 1.5, 2.0, 0.9))
        p.add("head", main, ell(cx + 21, cy - 19, 5.6, 4.6, 1.4))
        p.add("jaw", main, ell(cx + 26.5, cy - 17, 4.4, 2.6, 1.3), lambda x, y, h: belly if y > cy - 16 else None)
        p.add("horn", horn, bar(cx + 20, cy - 22, cx + 16, cy - 29, 1.6, 2.0, 0.9))
        p.add("wingn", wingm, wing((cx + 4, cy - 6), (cx + 2, cy - 34 + flap), (cx - 16, cy - 14 + flap * 0.4)))
        p.add("bonen", main, bar(cx + 4, cy - 6, cx + 2, cy - 34 + flap, 1.2, 1.3))
        eye(p, int(cx + 22), int(cy - 21))
        p.px(cx + 30, cy - 18, *dark)
        return p
    if facing == "down":
        for sg in (-1, 1):
            p.add("wing", wingm, wing((cx + sg * 6, cy - 6), (cx + sg * 26, cy - 24 + flap), (cx + sg * 20, cy + 2 + flap * 0.3)))
            p.add("bone", main, bar(cx + sg * 6, cy - 6, cx + sg * 26, cy - 24 + flap, 1.2, 1.3))
        p.add("tail", main, path([(cx + 4, cy - 4), (cx + 14, cy - 10), (cx + 18, cy - 18)], 3.0, 1.0, 0.85))
        p.add("back", main, ell(cx, cy - 3, 10, 10, 1.2))
        for i, sg in enumerate((-1, 1)):    # a rounded haunch and a tapered shin, not a straight slab
            p.add("haunch", main, ell(cx + sg * 8.6, cy + 2.5, 3.8, 4.6, 1.2))
            p.add("hind", main, tube(cx + sg * 9.2, cx + sg * 9.8, cy + 5, Gd - 2.5, 2.2, 1.5, 1.0))
            p.add("hclaw", main, ell(cx + sg * 9.9, Gd - 2.2, 2.4, 1.3, 1.1))
        p.add("chest", belly, ell(cx, cy + 2, 7, 7, 1.3))
        for i, sg in enumerate((-1, 1)):
            up = lift[i]
            p.add("leg", main, tube(cx + sg * 5, cx + sg * 5.5, cy + 4, Gd - 1 - up, 3.0, 2.2, 1.2))
            p.add("claw", main, ell(cx + sg * 5.5, Gd - 1 - up, 3.2, 1.6, 1.2))
        p.add("neck", main, tube(cx, cx, cy - 12, cy - 2, 3.6, 4.4, 1.3), lambda x, y, h: belly if abs(x - cx) < 1.6 else None)
        for sg in (-1, 1):
            p.add("horn", horn, bar(cx + sg * 3, cy - 18, cx + sg * 7, cy - 25, 1.6, 2.0, 0.9))
        p.add("head", main, ell(cx, cy - 15, 6.2, 5.2, 1.4))
        p.add("snout", main, ell(cx, cy - 11, 4.0, 3.0, 1.5))
        eye(p, int(cx - 4.5), int(cy - 17))
        eye(p, int(cx + 3), int(cy - 17))
        p.px(cx - 1, cy - 10, *dark)
        p.px(cx + 1, cy - 10, *dark)
        return p
    for sg in (-1, 1):
        p.add("horn", horn, bar(cx + sg * 3, cy - 20, cx + sg * 7, cy - 27, 1.6, 2.0, 0.9))
    p.add("head", main, ell(cx, cy - 17, 5.8, 4.8, 1.4))
    p.add("neck", main, tube(cx, cx, cy - 15, cy - 3, 3.6, 4.4, 1.3))
    for i, sg in enumerate((-1, 1)):
        p.add("fore", main, tube(cx + sg * 6, cx + sg * 6.5, cy, Gd - 6 - lift[1 - i], 2.6, 2.0, 0.9))
    p.add("back", main, ell(cx, cy, 10.5, 11, 1.3), lambda x, y, h: wingm if abs(x - cx) < 1.0 and h > 0.8 else None)
    for i, sg in enumerate((-1, 1)):
        up = lift[i]
        p.add("hind", main, tube(cx + sg * 7, cx + sg * 7.5, cy + 4, Gd - 1 - up, 3.6, 2.4, 1.2))
        p.add("claw", main, ell(cx + sg * 7.5, Gd - 1 - up, 3.2, 1.6, 1.2))
    p.add("tail", main, path([(cx, cy + 6), (cx + 2 + sw * 0.4, cy + 12), (cx + 7, Gd - 2), (cx + 14, Gd - 1)], 3.4, 1.3, 0.85))
    for sg in (-1, 1):
        p.add("wing", wingm, wing((cx + sg * 5, cy - 5), (cx + sg * 26, cy - 26 + flap), (cx + sg * 22, cy + 3 + flap * 0.3)))
        p.add("bone", main, bar(cx + sg * 5, cy - 5, cx + sg * 26, cy - 26 + flap, 1.2, 1.3))
    return p


DW, DH = 80, 72      # a drake's frame at size 1


# -- blobs: slimes, toads, walruses --------------------------------------------------------

def blob(P, facing, step, main, pale):
    kind = P.get("kind", "slime")
    p = Part()
    cx = CW / 2.0
    sq = {None: 0.0, 0: 0.8, 1: -0.6}[step]
    dark = ("hair_brown", 0)
    if kind == "slime":
        rx, ry = 10.5 + sq, 8.5 - sq
        p.add("body", main, ell(cx, G - ry + 0.6, rx, ry + 0.6, 1.0),
              lambda x, y, h: pale if h > 0.86 and x < cx - 2 and y < G - ry else None)
        for dx in (-6, 2, 7):
            p.add("drip", main, ell(cx + dx, G - 0.6, 2.0, 1.3, 0.6))
        if facing != "up":
            ex = cx + (3 if facing == "right" else 0)
            eye(p, int(ex - 4), int(G - ry + 1), big=True)
            eye(p, int(ex + 2), int(G - ry + 1), big=True)
        for (x, y) in ((cx - 5, G - ry * 1.5), (cx - 4, G - ry * 1.5 + 1)):
            p.px(x, y, pale, 6)
        return p
    if kind == "toad":
        if facing == "right":
            p.add("legb", main, ell(cx - 6, G - 3.5 - sq, 5.5, 3.8, 1.2))
            p.add("body", main, ell(cx, G - 8 - sq, 10, 7.5 + sq * 0.5, 1.3), lambda x, y, h: pale if y > G - 6 - sq else None)
            p.add("head", main, ell(cx + 7, G - 11 - sq, 5.5, 4.4, 1.3), lambda x, y, h: pale if y > G - 9.5 - sq else None)
            p.add("legf", main, tube(cx + 6, cx + 7, G - 6, G - 1, 1.8, 1.6, 1.2))
            p.add("eyebump", main, ell(cx + 7, G - 15 - sq, 2.6, 2.2, 1.5))
            eye(p, int(cx + 7), int(G - 16 - sq))
            for dx in range(4):
                p.px(cx + 9 + dx, G - 10 - sq, main, 0)
            return p
        p.add("body", main, ell(cx, G - 8 - sq, 11 + sq * 0.5, 8 - sq * 0.5, 1.3),
              (lambda x, y, h: pale if y > G - 5 - sq and abs(x - cx) < 6 else None) if facing == "down" else None)
        for sg in (-1, 1):
            p.add("leg", main, ell(cx + sg * 8.5, G - 2.2, 3.6, 2.2, 1.3))
        for sg in (-1, 1):
            p.add("eyebump", main, ell(cx + sg * 5, G - 15 - sq, 3.0, 2.6, 1.5))
        if facing == "down":
            eye(p, int(cx - 6), int(G - 16 - sq))
            eye(p, int(cx + 4), int(G - 16 - sq))
            for dx in range(-4, 5):
                p.px(cx + dx, G - 9 - sq + (1 if abs(dx) > 2 else 0), main, 0)
        return p
    # walrus
    if facing == "right":
        p.add("tail", main, ell(cx - 11, G - 2.5, 5.0, 2.5, 1.0))
        p.add("body", main, ell(cx - 2, G - 8 - sq, 12, 8 - sq * 0.5, 1.3))
        p.add("head", main, ell(cx + 9, G - 13, 6, 5.5, 1.4))
        p.add("muzzle", pale, ell(cx + 13, G - 11, 3.6, 3.0, 1.4))
        p.add("flipper", main, ell(cx + 4, G - 1.8, 4.6, 2.0, 1.2))
        p.add("tusk", "bone", bar(cx + 13, G - 9, cx + 13.5, G - 3, 1.0, 1.5, 0.6))
        eye(p, int(cx + 10), int(G - 16))
        return p
    p.add("body", main, ell(cx, G - 9 - sq, 11 + sq * 0.5, 9 - sq * 0.5, 1.3))
    for sg in (-1, 1):
        p.add("flipper", main, ell(cx + sg * 9.5, G - 1.8, 4.2, 2.0, 1.2))
    if facing == "down":
        p.add("muzzle", pale, ell(cx, G - 11, 5.4, 3.4, 1.4))
        for sg in (-1, 1):
            p.add("tusk", "bone", bar(cx + sg * 2.2, G - 9, cx + sg * 2.6, G - 2, 1.0, 1.5, 0.6))
        eye(p, int(cx - 4), int(G - 17))
        eye(p, int(cx + 2), int(G - 17))
    else:
        p.add("tail", main, ell(cx, G - 2, 6, 2.4, 1.2))
    return p


def wisp(P, facing, step, main, pale):
    """A floating light: a bright core inside a soft shell; it bobs as it goes."""
    p = Part()
    cx = CW / 2.0
    bob = {None: 0.0, 0: -1.5, 1: 1.0}[step]
    cy = G - 16 + bob
    p.add("shell", main, ell(cx, cy, 7.5, 8.5, 0.8))
    p.add("core", pale, ell(cx - 0.5, cy - 0.5, 4.2, 4.6, 1.5))
    p.add("tailw", main, path([(cx, cy + 6), (cx + 2 - bob, cy + 11), (cx - 1, cy + 14)], 2.4, 0.8, 0.8))
    if facing != "up":
        eye(p, int(cx - 3), int(cy - 1))
        eye(p, int(cx + 1), int(cy - 1))
    return p


# -- bipeds: people, the dead, golems, giants, spirits ---------------------------------------
#
# Built on the characters' own poses (gear_sample.pose), so they walk as the
# characters walk, and people wear the gear line's recipes in their own colours.

import gear_recipes as gr                     # noqa: E402  (read only: its recipes are called, never changed)

BIPED_ORDER = {"down": ["body", "head", "helmet", "shield", "weapon"], "up": ["weapon", "shield", "body", "head", "helmet"],
               "right": ["shield", "body", "head", "helmet", "weapon"], "left": ["weapon", "body", "head", "helmet", "shield"]}
POSE_STEP = {None: None, 0: 0, 1: 2}


def skel_body(s, bone="bone"):
    p = Part()
    cx = s["cx"]
    if s["facing"] == "right":
        p.add("spine", bone, bar(cx - 1.2, s["neck"], cx - 0.8, s["hip"], 1.0, 1.0))
        for (name, kx, ky, fx, fy) in s["side_legs"]:
            p.add("thigh", bone, bar(cx - 0.3, s["hip"] - 1, kx, ky, 1.2, 1.0))
            p.add("shin", bone, bar(kx, ky, fx, fy - 0.8, 1.1, 1.0))
            p.add("foot", bone, ell(fx + 1.6, fy - 0.4, 2.6, 1.2, 1.1))
        p.add("pelvis", bone, ell(cx - 0.2, s["hip"] - 1.5, 3.4, 2.6, 1.2))
        ribs = ell(cx + 0.4, s["sh"] + 5.5, 4.4, 6.8, 1.2)
        for yy in (s["sh"] + 3.2, s["sh"] + 6.4, s["sh"] + 9.4):
            ribs = cut(ribs, ell(cx + 0.2, yy, 2.8, 0.7))
        p.add("ribs", bone, ribs)
        ex, ey = s["elbow"]
        hx, hy2 = s["main"]
        p.add("upper", bone, bar(cx + 0.2, s["sh"] + 1, ex, ey, 1.1, 1.1))
        p.add("fore", bone, bar(ex, ey, hx, hy2, 1.0, 1.1))
        p.add("hand", bone, ell(hx, hy2 + 0.5, 1.6, 1.6, 1.2))
        return p
    for (name, lx, fy) in s["legs"]:
        p.add("leg", bone, bar(lx, s["hip"] - 1, lx, fy - 1.2, 1.15, 1.0))
        p.add("foot", bone, ell(lx, fy - 0.6, 2.2, 1.3, 1.1))
    p.add("spine", bone, bar(cx, s["neck"], cx, s["hip"], 1.0, 1.0))
    p.add("pelvis", bone, ell(cx, s["hip"] - 1.6, 4.8, 2.6, 1.2))
    ribs = ell(cx, s["sh"] + 5.5, s["sh_w"] - 1.6, 7.0, 1.2)
    for yy in (s["sh"] + 3.0, s["sh"] + 6.2, s["sh"] + 9.3):
        for sg in (-1, 1):
            ribs = cut(ribs, ell(cx + sg * 3.3, yy, 2.4, 0.7))
    p.add("ribs", bone, ribs)
    if s["facing"] == "up":
        for sg in (-1, 1):
            p.add("blade", bone, ell(cx + sg * 3.4, s["sh"] + 2.4, 2.6, 2.2, 1.3))
    for (name, ax, hx, hy2) in s["arms"]:
        ax, hx = cx + (ax - cx) * 0.78, cx + (hx - cx) * 0.8
        p.add("arm", bone, bar(ax, s["sh"] + 1.2, hx, hy2 - 1, 1.1, 1.1))
        p.add("hand", bone, ell(hx, hy2, 1.7, 1.7, 1.2))
    p.add("collar", bone, ell(cx, s["sh"] + 0.2, s["sh_w"] - 0.4, 1.2, 1.3))
    return p


def skull(s, bone="bone"):
    p = Part()
    cx, hy, r = s["cx"], s["head"], s["hr"] - 0.4
    if s["facing"] == "right":
        p.add("skull", bone, ell(cx + 0.6, hy, r * 0.96, r, 1.4))
        p.add("jaw", bone, ell(cx + 2.8, hy + r * 0.72, r * 0.46, r * 0.34, 1.3))
        eye(p, int(cx + r * 0.36), int(hy - 0.5), big=True)
        p.px(int(cx + r * 0.8), int(hy + r * 0.4), "hair_brown", 0)
        return p
    p.add("skull", bone, ell(cx, hy, r, r, 1.4))
    if s["facing"] == "down":
        p.add("jaw", bone, ell(cx, hy + r * 0.78, r * 0.55, r * 0.36, 1.3))
        eye(p, int(cx - r * 0.5), int(hy - 1), big=True)
        eye(p, int(cx + r * 0.22), int(hy - 1), big=True)
        p.px(int(cx), int(hy + r * 0.38), "hair_brown", 0)
    return p


def golem_body(s, stone, accent):
    """Heavy blocks: a broad chest, thick arms to the knees, short legs, a small head sunk in."""
    p = Part()
    cx = s["cx"]
    side = s["facing"] == "right"
    if side:
        return golem_side(s, stone, accent)
    for (name, lx, fy) in (s["legs"] if not side else [(n, kx, fy) for (n, kx, ky, fx, fy) in s["side_legs"]]):
        p.add("leg", stone, tube(lx, lx, s["hip"] - 3, fy - 1, 4.2 if side else 3.8, 3.8 if side else 3.4, 1.1))
        p.add("foot", stone, ell(lx + (1.5 if side else 0), fy - 0.6, 4.4, 2.0, 1.2))
    p.add("hips", stone, ell(cx, s["hip"] - 2, 7.5 if not side else 6.5, 4.0, 1.2))
    p.add("chest", stone, ell(cx + (0.8 if side else 0), s["sh"] + 4.5, (s["sh_w"] + 3.0) if not side else 8.6, 9.0, 1.4),
          lambda x, y, h: accent if abs(y - (s["sh"] + 8)) < 0.6 and h < 1.2 else None)
    arms = s["arms"] if not side else [("near", cx + 1.0, s["main"][0], s["main"][1])]
    for (name, ax, hx, hy2) in arms:
        sg = 1 if ax > cx else -1
        if side:
            sg = 0
        p.add("arm", stone, tube(ax + sg * 1.5, hx + sg * 2.0, s["sh"] + 1, hy2 + 3, 4.2 if side else 3.6, 3.6 if side else 3.2, 1.3))
        p.add("fist", stone, ell(hx + sg * 2.0, hy2 + 4, 4.2 if side else 3.8, 3.8 if side else 3.4, 1.3))
    for sg in ((-1, 1) if not side else (0,)):
        p.add("shoulder", stone, ell(cx + sg * (s["sh_w"] + 1.5) + (1.0 if side else 0), s["sh"] + 1.5, 5.0 if side else 4.4, 4.0 if side else 3.6, 1.6))
    return p


def golem_side(s, stone, accent):
    """In profile a golem leans forward: a deep chest over the hips, a hump of shoulder behind,
    and long arms that hang in front of it to the knees."""
    p = Part()
    cx = s["cx"]
    swing = s["main"][0] - (cx + 0.6)
    p.add("farm", stone, tube(cx + 4.0, cx + 6.5 - swing * 0.6, s["sh"] + 2, s["hand_y"] + 4, 3.6, 3.2, 1.0))
    p.add("ffist", stone, ell(cx + 6.5 - swing * 0.6, s["hand_y"] + 5, 3.8, 3.4, 1.1))
    for (name, kx, ky, fx, fy) in s["side_legs"]:
        x = cx + (kx - cx) * 1.25
        f = cx + (fx - cx) * 1.25
        p.add("leg", stone, tube(x, f, s["hip"] - 3, fy - 1, 4.6, 4.0, 1.1))
        p.add("foot", stone, ell(f + 2.0, fy - 0.8, 5.0, 2.2, 1.2))
    p.add("hips", stone, ell(cx - 0.5, s["hip"] - 2.5, 7.0, 4.5, 1.2))
    p.add("hump", stone, ell(cx - 3.5, s["sh"] + 2.0, 6.5, 5.5, 1.5))
    p.add("chest", stone, ell(cx + 2.5, s["sh"] + 5.5, 9.8, 9.2, 1.4),
          lambda x, y, h: accent if abs(y - (s["sh"] + 9)) < 0.6 and h < 1.2 else None)
    p.add("shoulder", stone, ell(cx + 2.0, s["sh"] + 1.5, 5.4, 4.4, 1.6))
    p.add("arm", stone, tube(cx + 2.5, cx + 7.5 + swing, s["sh"] + 2, s["hand_y"] + 4, 4.4, 3.8, 1.3))
    p.add("fist", stone, ell(cx + 7.5 + swing, s["hand_y"] + 5.5, 4.4, 4.0, 1.3))
    return p


def golem_head(s, stone):
    p = Part()
    cx, hy = s["cx"], s["head"] + 5
    if s["facing"] == "right":     # sunk forward between the shoulders
        p.add("head", stone, ell(cx + 6.0, hy + 2.5, 4.4, 4.0, 1.5))
        eye(p, int(cx + 8), int(hy + 1.5))
        return p
    p.add("head", stone, ell(cx, hy, 5.0, 4.2, 1.5))
    if s["facing"] == "down":
        eye(p, int(cx - 3), int(hy - 1))
        eye(p, int(cx + 1), int(hy - 1))
    return p


def spirit_body(s, cloth, glow):
    """A robe with nothing in it: no feet, a hood over a dark face, two pale eyes; it floats."""
    p = Part()
    cx = s["cx"]
    side = s["facing"] == "right"
    top, hem = s["sh"] - 1, s["foot"] - 3
    wv = lambda x, y, h: None
    p.add("robe", cloth, tube(cx, cx + (-1.5 if side else 0), top, hem, (s["sh_w"] - 0.5) if not side else 5.2,
                              (s["hip_w"] + 2.5) if not side else 6.4, 1.0))
    for i, dx in enumerate((-5, -1.5, 2, 5.5)):      # a ragged hem
        p.add("rag", cloth, ell(cx + dx * (0.7 if side else 1.0), hem + (1.2 if i % 2 else 0.4), 2.0, 2.2, 0.9))
    arms = s["arms"] if not side else [("near", cx + 0.6, s["main"][0], s["main"][1])]
    for (name, ax, hx, hy2) in arms:
        p.add("sleeve", cloth, tube(ax, hx, s["sh"] + 1, hy2, 2.8, 3.6, 1.3))
    return p


def spirit_head(s, cloth, glow):
    p = Part()
    cx, hy, r = s["cx"], s["head"], s["hr"]
    side = s["facing"] == "right"
    p.add("hood", cloth, ell(cx - (0.8 if side else 0), hy - 0.5, r + 1.4, r + 1.6, 1.6))
    if s["facing"] == "up":
        return p
    fx = cx + (2.0 if side else 0)
    p.add("face", "shadow" if "shadow" in g.MAT else "dleather", ell(fx, hy + 1.0, r * (0.55 if side else 0.78), r * 0.78, 0.4))
    xs = (int(fx),) if side else (int(cx - 3), int(cx + 2))
    for x in xs:
        p.px(x, int(hy + 1), glow, 6)
        p.px(x, int(hy + 2), glow, 4)
    return p


def horned_head(s, skin, horn="bone", ears=False, bald=True, hair=None):
    """The characters' round head in another skin, with horns or long ears."""
    p = gr.head_soft(s, skin, hair or skin) if not bald else gr.head_soft(s, skin, skin)
    cx, hy, r = s["cx"], s["head"], s["hr"]
    side = s["facing"] == "right"
    for sg in ((-1, 1) if not side else (-1,)):
        hx = cx + sg * r * 0.55 + (1.0 if side else 0)
        if horn:
            p.add("horn", horn, path([(hx, hy - r * 0.7), (hx + sg * 2.0, hy - r - 2.5), (hx + sg * 1.0, hy - r - 5.0)], 1.5, 1.8, 0.8))
        if ears:
            p.add("ear", skin, bar(cx + sg * r * 0.9, hy, cx + sg * (r + 4.0), hy - 3.0, 1.6, 1.3, 0.8))
    return p


def leafy_head(s, bark, leaf):
    p = Part()
    cx, hy, r = s["cx"], s["head"], s["hr"]
    p.add("head", bark, ell(cx, hy + 1, r * 0.9, r * 0.9, 1.4))
    for (dx, dy, rr) in ((-4, -5, 4.0), (3, -6, 4.2), (0, -9, 3.8), (-6, -1, 3.0), (6, -1, 3.0)):
        p.add("leaf", leaf, ell(cx + dx, hy + dy, rr, rr * 0.85, 1.2))
    if s["facing"] == "down":
        eye(p, int(cx - 3), int(hy + 1))
        eye(p, int(cx + 1), int(hy + 1))
    elif s["facing"] == "right":
        eye(p, int(cx + 3), int(hy + 1))
    return p


def biped_parts(P, s, mats):
    """{layer: Part} for one pose. P["kind"] picks the body; gear keys add the gear line's pieces."""
    kind = P.get("kind", "person")
    m = mats
    out = {}
    if kind == "skeleton":
        out["body"] = skel_body(s, m["main"])
        out["head"] = skull(s, m["main"])
    elif kind == "golem":
        out["body"] = golem_body(s, m["main"], m["accent"])
        out["head"] = golem_head(s, m["main"])
    elif kind == "spirit":
        out["body"] = spirit_body(s, m["main"], m["accent"])
        out["head"] = spirit_head(s, m["main"], m["accent"])
    elif kind == "flesh":     # ghouls, trolls, imps, giants, the drowned: a bare body in their own skin
        out["body"] = gr.bare(s, m["skin"])
        out["head"] = horned_head(s, m["skin"], P.get("horn"), P.get("ears", False), P.get("hair") is None,
                                  m.get("hair"))
    elif kind == "naga":
        out["body"] = naga_body(s, m["main"], m["pale"], P.get("robe"))
        out["head"] = naga_head(s, m["main"], P.get("hood"), P.get("crown", False))
    elif kind == "harpy":
        out["body"] = harpy_body(s, m["main"], "c_gulltips")
        out["head"] = gr.head_soft(s, "skin_soft", m.get("hair", "hair_grey"))
    elif kind == "ratman":
        out["body"] = ratman_body(s, m["main"], m["pale"], "c_rag")
        out["head"] = ratman_head(s, m["main"], m["pale"])
    elif kind == "plant":
        out["body"] = gr.bare(s, m["main"])
        out["head"] = leafy_head(s, m["main"], m["accent"])
    else:     # a person
        skin = m[P["skin_m"]] if "skin_m" in P else P.get("skin", "skin_soft")
        out["head"] = gr.head_soft(s, skin, P.get("hair", "hair_brown"), beard=P.get("beard", False))
    # the gear line's pieces, coloured by the creature's own materials
    for layer in ("body", "helmet", "shield", "weapon"):
        if layer in P:
            out[layer] = P[layer](s, m)
    return out


def biped(P, facing, step, mats):
    body = P.get("body_kind", "tall")
    s = g.pose(body, facing, POSE_STEP[step])
    if P.get("float"):
        bob = {None: 0, 0: -1, 1: 1}[step]
        for k_ in ("head", "neck", "sh", "waist", "hip", "hand_y", "foot"):
            s[k_] -= 3 + bob
        s["main"] = (s["main"][0], s["main"][1] - 3 - bob)
        s["off"] = (s["off"][0], s["off"][1] - 3 - bob)
    parts = biped_parts(P, s, mats)
    order = BIPED_ORDER["left" if s["near_shield"] else s["facing"]]
    return [parts[l] for l in order if l in parts], s["mirror"]


# -- the creatures' data, read from sim/data.gd ---------------------------------------------

def data_gd():
    """sim/data.gd, or the one WORLD_DATA names (another branch's, for creatures not on main yet)."""
    return os.environ.get("WORLD_DATA") or os.path.join(ROOT, "sim", "data.gd")


def npc_data():
    """{id: {"color", "boss", "name", "family"}} from Data.NPCS, without running the game."""
    import re
    src = open(data_gd()).read()
    start = src.index("const NPCS := {")
    end = src.index("\n}\n", start)
    out, cur = {}, None
    for line in src[start:end].splitlines():
        m = re.match(r'^\t"(\w+)": \{', line)
        if m:
            cur = m.group(1)
            out[cur] = {"boss": False}
            continue
        if cur is None:
            continue
        for key in ("color", "name", "family"):
            mm = re.search(r'"%s": "([^"]+)"' % key, line)
            if mm and key not in out[cur]:
                out[cur][key] = mm.group(1)
        if '"boss": true' in line:
            out[cur]["boss"] = True
    return out


# -- turning a recipe into frames ---------------------------------------------------------------

SHAPE_BOX = {"beast": (56, 56), "crawler": (56, 56), "serpent": (56, 56), "blob": (56, 56), "wisp": (56, 56),
             "drake": (DW, DH), "biped": (56, 80)}


def mats_for(cid, colour, P):
    m = {"main": cmat("c_" + cid, colour)}
    m["pale"] = cmat("c_%s_pale" % cid, P.get("pale_col") or _lighter(colour, 0.45))
    m["mark"] = cmat("c_%s_mark" % cid, P.get("mark_col") or _lighter(colour, 0.5), 0.3)
    m["wing"] = cmat("c_%s_wing" % cid, P.get("wing_col") or _darker(colour, 0.25))
    m["accent"] = cmat("c_%s_acc" % cid, P.get("accent_col") or _lighter(colour, 0.55), 0.5)
    m["skin"] = m["main"]
    if P.get("hair_col"):
        m["hair"] = cmat("c_%s_hair" % cid, P["hair_col"], 0.2, 0.9, "fur")
    return m


def creature_frame(cid, colour, spec, d, step):
    """One frame: d in d l r u, step None, 0 or 1."""
    shape, k, P = spec
    m = mats_for(cid, colour, P)
    facing = {"d": "down", "u": "up", "r": "right", "l": "right"}[d]
    w0, h0 = SHAPE_BOX[shape]
    FW, FH = frame_size(k, w0, h0)
    mirror = d == "l"
    if shape == "biped":
        parts, mirror = biped(P, {"d": "down", "u": "up", "r": "right", "l": "left"}[d], step, m)
        ax, ay = 28.0, 73.0
    else:
        fn = {"beast": lambda: beast(P, facing, step, m["main"], m["pale"]),
              "crawler": lambda: crawler(P, facing, step, m["main"], m["mark"]),
              "serpent": lambda: serpent(P, facing, step, m["main"], m["mark"]),
              "drake": lambda: drake(P, facing, step, m["main"], m["wing"], m["pale"]),
              "blob": lambda: blob(P, facing, step, m["main"], m["pale"]),
              "wisp": lambda: wisp(P, facing, step, m["main"], m["accent"]),
              "wagon": lambda: wagon(P, facing, step, m["main"], m["pale"])}[shape]
        parts = [fn()]
        ax, ay = (w0 / 2.0, h0 - 7.4)
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    bx, by = FW / 2.0, FH - (h0 - ay)
    for i, part in enumerate(parts):
        out.alpha_composite(render_at(scaled(part, k, ax, ay, bx, by), FW, FH, seed=i + 1))
    return out.transpose(Image.FLIP_LEFT_RIGHT) if mirror else out


def person(body, helmet=None, weapon=None, shield=None, **kw):
    P = {"kind": "person", "body": body}
    if helmet:
        P["helmet"] = helmet
    if weapon:
        P["weapon"] = weapon
    if shield:
        P["shield"] = shield
    P.update(kw)
    return P


SAMPLE2 = {
    "wolf": ("beast", 1.0, {}),
    "rat": ("beast", 0.75, dict(L=9, bh=4.6, legh=3.6, legr=1.5, hrx=4.2, hry=3.8, sn=3.2, ear="big", tail="thin")),
    "boar": ("beast", 1.0, dict(L=12, bh=7.4, legh=6.0, legr=2.3, hrx=5.4, hry=5.0, sn=3.6, tail="stub", tusk=True, mane=True, pale=False)),
    "lynx": ("beast", 0.95, dict(L=11, bh=5.6, legh=9.6, legr=1.9, hrx=5.0, hry=4.6, sn=2.2, tail="long")),
    "mountain_goat": ("beast", 1.0, dict(L=11, bh=6.4, legh=10, legr=1.9, hrx=4.6, hry=4.4, sn=3.4, tail="stub", horn="goat")),
    "brown_bear": ("beast", 1.3, dict(L=13, bh=8.6, legh=7.4, legr=3.2, hrx=6.2, hry=5.6, sn=3.0, ear="round", tail="stub", pale=False)),
    "dune_rhino": ("beast", 1.35, dict(L=13.5, bh=8.4, legh=6.8, legr=3.3, hrx=6.0, hry=5.2, sn=4.0, ear="round", tail="stub", horn="rhino", pale=False)),
    "spider": ("crawler", 1.0, dict(kind="spider")),
    "beetle": ("crawler", 0.85, dict(kind="beetle")),
    "shore_crab": ("crawler", 0.85, dict(kind="crab", leg=0.8)),
    "giant_scorpion": ("crawler", 1.1, dict(kind="scorpion", leg=0.9)),
    "adder": ("serpent", 0.9, {}),
    "sand_cobra": ("serpent", 1.0, dict(hood=True)),
    "salamander": ("serpent", 1.0, dict(legs=True, mark_col="f0c040")),
    "drake": ("drake", 1.0, {}),
    "rime_wyrm": ("drake", 1.5, {}),
    "bog_slime": ("blob", 1.0, dict(kind="slime")),
    "bull_toad": ("blob", 1.0, dict(kind="toad")),
    "walrus": ("blob", 1.2, dict(kind="walrus")),
    "marsh_wisp": ("wisp", 1.0, {}),
    "skeleton": ("biped", 1.0, dict(kind="skeleton", weapon=lambda s, m: gr.sword2(s, "iron", "iron", "leather", 24.0, 2.3))),
    "bone_knight": ("biped", 1.25, dict(kind="skeleton", body=lambda s, m: gr.plate_soft(s, "dsteel", "silver", "crimson"),
                                        helmet=lambda s, m: gr.helm_closed(s, "dsteel", "silver"),
                                        weapon=lambda s, m: gr.sword_one(s, "dsteel", "silver", "dleather", 33.0, 3.0, guard_w=7.0))),
    "rock_golem": ("biped", 1.25, dict(kind="golem")),
    "frost_giant": ("biped", 1.5, dict(kind="flesh", hair="w", hair_col="e6eef6",
                                       helmet=lambda s, m: gr.helm_soft(s, "steel", "silver", None),
                                       weapon=lambda s, m: gr.axe_soft(s, "steel", "wood", "silver", double=True, long=True, beard=False))),
    "wraith": ("biped", 1.0, dict(kind="spirit", float=True)),
    "fire_imp": ("biped", 0.8, dict(kind="flesh", horn="bone", ears=True, body_kind="short")),
    "rootwarden": ("biped", 1.5, dict(kind="plant", accent_col="4a7a30")),
    "bandit": ("biped", 1.0, person(lambda s, m: gr.leather_soft(s, m["main"], "dleather", "dleather", "dleather", "iron", hood=True),
                                    weapon=lambda s, m: gr.dagger_soft(s))),
    "merchant": ("biped", 1.0, person(lambda s, m: gr.robe_soft(s, m["main"], "crimson"), beard=True,
                                      helmet=lambda s, m: gr.cap_leather(s, "crimson", "brass", "crimson"))),
    "child": ("biped", 0.8, person(lambda s, m: gr.leather_soft(s, m["main"], "undyed", "dleather", "leather", "iron"),
                                   hair="hair_red", body_kind="short")),
}


def creature_sheet(table, out_name, data):
    """Every creature in `table`: a row each, four directions, standing then two steps."""
    z, pad = 2, 6
    rows = []
    for cid, spec in table.items():
        colour = data[cid]["color"]
        print("drawing", cid)
        frames = [creature_frame(cid, colour, spec, d, st) for d in "dlru" for st in STEPS3]
        rows.append((cid, spec, frames))
    gtiles = [grass(v) for v in range(4)]
    W_ = 120 + 12 * (max(f.width for _, _, fr in rows for f in fr) + 8) * z + pad
    H_ = sum((max(f.height for f in fr) + 8) * z + pad for _, _, fr in rows) + 30
    sheet = Image.new("RGB", (W_, H_), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 6), "B2 creatures: down, left, right, up; each standing, then two steps. Shown %dx; frame size under the name." % z,
           fill=(232, 220, 190))
    y = 30
    for cid, spec, frames in rows:
        ch = max(f.height for f in frames) + 8
        cellw = max(f.width for f in frames) + 8
        d.text((pad, y + 4), "%s\n%s, size %.2g\n%dx%d%s" % (cid, spec[0], spec[1], frames[0].width, frames[0].height,
                                                             "\nboss" if data[cid]["boss"] else ""), fill=(210, 198, 170))
        for i, f in enumerate(frames):
            bg = Image.new("RGBA", (cellw, ch))
            for ty in range(0, ch, T):
                for tx in range(0, cellw, T):
                    bg.paste(gtiles[vary(tx // T + i, ty // T) % 4], (tx, ty))
            shadow(bg, cellw / 2, ch - 4 - 3.0, f.width * 0.22, 2.6)
            bg.alpha_composite(f, ((cellw - f.width) // 2, ch - 4 - f.height + 3))
            sheet.paste(bg.resize((cellw * z, ch * z), Image.NEAREST), (120 + i * cellw * z, y))
        y += ch * z + pad
    out = os.path.join(OUT, out_name)
    sheet.save(out)
    print("wrote", os.path.relpath(out, ROOT), sheet.size)


def creatures_sample():
    creature_sheet(SAMPLE2, "creatures-sample.png", npc_data())


# -- a covered wagon, for the supply caravans ----------------------------------------------------

def wagon(P, facing, step, main, pale):
    """A two-wheeled cart under a cloth cover in its side's colour; the wheels turn a little."""
    p = Part()
    cx = CW / 2.0
    spoke = {None: 0, 0: 1, 1: 2}[step]

    def wheel(x, y, r):
        p.add("wheel", "darkwood" if "darkwood" in g.MAT else "wood", ell(x, y, r * 0.55, r, 1.1),
              lambda xx, yy, h, x=x, y=y: "iron" if h < 0.45 else ("wood" if int((yy - y) + spoke * 2) % 4 == 0 else None))

    if facing == "right":
        p.add("shaft", "wood", bar(cx + 12, G - 9, cx + 22, G - 8, 0.9, 1.0))
        p.add("bed", "wood", slab_box(cx - 13, G - 15, cx + 13, G - 8))
        p.add("cover", main, ell(cx, G - 17, 13.5, 9.5, 1.3), lambda x, y, h: pale if int(x) % 6 == 0 else None)
        p.add("hub", "wood", ell(cx - 1, G - 5.5, 5.4, 5.4, 1.0), lambda x, y, h: "iron" if h < 0.4 else None)
        p.add("axle", "iron", ell(cx - 1, G - 5.5, 1.2, 1.2, 1.5))
        for k_ in range(4):
            a = (k_ + spoke * 0.5) * math.pi / 4
            p.add("spoke", "wood", bar(cx - 1 - math.cos(a) * 4.4, G - 5.5 - math.sin(a) * 4.4,
                                        cx - 1 + math.cos(a) * 4.4, G - 5.5 + math.sin(a) * 4.4, 0.5, 1.4))
        return p
    p.add("bed", "wood", slab_box(cx - 10, G - 16, cx + 10, G - 7))
    for sg in (-1, 1):
        wheel(cx + sg * 11, G - 5.5, 5.5)
    p.add("cover", main, ell(cx, G - 18, 10.5, 9.0, 1.4), lambda x, y, h: pale if h < 0.55 else None)
    if facing == "down":
        p.add("shaft", "wood", bar(cx - 3, G - 8, cx - 3, G - 1, 0.9, 1.6))
        p.add("shaft2", "wood", bar(cx + 3, G - 8, cx + 3, G - 1, 0.9, 1.6))
        p.add("opening", "dleather", ell(cx, G - 15, 5.5, 5.0, 0.4))
    return p


def slab_box(x0, y0, x1, y1):
    return block(x0, y0, x1, y1, 0.8, 1.2)


SHAPE_BOX["wagon"] = (56, 56)


# -- every creature of Data.NPCS ----------------------------------------------------------------
#
# id: (shape, size, recipe). Sizes: a character is 1; bosses 1.25 to 1.9. The
# colours are not here: they come from the creature's own "color".

def _beast(base, k=None, **kw):
    shape, k0, P = SAMPLE2[base]
    P = dict(P)
    P.update(kw)
    return (shape, k if k is not None else k0, P)


def _w(fn):
    """A gear-line recipe as a creature layer: (s, mats) -> Part."""
    return fn


def _person(body, helmet=None, weapon=None, shield=None, hair=None, beard=False, k=1.0, body_kind="tall", **kw):
    P = person(body, helmet, weapon, shield, beard=beard, body_kind=body_kind, **kw)
    if hair:
        P["hair"] = hair
    return ("biped", k, P)


LEATHER = lambda s, m: gr.leather_soft(s, m["main"], "dleather", "dleather", "dleather", "iron")
LEATHER_HOOD = lambda s, m: gr.leather_soft(s, m["main"], "dleather", "dleather", "dleather", "iron", hood=True)
ROBE = lambda s, m: gr.robe_soft(s, m["main"], "pale")
ROBE_TRIM = lambda s, m: gr.robe_soft(s, m["main"], "brass", hem_trim="brass")
MAIL = lambda s, m: gr.mail_soft(s, "mail", "leather", "leather", "dleather", trim=None)
CAP = lambda s, m: gr.cap_leather(s)
HELM = lambda s, m: gr.helm_soft(s, "iron", None, None)
DAGGER = lambda s, m: gr.dagger_soft(s)
SWORD = lambda s, m: gr.sword2(s, "iron", "iron", "leather", 26.0, 2.3)
FINE_SWORD = lambda s, m: gr.sword2(s, "steel", "brass", "leather")
AXE = lambda s, m: gr.axe_soft(s, "iron", "wood")
STAFF = lambda s, m: gr.staff_soft(s, "wood")
BOW = lambda s, m: gr.bow_soft(s, "wood", 12.0, 3.2)
MACE = lambda s, m: gr.mace_soft(s, "iron", "iron")
ROUND = lambda s, m: gr.round_soft(s)


def plate(metal, trim, cape):
    return lambda s, m: gr.plate_soft(s, metal, trim, cape)


CREATURES = {
    # beasts
    "rat": SAMPLE2["rat"],
    "giant_rat": _beast("rat", 0.9),
    "rat_matron": _beast("rat", 1.3),
    "bone_rat": _beast("rat", 0.8, pale=False),
    "wolf": SAMPLE2["wolf"],
    "grey_wolf": _beast("wolf", 1.05),
    "frost_wolf": _beast("wolf", 1.05),
    "greymane": _beast("wolf", 1.3, mane=True),
    "snow_warg": _beast("wolf", 1.2, mane=True),
    "rime_hound": _beast("wolf", 1.15),
    "war_hound": _beast("wolf", 1.05, ear="round", tail="long"),
    "cinder_hound": _beast("wolf", 1.1, mane=True),
    "boar": SAMPLE2["boar"],
    "lynx": SAMPLE2["lynx"],
    "snow_leopard": _beast("lynx", 1.0),
    "dune_stalker": _beast("lynx", 1.05),
    "mountain_goat": SAMPLE2["mountain_goat"],
    "brown_bear": SAMPLE2["brown_bear"],
    "polar_bear": _beast("brown_bear", 1.4),
    "dune_rhino": SAMPLE2["dune_rhino"],
    # crawlers
    "spider": SAMPLE2["spider"],
    "cellar_spider": ("crawler", 0.8, dict(kind="spider", leg=1.15)),
    "web_lurker": ("crawler", 1.0, dict(kind="spider", leg=1.1)),
    "cave_weaver": ("crawler", 1.1, dict(kind="spider", leg=1.15)),
    "rime_crawler": ("crawler", 1.05, dict(kind="spider", leg=1.1)),
    "broodmother": ("crawler", 1.6, dict(kind="spider")),
    "beetle": SAMPLE2["beetle"],
    "carapace_beetle": ("crawler", 1.05, dict(kind="beetle")),
    "shore_crab": SAMPLE2["shore_crab"],
    "hermit_crab": ("crawler", 0.95, dict(kind="crab", leg=0.8)),
    "reef_crab": ("crawler", 1.05, dict(kind="crab", leg=0.8)),
    "giant_scorpion": SAMPLE2["giant_scorpion"],
    # serpents and lizards
    "adder": SAMPLE2["adder"],
    "marsh_viper": ("serpent", 1.0, {}),
    "sand_cobra": SAMPLE2["sand_cobra"],
    "basilisk": ("serpent", 1.2, dict(crest=True, mark_col="c8b440")),
    "sea_serpent": ("serpent", 1.4, dict(crest=True)),
    "leviathan": ("serpent", 1.9, dict(crest=True, hood=True)),
    "salamander": SAMPLE2["salamander"],
    # drakes
    "drake": SAMPLE2["drake"],
    "ice_wyvern": ("drake", 1.1, {}),
    "elder_drake": ("drake", 1.25, {}),
    "rime_wyrm": SAMPLE2["rime_wyrm"],
    "ashen_dragon": ("drake", 1.6, dict(wing_col="2a2224")),
    "obsidian_matriarch": ("drake", 1.6, dict(wing_col="4a2a5a", pale_col="6a4a7a")),
    # blobs and wisps
    "bog_slime": SAMPLE2["bog_slime"],
    "frost_slime": ("blob", 1.0, dict(kind="slime")),
    "bull_toad": SAMPLE2["bull_toad"],
    "walrus": SAMPLE2["walrus"],
    "marsh_wisp": SAMPLE2["marsh_wisp"],
    "frost_wisp": ("wisp", 1.0, {}),
    # the dead
    "skeleton": SAMPLE2["skeleton"],
    "rime_skeleton": ("biped", 1.0, dict(kind="skeleton", weapon=SWORD)),
    "bone_guard": ("biped", 1.05, dict(kind="skeleton", helmet=HELM, weapon=AXE, shield=ROUND)),
    "bone_knight": SAMPLE2["bone_knight"],
    "catacomb_warden": ("biped", 1.3, dict(kind="skeleton", body=lambda s, m: gr.plate_soft(s, "iron", "bone", "forest"),
                                           helmet=lambda s, m: gr.helm_soft(s, "iron", "bone", "forest"),
                                           weapon=lambda s, m: gr.sword_one(s, "iron", "bone", "dleather", 33.0, 3.0, guard_w=7.0))),
    "sand_king": ("biped", 1.4, dict(kind="skeleton", helmet=lambda s, m: gr.circlet(s, "w_gold", "gem_red", points=3),
                                     weapon=lambda s, m: gr.sword_one(s, "w_gold", "w_gold", "dleather", 30.0, 2.8, guard_w=6.0))),
    "ghoul": ("biped", 1.0, dict(kind="flesh")),
    "tomb_mummy": ("biped", 1.0, dict(kind="flesh")),
    "drowned_one": ("biped", 1.0, dict(kind="flesh", hair="w", hair_col="2a4a3a")),
    "wraith": SAMPLE2["wraith"],
    "barrow_wight": ("biped", 1.05, dict(kind="spirit", float=True)),
    "banshee": ("biped", 1.0, dict(kind="spirit", float=True)),
    "flame_wraith": ("biped", 1.1, dict(kind="spirit", float=True, accent_col="fff0a0")),
    # stone, wood, flesh of other kinds
    "rock_golem": SAMPLE2["rock_golem"],
    "ice_golem": ("biped", 1.3, dict(kind="golem")),
    "magma_golem": ("biped", 1.3, dict(kind="golem", accent_col="ffb040")),
    "stone_foreman": ("biped", 1.55, dict(kind="golem")),
    "thornback": ("biped", 1.1, dict(kind="plant", accent_col="5a7a30")),
    "rootwarden": SAMPLE2["rootwarden"],
    "snow_troll": ("biped", 1.35, dict(kind="flesh", ears=True, weapon=lambda s, m: gr.mace_soft(s, "wood", "wood"))),
    "frost_giant": SAMPLE2["frost_giant"],
    "ash_giant": ("biped", 1.5, dict(kind="flesh", hair="w", hair_col="2a2626",
                                     weapon=lambda s, m: gr.sword_one(s, "dsteel", "iron", "dleather", 33.0, 3.0, guard_w=7.0))),
    "fire_imp": SAMPLE2["fire_imp"],
    "infernal": ("biped", 1.35, dict(kind="flesh", horn="bone", weapon=lambda s, m: gr.axe_soft(s, "dsteel", "dleather", double=True))),
    "siren": _person(lambda s, m: gr.robe_soft(s, m["main"], "pale", skin=m["main"]), skin_m="main", hair="hair_brown"),
    # people who fight
    "bandit": SAMPLE2["bandit"],
    "bandit_archer": _person(LEATHER, CAP, BOW),
    "hedge_mage": _person(ROBE, None, STAFF, hair="hair_grey"),
    "smuggler": _person(LEATHER, CAP, DAGGER, hair="hair_red"),
    "highwayman": _person(LEATHER_HOOD, None, SWORD, beard=True),
    "deserter": _person(MAIL, HELM, SWORD),
    "winter_shaman": _person(ROBE_TRIM, None, STAFF, hair="hair_grey", beard=True),
    "cutthroat": _person(LEATHER, None, lambda s, m: gr.dagger_soft(s, "iron", "iron", "leather", 13.0, 2.4, curve=2.2, twin=True), hair="hair_red"),
    "powder_gunner": _person(LEATHER, CAP, MACE, beard=True),
    "corsair_captain": _person(lambda s, m: gr.leather_soft(s, m["main"], "dleather", "dleather", "dleather", "brass", halfcape="crimson"),
                               None, FINE_SWORD, beard=True),
    "concord_patrol": _person(MAIL, HELM, SWORD, lambda s, m: gr.round_soft(s, "blue", "iron", "iron")),
    "concord_soldier": _person(MAIL, lambda s, m: gr.helm_soft(s, "steel", "blue", None), SWORD, lambda s, m: gr.tower_soft(s, "blue")),
    "concord_guard": _person(plate("steel", "brass", "blue"), lambda s, m: gr.helm_soft(s, "steel", "brass", None), FINE_SWORD),
    "concord_captain": _person(plate("steel", "brass", "blue"), lambda s, m: gr.helm_soft(s, "steel", "brass", "blue"), FINE_SWORD,
                               lambda s, m: gr.round_soft(s, "blue", "brass", "brass")),
    "concord_general": _person(plate("silver", "brass", "blue"), lambda s, m: gr.helm_closed(s, "silver", "brass"),
                               lambda s, m: gr.sword_one(s, "steel", "brass", "leather", 33.0, 3.0, guard_w=7.0, gem="crystal"), k=1.1),
    "ember_raider": _person(LEATHER_HOOD, None, AXE),
    "ember_soldier": _person(MAIL, lambda s, m: gr.helm_soft(s, "dsteel", "crimson", None), AXE, lambda s, m: gr.round_soft(s, "crimson", "dsteel", "dsteel")),
    "host_guard": _person(plate("dsteel", "crimson", "crimson"), lambda s, m: gr.helm_soft(s, "dsteel", "crimson", None),
                          lambda s, m: gr.axe_soft(s, "dsteel", "dleather", double=True, long=True)),
    "ember_captain": _person(plate("dsteel", "brass", "crimson"), lambda s, m: gr.helm_soft(s, "dsteel", "brass", "crimson"),
                             lambda s, m: gr.axe_soft(s, "dsteel", "dleather", "brass", "brass", spike=True)),
    "ember_general": _person(plate("ashplate", "ember", "crimson"), lambda s, m: gr.helm_closed(s, "ashplate", "ember"),
                             lambda s, m: gr.sword_one(s, "dsteel", "ember", "dleather", 33.0, 3.0, guard_w=7.0, gem="gem_red"), k=1.1),
    "warlord": _person(plate("dsteel", "crimson", "crimson"), lambda s, m: gr.helm_closed(s, "dsteel", "crimson"),
                       lambda s, m: gr.axe_soft(s, "dsteel", "dleather", "silver", double=True, long=True), k=1.15),
    "marshal": _person(plate("steel", "silver", "blue"), lambda s, m: gr.helm_soft(s, "steel", "silver", "blue"), FINE_SWORD,
                       lambda s, m: gr.round_soft(s, "blue", "silver", "silver")),
    # townsfolk
    "merchant": SAMPLE2["merchant"],
    "banker": _person(ROBE_TRIM, None, None, hair="hair_grey"),
    "warden": _person(lambda s, m: gr.leather_soft(s, m["main"], "dleather", "dleather", "dleather", "iron", hood=True, halfcape="forest"),
                      None, SWORD),
    "smith": _person(LEATHER, None, lambda s, m: gr.mace_soft(s, "iron", "iron"), beard=True),
    "north_smith": _person(LEATHER, CAP, lambda s, m: gr.mace_soft(s, "iron", "iron"), beard=True, hair="hair_red"),
    "carpenter": _person(LEATHER, None, AXE, hair="hair_red"),
    "shipwright": _person(LEATHER, CAP, AXE, beard=True),
    "tailor": _person(ROBE, None, None, hair="hair_red"),
    "alchemist": _person(ROBE_TRIM, None, None, hair="hair_grey"),
    "cook": _person(lambda s, m: gr.robe_soft(s, "undyed", "pale"), None, None, beard=True),
    "ranger": _person(LEATHER_HOOD, None, BOW),
    "steward": _person(ROBE_TRIM, None, None),
    "concord_quartermaster": _person(MAIL, None, None, beard=True),
    "host_quartermaster": _person(MAIL, None, None, hair="hair_red"),
    "stable_master": _person(LEATHER, CAP, None),
    "trainer": _person(LEATHER, None, SWORD, lambda s, m: gr.round_soft(s)),
    "castaway_elder": _person(ROBE, None, STAFF, hair="hair_grey", beard=True),
    "free_speaker": _person(ROBE, None, STAFF, hair="hair_grey"),
    "pardoner": _person(ROBE_TRIM, None, None, hair="hair_grey", beard=True),
    "ember_confessor": _person(lambda s, m: gr.robe_soft(s, m["main"], "dleather", hem_trim="ember"), None, STAFF),
    "priest": _person(ROBE_TRIM, None, STAFF, hair="hair_grey"),
    "healer": _person(ROBE, None, None, hair="hair_red"),
    "harbour_master": _person(LEATHER, CAP, None, beard=True, hair="hair_grey"),
    "citizen": _person(LEATHER, None, None),
    "porter": _person(LEATHER, CAP, None, hair="hair_red"),
    "fisher": _person(LEATHER, CAP, None, beard=True),
    "child": SAMPLE2["child"],
    "caravan": ("wagon", 1.4, {}),
    "host_caravan": ("wagon", 1.4, {}),
}


# --- the Undercroft and the Bog Warrens (docs/MAPS.md 11; owner's yes, 2026-12-02) ---------------------

def ratman_head(s, fur, pale):
    """A rat's head on a man's shoulders: a long snout, big round ears, dark eyes, a pink nose."""
    p = Part()
    cx, cy, r, f = s["cx"], s["head"] + 1.5, s["hr"] * 1.15, s["facing"]
    dark = ("hair_brown", 0)
    p.add("neck", fur, tube(cx, cx, cy + r * 0.5, s["sh"] + 0.5, 3.4, 4.0, 1.2))
    if f == "up":
        for sg in (-1, 1):
            p.add("ear", fur, ell(cx + sg * r * 0.85, cy - r * 0.7, r * 0.5, r * 0.5, 1.2))
        p.add("head", fur, ell(cx, cy, r, r * 0.95, 1.4))
        return p
    if f == "right":
        p.add("earb", fur, ell(cx - r * 0.5, cy - r * 0.8, r * 0.45, r * 0.5, 1.2), lambda x, y, h: pale if h > 0.8 else None)
        p.add("head", fur, ell(cx, cy, r, r * 0.9, 1.4))
        p.add("snout", fur, ell(cx + r * 0.95, cy + r * 0.3, r * 0.75, r * 0.45, 1.3), lambda x, y, h: pale if y > cy + r * 0.45 else None)
        p.px(cx + r * 1.65, cy + r * 0.1, "gem_red", 5)
        eye(p, int(cx + r * 0.35), int(cy - r * 0.3))
        for k in (0, 1):
            p.px(cx + r * 1.3 + k, cy + r * 0.55, *dark)
        return p
    for sg in (-1, 1):
        p.add("ear", fur, ell(cx + sg * r * 0.95, cy - r * 0.65, r * 0.55, r * 0.55, 1.2), lambda x, y, h: pale if h > 0.85 else None)
    p.add("head", fur, ell(cx, cy, r, r * 0.92, 1.4))
    p.add("snout", pale, ell(cx, cy + r * 0.55, r * 0.5, r * 0.45, 1.5))
    p.px(cx - 0.5, cy + r * 0.75, "gem_red", 5)
    p.px(cx + 0.5, cy + r * 0.75, "gem_red", 5)
    eye(p, int(cx - r * 0.55), int(cy - r * 0.3))
    eye(p, int(cx + r * 0.35), int(cy - r * 0.3))
    for sg in (-1, 1):
        for k in range(3):
            p.px(cx + sg * (r * 0.55 + k), cy + r * 0.62 + (k % 2), *dark)
    return p


def ratman_body(s, fur, pale, rag):
    """A hunched, broad body in fur, a ragged loincloth, a long bare tail."""
    p = Part()
    cx = s["cx"]
    f = s["facing"]
    tail_pts = {"down": [(cx + 4, s["hip"]), (cx + 11, s["hip"] + 4), (cx + 14, s["foot"] - 2), (cx + 9, s["foot"] + 1)],
                "right": [(cx - 4, s["hip"]), (cx - 11, s["hip"] + 4), (cx - 15, s["foot"] - 2), (cx - 19, s["foot"])],
                "up": [(cx, s["hip"]), (cx + 3, s["hip"] + 6), (cx + 1, s["foot"] - 1), (cx + 6, s["foot"] + 1)]}[f]
    tail = Part().add("tail", pale, path(tail_pts, 1.6, 1.1, 0.6))
    body = gr.bare(s, fur)
    for i, (name, mat, form, trim) in enumerate(body.shapes):
        if name in ("shorts",):
            body.shapes[i] = (name, rag, form, lambda x, y, h: rag + "_lo" if int(x) % 4 == 0 and y > s["hip"] else None)
    if f != "up":     # a pale belly
        bx = cx + (1.0 if f == "right" else 0.0)
        body.add("belly", pale, ell(bx, (s["sh"] + s["waist"]) / 2 + 2, 4.2 if f != "right" else 3.0, 6.0, 1.3))
    if f == "up":
        body.shapes += tail.shapes
        return body
    body.shapes = tail.shapes + body.shapes
    return body


def witch_hat(s, cloth, band):
    """A tall, soft, crooked hat with a wide brim, its tip bent back."""
    p = Part()
    cx, cy, f = s["cx"], s["head"], s["facing"]
    lean = -1 if f == "right" else 1
    p.add("brim", cloth, ell(cx, cy - 4.0, 12.0, 3.2, 1.3))
    p.add("cone", cloth, path([(cx, cy - 6), (cx + lean * 1.5, cy - 13), (cx + lean * 4.5, cy - 19), (cx + lean * 8.5, cy - 20)], 6.0, 1.6, 0.85),
          lambda x, y, h: band if abs(y - (cy - 7.2)) < 0.8 else None)
    return p


cmat("c_bog_skin", "8c9670")
cmat("c_rag", "4a4a3a")
cmat("c_rag_lo", "34342a")

NEW_CREATURES = {
    "sewer_rat": ("beast", 0.85, dict(SAMPLE2["rat"][2])),
    "vault_guard": ("biped", 1.15, dict(kind="skeleton",
                                        body=lambda s, m: gr.mail_soft(s, "mail", "dleather", "dleather", m["main"], skin=m["main"]),
                                        helmet=lambda s, m: gr.helm_soft(s, "iron", None, None),
                                        weapon=lambda s, m: gr.sword2(s, "iron", "iron", "dleather", 26.0, 2.4),
                                        shield=lambda s, m: gr.tower_soft(s, "iron", "iron", cross=False))),
    "gutter_king": ("biped", 1.45, dict(kind="ratman", helmet=lambda s, m: gr.circlet(s, "brass", "gem_red", points=3),
                                        weapon=lambda s, m: gr.mace_soft(s, "iron", "iron"))),
    "bog_hag": ("biped", 0.95, person(lambda s, m: gr.robe_soft(s, m["main"], "dleather", skin="c_bog_skin"),
                                      weapon=lambda s, m: gr.staff_soft(s, "darkwood", knot=True), skin="c_bog_skin", hair="hair_grey")),
    "old_nettle": ("biped", 1.35, person(lambda s, m: gr.robe_soft(s, m["main"], "dleather", hem_trim="c_rag", mantle="c_rag",
                                                                    skin="c_bog_skin"),
                                         helmet=lambda s, m: witch_hat(s, "c_rag", "w_herb"),
                                         weapon=lambda s, m: gr.staff_soft(s, "darkwood", knot=True, claw="bone", gem="gem_red"),
                                         skin="c_bog_skin", hair="hair_grey")),
}
CREATURES.update(NEW_CREATURES)


def scroll_in_hand(s, paper="pale", caps="brass", seal="gem_red"):
    """A rolled scroll held in the main hand, half open, with a wax seal; the magician's sign."""
    p = Part()
    hx, hy = s["main"]
    side = s["facing"] == "right"
    if side:
        p.add("roll", paper, tube(hx + 1, hx + 1, hy - 7, hy + 5, 1.8, 1.8, 1.4), lambda x, y, h: caps if y < hy - 6 or y > hy + 4 else None)
        return p
    p.add("sheet", paper, block(hx - 5, hy - 3, hx + 1, hy + 7, 0.6, 0.6), lambda x, y, h: "undyed" if int(y) % 3 == 0 and h > 0.5 else None)
    p.add("roll", paper, bar(hx - 6, hy - 3.5, hx + 2, hy - 3.5, 1.7, 1.4), lambda x, y, h: caps if x < hx - 5 or x > hx + 1 else None)
    p.px(hx - 2, hy + 6, seal, 4)
    return p


def satchel(s, leather="leather", paper="pale"):
    """A satchel at the hip, scroll ends showing over its flap."""
    p = Part()
    cx = s["cx"]
    if s["facing"] == "up":
        return p
    x = s["off"][0] - (1 if s["facing"] != "right" else 3)
    y = s["hip"] - 2
    for k in range(3):
        p.add("scroll", paper, tube(x - 2 + k * 2, x - 2 + k * 2, y - 7 - (k % 2) * 2, y - 2, 0.9, 0.9, 1.4))
    p.add("bag", leather, block(x - 4, y - 3, x + 4, y + 5, 0.9, 1.4), lambda xx, yy, h: "brass" if abs(xx - x) < 0.8 and yy < y else None)
    return p


def magician_body(s, m):
    body = gr.robe_soft(s, m["main"], "brass", hem_trim="brass", mantle=m["accent"], mantle_trim="brass")
    body.shapes += satchel(s).shapes
    return body


CREATURES["magician"] = ("biped", 1.0, person(magician_body, weapon=lambda s, m: scroll_in_hand(s),
                                               hair="hair_grey", beard=True))


def new_creatures_sample():
    """The five creatures of the Undercroft and the Bog Warrens, for the owner."""
    data = npc_data()
    table = {cid: NEW_CREATURES[cid] for cid in NEW_CREATURES if cid in data}
    if len(table) < len(NEW_CREATURES):
        sys.exit("WORLD_DATA must name a sim/data.gd that has them (the maps branch): missing %s"
                 % [c for c in NEW_CREATURES if c not in data])
    creature_sheet(table, "creatures-new.png", data)


# --- round 2's creatures: the Wreckers' Cave, the Shoal Isles, the Coiled Temple (docs/MAPS.md 13) ------

LEGS = ("leg", "boot", "foot", "shin", "thigh", "shorts", "knee")


def naga_body(s, scales, belly, robe=None):
    """A serpent-folk body: a man's torso and arms on a long snake's tail that coils on the ground."""
    body = gr.bare(s, scales)
    body.shapes = [sh for sh in body.shapes if not any(k in sh[0] for k in LEGS)]
    cx, hip, ft = s["cx"], s["hip"], s["foot"]
    f = s["facing"]
    band = lambda x, y, h: belly if h > 1.1 else None
    tail = Part()
    if f == "right":
        pts = [(cx, hip - 2), (cx + 1, ft - 6), (cx - 6, ft - 2), (cx - 16, ft - 3), (cx - 22, ft - 8), (cx - 20, ft - 12)]
    elif f == "up":
        pts = [(cx, hip - 2), (cx - 1, ft - 6), (cx - 8, ft - 1), (cx - 16, ft - 2), (cx - 18, ft - 7)]
    else:
        pts = [(cx, hip - 2), (cx + 1, ft - 7), (cx + 9, ft - 2), (cx + 17, ft - 3), (cx + 19, ft - 9), (cx + 15, ft - 13)]
    tail.add("coil", scales, ell(cx, ft - 2.5, 10.0, 4.0, 1.0), band)
    tail.add("tail", scales, path(pts, 5.4, 1.4, 0.8), band)
    if robe:
        tail.add("skirt", robe, tube(cx, cx, hip - 4, hip + 5, 6.0, 7.5, 1.3), lambda x, y, h: "w_gold" if y > hip + 3.8 else None)
    if f == "up":
        body.shapes = body.shapes + tail.shapes
    else:
        body.shapes = tail.shapes + body.shapes
    return body


def naga_head(s, scales, hood=None, crown=False):
    """A smooth, hairless head with a snake's dark eyes; a cobra's hood behind it for the queen."""
    p = Part()
    cx, cy, r, f = s["cx"], s["head"], s["hr"], s["facing"]
    if hood and f != "right":
        p.add("hood", hood, ell(cx, cy + 2, r + 5.5, r + 4.0, 1.1), lambda x, y, h: "w_gold" if h < 0.4 else None)
    elif hood:
        p.add("hood", hood, ell(cx - 2, cy + 2, r * 0.7, r + 4.0, 1.1))
    p.add("neck", scales, tube(cx, cx, cy + r * 0.5, s["sh"] + 0.5, 2.8, 3.2, 1.2))
    if f == "right":
        p.add("head", scales, ell(cx + 1.0, cy, r * 0.95, r * 0.9, 1.4))
        p.add("snout", scales, ell(cx + r * 0.7, cy + r * 0.3, r * 0.45, r * 0.4, 1.4))
        eye(p, int(cx + r * 0.35), int(cy - r * 0.25))
    else:
        p.add("head", scales, ell(cx, cy, r * 0.95, r, 1.4), lambda x, y, h: scales if True else None)
        if f == "down":
            eye(p, int(cx - r * 0.5), int(cy - 0.5))
            eye(p, int(cx + r * 0.25), int(cy - 0.5))
            p.px(cx - 1, cy + r * 0.45, "hair_brown", 0)
            p.px(cx + 1, cy + r * 0.45, "hair_brown", 0)
    if crown:
        for k in range(5):
            x = cx - 4 + k * 2
            p.add("point", "w_gold", bar(x, cy - r + 1, x, cy - r - 3 - (k % 2) * 2, 0.8, 1.6, 0.7))
        p.add("band", "w_gold", bar(cx - 5, cy - r + 1.5, cx + 5, cy - r + 1.5, 1.0, 1.6))
    return p


def harpy_body(s, feathers, tips):
    """A gull-woman: a feathered body, grey-white wings with dark tips spread behind, bird's feet."""
    body = gr.bare(s, feathers)
    for i, (name, mat, form, trim) in enumerate(body.shapes):
        if name == "shorts":
            body.shapes[i] = (name, tips, form, trim)
    cx, sh = s["cx"], s["sh"]
    wings = Part()
    if s["facing"] == "right":
        wings.add("wing", feathers, wing((cx - 1, sh + 2), (cx - 10, sh - 18), (cx - 22, sh + 8)),
                  lambda x, y, h: tips if x < cx - 15 else None)
    else:
        for sg in (-1, 1):
            wings.add("wing", feathers, wing((cx + sg * 4, sh + 2), (cx + sg * 22, sh - 14), (cx + sg * 20, sh + 12)),
                      lambda x, y, h, sg=sg: tips if sg * (x - cx) > 16 else None)
    if s["facing"] == "up":
        body.shapes = body.shapes + wings.shapes
    else:
        body.shapes = wings.shapes + body.shapes
    return body


def lantern_pole(s):
    """The Lamplighter's false light: a long pole with a lit lantern hung from its crook."""
    p = Part()
    hx, hy = s["main"]
    top = s["head"] - 16
    p.add("pole", "darkwood", bar(hx, hy + 10, hx, top, 1.3, 1.2))
    p.add("crook", "darkwood", path([(hx, top), (hx + 3, top - 4), (hx + 7, top - 2)], 1.1, 1.2))
    p.add("chain", "iron", bar(hx + 7, top - 2, hx + 7, top + 3, 0.5, 1.4))
    p.add("lantern", "t_glow", block(hx + 4, top + 3, hx + 10, top + 12, 0.9, 1.0),
          lambda x, y, h: "iron" if abs(x - hx - 7) > 2.2 or y < top + 4.2 else None)
    return p


cmat("c_seaweed", "2a4a3a", 0.1, 0.6, "fur")
cmat("c_gulltips", "34343a")

ROUND2 = {
    "tide_crab": ("crawler", 1.0, dict(kind="crab", leg=0.85)),
    "shoal_crab": ("crawler", 1.15, dict(kind="crab", leg=0.9)),
    "wreck_looter": ("biped", 1.0, person(lambda s, m: gr.leather_soft(s, m["main"], "dleather", "dleather", "dleather", "iron"),
                                          helmet=lambda s, m: gr.cap_leather(s, "crimson", "iron", "crimson"),
                                          weapon=lambda s, m: gr.dagger_soft(s, "iron", "iron", "leather", 13.0, 2.4, curve=2.2),
                                          beard=True, hair="hair_red")),
    "drowned_sailor": ("biped", 1.0, dict(kind="flesh", hair="w", hair_col="2a4a3a",
                                          weapon=lambda s, m: gr.sword_one(s, "iron", "iron", "leather", 20.0, 2.5, guard_w=4.0))),
    "lamplighter": ("biped", 1.3, person(lambda s, m: gr.robe_soft(s, m["main"], "dleather", hem_trim="crimson", mantle="dleather"),
                                         weapon=lambda s, m: lantern_pole(s), hair="hair_red")),
    "gull_harpy": ("biped", 1.0, dict(kind="harpy", hair="w", hair_col="5a5a60")),
    "coilkin": ("biped", 1.05, dict(kind="naga", weapon=lambda s, m: gr.sword_one(s, "bone", "bone", "dleather", 24.0, 2.4, guard_w=4.0))),
    "coil_priestess": ("biped", 1.05, dict(kind="naga", robe="c_coil_priestess", hood="c_coil_priestess_acc",
                                           weapon=lambda s, m: gr.staff_soft(s, "darkwood", knot=True, gem="w_herb"))),
    "coiled_queen": ("biped", 1.55, dict(kind="naga", hood="c_coiled_queen_acc", crown=True,
                                         weapon=lambda s, m: gr.staff_soft(s, "w_gold", knot=False, claw="w_gold", gem="gem_red"))),
}
CREATURES.update(ROUND2)


def round2_sample():
    data = npc_data()
    missing = [c for c in ROUND2 if c not in data]
    if missing:
        sys.exit("WORLD_DATA must name a sim/data.gd with round 2's creatures (branch maps): missing %s" % missing)
    creature_sheet(dict(ROUND2), "creatures-round2.png", data)


def creatures():
    """Every creature: frames into assets/world/creatures/<id>/, an overview sheet and a listing."""
    data = npc_data()
    missing = [c for c in data if c not in CREATURES]
    extra = [c for c in CREATURES if c not in data]
    if missing and not sys.argv[2:]:
        sys.exit("Data.NPCS has creatures CREATURES does not draw: %s" % missing)
    if missing:
        print("note: no recipe yet for %s (skipped)" % missing)
    if extra:
        print("note: drawn but not in this sim/data.gd (another branch's?): %s" % extra)
    only = sys.argv[2:]
    base = os.path.join(ROOT, "assets", "world", "creatures")
    for i, cid in enumerate(data):
        if only and cid not in only:
            continue
        spec = CREATURES[cid]
        dest = os.path.join(base, cid)
        os.makedirs(dest, exist_ok=True)
        print("%3d/%d %s" % (i + 1, len(data), cid), flush=True)
        for d in "dlru":
            for n, st in enumerate(STEPS3):
                creature_frame(cid, data[cid]["color"], spec, d, st).save(os.path.join(dest, "%s_%d.png" % (d, n)))
    creatures_index(data)
    creatures_overview(data)


def creatures_index(data=None):
    """assets/world/creatures/index.json: for each creature, what the view needs to place it without
    reading pictures: the frame size, where the feet end, and the standing frame's drawn box."""
    import json
    data = data or npc_data()
    base = os.path.join(ROOT, "assets", "world", "creatures")
    out = {}
    ids = [c for c in data if os.path.exists(os.path.join(base, c, "d_0.png"))]
    skipped = [c for c in data if c not in ids]
    if skipped:
        print("note: no frames yet for %s (left out of index.json)" % skipped)
    ids += [cid for (cid, tid, land, sk) in skin_ids() if os.path.isdir(os.path.join(base, cid))]
    for cid in ids:
        im = Image.open(os.path.join(base, cid, "d_0.png"))
        x0, y0, x1, y1 = im.getbbox()
        boxes = [Image.open(os.path.join(base, cid, "%s_%d.png" % (d, n))).getbbox() for d in "dlru" for n in range(3)]
        out[cid] = {"frame": [im.width, im.height], "feet": im.height - 7, "top": y0, "bbox": [x0, y0, x1, y1],
                    "top_any": min(b[1] for b in boxes),
                    "bbox_any": [min(b[0] for b in boxes), min(b[1] for b in boxes),
                                 max(b[2] for b in boxes), max(b[3] for b in boxes)],
                    "boss": data[cid.split("@")[0]]["boss"]}
    with open(os.path.join(base, "index.json"), "w") as f:
        json.dump(out, f, indent=1, sort_keys=True)
        f.write("\n")
    print("wrote assets/world/creatures/index.json (%d entries)" % len(out))


def creatures_overview(data=None):
    """All creatures standing, facing down, at true size relative to each other; and the listing."""
    data = data or npc_data()
    base = os.path.join(ROOT, "assets", "world", "creatures")
    data = {c: v for c, v in data.items() if c in CREATURES and os.path.exists(os.path.join(base, c, "d_0.png"))}
    gt = [grass(v) for v in range(4)]
    z, cols, cw, lab = 2, 10, 100, 22
    pics = [(cid, Image.open(os.path.join(base, cid, "d_0.png"))) for cid in data]
    rows = [pics[i:i + cols] for i in range(0, len(pics), cols)]
    hts = [max(p.height for _, p in r) + 10 for r in rows]
    sheet = Image.new("RGB", (cols * cw * z + 16, sum((h + lab) * z for h in hts) + 40), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((8, 8), "B2: all %d creatures of Data.NPCS, standing, facing down, shown %dx (frames in assets/world/creatures/)" % (len(pics), z),
           fill=(232, 220, 190))
    y = 32
    for r, h in zip(rows, hts):
        for c, (cid, im) in enumerate(r):
            bg = w_tiled_bg(gt, cw, h)
            shadow(bg, cw / 2, h - 7, max(6, im.width * 0.2), 2.6)
            bg.alpha_composite(im.crop((max(0, (im.width - cw) // 2), 0, max(0, (im.width - cw) // 2) + min(cw, im.width), im.height)),
                               (max(0, (cw - im.width) // 2), h - 4 - im.height + 3))
            sheet.paste(bg.resize((cw * z, h * z), Image.NEAREST), (8 + c * cw * z, y + lab))
            d.text((8 + c * cw * z + 4, y + 6), cid + (" (boss)" if data[cid]["boss"] else ""), fill=(210, 198, 170))
        y += (h + lab) * z - lab
    sheet.save(os.path.join(OUT, "creatures.png"))
    print("wrote docs/world-art/creatures.png", sheet.size)
    lines = ["# Creatures (B2)", "",
             "Written by `python3 tools/world_art.py creatures` into `assets/world/creatures/<id>/`. Not used by the",
             "game yet (step B3). Each creature has 12 frames: `<d>_<n>.png`, d = d l r u, n = 0 standing, 1 and 2",
             "the two steps of the walk (the game's walk cycle is 1, 0, 2, 0).", "",
             "A frame is bottom-anchored like a character's: the feet end 7 rows above its bottom, and it is placed",
             "centred on its tile. Frames are at least 56 wide; larger creatures have larger frames.", "",
             "| Creature | Shape | Size | Frame |", "|---|---|---|---|"]
    for cid in data:
        shape, k, P = CREATURES[cid]
        im = Image.open(os.path.join(base, cid, "d_0.png"))
        kind = P.get("kind", "")
        lines.append("| %s%s | %s%s | %.2g | %dx%d |" % (cid, " (boss)" if data[cid]["boss"] else "", shape,
                                                       " (%s)" % kind if kind else "", k, im.width, im.height))
    sk_rows = [(cid, tid, land, sk) for (cid, tid, land, sk) in skin_ids() if os.path.isdir(os.path.join(base, cid))]
    if sk_rows:
        lines += ["", "## Region skins", "",
                  "A creature dressed for its region (`Data.REGION_SKINS`) has frames of its own, drawn from its",
                  "skin's colour (the tint's hue at the creature's own brightness) instead of a darkening tint:",
                  "`assets/world/creatures/<template>@<landmass>/`, the same 12 frames and the same size as the",
                  "plain creature, with its own entry in `index.json`.", "",
                  "| Folder | Skin | Colour |", "|---|---|---|"]
        for (cid, tid, land, sk) in sk_rows:
            lines.append("| %s | %s | %s |" % (cid, sk["name"], skin_colour(data[tid]["color"], sk["tint"])))
    lines += ["", "%d creatures and %d region skins, %d frames." % (len(data), len(sk_rows), 12 * (len(data) + len(sk_rows))), ""]
    open(os.path.join(OUT, "CREATURES.md"), "w").write("\n".join(lines))
    print("wrote docs/world-art/CREATURES.md")


def w_tiled_bg(tiles, w, h):
    bg = Image.new("RGBA", (w, h))
    for ty in range(0, h, T):
        for tx in range(0, w, T):
            bg.paste(tiles[vary(tx // T, ty // T) % 4], (tx, ty))
    return bg


# --- ground study: how to make figures stand out from the ground (analysis, not B1) -----------
#
# `python3 tools/world_art.py ground-study` draws docs/world-art/ground-study.png: one scene (a town
# square, a road, a field) four ways. Nothing here changes the B1 tiles.

def calm(im, k=0.5, shift=-0.5):
    """Pull every ground pixel toward its material's middle tone: the same palette, less contrast."""
    table = {}
    for name, (tones, _, _, _) in g.MAT.items():
        for i, c in enumerate(tones):
            table.setdefault(tuple(c), (name, i))
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, gg, b, a = px[x, y]
            hit = table.get((r, gg, b))
            if hit is None or a == 0:
                continue
            name, t = hit
            nt = int(math.floor(3 + (t - 3) * k + shift + 0.5))
            nt = max(0, min(6, nt))
            px[x, y] = tuple(g.MAT[name][0][nt]) + (a,)
    return out


def at_res(fn, res, *args):
    """Draw a tile at res times the pixels for the same 32-unit square."""
    global T
    old = T
    T = 32 * res
    try:
        return fn(*args)
    finally:
        T = old


def cobbles_res(v, res):
    """The B1 cobbles with every stone res times larger in pixels: the same stones, finer drawn."""
    rnd = random.Random(400 + v)
    off = 4 * res
    p = Part()
    p.add("mortar", "w_mortar", flat(0.1))
    n = 4
    for row in range(n):
        for col in range(n):
            cx = (col + 0.5) * T / n + (row % 2) * T / (2 * n) + rnd.uniform(-0.8, 0.8) * res
            cy = (row + 0.5) * T / n + rnd.uniform(-0.6, 0.6) * res
            rx, ry = rnd.uniform(3.3, 3.9) * res, rnd.uniform(2.9, 3.5) * res
            mat = "w_cobble2" if rnd.random() < 0.35 else "w_cobble"
            p.add("stone", mat, toroid(ell(cx, cy, rx, ry, 0.9 * res), cx, cy, off))
    return render_tile(p, off)


def grass_res(v, res):
    """Grass with its bumps grown to the same size on the ground and its blades kept fine."""
    rnd = random.Random(100 + v)
    bs = [(x * res, y * res, r * res, a) for (x, y, r, a) in bumps(rnd, 9, 4, 9, 0.5)]
    ph = 1.3

    def h(x, y):
        return bump_h(bs, x, y) + 0.08 * wsin(x, y, 2, 1, ph) + 0.06 * wsin(x, y, -1, 3, ph * 2)
    im = field(h, lambda x, y, hh: "w_grass", lambda px, py: 0.05 * res * wsin(px, py, 7 * res, 3 * res, ph) * wsin(px, py, 2 * res, 5 * res))
    for _ in range(rnd.randint(5, 8) * res * res * (2 if res > 1 else 1)):
        tuft(im, rnd.randrange(T), rnd.randrange(T), rnd)
    return im


def dirt_res(v, res):
    rnd = random.Random(200 + v)
    bs = [(x * res, y * res, r * res, a) for (x, y, r, a) in bumps(rnd, 14, 2.5, 6, 0.7)]

    def h(x, y):
        return bump_h(bs, x, y) + 0.05 * wsin(x, y, 3, 1)
    im = field(h, lambda x, y, hh: "w_road", lambda px, py: rnd.uniform(-0.05, 0.05))
    for _ in range(rnd.randint(3, 6) * res * res):
        pebble(im, rnd.randrange(T), rnd.randrange(T), rnd)
    return im


def loot_bag():
    p = Part()
    p.add("bag", "leather", ell(16, 22, 6.0, 5.2, 1.3))
    p.add("neck", "leather", ell(16, 16.5, 2.6, 1.8, 1.4))
    p.add("tie", "brass", bar(13.5, 17.5, 18.5, 17.5, 0.7, 1.5))
    im = render_at(p, T, T, seed=13)
    for (x, y) in ((22, 26), (24, 25), (23, 27)):
        im.putpixel((x, y), g.MAT["w_gold"][0][5] + (255,))
        im.putpixel((x + 1, y), g.MAT["w_gold"][0][3] + (255,))
    return im


def outlined(im, colour=(14, 12, 18)):
    """A dark rim one pixel wide round everything drawn in the frame."""
    out = Image.new("RGBA", (im.width + 2, im.height + 2))
    a = im.split()[3]
    for dx, dy in ((0, 1), (2, 1), (1, 0), (1, 2)):
        out.paste(Image.new("RGBA", im.size, colour + (255,)), (dx, dy), a)
    out.alpha_composite(im, (1, 1))
    return out


def ground_study():
    z = 2                     # the game shows the world at twice its units (ZOOM)
    cols, rows = 8, 5
    data = npc_data()
    hero = character()
    merchant = Image.open(os.path.join(ROOT, "assets", "world", "creatures", "merchant", "d_0.png"))
    citizen = Image.open(os.path.join(ROOT, "assets", "world", "creatures", "porter", "r_0.png"))
    wolf_f = Image.open(os.path.join(ROOT, "assets", "world", "creatures", "wolf", "r_0.png"))
    rat_f = Image.open(os.path.join(ROOT, "assets", "world", "creatures", "rat", "d_0.png"))
    bag = loot_bag()
    rock = render_at(stone_rock(16, 18, "w_stone", None, random.Random(1000)), T, T, seed=8)
    for (x, y) in ((11, 13), (18, 11), (21, 17), (14, 19)):
        rock.putpixel((x, y), g.MAT["w_rust"][0][5] + (255,))
        rock.putpixel((x + 1, y), g.MAT["w_rust"][0][4] + (255,))
    figures = [(merchant, 1, 2), (hero, 2, 3), (citizen, 0, 4), (wolf_f, 6, 2), (rat_f, 7, 1)]
    props = [(bag, 5, 3), (rock, 7, 3)]

    def kind(x):
        return "cobbles" if x < 4 else ("road" if x == 4 else "grass")

    def ground(treat):
        res = 2 if treat in ("fine", "fine_outline") else 1
        sets = {"cobbles": [cobbles(v) for v in range(4)] if treat == "now" else [at_res(cobbles_res, res, v, res) for v in range(4)],
                "road": [road(v) for v in range(4)] if treat == "now" else [at_res(dirt_res, res, v, res) for v in range(4)],
                "grass": [grass(v) for v in range(4)] if treat == "now" else [at_res(grass_res, res, v, res) for v in range(4)]}
        if treat != "now":     # finer ground keeps a little more of its contrast, or it turns to felt
            kk = 0.5 if res == 1 else 0.7
            sets = {k_: [calm(t, kk) for t in v_] for k_, v_ in sets.items()}
        if treat == "now":   # B1 as it is, with its flowers
            sets["grass"] = [grass(v) for v in range(4)]
        sc = Image.new("RGBA", (cols * T * z, rows * T * z))
        for y in range(rows):
            for x in range(cols):
                t = sets[kind(x)][vary(x, y) % 4]
                sc.paste(t.resize((T * z, T * z), Image.NEAREST) if t.width == T else t, (x * T * z, y * T * z))
        return sc

    def put_on(sc, im, tx, ty, treat, prop=False):
        if treat == "fine_outline":
            im = outlined(im)
        w, h = im.width * z, im.height * z
        big = im.resize((w, h), Image.NEAREST)
        if prop:
            x, y = tx * T * z, ty * T * z
            if treat != "now":
                shadow(sc, x + T * z / 2, y + T * z - 7 * z, 11 * z, 2.6 * z, 0.5)
            sc.alpha_composite(big, (int(x - (z if treat == "fine_outline" else 0)), int(y - (z if treat == "fine_outline" else 0))))
            return
        bb = im.getbbox()
        x = (tx * T + T / 2) * z - w / 2
        y = ((ty + 1) * T - 4) * z - bb[3] * z
        if treat != "now":
            shadow(sc, (tx * T + T / 2) * z, ((ty + 1) * T - 4.5) * z, max(8, (bb[2] - bb[0]) * 0.42) * z, 3.0 * z, 0.5)
        sc.alpha_composite(big, (int(x), int(y)))

    labels = {"now": "NOW: the B1 tiles as they are (no shadows)",
              "calm": "A: same 32 px tiles, calmer (half the contrast, a step darker), shadows under everything",
              "fine": "B: ground drawn at 64 px per tile (twice the detail), calmer, shadows",
              "fine_outline": "C: as B, plus a dark rim round every figure and object"}
    shots = []
    for treat in ("now", "calm", "fine", "fine_outline"):
        print("drawing", treat)
        sc = ground(treat)
        items = sorted([(f, x, y, False) for f, x, y in figures] + [(p_, x, y, True) for p_, x, y in props], key=lambda q: q[2])
        for (im, x, y, prop) in items:
            put_on(sc, im, x, y, treat, prop)
        shots.append((sc, labels[treat]))
    pad, lab = 12, 18
    w0, h0 = shots[0][0].size
    sheet = Image.new("RGB", (2 * w0 + 3 * pad, 2 * (h0 + lab) + 3 * pad + 20), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 6), "Ground study: one scene (town square, road, field) four ways, at the game's zoom. Figures and objects are the same in all four.",
           fill=(232, 220, 190))
    for i, (sc, t) in enumerate(shots):
        x = pad + (i % 2) * (w0 + pad)
        y = 26 + pad + (i // 2) * (h0 + lab + pad)
        d.text((x, y), t, fill=(210, 198, 170))
        sheet.paste(sc.convert("RGB"), (x, y + lab))
    sheet.save(os.path.join(OUT, "ground-study.png"))
    print("wrote docs/world-art/ground-study.png", sheet.size)


# --- B1, second version: the ground as ImperiumAO draws it (owner, 2026-12-01) ------------------
#
# docs/world-art/GROUND-STUDY.md 1b: the reference's ground is smooth, fine-grained and calm, about
# one picture pixel per screen pixel, one even value per place, and its detail is in objects. So:
#
# - every ground tile is drawn at 64 by 64 pixels for its 32-unit square (the view draws a tile
#   picture into that square whatever its size; at the game's 2x zoom that is one pixel per
#   screen pixel);
# - the ground has fine grain instead of the 4 by 4 checker: each pixel picks between two
#   neighbouring tones at random, in proportion, so there is no pattern;
# - its light is flattened: a gentle swell of value over the tile, little shading;
# - objects on a tile (ore, herb, stairs) keep the figures' density: drawn at 32 and shown 2x,
#   with a soft shadow made of the ground's own darker tones.
# Every colour still comes from a seven-tone material.

HD = 2          # picture pixels per world unit for ground


def narrow(src, lo, hi, name):
    """A ground material: seven tones packed between tone `lo` and tone `hi` of `src`, so the
    grain steps are small and the ground reads as one even, softly textured value."""
    tones = g.MAT[src][0]
    out = []
    for i in range(7):
        f = lo + (hi - lo) * i / 6.0
        k = min(5, int(f))
        t = f - k
        out.append(tuple(int(round(tones[k][c] + (tones[k + 1][c] - tones[k][c]) * t)) for c in range(3)))
    g.MAT[name] = (out, 0.0, 0.0, None)
    return name


# the ground's narrow ramps: (source material, from tone, to tone)
GROUND_RAMPS = {
    "g_grass": ("w_grass", 2.9, 5.0), "g_dirt": ("w_dirt", 2.2, 4.4), "g_road": ("w_road", 2.4, 4.6),
    "g_sand": ("w_sand", 2.4, 4.4), "g_snow": ("w_snow", 2.6, 4.6), "g_ash": ("w_ash", 1.8, 4.0),
    "g_water": ("w_water", 2.0, 4.6), "g_stone": ("w_stone", 2.2, 4.6), "g_stone2": ("w_cobble2", 2.2, 4.6),
    "g_crust": ("w_crust", 1.4, 4.0),
}
for _n, (_src, _lo, _hi) in GROUND_RAMPS.items():
    narrow(_src, _lo, _hi, _n)
FLAT = 0.573    # the shade a flat, unlit surface gets from `lit`


def grain(mat, s, rnd):
    """A shade 0..1 to one of the material's tones, choosing between the two nearest at random."""
    tones = g.MAT[mat][0]
    f = max(0.0, min(0.999, s)) * (len(tones) - 1)
    k = int(f)
    if rnd.random() < f - k:
        k += 1
    return tones[min(k, len(tones) - 1)]


def tile_noise(seed, cell):
    """Smooth noise that repeats every tile: random values on a grid of `cell` pixels, blended."""
    rnd = random.Random(seed)
    n = max(1, int(round(T / cell)))
    grid = [[rnd.uniform(-0.5, 0.5) for _ in range(n)] for _ in range(n)]

    def f(x, y):
        gx, gy = x / T * n, y / T * n
        x0, y0 = int(math.floor(gx)), int(math.floor(gy))
        tx, ty = gx - x0, gy - y0
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        a = grid[y0 % n][x0 % n] + (grid[y0 % n][(x0 + 1) % n] - grid[y0 % n][x0 % n]) * tx
        b = grid[(y0 + 1) % n][x0 % n] + (grid[(y0 + 1) % n][(x0 + 1) % n] - grid[(y0 + 1) % n][x0 % n]) * tx
        return a + (b - a) * ty
    return f


def cluster(mat, s, n, rnd):
    """A shade to a tone with the noise `n` deciding the in-between pixels: soft clumps, not static."""
    tones = g.MAT[mat][0]
    f = max(0.0, min(0.999, s)) * (len(tones) - 1) + n + rnd.uniform(-0.12, 0.12)
    return tones[max(0, min(len(tones) - 1, int(math.floor(f + 0.5))))]


def soft_field(seed, value, mat_fn, relief=0.35, bump_list=(), waves=(), patches=(), fine=0.0):
    """A smooth ground tile of T by T pixels (call inside at_res(..., HD)).

    value: the shade the ground sits at. relief: how much the light on its bumps shows.
    patches: (x, y, r, amount) soft areas a little lighter or darker, wrapping.
    waves: (a, b, phase, amount) faint repeating swells. fine: small random grain on top."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (T, T))

    def h(x, y):
        return bump_h(bump_list, x, y) + sum(am * wsin(x, y, a, b, ph) for (a, b, ph, am) in waves)
    e = 0.5
    n1, n2 = tile_noise(seed * 7 + 1, 2.0 * HD), tile_noise(seed * 7 + 2, 1.0 * HD)
    for py in range(T):
        for px in range(T):
            x, y = px + 0.5, py + 0.5
            dhx = (h(x + e, y) - h(x - e, y)) / (2 * e)
            dhy = (h(x, y + e) - h(x, y - e)) / (2 * e)
            s = value + (lit(dhx, dhy) - FLAT) * relief + bump_h(patches, x, y)
            grainy = (n1(x, y) * 1.1 + n2(x, y) * 0.9) * (1.0 + fine * 3)
            im.putpixel((px, py), cluster(mat_fn(x, y), s, grainy, rnd) + (255,))
    return im


def hd_patches(rnd, n, rmin, rmax, amount):
    return [(rnd.uniform(0, T), rnd.uniform(0, T), rnd.uniform(rmin, rmax) * HD, rnd.uniform(-amount, amount)) for _ in range(n)]


def speck(im, x, y, mat, tone, below=None):
    """One small mark: a pixel, and one a tone darker under it (light from above)."""
    put(im, x, y, mat, tone)
    if below is not None:
        put(im, x, y + 1, mat, below)


def hd_grass(v):
    rnd = random.Random(2100 + v)
    im = soft_field(2100 + v, 0.50, lambda x, y: "g_grass", 0.30,
                    bumps(rnd, 10, 5 * HD, 10 * HD, 0.35), [(2, 1, 1.3, 0.05)],
                    hd_patches(rnd, 7, 6, 14, 0.06), 0.07)
    for _ in range(26):        # fine blades a tone up, a shade down beside them: grain, not tufts
        x, y = rnd.randrange(T), rnd.randrange(T)
        speck(im, x, y, "g_grass", 6, 1)
    return im


def hd_dirt(v):
    rnd = random.Random(2200 + v)
    im = soft_field(2200 + v, 0.47, lambda x, y: "g_dirt", 0.35,
                    bumps(rnd, 16, 3 * HD, 7 * HD, 0.45), [], hd_patches(rnd, 6, 5, 12, 0.05), 0.08)
    for _ in range(5):
        x, y = rnd.randrange(T), rnd.randrange(T)
        put(im, x, y, "w_pebble", 4)
        put(im, x + 1, y, "w_pebble", 3)
        put(im, x, y + 1, "w_dirt", 2)
        put(im, x + 1, y + 1, "w_dirt", 2)
    return im


def hd_road(v):
    rnd = random.Random(2300 + v)
    im = soft_field(2300 + v, 0.52, lambda x, y: "g_road", 0.25,
                    bumps(rnd, 10, 5 * HD, 9 * HD, 0.3), [], hd_patches(rnd, 5, 6, 14, 0.04), 0.06)
    for _ in range(7):
        x, y = rnd.randrange(T), rnd.randrange(T)
        put(im, x, y, "w_pebble", 4)
        put(im, x, y + 1, "w_road", 2)
    return im


def hd_sand(v):
    rnd = random.Random(2400 + v)
    return soft_field(2400 + v, 0.50, lambda x, y: "g_sand", 0.30,
                      bumps(rnd, 6, 8 * HD, 14 * HD, 0.25), [(1, 4, 0.7, 0.05)], hd_patches(rnd, 5, 8, 16, 0.04), 0.05)


def hd_snow(v):
    rnd = random.Random(2500 + v)
    im = soft_field(2500 + v, 0.52, lambda x, y: "g_snow", 0.35,
                    bumps(rnd, 8, 6 * HD, 12 * HD, 0.35), [], hd_patches(rnd, 5, 8, 16, 0.04), 0.04)
    for _ in range(6):
        put(im, rnd.randrange(T), rnd.randrange(T), "g_snow", 6)
    return im


def hd_ash(v):
    rnd = random.Random(2600 + v)
    im = soft_field(2600 + v, 0.45, lambda x, y: "g_ash", 0.30,
                    bumps(rnd, 12, 3 * HD, 8 * HD, 0.4), [], hd_patches(rnd, 6, 6, 14, 0.06), 0.10)
    for _ in range(1 if v % 2 else 2):
        x, y = rnd.randrange(T), rnd.randrange(T)
        put(im, x, y, "ember", 4)
        put(im, x + 1, y, "ember", 2)
    return im


def sdf_box(dx, dy, hw, hh, r):
    """Signed distance to a rounded rectangle centred at the origin: below 0 inside."""
    qx, qy = abs(dx) - hw + r, abs(dy) - hh + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def hd_stones(seed, rows, cols, mats, base, joint, stagger=0.5, gap=1.0, rnd_size=0.12, value_jitter=0.04, round_k=0.45):
    """Set stones: each an even value, its joints only a shade darker, no highlight per stone."""
    rnd = random.Random(seed)
    stones = []
    ch, cw = T / rows, T / cols
    for r in range(rows):
        for c in range(cols):
            cx = (c + 0.5 + (r % 2) * stagger) * cw + rnd.uniform(-0.6, 0.6) * HD
            cy = (r + 0.5) * ch + rnd.uniform(-0.4, 0.4) * HD
            hw = cw / 2 - gap * HD / 2 - rnd.uniform(0, rnd_size) * cw / 2
            hh = ch / 2 - gap * HD / 2 - rnd.uniform(0, rnd_size) * ch / 2
            stones.append((cx, cy, hw, hh, min(hw, hh) * round_k, rnd.choice(mats), base + rnd.uniform(-value_jitter, value_jitter)))
    im = Image.new("RGBA", (T, T))
    for py in range(T):
        for px in range(T):
            x, y = px + 0.5, py + 0.5
            best = None
            for (cx, cy, hw, hh, rr, mat, val) in stones:
                d = sdf_box(wd(x, cx), wd(y, cy), hw, hh, rr)
                if best is None or d < best[0]:
                    best = (d, mat, val, cx, cy)
            d, mat, val, cx, cy = best
            if d < 0:
                # the stone's face: even, a breath lighter toward the upper left, a shade darker near its edge
                s = val - 0.02 * (wd(x, cx) + wd(y, cy)) / (T / rows) + (0.03 if d < -1.5 * HD else -0.03)
                im.putpixel((px, py), grain(mat, s, rnd) + (255,))
            else:      # the joint: the stone's own material, a shade or two darker
                im.putpixel((px, py), grain(mat, joint, rnd) + (255,))
    return im


def hd_floor(v):
    """Cobbles: small grey stones, joints a shade darker, no highlight on each stone."""
    return hd_stones(2700 + v, 5, 5, ("g_stone", "g_stone", "g_stone2"), 0.55, 0.30)


def hd_wall(v):
    """Dressed stone in three courses: a wall keeps more contrast than the ground, as an obstacle."""
    im = hd_stones(2800 + v, 3, 3, ("g_stone", "g_stone", "g_stone2"), 0.58, 0.12, stagger=0.5, gap=1.4, rnd_size=0.04,
                   value_jitter=0.06)
    # the top edge of each course catches the light, the bottom one is in shade
    out = im.copy()
    for py in range(T):
        for px in range(T):
            ry = py % (T // 3)
            if ry in (2, 3):
                c = im.getpixel((px, py))
                out.putpixel((px, py), shift_tone(c, +1))
            elif ry in (T // 3 - 3, T // 3 - 4):
                out.putpixel((px, py), shift_tone(im.getpixel((px, py)), -1))
    return out


_TONE_OF = {}


def shift_tone(c, by):
    """The same material, `by` tones lighter (or darker); unchanged if the colour is in no material."""
    if not _TONE_OF:
        for name, (tones, _, _, _) in g.MAT.items():
            for i, t in enumerate(tones):
                _TONE_OF.setdefault(tuple(t), (name, i))
    hit = _TONE_OF.get(tuple(c[:3]))
    if hit is None:
        return c
    name, i = hit
    return tuple(g.MAT[name][0][max(0, min(6, i + by))]) + (c[3],)


def hd_water(frame, v=0):
    """Deep water: slow darker clouds drifting, fine grain, a few soft glints moved each frame."""
    rnd = random.Random(2900 + v)
    clouds = hd_patches(rnd, 8, 8, 18, 0.09)
    ph = math.pi * frame
    clouds = [(x + frame * 3 * HD, y + frame * 1 * HD, r, a) for (x, y, r, a) in clouds]
    im = soft_field(2900 + v + 10 * frame, 0.48, lambda x, y: "g_water", 0.4, [],
                    [(1, 2, ph, 0.05), (-2, 3, ph * 0.5 + 1, 0.04)], clouds, 0.04)
    for i in range(5):
        x, y = rnd.randrange(T), rnd.randrange(T)
        x += frame * 5
        n = rnd.choice((3, 4, 5))
        for dx in range(n):
            put(im, x + dx, y, "g_water", 6 if 0 < dx < n - 1 else 5)
    return im


def hd_lava(frame, v=0):
    """A dark crust over a slow glow; the glow moves a step each frame."""
    rnd = random.Random(3000 + v)
    plates = bumps(rnd, 9, 5 * HD, 9 * HD, 1.0)
    ph = math.pi * frame

    def h(x, y):
        return bump_h(plates, x, y) + 0.25 * wsin(x, y, 1, 2, ph * 0.5) + 0.12 * wsin(x, y, 2, -1, ph)
    im = Image.new("RGBA", (T, T))
    for py in range(T):
        for px in range(T):
            x, y = px + 0.5, py + 0.5
            hh = h(x, y)
            if hh > 0.12:
                im.putpixel((px, py), grain("g_crust", 0.42 + 0.08 * min(1, hh), rnd) + (255,))
            else:
                im.putpixel((px, py), grain("ember", 0.42 + 0.25 * min(1.0, max(0.0, 0.12 - hh) * 3), rnd) + (255,))
    return im


def soft_shadow(im, cx, cy, rx, ry, depth=2):
    """A shadow made of the ground's own darker tones, deepest in the middle."""
    out = im.copy()
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if 0 <= x < im.width and 0 <= y < im.height:
                d = math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
                if d < 1:
                    out.putpixel((x, y), shift_tone(im.getpixel((x, y)), -(1 if d > 0.55 else depth)))
    return out


def on_ground(ground, obj, shadow=(16, 50, 22, 6)):
    """An object drawn at the figures' density (32, shown 2x) on a clear 64-pixel tile, with a soft
    see-through shadow under it. The view draws the ground below (the nearest walkable
    neighbour's, owner 2026-12-02), as it does for trees. `ground` is kept for the sheet only."""
    big = obj.resize((T, T), Image.NEAREST) if obj.width != T else obj
    out = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    if shadow:
        cx, cy, rx, ry = shadow[:4]
        for y in range(T):
            for x in range(T):
                d = math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
                if d < 1:
                    out.putpixel((x, y), (0, 0, 0, int(255 * 0.5 * min(1.0, (1 - d) * 2.0))))
    out.alpha_composite(big)
    return out


def hd_ore(fleck, ground_fn, v=0):
    rnd = random.Random(1000 + v + len(fleck or ""))
    rock = render_at(stone_rock(16, 18, "w_stone", None, rnd), 32, 32, seed=8 + v)
    for (x, y) in ((11, 13), (18, 11), (21, 17), (14, 19), (9, 18), (17, 22)):
        if rock.getpixel((x, y))[3] and rock.getpixel((x + 1, y + 1))[3]:
            rock.putpixel((x, y), g.MAT[fleck][0][5] + (255,))
            rock.putpixel((x + 1, y), g.MAT[fleck][0][4] + (255,))
            rock.putpixel((x, y + 1), g.MAT[fleck][0][3] + (255,))
            rock.putpixel((x + 1, y + 1), g.MAT[fleck][0][1] + (255,))
    return on_ground(ground_fn(v), rock, (34, 51, 25, 6))


def hd_herb(v):
    rnd = random.Random(1100 + v)
    p = Part()
    for (x, y) in ((10, 22), (16, 18), (22, 22), (13, 26), (19, 26), (16, 23)):
        x += rnd.uniform(-1, 1)
        p.add("leaf", "w_herb", ell(x, y, 3.6, 2.8, 1.3))
    p.add("stem", "w_herb", bar(12, 21, 12, 16, 0.6, 1.5))
    p.add("stem", "w_herb", bar(21, 21, 21, 15, 0.6, 1.5))
    p.add("bloom", "gem_red", ell(12, 15.5, 2.2, 2.0, 1.6))
    p.add("bloom", "blue", ell(21, 14.5, 2.2, 2.0, 1.6))
    plant = render_at(p, 32, 32, seed=9)
    return on_ground(hd_grass(v), plant, (34, 54, 22, 5))


def hd_stairs(up):
    """Stairs are a thing you use: drawn at the figures' density, as in B1, shown 2x."""
    old = T
    return stairs(up).resize((old, old), Image.NEAREST)


def tiles_hd():
    """B1 again, in the reference's direction: every tile 64 by 64 into assets/world/."""
    dest = os.path.join(ROOT, "assets", "world")
    os.makedirs(dest, exist_ok=True)
    out = {}

    def save(name, im):
        assert im.size == (64, 64), (name, im.size)
        im.save(os.path.join(dest, name + ".png"))
        out[name] = im

    def at64(fn, *a):
        return at_res(fn, HD, *a)

    print("drawing the ground at 64 pixels a tile")
    for kind, fn, n in (("grass", hd_grass, 4), ("dirt", hd_dirt, 4), ("road", hd_road, 4), ("sand", hd_sand, 4),
                        ("snow", hd_snow, 4), ("ash", hd_ash, 4), ("floor", hd_floor, 4), ("wall", hd_wall, 2),
                        ("herb", hd_herb, 2)):
        for v in range(n):
            save("%s_%d" % (kind, v), at64(fn, v))
    for kind, fn in (("water", hd_water), ("lava", hd_lava)):
        for fr in (0, 1):
            for v in (0, 1):
                save("%s_%d_%d" % (kind, fr, v), at64(fn, fr, v))
    save("stairs", at64(hd_stairs, False))
    save("stairs_up", at64(hd_stairs, True))
    for (name, fleck, gfn) in (("ore", "w_rust", hd_grass), ("bronze_ore", "w_copper", hd_floor),
                               ("silver_ore", "silver", hd_floor), ("gold_ore", "w_gold", hd_floor)):
        save(name, at64(hd_ore, fleck, gfn))
    print("wrote %d tiles of 64 by 64 into assets/world/" % len(out))
    tiles_hd_sheet(out)
    return out


def tiles_hd_sheet(t):
    """docs/world-art/tiles.png and TILES.md for the 64-pixel tiles: every tile at the game's
    size (one picture pixel per screen pixel), then a corner of the world with figures in it."""
    z = 2
    pad, lab = 10, 16
    sets = {}
    for name in sorted(t):
        base = name.rsplit("_", 1)[0] if name[-1].isdigit() and name.count("_") >= 1 else name
        if name.startswith(("water_", "lava_")):
            base = name.split("_")[0]
        sets.setdefault(base, []).append(name)
    order = ["grass", "dirt", "road", "sand", "snow", "ash", "floor", "wall", "water", "lava", "herb",
             "stairs", "stairs_up", "ore", "bronze_ore", "silver_ore", "gold_ore"]
    rows = []
    for k in order:
        names = sets.get(k, [])
        if names:
            rows.append((k, names))
    # a strip per set: each tile, then (for ground) a 3 by 2 field of it to judge the repeat
    strips = []
    for k, names in rows:
        pics = [t[n] for n in names]
        field_ = Image.new("RGBA", (3 * 64, 2 * 64))
        for y in range(2):
            for x in range(3):
                field_.paste(pics[vary(x, y) % len(pics)], (x * 64, y * 64))
        w_ = len(pics) * 70 + (3 * 64 + 10 if len(pics) > 1 else 0)
        st = Image.new("RGBA", (w_, 128), (12, 11, 13, 255))
        for i, p_ in enumerate(pics):
            if p_.getpixel((0, 0))[3] == 0:      # a see-through object tile: shown on a ground
                under = t["floor_0"] if "_ore" in names[i] else t["grass_0"]
                bgp = under.copy()
                bgp.alpha_composite(p_)
                p_ = bgp
            st.paste(p_, (i * 70, 32))
        if len(pics) > 1:
            st.paste(field_, (len(pics) * 70 + 10, 0))
        strips.append((st, "%s: %s" % (k, ", ".join(names))))
    # the corner of the world, at the game's zoom: 64 screen pixels a tile, figures shown 2x
    cols, rws = 12, 7
    lay = {}
    for y in range(rws):
        for x in range(cols):
            lay[(x, y)] = "grass_%d" % (vary(x, y) % 4)
    for y in range(rws):
        lay[(6, y)] = "road_%d" % (vary(6, y) % 4)
    for y in range(0, 4):
        for x in range(0, 6):
            lay[(x, y)] = "floor_%d" % (vary(x, y) % 4)
    for x in range(0, 6):
        lay[(x, 0)] = "wall_%d" % (x % 2)
    lay[(2, 0)] = "stairs"
    for y in range(4, 7):
        for x in range(9, 12):
            lay[(x, y)] = "water_0_%d" % (vary(x, y) % 2)
    for x in range(9, 12):
        lay[(x, 3)] = "sand_%d" % (vary(x, 3) % 4)
    for y in range(0, 3):
        for x in range(9, 12):
            lay[(x, y)] = "snow_%d" % (vary(x, y) % 4)
    lay[(8, 5)] = "ore"
    lay[(7, 3)] = "herb_0"
    scene = Image.new("RGBA", (cols * 64, rws * 64))
    for (x, y), n in lay.items():
        if n in ("ore", "herb_0", "herb_1"):      # clear round the object: the ground goes under it
            scene.paste(t["grass_%d" % (vary(x, y) % 4)], (x * 64, y * 64))
            scene.alpha_composite(t[n], (x * 64, y * 64))
        else:
            scene.paste(t[n], (x * 64, y * 64))

    def place(im, tx, ty, shadow_w=None):
        bb = im.getbbox()
        w_, h_ = im.width * z, im.height * z
        x = (tx * 32 + 16) * z - w_ / 2
        y = ((ty + 1) * 32 - 4) * z - bb[3] * z
        sw = shadow_w or max(8, (bb[2] - bb[0]) * 0.42)
        shadow(scene, (tx * 32 + 16) * z, ((ty + 1) * 32 - 4.5) * z, sw * z, 3.0 * z, 0.5)
        scene.alpha_composite(im.resize((w_, h_), Image.NEAREST), (int(x), int(y)))
    cre = os.path.join(ROOT, "assets", "world", "creatures")
    things = [(Image.open(os.path.join(cre, "merchant", "d_0.png")), 1, 2), (character(), 3, 3),
              (Image.open(os.path.join(cre, "porter", "r_0.png")), 4, 1), (Image.open(os.path.join(cre, "citizen", "l_0.png")), 6, 4),
              (Image.open(os.path.join(cre, "wolf", "r_0.png")), 7, 5), (Image.open(os.path.join(cre, "rat", "d_0.png")), 8, 2),
              (Image.open(os.path.join(cre, "frost_wolf", "d_0.png")), 10, 1), (Image.open(os.path.join(cre, "spider", "d_0.png")), 4, 5)]
    for (im, x, y) in sorted(things, key=lambda q: q[2]):
        place(im, x, y)
    for (pic, x, y) in ((tree(), 7, 1), (pine(), 11, 2)):
        shadow(scene, (x * 32 + 17) * z, ((y + 1) * 32 - 4) * z, 12 * z, 3.5 * z, 0.5)
        scene.alpha_composite(pic.resize((pic.width * z, pic.height * z), Image.NEAREST),
                              (int((x * 32 + 16) * z - pic.width), int((y + 1) * 32 * z - pic.height * z)))
    blocks = strips + [(scene, "In place, at the game's zoom (a made-up corner). Shadows under figures as the view will draw them (line A).")]
    W_ = max(b.width for b, _ in blocks) + 2 * pad
    H_ = 28 + sum(b.height + lab + pad for b, _ in blocks)
    sheet = Image.new("RGB", (W_, H_), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 8), "B1, second version: tiles of 64 by 64 for each 32-unit square, shown at the game's size. "
                     "Smooth, fine and calm, in the reference's direction (GROUND-STUDY.md 1b).", fill=(232, 220, 190))
    y = 28
    for b, tx in blocks:
        d.text((pad, y), tx, fill=(210, 198, 170))
        sheet.paste(b.convert("RGB"), (pad, y + lab))
        y += b.height + lab + pad
    sheet.save(os.path.join(OUT, "tiles.png"))
    print("wrote docs/world-art/tiles.png", sheet.size)
    lines = ["# World tiles (B1, second version)", "",
             "Written by `python3 tools/world_art.py tiles` into `assets/world/`. Redrawn on 2026-12-01 in",
             "the reference's direction (`GROUND-STUDY.md` 1b, owner's choice: B with shadows).", "",
             "**Every tile is 64 by 64 pixels for its 32-unit square.** The view draws a tile picture into the",
             "square whatever its size; at the game's 2x zoom that is one picture pixel per screen pixel.",
             "Names and counts are unchanged, so the view's table (`WORLD_TILES`) needs no change.", "",
             "Ground is smooth and fine (narrow seven-tone ramps, soft grain, no checker), calm, and repeats",
             "without a seam. Things you use on a tile (ore, herb, stairs) keep the figures' density (drawn",
             "at 32, shown 2x). **Ore and herb tiles are clear round the rock or plant**, with a soft",
             "see-through shadow under it: the view draws the ground below, the nearest walkable",
             "neighbour's (owner, 2026-12-02), as it does for trees. Stairs carry their own stone frame.", "",
             "Water and lava: `<kind>_<frame>_<v>`, the frame by the clock, the variation by the position",
             "hash. Others: `<kind>_<v>` by the position hash, `((x * 73856093) ^ (y * 19349663))`.", "",
             "Trees (`tree_0`, `tree_1`, `pine_0`, `pine_1`) stay props of 48 by 64 at the figures' density.", "",
             "| Set | Files |", "|---|---|"]
    for k, names in rows:
        lines.append("| %s | %s |" % (k, ", ".join("`%s.png`" % n for n in names)))
    lines += ["", "%d tiles of 64 by 64, plus the four tree props." % len(t), ""]
    open(os.path.join(OUT, "TILES.md"), "w").write("\n".join(lines))
    print("wrote docs/world-art/TILES.md")


# --- region skins: a creature drawn in its region's colour, not darkened by a tint -------------------
#
# Data.REGION_SKINS gives some creatures a name and a "tint" in a region (the Ember Wolf in the
# ash lands). Today the view multiplies the frame by the tint, which darkens everything, eyes and
# skin included. Instead each skinned creature can be drawn from a colour of its own: the tint's
# hue and saturation, at the brightness of the creature's own colour, so a skin reads as the same
# creature in another coat. `python3 tools/world_art.py skins-sample` draws three for the owner.

import colorsys   # noqa: E402


def region_skins():
    """{landmass: {template: {"name", "tint"}}} read from sim/data.gd."""
    import re
    src = open(data_gd()).read()
    start = src.index("const REGION_SKINS := {")
    end = src.index("\n}\n", start)
    out, land = {}, None
    for line in src[start:end].splitlines():
        m = re.match(r'^\t"(\w+)": \{', line)
        if m:
            land = m.group(1)
            out[land] = {}
            continue
        for t, name, tint in re.findall(r'"(\w+)": \{"name": "([^"]+)", "tint": "(\w{6})"\}', line):
            out[land][t] = {"name": name, "tint": tint}
    return out


def skin_colour(base, tint):
    """The tint's hue and saturation at the base colour's lightness (a little more colour than the tint);
    a dark tint also darkens."""
    def hls(h):
        return colorsys.rgb_to_hls(*(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)))
    bh, bl, bs = hls(base)
    th, tl, ts = hls(tint)
    # a light tint keeps the creature's brightness; a dark one (Blackmane, Soot Rat) darkens it, as its name says
    light = bl * 0.95 + tl * 0.05 if tl >= 0.55 else bl * tl * 1.1
    r, g_, b = colorsys.hls_to_rgb(th, light, min(0.6, max(ts * 1.25, 0.22)))
    return "%02x%02x%02x" % (int(r * 255), int(g_ * 255), int(b * 255))


def skin_ids():
    """[(folder id, template, landmass, skin)] for every region skin of Data.REGION_SKINS."""
    out = []
    for land, by in region_skins().items():
        for tid, sk in by.items():
            out.append(("%s@%s" % (tid, land), tid, land, sk))
    return out


def skins():
    """Every region skin drawn in its own colour: 12 frames each into assets/world/creatures/<template>@<landmass>/."""
    data = npc_data()
    base = os.path.join(ROOT, "assets", "world", "creatures")
    todo = skin_ids()
    for i, (cid, tid, land, sk) in enumerate(todo):
        dest = os.path.join(base, cid)
        os.makedirs(dest, exist_ok=True)
        colour = skin_colour(data[tid]["color"], sk["tint"])
        print("%2d/%d %s (%s, %s)" % (i + 1, len(todo), cid, sk["name"], colour), flush=True)
        for d in "dlru":
            for n, st in enumerate(STEPS3):
                creature_frame(cid, colour, CREATURES[tid], d, st).save(os.path.join(dest, "%s_%d.png" % (d, n)))
    creatures_index(data)
    creatures_overview(data)


def multiply(im, tint):
    t = tuple(int(tint[i:i + 2], 16) for i in (0, 2, 4))
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g_, b, a = px[x, y]
            if a:
                px[x, y] = (r * t[0] // 255, g_ * t[1] // 255, b * t[2] // 255, a)
    return out


def skins_sample():
    data = npc_data()
    skins = region_skins()
    picks = [("grounds_cinderfall", "wolf"), ("grounds_saltmere", "spider"), ("grounds_saltmere", "bandit")]
    z, pad, lab = 3, 10, 30
    gt = [at_res(hd_grass, HD, v) for v in range(4)]
    cells = []
    for land, tid in picks:
        sk = skins[land][tid]
        base = data[tid]["color"]
        new_col = skin_colour(base, sk["tint"])
        spec = CREATURES[tid]
        cid = "%s@%s" % (tid, land)
        row = []
        for d in ("d", "r"):
            plain = creature_frame(tid, base, spec, d, None)
            row.append((plain, "%s (plain, %s)" % (data[tid]["name"], base)))
            row.append((multiply(plain, sk["tint"]), "%s now: tint %s multiplied" % (sk["name"], sk["tint"])))
            row.append((creature_frame(cid, new_col, spec, d, None), "%s proposed: drawn in %s" % (sk["name"], new_col)))
        cells.append(row)
    cw = max(f.width for r in cells for f, _ in r)
    ch = max(f.height for r in cells for f, _ in r)
    W_ = pad + 6 * (cw * z + pad)
    H_ = 30 + len(cells) * (ch * z + lab + pad)
    sheet = Image.new("RGB", (W_, H_), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 8), "Region skins: the plain creature, the skin as the view tints it today, and the skin drawn from its own colour "
                     "(facing down, then right). Shown %dx." % z, fill=(232, 220, 190))
    y = 30
    for r in cells:
        for i, (f, t) in enumerate(r):
            x = pad + i * (cw * z + pad)
            bg = Image.new("RGBA", (cw, ch))
            for ty in range(0, ch, 32):
                for tx in range(0, cw, 32):
                    bg.paste(gt[vary(tx // 32, ty // 32) % 4].resize((32, 32), Image.NEAREST), (tx, ty))
            bb = f.getbbox()
            shadow(bg, cw / 2, ch - 7.5, max(8, (bb[2] - bb[0]) * 0.42), 3.0, 0.5)
            bg.alpha_composite(f, ((cw - f.width) // 2, ch - f.height))
            sheet.paste(bg.resize((cw * z, ch * z), Image.NEAREST).convert("RGB"), (x, y + lab))
            d.text((x, y + 2), t.replace(": ", ":\n", 1), fill=(210, 198, 170))
        y += ch * z + lab + pad
    sheet.save(os.path.join(OUT, "skins-sample.png"))
    print("wrote docs/world-art/skins-sample.png", sheet.size)


# --- the big trees (docs/MAPS.md 4; owner, 2026-12-02) ------------------------------------------------
#
# Written in world units (a tile is 32, a character about 49 tall) around the trunk's foot, the
# "base" point, and drawn at the ground's density: 2 pixels a unit. A crown is many clumps, each lit
# from the upper left by the renderer, and the whole crown a step darker toward the lower right
# (three leaf materials by a clump's place). The gaps between clumps take the material's darkest
# tones, which gives the depth. `python3 tools/world_art.py trees-sample` draws the first round.

TREE_RES = 2


def _soft(src, name, dither):
    tones, shine, _, _ = g.MAT[src]
    g.MAT[name] = (tones, shine, dither, None)
    return name


def _shifted(src, name, by, dither):
    """The same ramp moved `by` tones darker (negative) or lighter, its ends held."""
    tones = g.MAT[src][0]
    g.MAT[name] = ([tones[max(0, min(6, i + by))] for i in range(7)], g.MAT[src][1], dither, None)
    return name


_shifted("w_leaf", "t_leaf_hi", 1, 0.45)
_soft("w_leaf", "t_leaf", 0.45)
_shifted("w_leaf", "t_leaf_lo", -1, 0.45)
_soft("w_pine", "t_pine", 0.45)
_shifted("w_pine", "t_pine_lo", -1, 0.45)
_soft("w_bark", "t_bark", 0.5)
g.MAT["t_snow"] = (ramp("5a6a80", "7a8aa0", "98a8bc", "b2c0d0", "c8d4e0", "d8e2ea", "e6ecf2"), 0.15, 0.35, None)


def leaf_for(x, y, cx, cy, rx, ry):
    """The crown is one ball lit from the upper left: lighter clumps there, darker lower right."""
    d = (x - cx) / rx * 0.55 + (y - cy) / ry * 0.65
    return "t_leaf_hi" if d < -0.35 else ("t_leaf_lo" if d > 0.3 else "t_leaf")


def crown(p, rnd, ccx, ccy, crx, cry, step, rmin, rmax, open_w=9.0, specks=14):
    """A crown of clumps on a jittered grid over an ellipse: a dark core, rim clumps smaller,
    the lower middle left open over the trunk, a few pale specks toward the light."""
    p.add("core", "t_leaf_lo", ell(ccx, ccy + 2, crx * 0.78, cry * 0.74, 0.9))
    clumps = []
    yy = ccy - cry
    while yy <= ccy + cry:
        xx = ccx - crx
        while xx <= ccx + crx:
            x, y = xx + rnd.uniform(-step / 3, step / 3), yy + rnd.uniform(-step / 3, step / 3)
            e = ((x - ccx) / crx) ** 2 + ((y - ccy) / cry) ** 2
            if e < 1.0 and not (y > ccy + cry * 0.55 and abs(x - ccx) < open_w):
                rr = rnd.uniform(rmin, rmax) * (0.8 if e > 0.65 else 1.0)
                clumps.append((x, y, rr * rnd.uniform(1.0, 1.15), rr))
            xx += step
        yy += step * 0.85
    for (x, y, rx, ry) in sorted(clumps, key=lambda c: c[1]):
        p.add("clump", leaf_for(x, y, ccx, ccy, crx, cry), ell(x, y, rx, ry, 1.3))
    for _ in range(specks):
        x, y = ccx + rnd.uniform(-crx, crx * 0.3), ccy + rnd.uniform(-cry, cry * 0.2)
        if ((x - ccx) / crx) ** 2 + ((y - ccy) / cry) ** 2 < 0.7:
            p.px(x, y, "t_leaf_hi", 6)


def broadleaf(seed=1, w=96, h=112):
    """A round leafy tree about two figures tall: a slim trunk with two boughs, a lumpy crown."""
    rnd = random.Random(seed)
    p = Part()
    bx, by = w / 2.0, h - 5.0
    ccx, ccy, crx, cry = bx, 50.0, 40.0, 36.0
    p.add("root", "t_bark", ell(bx, by - 1, 8.0, 3.0, 0.7))
    p.add("trunk", "t_bark", path([(bx - 1, by), (bx + 1.5, by - 22), (bx - 0.5, by - 44)], 5.0, 1.3, 0.35))
    p.add("bough", "t_bark", path([(bx, by - 28), (bx - 10, by - 40), (bx - 18, by - 50)], 2.6, 1.1, 0.6))
    p.add("bough2", "t_bark", path([(bx + 1, by - 34), (bx + 12, by - 46), (bx + 19, by - 56)], 2.4, 1.1, 0.6))
    p.add("core", "t_leaf_lo", ell(ccx, ccy + 2, crx * 0.78, cry * 0.74, 0.9))   # the dark inside of the crown
    clumps = []
    step = 12.0                                 # clumps on a jittered grid over the crown, the rim ones smaller
    yy = ccy - cry
    while yy <= ccy + cry:
        xx = ccx - crx
        while xx <= ccx + crx:
            x, y = xx + rnd.uniform(-4, 4), yy + rnd.uniform(-4, 4)
            e = ((x - ccx) / crx) ** 2 + ((y - ccy) / cry) ** 2
            if e < 1.0 and not (y > ccy + cry * 0.55 and abs(x - ccx) < 9):   # the lower middle stays open over the trunk
                rr = rnd.uniform(7.5, 10.5) * (0.8 if e > 0.65 else 1.0)
                clumps.append((x, y, rr * rnd.uniform(1.0, 1.15), rr))
            xx += step
        yy += step * 0.85
    for (x, y, rx, ry) in sorted(clumps, key=lambda c: c[1]):
        p.add("clump", leaf_for(x, y, ccx, ccy, crx, cry), ell(x, y, rx, ry, 1.3))
    for _ in range(14):                          # a few pale specks where light comes through, upper left
        x, y = ccx + rnd.uniform(-crx, crx * 0.3), ccy + rnd.uniform(-cry, cry * 0.2)
        if ((x - ccx) / crx) ** 2 + ((y - ccy) / cry) ** 2 < 0.7:
            p.px(x, y, "t_leaf_hi", 6)
    return p, (w, h), (bx, by)


def tier(cx, y0, y1, w, droop=2.0, ragged=1.6):
    """A pine's tier: narrow at the top, wide and ragged at the drooping lower edge."""
    def f(x, y):
        dx = x - cx
        edge = y1 - droop * (dx / max(w, 0.1)) ** 2 + ragged * abs(math.sin(dx * 0.9))
        if y < y0 or y > edge:
            return -1
        t = (y - y0) / (y1 - y0)
        ww = w * min(1.0, t ** 0.8)
        d = abs(dx) / max(ww, 0.01)
        return (1 - 0.7 * d * d) * (0.8 + 0.4 * t) if d < 1 else -1
    return f


def pine_big(seed=1, snow=False, w=56, h=112):
    """A narrow cone of six drooping tiers, nearly black green; with snow, a cap on each tier."""
    rnd = random.Random(seed)
    p = Part()
    bx, by = w / 2.0, h - 5.0
    p.add("trunk", "t_bark", tube(bx, bx, by - 20, by, 2.6, 3.4, 1.2))
    if snow:
        p.add("drift", "t_snow", ell(bx + 1, by - 0.5, 12.0, 3.2, 0.5))
    tops = [(6, 30, 7), (18, 46, 11), (30, 62, 15), (44, 78, 19), (58, 94, 23), (72, by - 6, 26)]
    for i, (y0, y1, ww) in enumerate(reversed(tops)):          # the lowest tier first: those above cover it
        mat = "t_pine_lo" if i < 2 else "t_pine"
        form = tier(bx + rnd.uniform(-0.6, 0.6), y0, y1, ww)
        trim = None
        if snow:
            def trim(x, y, hh, y0=y0, y1=y1, ww=ww):
                t = (y - y0) / (y1 - y0)
                wave = 0.06 * math.sin(x * 0.8 + y0)
                # snow on the tier's upper face (seen as its upper band), more of it toward the light
                lim = 0.62 + wave - 0.10 * (x - bx) / ww
                return "t_snow" if t < lim else None
        p.add("tier", mat, form, trim)
    p.add("spike", "t_snow" if snow else "t_pine", bar(bx, 10, bx + 0.5, 0.5, 1.6, 1.4, 0.9))
    return p, (w, h), (bx, by)


def landmark(seed=7, w=224, h=256):
    """The town's great tree: a trunk of twisted strands (under 40 units wide), roots over the grass,
    a broad crown of many clumps."""
    rnd = random.Random(seed)
    p = Part()
    bx, by = w / 2.0, h - 8.0
    for i in range(7):                                   # roots snaking out, thin at their tips
        a = math.pi * (0.95 + 1.1 * i / 6.0) + rnd.uniform(-0.15, 0.15)
        a = a % (2 * math.pi)
        L = rnd.uniform(26, 44)
        pts = [(bx + math.cos(a) * 8, by - 2)]
        for k in range(1, 4):
            r = 8 + L * k / 3.0
            pts.append((bx + math.cos(a + rnd.uniform(-0.25, 0.25)) * r * 1.2, by - 2 + math.sin(a) * r * 0.35 + rnd.uniform(-2, 2)))
        if pts[-1][1] < by - 10:
            continue
        p.add("root", "t_bark", path(pts, 4.2, 1.0, 0.85))
    for k in range(4):                                   # twisted strands, together under 40 units
        off = (k - 1.5) * 6.0
        pts = [(bx + off * 1.3, by), (bx + off * 0.6 + 4 * math.sin(k), by - 40), (bx + off * 0.9 - 3, by - 80), (bx + off * 1.6, by - 112)]
        p.add("strand", "t_bark", path(pts, 6.0, 1.3, 0.3))
    for side in (-1, 1):
        p.add("bough", "t_bark", path([(bx + side * 4, by - 96), (bx + side * 30, by - 130), (bx + side * 52, by - 150)], 5.0, 1.2, 0.6))
    crown(p, rnd, bx, 104.0, 100.0, 80.0, 17.0, 11.0, 15.0, open_w=16.0, specks=40)
    return p, (w, h), (bx, by)


def draw_tree(recipe, ss=None):
    """Render a tree at TREE_RES pixels a unit; returns the picture and its base point in pixels."""
    part, (w, h), (bx, by) = recipe
    old_ss = g.SS
    if ss:
        g.SS = ss
    try:
        im = render_at(scaled(part, TREE_RES, 0, 0, 0, 0), w * TREE_RES, h * TREE_RES, seed=5)
    finally:
        g.SS = old_ss
    return soften(im), (bx * TREE_RES, by * TREE_RES)


def trees_sample():
    """One broadleaf, one pine, one snowy pine and the landmark, each beside a character, at the game's zoom."""
    import time
    z = 2       # screen pixels per unit: tiles and trees are drawn 1:1, figures 2x
    t0 = time.time()
    oak, oak_base = draw_tree(broadleaf(3))
    fir, fir_base = draw_tree(pine_big(4))
    sfir, sfir_base = draw_tree(pine_big(5, snow=True))
    print("small trees in %.0f s" % (time.time() - t0), flush=True)
    great, great_base = draw_tree(landmark(7), ss=2)
    print("all trees in %.0f s" % (time.time() - t0), flush=True)
    hero = character()
    young = tree()
    gr_ = [at_res(hd_grass, HD, v) for v in range(4)]
    sn_ = [at_res(hd_snow, HD, v) for v in range(4)]
    pv_ = [at_res(hd_floor, HD, v) for v in range(4)]
    cols, rows = 26, 11
    sc = Image.new("RGBA", (cols * 64, rows * 64))
    for y in range(rows):
        for x in range(cols):
            tiles_ = sn_ if 9 <= x <= 13 else (pv_ if x >= 15 else gr_)
            sc.paste(tiles_[vary(x, y) % 4], (x * 64, y * 64))
    for y in range(5, 10):                       # the landmark's own grass island in the paving
        for x in range(17, 24):
            sc.paste(gr_[vary(x, y) % 4], (x * 64, y * 64))

    def shadow_of(img, base, tx, ty, wide):
        # the view's tree shadow (line A): soft, to the lower right, the crown squashed
        cx = (tx * 32 + 16) * z + wide * 0.25
        cy = ((ty + 1) * 32 - 4) * z
        shadow(sc, cx, cy, wide * 0.42, wide * 0.12, 0.45)

    def put_tree(img, base, tx, ty):
        shadow_of(img, base, tx, ty, img.width)
        x = (tx * 32 + 16) * z - base[0]
        y = ((ty + 1) * 32 - 4) * z - base[1]
        sc.alpha_composite(img, (int(x), int(y)))

    def put_fig(img, tx, ty):
        bb = img.getbbox()
        w_, h_ = img.width * z, img.height * z
        shadow(sc, (tx * 32 + 16) * z, ((ty + 1) * 32 - 4.5) * z, max(8, (bb[2] - bb[0]) * 0.42) * z, 3.0 * z, 0.5)
        sc.alpha_composite(img.resize((w_, h_), Image.NEAREST), (int((tx * 32 + 16) * z - w_ / 2), int(((ty + 1) * 32 - 4) * z - bb[3] * z)))

    items = [("t", oak, oak_base, 2, 6), ("f", hero, None, 4, 6), ("t", young, (young.width / 2, young.height - 5), 6, 6),
             ("t", fir, fir_base, 7, 7), ("t", sfir, sfir_base, 10, 6), ("t", sfir, sfir_base, 12, 8), ("f", hero, None, 11, 9),
             ("t", great, great_base, 20, 8), ("f", hero, None, 23, 9)]
    for kind, img, base, tx, ty in sorted(items, key=lambda q: q[4]):
        if kind == "t":
            if img is young:     # today's tree, kept as the young tree: shown 2x like the figures
                big = img.resize((img.width * z, img.height * z), Image.NEAREST)
                put_tree(big, (base[0] * z, base[1] * z), tx, ty)
            else:
                put_tree(img, base, tx, ty)
        else:
            put_fig(img, tx, ty)
    sheet = Image.new("RGB", (sc.width + 20, sc.height + 44), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "Trees, first sample (MAPS.md 4): broadleaf 96x112, today's tree kept as the young tree, pine 56x112, "
                    "snowy pine, and the landmark 224x256 (trunk under 40 units). At the game's zoom, beside a character.",
           fill=(232, 220, 190))
    d.text((10, 24), "Trees drawn at 2 px a unit like the ground; figures at 1 px shown 2x. Shadows to the lower right "
                     "as the view would draw them (line A).", fill=(210, 198, 170))
    sheet.paste(sc.convert("RGB"), (10, 40))
    sheet.save(os.path.join(OUT, "trees-sample.png"))
    print("wrote docs/world-art/trees-sample.png", sheet.size)


# --- town props (docs/MAPS.md 5 and 6; the Maps line's format) ------------------------------------------
#
# Each recipe returns (Part, (w, h) in units, (bx, by) base point in units): the base point is the
# anchor tile's bottom middle (the anchor is the bottom row's middle tile of the prop's base, the
# right one of two for an even width). Props are drawn at 2 pixels a unit, as the trees.
# `python3 tools/world_art.py props-sample <layout.json>` composes a still scene for the owner.

PROP_RES = 2
g.MAT["t_plaster"] = (ramp("4a4234", "6a6250", "8a8268", "a8a080", "c2ba98", "d6d0b0", "e8e2c8"), 0.05, 0.35, None)
g.MAT["t_timber"] = (ramp("0c0806", "18100a", "261a10", "36261a", "483424", "5c4430", "72563e"), 0.1, 0.45, None)
g.MAT["t_slate"] = (ramp("14181e", "20262e", "2e3640", "3e4856", "505c6c", "687484", "84909e"), 0.3, 0.45, None)
g.MAT["t_shingle"] = (ramp("1a0e0a", "2c1810", "422418", "5a3222", "74442e", "8e583c", "a8704e"), 0.15, 0.45, None)
g.MAT["t_glass"] = (ramp("08090e", "0e1218", "161c26", "222a38", "323e52", "4a5a74", "6c7e9a"), 0.8, 0.3, None)
g.MAT["t_wstone"] = (ramp("2a2724", "3c3834", "514c45", "68625a", "817a70", "9a9286", "b4ac9e"), 0.3, 0.5, None)
_shifted("t_slate", "t_slate_lo", -1, 0.45)
_shifted("t_shingle", "t_shingle_lo", -1, 0.45)
_shifted("t_plaster", "t_plaster_lo", -1, 0.35)
for _name, _hexes in (("t_awn_red", ("2a0808", "4a0e0e", "6e1616", "922020", "b0302a", "c84a3a", "dc6a52")),
                      ("t_awn_blue", ("0a1020", "121c36", "1c2c50", "283e6c", "38548a", "5070a6", "7090c0")),
                      ("t_awn_green", ("0a160c", "122614", "1c3a1e", "284e28", "366434", "4a7c44", "64965a")),
                      ("t_awn_white", ("4a4840", "6a675c", "8a877a", "a8a596", "c2bfae", "d8d5c4", "eceadc"))):
    g.MAT[_name] = (ramp(*_hexes), 0.1, 0.4, "fold")


# The owner, on the first square: "more mysterious, like ImperiumAO, and softer". So the props' materials
# are muted and darkened (weathered wood and slate, grey plaster, dull awnings), dithered less, and
# their outlines are a tone lighter (`soften`); roofs carry moss and walls grime at their foot.
for _name, _hexes, _sh in (
        ("t_plaster", ("3a3630", "56514a", "716b60", "8a8476", "a29c8c", "b6b0a0", "c8c2b2"), 0.05),
        ("t_shingle", ("16100e", "241a16", "34271f", "45352a", "574536", "6b5644", "806a56"), 0.15),
        ("t_slate", ("121418", "1c2026", "282e36", "363e48", "465060", "5a6474", "707a88"), 0.3),
        ("t_wstone", ("222120", "33302d", "45413c", "58534c", "6c665d", "807970", "968e84"), 0.3),
        ("t_awn_red", ("240a0a", "3a1210", "561c18", "702822", "883a30", "9c5040", "b06a54"), 0.1),
        ("t_awn_blue", ("0c1018", "141c2a", "1e2a3e", "2a3a54", "3a4c6a", "506482", "6c7e98"), 0.1),
        ("t_awn_green", ("0c140c", "142016", "1e3020", "2a4028", "385234", "4a6644", "607c58"), 0.1),
        ("t_awn_white", ("3e3c36", "56534a", "6e6a5e", "868173", "9c9786", "b0aa98", "c2bcaa"), 0.1),
        ("t_moss", ("0c120c", "141c12", "1c2818", "263420", "30402a", "3c4e34", "4a5e40"), 0.0),
        ("t_glow", ("1a0e06", "2c1808", "42260c", "5a3610", "74481a", "8e5c26", "a87436"), 0.4)):
    g.MAT[_name] = (ramp(*_hexes), _sh, 0.3, "fold" if _name.startswith("t_awn") else None)
_shifted("t_slate", "t_slate_lo", -1, 0.3)
_shifted("t_shingle", "t_shingle_lo", -1, 0.3)
_shifted("t_plaster", "t_plaster_lo", -1, 0.3)
_shifted("t_wstone", "t_wstone_lo", -1, 0.3)
for _n in ("t_timber", "t_glass", "t_leaf", "t_leaf_hi", "t_leaf_lo", "t_pine", "t_pine_lo", "t_bark"):
    _t, _s, _d, _x = g.MAT[_n]
    g.MAT[_n] = (_t, _s, 0.3, _x)


def soften(im):
    """Outlines a tone lighter: every pixel in a material's darkest tone takes its second tone."""
    table = {}
    for name, (tones, _, _, _) in g.MAT.items():
        table.setdefault(tuple(tones[0]), tuple(tones[1]))
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g_, b, a = px[x, y]
            if a:
                lighter = table.get((r, g_, b))
                if lighter:
                    px[x, y] = lighter + (a,)
    return out


def _patch(x, y, k=1.0):
    """Soft blotches for moss and grime: a sum of slow waves."""
    return math.sin(x * 0.21 * k) + math.sin(y * 0.37 * k + x * 0.11) + math.sin((x + y) * 0.15 * k + 1.3)


def prop_canvas(base, extra_up, margin=6):
    """Canvas size and base point for a prop of base [dx, dy, w, h] tiles rising `extra_up` units above it."""
    dx, dy, w, h = base
    W = w * 32 + 2 * margin
    H = h * 32 + extra_up + 4
    bx = margin + (-dx) * 32 + 16
    by = H - 2
    return W, H, bx, by


def gable_roof(x0, x1, yt, yb, ridge, steep=0.3):
    """A roof seen from the front and above: the back slope lit (it faces up), the front one in shade."""
    def f(x, y):
        if x < x0 or x > x1 or y < yt or y > yb:
            return -1
        e = min(x - x0, x1 - x, y - yt, yb - y)
        edge = min(1.0, e / 1.5)
        if y < ridge:
            h = (y - yt) * steep
        else:
            h = (ridge - yt) * steep - (y - ridge) * steep * 1.2
        return max(0.05, h) * (0.6 + 0.4 * edge) + 0.5
    return f


def shingles(mat, lo, y0, row=5.0, seam=9.0):
    """Courses of shingles or slates: every other course a shade down, seams staggered."""
    def t(x, y, h):
        r = int((y - y0) / row)
        if _patch(x, y, 1.7) > 2.1 or (_patch(x, y, 1.7) > 1.7 and (int(x) + int(y)) % 2 == 0):
            return "t_moss"
        if (y - y0) % row < 0.9:
            return lo
        if ((x + r * seam / 2.0) % seam) < 0.8:
            return lo
        return None
    return t


def window(p, x, y, w=8, h=10, frame="t_timber", shutters=None, lit=False, flowers=False, sill="t_wstone"):
    """A window: frame, panes with a cross, a stone sill under it and a lintel over it; shutters and a
    flower box if asked."""
    p.add("lintel", sill, block(x - w / 2 - 2.4, y - h / 2 - 3.4, x + w / 2 + 2.4, y - h / 2 - 1.0, 0.9, 0.6))
    p.add("wframe", frame, block(x - w / 2 - 1.2, y - h / 2 - 1.2, x + w / 2 + 1.2, y + h / 2 + 1.2, 0.9, 0.8))
    p.add("glass", "t_glow" if lit else "t_glass", block(x - w / 2, y - h / 2, x + w / 2, y + h / 2, 0.5, 0.6),
          lambda xx, yy, hh: frame if abs(xx - x) < 0.6 or abs(yy - y) < 0.6 else None)
    p.add("sill", sill, block(x - w / 2 - 2.2, y + h / 2 + 0.8, x + w / 2 + 2.2, y + h / 2 + 3.0, 1.0, 0.6))
    if shutters:
        for sg in (-1, 1):
            p.add("shutter", shutters, block(x + sg * (w / 2 + 1.5) - 2, y - h / 2 - 1, x + sg * (w / 2 + 1.5) + 2, y + h / 2 + 1, 0.8, 0.6),
                  lambda xx, yy, hh: "t_timber" if int(yy) % 3 == 0 else None)
    if flowers:
        p.add("box", "wood", block(x - w / 2 - 1.5, y + h / 2 + 2.6, x + w / 2 + 1.5, y + h / 2 + 5.6, 0.9, 0.6))
        for k in range(int(w / 2) + 1):
            fx = x - w / 2 + k * 2
            p.add("leaf", "t_leaf", ell(fx, y + h / 2 + 2.2, 1.6, 1.3, 1.2))
            if k % 2 == 0:
                p.px(fx, y + h / 2 + 1.6, ("gem_red", "w_bloom", "w_flower")[k % 3], 5)


def lantern(p, x, y):
    """A wall lantern on a bracket, lit."""
    p.add("lbracket", "iron", bar(x - 4, y - 2, x, y - 2, 0.6, 1.2))
    p.add("lantern", "t_glow", block(x - 2.2, y - 1, x + 2.2, y + 5, 0.8, 0.8), lambda xx, yy, h: "iron" if yy < y or abs(xx - x) > 1.6 else None)


def door(p, x, yb, w=12, h=20, arch=False, mat="t_timber", lamp=False):
    p.add("step", "t_wstone", block(x - w / 2 - 3, yb - 1, x + w / 2 + 3, yb + 3, 0.7, 0.6))
    p.add("dframe", "t_wstone" if arch else "t_timber", block(x - w / 2 - 1.8, yb - h - 1.8, x + w / 2 + 1.8, yb, 0.9, 0.8))
    form = block(x - w / 2, yb - h, x + w / 2, yb, 0.6, 0.6)
    if arch:
        form = cut(form, lambda xx, yy: 1 if yy < yb - h + w / 2 and ((xx - x) / (w / 2)) ** 2 + ((yy - (yb - h + w / 2)) / (w / 2)) ** 2 > 1 else -1)
    p.add("door", mat, form, lambda xx, yy, hh: "t_timber" if (xx - x + w) % 4 < 0.6 else ("iron" if abs(yy - (yb - h * 0.3)) < 0.7 or abs(yy - (yb - h * 0.75)) < 0.7 else None))
    p.px(x + w / 2 - 3, yb - h / 2, "brass", 5)
    if lamp:
        lantern(p, x + w / 2 + 7, yb - h - 2)


def gable_front_roof(x0, x1, yt, yb, cx, steep=0.12):
    """A roof whose ridge runs away from us: a lit left slope and a shaded right one."""
    half = (x1 - x0) / 2.0

    def f(x, y):
        if x < x0 or x > x1 or y < yt or y > yb:
            return -1
        return 0.5 + (half - abs(x - cx)) * steep
    return f


def gable_wall(x0, x1, ybase, apex_y, cx):
    """The triangle of wall under a front gable."""
    def f(x, y):
        if y > ybase or y < apex_y:
            return -1
        t = (ybase - y) / (ybase - apex_y)
        if abs(x - cx) > (1 - t) * (x1 - x0) / 2:
            return -1
        return 0.7
    return f


def building(kind, base, front_h, wall, roof, roof_lo, rise=14.0, depth_k=0.62, chimney=False, top_room=0,
             gable="side", dormers=0, ivy=None):
    """The shell every building shares: a front wall on the bottom row, a roof over the rest.

    gable "side": the ridge runs left to right, the front slope seen; "front": the ridge runs away
    from us, a triangle of wall over the front. Stone walls get corner stones and (if ivy) ivy;
    timber-framed ones posts, rails and braces. Every roof has an eaves board and a ridge cap."""
    W, H, bx, by = prop_canvas(base, front_h + rise + top_room)
    p = Part()
    L, R, B = 6.0, W - 6.0, by
    depth = base[3] * 32 * depth_k
    wall_top = B - front_h
    rt = wall_top - depth - rise
    rb = wall_top + 5
    ridge = rt + (rb - rt) * 0.42
    timber = wall == "t_plaster"
    ivy = (not timber) if ivy is None else ivy
    cx_ = (L + R) / 2.0

    def wall_trim(x, y, h):
        if y > B - 13 + 3 * math.sin(x * 0.4) and _patch(x, y, 1.6) > -0.8:
            return wall + "_lo"
        if timber:
            if (abs(x - L - 1.5) < 1.3 or abs(x - R + 1.5) < 1.3 or abs(y - wall_top - 1.5) < 1.3
                    or abs(y - (wall_top + front_h * 0.5)) < 1.0 or (x - L) % 28 < 1.2):
                return "t_timber"
            u = (x - L) % 28
            v = y - wall_top
            if v < front_h * 0.5 and (abs(u - v * 0.9) < 0.9 or abs((28 - u) - v * 0.9) < 0.9) and v > 3:
                return "t_timber"          # braces in the upper panels
            return None
        if ivy and _patch(x * 0.7, y, 1.3) > 1.75 and y > wall_top + 6:
            return "t_leaf"
        if (x - L < 7 or R - x < 7) and int((y - wall_top) / 5) % 2 == int((x - L) < 7):
            return wall + "_lo" if (wall + "_lo") in g.MAT else None     # corner stones
        if int((y - wall_top) / 6) % 2 == 0 and (x + 3 * (int((y - wall_top) / 6) % 2)) % 12 < 0.7:
            return "t_wstone"
        if (y - wall_top) % 6 < 0.7:
            return wall + "_lo" if (wall + "_lo") in g.MAT else None
        return None
    p.add("plinth", "t_wstone", block(L, B - 5, R, B, 0.6, 1.0), lambda x, y, h: "t_wstone_lo" if (x - L) % 10 < 0.7 else None)
    p.add("wall", wall, block(L + 1, wall_top, R - 1, B - 4, 0.7, 1.0), wall_trim)
    if gable == "front":
        apex = wall_top - min(36.0, (R - L) * 0.32)
        p.add("roof", roof, gable_front_roof(L - 3, R + 3, rt, wall_top + 4, cx_), shingles(roof, roof_lo, rt))
        p.add("gable", wall, gable_wall(L + 1, R - 1, wall_top + 1, apex + 2, cx_),
              (lambda x, y, h: "t_timber" if abs(x - cx_) < 0.9 or abs(y - (wall_top - (wall_top - apex) * 0.45)) < 0.9 else None) if timber else None)
        for sg in (-1, 1):                 # the barge boards along the gable's edges
            p.add("barge", "t_timber", bar(cx_, apex, cx_ + sg * ((R - L) / 2 + 3), wall_top + 3, 1.5, 1.2))
        window(p, cx_, wall_top - (wall_top - apex) * 0.38, 7, 7, sill="t_timber" if timber else "t_wstone")
        ridge_line = None
    else:
        p.add("roof", roof, gable_roof(L - 3, R + 3, rt, rb, ridge), shingles(roof, roof_lo, rt))
        p.add("ridgecap", roof + "_lo", bar(L - 3, ridge, R + 3, ridge, 1.6, 1.4))
        p.add("eaves", "t_timber", bar(L - 3, rb - 1, R + 3, rb - 1, 1.4, 1.2))
        ridge_line = ridge
        for i in range(dormers):
            dx = L + (R - L) * (i + 1) / (dormers + 1)
            if abs(dx - bx) < 10:
                continue
            dy = ridge + (rb - ridge) * 0.45
            p.add("dormer", wall, block(dx - 7, dy - 6, dx + 7, dy + 6, 0.9, 0.8))
            p.add("dglass", "t_glass", block(dx - 3.5, dy - 3, dx + 3.5, dy + 4, 0.5, 0.6), lambda x, y, h, dx=dx: "t_timber" if abs(x - dx) < 0.5 else None)
            p.add("droof", roof, gable_front_roof(dx - 9, dx + 9, dy - 12, dy - 5, dx, 0.5))
    if chimney:
        cx = L + (R - L) * 0.72
        top = (ridge_line if ridge_line is not None else rt + 10)
        p.add("chimney", "t_wstone", block(cx - 4, rt + 2, cx + 4, top + 6, 0.9, 0.8),
              lambda x, y, h: "t_wstone_lo" if (y - rt) % 4 < 0.7 else None)
        p.add("ccap", "t_wstone_lo", block(cx - 5.5, rt, cx + 5.5, rt + 3, 1.0, 0.6))
    return p, (W, H), (bx, by), dict(L=L, R=R, B=B, wall_top=wall_top, rt=rt, ridge=ridge, front_h=front_h)


def house(kind):
    """The small and middle houses, with Thornhold's detail (DECISIONS 56): the small one a front
    gable like the workshops, the middle one dormers; shutters, flower boxes, a lamp by the door."""
    base = {"house_s": [-1, -1, 3, 2], "house_m": [-2, -2, 4, 3]}[kind]
    if kind == "house_s":
        fh = 34
        p, size, (bx, by), k = building(kind, base, fh, "t_plaster", "t_shingle", "t_shingle_lo", rise=16, depth_k=0.6,
                                        chimney=True, gable="front")
        door(p, bx, k["B"] - 4, 11, 19, lamp=True)
        windows_row(p, k, k["wall_top"] + 15, [bx - 26, bx + 26], w=8, h=9, shutters="t_awn_red", flowers=True, lit=True)
        return p, size, (bx, by)
    fh = 40
    p, size, (bx, by), k = building(kind, base, fh, "t_plaster", "t_shingle", "t_shingle_lo", chimney=True, dormers=2)
    door(p, bx, k["B"] - 4, 11, 19, lamp=True)
    windows_row(p, k, k["wall_top"] + fh * 0.42, [bx - 34, bx - 16, bx + 22, bx + 40], w=8, h=9, shutters="t_awn_green",
                flowers=True, lit=False)
    p.add("bench", "wood", block(bx - 30, k["B"] - 9, bx - 18, k["B"] - 5, 0.8, 0.6))
    return p, size, (bx, by)


def temple():
    """The town temple: stone, ivy, a round window over an arched door with lamps, lancets, the bell
    tower and its spire on the ridge, broad steps."""
    base = [-3, -3, 6, 4]
    p, size, (bx, by), k = building("temple", base, 58, "t_wstone", "t_slate", "t_slate_lo", rise=22, top_room=60, dormers=2)
    wt, B = k["wall_top"], k["B"]
    p.add("steps", "t_wstone", block(bx - 22, B - 3, bx + 22, B + 1, 0.7, 0.6), lambda x, y, h: "t_wstone_lo" if y > B - 1 else None)
    door(p, bx, B - 4, 16, 28, arch=True)
    for sg in (-1, 1):
        lantern(p, bx + sg * 15 + (4 if sg < 0 else 0), B - 30)
    p.add("rose", "t_wstone", ell(bx, wt + 11, 8.5, 8.5, 1.1))
    p.add("roseglass", "t_glass", ell(bx, wt + 11, 6.2, 6.2, 0.6),
          lambda x, y, h: "w_gold" if abs(math.hypot(x - bx, y - wt - 11) - 3.4) < 0.8 or abs(x - bx) < 0.6 or abs(y - wt - 11) < 0.6 else None)
    for wx in (bx - 52, bx - 30, bx + 30, bx + 52):
        p.add("wframe", "t_wstone", block(wx - 6, wt + 10, wx + 6, wt + 38, 0.9, 1.0))
        p.add("glass", "t_glass", cut(block(wx - 4, wt + 12, wx + 4, wt + 36, 0.5, 0.6),
                                      lambda x, y, wx=wx, t0=wt + 12: 1 if y < t0 + 4 and ((x - wx) / 4) ** 2 + ((y - t0 - 4) / 4) ** 2 > 1 else -1),
              lambda x, y, h, wx=wx: "w_gold" if abs(y - (wt + 24)) < 0.6 or abs(x - wx) < 0.5 else None)
        p.add("wsill", "t_wstone", block(wx - 7.5, wt + 38, wx + 7.5, wt + 40.5, 1.0, 0.6))
    tx = bx
    p.add("tower", "t_wstone", block(tx - 11, k["rt"] - 26, tx + 11, k["ridge"] + 10, 0.9, 1.0),
          lambda x, y, h: "t_wstone_lo" if (y - k["rt"]) % 6 < 0.7 or ((tx - 11 < x < tx - 7 or tx + 7 < x < tx + 11) and int((y - k["rt"]) / 6) % 2 == 0) else None)
    p.add("belfry", "t_glass", cut(block(tx - 6, k["rt"] - 20, tx + 6, k["rt"] - 6, 0.4, 0.6),
                                    lambda x, y: 1 if y < k["rt"] - 14 and ((x - tx) / 6) ** 2 + ((y - k["rt"] + 14) / 6) ** 2 > 1 else -1))
    p.add("bell", "brass", ell(tx, k["rt"] - 11, 3.4, 3.6, 1.4))
    p.add("tcorbel", "t_wstone", block(tx - 13, k["rt"] - 29, tx + 13, k["rt"] - 25, 1.0, 0.6))
    p.add("spire", "t_slate", bar(tx, k["rt"] - 28, tx, k["rt"] - 56, 14.0, 1.3, 1.0), shingles("t_slate", "t_slate_lo", k["rt"] - 56, 4.0, 6.0))
    p.add("sun", "w_gold", ell(tx, k["rt"] - 59, 2.6, 2.6, 1.5))
    return p, size, (bx, by)


def bank():
    """The town bank: dressed stone, a pediment over columns with the gold coin, dormers, barred
    windows, a lamp by the door and the coin sign."""
    base = [-2, -2, 5, 3]
    p, size, (bx, by), k = building("bank", base, 46, "t_wstone", "t_slate", "t_slate_lo", rise=14, dormers=2, ivy=False)
    wt, B = k["wall_top"], k["B"]
    p.add("steps", "t_wstone", block(bx - 20, B - 3, bx + 20, B + 1, 0.7, 0.6), lambda x, y, h: "t_wstone_lo" if y > B - 1 else None)
    door(p, bx, B - 4, 14, 24, arch=True, lamp=True)
    for sg in (-1, 1):
        cx = bx + sg * 15
        p.add("column", "t_plaster", tube(cx, cx, wt + 8, B - 4, 3.0, 3.0, 1.3),
              lambda x, y, h: "t_plaster_lo" if y < wt + 11 or y > B - 8 else None)
    p.add("pediment", "t_wstone", gable_roof(bx - 22, bx + 22, wt - 8, wt + 8, wt - 1, 0.6))
    p.add("coin", "w_gold", ell(bx, wt + 1, 5.0, 4.6, 1.6), lambda x, y, h: "brass" if h > 2.0 else None)
    for wx in (bx - 46, bx - 32, bx + 32, bx + 46):
        if k["L"] + 8 < wx < k["R"] - 8:
            window(p, wx, wt + 22, 8, 13, frame="t_wstone")
            for d in (-2, 0, 2):
                p.add("bar", "iron", bar(wx + d, wt + 16, wx + d, wt + 28, 0.4, 1.0))
    sign_board(p, bx - 26, wt + 4, "coin")
    return p, size, (bx, by)


def smithy():
    """The smithy: an open front under an awning, the forge glowing, an anvil and a quench tub, the
    sign over the door, a dormer and a big chimney."""
    base = [-2, -2, 4, 3]
    p, size, (bx, by), k = building("smithy", base, 40, "t_plaster", "t_shingle", "t_shingle_lo", chimney=True, dormers=1)
    wt, B = k["wall_top"], k["B"]
    p.add("open", "t_timber", block(bx - 24, wt + 10, bx + 8, B - 4, 0.3, 0.6),
          lambda x, y, h: "w_mortar" if y < wt + 16 else None)
    p.add("forge", "t_wstone", block(bx - 20, B - 18, bx - 6, B - 4, 0.9, 1.0),
          lambda x, y, h: "ember" if y < B - 14 else ("t_wstone_lo" if (y - B) % 4 < 0.7 else None))
    for i in range(5):
        p.px(bx - 13 + random.Random(i).uniform(-4, 4), B - 16, "ember", 6)
    p.add("hood", "t_wstone_lo", block(bx - 22, wt + 12, bx - 4, wt + 16, 0.8, 0.6))
    p.add("awning", "t_shingle", gable_roof(bx - 28, bx + 12, wt + 3, wt + 12, wt + 6, 0.25),
          lambda x, y, h: "t_shingle_lo" if (y - wt) % 3 < 0.6 else None)
    p.add("tub", "wood", tube(bx + 3, bx + 3, B - 11, B - 4, 4.0, 4.4, 1.2),
          lambda x, y, h: "iron" if abs(y - (B - 8)) < 0.6 else ("t_glass" if y < B - 10 else None))
    p.add("stump", "wood", tube(bx - 32, bx - 32, B - 9, B - 2, 4.4, 4.8, 1.2), lambda x, y, h: "t_timber" if y < B - 8 else None)
    p.add("anvil", "iron", block(bx - 37, B - 14, bx - 27, B - 9, 0.9, 1.0))
    p.add("horn", "iron", bar(bx - 27, B - 13, bx - 23, B - 12, 1.4, 1.2, 0.8))
    door(p, bx + 26, B - 4, 11, 19, lamp=False)
    sign_board(p, bx + 20, wt + 2, "hammer")
    return p, size, (bx, by)


def inn():
    """The town inn: two rows of shuttered windows with flower boxes, dormers, the mug sign on its
    bracket, lamps lit, a barrel by the door."""
    base = [-2, -2, 5, 3]
    p, size, (bx, by), k = building("inn", base, 56, "t_plaster", "t_shingle", "t_shingle_lo", chimney=True, dormers=2)
    wt, B = k["wall_top"], k["B"]
    door(p, bx, B - 4, 13, 21, lamp=True)
    for row, wy in enumerate((wt + 12, wt + 34)):
        windows_row(p, k, wy, [bx - 52, bx - 28, bx + 28, bx + 52], w=8, h=9, shutters="t_awn_red",
                    lit=row == 1, flowers=row == 0)
    sign_board(p, bx + 24, wt + 20, "mug")
    p.add("barrel", "wood", tube(bx - 14, bx - 14, B - 13, B - 3, 4.2, 4.6, 1.3),
          lambda x, y, h: "iron" if abs(y - (B - 11)) < 0.6 or abs(y - (B - 5)) < 0.6 else None)
    return p, size, (bx, by)


def one_tile(up=48):
    W, H, bx, by = prop_canvas([0, 0, 1, 1], up, margin=4)
    return Part(), (W, H), (bx, by)


def barrel():
    p, size, (bx, by) = one_tile(24)
    p.add("barrel", "wood", tube(bx, bx, by - 22, by - 1, 7.5, 7.5, 1.3),
          lambda x, y, h: "iron" if abs(y - (by - 5)) < 1.0 or abs(y - (by - 17)) < 1.0 else None)
    p.add("lid", "wood", ell(bx, by - 22, 7.2, 2.6, 0.8), lambda x, y, h: "iron" if h < 0.35 else None)
    return p, size, (bx, by)


def crate():
    p, size, (bx, by) = one_tile(24)
    p.add("top", "wood", block(bx - 10, by - 26, bx + 10, by - 18, 0.9, 0.8))
    p.add("crate", "wood", block(bx - 10, by - 18, bx + 10, by - 1, 0.7, 0.8),
          lambda x, y, h: "t_timber" if abs(abs(x - bx) - abs(y - (by - 9.5)) * 1.0) < 0.9 or abs(x - bx) > 8.7 or y < by - 16.5 else None)
    return p, size, (bx, by)


def well():
    p, size, (bx, by) = one_tile(52)
    for sg in (-1, 1):
        p.add("post", "t_timber", bar(bx + sg * 11, by - 6, bx + sg * 11, by - 40, 1.6, 1.2))
    p.add("ring", "t_wstone", tube(bx, bx, by - 16, by - 1, 13.5, 13.5, 1.2),
          lambda x, y, h: "t_wstone" if False else None)
    p.add("rim", "t_wstone", cut(ell(bx, by - 16, 13.5, 5.5, 1.1), ell(bx, by - 16, 10.0, 3.6)))
    p.add("water", "w_water", ell(bx, by - 16, 9.8, 3.4, 0.4))
    p.add("beam", "t_timber", bar(bx - 13, by - 38, bx + 13, by - 38, 1.4, 1.2))
    p.add("roof", "t_shingle", gable_roof(bx - 16, bx + 16, by - 52, by - 38, by - 46), shingles("t_shingle", "t_shingle_lo", by - 52, 4.0, 7.0))
    p.add("rope", "undyed", bar(bx + 2, by - 38, bx + 2, by - 26, 0.5, 1.5))
    p.add("bucket", "wood", tube(bx + 2, bx + 2, by - 27, by - 21, 3.0, 2.6, 1.3), lambda x, y, h: "iron" if y < by - 26 else None)
    return p, size, (bx, by)


def stall(look=0):
    W, H, bx, by = prop_canvas([-1, 0, 2, 1], 50, margin=4)
    p = Part()
    awn = ("t_awn_red", "t_awn_blue", "t_awn_green")[look]
    L, R = 6.0, W - 6.0
    for x in (L + 2, R - 2):
        p.add("post", "t_timber", bar(x, by - 2, x, by - 44, 1.6, 1.2))
    p.add("counter", "wood", block(L, by - 18, R, by - 1, 0.7, 1.0), lambda x, y, h: "t_timber" if y < by - 16 or (x - L) % 14 < 0.9 else None)
    rnd = random.Random(look + 3)
    goods = (("gem_red", 2.6), ("w_gold", 2.4), ("forest", 2.6), ("undyed", 3.0))
    for i in range(9):
        mat, r = goods[i % len(goods)]
        p.add("good", mat, ell(L + 6 + i * (R - L - 12) / 8.0 + rnd.uniform(-1, 1), by - 20 + rnd.uniform(-1, 1), r, r * 0.85, 1.5))
    def stripes(x, y, h):
        return "t_awn_white" if int((x - L) / 6) % 2 == 0 else None
    p.add("awning", awn, gable_roof(L - 4, R + 4, by - 52, by - 36, by - 46, 0.25), stripes)
    for i in range(int((R - L + 8) / 6)):
        x = L - 4 + i * 6 + 3
        p.add("flap", awn, ell(x, by - 36, 3.0, 2.2, 0.9), (lambda xx, yy, hh, i=i: "t_awn_white" if i % 2 == 0 else None))
    return p, (W, H), (bx, by)


def lamp_post():
    p, size, (bx, by) = one_tile(60)
    p.add("foot", "iron", ell(bx, by - 2, 4.0, 2.0, 1.0))
    p.add("pole", "iron", bar(bx, by - 2, bx, by - 50, 1.3, 1.2))
    p.add("lantern", "t_glass", block(bx - 4, by - 60, bx + 4, by - 50, 0.8, 1.0),
          lambda x, y, h: "iron" if abs(x - bx) > 3.0 or y < by - 59 else "ember")
    p.add("cap", "iron", bar(bx - 5, by - 61, bx + 5, by - 61, 1.2, 1.4))
    return p, size, (bx, by)


def notice_board():
    p, size, (bx, by) = one_tile(44)
    for sg in (-1, 1):
        p.add("post", "t_timber", bar(bx + sg * 9, by - 1, bx + sg * 9, by - 40, 1.5, 1.2))
    p.add("board", "wood", block(bx - 12, by - 38, bx + 12, by - 20, 0.8, 1.0))
    p.add("roof", "t_shingle", gable_roof(bx - 14, bx + 14, by - 46, by - 37, by - 42), shingles("t_shingle", "t_shingle_lo", by - 46, 3.0, 6.0))
    for (x, y, w_, h_) in ((-8, -35, 6, 8), (0, -34, 7, 6), (5, -36, 5, 9), (-3, -27, 6, 5)):
        p.add("paper", "pale", block(bx + x, by + y, bx + x + w_, by + y + h_, 0.6, 0.4))
    return p, size, (bx, by)


def flower_bush():
    p, size, (bx, by) = one_tile(30)
    rnd = random.Random(11)
    for (dx, dy, r) in ((-6, -10, 7), (6, -11, 7), (0, -16, 8), (-2, -7, 7), (4, -6, 6)):
        p.add("leaf", "t_leaf", ell(bx + dx, by + dy, r, r * 0.85, 1.3))
    for _ in range(14):
        x, y = bx + rnd.uniform(-10, 10), by - rnd.uniform(5, 22)
        p.px(x, y, rnd.choice(("gem_red", "w_flower", "w_bloom")), 5)
    return p, size, (bx, by)


def crop_bed():
    p, size, (bx, by) = one_tile(4)
    p.add("bed", "w_dirt", block(bx - 15, by - 30, bx + 15, by - 1, 0.5, 1.5),
          lambda x, y, h: "w_dirt" if False else None)
    rnd = random.Random(5)
    for row in range(4):
        y = by - 25 + row * 7
        for i in range(5):
            x = bx - 12 + i * 6 + rnd.uniform(-0.8, 0.8)
            p.add("sprout", "w_herb", ell(x, y, 2.2, 1.6, 1.2))
    return p, size, (bx, by)


def headstone():
    p, size, (bx, by) = one_tile(26)
    form = cut(block(bx - 7, by - 24, bx + 7, by - 2, 0.9, 1.0),
               lambda x, y: 1 if y < by - 17 and ((x - bx) / 7) ** 2 + ((y - (by - 17)) / 7) ** 2 > 1 else -1)
    p.add("stone", "t_wstone", form, lambda x, y, h: "t_wstone" if False else None)
    p.add("mound", "w_grass", ell(bx, by - 1, 9.0, 2.6, 0.5))
    p.px(bx, by - 18, "t_wstone", 1)
    for dx in (-2, -1, 1, 2):
        p.px(bx + dx, by - 15, "t_wstone", 1)
    p.px(bx, by - 14, "t_wstone", 1)
    p.px(bx, by - 13, "t_wstone", 1)
    return p, size, (bx, by)


def anvil():
    p, size, (bx, by) = one_tile(24)
    p.add("stump", "wood", tube(bx, bx, by - 12, by - 1, 6.5, 7.0, 1.2), lambda x, y, h: "t_timber" if y < by - 11 else None)
    p.add("anvil", "iron", block(bx - 6, by - 18, bx + 6, by - 12, 0.9, 1.0))
    p.add("horn", "iron", bar(bx + 6, by - 17, bx + 12, by - 16, 1.8, 1.2, 0.8))
    p.add("face", "iron", block(bx - 8, by - 21, bx + 7, by - 17, 1.2, 0.8))
    return p, size, (bx, by)


def fence(mask):
    """A fence piece by its neighbours: N=1, E=2, S=4, W=8. A post, and rails toward each neighbour."""
    p, size, (bx, by) = one_tile(28)
    cy = by - 16
    rails = []
    if mask & 2:
        rails.append((bx, bx + 16))
    if mask & 8:
        rails.append((bx - 16, bx))
    for (x0, x1) in rails:
        for ry in (cy - 6, cy + 2):
            p.add("rail", "wood", bar(x0, ry, x1, ry, 1.3, 1.1))
    if mask & 1:
        p.add("railn", "wood", bar(bx, cy - 6, bx, cy - 22, 1.3, 1.1))
    if mask & 4:
        p.add("rails", "wood", bar(bx, cy + 2, bx, by + 2, 1.3, 1.1))
    p.add("post", "t_timber", block(bx - 2.2, by - 26, bx + 2.2, by - 1, 0.9, 0.8))
    return p, size, (bx, by)


def landmark_tree():
    return landmark(7)


PROPS = {
    "house_s": lambda look=0: house("house_s"), "house_m": lambda look=0: house("house_m"),
    "temple": lambda look=0: temple(), "bank": lambda look=0: bank(), "smithy": lambda look=0: smithy(),
    "inn": lambda look=0: inn(), "landmark_tree": lambda look=0: landmark_tree(), "well": lambda look=0: well(),
    "stall": lambda look=0: stall(look), "lamp_post": lambda look=0: lamp_post(), "notice_board": lambda look=0: notice_board(),
    "barrel": lambda look=0: barrel(), "crate": lambda look=0: crate(), "anvil": lambda look=0: anvil(),
    "flower_bush": lambda look=0: flower_bush(), "crop_bed": lambda look=0: crop_bed(), "headstone": lambda look=0: headstone(),
}
PROP_FLAT = {"crop_bed"}
PROP_NO_SHADOW = {"crop_bed"}


def draw_prop(recipe, ss=None):
    """Render a prop at PROP_RES pixels a unit; returns the picture and its base point in pixels.
    A recipe may carry a fourth item, a function run on the finished picture (the town walls use it
    to join their walks across pieces)."""
    part, (w, h), (bx, by) = recipe[:3]
    post = recipe[3] if len(recipe) > 3 else None
    old = g.SS
    if ss:
        g.SS = ss
    try:
        im = render_at(scaled(part, PROP_RES, 0, 0, 0, 0), int(w * PROP_RES), int(h * PROP_RES), seed=5)
    finally:
        g.SS = old
    im = soften(im)
    if post:
        im = post(im)
    return im, (bx * PROP_RES, by * PROP_RES)


def dim_light(sc, lights, level=0.72, edge=0.35):
    """What a dimmer, cooler light over the scene would look like (a view effect, line A): darker at the
    edges, a little blue in the shade, and a warm pool round each lamp."""
    W_, H_ = sc.size
    out = sc.copy()
    px = out.load()
    cx, cy = W_ / 2, H_ / 2
    for y in range(H_):
        for x in range(W_):
            r, g_, b, a = px[x, y]
            d = math.hypot((x - cx) / (W_ * 0.62), (y - cy) / (H_ * 0.62))
            k = level * (1 - edge * min(1.0, d * d))
            warm = 0.0
            for (lx, ly) in lights:
                dd = math.hypot(x - lx, (y - ly) * 1.25) / 150.0
                if dd < 1:
                    warm += (1 - dd) ** 2 * 0.55
            r2 = r * (k + warm * 1.0) + 40 * warm
            g2 = g_ * (k + warm * 0.8) + 24 * warm
            b2 = b * (k * 1.05 + warm * 0.4)
            px[x, y] = (min(255, int(r2)), min(255, int(g2)), min(255, int(b2)), a)
    return out


def props_sample(layout_path):
    """A still scene from a map layout (the Maps line's format) for the owner's first look at town props."""
    import json
    import time
    lay = json.load(open(layout_path))
    rows = lay["rows"]
    cols, nrows = len(rows[0]), len(rows)
    z = 2
    t0 = time.time()
    gr_ = [at_res(hd_grass, HD, v) for v in range(4)]
    pv_ = [at_res(hd_floor, HD, v) for v in range(4)]
    rd_ = [at_res(hd_road, HD, v) for v in range(4)]
    sc = Image.new("RGBA", (cols * 64, nrows * 64))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            sets = {"_": pv_, "=": rd_}.get(ch, gr_)
            sc.paste(sets[vary(x, y) % 4], (x * 64, y * 64))
    cache = {}
    props = [(k, x, y) for (k, x, y) in lay["props"]]
    fence_at = {(x, y) for (k, x, y) in props if k == "fence"}
    stall_n = 0
    items = []
    for (k, x, y) in props:
        if k == "fence":
            m = (1 if (x, y - 1) in fence_at else 0) | (2 if (x + 1, y) in fence_at else 0) | \
                (4 if (x, y + 1) in fence_at else 0) | (8 if (x - 1, y) in fence_at else 0)
            key = ("fence", m)
            if key not in cache:
                cache[key] = draw_prop(fence(m))
        else:
            look = 0
            if k == "stall":
                look = stall_n % 3
                stall_n += 1
            key = (k, look)
            if key not in cache:
                print("drawing", k, look, flush=True)
                cache[key] = draw_prop(PROPS[k](look), ss=2 if k in ("temple", "bank", "inn", "smithy", "house_m", "house_s", "landmark_tree") else None)
        items.append((key[0], cache[key], x, y))
    print("props drawn in %.0f s" % (time.time() - t0), flush=True)
    cre = os.path.join(ROOT, "assets", "world", "creatures")
    people = [("priest", 13, 5), ("banker", 4, 6), ("cook", 22, 6), ("smith", 4, 16), ("merchant", 16, 7)]
    figs = [(Image.open(os.path.join(cre, n, "d_0.png")), x, y) for (n, x, y) in people]
    figs.append((character(), lay.get("spawn", [13, 11])[0], lay.get("spawn", [13, 11])[1]))
    figs.append((Image.open(os.path.join(cre, "citizen", "r_0.png")), 11, 11))
    figs.append((Image.open(os.path.join(cre, "child", "l_0.png")), 15, 12))

    def drop_shadow(cx, cy, rx, ry):
        shadow(sc, cx, cy, rx, ry, 0.45)

    # flat props first, then shadows, then everything standing, back to front
    for (k, (im, base), x, y) in items:
        if k in PROP_FLAT:
            sc.alpha_composite(im, (int((x * 32 + 16) * z - base[0]), int((y + 1) * 32 * z - 4 - base[1] + 4)))
    for (k, (im, base), x, y) in items:
        if k in PROP_FLAT or k in PROP_NO_SHADOW:
            continue
        bb = im.getbbox()
        wpx = bb[2] - bb[0]
        drop_shadow((x * 32 + 16) * z + wpx * 0.12, ((y + 1) * 32 - 3) * z, wpx * 0.5, max(6, wpx * 0.09))
    for (im, x, y) in figs:
        bb = im.getbbox()
        drop_shadow((x * 32 + 16) * z, ((y + 1) * 32 - 4.5) * z, max(8, (bb[2] - bb[0]) * 0.42) * z, 3.0 * z)
    standing = [(y, 0, ("p", k, im, base, x)) for (k, (im, base), x, y) in items if k not in PROP_FLAT]
    standing += [(y, 1, ("f", im, x)) for (im, x, y) in figs]
    for y, _, it in sorted(standing, key=lambda q: (q[0], q[1])):
        if it[0] == "p":
            _, k, im, base, x = it
            sc.alpha_composite(im, (int((x * 32 + 16) * z - base[0]), int((y + 1) * 32 * z - base[1])))
        else:
            _, im, x = it
            bb = im.getbbox()
            w_, h_ = im.width * z, im.height * z
            sc.alpha_composite(im.resize((w_, h_), Image.NEAREST), (int((x * 32 + 16) * z - w_ / 2), int(((y + 1) * 32 - 4) * z - bb[3] * z)))
    lamps = [((x * 32 + 16) * z, ((y + 1) * 32 - 58) * z) for (k, _, x, y) in items if k == "lamp_post"]
    dim = dim_light(sc, lamps)
    sheet = Image.new("RGB", (sc.width + 20, 2 * sc.height + 84), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "Town props, second sample: muted and weathered (moss on roofs, grime at the walls' foot), softer outlines, "
                    "a few windows lit. The Maps line's layout, at the game's zoom.", fill=(232, 220, 190))
    d.text((10, 24), "Above: the art alone. Below: the same with dimmer light over the scene and the lamps glowing, which "
                     "would be the view's (line A), not the art.", fill=(210, 198, 170))
    sheet.paste(sc.convert("RGB"), (10, 40))
    d.text((10, sc.height + 50), "With dim light (a view effect, line A):", fill=(210, 198, 170))
    sheet.paste(dim.convert("RGB"), (10, sc.height + 70))
    sheet.save(os.path.join(OUT, "props-sample.png"))
    print("wrote docs/world-art/props-sample.png", sheet.size, "in %.0f s" % (time.time() - t0))


# --- the full tree and prop sets (owner, 2026-12-02: the muted, weathered look; no dim light) -----------

def _branches(p, rnd, x, y, ang, length, half, depth, mat, snow, out):
    """A bough that forks: each fork thinner and shorter, bending toward the sky."""
    ex, ey = x + math.cos(ang) * length, y + math.sin(ang) * length
    mx, my = (x + ex) / 2 + rnd.uniform(-2, 2), (y + ey) / 2 + rnd.uniform(-2, 2)
    trim = None
    if snow:
        def trim(xx, yy, hh, ux=math.cos(ang), uy=math.sin(ang)):
            return "t_snow" if hh > 0.55 and abs(uy) < 0.85 and yy < (my + (xx - mx) * uy / max(0.2, abs(ux))) else None
    p.add("bough", mat, path([(x, y), (mx, my), (ex, ey)], half, 1.2, 0.5), trim)
    out.append((ex, ey))
    if depth > 0:
        for d in (-1, 1):
            _branches(p, rnd, ex, ey, ang + d * rnd.uniform(0.35, 0.7) - 0.08, length * rnd.uniform(0.55, 0.7),
                      max(0.7, half * 0.62), depth - 1, mat, snow, out)


def bare_tree(seed=1, snow=True, w=96, h=112):
    """A broadleaf in winter: dark wet boughs, snow along the top of each."""
    rnd = random.Random(seed)
    p = Part()
    bx, by = w / 2.0, h - 5.0
    if snow:
        p.add("drift", "t_snow", ell(bx + 2, by - 0.5, 16.0, 3.6, 0.5))
    p.add("root", "t_bark", ell(bx, by - 1, 8.0, 3.0, 0.7))
    p.add("trunk", "t_bark", path([(bx - 1, by), (bx + 1.5, by - 24), (bx, by - 46)], 5.0, 1.3, 0.4))
    tips = []
    for ang, L in ((-2.35, 22), (-1.95, 26), (-1.55, 28), (-1.2, 26), (-0.8, 22)):
        _branches(p, rnd, bx + rnd.uniform(-1, 1), by - 40 - rnd.uniform(0, 6), ang + rnd.uniform(-0.1, 0.1), L, 2.8, 2, "t_bark", snow, tips)
    return p, (w, h), (bx, by)


def dead_tree(seed=1, w=72, h=104):
    """A dead tree of the ash lands and the marsh: grey, split, a few broken limbs."""
    rnd = random.Random(seed)
    p = Part()
    bx, by = w / 2.0, h - 5.0
    _shifted("t_bark", "t_deadwood", 1, 0.3)
    p.add("root", "t_deadwood", ell(bx, by - 1, 9.0, 3.0, 0.7))
    p.add("trunk", "t_deadwood", path([(bx, by), (bx - 2, by - 30), (bx + 3, by - 58), (bx + 1, by - 72)], 5.2, 1.3, 0.5),
          lambda x, y, hh: "t_bark" if abs(x - bx - 1 + (y - by) * 0.03) < 0.7 and y < by - 10 else None)
    tips = []
    for ang, L, y0 in ((-2.5, 24, 52), (-0.6, 22, 60), (-2.0, 16, 72), (-1.1, 18, 74)):
        _branches(p, rnd, bx, by - y0, ang, L, 2.6, 1, "t_deadwood", False, tips)
    return p, (w, h), (bx, by)


# what each tree kind is: (recipe, looks, shadow [dx, dy, half_width] in units)
TREES = {
    "broadleaf": (lambda v: broadleaf(3 + v * 5), 3, [24, 4, 30]),
    "pine_tall": (lambda v: pine_big(4 + v * 7), 2, [12, 3, 16]),
    "pine_snow": (lambda v: pine_big(5 + v * 7, snow=True), 2, [12, 3, 16]),
    "bare_snow": (lambda v: bare_tree(11 + v * 3), 2, [22, 4, 26]),
    "dead": (lambda v: dead_tree(21 + v), 1, [16, 3, 18]),
}


def index_entry(im, base_px, ppu, looks, shadow):
    """One kind's line in trees.json or props/index.json: everything in world units."""
    bb = im.getbbox()
    return {"size": [im.width / ppu, im.height / ppu], "base": [base_px[0] / ppu, base_px[1] / ppu],
            "box": [bb[0] / ppu, bb[1] / ppu, bb[2] / ppu, bb[3] / ppu], "looks": looks, "ppu": ppu,
            "shadow": shadow}


def trees_full():
    """Every tree kind into assets/world/<kind>_<v>.png and assets/world/trees.json (line A's tree reader)."""
    import json
    dest = os.path.join(ROOT, "assets", "world")
    index = {}
    pics = []
    for kind, (fn, looks, sh) in TREES.items():
        for v in range(looks):
            im, base = draw_tree(fn(v))
            im.save(os.path.join(dest, "%s_%d.png" % (kind, v)))
            pics.append((kind, v, im, base))
            print("tree", kind, v, flush=True)
        index[kind] = index_entry(pics[-1][2], pics[-1][3], TREE_RES, looks, sh)
    with open(os.path.join(dest, "trees.json"), "w") as f:
        json.dump(index, f, indent=1, sort_keys=True)
        f.write("\n")
    print("wrote assets/world/trees.json (%d kinds)" % len(index))
    return pics


def props_full():
    """The first set of town props into assets/world/props/ and assets/world/props/index.json."""
    import json
    dest = os.path.join(ROOT, "assets", "world", "props")
    os.makedirs(dest, exist_ok=True)
    index = {}
    pics = []
    big = ("temple", "bank", "inn", "smithy", "house_m", "house_s", "landmark_tree")
    for kind in PROPS:
        looks = 3 if kind == "stall" else 1
        for v in range(looks):
            im, base = draw_prop(PROPS[kind](v), ss=2 if kind in big else None)
            im.save(os.path.join(dest, "%s_%d.png" % (kind, v)))
            pics.append((kind, v, im, base))
            print("prop", kind, v, flush=True)
        bb = im.getbbox()
        wu = (bb[2] - bb[0]) / PROP_RES
        sh = None if kind in PROP_NO_SHADOW else [round(wu * 0.12), 3, round(wu * 0.5)]
        index[kind] = index_entry(im, base, PROP_RES, looks, sh)
        if kind in PROP_FLAT:
            index[kind]["flat"] = True
    for m in range(16):
        im, base = draw_prop(fence(m))
        im.save(os.path.join(dest, "fence_m%d.png" % m))
        pics.append(("fence", m, im, base))
    index["fence"] = index_entry(im, base, PROP_RES, 16, [4, 3, 14])
    index["fence"]["joins"] = True
    print("prop fence 16 masks", flush=True)
    with open(os.path.join(dest, "index.json"), "w") as f:
        json.dump(index, f, indent=1, sort_keys=True)
        f.write("\n")
    print("wrote assets/world/props/index.json (%d kinds)" % len(index))
    return pics


def props_extra(kinds=None):
    """The Gear art line's props (tools/world_props.py, PROPS_EXTRA): drawn at PROP_RES into
    assets/world/props/<kind>_<look>.png and merged into assets/world/props/index.json, leaving the
    entries already there alone. PROPS_EXTRA_META gives looks, frames and fps (an animation's frames
    are its looks), shadow (None for no shadow), and any other key (joins, flat, light...), which is
    copied into the entry as it is."""
    import json
    try:
        import world_props as wp
    except ImportError:
        print("no tools/world_props.py: nothing to merge")
        return []
    dest = os.path.join(ROOT, "assets", "world", "props")
    os.makedirs(dest, exist_ok=True)
    path_ = os.path.join(dest, "index.json")
    index = json.load(open(path_)) if os.path.exists(path_) else {}
    pics = []
    for kind, fn in wp.PROPS_EXTRA.items():
        if kinds and kind not in kinds:
            continue
        if kind in PROPS:
            sys.exit("%s is already one of line B's props: rename it in world_props.py" % kind)
        meta = getattr(wp, "PROPS_EXTRA_META", {}).get(kind, {})
        looks = meta.get("looks", 1)
        for v in range(looks):
            im, base = draw_prop(fn(v), ss=2 if kind == "ship" else None)
            im.save(os.path.join(dest, "%s_%d.png" % (kind, v)))
            pics.append((kind, v, im, base))
        print("prop", kind, looks, flush=True)
        bb = im.getbbox()
        wu = (bb[2] - bb[0]) / PROP_RES
        sh = meta["shadow"] if "shadow" in meta else [round(wu * 0.12), 3, round(wu * 0.5)]
        entry = index_entry(im, base, PROP_RES, looks, sh)
        for key, val in meta.items():      # every other key passes through: frames, fps, joins, flat, light...
            if key not in ("looks", "shadow"):
                entry[key] = val
        index[kind] = entry
    with open(path_, "w") as f:
        json.dump(index, f, indent=1, sort_keys=True)
        f.write("\n")
    print("merged %d kinds into assets/world/props/index.json (%d in all)" % (len(set(k for k, _, _, _ in pics)), len(index)))
    return pics


def full_sheet(trees_pics, props_pics):
    """docs/world-art/trees-props.png: every tree and prop picture on grass, at the game's size."""
    gr_ = [at_res(hd_grass, HD, v) for v in range(4)]
    cells = []
    for (kind, v, im, base) in trees_pics + props_pics:
        cw, ch = max(im.width, 64), im.height + 8
        bg = Image.new("RGBA", (cw, ch))
        for ty in range(0, ch, 64):
            for tx in range(0, cw, 64):
                bg.paste(gr_[(tx // 64 + ty // 64) % 4], (tx, ty))
        bg.alpha_composite(im, ((cw - im.width) // 2, ch - im.height - 4))
        cells.append(("%s %s" % (kind, ("m%d" % v) if kind == "fence" else v), bg))
    W_ = 1700
    x = y = 10
    rowh = 0
    placed = []
    for name, c in cells:
        if x + c.width > W_ - 10:
            x, y = 10, y + rowh + 22
            rowh = 0
        placed.append((name, c, x, y))
        x += c.width + 10
        rowh = max(rowh, c.height)
    sheet = Image.new("RGB", (W_, y + rowh + 40), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    for name, c, x, y in placed:
        d.text((x, y + 18), name, fill=(210, 198, 170))
        sheet.paste(c.convert("RGB"), (x, y + 32))
    sheet.save(os.path.join(OUT, "trees-props.png"))
    print("wrote docs/world-art/trees-props.png", sheet.size)


# --- river crossings (docs/MAPS.md, land step): bridge and ford, flat, joining like the fence -----------
#
# Both are one tile, drawn at the ground's density (64 by 64 for 32 units) and lie flat under everyone.
# Their look is picked by a neighbour mask (N=1, E=2, S=4, W=8) the view works out:
# - bridge: the neighbours that are bridge or road (the Maps line: a road is two tiles wide, so a bridge
#   is a 2x2 or 2x3 block of road tiles). The deck covers the whole tile, with a railing on every side
#   whose bit is missing: that side is the river.
# - ford: the neighbours that are ford. Shallow water over the whole tile, a line of stepping stones
#   along the axis of its ford neighbours (scattered when it has none).

g.MAT["g_shallow"] = (ramp("1c3438", "28444a", "34545a", "42646a", "52767a", "66888a", "7c9c9c"), 0.0, 0.0, None)
narrow("g_shallow", 1.6, 4.6, "g_shallow_n")


def bridge(mask):
    """One tile of a wooden bridge deck, 64 by 64. The deck covers the whole tile; a railing runs along
    every side whose neighbour is neither bridge nor road (that side is the river). Planks lie across
    the way people walk: east-west planks when the rails are on the west or east, and the other way round."""
    p = Part()
    rails_we = not (mask & 8) or not (mask & 2)
    rails_ns = not (mask & 1) or not (mask & 4)
    across_ew = rails_we or not rails_ns          # walking north-south: planks lie east-west

    def planks(x, y, h):
        v = y if across_ew else x
        if v % 4.0 < 0.7:
            return "t_timber"
        if (int(v / 4.0) * 7 + int((x if across_ew else y) / 11.0)) % 9 == 0:
            return "wood"
        return None
    p.add("deck", "wood", block(-1, -1, 33, 33, 0.6, 0.5), planks)
    for bit, (a, b) in ((8, ((1.2, -2), (1.2, 34))), (2, ((30.8, -2), (30.8, 34))),
                        (1, ((-2, 1.2), (34, 1.2))), (4, ((-2, 30.8), (34, 30.8)))):
        if mask & bit:
            continue
        p.add("rail", "t_timber", bar(a[0], a[1], b[0], b[1], 1.8, 1.3))
        for t in (4.0, 16.0, 28.0):
            q = (a[0], t) if a[0] == b[0] else (t, a[1])
            p.add("post", "t_timber", ell(q[0], q[1], 2.2, 2.2, 1.6))
    im = render_at(scaled(p, 2, 0, 0, 0, 0), 64, 64, seed=3)
    return soften(im)


def ford(mask, seed=0):
    """Shallow water over the whole tile, and stepping stones along its ford neighbours."""
    rnd = random.Random(3100 + mask + seed)
    water = at_res(lambda: soft_field(3100 + seed, 0.42, lambda x, y: "g_shallow_n", 0.3, [],
                                      [(1, 2, 0.4, 0.04)], hd_patches(rnd, 6, 6, 14, 0.06), 0.05), HD)
    p = Part()
    axis_ns = bool(mask & 5)
    axis_ew = bool(mask & 10)
    pts = []
    if axis_ns and axis_ew:          # inside a block of fords: stones staggered over the tile
        pts = [(9 + rnd.uniform(-1.5, 1.5), 8 + rnd.uniform(-1, 1)), (23 + rnd.uniform(-1.5, 1.5), 13 + rnd.uniform(-1, 1)),
               (12 + rnd.uniform(-1.5, 1.5), 24 + rnd.uniform(-1, 1))]
    elif axis_ns or axis_ew:
        for t in (5.0, 16.0, 27.0):
            if axis_ns:
                pts.append((16 + rnd.uniform(-4, 4), t + rnd.uniform(-1.2, 1.2)))
            if axis_ew:
                pts.append((t + rnd.uniform(-1.2, 1.2), 16 + rnd.uniform(-4, 4)))
    else:
        pts = [(8 + rnd.uniform(-2, 2), 10 + rnd.uniform(-2, 2)), (20 + rnd.uniform(-2, 2), 14), (12, 24 + rnd.uniform(-2, 2))]
    for (x, y) in pts:
        p.add("stone", "t_wstone", ell(x, y, rnd.uniform(4.6, 5.6), rnd.uniform(3.6, 4.2), 1.2),
              lambda xx, yy, h: "t_moss" if h > 1.05 and (int(xx * 3) + int(yy * 5)) % 7 == 0 else None)
    stones = soften(render_at(scaled(p, 2, 0, 0, 0, 0), 64, 64, seed=4))
    # a pale ring of foam round each stone
    out = water.copy()
    for (x, y) in pts:
        for a in range(0, 360, 12):
            fx, fy = int((x + math.cos(math.radians(a)) * 6.0) * 2), int((y + math.sin(math.radians(a)) * 4.8) * 2)
            if 0 <= fx < 64 and 0 <= fy < 64 and (a // 12) % 3 != 0:
                out.putpixel((fx, fy), g.MAT["g_shallow_n"][0][6] + (255,))
    out.alpha_composite(stones)
    return out


def river_pieces():
    """Every bridge and ford look into assets/world/props/ and their entries in props/index.json."""
    import json
    dest = os.path.join(ROOT, "assets", "world", "props")
    os.makedirs(dest, exist_ok=True)
    path_ = os.path.join(dest, "index.json")
    index = json.load(open(path_)) if os.path.exists(path_) else {}
    out = {}
    for m in range(16):
        b = bridge(m)
        f = ford(m)
        b.save(os.path.join(dest, "bridge_%d.png" % m))
        f.save(os.path.join(dest, "ford_%d.png" % m))
        out[("bridge", m)] = b
        out[("ford", m)] = f
    for kind in ("bridge", "ford"):
        index[kind] = {"size": [32, 32], "base": [16, 32], "box": [0, 0, 32, 32], "looks": 16, "ppu": 2,
                       "shadow": None, "joins": True, "flat": True}
    index["bridge"]["joins_with"] = ["road"]      # a road beside it is a joining side too (line A's view)
    with open(path_, "w") as fh:
        json.dump(index, fh, indent=1, sort_keys=True)
        fh.write("\n")
    print("wrote 32 bridge and ford pictures and their index entries")
    return out


def river_sample(pieces=None):
    """A river two tiles wide through grass: a road crossing it on a bridge, a ford upstream, people on both."""
    pieces = pieces or {}
    z = 2
    cols, rows = 16, 10
    river = set()
    path_ = [(0, 2), (1, 2), (2, 2), (3, 3), (4, 3), (5, 4), (6, 4), (7, 5), (8, 5), (9, 5), (10, 5), (11, 6), (12, 7), (13, 7), (14, 7), (15, 8)]
    for (x, y) in path_:
        river.add((x, y))
        river.add((x, y + 1))
    road = {(x, y) for y in range(rows) for x in (9, 10)}
    bridges = {t for t in road if t in river}
    fords = {(3, 3), (3, 4), (4, 3), (4, 4)}
    gr_ = [at_res(hd_grass, HD, v) for v in range(4)]
    rd_ = [at_res(hd_road, HD, v) for v in range(4)]
    wt_ = [at_res(hd_water, HD, 0, v) for v in range(2)]
    sc = Image.new("RGBA", (cols * 64, rows * 64))
    for y in range(rows):
        for x in range(cols):
            if (x, y) in bridges:
                t = rd_[vary(x, y) % 4]
            elif (x, y) in road:
                t = rd_[vary(x, y) % 4]
            elif (x, y) in river and (x, y) not in fords:
                t = wt_[vary(x, y) % 2]
            else:
                t = gr_[vary(x, y) % 4]
            sc.paste(t, (x * 64, y * 64))

    def mask_of(at, members):
        x, y = at
        return (1 if (x, y - 1) in members else 0) | (2 if (x + 1, y) in members else 0) | \
               (4 if (x, y + 1) in members else 0) | (8 if (x - 1, y) in members else 0)
    for at in sorted(bridges):
        m = mask_of(at, bridges | road)
        im = pieces.get(("bridge", m)) or bridge(m)
        sc.alpha_composite(im, (at[0] * 64, at[1] * 64))
    for at in sorted(fords):
        m = mask_of(at, fords)
        im = pieces.get(("ford", m)) or ford(m)
        sc.alpha_composite(im, (at[0] * 64, at[1] * 64))
    cre = os.path.join(ROOT, "assets", "world", "creatures")

    def put_fig(im, tx, ty):
        bb = im.getbbox()
        w_, h_ = im.width * z, im.height * z
        shadow(sc, (tx * 32 + 16) * z, ((ty + 1) * 32 - 4.5) * z, max(8, (bb[2] - bb[0]) * 0.42) * z, 3.0 * z, 0.5)
        sc.alpha_composite(im.resize((w_, h_), Image.NEAREST), (int((tx * 32 + 16) * z - w_ / 2), int(((ty + 1) * 32 - 4) * z - bb[3] * z)))
    for (im, x, y) in sorted([(character(), 9, 5), (Image.open(os.path.join(cre, "porter", "u_0.png")), 4, 3),
                              (Image.open(os.path.join(cre, "wolf", "r_0.png")), 13, 3)], key=lambda q: q[2]):
        put_fig(im, x, y)
    sheet = Image.new("RGB", (sc.width + 20, sc.height + 44), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "River crossings: a two-tile road on a 2x2 wooden bridge, and a 2x2 ford of stepping stones in shallow water, "
                    "at the game's zoom. Both flat, picked by neighbour mask.", fill=(232, 220, 190))
    d.text((10, 24), "The river here is a sketch for the sample; the real one comes from the map generator (Maps line).",
           fill=(210, 198, 170))
    sheet.paste(sc.convert("RGB"), (10, 40))
    sheet.save(os.path.join(OUT, "river-sample.png"))
    print("wrote docs/world-art/river-sample.png", sheet.size)



# --- a loot pile on the ground (the view's "loot"; line A's interface audit) --------------------------

def loot_pile():
    """A dropped sack, tied, a little open, with coins spilled beside it and a glint on one: one tile,
    drawn at 2 px a unit (64 by 64), a soft see-through shadow under it."""
    p = Part()
    p.add("sack", "undyed", ell(15, 21, 8.0, 6.8, 1.3), lambda x, y, h: "leather" if int(x * 0.8 + y * 0.3) % 5 == 0 and h < 1.0 else None)
    p.add("neck", "undyed", ell(13.5, 14.5, 3.6, 2.6, 1.4))
    p.add("mouth", "dleather", ell(13.0, 12.6, 3.0, 1.4, 0.6))
    p.add("tie", "brass", bar(10.5, 15.6, 16.5, 15.0, 0.7, 1.6))
    for (x, y, r) in ((23.5, 24.5, 2.6), (26.5, 23.0, 2.4), (24.5, 21.5, 2.3), (20.5, 26.5, 2.4), (27.5, 26.0, 2.2), (9.0, 25.5, 2.2)):
        p.add("coin", "w_gold", ell(x, y, r, r * 0.65, 1.6), lambda xx, yy, h: "brass" if h < 0.9 else None)
    im = soften(render_at(scaled(p, 2, 0, 0, 0, 0), 64, 64, seed=7))
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    for y in range(64):
        for x in range(64):
            d = math.hypot((x + 0.5 - 36) / 26.0, (y + 0.5 - 54) / 7.0)
            if d < 1:
                out.putpixel((x, y), (0, 0, 0, int(255 * 0.45 * min(1.0, (1 - d) * 2.0))))
    out.alpha_composite(im)
    for (x, y) in ((52, 43), (53, 42), (53, 44), (54, 43)):      # a glint on the top coin
        out.putpixel((x, y), g.MAT["w_gold"][0][6] + (255,))
    return out


def loot_sample():
    """The new loot pile beside the old one, on grass, cobbles and dirt, with a character for scale."""
    new = loot_pile()
    new.save(os.path.join(ROOT, "assets", "world", "loot.png"))
    old = Image.open(os.path.join(ROOT, "assets", "loot.png")).convert("RGBA")
    grounds = [at_res(hd_grass, HD, 0), at_res(hd_floor, HD, 0), at_res(hd_dirt, HD, 0)]
    z = 2
    sc = Image.new("RGBA", (8 * 64, 3 * 64))
    for row, gtile in enumerate(grounds):
        for x in range(8):
            sc.paste(gtile, (x * 64, row * 64))
        sc.alpha_composite(old, (1 * 64, row * 64))
        sc.alpha_composite(new, (3 * 64, row * 64))
    hero = character()
    bb = hero.getbbox()
    sc.alpha_composite(hero.resize((hero.width * z, hero.height * z), Image.NEAREST), (int(5.5 * 64 - hero.width), int(2 * 64 - 4 * z - bb[3] * z + 64)))
    sheet = Image.new("RGB", (sc.width * 2 + 20, sc.height * 2 + 44), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "Loot on the ground: the old picture (left) and the new one (right), on grass, cobbles and dirt; "
                    "a character for scale. Shown 2x the game's size.", fill=(232, 220, 190))
    sheet.paste(sc.resize((sc.width * 2, sc.height * 2), Image.NEAREST).convert("RGB"), (10, 40))
    sheet.save(os.path.join(OUT, "loot-sample.png"))
    print("wrote assets/world/loot.png and docs/world-art/loot-sample.png")


# --- Thornhold's buildings (docs/MAPS.md 8; the plan approved, the city built on branch maps-thornhold) --

def tower(p, x, yb, yt, r, wall="t_wstone", roof="t_slate", cone=22.0, window_y=None, banner=True):
    """A round tower from yb up to yt, its conical roof above, a flag on its tip."""
    p.add("tower", wall, tube(x, x, yt, yb, r, r, 1.2),
          lambda xx, yy, h: "t_wstone_lo" if int((yy - yt) / 7) % 2 == 0 and (xx * 1.3) % 9 < 0.8 else None)
    p.add("corbel", wall, ell(x, yt, r + 1.6, 3.0, 1.0))
    p.add("cone", roof, bar(x, yt, x, yt - cone, r + 2.5, 1.4, 1.0), shingles(roof, roof + "_lo", yt - cone, 4.0, 6.0))
    if window_y:
        for wy in (window_y, window_y + 22, window_y - 22):
            if yt + 6 < wy < yb - 10:
                p.add("slit", "t_glass", block(x - 1.2, wy - 4, x + 1.2, wy + 4, 0.3, 0.5))
    if banner:
        flag(p, x, yt - cone + 2)


def battlements(p, x0, x1, y, mat="t_wstone", step=11.0):
    p.add("walk", mat, block(x0, y, x1, y + 6, 0.8, 0.8), lambda xx, yy, h: "t_wstone_lo" if yy > y + 4 else None)
    x = x0
    while x + 6 <= x1:
        p.add("merlon", mat, block(x, y - 8, x + 6.5, y + 1, 1.0, 0.8), lambda xx, yy, h: "t_wstone_lo" if (yy - y) % 4 < 0.6 else None)
        x += step


def flag(p, x, y, cloth="t_awn_blue"):
    p.add("pole", "t_timber", bar(x, y, x, y - 18, 0.7, 1.3))
    p.add("flag", cloth, block(x + 0.6, y - 18, x + 11, y - 11, 0.5, 0.6),
          lambda xx, yy, h: "w_gold" if abs(xx - x - 5.5) < 1.2 and abs(yy - y + 14.5) < 1.2 else None)


def sign_board(p, x, y, emblem):
    """A board hung from a bracket over a door, with its trade's mark."""
    p.add("bracket", "iron", bar(x - 8, y - 4, x + 2, y - 4, 0.8, 1.2))
    p.add("board", "t_timber", block(x - 7, y - 2, x + 1, y + 7, 0.9, 1.0), lambda xx, yy, h: "brass" if 0.85 < h < 0.95 else None)
    cx, cy = x - 3, y + 2.5
    marks = {
        "coin": [("w_gold", 0, 0), ("w_gold", 1, 0), ("w_gold", 0, 1), ("w_gold", 1, 1)],
        "spool": [("t_awn_red", -1, 0), ("t_awn_red", 0, 0), ("t_awn_red", 1, 0), ("pale", -1, -1), ("pale", 1, -1), ("pale", -1, 1), ("pale", 1, 1)],
        "saw": [("iron", -2, 0), ("iron", -1, 0), ("iron", 0, 0), ("iron", 1, 0), ("wood", 2, 0), ("iron", -1, 1), ("iron", 1, 1)],
        "flask": [("w_herb", 0, -1), ("w_herb", -1, 0), ("w_herb", 0, 0), ("w_herb", 1, 0), ("pale", 0, -2)],
        "anchor": [("iron", 0, -2), ("iron", 0, -1), ("iron", 0, 0), ("iron", -1, 1), ("iron", 0, 1), ("iron", 1, 1), ("iron", -1, -1), ("iron", 1, -1)],
        "shield": [("t_awn_blue", -1, -1), ("t_awn_blue", 0, -1), ("t_awn_blue", 1, -1), ("t_awn_blue", -1, 0), ("w_gold", 0, 0), ("t_awn_blue", 1, 0), ("t_awn_blue", 0, 1)],
        "goods": [("gem_red", -1, 0), ("w_gold", 0, 0), ("forest", 1, 0), ("undyed", 0, 1)],
        "hammer": [("iron", -1, -1), ("iron", 0, -1), ("iron", 1, -1), ("iron", -1, 0), ("iron", 0, 0), ("iron", 1, 0), ("wood", 0, 1), ("wood", 0, 2)],
        "mug": [("brass", -1, 0), ("brass", 0, 0), ("brass", -1, 1), ("brass", 0, 1), ("pale", -1, -1), ("pale", 0, -1), ("brass", 1, 0)],
    }[emblem]
    for (mat, dx, dy) in marks:
        p.px(cx + dx, cy + dy, mat, 5)


def windows_row(p, k, y, xs, **kw):
    for wx in xs:
        if k["L"] + 8 < wx < k["R"] - 8:
            window(p, wx, y, **kw)


def keep():
    """The marshal's hall: a high stone front with battlements, a slate hall roof behind, four round towers."""
    base = [-5, -6, 10, 7]
    p, size, (bx, by), k = building("keep", base, 74, "t_wstone", "t_slate", "t_slate_lo", rise=20, depth_k=0.42, top_room=60, dormers=4)
    L, R, B, wt = k["L"], k["R"], k["B"], k["wall_top"]
    for x in (L + 4, R - 4):                      # the back towers, higher up the picture
        tower(p, x, wt - 10, k["rt"] + 6, 13.0, cone=28.0)
    battlements(p, L + 10, R - 10, wt - 2)
    for x in (L + 10, R - 10):                    # the front towers
        tower(p, x, B - 2, wt - 16, 15.0, cone=30.0, window_y=wt + 20)
    door(p, bx, B - 4, 22, 34, arch=True, lamp=True)
    windows_row(p, k, wt + 22, [bx - 70, bx - 46, bx + 46, bx + 70], w=7, h=12, frame="t_wstone")
    for x in (bx - 110, bx - 90, bx + 90, bx + 110):
        p.add("slit", "t_glass", block(x - 1.2, wt + 40, x + 1.2, wt + 52, 0.3, 0.5))
    for sg in (-1, 1):                            # the Concord's banners by the gate
        x = bx + sg * 24
        p.add("banner", "t_awn_blue", block(x - 5, wt + 6, x + 5, wt + 38, 0.5, 0.8),
              lambda xx, yy, h: "w_gold" if abs(yy - (wt + 20)) < 3 and abs(xx - x) < 2 else None)
    return p, size, (bx, by)


def barracks():
    base = [-5, -4, 10, 5]
    p, size, (bx, by), k = building("barracks", base, 46, "t_wstone", "t_slate", "t_slate_lo", rise=14, depth_k=0.5, chimney=True, dormers=4)
    door(p, bx, k["B"] - 4, 16, 24, lamp=True)
    windows_row(p, k, k["wall_top"] + 18, [bx - 120 + i * 30 for i in range(9)], w=8, h=10, frame="t_wstone")
    p.add("banner", "t_awn_blue", block(bx - 5, k["wall_top"] + 2, bx + 5, k["wall_top"] + 14, 0.5, 0.8),
          lambda xx, yy, h: "w_gold" if abs(yy - (k["wall_top"] + 7)) < 2 and abs(xx - bx) < 1.5 else None)
    return p, size, (bx, by)


def great_temple():
    """The capital's temple: a high stone front, a great round window, two bell towers."""
    base = [-6, -6, 12, 7]
    p, size, (bx, by), k = building("great_temple", base, 86, "t_wstone", "t_slate", "t_slate_lo", rise=36, depth_k=0.5, top_room=70, ivy=False)
    L, R, B, wt = k["L"], k["R"], k["B"], k["wall_top"]
    for x in (L + 26, R - 26):
        p.add("tower", "t_wstone", block(x - 18, wt - 46, x + 18, B - 4, 0.8, 1.0),
              lambda xx, yy, h: "t_wstone_lo" if (yy - wt) % 8 < 0.7 else None)
        p.add("belfry", "t_glass", block(x - 8, wt - 36, x + 8, wt - 16, 0.4, 0.6))
        p.add("bell", "brass", ell(x, wt - 24, 4.0, 4.4, 1.4))
        p.add("spire", "t_slate", bar(x, wt - 46, x, wt - 100, 20.0, 1.3, 1.0), shingles("t_slate", "t_slate_lo", wt - 100, 4.0, 6.0))
        p.add("sun", "w_gold", ell(x, wt - 103, 3.0, 3.0, 1.5))
    p.add("rose", "t_wstone", ell(bx, wt + 22, 17.0, 17.0, 1.1))
    p.add("roseglass", "t_glass", ell(bx, wt + 22, 13.0, 13.0, 0.6),
          lambda x, y, h: "w_gold" if abs(math.hypot(x - bx, y - wt - 22) - 7) < 1.0 or abs(x - bx) < 0.7 or abs(y - wt - 22) < 0.7 else None)
    door(p, bx, B - 4, 26, 40, arch=True)
    for wx in (bx - 60, bx + 60, bx - 132, bx + 132):
        p.add("lancet", "t_glass", cut(block(wx - 5, wt + 18, wx + 5, wt + 56, 0.5, 0.6),
                                       lambda x, y, wx=wx: 1 if y < wt + 23 and ((x - wx) / 5) ** 2 + ((y - wt - 23) / 5) ** 2 > 1 else -1),
              lambda x, y, h, wx=wx: "w_gold" if abs(x - wx) < 0.6 else None)
    return p, size, (bx, by)


g.MAT.setdefault("t_verdigris", (ramp("0e1c18", "18302a", "24443a", "34584c", "467060", "5e8a78", "7ea494"), 0.4, 0.35, None))


def shrine():
    """The Dawn Shrine: pale stone under a copper dome gone green, a golden sun over the door."""
    base = [-3, -4, 6, 5]
    p, size, (bx, by), k = building("shrine", base, 52, "t_plaster", "t_slate", "t_slate_lo", rise=24, depth_k=0.5, top_room=50, ivy=False)
    keep_ = []
    for (name, mat, form, trim) in p.shapes:
        if name in ("roof", "ridgecap", "eaves"):
            continue
        if name == "wall":
            keep_.append((name, "t_wstone", form, lambda x, y, h: "t_wstone_lo" if y > k["B"] - 12 and _patch(x, y, 1.6) > -0.6 else None))
        else:
            keep_.append((name, mat, form, trim))
    p.shapes = keep_
    L, R, wt = k["L"], k["R"], k["wall_top"]
    p.add("roofline", "t_wstone", block(L + 2, wt - 6, R - 2, wt + 2, 0.8, 0.8), lambda x, y, h: "t_wstone_lo" if y > wt else None)
    p.add("drum", "t_wstone", tube(bx, bx, wt - 34, wt - 4, 34, 36, 1.2),
          lambda x, y, h: "t_glass" if (abs((x - bx) % 14 - 7) < 2.0 and wt - 28 < y < wt - 12) else ("t_wstone_lo" if (y - wt) % 6 < 0.7 else None))
    dome_r = 34.0
    p.add("dome", "t_verdigris", cut(ell(bx, wt - 34, dome_r, 40, 1.8), lambda x, y: 1 if y > wt - 34 else -1),
          lambda x, y, h: "t_verdigris" if False else ("w_gold" if abs(x - bx) < 0.8 else None))
    for d in (-0.66, -0.33, 0.33, 0.66):
        p.add("rib", "t_verdigris", path([(bx + d * 8, wt - 72), (bx + d * 26, wt - 60), (bx + d * dome_r, wt - 36)], 0.9, 2.2))
    p.add("lantern", "t_wstone", tube(bx, bx, wt - 82, wt - 72, 5, 6, 1.3))
    p.add("finial", "w_gold", ell(bx, wt - 86, 3.0, 3.4, 1.6))
    for sg in (-1, 1):
        for d in (14, 30):
            cx = bx + sg * d
            p.add("column", "t_plaster", tube(cx, cx, k["wall_top"] + 4, k["B"] - 4, 3.0, 3.0, 1.3))
    door(p, bx, k["B"] - 4, 16, 28, arch=True)
    p.add("sunrays", "w_gold", ell(bx, k["wall_top"] - 2, 11.0, 7.0, 0.8), lambda x, y, h: "brass" if int(math.atan2(y - k["wall_top"] + 2, x - bx) * 5) % 2 == 0 else None)
    p.add("sun", "w_gold", ell(bx, k["wall_top"] - 2, 5.5, 5.5, 1.6))
    return p, size, (bx, by)


def bank_large():
    base = [-3, -4, 7, 5]
    p, size, (bx, by), k = building("bank_large", base, 56, "t_wstone", "t_slate", "t_slate_lo", rise=18, depth_k=0.5, dormers=2, ivy=False)
    door(p, bx, k["B"] - 4, 16, 28, arch=True, lamp=True)
    for d in (-36, -18, 18, 36):
        cx = bx + d
        p.add("column", "t_plaster", tube(cx, cx, k["wall_top"] + 6, k["B"] - 4, 3.2, 3.2, 1.3),
              lambda x, y, h: "t_plaster_lo" if y < k["wall_top"] + 9 or y > k["B"] - 8 else None)
    p.add("pediment", "t_wstone", gable_roof(bx - 44, bx + 44, k["wall_top"] - 8, k["wall_top"] + 6, k["wall_top"] - 2, 0.6))
    p.add("coin", "w_gold", ell(bx, k["wall_top"] - 1, 6.0, 5.4, 1.6), lambda x, y, h: "brass" if h > 2.2 else None)
    windows_row(p, k, k["wall_top"] + 22, [bx - 70, bx - 54, bx + 54, bx + 70], w=8, h=14, frame="t_wstone")
    return p, size, (bx, by)


def inn_large():
    base = [-3, -4, 7, 5]
    p, size, (bx, by), k = building("inn_large", base, 64, "t_plaster", "t_shingle", "t_shingle_lo", rise=20, depth_k=0.5, chimney=True, dormers=3)
    door(p, bx, k["B"] - 4, 14, 22, lamp=True)
    for row, wy in enumerate((k["wall_top"] + 14, k["wall_top"] + 38)):
        windows_row(p, k, wy, [bx - 84, bx - 60, bx - 36, bx + 36, bx + 60, bx + 84], w=8, h=9, shutters="t_awn_red",
                    lit=row == 1, flowers=row == 1)
    sign_board(p, bx + 26, k["wall_top"] + 24, "mug")
    return p, size, (bx, by)


def shop():
    base = [-3, -3, 6, 4]
    p, size, (bx, by), k = building("shop", base, 46, "t_plaster", "t_shingle", "t_shingle_lo", rise=16, depth_k=0.55, gable="front")
    door(p, bx, k["B"] - 4, 12, 21, lamp=True)
    for sg in (-1, 1):                     # the shop windows under a striped awning
        x = bx + sg * 36
        p.add("display", "t_glass", block(x - 16, k["wall_top"] + 18, x + 16, k["B"] - 10, 0.5, 0.8), lambda xx, yy, h: "t_timber" if abs(xx - x) < 0.6 else None)
        p.add("awning", "t_awn_red", gable_roof(x - 19, x + 19, k["wall_top"] + 8, k["wall_top"] + 18, k["wall_top"] + 12, 0.25),
              lambda xx, yy, h: "t_awn_white" if int((xx - x) / 5) % 2 == 0 else None)
    sign_board(p, bx + 20, k["wall_top"] + 4, "goods")
    return p, size, (bx, by)


def workshop(look=0):
    """A craftsman's house and shop: tailor (0), carpenter (1) or alchemist (2), told by its sign."""
    base = [-2, -3, 5, 4]
    roof = ("t_shingle", "t_shingle", "t_slate")[look]
    p, size, (bx, by), k = building("workshop", base, 44, "t_plaster", roof, roof + "_lo", rise=16, depth_k=0.55, chimney=look == 2,
                                    gable="front")
    door(p, bx, k["B"] - 4, 12, 21)
    windows_row(p, k, k["wall_top"] + 16, [bx - 40, bx - 22, bx + 24, bx + 42], w=8, h=9,
                shutters=("t_awn_red", "t_awn_green", "t_awn_blue")[look], lit=look == 2, flowers=look != 1)
    sign_board(p, bx + 20, k["wall_top"] + 4, ("spool", "saw", "flask")[look])
    if look == 1:                          # the carpenter's planks leaning on the wall
        for d in (0, 4, 8):
            p.add("plank", "wood", bar(bx - 30 + d, k["B"] - 4, bx - 26 + d, k["wall_top"] + 14, 1.6, 1.1))
    return p, size, (bx, by)


def harbour_office():
    base = [-3, -3, 6, 4]
    p, size, (bx, by), k = building("harbour_office", base, 46, "t_wstone", "t_slate", "t_slate_lo", rise=14, depth_k=0.55, chimney=True, dormers=2)
    door(p, bx, k["B"] - 4, 12, 22, lamp=True)
    windows_row(p, k, k["wall_top"] + 18, [bx - 56, bx - 34, bx + 34, bx + 56], w=8, h=10, frame="t_timber", shutters="t_awn_blue")
    sign_board(p, bx + 20, k["wall_top"] + 4, "anchor")
    return p, size, (bx, by)


def warehouse():
    base = [-5, -5, 10, 6]
    p, size, (bx, by), k = building("warehouse", base, 48, "t_plaster", "t_shingle", "t_shingle_lo", rise=16, depth_k=0.45)
    for i, (name, mat, form, trim) in enumerate(p.shapes):
        if name == "wall":                 # tarred planks, not plaster
            p.shapes[i] = (name, "t_timber", form, lambda x, y, h: "t_shingle_lo" if int(x) % 6 == 0 else None)
    for sg in (-1, 1):                     # two wide loading doors
        x = bx + sg * 50
        p.add("bigdoor", "wood", block(x - 18, k["wall_top"] + 10, x + 18, k["B"] - 4, 0.6, 0.8),
              lambda xx, yy, h, x=x: "t_timber" if abs(xx - x) < 0.8 or abs(abs(xx - x) - 9) < 0.6 or abs((yy - k["wall_top"]) - (xx - x + 18) * 0.9) < 1.0 else None)
    door(p, bx, k["B"] - 4, 11, 20)
    p.add("hoist", "t_timber", bar(bx, k["wall_top"] - 2, bx, k["wall_top"] - 18, 1.6, 1.2))
    p.add("beam", "t_timber", bar(bx, k["wall_top"] - 16, bx + 14, k["wall_top"] - 16, 1.4, 1.2))
    p.add("rope", "undyed", bar(bx + 13, k["wall_top"] - 16, bx + 13, k["wall_top"] + 4, 0.5, 1.4))
    return p, size, (bx, by)


def armoury():
    base = [-3, -3, 6, 4]
    p, size, (bx, by), k = building("armoury", base, 48, "t_wstone", "t_slate", "t_slate_lo", rise=14, depth_k=0.55, chimney=True, dormers=1)
    door(p, bx, k["B"] - 4, 16, 24, arch=True, mat="t_timber")
    for x in (bx - 7, bx + 7):
        p.add("band", "iron", bar(x - 1, k["B"] - 20, x + 1, k["B"] - 6, 0.8, 1.6))
    windows_row(p, k, k["wall_top"] + 18, [bx - 56, bx - 34, bx + 34, bx + 56], w=5, h=12, frame="t_wstone")
    sign_board(p, bx + 22, k["wall_top"] + 4, "shield")
    return p, size, (bx, by)


def chapel():
    base = [-2, -3, 4, 4]
    p, size, (bx, by), k = building("chapel", base, 46, "t_wstone", "t_slate", "t_slate_lo", rise=24, depth_k=0.5, top_room=50)
    door(p, bx, k["B"] - 4, 13, 24, arch=True)
    for wx in (bx - 30, bx + 30):
        p.add("lancet", "t_glass", block(wx - 3, k["wall_top"] + 12, wx + 3, k["wall_top"] + 32, 0.5, 0.6))
    p.add("tower", "t_wstone", block(bx - 9, k["rt"] - 20, bx + 9, k["ridge"] + 8, 0.9, 1.0))
    p.add("belfry", "t_glass", block(bx - 5, k["rt"] - 15, bx + 5, k["rt"] - 3, 0.4, 0.6))
    p.add("bell", "brass", ell(bx, k["rt"] - 8, 3.0, 3.2, 1.4))
    p.add("spire", "t_slate", bar(bx, k["rt"] - 20, bx, k["rt"] - 44, 11.0, 1.3, 1.0))
    p.add("sun", "w_gold", ell(bx, k["rt"] - 46, 2.2, 2.2, 1.5))
    return p, size, (bx, by)


def crypt():
    """A low stone house of the dead, half sunk: steps down to a dark door, a sun carved over it."""
    base = [-1, -1, 3, 2]
    W, H, bx, by = prop_canvas(base, 40)
    p = Part()
    L, R, B = 6.0, W - 6.0, by
    p.add("mound", "w_grass", ell(bx, B - 22, (R - L) / 2 + 2, 18, 0.7))
    p.add("roof", "t_wstone", gable_roof(L + 4, R - 4, B - 52, B - 26, B - 40, 0.5), shingles("t_wstone", "t_wstone_lo", B - 52, 6.0, 12.0))
    p.add("front", "t_wstone", block(L + 8, B - 30, R - 8, B - 4, 0.8, 1.0),
          lambda x, y, h: "t_moss" if _patch(x, y, 2.0) > 1.7 else ("t_wstone_lo" if (y - B) % 7 < 0.7 else None))
    p.add("doorway", "t_glass", cut(block(bx - 9, B - 26, bx + 9, B - 4, 0.2, 0.6),
                                    lambda x, y: 1 if y < B - 17 and ((x - bx) / 9) ** 2 + ((y - B + 17) / 9) ** 2 > 1 else -1))
    for i in range(3):
        y = B - 6 - i * 3
        p.add("step", "t_wstone", block(bx - 8 + i, y - 2, bx + 8 - i, y + 1, 0.7, 0.6))
    p.add("sun", "t_wstone_lo", ell(bx, B - 34, 4.0, 4.0, 1.4))
    return p, (W, H), (bx, by)


def lighthouse():
    """A tall round tower of pale stone on a rock, a lantern room lit at the top."""
    base = [-1, -2, 3, 3]
    W, H, bx, by = prop_canvas(base, 150)
    p = Part()
    B = by
    cx = bx
    p.add("rock", "t_wstone", ell(cx, B - 18, 40, 20, 0.9), lambda x, y, h: "t_moss" if _patch(x, y, 2.0) > 1.6 else None)
    p.add("tower", "t_plaster", tube(cx + 1, cx, B - 160, B - 20, 13, 19, 1.3),
          lambda x, y, h: "t_awn_red" if int((y - B) / 24) % 2 == 0 else None)
    p.add("door", "t_timber", block(cx - 5, B - 38, cx + 5, B - 22, 0.6, 0.8))
    for y in (B - 70, B - 110):
        p.add("window", "t_glass", block(cx - 2, y - 4, cx + 2, y + 4, 0.4, 0.5))
    p.add("gallery", "iron", ell(cx, B - 160, 18, 4.5, 1.0))
    p.add("lantern", "t_glow", block(cx - 9, B - 182, cx + 9, B - 162, 0.6, 1.0),
          lambda x, y, h: "iron" if abs(x - cx) % 6 < 0.8 else None)
    p.add("cap", "t_slate", bar(cx, B - 182, cx, B - 198, 12.0, 1.4, 1.0))
    return p, (W, H), (bx, by)


def rooftops(look=0):
    """The city seen from outside its wall: a cluster of roofs and chimneys, three looks."""
    rnd = random.Random(40 + look)
    base = [-2, -2, 4, 3]
    W, H, bx, by = prop_canvas(base, 30)
    p = Part()
    roofs = []
    for i in range(5):
        x0 = rnd.uniform(4, W - 60)
        w = rnd.uniform(36, 60)
        y1 = by - rnd.uniform(4, 40)
        h = rnd.uniform(26, 40)
        roofs.append((y1, x0, w, h))
    for (y1, x0, w, h) in sorted(roofs):
        mat = rnd.choice(("t_shingle", "t_slate", "t_shingle"))
        p.add("roof", mat, gable_roof(x0, x0 + w, y1 - h, y1, y1 - h * 0.58), shingles(mat, mat + "_lo", y1 - h, 4.0, 8.0))
        if rnd.random() < 0.6:
            cx = x0 + w * rnd.uniform(0.25, 0.75)
            p.add("chimney", "t_wstone", block(cx - 3, y1 - h - 6, cx + 3, y1 - h * 0.6, 0.9, 0.8))
    return p, (W, H), (bx, by)


CAPITAL = {
    "keep": lambda look=0: keep(), "barracks": lambda look=0: barracks(), "great_temple": lambda look=0: great_temple(),
    "shrine": lambda look=0: shrine(), "bank_large": lambda look=0: bank_large(), "inn_large": lambda look=0: inn_large(),
    "shop": lambda look=0: shop(), "workshop": lambda look=0: workshop(look), "harbour_office": lambda look=0: harbour_office(),
    "warehouse": lambda look=0: warehouse(), "armoury": lambda look=0: armoury(), "chapel": lambda look=0: chapel(),
    "crypt": lambda look=0: crypt(), "lighthouse": lambda look=0: lighthouse(), "rooftops": lambda look=0: rooftops(look),
}
CAPITAL_LOOKS = {"workshop": 3, "rooftops": 3}


def capital_sheet(write=False):
    """Every Thornhold building on one sheet for the owner; with write, also into assets/world/props/ and
    their index entries (the rest of the index left alone)."""
    import json
    gr_ = at_res(hd_grass, HD, 0)
    cells = []
    index_path = os.path.join(ROOT, "assets", "world", "props", "index.json")
    index = json.load(open(index_path)) if write else None
    for kind, fn in CAPITAL.items():
        looks = CAPITAL_LOOKS.get(kind, 1)
        for v in range(looks):
            im, base = draw_prop(fn(v), ss=2)
            print("drew", kind, v, flush=True)
            if write:
                im.save(os.path.join(ROOT, "assets", "world", "props", "%s_%d.png" % (kind, v)))
            cells.append(("%s %d" % (kind, v) if looks > 1 else kind, im, base))
        if write:
            bb = im.getbbox()
            wu = (bb[2] - bb[0]) / PROP_RES
            index[kind] = index_entry(im, base, PROP_RES, looks, None if kind == "rooftops" else [round(wu * 0.12), 3, round(wu * 0.5)])
    if write:
        with open(index_path, "w") as fh:
            json.dump(index, fh, indent=1, sort_keys=True)
            fh.write("\n")
        print("wrote the capital's pictures and index entries")
    hero = character()
    W_ = 2000
    x = y = 10
    rowh = 0
    placed = []
    for name, im, base in cells:
        cw, ch = im.width + 20, im.height + 10
        if x + cw > W_ - 10:
            x, y, rowh = 10, y + rowh + 24, 0
        placed.append((name, im, base, x, y))
        x += cw + 10
        rowh = max(rowh, ch)
    sheet = Image.new("RGB", (W_, y + rowh + 60), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    for name, im, base, x, y in placed:
        bg = Image.new("RGBA", (im.width + 20, im.height + 10))
        for ty in range(0, bg.height, 64):
            for tx in range(0, bg.width, 64):
                bg.paste(gr_, (tx, ty))
        bg.alpha_composite(im, (10, 5))
        if name == "keep":                    # a character beside the keep, for scale
            hb = hero.getbbox()
            bg.alpha_composite(hero.resize((hero.width * 2, hero.height * 2), Image.NEAREST),
                               (int(10 + base[0] + 70), int(5 + base[1] - hb[3] * 2 + 64)))
        d.text((x, y + 16), name, fill=(210, 198, 170))
        sheet.paste(bg.convert("RGB"), (x, y + 30))
    d.text((10, sheet.height - 20), "Thornhold's buildings (MAPS.md 8), in the muted, weathered look, at the game's size; a character beside the keep.",
           fill=(232, 220, 190))
    sheet.save(os.path.join(OUT, "capital-sample.png"))
    print("wrote docs/world-art/capital-sample.png", sheet.size)



# --- town ground: paving, street setts and planks (DECISIONS 54, ART 7, MAPS 8) ----------------------
#
# `python3 tools/world_art.py town-ground` draws, at 64 pixels a tile like the rest of the ground:
#   paving_0..3   flagstones for town squares: large, pale, even slabs, joints a shade darker
#   street_0..3   setts for streets: small dressed stones in running bond, a little warmer and darker
#   planks_0..3   boards for quays and piers: running east and west, butt joints and nails, weathered
# and the sample docs/world-art/town-ground-sample.png. Only these twelve pictures are written; the
# other tiles are untouched. The kinds need tile ids in sim/tiles.gd and an entry in view/main.gd's
# tile table (Client line, ART.md 7).

narrow("t_wstone", 2.8, 4.9, "g_pave")
narrow("w_cobble2", 2.9, 5.0, "g_pave2")
narrow("w_cobble2", 2.3, 4.5, "g_sett")
narrow("w_stone", 2.4, 4.6, "g_sett2")
narrow("t_timber", 2.6, 5.4, "g_plank")
narrow("t_timber", 2.0, 4.6, "g_plank2")


def _cracks(im, rnd, n, mat, tone, inside):
    """A few fine cracks: short walks of one-pixel marks, kept inside the stones (`inside(x, y)`)."""
    for _ in range(n):
        x, y = rnd.randrange(T), rnd.randrange(T)
        dx, dy = rnd.choice(((1, 0), (0, 1), (1, 1), (1, -1)))
        for _k in range(rnd.randint(4, 9)):
            xx, yy = x % T, y % T
            if not inside(xx, yy):
                break
            put(im, xx, yy, mat, tone)
            x += dx + (rnd.random() < 0.3) * rnd.choice((-1, 1)) * (dx == 0)
            y += dy + (rnd.random() < 0.3) * rnd.choice((-1, 1)) * (dy == 0)


def hd_paving(v):
    """Flagstones for a square: large oblong slabs in three courses, staggered by a half, pale and even."""
    im = hd_stones(3200 + v, 3, 2, ("g_pave", "g_pave", "g_pave2"), 0.56, 0.26, stagger=0.5, gap=1.0,
                   rnd_size=0.04, value_jitter=0.05, round_k=0.15)
    rnd = random.Random(3250 + v)
    joint = set(g.MAT["g_pave"][0][:3]) | set(g.MAT["g_pave2"][0][:3])
    _cracks(im, rnd, 2, "g_pave", 2, lambda x, y: im.getpixel((x, y))[:3] not in joint)
    for _ in range(3):         # a worn spot or a stain, a shade darker
        x, y = rnd.randrange(T), rnd.randrange(T)
        for dx in range(rnd.randint(2, 4)):
            c = im.getpixel(((x + dx) % T, y))
            im.putpixel(((x + dx) % T, y), shift_tone(c, -1))
    return im


def hd_street(v):
    """Setts for a street: small dressed stones, wider than tall, in running bond."""
    return hd_stones(3300 + v, 5, 4, ("g_sett", "g_sett", "g_sett2"), 0.52, 0.22, stagger=0.5, gap=1.0,
                     rnd_size=0.10, value_jitter=0.05)


def hd_planks(v):
    """Boards for a quay or pier, running east and west: five boards a tile, a butt joint in each at its
    own place (wrapping), two nails at every joint, the grain a faint line along the board."""
    rnd = random.Random(3400 + v)
    n = 5
    bh = T / n
    boards = []
    same = random.Random(3399)              # a board keeps its wood and shade from tile to tile: no seam
    for b in range(n):
        joint = rnd.uniform(0, T)
        boards.append((joint, same.choice(("g_plank", "g_plank", "g_plank2")), 0.50 + same.uniform(-0.06, 0.06),
                       same.uniform(0, 100)))
    im = Image.new("RGBA", (T, T))
    n1 = tile_noise(3400 + v, 4.0 * HD)
    gap = 0.9 * HD
    for py in range(T):
        for px in range(T):
            y = py + 0.5
            b = int(y / bh) % n
            joint, mat, val, ph = boards[b]
            ry = y - b * bh
            x = px + 0.5
            dj = abs(wd(x, joint))
            if ry < gap or dj < gap * 0.6:                 # the gap between boards: dark
                im.putpixel((px, py), grain(mat, 0.08, rnd) + (255,))
                continue
            s = val
            if ry < gap + 1.2:                             # the board's upper edge catches the light
                s += 0.12
            elif ry > bh - 1.5:                            # its lower edge in shade
                s -= 0.12
            s += 0.05 * math.sin(2 * math.pi * 3 * x / T + ph + 2.0 * math.sin(y * 0.9 + ph)) + 0.15 * n1(x, y)
            im.putpixel((px, py), grain(mat, s, rnd) + (255,))
    for b in range(n):                                     # nails beside each joint
        joint = boards[b][0]
        for side in (-1, 1):
            nx = int(joint + side * 2.6 * HD) % T
            for ny in (int(b * bh + bh * 0.35), int(b * bh + bh * 0.75)):
                put(im, nx, ny, "w_pebble", 2)
                put(im, nx, ny - 1 if ny > 0 else ny, "w_pebble", 4)
    for _ in range(2 + v % 2):                             # a knot or a dark stain
        x, y = rnd.randrange(T), rnd.randrange(T)
        if im.getpixel((x, y))[:3] != tuple(g.MAT["g_plank"][0][0]):
            put(im, x, y, "t_timber", 2)
            put(im, (x + 1) % T, y, "t_timber", 3)
    return im


TOWN_GROUND = (("paving", hd_paving), ("street", hd_street), ("planks", hd_planks))


def town_ground():
    """The three town kinds, four looks each, into assets/world/; then the sample."""
    dest = os.path.join(ROOT, "assets", "world")
    out = {}
    for kind, fn in TOWN_GROUND:
        for v in range(4):
            im = at_res(fn, HD, v)
            assert im.size == (64, 64)
            im.save(os.path.join(dest, "%s_%d.png" % (kind, v)))
            out["%s_%d" % (kind, v)] = im
    print("wrote %d town ground tiles into assets/world/" % len(out))
    town_ground_sample(out)
    return out


def _load_world(name):
    return Image.open(os.path.join(ROOT, "assets", "world", name + ".png")).convert("RGBA")


def _put_prop(sc, kind, tx, ty, look=0, z=2):
    """A prop from assets/world/props/ with its base point on tile (tx, ty)'s bottom middle, as the view does."""
    import json
    idx = json.load(open(os.path.join(ROOT, "assets", "world", "props", "index.json")))[kind]
    im = Image.open(os.path.join(ROOT, "assets", "world", "props", "%s_%d.png" % (kind, look))).convert("RGBA")
    ppu = idx.get("ppu", 2)
    k = z / ppu
    if k != 1:
        im = im.resize((int(im.width * k), int(im.height * k)), Image.NEAREST)
    bx, by = idx["base"]
    sc.alpha_composite(im, (int((tx * 32 + 16) * z - bx * z), int((ty + 1) * 32 * z - by * z)))


def _put_fig(sc, im, tx, ty, z=2):
    bb = im.getbbox()
    w_, h_ = im.width * z, im.height * z
    shadow(sc, (tx * 32 + 16) * z, ((ty + 1) * 32 - 4.5) * z, max(8, (bb[2] - bb[0]) * 0.42) * z, 3.0 * z, 0.5)
    sc.alpha_composite(im.resize((w_, h_), Image.NEAREST),
                       (int((tx * 32 + 16) * z - w_ / 2), int(((ty + 1) * 32 - 4) * z - bb[3] * z)))


def town_ground_sample(t=None):
    """A corner of a harbour town: a paved square with a well, setts streets into it, a planked quay
    along the water, grass beyond; each kind tiled by the game's position hash, people standing on it."""
    t = t or {}
    look = lambda k, v: t.get("%s_%d" % (k, v)) or _load_world("%s_%d" % (k, v))
    cols, rows = 16, 11
    grid = {}
    for y in range(rows):
        for x in range(cols):
            grid[(x, y)] = "grass"
    for y in range(2, 7):
        for x in range(5, 11):
            grid[(x, y)] = "paving"
    for y in range(0, 8):
        for x in (7, 8):
            grid.setdefault((x, y), "street")
            if grid[(x, y)] == "grass":
                grid[(x, y)] = "street"
    for x in range(0, 16):
        for y in (4,):
            if grid[(x, y)] == "grass":
                grid[(x, y)] = "street"
    for x in range(cols):
        grid[(x, 8)] = "planks"
        grid[(x, 9)] = "water"
        grid[(x, 10)] = "water"
    for (x, y) in ((6, 9), (7, 9), (6, 10), (7, 10)):      # a pier out from the quay
        grid[(x, y)] = "planks"
    sc = Image.new("RGBA", (cols * 64, rows * 64))
    n_of = {"grass": 4, "paving": 4, "street": 4, "planks": 4, "water": 2}
    for (x, y), k in grid.items():
        v = vary(x, y) % n_of[k]
        im = _load_world("water_0_%d" % v) if k == "water" else (look(k, v) if k in ("paving", "street", "planks")
                                                                 else _load_world("%s_%d" % (k, v)))
        sc.paste(im, (x * 64, y * 64))
    _put_prop(sc, "well", 8, 3)
    _put_prop(sc, "house_s", 2, 3)
    _put_prop(sc, "house_m", 13, 3)
    _put_prop(sc, "barrel", 11, 8)
    _put_prop(sc, "crate", 12, 8)
    _put_prop(sc, "lamp_post", 5, 6)
    cre = os.path.join(ROOT, "assets", "world", "creatures")
    figs = [(character(), 9, 5), (Image.open(os.path.join(cre, "porter", "d_0.png")), 7, 7),
            (Image.open(os.path.join(cre, "porter", "u_0.png")), 6, 9)]
    for (im, x, y) in sorted(figs, key=lambda q: q[2]):
        _put_fig(sc, im.convert("RGBA"), x, y)
    # the twelve tiles alone, at the game's size, under the scene
    strip_h = 64 + 26
    sheet = Image.new("RGB", (sc.width + 20, sc.height + 44 + strip_h + 10), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "Town ground (DECISIONS 54): flagstone paving for squares, setts for streets, planks for quays "
                    "and piers. 64 pixels a tile, four looks each, chosen by position.", fill=(232, 220, 190))
    d.text((10, 24), "The layout is a sketch for the sample; the maps place the kinds (Client line).", fill=(210, 198, 170))
    sheet.paste(sc.convert("RGB"), (10, 40))
    y0 = 40 + sc.height + 10
    x = 10
    for kind, _fn in TOWN_GROUND:
        d.text((x, y0), kind + " 0-3", fill=(210, 198, 170))
        for v in range(4):
            sheet.paste(look(kind, v).convert("RGB"), (x + v * 66, y0 + 16))
        x += 4 * 66 + 24
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "town-ground-sample.png"))
    print("wrote docs/world-art/town-ground-sample.png", sheet.size)



# --- soft edges between kinds of ground (DECISIONS 53, ART 6, GROUND-STUDY option F) -----------------
#
# `python3 tools/world_art.py ground-edges` draws see-through overlays, 64 by 64, into
# assets/world/edges/ and the sample docs/world-art/ground-edges-sample.png.
#
# How the view uses them: a tile is drawn as it is now, then, for each kind in EDGE_ORDER that ranks
# above the tile's own kind, the overlay of that kind picked by where that kind lies round the tile:
#   <kind>_<mask>.png   mask = the sides where a neighbour is that kind: N=1, E=2, S=4, W=8 (1..15)
#   <kind>_<corner>.png corner = ne, se, sw, nw: the diagonal neighbour is that kind and neither of
#                       the two sides beside that corner is (drawn after the side piece)
# The overlay is the higher kind's own ground spilling a ragged lip onto the lower tile, with a faint
# shade under its rim. `shore_*` is the one exception: it is drawn on water (and lava is left hard)
# wherever any land is beside it, whatever that land is: shallower water and a broken line of foam.
# Every edge is exactly EDGE_DEPTH deep where it meets a tile's corner, so pieces line up across tiles.

EDGE_ORDER = ["road", "dirt", "sand", "grass", "snow"]     # low to high: a higher kind spills onto a lower one
EDGE_KINDS = {"grass": (hd_grass, 7.0), "snow": (hd_snow, 7.0), "sand": (hd_sand, 6.0), "dirt": (hd_dirt, 5.0)}
EDGE_DEPTH = 7.0          # pixels (of 64) at the tile's corners
CORNERS = {"ne": (64, 0), "se": (64, 64), "sw": (0, 64), "nw": (0, 0)}


def _edge_wave(seed, t, amp):
    """A ragged line along a side: zero at both ends of the tile, so neighbours meet at EDGE_DEPTH."""
    rnd = random.Random(seed)
    s = 0.0
    for k in (2, 3, 5, 7):
        s += rnd.uniform(-1, 1) / (k ** 0.6) * math.sin(math.pi * k * t / 64.0 + 0) * (1 if k % 2 else 1)
    return amp * s


def _smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k * 0.25


def _edge_field(mask, corner, wave_amp, seed):
    """A signed field over the 64 by 64 tile: below 0 inside the spilled lip."""
    def f(x, y):
        best = 1e9
        if corner:
            cx, cy = CORNERS[corner]
            r = math.hypot(x - cx, y - cy)
            ang = math.atan2(abs(y - cy), abs(x - cx))            # 0..pi/2 from the corner's two sides
            wob = wave_amp * 0.5 * math.sin(ang * 4) * random.Random(seed + 9).uniform(-1, 1)
            return r - EDGE_DEPTH - wob
        for bit, (d, t, sd) in ((1, (y, x, 1)), (2, (64 - x, y, 2)), (4, (64 - y, x, 3)), (8, (x, y, 4))):
            if mask & bit:
                v = d - EDGE_DEPTH - _edge_wave(seed * 10 + sd, t, wave_amp)
                best = v if best > 1e8 else _smin(best, v, 10.0)
        return best
    return f


def edge_piece(kind, mask=0, corner=None):
    """One overlay: the kind's own ground inside the lip, its rim a tone darker, a soft shade beyond."""
    rnd = random.Random(3500 + mask * 7 + len(corner or ""))
    if kind == "shore":
        return shore_piece(mask, corner)
    fn, amp = EDGE_KINDS[kind]
    src = at_res(fn, HD, (mask + (3 if corner else 0)) % 4)
    field_ = _edge_field(mask, corner, amp * 0.5, 3600 + EDGE_ORDER.index(kind))
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    for py in range(64):
        for px in range(64):
            v = field_(px + 0.5, py + 0.5) + rnd.uniform(-0.9, 0.9)
            if v < -1.4:
                out.putpixel((px, py), src.getpixel((px, py)))
            elif v < 0:
                out.putpixel((px, py), shift_tone(src.getpixel((px, py)), -1))
            elif v < 3.0:                     # the shade the lip casts on the lower ground
                out.putpixel((px, py), (0, 0, 0, int(70 * (1 - v / 3.0))))
    if kind == "grass":                       # a few blades over the rim
        for _ in range(10):
            px, py = rnd.randrange(64), rnd.randrange(64)
            v = field_(px + 0.5, py + 0.5)
            if 0 < v < 2.5:
                put(out, px, py, "g_grass", 3)
    return out


def shore_piece(mask=0, corner=None):
    """On water, beside land: a band of shallower water and a broken line of foam against the bank."""
    rnd = random.Random(3700 + mask + len(corner or ""))
    field_ = _edge_field(mask, corner, 2.0, 3790)
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    shallow = g.MAT["g_shallow_n"][0]
    for py in range(64):
        for px in range(64):
            v = field_(px + 0.5, py + 0.5) - 7.0 + rnd.uniform(-1.2, 1.2)    # the shallows reach past the lip
            d_in = field_(px + 0.5, py + 0.5)
            if d_in < -EDGE_DEPTH + 2.2 and (px * 3 + py * 5) % 7 != 0:      # foam against the bank
                out.putpixel((px, py), shallow[6] + (255,))
            elif d_in < -EDGE_DEPTH + 3.4 and rnd.random() < 0.45:
                out.putpixel((px, py), shallow[5] + (255,))
            elif v < -2.0:
                out.putpixel((px, py), shallow[3 if rnd.random() < 0.6 else 2] + (170,))
            elif v < 2.0 and (px + py) % 2 == 0:                              # dithered into the deep
                out.putpixel((px, py), shallow[2] + (120,))
    return out


def edge_names():
    names = []
    for kind in list(EDGE_KINDS) + ["shore"]:
        for m in range(1, 16):
            names.append((kind, m, None))
        for c in CORNERS:
            names.append((kind, 0, c))
    return names


def ground_edges():
    """Every overlay into assets/world/edges/, its index, then the sample."""
    import json
    dest = os.path.join(ROOT, "assets", "world", "edges")
    os.makedirs(dest, exist_ok=True)
    out = {}
    for (kind, m, c) in edge_names():
        im = edge_piece(kind, m, c)
        name = "%s_%s" % (kind, c or m)
        im.save(os.path.join(dest, name + ".png"))
        out[name] = im
    index = {"order": EDGE_ORDER, "kinds": sorted(EDGE_KINDS), "shore_on": ["water"], "size": [64, 64],
             "sides": {"n": 1, "e": 2, "s": 4, "w": 8}, "corners": sorted(CORNERS),
             "how": "draw the tile, then for each kind in order above the tile's own: <kind>_<side mask>, "
                    "then <kind>_<corner> for a diagonal neighbour of that kind with neither side beside it; "
                    "on water, shore_* the same way for any land neighbour"}
    with open(os.path.join(dest, "index.json"), "w") as fh:
        json.dump(index, fh, indent=1, sort_keys=True)
        fh.write("\n")
    print("wrote %d edge overlays into assets/world/edges/" % len(out))
    ground_edges_sample(out)
    return out


def edges_for(grid, x, y):
    """The overlays a tile gets, in drawing order: the view's lookup, written here as its reference."""
    own = grid.get((x, y))
    got = []

    def k_at(dx, dy):
        return grid.get((x + dx, y + dy))
    if own == "water":
        land = lambda k: k is not None and k not in ("water", "lava")
        m = (1 if land(k_at(0, -1)) else 0) | (2 if land(k_at(1, 0)) else 0) | (4 if land(k_at(0, 1)) else 0) | \
            (8 if land(k_at(-1, 0)) else 0)
        if m:
            got.append("shore_%d" % m)
        for c, (dx, dy, sa, sb) in (("ne", (1, -1, 1, 2)), ("se", (1, 1, 4, 2)), ("sw", (-1, 1, 4, 8)), ("nw", (-1, -1, 1, 8))):
            if land(k_at(dx, dy)) and not (m & sa) and not (m & sb):
                got.append("shore_" + c)
        return got
    if own not in EDGE_ORDER:
        return got
    for kind in EDGE_ORDER[EDGE_ORDER.index(own) + 1:]:
        if kind not in EDGE_KINDS:
            continue
        m = (1 if k_at(0, -1) == kind else 0) | (2 if k_at(1, 0) == kind else 0) | (4 if k_at(0, 1) == kind else 0) | \
            (8 if k_at(-1, 0) == kind else 0)
        if m:
            got.append("%s_%d" % (kind, m))
        for c, (dx, dy, sa, sb) in (("ne", (1, -1, 1, 2)), ("se", (1, 1, 4, 2)), ("sw", (-1, 1, 4, 8)), ("nw", (-1, -1, 1, 8))):
            if k_at(dx, dy) == kind and not (m & sa) and not (m & sb):
                got.append("%s_%s" % (kind, c))
    return got


def ground_edges_sample(pieces=None):
    """One patch of land drawn twice: hard square edges as now (left), and with the overlays (right)."""
    pieces = pieces or {}
    cols, rows = 12, 10
    grid = {}
    for y in range(rows):
        for x in range(cols):
            grid[(x, y)] = "grass"
    for y in range(rows):                                       # a road with a bend
        grid[(5 if y < 5 else 6, y)] = "road"
    grid[(6, 4)] = "road"
    for (x, y) in ((1, 1), (2, 1), (1, 2), (2, 2), (3, 2), (2, 3)):   # a patch of dirt
        grid[(x, y)] = "dirt"
    for y in range(rows):                                       # a beach and the sea on the right
        for x in range(cols):
            if x >= 10 - (y // 4) or (x == 9 and y in (2, 3)):
                grid[(x, y)] = "water"
            elif x >= 8 - (y // 4):
                grid[(x, y)] = "sand"
    for (x, y) in ((0, 7), (1, 7), (0, 8), (1, 8), (2, 8), (0, 9), (1, 9), (2, 9), (3, 9)):   # snow in a corner
        grid[(x, y)] = "snow"
    grid[(4, 6)] = "water"                                      # a pond
    tiles = {}
    for k, fn, n in (("grass", hd_grass, 4), ("road", hd_road, 4), ("dirt", hd_dirt, 4), ("sand", hd_sand, 4),
                     ("snow", hd_snow, 4)):
        tiles[k] = [at_res(fn, HD, v) for v in range(n)]
    tiles["water"] = [at_res(hd_water, HD, 0, v) for v in range(2)]

    def scene(soft):
        sc = Image.new("RGBA", (cols * 64, rows * 64))
        for (x, y), k in grid.items():
            sc.paste(tiles[k][vary(x, y) % len(tiles[k])], (x * 64, y * 64))
        if soft:
            for (x, y) in sorted(grid):
                for name in edges_for(grid, x, y):
                    im = pieces.get(name)
                    if im is None:
                        kind, rest = name.split("_")
                        im = edge_piece(kind, int(rest) if rest.isdigit() else 0, None if rest.isdigit() else rest)
                    sc.alpha_composite(im, (x * 64, y * 64))
        return sc
    a, b = scene(False), scene(True)
    _put_fig(b, character(), 5, 5)
    _put_fig(a, character(), 5, 5)
    sheet = Image.new("RGB", (a.width * 2 + 30, a.height + 60), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "Soft edges between kinds of ground (DECISIONS 53): left, hard square edges as now; right, the same "
                    "tiles with the edge overlays, picked by neighbours.", fill=(232, 220, 190))
    d.text((10, 24), "Grass, snow, sand and dirt spill a ragged lip onto lower ground (road < dirt < sand < grass < snow); "
                     "water gets shallows and foam beside any land.", fill=(210, 198, 170))
    sheet.paste(a.convert("RGB"), (10, 46))
    sheet.paste(b.convert("RGB"), (a.width + 20, 46))
    sheet.save(os.path.join(OUT, "ground-edges-sample.png"))
    print("wrote docs/world-art/ground-edges-sample.png", sheet.size)



# --- the first town buildings redrawn with Thornhold's detail (DECISIONS 56, ART 9) --------------------

FIRST_TOWN = ("house_s", "house_m", "temple", "bank", "smithy", "inn")


def first_town(kinds=None):
    """Redraw the first town buildings into assets/world/props/ and their index entries (the rest of
    the index is left alone), then docs/world-art/first-town-sample.png: each as it was beside the new."""
    import json
    dest = os.path.join(ROOT, "assets", "world", "props")
    path_ = os.path.join(dest, "index.json")
    index = json.load(open(path_))
    rows = []
    for kind in (kinds or FIRST_TOWN):
        old_path = os.path.join(dest, "%s_0.png" % kind)
        old = Image.open(old_path).convert("RGBA") if os.path.exists(old_path) else None
        im, base = draw_prop(PROPS[kind](0), ss=2)
        im.save(old_path)
        bb = im.getbbox()
        wu = (bb[2] - bb[0]) / PROP_RES
        index[kind] = index_entry(im, base, PROP_RES, 1, [round(wu * 0.12), 3, round(wu * 0.5)])
        rows.append((kind, old, im))
        print("prop", kind, flush=True)
    with open(path_, "w") as f:
        json.dump(index, f, indent=1, sort_keys=True)
        f.write("\n")
    first_town_sample(rows)


def first_town_sample(rows):
    gr_ = [at_res(hd_grass, HD, v) for v in range(4)]
    pad = 12
    cw = max(max(o.width if o else 0, n.width) for _, o, n in rows) + 2 * pad
    cells = []
    for kind, old, new in rows:
        ch = max(old.height if old else 0, new.height) + 2 * pad
        pair = []
        for im in (old, new):
            bg = Image.new("RGBA", (cw, ch))
            for ty in range(0, ch, 64):
                for tx in range(0, cw, 64):
                    bg.paste(gr_[(tx // 64 + ty // 64) % 4], (tx, ty))
            if im is not None:
                bg.alpha_composite(im, ((cw - im.width) // 2, ch - im.height - pad))
            pair.append(bg)
        cells.append((kind, pair))
    W_ = 2 * cw + 30
    H_ = 56 + sum(p[0].height + 24 for _, p in cells)
    sheet = Image.new("RGB", (W_, H_), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "The first town buildings redrawn with Thornhold's detail (DECISIONS 56): as they were (left) "
                    "and now (right), at the game's size.", fill=(232, 220, 190))
    d.text((10, 24), "Same footprints, so the maps need no change.", fill=(210, 198, 170))
    y = 46
    for kind, (a, b) in cells:
        d.text((10, y), kind + " (was)", fill=(210, 198, 170))
        d.text((cw + 20, y), kind + " (now)", fill=(210, 198, 170))
        sheet.paste(a.convert("RGB"), (10, y + 14))
        sheet.paste(b.convert("RGB"), (cw + 20, y + 14))
        y += a.height + 24
    sheet.save(os.path.join(OUT, "first-town-sample.png"))
    print("wrote docs/world-art/first-town-sample.png", sheet.size)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "sample":
        sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "tiles":
        tiles_hd()      # the second version (64 pixels a tile); `tiles-v1` draws the first
    elif len(sys.argv) > 2 and sys.argv[1] == "props-sample":
        props_sample(sys.argv[2])
    elif len(sys.argv) > 1 and sys.argv[1] == "capital-sample":
        capital_sheet()
    elif len(sys.argv) > 1 and sys.argv[1] == "capital":
        capital_sheet(write=True)
    elif len(sys.argv) > 1 and sys.argv[1] == "loot":
        loot_sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "first-town":
        first_town(sys.argv[2:] or None)
    elif len(sys.argv) > 1 and sys.argv[1] == "ground-edges":
        ground_edges()
    elif len(sys.argv) > 1 and sys.argv[1] == "town-ground":
        town_ground()
    elif len(sys.argv) > 1 and sys.argv[1] == "river-sample":
        river_sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "river-pieces":
        river_sample(river_pieces())
    elif len(sys.argv) > 1 and sys.argv[1] == "props-extra":
        props_extra(sys.argv[2:] or None)
    elif len(sys.argv) > 1 and sys.argv[1] == "trees-props":
        full_sheet(trees_full(), props_full())
    elif len(sys.argv) > 1 and sys.argv[1] == "trees-sample":
        trees_sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "skins":
        skins()
    elif len(sys.argv) > 1 and sys.argv[1] == "skins-sample":
        skins_sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "tiles-v1":
        tiles()
    elif len(sys.argv) > 1 and sys.argv[1] == "creatures-round2":
        round2_sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "creatures-new":
        new_creatures_sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "creatures-sample":
        creatures_sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "creatures":
        creatures()
    elif len(sys.argv) > 1 and sys.argv[1] == "ground-study":
        ground_study()
    elif len(sys.argv) > 1 and sys.argv[1] == "creatures-index":
        creatures_index()
    else:
        print(__doc__)
