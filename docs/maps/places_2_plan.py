"""MAPS step 7: plan pictures of the next new places (blocks and labels only, not art).
python3 docs/maps/places_2_plan.py docs/maps/places-2-plan.png"""
import sys
from PIL import Image, ImageDraw, ImageFont

W, H, S = 48, 40, 12
F = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 14)
FB = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 19)
FS = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 11)
COL = {'room': (78, 70, 62), 'water': (44, 78, 104), 'boss': (120, 52, 46), 'den': (96, 80, 52), 'vault': (88, 84, 96),
       'walk': (120, 96, 66), 'stairs': (210, 200, 90), 'entry': (120, 200, 230), 'land': (88, 108, 64), 'sand': (190, 170, 120),
       'town': (150, 136, 110), 'sea': (36, 64, 92), 'wreck': (110, 86, 60)}

PANELS = [
    ("The Wreckers' Cave, floor 1: the Sea Caves (18-25)", 'sea cave: tide pools that block, wrecked hulls, wall torches where the wreckers live', [
        ('entry', 10, 2, 3, 2, 'entrance (Wreckers\' Strand cliffs)', ''),
        ('room', 2, 5, 9, 7, 'the tide mouth', 'tide crabs'),
        ('water', 15, 3, 11, 8, 'the tide pool', 'tide crabs'),
        ('wreck', 30, 3, 14, 8, 'the hulk', 'wreck looters, smugglers'),
        ('room', 4, 20, 10, 8, 'the salt store', 'smugglers'),
        ('den', 20, 18, 12, 9, 'the lantern room', 'wreck looters'),
        ('room', 35, 22, 10, 8, 'the drowned gallery', 'ghouls (the drowned)'),
        ('stairs', 38, 34, 3, 2, 'down', ''),
    ], [(11, 4, 11, 5, 'walk'), (6, 12, 6, 20, 'walk'), (11, 8, 15, 8, 'walk'), (26, 7, 30, 7, 'walk'), (14, 24, 20, 24, 'walk'), (32, 23, 35, 25, 'walk'), (39, 30, 39, 34, 'walk'), (36, 11, 36, 22, 'walk')]),
    ("The Wreckers' Cave, floor 2: the Wreckers' Hall (22-31)", "their hall and hoard: crates, barrels and plunder; the false lights burn here", [
        ('stairs', 4, 3, 3, 2, 'up', ''),
        ('room', 2, 6, 10, 7, 'the landing', 'wreck looters'),
        ('den', 17, 3, 12, 8, 'the plunder hold', 'wreck looters, drowned sailors'),
        ('water', 33, 4, 12, 9, 'the sea door', 'drowned sailors'),
        ('den', 3, 22, 11, 8, 'the rope walk', 'drowned sailors'),
        ('boss', 20, 20, 18, 14, "the Lamplighter's hall", 'the Lamplighter + her looters'),
    ], [(7, 13, 7, 22, 'walk'), (12, 9, 17, 9, 'walk'), (29, 7, 33, 7, 'walk'), (24, 11, 24, 20, 'walk'), (14, 26, 20, 26, 'walk')]),
    ('The Coiled Temple, floor 1: the Sunken Nave (28-33)', 'sunken temple: pillars standing in shallow pools, braziers, urns; serpent carvings', [
        ('entry', 21, 2, 3, 2, 'entrance (the Outer Shoals)', ''),
        ('vault', 16, 5, 14, 8, 'the drowned porch', 'coilkin'),
        ('water', 3, 6, 9, 8, 'the font', 'sand cobras'),
        ('vault', 34, 6, 11, 8, 'the shed skins', 'coilkin, sand cobras'),
        ('vault', 4, 22, 11, 9, 'the choir', 'coil priestesses'),
        ('vault', 18, 20, 12, 9, 'the nave', 'coilkin, coil priestesses'),
        ('vault', 34, 24, 10, 8, 'the vestry', 'coil priestesses'),
        ('stairs', 23, 33, 3, 2, 'down', ''),
    ], [(22, 4, 22, 5, 'walk'), (12, 9, 16, 9, 'walk'), (30, 9, 34, 9, 'walk'), (23, 13, 23, 20, 'walk'), (15, 25, 18, 25, 'walk'), (30, 26, 34, 26, 'walk'), (24, 29, 24, 33, 'walk')]),
    ('The Coiled Temple, floor 2: the Coil (32-37)', 'the inner temple winds inward to the Queen\'s pool', [
        ('stairs', 22, 2, 3, 2, 'up', ''),
        ('vault', 14, 5, 20, 5, 'the outer coil', 'coilkin, basilisks'),
        ('vault', 3, 12, 8, 16, 'the west coil', 'coil priestesses'),
        ('vault', 37, 12, 8, 16, 'the east coil', 'basilisks'),
        ('water', 15, 15, 18, 15, "the Queen's pool", ''),
        ('walk', 11, 22, 7, 2, '', ''), ('walk', 30, 22, 7, 2, '', ''),
        ('boss', 18, 19, 12, 8, "the Coiled Queen's dais", 'the Coiled Queen'),
    ], [(23, 4, 23, 5, 'walk'), (11, 7, 14, 7, 'walk'), (34, 7, 40, 7, 'walk'), (7, 7, 7, 12, 'walk'), (40, 7, 40, 12, 'walk'), (11, 22, 15, 22, 'walk'), (33, 22, 37, 22, 'walk')]),
]

