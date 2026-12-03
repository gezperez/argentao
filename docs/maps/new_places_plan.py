"""MAPS step 7: plan pictures of the first two new places (blocks and labels only, not art).
python3 docs/maps/new_places_plan.py docs/maps/new-places-plan.png"""
import sys
from PIL import Image, ImageDraw, ImageFont

W, H, S = 48, 40, 12
F = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 14)
FB = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 19)
FS = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 11)
COL = {'room': (78, 70, 62), 'water': (44, 78, 104), 'boss': (120, 52, 46), 'den': (96, 80, 52), 'vault': (88, 84, 96),
       'walk': (120, 96, 66), 'stairs': (210, 200, 90), 'entry': (120, 200, 230)}

# Each floor: title, theme line, parts (kind, x, y, w, h, label, creatures), corridors [(x0,y0,x1,y1)].
FLOORS = [
    ('The Undercroft, floor 1: the Sewers (15-19)', 'sewer: water channels down the long tunnels, walkways beside them; wall torches at the junctions only', [
        ('stairs', 4, 3, 3, 2, 'up: the crypt in Thornhold', ''),
        ('room', 2, 6, 9, 6, 'cistern', 'sewer rats'),
        ('room', 18, 4, 10, 7, 'rat nests', 'sewer rats, bone rats'),
        ('den', 34, 3, 11, 8, "smugglers' den", 'smugglers, a fence (merchant)'),
        ('room', 3, 24, 9, 7, 'outfall', 'bog slimes'),
        ('room', 20, 20, 9, 7, 'sluice room', 'sewer rats, marsh vipers'),
        ('room', 34, 26, 10, 8, 'old drain', 'bog slimes, bone rats'),
        ('stairs', 38, 35, 3, 2, 'down', ''),
    ], [(6, 12, 6, 24, 'water'), (11, 8, 18, 8, 'water'), (28, 7, 34, 7, 'walk'), (23, 11, 23, 20, 'water'), (29, 23, 34, 28, 'water'), (12, 27, 20, 23, 'walk'), (39, 11, 39, 26, 'walk')]),
    ('The Undercroft, floor 2: the Old Vaults (18-22)', 'crypt: the city\'s first burials; braziers in the halls, coffins and urns, a sealed vault', [
        ('stairs', 4, 3, 3, 2, 'up', ''),
        ('vault', 2, 6, 10, 7, 'ossuary', 'skeletons, bone rats'),
        ('vault', 18, 3, 12, 8, 'hall of names', 'skeletons'),
        ('vault', 36, 4, 9, 8, 'sealed vault', 'a vault guard (mini-boss); the coffer'),
        ('vault', 3, 22, 10, 8, 'chapel of bones', 'ghouls (few), skeletons'),
        ('boss', 22, 22, 16, 12, "the Gutter King's court", 'the Gutter King + rats'),
    ], [(7, 13, 7, 22, 'walk'), (12, 9, 18, 9, 'walk'), (30, 7, 36, 7, 'walk'), (24, 11, 24, 22, 'walk'), (13, 26, 22, 26, 'walk')]),
    ('The Bog Warrens, floor 1: the Drowned Ways (20-25)', 'marsh: pools that block, boardwalks across them, reeds; marsh wisps give the only light', [
        ('entry', 9, 2, 3, 2, 'entrance A (north Mirefen)', ''),
        ('entry', 38, 36, 3, 2, 'entrance B (south Mirefen)', ''),
        ('water', 10, 8, 12, 9, 'the black pool', 'bull toads'),
        ('room', 2, 6, 7, 6, 'reed bank', 'marsh vipers'),
        ('room', 25, 3, 10, 7, 'sunk hamlet', 'ghouls (the drowned)'),
        ('water', 26, 14, 14, 10, 'the mire', 'bog slimes, marsh wisps'),
        ('room', 4, 26, 10, 8, 'toad hollow', 'bull toads, marsh vipers'),
        ('room', 32, 27, 9, 7, 'wisp light', 'marsh wisps'),
        ('stairs', 18, 34, 3, 2, 'down', ''),
    ], [(10, 4, 10, 5, 'walk'), (6, 5, 10, 5, 'walk'), (9, 12, 10, 12, 'walk'), (22, 12, 26, 12, 'walk'), (30, 10, 30, 14, 'walk'), (40, 19, 44, 19, 'walk'), (44, 19, 44, 37, 'walk'), (41, 37, 44, 37, 'walk'), (9, 17, 9, 26, 'walk'), (14, 30, 32, 30, 'walk'), (19, 30, 19, 34, 'walk')]),
    ('The Bog Warrens, floor 2: Nettle\'s Hollow (24-28)', 'marsh, deeper: a root-choked hollow, fungi and webs, the witch\'s hut on an island', [
        ('stairs', 18, 2, 3, 2, 'up', ''),
        ('room', 12, 5, 14, 7, 'the root gate', 'ghouls, marsh wisps'),
        ('room', 2, 16, 10, 9, 'the drying racks', 'bog hags (new)'),
        ('room', 34, 14, 11, 9, 'the toad pens', 'bull toads, bog slimes'),
        ('water', 15, 20, 18, 14, 'the still water', ''),
        ('walk', 23, 20, 2, 4, '', ''),
        ('boss', 18, 24, 12, 6, "Nettle's hut", 'Old Nettle, the bog witch'),
    ], [(19, 12, 19, 20, 'walk'), (12, 20, 15, 20, 'walk'), (33, 18, 34, 18, 'walk'), (24, 20, 24, 24, 'walk')]),
]

PW, PH = W * S, H * S + 70
img = Image.new('RGB', (PW * 2 + 30, PH * 2 + 120), (28, 28, 32))
d = ImageDraw.Draw(img)


def tc(cx, y, s, font, fill=(242, 236, 220)):
    d.text((cx - d.textlength(s, font=font) / 2, y), s, font=font, fill=fill)


for i, (title, theme, parts, links) in enumerate(FLOORS):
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
        else:
            tc(cx, y0 + (y + h / 2) * S - 14, label, F)
            if who:
                tc(cx, y0 + (y + h / 2) * S + 4, who, FS, fill=(250, 220, 120))

ly = 2 * (PH + 10) + 14
items = [('room', 'room'), ('den', 'den'), ('vault', 'vault hall'), ('boss', "boss's room"), ('water', 'water (blocks; channels and pools)'),
         ('walk', 'tunnel or boardwalk'), ('stairs', 'stairs'), ('entry', 'entrance from the area')]
x = 10
for k, t in items:
    d.rectangle([x, ly, x + 16, ly + 16], fill=COL[k], outline=(0, 0, 0))
    d.text((x + 22, ly), t, font=FS, fill=(230, 225, 210))
    x += 34 + d.textlength(t, font=FS)
d.text((10, ly + 28), 'A plan of rooms and who lives there; the generator lays the real floors (48 by 40 tiles). Yellow: the creatures. Names are ours.', font=F, fill=(240, 234, 218))
d.text((10, ly + 50), 'New creatures for line B to draw later: sewer rat (or a tint of the giant rat), vault guard, the Gutter King; bog hag, Old Nettle.', font=F, fill=(240, 234, 218))
img.save(sys.argv[1])
print(img.size)
