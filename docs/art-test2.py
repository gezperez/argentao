"""A sprite from shaded forms: each part is a little height field, lit from the
upper left, shrunk to true pixels and snapped to a short colour ramp with an
ordered dither. Details that must be exact (eyes, emblems) are set by hand after."""
from PIL import Image, ImageFilter
import math, random, sys
W, H, SS = 44, 68, 4
BAYER = [[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
LIGHT = (-0.52, -0.62, 0.59)

def ramp(*hexes): return [tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) for h in hexes]
MAT = {
 # name: (ramp dark->light, shininess, dither strength, pattern)
 "steel":  (ramp("161a24","2a3242","46546a","6c7c92","98a8b8","c8d4dc","f2f6f8"), 0.9, 0.75, None),
 "mail":   (ramp("14161c","262c36","3e4856","5e6a78","8a96a2","b8c2ca"), 0.3, 1.0, "mail"),
 "gold":   (ramp("2c1a08","5a3a10","8e6218","c2921e","e8c048","fff0a0"), 1.0, 0.7, None),
 "blue":   (ramp("0a1020","121c3a","1c2c5c","2a4284","3e60b0","6a8ed8"), 0.2, 0.9, "fold"),
 "skin":   (ramp("4a2a20","7a4a36","a8704e","d09a70","eec4a0"), 0.1, 0.5, None),
 "leather":(ramp("1a100a","341e10","54341c","78502c","9c7040"), 0.15, 0.9, None),
 "red":    (ramp("200608","480c10","781418","a82420","d04830","f08050"), 0.4, 0.8, None),
 "fur":    (ramp("2a2420","4a4038","70645a","9a8e80","c8beae","eee8dc"), 0.0, 1.0, "fur"),
}
random.seed(7)
shapes = []   # (name, material, height_fn)  later ones are in front
def add(name, mat, fn): shapes.append((name, mat, fn))

def ell(cx, cy, rx, ry, hm=1.0):
    def f(x, y):
        d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
        return hm * math.sqrt(1 - d) if d < 1 else -1
    return f
def tube(cx0, cx1, y0, y1, r0, r1, hm=1.0):
    """A limb from (cx0,y0) to (cx1,y1), radius r0 to r1."""
    def f(x, y):
        if y < y0 or y > y1: return -1
        t = (y - y0) / (y1 - y0)
        cx = cx0 + (cx1 - cx0) * t; r = r0 + (r1 - r0) * t
        d = (x - cx) / r
        return hm * math.sqrt(1 - d * d) if abs(d) < 1 else -1
    return f
def slab(cx, y0, y1, w0, w1, hm=0.5, bulge=0.6):
    def f(x, y):
        if y < y0 or y > y1: return -1
        t = (y - y0) / (y1 - y0); w = w0 + (w1 - w0) * t
        d = abs(x - cx) / w
        return hm * (1 - bulge * d * d) if d < 1 else -1
    return f
def kite(cx, y0, y1, w, hm=0.7):
    def f(x, y):
        if y < y0 or y > y1: return -1
        t = (y - y0) / (y1 - y0)
        ww = w * (1.0 if t < 0.45 else max(0.0, 1 - ((t - 0.45) / 0.55) ** 1.6))
        if t < 0.08: ww = w * (0.82 + 0.18 * t / 0.08)
        if ww <= 0: return -1
        d = abs(x - cx) / ww
        if d >= 1: return -1
        edge = min(1 - d, t * 6, (1 - t) * 5)
        return hm * (0.55 + 0.45 * min(1.0, edge * 2.2)) + (0.12 if edge < 0.16 else 0)
    return f
def blade(x0, y0, x1, y1, half, hm=0.5):
    L = math.hypot(x1 - x0, y1 - y0); ux, uy = (x1 - x0) / L, (y1 - y0) / L
    def f(x, y):
        a = (x - x0) * ux + (y - y0) * uy; p = -(x - x0) * uy + (y - y0) * ux
        if a < 0 or a > L: return -1
        hw = half * min(1.0, (L - a) / 3.0 + 0.15)
        return hm * (1 - abs(p) / hw) + 0.05 if abs(p) < hw else -1
    return f
def box(x0, y0, x1, y1, hm=0.4):
    return lambda x, y: hm if x0 <= x <= x1 and y0 <= y <= y1 else -1

# --- the figure: a knight of our own, blue steel with brass and a fur collar ---
add("cape", "blue", slab(22, 22, 58, 10.5, 13.5, 0.2, 0.3))
add("legL", "steel", tube(18.3, 17.8, 42, 59, 3.3, 2.7))
add("legR", "steel", tube(25.7, 26.2, 42, 59, 3.3, 2.7))
add("bootL", "leather", ell(17.2, 60.5, 4.2, 2.6)); add("bootR", "leather", ell(26.8, 60.5, 4.2, 2.6))
add("kneeL", "gold", ell(18.1, 49.5, 2.9, 2.4, 1.3)); add("kneeR", "gold", ell(25.9, 49.5, 2.9, 2.4, 1.3))
add("skirt", "mail", tube(22, 22, 35, 44.5, 6.6, 8.2, 0.9))
add("tabard", "red", slab(22, 36, 46, 2.6, 3.2, 1.0, 0.2))
add("armL", "mail", tube(12.0, 11.2, 24, 38, 2.9, 2.5)); add("armR", "mail", tube(32.0, 32.8, 24, 38, 2.9, 2.5))
add("torso", "steel", tube(22, 22, 20.5, 36, 8.8, 6.4, 1.2))
add("belt", "leather", tube(22, 22, 34.2, 36.4, 6.7, 6.9, 1.35))
add("gauntL", "steel", ell(11.0, 39.6, 3.1, 3.0)); add("gauntR", "steel", ell(33.0, 39.6, 3.1, 3.0))
add("paulL", "steel", ell(12.4, 23.2, 5.2, 4.3, 1.6)); add("paulR", "steel", ell(31.6, 23.2, 5.2, 4.3, 1.6))
add("collar", "fur", ell(22, 21.2, 8.4, 2.9, 1.7))
add("head", "skin", ell(22, 13.2, 6.4, 7.4, 1.5))
add("helm", "steel", ell(22, 9.6, 7.6, 7.2, 1.9))
add("cheekL", "steel", tube(16.2, 16.9, 11, 19, 1.9, 1.5, 1.9)); add("cheekR", "steel", tube(27.8, 27.1, 11, 19, 1.9, 1.5, 1.9))
add("plume", "red", tube(22, 23.5, 0.5, 6, 1.2, 2.6, 2.2))
add("sword", "steel", blade(10.6, 37.5, 5.2, 9.0, 1.7, 2.4))
add("guard", "gold", blade(7.2, 38.9, 14.4, 37.3, 1.1, 2.5))
add("grip", "leather", blade(11.2, 44.0, 10.7, 38.4, 0.9, 2.45))
add("shield", "red", kite(33.2, 25.5, 50.5, 7.6, 2.6))

def top(x, y):
    best = None
    for i, (name, mat, fn) in enumerate(shapes):
        h = fn(x, y)
        if h >= 0: best = (i, name, mat, fn, h)     # later shapes win: painter's order
    return best

def trim(name, x, y, h, fn):
    """Where brass edging and bands go, by part."""
    if name == "torso" and (abs(x - 22) < 0.7 or abs(y - 28.4) < 0.55): return "gold"
    if name in ("paulL", "paulR") and h < 0.62: return "gold"
    if name == "helm" and (abs(y - 11.2) < 0.75 or abs(x - 22) < 0.8): return "gold"
    if name in ("legL", "legR") and abs(y - 57.2) < 0.6: return "gold"
    if name == "belt" and abs(x - 22) < 1.4: return "gold"
    if name == "shield":
        cx, y0, y1, w = 33.2, 25.5, 50.5, 7.6
        t = (y - y0) / (y1 - y0)
        ww = w * (1.0 if t < 0.45 else max(0.0, 1 - ((t - 0.45) / 0.55) ** 1.6))
        if ww - abs(x - cx) < 1.15 or t < 0.07 : return "gold"
        if abs(x - cx) < 0.8 and 0.14 < t < 0.8: return "gold"          # pale
        if abs(y - 31.5) < 0.8 and abs(x - cx) < 4.8: return "gold"     # fess
    if name == "gauntL" or name == "gauntR":
        if abs(y - 37.6) < 0.55: return "gold"
    if name == "cape" and (abs(abs(x - 22) - (10.5 + 3 * (y - 22) / 36)) < 1.2 or y > 56.6): return "gold"
    if name == "tabard" and y > 44.4: return "gold"
    return None

img = Image.new("RGBA", (W, H), (0, 0, 0, 0)); ids = [[-1] * W for _ in range(H)]
for py in range(H):
    for px in range(W):
        votes = {}; shade_sum = {}; n = 0
        for sy in range(SS):
            for sx in range(SS):
                x = px + (sx + 0.5) / SS; y = py + (sy + 0.5) / SS
                t = top(x, y)
                if t is None: continue
                i, name, mat, fn, h = t
                e = 0.3
                gx = (fn(x + e, y) - fn(x - e, y)) / (2 * e) if fn(x + e, y) >= 0 and fn(x - e, y) >= 0 else (1.4 if fn(x + e, y) < 0 else -1.4)
                gy = (fn(x, y + e) - fn(x, y - e)) / (2 * e) if fn(x, y + e) >= 0 and fn(x, y - e) >= 0 else (1.4 if fn(x, y + e) < 0 else -1.4)
                # the surface falls where the height falls: normal leans that way
                nx, ny, nz = -gx * 2.2, -gy * 2.2, 1.0
                # flip sign convention: a negative fn outside means the edge slopes away
                if fn(x + e, y) < 0: nx = 1.6
                if fn(x - e, y) < 0: nx = -1.6
                if fn(x, y + e) < 0: ny = 1.6
                if fn(x, y - e) < 0: ny = -1.6
                l = math.sqrt(nx * nx + ny * ny + nz * nz); nx, ny, nz = nx / l, ny / l, nz / l
                tm = trim(name, x, y, h, fn) or mat
                shiny = MAT[tm][1]
                d = max(0.0, nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2])
                s = 0.16 + 0.70 * d + shiny * 0.55 * (d ** 9)
                key = (i, name, tm)
                votes[key] = votes.get(key, 0) + 1; shade_sum[key] = shade_sum.get(key, 0) + s; n += 1
        if n < SS * SS * 0.5: continue
        key = max(votes, key=lambda k: votes[k]); i, name, tm = key
        s = shade_sum[key] / votes[key]
        r, shiny, dstr, pat = MAT[tm]
        if pat == "mail": s += 0.11 if (px + py) % 2 == 0 else -0.09
        if pat == "fold": s += 0.10 * math.sin(px * 1.25 + py * 0.12)
        if pat == "fur":  s += random.uniform(-0.2, 0.2)
        f = max(0.0, min(0.999, s)) * (len(r) - 1)
        k = int(f); frac = f - k
        th = (BAYER[py % 4][px % 4] + 0.5) / 16.0
        if frac > 0.5 + (th - 0.5) * dstr * 1.0: k += 1
        img.putpixel((px, py), r[min(k, len(r) - 1)] + (255,)); ids[py][px] = (i, tm)

