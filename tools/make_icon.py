#!/usr/bin/env python3
"""IridiumAO icon: an iridium crystal on a shield, drawn as an SVG from code.

  python3 tools/make_icon.py samples [OUTDIR]   three versions on one sheet
  python3 tools/make_icon.py build [VARIANT]    master SVG, PNGs, .icns, .ico-free

Renders with rsvg-convert (librsvg, `brew install librsvg`), Pillow for the sheet,
iconutil (macOS) for the .icns. Output is the same every time.
"""
import math, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ICON_DIR = os.path.join(ROOT, "assets", "icon")
CHOSEN = "a"   # the owner's pick goes here

# name -> parameters
VARIANTS = {
    "a": dict(label="A  upright, cool steel, strong glow, rich facets", rich=True, lean=0, glow=0.85, width=1.0,
              steel=("#5b6678", "#1d2430", "#0d1118"), rim=("#f2f6ff", "#8f9db8"),
              crystal=("#ffffff", "#cfd8ff", "#8f7bff", "#3d5bd6", "#2a2a8c")),
    "b": dict(label="B  leaning, warm steel, faint glow", lean=-14, glow=0.35, width=1.0,
              steel=("#76695e", "#2c2520", "#141010"), rim=("#fff3df", "#b49a78"),
              crystal=("#ffffff", "#e6e0ff", "#a98cff", "#5a6be0", "#35318f")),
    "c": dict(label="C  upright, slim crystal, indigo shield, medium glow", lean=0, glow=0.6, width=0.8,
              steel=("#4a4f8a", "#1a1c40", "#0b0c1e"), rim=("#e8ecff", "#7d86c8"),
              crystal=("#ffffff", "#d9e2ff", "#9a86ff", "#4a7bff", "#2b2fa0")),
}

SHIELD = ("M 192 150 Q 512 56 832 150 L 832 520 C 832 725 680 860 512 960 "
          "C 344 860 192 725 192 520 Z")


def crystal_pts(width, lean, cx=512, cy=500):
    w = 127 * width
    pts = {"top": (0, -290), "ul": (-w, -160), "ur": (w, -160), "ll": (-w, 140),
           "lr": (w, 140), "bot": (0, 290), "mid": (0, -140), "midb": (0, 40)}
    a = math.radians(lean)
    out = {}
    for k, (x, y) in pts.items():
        out[k] = (cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a))
    return out


def rich_crystal(p, c0, cx=512, cy=500):
    """Ten facets in violet-to-silver steps, a hot core low in the crystal and
    sharp highlights on the crown. Returns SVG text."""
    w = 127 * p["width"]
    a = math.radians(p["lean"])

    def T(x, y):
        return (cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a))
    top, bot = T(0, -290), T(0, 290)
    ul, ur, ll, lr = T(-w, -160), T(w, -160), T(-w, 140), T(w, 140)
    m1, m2 = T(-w * 0.5, -165), T(w * 0.5, -165)
    ce = T(0, -135)
    b1, b2 = T(-w * 0.5, 175), T(w * 0.5, 175)
    facets = [
        ((top, ul, m1), "#ffffff"), ((top, m1, ce), "#e3e8ff"),
        ((top, ce, m2), "#b9b1ff"), ((top, m2, ur), "#8d88f2"),
        ((ul, m1, b1, ll), "#c9d0ff"), ((m1, ce, bot, b1), "#9b8cff"),
        ((ce, m2, b2, bot), "#6d6ae6"), ((m2, ur, lr, b2), "#4a55c8"),
        ((ll, b1, bot), "#6f6be0"), ((b2, lr, bot), "#33349a"),
    ]
    out = []
    out.append('<clipPath id="cc"><polygon points="%s"/></clipPath>' % P(top, ur, lr, bot, ll, ul))
    out.append('<radialGradient id="core" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffffff" stop-opacity="0.85"/>'
               '<stop offset="0.4" stop-color="#e2d8ff" stop-opacity="0.4"/><stop offset="1" stop-color="#9a86ff" stop-opacity="0"/></radialGradient>')
    for pts, col in facets:
        out.append('<polygon points="%s" fill="%s"/>' % (P(*pts), col))
    # facet edges
    for pts, _ in facets:
        out.append('<polygon points="%s" fill="none" stroke="#fff" stroke-opacity="0.35" stroke-width="3" stroke-linejoin="round"/>' % P(*pts))
    # a soft glow along the crystal's length: brightest low, fading upward
    k = T(0, 95)
    out.append('<g clip-path="url(#cc)"><ellipse cx="%.1f" cy="%.1f" rx="95" ry="230" fill="url(#core)" transform="rotate(%.1f %.1f %.1f)"/>'
               '<ellipse cx="%.1f" cy="%.1f" rx="48" ry="120" fill="url(#core)" transform="rotate(%.1f %.1f %.1f)"/></g>'
               % (k[0], k[1], p["lean"], k[0], k[1], k[0], k[1] + 10, p["lean"], k[0], k[1]))
    # sharp highlights on the top facets
    hl = (T(-w * 0.8, -150), T(-w * 0.6, -170), T(-w * 0.12, -245), T(-w * 0.3, -215))
    out.append('<polygon points="%s" fill="#fff" opacity="0.95"/>' % P(*hl))
    hl2 = (T(w * 0.2, -235), T(w * 0.42, -190), T(w * 0.34, -186), T(w * 0.14, -228))
    out.append('<polygon points="%s" fill="#fff" opacity="0.8"/>' % P(*hl2))
    out.append('<polyline points="%s" fill="none" stroke="#fff" stroke-opacity="0.9" stroke-width="8" stroke-linejoin="round"/>' % P(top, ur, lr, bot, ll, ul, top))
    t = T(-18, -225)
    out.append('<circle cx="%.1f" cy="%.1f" r="12" fill="#fff"/>' % t)
    return "\n".join(out)


