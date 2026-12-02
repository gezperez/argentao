"""The gear sample sheet (docs/GEAR_ART.md, step G0): a few bodies, heads,
armours, helmets, shields, weapons and glows drawn from recipes, on one page
for the owner to judge. It touches nothing in the game.

    python3 tools/gear_sample.py            # writes docs/gear-sample.png

How a picture is made (GEAR_ART 8.1): a part is a list of rounded forms, each
with a material; the forms are lit from the upper left, shrunk to true pixels
and snapped to the material's tones with a dither; then the outline and the
pixels set by hand. Needs Pillow only.
"""
from PIL import Image, ImageChops, ImageDraw
import math, os, random, sys

W, H, SS = 56, 80, 4            # one frame, and samples per pixel side
DROP = 6                         # rows left clear above the head for crests, horns and raised weapons
SCALE = 5                        # how large the sheet shows a pixel
RES = 1                          # true pixels per unit of a recipe: 2 draws everything at twice the detail
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
LIGHT = (-0.52, -0.62, 0.59)


def ramp(*hexes):
    return [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in hexes]


# name: (seven tones dark to light, shine, dither strength, texture)
MAT = {
    "iron":    (ramp("14161a", "24282e", "3a4048", "565e68", "78828c", "9ea8b0", "c8d0d4"), 0.5, 0.8, None),
    "steel":   (ramp("161a24", "2a3242", "46546a", "6c7c92", "98a8b8", "c8d4dc", "f2f6f8"), 0.9, 0.7, None),
    "dsteel":  (ramp("0c0e14", "181c26", "282e3c", "3e4656", "5a6474", "808a98", "b4bcc6"), 0.9, 0.7, None),
    "brass":   (ramp("2c1a08", "5a3a10", "8e6218", "c2921e", "e8c048", "fbe07a", "fff6c0"), 1.0, 0.6, None),
    "silver":  (ramp("20242a", "3c444e", "626c78", "8e98a4", "bcc4cc", "e2e6ea", "ffffff"), 1.0, 0.6, None),
    "mail":    (ramp("101216", "1e2228", "323a44", "4c5662", "6e7a86", "98a4ae", "c4ccd2"), 0.3, 1.0, "mail"),
    "leather": (ramp("140c06", "281608", "40260e", "5e3a18", "805426", "a0723a", "c09458"), 0.15, 0.9, None),
    "dleather": (ramp("0a0806", "16100c", "241a12", "36281c", "4c3a28", "66503a", "866c50"), 0.2, 0.9, None),
    "fur":     (ramp("1e1a16", "38302a", "564a40", "786a5c", "9e9080", "c6baa8", "eae2d4"), 0.0, 1.0, "fur"),
    "undyed":  (ramp("2a261e", "4a4436", "6c644f", "8e866c", "b0a88c", "cec8ae", "e8e4d0"), 0.0, 0.9, "fold"),
    "crimson": (ramp("1c0406", "3c080c", "641014", "8e1a1c", "b82e28", "dc5a40", "f49070"), 0.2, 0.8, "fold"),
    "blue":    (ramp("060a18", "0e1630", "18264e", "243a74", "34549c", "5078c4", "86a8e4"), 0.2, 0.8, "fold"),
    "violet":  (ramp("0e0618", "1e0e32", "341a52", "4e2a76", "6c429a", "9066be", "ba98dc"), 0.2, 0.8, "fold"),
    "pale":    (ramp("3a3428", "5e563e", "867c58", "ac a074".replace(" ", ""), "ccc296", "e6deb8", "f8f4dc"), 0.1, 0.7, None),
    "skin":    (ramp("3c2018", "62382a", "8c543c", "b47854", "d49c74", "eabc96", "f8dcc0"), 0.1, 0.5, None),
    "skin_soft": (ramp("8a5a44", "b07c5c", "d09c78", "e6b892", "f2cca8", "f8dabc", "fde8d0"), 0.0, 0.18, None),
    "skin_orc": (ramp("14200e", "24361a", "38502a", "50703c", "6e9052", "90ae72", "b4cc98"), 0.1, 0.5, None),
    "hair_brown": (ramp("0e0806", "20120a", "341e10", "4c2e18", "684224", "885a34", "a87848"), 0.2, 0.9, "fur"),
    "hair_red": (ramp("1a0804", "38100a", "5c1c0e", "842c12", "aa441a", "cc6628", "e89048"), 0.2, 0.9, "fur"),
    "hair_grey": (ramp("1a1a1c", "303034", "4a4a50", "68686e", "8a8a90", "b0b0b4", "d8d8da"), 0.2, 0.9, "fur"),
    "wood":    (ramp("140c06", "26160a", "3c2410", "56361a", "724c28", "8e663a", "aa8452"), 0.1, 0.9, "grain"),
    "bone":    (ramp("2a261c", "4a4434", "6e6650", "928a70", "b6ae92", "d6d0b6", "f0ecda"), 0.3, 0.7, None),
    "drake":   (ramp("04140e", "08261a", "0e3e2a", "16583c", "247850", "3c9a6a", "68c090"), 0.5, 1.0, "scale"),
    "ashplate": (ramp("060506", "0e0c0e", "181418", "241e22", "342a2e", "4a3c40", "6a585a"), 0.6, 0.8, "ember"),
    "ember":   (ramp("3a0c02", "6e1a04", "a83008", "dc5410", "f88a24", "ffc050", "fff0a8"), 0.0, 0.5, None),
    "crystal": (ramp("0a1c3a", "12346a", "1e54a0", "3480d0", "5cacec", "9cd4fa", "e8f8ff"), 1.0, 0.5, None),
    "forest":  (ramp("06120a", "0e2414", "183a20", "24522e", "347040", "509058", "7cb47c"), 0.1, 0.8, "fold"),
    "mithril": (ramp("1c2630", "36485a", "587088", "80a0b8", "a8c8dc", "d0e6f2", "f4fcff"), 1.0, 0.6, None),
    "gem_red": (ramp("2a0206", "5a0610", "8e0e1c", "c21c2c", "e84848", "fa8a80", "ffd8d0"), 1.0, 0.4, None),
}


# --- forms: each returns a height at (x, y), or -1 outside ------------------

def ell(cx, cy, rx, ry, hm=1.0):
    def f(x, y):
        d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
        return hm * math.sqrt(1 - d) if d < 1 else -1
    return f


def tube(cx0, cx1, y0, y1, r0, r1, hm=1.0):
    def f(x, y):
        if y < y0 or y > y1:
            return -1
        t = (y - y0) / (y1 - y0)
        d = (x - (cx0 + (cx1 - cx0) * t)) / (r0 + (r1 - r0) * t)
        return hm * math.sqrt(1 - d * d) if abs(d) < 1 else -1
    return f


def slab(cx, y0, y1, w0, w1, hm=0.5, bulge=0.6):
    def f(x, y):
        if y < y0 or y > y1:
            return -1
        t = (y - y0) / (y1 - y0)
        d = abs(x - cx) / (w0 + (w1 - w0) * t)
        return hm * (1 - bulge * d * d) if d < 1 else -1
    return f


def bar(x0, y0, x1, y1, half, hm=0.5, taper=0.0):
    """A straight piece from one point to another; taper 1 ends in a point."""
    length = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / length, (y1 - y0) / length

    def f(x, y):
        a = (x - x0) * ux + (y - y0) * uy
        p = -(x - x0) * uy + (y - y0) * ux
        if a < 0 or a > length:
            return -1
        hw = half * (1 - taper * a / length)
        if taper and length - a < 3:
            hw = min(hw, half * (length - a) / 3 + 0.2)
        return hm * (1 - 0.6 * abs(p) / hw) if abs(p) < hw else -1
    return f


def kite(cx, y0, y1, w, hm=0.7, point=0.45):
    """A shield: full width to `point` of its height, then drawn to a tip."""
    def width(t):
        ww = w * (1.0 if t < point else max(0.0, 1 - ((t - point) / (1 - point)) ** 1.6))
        return w * (0.82 + 0.18 * t / 0.08) if t < 0.08 else ww

    def f(x, y):
        if y < y0 or y > y1:
            return -1
        t = (y - y0) / (y1 - y0)
        ww = width(t)
        if ww <= 0:
            return -1
        d = abs(x - cx) / ww
        if d >= 1:
            return -1
        edge = min(1 - d, t * 6, (1 - t) * 5)
        return hm * (0.55 + 0.45 * min(1.0, edge * 2.2))
    f.width = width
    return f


def path(points, half, hm=0.5, taper=0.0):
    """A piece that follows a bent line: a curved blade, a bow's limb."""
    segs = []
    total = 0.0
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        segs.append((x0, y0, (x1 - x0) / length, (y1 - y0) / length, length, total))
        total += length

    def f(x, y):
        best = None
        for (x0, y0, ux, uy, length, before) in segs:
            a = max(0.0, min(length, (x - x0) * ux + (y - y0) * uy))
            d = math.hypot(x - (x0 + ux * a), y - (y0 + uy * a))
            if best is None or d < best[0]:
                best = (d, before + a)
        d, along = best
        hw = half * (1 - taper * along / total)
        if taper and total - along < 3:
            hw = min(hw, half * (total - along) / 3 + 0.2)
        return hm * (1 - 0.6 * d / hw) if d < hw else -1
    return f


def cut(form, hole):
    """`form` with `hole` taken out of it (a helm's face opening, an axe's curve)."""
    def f(x, y):
        return -1 if hole(x, y) >= 0 else form(x, y)
    return f


# --- the renderer -----------------------------------------------------------

class Part:
    """Forms in painter's order, with trim rules and pixels set by hand."""

    def __init__(self):
        self.shapes = []     # (name, material, form, trim or None)
        self.pixels = []     # (x, y, material, tone)
        self.anchors = {}

    def add(self, name, mat, form, trim=None):
        self.shapes.append((name, mat, form, trim))
        return self

    def px(self, x, y, mat, tone):
        self.pixels.append((int(round(x)), int(round(y)), mat, tone))
        return self