# a darker line where one part ends over another, and round the whole figure
out = img.copy()
for py in range(H):
    for px in range(W):
        if ids[py][px] == -1: continue
        i, tm = ids[py][px]; r = MAT[tm][0]
        edge = False
        for dx, dy in ((1, 0), (0, 1), (-1, 0), (0, -1)):
            xx, yy = px + dx, py + dy
            if not (0 <= xx < W and 0 <= yy < H) or ids[yy][xx] == -1: edge = True
        under = False
        for dx, dy in ((1, 0), (0, 1)):
            xx, yy = px + dx, py + dy
            if 0 <= xx < W and 0 <= yy < H and ids[yy][xx] != -1 and ids[yy][xx][0] > i + 0 and shapes[ids[yy][xx][0]][0] != shapes[i][0]:
                under = True
        if edge: out.putpixel((px, py), r[0] + (255,))
        elif under: out.putpixel((px, py), r[1] + (255,))
img = out

# by hand: the face, the helm's eye slot, an emblem, rivets
def P(x, y, c): img.putpixel((x, y), c + (255,))
SK = MAT["skin"][0]; ST = MAT["steel"][0]; GO = MAT["gold"][0]
for x in range(18, 27):
    for y in (12, 13):                         # open the helm over the brow
        pass
for x in (19, 20, 24, 25): P(x, 13, SK[0])     # brows
P(19, 14, (240, 240, 236)); P(20, 14, (52, 96, 150)); P(24, 14, (52, 96, 150)); P(25, 14, (240, 240, 236))
P(18, 14, SK[1]); P(26, 14, SK[1])
P(22, 15, SK[2]); P(22, 16, SK[1]); P(21, 16, SK[2]); P(23, 16, SK[1])
for x in (21, 22, 23): P(x, 18, (132, 62, 54))
P(20, 18, SK[1]); P(24, 18, SK[1]); P(22, 19, SK[1])
for y in range(12, 17): P(22, y, ST[3] if y < 14 else ST[2]) if y < 13 else None   # short nasal
P(22, 12, GO[3]); P(22, 13, GO[2])
for (x, y) in ((20, 24), (24, 24), (19, 31), (25, 31), (12, 22), (32, 22)): P(x, y, ST[6])   # rivets
# a small star on the shield's upper field
for (x, y) in ((30, 28), (31, 28), (30, 29), (36, 28), (35, 28), (36, 29)): P(x, y, GO[5])
P(4, 8, (255, 255, 255)); P(5, 9, ST[6])       # a glint on the blade's tip

