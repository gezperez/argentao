"""Thornhold's four districts: a top-down plan picture (blocks and labels)."""
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 60, 44          # tiles per district
S = 9                  # pixels per tile in the picture
M = 130                # margin
F = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 15)
FB = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 22)
FS = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 12)

COL = {
    'grass': (74, 96, 58), 'paving': (168, 158, 132), 'street': (138, 118, 90), 'water': (56, 92, 128),
    'wall': (52, 52, 58), 'building': (150, 92, 64), 'service': (176, 64, 52), 'house': (122, 104, 86),
    'garden': (96, 132, 70), 'yard': (110, 100, 80), 'grave': (88, 104, 84), 'pier': (120, 90, 60),
    'tree': (40, 92, 40), 'ship': (90, 70, 50), 'prop': (210, 200, 160), 'person': (250, 220, 80),
}

# Each district: (col, row) in the 2x2 block, its outer sides, its gate, and its parts.
# Parts: (kind, x, y, w, h, label). Kinds pick the colour; "service" buildings carry a person at the door.
D = {
    'the Keep': {'at': (0, 0), 'outer': 'NW', 'gate': ('N', 30), 'parts': [
        ('street', 28, 1, 4, 43, ''), ('street', 1, 26, 59, 3, ''),
        ('service', 24, 6, 12, 9, 'the Keep|marshal'),
        ('service', 6, 8, 12, 6, 'Dawn Guard barracks|(guards)'),
        ('yard', 5, 31, 16, 9, 'training yard|dummies, racks'),
        ('house', 40, 6, 6, 5, 'house'), ('house', 48, 6, 6, 5, 'house'),
        ('house', 40, 15, 6, 5, 'house'), ('house', 48, 15, 6, 5, 'house'),
        ('building', 36, 32, 8, 6, 'armoury'), ('house', 47, 32, 6, 5, 'house'),
        ('garden', 24, 32, 8, 7, 'kitchen garden'),
    ]},
    'the Harbour': {'at': (1, 0), 'outer': 'NE', 'gate': ('E', 36), 'parts': [
        ('water', 38, 1, 21, 26, 'the basin'),
        ('pier', 38, 7, 14, 2, ''), ('pier', 38, 17, 14, 2, ''),
        ('ship', 44, 3, 8, 3, 'ship'), ('ship', 44, 20, 8, 3, 'ship'),
        ('prop', 51, 7, 1, 2, ''),
        ('street', 0, 26, 38, 3, ''), ('street', 28, 29, 4, 15, ''), ('street', 32, 1, 6, 26, 'quay'),
        ('service', 22, 12, 8, 6, 'harbour office|harbour master'),
        ('building', 3, 4, 12, 7, 'warehouse'), ('building', 3, 14, 12, 7, 'warehouse'),
        ('yard', 17, 4, 12, 5, 'crates, barrels'),
        ('building', 46, 28, 4, 4, 'lighthouse'),
        ('house', 4, 32, 6, 5, 'house'), ('house', 12, 32, 6, 5, 'house'), ('house', 36, 33, 6, 5, 'house'),
    ]},
    'the Low Town': {'at': (0, 1), 'outer': 'SW', 'gate': ('W', 22), 'parts': [
        ('street', 1, 21, 59, 3, ''), ('street', 28, 0, 4, 44, ''),
        ('service', 18, 11, 9, 6, 'inn|cook'),
        ('service', 34, 12, 6, 5, 'tailor|tailor'),
        ('service', 44, 12, 7, 5, 'carpenter|carpenter'),
        ('yard', 52, 12, 6, 5, 'timber'),
        ('service', 34, 28, 6, 5, 'alchemist|alchemist'),
        ('grave', 3, 29, 14, 11, ''),
        ('building', 11, 30, 4, 3, 'crypt'),
        ('building', 19, 31, 5, 4, 'chapel'),
        ('house', 4, 4, 6, 5, 'house'), ('house', 12, 4, 6, 5, 'house'), ('house', 4, 12, 6, 5, 'house'),
        ('house', 34, 3, 6, 5, 'house'), ('house', 44, 3, 6, 5, 'house'),
        ('house', 44, 28, 6, 5, 'house'), ('house', 52, 28, 6, 5, 'house'),
        ('garden', 44, 35, 14, 6, 'gardens, crop beds'),
    ]},
    'the High Square': {'at': (1, 1), 'outer': 'SE', 'gate': ('S', 30), 'parts': [
        ('street', 0, 21, 18, 3, ''), ('street', 28, 0, 4, 12, ''), ('street', 28, 31, 4, 13, ''),
        ('paving', 18, 12, 24, 19, ''),
        ('tree', 29, 20, 2, 2, ''),
        ('service', 23, 2, 14, 9, 'temple|healer'),
        ('service', 5, 13, 9, 6, 'bank|banker'),
        ('service', 46, 13, 8, 6, 'Dawn Shrine|pardoner'),
        ('service', 5, 26, 8, 5, 'shop|merchant'),
        ('prop', 20, 14, 2, 1, ''), ('prop', 38, 14, 2, 1, ''), ('prop', 20, 28, 2, 1, ''), ('prop', 38, 28, 2, 1, ''),
        ('prop', 25, 26, 1, 1, ''), ('prop', 33, 13, 1, 1, ''),
        ('house', 40, 3, 6, 5, 'house'), ('house', 48, 3, 6, 5, 'house'), ('house', 6, 3, 6, 5, 'house'),
        ('house', 44, 33, 6, 5, 'house'), ('house', 52, 33, 6, 5, 'house'), ('house', 5, 34, 6, 5, 'house'),
        ('garden', 46, 23, 10, 6, 'garden'),
    ]},
}

