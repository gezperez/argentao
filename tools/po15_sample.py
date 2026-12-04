"""The sample sheet of the interface trim (POLISH PO15, ART R6), drawn in code, nothing downloaded:
python3 tools/po15_sample.py <playtest dir> <out.png>
Takes tools/playtest.gd's ui_shots picture ("ui_today": the shop open, chat lines, the quick slots) and shows
today's interface beside the same parts with the trim: brass frames, gold headings, names coloured by side, and
the icons for Release and Break Free. The game's interface is not changed; this only draws the sample."""
import glob
import os
import sys
from PIL import Image, ImageDraw, ImageFont

src_dir, out_path = sys.argv[1:3]
shot = Image.open(glob.glob(os.path.join(src_dir, "*_ui_today.png"))[0]).convert("RGB")

BRASS = (201, 162, 74)
BRASS_LIGHT = (240, 208, 120)
BRASS_DIM = (110, 84, 33)
DARK = (14, 12, 10)
GOLD = (255, 212, 100)
SIDES = {"Concord": (140, 200, 255), "Host": (240, 140, 90), "Free": (150, 216, 140), "Unsworn": (200, 200, 208)}


def font(size, bold=False):
    for f in ("/System/Library/Fonts/Supplemental/Georgia Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Georgia.ttf",
              "/System/Library/Fonts/Supplemental/Times New Roman.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def tint(im, box, colour, floor=0.25, span=0.30, gain=1.12):
    """Recolours the light text pixels inside box to `colour` (the glyphs' own shape and shading kept)."""
    px = im.load()
    x0, y0, x1, y1 = box
    x1, y1 = min(x1, im.size[0]), min(y1, im.size[1])
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b = px[x, y]
            lum = max(r, g, b) / 255.0
            t = min(1.0, max(0.0, (lum - floor) / span))
            if t > 0:
                k = (0.55 + 0.45 * lum) * gain
                px[x, y] = tuple(int(c * (1 - t) + min(255, v * k) * t) for c, v in zip((r, g, b), colour))


def frame(im, studs=True, inset=0):
    """A brass frame round the picture: a dark rim, a bright brass band, a dim line and a highlight, studs at the corners."""
    d = ImageDraw.Draw(im)
    w, h = im.size
    layers = [(0, DARK), (1, BRASS_DIM), (2, BRASS), (3, BRASS), (4, BRASS_LIGHT), (5, BRASS_DIM), (6, DARK)]
    for i, c in layers:
        d.rectangle((inset + i, inset + i, w - 1 - inset - i, h - 1 - inset - i), outline=c)
    if studs:
        for cx, cy in ((9, 9), (w - 10, 9), (9, h - 10), (w - 10, h - 10)):
            d.polygon([(cx, cy - 5), (cx + 5, cy), (cx, cy + 5), (cx - 5, cy)], fill=BRASS, outline=DARK)
            d.polygon([(cx, cy - 2), (cx + 2, cy), (cx, cy + 2), (cx - 2, cy)], fill=BRASS_LIGHT)
    return im


def rule(im, y, x0, x1):
    """A brass rule under a heading, with a small diamond in the middle."""
    d = ImageDraw.Draw(im)
    d.line((x0, y, x1, y), fill=BRASS_DIM)
    d.line((x0, y + 1, x1, y + 1), fill=BRASS)
    cx = (x0 + x1) // 2
    d.polygon([(cx, y - 3), (cx + 4, y + 1), (cx, y + 5), (cx - 4, y + 1)], fill=BRASS_LIGHT, outline=DARK)


# --- the two icons, drawn big and brought down so they read as pixel art ---------------------------------------
def icon(kind):
    S = 16
    big = Image.new("RGBA", (24 * S, 24 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)

    def line(pts, w, c):
        d.line([(x * S, y * S) for x, y in pts], fill=c, width=int(w * S), joint="curve")

    def ell(box, c, o=None, w=0):
        d.ellipse([v * S for v in box], fill=c, outline=o, width=int(w * S))

    steel = (176, 184, 196, 255)
    steel_dark = (84, 92, 106, 255)
    outline = (16, 14, 12, 255)
    if kind == "release":
        # An open padlock, its shackle lifted, with a spark of light.
        line([(8, 12), (8, 7), (11, 3.5), (14, 5.5), (14.6, 8.5)], 3.4, outline)
        line([(8, 12), (8, 7), (11, 3.5), (14, 5.5), (14.6, 8.5)], 1.6, steel)
        d.rounded_rectangle((5 * S, 11 * S, 18 * S, 21 * S), radius=int(1.5 * S), fill=outline)
        d.rounded_rectangle((6 * S, 12 * S, 17 * S, 20 * S), radius=int(1.2 * S), fill=BRASS + (255,))
        d.rectangle((6 * S, 12 * S, 17 * S, 14 * S), fill=BRASS_LIGHT + (255,))
        ell((10 * S / S, 14 * S / S, 13, 17), outline)
        d.rectangle((11 * S, 16 * S, 12 * S, 19 * S), fill=outline)
        for (x, y, r) in ((19.5, 5, 1.7), (21, 10, 1.1), (3.5, 6, 1.0)):
            d.polygon([(x * S, (y - r * 1.6) * S), ((x + r * .5) * S, (y - r * .5) * S), ((x + r * 1.6) * S, y * S),
                       ((x + r * .5) * S, (y + r * .5) * S), (x * S, (y + r * 1.6) * S), ((x - r * .5) * S, (y + r * .5) * S),
                       ((x - r * 1.6) * S, y * S), ((x - r * .5) * S, (y - r * .5) * S)], fill=(190, 255, 190, 255))
    else:
        # A chain pulled apart: two links with the middle one snapped, sparks flying.
        def link(cx, cy, rx, ry, c, w):
            d.rounded_rectangle(((cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S), radius=int(min(rx, ry) * S), outline=c, width=int(w * S))
        link(6.5, 15.5, 5, 3.2, outline, 3.6)
        link(17.5, 8.5, 5, 3.2, outline, 3.6)
        link(6.5, 15.5, 5, 3.2, steel, 1.8)
        link(17.5, 8.5, 5, 3.2, steel, 1.8)
        d.rectangle((9.8 * S, 10.2 * S, 14.2 * S, 13.8 * S), fill=(0, 0, 0, 0))
        link(6.5, 15.5, 5, 3.2, steel_dark, 0.7)
        for (x, y, x2, y2) in ((11, 12, 13.2, 10.3), (12.5, 13.5, 14.6, 13.8), (10, 10.6, 10.4, 8.2)):
            line([(x, y), (x2, y2)], 2.6, outline)
            line([(x, y), (x2, y2)], 1.2, (255, 170, 70, 255))
        for (x, y) in ((12, 11.5),):
            ell((x - 1.3, y - 1.3, x + 1.3, y + 1.3), (255, 224, 130, 255))
    return big.resize((24, 24), Image.LANCZOS).resize((48, 48), Image.NEAREST)


# --- the parts, today and trimmed -----------------------------------------------------------------------------
CHAT = (0, 0, 610, 132)
SLOTS = (198, 659, 766, 716)
SHOP = (657, 146, 945, 420)
BAG = (968, 6, 1280, 457)

chat_t = shot.crop(CHAT)
slots_t = shot.crop(SLOTS)
shop_t = shot.crop(SHOP)
bag_t = shot.crop(BAG)

# Chat: each name in its side's colour (the sides are Concord, Host, Free and Unsworn).
chat_n = chat_t.copy()
for (y, side) in ((19, "Concord"), (37, "Host"), (56, "Free"), (75, "Unsworn")):
    tint(chat_n, (6, y, 49, y + 18), SIDES[side])
chat_n = frame(chat_n, studs=False)

# The quick slots: a brass edge on each, the icons of Release and Break Free in slots 2 and 3.
slots_n = slots_t.copy()
d = ImageDraw.Draw(slots_n)
x = 205 - SLOTS[0]
for i in range(10):
    box = (x + i * 56, 662 - SLOTS[1], x + i * 56 + 50, 662 - SLOTS[1] + 50)
    d.rectangle(box, outline=BRASS_DIM, width=3)
    d.rectangle((box[0] + 1, box[1] + 1, box[2] - 1, box[3] - 1), outline=BRASS)
    d.rectangle((box[0] + 3, box[1] + 3, box[2] - 3, box[3] - 3), outline=DARK)
for i, kind in ((1, "release"), (2, "break")):
    ic = icon(kind)
    slots_n.paste(ic, (x + i * 56 + 1, 662 - SLOTS[1] + 1), ic)
slots_n = slots_n.convert("RGB")

# The trade window: framed, its heading in gold with a rule under it.
shop_n = shop_t.copy()
tint(shop_n, (4, 4, 90, 24), GOLD)
rule(shop_n, 25, 8, shop_n.size[0] - 24)
shop_n = frame(shop_n, studs=False)

# The side panel: framed, headings in gold.
bag_n = bag_t.copy()
tint(bag_n, (112, 8, 190, 34), GOLD)      # the name
tint(bag_n, (6, 108, 50, 124), GOLD)       # Worn
tint(bag_n, (6, 188, 76, 206), GOLD)       # Bag
tint(bag_n, (6, 425, 76, 442), GOLD)       # Gold
bag_n = frame(bag_n)

# --- the sheet --------------------------------------------------------------------------------------------------
M = 16
colw = max(chat_t.size[0], slots_t.size[0], bag_t.size[0] + shop_t.size[0] + M)
W = M + colw * 2 + M * 3
rows = [("Chat: names coloured by side", chat_t, chat_n, None),
        ("Quick slots: brass edges; icons for Release (2) and Break Free (3)", slots_t, slots_n, None)]
H = 70 + sum(max(r[1].size[1], r[2].size[1]) + 34 for r in rows) + max(bag_t.size[1], shop_t.size[1]) + 34 + 70 + 40
sheet = Image.new("RGB", (W, H), (20, 18, 16))
sd = ImageDraw.Draw(sheet)
sd.text((M, 12), "PO15 sample: the interface trim", font=font(26, True), fill=GOLD)
sd.text((M, 46), "Left: today.  Right: with brass frames, gold headings, names coloured by side, icons for Release and Break Free.",
        font=font(15), fill=(220, 210, 190))
xl, xr = M, M * 2 + colw + M
sd.text((xl, 76), "TODAY", font=font(14, True), fill=BRASS)
sd.text((xr, 76), "WITH THE TRIM", font=font(14, True), fill=BRASS_LIGHT)
y = 98
for label, a, b, _ in rows:
    sd.text((xl, y), label, font=font(13), fill=(200, 190, 170))
    sheet.paste(a, (xl, y + 20))
    sheet.paste(b, (xr, y + 20))
    y += max(a.size[1], b.size[1]) + 34
sd.text((xl, y), "Side panel (bag) and trade window", font=font(13), fill=(200, 190, 170))
sheet.paste(bag_t, (xl, y + 20))
sheet.paste(shop_t, (xl + bag_t.size[0] + M, y + 20))
sheet.paste(bag_n, (xr, y + 20))
sheet.paste(shop_n, (xr + bag_n.size[0] + M, y + 20))
y += max(bag_t.size[1], shop_t.size[1]) + 34
# The key to the side colours and the two icons, large.
sd.text((xl, y), "Side colours:", font=font(14, True), fill=BRASS)
sx = xl + 110
for name, col in SIDES.items():
    sd.text((sx, y), name, font=font(16, True), fill=col)
    sx += 120
sheet.paste(icon("release").resize((96, 96), Image.NEAREST), (xr, y - 6), icon("release").resize((96, 96), Image.NEAREST))
sheet.paste(icon("break").resize((96, 96), Image.NEAREST), (xr + 150, y - 6), icon("break").resize((96, 96), Image.NEAREST))
sd.text((xr + 100, y + 30), "Release", font=font(14), fill=GOLD)
sd.text((xr + 250, y + 30), "Break Free", font=font(14), fill=GOLD)
sheet = sheet.crop((0, 0, W, y + 100))
os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
sheet.save(out_path)
print("wrote", out_path, sheet.size)