def P(*ps):
    return " ".join("%.1f,%.1f" % p for p in ps)


def svg(v, small=False):
    """small: for 32 and 16 px: thicker outline, no glow, no fine facets."""
    p = VARIANTS[v]
    c = crystal_pts(p["width"] * (1.15 if small else 1.0), p["lean"])
    st, rim, cr = p["steel"], p["rim"], p["crystal"]
    rimw = 52 if small else 22
    s = []
    s.append('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">')
    s.append("<defs>")
    s.append('<linearGradient id="steel" x1="0" y1="0" x2="0.3" y2="1">'
             '<stop offset="0" stop-color="%s"/><stop offset="0.5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % st)
    s.append('<linearGradient id="rim" x1="0" y1="0" x2="1" y2="1">'
             '<stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % rim)
    s.append('<radialGradient id="glow" cx="0.5" cy="0.5" r="0.5">'
             '<stop offset="0" stop-color="#b9a6ff" stop-opacity="%.2f"/><stop offset="0.5" stop-color="#7a63ff" stop-opacity="%.2f"/>'
             '<stop offset="1" stop-color="#5a46d8" stop-opacity="0"/></radialGradient>' % (p["glow"], p["glow"] * 0.45))
    s.append('<linearGradient id="fl" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (cr[0], cr[2]))
    s.append('<linearGradient id="fr" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (cr[1], cr[3]))
    s.append('<linearGradient id="fll" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (cr[2], cr[4]))
    s.append('<linearGradient id="frl" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (cr[3], cr[4]))
    s.append('<filter id="blur" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="22"/></filter>')
    s.append('<filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="9"/></filter>')
    s.append('<clipPath id="sh"><path d="%s"/></clipPath>' % SHIELD)
    s.append("</defs>")
    # soft shadow under the shield
    s.append('<path d="%s" transform="translate(0 22)" fill="#000" opacity="0.38" filter="url(#blur)"/>' % SHIELD)
    # shield body + rim
    s.append('<path d="%s" fill="url(#steel)"/>' % SHIELD)
    if not small:
        s.append('<g clip-path="url(#sh)"><path d="M 192 150 Q 512 56 832 150 L 832 330 Q 512 230 192 330 Z" fill="#fff" opacity="0.10"/></g>')
    s.append('<path d="%s" fill="none" stroke="url(#rim)" stroke-width="%d" stroke-linejoin="round"/>' % (SHIELD, rimw))
    if not small:
        s.append('<path d="%s" fill="none" stroke="#000" stroke-opacity="0.35" stroke-width="6" transform="translate(0 0) scale(0.93) translate(37 38)"/>' % SHIELD)
    # glow
    if not small:
        s.append('<circle cx="512" cy="500" r="400" fill="url(#glow)"/>')
    # crystal shadow
    s.append('<polygon points="%s" fill="#000" opacity="0.4" filter="url(#soft)" transform="translate(10 18)"/>' %
             P(c["top"], c["ur"], c["lr"], c["bot"], c["ll"], c["ul"]))
    # facets
    if p.get("rich") and not small:
        s.append(rich_crystal(p, c))
        s.append("</svg>")
        return "\n".join(s)
    s.append('<polygon points="%s" fill="url(#fl)"/>' % P(c["top"], c["ul"], c["mid"]))
    s.append('<polygon points="%s" fill="url(#fr)"/>' % P(c["top"], c["ur"], c["mid"]))
    s.append('<polygon points="%s" fill="url(#fll)"/>' % P(c["ul"], c["mid"], c["bot"], c["ll"]))
    s.append('<polygon points="%s" fill="url(#frl)"/>' % P(c["ur"], c["mid"], c["bot"], c["lr"]))
    edge = ('#ffffff', 0.9, 14 if small else 8)
    s.append('<polygon points="%s" fill="none" stroke="%s" stroke-opacity="%.2f" stroke-width="%d" stroke-linejoin="round"/>' %
             (P(c["top"], c["ur"], c["lr"], c["bot"], c["ll"], c["ul"]), *edge))
    if not small:
        # fine facets and highlights
        s.append('<polyline points="%s" fill="none" stroke="#fff" stroke-opacity="0.55" stroke-width="5"/>' % P(c["ul"], c["mid"], c["ur"]))
        s.append('<polyline points="%s" fill="none" stroke="#fff" stroke-opacity="0.35" stroke-width="4"/>' % P(c["mid"], c["bot"]))
        s.append('<polygon points="%s" fill="#fff" opacity="0.55"/>' % P(
            (c["ul"][0] + 22 * p["width"], c["ul"][1] + 50), (c["ul"][0] + 52 * p["width"], c["ul"][1] + 40),
            (c["ll"][0] + 52 * p["width"], c["ll"][1] - 70), (c["ll"][0] + 28 * p["width"], c["ll"][1] - 60)))
        s.append('<circle cx="%.1f" cy="%.1f" r="14" fill="#fff" opacity="0.95"/>' % (c["top"][0] - 8, c["top"][1] + 52))
    s.append("</svg>")
    return "\n".join(s)


def render(svg_text, size, out_png, tmp_svg):
    with open(tmp_svg, "w") as f:
        f.write(svg_text)
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", out_png, tmp_svg], check=True)


def icon_png(v, size, out_png, tmp_dir):
    """Hand-tuned small version below 64 px."""
    render(svg(v, small=size < 64), size, out_png, os.path.join(tmp_dir, "_t.svg"))


def samples(outdir, only=None):
    from PIL import Image, ImageDraw
    os.makedirs(outdir, exist_ok=True)
    tmp = os.path.join(outdir, "_png")
    os.makedirs(tmp, exist_ok=True)
    names = list(only or VARIANTS)
    W, H = 1260, 370 * len(names) + 20
    sheet = Image.new("RGB", (W, H), (128, 128, 128))
    d = ImageDraw.Draw(sheet)
    for i, v in enumerate(names):
        ims = {}
        for sz in (1024, 128, 32, 16):
            f = os.path.join(tmp, "%s_%d.png" % (v, sz))
            icon_png(v, sz, f, tmp)
            ims[sz] = Image.open(f).convert("RGBA")
        y0 = 10 + i * 370
        for j, bg in enumerate(((244, 244, 240), (26, 28, 36))):
            x0 = 10 + j * 620
            d.rectangle([x0, y0, x0 + 610, y0 + 355], fill=bg)
            fg = (30, 30, 30) if j == 0 else (230, 230, 230)
            d.text((x0 + 8, y0 + 6), VARIANTS[v]["label"] + ("   (light)" if j == 0 else "   (dark)"), fill=fg)
            big = ims[1024].resize((320, 320), Image.LANCZOS)
            sheet.paste(big, (x0 + 10, y0 + 28), big)
            x = x0 + 345
            for sz in (128, 32, 16):
                sheet.paste(ims[sz], (x, y0 + 28), ims[sz])
                d.text((x, y0 + 28 + sz + 4), str(sz), fill=fg)
                x += sz + 24
            d.text((x0 + 10, y0 + 342), "1024 (shown at 320)", fill=fg)
    out = os.path.join(outdir, "icon_samples.png")
    sheet.save(out)
    for f in os.listdir(tmp):
        os.remove(os.path.join(tmp, f))
    os.rmdir(tmp)
    return out


def build(v):
    import shutil
    os.makedirs(ICON_DIR, exist_ok=True)
    with open(os.path.join(ICON_DIR, "icon.svg"), "w") as f:
        f.write(svg(v))
    for sz in (16, 32, 64, 128, 256, 512, 1024):
        icon_png(v, sz, os.path.join(ICON_DIR, "icon_%d.png" % sz), ICON_DIR)
    os.remove(os.path.join(ICON_DIR, "_t.svg"))
    shutil.copy(os.path.join(ICON_DIR, "icon_256.png"), os.path.join(ICON_DIR, "icon.png"))
    iset = os.path.join(ICON_DIR, "IridiumAO.iconset")
    os.makedirs(iset, exist_ok=True)
    for base in (16, 32, 128, 256, 512):
        for scale in (1, 2):
            px = base * scale
            name = "icon_%dx%d%s.png" % (base, base, "@2x" if scale == 2 else "")
            icon_png(v, px, os.path.join(iset, name), ICON_DIR)
    os.remove(os.path.join(ICON_DIR, "_t.svg"))
    subprocess.run(["iconutil", "-c", "icns", iset, "-o", os.path.join(ICON_DIR, "IridiumAO.icns")], check=True)
    shutil.rmtree(iset)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "build"
    if cmd == "samples":
        print(samples(sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "docs", "icon"), sys.argv[3].split(",") if len(sys.argv) > 3 else None))
    else:
        build(sys.argv[2] if len(sys.argv) > 2 else CHOSEN)
