#!/usr/bin/env python3
"""Generates the game's original art and sound set into assets/.

    python3 tools/make_art.py            # writes assets/*.png and assets/sfx/*.wav
    python3 tools/make_art.py --sheet F  # also writes a contact sheet PNG to F

Everything is drawn or synthesized by this script; it needs no libraries and
reads no outside files. Tiles are 64x64, actors 64x96, item icons 64x64.
"""
import math
import os
import random
import struct
import sys
import wave
import zlib

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
INK = (26, 20, 30, 255)


def tone(c, k):
    """Lightens (k > 0) or darkens a colour, in bands so shading stays crisp."""
    k = round(k / 0.09) * 0.09
    a = c[3] if len(c) == 4 else 255
    return (
        max(0, min(255, int(c[0] * (1 + k)))),
        max(0, min(255, int(c[1] * (1 + k)))),
        max(0, min(255, int(c[2] * (1 + k)))),
        a,
    )


class Canvas:
    def __init__(self, w, h, fill=(0, 0, 0, 0)):
        self.w, self.h = w, h
        self.px = [[fill] * w for _ in range(h)]

    def put(self, x, y, c):
        x, y = int(x), int(y)
        if not (0 <= x < self.w and 0 <= y < self.h):
            return
        if len(c) == 3:
            c = (c[0], c[1], c[2], 255)
        if c[3] >= 255:
            self.px[y][x] = c
        elif c[3] > 0:
            r, g, b, a = self.px[y][x]
            if a == 0:
                self.px[y][x] = c
            else:
                t = c[3] / 255.0
                self.px[y][x] = (int(r + (c[0] - r) * t), int(g + (c[1] - g) * t), int(b + (c[2] - b) * t), max(a, c[3]))

    def rect(self, x, y, w, h, c, shade=0.0):
        for j in range(int(h)):
            for i in range(int(w)):
                k = shade * (0.5 - i / max(w - 1, 1)) * 0.5 + shade * (0.5 - j / max(h - 1, 1)) * 0.5
                self.put(x + i, y + j, tone(c, k) if shade else c)

    def ell(self, cx, cy, rx, ry, c, shade=0.0, ymax=None, ymin=None):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            if (ymax is not None and y > ymax) or (ymin is not None and y < ymin):
                continue
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx = (x + 0.5 - cx) / rx
                ny = (y + 0.5 - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.put(x, y, tone(c, -shade * (nx + ny) * 0.5) if shade else c)

    def poly(self, pts, c):
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            for i in range(len(pts)):
                (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
                if (y0 <= y + 0.5 < y1) or (y1 <= y + 0.5 < y0):
                    xs.append(x0 + (y + 0.5 - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(int(round(xs[i])), int(round(xs[i + 1]))):
                    self.put(x, y, c)

    def line(self, x0, y0, x1, y1, c, w=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) * 2 + 1
        for i in range(n + 1):
            t = i / n
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            if w <= 1:
                self.put(x, y, c)
            else:
                r = w / 2.0
                for dy in range(int(-r) - 1, int(r) + 2):
                    for dx in range(int(-r) - 1, int(r) + 2):
                        if dx * dx + dy * dy <= r * r:
                            self.put(x + dx, y + dy, c)

    def outline(self, c=INK):
        """Draws a one pixel dark edge around everything fully opaque."""
        edge = []
        for y in range(self.h):
            for x in range(self.w):
                if self.px[y][x][3] >= 255:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < self.w and 0 <= yy < self.h and self.px[yy][xx][3] >= 255 and self.px[yy][xx] != c:
                        edge.append((x, y))
                        break
        for x, y in edge:
            self.px[y][x] = c
        return self

    def mirror(self):
        for row in self.px:
            row.reverse()
        return self

    def blit(self, other, ox=0, oy=0):
        for y in range(other.h):
            for x in range(other.w):
                if other.px[y][x][3] > 0:
                    self.put(ox + x, oy + y, other.px[y][x])
        return self

    def save(self, path):
        raw = b"".join(b"\x00" + bytes(v for p in row for v in p) for row in self.px)

        def chunk(tag, data):
            body = tag + data
            return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n")
            f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)))
            f.write(chunk(b"IDAT", zlib.compress(raw, 9)))
            f.write(chunk(b"IEND", b""))


# --------------------------------------------------------------------- tiles

def speckle(c, base, rng, amount=0.09, density=0.5):
    for y in range(c.h):
        for x in range(c.w):
            k = rng.choice((-amount, 0, 0, amount)) if rng.random() < density else 0
            c.put(x, y, tone(base, k))


def grass(seed):
    rng = random.Random(seed)
    c = Canvas(64, 64)
    base = (50, 88, 48)
    speckle(c, base, rng, 0.09, 0.4)
    for _ in range(46):
        x, y, n = rng.randrange(64), rng.randrange(64), rng.randrange(3, 6)
        col = tone(base, rng.choice((0.2, 0.28, -0.2)))
        for i in range(n):
            c.put((x + (1 if i > n - 2 else 0)) % 64, (y - i) % 64, col)
    if seed % 3 == 2:
        for _ in range(4):
            x, y = rng.randrange(6, 58), rng.randrange(6, 58)
            petal = rng.choice(((244, 240, 222), (246, 214, 92), (226, 150, 196)))
            for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                c.put(x + dx, y + dy, petal)
            c.put(x, y, (230, 160, 50))
    return c


def dirt(seed):
    rng = random.Random(100 + seed)
    c = Canvas(64, 64)
    base = (98, 78, 56)
    speckle(c, base, rng, 0.1, 0.5)
    for _ in range(7):
        x, y, r = rng.randrange(4, 60), rng.randrange(4, 60), rng.choice((2, 2, 3))
        c.ell(x, y + 1, r, r - 0.5, tone(base, -0.3))
        c.ell(x, y, r, r - 0.5, tone(base, 0.22), 0.5)
    return c


def water(frame):
    rng = random.Random(7)
    c = Canvas(64, 64)
    base = (28, 66, 112)
    speckle(c, base, rng, 0.07, 0.3)
    for row, y0 in enumerate((9, 25, 41, 57)):
        phase = row * 1.7 + frame * math.pi
        for x in range(64):
            if math.sin(x * math.pi / 16 + phase * 2) > 0.15:
                y = y0 + round(2 * math.sin(x * math.pi / 16 + phase))
                c.put(x, y % 64, tone(base, 0.45))
                c.put(x, (y + 1) % 64, tone(base, -0.18))
    return c


def floor(seed):
    rng = random.Random(200 + seed)
    c = Canvas(64, 64)
    base = (120, 110, 96)
    speckle(c, base, rng, 0.07, 0.45)
    for i in (0, 32):
        for t in range(64):
            c.put(t, i, tone(base, -0.36))
            c.put(i, t, tone(base, -0.36))
            c.put(t, i + 1, tone(base, 0.18))
            c.put(i + 1, t, tone(base, 0.18))
    for _ in range(seed):
        x, y = rng.randrange(6, 58), rng.randrange(6, 58)
        for _ in range(rng.randrange(5, 11)):
            c.put(x, y, tone(base, -0.36))
            x += rng.choice((-1, 0, 1))
            y += rng.choice((0, 1))
    return c


def wall():
    rng = random.Random(300)
    c = Canvas(64, 64)
    cap, face = (112, 112, 124), (72, 72, 86)
    for y in range(64):
        for x in range(64):
            c.put(x, y, tone(cap if y < 22 else face, rng.choice((-0.07, 0, 0, 0.07))))
    for x in range(64):
        c.put(x, 0, tone(cap, 0.2))
        c.put(x, 21, tone(cap, -0.27))
        c.put(x, 22, tone(face, -0.36))
    for row in range(3):
        y = 22 + row * 14
        for x in range(64):
            c.put(x, y + 13, tone(face, -0.4))
            c.put(x, y + 1, tone(face, 0.16))
        for x in range(0 if row % 2 else 16, 64, 32):
            for yy in range(y, y + 14):
                c.put(x, yy, tone(face, -0.4))
                c.put(x + 1, yy, tone(face, 0.16))
    for x in range(64):
        for d in range(4):
            c.put(x, 63 - d, tone(c.px[63 - d][x], -0.12 * (4 - d) / 2))
    return c


def stairs():
    c = Canvas(64, 64)
    stone = (84, 80, 76)
    c.rect(0, 0, 64, 64, stone)
    speckle(c, stone, random.Random(400), 0.06, 0.4)
    for i in range(6):
        y = 6 + i * 9
        c.rect(8, y, 48, 9, tone(stone, -0.12 * (6 - i)))
        c.rect(8, y, 48, 2, tone(stone, -0.12 * (6 - i) + 0.22))
    c.rect(6, 4, 2, 58, tone(stone, 0.2))
    c.rect(56, 4, 2, 58, tone(stone, -0.3))
    return c


def stairs_up():
    """Stairs climbing toward the viewer, lit from above: the way out."""
    c = Canvas(64, 64)
    stone = (96, 92, 86)
    c.rect(0, 0, 64, 64, tone(stone, -0.3))
    speckle(c, tone(stone, -0.3), random.Random(401), 0.06, 0.4)
    for i in range(6):
        y = 6 + i * 9
        c.rect(8, y, 48, 9, tone(stone, 0.06 * i))
        c.rect(8, y + 7, 48, 2, tone(stone, 0.06 * i - 0.3))
    c.poly([(32, 8), (42, 20), (22, 20)], (226, 196, 120))
    return c


def road(seed):
    """Packed earth with wheel ruts and a few stones."""
    rng = random.Random(600 + seed)
    c = Canvas(64, 64)
    base = (112, 92, 64)
    speckle(c, base, rng, 0.08, 0.5)
    for rut in (20, 44):
        for y in range(64):
            c.put(rut, y, tone(base, -0.25))
            c.put(rut + 1, y, tone(base, -0.18))
    for _ in range(6):
        x, y = rng.randrange(4, 60), rng.randrange(4, 60)
        c.ell(x, y, 2.5, 2, tone((120, 116, 108), rng.choice((0, 0.15))), 0.5)
    return c


def ore():
    c = grass(1)
    rock = Canvas(64, 64)
    grey = (120, 120, 132)
    rock.ell(32, 40, 23, 17, grey, 0.6)
    rock.ell(22, 30, 12, 10, tone(grey, 0.1), 0.6)
    rock.ell(44, 33, 9, 8, tone(grey, 0.04), 0.6)
    for x, y in ((36, 44), (20, 32), (44, 32), (27, 48), (48, 44)):
        rock.ell(x, y, 3.5, 3, (206, 118, 44), 0.5)
        rock.put(x - 1, y - 1, (250, 190, 110))
    rock.outline()
    c.ell(33, 56, 22, 5, (0, 0, 0, 60))
    return c.blit(rock)


def tree_base():
    c = grass(4)
    c.ell(32, 54, 20, 7, (0, 0, 0, 70))
    trunk = Canvas(64, 64)
    bark = (78, 54, 36)
    trunk.rect(27, 14, 10, 40, bark, 0.5)
    trunk.poly([(24, 56), (27, 46), (37, 46), (41, 56)], tone(bark, -0.1))
    for y in (22, 31, 40):
        trunk.line(29, y, 31, y + 4, tone(bark, -0.3))
    trunk.outline()
    return c.blit(trunk)


def snow(seed):
    rng = random.Random(300 + seed)
    c = Canvas(64, 64)
    base = (222, 230, 238)
    speckle(c, base, rng, 0.05, 0.4)
    for _ in range(10):
        x, y, r = rng.randrange(4, 60), rng.randrange(4, 60), rng.choice((2, 3, 4))
        c.ell(x, y + 1, r + 1, r * 0.6, tone(base, -0.08))
        c.ell(x, y, r, r * 0.5, tone(base, 0.06))
    return c


def pine_base():
    c = snow(1)
    c.ell(32, 54, 18, 6, (0, 0, 0, 60))
    trunk = Canvas(64, 64)
    bark = (70, 50, 36)
    trunk.rect(28, 30, 8, 24, bark, 0.5)
    trunk.outline()
    return c.blit(trunk)


def canopy_pine():
    c = Canvas(96, 96)
    leaf = (34, 70, 56)
    for i, (y, w) in enumerate(((22, 14), (38, 22), (54, 30), (70, 36))):
        c.poly([(48, y - 14), (48 - w, y + 10), (48 + w, y + 10)], tone(leaf, -0.05 * i))
        c.poly([(48, y - 12), (48 - w + 6, y + 4), (48 + w - 6, y + 4)], (236, 242, 248))
    return c.outline()


def sand(seed):
    rng = random.Random(400 + seed)
    c = Canvas(64, 64)
    base = (214, 190, 136)
    speckle(c, base, rng, 0.06, 0.5)
    for row in range(5):
        y0 = 8 + row * 12 + rng.randrange(3)
        for x in range(64):
            y = y0 + int(2 * math.sin(x / 9.0 + row))
            c.put(x, y % 64, tone(base, -0.1))
    return c


def ash(seed):
    rng = random.Random(500 + seed)
    c = Canvas(64, 64)
    base = (74, 68, 68)
    speckle(c, base, rng, 0.12, 0.6)
    for _ in range(6):
        x, y = rng.randrange(64), rng.randrange(64)
        c.put(x, y, (230, 110, 40))
    return c


def lava(frame):
    rng = random.Random(600)
    c = Canvas(64, 64)
    base = (200, 70, 20)
    speckle(c, base, rng, 0.1, 0.5)
    for row, y0 in enumerate((10, 28, 46)):
        for x in range(64):
            y = y0 + int(3 * math.sin(x / 7.0 + row + frame * math.pi))
            c.put(x, y % 64, (250, 190, 60))
    return c


def canopy():
    c = Canvas(96, 96)
    leaf = (34, 76, 40)
    for cx, cy, r, k in ((48, 56, 30, -0.12), (28, 50, 20, -0.06), (68, 50, 20, -0.1), (40, 34, 22, 0.02), (60, 34, 20, 0.0), (50, 24, 16, 0.1)):
        c.ell(cx, cy, r, r * 0.85, tone(leaf, k), 0.7)
    rng = random.Random(500)
    for _ in range(60):
        x, y = rng.randrange(14, 82), rng.randrange(10, 78)
        if c.px[y][x][3] == 255:
            c.put(x, y, tone(c.px[y][x], rng.choice((0.2, -0.2))))
            c.put(x + 1, y, tone(c.px[y][x], 0.1))
    return c.outline()


def loot():
    c = Canvas(64, 64)
    c.ell(32, 54, 20, 5, (0, 0, 0, 70))
    sack = (158, 118, 70)
    c.ell(36, 40, 14, 13, sack, 0.6)
    c.rect(31, 22, 10, 8, tone(sack, 0.1))
    c.rect(30, 28, 12, 3, (96, 60, 34))
    for x, y in ((16, 50), (23, 53), (19, 45)):
        c.ell(x, y, 5, 4, (236, 190, 52), 0.6)
        c.put(x - 2, y - 2, (255, 240, 170))
    return c.outline()


# -------------------------------------------------------------------- actors

DARK = (34, 28, 38)
STEEL = (176, 182, 196)
GOLD = (222, 178, 60)
WOOD = (122, 84, 48)


def weapon(c, kind, d, bob):
    if kind == "none":
        return
    if kind == "bow":
        x, y = (40, 60 + bob) if d == "r" else ((50 if d == "d" else 14), 58 + bob)
        c.line(x - 2, y - 20, x + 5, y - 4, WOOD, 3)
        c.line(x + 5, y - 4, x - 2, y + 12, WOOD, 3)
        c.line(x - 2, y - 20, x - 2, y + 12, (232, 228, 214), 1)
        return
    if kind == "knuckles":
        band = (158, 160, 172)
        if d == "r":
            c.ell(35, 65 + bob, 4.5, 3.5, band, 0.5)
            c.rect(32, 62 + bob, 7, 2, tone(band, 0.3))
        else:
            for x in (16, 48):
                c.ell(x, 64 + bob, 5, 3.5, band, 0.5)
                c.rect(x - 4, 61 + bob, 8, 2, tone(band, 0.3))
        return
    if d == "r":
        hx, hy = 35, 64 + bob
        if kind == "staff":
            c.line(hx - 2, 86, hx + 6, 22, WOOD, 3)
            c.ell(hx + 7, 19, 5, 5, (110, 220, 232), 0.6)
        elif kind == "axe":
            c.line(hx, hy, hx + 16, hy - 24, WOOD, 3)
            c.poly([(hx + 11, hy - 28), (hx + 24, hy - 26), (hx + 22, hy - 14), (hx + 14, hy - 18)], STEEL)
        else:
            n = 14 if kind == "dagger" else (30 if kind == "greatsword" else 23)
            c.line(hx, hy, hx + n * 0.75, hy - n, STEEL, 5 if kind == "greatsword" else 3)
            c.line(hx - 3, hy - 4, hx + 4, hy + 1, GOLD, 3)
        return
    x = 49 if d == "d" else 15
    hy = 63 + bob
    if kind == "staff":
        c.line(x, 86, x, 22, WOOD, 3)
        c.ell(x, 18, 5, 5, (110, 220, 232), 0.6)
    elif kind == "axe":
        c.line(x, hy + 4, x, hy - 28, WOOD, 3)
        c.poly([(x, hy - 30), (x + 11, hy - 27), (x + 11, hy - 15), (x, hy - 18)], STEEL)
    else:
        n = 14 if kind == "dagger" else (36 if kind == "greatsword" else 27)
        c.line(x, hy - 3, x, hy - n, STEEL, 5 if kind == "greatsword" else 3)
        c.rect(x - 5, hy - 4, 11, 3, GOLD)
        c.rect(x - 1, hy - 1, 3, 6, WOOD)


def humanoid(P, d, f):
    """One frame of a two-legged character. d: d/u/l/r, f: 0 stand, 1/2 steps."""
    if d == "l":
        return humanoid(P, "r", f).mirror()
    c = Canvas(64, 96)
    kind = P.get("kind", "human")
    skin, hair, tunic = P["skin"], P.get("hair", DARK), P["tunic"]
    legs, boots = P.get("legs", (70, 62, 54)), P.get("boots", (54, 40, 30))
    bob = 1 if f else 0
    side = d == "r"
    hunch = 5 if kind == "ghoul" else 0
    hy = 25 + bob + hunch

    c.ell(32, 89, 15, 4, (0, 0, 0, 80))
    if d == "u":
        weapon(c, P.get("weapon", "none"), d, bob)

    # legs
    lift_l, lift_r = (4 if f == 1 else 0), (4 if f == 2 else 0)
    lx, rx = (28, 31) if side else (24, 34)
    for x, lift, front in ((lx, lift_l, False), (rx, lift_r, True)):
        col = tone(legs, 0.0 if front else -0.15)
        sx = x + (3 if side and lift else 0)
        c.rect(sx, 64, 7, 22 - lift, col, 0.4)
        c.rect(sx - 1, 82 - lift, 9 if not side else 10, 5, boots)
    if P.get("robe"):
        c.poly([(21, 56 + bob), (43, 56 + bob), (48, 86), (16, 86)] if not side else [(24, 56 + bob), (40, 56 + bob), (43, 86), (21, 86)], tone(tunic, -0.06))
        c.rect(16 if not side else 21, 83, 32 if not side else 22, 3, tone(tunic, -0.3))

    # body
    half = 9 if side else 13
    c.ell(32, 45 + bob + hunch, half, 8, tunic, 0.5)
    c.rect(32 - half, 45 + bob + hunch, half * 2, 21 - hunch, tunic, 0.4)
    c.rect(32 - half, 60 + bob, half * 2, 3, P.get("belt", tone(tunic, -0.4)))
    if kind == "skeleton":
        for i in range(4):
            c.rect(32 - half + 2, 44 + bob + i * 4, half * 2 - 4, 2, skin)
        c.rect(31, 42 + bob, 2, 18, skin)
    if P.get("plate"):
        c.ell(32, 49 + bob, half - 2, 7, tone(P["plate"], 0.1), 0.6)
    reach = 6 if kind == "ghoul" else 0
    sleeve = skin if kind in ("skeleton", "ghoul") else tunic
    if side:
        c.ell(32, 53 + bob + hunch, 5, 11 + reach / 2, tone(sleeve, -0.12), 0.4)
        c.ell(33, 64 + bob + hunch + reach / 2, 4, 4, skin)
    else:
        for x in (16, 48):
            c.ell(x, 52 + bob + hunch, 5, 11 + reach / 2, sleeve, 0.5)
            c.ell(x, 63 + bob + hunch + reach / 2, 4, 4, skin, 0.3)
        if P.get("pauldrons"):
            c.ell(15, 43 + bob, 7, 5, P["pauldrons"], 0.6)
            c.ell(49, 43 + bob, 7, 5, P["pauldrons"], 0.6)
    if P.get("shield") and d == "d":
        c.ell(14, 58 + bob, 9, 11, P["shield"], 0.6)
        c.ell(14, 58 + bob, 3, 3, STEEL)
    if P.get("cape") and d == "u":
        c.poly([(20, 42 + bob), (44, 42 + bob), (47, 80), (17, 80)], P["cape"])

    # head
    c.ell(32, hy, 12, 13, skin, 0.4)
    eye = P.get("eye", DARK)
    hat = P.get("hat", "none")
    bald = kind in ("skeleton",) or P.get("bald")
    if d == "d":
        if not bald:
            c.ell(32, hy - 5, 13, 10, hair, 0.4, ymax=hy - 4)
            c.rect(19, hy - 4, 3, 7, hair)
            c.rect(42, hy - 4, 3, 7, hair)
        if kind == "skeleton":
            c.rect(25, hy - 2, 5, 6, DARK)
            c.rect(34, hy - 2, 5, 6, DARK)
            c.rect(31, hy + 5, 2, 3, DARK)
            for x in range(26, 39, 3):
                c.rect(x, hy + 10, 1, 3, DARK)
            if P.get("glow"):
                c.rect(26, hy, 3, 3, P["glow"])
                c.rect(35, hy, 3, 3, P["glow"])
        else:
            c.rect(26, hy, 3, 4, eye)
            c.rect(35, hy, 3, 4, eye)
            if P.get("beard"):
                c.ell(32, hy + 9, 9, 6, P["beard"], 0.4, ymin=hy + 5)
    elif d == "u":
        if not bald:
            c.ell(32, hy - 1, 13, 13, hair, 0.4)
    else:
        if not bald:
            c.ell(29, hy - 2, 13, 13, hair, 0.4)
            c.ell(37, hy + 3, 8, 9, skin, 0.3)
        if kind == "skeleton":
            c.rect(36, hy - 2, 5, 6, DARK)
            if P.get("glow"):
                c.rect(37, hy, 3, 3, P["glow"])
        else:
            c.rect(38, hy, 3, 4, eye)
            if P.get("beard"):
                c.ell(38, hy + 9, 7, 5, P["beard"], 0.4, ymin=hy + 5)
    if P.get("ears") and hat not in ("hood", "helm"):
        if d == "d":
            c.poly([(20, hy + 1), (14, hy - 7), (22, hy - 4)], skin)
            c.poly([(44, hy + 1), (50, hy - 7), (42, hy - 4)], skin)
        elif d == "r":
            c.poly([(28, hy + 1), (23, hy - 8), (31, hy - 3)], skin)
    if P.get("tusks") and d != "u":
        for tx in ((28, 35) if d == "d" else (41,)):
            c.rect(tx, hy + 6, 2, 4, (244, 240, 224))
    hc = P.get("hat_color", STEEL)
    if hat == "helm":
        c.ell(32, hy - 4, 13, 12, hc, 0.6, ymax=hy - 2)
        if d == "d":
            c.rect(31, hy - 2, 2, 8, tone(hc, -0.2))
        if P.get("horns"):
            c.poly([(20, hy - 8), (13, hy - 20), (24, hy - 12)], (226, 220, 196))
            c.poly([(44, hy - 8), (51, hy - 20), (40, hy - 12)], (226, 220, 196))
    elif hat == "cap":
        c.ell(32, hy - 7, 13, 8, hc, 0.5, ymax=hy - 5)
        if d != "u":
            c.rect(30 if side else 20, hy - 5, 17 if side else 24, 2, tone(hc, -0.25))
    elif hat == "hood":
        if d == "u":
            c.ell(32, hy - 1, 14, 14, hc, 0.5)
        else:
            fx = 36 if side else 32
            c.ell(32, hy - 2, 14, 14, hc, 0.5)
            c.ell(fx, hy + 3, 8 if not side else 7, 8, skin, 0.3)
            if side:
                c.rect(38, hy + 1, 3, 4, eye)
            else:
                c.rect(27, hy + 1, 3, 4, eye)
                c.rect(34, hy + 1, 3, 4, eye)
    elif hat == "wizard":
        c.poly([(21, hy - 8), (43, hy - 8), (36, hy - 30), (33, hy - 31)], hc)
        c.ell(32, hy - 8, 17, 4, tone(hc, -0.15), 0.5)
        c.rect(24, hy - 13, 17, 3, GOLD)

    if d != "u":
        weapon(c, P.get("weapon", "none"), d, bob)
    return c.outline()


def wolf(P, d, f):
    if d == "l":
        return wolf(P, "r", f).mirror()
    c = Canvas(64, 96)
    fur, belly = P["fur"], tone(P["fur"], 0.3)
    a, b = (4 if f == 1 else 0), (4 if f == 2 else 0)
    c.ell(32, 89, 18 if d == "r" else 12, 4, (0, 0, 0, 80))
    if d == "r":
        c.poly([(12, 62), (4, 50), (9, 49), (17, 60)], fur)
        for x, lift in ((16, a), (22, b), (38, b), (44, a)):
            c.rect(x, 70, 5, 17 - lift, tone(fur, -0.15))
        c.ell(30, 66, 19, 10, fur, 0.6)
        c.ell(30, 71, 14, 5, belly, 0.0, ymin=70)
        c.ell(49, 57, 9, 8, fur, 0.6)
        c.poly([(54, 56), (63, 59), (62, 63), (53, 64)], tone(fur, 0.12))
        c.rect(61, 58, 2, 2, DARK)
        c.poly([(43, 52), (45, 42), (50, 50)], fur)
        c.poly([(50, 51), (53, 42), (56, 51)], tone(fur, -0.12))
        c.rect(51, 55, 2, 3, P["eye"])
        if P.get("tusk"):
            c.poly([(57, 62), (61, 55), (60, 63)], (240, 236, 220))
    else:
        up = d == "u"
        for x, lift in ((21, a), (38, b)):
            c.rect(x, 70, 5, 17 - lift, tone(fur, -0.15))
        if up:
            c.poly([(29, 76), (32, 90), (35, 76)], fur)
        c.ell(32, 64, 12, 17, fur, 0.6)
        hy = 50 if up else 74
        c.ell(32, hy, 10, 9, fur, 0.6)
        c.poly([(23, hy - 4), (22, hy - 15), (29, hy - 7)], fur)
        c.poly([(41, hy - 4), (42, hy - 15), (35, hy - 7)], fur)
        if not up:
            c.ell(32, hy + 5, 5, 4, belly)
            c.rect(31, hy + 5, 2, 2, DARK)
            c.rect(27, hy - 2, 3, 3, P["eye"])
            c.rect(34, hy - 2, 3, 3, P["eye"])
    return c.outline()


SKIN = (232, 198, 160)
BONE = (228, 224, 204)
LOOKS = {
    # player classes
    "wanderer": {"skin": SKIN, "hair": (96, 62, 34), "tunic": (62, 122, 204), "legs": (72, 66, 86), "weapon": "sword"},
    "warrior": {"skin": SKIN, "hair": (60, 40, 30), "tunic": (176, 62, 48), "plate": STEEL, "pauldrons": STEEL,
                "hat": "helm", "weapon": "sword", "shield": (150, 96, 52)},
    "mage": {"skin": (240, 210, 178), "hair": (220, 220, 230), "tunic": (92, 78, 200), "robe": True,
             "hat": "wizard", "hat_color": (70, 58, 168), "weapon": "staff", "beard": (220, 220, 230)},
    "rogue": {"skin": (214, 176, 140), "hair": (40, 34, 30), "tunic": (60, 132, 88), "legs": (48, 52, 50),
              "hat": "hood", "hat_color": (44, 96, 66), "weapon": "dagger"},
    "cleric": {"skin": SKIN, "hair": (150, 104, 60), "tunic": (226, 218, 190), "robe": True, "belt": GOLD,
               "weapon": "sword", "shield": (196, 170, 96)},
    "paladin": {"skin": (224, 186, 150), "hair": (190, 160, 90), "tunic": (206, 176, 76), "plate": (226, 214, 160),
                "pauldrons": (226, 214, 160), "hat": "helm", "hat_color": (226, 214, 160), "weapon": "sword",
                "shield": (120, 60, 60), "cape": (150, 44, 48)},
    "hunter": {"skin": (220, 180, 140), "hair": (120, 70, 36), "tunic": (104, 138, 62), "legs": (86, 70, 50),
               "hat": "cap", "hat_color": (72, 100, 44), "weapon": "bow", "cape": (72, 100, 44)},
    "gladiator": {"skin": (206, 158, 116), "hair": (40, 30, 26), "tunic": (140, 62, 44), "legs": (206, 158, 116),
                  "boots": (112, 76, 40), "belt": (196, 152, 62), "pauldrons": (196, 152, 62), "hat": "helm",
                  "hat_color": (196, 152, 62), "weapon": "knuckles"},
    # town folk
    "merchant": {"skin": SKIN, "hair": (130, 80, 40), "tunic": (214, 172, 56), "robe": True, "hat": "cap",
                 "hat_color": (150, 40, 44), "beard": (130, 80, 40)},
    "banker": {"skin": (240, 206, 176), "hair": (60, 60, 70), "tunic": (118, 78, 176), "robe": True, "belt": GOLD},
    "warden": {"skin": (204, 160, 122), "hair": (50, 40, 32), "tunic": (46, 106, 78), "hat": "hood",
               "hat_color": (38, 84, 62), "cape": (38, 84, 62), "weapon": "sword"},
    "castaway_elder": {"skin": (214, 172, 136), "hair": (200, 200, 196), "tunic": (138, 120, 88), "robe": True,
                       "beard": (210, 210, 204), "weapon": "staff"},
    "marshal": {"skin": (220, 182, 146), "hair": (70, 54, 40), "tunic": (52, 84, 150), "plate": (190, 196, 210),
                "pauldrons": (190, 196, 210), "hat": "helm", "hat_color": (190, 196, 210), "cape": (40, 60, 120),
                "weapon": "sword", "shield": (52, 84, 150)},
    "concord_guard": {"skin": (226, 190, 150), "hair": (60, 46, 34), "tunic": (52, 82, 160), "plate": (200, 206, 220),
                      "pauldrons": (200, 206, 220), "hat": "helm", "hat_color": (200, 206, 220), "cape": (40, 60, 140),
                      "weapon": "greatsword"},
    "concord_patrol": {"skin": (220, 182, 146), "hair": (90, 64, 40), "tunic": (66, 96, 170), "hat": "helm",
                       "hat_color": (170, 176, 190), "weapon": "sword", "shield": (60, 90, 160)},
    "ember_raider": {"skin": (200, 150, 116), "hair": (30, 24, 20), "tunic": (150, 44, 34), "hat": "hood",
                     "hat_color": (40, 24, 20), "cape": (60, 20, 16), "weapon": "axe", "eye": (250, 140, 40)},
    "free_speaker": {"skin": (210, 176, 140), "hair": (150, 150, 160), "tunic": (120, 120, 132), "cape": (90, 90, 100),
                     "hat": "hood", "hat_color": (100, 100, 112), "weapon": "staff"},
    "pardoner": {"skin": (236, 206, 170), "hair": (230, 220, 180), "tunic": (236, 226, 170), "robe": True,
                 "belt": GOLD, "beard": (230, 220, 180)},
    "priest": {"skin": (232, 200, 166), "hair": (200, 196, 190), "tunic": (244, 238, 214), "robe": True,
               "belt": GOLD, "hat": "hood", "hat_color": (230, 220, 190), "weapon": "staff"},
    "healer": {"skin": (236, 206, 170), "hair": (180, 150, 110), "tunic": (232, 226, 200), "robe": True,
               "hat": "hood", "hat_color": (210, 200, 170), "belt": (170, 60, 60)},
    "harbour_master": {"skin": (206, 160, 122), "hair": (90, 90, 96), "tunic": (40, 70, 120), "hat": "cap",
                       "hat_color": (30, 44, 80), "beard": (150, 150, 156), "belt": (200, 170, 90)},
    "smith": {"skin": (198, 150, 116), "bald": True, "tunic": (92, 82, 74), "belt": (58, 40, 28),
              "beard": (40, 34, 30), "weapon": "axe"},
    # creatures
    "bandit": {"skin": (210, 168, 132), "hair": (50, 36, 28), "tunic": (150, 78, 52), "hat": "hood",
               "hat_color": (84, 44, 36), "weapon": "dagger", "eye": (30, 20, 20)},
    "bandit_archer": {"skin": (206, 164, 128), "hair": (70, 50, 34), "tunic": (136, 106, 62), "hat": "cap",
                      "hat_color": (92, 60, 40), "weapon": "bow", "eye": (30, 20, 20)},
    "hedge_mage": {"skin": (226, 200, 176), "hair": (40, 30, 44), "tunic": (104, 58, 136), "robe": True,
                   "hat": "hood", "hat_color": (72, 38, 96), "weapon": "staff", "eye": (150, 230, 120)},
    "wraith": {"skin": (176, 212, 226), "bald": True, "tunic": (58, 96, 116), "robe": True, "hat": "hood",
               "hat_color": (40, 68, 88), "eye": (120, 250, 255), "boots": (58, 96, 116), "legs": (58, 96, 116)},
    "skeleton": {"kind": "skeleton", "skin": BONE, "tunic": (52, 48, 60), "legs": BONE, "boots": (200, 196, 176),
                 "weapon": "sword"},
    "ghoul": {"kind": "ghoul", "skin": (128, 158, 120), "bald": True, "tunic": (92, 80, 66), "legs": (74, 66, 56),
              "boots": (128, 158, 120), "eye": (236, 214, 70)},
    "highwayman": {"skin": (214, 170, 132), "hair": (40, 30, 24), "tunic": (122, 52, 40), "hat": "hood",
                   "hat_color": (70, 30, 26), "cape": (70, 30, 26), "weapon": "sword", "eye": (30, 20, 20)},
    "smuggler": {"skin": (198, 158, 122), "hair": (60, 46, 34), "tunic": (86, 74, 58), "hat": "cap",
                 "hat_color": (50, 44, 40), "weapon": "dagger", "belt": (140, 100, 50), "eye": (30, 20, 20)},
    "barrow_wight": {"skin": (190, 214, 226), "bald": True, "tunic": (70, 92, 110), "robe": True, "hat": "hood",
                     "hat_color": (52, 70, 88), "eye": (200, 240, 255), "boots": (70, 92, 110), "legs": (70, 92, 110)},
    "bone_guard": {"kind": "skeleton", "skin": BONE, "tunic": (60, 56, 64), "legs": BONE, "boots": (190, 186, 166),
                   "plate": (120, 116, 104), "hat": "helm", "hat_color": (120, 116, 104), "weapon": "axe",
                   "shield": (90, 84, 74)},
    "catacomb_warden": {"kind": "skeleton", "skin": BONE, "tunic": (50, 44, 40), "legs": (70, 64, 58),
                        "boots": (50, 44, 40), "plate": (100, 92, 80), "pauldrons": (100, 92, 80), "hat": "helm",
                        "hat_color": (100, 92, 80), "glow": (120, 230, 140), "cape": (60, 70, 50), "weapon": "greatsword"},
    "thornback": {"skin": (86, 110, 58), "bald": True, "tunic": (70, 56, 36), "legs": (70, 56, 36),
                  "boots": (60, 46, 30), "eye": (220, 230, 90), "pauldrons": (60, 90, 40)},
    "rock_golem": {"skin": (138, 132, 120), "bald": True, "tunic": (120, 114, 104), "legs": (120, 114, 104),
                   "boots": (100, 96, 88), "plate": (150, 144, 132), "pauldrons": (150, 144, 132), "eye": (240, 170, 60)},
    "snow_troll": {"skin": (138, 156, 170), "bald": True, "tunic": (110, 120, 128), "legs": (110, 120, 128),
                   "boots": (90, 100, 108), "eye": (240, 220, 120), "pauldrons": (200, 210, 220), "weapon": "axe"},
    "frost_giant": {"skin": (170, 200, 222), "hair": (230, 240, 250), "beard": (230, 240, 250), "tunic": (70, 100, 130),
                    "plate": (150, 180, 200), "pauldrons": (150, 180, 200), "hat": "helm", "hat_color": (150, 180, 200),
                    "weapon": "greatsword", "eye": (120, 200, 255)},
    "winter_shaman": {"skin": (220, 200, 180), "hair": (240, 240, 245), "tunic": (220, 230, 240), "robe": True,
                      "hat": "hood", "hat_color": (180, 200, 220), "weapon": "staff", "beard": (240, 240, 245)},
    "ice_golem": {"skin": (176, 216, 240), "bald": True, "tunic": (150, 196, 226), "legs": (150, 196, 226),
                  "boots": (130, 176, 206), "plate": (200, 230, 250), "pauldrons": (200, 230, 250), "eye": (60, 140, 255)},
    "rime_skeleton": {"kind": "skeleton", "skin": (214, 228, 238), "tunic": (70, 90, 110), "legs": (214, 228, 238),
                      "boots": (180, 200, 214), "weapon": "sword", "glow": (120, 200, 255)},
    "banshee": {"skin": (226, 234, 240), "hair": (240, 244, 248), "tunic": (190, 204, 216), "robe": True, "hat": "hood",
                "hat_color": (170, 186, 200), "eye": (255, 255, 255), "boots": (190, 204, 216), "legs": (190, 204, 216)},
    "deserter": {"skin": (210, 168, 130), "hair": (60, 46, 34), "tunic": (110, 100, 86), "plate": (140, 136, 126),
                 "hat": "helm", "hat_color": (120, 116, 106), "weapon": "sword", "eye": (30, 20, 20)},
    "tomb_mummy": {"skin": (212, 196, 150), "bald": True, "tunic": (200, 184, 140), "legs": (200, 184, 140),
                   "boots": (180, 164, 120), "eye": (120, 230, 120)},
    "fire_imp": {"skin": (220, 70, 40), "bald": True, "tunic": (150, 40, 30), "legs": (150, 40, 30),
                 "boots": (100, 30, 20), "eye": (255, 230, 80), "horns": True, "weapon": "staff"},
    "magma_golem": {"skin": (150, 56, 30), "bald": True, "tunic": (90, 40, 30), "legs": (90, 40, 30),
                    "boots": (70, 30, 24), "plate": (60, 50, 50), "pauldrons": (60, 50, 50), "eye": (255, 200, 60)},
    "ash_giant": {"skin": (120, 116, 112), "hair": (40, 36, 36), "beard": (40, 36, 36), "tunic": (70, 60, 56),
                  "plate": (90, 86, 84), "pauldrons": (90, 86, 84), "weapon": "greatsword", "eye": (255, 140, 40)},
    "flame_wraith": {"skin": (250, 180, 80), "bald": True, "tunic": (220, 110, 40), "robe": True, "hat": "hood",
                     "hat_color": (180, 70, 30), "eye": (255, 255, 200), "boots": (220, 110, 40), "legs": (220, 110, 40)},
    "infernal": {"skin": (110, 30, 30), "bald": True, "tunic": (60, 20, 20), "legs": (60, 20, 20), "boots": (40, 14, 14),
                 "plate": (40, 30, 30), "pauldrons": (40, 30, 30), "eye": (255, 120, 40), "horns": True, "weapon": "axe"},
    "cutthroat": {"skin": (206, 160, 122), "hair": (30, 24, 20), "tunic": (130, 40, 50), "hat": "cap",
                  "hat_color": (40, 30, 30), "weapon": "dagger", "belt": (200, 160, 70), "eye": (30, 20, 20)},
    "powder_gunner": {"skin": (196, 150, 116), "hair": (50, 40, 30), "tunic": (70, 60, 60), "hat": "cap",
                      "hat_color": (30, 26, 26), "weapon": "bow", "belt": (140, 100, 50), "beard": (50, 40, 30)},
    "siren": {"skin": (150, 210, 210), "hair": (40, 110, 120), "tunic": (60, 150, 160), "robe": True,
              "eye": (255, 255, 255), "boots": (60, 150, 160)},
    "corsair_captain": {"skin": (210, 166, 128), "hair": (30, 24, 20), "tunic": (90, 20, 40), "hat": "wizard",
                        "hat_color": (30, 20, 24), "cape": (120, 20, 40), "weapon": "sword", "beard": (30, 24, 20)},
    "drowned_one": {"kind": "ghoul", "skin": (90, 130, 140), "bald": True, "tunic": (50, 80, 90), "legs": (50, 80, 90),
                    "boots": (90, 130, 140), "eye": (180, 255, 255)},
    "concord_soldier": {"skin": (222, 184, 148), "hair": (80, 60, 40), "tunic": (56, 86, 170), "plate": (180, 186, 200),
                        "hat": "helm", "hat_color": (180, 186, 200), "weapon": "sword", "shield": (60, 90, 160)},
    "ember_soldier": {"skin": (200, 150, 116), "hair": (30, 24, 20), "tunic": (150, 40, 30), "plate": (70, 50, 46),
                      "hat": "helm", "hat_color": (70, 50, 46), "horns": True, "weapon": "axe", "shield": (110, 30, 24)},
    "host_guard": {"skin": (200, 150, 116), "hair": (30, 24, 20), "tunic": (120, 24, 20), "plate": (60, 44, 40),
                   "pauldrons": (60, 44, 40), "hat": "helm", "hat_color": (60, 44, 40), "horns": True,
                   "cape": (90, 16, 14), "weapon": "greatsword"},
    "north_smith": {"skin": (214, 176, 140), "hair": (60, 50, 44), "tunic": (90, 96, 110), "belt": (58, 40, 28),
                    "beard": (60, 50, 44), "weapon": "axe", "hat": "cap", "hat_color": (120, 70, 60)},
    "bone_knight": {"kind": "skeleton", "skin": BONE, "tunic": (46, 38, 62), "legs": (60, 56, 76),
                    "boots": (40, 36, 52), "plate": (84, 78, 110), "pauldrons": (84, 78, 110), "hat": "helm",
                    "hat_color": (84, 78, 110), "horns": True, "glow": (236, 60, 52), "cape": (120, 30, 40),
                    "weapon": "greatsword"},
}
WOLVES = {
    "wolf": {"fur": (132, 136, 148), "eye": (240, 214, 80)},
    "boar": {"fur": (124, 88, 60), "eye": (30, 22, 22), "tusk": True},
}
## Larger wolves, drawn as a wolf and grown by "size".
BIG_BEASTS = {
    "greymane": {"fur": (176, 178, 186), "eye": (250, 120, 60), "size": 1.2},
    "brown_bear": {"fur": (110, 74, 44), "eye": (30, 20, 16), "size": 1.3},
    "mountain_goat": {"fur": (216, 212, 200), "eye": (40, 30, 20), "tusk": True, "size": 1.0},
    "grey_wolf": {"fur": (112, 116, 128), "eye": (240, 200, 80), "size": 1.05},
    "lynx": {"fur": (184, 154, 106), "eye": (120, 200, 90), "size": 0.95},
    "frost_wolf": {"fur": (200, 212, 224), "eye": (120, 200, 255), "size": 1.05},
    "snow_warg": {"fur": (232, 236, 240), "eye": (255, 120, 80), "size": 1.2},
    "rime_hound": {"fur": (150, 200, 232), "eye": (255, 255, 255), "size": 1.15},
    "polar_bear": {"fur": (238, 238, 232), "eye": (30, 30, 30), "size": 1.4},
    "snow_leopard": {"fur": (226, 224, 214), "eye": (120, 200, 90), "size": 1.0},
    "war_hound": {"fur": (106, 90, 74), "eye": (240, 200, 80), "size": 1.05},
    "cinder_hound": {"fur": (130, 56, 40), "eye": (255, 200, 60), "size": 1.1},
    "dune_stalker": {"fur": (208, 170, 100), "eye": (120, 200, 90), "size": 1.05},
    "dune_rhino": {"fur": (154, 140, 124), "eye": (30, 20, 16), "tusk": True, "size": 1.4},
}
DRAKES = {
    "ice_wyvern": {"body": (150, 200, 236), "wing": (110, 160, 210), "eye": (255, 255, 255), "size": 1.15},
    "drake": {"body": (196, 76, 44), "wing": (150, 50, 30), "eye": (255, 230, 80), "size": 1.15},
    "elder_drake": {"body": (160, 44, 26), "wing": (110, 30, 20), "eye": (255, 200, 60), "size": 1.35},
    "ashen_dragon": {"body": (90, 76, 76), "wing": (60, 50, 50), "eye": (255, 120, 40), "size": 1.6},
    "rime_wyrm": {"body": (110, 170, 226), "wing": (70, 120, 190), "eye": (255, 230, 120), "size": 1.5},
}
BLOBS = {
    "bog_slime": {"body": (90, 122, 58), "eye": (230, 240, 120), "slime": True},
    "bull_toad": {"body": (104, 122, 58), "eye": (240, 190, 50), "slime": False},
    "frost_slime": {"body": (168, 214, 240), "eye": (60, 120, 220), "slime": True},
    "walrus": {"body": (132, 104, 84), "eye": (30, 20, 16), "slime": False},
}
WISPS = {
    "marsh_wisp": {"core": (220, 255, 210), "glow": (140, 230, 150)},
    "frost_wisp": {"core": (230, 244, 255), "glow": (140, 190, 255)},
}
SNAKES = {
    "adder": {"body": (96, 118, 60), "mark": (54, 64, 34), "eye": (240, 200, 60)},
    "sand_cobra": {"body": (200, 160, 96), "mark": (120, 80, 40), "eye": (40, 30, 20)},
    "basilisk": {"body": (100, 140, 74), "mark": (200, 180, 60), "eye": (255, 220, 40)},
    "sea_serpent": {"body": (58, 122, 138), "mark": (140, 200, 210), "eye": (255, 255, 200), "size": 1.3},
    "leviathan": {"body": (36, 72, 104), "mark": (120, 180, 210), "eye": (255, 240, 120), "size": 1.8},
    "salamander": {"body": (210, 96, 42), "mark": (250, 200, 60), "eye": (40, 20, 10)},
    "marsh_viper": {"body": (66, 96, 60), "mark": (170, 150, 60), "eye": (250, 120, 60)},
}
SPIDERS = {
    "spider": {"body": (62, 54, 70), "mark": (200, 60, 60), "eye": (240, 60, 60)},
    "beetle": {"body": (60, 74, 42), "mark": (120, 150, 70), "eye": (230, 220, 120), "leg": 0.55, "size": 0.8},
    "cellar_spider": {"body": (140, 126, 106), "mark": (90, 70, 50), "eye": (40, 30, 20), "leg": 1.15, "size": 0.75},
    "web_lurker": {"body": (74, 58, 92), "mark": (190, 170, 220), "eye": (250, 220, 90), "leg": 1.1},
    "broodmother": {"body": (46, 34, 52), "mark": (220, 50, 70), "eye": (255, 90, 60), "size": 1.25},
    "hermit_crab": {"body": (170, 96, 58), "mark": (226, 200, 150), "eye": (30, 20, 20), "leg": 0.8, "size": 0.9},
    "carapace_beetle": {"body": (106, 90, 42), "mark": (180, 150, 70), "eye": (230, 220, 120), "leg": 0.6, "size": 1.0},
    "giant_scorpion": {"body": (138, 90, 42), "mark": (200, 150, 80), "eye": (30, 20, 10), "leg": 0.9, "size": 1.1},
    "reef_crab": {"body": (208, 106, 74), "mark": (240, 200, 160), "eye": (30, 20, 20), "leg": 0.8, "size": 1.0},
    "rime_crawler": {"body": (140, 176, 196), "mark": (220, 240, 250), "eye": (60, 140, 255), "leg": 1.15},
    "cave_weaver": {"body": (128, 120, 106), "mark": (200, 190, 170), "eye": (240, 80, 60), "leg": 1.2},
    "shore_crab": {"body": (196, 84, 56), "mark": (236, 150, 110), "eye": (30, 20, 20), "leg": 0.75, "size": 0.7},
}
SMALL_BEASTS = {
    "rat": {"fur": (122, 106, 92), "eye": (210, 60, 60), "size": 0.55},
    "giant_rat": {"fur": (94, 80, 72), "eye": (230, 70, 60), "size": 0.75},
    "rat_matron": {"fur": (74, 62, 56), "eye": (255, 80, 60), "size": 1.0},
    "bone_rat": {"fur": (214, 206, 186), "eye": (120, 230, 140), "size": 0.65},
}


def spider(P, d, f):
    """An eight-legged creature seen from above; d turns the head."""
    if d == "l":
        return spider(P, "r", f).mirror()
    c = Canvas(64, 96)
    body = P["body"]
    c.ell(32, 86, 20, 5, (0, 0, 0, 80))
    hx, hy = {"d": (0, 13), "u": (0, -13), "r": (14, 0)}[d]
    cx, cy = 32 - hx // 3, 68 - hy // 3
    wig = (2 if f == 1 else -2 if f == 2 else 0)
    leg = P.get("leg", 1.0)
    for i, ang in enumerate((-0.9, -0.35, 0.35, 0.9)):
        for side in (-1, 1):
            a = ang + (wig * 0.06 * (1 if i % 2 else -1))
            if d == "r":
                kx, ky = cx + math.sin(a) * 6 * leg, cy + side * 12 * leg
                fx, fy = cx + math.sin(a) * 16 * leg, cy + side * 21 * leg
            else:
                kx, ky = cx + side * 13 * leg, cy + (math.sin(a) * 6 - 3) * leg
                fx, fy = cx + side * 22 * leg, cy + (math.sin(a) * 15 + 5) * leg
            c.line(cx, cy, kx, ky, tone(body, -0.1), 2)
            c.line(kx, ky, fx, fy, tone(body, -0.1), 2)
    c.ell(cx, cy, 12, 11, body, 0.6)
    c.ell(cx, cy, 4, 4, P["mark"])
    c.ell(cx + hx, cy + hy, 7, 6, tone(body, 0.12), 0.6)
    if d != "u":
        ex, ey = cx + hx + (4 if d == "r" else 0), cy + hy + (3 if d == "d" else 0)
        c.rect(ex - 3, ey - 1, 2, 2, P["eye"])
        c.rect(ex + 1, ey - 1, 2, 2, P["eye"])
    return c.outline()



def snake(P, d, f):
    """A snake coiled in an S, its head toward d; f sways the body."""
    if d == "l":
        return snake(P, "r", f).mirror()
    c = Canvas(64, 96)
    body, mark = P["body"], P["mark"]
    c.ell(32, 88, 18, 4, (0, 0, 0, 70))
    sway = (2 if f == 1 else -2 if f == 2 else 0)
    pts = []
    for i in range(14):
        t = i / 13.0
        if d == "r":
            x = 12 + t * 40
            y = 80 + math.sin(t * 2 * math.pi + sway * 0.3) * 6
        else:
            x = 32 + math.sin(t * 2 * math.pi + sway * 0.3) * 9
            y = 66 + (t * 20 if d == "d" else (1 - t) * 20)
        pts.append((x, y))
    for i, (x, y) in enumerate(pts):
        r = 3 + 3 * (i / 13.0)
        c.ell(int(x), int(y), int(r) + 1, int(r), body, 0.5)
        if i % 3 == 1:
            c.ell(int(x), int(y) - 1, 2, 1, mark)
    hx, hy = pts[-1]
    hx, hy = int(hx), int(hy) - 4
    c.ell(hx, hy, 6, 5, tone(body, 0.1), 0.5)
    if d == "u":
        return c.outline()
    c.rect(hx - 3 if d == "d" else hx + 1, hy - 2, 2, 2, P["eye"])
    if d == "d":
        c.rect(hx + 1, hy - 2, 2, 2, P["eye"])
    c.line(hx + (4 if d == "r" else 0), hy + 3, hx + (8 if d == "r" else 0), hy + (3 if d == "r" else 8), (200, 40, 50))
    return c.outline()


def blob(P, d, f):
    """A slime or a squat toad: a round body that squashes as it moves."""
    c = Canvas(64, 96)
    body = P["body"]
    squash_y = (3 if f == 1 else -2 if f == 2 else 0)
    c.ell(32, 88, 20, 4, (0, 0, 0, 80))
    c.ell(32, 74 + squash_y // 2, 20 + squash_y, 15 - squash_y, body, 0.6)
    c.ell(26, 68, 6, 4, tone(body, 0.35))
    if not P.get("slime"):
        for x in (18, 46):
            c.ell(x, 84, 6, 3, tone(body, -0.2))
    if d != "u":
        ex = {"d": 0, "r": 8, "l": -8}[d]
        c.ell(25 + ex, 64 + squash_y // 2, 4, 4, (250, 250, 240))
        c.ell(39 + ex, 64 + squash_y // 2, 4, 4, (250, 250, 240))
        c.rect(24 + ex, 63 + squash_y // 2, 2, 3, P["eye"] if P.get("slime") else DARK)
        c.rect(38 + ex, 63 + squash_y // 2, 2, 3, P["eye"] if P.get("slime") else DARK)
    return c.outline()


def wisp(P, d, f):
    """A floating ball of light with a soft halo; it bobs."""
    c = Canvas(64, 96)
    bob = (-3 if f == 1 else 3 if f == 2 else 0)
    c.ell(32, 88, 10, 3, (0, 0, 0, 50))
    g = P["glow"]
    for r, a in ((16, 60), (12, 110), (8, 190)):
        c.ell(32, 56 + bob, r, r, (g[0], g[1], g[2], a))
    c.ell(32, 56 + bob, 5, 5, P["core"])
    return c


def drake(P, d, f):
    """A winged drake: a wolf-like body with two wings that beat."""
    if d == "l":
        return drake(P, "r", f).mirror()
    body = wolf({"fur": P["body"], "eye": P["eye"]}, d, f)
    c = Canvas(64, 96)
    beat = (-6 if f == 1 else 4 if f == 2 else 0)
    w = P["wing"]
    if d in ("r", "l"):
        c.poly([(30, 62), (14, 34 + beat), (40, 46)], w)
        c.poly([(34, 62), (50, 30 + beat), (46, 50)], tone(w, -0.15))
    else:
        c.poly([(28, 60), (4, 40 + beat), (22, 70)], w)
        c.poly([(36, 60), (60, 40 + beat), (42, 70)], w)
    c.outline()
    return c.blit(body) if d != "u" else body.blit(c)


def shrink(c, k):
    """Shrinks a sprite toward the middle of its feet, for small creatures."""
    out = Canvas(c.w, c.h)
    for y in range(c.h):
        for x in range(c.w):
            sx = int(round(32 + (x - 32) / k))
            sy = int(round(90 - (90 - y) / k))
            if 0 <= sx < c.w and 0 <= sy < c.h:
                out.px[y][x] = c.px[sy][sx]
    return out


def squash(c, k):
    """Shrinks a sprite vertically toward its feet, for the shorter races."""
    out = Canvas(c.w, c.h)
    for y in range(c.h):
        sy = int(round(90 - (90 - y) / k))
        if 0 <= sy < c.h:
            out.px[y] = list(c.px[sy])
    return out


PLAYER_CLASSES = ("wanderer", "warrior", "mage", "rogue", "cleric", "paladin", "hunter", "gladiator")
RACE_LOOKS = {
    "human": {},
    "elf": {"skin": (244, 224, 200), "ears": True},
    "dwarf": {"skin": (214, 170, 130), "scale": 0.82, "beard_auto": True},
    "halfling": {"skin": (238, 204, 164), "scale": 0.82},
    "orc": {"skin": (124, 164, 98), "tusks": True},
}
WEAPON_KINDS = ("sword", "dagger", "staff", "axe", "bow", "knuckles")


def player_sprites(art):
    """Bodies without weapon or shield for every class and race, plus the
    weapon and shield overlays the game draws on top of them."""
    for cls in PLAYER_CLASSES:
        for race, look in RACE_LOOKS.items():
            P = dict(LOOKS[cls])
            P["weapon"] = "none"
            P.pop("shield", None)
            for key in ("skin", "ears", "tusks"):
                if key in look:
                    P[key] = look[key]
            if look.get("beard_auto") and "beard" not in P:
                P["beard"] = P.get("hair", DARK)
            for d in "durl":
                for f in range(3):
                    img = humanoid(P, d, f)
                    if "scale" in look:
                        img = squash(img, look["scale"])
                    art["actor_%s_%s_%s_%d" % (cls, race, d, f)] = img
    for tag, scale in (("n", None), ("s", 0.82)):
        for d in "durl":
            for f in range(3):
                bob = 1 if f else 0
                for kind in WEAPON_KINDS:
                    c = Canvas(64, 96)
                    weapon(c, kind, "r" if d == "l" else d, bob)
                    if d == "l":
                        c.mirror()
                    c.outline()
                    art["weapon_%s_%s_%s_%d" % (kind, tag, d, f)] = squash(c, scale) if scale else c
                if d in "du":
                    c = Canvas(64, 96)
                    x = 14 if d == "d" else 50
                    c.ell(x, 58 + bob, 9, 11, (150, 96, 52), 0.6)
                    c.ell(x, 58 + bob, 3, 3, STEEL)
                    c.outline()
                    art["shield_%s_%s_%d" % (tag, d, f)] = squash(c, scale) if scale else c


# --------------------------------------------------------------------- items

def icon_potion(col):
    c = Canvas(64, 64)
    c.ell(32, 41, 16, 16, (214, 232, 240), 0.3)
    c.ell(32, 43, 13, 12, col, 0.6, ymin=38)
    c.rect(27, 14, 10, 14, (214, 232, 240))
    c.rect(25, 9, 14, 7, (150, 104, 60))
    c.rect(24, 33, 3, 8, (255, 255, 255, 190))
    return c.outline()


def icon_sword(blade, guard=GOLD):
    c = Canvas(64, 64)
    c.line(22, 44, 50, 12, blade, 6)
    c.line(24, 42, 48, 14, tone(blade, 0.25), 2)
    c.line(14, 38, 28, 52, guard, 4)
    c.line(19, 47, 12, 54, WOOD, 4)
    c.ell(10, 56, 3, 3, guard)
    return c.outline()


def icon_staff(gem=(110, 220, 232)):
    c = Canvas(64, 64)
    c.line(12, 56, 44, 18, WOOD, 4)
    c.ell(48, 14, 8, 8, gem, 0.7)
    c.rect(44, 10, 3, 3, (240, 255, 255))
    return c.outline()


def icon_shield():
    c = Canvas(64, 64)
    c.ell(32, 32, 22, 25, (112, 76, 44))
    c.ell(32, 32, 18, 21, (160, 110, 62), 0.6)
    for x in (24, 32, 40):
        c.line(x, 14, x, 50, (126, 84, 46))
    c.ell(32, 32, 6, 6, STEEL, 0.6)
    return c.outline()


def icon_cap():
    c = Canvas(64, 64)
    leather = (146, 98, 58)
    c.ell(32, 38, 22, 20, leather, 0.6, ymax=40)
    c.rect(8, 40, 48, 6, tone(leather, -0.25))
    c.line(32, 20, 32, 40, tone(leather, -0.3))
    return c.outline()


def icon_armor(col, mail=False):
    c = Canvas(64, 64)
    c.poly([(14, 16), (26, 10), (38, 10), (50, 16), (56, 30), (46, 34), (46, 56), (18, 56), (18, 34), (8, 30)], col)
    c.ell(32, 12, 7, 6, (0, 0, 0, 0))
    for y in range(64):
        for x in range(64):
            if c.px[y][x][3] == 255:
                k = (0.18 if (x + y) % 4 == 0 else -0.12 if (x - y) % 4 == 0 else 0) if mail else (0.12 - x / 64 * 0.3)
                c.put(x, y, tone(col, k))
    c.rect(18, 44, 28, 3, tone(col, -0.35))
    c.poly([(27, 10), (37, 10), (32, 18)], (0, 0, 0, 0))
    return c.outline()


def icon_tool(kind):
    c = Canvas(64, 64)
    if kind == "rod":
        c.line(10, 56, 52, 8, WOOD, 3)
        c.line(52, 8, 52, 40, (230, 230, 236), 1)
        c.line(52, 40, 49, 44, STEEL, 2)
        c.ell(14, 52, 4, 4, STEEL)
        return c.outline()
    c.line(16, 54, 42, 18, WOOD, 5)
    if kind == "hatchet":
        c.poly([(36, 10), (54, 14), (56, 30), (44, 28), (38, 22)], STEEL)
        c.line(52, 14, 55, 29, tone(STEEL, 0.3), 2)
    else:
        c.line(22, 14, 42, 12, STEEL, 5)
        c.line(42, 12, 58, 26, STEEL, 5)
        c.line(22, 14, 14, 20, STEEL, 4)
    return c.outline()


def icon_wood():
    c = Canvas(64, 64)
    for y, dx in ((40, 0), (24, 6)):
        c.rect(10 + dx, y - 8, 40, 16, WOOD, 0.5)
        c.ell(50 + dx, y, 6, 8, (206, 168, 112))
        c.ell(50 + dx, y, 3, 4, (166, 124, 76))
        c.line(16 + dx, y - 3, 40 + dx, y - 3, tone(WOOD, -0.3))
    return c.outline()


def icon_ore():
    c = Canvas(64, 64)
    grey = (120, 120, 132)
    c.ell(32, 38, 22, 17, grey, 0.6)
    c.ell(24, 28, 12, 10, tone(grey, 0.1), 0.6)
    for x, y in ((36, 42), (22, 30), (44, 32), (28, 46)):
        c.ell(x, y, 4, 3.5, (206, 118, 44), 0.5)
        c.put(x - 1, y - 1, (250, 190, 110))
    return c.outline()


def icon_fish():
    c = Canvas(64, 64)
    body = (126, 170, 196)
    c.poly([(46, 32), (60, 20), (56, 32), (60, 44)], tone(body, -0.2))
    c.ell(30, 32, 21, 11, body, 0.7)
    c.ell(30, 36, 16, 5, (222, 232, 236), 0.0, ymin=35)
    c.rect(15, 28, 3, 3, DARK)
    c.poly([(28, 22), (38, 14), (40, 23)], tone(body, -0.2))
    return c.outline()


def icon_bow(long=False):
    c = Canvas(64, 64)
    reach = 26 if long else 20
    c.line(32 - reach * 0.4, 32 - reach, 44, 32, WOOD, 4)
    c.line(44, 32, 32 - reach * 0.4, 32 + reach, WOOD, 4)
    c.line(32 - reach * 0.4, 32 - reach, 32 - reach * 0.4, 32 + reach, (232, 228, 214), 1)
    if long:
        c.rect(42, 28, 4, 8, GOLD)
    return c.outline()


def icon_arrow():
    c = Canvas(64, 64)
    c.line(14, 50, 46, 18, WOOD, 3)
    c.poly([(44, 12), (54, 10), (52, 20)], STEEL)
    c.poly([(10, 46), (18, 54), (10, 56)], (222, 222, 232))
    c.poly([(14, 42), (22, 50), (14, 52)], (200, 60, 60))
    return c.outline()


def icon_dagger():
    c = Canvas(64, 64)
    c.line(28, 36, 46, 16, STEEL, 5)
    c.line(21, 35, 31, 45, GOLD, 3)
    c.line(25, 41, 16, 50, WOOD, 4)
    return c.outline()


def icon_axe():
    c = Canvas(64, 64)
    c.line(16, 54, 42, 16, WOOD, 5)
    c.poly([(34, 8), (56, 10), (58, 32), (46, 30), (38, 22)], STEEL)
    c.poly([(34, 8), (24, 16), (30, 26), (38, 22)], tone(STEEL, -0.15))
    c.line(54, 12, 56, 30, tone(STEEL, 0.3), 2)
    return c.outline()


def icon_helm(col, gem=None):
    c = Canvas(64, 64)
    if gem:
        c.ell(32, 34, 22, 9, col, 0.5)
        c.ell(32, 34, 17, 5, (0, 0, 0, 0))
        c.ell(32, 27, 5, 5, gem, 0.6)
        return c.outline()
    c.ell(32, 34, 21, 22, col, 0.6, ymax=40)
    c.rect(11, 40, 42, 6, tone(col, -0.25))
    c.rect(30, 30, 4, 20, tone(col, -0.2))
    return c.outline()


def icon_tower():
    c = Canvas(64, 64)
    c.poly([(14, 8), (50, 8), (50, 40), (32, 58), (14, 40)], (112, 118, 134))
    c.poly([(18, 12), (46, 12), (46, 38), (32, 52), (18, 38)], (158, 164, 180))
    c.rect(30, 12, 4, 38, (112, 118, 134))
    c.rect(18, 26, 28, 4, (112, 118, 134))
    return c.outline()


def icon_robe(cloth=(104, 78, 196)):
    c = Canvas(64, 64)
    c.poly([(22, 10), (42, 10), (58, 26), (50, 32), (44, 28), (50, 58), (14, 58), (20, 28), (14, 32), (6, 26)], cloth)
    c.poly([(26, 10), (38, 10), (32, 22)], tone(cloth, -0.35))
    c.rect(20, 34, 24, 3, GOLD)
    c.line(32, 22, 32, 56, tone(cloth, -0.2))
    return c.outline()


def icon_hide():
    c = Canvas(64, 64)
    c.poly([(10, 16), (22, 12), (32, 16), (42, 12), (54, 16), (48, 30), (54, 48), (42, 52), (32, 48), (22, 52), (10, 48), (16, 30)], (150, 104, 64))
    c.ell(32, 32, 12, 12, (176, 128, 84), 0.5)
    return c.outline()


def icon_silk():
    c = Canvas(64, 64)
    c.ell(32, 34, 18, 16, (232, 232, 240), 0.6)
    for y in (26, 32, 38, 44):
        c.line(17, y, 47, y - 4, (190, 192, 206))
    c.line(46, 24, 56, 12, (232, 232, 240), 2)
    return c.outline()


def icon_mace():
    c = Canvas(64, 64)
    c.line(16, 54, 38, 26, WOOD, 5)
    c.ell(44, 20, 11, 11, STEEL, 0.7)
    for x, y in ((44, 6), (58, 20), (44, 34), (30, 20), (54, 10), (54, 30), (34, 10)):
        c.ell(x, y, 2.5, 2.5, tone(STEEL, 0.25))
    c.ell(44, 20, 4, 4, GOLD, 0.5)
    return c.outline()


def icon_twin():
    c = Canvas(64, 64)
    for (x0, y0, x1, y1), (gx0, gy0, gx1, gy1) in (((20, 44, 46, 12), (14, 38, 26, 50)), ((44, 44, 18, 12), (38, 50, 50, 38))):
        c.line(x0, y0, x1, y1, STEEL, 5)
        c.line(gx0, gy0, gx1, gy1, GOLD, 3)
    c.line(20, 44, 13, 53, WOOD, 4)
    c.line(44, 44, 51, 53, WOOD, 4)
    return c.outline()


def spell_icons():
    """One icon per spell a character can learn."""
    out = {}
    c = Canvas(64, 64)
    c.poly([(36, 6), (18, 34), (30, 34), (24, 58), (46, 26), (34, 26)], (250, 226, 110))
    c.poly([(34, 12), (24, 30), (32, 30)], (255, 250, 210))
    out["spark"] = c.outline()
    c = Canvas(64, 64)
    c.ell(32, 32, 24, 24, (36, 96, 60), 0.5)
    c.rect(26, 14, 12, 36, (150, 236, 160))
    c.rect(14, 26, 36, 12, (150, 236, 160))
    out["mend"] = c.outline()
    c = Canvas(64, 64)
    c.ell(32, 40, 17, 18, (214, 72, 36), 0.6)
    c.poly([(32, 4), (46, 34), (18, 34)], (214, 72, 36))
    c.ell(32, 44, 9, 11, (250, 190, 70), 0.5)
    c.poly([(32, 22), (39, 42), (25, 42)], (250, 190, 70))
    out["firebolt"] = c.outline()
    c = Canvas(64, 64)
    c.ell(32, 32, 26, 26, (120, 96, 30), 0.5)
    c.rect(25, 10, 14, 44, (252, 232, 140))
    c.rect(10, 25, 44, 14, (252, 232, 140))
    c.ell(32, 32, 6, 6, (255, 255, 230))
    out["greater_mend"] = c.outline()
    # Cures (docs/AI.md H2): a green drop crossed out, a white flame, a
    # broken chain.
    c = Canvas(64, 64)
    c.ell(32, 38, 16, 18, (90, 190, 70), 0.5)
    c.poly([(32, 6), (46, 34), (18, 34)], (90, 190, 70))
    c.line(14, 50, 50, 14, (250, 250, 240), 5)
    out["cure_poison"] = c.outline()
    c = Canvas(64, 64)
    c.ell(32, 32, 26, 26, (70, 110, 150), 0.5)
    c.ell(32, 40, 14, 16, (240, 248, 255), 0.6)
    c.poly([(32, 8), (44, 34), (20, 34)], (240, 248, 255))
    c.ell(32, 42, 6, 8, (150, 220, 255))
    out["purify"] = c.outline()
    c = Canvas(64, 64)
    for (x, y) in ((12, 34), (24, 28)):
        c.ell(x + 6, y, 8, 6, (200, 200, 210), 0.4)
    for (x, y) in ((40, 28), (52, 34)):
        c.ell(x - 6, y, 8, 6, (200, 200, 210), 0.4)
    c.line(30, 20, 34, 44, (250, 226, 110), 3)
    out["release"] = c.outline()
    # Warrior techniques (H3): a fist through a chain, two crossed red slashes.
    c = Canvas(64, 64)
    c.ell(32, 34, 13, 12, (214, 168, 120))
    c.rect(22, 20, 20, 10, (214, 168, 120))
    for x in (8, 48):
        c.ell(x + 4, 34, 7, 5, (170, 170, 180), 0.4)
    out["break_free"] = c.outline()
    c = Canvas(64, 64)
    c.line(12, 52, 50, 10, (226, 70, 52), 6)
    c.line(14, 12, 52, 50, (226, 70, 52), 6)
    c.line(14, 50, 48, 12, (255, 200, 150), 2)
    out["frenzy"] = c.outline()
    return out


def icon_scroll(seal):
    """A rolled scroll with a coloured seal (docs/AI.md H2)."""
    c = Canvas(64, 64)
    c.rect(16, 14, 32, 36, (232, 214, 168))
    c.ell(16, 32, 5, 18, (200, 178, 128))
    c.ell(48, 32, 5, 18, (200, 178, 128))
    for y in (22, 28, 34, 40):
        c.line(22, y, 42, y, (150, 120, 80), 1)
    c.ell(40, 44, 6, 6, seal)
    return c.outline()


def icon_knuckles(col=None, spikes=False):
    """Knuckles: four rings on a grip. With no colour, leather hand wraps."""
    c = Canvas(64, 64)
    if col is None:
        leather = (150, 108, 66)
        c.rect(14, 20, 36, 26, leather, 0.5)
        for y in (25, 31, 37, 43):
            c.line(14, y, 50, y - 4, tone(leather, -0.3), 2)
        c.rect(12, 44, 40, 4, tone(leather, -0.2))
        return c.outline()
    c.rect(11, 36, 42, 12, tone(col, -0.15), 0.5)
    for k in range(4):
        x = 17 + k * 10
        if spikes:
            c.poly([(x - 2, 20), (x, 8), (x + 2, 20)], tone(col, 0.25))
        c.ell(x, 27, 5.5, 6.5, col, 0.6)
        c.ell(x, 27, 2.4, 3.0, (36, 30, 28))
    return c.outline()


ITEMS = {
    "leather_wraps": lambda: icon_knuckles(None),
    "iron_knuckles": lambda: icon_knuckles((150, 152, 164)),
    "spiked_knuckles": lambda: icon_knuckles((150, 152, 164), True),
    "steel_cestus": lambda: icon_knuckles((214, 222, 238), True),
    "blessed_mace": icon_mace,
    "twin_blades": icon_twin,
    "short_bow": icon_bow,
    "long_bow": lambda: icon_bow(True),
    "arrow": icon_arrow,
    "dagger": icon_dagger,
    "war_axe": icon_axe,
    "iron_helm": lambda: icon_helm(STEEL),
    "warded_circlet": lambda: icon_helm(GOLD, (90, 200, 230)),
    "tower_shield": icon_tower,
    "mage_robe": icon_robe,
    "plate_armor": lambda: icon_armor((186, 192, 206)),
    "hide": icon_hide,
    "silk": icon_silk,
    "red_potion": lambda: icon_potion((212, 52, 56)),
    "scroll_cure_poison": lambda: icon_scroll((90, 190, 70)),
    "scroll_release": lambda: icon_scroll((250, 226, 110)),
    "blue_potion": lambda: icon_potion((60, 110, 224)),
    "rusty_sword": lambda: icon_sword((166, 128, 104), (120, 96, 70)),
    "iron_sword": lambda: icon_sword(STEEL),
    "steel_sword": lambda: icon_sword((206, 226, 246), (90, 150, 230)),
    "oak_staff": icon_staff,
    "wooden_shield": icon_shield,
    "leather_cap": icon_cap,
    "leather_armor": lambda: icon_armor((150, 100, 60)),
    "chain_mail": lambda: icon_armor((150, 156, 170), True),
    "hatchet": lambda: icon_tool("hatchet"),
    "pickaxe": lambda: icon_tool("pickaxe"),
    "fishing_rod": lambda: icon_tool("rod"),
    "wood": icon_wood,
    "iron_ore": icon_ore,
    "raw_fish": icon_fish,
}


# -------------------------------------------------------------------- sounds

RATE = 22050


def synth(seconds, fn):
    n = int(RATE * seconds)
    return [max(-1.0, min(1.0, fn(i / RATE, i / n))) for i in range(n)]


def noise_gen(seed, smooth):
    rng = random.Random(seed)
    state = [0.0]

    def nxt():
        state[0] += (rng.uniform(-1, 1) - state[0]) * smooth
        return state[0]
    return nxt


def sounds():
    out = {}
    n1 = noise_gen(1, 0.35)
    out["hit"] = synth(0.14, lambda t, p: (n1() * 1.6 + math.sin(2 * math.pi * 130 * t)) * (1 - p) ** 2 * 0.8)
    n2 = noise_gen(2, 0.18)
    out["hurt"] = synth(0.2, lambda t, p: (n2() * 1.4 + math.sin(2 * math.pi * 82 * t)) * (1 - p) ** 2 * 0.9)
    n3 = noise_gen(3, 0.6)
    out["miss"] = synth(0.16, lambda t, p: n3() * math.sin(math.pi * p) ** 2 * 0.55)
    out["heal"] = synth(0.3, lambda t, p: math.sin(2 * math.pi * (620 + 420 * p) * t) * math.sin(math.pi * p) * 0.4)
    out["spell"] = synth(0.28, lambda t, p: (1 if math.sin(2 * math.pi * (900 - 620 * p) * t + 4 * math.sin(60 * t)) > 0 else -1) * (1 - p) * 0.25)
    notes = (523.25, 659.25, 783.99, 1046.5)
    out["level"] = synth(0.7, lambda t, p: math.sin(2 * math.pi * notes[min(3, int(p * 4))] * t) * (1 - (p * 4 % 1) * 0.6) * (1 - p * 0.3) * 0.4)
    out["pickup"] = synth(0.13, lambda t, p: math.sin(2 * math.pi * (1320 if p > 0.4 else 990) * t) * (1 - p) * 0.35)
    out["death"] = synth(0.45, lambda t, p: math.sin(2 * math.pi * (300 - 220 * p) * t) * (1 - p) * 0.5)
    n4 = noise_gen(4, 0.5)
    out["gather"] = synth(0.09, lambda t, p: (n4() + math.sin(2 * math.pi * 310 * t)) * (1 - p) ** 3 * 0.6)
    out["travel"] = synth(0.5, lambda t, p: math.sin(2 * math.pi * (90 + 140 * p) * t) * math.sin(math.pi * p) * 0.5)
    # A city gate (line A, MAPS 8): a heavy wooden thud, then the latch.
    n5 = noise_gen(5, 0.12)
    out["gate"] = synth(0.55, lambda t, p: (n5() * 1.2 + math.sin(2 * math.pi * 68 * t)) * math.exp(-p * 7.0) * 0.8
        + (math.sin(2 * math.pi * 1500 * t) * math.exp(-(p - 0.62) * 60.0) * 0.25 if p > 0.62 else 0.0))
    return out


def music():
    """A short original loop: plucked arpeggios over a slow bass line."""
    tones = {"A2": 110.0, "C3": 130.81, "D3": 146.83, "E3": 164.81, "F2": 87.31, "G2": 98.0,
             "A3": 220.0, "B3": 246.94, "C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23,
             "G4": 392.0, "A4": 440.0, "G3": 196.0, "F3": 174.61, "E2": 82.41}
    bars = (("A2", "A3 C4 E4 C4"), ("F2", "F3 A3 C4 A3"), ("C3", "G3 C4 E4 C4"), ("G2", "G3 B3 D4 B3"),
            ("A2", "A3 C4 E4 A4"), ("F2", "F3 A3 C4 F4"), ("G2", "G3 B3 D4 G4"), ("E2", "E3 G3 B3 E4"))
    beat = 0.36
    bar_len = beat * 8
    total = int(RATE * bar_len * len(bars))
    out = [0.0] * total
    for b, (bass, arp) in enumerate(bars):
        notes = arp.split()
        start = int(b * bar_len * RATE)
        n = int(bar_len * RATE)
        fb = tones[bass]
        for i in range(n):
            t = i / RATE
            fade = min(1.0, i / 2000.0, (n - i) / 2000.0)
            out[start + i] += (math.sin(2 * math.pi * fb * t) * 0.20 + math.sin(2 * math.pi * fb * 1.5 * t) * 0.05) * fade
        for k in range(8):
            f = tones[notes[k % 4]]
            s0 = start + int(k * beat * RATE)
            m = int(beat * 1.9 * RATE)
            for i in range(m):
                if s0 + i >= total:
                    break
                t = i / RATE
                env = math.exp(-t * 5.0) * min(1.0, i / 60.0)
                out[s0 + i] += (math.sin(2 * math.pi * f * t) + 0.3 * math.sin(4 * math.pi * f * t)) * env * 0.16
    return [max(-1.0, min(1.0, v)) for v in out]


def save_wav(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(s * 32000)) for s in samples))


# ---------------------------------------------------------------------- main

def build():
    art = {}
    for i in range(3):
        art["tile_grass_%d" % i] = grass(i)
        art["tile_floor_%d" % i] = floor(i)
    for i in range(2):
        art["tile_dirt_%d" % i] = dirt(i)
        art["tile_water_%d" % i] = water(i)
    art["tile_wall"] = wall()
    art["tile_stairs"] = stairs()
    art["tile_stairs_up"] = stairs_up()
    art["tile_road"] = road(0)
    art["tile_ore"] = ore()
    art["tile_tree"] = tree_base()
    art["canopy"] = canopy()
    for i in range(2):
        art["tile_snow_%d" % i] = snow(i)
    art["tile_pine"] = pine_base()
    for i in range(2):
        art["tile_sand_%d" % i] = sand(i)
        art["tile_ash_%d" % i] = ash(i)
        art["tile_lava_%d" % i] = lava(i)
    art["canopy_pine"] = canopy_pine()
    art["loot"] = loot()
    for name, look in LOOKS.items():
        for d in "durl":
            for f in range(3):
                art["actor_%s_%s_%d" % (name, d, f)] = humanoid(look, d, f)
    for name, look in WOLVES.items():
        for d in "durl":
            for f in range(3):
                art["actor_%s_%s_%d" % (name, d, f)] = wolf(look, d, f)
    player_sprites(art)
    for name, look in SPIDERS.items():
        for d in "durl":
            for f in range(3):
                img = spider(look, d, f)
                art["actor_%s_%s_%d" % (name, d, f)] = shrink(img, look["size"]) if "size" in look else img
    for name, look in BIG_BEASTS.items():
        for d in "durl":
            for f in range(3):
                art["actor_%s_%s_%d" % (name, d, f)] = shrink(wolf(look, d, f), look["size"])
    for name, look in DRAKES.items():
        for d in "durl":
            for f in range(3):
                art["actor_%s_%s_%d" % (name, d, f)] = shrink(drake(look, d, f), look["size"])
    for name, look in BLOBS.items():
        for d in "durl":
            for f in range(3):
                art["actor_%s_%s_%d" % (name, d, f)] = blob(look, d, f)
    for name, look in WISPS.items():
        for d in "durl":
            for f in range(3):
                art["actor_%s_%s_%d" % (name, d, f)] = wisp(look, d, f)
    for name, look in SNAKES.items():
        for d in "durl":
            for f in range(3):
                img = snake(look, d, f)
                art["actor_%s_%s_%d" % (name, d, f)] = shrink(img, look["size"]) if "size" in look else img
    for name, look in SMALL_BEASTS.items():
        for d in "durl":
            for f in range(3):
                art["actor_%s_%s_%d" % (name, d, f)] = shrink(wolf(look, d, f), look["size"])
    for name, img in spell_icons().items():
        art["spell_" + name] = img
    for name, make in ITEMS.items():
        art["item_" + name] = make()
    # Faction gear (docs/FACTIONS.md 5.4): the Dawn Guard in gold and blue,
    # the Ember Host in red and black.
    for prefix, metal, cloth in (("dawn", (232, 214, 140), (70, 110, 200)), ("ember", (160, 60, 40), (120, 30, 24))):
        for t in range(1, 6):
            shine = tone(metal, 0.06 * (t - 1))
            art["item_%s_sword_%d" % (prefix, t)] = icon_sword(shine, cloth)
            art["item_%s_knuckles_%d" % (prefix, t)] = icon_knuckles(shine, t >= 3)
            art["item_%s_dagger_%d" % (prefix, t)] = icon_dagger()
            art["item_%s_staff_%d" % (prefix, t)] = icon_staff(shine)
            art["item_%s_bow_%d" % (prefix, t)] = icon_bow(True)
        for t in (1, 2):
            art["item_%s_plate_%d" % (prefix, t)] = icon_armor(tone(metal, -0.1 * (2 - t)), False)
            art["item_%s_robe_%d" % (prefix, t)] = icon_robe(tone(cloth, 0.1 * t))
    return art


def contact_sheet(art, path):
    names = [n for n in art if n.startswith("tile") or n in ("canopy", "loot")]
    names += [n for n in art if n.startswith("actor") and n.endswith("_0")]
    names += [n for n in art if n.startswith("item")]
    cols, cell_w, cell_h = 16, 100, 100
    rows = (len(names) + cols - 1) // cols
    sheet = Canvas(cols * cell_w, rows * cell_h, (70, 110, 70, 255))
    for i, n in enumerate(names):
        img = art[n]
        sheet.blit(img, (i % cols) * cell_w + (cell_w - img.w) // 2, (i // cols) * cell_h + (cell_h - img.h) // 2)
    sheet.save(path)


if __name__ == "__main__":
    pictures = build()
    for name, img in pictures.items():
        img.save(os.path.join(ROOT, name + ".png"))
    clips = sounds()
    clips["music"] = music()
    for name, samples in clips.items():
        save_wav(os.path.join(ROOT, "sfx", name + ".wav"), samples)
    if "--sheet" in sys.argv:
        contact_sheet(pictures, sys.argv[sys.argv.index("--sheet") + 1])
    print("%d images, %d sounds -> %s" % (len(pictures), len(clips), os.path.normpath(ROOT)))
