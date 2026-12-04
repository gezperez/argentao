"""The sample sheet of the interface trim (POLISH PO15, ART R6), drawn in code, nothing downloaded:
python3 tools/po15_sample.py <playtest dir> <out.png>
Takes tools/playtest.gd's ui_shots picture ("ui_today": the shop open, chat lines, the quick slots) and shows
today's interface beside two variants of the same parts with the trim, A (restrained) and B (richer):
bevelled brass frames with corner plates and rivets, a leather or wood texture behind the panels, inset slots,
gold headings (a gradient with a dark outline) over an ornamental rule, brass slot rims with a glow on the
selected one, names coloured by side, and the icons of Release and Break Free (64 px, shaded and outlined).
The game's interface is not changed; this only draws the sample. Pure PIL (no numpy)."""
import glob
import math
import os
import random
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

def lerp(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def font(size, bold=False):
    for f in ("/System/Library/Fonts/Supplemental/Georgia Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Georgia.ttf",
              "/System/Library/Fonts/Supplemental/Times New Roman.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


# --- brass ----------------------------------------------------------------------------------------------------------
BRASS_LIT = [(255, 240, 170), (236, 202, 108), (206, 164, 74), (166, 124, 48)]     # top and left: outer to inner
BRASS_SHADE = [(176, 132, 52), (140, 100, 36), (106, 74, 26), (76, 52, 18)]         # bottom and right
RIM_DARK = (26, 17, 8)
GOLD_TOP, GOLD_BOTTOM = (255, 238, 150), (214, 150, 44)
SIDES = {"Concord": (150, 198, 245), "Host": (236, 152, 112), "Free": (152, 208, 142), "Unsworn": (204, 200, 194)}


def bevel_frame(size, t, engraved=False):
    """A bevelled brass frame of thickness t (the outer rim and a dark inner edge included) as an RGBA picture:
    lit along the top and left, shaded along the bottom and right, mitred at the corners; `engraved` adds a fine
    dark line down the middle of the band."""
    w, h = size
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    px = im.load()
    for y in range(h):
        for x in range(w):
            dl, dr, dt, db = x, w - 1 - x, y, h - 1 - y
            d = min(dl, dr, dt, db)
            if d >= t:
                continue
            if d == 0:
                px[x, y] = RIM_DARK + (255,)
                continue
            if d == t - 1:
                px[x, y] = (38, 26, 10, 255)
                continue
            lit = min(dl, dt) <= min(dr, db)
            ramp = BRASS_LIT if lit else BRASS_SHADE
            pos = (d - 1) / max(1, t - 3)
            c = ramp[min(len(ramp) - 1, int(pos * (len(ramp) - 0.01)))]
            if engraved and t >= 7 and d == t // 2:
                c = lerp(c, (40, 26, 8), 0.6)
            px[x, y] = c + (255,)
    return im


def rivet(im, cx, cy, r=2):
    d = ImageDraw.Draw(im)
    d.ellipse((cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1), fill=(34, 22, 8, 255))
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(190, 146, 62, 255))
    d.ellipse((cx - r, cy - r, cx + r - 1, cy + r - 1), fill=(236, 200, 112, 255))
    d.point((cx - r + 1, cy - r + 1), fill=(255, 248, 200, 255))
    d.point((cx + r, cy + r), fill=(90, 62, 20, 255))


def corner_plate(im, x0, y0, n, rich):
    """A small bevelled plate over a frame corner: A a square with one rivet, B a larger bracket with a cross
    engraving and rivets."""
    plate = bevel_frame((n, n), 3 if not rich else 4)
    inner = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    di = ImageDraw.Draw(inner)
    di.rectangle((3, 3, n - 4, n - 4), fill=(176, 132, 54, 255))
    di.rectangle((3, 3, n - 4, 4), fill=(226, 188, 96, 255))
    di.rectangle((3, 3, 4, n - 4), fill=(214, 172, 84, 255))
    plate = Image.alpha_composite(inner, plate)
    if rich:
        pd = ImageDraw.Draw(plate)
        pd.line((4, n // 2, n - 5, n // 2), fill=(70, 48, 16, 255))
        pd.line((n // 2, 4, n // 2, n - 5), fill=(70, 48, 16, 255))
        rivet(plate, 5, 5, 1)
        rivet(plate, n - 6, n - 6, 1)
        rivet(plate, n // 2, n // 2, 2)
    else:
        rivet(plate, n // 2, n // 2, 2)
    im.alpha_composite(plate, (x0, y0))


def framed(panel, rich, t=None, gap=2, n=None):
    """The panel inside a brass frame with a thin dark gap between them; returns a new, larger picture."""
    t = t or (9 if rich else 6)
    pad = t + gap
    out = Image.new("RGBA", (panel.width + pad * 2, panel.height + pad * 2), (14, 10, 6, 255))
    out.paste(panel.convert("RGBA"), (pad, pad))
    d = ImageDraw.Draw(out)
    d.rectangle((t, t, out.width - 1 - t, out.height - 1 - t), outline=(8, 6, 4, 255))      # the dark gap
    d.rectangle((t + 1, t + 1, out.width - 2 - t, out.height - 2 - t), outline=(18, 14, 10, 255))
    out.alpha_composite(bevel_frame(out.size, t, engraved=rich))
    n = n or (13 if not rich else 19)
    w, h = out.size
    for (x, y) in ((0, 0), (w - n, 0), (0, h - n), (w - n, h - n)):
        corner_plate(out, x, y, n, rich)
    if rich:                                    # a rivet every so often along the long edges
        for x in range(60, w - 40, 90):
            rivet(out, x, t // 2, 1)
            rivet(out, x, h - 1 - t // 2, 1)
        for y in range(60, h - 40, 90):
            rivet(out, t // 2, y, 1)
            rivet(out, w - 1 - t // 2, y, 1)
    return out.convert("RGB")


# --- textures behind the panels ---------------------------------------------------------------------------------------
def leather(w, h, seed):
    rnd = random.Random(seed)
    im = Image.new("RGB", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            n = rnd.randint(-4, 4)
            cell = 3 if ((x // 3) + (y // 3)) % 2 else 0       # a fine pebbled grain
            px[x, y] = (30 + n + cell, 24 + n + cell, 19 + n + cell // 2)
    for _ in range(w * h // 90):                                 # worn pits
        px[rnd.randrange(w), rnd.randrange(h)] = (18, 14, 11)
    return im


def wood(w, h, seed):
    rnd = random.Random(seed)
    im = Image.new("RGB", (w, h))
    px = im.load()
    phase = [rnd.random() * 6 for _ in range(h // 4 + 2)]
    for y in range(h):
        band = phase[y // 4]
        for x in range(w):
            g = math.sin(y * 0.7 + band + math.sin(x * 0.03 + band) * 2.0) * 3.0
            n = rnd.randint(-2, 2)
            plank = 1 if (x // 70) % 2 else 0
            px[x, y] = (int(34 + g + n + plank * 2), int(25 + g * 0.8 + n + plank), int(17 + g * 0.5 + n))
    d = ImageDraw.Draw(im)
    for x in range(70, w, 70):                                   # the seams between planks
        d.line((x, 0, x, h), fill=(14, 10, 7))
        d.line((x + 1, 0, x + 1, h), fill=(46, 35, 24))
    return im


def texturise(im, tex, dark=52, solid=30):
    """Puts the texture where the picture is dark (the panel's own ground), keeping the text, icons and the soft
    edges of both."""
    px, tp = im.load(), tex.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b = px[x, y]
            m = max(r, g, b)
            if m < dark:
                f = max(0.0, min(1.0, (m - solid) / float(dark - solid)))
                t = tp[x % tex.width, y % tex.height]
                px[x, y] = tuple(int(t[i] * (1 - f) + (r, g, b)[i] * f) for i in range(3))
    return im


def inset_slot(im, box, rich):
    """A slot sunk into the panel: a dark floor, an inner shadow along the top and left, a faint lip along the
    bottom and right."""
    x0, y0, x1, y1 = box
    px = im.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b = px[x, y]
            if max(r, g, b) < 58:
                px[x, y] = (11, 9, 8)
    d = ImageDraw.Draw(im)
    d.line((x0, y0, x1 - 1, y0), fill=(2, 1, 1))
    d.line((x0, y0, x0, y1 - 1), fill=(2, 1, 1))
    d.line((x0 + 1, y0 + 1, x1 - 2, y0 + 1), fill=(6, 5, 4))
    d.line((x0 + 1, y0 + 1, x0 + 1, y1 - 2), fill=(6, 5, 4))
    d.line((x0, y1, x1, y1), fill=(84, 66, 42 if rich else 38))
    d.line((x1, y0, x1, y1), fill=(84, 66, 42 if rich else 38))


# --- text: a gradient with a dark outline -----------------------------------------------------------------------------
def style_text(im, box, top, bottom, outline=(10, 6, 2), shadow=False):
    """Recolours the light glyph pixels inside `box` with a vertical gradient from top to bottom, keeping their
    shape and soft edges, and draws a 1 px dark outline (and optionally a drop shadow) round them."""
    x0, y0, x1, y1 = box
    x1, y1 = min(x1, im.width), min(y1, im.height)
    region = im.crop((x0, y0, x1, y1))
    glyph = region.convert("L").point(lambda v: 0 if v < 50 else min(255, int((v - 50) * 255 / 90)))
    dil = glyph.filter(ImageFilter.MaxFilter(3))
    ring = ImageChops.subtract(dil, glyph)
    out = region.copy()
    if shadow:
        sh = ImageChops.offset(dil, 1, 2)
        out.paste(Image.new("RGB", region.size, (4, 2, 0)), (0, 0), sh.point(lambda v: v * 3 // 4))
    out.paste(Image.new("RGB", region.size, outline), (0, 0), ring.point(lambda v: min(255, v * 2)))
    col = Image.new("RGB", region.size)
    cp = col.load()
    for y in range(region.height):
        c = lerp(top, bottom, y / max(1, region.height - 1))
        for x in range(region.width):
            cp[x, y] = c
    out.paste(col, (0, 0), glyph)
    im.paste(out, (x0, y0))


def ornament(im, cx, y, half, rich):
    """An ornamental rule: a jewel in the middle and lines that taper away to both sides."""
    d = ImageDraw.Draw(im)
    for side in (-1, 1):
        for i in range(half):
            x = cx + side * (8 + i)
            f = i / float(half)
            d.point((x, y), fill=lerp((236, 200, 104), (92, 66, 24), f))
            if f < 0.55:
                d.point((x, y + 1), fill=lerp((170, 124, 46), (70, 48, 18), f))
            if rich and f < 0.25:
                d.point((x, y - 1), fill=(150, 108, 40))
        if rich:                                    # a small curl at the end of each line
            ex = cx + side * (8 + half)
            d.point((ex, y - 1), fill=(120, 86, 30))
            d.point((ex + side, y - 2), fill=(96, 68, 24))
    j = 5 if rich else 4
    d.polygon([(cx, y - j), (cx + j, y), (cx, y + j), (cx - j, y)], fill=(30, 18, 6))
    d.polygon([(cx, y - j + 1), (cx + j - 1, y), (cx, y + j - 1), (cx - j + 1, y)], fill=(186, 36, 40))
    d.polygon([(cx, y - j + 1), (cx - j + 1, y), (cx, y)], fill=(236, 96, 96))
    d.point((cx - 1, y - 1), fill=(255, 230, 220))
    d.polygon([(cx - j - 3, y), (cx - j - 1, y - 2), (cx - j - 1, y + 2)], fill=(206, 164, 74))
    d.polygon([(cx + j + 3, y), (cx + j + 1, y - 2), (cx + j + 1, y + 2)], fill=(206, 164, 74))


# --- icons ------------------------------------------------------------------------------------------------------------
K = 4


def shaded(mask, light, dark, hi, lo, k=3):
    """A mask filled with a vertical gradient, a highlight along its upper-left edge and a shade along its lower-right."""
    w, h = mask.size
    base = Image.new("RGBA", mask.size)
    bp = base.load()
    bb = mask.getbbox() or (0, 0, w, h)
    for y in range(h):
        c = lerp(light, dark, (y - bb[1]) / max(1, bb[3] - bb[1]))
        for x in range(w):
            bp[x, y] = c + (255,)
    hi_m = ImageChops.subtract(mask, ImageChops.offset(mask, k, k))
    lo_m = ImageChops.subtract(mask, ImageChops.offset(mask, -k, -k))
    base.paste(Image.new("RGBA", mask.size, hi + (255,)), (0, 0), hi_m)
    base.paste(Image.new("RGBA", mask.size, lo + (255,)), (0, 0), lo_m)
    base.putalpha(mask)
    return base


def mask_of(draw_fn, size=64):
    m = Image.new("L", (size * K, size * K), 0)
    draw_fn(ImageDraw.Draw(m), 255)
    return m


def flat(mask, colour):
    im = Image.new("RGBA", mask.size, colour + (255,))
    im.putalpha(mask)
    return im


def finish(layers, size=64):
    """Stacks the shaded layers, adds a dark outline, brings the picture down to size with hard (pixel-art) edges."""
    big = Image.new("RGBA", (size * K, size * K), (0, 0, 0, 0))
    for layer in layers:
        edge = layer.getchannel("A").filter(ImageFilter.MaxFilter(2 * K + 1))
        big.paste(Image.new("RGBA", big.size, (22, 14, 8, 255)), (0, 0), edge)
    for layer in layers:
        big.alpha_composite(layer)
    small = big.resize((size, size), Image.BOX)
    px = small.load()
    for y in range(size):
        for x in range(size):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255 if a > 110 else 0)
    return small


def star(cx, cy, r):
    k = K
    return [(cx * k, (cy - r) * k), ((cx + r * .28) * k, (cy - r * .28) * k), ((cx + r) * k, cy * k), ((cx + r * .28) * k, (cy + r * .28) * k),
            (cx * k, (cy + r) * k), ((cx - r * .28) * k, (cy + r * .28) * k), ((cx - r) * k, cy * k), ((cx - r * .28) * k, (cy - r * .28) * k)]


def icon(kind):
    steel = ((222, 230, 242), (118, 128, 146), (255, 255, 255), (62, 70, 86))
    brass = ((246, 212, 120), (150, 104, 36), (255, 244, 186), (96, 62, 20))
    k = K
    layers = []
    if kind == "release":
        def shackle(d, v):
            d.arc((21 * k, 4 * k, 43 * k, 26 * k), 180, 360, fill=v, width=6 * k)
            d.line((21 * k, 15 * k, 21 * k, 33 * k), fill=v, width=6 * k)
            d.line((43 * k, 15 * k, 43 * k, 20 * k), fill=v, width=6 * k)
        layers.append(shaded(mask_of(shackle), *steel, k=3))
        layers.append(shaded(mask_of(lambda d, v: d.rounded_rectangle((12 * k, 30 * k, 52 * k, 60 * k), radius=6 * k, fill=v)), *brass, k=3))
        layers.append(flat(mask_of(lambda d, v: (d.ellipse((27 * k, 38 * k, 37 * k, 48 * k), fill=v), d.rectangle((30 * k, 44 * k, 34 * k, 55 * k), fill=v))), (30, 18, 8)))
        for (x, y, r, col) in ((54, 10, 7, (200, 255, 190)), (60, 24, 4, (255, 255, 255)), (7, 16, 4, (200, 255, 190))):
            layers.append(flat(mask_of(lambda d, v, x=x, y=y, r=r: d.polygon(star(x, y, r), fill=v)), col))
    else:
        a_mask = mask_of(lambda d, v: d.ellipse((3 * k, 30 * k, 33 * k, 56 * k), outline=v, width=6 * k))
        a_mask = ImageChops.subtract(a_mask, mask_of(lambda d, v: d.polygon([(26 * k, 30 * k), (38 * k, 30 * k), (38 * k, 44 * k), (30 * k, 40 * k)], fill=v)))   # snapped
        b_mask = mask_of(lambda d, v: d.ellipse((31 * k, 8 * k, 61 * k, 34 * k), outline=v, width=6 * k))
        layers.append(shaded(a_mask, *steel, k=3))
        layers.append(shaded(b_mask, *steel, k=3))
        pts = [(34 * k + math.cos(i * math.pi / 8) * (12 if i % 2 == 0 else 5) * k, 36 * k + math.sin(i * math.pi / 8) * (12 if i % 2 == 0 else 5) * k) for i in range(16)]
        layers.append(shaded(mask_of(lambda d, v: d.polygon(pts, fill=v)), (255, 236, 130), (232, 120, 30), (255, 255, 220), (170, 70, 12), k=3))
    return finish(layers)


def glow(im, box, colour, radius, strength):
    """A soft glow round `box`, added over im's dark ground (changed in place)."""
    layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rectangle(box, fill=colour + (255,))
    layer = layer.filter(ImageFilter.GaussianBlur(radius))
    layer.putalpha(layer.getchannel("A").point(lambda v: int(v * strength)))
    base = im.convert("RGBA")
    base.alpha_composite(layer)
    im.paste(base.convert("RGB"))


# --- the parts: today and the two variants -----------------------------------------------------------------------------
CHAT = (0, 0, 610, 132)
SLOTS = (198, 659, 766, 716)
SHOP = (657, 146, 945, 420)
BAG = (968, 6, 1280, 457)
parts_today = {}


def bag_slots():
    """The worn and bag slot boxes in the bag picture."""
    out = []
    for i in range(6):
        out.append((977 - BAG[0] + i * 48, 132 - BAG[1], 977 - BAG[0] + i * 48 + 43, 132 - BAG[1] + 44))
    for r in range(4):
        for c in range(5):
            out.append((977 - BAG[0] + c * 56, 213 - BAG[1] + r * 55.5, 977 - BAG[0] + c * 56 + 50, 213 - BAG[1] + r * 55.5 + 50))
    return [tuple(int(v) for v in b) for b in out]


def variant(rich):
    tex = wood if rich else leather
    out = {}
    chat = parts_today["chat"].copy()
    texturise(chat, tex(chat.width, chat.height, 3))
    for (y, side) in ((19, "Concord"), (37, "Host"), (56, "Free"), (75, "Unsworn")):
        c = SIDES[side]
        style_text(chat, (6, y, 49, y + 18), lerp(c, (255, 255, 255), 0.25), lerp(c, (0, 0, 0), 0.2))
    out["chat"] = framed(chat, rich)
    shop = parts_today["shop"].copy()
    texturise(shop, tex(shop.width, shop.height, 5))
    style_text(shop, (4, 4, 90, 24), GOLD_TOP, GOLD_BOTTOM, shadow=rich)
    ornament(shop, shop.width // 2 - 8, 26, 70 if rich else 58, rich)
    out["shop"] = framed(shop, rich)
    bag = parts_today["bag"].copy()
    texturise(bag, tex(bag.width, bag.height, 7))
    for box in bag_slots():
        inset_slot(bag, box, rich)
    style_text(bag, (112, 8, 190, 34), GOLD_TOP, GOLD_BOTTOM, shadow=rich)
    for box in ((6, 108, 50, 124), (6, 188, 76, 206), (6, 425, 76, 442)):
        style_text(bag, box, GOLD_TOP, GOLD_BOTTOM, shadow=rich)
    ornament(bag, bag.width // 2 - 2, 69, 62 if rich else 50, rich)
    out["bag"] = framed(bag, rich)
    # quick slots: brass rims, a glow on the selected one (the first), the two new icons in 2 and 3
    slots = parts_today["slots"]
    rim = 4 if rich else 3
    top = 14
    big = Image.new("RGB", (slots.width, slots.height + top), (20, 17, 14))
    texturise(big, tex(big.width, big.height, 9), dark=60)
    x = 205 - SLOTS[0]
    y0 = 662 - SLOTS[1] + top
    glow(big, (x - 3, y0 - 3, x + 53, y0 + 53), (255, 190, 70), 8 if rich else 5, 1.0 if rich else 0.8)
    glow(big, (x - 1, y0 - 1, x + 51, y0 + 51), (255, 226, 140), 3, 0.7)
    for i in range(10):
        big.paste(slots.crop((x + i * 56, y0 - top, x + i * 56 + 50, y0 - top + 50)), (x + i * 56, y0))
    for i in range(10):
        inset_slot(big, (x + i * 56, y0, x + i * 56 + 50, y0 + 50), rich)
    for i, kind in ((1, "release"), (2, "break")):
        ic = icon(kind).resize((44, 44), Image.LANCZOS)
        big.paste(ic, (x + i * 56 + 3, y0 + 3), ic)
    big = big.convert("RGBA")
    for i in range(10):
        bx0, by0 = x + i * 56 - rim, y0 - rim
        size = 50 + rim * 2
        big.alpha_composite(bevel_frame((size, size), rim + 1), (bx0, by0))
        if rich:
            for (cx, cy) in ((bx0 + 2, by0 + 2), (bx0 + size - 3, by0 + 2), (bx0 + 2, by0 + size - 3), (bx0 + size - 3, by0 + size - 3)):
                rivet(big, cx, cy, 1)
    out["slots"] = big.convert("RGB")
    return out


def main():
    global parts_today
    src_dir, out_path = sys.argv[1:3]
    shot = Image.open(glob.glob(os.path.join(src_dir, "*_ui_today.png"))[0]).convert("RGB")
    parts_today = {"chat": shot.crop(CHAT), "slots": shot.crop(SLOTS), "shop": shot.crop(SHOP), "bag": shot.crop(BAG)}
    var_a, var_b = variant(False), variant(True)

    # --- the sheet --------------------------------------------------------------------------------------------------------
    M = 18
    cols = [("TODAY", parts_today), ("A  restrained", var_a), ("B  richer", var_b)]
    LABEL = (190, 180, 160)


    def col_height(p):
        return p["chat"].height + p["slots"].height + max(p["bag"].height, p["shop"].height) + 3 * 30


    def col_width(p):
        return max(p["chat"].width, p["slots"].width, p["bag"].width + p["shop"].width + 10)


    widths = [col_width(c[1]) for c in cols]
    body = max(col_height(c[1]) for c in cols)
    W = M + sum(widths) + M * len(cols)
    H = 120 + body + 330
    sheet = Image.new("RGB", (W, H), (22, 19, 16))
    sd = ImageDraw.Draw(sheet)
    sd.text((M, 14), "PO15 sample: the interface trim", font=font(28, True), fill=GOLD_TOP)
    sd.text((M, 52), "Today, then variant A (restrained) and variant B (richer): bevelled brass frames with corner plates, a texture behind the panels, "
            "inset slots, gold headings over an ornament, brass slot rims with a glow, side-coloured names, icons for Release and Break Free.",
            font=font(14), fill=(222, 212, 192))
    x = M
    for (title, p), cw in zip(cols, widths):
        sd.text((x, 84), title, font=font(18, True), fill=GOLD_TOP if title != "TODAY" else LABEL)
        y = 114
        for label, key in (("Chat: names coloured by side", "chat"), ("Quick slots: Release (2) and Break Free (3), the first selected", "slots")):
            sd.text((x, y), label if title != "TODAY" else label.replace(", the first selected", ""), font=font(12), fill=LABEL)
            sheet.paste(p[key], (x, y + 18))
            y += p[key].height + 30
        sd.text((x, y), "Side panel (bag) and the trade window (a dialogue box)", font=font(12), fill=LABEL)
        sheet.paste(p["bag"], (x, y + 18))
        sheet.paste(p["shop"], (x + p["bag"].width + 10, y + 18))
        x += cw + M

    # the details, enlarged
    y = 120 + body
    sd.text((M, y), "Details, enlarged", font=font(18, True), fill=GOLD_TOP)
    y += 30
    dx = M
    for title, p in (("A corner", var_a["bag"]), ("B corner", var_b["bag"])):
        sheet.paste(p.crop((0, 0, 64, 64)).resize((192, 192), Image.NEAREST), (dx, y + 18))
        sd.text((dx, y), title, font=font(12), fill=LABEL)
        dx += 210
    for title, p in (("A heading and rule", var_a["bag"]), ("B heading and rule", var_b["bag"])):
        sheet.paste(p.crop((70, 14, 270, 76)).resize((400, 124), Image.NEAREST), (dx, y + 18))
        sd.text((dx, y), title, font=font(12), fill=LABEL)
        dx += 420
    for title, p in (("A selected slot", var_a["slots"]), ("B selected slot", var_b["slots"])):
        sheet.paste(p.crop((0, 0, 90, 76)).resize((180, 152), Image.NEAREST), (dx, y + 18))
        sd.text((dx, y), title, font=font(12), fill=LABEL)
        dx += 200
    sd.text((dx, y), "Icons, 64 px (x2)", font=font(12), fill=LABEL)
    for k, ic in enumerate((icon("release"), icon("break"))):
        big_ic = ic.resize((128, 128), Image.NEAREST)
        sheet.paste(big_ic, (dx + k * 140, y + 18), big_ic)
    sd.text((dx + 30, y + 150), "Release", font=font(13, True), fill=GOLD_TOP)
    sd.text((dx + 160, y + 150), "Break Free", font=font(13, True), fill=GOLD_TOP)
    sx = M
    sd.text((sx, y + 210), "Side colours, softened:", font=font(14, True), fill=GOLD_TOP)
    sx += 190
    for name, col in SIDES.items():
        tmp = Image.new("RGB", (190, 30), (24, 20, 16))
        ImageDraw.Draw(tmp).text((6, 4), name + ":", font=font(16, True), fill=col)
        ImageDraw.Draw(tmp).text((6 + 92, 4), ("Aldric", "Maren", "Thorn", "Porter")[list(SIDES).index(name)], font=font(16), fill=(240, 232, 214))
        style_text(tmp, (4, 2, 92 + (len(name) - 4) * 4, 28), lerp(col, (255, 255, 255), 0.25), lerp(col, (0, 0, 0), 0.2))
        sheet.paste(tmp, (sx, y + 204))
        sx += 200
    sheet = sheet.crop((0, 0, W, y + 250))
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    sheet.save(out_path)
    print("wrote", out_path, sheet.size)


if __name__ == "__main__":
    main()
