"""Before-and-after sheets of the glow (POLISH PO22b) from tools/playtest.gd's glow_shots pictures:
python3 tools/glow_sheet.py <playtest dir> <outdir>. For each place: a still, before beside after, and a strip of
four pictures 0.15 s apart (before row, after row), cropped to the lit part of the view."""
import glob
import os
import sys
from PIL import Image, ImageDraw

d, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
VIEW = (0, 130, 964, 720)
STRIP = (330, 140, 650, 460)


def pic(tag, zone, k, box):
    f = glob.glob(os.path.join(d, "*_%s_%s_%d.png" % (tag, zone, k)))
    return Image.open(f[0]).convert("RGB").crop(box)


def label(im, text):
    ImageDraw.Draw(im).text((8, 6), text, fill=(240, 230, 200))
    return im


for zone, name in (("valemoor", "square"), ("undercroft_1", "corridor")):
    b, a = pic("before", zone, 0, VIEW), pic("after", zone, 0, VIEW)
    w, h = b.size
    sheet = Image.new("RGB", (w * 2 + 10, h), (12, 11, 13))
    sheet.paste(label(b, "%s, before" % name), (0, 0))
    sheet.paste(label(a, "%s, after" % name), (w + 10, 0))
    sheet.save(os.path.join(out, "glow_%s_still.png" % name))
    sw, sh = STRIP[2] - STRIP[0], STRIP[3] - STRIP[1]
    strip = Image.new("RGB", (sw * 4 + 15, sh * 2 + 5), (12, 11, 13))
    for k in range(4):
        strip.paste(pic("before", zone, k, STRIP), (k * (sw + 5), 0))
        strip.paste(pic("after", zone, k, STRIP), (k * (sw + 5), sh + 5))
    label(strip, "%s: before (top), after (bottom), 0.15 s apart" % name)
    strip.save(os.path.join(out, "glow_%s_strip.png" % name))
    print("wrote", name)
