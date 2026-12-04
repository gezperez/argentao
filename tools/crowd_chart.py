"""A chart of how a far walker is drawn (POLISH, SCALE 18.3 send budget): distance walked against time, one line per
run, from the TRACE line of tools/online_robot.gd (CROWD_TRACE=1 ONLINE_CROWD=1 ONLINE_BUDGET=0|1).
python3 tools/crowd_chart.py out.png "label=trace.txt" ..."""
import sys
from PIL import Image, ImageDraw

W, H, PAD = 900, 260, 40
runs = []
for arg in sys.argv[2:]:
    label, path = arg.split("=", 1)
    txt = open(path).read().split("TRACE", 1)[1].split()
    pts = [tuple(float(v) for v in t.split(":")) for t in txt]
    runs.append((label, pts))
img = Image.new("RGB", (W, (H + 10) * len(runs)), (14, 13, 15))
d = ImageDraw.Draw(img)
for r, (label, pts) in enumerate(runs):
    y0 = r * (H + 10)
    t_end = min(pts[-1][0], 3000.0)
    pts = [p for p in pts if p[0] <= t_end]
    d0 = pts[0][1]
    d_end = max(p[1] for p in pts) - d0
    d.text((PAD, y0 + 6), "%s: distance walked (px) over %.1f s" % (label, t_end / 1000.0), fill=(240, 230, 200))
    d.rectangle((PAD, y0 + 24, W - 10, y0 + H - 10), outline=(70, 66, 60))
    prev = None
    for t, dist in pts:
        x = PAD + (W - 10 - PAD) * t / t_end
        y = y0 + H - 10 - (H - 34) * (dist - d0) / max(d_end, 1.0)
        if prev:
            d.line((prev, (x, y)), fill=(255, 170, 70), width=2)
        prev = (x, y)
img.save(sys.argv[1])
print("wrote", sys.argv[1], img.size)