PEOPLE_AT_DOOR = True
img = Image.new('RGB', (2 * W * S + 2 * M, 2 * H * S + 2 * 40 + 110), (30, 30, 34))
d = ImageDraw.Draw(img)


def box(ox, oy, x, y, w, h, fill, outline=None):
    d.rectangle([ox + x * S, oy + y * S, ox + (x + w) * S - 1, oy + (y + h) * S - 1], fill=fill, outline=outline)


def text_c(cx, cy, s, font, fill=(245, 240, 225)):
    w = d.textlength(s, font=font)
    d.text((cx - w / 2, cy), s, font=font, fill=fill)


errors = []
for name, dist in D.items():
    cx, cy = dist['at']
    ox, oy = M + cx * W * S, 40 + cy * H * S
    box(ox, oy, 0, 0, W, H, COL['grass'])
    taken = {}
    for kind, x, y, w, h, label in dist['parts']:
        if kind not in ('street', 'water', 'paving', 'grave', 'pier'):
            for j in range(h):
                for i in range(w):
                    t = (x + i, y + j)
                    if not (0 <= t[0] < W and 0 <= t[1] < H):
                        errors.append((name, label, t, 'off map'))
                    if t in taken:
                        errors.append((name, label, t, taken[t]))
                    taken[t] = label or kind
        box(ox, oy, x, y, w, h, COL[kind], outline=(20, 20, 20) if kind in ('service', 'building', 'house') else None)
        if kind == 'tree':
            d.ellipse([ox + (x - 2) * S, oy + (y - 3) * S, ox + (x + 4) * S, oy + (y + 2) * S], fill=COL['tree'], outline=(20, 40, 20))
        if label and kind != 'tree':
            parts = label.split('|')
            text_c(ox + (x + w / 2) * S, oy + (y + h / 2) * S - (9 if len(parts) > 1 or kind != 'service' else 9), parts[0], F if kind in ('service', 'building', 'grave', 'paving', 'water') else FS)
            if kind == 'service':
                # the person at the door, just in front of the bottom middle
                px, py = ox + (x + w / 2) * S, oy + (y + h) * S + S / 2
                d.ellipse([px - 5, py - 5, px + 5, py + 5], fill=COL['person'], outline=(40, 30, 0))
                text_c(px, py + 6, parts[1], FS, fill=COL['person'])
            elif len(parts) > 1:
                text_c(ox + (x + w / 2) * S, oy + (y + h / 2) * S + 8, parts[1], FS)
    # walls on the outer sides, with the gate
    t = 1
    if 'N' in dist['outer']:
        box(ox, oy, 0, 0, W, t, COL['wall'])
    if 'S' in dist['outer']:
        box(ox, oy, 0, H - t, W, t, COL['wall'])
    if 'W' in dist['outer']:
        box(ox, oy, 0, 0, t, H, COL['wall'])
    if 'E' in dist['outer']:
        box(ox, oy, W - t, 0, t, H, COL['wall'])
    side, at = dist['gate']
    gx, gy, gw, gh = {'N': (at - 2, 0, 4, 1), 'S': (at - 2, H - 1, 4, 1), 'W': (0, at - 2, 1, 4), 'E': (W - 1, at - 2, 1, 4)}[side]
    box(ox, oy, gx, gy, gw, gh, (230, 190, 60))
    lx, ly = ox + (gx + gw / 2) * S, oy + (gy + gh / 2) * S
    lab = {'N': 'north gate', 'S': 'south gate', 'W': 'west gate', 'E': 'east gate'}[side]
    off = {'N': (0, -22), 'S': (0, 8), 'W': (-62, 22), 'E': (62, 22)}[side]
    text_c(lx + off[0], ly + off[1], lab + ' (to the moor)', FS, fill=(240, 200, 80))
    # district name
    d.rectangle([ox + 6, oy + H * S - 34 if cy == 0 else oy + 6, ox + 6 + d.textlength(name, font=FB) + 12, (oy + H * S - 6) if cy == 0 else oy + 34], fill=(20, 20, 24))
    d.text((ox + 12, (oy + H * S - 32) if cy == 0 else oy + 8), name, font=FB, fill=(250, 240, 210))

