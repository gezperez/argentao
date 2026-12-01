from PIL import Image, ImageFilter, ImageChops
import sys, math
W, H = 32, 48
# palette ramps: dark -> light
SKIN  = [(92,58,44),(150,98,72),(196,140,104),(226,178,140)]
STEEL = [(38,42,52),(72,80,96),(118,128,146),(170,180,196),(222,228,236)]
LEATH = [(40,26,18),(74,48,30),(112,76,46),(150,108,66)]
CLOTH = [(44,18,20),(88,28,30),(132,42,40),(170,66,54)]
BRASS = [(70,48,16),(128,92,30),(186,144,54),(232,200,104)]
HAIR  = [(30,20,14),(58,38,24),(90,62,38)]
DARK  = (18,16,20)

def new(): return Image.new("RGBA", (W, H), (0,0,0,0))
def px(im, x, y, c):
    if 0 <= x < W and 0 <= y < H: im.putpixel((x, y), c + (255,))
def rows(im, y0, spans, ramp_fn):
    """spans: list of (x0, x1) per row from y0; ramp_fn(x, y, x0, x1) -> colour"""
    for i, (a, b) in enumerate(spans):
        for x in range(a, b + 1):
            px(im, x, y0 + i, ramp_fn(x, y0 + i, a, b))
def shade(ramp, light_left=True):
    def f(x, y, a, b):
        n = b - a
        t = (x - a) / n if n else 0.5
        if not light_left: t = 1 - t
        # light from upper left: brightest near 25%, darkest at far right
        if t < 0.15: k = len(ramp) - 2
        elif t < 0.45: k = len(ramp) - 1
        elif t < 0.75: k = len(ramp) - 2
        else: k = max(0, len(ramp) - 3)
        return ramp[k]
    return f
def outline(im, col=DARK):
    out = im.copy()
    a = im.split()[3]
    for y in range(H):
        for x in range(W):
            if a.getpixel((x, y)) == 0:
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < W and 0 <= yy < H and a.getpixel((xx, yy)) > 0:
                        out.putpixel((x, y), col + (255,)); break
    return out

def body():
    im = new()
    # head (rows 6..14), lean neck, torso, arms, legs; centre x = 15.5
    rows(im, 6,  [(13,18),(12,19),(12,19),(12,19),(12,19),(12,19),(13,18),(13,18),(14,17)], shade(SKIN))
    rows(im, 15, [(14,17)], shade(SKIN))                                   # neck
    rows(im, 16, [(11,20),(10,21),(10,21),(10,21),(11,20),(11,20),(11,20),(11,20),(12,19),(12,19),(12,19)], shade(SKIN))
    rows(im, 17, [(8,9)]*9 + [(8,9),(8,9)], shade(SKIN))                    # left arm
    rows(im, 17, [(22,23)]*9 + [(22,23),(22,23)], shade(SKIN, False))       # right arm
    rows(im, 27, [(12,15)]*14, shade(SKIN))                                 # left leg
    rows(im, 27, [(16,19)]*14, shade(SKIN, False))                          # right leg
    # face
    px(im, 13, 10, DARK); px(im, 18, 10, DARK)      # eyes
    px(im, 14, 10, (240,240,240)); px(im, 17, 10, (240,240,240))
    px(im, 15, 12, SKIN[1]); px(im, 16, 12, SKIN[1])
    px(im, 14, 13, (120,60,50)); px(im, 15, 13, (120,60,50)); px(im, 16, 13, (120,60,50))
    return im

def trousers_boots():
    im = new()
    rows(im, 26, [(11,20)], shade(LEATH))
    rows(im, 27, [(12,15)]*9, shade(LEATH)); rows(im, 27, [(16,19)]*9, shade(LEATH, False))
    rows(im, 36, [(11,15),(11,15),(11,15),(11,15),(10,15)], shade(STEEL))
    rows(im, 36, [(16,20),(16,20),(16,20),(16,20),(16,21)], shade(STEEL, False))
    for x in (11,12,13,14,15,16,17,18,19,20): px(im, x, 36, BRASS[2])
    return im

def plate():
    im = new()
    # pauldrons
    rows(im, 15, [(8,12),(7,12),(7,11),(7,10)], shade(STEEL))
    rows(im, 15, [(19,23),(19,24),(20,24),(21,24)], shade(STEEL, False))
    # cuirass
    rows(im, 16, [(11,20),(11,20),(11,20),(11,20),(11,20),(12,19),(12,19),(12,19)], shade(STEEL))
    for y in range(17, 23): px(im, 15, y, STEEL[1]); px(im, 16, y, STEEL[4] if y < 20 else STEEL[2])
    for x in range(12, 20): px(im, x, 20, STEEL[1])        # chest line
    # brass trim
    for x in range(11, 21): px(im, x, 16, BRASS[2])
    px(im, 12, 16, BRASS[3]); px(im, 13, 16, BRASS[3])
    # belt + tassets
    rows(im, 24, [(11,20)], lambda x,y,a,b: LEATH[1])
    px(im, 15, 24, BRASS[3]); px(im, 16, 24, BRASS[2])
    rows(im, 25, [(11,14),(11,14),(12,14)], shade(STEEL)); rows(im, 25, [(17,20),(17,20),(17,19)], shade(STEEL, False))
    rows(im, 25, [(15,16),(15,16)], shade(CLOTH))
    # vambraces + gauntlets
    rows(im, 19, [(7,10)]*5, shade(STEEL)); rows(im, 19, [(21,24)]*5, shade(STEEL, False))
    rows(im, 24, [(7,10),(7,10),(8,9)], shade(LEATH)); rows(im, 24, [(21,24),(21,24),(22,23)], shade(LEATH, False))
    return im

