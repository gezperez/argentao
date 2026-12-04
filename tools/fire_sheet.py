"""Before-and-after sheet of the fires (POLISH PO22) from tools/playtest.gd's fire_shots pictures:
python3 tools/fire_sheet.py <playtest dir> <town> <out.png>. Rows: day and night, before then after; four
pictures 0.15 s apart across."""
import glob
import os
import sys
from PIL import Image, ImageDraw

d, town, out = sys.argv[1:4]
Z = 3
BOX = (400, 120, 560, 320)


def pic(tag, kind, tod, k):
    f = glob.glob(os.path.join(d, "*_%s_%s_%s_%s_%d.png" % (tag, town, kind, tod, k)))
    return Image.open(f[0]).convert("RGB").crop(BOX).resize(((BOX[2] - BOX[0]) * Z, (BOX[3] - BOX[1]) * Z), Image.NEAREST)


w, h = (BOX[2] - BOX[0]) * Z, (BOX[3] - BOX[1]) * Z
rows = [(k, tag, tod) for k in ("torch_stand", "brazier") for tod in ("day", "night") for tag in ("before", "after")]
sheet = Image.new("RGB", (w * 4 + 10, (h + 22) * len(rows)), (12, 11, 13))
dr = ImageDraw.Draw(sheet)
for r, (kind, tag, tod) in enumerate(rows):
    dr.text((6, r * (h + 22) + 4), "%s, %s, %s" % (kind, tod, tag), fill=(232, 220, 190))
    for k in range(4):
        sheet.paste(pic(tag, kind, tod, k), (k * w + 5, r * (h + 22) + 20))
sheet.save(out)
print("wrote", out, sheet.size)