# the district seams (open streets)
d.line([M + W * S, 40, M + W * S, 40 + 2 * H * S], fill=(230, 230, 230), width=1)
d.line([M, 40 + H * S, M + 2 * W * S, 40 + H * S], fill=(230, 230, 230), width=1)

# extra marks: the Kingsmeadow path and the dock exit
ox, oy = M, 40 + H * S
box(ox, oy, 28, 43, 4, 1, (120, 200, 230))
text_c(ox + 30 * S, oy + 44 * S + 4, 'south postern: road to Kingsmeadow (training grounds)', FS, fill=(140, 210, 240))
ox, oy = M + W * S, 40
text_c(ox + 52 * S, oy + 9 * S + 4, 'dock: ships to the Strait', FS, fill=(140, 210, 240))
ox, oy = M, 40 + H * S
text_c(ox + 10 * S, oy + 37 * S, 'graveyard', F)
text_c(ox + 13 * S, oy + 33 * S + 2, 'way down to the Undercroft', FS)
ox, oy = M + W * S, 40 + H * S
text_c(ox + 30 * S, oy + 17 * S, 'the square', F)
d.text((ox + 32 * S, oy + 23 * S), 'landmark tree', font=FS, fill=(245, 240, 225))
d.text((ox + 21 * S, oy + 15 * S + 2), 'stalls', font=FS, fill=(60, 50, 30))
d.text((ox + 33 * S + 12, oy + 13 * S - 2), 'notice board', font=FS, fill=(60, 50, 30))
d.text((ox + 26 * S + 4, oy + 26 * S - 4), 'well', font=FS, fill=(60, 50, 30))

y0 = 40 + 2 * H * S + 30
legend = [('service', 'a service building; the dot is its person at the door'), ('building', 'other building'), ('house', 'house'),
          ('paving', 'paved square'), ('street', 'street'), ('prop', 'stall, well, notice board'), ('wall', 'city wall'), ((230, 190, 60), 'gate to the moor')]
x = M
for k, label in legend:
    c = COL[k] if isinstance(k, str) else k
    d.rectangle([x, y0, x + 16, y0 + 16], fill=c, outline=(10, 10, 10))
    d.text((x + 22, y0), label, font=FS, fill=(230, 225, 210))
    x += 30 + d.textlength(label, font=FS)
    if x > img.width - 260:
        x = M
        y0 += 24
d.text((M, y0 + 34), 'Thornhold, the Concord capital: four districts, each a map of 60 by 44 tiles, joined by open streets (white lines).', font=F, fill=(240, 235, 220))
d.text((M, y0 + 56), 'On the moor outside, the walled city shows four gates; each leads into the district on that side. A plan, not art: blocks and labels only.', font=F, fill=(240, 235, 220))

for e in errors:
    print('OVERLAP', e)
img.save(sys.argv[1])
print(img.size, len(errors), 'problems')