def helm():
    im = new()
    rows(im, 4, [(13,18),(12,19),(11,20),(11,20),(11,20),(11,20)], shade(STEEL))
    rows(im, 10, [(11,12),(11,12),(11,12),(11,12)], shade(STEEL)); rows(im, 10, [(19,20),(19,20),(19,20),(19,20)], shade(STEEL, False))
    for y in range(9, 14): px(im, 15, y, STEEL[2]); px(im, 16, y, STEEL[1])   # nasal
    for x in range(11, 21): px(im, x, 9, BRASS[2])
    px(im, 12, 9, BRASS[3])
    for y in range(1, 5): px(im, 15, y, CLOTH[3]); px(im, 16, y, CLOTH[1])    # crest
    px(im, 14, 3, CLOTH[2]); px(im, 17, 3, CLOTH[1]); px(im, 15, 0, CLOTH[2])
    return im

def sword(glow=False):
    im = new()
    blade = [(220,236,255),(150,200,255),(90,150,235)] if glow else [STEEL[4], STEEL[3], STEEL[1]]
    for y in range(6, 25):
        px(im, 25, y, blade[0]); px(im, 26, y, blade[1]); px(im, 27, y, blade[2])
    px(im, 26, 5, blade[0]); px(im, 26, 4, blade[1])
    for x in range(23, 30): px(im, x, 25, BRASS[2])
    px(im, 23, 25, BRASS[3]); px(im, 29, 25, BRASS[1])
    for y in range(26, 29): px(im, 26, y, LEATH[2])
    px(im, 26, 29, BRASS[3])
    return im

def shield():
    im = new()
    rows(im, 18, [(2,9),(1,10),(1,10),(1,10),(1,10),(1,10),(1,10),(2,9),(2,9),(3,8),(4,7),(5,6)], shade(CLOTH))
    for i, (a, b) in enumerate([(2,9),(1,10),(1,10),(1,10),(1,10),(1,10),(1,10),(2,9),(2,9),(3,8),(4,7),(5,6)]):
        px(im, a, 18 + i, STEEL[3]); px(im, b, 18 + i, STEEL[1])
    for x in range(2, 10): px(im, x, 18, STEEL[3])
    for y in range(20, 27): px(im, 5, y, BRASS[3]); px(im, 6, y, BRASS[1])
    for x in range(3, 9): px(im, x, 22, BRASS[2])
    return im

def comp(layers):
    out = new()
    for l in layers: out = Image.alpha_composite(out, l)
    return out

def aura(sprite, colour, scale):
    """A soft ring on the ground and a faint halo behind the figure, drawn large."""
    big = Image.new("RGBA", (W * scale, H * scale), (0,0,0,0))
    ring = Image.new("L", big.size, 0)
    cx, cy = big.size[0] / 2, (H - 4) * scale
    for y in range(big.size[1]):
        for x in range(big.size[0]):
            d = math.hypot((x - cx) / (13 * scale), (y - cy) / (4.5 * scale))
            v = max(0.0, 1 - abs(d - 0.8) * 3.2) if d < 1.2 else 0
            ring.putpixel((x, y), int(210 * v))
    halo = sprite.split()[3].resize(big.size, Image.NEAREST).filter(ImageFilter.GaussianBlur(scale * 2.2))
    halo = halo.point(lambda v: int(v * 0.55))
    a = ImageChops.lighter(ring.filter(ImageFilter.GaussianBlur(scale * 0.6)), halo)
    glow = Image.new("RGBA", big.size, colour + (0,)); glow.putalpha(a)
    return glow

def shadow(scale):
    big = Image.new("RGBA", (W * scale, H * scale), (0,0,0,0))
    for y in range(big.size[1]):
        for x in range(big.size[0]):
            d = math.hypot((x - big.size[0] / 2) / (9 * scale), (y - (H - 4) * scale) / (2.6 * scale))
            if d < 1: big.putpixel((x, y), (0,0,0,int(110 * (1 - d))))
    return big

S = 6
def show(sprite, glow=None):
    tile = Image.new("RGBA", (W * S, H * S), (52,66,40,255))
    # a little ground texture
    import random; random.seed(3)
    for _ in range(260):
        x, y = random.randrange(W) * S, random.randrange(H) * S
        c = random.choice([(46,60,36),(60,74,44),(56,70,42)])
        for dy in range(S):
            for dx in range(S): tile.putpixel((x + dx, y + dy), c + (255,))
    tile = Image.alpha_composite(tile, shadow(S))
    if glow is not None: tile = Image.alpha_composite(tile, aura(sprite, glow, S))
    tile = Image.alpha_composite(tile, sprite.resize((W * S, H * S), Image.NEAREST))
    return tile

base = outline(comp([body(), trousers_boots()]))
armoured = outline(comp([body(), trousers_boots(), plate(), helm(), shield(), sword()]))
glowing = outline(comp([body(), trousers_boots(), plate(), helm(), shield(), sword(True)]))
old = Image.open(sys.argv[1]).convert("RGBA").resize((W * S, H * S), Image.LANCZOS)
oldt = Image.new("RGBA", (W * S, H * S), (52,66,40,255)); oldt = Image.alpha_composite(oldt, old)
panels = [oldt, show(base), show(armoured), show(glowing, (90,170,255)), show(armoured, (255,150,40))]
sheet = Image.new("RGBA", (len(panels) * (W * S + 8) + 8, H * S + 16), (24,22,26,255))
for i, p in enumerate(panels): sheet.paste(p, (8 + i * (W * S + 8), 8))
sheet.save(sys.argv[2])
armoured.save(sys.argv[2].replace(".png", "_1x.png"))