S = 9
def backdrop():
    random.seed(11)
    b = Image.new("RGBA", (W * S, H * S), (26, 24, 26, 255))
    for y in range(H):
        for x in range(W):
            base = 30 + ((x // 7 + y // 5) % 2) * 5 + random.randint(-4, 4)
            if x % 7 == 0 or y % 5 == 0: base -= 9
            for dy in range(S):
                for dx in range(S): b.putpixel((x * S + dx, y * S + dy), (base, base - 2, base - 1, 255))
    return b
def with_glow(sprite, colour, strength):
    big = sprite.resize((W * S, H * S), Image.NEAREST)
    bg = backdrop()
    # shadow at the feet
    sh = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    for y in range(bg.size[1]):
        for x in range(bg.size[0]):
            d = math.hypot((x - 22 * S) / (12 * S), (y - 62.5 * S) / (3.0 * S))
            if d < 1: sh.putpixel((x, y), (0, 0, 0, int(150 * (1 - d))))
    bg = Image.alpha_composite(bg, sh)
    if strength > 0:
        a = big.split()[3].filter(ImageFilter.GaussianBlur(S * 1.5)).point(lambda v: int(min(255, v * strength)))
        g = Image.new("RGBA", bg.size, colour + (0,)); g.putalpha(a)
        bg = Image.alpha_composite(bg, g)
    return Image.alpha_composite(bg, big)

panels = [with_glow(img, (0, 0, 0), 0), with_glow(img, (255, 150, 60), 0.75), with_glow(img, (90, 170, 255), 0.75)]
sheet = Image.new("RGBA", (len(panels) * (W * S + 10) + 10, H * S + 20), (12, 11, 13, 255))
for i, p in enumerate(panels): sheet.paste(p, (10 + i * (W * S + 10), 10))
sheet.save(sys.argv[1]); img.save(sys.argv[1].replace(".png", "_1x.png"))