def render(part, seed=1):
    rnd = random.Random(seed)
    PW, PH = int(W * RES), int(H * RES)
    img = Image.new("RGBA", (PW, PH), (0, 0, 0, 0))
    ids = [[None] * PW for _ in range(PH)]
    shapes = part.shapes
    for py in range(PH):
        for px in range(PW):
            votes, shade = {}, {}
            n = 0
            for sy in range(SS):
                for sx in range(SS):
                    x = (px + (sx + 0.5) / SS) / RES
                    y = (py + (sy + 0.5) / SS) / RES
                    hit = None
                    for i in range(len(shapes) - 1, -1, -1):
                        h = shapes[i][2](x, y)
                        if h >= 0:
                            hit = (i, h)
                            break
                    if hit is None:
                        continue
                    i, h = hit
                    name, mat, fn, trim = shapes[i]
                    e = 0.3
                    hl, hr, hu, hd = fn(x - e, y), fn(x + e, y), fn(x, y - e), fn(x, y + e)
                    nx = 1.6 if hr < 0 else (-1.6 if hl < 0 else -(hr - hl) / (2 * e) * 2.2)
                    ny = 1.6 if hd < 0 else (-1.6 if hu < 0 else -(hd - hu) / (2 * e) * 2.2)
                    ln = math.sqrt(nx * nx + ny * ny + 1.0)
                    d = max(0.0, (nx * LIGHT[0] + ny * LIGHT[1] + LIGHT[2]) / ln)
                    tm = (trim(x, y, h) if trim else None) or mat
                    s = 0.16 + 0.70 * d + MAT[tm][1] * 0.55 * (d ** 9)
                    key = (i, tm)
                    votes[key] = votes.get(key, 0) + 1
                    shade[key] = shade.get(key, 0.0) + s
                    n += 1
            if n < SS * SS * 0.5:
                continue
            key = max(votes, key=lambda k: votes[k])
            i, tm = key
            s = shade[key] / votes[key]
            tones, _, dstr, tex = MAT[tm]
            if tex == "mail":
                s += 0.11 if (px + py) % 2 == 0 else -0.09
            elif tex == "fold":
                s += 0.09 * math.sin(px * 1.25 + py * 0.12)
            elif tex == "fur":
                s += rnd.uniform(-0.18, 0.18)
            elif tex == "grain":
                s += 0.07 * math.sin(py * 2.1 + px * 0.4)
            elif tex == "scale":
                s += (0.13 if (px + (py // 2)) % 2 == 0 else -0.05) - (0.10 if py % 2 == 1 else 0.0)
            elif tex == "ember":
                if (px * 7 + py * 13 + (px * py) % 5) % 11 == 0:
                    tm, tones, dstr = "ember", MAT["ember"][0], 0.5
                    s = 0.55 + rnd.uniform(0, 0.4)
            f = max(0.0, min(0.999, s)) * (len(tones) - 1)
            k = int(f)
            if f - k > 0.5 + ((BAYER[py % 4][px % 4] + 0.5) / 16.0 - 0.5) * dstr:
                k += 1
            img.putpixel((px, py), tones[min(k, len(tones) - 1)] + (255,))
            ids[py][px] = (i, tm)
    out = img.copy()
    W_, H_ = PW, PH
    for py in range(PH):
        for px in range(PW):
            if ids[py][px] is None:
                continue
            i, tm = ids[py][px]
            tones = MAT[tm][0]
            edge = any(not (0 <= px + dx < W_ and 0 <= py + dy < H_) or ids[py + dy][px + dx] is None
                       for dx, dy in ((1, 0), (0, 1), (-1, 0), (0, -1)))
            over = any(0 <= px + dx < W_ and 0 <= py + dy < H_ and ids[py + dy][px + dx] is not None
                       and ids[py + dy][px + dx][0] > i for dx, dy in ((1, 0), (0, 1)))
            if edge:
                out.putpixel((px, py), tones[0] + (255,))
            elif over:
                out.putpixel((px, py), tones[1] + (255,))
    for (x, y, mat, tone) in part.pixels:
        for by in range(int(RES)):
            for bx in range(int(RES)):
                X, Y = int(x * RES) + bx, int(y * RES) + by
                if 0 <= X < PW and 0 <= Y < PH:
                    out.putpixel((X, Y), MAT[mat][0][tone] + (255,))
    return out


# --- skeletons: where a body's joints are ---------------------------------------

# Proportions. "soft" is the design the owner chose on 2026-12-01: a round
# head with plain dark eyes, a short rounded body, smooth skin. "lean" is the
# first try (taller, a small detailed face), kept only so the first sample
# sheets can still be drawn.
STYLE = "soft"


def skeleton(kind):
    cx = W / 2.0
    if STYLE == "soft":
        if kind == "tall":
            # owner, 2026-12-01: a little taller, the head a little smaller, so helmets show well
            s = dict(head=24.5, neck=31.0, sh=32.5, sh_w=8.2, waist=45.0, waist_w=6.3,
                     hip=52.5, hip_w=7.6, knee=58.0, foot=64.0, arm_r=2.8, leg_r=3.3, leg_dx=3.7, hr=7.4)
        else:   # a dwarf or gnome: a broad, short frame, the head a touch larger for its body
            s = dict(head=31.0, neck=38.0, sh=39.5, sh_w=9.6, waist=50.0, waist_w=8.2,
                     hip=56.0, hip_w=9.2, knee=60.0, foot=64.0, arm_r=3.4, leg_r=3.9, leg_dx=4.6, hr=7.8)
        for k in ("head", "neck", "sh", "waist", "hip", "knee", "foot"):
            s[k] += DROP
        s["cx"] = cx
        s["hand_y"] = s["waist"] + 2.2
        s["main"] = (cx - s["sh_w"] - 2.2, s["hand_y"])
        s["off"] = (cx + s["sh_w"] + 2.2, s["hand_y"])
        return s
    if kind == "tall":
        s = dict(head=16.2, neck=23.5, sh=25.5, sh_w=8.8, waist=40.0, waist_w=6.4,
                 hip=48.5, hip_w=8.0, knee=54.5, foot=64.0, arm_r=2.9, leg_r=3.3, leg_dx=3.8)
    else:   # short: the same head and shoulders on a shorter, stockier frame
        s = dict(head=24.2, neck=31.5, sh=33.5, sh_w=9.4, waist=45.0, waist_w=7.4,
                 hip=52.0, hip_w=8.8, knee=57.0, foot=64.0, arm_r=3.2, leg_r=3.6, leg_dx=4.2)
    for k in ("head", "neck", "sh", "waist", "hip", "knee", "foot"):
        s[k] += DROP
    s["cx"] = cx
    s["hand_y"] = s["waist"] + 3.6
    s["main"] = (cx - s["sh_w"] - 2.2, s["hand_y"])        # the figure's right hand, on our left
    s["off"] = (cx + s["sh_w"] + 2.2, s["hand_y"])
    return s


def limbs(p, s, arm_mat, leg_mat, boot_mat, glove_mat):
    cx = s["cx"]
    for side, sign in (("L", -1), ("R", 1)):
        lx = cx + sign * s["leg_dx"]
        p.add("leg" + side, leg_mat, tube(lx, lx + sign * 0.5, s["hip"] - 6, s["foot"] - 1, s["leg_r"], s["leg_r"] - 0.6))
        p.add("boot" + side, boot_mat, ell(lx + sign * 1.0, s["foot"] + 0.5, 4.2, 2.6))
    for side, sign in (("L", -1), ("R", 1)):
        ax = cx + sign * (s["sh_w"] + 1.4)
        p.add("arm" + side, arm_mat, tube(ax, ax + sign * 0.8, s["sh"] + 2, s["hand_y"] - 1.5, s["arm_r"], s["arm_r"] - 0.4))
        p.add("hand" + side, glove_mat, ell(ax + sign * 0.8, s["hand_y"], 3.0, 2.9))


# --- bodies in their armour (GEAR_ART 5.2) ----------------------------------------

def body_bare(s, skin="skin"):
    p = Part()
    cx = s["cx"]
    limbs(p, s, skin, skin, skin, skin)
    p.add("torso", skin, tube(cx, cx, s["sh"], s["waist"], s["sh_w"] - 0.6, s["waist_w"], 1.2))
    p.add("shorts", "undyed", tube(cx, cx, s["waist"] - 1, s["hip"] + 1, s["waist_w"] + 0.3, s["hip_w"] - 0.6, 1.3))
    return p


def body_mail_plain(s):
    p = Part()
    cx = s["cx"]
    limbs(p, s, "mail", "undyed", "leather", "leather")
    p.add("skirt", "mail", tube(cx, cx, s["waist"] - 1, s["hip"] + 1.5, s["waist_w"] + 0.4, s["hip_w"], 0.9))
    p.add("torso", "mail", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"], s["waist_w"], 1.2))
    p.add("belt", "leather", tube(cx, cx, s["waist"] - 1.6, s["waist"] + 0.8, s["waist_w"] + 0.4, s["waist_w"] + 0.6, 1.35),
          lambda x, y, h: "iron" if abs(x - cx) < 1.2 else None)
    p.add("collar", "leather", ell(cx, s["sh"] - 0.4, 6.0, 1.8, 1.5))
    return p


def body_mail_fine(s):
    p = Part()
    cx = s["cx"]
    limbs(p, s, "mail", "mail", "dleather", "dsteel")
    p.add("skirt", "mail", tube(cx, cx, s["waist"] - 1, s["hip"] + 2.5, s["waist_w"] + 0.4, s["hip_w"] + 0.3, 0.9))
    p.add("torso", "mail", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"], s["waist_w"], 1.2))

    def coat_trim(x, y, h):
        w = 5.2 + 1.4 * (y - s["sh"]) / (s["hip"] + 3 - s["sh"])
        if abs(abs(x - cx) - w) < 1.0 or y > s["hip"] + 1.6 or y < s["sh"] + 0.4:
            return "brass"
        return None
    p.add("surcoat", "crimson", slab(cx, s["sh"] - 0.6, s["hip"] + 3, 5.6, 7.2, 1.5, 0.25), coat_trim)
    p.add("belt", "dleather", tube(cx, cx, s["waist"] - 1.6, s["waist"] + 0.8, s["waist_w"] + 0.5, s["waist_w"] + 0.8, 1.7),
          lambda x, y, h: "brass" if abs(x - cx) < 1.5 else None)
    for sign in (-1, 1):
        p.add("paul", "dsteel", ell(cx + sign * (s["sh_w"] + 0.8), s["sh"] + 0.6, 4.4, 3.6, 1.6),
              lambda x, y, h: "brass" if h < 0.6 else None)
    # the emblem on the chest: a small sun
    ey = (s["sh"] + s["waist"]) / 2 - 1
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        p.px(cx + dx, ey + dy, "brass", 5)
    for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2), (1, 1), (-1, -1), (1, -1), (-1, 1)):
        p.px(cx + dx, ey + dy, "brass", 3)
    return p


def body_plate_fine(s):
    p = Part()
    cx = s["cx"]
    p.add("cape", "blue", slab(cx, s["sh"], s["foot"] - 4, 10.5, 13.5, 0.2, 0.3),
          lambda x, y, h: "brass" if y > s["foot"] - 5.4 else None)
    limbs(p, s, "mail", "steel", "dleather", "steel")
    for sign in (-1, 1):
        kx = cx + sign * s["leg_dx"]
        p.add("knee", "brass", ell(kx, s["knee"], 2.9, 2.4, 1.3))
    p.add("skirt", "mail", tube(cx, cx, s["waist"] - 1, s["hip"], s["waist_w"] + 0.2, s["hip_w"], 0.9))
    p.add("tabard", "crimson", slab(cx, s["waist"], s["hip"] + 2, 2.6, 3.2, 1.0, 0.2),
          lambda x, y, h: "brass" if y > s["hip"] + 0.6 else None)
    mid = (s["sh"] + s["waist"]) / 2 + 0.5
    p.add("torso", "steel", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"], s["waist_w"], 1.2),
          lambda x, y, h: "brass" if abs(x - cx) < 0.7 or abs(y - mid) < 0.55 else None)
    p.add("belt", "leather", tube(cx, cx, s["waist"] - 1.8, s["waist"] + 0.6, s["waist_w"] + 0.3, s["waist_w"] + 0.5, 1.35),
          lambda x, y, h: "brass" if abs(x - cx) < 1.4 else None)
    for sign in (-1, 1):
        p.add("paul", "steel", ell(cx + sign * (s["sh_w"] + 0.8), s["sh"] + 0.8, 5.2, 4.3, 1.6),
              lambda x, y, h: "brass" if h < 0.62 else None)
    p.add("collar", "fur", ell(cx, s["sh"] - 1.0, 8.4, 2.9, 1.7))
    for dx, dy in ((-2, -4), (2, -4), (-3, 3), (3, 3)):
        p.px(cx + dx, mid + dy, "steel", 6)
    return p


def body_leather_fine(s):
    p = Part()
    cx = s["cx"]
    p.add("halfcape", "dleather", slab(cx - 3, s["sh"], s["hip"] + 4, 9.0, 11.5, 0.2, 0.3))
    limbs(p, s, "dleather", "leather", "dleather", "dleather")
    p.add("skirt", "leather", tube(cx, cx, s["waist"] - 1, s["hip"] - 1.5, s["waist_w"] + 0.2, s["hip_w"] - 0.6, 0.9))
    p.add("torso", "dleather", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"] - 0.6, s["waist_w"], 1.2),
          lambda x, y, h: "leather" if abs(x - cx) < 1.0 else None)

    def strap(x, y, h):
        return "leather" if abs((x - cx) + (y - s["sh"]) * 0.9 - 6) < 1.1 else None
    p.add("strap", "dleather", tube(cx, cx, s["sh"], s["waist"] - 1, s["sh_w"] - 0.7, s["waist_w"] + 0.1, 1.25), strap)
    p.add("belt", "leather", tube(cx, cx, s["waist"] - 1.8, s["waist"] + 0.8, s["waist_w"] + 0.4, s["waist_w"] + 0.6, 1.4),
          lambda x, y, h: "brass" if abs(x - cx) < 1.3 else None)
    for sign in (-1, 1):
        p.add("bracer", "leather", tube(cx + sign * (s["sh_w"] + 2.0), cx + sign * (s["sh_w"] + 2.2),
                                        s["hand_y"] - 7, s["hand_y"] - 2.5, s["arm_r"] + 0.3, s["arm_r"] + 0.1, 1.2),
              lambda x, y, h: "brass" if int(y) % 2 == 0 and h > 0.9 else None)
    p.add("collar", "fur", ell(cx - 1, s["sh"] - 0.8, 7.2, 2.4, 1.7))
    for dy in (3, 6, 9):
        p.px(cx, s["sh"] + dy, "brass", 5)
    return p


def body_robe_fine(s):
    p = Part()
    cx = s["cx"]
    top, hem = s["sh"] - 1, s["foot"] + 1.5
    p.add("robe", "violet", tube(cx, cx, top, hem, s["sh_w"] - 0.4, s["hip_w"] + 2.6, 1.0),
          lambda x, y, h: "brass" if y > hem - 1.6 else None)

    def panel(x, y, h):
        w = 2.4 + 1.2 * (y - top) / (hem - top)
        if abs(abs(x - cx) - w) < 0.6:
            return "brass"
        if int(y) % 5 == 2 and abs(x - cx) < 0.9:
            return "violet"
        return None
    p.add("panel", "pale", slab(cx, s["sh"] + 3, hem - 2.5, 2.8, 4.0, 1.5, 0.15), panel)
    for sign in (-1, 1):
        ax = cx + sign * (s["sh_w"] + 1.2)
        p.add("sleeve", "violet", tube(ax, ax + sign * 1.6, s["sh"] + 1, s["hand_y"] + 0.5, 3.0, 4.4, 1.3),
              lambda x, y, h: "brass" if y > s["hand_y"] - 1.0 else None)
        p.add("hand", "skin", ell(ax + sign * 1.4, s["hand_y"] + 1.6, 2.4, 2.0, 1.4))
    p.add("sash", "crimson", tube(cx, cx, s["waist"] - 1.4, s["waist"] + 1.0, s["waist_w"] + 1.2, s["waist_w"] + 1.6, 1.7),
          lambda x, y, h: "brass" if abs(x - cx) < 1.2 else None)
    p.add("mantle", "blue", ell(cx, s["sh"] + 0.6, s["sh_w"] + 3.2, 4.6, 1.8),
          lambda x, y, h: "brass" if h < 0.7 else None)
    p.px(cx, s["sh"] + 2, "gem_red", 4)
    p.px(cx, s["sh"] + 3, "gem_red", 2)
    return p


def body_drake(s):
    """A dropped piece: scale from a drake, bone trim, horned shoulders."""
    p = Part()
    cx = s["cx"]
    limbs(p, s, "drake", "drake", "dleather", "bone")
    for sign in (-1, 1):
        p.add("knee", "bone", ell(cx + sign * s["leg_dx"], s["knee"], 2.8, 2.6, 1.3))
    p.add("skirt", "drake", tube(cx, cx, s["waist"] - 1, s["hip"] + 2, s["waist_w"] + 0.3, s["hip_w"] + 0.4, 0.9),
          lambda x, y, h: "bone" if y > s["hip"] + 0.8 and int(x) % 3 == 0 else None)
    p.add("torso", "drake", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"], s["waist_w"], 1.2))
    p.add("belt", "dleather", tube(cx, cx, s["waist"] - 1.8, s["waist"] + 0.6, s["waist_w"] + 0.4, s["waist_w"] + 0.6, 1.4),
          lambda x, y, h: "bone" if abs(x - cx) < 1.6 else None)
    for sign in (-1, 1):
        sx = cx + sign * (s["sh_w"] + 0.8)
        p.add("paul", "drake", ell(sx, s["sh"] + 0.8, 5.0, 4.2, 1.6))
        p.add("horn", "bone", bar(sx - sign * 0.5, s["sh"] - 1.5, sx + sign * 4.5, s["sh"] - 8.5, 1.5, 2.0, 0.9))
        p.add("horn2", "bone", bar(sx + sign * 2.0, s["sh"] + 0.5, sx + sign * 6.5, s["sh"] - 3.5, 1.2, 2.0, 0.9))
    for dx in (-3, 0, 3):
        p.px(cx + dx, s["sh"] + 1, "bone", 5)
        p.px(cx + dx, s["sh"] + 2, "bone", 3)
    return p


def body_ashen(s):
    """A boss piece: blackened plate with ember in its cracks."""
    p = Part()
    cx = s["cx"]
    p.add("cape", "crimson", slab(cx, s["sh"], s["foot"] - 2, 11.0, 15.0, 0.2, 0.3),
          lambda x, y, h: "ember" if y > s["foot"] - 3.2 and int(x) % 2 == 0 else None)
    limbs(p, s, "ashplate", "ashplate", "ashplate", "ashplate")
    for sign in (-1, 1):
        p.add("knee", "ashplate", ell(cx + sign * s["leg_dx"], s["knee"], 3.2, 2.8, 1.3),
              lambda x, y, h: "ember" if h > 1.15 else None)
    p.add("skirt", "ashplate", tube(cx, cx, s["waist"] - 1, s["hip"] + 1, s["waist_w"] + 0.4, s["hip_w"] + 0.6, 0.9),
          lambda x, y, h: "ember" if abs(y - (s["hip"] - 0.2)) < 0.5 else None)
    mid = (s["sh"] + s["waist"]) / 2
    p.add("torso", "ashplate", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"] + 0.3, s["waist_w"] + 0.2, 1.2),
          lambda x, y, h: "ember" if abs(abs(x - cx) - (y - s["sh"]) * 0.45) < 0.55 and y < mid + 3 else None)
    for sign in (-1, 1):
        sx = cx + sign * (s["sh_w"] + 1.2)
        p.add("paul", "ashplate", ell(sx, s["sh"] + 0.6, 5.8, 4.8, 1.7),
              lambda x, y, h: "ember" if h < 0.5 else None)
        p.add("spike", "ashplate", bar(sx, s["sh"] - 2, sx + sign * 3.5, s["sh"] - 10, 1.7, 2.0, 0.9))
    p.add("gorget", "ashplate", ell(cx, s["sh"] - 1.0, 6.4, 2.6, 1.7), lambda x, y, h: "ember" if h < 0.5 else None)
    p.px(cx, mid + 4, "ember", 6)
    p.px(cx, mid + 5, "ember", 4)
    return p


# --- heads and helmets (GEAR_ART 2.4, 5.3) ------------------------------------------

def head(s, skin="skin", hair="hair_brown", face=0, eye=(52, 96, 150)):
    p = Part()
    cx, cy = s["cx"], s["head"]
    p.add("neck", skin, tube(cx, cx, cy + 5, s["sh"], 2.6, 3.0, 1.3))
    if face == 2:      # long hair falls behind
        p.add("hairback", hair, tube(cx, cx, cy - 4, cy + 9, 7.0, 6.2, 0.8))
    p.add("head", skin, ell(cx, cy, 6.4, 7.4, 1.5))
    if face == 0:
        p.add("hair", hair, ell(cx, cy - 4.4, 6.9, 4.6, 1.9))
    elif face == 1:    # bearded
        p.add("hair", hair, ell(cx, cy - 4.8, 6.8, 4.0, 1.9))
        p.add("beard", hair, ell(cx, cy + 5.6, 5.4, 4.6, 1.8))
    else:
        p.add("hair", hair, ell(cx, cy - 4.2, 7.2, 5.0, 1.9))
    y = int(cy + 1)
    c = int(cx)
    for dx in (-3, -2, 2, 3):
        p.px(c + dx - (1 if dx < 0 else 0) + 0, y - 1, skin, 0)
    p.pixels += []
    part_eyes(p, c, y, skin, eye)
    p.px(c - 1, y + 2, skin, 3)
    p.px(c, y + 2, skin, 2)
    if face != 1:
        for dx in (-2, -1, 0):
            p.px(c + dx + 0, y + 4, skin, 1)
    return p


# The colours eyes may have: the only colours a frame may use outside the materials.
EYE_COLOURS = {"blue": (52, 96, 150), "amber": (200, 150, 30), "green": (60, 130, 70), "brown": (90, 58, 30), "white": (240, 240, 236)}


def part_eyes(p, c, y, skin, eye):
    """Two pixels an eye: a white and an iris, as the reference draws them."""
    MAT["_white"] = ([(240, 240, 236)] * 7, 0, 0, None)
    MAT["_eye"] = ([eye] * 7, 0, 0, None)
    p.px(c - 4, y, "_white", 0)
    p.px(c - 3, y, "_eye", 0)
    p.px(c + 1, y, "_eye", 0)
    p.px(c + 2, y, "_white", 0)


def helm_nasal(s, metal="iron", band=None, crest=None):
    p = Part()
    cx, cy = s["cx"], s["head"]
    face = ell(cx, cy + 3.4, 4.7, 5.4)
    p.add("dome", metal, cut(ell(cx, cy - 2.6, 7.7, 8.0, 1.9), face),
          (lambda x, y, h: band if (abs(y - (cy - 2.6)) < 0.75 or (abs(x - cx) < 0.8 and y < cy - 2)) else None) if band else None)
    for sign in (-1, 1):
        p.add("cheek", metal, tube(cx + sign * 6.0, cx + sign * 5.0, cy - 1, cy + 7.5, 2.0, 1.4, 1.9))
    p.add("nasal", metal, tube(cx - 0.5, cx - 0.5, cy - 3.0, cy + 2.6, 1.0, 0.8, 2.2))
    if crest:
        p.add("crest", crest, tube(cx - 0.5, cx + 1.2, cy - 15.5, cy - 9.2, 1.2, 2.8, 2.2))
    return p


def hat_wizard(s, cloth="blue", band="brass"):
    p = Part()
    cx, cy = s["cx"], s["head"]
    p.add("brim", cloth, ell(cx, cy - 3.6, 12.5, 3.0, 1.4))
    p.add("cone", cloth, tube(cx + 3.5, cx, cy - 16, cy - 4.4, 1.0, 6.6, 1.9),
          lambda x, y, h: band if abs(y - (cy - 6.0)) < 0.8 else None)
    p.px(cx, cy - 6, "gem_red", 4)
    return p


def hood(s, mat="dleather"):
    p = Part()
    cx, cy = s["cx"], s["head"]
    p.add("hood", mat, cut(ell(cx, cy - 1.4, 8.0, 8.6, 1.9), ell(cx, cy + 2.6, 4.9, 5.6)))
    p.add("drape", mat, cut(ell(cx, cy + 7.5, 8.4, 3.4, 1.6), ell(cx, cy + 4.0, 4.6, 4.4)))
    return p


def helm_horned(s, metal="ashplate"):
    p = Part()
    cx, cy = s["cx"], s["head"]
    p.add("dome", metal, ell(cx, cy - 1.8, 7.9, 8.6, 1.9), lambda x, y, h: "ember" if abs(y - (cy - 1.6)) < 0.6 else None)
    for sign in (-1, 1):
        p.add("cheek", metal, tube(cx + sign * 5.6, cx + sign * 4.4, cy - 1, cy + 7, 2.4, 1.8, 1.9))
        p.add("horn", "bone", bar(cx + sign * 6.0, cy - 6.0, cx + sign * 11.5, cy - 14.5, 1.8, 2.2, 0.9))
    p.add("slot", "ember", slab(cx, cy + 0.2, cy + 1.6, 4.2, 4.2, 2.3, 0.0))
    return p


# --- shields and weapons (GEAR_ART 5.4, 5.5) ------------------------------------------

def shield_round(s, field="wood", rim="iron"):
    p = Part()
    x, y = s["off"][0] - 1.5, s["off"][1] - 3.5
    p.add("shield", field, ell(x, y, 7.0, 7.6, 1.2), lambda px_, py_, h: rim if h < 0.5 else None)
    p.add("boss", rim, ell(x, y, 2.2, 2.4, 2.2))
    return p


def shield_kite(s, field="crimson", rim="brass", charge="cross"):
    p = Part()
    cx, y0, y1, w = s["off"][0] - 1.2, s["sh"] + 1.0, s["hip"] + 4.5, 7.6
    form = kite(cx, y0, y1, w, 2.6)

    def trim(x, y, h):
        t = (y - y0) / (y1 - y0)
        if form.width(t) - abs(x - cx) < 1.15 or t < 0.07:
            return rim
        if charge == "cross" and ((abs(x - cx) < 0.8 and 0.14 < t < 0.8) or (abs(y - (y0 + 6.0)) < 0.8 and abs(x - cx) < 4.8)):
            return rim
        if charge == "chevron" and abs(abs(x - cx) - (y - (y0 + 4)) * 0.9) < 0.9 and y0 + 4 < y < y0 + 11:
            return rim
        return None
    p.add("shield", field, form, trim)
    return p


def shield_shell(s):
    p = Part()
    x, y = s["off"][0] - 1.4, s["off"][1] - 4.5
    p.add("shell", "drake", ell(x, y, 7.4, 9.4, 1.4),
          lambda px_, py_, h: "bone" if h < 0.45 or abs((px_ - x) * 0.9 + 0) % 3.2 < 0.55 else None)
    p.add("spine", "bone", bar(x, y - 9, x, y + 9, 1.0, 2.4, 0.0))
    return p


def sword(s, blade="iron", guard="iron", grip="leather", gem=None, length=27.0, half=2.4):
    """Held point down across the body, as the reference holds it."""
    p = Part()
    hx, hy = s["main"]
    tipx, tipy = hx - 6.5, hy + length
    L = math.hypot(tipx - hx, tipy - hy)
    ux, uy = (tipx - hx) / L, (tipy - hy) / L
    p.add("blade", blade, bar(hx + ux * 2.2, hy + uy * 2.2, tipx, tipy, half, 2.4, 0.3))
    p.add("guard", guard, bar(hx + ux * 2.0 + uy * 5.2, hy + uy * 2.0 - ux * 5.2, hx + ux * 2.0 - uy * 5.2, hy + uy * 2.0 + ux * 5.2, 1.3, 2.5))
    p.add("grip", grip, bar(hx - ux * 4.5, hy - uy * 4.5, hx + ux * 2.0, hy + uy * 2.0, 1.0, 2.45))
    p.add("pommel", guard, ell(hx - ux * 5.2, hy - uy * 5.2, 1.6, 1.6, 2.6))
    if gem:
        p.px(hx - ux * 5.2, hy - uy * 5.2, gem, 5)
    return p


def staff(s, wood="wood", head_mat="crystal", bands="brass"):
    p = Part()
    hx, hy = s["main"]
    top = s["head"] - 14
    p.add("shaft", wood, bar(hx + 1.0, s["foot"] + 2, hx - 0.5, top + 6, 1.0, 2.4),
          lambda x, y, h: bands if int(y) % 9 == 3 else None)
    for sign in (-1, 1):
        p.add("claw", bands, bar(hx - 0.5, top + 7, hx - 0.5 + sign * 3.0, top + 1.5, 0.9, 2.5, 0.6))
    p.add("stone", head_mat, ell(hx - 0.5, top + 3.2, 2.6, 3.0, 2.8))
    p.px(hx - 1.5, top + 2, head_mat, 6)
    return p


def axe(s, metal="iron", haft="wood"):
    p = Part()
    hx, hy = s["main"]
    p.add("haft", haft, bar(hx + 0.5, hy + 12, hx - 1.5, hy - 22, 1.0, 2.4))
    p.add("head", metal, cut(ell(hx - 4.4, hy - 17.5, 6.4, 7.0, 0.5), ell(hx + 1.6, hy - 17.5, 3.6, 9.0)),
          lambda x, y, h: "silver" if x < hx - 8.6 else None)
    p.add("back", metal, bar(hx - 0.5, hy - 17.5, hx + 3.2, hy - 17.5, 1.6, 2.5, 0.8))
    p.add("eye", haft, bar(hx - 1.3, hy - 14, hx - 1.6, hy - 21, 1.1, 2.7))
    return p


# --- glows (GEAR_ART 6) ------------------------------------------------------------------

def glow(shape, colour, s, size):
    """Light to add behind a figure, as one picture `size` pixels square."""
    im = Image.new("RGB", (size, int(size * 1.25)))
    cx = size / 2
    oy = im.size[1] - H - 4
    for y in range(im.size[1]):
        for x in range(size):
            v = 0.0
            if shape == "light":
                d = math.hypot(x - cx, (y - (oy + s["head"] + 5)) * 1.05) / 19.0
                v = (1 - d) ** 1.6 * 1.9 if d < 1 else 0
            elif shape == "burst":
                dx, dy = x - cx, y - (oy + s["waist"] - 4)
                d = math.hypot(dx, dy) / 36.0
                if d < 1:
                    a = math.atan2(dy, dx)
                    ray = abs(math.sin(a * 7 + 0.4)) ** 5 * 0.9 + abs(math.sin(a * 3.5 + 1.3)) ** 9 * 0.6
                    v = (1 - d) ** 1.1 * (0.45 + ray * 1.5) + max(0, 1 - d * 2.4) * 1.3
            elif shape == "bubble":
                dx, dy = (x - cx) / 22.0, (y - (oy + s["waist"] - 2)) / 36.0
                d = math.hypot(dx, dy)
                if d < 1:
                    swirl = 0.5 + 0.5 * math.sin(dx * 9 + math.sin(dy * 7) * 2.2 + dy * 5)
                    v = (0.85 + 0.45 * swirl) * min(1.0, (1 - d) * 5.0) * (0.8 + 0.3 * d)
            v = max(0.0, min(1.0, v))
            im.putpixel((x, y), tuple(int(c * v) for c in colour))
    return im


# --- putting a figure together and the sheet ----------------------------------------------

def figure(s, parts):
    """Parts in the order of GEAR_ART 2.1, facing the viewer."""
    out = Image.new("RGBA", (int(W * RES), int(H * RES)), (0, 0, 0, 0))
    for i, part in enumerate(parts):
        if part is not None:
            out.alpha_composite(render(part, seed=i + 1))
    return out


def ground(w, h, kind, seed):
    rnd = random.Random(seed)
    im = Image.new("RGB", (w, h))
    for y in range(h):
        for x in range(w):
            if kind == "stone":
                v = 30 + ((x // 9 + y // 6) % 2) * 4 + rnd.randint(-4, 4) - (8 if x % 9 == 0 or y % 6 == 0 else 0)
                im.putpixel((x, y), (v, v - 2, v - 1))
            else:
                v = 44 + rnd.randint(-7, 7)
                im.putpixel((x, y), (int(v * 0.8), v + 8, int(v * 0.55)))
    return im


def cell(fig, s, label, aura=None, kind="stone", seed=1):
    cw, ch = 72, 96
    bg = ground(cw, ch, kind, seed)
    ox, oy = (cw - W) // 2, ch - H - 4
    for y in range(ch):
        for x in range(cw):
            d = math.hypot((x - cw / 2) / 12.0, (y - (oy + s["foot"] + 1.5)) / 3.0)
            if d < 1:
                r, g, b = bg.getpixel((x, y))
                k = 1 - 0.45 * (1 - d)
                bg.putpixel((x, y), (int(r * k), int(g * k), int(b * k)))
    for a in (aura or []):
        bg = ImageChops.add(bg, glow(a[0], a[1], s, cw).resize((cw, ch)))
    bg = bg.convert("RGBA")
    bg.alpha_composite(fig, (ox, oy))
    big = bg.resize((cw * SCALE, ch * SCALE), Image.NEAREST)
    ImageDraw.Draw(big).text((6, 4), label, fill=(232, 220, 190))
    return big


# --- more kinds, to cover the range of the reference's lists -------------------------------

def body_villager(s, tunic="forest"):
    p = Part()
    cx = s["cx"]
    limbs(p, s, "undyed", "leather", "dleather", "skin")
    p.add("tunic", tunic, tube(cx, cx, s["sh"] - 1, s["hip"] + 0.5, s["sh_w"] - 0.4, s["hip_w"] - 0.4, 1.2),
          lambda x, y, h: "undyed" if y < s["sh"] + 1.2 and abs(x - cx) < 2.2 else None)
    p.add("belt", "leather", tube(cx, cx, s["waist"] - 1.2, s["waist"] + 0.8, s["waist_w"] + 0.6, s["waist_w"] + 0.8, 1.4),
          lambda x, y, h: "iron" if abs(x - cx) < 1.1 else None)
    return p


def body_noble(s):
    p = Part()
    cx = s["cx"]
    p.add("cape", "blue", slab(cx + 2, s["sh"], s["hip"] + 6, 9.5, 11.0, 0.2, 0.3), lambda x, y, h: "brass" if y > s["hip"] + 4.6 else None)
    limbs(p, s, "crimson", "pale", "dleather", "dleather")
    p.add("skirt", "crimson", tube(cx, cx, s["waist"] - 1, s["hip"] - 0.5, s["waist_w"] + 0.6, s["hip_w"], 0.9),
          lambda x, y, h: "brass" if y > s["hip"] - 1.8 else None)
    p.add("doublet", "crimson", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"] - 0.2, s["waist_w"] + 0.2, 1.2),
          lambda x, y, h: "brass" if abs(x - cx) < 0.8 or (int(y) % 3 == 0 and abs(x - cx) < 2.6) else None)
    p.add("belt", "dleather", tube(cx, cx, s["waist"] - 1.4, s["waist"] + 0.8, s["waist_w"] + 0.6, s["waist_w"] + 0.8, 1.5),
          lambda x, y, h: "brass" if abs(x - cx) < 1.4 else None)
    for sign in (-1, 1):
        p.add("puff", "crimson", ell(cx + sign * (s["sh_w"] + 1.0), s["sh"] + 1.4, 4.2, 3.8, 1.6), lambda x, y, h: "pale" if int(x) % 2 == 0 and h < 1.1 else None)
    p.add("collar", "fur", ell(cx, s["sh"] - 1.0, 7.8, 2.6, 1.7))
    p.px(cx, s["sh"] + 2, "gem_red", 4)
    return p


def body_dress(s, cloth="forest"):
    p = Part()
    cx = s["cx"]
    hem = s["foot"] + 1.5
    p.add("skirt", cloth, tube(cx, cx, s["waist"], hem, s["waist_w"] + 0.4, s["hip_w"] + 4.0, 1.0),
          lambda x, y, h: "brass" if y > hem - 1.5 else ("pale" if abs(x - cx) < 1.8 + (y - s["waist"]) * 0.12 else None))
    for sign in (-1, 1):
        ax = cx + sign * (s["sh_w"] + 0.6)
        p.add("sleeve", "pale", tube(ax, ax + sign * 1.0, s["sh"] + 1, s["hand_y"] - 0.5, 2.9, 3.6, 1.3))
        p.add("hand", "skin", ell(ax + sign * 1.0, s["hand_y"] + 1.0, 2.2, 2.0, 1.4))
    p.add("bodice", cloth, tube(cx, cx, s["sh"], s["waist"] + 0.5, s["sh_w"] - 1.4, s["waist_w"] - 0.4, 1.3),
          lambda x, y, h: "brass" if abs(x - cx) < 0.6 or (int(y) % 2 == 0 and abs(x - cx) < 1.8) else None)
    p.add("neck", "skin", ell(cx, s["sh"] + 0.2, 4.6, 2.2, 1.5))
    return p


def helm_great(s, metal="steel", trim="brass"):
    p = Part()
    cx, cy = s["cx"], s["head"]
    p.add("helm", metal, cut(tube(cx, cx, cy - 8.6, cy + 8.2, 7.0, 6.6, 1.9), slab(cx, cy + 0.2, cy + 1.7, 4.8, 4.8)),
          lambda x, y, h: trim if abs(x - cx) < 0.8 or abs(y - (cy - 1.6)) < 0.6 or abs(y - (cy + 3.4)) < 0.6 else None)
    p.add("top", metal, ell(cx, cy - 8.4, 7.0, 2.2, 2.0))
    for dx in (-3, 3):
        for dy in (5, 6):
            p.px(cx + dx, cy + dy, metal, 0)
    return p


def helm_winged(s, metal="steel", wing="pale"):
    p = helm_nasal(s, metal, "brass", None)
    cx, cy = s["cx"], s["head"]
    for sign in (-1, 1):
        for k, (dx, dy, half) in enumerate(((7.5, -13.0, 1.5), (10.0, -9.5, 1.4), (11.5, -5.5, 1.2))):
            p.add("wing%d" % k, wing, bar(cx + sign * 5.6, cy - 3.0 + k, cx + sign * dx, cy + dy, half, 2.0, 0.8))
    return p


def crown(s, metal="brass", gem="gem_red"):
    p = Part()
    cx, cy = s["cx"], s["head"]
    p.add("band", metal, tube(cx, cx, cy - 7.4, cy - 4.2, 6.5, 6.9, 2.1))
    for dx in (-5.2, -2.6, 0, 2.6, 5.2):
        p.add("point", metal, bar(cx + dx, cy - 7.0, cx + dx, cy - 11.0 - (1.5 if dx == 0 else 0), 1.3, 2.2, 0.9))
    for dx in (-4, 0, 4):
        p.px(cx + dx, cy - 6, gem, 4)
    return p


def shield_tower(s, field="blue", rim="iron"):
    p = Part()
    x = s["off"][0] - 1.0
    y0, y1, w = s["sh"] - 1.0, s["hip"] + 7.0, 6.6

    def trim(px_, py_, h):
        if w - abs(px_ - x) < 1.1 or py_ - y0 < 1.1 or y1 - py_ < 1.1:
            return rim
        if abs(py_ - (y0 + y1) / 2) < 1.0:
            return rim
        return None
    p.add("shield", field, slab(x, y0, y1, w, w, 2.6, 0.35), trim)
    for dy in (4, 9):
        p.px(x - 3, (y0 + y1) / 2 - dy, rim, 6)
        p.px(x + 3, (y0 + y1) / 2 + dy, rim, 6)
    return p


def buckler(s, metal="steel", rim="brass"):
    p = Part()
    x, y = s["off"][0] - 0.6, s["off"][1] - 1.5
    p.add("shield", metal, ell(x, y, 4.8, 5.0, 1.4), lambda px_, py_, h: rim if h < 0.6 else None)
    p.add("boss", rim, ell(x, y, 1.6, 1.7, 2.4))
    return p


def book(s, cover="blue", metal="brass"):
    p = Part()
    x, y = s["off"][0] - 0.2, s["off"][1] - 3.0
    p.add("pages", "pale", slab(x + 0.8, y - 4.6, y + 4.8, 4.4, 4.4, 2.3, 0.1))
    p.add("cover", cover, slab(x, y - 5.0, y + 4.4, 4.4, 4.4, 2.6, 0.2),
          lambda px_, py_, h: metal if (abs(abs(px_ - x) - 3.6) < 0.6 and (py_ < y - 3.6 or py_ > y + 3.0)) or abs(px_ - (x - 3.9)) < 0.5 else None)
    p.px(x, y - 0.5, "gem_red", 4)
    return p


def held_long(s, shapes):
    """A weapon held upright in the main hand: `shapes` adds its head."""
    p = Part()
    hx = s["main"][0]
    top = s["head"] - 13
    p.add("haft", "wood", bar(hx + 0.8, s["foot"] + 2, hx - 0.4, top + 4, 1.0, 2.4))
    shapes(p, hx - 0.4, top)
    return p


def halberd(s, metal="steel"):
    def head(p, x, top):
        p.add("spike", metal, bar(x, top + 5, x, top - 3.5, 1.4, 2.6, 0.9))
        p.add("blade", metal, cut(ell(x - 4.6, top + 8.5, 5.6, 6.0, 0.5), ell(x + 0.8, top + 8.5, 3.0, 8.0)),
              lambda px_, py_, h: "silver" if px_ < x - 8.0 else None)
        p.add("hook", metal, bar(x, top + 8.5, x + 4.6, top + 10.5, 1.3, 2.5, 0.9))
    return held_long(s, head)


def spear(s, metal="steel"):
    def head(p, x, top):
        p.add("tip", metal, bar(x, top + 7, x, top - 3, 2.0, 2.6, 0.95))
        p.add("collar", "brass", bar(x - 1.4, top + 7.4, x + 1.4, top + 7.4, 0.8, 2.7))
    return held_long(s, head)


def hammer(s, metal="steel"):
    p = Part()
    hx, hy = s["main"]
    p.add("haft", "wood", bar(hx + 0.6, hy + 12, hx - 1.2, hy - 21, 1.0, 2.4), lambda x, y, h: "brass" if int(y) % 8 == 1 else None)
    p.add("head", metal, bar(hx - 6.6, hy - 18.5, hx + 4.2, hy - 18.5, 3.2, 2.6), lambda x, y, h: "brass" if abs(x - (hx - 1.2)) < 1.0 else None)
    return p


def axe_double(s, metal="steel"):
    p = Part()
    hx, hy = s["main"]
    p.add("haft", "wood", bar(hx + 0.5, hy + 12, hx - 1.5, hy - 23, 1.0, 2.4))
    cy = hy - 17.5
    p.add("bladeL", metal, cut(ell(hx - 5.4, cy, 5.6, 7.0, 0.5), ell(hx + 0.2, cy, 3.4, 9.0)), lambda x, y, h: "silver" if x < hx - 9.0 else None)
    p.add("bladeR", metal, cut(ell(hx + 2.6, cy, 5.6, 7.0, 0.5), ell(hx - 3.0, cy, 3.4, 9.0)), lambda x, y, h: "silver" if x > hx + 6.2 else None)
    p.add("eye", "brass", bar(hx - 1.4, cy - 3, hx - 1.3, cy + 3, 1.3, 2.7))
    return p


def sabre(s, metal="steel", guard="brass"):
    p = Part()
    hx, hy = s["main"]
    p.add("blade", metal, path([(hx, hy + 2), (hx - 5.5, hy + 11), (hx - 7.5, hy + 20), (hx - 5.5, hy + 27)], 2.3, 2.4, 0.45))
    p.add("guard", guard, path([(hx + 3.2, hy + 0.5), (hx + 4.4, hy - 3.5), (hx + 1.6, hy - 6.0)], 0.9, 2.5))
    p.add("cross", guard, bar(hx - 3.0, hy + 3.2, hx + 3.2, hy + 0.4, 1.2, 2.5))
    p.add("grip", "dleather", bar(hx + 2.2, hy - 4.6, hx + 0.2, hy + 1.6, 1.0, 2.45))
    return p


def greatsword(s, metal="steel", guard="brass"):
    return sword(s, metal, guard, "dleather", "gem_red", 33.0, 3.4)


def dagger(s, metal="steel"):
    return sword(s, metal, "iron", "dleather", None, 11.0, 1.7)


def bow(s, wood="wood"):
    p = Part()
    hx, hy = s["main"]
    x = hx - 1.0
    p.add("string", "pale", bar(x + 3.6, hy - 19.5, x + 3.6, hy + 19.5, 0.45, 2.2))
    p.add("limb", wood, path([(x + 3.6, hy - 20), (x - 2.6, hy - 12), (x - 4.2, hy), (x - 2.6, hy + 12), (x + 3.6, hy + 20)], 1.25, 2.4),
          lambda px_, py_, h: "brass" if abs(py_ - hy) < 2.2 or abs(abs(py_ - hy) - 18.5) < 1.0 else None)
    return p


def knuckles(s, metal="brass"):
    p = Part()
    for hand in ("main", "off"):
        x, y = s[hand]
        sign = -1 if hand == "main" else 1
        x -= sign * 1.4
        p.add(hand, metal, ell(x, y, 3.6, 3.4, 2.4), lambda px_, py_, h: None)
        for dy in (-2, 0, 2):
            p.px(x + sign * 3, y + dy, "silver", 6)
    return p


def sheet(cells, out_name):
    cols = 6
    cw, ch = cells[0].size
    rows = (len(cells) + cols - 1) // cols
    im = Image.new("RGB", (cols * (cw + 8) + 8, rows * (ch + 8) + 8), (12, 11, 13))
    for i, c in enumerate(cells):
        im.paste(c, (8 + (i % cols) * (cw + 8), 8 + (i // cols) * (ch + 8)))
    out = os.path.join(os.path.dirname(__file__), "..", "docs", out_name)
    im.save(out)
    print("wrote", out, im.size)


def more():
    """A second sheet: the other kinds the reference's lists have."""
    tall, short = skeleton("tall"), skeleton("short")
    cells = []

    def put(label, s, parts, aura=None, kind="stone"):
        print("drawing", label.replace("\n", " "))
        cells.append(cell(figure(s, parts), s, label, aura, kind, seed=len(cells) + 20))

    put("Great helm, tower shield,\nwar hammer", tall, [body_plate_fine(tall), head(tall), helm_great(tall), shield_tower(tall), hammer(tall)])
    put("Winged helm, greatsword\nwith a small shield", tall, [body_mail_fine(tall), head(tall, face=2), helm_winged(tall), buckler(tall), greatsword(tall)])
    put("Crown, sabre,\nbuckler", tall, [body_noble(tall), head(tall, hair="hair_red"), crown(tall), buckler(tall), sabre(tall)])
    put("Double axe,\nmail coif", tall, [body_mail_plain(tall), head(tall, face=1), hood(tall, "mail"), None, axe_double(tall)], kind="grass")
    put("Halberd\nwith a small shield", tall, [body_plate_fine(tall), head(tall), helm_nasal(tall, "steel", "brass", None), buckler(tall, "iron", "iron"), halberd(tall)])
    put("Spear,\nround shield", tall, [body_leather_fine(tall), head(tall, hair="hair_red", face=2), None, shield_round(tall, "wood", "brass"), spear(tall)], kind="grass")
    put("Bow, hood,\nsmall shield", tall, [body_leather_fine(tall), head(tall), hood(tall, "forest"), buckler(tall, "wood", "iron"), bow(tall)], kind="grass")
    put("Knuckles", tall, [body_bare(tall), head(tall, hair="hair_brown", face=1), None, None, knuckles(tall)])
    put("Dagger, hood,\ndark leather", tall, [body_leather_fine(tall), head(tall), hood(tall, "dleather"), None, dagger(tall)])
    put("Caster's book and staff,\nmithril-trimmed robe", tall, [body_robe_fine(tall), head(tall, hair="hair_brown"), crown(tall, "mithril", "gem_red"), book(tall), staff(tall, "wood", "gem_red", "mithril")],
        aura=[("burst", (200, 120, 255))])
    put("Clothes: villager", tall, [body_villager(tall), head(tall, hair="hair_red")], kind="grass")
    put("Clothes: a noble\n(short body)", short, [body_noble(short), head(short, hair="hair_grey", face=1)], kind="grass")
    put("Clothes: a dress", tall, [body_dress(tall), head(tall, hair="hair_red", face=2)], kind="grass")
    sheet(cells, "gear-sample2.png")


# --- directions and walking (GEAR_ART 8.3) ----------------------------------------------
#
# A pose is a skeleton for one facing and one step of the walk. The recipes
# below read every position from it, so the same recipe gives all the frames.
# Facing "left" is drawn as "right" with the near hand's item changed, then
# mirrored: facing right the weapon hand is toward us, facing left the shield.

FRONT_WALK = {None: (0, 0, 0.0, 0), 0: (1, -3, 2.2, 0), 1: (0, -1, 0.0, -1), 2: (-3, 1, -2.2, 0), 3: (-1, 0, 0.0, -1)}
SIDE_WALK = {None: (1.0, -1.0, 0, 0, 0.0, 0), 0: (4.4, -4.4, 0, 0, -3.0, 0), 1: (0.8, -0.8, 0, -3, 0.0, -1),
             2: (-4.4, 4.4, 0, 0, 3.0, 0), 3: (-0.8, 0.8, -3, 0, 0.0, -1)}


# Striking and casting (GEAR_ART 8.3, PARALLEL A4): steps besides None (standing) and 0 to 3
# (walking). "strike1" draws the weapon back, "strike2" swings it through, "cast" raises the main
# hand. The legs stand (strike2 steps into the blow); the main hand moves; s["swing"][kind] is how
# far a weapon of that kind turns about the hand, in degrees, clockwise on the screen (gear_recipes
# turns the weapon's forms by it). Kinds: "blade" (held point down), "upright" (axe, mace, staff:
# held head up), "bow", "none" (twin blades and fists: the hands move, nothing turns). Arms stay
# below the shoulders, so every armour's sleeves still draw.
ACTIONS = ("strike1", "strike2", "cast")


def pose(kind, facing="down", step=None):
    if step in ACTIONS:
        return _action_pose(kind, facing, step)
    s = skeleton(kind)
    cx = s["cx"]
    side = facing in ("right", "left")
    s["facing"] = "right" if side else facing
    s["mirror"] = facing == "left"
    s["near_shield"] = facing == "left"
    if side:
        near_x, far_x, lift_near, lift_far, arm_dx, bob = SIDE_WALK[step]
        for k in ("head", "neck", "sh", "waist", "hip", "hand_y"):
            s[k] += bob
        s["sh_w"] *= 0.74
        s["waist_w"] *= 0.90
        s["hip_w"] *= 0.86
        s["sides"] = (0,)
        s["legs"] = [("far", cx + far_x, s["foot"] + lift_far), ("near", cx + near_x, s["foot"] + lift_near)]
        s["arms"] = [("near", cx + 0.6, cx + 0.6 + arm_dx, s["hand_y"])]
        s["main"] = (cx + 0.6 + arm_dx, s["hand_y"])
        s["off"] = (cx - 0.4 - arm_dx * 0.5, s["hand_y"] - 1.0)
        # in profile a leg bends: (knee x, knee y, foot x, foot y) for the far and the near leg
        k, ft = s["knee"], s["foot"]
        bent = {None: ((cx - 0.6, k, cx - 1.0, ft), (cx + 1.0, k, cx + 0.8, ft)),
                0: ((cx - 1.6, k + 0.6, cx - 5.0, ft - 0.8), (cx + 3.8, k - 0.4, cx + 5.2, ft)),
                1: ((cx + 3.0, k - 1.6, cx - 0.6, ft - 3.4), (cx + 0.8, k, cx + 0.4, ft)),
                2: ((cx + 3.8, k - 0.4, cx + 5.2, ft), (cx - 1.6, k + 0.6, cx - 5.0, ft - 0.8)),
                3: ((cx + 0.8, k, cx + 0.4, ft), (cx + 3.0, k - 1.6, cx - 0.6, ft - 3.4))}[step]
        s["side_legs"] = [("far",) + bent[0], ("near",) + bent[1]]
        s["elbow"] = (cx + 0.2 + arm_dx * 0.35 - 0.8, (s["sh"] + s["hand_y"]) / 2 + 1.0)
        s["sway"] = {None: 0.0, 0: 1.2, 1: 0.4, 2: -0.8, 3: 0.2}[step]
    else:
        lift_l, lift_r, swing, bob = FRONT_WALK[step]
        for k in ("head", "neck", "sh", "waist", "hip", "hand_y"):
            s[k] += bob
        s["sides"] = (-1, 1)
        s["legs"] = [("L", cx - s["leg_dx"], s["foot"] + lift_l), ("R", cx + s["leg_dx"], s["foot"] + lift_r)]
        lx, rx = cx - (s["sh_w"] + 1.4), cx + (s["sh_w"] + 1.4)
        s["arms"] = [("L", lx, lx - 0.8, s["hand_y"] + swing), ("R", rx, rx + 0.8, s["hand_y"] - swing)]
        left, right = (lx - 0.8, s["hand_y"] + swing), (rx + 0.8, s["hand_y"] - swing)
        # seen from behind, the figure's right hand is on our right
        s["main"], s["off"] = (left, right) if facing == "down" else (right, left)
    return s


# The turn of each kind of weapon (degrees, clockwise on the screen), seen from the front with
# the weapon in the hand on our left, and in profile facing right.
SWING_FRONT = {"strike1": dict(blade=136.0, upright=-45.0, staff=-25.0, bow=0.0, none=0.0),
               "strike2": dict(blade=-66.0, upright=122.0, staff=45.0, bow=0.0, none=0.0),
               "cast": dict(blade=20.0, upright=-10.0, staff=-10.0, bow=0.0, none=0.0)}
# (a staff is as long as the figure: it thrusts rather than chops, or it would not fit the frame)
SWING_SIDE = {"strike1": dict(blade=167.0, upright=-67.0, staff=-30.0, bow=-12.0, none=0.0),
              "strike2": dict(blade=-45.0, upright=84.0, staff=35.0, bow=-12.0, none=0.0),
              "cast": dict(blade=-25.0, upright=-12.0, staff=-12.0, bow=0.0, none=0.0)}


def _action_pose(kind, facing, step):
    """A strike or cast frame: the standing pose (or a step's legs for the blow), the main hand
    moved, and the swing the weapon takes about it."""
    s = pose(kind, facing, 0 if step == "strike2" and facing in ("right", "left") else None)
    cx, sh = s["cx"], s["sh"]
    f = s["facing"]
    if f == "right":
        # (hand x from the centre, hand y below the shoulder, elbow x, elbow y below the shoulder, swing)
        hx, hy, ex, ey = {"strike1": (-3.2, 5.6, -0.6, 3.0),
                          "strike2": (7.6, 7.2, 3.2, 4.0),
                          "cast": (6.4, 5.8, 2.6, 3.4)}[step]
        swing = SWING_SIDE[step]
        s["arms"] = [("near", cx + 0.6, cx + hx, sh + hy)]
        s["main"] = (cx + hx, sh + hy)
        s["elbow"] = (cx + ex, sh + ey)
        s["hand_y"] = sh + hy
    else:
        main_left = f == "down"            # the figure's right hand: on our left from the front
        out = -1.0 if main_left else 1.0
        hx, hy = {"strike1": (3.6, 4.6), "strike2": (-0.6, 9.0), "cast": (2.8, 4.8)}[step]
        swing = SWING_FRONT[step]
        name = "L" if main_left else "R"
        arms = []
        for nm, sx, ax, ay in s["arms"]:
            if nm == name:
                ax, ay = sx + out * (0.8 + hx), sh + hy
                s["main"] = (ax, ay)
            arms.append((nm, sx, ax, ay))
        s["arms"] = arms
        if not main_left:                  # from behind the same swing, mirrored
            swing = {k: -v for k, v in swing.items()}
    s["swing"] = swing
    s["action"] = step
    return s


def turn_part(p, pivot, degrees):
    """The Part turned about `pivot` by `degrees` (clockwise on the screen): its forms, trims and
    pixels, so the light and the outline are drawn after the turn, as on any other frame."""
    if not degrees:
        return p
    a = math.radians(degrees)
    c, sn = math.cos(a), math.sin(a)
    px0, py0 = pivot

    def back(x, y):             # a point of the turned picture -> where it was before the turn
        dx, dy = x - px0, y - py0
        return px0 + dx * c + dy * sn, py0 - dx * sn + dy * c
    q = Part()
    for name, mat, form, trim in p.shapes:
        f2 = (lambda form: lambda x, y: form(*back(x, y)))(form)
        t2 = (lambda trim: (lambda x, y, h: trim(*back(x, y), h)) if trim else None)(trim)
        q.add(name, mat, f2, t2)
    for (x, y, mat, tone) in p.pixels:
        dx, dy = x + 0.5 - px0, y + 0.5 - py0
        q.px(px0 + dx * c - dy * sn - 0.5, py0 + dx * sn + dy * c - 0.5, mat, tone)
    q.anchors = dict(p.anchors)
    return q


def limbs2(p, s, arm_mat, leg_mat, boot_mat, glove_mat):
    side = s["facing"] == "right"
    for name, x, foot in s["legs"]:
        out = 0.0 if side else (0.5 if x > s["cx"] else -0.5)
        p.add("leg" + name, leg_mat, tube(x, x + out, s["hip"] - 6, foot - 1, s["leg_r"], s["leg_r"] - 0.6))
        p.add("boot" + name, boot_mat, ell(x + (1.4 if side else out * 2), foot + 0.5, 4.6 if side else 4.2, 2.6))
    for name, sx, hx, hy in s["arms"]:
        p.add("arm" + name, arm_mat, tube(sx, hx, s["sh"] + 2, hy - 1.5, s["arm_r"], s["arm_r"] - 0.4))
        p.add("hand" + name, glove_mat, ell(hx, hy, 3.0, 2.9))


def knight_side(s):
    """The same plate in profile: a deeper chest, one arm over the body, legs that bend."""
    p = Part()
    cx = s["cx"]
    sh, waist, hip = s["sh"], s["waist"], s["hip"]
    p.add("cape", "blue", tube(cx - 4.6, cx - 7.0 - s["sway"], sh, s["foot"] - 4, 2.8, 5.2, 0.4),
          lambda x, y, h: "brass" if y > s["foot"] - 5.4 else None)
    for name, kx, ky, fx, fy in s["side_legs"]:
        p.add("thigh" + name, "steel", tube(cx + (0.4 if name == "near" else -0.4), kx, hip - 6, ky, 3.4, 3.0))
        p.add("shin" + name, "steel", tube(kx, fx, ky, fy - 1, 3.0, 2.4))
        p.add("boot" + name, "dleather", ell(fx + 1.7, fy + 0.5, 4.8, 2.6))
        p.add("knee" + name, "brass", ell(kx + 1.2, ky, 2.7, 2.5, 1.3))
    p.add("skirt", "mail", tube(cx, cx + 0.3, waist - 1, hip, 5.6, 6.8, 0.9))
    p.add("tabard", "crimson", slab(cx + 5.0, waist, hip + 2, 1.5, 1.8, 1.0, 0.2), lambda x, y, h: "brass" if y > hip + 0.6 else None)
    mid = (sh + waist) / 2 + 0.5
    p.add("back", "steel", tube(cx - 0.8, cx - 0.4, sh - 1, waist, 5.4, 4.8, 1.0))
    p.add("chest", "steel", ell(cx + 1.6, sh + 5.4, 5.4, 6.6, 1.5), lambda x, y, h: "brass" if abs(y - mid) < 0.55 else None)
    p.add("belt", "leather", tube(cx + 0.2, cx + 0.2, waist - 1.8, waist + 0.6, 5.6, 5.8, 1.35),
          lambda x, y, h: "brass" if x > cx + 4.2 else None)
    ex, ey = s["elbow"]
    name, sx, hx, hy = s["arms"][0]
    p.add("upper", "mail", tube(sx, ex, sh + 2, ey, 3.0, 2.7, 1.3))
    p.add("fore", "steel", tube(ex, hx, ey, hy - 1.2, 2.8, 2.4, 1.3), lambda x, y, h: "brass" if abs(y - (ey + 0.8)) < 0.6 else None)
    p.add("hand", "steel", ell(hx, hy, 3.0, 2.9, 1.4))
    p.add("paul", "steel", ell(cx + 0.2, sh + 1.4, 5.6, 4.8, 1.8), lambda x, y, h: "brass" if h < 0.7 else None)
    p.add("collar", "fur", ell(cx - 0.2, sh - 1.0, 6.2, 2.8, 1.7))
    p.px(cx - 1, sh + 1, "steel", 6)
    p.px(cx + 2, sh + 2, "steel", 6)
    return p


def knight_body(s):
    """The crafted plate of the first sheet, for any facing and step."""
    if s["facing"] == "right":
        return knight_side(s)
    p = Part()
    cx, f = s["cx"], s["facing"]
    cape_hem = lambda x, y, h: "brass" if y > s["foot"] - 5.4 else None
    if f == "down":
        p.add("cape", "blue", slab(cx, s["sh"], s["foot"] - 4, 10.5, 13.5, 0.2, 0.3), cape_hem)
    elif f == "right":
        p.add("cape", "blue", slab(cx - 5.2, s["sh"], s["foot"] - 4, 3.6, 5.6, 0.2, 0.3), cape_hem)
    limbs2(p, s, "mail", "steel", "dleather", "steel")
    for name, x, foot in s["legs"]:
        p.add("knee" + name, "brass", ell(x + (0.8 if f == "right" else 0), s["knee"] + (foot - s["foot"]) * 0.5, 2.9, 2.4, 1.3))
    p.add("skirt", "mail", tube(cx, cx, s["waist"] - 1, s["hip"], s["waist_w"] + 0.2, s["hip_w"], 0.9))
    if f != "right":
        p.add("tabard", "crimson", slab(cx, s["waist"], s["hip"] + 2, 2.6, 3.2, 1.0, 0.2),
              lambda x, y, h: "brass" if y > s["hip"] + 0.6 else None)
    mid = (s["sh"] + s["waist"]) / 2 + 0.5
    if f == "down":
        chest = lambda x, y, h: "brass" if abs(x - cx) < 0.7 or abs(y - mid) < 0.55 else None
    else:
        chest = lambda x, y, h: "brass" if abs(y - mid) < 0.55 else None
    p.add("torso", "steel", tube(cx, cx, s["sh"] - 1, s["waist"], s["sh_w"], s["waist_w"], 1.2), chest)
    p.add("belt", "leather", tube(cx, cx, s["waist"] - 1.8, s["waist"] + 0.6, s["waist_w"] + 0.3, s["waist_w"] + 0.5, 1.35),
          (lambda x, y, h: "brass" if abs(x - cx) < 1.4 else None) if f == "down" else None)
    if f == "right":     # the near arm lies over the body
        for name, sx, hx, hy in s["arms"]:
            p.add("arm2", "mail", tube(sx, hx, s["sh"] + 2, hy - 1.5, s["arm_r"], s["arm_r"] - 0.4))
            p.add("hand2", "steel", ell(hx, hy, 3.0, 2.9))
    if f == "up":        # the cape hangs over the back, under the shoulders
        p.add("cape", "blue", slab(cx, s["sh"] - 0.5, s["foot"] - 5, 7.4, 11.0, 1.9, 0.25), cape_hem)
    for sign in s["sides"]:
        p.add("paul", "steel", ell(cx + sign * (s["sh_w"] + 0.8) + (0.6 if f == "right" else 0), s["sh"] + 0.8, 5.2, 4.3, 1.6),
              lambda x, y, h: "brass" if h < 0.62 else None)
    p.add("collar", "fur", ell(cx, s["sh"] - 1.0, 8.4 if f != "right" else s["sh_w"] + 1.6, 2.9, 1.7))
    if f == "down":
        for dx, dy in ((-2, -4), (2, -4), (-3, 3), (3, 3)):
            p.px(cx + dx, mid + dy, "steel", 6)
    return p


def head2(s, skin="skin", hair="hair_brown", eye=(52, 96, 150)):
    p = Part()
    cx, cy, f = s["cx"], s["head"], s["facing"]
    p.add("neck", skin, tube(cx, cx, cy + 5, s["sh"], 2.6, 3.0, 1.3))
    if f == "up":
        p.add("head", hair, ell(cx, cy, 6.6, 7.6, 1.5))
        return p
    if f == "right":
        p.add("skull", skin, ell(cx - 0.2, cy - 0.8, 6.4, 6.8, 1.4))
        p.add("jaw", skin, ell(cx + 2.2, cy + 3.0, 4.6, 4.4, 1.5))
        p.add("hair", hair, cut(ell(cx - 1.2, cy - 2.0, 6.8, 6.8, 1.9), ell(cx + 5.6, cy + 2.6, 5.2, 5.6)))
        p.add("nose", skin, ell(cx + 6.8, cy + 2.0, 1.5, 1.6, 1.7))
        p.add("ear", skin, ell(cx + 0.4, cy + 1.4, 1.2, 1.6, 2.0))
        c, y = int(cx), int(cy + 1)
        for dx in (3, 4, 5):
            p.px(c + dx, y - 1, skin, 0)          # the brow
        part_eyes_side(p, c + 4, y, eye)
        p.px(c + 6, y + 3, skin, 2)
        p.px(c + 4, y + 4, skin, 1)
        p.px(c + 5, y + 4, skin, 1)
        p.px(c + 6, y + 4, skin, 1)
        return p
    p.add("head", skin, ell(cx, cy, 6.4, 7.4, 1.5))
    p.add("hair", hair, ell(cx, cy - 4.4, 6.9, 4.6, 1.9))
    c, y = int(cx), int(cy + 1)
    part_eyes(p, c, y, skin, eye)
    p.px(c - 1, y + 2, skin, 3)
    p.px(c, y + 2, skin, 2)
    for dx in (-2, -1, 0):
        p.px(c + dx, y + 4, skin, 1)
    return p


def part_eyes_side(p, x, y, eye):
    MAT["_white"] = ([(240, 240, 236)] * 7, 0, 0, None)
    MAT["_eye"] = ([eye] * 7, 0, 0, None)
    p.px(x, y, "_white", 0)
    p.px(x + 1, y, "_eye", 0)


def helm2(s, metal="steel", band="brass", crest="crimson"):
    p = Part()
    cx, cy, f = s["cx"], s["head"], s["facing"]
    banded = lambda x, y, h: band if abs(y - (cy - 2.6)) < 0.75 else None
    if f == "up":
        p.add("dome", metal, ell(cx, cy - 1.2, 7.7, 9.2, 1.9), banded)
        p.add("guard", metal, ell(cx, cy + 7.0, 6.6, 2.4, 2.0), lambda x, y, h: band if h < 0.9 else None)
        if crest:
            p.add("crest", crest, tube(cx - 0.4, cx + 0.4, cy - 15.5, cy - 8.6, 1.3, 2.4, 2.2))
        return p
    if f == "right":
        face = ell(cx + 5.6, cy + 3.8, 4.8, 5.4)
        p.add("guard", metal, ell(cx - 5.2, cy + 5.0, 3.6, 2.8, 1.8), lambda x, y, h: band if h < 0.8 else None)
        p.add("dome", metal, cut(ell(cx - 0.4, cy - 2.6, 7.8, 8.0, 1.9), face), banded)
        p.add("cheek", metal, ell(cx + 1.2, cy + 4.4, 2.6, 3.8, 2.0), lambda x, y, h: band if h < 0.9 else None)
        p.add("nasal", metal, bar(cx + 6.0, cy - 2.8, cx + 7.0, cy + 2.2, 0.9, 2.2))
        if crest:    # seen from the side the crest runs front to back
            p.add("crest", crest, cut(ell(cx - 0.6, cy - 9.6, 8.4, 6.0, 2.2), ell(cx - 0.6, cy - 5.6, 9.5, 5.4)))
        return p
    face = ell(cx, cy + 3.4, 4.7, 5.4)
    p.add("dome", metal, cut(ell(cx, cy - 2.6, 7.7, 8.0, 1.9), face),
          lambda x, y, h: band if (abs(y - (cy - 2.6)) < 0.75 or (abs(x - cx) < 0.8 and y < cy - 2)) else None)
    for sign in (-1, 1):
        p.add("cheek", metal, tube(cx + sign * 6.0, cx + sign * 5.0, cy - 1, cy + 7.5, 2.0, 1.4, 1.9))
    p.add("nasal", metal, tube(cx - 0.5, cx - 0.5, cy - 3.0, cy + 2.6, 1.0, 0.8, 2.2))
    if crest:
        p.add("crest", crest, tube(cx - 0.5, cx + 1.2, cy - 15.5, cy - 9.2, 1.2, 2.8, 2.2))
    return p


def shield2(s, field="crimson", rim="brass"):
    p = Part()
    f = s["facing"]
    y0, y1 = s["sh"] + 1.0, s["hip"] + 4.5
    if f == "right":
        near = s["near_shield"]
        cx, w = (s["cx"] + 1.4, 5.4) if near else (s["cx"] - 3.6, 3.2)
        if near:
            y0, y1 = s["sh"] + 4.0, s["hip"] + 6.0
    else:
        cx, w = s["off"][0] + (-1.2 if f == "down" else 1.2), 7.6
    form = kite(cx, y0, y1, w, 2.6)
    inside = f == "up"

    def trim(x, y, h):
        t = (y - y0) / (y1 - y0)
        if form.width(t) - abs(x - cx) < 1.15 or t < 0.07:
            return rim
        if inside:
            return "leather" if abs(y - (y0 + 5.5)) < 0.8 or abs(y - (y0 + 10)) < 0.8 else None
        if (abs(x - cx) < 0.8 and 0.14 < t < 0.8) or (abs(y - (y0 + 6.0)) < 0.8 and abs(x - cx) < w * 0.62):
            return rim
        return None
    p.add("shield", "wood" if inside else field, form, trim)
    return p


def sword2(s, blade="steel", guard="brass", grip="leather", length=29.0, half=2.6):
    p = Part()
    hx, hy = s["main"]
    f = s["facing"]
    lean = {"down": -6.5, "up": 6.5, "right": 7.5}[f]
    length = min(length, H - 3.0 - hy)       # the point stays inside the frame on every body and step
    tipx, tipy = hx + lean, hy + length
    L = math.hypot(tipx - hx, tipy - hy)
    ux, uy = (tipx - hx) / L, (tipy - hy) / L
    p.add("blade", blade, bar(hx + ux * 2.2, hy + uy * 2.2, tipx, tipy, half, 2.4, 0.3))
    p.add("guard", guard, bar(hx + ux * 2.0 + uy * 5.2, hy + uy * 2.0 - ux * 5.2, hx + ux * 2.0 - uy * 5.2, hy + uy * 2.0 + ux * 5.2, 1.3, 2.5))
    p.add("grip", grip, bar(hx - ux * 4.5, hy - uy * 4.5, hx + ux * 2.0, hy + uy * 2.0, 1.0, 2.45))
    p.add("pommel", guard, ell(hx - ux * 5.2, hy - uy * 5.2, 1.6, 1.6, 2.6))
    p.px(hx - ux * 5.2, hy - uy * 5.2, "gem_red", 5)
    return p


def head_soft(s, skin="skin_soft", hair="hair_brown", beard=False):
    """A round, friendly head: two dark eyes with a glint, no other features."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    p.add("neck", skin, tube(cx, cx, cy + r * 0.6, s["sh"] + 0.5, 2.8, 3.2, 1.2))
    if f == "up":
        p.add("head", skin, ell(cx, cy + 1.0, r - 0.6, r - 0.6, 1.3))
        p.add("hair", hair, ell(cx, cy - 0.6, r + 0.5, r + 0.2, 1.6))
        return p
    dark = ("hair_brown", 0)
    if f == "right":
        p.add("head", skin, ell(cx + 0.6, cy, r * 0.96, r, 1.4))
        p.add("hair", hair, cut(ell(cx - 0.8, cy - 0.8, r + 0.4, r + 0.3, 1.7), ell(cx + r * 0.82, cy + r * 0.5, r * 0.86, r * 0.92)))
        if beard:
            p.add("beard", hair, ell(cx + 2.6, cy + r * 0.66, r * 0.66, r * 0.52, 1.8))
        x, y = int(cx + r * 0.42), int(cy)
        for dy in range(3):
            p.px(x, y + dy, *dark)
            p.px(x + 1, y + dy, *dark)
        MAT["_white"] = ([(240, 240, 236)] * 7, 0, 0, None)
        p.px(x, y, "_white", 0)
        return p
    p.add("head", skin, ell(cx, cy, r, r, 1.4))
    p.add("hair", hair, cut(ell(cx, cy - r * 0.3, r + 0.5, r * 0.9, 1.7), ell(cx, cy + r * 0.62, r * 0.92, r * 0.8)))
    if beard:
        p.add("beard", hair, cut(ell(cx, cy + r * 0.62, r * 0.9, r * 0.66, 1.8), ell(cx, cy + r * 0.05, r * 0.62, r * 0.34)))
    y = int(cy)
    MAT["_white"] = ([(240, 240, 236)] * 7, 0, 0, None)
    for x in (int(cx - r * 0.45), int(cx + r * 0.22)):
        for dy in range(3):
            p.px(x, y + dy, *dark)
            p.px(x + 1, y + dy, *dark)
        p.px(x, y, "_white", 0)
    return p


def helm_soft(s, metal="steel", band="brass", crest=None):
    """An open helm: a round dome down to the brow, a short guard over the nose, a crest if named."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    brow = lambda x, y, h: band if band and abs(y - (cy - r * 0.2)) < 0.8 else None
    top = cy - r * 1.3
    if f == "up":
        p.add("dome", metal, ell(cx, cy - 0.4, r + 1.0, r + 0.7, 1.9), brow)
        if crest:
            p.add("crest", crest, tube(cx - 0.3, cx + 0.3, top - 5.0, top + 2.0, 1.3, 2.4, 2.2))
        return p
    if f == "right":
        p.add("dome", metal, cut(ell(cx - 0.2, cy - r * 0.34, r + 1.0, r * 0.98, 1.9), ell(cx + r * 0.9, cy + r * 0.66, r * 0.9, r * 0.86)), brow)
        p.add("nasal", metal, bar(cx + r * 0.86, cy - r * 0.3, cx + r * 0.92, cy + r * 0.28, 0.9, 2.2))
        if crest:    # seen from the side the crest runs front to back
            p.add("crest", crest, cut(ell(cx - 0.4, top + 1.6, r + 1.2, 5.6, 2.2), ell(cx - 0.4, top + 5.4, r + 2.4, 5.2)))
        return p
    p.add("dome", metal, cut(ell(cx, cy - r * 0.34, r + 1.0, r * 0.98, 1.9), ell(cx, cy + r * 0.62, r * 0.9, r * 0.8)), brow)
    p.add("nasal", metal, tube(cx - 0.5, cx - 0.5, cy - r * 0.3, cy + r * 0.3, 1.0, 0.8, 2.2))
    if crest:
        p.add("crest", crest, tube(cx - 0.4, cx + 0.9, top - 5.0, top + 2.0, 1.2, 2.7, 2.2))
    return p


def knight(kind, facing, step):
    """One frame of the knight: the parts in the order its facing needs (GEAR_ART 2.1)."""
    s = pose(kind, facing, step)
    body, hd, hl, sh, sw = knight_body(s), head2(s), helm2(s), shield2(s), sword2(s)
    f = s["facing"]
    if f == "down":
        order = [body, hd, hl, sh, sw]
    elif f == "up":
        order = [sw, sh, body, hd, hl]
    elif s["near_shield"]:
        order = [sw, body, hd, hl, sh]
    else:
        order = [sh, body, hd, hl, sw]
    fig = figure(s, order)
    if s["mirror"]:
        fig = fig.transpose(Image.FLIP_LEFT_RIGHT)
    return fig, s


def walk():
    """The knight in four directions: standing and the four walking frames, and a moving picture."""
    rows = []
    frames = {}
    for kind in ("tall", "short"):
        for facing in ("down", "left", "right", "up"):
            row = []
            for step in (None, 0, 1, 2, 3):
                print("drawing", kind, facing, step)
                fig, s = knight(kind, facing, step)
                frames[(kind, facing, step)] = fig
                label = "%s, facing %s\n%s" % (kind, facing, "standing" if step is None else "step %d" % (step + 1))
                row.append(cell(fig, s, label, None, "grass" if kind == "short" else "stone", seed=7))
            rows.append(row)
    cw, ch = rows[0][0].size
    im = Image.new("RGB", (5 * (cw + 8) + 8, len(rows) * (ch + 8) + 8), (12, 11, 13))
    for r, row in enumerate(rows):
        for c, pic in enumerate(row):
            im.paste(pic, (8 + c * (cw + 8), 8 + r * (ch + 8)))
    docs = os.path.join(os.path.dirname(__file__), "..", "docs")
    im.save(os.path.join(docs, "gear-walk.png"))
    print("wrote gear-walk.png", im.size)
    # the moving picture: both bodies, four directions side by side, walking
    z = 4
    shots = []
    for step in (0, 1, 2, 3):
        shot = Image.new("RGB", (4 * 64 * z, 2 * 88 * z), (0, 0, 0))
        for r, kind in enumerate(("tall", "short")):
            for c, facing in enumerate(("down", "left", "right", "up")):
                bg = ground(64, 88, "grass", 3).convert("RGBA")
                bg.alpha_composite(frames[(kind, facing, step)], (4, 4))
                shot.paste(bg.resize((64 * z, 88 * z), Image.NEAREST), (c * 64 * z, r * 88 * z))
        shots.append(shot)
    shots[0].save(os.path.join(docs, "gear-walk.gif"), save_all=True, append_images=shots[1:], duration=170, loop=0)
    print("wrote gear-walk.gif")


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "more":
        return more()
    if len(sys.argv) > 1 and sys.argv[1] == "walk":
        return walk()
    tall, short = skeleton("tall"), skeleton("short")
    cells = []

    def put(label, s, parts, aura=None, kind="stone"):
        print("drawing", label.replace("\n", " "))
        cells.append(cell(figure(s, parts), s, label, aura, kind, seed=len(cells) + 1))

    # bodies and heads
    put("Bare body, tall\nface 1", tall, [body_bare(tall), head(tall, face=0)])
    put("Bare body, short\nface 2 (bearded)", short, [body_bare(short), head(short, hair="hair_red", face=1)])
    put("Orc head, face 3\non the tall body", tall, [body_bare(tall, "skin_orc"), head(tall, "skin_orc", "hair_grey", 2, (200, 150, 30))])
    # one family through the lines: mail
    put("SOLD\nmail, iron helm,\nround shield, sword", tall,
        [body_mail_plain(tall), head(tall), helm_nasal(tall), shield_round(tall), sword(tall)])
    put("CRAFTED\nmail and surcoat,\nkite shield, fine sword", tall,
        [body_mail_fine(tall), head(tall, face=1), helm_nasal(tall, "dsteel", "brass", "crimson"),
         shield_kite(tall, "crimson", "brass", "chevron"), sword(tall, "steel", "brass", "dleather", "gem_red", 29, 2.6)])
    put("DROPPED (drake)\nscale and bone,\nshell shield, glow", tall,
        [body_drake(tall), head(tall, face=2), None, shield_shell(tall), sword(tall, "bone", "drake", "dleather", None, 28, 2.6)],
        aura=[("bubble", (40, 200, 120))], kind="grass")
    put("BOSS (ashen)\nember plate,\nglowing blade", tall,
        [body_ashen(tall), head(tall), helm_horned(tall), None, sword(tall, "ember", "ashplate", "ashplate", "gem_red", 31, 3.0)],
        aura=[("burst", (255, 120, 30))])
    # the other families, crafted
    put("CRAFTED plate\nwith a cape", tall,
        [body_plate_fine(tall), head(tall), helm_nasal(tall, "steel", "brass", "crimson"),
         shield_kite(tall, "crimson", "brass", "cross"), sword(tall, "steel", "brass", "leather", "gem_red", 29, 2.6)])
    put("CRAFTED leather\nhood, axe", tall,
        [body_leather_fine(tall), head(tall, hair="hair_red"), hood(tall), None, axe(tall, "steel")], kind="grass")
    put("CRAFTED robe\nhat, staff with a glow", tall,
        [body_robe_fine(tall), head(tall, hair="hair_grey", face=1), hat_wizard(tall), None, staff(tall)],
        aura=[("light", (120, 180, 255))])
    # the short body in the same armours
    put("Dwarf in the\nCRAFTED plate", short,
        [body_plate_fine(short), head(short, hair="hair_red", face=1), helm_nasal(short, "steel", "brass", None),
         shield_kite(short, "blue", "silver", "cross"), axe(short, "steel")])
    put("Dwarf in the\nCRAFTED mail", short,
        [body_mail_fine(short), head(short, hair="hair_brown", face=1), None, shield_round(short, "wood", "brass"),
         sword(short, "steel", "brass", "dleather", None, 20, 2.6)], kind="grass")

    cols = 6
    cw, ch = cells[0].size
    rows = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (cw + 8) + 8, rows * (ch + 8) + 8), (12, 11, 13))
    for i, c in enumerate(cells):
        sheet.paste(c, (8 + (i % cols) * (cw + 8), 8 + (i // cols) * (ch + 8)))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "docs", "gear-sample.png")
    sheet.save(out)
    print("wrote", out, sheet.size)


if __name__ == "__main__":
    main()