PW, PH = W * S, H * S + 70
img = Image.new('RGB', (PW * 2 + 30, PH * 3 + 150), (28, 28, 32))
d = ImageDraw.Draw(img)


def tc(cx, y, s, font, fill=(242, 236, 220)):
    d.text((cx - d.textlength(s, font=font) / 2, y), s, font=font, fill=fill)


def panel(i, title, theme, parts, links):
    ox = 10 + (i % 2) * (PW + 10)
    oy = 10 + (i // 2) * (PH + 10)
    d.rectangle([ox, oy + 50, ox + PW - 1, oy + 50 + H * S - 1], fill=(18, 18, 20))
    d.text((ox, oy), title, font=FB, fill=(250, 240, 210))
    d.text((ox, oy + 26), theme, font=FS, fill=(200, 196, 180))
    y0 = oy + 50
    for x0, y_0, x1, y1, kind in links:
        d.line([ox + (x0 + 0.5) * S, y0 + (y_0 + 0.5) * S, ox + (x1 + 0.5) * S, y0 + (y1 + 0.5) * S], fill=COL[kind], width=S - 2)
    for kind, x, y, w, h, label, who in parts:
        d.rectangle([ox + x * S, y0 + y * S, ox + (x + w) * S - 1, y0 + (y + h) * S - 1], fill=COL[kind], outline=(10, 10, 10))
        cx = ox + (x + w / 2) * S
        if kind in ('stairs', 'entry'):
            tc(cx, y0 + (y + h) * S + 2, label, FS, fill=COL[kind])
        elif label:
            tc(cx, y0 + (y + h / 2) * S - 14, label, F)
            if who:
                tc(cx, y0 + (y + h / 2) * S + 4, who, FS, fill=(250, 220, 120))


for i, p in enumerate(PANELS):
    panel(i, *p)

# The Shoal Isles: a landmass of two areas in the Strait, by ship.
panel(4, 'The Shoal Isles (24-32): two areas, by ship', 'a new landmass, sailed to from Saltmere and Thornhold; Gullhaven is free, a fishing port', [
    ('sea', 0, 0, 48, 40, '', ''),
    ('land', 2, 6, 21, 28, '', ''), ('sand', 2, 30, 21, 4, '', ''),
    ('land', 25, 8, 21, 24, '', ''), ('sand', 25, 8, 21, 3, '', ''),
    ('sand', 23, 16, 2, 4, '', ''),
    ('town', 7, 14, 11, 8, 'Gullhaven', 'harbour master, merchant (fishing), banker, healer, cook'),
    ('walk', 12, 22, 2, 8, '', ''),
    ('entry', 11, 34, 4, 2, 'dock: ships to the Strait', ''),
    ('room', 4, 24, 7, 4, 'gull cliffs', 'gull harpies'),
    ('room', 16, 7, 6, 5, 'the flats', 'shoal crabs'),
    ('room', 28, 13, 8, 6, 'the reef wall', 'shoal crabs, coilkin raiders'),
    ('vault', 36, 22, 8, 7, 'the temple steps', 'coilkin'),
    ('entry', 39, 29, 3, 2, 'the Coiled Temple', ''),
], [(23, 18, 25, 18, 'walk')])
d.text((10 + PW + 10, 10 + 2 * (PH + 10)), 'Gullhaven Isle (west, 24-28) and the Outer Shoals', font=FB, fill=(250, 240, 210))
d.text((10 + PW + 10, 10 + 2 * (PH + 10) + 26), '(east, 28-32), joined edge to edge across a sand bar.', font=FB, fill=(250, 240, 210))
d.text((10 + PW + 10, 10 + 2 * (PH + 10) + 70), 'New creatures for line B to draw later:', font=F, fill=(240, 234, 218))
for k, line in enumerate(['tide crab (24), wreck looter (22), drowned sailor (26),', 'the Lamplighter (30, boss);',
                          'shoal crab (26), gull harpy (28), coilkin (28),', 'coil priestess (32), the Coiled Queen (36, boss).',
                          '', 'Existing: smuggler, ghoul, sand cobra, basilisk.']):
    d.text((10 + PW + 10, 10 + 2 * (PH + 10) + 96 + k * 22), line, font=F, fill=(250, 220, 120) if line.startswith(('tide', 'the L', 'shoal', 'coil')) else (240, 234, 218))

ly = 3 * (PH + 10) + 14
items = [('room', 'room'), ('den', 'den or hold'), ('vault', 'temple hall'), ('wreck', 'wrecked hull'), ('boss', "boss's room"),
         ('water', 'water (blocks)'), ('walk', 'tunnel or path'), ('stairs', 'stairs'), ('entry', 'way in')]
x = 10
for k, t in items:
    d.rectangle([x, ly, x + 16, ly + 16], fill=COL[k], outline=(0, 0, 0))
    d.text((x + 22, ly), t, font=FS, fill=(230, 225, 210))
    x += 34 + d.textlength(t, font=FS)
d.text((10, ly + 28), 'A plan of rooms and who lives there; the generator lays the real floors (48 by 40 tiles). Yellow: the creatures. Names are ours.', font=F, fill=(240, 234, 218))
img.save(sys.argv[1])
print(img.size)
