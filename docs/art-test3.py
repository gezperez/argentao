from PIL import Image, ImageChops
import math, random, sys
spr = Image.open(sys.argv[1]).convert("RGBA")
W, H = spr.size; PW, PH = 64, 80; OX, OY = (PW - W) // 2, PH - H - 4; S = 7
def ground(kind):
    random.seed(5)
    im = Image.new("RGB", (PW, PH))
    for y in range(PH):
        for x in range(PW):
            if kind == "wood":
                v = 74 + int(10 * math.sin(y * 1.7 + math.sin(x * 0.3) * 2)) + random.randint(-5, 5)
                im.putpixel((x, y), (v, int(v * 0.62), int(v * 0.30)))
            else:
                v = 46 + random.randint(-7, 7)
                im.putpixel((x, y), (int(v * 0.8), v + 8, int(v * 0.55)))
    return im
def add(base, layer):            # light adds to what is under it, as a glow does
    return ImageChops.add(base, layer)
def light(fn, colour):
    im = Image.new("RGB", (PW, PH))
    for y in range(PH):
        for x in range(PW):
            v = max(0.0, min(1.0, fn(x + 0.5, y + 0.5)))
            im.putpixel((x, y), tuple(int(c * v) for c in colour))
    return im
cx, cy = PW / 2, OY + 30
def point(x, y):                 # 1: a small warm light at the chest
    d = math.hypot(x - cx, (y - (OY + 20)) * 1.05) / 19.0
    return (1 - d) ** 1.6 * 1.9 if d < 1 else 0
def burst(x, y):                 # 2: rays from behind the figure
    dx, dy = x - cx, y - cy; d = math.hypot(dx, dy) / 36.0
    if d >= 1: return 0
    a = math.atan2(dy, dx)
    ray = abs(math.sin(a * 7 + 0.4)) ** 5 * 0.9 + abs(math.sin(a * 3.5 + 1.3)) ** 9 * 0.6
    return (1 - d) ** 1.1 * (0.45 + ray * 1.5) + max(0, 1 - d * 2.4) * 1.3
def orb(x, y):                   # 3: a tall bubble of colour round the figure
    dx, dy = (x - cx) / 22.0, (y - (OY + 32)) / 34.0; d = math.hypot(dx, dy)
    if d >= 1: return 0
    swirl = 0.5 + 0.5 * math.sin(dx * 9 + math.sin(dy * 7) * 2.2 + dy * 5)
    return (0.85 + 0.45 * swirl) * min(1.0, (1 - d) * 5.0) * (0.8 + 0.3 * d)
def panel(kind, fn, colour):
    bg = ground(kind)
    # shadow
    for y in range(PH):
        for x in range(PW):
            d = math.hypot((x - cx) / 12.0, (y - (OY + H - 6)) / 3.0)
            if d < 1:
                r, g, b = bg.getpixel((x, y)); k = 1 - 0.45 * (1 - d)
                bg.putpixel((x, y), (int(r * k), int(g * k), int(b * k)))
    if fn: bg = add(bg, light(fn, colour))
    bg = bg.convert("RGBA"); bg.alpha_composite(spr, (OX, OY))
    if fn is point:              # the light also falls on the figure a little
        front = light(lambda x, y: point(x, y) * 0.35, colour).convert("RGBA")
        m = Image.new("L", (PW, PH), 0); m.paste(spr.split()[3], (OX, OY))
        lit = add(bg.convert("RGB"), front.convert("RGB")).convert("RGBA")
        bg.paste(lit, (0, 0), m)
    return bg.resize((PW * S, PH * S), Image.NEAREST)
ps = [panel("wood", None, None), panel("wood", point, (255, 205, 90)), panel("wood", burst, (215, 255, 70)), panel("grass", orb, (60, 110, 255))]
sheet = Image.new("RGBA", (len(ps) * (PW * S + 8) + 8, PH * S + 16), (12, 11, 13, 255))
for i, p in enumerate(ps): sheet.paste(p, (8 + i * (PW * S + 8), 8))
sheet.save(sys.argv[2])
