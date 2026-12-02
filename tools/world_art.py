"""World and creature art in the characters' style (docs/PARALLEL.md 3.B).

    python3 tools/world_art.py sample      writes docs/world-art/sample.png (step B0)
    python3 tools/world_art.py tiles       every tile into assets/world/, docs/world-art/tiles.png and TILES.md (B1)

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


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "sample":
        sample()
    elif len(sys.argv) > 1 and sys.argv[1] == "tiles":
        tiles()
    else:
        print(__doc__)
