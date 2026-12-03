"""The recipes: one function per look, per slot (docs/GEAR_ART.md 8.1).

A recipe takes a pose `s` (which way the figure faces and which step of the
walk it is on) and returns a Part: rounded forms with materials, trim rules
and a few pixels set by hand. Every position must come from `s`, never from
fixed numbers, so the one recipe gives every direction, step and body.

To add a look: write its function here, add it to LOOKS under its slot, then
    python3 tools/gear_art.py render <slot> <look>
The skill in .claude/skills/gear-art/SKILL.md walks through the whole job.
"""
import math
from gear_sample import (Part, MAT, W, H, ramp, ell, tube, slab, bar, path, kite, cut, limbs2,
                         knight_body, head_soft, helm_soft, shield2, sword2)

# Materials the build list (docs/GEAR_BUILD.md) needs that the library does not
# have yet: seven tones dark to light, shine, dither, texture, as in MAT.
MAT.setdefault("shadow", (ramp("08060c", "120c1a", "1c1428", "281e38", "362a4a", "4a3a60", "64507c"), 0.2, 0.9, None))
MAT.setdefault("ashwood", (ramp("2a2418", "463e2c", "665c44", "877c60", "a89c7e", "c6bc9e", "e0d8bc"), 0.1, 0.9, "grain"))
MAT.setdefault("darkwood", (ramp("0a0604", "160e08", "22160c", "302014", "402c1c", "523a26", "684c32"), 0.15, 0.9, "grain"))
MAT.setdefault("scalemail", (ramp("141210", "26221c", "3e3830", "5a5246", "7c7262", "a09682", "c8bea8"), 0.5, 1.0, "scale"))
MAT.setdefault("silk", (ramp("3e3a48", "5e5a6a", "827e90", "a8a4b6", "c8c4d6", "e2def0", "f8f6ff"), 0.6, 0.6, "fold"))
MAT.setdefault("dawn", (ramp("2e2414", "5a4a2c", "8e7a52", "bfae84", "e0d4b0", "f4ecd6", "fffcf0"), 0.9, 0.6, None))
MAT.setdefault("hair_blond", (ramp("2a1e0a", "4e3a14", "7a5e24", "a8863a", "cca85a", "e4c880", "f6e4b0"), 0.2, 0.9, "fur"))
MAT.setdefault("hair_black", (ramp("060608", "0e0e12", "18181e", "24242c", "32323c", "44444e", "5a5a66"), 0.3, 0.9, "fur"))
MAT.setdefault("_white", ([(240, 240, 236)] * 7, 0, 0, None))     # the eyes' glint, as head_soft sets it
MAT.setdefault("rune", (ramp("041a24", "0a3444", "125a70", "1e88a0", "3cbcd0", "86e8f0", "e0fcff"), 1.0, 0.5, None))
# batch Q: the armies' metals as rings, and their leathers
MAT.setdefault("dawnmail", (ramp("201606", "42300e", "6c5420", "9a7e3c", "c4a862", "e2cc8e", "f8ecc4"), 0.3, 1.0, "mail"))
MAT.setdefault("ashmail", (ramp("0a080a", "161214", "241e20", "342c2e", "4a3e40", "625456", "806e6e"), 0.3, 1.0, "mail"))
MAT.setdefault("dawnhide", (ramp("2c2010", "503a1c", "7a5c2c", "a48242", "c8a660", "e2c886", "f4e4b4"), 0.15, 0.9, None))
# batch R: the bosses' matter
MAT.setdefault("sand", (ramp("2e2416", "54442a", "7e6a44", "a69064", "c8b488", "e2d2aa", "f6ecd0"), 0.1, 0.8, "fold"))
MAT.setdefault("turquoise", (ramp("04201e", "08403a", "106a5e", "1c9686", "38bca8", "78dccb", "c8f6ec"), 1.0, 0.4, None))
MAT.setdefault("obsidian", (ramp("050308", "0c0812", "160e20", "22162e", "342244", "5a3c72", "a080c8"), 1.0, 0.5, None))
MAT.setdefault("amethyst", (ramp("1a0628", "360c50", "561878", "7a2ca0", "a04cc8", "c47ee4", "ecc8fa"), 1.0, 0.4, None))
MAT.setdefault("rime", (ramp("10283a", "1e4660", "32688a", "5290b4", "7cb8d8", "b0dcf0", "eefaff"), 0.9, 0.6, None))
MAT.setdefault("wyrmscale", (ramp("0c2236", "163a58", "245a80", "3a7ea6", "5ea2c8", "90c6e2", "cceaf8"), 0.6, 1.0, "scale"))
MAT.setdefault("ashscale", (ramp("141010", "261e1c", "3a302c", "524640", "6e605a", "8e8078", "b4a8a0"), 0.4, 1.0, "scale"))
MAT.setdefault("abyss", (ramp("040a16", "081428", "0e2240", "163458", "22486e", "345e86", "5078a0"), 0.3, 1.0, "scale"))
MAT.setdefault("seafoam", (ramp("1a2c30", "30484c", "4c686a", "6c8a8a", "90acaa", "b8d0cc", "e0f0ec"), 0.2, 0.8, None))
MAT.setdefault("pearl", (ramp("3a3446", "5e5670", "8a82a0", "b4aec8", "d6d0e4", "eeeaf6", "ffffff"), 1.0, 0.5, None))
MAT.setdefault("char", (ramp("060505", "0e0c0b", "181514", "24201e", "322c2a", "443c38", "5a504a"), 0.1, 0.8, "fold"))
MAT.setdefault("wine", (ramp("1a0410", "340a1e", "52122e", "701c40", "902a52", "b04468", "d07088"), 0.2, 0.8, "fold"))
# the creatures' signatures (GEAR_BUILD S to U)
MAT.setdefault("chitin", (ramp("08060a", "141018", "201a26", "302638", "44364c", "5e4c66", "806c88"), 0.7, 0.6, None))
MAT.setdefault("stalkerfur", (ramp("2a1606", "4c280c", "744014", "9a5c1e", "bc7a2c", "d89c48", "eec27a"), 0.0, 1.0, "fur"))
MAT.setdefault("wisp", (ramp("0e2a1c", "1c4a32", "2e704c", "4c9a6c", "78c494", "aee6c0", "e6fff0"), 1.0, 0.4, None))
MAT.setdefault("thornwood", (ramp("0c1006", "18200c", "263214", "38461c", "4e5e28", "687a38", "88984e"), 0.1, 0.9, "grain"))
MAT.setdefault("carapace", (ramp("10120a", "222614", "383e20", "50582e", "6c7440", "8c9258", "b4b67c"), 0.8, 0.6, None))
MAT.setdefault("gel", (ramp("1a3a50", "2c5a78", "4480a0", "64a6c4", "8ccae0", "b8e4f4", "eefcff"), 0.9, 0.5, None))
MAT.setdefault("gravestone", (ramp("16181a", "282c2e", "3e4244", "565c5c", "727876", "929894", "b8bcb6"), 0.1, 0.9, None))
MAT.setdefault("shell", (ramp("3a0e08", "661a10", "942c1a", "bc4428", "dc6640", "f08e64", "fcbc98"), 0.6, 0.6, None))
MAT.setdefault("toadskin", (ramp("0e1608", "1c2a0e", "2e4216", "425c20", "5a782e", "789844", "9eb866"), 0.3, 0.9, None))
MAT.setdefault("amber", (ramp("2a1802", "583206", "8c560c", "be8216", "e2ac2c", "f6d464", "fff4b8"), 1.0, 0.4, None))
MAT.setdefault("salamander", (ramp("2a0a04", "521408", "84240c", "b23a12", "d8581e", "f07e34", "fcae62"), 0.5, 0.7, None))
MAT.setdefault("greypelt", (ramp("1a1a1c", "2e2e32", "46464a", "606064", "7e7e80", "a0a0a0", "c6c6c4"), 0.0, 1.0, "fur"))
MAT.setdefault("sirenscale", (ramp("06201e", "0c3834", "14524c", "207068", "348e84", "56b0a4", "8ad4c8"), 0.6, 1.0, "scale"))
MAT.setdefault("drakescale", (ramp("1e0604", "3c0e08", "62180e", "8a2616", "b03a20", "cc5a34", "e88452"), 0.5, 1.0, "scale"))
MAT.setdefault("golemstone", (ramp("1c1a18", "302d2a", "46423e", "5e5954", "7a746e", "9a948c", "bcb6ac"), 0.1, 0.9, None))
MAT.setdefault("shroud", (ramp("2a2c36", "464a58", "686e7e", "8e94a4", "b4bac8", "d6dae4", "f4f6fa"), 0.1, 0.7, "fold"))
MAT.setdefault("mithrilmail", (ramp("1c2630", "36485a", "587088", "80a0b8", "a8c8dc", "d0e6f2", "f4fcff"), 0.3, 1.0, "mail"))
MAT.setdefault("bronze", (ramp("201208", "3e2410", "62391a", "86522a", "a8703e", "c8925a", "e2b884"), 0.8, 0.6, None))
MAT.setdefault("copper", (ramp("260c06", "4a1a0c", "763016", "9e4824", "c26838", "dc8c58", "f0b488"), 0.8, 0.6, None))
MAT.setdefault("yew", (ramp("1a0806", "32120a", "4e1e10", "6c2e18", "8c4424", "aa5e36", "c67e50"), 0.1, 0.9, "grain"))
MAT.setdefault("horn", (ramp("0e0a08", "1c1410", "2c2018", "3e3022", "544430", "6e5c44", "8e7a5e"), 0.5, 0.7, None))
MAT.setdefault("boiled", (ramp("1e0c06", "38180c", "562612", "74381c", "925028", "ae6c3c", "c88c58"), 0.3, 0.9, None))
MAT.setdefault("wool", (ramp("201c18", "3a342c", "564e44", "726a5e", "908878", "aea696", "ccc4b4"), 0.0, 0.9, "fold"))
MAT.setdefault("tideglass", (ramp("0a2a2a", "145048", "22786a", "3aa090", "62c4b0", "9ce4d4", "dcfff6"), 1.0, 0.4, None))
MAT.setdefault("ashhide", (ramp("0a0605", "150d09", "22150e", "301e15", "40291c", "543726", "6c4832"), 0.15, 0.9, None))


def bare(s, skin="skin_soft"):
    """No armour: the body in its underclothes. The base every look is checked against."""
    p = Part()
    cx = s["cx"]
    if s["facing"] == "right":
        for name, kx, ky, fx, fy in s["side_legs"]:
            p.add("thigh" + name, skin, tube(cx + (0.4 if name == "near" else -0.4), kx, s["hip"] - 6, ky, 3.2, 2.8))
            p.add("shin" + name, skin, tube(kx, fx, ky, fy - 1, 2.8, 2.2))
            p.add("foot" + name, skin, ell(fx + 1.5, fy + 0.5, 4.2, 2.3))
        p.add("torso", skin, tube(cx + 0.4, cx, s["sh"], s["waist"], 5.2, 4.6, 1.2))
        p.add("shorts", "undyed", tube(cx, cx + 0.2, s["waist"] - 1, s["hip"] + 1, 5.0, 5.6, 1.3))
        ex, ey = s["elbow"]
        name, sx, hx, hy = s["arms"][0]
        p.add("upper", skin, tube(sx, ex, s["sh"] + 1, ey, 2.8, 2.5, 1.3))
        p.add("fore", skin, tube(ex, hx, ey, hy - 1.2, 2.5, 2.1, 1.3))
        p.add("hand", skin, ell(hx, hy, 2.6, 2.6, 1.4))
        return p
    limbs2(p, s, skin, skin, skin, skin)
    p.add("torso", skin, tube(cx, cx, s["sh"], s["waist"], s["sh_w"] - 0.6, s["waist_w"], 1.2))
    p.add("shorts", "undyed", tube(cx, cx, s["waist"] - 1, s["hip"] + 1, s["waist_w"] + 0.3, s["hip_w"] - 0.6, 1.3))
    return p


def cap_leather(s, leather="leather", band="iron", seam="dleather"):
    """A plain leather cap: a soft crown down to the brow, an iron band, a seam over the top (GEAR_ART 5.3, cap)."""
    p = Part()
    cx, cy, f = s["cx"], s["head"], s["facing"]
    if f == "up":
        p.add("crown", leather, ell(cx, cy - 1.0, 7.0, 8.0, 1.6))
        p.add("nape", leather, ell(cx, cy + 4.6, 5.8, 3.2, 1.3))
        return p
    if f == "right":
        p.add("crown", leather,
              cut(ell(cx - 0.4, cy - 2.8, 7.2, 6.8, 1.6), ell(cx + 6.0, cy + 4.0, 3.6, 4.6)),
              lambda x, y, h: band if abs(y - (cy - 3.4)) < 0.7 else None)
        p.add("nape", leather, ell(cx - 4.6, cy + 1.6, 2.8, 4.2, 1.3))
        return p
    p.add("crown", leather,
          cut(ell(cx, cy - 2.8, 7.0, 6.8, 1.6), ell(cx, cy + 4.4, 5.2, 4.6)),
          lambda x, y, h: band if abs(y - (cy - 3.4)) < 0.7
          else (seam if abs(x - cx) < 0.6 and y < cy - 5 else None))
    return p


def sword_one(s, blade="steel", guard="brass", grip="leather", length=29.0, half=2.6,
              guard_w=5.2, pommel=None, gem=None, notches=(), rust=None, runes=0, rune_pommel=False,
              fuller=None):
    """A one-handed sword in the main hand: sword2's shape, with what its variants need.

    notches: places along the blade (0 at the guard, 1 at the point) where the
    edge is bitten; rust: a material for blotches on the blade; runes: how many
    rune pixels down the middle of the blade; gem: a gem in the pommel.
    """
    p = Part()
    hx, hy = s["main"]
    f = s["facing"]
    lean = {"down": -6.5, "up": 6.5, "right": 7.5}[f]
    length = min(length, H - 3.0 - hy)       # the point stays inside the frame on every body and step
    tipx, tipy = hx + lean, hy + length
    L = math.hypot(tipx - hx, tipy - hy)
    ux, uy = (tipx - hx) / L, (tipy - hy) / L
    nx, ny = -uy, ux                          # across the blade, toward its outer edge
    bx0, by0 = hx + ux * 2.2, hy + uy * 2.2
    along = lambda t: (bx0 + (tipx - bx0) * t, by0 + (tipy - by0) * t)
    form = bar(bx0, by0, tipx, tipy, half, 2.4, 0.3)
    for t in notches:
        x, y = along(t)
        form = cut(form, ell(x + nx * half * 0.95, y + ny * half * 0.95, 1.5, 1.5))
    def trim(x, y, h):
        # distance across the blade from its middle line, and how far along it
        a = (x - bx0) * ux + (y - by0) * uy
        c = abs((x - bx0) * nx + (y - by0) * ny)
        if fuller and c < 0.55 and 1.0 < a < L * 0.62:
            return fuller
        if rust and (int(x * 1.6) * 7 + int(y * 1.4) * 5) % 7 in (0, 3):
            return rust
        return None
    p.add("blade", blade, form, trim)
    p.add("guard", guard, bar(hx + ux * 2.0 + uy * guard_w, hy + uy * 2.0 - ux * guard_w,
                              hx + ux * 2.0 - uy * guard_w, hy + uy * 2.0 + ux * guard_w, 1.3, 2.5))
    p.add("grip", grip, bar(hx - ux * 4.5, hy - uy * 4.5, hx + ux * 2.0, hy + uy * 2.0, 1.0, 2.45))
    p.add("pommel", pommel or guard, ell(hx - ux * 5.2, hy - uy * 5.2, 1.6, 1.6, 2.6))
    if gem:
        p.px(hx - ux * 5.2, hy - uy * 5.2, gem, 5)
    if rune_pommel:
        p.px(hx - ux * 5.2, hy - uy * 5.2, "rune", 5)
    for i in range(runes):
        x, y = along(0.22 + 0.22 * i)
        p.px(x, y, "rune", 5)
    p.anchors["pommel"] = (hx - ux * 5.2, hy - uy * 5.2)
    p.anchors["guard"] = (hx + ux * 2.0, hy + uy * 2.0)
    return p


def _short_blade(p, s, hx, hy, lean, name, blade, guard, grip, length, half, guard_w,
                 curve, rune, hole=None, pommel=None, gem=None):
    """One short blade held point-down at (hx, hy); `curve` bends it outward, `hole` hides it behind the body."""
    length = min(length, H - 3.0 - hy)
    dx, dy = lean * length / 29.0, length
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux                         # across the blade ...
    if (nx < 0) != (lean < 0):               # ... toward the outside, the way it leans
        nx, ny = -nx, -ny
    pts = []
    for i in range(6):
        t = i / 5.0
        a = 1.8 + (L - 1.8) * t
        bend = curve * t * t
        pts.append((hx + ux * a + nx * bend, hy + uy * a + ny * bend))
    keep = (lambda f: cut(f, hole)) if hole else (lambda f: f)
    p.add(name + "blade", blade, keep(path(pts, half, 2.4, 0.4)))
    p.add(name + "guard", guard, keep(bar(hx + ux * 1.6 + uy * guard_w, hy + uy * 1.6 - ux * guard_w,
                                          hx + ux * 1.6 - uy * guard_w, hy + uy * 1.6 + ux * guard_w, 1.1, 2.5)))
    p.add(name + "grip", grip, keep(bar(hx - ux * 3.2, hy - uy * 3.2, hx + ux * 1.6, hy + uy * 1.6, 0.95, 2.45)))
    p.add(name + "pommel", pommel or guard, keep(ell(hx - ux * 3.6, hy - uy * 3.6, 1.3, 1.3, 2.6)))
    if gem and not hole:
        p.px(hx - ux * 3.6, hy - uy * 3.6, gem, 5)
    if not name:
        p.anchors["guard"] = (hx + ux * 1.6, hy + uy * 1.6)
    if rune:
        x, y = pts[2]
        if not hole or hole(x + 0.5, y + 0.5) < 0:
            p.px(x, y, "rune", 5)


def dagger_soft(s, blade="iron", guard="iron", grip="leather", length=12.0, half=2.4, guard_w=3.2,
                curve=0.0, twin=False, rune=False, pommel=None, gem=None):
    """A short blade in the main hand (GEAR_BUILD B); `twin` puts a second one in the off hand."""
    p = Part()
    f, cx = s["facing"], s["cx"]
    if twin:
        ox, oy = s["off"]
        if f == "right":
            # the far hand is behind the body: only what sticks out behind the back shows
            hole = tube(cx, cx, s["sh"] - 2, s["hip"] + 3, s["sh_w"] + 0.8, s["hip_w"] + 0.6)
            _short_blade(p, s, ox - 1.0, oy - 1.0, -22.0, "off", blade, guard, grip, length, half, guard_w, curve, rune, hole)
        else:
            lean = 6.5 if f == "down" else -6.5
            _short_blade(p, s, ox, oy, lean, "off", blade, guard, grip, length, half, guard_w, curve, rune)
    hx, hy = s["main"]
    lean = {"down": -6.5, "up": 6.5, "right": 7.5}[f]
    _short_blade(p, s, hx, hy, lean, "", blade, guard, grip, length, half, guard_w, curve, rune,
                 pommel=pommel, gem=gem)
    return p


def axe_soft(s, metal="iron", haft="wood", edge=None, band=None, spike=False, double=False, long=False,
             beard=True, wing=False, chips=()):
    """An axe held upright in the main hand, the blade on the outer side (GEAR_BUILD C).

    Seen from the front or back the blade faces away from the body; from the
    side the haft leans forward so the head is in front of the face, not over it.
    edge: a brighter metal along the cutting edge; band: a ring on the haft
    under the head; spike: a point on the back; double: a second blade there;
    long: a longer haft (the great axe).
    """
    p = Part()
    f = s["facing"]
    hx, hy = s["main"]
    o = {"down": -1.0, "up": 1.0, "right": 1.0}[f]           # the outer side, where the blade faces
    tilt = (11.0 if f == "right" else 1.6) + ((4.5 if f == "right" else 2.4) if double else 0.0)
    rise = (25.0 if long else 21.5) - (3.0 if f == "right" else 0.0)
    by = min(hy + (11.0 if long else 6.5), H - 3.0)
    bx = hx - o * (tilt * (by - hy) / rise)
    tx, ty = hx + o * tilt, hy - rise
    at = lambda d: (hx + o * tilt * d / rise, hy - d)           # a point on the haft, d above the hand
    hcx, hcy = at(rise - 4.5)
    p.add("haft", haft, bar(bx, by, tx, ty, 1.0, 2.4))
    p.add("butt", metal, ell(bx, by, 1.3, 1.3, 2.4))

    def blade(sign, name, scale=1.0):
        # a narrow neck from the haft, flaring into a tall curved edge
        reach, ew, eh = 3.2 * scale, 2.5 * scale, 5.8 * scale
        drop = 1.2 if beard else 0.0
        ex = hcx + sign * (reach + ew * 0.6)
        neck = bar(hcx, hcy, hcx + sign * (reach + 0.5), hcy + drop * 0.4, 1.7 * scale, 0.55)
        lens = ell(ex, hcy + drop, ew, eh + drop * 0.6, 0.6)
        form = lambda x, y: max(neck(x, y), lens(x, y))
        if wing:        # the edge scalloped between the fingers of a wing
            bites = [ell(ex + sign * ew * 1.05, hcy + drop + dy * scale, 1.2 * scale, 1.5 * scale) for dy in (-3.0, 0.4)]
            form = cut(form, lambda x, y: max(b(x, y) for b in bites))
        if chips:       # bites taken out of the edge by use
            nicks = [ell(ex + sign * ew * 1.0, hcy + drop + dy * scale, 0.9, 0.9) for dy in chips]
            form = cut(form, lambda x, y, nicks=nicks: max(b(x, y) for b in nicks))
        trim = (lambda x, y, h: edge if sign * (x - ex) > ew * 0.35 else None) if edge else None
        p.add(name, metal, form, trim)

    if double:
        blade(-o, "blade_back", 0.82)
    elif spike:
        p.add("spike", metal, bar(hcx - o * 0.5, hcy, hcx - o * 5.4, hcy + 0.8, 1.5, 2.5, 0.95))
    blade(o, "blade", 0.9 if double else 1.0)
    p.add("eye", metal, bar(hcx - 0.1, hcy - 3.2, hcx + 0.1, hcy + 3.2, 1.5, 2.6))
    if band:
        bx2, by2 = at(rise - 10.5)
        p.add("band", band, bar(bx2 - 1.6, by2, bx2 + 1.6, by2, 0.9, 2.6))
        p.add("cap", band, ell(tx, ty, 1.3, 1.1, 2.6))
    return p


def mace_soft(s, head="iron", flange="iron", collar=None, gem=None, haft="wood"):
    """A short haft with a heavy round head and four flanges, held upright like the axe (GEAR_BUILD D).

    The flanges stand out to both sides and on top; the fourth faces us as a
    ridge down the middle of the head.
    """
    p = Part()
    f = s["facing"]
    hx, hy = s["main"]
    o = {"down": -1.0, "up": 1.0, "right": 1.0}[f]
    tilt = 9.5 if f == "right" else 1.8
    rise = 13.5 if f == "right" else 15.5
    by = min(hy + 4.5, H - 3.0)
    bx = hx - o * (tilt * (by - hy) / rise)
    hcx, hcy = hx + o * tilt, hy - rise
    p.add("haft", haft, bar(bx, by, hcx, hcy, 1.0, 2.4))
    p.add("butt", flange, ell(bx, by, 1.2, 1.2, 2.4))
    def flanges(start, half):
        for dx, dy in ((-1, 0), (1, 0), (0, -1)):
            p.add("flange", flange, bar(hcx + dx * start, hcy + dy * start, hcx + dx * 5.8, hcy + dy * 5.6 + (0.4 if dx else 0.0),
                                        half, 2.5, 0.5))
    if flange == head:
        flanges(0.0, 2.4)
    p.add("head", head, ell(hcx, hcy, 3.3, 3.4, 2.4),
          lambda x, y, h: flange if abs(x - hcx) < 0.6 and y > hcy - 3.0 else None)
    if flange != head:      # a second metal: the flanges lie over the head so they show
        flanges(2.3, 1.8)
    if collar:
        p.add("collar", collar, bar(hcx - 2.4 - o * 0.2, hcy + 4.2, hcx + 2.4 - o * 0.2, hcy + 4.2, 1.0, 2.6))
    if gem:
        p.add("gem", gem, ell(hcx, hcy - 4.6, 1.5, 1.5, 2.6))
        p.px(hcx, hcy - 4.6, gem, 4)
        p.px(hcx - 0.4, hcy - 5.0, gem, 6)
    return p


def staff_soft(s, wood="wood", knot=True, bands=None, claw=None, gem=None, runes=0, light=True, bands2=None,
               head=None):
    """A tall staff from the ground to above the head, in the main hand (GEAR_BUILD E).

    From the front and back it stands beside the body; from the side it leans
    forward so the top is in front of the face. knot: a gnarled top; bands:
    metal rings on the shaft; claw: metal prongs holding `gem`; runes: how many
    rune pixels down the shaft.
    """
    p = Part()
    f, r = s["facing"], s["hr"]
    hx, hy = s["main"]
    by = min(s["foot"] + 1.5, H - 3.0)
    top = s["head"] - r - (3.5 if claw else 2.0)
    if f == "right":
        # lean enough to pass in front of the chin (and a dwarf's beard), not just the eyes
        k = max(0.56, (s["cx"] + r + 1.5 - hx) / (hy - s["head"] - r * 0.9))
        by = min(by, hy + (hx - 2.5) / k)          # the foot and the top stay inside the frame
        top = max(top, hy - (W - (8.0 if knot else 5.0) - hx) / k)
        tx, bx = hx + k * (hy - top), hx - k * (by - hy)
    else:
        o = -1.0 if f == "down" else 1.0
        tx, bx = hx + o * 1.2, hx - o * 0.5
    at = lambda u: (bx + (tx - bx) * u, by + (top - by) * u)   # 0 at the foot, 1 at the top
    L = math.hypot(tx - bx, top - by)
    p.add("shaft", wood, bar(bx, by, tx, top, 1.3, 2.4))
    if knot:
        # the top swells and bends over into a knot
        kx = tx + (1.6 if f != "up" else -1.6) * (1 if f == "right" else (-1 if f == "down" else 1))
        p.add("crook", wood, path([at(0.9), (tx, top), (kx + (kx - tx) * 0.8, top + 1.4)], 1.7, 2.4))
        p.add("knot", wood, ell(tx + (kx - tx) * 0.3, top - 0.6, 3.0, 2.6, 2.4))
        p.add("node", wood, ell(*at(0.62), 1.9, 1.5, 2.4))
        p.add("node2", wood, ell(*at(0.4), 1.7, 1.3, 2.4))
    if bands:
        for u in (0.62, 0.86):
            x, y = at(u)
            p.add("band", bands, bar(x - 1.7, y, x + 1.7, y, 0.8, 2.6))
    if bands2:
        for u in (0.74, 0.44):
            x, y = at(u)
            p.add("band2", bands2, bar(x - 1.7, y, x + 1.7, y, 0.8, 2.6))
    if claw:
        gx, gy = tx, top - 1.6
        for dx in (-2.6, 0.0, 2.6):
            p.add("claw", claw, path([(tx + dx * 0.35, top + 1.6), (gx + dx, gy + 0.4), (gx + dx * 0.55, gy - 2.6)], 0.75, 2.5))
        if gem:
            p.add("gem", gem, ell(gx, gy - 0.2, 2.1, 2.3, 2.6))
            p.px(gx - 0.6, gy - 1.0, gem, 6)
        elif light:   # an open claw with a rune's light caught between the prongs
            p.px(gx, gy - 0.6, "rune", 6)
            p.px(gx, gy + 0.4, "rune", 4)
        p.anchors["top"] = (gx, gy - 0.2)
    for i in range(runes):
        x, y = at(0.28 + 0.13 * i)
        p.px(x, y, "rune", 5)
    if head:            # a top of its own: head(p, x, y, facing) draws it on the shaft's end
        head(p, tx, top, f)
    return p


def bow_soft(s, wood="wood", half_h=13.0, depth=3.6, grip=None, tips=None, bands=None, recurve=False, spurs=None,
             spur_at=(0.5, -0.5), spur_len=1.0):
    """A bow held upright in the main hand, with its string (GEAR_BUILD F).

    The belly bows away from the body (forward in profile, where the bow also
    leans so its top passes in front of the face). grip, tips, bands: materials
    for the hand-wrap, the limb ends and two bands; recurve: tips that flick
    back outward.
    """
    p = Part()
    f = s["facing"]
    hx, hy = s["main"]
    o = {"down": -1.0, "up": 1.0, "right": 1.0}[f]
    hx += o * (1.2 if f == "right" else 2.6)       # held a little away from the body
    depth *= 1.35
    cy = hy - 2.0
    k = 0.0
    if f == "right":
        # slant enough that the upper tip, which curls back by `depth`, passes in front of the face
        k = max(0.72, (s["cx"] + s["hr"] + 3.0 + depth - hx) / (cy - s["head"]))
    half_h = min(half_h, H - 3.5 - cy)

    def at(u):
        bend = depth * (1 - u * u) - depth
        if recurve and abs(u) > 0.8:
            bend += 2.6 * ((abs(u) - 0.8) / 0.2) ** 2
        n = math.hypot(1.0, k)                   # bend across the bow's own axis, not just sideways
        return (hx + k * u * half_h + o * bend / n, cy - u * half_h + k * bend / n)
    pts = [at(-1 + i / 6.0) for i in range(13)]
    (t0x, t0y), (t1x, t1y) = at(1.0 if not recurve else 0.93), at(-1.0 if not recurve else -0.93)
    p.add("string", "pale", bar(t0x, t0y, t1x, t1y, 0.42, 2.2))

    def trim(x, y, h):
        u = (cy - y) / half_h
        if grip and abs(u) < 0.13:
            return grip
        if tips and abs(u) > 0.84:
            return tips
        if bands and abs(abs(u) - 0.45) < 0.05:
            return bands
        return None
    p.add("limb", wood, path(pts, 1.35, 2.4), trim)
    if spurs:           # horn spurs standing off the back of each limb
        for u in spur_at:
            x, y = at(u)
            p.add("spur", spurs, bar(x, y, x + o * 2.6 * spur_len, y - 1.8 * spur_len * (1 if u > 0 else -1), 0.8, 2.4, 0.9))
    p.anchors["grip"] = at(0.0)
    return p


def fists_soft(s, mat="leather", wrap=None, bar_mat=None, spikes=None, cuff=None, studs=None, claws=None, gem=None):
    """Something worn on both hands (GEAR_BUILD G); the item takes no shield.

    wrap: bands round the hand (its second material is the stripe); bar_mat: a
    bar over the knuckles; spikes: three points on the bar; cuff: plates up the
    forearm in `mat`; studs: a metal for studs on the cuff; claws: a material
    for three claws over each fist.
    """
    p = Part()
    f, cx = s["facing"], s["cx"]
    hands = []      # (hand x, hand y, elbow x, elbow y, hole or None)
    if f == "right":
        ex, ey = s["elbow"]
        _, _, hx, hy = s["arms"][0]
        ox, oy = s["off"]
        hole = tube(cx, cx, s["sh"] - 2, s["hip"] + 3, s["sh_w"] + 0.6, s["hip_w"] + 0.4)
        hands = [(ox, oy, ox - 0.6, oy - 7.0, hole), (hx, hy, ex, ey, None)]
    else:
        for name, sx, hx, hy in s["arms"]:
            hands.append((hx, hy, sx + (hx - sx) * 0.55, s["sh"] + 2 + (hy - s["sh"] - 2) * 0.55, None))
    for i, (hx, hy, ex, ey, hole) in enumerate(hands):
        keep = (lambda form: cut(form, hole)) if hole else (lambda form: form)
        n = str(i)
        out = 1.0 if (f == "right" or hx > cx) else -1.0        # the outer side of this hand
        if cuff:
            band = lambda x, y, h, y0=ey, y1=hy: cuff if int((y - y0) * 1.1) % 3 == 0 else None
            # (in a strike or cast the forearm can lie flat: a bar from elbow to hand keeps its size)
            cuff_form = bar(ex, ey + 0.5, hx, hy - 1.0, 2.75, 1.4) if s.get("action") else \
                tube(ex, hx, ey + 0.5, hy - 1.0, 2.6, 2.9, 1.4)
            p.add("cuff" + n, mat, keep(cuff_form), band)
        if wrap:
            stripe = lambda x, y, h: wrap if int(y) % 3 == 0 else None
            p.add("wrap" + n, mat, keep(tube(hx, hx, hy - 4.6, hy - 1.0, 2.5, 2.7, 1.3)), stripe)
            p.add("fist" + n, mat, keep(ell(hx, hy, 3.0, 2.9, 1.4)), stripe)
        if bar_mat:
            by = hy + 1.0
            p.add("bar" + n, bar_mat, keep(bar(hx - 3.1, by, hx + 3.1, by, 1.3, 2.5)))
        if spikes and not hole:
            for dx in (-2.0, 0.0, 2.0):     # three bright points standing off the bar
                p.px(hx + dx, hy + 2.6, spikes, 6)
                p.px(hx + dx, hy + 3.6, spikes, 4)
        if studs and not hole:
            for t_ in (0.25, 0.55, 0.85):
                x, y = ex + (hx - ex) * t_, ey + (hy - 1.0 - ey) * t_
                p.px(x - out * 1.2, y, studs, 6)
                p.px(x + out * 1.0, y + 0.5, studs, 4)
        if claws:
            for dx in (-1.6, 1.6):
                p.add("claw" + n, claws, keep(path([(hx + dx, hy - 0.4), (hx + dx * 1.1, hy + 2.8),
                                                    (hx + dx * 1.1 + out * 1.3, hy + 5.2)], 1.8, 1.8, 0.7)))
                if not hole:
                    p.px(hx + dx * 1.1 - 0.4, hy + 2.6, claws, 6)
        if not hole:
            p.anchors.setdefault("bars", []).append((hx, hy + 1.0))
            if gem:
                p.px(hx, hy + 1.0, gem, 5)
    return p


def round_soft(s, field="wood", rim="iron", boss="iron"):
    """A small round shield of planks with a metal rim and boss (GEAR_BUILD H), drawn like shield2:
    the front, the plain inside from the back, and seen edge-on from either side."""
    p = Part()
    f = s["facing"]
    cy = (s["sh"] + s["hip"]) / 2 + 2.5
    if f == "right":
        near = s["near_shield"]
        x = s["cx"] + (4.4 if near else -5.4)      # held out in front, turned a little toward us
        rx, ry = (4.0, 6.4) if near else (2.0, 5.8)
        p.add("shield", field, ell(x, cy + (1.0 if near else 0.0), rx, ry, 1.6),
              lambda px_, py_, h: rim if (px_ - x) * (1 if near else -1) > rx - 1.1 or abs(py_ - cy - 1.0) > ry - 1.0 else None)
        if near:
            p.add("boss", boss, ell(x + 1.0, cy + 1.0, 1.7, 2.0, 2.4))
        return p
    x = s["off"][0] + (-1.2 if f == "down" else -1.4)     # from the back it hangs out past the arm
    r = 6.4
    inside = f == "up"
    plank = lambda px_: abs(((px_ - x + 0.5) % 3.2) - 1.6) > 1.25

    def trim(px_, py_, h):
        d = math.hypot(px_ - x, (py_ - cy) * 0.95)
        if d > r - 1.2:
            return rim
        if inside and abs(py_ - cy) < 0.8:
            return "leather"
        return "dleather" if plank(px_) else None
    p.add("shield", field, ell(x, cy, r, r * 1.05, 1.3), trim)
    if not inside:
        p.add("boss", boss, ell(x, cy, 2.0, 2.1, 2.4))
    return p


def tower_soft(s, field="wood", rim="iron", cross=True):
    """A tall board bound in metal with a cross-band (GEAR_BUILD H). Its top stays below the chin."""
    p = Part()
    f = s["facing"]
    y0, y1 = s["sh"] + 0.5, min(s["knee"] + 3.5, H - 3.0)
    if f == "right":
        near = s["near_shield"]
        x, w = (s["cx"] + 2.0, 3.0) if near else (s["cx"] - 4.0, 2.2)
        if near:
            y0 += 2.0
        p.add("shield", field, slab(x, y0, y1, w, w, 2.4, 0.3),
              lambda px_, py_, h: rim if abs(px_ - x) > w - 1.1 or py_ - y0 < 1.1 or y1 - py_ < 1.1
              or abs(py_ - (y0 + y1) / 2) < 0.8 else None)
        return p
    x = s["off"][0] + (-0.8 if f == "down" else 0.8)
    w = 6.4
    inside = f == "up"
    mid = (y0 + y1) / 2

    def trim(px_, py_, h):
        if w - abs(px_ - x) < 1.1 or py_ - y0 < 1.1 or y1 - py_ < 1.1:
            return rim
        if inside:
            return "leather" if abs(py_ - (mid - 3)) < 0.8 or abs(py_ - (mid + 3)) < 0.8 else None
        if abs(py_ - mid) < 0.9 or (cross and abs(px_ - x) < 0.9):
            return rim
        return "dleather" if abs(((px_ - x + 0.5) % 3.2) - 1.6) > 1.3 else None
    p.add("shield", field, slab(x, y0, y1, w, w, 2.4, 0.3), trim)
    if not inside:
        for dx, dy in ((-3.6, -5), (3.6, -5), (-3.6, 5), (3.6, 5)):
            p.px(x + dx, mid + dy, rim, 6)
    return p


def helm_closed(s, metal="steel", trim="brass"):
    """A closed great helm with an eye slit and a cross of trim (GEAR_BUILD I). The only helm that hides the eyes."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    top, low = cy - r - 1.6, cy + r * 0.95
    slit_y = int(round(cy))
    if f == "up":
        p.add("helm", metal, tube(cx, cx, top + 2.0, low, r + 1.3, r + 1.0, 1.9),
              lambda x, y, h: trim if abs(x - cx) < 0.8 else None)
        p.add("crown", metal, ell(cx, top + 2.2, r + 1.3, 2.6, 2.0), lambda x, y, h: trim if abs(x - cx) < 0.8 else None)
        return p
    if f == "right":
        front = cx + r + 0.9
        p.add("helm", metal, tube(cx + 0.3, cx + 0.6, top + 2.0, low, r + 1.2, r + 0.9, 1.9),
              lambda x, y, h: trim if x > front - 1.7 and abs(y - slit_y) > 0.6 else None)
        p.add("crown", metal, ell(cx + 0.3, top + 2.2, r + 1.2, 2.6, 2.0))
        for x in range(int(cx + r * 0.2), int(front)):
            p.px(x, slit_y, metal, 0)
        for dy in (3, 5):
            p.px(front - 3, cy + dy, metal, 0)
        return p
    def cross(x, y, h):
        if abs(y - slit_y - 0.5) < 0.9:
            return None
        return trim if abs(x - cx) < 0.8 or abs(y - (cy - 2.4)) < 0.7 else None
    p.add("helm", metal, tube(cx, cx, top + 2.0, low, r + 1.3, r + 1.0, 1.9), cross)
    p.add("crown", metal, ell(cx, top + 2.2, r + 1.3, 2.6, 2.0), lambda x, y, h: trim if abs(x - cx) < 0.8 else None)
    for x in range(int(cx - r * 0.85), int(cx + r * 0.85) + 1):
        if abs(x - cx) > 1.0:
            p.px(x, slit_y, metal, 0)
    for dx in (-3.5, 3.5):
        for dy in (4, 6):
            p.px(cx + dx, cy + dy, metal, 0)
    return p


def circlet(s, metal="brass", gem=None, points=0, runes=False):
    """A thin band round the brow with the hair showing (GEAR_BUILD I): one gem in front, or points and runes."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    y = cy - r * 0.42
    if f == "up":
        p.add("band", metal, path([(cx - r - 0.2, y + 0.6), (cx, y - 0.4), (cx + r + 0.2, y + 0.6)], 1.35, 2.4))
        return p
    if f == "right":
        p.add("band", metal, path([(cx - r - 0.2, y - 0.6), (cx + 0.2, y - 0.2), (cx + r * 0.92, y + 0.6)], 1.35, 2.4))
        fx = cx + r * 0.85
        if gem:
            p.add("gem", gem, ell(fx, y + 0.4, 1.0, 1.3, 2.6))
            p.px(fx, y, gem, 6)
        if points:
            p.add("point", metal, ell(fx + 0.2, y - 2.2, 1.2, 2.6, 2.4))
            p.px(fx + 0.2, y - 2.8, metal, 6)
            if runes:
                p.px(fx - 2.5, y - 0.2, "rune", 5)
        return p
    p.add("band", metal, path([(cx - r - 0.3, y - 0.4), (cx, y + 0.7), (cx + r + 0.3, y - 0.4)], 1.35, 2.4))
    if gem:
        p.add("gem", gem, ell(cx, y + 0.6, 1.4, 1.5, 2.6))
        p.px(cx - 0.4, y, gem, 6)
    if points:
        for dx, hgt in ((-r * 0.58, 3.4), (0.0, 4.8), (r * 0.58, 3.4)):
            by = y + 0.7 - abs(dx) * 0.12
            p.add("point", metal, ell(cx + dx, by - hgt * 0.5, 1.9, hgt * 0.6 + 0.8, 2.4))
            p.px(cx + dx - 0.4, by - hgt + 0.2, metal, 6)
    if runes:
        for dx in (-r * 0.55, 0.0, r * 0.55):
            p.px(cx + dx, y + 0.9 - abs(dx) * 0.12, "rune", 5)
    return p


def leather_side(s, jerkin, legs, boots, belt, buckle, studs, collar, hood, halfcape, skin):
    """leather_soft in profile: legs that bend, a deeper chest, the near arm over the body."""
    p = Part()
    cx, sh, waist, hip = s["cx"], s["sh"], s["waist"], s["hip"]
    if halfcape:
        p.add("halfcape", halfcape, tube(cx - 4.4, cx - 6.0 - s["sway"], sh, hip + 4, 2.6, 4.2, 0.4))
    for name, kx, ky, fx, fy in s["side_legs"]:
        p.add("thigh" + name, legs, tube(cx + (0.4 if name == "near" else -0.4), kx, hip - 6, ky, 3.3, 2.9))
        p.add("shin" + name, legs, tube(kx, fx, ky, fy - 1, 2.9, 2.4))
        p.add("boot" + name, boots, tube(fx, fx + 0.6, fy - 4.5, fy, 2.6, 2.7, 1.2))
        p.add("foot" + name, boots, ell(fx + 1.6, fy + 0.5, 4.4, 2.4))
    p.add("back", jerkin, tube(cx - 0.6, cx - 0.2, sh - 1, hip - 1.5, 5.0, 5.4, 1.0))
    p.add("chest", jerkin, ell(cx + 1.2, sh + 5.6, 5.0, 6.6, 1.4))
    p.add("belt", belt, tube(cx + 0.2, cx + 0.2, waist - 1.6, waist + 0.6, 5.4, 5.6, 1.35),
          lambda x, y, h: buckle if x > cx + 4.0 else None)
    if studs:
        for dy in (2.5, 5.5, 8.5):
            p.px(cx + 3.6, sh + dy, studs, 5)
    ex, ey = s["elbow"]
    name, sx, hx, hy = s["arms"][0]
    p.add("upper", skin, tube(sx, ex, sh + 2, ey, 2.8, 2.5, 1.3))
    p.add("fore", jerkin, tube(ex, hx, ey + 0.4, hy - 1.4, 2.8, 2.6, 1.3),
          (lambda x, y, h: studs if int(y) % 3 == 0 else None) if studs else None)
    p.add("hand", skin, ell(hx, hy, 2.6, 2.6, 1.4))
    p.add("shoulder", jerkin, ell(cx + 0.2, sh + 1.2, 4.2, 3.4, 1.5))
    if hood:
        p.add("hood", jerkin, ell(cx - 2.6, sh - 1.6, 4.2, 3.6, 1.6))
    elif collar:
        p.add("collar", collar, ell(cx - 0.2, sh - 1.0, 5.6, 2.6, 1.7))
    return p


def leather_soft(s, jerkin="leather", legs="dleather", boots="dleather", belt="dleather", buckle="iron",
                 studs=None, collar=None, hood=False, halfcape=None, skin="skin_soft"):
    """A leather jerkin to the hips, bracers, trousers and boots, a belt (GEAR_BUILD J).

    studs: a metal for rows of studs; collar: a material for a collar; hood: a
    hood-collar of the jerkin's leather; halfcape: a short cape over one shoulder.
    """
    if s["facing"] == "right":
        return leather_side(s, jerkin, legs, boots, belt, buckle, studs, collar, hood, halfcape, skin)
    p = Part()
    cx, f = s["cx"], s["facing"]
    sh, waist, hip = s["sh"], s["waist"], s["hip"]
    side = 1.0 if f == "down" else -1.0          # the half-cape hangs from the left shoulder
    if halfcape and f == "down":
        p.add("halfcape", halfcape, slab(cx + side * 3.0, sh, hip + 4, 7.0, 8.6, 0.2, 0.3))
    limbs2(p, s, skin, legs, boots, skin)
    for name, x, foot in s["legs"]:              # boots come up the shin
        out = 0.5 if x > cx else -0.5
        p.add("bootleg" + name, boots, tube(x + out * 0.6, x + out, foot - 6.0, foot - 0.5, s["leg_r"] - 0.2, s["leg_r"]))
    for name, sx, hx, hy in s["arms"]:          # bracers on the forearms
        t0, t1 = 0.55, 0.92
        x0, x1 = sx + (hx - sx) * t0, sx + (hx - sx) * t1
        y0, y1 = sh + 2 + (hy - 1.5 - sh - 2) * t0, sh + 2 + (hy - 1.5 - sh - 2) * t1
        p.add("bracer" + name, jerkin, tube(x0, x1, y0, y1, s["arm_r"] + 0.2, s["arm_r"] + 0.1, 1.3),
              (lambda x, y, h: studs if int(y) % 3 == 0 else None) if studs else None)
    p.add("skirt", jerkin, tube(cx, cx, waist - 1, hip - 1.0, s["waist_w"] + 0.3, s["hip_w"] - 0.2, 0.9),
          lambda x, y, h: belt if f == "down" and abs(x - cx) < 0.5 and y > waist + 1 else None)
    lace = (lambda x, y, h: belt if abs(x - cx) < 0.55 and y > sh + 2 else None) if f == "down" else None
    p.add("torso", jerkin, tube(cx, cx, sh - 1, waist, s["sh_w"] - 0.3, s["waist_w"] + 0.1, 1.2), lace)
    p.add("belt", belt, tube(cx, cx, waist - 1.6, waist + 0.7, s["waist_w"] + 0.5, s["waist_w"] + 0.7, 1.35),
          (lambda x, y, h: buckle if abs(x - cx) < 1.3 else None) if f == "down" else None)
    if studs and f == "down":
        for dy in (2.5, 5.5, 8.5):
            for dx in (-4.0, -2.0, 2.0, 4.0):
                if abs(dx) < s["sh_w"] - 2.5 - dy * 0.12:
                    p.px(cx + dx, sh + dy, studs, 5)
    if halfcape and f == "up":
        p.add("halfcape", halfcape, slab(cx + side * 3.0, sh - 0.5, hip + 3, 5.6, 7.4, 1.9, 0.25))
    for sign in s["sides"]:                      # shoulder pads
        p.add("pad", jerkin, ell(cx + sign * (s["sh_w"] - 0.2), sh + 0.9, 3.6, 3.0, 1.5))
    if hood:
        p.add("hood", jerkin, ell(cx, sh - 1.2, s["sh_w"] - 0.6, 3.0, 1.7) if f == "down"
              else ell(cx, sh - 2.4, s["sh_w"] - 1.2, 4.2, 1.7))
    elif collar:
        p.add("collar", collar, ell(cx, sh - 1.0, s["sh_w"] - 0.4, 2.6, 1.7))
    if buckle != "iron" and f == "down" and hood:
        p.px(cx - 2, sh + 0.5, buckle, 6)
        p.px(cx + 2, sh + 0.5, buckle, 6)
    return p


def mail_side(s, shirt, belt, boots, legs, trim, skin):
    p = Part()
    cx, sh, waist, hip = s["cx"], s["sh"], s["waist"], s["hip"]
    knee = hip + (s["knee"] - hip) * 0.55          # the hem: on this short-legged figure, above the knee
    hem = lambda x, y, h: trim if trim and y > knee - 0.4 else None
    for name, kx, ky, fx, fy in s["side_legs"]:
        p.add("thigh" + name, legs, tube(cx + (0.4 if name == "near" else -0.4), kx, hip - 6, ky, 3.2, 2.8))
        p.add("shin" + name, legs, tube(kx, fx, ky, fy - 1, 2.8, 2.4))
        p.add("boot" + name, boots, tube(fx, fx + 0.6, fy - 4.5, fy, 2.6, 2.7, 1.2))
        p.add("foot" + name, boots, ell(fx + 1.6, fy + 0.5, 4.4, 2.4))
    sway = s["sway"] * 0.6
    p.add("skirt", shirt, tube(cx, cx - sway, waist - 1, knee + 0.5, 5.4, 6.4, 0.9), hem)
    p.add("back", shirt, tube(cx - 0.6, cx - 0.2, sh - 1, waist, 5.0, 5.2, 1.0))
    p.add("chest", shirt, ell(cx + 1.2, sh + 5.4, 5.0, 6.4, 1.4))
    p.add("belt", belt, tube(cx + 0.2, cx + 0.2, waist - 1.6, waist + 0.6, 5.4, 5.6, 1.35),
          lambda x, y, h: "iron" if x > cx + 4.0 else None)
    ex, ey = s["elbow"]
    name, sx, hx, hy = s["arms"][0]
    p.add("upper", shirt, tube(sx, ex, sh + 2, ey, 3.0, 2.7, 1.3))
    p.add("fore", skin, tube(ex, hx, ey, hy - 1.2, 2.5, 2.2, 1.3))
    p.add("cuff", shirt, tube(ex, ex + (hx - ex) * 0.25, ey - 0.5, ey + 1.5, 2.9, 2.8, 1.3),
          lambda x, y, h: trim if trim else None)
    p.add("hand", skin, ell(hx, hy, 2.6, 2.6, 1.4))
    p.add("collar", trim or shirt, ell(cx - 0.2, sh - 0.8, 5.0, 2.2, 1.6))
    return p


def mail_soft(s, shirt="mail", belt="leather", boots="leather", legs="dleather", trim=None, skin="skin_soft"):
    """A mail shirt to the knee with short sleeves, a belt, trousers and boots (GEAR_BUILD K).
    trim: a metal for the collar, the hem and the sleeve ends."""
    if s["facing"] == "right":
        return mail_side(s, shirt, belt, boots, legs, trim, skin)
    p = Part()
    cx, f = s["cx"], s["facing"]
    sh, waist, hip = s["sh"], s["waist"], s["hip"]
    knee = hip + (s["knee"] - hip) * 0.55          # the hem: on this short-legged figure, above the knee
    limbs2(p, s, skin, legs, boots, skin)
    for name, x, foot in s["legs"]:
        out = 0.5 if x > cx else -0.5
        p.add("bootleg" + name, boots, tube(x + out * 0.6, x + out, foot - 5.5, foot - 0.5, s["leg_r"] - 0.2, s["leg_r"]))
    for name, sx, hx, hy in s["arms"]:          # short mail sleeves to the elbow
        t1 = 0.5
        x1, y1 = sx + (hx - sx) * t1, sh + 2 + (hy - 1.5 - sh - 2) * t1
        p.add("sleeve" + name, shirt, tube(sx, x1, sh + 1.5, y1, s["arm_r"] + 0.4, s["arm_r"] + 0.5, 1.3),
              (lambda x, y, h, y1=y1: trim if y > y1 - 1.2 else None) if trim else None)
    hem = lambda x, y, h: trim if trim and y > knee - 0.4 else None
    p.add("skirt", shirt, slab(cx, waist - 1, knee + 0.8, s["waist_w"] + 0.6, s["hip_w"] + 1.0, 0.9, 0.4), hem)
    p.add("torso", shirt, tube(cx, cx, sh - 1, waist, s["sh_w"] - 0.2, s["waist_w"] + 0.3, 1.2))
    p.add("belt", belt, tube(cx, cx, waist - 1.6, waist + 0.7, s["waist_w"] + 0.6, s["waist_w"] + 0.8, 1.35),
          (lambda x, y, h: "iron" if abs(x - cx) < 1.2 else None) if f == "down" else None)
    p.add("collar", trim or shirt, ell(cx, sh - 0.8, s["sh_w"] - 1.6, 2.4, 1.6))
    return p


def robe_soft(s, cloth="undyed", belt="pale", hem_trim=None, panel=None, mantle=None, mantle_trim=None,
              clasp=None, shoes="dleather", skin="skin_soft"):
    """A long robe to the feet with wide sleeves and no separate legs (GEAR_BUILD L).

    The walk shows as the hem swinging and the feet peeking out. hem_trim: a
    band at the hem and the cuffs; panel: a front panel down the middle;
    mantle: a short cape over the shoulders (mantle_trim on its edge); clasp:
    a gem at the throat.
    """
    p = Part()
    cx, f = s["cx"], s["facing"]
    sh, waist, hip, foot = s["sh"], s["waist"], s["hip"], s["foot"]
    hem = foot - 1.2
    trim_hem = lambda x, y, h: hem_trim if hem_trim and y > hem - 1.6 else None
    if f == "right":
        sway = s["sway"]
        for name, kx, ky, fx, fy in s["side_legs"]:
            p.add("foot" + name, shoes, ell(fx + 1.6, fy + 0.4, 3.8, 2.2))
        p.add("robe", cloth, tube(cx + 0.2, cx - sway * 0.8, sh - 1, hem, 5.0, 7.0, 1.0), trim_hem)
        p.add("chest", cloth, ell(cx + 1.0, sh + 5.4, 4.8, 6.2, 1.3),
              (lambda x, y, h: panel if x > cx + 4.0 else None) if panel else None)
        p.add("sash", belt, tube(cx + 0.2, cx + 0.2, waist - 1.4, waist + 0.6, 5.2, 5.4, 1.35))
        ex, ey = s["elbow"]
        name, sx, hx, hy = s["arms"][0]
        p.add("sleeve", cloth, tube(sx, hx - 0.4, sh + 1.5, hy - 0.5, 2.9, 4.0, 1.3),
              (lambda x, y, h: hem_trim if y > hy - 2.2 else None) if hem_trim else None)
        p.add("hand", skin, ell(hx + 0.6, hy + 0.4, 2.4, 2.4, 1.4))
        if mantle:
            p.add("mantle", mantle, ell(cx - 0.6, sh + 2.0, 5.8, 5.0, 1.6),
                  (lambda x, y, h: mantle_trim if y > sh + 5.4 else None) if mantle_trim else None)
        p.add("collar", mantle or cloth, ell(cx - 0.2, sh - 0.8, 4.8, 2.2, 1.6))
        if clasp:
            p.px(cx + 3.6, sh + 0.4, clasp, 5)
        return p
    # the hem swings toward the foot that is lifted, and the feet peek out under it
    lift = sum((foot - fy) * (1 if x > cx else -1) for _, x, fy in s["legs"])
    for name, x, fy in s["legs"]:
        p.add("foot" + name, shoes, ell(x + (0.5 if x > cx else -0.5), fy + 0.5, 3.6, 2.3))
    w0, w1 = s["sh_w"] - 0.6, s["hip_w"] + 2.6
    def robe(x, y):
        if y < sh - 1 or y > hem:
            return -1
        t_ = (y - sh + 1) / (hem - sh + 1)
        c = cx + lift * 0.35 * t_ * t_
        w = w0 + (w1 - w0) * t_
        d = abs(x - c) / w
        return 0.9 * (1 - 0.4 * d * d) if d < 1 else -1
    def robe_trim(x, y, h):
        if hem_trim and y > hem - 1.6:
            return hem_trim
        if panel and f == "down" and abs(x - cx) < 2.2 and y > sh + 1:
            return panel
        return None
    p.add("robe", cloth, robe, robe_trim)
    for name, sx, hx, hy in s["arms"]:          # wide sleeves, flaring to the wrist
        p.add("sleeve" + name, cloth, tube(sx, hx, sh + 1.5, hy - 0.4, s["arm_r"] + 0.2, s["arm_r"] + 1.9, 1.3),
              (lambda x, y, h, hy=hy: hem_trim if y > hy - 2.0 else None) if hem_trim else None)
        p.add("hand" + name, skin, ell(hx, hy + 0.6, 2.5, 2.4, 1.4))
    p.add("sash", belt, tube(cx, cx, waist - 1.4, waist + 0.7, s["waist_w"] + 0.6, s["waist_w"] + 0.8, 1.35),
          (lambda x, y, h: belt if True else None))
    if f == "down" and belt == "pale":          # the rope's knot and hanging ends
        p.add("knot", belt, bar(cx + 2.0, waist, cx + 2.6, waist + 6.0, 0.8, 2.2))
    if mantle:
        p.add("mantle", mantle, ell(cx, sh + 1.6, s["sh_w"] + 1.4, 4.8, 1.6),
              (lambda x, y, h: mantle_trim if y > sh + 5.0 else None) if mantle_trim else None)
    p.add("collar", mantle or cloth, ell(cx, sh - 0.8, s["sh_w"] - 2.0, 2.2, 1.6))
    if clasp and f == "down":
        p.add("clasp", clasp, ell(cx, sh + 0.6, 1.3, 1.3, 2.6))
        p.px(cx - 0.4, sh + 0.2, clasp, 6)
    return p


def plate_side(s, metal, trim, cape, under, boots, full=False, runes=False):
    """plate_soft in profile."""
    p = Part()
    cx, sh, waist, hip = s["cx"], s["sh"], s["waist"], s["hip"]
    if cape:
        p.add("cape", cape, tube(cx - 4.6, cx - 7.0 - s["sway"], sh, s["foot"] - 4, 2.8, 5.2, 0.4),
              lambda x, y, h: trim if y > s["foot"] - 5.4 else None)
    for name, kx, ky, fx, fy in s["side_legs"]:
        p.add("thigh" + name, metal, tube(cx + (0.4 if name == "near" else -0.4), kx, hip - 6, ky, 3.4, 3.0))
        p.add("shin" + name, metal, tube(kx, fx, ky, fy - 1, 3.0, 2.4))
        p.add("boot" + name, boots, ell(fx + 1.7, fy + 0.5, 4.8, 2.6))
        p.add("knee" + name, trim, ell(kx + 1.2, ky, 2.4, 2.2, 1.3))
    p.add("skirt", under, tube(cx, cx + 0.3, waist - 1, hip, 5.6, 6.8, 0.9))
    p.add("back", metal, tube(cx - 0.8, cx - 0.4, sh - 1, waist, 5.4, 4.8, 1.0))
    p.add("chest", metal, ell(cx + 1.6, sh + 5.4, 5.4, 6.6, 1.5))
    p.add("belt", "leather", tube(cx + 0.2, cx + 0.2, waist - 1.8, waist + 0.6, 5.6, 5.8, 1.35),
          lambda x, y, h: trim if x > cx + 4.2 else None)
    ex, ey = s["elbow"]
    name, sx, hx, hy = s["arms"][0]
    p.add("upper", metal if full else under, tube(sx, ex, sh + 2, ey, 3.0, 2.7, 1.3))
    p.add("fore", metal, tube(ex, hx, ey, hy - 1.2, 2.8, 2.4, 1.3))
    if full:
        p.add("couter", metal, ell(ex, ey, 2.4, 2.2, 1.8), lambda x, y, h: trim if h < 0.8 else None)
    p.add("hand", metal, ell(hx, hy, 3.0, 2.9, 1.4))
    p.add("paul", metal, ell(cx + 0.2, sh + 1.2, 4.4, 3.8, 1.8), lambda x, y, h: trim if h < 0.7 else None)
    p.add("collar", "fur", ell(cx - 0.2, sh - 1.0, 5.8, 2.6, 1.7))
    p.px(cx - 1, sh + 1, metal, 6)
    p.px(cx + 3, sh + 4, metal, 6)
    if runes:
        p.px(cx + 4, sh + 6, "rune", 5)
        p.px(cx + 1, sh + 0, "rune", 5)
    return p


def plate_soft(s, metal="steel", trim="brass", cape="blue", under="mail", boots="dleather", full=False, runes=False):
    """Plate (GEAR_BUILD M): knight_body made simpler for the small figure. No tabard, one trim
    line down the chest, smaller shoulder plates, a cape if named."""
    if s["facing"] == "right":
        return plate_side(s, metal, trim, cape, under, boots, full, runes)
    p = Part()
    cx, f = s["cx"], s["facing"]
    sh, waist, hip = s["sh"], s["waist"], s["hip"]
    cape_hem = lambda x, y, h: trim if y > s["foot"] - 5.4 else None
    if cape and f == "down":
        p.add("cape", cape, slab(cx, sh, s["foot"] - 4, 10.0, 12.5, 0.2, 0.3), cape_hem)
    limbs2(p, s, metal if full else under, metal, boots, metal)
    for name, x, foot in s["legs"]:
        if full:                                 # broader thigh plates
            p.add("cuisse" + name, metal, ell(x, hip + 2.4, s["leg_r"] + 0.9, 3.0, 1.6))
        p.add("knee" + name, trim, ell(x, s["knee"] + (foot - s["foot"]) * 0.5, 2.5, 2.1, 1.3))
    if full:
        for name, sx, hx, hy in s["arms"]:      # elbow guards
            p.add("couter" + name, metal, ell(sx + (hx - sx) * 0.5, sh + 2 + (hy - sh - 3.5) * 0.5, s["arm_r"] + 0.6, 2.2, 1.8),
                  lambda x, y, h: trim if h < 0.8 else None)
    p.add("skirt", under, tube(cx, cx, waist - 1, hip, s["waist_w"] + 0.2, s["hip_w"], 0.9))
    chest = (lambda x, y, h: trim if abs(x - cx) < 0.7 and y > sh + 0.5 else None) if f == "down" else None
    p.add("torso", metal, tube(cx, cx, sh - 1, waist, s["sh_w"] - 0.4, s["waist_w"], 1.2), chest)
    p.add("belt", "leather", tube(cx, cx, waist - 1.8, waist + 0.6, s["waist_w"] + 0.3, s["waist_w"] + 0.5, 1.35),
          (lambda x, y, h: trim if abs(x - cx) < 1.4 else None) if f == "down" else None)
    if cape and f == "up":
        p.add("cape", cape, slab(cx, sh - 0.5, s["foot"] - 5, 7.0, 10.5, 1.9, 0.25), cape_hem)
    for sign in s["sides"]:                      # smaller shoulder plates, off the chest
        p.add("paul", metal, ell(cx + sign * (s["sh_w"] + 0.9), sh + 0.6, 3.9, 3.3, 1.6),
              lambda x, y, h: trim if h < 0.62 else None)
    p.add("collar", "fur", ell(cx, sh - 1.0, s["sh_w"] - 0.6, 2.7, 1.7))
    if f == "down":
        mid = (sh + waist) / 2 + 0.5
        for dx, dy in ((-3, -3), (3, -3)):
            p.px(cx + dx, mid + dy, metal, 6)
        if runes:
            for dx, dy in ((-2.5, 0), (2.5, 0), (-2.5, 3), (2.5, 3)):
                p.px(cx + dx, mid + dy, "rune", 5)
    if runes:
        for sign in s["sides"]:
            p.px(cx + sign * (s["sh_w"] + 0.9), sh + 0.4, "rune", 5)
    return p


# --- army gear (GEAR_BUILD N and O): one recipe per kind, with a side and a rank ---------------

def _sun(p, x, y, mat="brass"):
    """Rays round a point (the point itself is left for a gem or the metal)."""
    for dx, dy, tone in ((-2, 0, 5), (2, 0, 5), (0, -2, 5), (0, 2, 5), (-1, -1, 4), (1, -1, 4), (-1, 1, 4), (1, 1, 4)):
        p.px(x + dx, y + dy, mat, tone)


def _flame(p, x, y, mat="ember"):
    """A small flame standing on a point."""
    for dx, dy, tone in ((0, -3, 6), (0, -2, 5), (-1, -1, 4), (0, -1, 6), (1, -1, 3), (-1, 0, 3), (1, 0, 2)):
        p.px(x + dx, y + dy, mat, tone)


SIDES = {
    # metal, the rank-2 edge, the rank-3 band or wrap, the rank-4 gem, the rank-5 second detail,
    # the cloth, the emblem
    "dawn": dict(metal="dawn", edge="brass", band="blue", gem="crystal", detail="brass", cloth="blue",
                 emblem=_sun),
    "ember": dict(metal="ashplate", edge="ember", band="bone", gem="gem_red", detail="ember", cloth="crimson",
                  emblem=_flame),
}


def army_weapon(s, kind, side, rank):
    """A side's weapon of `kind` at `rank` 1 to 5: rank 1 is the plain metal; each rank adds, in
    order, an edge, a band or wrap, a gem, a second detail and the emblem."""
    c = SIDES[side]
    m, r = c["metal"], rank
    edge = c["edge"] if r >= 2 else m
    band = c["band"] if r >= 3 else "leather"
    gem = c["gem"] if r >= 4 else None
    detail = c["detail"] if r >= 5 else None
    if kind == "sword":
        p = sword_one(s, m, edge, band, 30.0, 2.7, guard_w=6.0 if r >= 5 else 5.2, pommel=gem, gem=gem, fuller=detail)
        at = p.anchors["guard"]
    elif kind == "dagger":
        p = dagger_soft(s, m, detail or edge, band, 12.5, 2.4, 3.6 if r >= 5 else 3.2, pommel=gem, gem=gem)
        at = p.anchors["guard"]
    elif kind == "staff":
        p = staff_soft(s, m, knot=False, claw=edge, bands=c["band"] if r >= 3 else None, gem=gem,
                       bands2=detail, light=False)
        at = p.anchors["top"]
    elif kind == "bow":
        p = bow_soft(s, m, 16.0, 3.6, grip=c["band"] if r >= 3 else None, tips=c["edge"] if r >= 2 else None,
                     bands=detail, recurve=r >= 4)
        at = p.anchors["grip"]
        if gem:
            p.px(at[0], at[1], gem, 5)
    elif kind == "fists":
        p = fists_soft(s, "leather", wrap=c["band"] if r >= 3 else None, bar_mat=m,
                       spikes=c["edge"] if r >= 2 else None, cuff=detail, gem=gem)
        if r >= 5:
            for x, y in p.anchors.get("bars", []):
                c["emblem"](p, x, y)
        return p
    if r >= 5:
        c["emblem"](p, at[0], at[1])
    return p


def army_plate(s, side, rank):
    """Plate in the side's metal with its cape; rank 2 adds the trim and the emblem on the chest and cape."""
    c = SIDES[side]
    trim = (c["detail"] if side == "dawn" else "bone") if rank >= 2 else c["metal"]
    p = plate_soft(s, c["metal"], trim, c["cloth"])
    if rank >= 2:
        f = s["facing"]
        if f == "down":
            c["emblem"](p, s["cx"], (s["sh"] + s["waist"]) / 2 - 0.5)
        elif f == "up":
            c["emblem"](p, s["cx"], s["sh"] + 8.0)
    return p


def army_robe(s, side, rank):
    """A robe in the side's colours; rank 2 adds a mantle and the emblem."""
    if side == "dawn":
        p = robe_soft(s, "pale", "blue", hem_trim="brass", mantle="blue" if rank >= 2 else None,
                      mantle_trim="brass" if rank >= 2 else None)
    else:
        p = robe_soft(s, "crimson", "bone", hem_trim="ember", mantle="ashplate" if rank >= 2 else None,
                      mantle_trim="ember" if rank >= 2 else None)
    if rank >= 2 and s["facing"] == "down":
        SIDES[side]["emblem"](p, s["cx"], s["sh"] + 8.0)
    return p


def _insert_before(p, name, *shapes):
    """Put shapes into a finished Part just under the first form called `name` (so the belt, the
    collar and the near arm still cover them)."""
    at = next((i for i, sh in enumerate(p.shapes) if sh[0] == name), len(p.shapes))
    p.shapes[at:at] = list(shapes)


def _embers(p, mat):
    """Ember glowing in the links: a sparse pattern of single pixels over every form of `mat`."""
    def wrap(old):
        def t(x, y, h):
            ix, iy = int(x), int(y)
            return (old(x, y, h) if old else None) or ("ember" if (ix * 7 + iy * 13 + (ix * iy) % 5) % 23 == 0 else None)
        return t
    p.shapes = [(n, m, f, wrap(t) if m == mat else t) for (n, m, f, t) in p.shapes]


def _army_emblem(p, side, x, y):
    """The side's emblem drawn bold enough to read on cloth: the sun with a bright heart, or a
    flame in the light tones of ember."""
    if side == "dawn":
        _sun(p, x, y)
        p.px(x, y, "brass", 6)
    else:
        for dx, dy, tone in ((0, -3, 6), (0, -2, 6), (-1, -1, 5), (0, -1, 6), (1, -1, 5), (-1, 0, 4), (0, 0, 5), (1, 0, 4)):
            p.px(x + dx, y + dy, "ember", tone)


ARMY_KIT = {
    # the mail's rings, the leather's hide, the trousers, the rank-1 buckle, the rank-2 trim
    "dawn": dict(rings="dawnmail", hide="dawnhide", legs="blue", buckle="dawn", trim="brass"),
    "ember": dict(rings="ashmail", hide="ashhide", legs="crimson", buckle="bone", trim="bone"),
}


def army_mail(s, side, rank):
    """Batch K's mail in the side's metal over its cloth; rank 2 adds the trim, a tabard and the emblem."""
    c, k = SIDES[side], ARMY_KIT[side]
    p = mail_soft(s, k["rings"], "dleather", "dleather", k["legs"], trim=k["trim"] if rank >= 2 else None)
    if side == "ember":
        _embers(p, k["rings"])
    if rank < 2:
        return p
    cx, f, sh = s["cx"], s["facing"], s["sh"]
    knee = s["hip"] + (s["knee"] - s["hip"]) * 0.55
    hem = lambda x, y, h: k["trim"] if y > knee + 0.2 else None
    if f == "right":
        _insert_before(p, "belt", ("tabard", c["cloth"], tube(cx + 4.4, cx + 4.6 - s["sway"] * 0.6, sh + 1.5, knee + 1.2,
                                                               1.7, 1.9, 0.7), hem))
        return p
    _insert_before(p, "belt", ("tabard", c["cloth"], slab(cx, sh + 1.2, knee + 1.4, 2.8, 3.3, 0.6, 0.3), hem))
    _army_emblem(p, side, cx, sh + 5.0 if side == "dawn" else sh + 6.5)
    return p


def army_leather(s, side, rank):
    """Batch J's leathers in the side's hide over its cloth; rank 2 adds studs, a half-cape and the emblem."""
    c, k = SIDES[side], ARMY_KIT[side]
    if rank < 2:
        p = leather_soft(s, k["hide"], k["legs"], "dleather", "dleather", k["buckle"])
        if side == "ember":
            _embers(p, k["hide"])
        return p
    p = leather_soft(s, k["hide"], k["legs"], "dleather", "dleather", k["trim"], studs=k["trim"],
                     collar="bone" if side == "ember" else c["cloth"], halfcape=c["cloth"])
    if side == "ember":
        _embers(p, k["hide"])
    if s["facing"] == "up":
        _army_emblem(p, side, s["cx"] - 3.0, s["sh"] + (6.0 if side == "dawn" else 7.5))
    return p


# --- the bosses' pieces (GEAR_BUILD R): each of its boss's matter -----------------------------

def _wrap_trim(p, names, extra):
    """Put a pattern over chosen forms of a finished Part: extra(x, y, h) -> material or None wins
    over the form's own trim. names: form names, or a material to catch every form of it."""
    def wrap(old):
        return lambda x, y, h: extra(x, y, h) or (old(x, y, h) if old else None)
    p.shapes = [(n, m, f, wrap(t) if (n in names or m in names) else t) for (n, m, f, t) in p.shapes]


def _scallops(form, xs, y, r):
    """A form whose lower edge is bitten into points, like a wing's hem."""
    bites = [ell(x, y, r, r * 0.9) for x in xs]
    return cut(form, lambda x, y_: max(b(x, y_) for b in bites))


def crown_sand_king(s, metal="brass", gem="turquoise", cloth="sand"):
    """The Sand King's crown: a tall band of five points with a gem in each, over a striped
    head-cloth that hangs to the shoulders and leaves the face bare."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    y = cy - r * 0.42
    stripe = lambda x, y_, h: gem if int(y_) % 4 == 0 else None
    if f == "up":
        p.add("cloth", cloth, cut(ell(cx, cy + 1.6, r + 1.4, r + 2.6, 1.4), ell(cx, cy - r * 1.6, r * 2, r * 1.2)), stripe)
        p.add("band", metal, path([(cx - r - 0.4, y + 0.4), (cx, y - 0.6), (cx + r + 0.4, y + 0.4)], 1.8, 2.4))
        for dx, hgt in ((-r * 0.8, 2.4), (-r * 0.4, 3.4), (0.0, 4.4), (r * 0.4, 3.4), (r * 0.8, 2.4)):
            by = y - 0.6 + abs(dx) * 0.12
            p.add("point", metal, ell(cx + dx, by - hgt * 0.5, 1.5, hgt * 0.6 + 0.6, 2.4))
        return p
    if f == "right":
        p.add("cloth", cloth, cut(ell(cx - 2.2, cy + 1.6, r * 0.95, r + 2.4, 1.4), ell(cx + r * 0.7, cy + 2.4, r * 0.9, r * 1.1)),
              stripe)
        p.add("band", metal, path([(cx - r - 0.3, y - 0.8), (cx + 0.2, y - 0.4), (cx + r * 0.95, y + 0.6)], 1.8, 2.4))
        for dx, hgt in ((-r * 0.6, 3.0), (0.0, 4.4), (r * 0.62, 3.6)):
            by = y - 0.4 + (dx / r) * 0.6
            p.add("point", metal, ell(cx + dx, by - hgt * 0.5, 1.5, hgt * 0.6 + 0.6, 2.4))
            p.px(cx + dx, by - 0.4, gem, 5)
        return p
    for sign in (-1, 1):            # the cloth's lappets hang beside the face
        p.add("lappet", cloth, slab(cx + sign * (r + 0.4), y, cy + r + 3.4, 1.8, 2.4, 1.2, 0.3), stripe)
    p.add("band", metal, path([(cx - r - 0.4, y - 0.4), (cx, y + 0.8), (cx + r + 0.4, y - 0.4)], 1.8, 2.4))
    for dx, hgt in ((-r * 0.8, 2.6), (-r * 0.42, 3.6), (0.0, 4.8), (r * 0.42, 3.6), (r * 0.8, 2.6)):
        by = y + 0.4 - abs(dx) * 0.12
        p.add("point", metal, ell(cx + dx, by - hgt * 0.5, 1.5, hgt * 0.6 + 0.6, 2.4))
        p.px(cx + dx, by - 0.2, gem, 5)
    p.px(cx - 0.4, y - 4.6, metal, 6)
    return p


def _dunes_head(p, x, y, f):
    """The Sceptre of Dunes' top: a sun-disc held between two curling horns of bone."""
    k = 0.72 if f == "right" else 1.0       # in profile the top leans out toward the frame's edge
    for sign in (-1, 1):
        p.add("horn", "bone", path([(x, y + 1.0), (x + sign * 3.8 * k, y - 1.8), (x + sign * 3.8 * k, y - 6.0),
                                    (x + sign * 2.4 * k, y - 8.0)], 1.1, 2.4, 0.6))
    p.add("disc", "brass", ell(x, y - 4.4, 3.0 * k, 3.0, 2.6))
    p.add("gem", "turquoise", ell(x, y - 4.4, 1.4, 1.4, 2.8))
    p.px(x - 0.5, y - 5.0, "turquoise", 6)
    p.anchors["top"] = (x, y - 4.4)


def aegis_soft(s, field="obsidian", rim="silver", eye="amethyst", facet="amethyst"):
    """A tall great shield coming to a point, faced in glass facets, with a drake's eye in the middle
    (the Obsidian Aegis). Shaped like tower_soft: the front, the plain inside, edge-on from the side."""
    p = Part()
    f = s["facing"]
    y0, y1 = s["sh"] + 0.5, min(s["knee"] + 5.0, H - 3.0)
    if f == "right":
        near = s["near_shield"]
        x, w = (s["cx"] + 2.0, 3.0) if near else (s["cx"] - 4.0, 2.2)
        if near:
            y0 += 2.0
        p.add("shield", field, slab(x, y0, y1, w, w * 0.5, 2.4, 0.3),
              lambda px_, py_, h: rim if abs(px_ - x) > w - 1.1 or py_ - y0 < 1.1 or y1 - py_ < 1.4 else None)
        if near:
            p.px(x + 1, (y0 + y1) / 2, eye, 5)
        return p
    x = s["off"][0] + (-0.8 if f == "down" else 0.8)
    w = 6.6
    point = y1 - 6.0                  # where the sides start to close to the point

    def width(y):
        return w if y < point else w * max(0.0, (y1 - y) / (y1 - point))

    def form(px_, py_):
        if py_ < y0 or py_ > y1:
            return -1
        ww = width(py_)
        if ww <= 0:
            return -1
        d = abs(px_ - x) / ww
        return 2.4 * (1 - 0.3 * d * d) if d < 1 else -1
    inside = f == "up"
    mid = (y0 + point) / 2 + 1.0

    def trim(px_, py_, h):
        if width(py_) - abs(px_ - x) < 1.1 or py_ - y0 < 1.1:
            return rim
        if inside:
            return "leather" if abs(py_ - (mid - 3)) < 0.8 or abs(py_ - (mid + 3)) < 0.8 else None
        u, v = (px_ - x) + (py_ - y0) * 0.7, (px_ - x) - (py_ - y0) * 0.7
        if abs(u % 6.0 - 3.0) < 0.4 or abs(v % 6.0 - 3.0) < 0.4:
            return facet
        return None
    p.add("shield", field, form, trim)
    if not inside:
        p.add("eye", eye, ell(x, mid, 2.6, 1.8, 2.6))
        for dy in (-1, 0, 1):
            p.px(x, mid + dy, field, 0)
        p.px(x - 1.4, mid - 0.8, eye, 6)
    return p


def mail_wyrmscale(s):
    """The Wyrmscale Hauberk: batch K's mail in the Rime Wyrm's scales, rime trim, scaled shoulders
    tipped with horns of bone, a clasp of rime at the throat."""
    p = mail_soft(s, "wyrmscale", "dleather", "dleather", "dleather", trim="bone")
    cx, f, sh = s["cx"], s["facing"], s["sh"]
    if f == "right":
        p.add("pad", "rime", ell(cx + 0.2, sh + 1.0, 4.4, 3.6, 1.6))
        p.add("horn", "bone", bar(cx - 0.6, sh - 0.4, cx - 3.0, sh - 5.4, 1.5, 2.4, 0.9))
        return p
    for sign in s["sides"]:
        px_ = cx + sign * (s["sh_w"] - 0.2)
        p.add("pad", "rime", ell(px_, sh + 0.8, 3.9, 3.1, 1.6))
        p.add("horn", "bone", bar(px_ + sign * 1.6, sh - 0.2, px_ + sign * 3.6, sh - 5.4, 1.5, 2.4, 0.9))
    knee = s["hip"] + (s["knee"] - s["hip"]) * 0.55
    w = s["hip_w"] + 0.6
    for i, x in enumerate(range(int(cx - w) + 1, int(cx + w), 2)):     # icicles hanging from the hem
        p.px(x, knee + 1.6, "rime", 5)
        if i % 2 == 0:
            p.px(x, knee + 2.6, "rime", 6)
    if f == "down":
        p.add("clasp", "rime", ell(cx, sh + 0.8, 1.4, 1.3, 2.6))
        p.px(cx - 0.4, sh + 0.4, "rime", 6)
    return p


def plate_ashen_dragon(s):
    """Ashen Dragonplate: batch M's plate in the dragon's grey scales, bone trim, horns rising from
    the shoulders, a red heart in the chest and a cape like a folded wing, ribbed and pointed."""
    p = plate_soft(s, "ashscale", "bone", None, under="ashmail", boots="dleather")
    cx, f, sh, foot = s["cx"], s["facing"], s["sh"], s["foot"]
    def ribs(x, y, h, top=sh, ends=(-10.0, -4.5, 4.5, 10.0)):
        # the wing's fingers fan out from the shoulders to the points of the hem
        t = (y - top) / (foot - 3 - top)
        return "bone" if any(abs(x - (cx + e * 0.15 + e * 0.85 * t)) < 0.5 for e in ends) else None
    if f == "right":
        wing = tube(cx - 4.6, cx - 7.6 - s["sway"], sh - 1.0, foot - 3, 2.8, 5.6, 0.4)
        p.shapes.insert(0, ("wing", "dleather", _scallops(wing, [cx - 5.0 - s["sway"], cx - 9.0 - s["sway"]], foot - 2.2, 1.6),
                            lambda x, y, h: "bone" if h > 0.33 and abs(x - (cx - 4.6 - (3.0 + s["sway"]) * (y - sh) / (foot - sh))) < 0.5 else None))
        p.add("horn", "bone", bar(cx + 0.6, sh - 0.2, cx - 1.6, sh - 6.0, 1.5, 2.4, 0.9))
        return p
    if f == "down":
        wing = slab(cx, sh, foot - 3, 10.0, 13.5, 0.2, 0.3)
        p.shapes.insert(0, ("wing", "dleather", _scallops(wing, [cx - 12, cx - 7, cx + 7, cx + 12], foot - 2.2, 2.0),
                            lambda x, y, h: ribs(x, y, h, ends=(-13.0, 13.0))))
        mid = (sh + s["waist"]) / 2
        p.add("heart", "gem_red", ell(cx, mid - 0.5, 1.5, 1.6, 2.6))
        p.px(cx - 0.5, mid - 1.0, "gem_red", 6)
    else:
        wing = slab(cx, sh - 0.5, foot - 4, 7.5, 11.0, 1.9, 0.25)
        p.add("wing", "dleather", _scallops(wing, [cx - 7.5, cx, cx + 7.5], foot - 3.4, 2.2), ribs)
    for sign in s["sides"]:
        bx = cx + sign * (s["sh_w"] + 1.6)
        p.add("horn", "bone", bar(bx, sh - 0.2, bx + sign * 2.4, sh - 6.6, 1.6, 2.4, 0.9))
    return p


def leather_leviathan(s):
    """Leviathan Hide: batch J's leathers in the sea-serpent's deep blue hide, wound with its pale
    bands, pearl studs and buckle, a collar of its pale skin."""
    p = leather_soft(s, "abyss", "dleather", "dleather", "dleather", "pearl", collar="seafoam")
    cx, sh = s["cx"], s["sh"]
    _wrap_trim(p, ("abyss",), lambda x, y, h: "seafoam" if ((x - cx) * 0.7 + y) % 6.0 < 1.3 else None)
    if s["facing"] == "down":       # pearls down the front for buttons
        for dy in (3.0, 6.0):
            p.px(cx, sh + dy, "pearl", 6)
    return p


def cowl_abyssal(s, mat="abyss", fin="seafoam", gem="pearl"):
    """The Abyssal Cowl: a hood of leviathan hide that leaves the face bare, a fin running from brow
    to nape, a pearl on the brow."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    top = cy - r - 1.8
    ribbed = lambda x, y, h: mat if int(y) % 2 == 0 else None
    if f == "up":
        p.add("drape", mat, ell(cx, cy + r + 0.8, r + 2.6, 3.4, 1.3))
        p.add("hood", mat, ell(cx, cy - 0.4, r + 1.6, r + 1.9, 1.7))
        p.add("fin", fin, tube(cx, cx, top - 2.4, cy + r * 0.7, 2.0, 0.8, 2.2), ribbed)
        return p
    if f == "right":
        p.add("drape", mat, ell(cx - 2.0, cy + r + 0.6, r + 0.8, 3.2, 1.3))
        p.add("hood", mat, cut(ell(cx - 0.6, cy - 0.4, r + 1.6, r + 1.9, 1.7), ell(cx + r * 0.85, cy + 1.8, r * 0.72, r * 0.92)))
        p.add("fin", fin, cut(ell(cx - 2.2, top + 1.2, r * 0.95, 5.6, 2.2), ell(cx - 2.2, top + 6.2, r * 1.35, 5.0)), ribbed)
        p.px(cx + r * 0.62, cy - r * 0.55, gem, 6)
        return p
    p.add("drape", mat, ell(cx, cy + r + 1.0, r + 2.6, 3.2, 1.3))
    p.add("hood", mat, cut(ell(cx, cy - 0.4, r + 1.6, r + 1.9, 1.7), ell(cx, cy + 1.6, r * 0.8, r * 0.9)))
    p.add("fin", fin, tube(cx, cx, top - 4.6, top + 2.4, 1.0, 2.4, 2.2), ribbed)
    p.add("pearl", gem, ell(cx, cy - r * 0.62, 1.2, 1.2, 2.8))
    p.px(cx - 0.4, cy - r * 0.62 - 0.4, gem, 6)
    return p


def maul_lightbringer(s, head="silver", band="brass", disc="dawn", gem="crystal", grip="blue", haft="silver"):
    """The Lightbringer Maul: a long haft held upright like the mace, a square head bound in brass,
    a sun-disc on its face with a crystal heart."""
    p = Part()
    f = s["facing"]
    hx, hy = s["main"]
    o = {"down": -1.0, "up": 1.0, "right": 1.0}[f]
    tilt = 9.5 if f == "right" else 2.6
    rise = 15.0 if f == "right" else 18.0
    by = min(hy + 5.5, H - 3.0)
    bx = hx - o * (tilt * (by - hy) / rise)
    hcx, hcy = hx + o * tilt, hy - rise
    p.add("haft", haft, bar(bx, by, hcx, hcy, 1.0, 2.4),
          lambda x, y, h: grip if abs(y - hy) < 3.0 else None)
    p.add("butt", band, ell(bx, by, 1.3, 1.3, 2.4))
    half = 3.0 if f == "right" else 5.0      # end-on from the side
    p.add("head", head, bar(hcx - half, hcy, hcx + half, hcy, 4.2, 2.4),
          lambda x, y, h: band if abs(abs(x - hcx) - half + 0.2) < 0.7 else None)
    if f != "up":
        dx = hcx + (half + 0.6 if f == "right" else 0.0)
        p.add("disc", disc, ell(dx, hcy, 2.6, 2.8, 2.7))
        p.px(dx, hcy, gem, 5)
        p.px(dx - 0.5, hcy - 0.6, gem, 6)
        p.anchors["disc"] = (dx, hcy)
    return p


def helm_marshal(s):
    """Marshal's Greathelm: batch I's great helm in silver with a brass cross, the sun on the brow
    and a tall blue plume that sweeps back."""
    p = helm_closed(s, "silver", "brass")
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    top = cy - r - 1.6
    if f == "up":
        p.add("plume", "blue", tube(cx, cx, top - 4.0, cy + 2.0, 1.6, 2.4, 2.2))
        return p
    if f == "right":
        p.add("plume", "blue", cut(ell(cx - 2.4, top + 1.6, r + 2.4, 5.4, 2.2), ell(cx - 1.2, top + 6.0, r + 3.2, 5.2)))
        p.px(cx + r - 0.4, cy - 3.2, "brass", 6)
        return p
    p.add("plume", "blue", tube(cx - 0.3, cx + 0.8, top - 5.6, top + 2.0, 1.9, 3.4, 2.2))
    _sun(p, cx, cy - 4.6)
    p.px(cx, cy - 4.6, "brass", 6)
    return p


def robe_pyre(s):
    """Pyre Vestments: batch L's robe in burnt black, flames of ember licking up from the hem with
    crimson round them, a crimson panel, an ashplate mantle edged in ember, a red clasp."""
    p = robe_soft(s, "char", "crimson", panel="crimson", mantle="ashplate", mantle_trim="ember", clasp="gem_red")
    hem = s["foot"] - 1.2

    def flame(x, y, h):
        tongue = 1.4 + 3.8 * abs(math.sin(x * 0.62))
        if y > hem - tongue:
            return "ember"
        if y > hem - tongue - 1.3:
            return "crimson"
        return None
    _wrap_trim(p, ("char",), flame)
    return p


def sabre_captain(s, blade="steel", guard="brass", grip="wine"):
    """The Captain's Sabre: a long curved blade, a brass basket round the knuckles, a wine grip and tassel."""
    p = Part()
    hx, hy = s["main"]
    f = s["facing"]
    lean = {"down": -6.5, "up": 6.5, "right": 7.5}[f]
    length = min(24.0, H - 3.0 - hy)
    _short_blade(p, s, hx, hy, lean, "", blade, guard, grip, length, 2.3, 2.6, 4.2, False, pommel=guard)
    dx, dy = lean * length / 29.0, length
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    if (nx < 0) != (lean < 0):
        nx, ny = -nx, -ny
    g = (hx + ux * 1.6, hy + uy * 1.6)
    pm = (hx - ux * 3.6, hy - uy * 3.6)
    mid = (hx - ux * 1.0 + nx * 3.2, hy - uy * 1.0 + ny * 3.2)
    p.add("basket", guard, path([(g[0] + nx * 1.6, g[1] + ny * 1.6), mid, pm], 0.85, 2.5))
    p.px(pm[0] - nx * 0.6, pm[1] + 1.2, grip, 4)
    p.px(pm[0] - nx * 0.8, pm[1] + 2.2, grip, 3)
    p.anchors["guard"] = g
    return p


def buckler_corsair(s, field="darkwood", ring="wine", rim="brass", boss="steel", star=True):
    """The Corsair's Buckler: a small round shield, dark wood in a wine-red ring, a brass rim and a
    brass compass star round a spiked steel boss. Drawn like round_soft."""
    p = Part()
    f = s["facing"]
    cy = (s["sh"] + s["hip"]) / 2 + 2.5
    if f == "right":
        near = s["near_shield"]
        x = s["cx"] + (4.4 if near else -5.4)
        rx, ry = (3.4, 5.4) if near else (1.8, 5.0)
        p.add("shield", field, ell(x, cy + (1.0 if near else 0.0), rx, ry, 1.6),
              lambda px_, py_, h: rim if (px_ - x) * (1 if near else -1) > rx - 1.0 or abs(py_ - cy - 1.0) > ry - 1.0 else None)
        if near:
            p.add("boss", boss, ell(x + 1.0, cy + 1.0, 1.5, 1.8, 2.4))
            p.add("spike", boss, bar(x + 1.4, cy + 1.0, x + 4.2, cy + 1.0, 1.0, 2.6, 0.95))
        return p
    x = s["off"][0] + (-1.2 if f == "down" else -1.4)
    r = 5.2
    inside = f == "up"

    def trim(px_, py_, h):
        d = math.hypot(px_ - x, (py_ - cy) * 0.95)
        if d > r - 1.1:
            return rim
        if inside:
            return "leather" if abs(py_ - cy) < 0.8 else None
        if d > r - 2.4:
            return ring
        return None
    p.add("shield", field, ell(x, cy, r, r * 1.05, 1.3), trim)
    if not inside and star:
        for ang in range(8):
            a = ang * math.pi / 4
            k = 2.6 if ang % 2 == 0 else 1.9
            p.px(x + math.cos(a) * k, cy + math.sin(a) * k, rim, 6 if ang % 2 == 0 else 4)
    if not inside:
        p.add("boss", boss, ell(x, cy, 1.4, 1.5, 2.4))
        p.px(x - 0.4, cy - 0.4, boss, 6)
    return p


# --- the creatures' signatures (GEAR_BUILD S to U): each of its creature's matter --------------

def _held_blade(s, length, lean=None):
    """The hand, the blade's direction and its outward side for a short blade held as dagger_soft holds it."""
    hx, hy = s["main"]
    if lean is None:
        lean = {"down": -6.5, "up": 6.5, "right": 7.5}[s["facing"]]
    length = min(length, H - 3.0 - hy)
    dx, dy = lean * length / 29.0, length
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    if (nx < 0) != (lean < 0):
        nx, ny = -nx, -ny
    return hx, hy, ux, uy, nx, ny, L, lean, length


def broodfang(s):
    """Broodfang: a spider's fang of black chitin, barbed along its back, the grip bound in web-silk,
    a cluster of red eyes in the pommel."""
    curve = 2.6
    p = dagger_soft(s, "chitin", "chitin", "silk", 12.5, 2.6, 3.0, curve=curve, gem="gem_red")
    hx, hy, ux, uy, nx, ny, L, lean, length = _held_blade(s, 12.5)
    for t in (0.35, 0.65):          # barbs on the back of the fang, raking toward the hilt
        a = 1.8 + (L - 1.8) * t
        bend = curve * t * t
        x, y = hx + ux * a + nx * bend - nx * 2.0, hy + uy * a + ny * bend - ny * 2.0
        p.add("barb", "chitin", bar(x, y, x - nx * 2.2 - ux * 1.8, y - ny * 2.2 - uy * 1.8, 0.8, 2.4, 0.9))
    px_, py_ = hx - ux * 3.6, hy - uy * 3.6
    p.px(px_ + 1, py_, "gem_red", 4)
    p.px(px_ - 1, py_ + 1, "gem_red", 4)
    return p


def sabre_rough(s, blade="iron", guard="iron", grip="leather", length=22.0, half=2.2, curve=3.6, cup=False, rag=None):
    """A curved blade worn by sea and road: a knuckle-bow round the hand (or a full cup guard, `cup`),
    and a rag tied at the hilt (`rag`)."""
    p = Part()
    hx, hy, ux, uy, nx, ny, L, lean, length = _held_blade(s, length)
    _short_blade(p, s, hx, hy, lean, "", blade, guard, grip, length, half, 2.4, curve, False, pommel=guard)
    g = (hx + ux * 1.6, hy + uy * 1.6)
    pm = (hx - ux * 3.6, hy - uy * 3.6)
    if cup:             # a shell of metal over the knuckles
        p.add("cup", guard, ell(hx + ux * 0.6 + nx * 1.4, hy + uy * 0.6 + ny * 1.4, 3.2, 3.0, 2.2))
        p.px(hx + ux * 0.6 + nx * 1.4 - 0.6, hy + uy * 0.6 + ny * 1.4 - 0.8, guard, 6)
    else:
        mid = (hx - ux * 1.0 + nx * 2.8, hy - uy * 1.0 + ny * 2.8)
        p.add("bow", guard, path([(g[0] + nx * 1.4, g[1] + ny * 1.4), mid, pm], 0.7, 2.5))
    if rag:             # a strip of cloth knotted under the guard, hanging loose
        p.add("rag", rag, path([(g[0] - nx * 0.4, g[1] - ny * 0.4), (g[0] - nx * 2.2, g[1] + 1.6),
                                (g[0] - nx * 2.8, g[1] + 3.8)], 0.9, 2.0, 0.4))
    p.anchors["guard"] = g
    return p


def _wisp_head(p, x, y, f):
    """A wisp caught in a cage of roots at the top of the staff."""
    for dx in (-2.4, 0.0, 2.4):
        p.add("root", "darkwood", path([(x + dx * 0.3, y + 1.4), (x + dx * 1.1, y - 1.8), (x + dx * 0.4, y - 5.2)], 0.75, 2.4))
    p.add("wisp", "wisp", ell(x, y - 2.6, 2.0, 2.3, 2.6))
    p.px(x - 0.6, y - 3.4, "wisp", 6)
    p.anchors["top"] = (x, y - 2.6)


def _brand_head(p, x, y, f):
    """The Infernal Brand's top: two horns of an infernal cradling a burning coal."""
    k = 0.75 if f == "right" else 1.0
    for sign in (-1, 1):
        p.add("horn", "bone", path([(x, y + 0.8), (x + sign * 3.2 * k, y - 1.2), (x + sign * 3.6 * k, y - 4.6),
                                    (x + sign * 2.6 * k, y - 6.6)], 1.2, 2.4, 0.8))
    p.add("coal", "ember", ell(x, y - 2.8, 2.2, 2.4, 2.6),
          lambda x_, y_, h: "gem_red" if h < 1.0 else None)
    p.px(x - 0.5, y - 3.6, "ember", 6)
    p.anchors["top"] = (x, y - 2.8)


def club_trollbone(s, bone="bone", wrap="leather", nails="iron"):
    """The Trollbone Club: a troll's thigh-bone, thick and knobbed at the top, bound with leather at
    the grip and driven through with iron nails. Held upright like the mace."""
    p = Part()
    f = s["facing"]
    hx, hy = s["main"]
    o = {"down": -1.0, "up": 1.0, "right": 1.0}[f]
    tilt = 9.5 if f == "right" else 1.8
    rise = 13.5 if f == "right" else 16.0
    by = min(hy + 4.0, H - 3.0)
    bx = hx - o * (tilt * (by - hy) / rise)
    hcx, hcy = hx + o * tilt, hy - rise
    p.add("shaft", bone, tube(hcx, bx, hcy + 1.0, by, 2.4, 1.3, 2.2),
          lambda x, y, h: wrap if abs(y - hy) < 2.6 else None)
    for dx, dy, r in ((-1.6, 0.0, 2.6), (1.7, -0.6, 2.5), (0.0, -2.0, 2.0)):
        p.add("knob", bone, ell(hcx + dx, hcy + dy, r, r * 0.95, 2.4))
    for dx, dy in ((-3.4, 0.4), (3.6, -0.4), (0.6, -4.2)):
        p.px(hcx + dx, hcy + dy, nails, 5)
    p.anchors["head"] = (hcx, hcy)
    return p


def buckler_carapace(s, field="carapace", seam="chitin", rim="dleather"):
    """The Carapace Buckler: a beetle's wing-case, an upright oval domed and split down the middle,
    spotted dark, held by a leather rim. Drawn like round_soft."""
    p = Part()
    f = s["facing"]
    cy = (s["sh"] + s["hip"]) / 2 + 2.5
    if f == "right":
        near = s["near_shield"]
        x = s["cx"] + (4.4 if near else -5.4)
        rx, ry = (3.6, 6.8) if near else (1.8, 6.2)
        p.add("shield", field, ell(x, cy + (1.0 if near else 0.0), rx, ry, 1.8),
              lambda px_, py_, h: rim if (px_ - x) * (1 if near else -1) > rx - 1.0 else None)
        return p
    x = s["off"][0] + (-1.2 if f == "down" else -1.4)
    rx, ry = 5.0, 6.8
    inside = f == "up"

    def trim(px_, py_, h):
        d = math.hypot((px_ - x) / rx, (py_ - cy) / ry)
        if d > 0.84:
            return rim
        if inside:
            return "leather" if abs(py_ - cy) < 0.8 else None
        if abs(px_ - x) < 0.5:
            return seam
        return None
    p.add("shield", field, ell(x, cy, rx, ry, 2.0), trim)
    if not inside:
        for dx, dy in ((-2.2, -2.6), (2.4, -1.4), (-2.0, 2.4), (2.2, 3.0)):
            p.px(x + dx, cy + dy, seam, 1)
        p.px(x - 2.6, cy - 4.0, field, 6)
    return p


def gelshield(s, gel="gel"):
    """The Gelshield: a lump of frozen slime with a wobbling outline, a darker core and bubbles
    caught in it. Drawn like round_soft."""
    p = Part()
    f = s["facing"]
    cy = (s["sh"] + s["hip"]) / 2 + 2.5
    if f == "right":
        near = s["near_shield"]
        x = s["cx"] + (4.4 if near else -5.4)
        rx, ry = (3.8, 6.2) if near else (2.0, 5.6)
        p.add("shield", gel, ell(x, cy + (1.0 if near else 0.0), rx, ry, 2.0))
        if near:
            p.px(x + 1, cy - 1, gel, 6)
        return p
    x = s["off"][0] + (-1.2 if f == "down" else -1.4)
    blobs = [ell(x, cy, 5.6, 5.8, 2.2), ell(x - 3.8, cy - 3.4, 2.6, 2.4, 1.6), ell(x + 3.6, cy + 3.8, 2.6, 2.4, 1.6),
             ell(x + 4.2, cy - 2.6, 2.0, 2.0, 1.4)]
    p.add("shield", gel, lambda x_, y_: max(b(x_, y_) for b in blobs),
          lambda x_, y_, h: "rime" if f != "up" and math.hypot(x_ - x, y_ - cy) < 2.2 else None)
    if f != "up":
        for dx, dy, t in ((-2.6, -1.6, 6), (2.0, -3.4, 6), (3.0, 1.2, 5), (-1.4, 3.2, 5)):
            p.px(x + dx, cy + dy, gel, t)
    return p


def bulwark_gravewarden(s, stone="gravestone", band="iron", skull="bone"):
    """Gravewarden's Bulwark: a tall slab like a barrow's gravestone, arched at the top, bound in
    iron, a skull of bone set in it. Shaped like tower_soft."""
    p = Part()
    f = s["facing"]
    y0, y1 = s["sh"] - 0.5, min(s["knee"] + 3.5, H - 3.0)
    if f == "right":
        near = s["near_shield"]
        x, w = (s["cx"] + 2.0, 3.0) if near else (s["cx"] - 4.0, 2.2)
        if near:
            y0 += 2.0
        p.add("shield", stone, slab(x, y0, y1, w, w, 2.4, 0.3),
              lambda px_, py_, h: band if abs(py_ - (y0 + 4)) < 0.8 or abs(py_ - (y1 - 4)) < 0.8 else None)
        return p
    x = s["off"][0] + (-0.8 if f == "down" else 0.8)
    w = 6.4
    arch = y0 + w * 0.7

    def form(px_, py_):
        if py_ > y1:
            return -1
        if py_ < arch:
            d = math.hypot((px_ - x) / w, (py_ - arch) / (arch - y0))
            return 2.4 * (1 - 0.3 * d * d) if d < 1 else -1
        d = abs(px_ - x) / w
        return 2.4 * (1 - 0.3 * d * d) if d < 1 else -1
    inside = f == "up"
    p.add("shield", stone, form,
          lambda px_, py_, h: band if abs(py_ - (arch + 1.5)) < 0.8 or abs(py_ - (y1 - 3.0)) < 0.8
          else ("leather" if inside and abs(px_ - x) < 0.8 else None))
    if not inside:
        sy = arch + 5.5
        p.add("skull", skull, ell(x, sy, 2.4, 2.2, 2.4))
        p.add("jaw", skull, ell(x, sy + 2.2, 1.5, 1.0, 2.2))
        for dx in (-0.9, 0.9):
            p.px(x + dx, sy + 0.2, stone, 0)
        for dx, dy in ((-4.2, 2.0), (4.2, 2.0), (-4.2, 9.0), (4.2, 9.0)):
            p.px(x + dx, arch + dy, band, 5)
    return p


def helm_hermit_shell(s, shell="shell", ridge="pale"):
    """The Hermit's Shell Helm: a crab's coiled shell worn over the head, ridged, its spire turning
    up behind; the face stays open."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    rib = lambda x, y, h: ridge if abs((math.hypot(x - cx, y - (cy - r)) * 1.0) % 3.2 - 1.6) < 0.4 else None
    if f == "up":
        p.add("shell", shell, ell(cx, cy - 0.6, r + 1.2, r + 1.0, 1.9), rib)
        p.add("spire", shell, path([(cx + 1.0, cy - r), (cx + 3.6, cy - r - 3.4), (cx + 2.6, cy - r - 6.6)], 2.8, 2.2, 0.85), rib)
        return p
    if f == "right":
        p.add("spire", shell, path([(cx - 2.0, cy - r + 1.0), (cx - 4.8, cy - r - 2.4), (cx - 4.0, cy - r - 6.2)], 2.8, 2.2, 0.85), rib)
        p.add("shell", shell, cut(ell(cx - 0.4, cy - r * 0.3, r + 1.2, r + 0.4, 1.9), ell(cx + r * 0.9, cy + r * 0.7, r * 0.95, r * 0.9)),
              rib)
        return p
    p.add("spire", shell, path([(cx + 2.0, cy - r + 0.5), (cx + 4.6, cy - r - 3.0), (cx + 3.6, cy - r - 6.4)], 2.8, 2.2, 0.85), rib)
    p.add("shell", shell, cut(ell(cx, cy - r * 0.3, r + 1.2, r + 0.4, 1.9), ell(cx, cy + r * 0.66, r * 0.92, r * 0.84)), rib)
    p.px(cx - r * 0.5, cy - r * 0.9, shell, 6)
    return p


def cap_toadskin(s):
    """The Toadskin Cap: batch I's leather cap in a bull toad's warty green skin, its two bulging
    eyes on top."""
    p = cap_leather(s, "toadskin", "dleather", "toadskin")
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    _wrap_trim(p, ("crown",), lambda x, y, h: "dleather" if (int(x) * 5 + int(y) * 3) % 9 == 0 and h > 0.5 else None)
    if f == "right":
        eyes = [(cx + 1.6, cy - r - 0.8)]
    else:
        eyes = [(cx - 3.0, cy - r - 0.4), (cx + 3.0, cy - r - 0.4)]
    for ex, ey in eyes:
        p.add("eye", "toadskin", ell(ex, ey, 2.4, 2.2, 2.0))
        if f != "up":
            p.add("ball", "amber", ell(ex + (0.4 if f == "right" else 0), ey - 0.2, 1.4, 1.3, 2.4))
            p.px(ex + (0.6 if f == "right" else 0), ey, "hair_black", 0)
    return p


def circlet_basilisk(s, band="drake", eye="amber"):
    """The Basilisk Eye Circlet: a band of serpent scales round the brow holding one great amber eye
    with a slit pupil."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    y = cy - r * 0.42
    if f == "up":
        p.add("band", band, path([(cx - r - 0.2, y + 0.6), (cx, y - 0.4), (cx + r + 0.2, y + 0.6)], 1.5, 2.4))
        return p
    if f == "right":
        p.add("band", band, path([(cx - r - 0.2, y - 0.6), (cx + 0.2, y - 0.2), (cx + r * 0.92, y + 0.6)], 1.5, 2.4))
        p.add("eye", eye, ell(cx + r * 0.82, y - 0.4, 1.2, 1.9, 2.6))
        p.px(cx + r * 0.88, y - 0.4, "hair_black", 0)
        return p
    p.add("band", band, path([(cx - r - 0.3, y - 0.4), (cx, y + 0.7), (cx + r + 0.3, y - 0.4)], 1.5, 2.4))
    p.add("setting", "brass", ell(cx, y - 0.8, 3.4, 2.8, 2.4))
    p.add("eye", eye, ell(cx, y - 0.8, 2.7, 2.1, 2.7))
    for dy in (-2, -1, 0):
        p.px(cx, y - 0.6 + dy, "hair_black", 0)
    p.px(cx - 1.0, y - 1.4, eye, 6)
    return p


def helm_salamander(s):
    """The Salamander Helm: batch I's open helm in a salamander's orange-red hide, spotted black, a
    spined frill of ember for a crest."""
    p = helm_soft(s, "salamander", "char", "ember")
    _wrap_trim(p, ("dome",), lambda x, y, h: "chitin" if (int(x) * 7 + int(y) * 3) % 11 == 0 and h > 0.6 else None)
    return p


def _reshape(p, names, change):
    """Change the form of chosen forms of a finished Part: change(form) -> new form."""
    p.shapes = [(n, m, change(f) if n in names else f, t) for (n, m, f, t) in p.shapes]


def leather_greypelt(s):
    """The Greypelt Jerkin: batch J's leathers in a grey wolf's shaggy pelt, the hem left ragged, a
    fur collar and a string of teeth across the chest."""
    p = leather_soft(s, "greypelt", "dleather", "dleather", "leather", "bone", collar="fur")
    cx, hip = s["cx"], s["hip"]
    xs = [cx + k * 2.2 for k in range(-4, 5)]
    _reshape(p, ("skirt",), lambda f: _scallops(f, xs, hip - 0.4, 1.0))
    if s["facing"] == "down":
        for dx in (-3, -1.5, 0, 1.5, 3):
            p.px(cx + dx, s["sh"] + 1.6 + abs(dx) * -0.3 + 0.9, "bone", 6)
    return p


def leather_sirenscale(s):
    """Sirenscale Leathers: batch J's leathers in a siren's sea-green scales, a coral belt with a
    pearl buckle, a sea-foam scarf over one shoulder."""
    return leather_soft(s, "sirenscale", "dleather", "dleather", "shell", "pearl", halfcape="seafoam")


def mail_drakescale(s):
    """Drakescale Mail: batch K's mail in a drake's red scales with bone trim, a pale ribbed belly in
    front, spines down the back and on the shoulders."""
    p = mail_soft(s, "drakescale", "dleather", "dleather", "dleather", trim="bone")
    cx, f, sh, waist = s["cx"], s["facing"], s["sh"], s["waist"]
    if f == "right":
        for i in range(4):
            y = sh + 1.0 + i * 3.0
            p.add("spine", "bone", bar(cx - 4.6, y, cx - 7.0, y - 1.4, 0.9, 2.4, 0.9))
        return p
    if f == "down":
        _insert_before(p, "belt", ("belly", "bone", slab(cx, sh + 1.2, waist, 2.6, 2.2, 0.6, 0.3),
                                   lambda x, y, h: "dleather" if int(y) % 2 == 0 else None))
    else:
        for i in range(5):
            y = sh + 0.8 + i * 3.0
            p.add("spine", "bone", bar(cx, y + 1.0, cx, y - 1.6, 1.1, 2.4, 0.9))
    for sign in s["sides"]:
        bx = cx + sign * (s["sh_w"] + 0.6)
        p.add("spike", "bone", bar(bx, sh + 0.4, bx + sign * 1.6, sh - 3.0, 1.0, 2.4, 0.9))
    return p


def plate_golemheart(s):
    """Golemheart Plate: batch M's plate in rough golem stone, boulders for shoulders, a burning
    heart-stone in the chest with cracks of ember running from it."""
    p = plate_soft(s, "golemstone", "iron", None, under="golemstone", boots="golemstone")
    cx, f, sh, waist = s["cx"], s["facing"], s["sh"], s["waist"]
    mid = (sh + waist) / 2
    cracks = lambda x, y, h: "ember" if f == "down" and (abs((x - cx) - (y - mid) * 0.8) < 0.45
                                                          or abs((x - cx) + (y - mid) * 0.9) < 0.45) and abs(y - mid) < 4.5 else None
    _wrap_trim(p, ("torso",), cracks)
    if f == "right":
        p.add("boulder", "golemstone", ell(cx - 0.4, sh + 0.4, 4.6, 4.0, 1.9))
        return p
    for sign in s["sides"]:
        p.add("boulder", "golemstone", ell(cx + sign * (s["sh_w"] + 1.2), sh + 0.2, 4.4, 3.8, 1.9))
    if f == "down":
        p.add("heart", "ember", ell(cx, mid, 2.0, 2.2, 2.6), lambda x, y, h: "gem_red" if h < 1.0 else None)
        p.px(cx - 0.5, mid - 0.8, "ember", 6)
    return p


def robe_wailing(s):
    """The Shroud of the Wailing: batch L's robe in a banshee's pale grave-cloth, torn into points at
    the hem and sleeves, a dark void of a panel down the front."""
    p = robe_soft(s, "shroud", "shroud", panel="shadow", mantle="shroud")
    cx, foot = s["cx"], s["foot"]
    hem = foot - 1.2
    xs = [cx + k * 3.0 for k in range(-5, 6)]
    _reshape(p, ("robe",), lambda f: _scallops(f, xs, hem + 0.2, 1.7))
    return p


# --- the fine line (GEAR_BUILD V onward): one recipe per family, by tier ------------------------
# Tier 2 blackened, 3 brass-bound, 4 silver-chased, 5 masterwork. Each tier is the same shape made
# richer: a darker or finer metal, trim on more edges, a dye, a gem at 4 and 5, one added feature at 5.

FINE = {
    2: dict(metal="dsteel", trim="iron", dye="shadow", gem=None, wood="darkwood", rings="ashmail"),
    3: dict(metal="steel", trim="brass", dye="crimson", gem=None, wood="wood", rings="mail"),
    4: dict(metal="steel", trim="silver", dye="blue", gem="crystal", wood="ashwood", rings="mail"),
    5: dict(metal="mithril", trim="brass", dye="violet", gem="gem_red", wood="darkwood", rings="mithrilmail"),
}


def hood_soft(s, cloth="violet", trim=None, gem=None):
    """A cloth hood over the head and shoulders that leaves the face bare; trim round the face, a gem
    on the brow."""
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    if f == "up":
        p.add("drape", cloth, ell(cx, cy + r + 0.8, r + 2.6, 3.4, 1.3))
        p.add("hood", cloth, ell(cx, cy - 0.4, r + 1.6, r + 1.9, 1.7))
        p.add("peak", cloth, ell(cx, cy - r - 1.2, 2.4, 2.0, 1.6))
        return p
    if f == "right":
        face = (cx + r * 0.85, cy + 1.8, r * 0.72, r * 0.92)
        edge = lambda x, y, h: trim if trim and math.hypot((x - face[0]) / (face[2] + 1.2), (y - face[1]) / (face[3] + 1.2)) < 1.0 else None
        p.add("drape", cloth, ell(cx - 2.0, cy + r + 0.6, r + 0.8, 3.2, 1.3))
        p.add("hood", cloth, cut(ell(cx - 0.6, cy - 0.4, r + 1.6, r + 1.9, 1.7), ell(*face)), edge)
        p.add("peak", cloth, ell(cx - 2.6, cy - r - 0.8, 2.6, 2.0, 1.6))
        if gem:
            p.px(cx + r * 0.62, cy - r * 0.55, gem, 6)
        return p
    face = (cx, cy + 1.6, r * 0.8, r * 0.9)
    edge = lambda x, y, h: trim if trim and math.hypot((x - face[0]) / (face[2] + 1.2), (y - face[1]) / (face[3] + 1.2)) < 1.0 else None
    p.add("drape", cloth, ell(cx, cy + r + 1.0, r + 2.6, 3.2, 1.3), edge)
    p.add("hood", cloth, cut(ell(cx, cy - 0.4, r + 1.6, r + 1.9, 1.7), ell(*face)), edge)
    if gem:
        p.add("gem", gem, ell(cx, cy - r * 0.62, 1.2, 1.2, 2.8))
        p.px(cx - 0.4, cy - r * 0.62 - 0.4, gem, 6)
    return p


def tower_fine(s, field="steel", rim="silver", gem=None, band=None):
    """A tall shield faced in metal (not planks): a rim, a cross of trim, a boss with a gem; `band`
    a dyed stripe down the middle. Shaped like tower_soft."""
    p = Part()
    f = s["facing"]
    y0, y1 = s["sh"] + 0.5, min(s["knee"] + 3.5, H - 3.0)
    if f == "right":
        near = s["near_shield"]
        x, w = (s["cx"] + 2.0, 3.0) if near else (s["cx"] - 4.0, 2.2)
        if near:
            y0 += 2.0
        p.add("shield", field, slab(x, y0, y1, w, w, 2.4, 0.3),
              lambda px_, py_, h: rim if abs(px_ - x) > w - 1.1 or py_ - y0 < 1.1 or y1 - py_ < 1.1 else None)
        return p
    x = s["off"][0] + (-0.8 if f == "down" else 0.8)
    w = 6.4
    inside = f == "up"
    mid = (y0 + y1) / 2

    def trim(px_, py_, h):
        if w - abs(px_ - x) < 1.1 or py_ - y0 < 1.1 or y1 - py_ < 1.1:
            return rim
        if inside:
            return "leather" if abs(py_ - (mid - 3)) < 0.8 or abs(py_ - (mid + 3)) < 0.8 else None
        if abs(py_ - mid) < 0.8 or abs(px_ - x) < 0.8:
            return rim
        if band and abs(px_ - x) < 2.6:
            return band
        return None
    p.add("shield", field, slab(x, y0, y1, w, w, 2.4, 0.3), trim)
    if not inside:
        p.add("boss", rim, ell(x, mid, 2.0, 2.0, 2.6))
        if gem:
            p.px(x, mid, gem, 5)
            p.px(x - 0.6, mid - 0.6, gem, 6)
    return p


def fine(s, family, tier):
    """The fine line's piece of `family` at `tier` (2 to 5)."""
    t = FINE[tier]
    m, tr, dye, gem, wood = t["metal"], t["trim"], t["dye"], t["gem"], t["wood"]
    cx, f, sh = s["cx"], s["facing"], s["sh"]
    if family == "sword":
        return sword_one(s, m, tr, dye if tier >= 3 else "dleather", 26.0 + tier, 2.5 + 0.1 * tier,
                         guard_w=4.6 + 0.4 * tier, pommel=tr, gem=gem, fuller=tr if tier >= 4 else None)
    if family == "axe":
        return axe_soft(s, m, wood, "silver" if tier >= 4 else None, tr if tier >= 3 else None,
                        spike=tier == 4, double=tier >= 5)
    if family == "mace":
        return mace_soft(s, m, tr if tier >= 3 else m, tr if tier >= 4 else None, gem, wood)
    if family == "blades":
        return dagger_soft(s, m, tr, dye if tier >= 3 else "dleather", 12.0 + 0.3 * tier, 2.4, 3.0 + 0.15 * tier,
                           curve=1.6, twin=True, pommel=tr if tier >= 4 else None, gem=gem)
    if family == "fists":
        return fists_soft(s, "dleather", wrap=dye if tier >= 3 else "leather", bar_mat=m,
                          spikes=tr if tier >= 4 else None, studs=tr if tier >= 3 else None, gem=gem)
    if family == "staff":
        return staff_soft(s, wood, knot=tier == 2, bands=tr if tier >= 3 else None, claw=m if tier >= 4 else None,
                          gem=gem, bands2=dye if tier >= 5 else None, light=False)
    if family == "bow":
        return bow_soft(s, wood, 14.0 + tier, 3.4 + 0.1 * tier, grip=dye if tier >= 3 else "dleather",
                        tips=tr if tier >= 3 else None, bands=tr if tier >= 4 else None, recurve=tier >= 4)
    if family == "plate":
        p = plate_soft(s, m, tr, dye if tier >= 4 else None, "mail", "dleather", full=tier >= 5)
        if gem and f == "down":
            mid = (sh + s["waist"]) / 2
            p.add("gem", gem, ell(cx, mid - 1.0, 1.4, 1.4, 2.6))
            p.px(cx - 0.4, mid - 1.4, gem, 6)
        return p
    if family == "mail":
        p = mail_soft(s, t["rings"], dye if tier >= 3 else "leather", "dleather", "dleather", trim=tr if tier >= 3 else None)
        if tier >= 5 and f != "right":
            knee = s["hip"] + (s["knee"] - s["hip"]) * 0.55
            _insert_before(p, "belt", ("tabard", dye, slab(cx, sh + 1.2, knee + 1.4, 2.8, 3.3, 0.6, 0.3),
                                       lambda x, y, h: tr if y > knee + 0.2 else None))
            if f == "down":
                p.px(cx, sh + 5.0, gem, 5)
                p.px(cx - 0.5, sh + 4.4, gem, 6)
        return p
    if family == "leather":
        jerkin = {2: "shadow", 3: "dleather", 4: "leather", 5: "dleather"}[tier]
        return leather_soft(s, jerkin, "dleather", "dleather", dye if tier >= 3 else "dleather", tr,
                            studs=(tr if tier == 3 else m) if tier >= 3 else None, collar="fur" if tier == 4 else None,
                            halfcape=dye if tier >= 5 else None)
    if family == "robe":
        if tier == 2:
            return robe_soft(s, "shadow", "dleather")
        if tier == 3:
            return robe_soft(s, "crimson", tr, hem_trim=tr)
        if tier == 4:
            return robe_soft(s, "blue", tr, hem_trim=tr, panel="pale", clasp=gem)
        return robe_soft(s, "silk", dye, hem_trim=tr, panel=dye, mantle=dye, mantle_trim=tr, clasp=gem)
    if family == "helm":
        p = helm_soft(s, m, tr if tier >= 3 else None, dye if tier >= 4 else None)
        if gem and f != "up":
            r = s["hr"]
            p.px(cx + (r * 0.8 if f == "right" else 0.0), s["head"] - r * 0.85, gem, 5)
        return p
    if family == "hood":
        return hood_soft(s, {2: "shadow", 3: "crimson", 4: "blue", 5: "violet"}[tier], tr if tier >= 3 else None, gem)
    if family == "circlet":
        return circlet(s, {2: "dsteel", 3: "brass", 4: "silver", 5: "mithril"}[tier], gem=gem,
                       points=3 if tier >= 5 else 0)
    if family == "buckler":
        if tier <= 3:       # planks, not the metal face and compass star of tiers 4 and 5
            return round_soft(s, wood, tr if tier == 3 else m, tr if tier == 3 else m)
        return buckler_corsair(s, {2: "dsteel", 3: "wood", 4: "steel", 5: "mithril"}[tier], dye if tier >= 3 else m, tr, m)
    if family == "tower":
        if tier <= 3:
            return tower_soft(s, wood, tr)
        return tower_fine(s, m, tr, gem, dye if tier >= 5 else None)
    raise ValueError(family)


# family -> (slot, look name stem)
FINE_LOOKS = {
    "sword": ("weapon", "sword"), "axe": ("weapon", "axe"), "mace": ("weapon", "mace"), "blades": ("weapon", "blades"),
    "fists": ("weapon", "fists"), "staff": ("weapon", "staff"), "bow": ("weapon", "bow"), "plate": ("armor", "plate"),
    "mail": ("armor", "mail"), "leather": ("armor", "leather"), "robe": ("armor", "robe"), "helm": ("helmet", "helm"),
    "hood": ("helmet", "hood"), "circlet": ("helmet", "circlet"), "buckler": ("shield", "buckler"),
    "tower": ("shield", "tower"),
}
FINE_TIER_NAMES = {2: "blackened", 3: "brass", 4: "silver", 5: "masterwork"}


# --- the plain shop line (GEAR_BUILD Z): one material, plain shapes ------------------------------

def _runes_round(p, s, n=4, r=3.4):
    """Rune pixels round a small shield's middle, seen from the front only."""
    if s["facing"] != "down":
        return p
    x = s["off"][0] - 1.2
    cy = (s["sh"] + s["hip"]) / 2 + 2.5
    for i in range(n):
        a = i * 2 * math.pi / n + 0.4
        p.px(x + math.cos(a) * r, cy + math.sin(a) * r, "rune", 5)
    return p


def plain(s, kind):
    """The sold pieces: the family's shape in one plain material, told apart by small things."""
    cx, f, sh = s["cx"], s["facing"], s["sh"]
    if kind == "sword_broad":
        return sword_one(s, "steel", "iron", "leather", 30.0, 3.1, guard_w=5.8)
    if kind == "axe_bearded":
        return axe_soft(s, "iron", "wood", band="leather")
    if kind == "axe_broad":
        return axe_soft(s, "steel", "wood", band="iron", long=True)
    if kind == "mace_flanged":
        return mace_soft(s, "iron", "iron", "iron", haft="darkwood")
    if kind == "mace_warden":
        return mace_soft(s, "steel", "steel", "iron", haft="dleather")
    if kind == "dirks_paired":
        return dagger_soft(s, "iron", "iron", "leather", 11.5, 2.3, 3.0, twin=True)
    if kind == "stilettos":
        return dagger_soft(s, "steel", "iron", "dleather", 13.5, 1.6, 2.6, twin=True)
    if kind == "fists_bronze":
        return fists_soft(s, "leather", wrap="dleather", bar_mat="bronze", cuff="bronze")
    if kind == "staff_yew":
        return staff_soft(s, "yew")
    if kind == "staff_bound":
        return staff_soft(s, "wood", knot=False, bands="iron", light=False)
    if kind == "bow_hunting":
        return bow_soft(s, "wood", 14.5, 3.4, grip="dleather")
    if kind == "bow_horn":
        return bow_soft(s, "horn", 14.0, 3.4, grip="leather", tips="bone", recurve=True)
    if kind == "plate_banded":
        p = plate_soft(s, "iron", "iron", None, "mail", "dleather")
        _wrap_trim(p, ("torso", "back", "chest"), lambda x, y, h: "dsteel" if int(y) % 3 == 0 else None)
        return p
    if kind == "mail_ring":
        p = mail_soft(s, "leather", "dleather", "dleather", "dleather")
        _wrap_trim(p, ("leather",), lambda x, y, h: "iron" if int(x) % 3 == 0 and int(y) % 3 == 0 else None)
        return p
    if kind == "mail_splint":
        p = mail_soft(s, "mail", "leather", "leather", "dleather", trim="iron")
        _wrap_trim(p, ("torso", "skirt", "back", "chest"), lambda x, y, h: "steel" if int(x) % 3 == 0 else None)
        return p
    if kind == "mail_lamellar":
        p = mail_soft(s, "steel", "leather", "leather", "dleather")
        _wrap_trim(p, ("steel",), lambda x, y, h: "dsteel" if int(y) % 2 == 0 and (int(x) + int(y) // 2) % 3 == 0 else
                   ("leather" if int(y) % 4 == 0 else None))
        return p
    if kind == "leather_hardened":
        return leather_soft(s, "leather", "dleather", "dleather", "dleather", "iron", studs="iron")
    if kind == "leather_boiled":
        return leather_soft(s, "boiled", "dleather", "dleather", "leather", "iron")
    if kind == "robe_wool":
        return robe_soft(s, "wool", "leather")
    if kind == "robe_scholar":
        return robe_soft(s, "wool", "undyed", hem_trim="undyed", panel="undyed")
    if kind == "helm_nasal":
        return helm_soft(s, "iron", "dleather")
    if kind == "helm_barred":
        p = helm_soft(s, "steel", "iron")
        r, cy = s["hr"], s["head"]
        if f == "down":
            for dx in (-2.5, 2.5):
                for dy in range(int(-r * 0.2), int(r * 0.6)):
                    p.px(cx + dx, cy + dy, "steel", 4)
        elif f == "right":
            for dy in range(int(-r * 0.2), int(r * 0.6)):
                p.px(cx + r * 0.95, cy + dy, "steel", 4)
        return p
    if kind == "helm_visored":
        return helm_closed(s, "iron", "iron")
    if kind == "cap_padded":
        p = cap_leather(s, "wool", "leather", "undyed")
        _wrap_trim(p, ("crown",), lambda x, y, h: "undyed" if (int(x) + int(y)) % 4 == 0 and h > 0.5 else None)
        return p
    if kind == "cap_hide":
        return cap_leather(s, "dleather", "leather", "leather")
    if kind == "hood_fur":
        return hood_soft(s, "fur")
    if kind == "hood_ranger":
        return hood_soft(s, "forest", "dleather")
    if kind == "circlet_copper":
        return circlet(s, "copper")
    if kind == "circlet_bronze":
        return circlet(s, "bronze")
    if kind == "circlet_gilded":
        return circlet(s, "brass", points=3)
    if kind == "buckler_iron":
        return buckler_corsair(s, "iron", "iron", "dsteel", "iron", star=False)
    if kind == "shield_round":
        return round_soft(s, "darkwood", "iron", "steel")
    if kind == "buckler_steel":
        return buckler_corsair(s, "steel", "steel", "iron", "steel", star=False)
    if kind == "buckler_runed":
        return _runes_round(buckler_corsair(s, "dsteel", "dsteel", "iron", "steel", star=False), s)
    if kind == "shield_heater":
        return shield2(s, "leather", "iron")
    if kind == "pavise":
        return tower_soft(s, "darkwood", "iron", cross=False)
    if kind == "tower_runed":
        p = tower_fine(s, "dsteel", "iron")
        if f == "down":
            x = s["off"][0] - 0.8
            y0, y1 = sh + 0.5, min(s["knee"] + 3.5, H - 3.0)
            for dy in (0.22, 0.38, 0.62, 0.78):
                p.px(x - 3.2, y0 + (y1 - y0) * dy, "rune", 5)
                p.px(x + 3.2, y0 + (y1 - y0) * dy, "rune", 5)
        return p
    raise ValueError(kind)


PLAIN_LOOKS = {
    "weapon": ("sword_broad", "axe_bearded", "axe_broad", "mace_flanged", "mace_warden", "dirks_paired", "stilettos",
               "fists_bronze", "staff_yew", "staff_bound", "bow_hunting", "bow_horn"),
    "armor": ("plate_banded", "mail_ring", "mail_splint", "mail_lamellar", "leather_hardened", "leather_boiled",
              "robe_wool", "robe_scholar"),
    "helmet": ("helm_nasal", "helm_barred", "helm_visored", "cap_padded", "cap_hide", "hood_fur", "hood_ranger",
               "circlet_copper", "circlet_bronze", "circlet_gilded"),
    "shield": ("buckler_iron", "shield_round", "buckler_steel", "buckler_runed", "shield_heater", "pavise", "tower_runed"),
}


# --- jewellery icons (ITEMS I6): rings and amulets have no worn look, only a bag icon -----------
# Drawn with the gear line's forms and light, at twice the detail (RES 2), into a 32 by 32 unit
# box: the 64 by 64 assets/item_<id>.png the view falls back to (view/main.gd _item_icon).

def _ring(p, band, cx=16.0, cy=19.0, rx=10.0, ry=6.6, w=2.6, trim=None):
    """A ring seen from above and in front: an upright oval band."""
    p.add("band", band, cut(ell(cx, cy, rx, ry, 1.6), ell(cx, cy + 0.6, rx - w, ry - w * 0.75)), trim)


def _chain(p, mat, pts, step=1.5, r=0.8):
    """A chain of small links along a bent line."""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) / step))
        for i in range(n):
            t = i / n
            p.add("link", mat, ell(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r, r * (0.7 if i % 2 else 1.0), 2.2))


def _amulet_chain(p, mat, bottom=15.0):
    _chain(p, mat, [(3.0, 3.0), (6.0, 10.0), (11.0, bottom - 1.0), (16.0, bottom)])
    _chain(p, mat, [(29.0, 3.0), (26.0, 10.0), (21.0, bottom - 1.0), (16.0, bottom)])


def jewel(item):
    p = Part()
    if item == "silver_band":
        _ring(p, "silver", w=3.0)
    elif item == "twisted_silver_ring":
        _ring(p, "silver", w=2.8, trim=lambda x, y, h: "dsteel" if int((math.atan2((y - 19) / 6.6, (x - 16) / 10) * 9) % 2) == 0 else None)
    elif item == "gold_signet":
        _ring(p, "brass", cy=21.0, rx=9.0, ry=5.6, w=2.4)
        p.add("face", "brass", ell(16, 12.5, 6.2, 4.6, 1.8))
        p.add("seal", "brass", ell(16, 12.2, 4.4, 3.0, 0.8))
        for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):     # an engraved mark: a small diamond
            p.px(16 + dx, 12 + dy, "brass", 1)
    elif item == "tideglass_ring":
        _ring(p, "silver", cy=21.5, rx=9.0, ry=5.6, w=2.2)
        for sx in (-1, 1):
            p.add("claw", "silver", bar(16 + sx * 3.6, 16.5, 16 + sx * 5.0, 12.0, 0.9, 2.4, 0.6))
        p.add("stone", "tideglass", ell(16, 12.0, 5.4, 4.8, 2.6))
        p.px(14, 10, "tideglass", 6)
        p.px(13, 11, "tideglass", 6)
        for dx in (-2, 0, 2):           # a wave caught in the glass
            p.px(16 + dx, 13 + (dx % 4 == 0), "seafoam", 6)
    elif item == "ember_seal":
        _ring(p, "ashplate", cy=21.5, rx=9.0, ry=5.6, w=2.6)
        p.add("face", "ashplate", ell(16, 12.5, 6.6, 5.0, 1.8))
        p.add("seal", "gem_red", ell(16, 12.3, 4.6, 3.4, 2.4))
        for dx, dy, t in ((0, -2, 6), (0, -1, 6), (-1, 0, 5), (0, 0, 6), (1, 0, 5), (-1, 1, 4), (0, 1, 5), (1, 1, 4)):
            p.px(16 + dx, 12.5 + dy, "ember", t)
    elif item == "silver_pendant":
        _amulet_chain(p, "silver")
        p.add("loop", "silver", ell(16, 16.0, 1.4, 1.4, 2.0))
        p.add("drop", "silver", lambda x, y: max(ell(16, 23.5, 4.2, 4.6, 2.4)(x, y),
                                                  bar(16, 17.5, 16, 22.0, 2.4, 2.4, 0.8)(x, y)))
    elif item == "gold_locket":
        _amulet_chain(p, "brass")
        p.add("loop", "brass", ell(16, 16.0, 1.4, 1.4, 2.0))
        p.add("locket", "brass", ell(16, 23.5, 5.4, 6.4, 2.2),
              lambda x, y, h: "brass" if h > 1.2 else None)
        p.add("lid", "brass", ell(16, 23.5, 3.8, 4.8, 1.0))
        for dy in range(-3, 4):          # the seam of the lid
            p.px(19, 23.5 + dy, "brass", 1)
    elif item == "troll_heart_amulet":
        _amulet_chain(p, "dleather", 14.0)
        p.add("heart", "gem_red", lambda x, y: max(ell(13.6, 20.5, 3.8, 3.6, 2.2)(x, y), ell(18.4, 20.5, 3.8, 3.6, 2.2)(x, y),
                                                    slab(16, 21.0, 28.5, 7.2, 0.4, 2.0, 0.2)(x, y)),
              lambda x, y, h: "rime" if (int(x) * 5 + int(y) * 3) % 13 == 0 and h > 1.4 else None)
        for sx in (-1, 0, 1):           # a claw of bone gripping its top
            p.add("claw", "bone", bar(16 + sx * 3.0, 14.5, 16 + sx * 4.0, 19.0, 0.9, 2.4, 0.7))
    elif item == "wailing_lantern":
        _amulet_chain(p, "dsteel", 13.0)
        p.add("ring", "dsteel", ell(16, 14.0, 1.6, 1.4, 2.0))
        p.add("cap", "dsteel", ell(16, 16.6, 4.4, 2.0, 2.0))
        p.add("light", "shroud", ell(16, 22.5, 3.8, 5.4, 2.6),
              lambda x, y, h: "pearl" if h > 2.0 else None)
        for dx in (-3.6, 0.0, 3.6):     # the cage
            p.add("bar", "dsteel", bar(16 + dx * 0.9, 17.4, 16 + dx, 27.0, 0.6, 2.4))
        p.add("base", "dsteel", ell(16, 28.0, 4.2, 1.6, 2.0))
        p.px(15, 21, "violet", 3)       # a face in the light, two dark eyes
        p.px(17, 21, "violet", 3)
    elif item == "sun_kings_medallion":
        _amulet_chain(p, "brass", 12.5)
        for i in range(12):             # rays round the disc
            a = i * math.pi / 6
            p.add("ray", "brass", bar(16 + math.cos(a) * 5.0, 21.5 + math.sin(a) * 5.0,
                                      16 + math.cos(a) * 8.2, 21.5 + math.sin(a) * 8.2, 1.0, 2.4, 0.9))
        p.add("disc", "brass", ell(16, 21.5, 6.0, 6.0, 2.4), lambda x, y, h: "sand" if 3.6 < math.hypot(x - 16, y - 21.5) < 4.4 else None)
        p.add("gem", "turquoise", ell(16, 21.5, 2.6, 2.6, 2.8))
        p.px(15, 20.5, "turquoise", 6)
    elif item == "warding_knot":
        # a magician's charm: an endless knot of silk cord bound in gold, a warding crystal at its heart
        gold = lambda x, y, h: "brass" if (int(x) + int(y)) % 5 == 0 else None
        for dx, dy in ((-4.4, 0.0), (4.4, 0.0), (0.0, -4.4), (0.0, 4.4)):
            p.add("loop", "silk", cut(ell(16 + dx, 13 + dy, 4.6, 4.6, 1.6), ell(16 + dx, 13 + dy, 2.9, 2.9)), gold)
        p.add("heart", "brass", ell(16, 13, 3.0, 3.0, 2.2))
        p.add("crystal", "crystal", ell(16, 13, 1.9, 2.1, 2.8))
        p.px(15, 12, "crystal", 6)
        p.add("cord", "silk", bar(16, 19.5, 16, 22.5, 1.0, 2.2))
        p.add("band", "brass", ell(16, 23.0, 1.8, 1.2, 2.2))
        p.add("tassel", "violet", slab(16, 23.5, 30.0, 1.4, 2.8, 1.2, 0.4))
        for x in (15, 17):
            p.px(x, 29, "violet", 1)
    else:
        raise ValueError(item)
    return p


JEWELS = ("silver_band", "twisted_silver_ring", "gold_signet", "silver_pendant", "gold_locket",
          "tideglass_ring", "ember_seal", "troll_heart_amulet", "wailing_lantern", "sun_kings_medallion",
          "warding_knot")


def jewel_icons(out_dir):
    """Write assets/item_<id>.png for the jewels and charms: 64 by 64, drawn at RES 2."""
    import os
    import gear_sample
    old = gear_sample.RES
    gear_sample.RES = 2
    try:
        for item in JEWELS:
            im = gear_sample.render(jewel(item)).crop((0, 0, 64, 64))
            im.save(os.path.join(out_dir, "item_%s.png" % item))
    finally:
        gear_sample.RES = old


# --- spell scroll icons (SPELLS S0 to S2): one scroll, a seal whose colour and mark tell the school ------

SCROLL_SCHOOLS = {
    # school: (seal material, mark material, cord material)
    "fire": ("gem_red", "ember", "crimson"),
    "frost": ("rime", "pearl", "blue"),
    "lightning": ("amethyst", "brass", "violet"),
    "heal": ("forest", "pale", "forest"),
    "cleanse": ("rune", "pearl", "silk"),
    "poison": ("toadskin", "bone", "dleather"),
    "hold": ("boiled", "iron", "dleather"),
    "ward": ("brass", "silver", "blue"),
    "veil": ("shadow", "silver", "shadow"),
    "gate": ("mithril", "rune", "blue"),
    "bless": ("dawn", "bronze", "pale"),
}
# spell: (school, tier 1 to 3: a plain cord, a cord in the school's colour, gilded rods as well)
SCROLLS = {
    "firebolt": ("fire", 1), "ember_lash": ("fire", 2), "sunwrath": ("fire", 3),
    "frost_shard": ("frost", 1), "hailfall": ("frost", 2), "glacial_maw": ("frost", 3),
    "arc_bolt": ("lightning", 2), "thunderclap": ("lightning", 3),
    "mend": ("heal", 1), "greater_mend": ("heal", 2),
    "cure_poison": ("cleanse", 1), "purify": ("cleanse", 2), "release": ("cleanse", 3),
    "envenom": ("poison", 2),
    "snare": ("hold", 1), "bind": ("hold", 2), "blind": ("hold", 3),
    "second_skin": ("ward", 3),
    "revive": ("heal", 3), "veil": ("veil", 3), "homeward_gate": ("gate", 3),
    # the class scrolls (SPELLS S5): tier 4, doubled gold bands and a gold cord
    "immolate": ("fire", 4), "cataclysm": ("fire", 4), "restore": ("heal", 4), "font_of_life": ("heal", 4),
    "hallowed_ground": ("bless", 4), "blessed_edge": ("bless", 4), "oathguard": ("ward", 4),
}
# a spell's own mark, where two of a school and tier would otherwise look alike
SCROLL_MARK_OF = {"cataclysm": "meteor", "font_of_life": "font", "blessed_edge": "sword"}
def _scroll_mark(p, school, mat, cx, cy):
    """The school's mark on the seal, drawn as small forms so it reads at the bag's size."""
    if school == "fire":
        p.add("mark", mat, path([(cx, cy + 2.2), (cx - 0.4, cy), (cx + 0.6, cy - 2.6)], 1.4, 2.4, 0.9))
    elif school == "frost":
        for a in (0.0, math.pi / 3, 2 * math.pi / 3):
            dx, dy = math.cos(a) * 2.6, math.sin(a) * 2.6
            p.add("mark", mat, bar(cx - dx, cy - dy, cx + dx, cy + dy, 0.5, 2.4))
    elif school == "lightning":
        p.add("mark", mat, path([(cx + 1.4, cy - 2.8), (cx - 0.8, cy - 0.2), (cx + 0.8, cy + 0.2), (cx - 1.2, cy + 2.8)],
                                0.6, 2.4))
    elif school == "heal":
        p.add("mark", mat, bar(cx, cy - 2.4, cx, cy + 2.4, 0.75, 2.4))
        p.add("mark", mat, bar(cx - 2.4, cy, cx + 2.4, cy, 0.75, 2.4))
    elif school == "cleanse":
        p.add("mark", mat, ell(cx, cy + 0.8, 1.6, 1.7, 2.4))
        p.add("mark", mat, bar(cx, cy + 0.4, cx, cy - 2.8, 1.2, 2.4, 0.9))
    elif school == "poison":
        p.add("mark", mat, ell(cx, cy - 0.5, 2.0, 1.9, 2.4))
        p.add("mark", mat, ell(cx, cy + 1.6, 1.2, 0.9, 2.4))
        for dx in (-0.8, 0.8):
            p.px(cx + dx, cy - 0.5, "dleather", 0)
    elif school == "hold":
        for dx in (-1.2, 1.2):
            p.add("mark", mat, cut(ell(cx + dx, cy, 1.7, 1.3, 2.4), ell(cx + dx, cy, 0.8, 0.5)))
    elif school == "veil":                  # a crescent moon
        p.add("mark", mat, cut(ell(cx, cy, 2.4, 2.4, 2.4), ell(cx + 1.2, cy - 0.6, 2.0, 2.0)))
    elif school == "gate":                  # an arch with light in it
        p.add("mark", mat, cut(lambda x, y: 2.4 if abs(x - cx) < 2.2 and cy - 0.6 < y < cy + 2.6 or
                               ((x - cx) / 2.2) ** 2 + ((y - cy + 0.6) / 2.4) ** 2 < 1 and y <= cy - 0.6 else -1,
                               lambda x, y: 1 if abs(x - cx) < 1.0 and y > cy - 1.6 else -1))
        p.add("light", "pearl", bar(cx, cy - 1.4, cx, cy + 2.4, 0.9, 2.6))
    elif school in ("bless", "rays"):        # a sun of short rays
        p.add("mark", mat, ell(cx, cy, 1.3, 1.3, 2.4))
        for i in range(8):
            a = i * math.pi / 4
            p.add("mark", mat, bar(cx + math.cos(a) * 1.6, cy + math.sin(a) * 1.6, cx + math.cos(a) * 2.8, cy + math.sin(a) * 2.8, 0.45, 2.4))
    elif school == "meteor":                 # a stone falling with a tail of fire
        p.add("mark", "ember", bar(cx + 2.8, cy - 2.8, cx - 0.4, cy + 0.4, 1.0, 2.4, 0.6))
        p.add("mark", "ashplate", ell(cx - 0.9, cy + 1.0, 1.8, 1.8, 2.6))
    elif school == "font":                   # a chalice
        p.add("mark", mat, ell(cx, cy - 1.0, 2.4, 1.6, 2.4))
        p.add("mark", mat, bar(cx, cy - 0.4, cx, cy + 1.8, 0.5, 2.4))
        p.add("mark", mat, bar(cx - 1.4, cy + 2.2, cx + 1.4, cy + 2.2, 0.5, 2.4))
    elif school == "sword":                  # a sword point down
        p.add("mark", mat, bar(cx, cy - 2.8, cx, cy + 2.6, 0.6, 2.4, 0.8))
        p.add("mark", mat, bar(cx - 1.6, cy - 1.2, cx + 1.6, cy - 1.2, 0.5, 2.4))
    elif school == "ward":
        p.add("mark", mat, lambda x, y: (2.4 if abs(x - cx) < 2.0 - max(0.0, y - cy) * 0.7 and cy - 2.4 < y < cy + 2.6 else -1))


def scroll(spell):
    """A rolled parchment lying aslant, rods at its ends, a cord round its middle and a wax seal with
    its school's mark. Tier 2 bands the roll in the school's colour near each end; tier 3 bands it in
    gold and rims the seal in gold."""
    school, tier = SCROLLS[spell]
    seal, mark, cord = SCROLL_SCHOOLS[school]
    p = Part()
    a0, a1 = (6.0, 24.0), (26.0, 10.0)                       # the roll's two ends, lower left to upper right
    ux, uy = (a1[0] - a0[0]) / math.hypot(a1[0] - a0[0], a1[1] - a0[1]), (a1[1] - a0[1]) / math.hypot(a1[0] - a0[0], a1[1] - a0[1])
    band_mat = "brass" if tier >= 3 else cord

    def paper(x, y, h):
        t = (x - a0[0]) * ux + (y - a0[1]) * uy               # how far along the roll
        L = math.hypot(a1[0] - a0[0], a1[1] - a0[1])
        if tier >= 2 and (abs(t - L * 0.18) < 1.0 or abs(t - L * 0.82) < 1.0):
            return band_mat
        if tier >= 4 and (abs(t - L * 0.26) < 0.7 or abs(t - L * 0.74) < 0.7):
            return band_mat
        if h < 0.5:
            return "undyed"
        return "bone" if (int(x) + int(y)) % 9 == 0 else None
    p.add("roll", "pale", bar(a0[0], a0[1], a1[0], a1[1], 5.2, 1.6), paper)
    for (x, y) in (a0, a1):                                   # the rolled ends: a spiral seen end-on
        p.add("end", "pale", ell(x, y, 3.2, 4.6, 1.2),
              lambda xx, yy, h, x=x, y=y: "undyed" if int(math.hypot(xx - x, (yy - y) * 0.7) * 1.6) % 2 == 0 else None)
    cx, cy = 16.0, 17.0
    band = "brass" if tier >= 4 else cord if tier >= 2 else "leather"
    p.add("cord", band, bar(cx - 2.6, cy - 4.6, cx + 2.6, cy + 4.6, 1.1, 1.4))
    for sg in (-1, 1):                                        # the cord's tails hanging from the seal
        p.add("tail", band, path([(cx, cy + 2), (cx + sg * 2.0, cy + 7), (cx + sg * 3.0, cy + 11)], 0.8, 1.2, 0.5))
    if tier >= 3:
        p.add("rim", "brass", ell(cx, cy + 1.0, 4.6, 4.4, 2.0))
    p.add("seal", seal, ell(cx, cy + 1.0, 3.8, 3.6, 2.2))
    _scroll_mark(p, SCROLL_MARK_OF.get(spell, school), mark, cx, cy + 1.0)
    return p


def scroll_icons(out_dir, spells=None):
    """Write assets/item_scroll_<spell>.png for the spell scrolls: 64 by 64, drawn at RES 2."""
    import os
    import gear_sample
    old = gear_sample.RES
    gear_sample.RES = 2
    try:
        for spell in spells or SCROLLS:
            im = gear_sample.render(scroll(spell)).crop((0, 0, 64, 64))
            im.save(os.path.join(out_dir, "item_scroll_%s.png" % spell))
    finally:
        gear_sample.RES = old


def head_styled(s, skin="skin_soft", hair="hair_brown", style="short", beard=None, ears=False, tusks=False):
    """head_soft with a hair style, a beard, pointed ears or tusks (GEAR_BUILD P). The eyes are
    head_soft's and never change: two dark eyes with a glint, nothing else.

    style: short, long, braids, bald, curly, bun, topknot. beard: None, "short" or "full".
    """
    p = Part()
    cx, cy, f, r = s["cx"], s["head"], s["facing"], s["hr"]
    sh = s["sh"]
    p.add("neck", skin, tube(cx, cx, cy + r * 0.6, sh + 0.5, 2.8, 3.2, 1.2))
    dark = ("hair_brown", 0)

    def bumps(xs, y, rr):
        for x in xs:
            p.add("curl", hair, ell(x, y, rr, rr, 1.8))

    if f == "up":
        p.add("head", skin, ell(cx, cy + 1.0, r - 0.6, r - 0.6, 1.3))
        if style in ("long", "braids"):
            p.add("hair_back", hair, slab(cx, cy, sh + (5.0 if style == "long" else 2.0), r * 0.85, r * 0.7, 1.4, 0.4))
        if style == "braids":
            p.add("braid", hair, tube(cx, cx, sh, sh + 8.0, 1.5, 1.1, 1.6), lambda x, y, h: hair if int(y) % 2 else None)
        if style not in ("bald", "topknot"):
            grow = 1.0 if style == "curly" else 0.5
            p.add("hair", hair, ell(cx, cy - 0.6, r + grow, r + grow - 0.3, 1.6))
            if style == "curly":
                bumps((cx - r * 0.6, cx, cx + r * 0.6), cy - r * 0.55, 2.0)
        if style == "bun":
            p.add("bun", hair, ell(cx, cy - r * 0.55, 2.6, 2.4, 1.8))
        if style == "topknot":
            p.add("knot", hair, ell(cx, cy - r - 0.6, 1.8, 1.8, 1.8))
            p.add("tail", hair, tube(cx, cx, cy - r, cy + 2, 1.2, 0.8, 1.5))
        if ears:
            for sign in (-1, 1):
                p.add("ear", skin, bar(cx + sign * (r - 0.6), cy + 0.6, cx + sign * (r + 2.4), cy - 2.4, 1.2, 1.3, 0.85))
        if beard == "full":
            for sign in (-1, 1):
                p.add("whisker", hair, ell(cx + sign * (r - 0.8), cy + r * 0.5, 1.8, 2.4, 1.6))
        return p

    if f == "right":
        p.add("head", skin, ell(cx + 0.6, cy, r * 0.96, r, 1.4))
        if style in ("long", "braids"):
            p.add("hair_back", hair, slab(cx - r * 0.45, cy - 1, sh + (4.0 if style == "long" else 1.0), r * 0.6, r * 0.5, 1.4, 0.4))
        if style == "braids":
            p.add("braid", hair, tube(cx - r * 0.5, cx - r * 0.6, sh - 1, sh + 7.0, 1.5, 1.1, 1.6))
        if style not in ("bald", "topknot"):
            grow = 0.9 if style == "curly" else 0.4
            p.add("hair", hair, cut(ell(cx - 0.8, cy - 0.8, r + grow, r + grow - 0.1, 1.7),
                                    ell(cx + r * 0.82, cy + r * 0.5, r * 0.86, r * 0.92)))
            if style == "curly":
                bumps((cx - r * 0.7, cx - r * 0.1), cy - r * 0.55, 2.0)
        if style == "bun":
            p.add("bun", hair, ell(cx - r * 0.7, cy - r * 0.6, 2.4, 2.4, 1.8))
        if style == "topknot":
            p.add("knot", hair, ell(cx - 0.6, cy - r - 0.6, 1.8, 1.8, 1.8))
            p.add("tail", hair, tube(cx - 1.4, cx - r * 0.7, cy - r, cy + 1, 1.2, 0.8, 1.5))
        if ears:
            p.add("ear", skin, bar(cx - r * 0.05, cy + 1.0, cx - r * 0.05 - 2.6, cy - 2.4, 1.3, 1.3, 0.85))
        if beard:
            big = beard == "full"
            p.add("beard", hair, ell(cx + 2.6, cy + r * (0.7 if big else 0.62), r * (0.7 if big else 0.6),
                                     r * (0.62 if big else 0.42), 1.8))
        x, y = int(cx + r * 0.42), int(cy)
        for dy in range(3):
            p.px(x, y + dy, *dark)
            p.px(x + 1, y + dy, *dark)
        p.px(x, y, "_white", 0)
        if tusks:
            p.px(cx + r * 0.62, cy + r * 0.55, "bone", 5)
        return p

    p.add("head", skin, ell(cx, cy, r, r, 1.4))
    if style in ("long", "braids") or (style == "curly" and beard is None and hair != "hair_brown"):
        pass
    if style == "long":                          # hair falling to the shoulders, framing the face
        for sign in (-1, 1):
            p.add("lock", hair, tube(cx + sign * (r - 0.4), cx + sign * (r + 0.2), cy - 1.0, sh + 3.0, 2.2, 1.8, 1.5))
    if style == "braids":
        for sign in (-1, 1):
            p.add("braid", hair, tube(cx + sign * (r - 0.2), cx + sign * (r - 1.2), cy, sh + 7.0, 1.6, 1.1, 1.6),
                  lambda x, y, h: dark[0] if int(y) % 3 == 0 else None)
    if style not in ("bald", "topknot"):
        grow = 1.0 if style == "curly" else 0.5
        p.add("hair", hair, cut(ell(cx, cy - r * 0.3, r + grow, r * 0.9 + grow * 0.4, 1.7),
                                ell(cx, cy + r * 0.62, r * 0.92, r * 0.8)))
        if style == "curly":
            bumps((cx - r * 0.6, cx, cx + r * 0.6), cy - r * 0.7, 2.0)
    if style == "bun":
        p.add("bun", hair, ell(cx, cy - r - 0.6, 2.6, 2.2, 1.8))
    if style == "topknot":
        p.add("knot", hair, ell(cx, cy - r - 0.4, 1.8, 1.8, 1.8))
    if ears:
        for sign in (-1, 1):
            p.add("ear", skin, bar(cx + sign * (r - 0.6), cy + 0.6, cx + sign * (r + 2.4), cy - 2.4, 1.2, 1.3, 0.85))
    if beard:
        big = beard == "full"
        p.add("beard", hair, cut(ell(cx, cy + r * (0.66 if big else 0.6), r * (0.92 if big else 0.8), r * (0.7 if big else 0.5), 1.8),
                                 ell(cx, cy + r * 0.05, r * 0.62, r * 0.34)))
    y = int(cy)
    for x in (int(cx - r * 0.45), int(cx + r * 0.22)):
        for dy in range(3):
            p.px(x, y + dy, *dark)
            p.px(x + 1, y + dy, *dark)
        p.px(x, y, "_white", 0)
    if tusks:
        for x in (cx - r * 0.35, cx + r * 0.3):
            p.px(x, cy + r * 0.58, "bone", 5)
    return p


# slot -> look -> recipe
LOOKS = {
    "armor": {
        "bare": bare,
        "plate_fine": lambda s: plate_soft(s),
        "plate_full": lambda s: plate_soft(s, "steel", "iron", None, full=True),
        "plate_runed": lambda s: plate_soft(s, "dsteel", "silver", "crimson", runes=True),
        "leather_plain": lambda s: leather_soft(s),
        "mail_plain": lambda s: mail_soft(s),
        "robe_plain": lambda s: robe_soft(s, "undyed", "pale"),
        # The Cloth robe (TWEAKS R5): the plainest robe, pale cloth, a thin undyed sash, no knot.
        "robe_cloth": lambda s: robe_soft(s, "pale", "undyed"),
        "robe_silk": lambda s: robe_soft(s, "silk", "blue", hem_trim="blue"),
        "robe_archmage": lambda s: robe_soft(s, "violet", "brass", hem_trim="brass", panel="pale", mantle="blue",
                                             mantle_trim="brass", clasp="gem_red"),
        "mail_scale": lambda s: mail_soft(s, "scalemail", "leather", "leather", "dleather", trim="brass"),
        "leather_studded": lambda s: leather_soft(s, "dleather", "leather", "dleather", "leather", "brass",
                                                  studs="brass", collar="fur"),
        "leather_shadow": lambda s: leather_soft(s, "shadow", "shadow", "dleather", "dleather", "silver",
                                                 hood=True, halfcape="shadow"),
    },
    # heads are named <race>_<m or f>_<face number>; the game falls back to
    # <race>_m_0, then human_m_0, when one is not drawn
    "head": {
        "human_m_0": lambda s: head_soft(s),
        "human_m_1": lambda s: head_soft(s, hair="hair_red"),
        "dwarf_m_0": lambda s: head_soft(s, hair="hair_red", beard=True),
        "orc_m_0": lambda s: head_soft(s, "skin_orc", "hair_grey"),
        "human_m_2": lambda s: head_styled(s, hair="hair_grey", style="short", beard="full"),
        "human_f_0": lambda s: head_styled(s, hair="hair_brown", style="long"),
        "human_f_1": lambda s: head_styled(s, hair="hair_red", style="braids"),
        "human_f_2": lambda s: head_styled(s, hair="hair_blond", style="bun"),
        "elf_m_0": lambda s: head_styled(s, hair="hair_blond", style="short", ears=True),
        "elf_m_1": lambda s: head_styled(s, hair="hair_grey", style="short", ears=True),
        "elf_m_2": lambda s: head_styled(s, hair="hair_blond", style="long", ears=True),
        "elf_f_0": lambda s: head_styled(s, hair="hair_grey", style="long", ears=True),
        "elf_f_1": lambda s: head_styled(s, hair="hair_blond", style="braids", ears=True),
        "elf_f_2": lambda s: head_styled(s, hair="hair_red", style="bun", ears=True),
        "dwarf_m_1": lambda s: head_styled(s, hair="hair_brown", style="short", beard="full"),
        "dwarf_m_2": lambda s: head_styled(s, hair="hair_blond", style="short", beard="full"),
        "dwarf_f_0": lambda s: head_styled(s, hair="hair_red", style="braids"),
        "dwarf_f_1": lambda s: head_styled(s, hair="hair_brown", style="braids"),
        "dwarf_f_2": lambda s: head_styled(s, hair="hair_blond", style="bun"),
        "halfling_m_0": lambda s: head_styled(s, hair="hair_brown", style="curly"),
        "halfling_m_1": lambda s: head_styled(s, hair="hair_red", style="curly"),
        "halfling_m_2": lambda s: head_styled(s, hair="hair_blond", style="curly"),
        "halfling_f_0": lambda s: head_styled(s, hair="hair_brown", style="long"),
        "halfling_f_1": lambda s: head_styled(s, hair="hair_red", style="bun"),
        "halfling_f_2": lambda s: head_styled(s, hair="hair_blond", style="braids"),
        "orc_m_1": lambda s: head_styled(s, "skin_orc", "hair_black", style="bald", tusks=True),
        "orc_m_2": lambda s: head_styled(s, "skin_orc", "hair_black", style="topknot", tusks=True),
        "orc_f_0": lambda s: head_styled(s, "skin_orc", "hair_black", style="long", tusks=True),
        "orc_f_1": lambda s: head_styled(s, "skin_orc", "hair_grey", style="braids", tusks=True),
        "orc_f_2": lambda s: head_styled(s, "skin_orc", "hair_black", style="bun", tusks=True),
    },
    "helmet": {
        "helm_crested": lambda s: helm_soft(s, "steel", "brass", "crimson"),
        "helm_iron": lambda s: helm_soft(s, "iron", None, None),
        "cap_leather": lambda s: cap_leather(s),
        "helm_great": lambda s: helm_closed(s, "steel", "brass"),
        "circlet_warded": lambda s: circlet(s, "brass", gem="crystal"),
        "circlet_runed": lambda s: circlet(s, "silver", points=3, runes=True),
    },
    "shield": {
        "kite_cross": lambda s: shield2(s, "crimson", "brass"),
        "round_wood": lambda s: round_soft(s),
        "tower_iron": lambda s: tower_soft(s),
    },
    "weapon": {
        "sword_fine": lambda s: sword2(s, "steel", "brass", "leather"),
        "sword_iron": lambda s: sword2(s, "iron", "iron", "leather", 26.0, 2.3),
        "sword_rusty": lambda s: sword_one(s, "iron", "iron", "leather", 20.0, 2.5, guard_w=4.0,
                                           notches=(0.4, 0.78), rust="leather"),
        "sword_knight": lambda s: sword_one(s, "steel", "brass", "leather", 33.0, 3.0, guard_w=7.0, gem="gem_red",
                                            fuller="dsteel"),
        "dagger_iron": lambda s: dagger_soft(s),
        "blades_twin": lambda s: dagger_soft(s, "iron", "iron", "leather", 13.0, 2.4, curve=2.2, twin=True),
        "blades_assassin": lambda s: dagger_soft(s, "dsteel", "brass", "dleather", 13.0, 2.4, 3.6, curve=2.2, twin=True),
        "blades_shadow": lambda s: dagger_soft(s, "dsteel", "silver", "shadow", 13.5, 2.5, 3.6, curve=2.6,
                                               twin=True, rune=True),
        "axe_war": lambda s: axe_soft(s, "iron", "wood"),
        "axe_battle": lambda s: axe_soft(s, "steel", "wood", "silver", "brass", spike=True),
        "axe_great": lambda s: axe_soft(s, "steel", "dleather", "silver", "brass", double=True, long=True, beard=False),
        "mace_blessed": lambda s: mace_soft(s, "iron", "iron"),
        "mace_holy": lambda s: mace_soft(s, "steel", "steel", "brass"),
        "mace_sanctified": lambda s: mace_soft(s, "silver", "brass", "brass", "gem_red"),
        "staff_oak": lambda s: staff_soft(s, "wood"),
        "staff_ash": lambda s: staff_soft(s, "ashwood", knot=False, bands="brass", claw="brass", gem="crystal"),
        "staff_runed": lambda s: staff_soft(s, "darkwood", knot=False, claw="silver", runes=4),
        "bow_short": lambda s: bow_soft(s, "wood", 12.0, 3.2),
        "bow_long": lambda s: bow_soft(s, "wood", 17.0, 3.6, grip="leather"),
        "bow_composite": lambda s: bow_soft(s, "wood", 15.0, 3.4, grip="leather", tips="bone", bands="bone",
                                            recurve=True),
        "bow_war": lambda s: bow_soft(s, "darkwood", 19.0, 4.0, grip="dleather", tips="dsteel", bands="brass",
                                      recurve=True),
        "fists_wraps": lambda s: fists_soft(s, "leather", wrap="dleather"),
        "fists_iron": lambda s: fists_soft(s, "leather", bar_mat="iron"),
        "fists_spiked": lambda s: fists_soft(s, "leather", bar_mat="iron", spikes="silver"),
        "fists_cestus": lambda s: fists_soft(s, "steel", cuff="iron", bar_mat="steel"),
        "fists_studded": lambda s: fists_soft(s, "dleather", cuff="leather", studs="brass", bar_mat="brass"),
        "fists_dragonbone": lambda s: fists_soft(s, "bone", cuff="leather", claws="bone"),
        "sword_runed": lambda s: sword_one(s, "dsteel", "silver", "dleather", 30.0, 2.6, guard_w=5.6,
                                           runes=3, rune_pommel=True),
    },
}

for _side, _sword, _dagger in (("dawn", "sword_dawn", "dagger_dawn"), ("ember", "sword_ember", "dagger_ember")):
    for _r in range(1, 6):
        for _kind, _name in (("sword", _sword), ("dagger", _dagger), ("staff", "staff_" + _side),
                             ("bow", "bow_" + _side), ("fists", "fists_" + _side)):
            LOOKS["weapon"]["%s_%d" % (_name, _r)] = (lambda k, sd, r: lambda s: army_weapon(s, k, sd, r))(_kind, _side, _r)
    for _r in (1, 2):
        LOOKS["armor"]["plate_%s_%d" % (_side, _r)] = (lambda sd, r: lambda s: army_plate(s, sd, r))(_side, _r)
        LOOKS["armor"]["robe_%s_%d" % (_side, _r)] = (lambda sd, r: lambda s: army_robe(s, sd, r))(_side, _r)
        LOOKS["armor"]["mail_%s_%d" % (_side, _r)] = (lambda sd, r: lambda s: army_mail(s, sd, r))(_side, _r)
        LOOKS["armor"]["leather_%s_%d" % (_side, _r)] = (lambda sd, r: lambda s: army_leather(s, sd, r))(_side, _r)

# the bosses' pieces (GEAR_BUILD R)
LOOKS["helmet"]["crown_sand_king"] = crown_sand_king
LOOKS["helmet"]["cowl_abyssal"] = cowl_abyssal
LOOKS["helmet"]["helm_marshal"] = helm_marshal
LOOKS["armor"]["mail_wyrmscale"] = mail_wyrmscale
LOOKS["armor"]["plate_ashen_dragon"] = plate_ashen_dragon
LOOKS["armor"]["leather_leviathan"] = leather_leviathan
LOOKS["armor"]["robe_pyre"] = robe_pyre
LOOKS["shield"]["aegis_obsidian"] = aegis_soft
LOOKS["shield"]["buckler_corsair"] = buckler_corsair
LOOKS["weapon"]["staff_dunes"] = lambda s: staff_soft(s, "brass", knot=False, bands="turquoise", light=False, head=_dunes_head)
LOOKS["weapon"]["dagger_obsidian"] = lambda s: dagger_soft(s, "obsidian", "silver", "violet", 13.5, 3.0, 3.6, curve=3.4,
                                                           pommel="amethyst", gem="amethyst")
LOOKS["weapon"]["bow_wyrmbone"] = lambda s: bow_soft(s, "bone", 16.0, 3.8, grip="wyrmscale", tips="rime", bands="rime",
                                                     recurve=True, spurs="rime")
def axe_cinderwing(s):
    """The Cinderwing Axe: a double axe whose blades are scalloped like the Ashen Dragon's wings, its
    scales smouldering with ember all round their rim."""
    p = axe_soft(s, "ashscale", "bone", "ember", "dleather", double=True, long=True, wing=True)
    _wrap_trim(p, ("blade", "blade_back"), lambda x, y, h: "ember" if h < 0.3 else None)
    return p


LOOKS["weapon"]["axe_cinderwing"] = axe_cinderwing
LOOKS["weapon"]["maul_lightbringer"] = maul_lightbringer
LOOKS["weapon"]["fists_cinder"] = lambda s: fists_soft(s, "ashplate", cuff="ember", bar_mat="dsteel", claws="ember", gem="gem_red")
LOOKS["weapon"]["sabre_captain"] = sabre_captain

# the creatures' signatures, weapons (GEAR_BUILD S)
LOOKS["weapon"]["dagger_broodfang"] = broodfang
LOOKS["weapon"]["sabre_highwayman"] = lambda s: sabre_rough(s, "iron", "iron", "leather", 22.0, 2.2, 3.6, rag="crimson")
LOOKS["weapon"]["cutlass_corsair"] = lambda s: sabre_rough(s, "steel", "brass", "wine", 18.0, 3.0, 2.4, cup=True)
LOOKS["weapon"]["fists_gnawbone"] = lambda s: fists_soft(s, "dleather", wrap="leather", bar_mat="bone", spikes="bone")
def fists_stalker(s):
    """Stalker's Claws: gauntlets of the stalker's spotted pelt, with long ivory claws over each fist."""
    p = fists_soft(s, "stalkerfur", wrap="stalkerfur", cuff="dleather", claws="bone")
    _wrap_trim(p, ("stalkerfur",), lambda x, y, h: "dleather" if (int(x) * 3 + int(y) * 5) % 7 == 0 else None)
    return p


LOOKS["weapon"]["fists_stalker"] = fists_stalker
LOOKS["weapon"]["staff_wisplight"] = lambda s: staff_soft(s, "darkwood", knot=False, bands="thornwood", light=False,
                                                          head=_wisp_head)
LOOKS["weapon"]["bow_thornwood"] = lambda s: bow_soft(s, "thornwood", 15.0, 3.6, grip="forest", spurs="thornwood",
                                                      spur_at=(0.78, 0.5, 0.22, -0.22, -0.5, -0.78), spur_len=0.6)
LOOKS["weapon"]["club_trollbone"] = club_trollbone
LOOKS["weapon"]["axe_giantsplitter"] = lambda s: axe_soft(s, "dsteel", "darkwood", "steel", "fur", spike=True, long=True,
                                                          chips=(-2.6, 1.6))
LOOKS["weapon"]["staff_infernal"] = lambda s: staff_soft(s, "dsteel", knot=False, bands="crimson", bands2="ember", light=False,
                                                         head=_brand_head)

# the creatures' signatures, shields and helmets (GEAR_BUILD T)
LOOKS["shield"]["buckler_carapace"] = buckler_carapace
LOOKS["shield"]["gelshield"] = gelshield
LOOKS["shield"]["bulwark_gravewarden"] = bulwark_gravewarden
LOOKS["helmet"]["helm_hermit_shell"] = helm_hermit_shell
LOOKS["helmet"]["cap_toadskin"] = cap_toadskin
LOOKS["helmet"]["circlet_basilisk"] = circlet_basilisk
LOOKS["helmet"]["helm_salamander"] = helm_salamander

# the creatures' signatures, body armour (GEAR_BUILD U)
LOOKS["armor"]["leather_greypelt"] = leather_greypelt
LOOKS["armor"]["leather_sirenscale"] = leather_sirenscale
LOOKS["armor"]["mail_drakescale"] = mail_drakescale
LOOKS["armor"]["plate_golemheart"] = plate_golemheart
LOOKS["armor"]["robe_wailing"] = robe_wailing

# the fine line (GEAR_BUILD V onward): <stem>_<blackened|brass|silver|masterwork>
for _fam, (_slot, _stem) in FINE_LOOKS.items():
    for _tier in (2, 3, 4, 5):
        LOOKS[_slot]["%s_%s" % (_stem, FINE_TIER_NAMES[_tier])] = (lambda fa, ti: lambda s: fine(s, fa, ti))(_fam, _tier)

# the plain shop line (GEAR_BUILD Z)
for _slot, _kinds in PLAIN_LOOKS.items():
    for _k in _kinds:
        LOOKS[_slot][_k] = (lambda k: lambda s: plain(s, k))(_k)


# Striking and casting (GEAR_ART 8.3): a weapon turns about the main hand by the pose's swing.
# Standing and walking poses have no swing, so their frames are drawn exactly as before.
from gear_sample import turn_part   # noqa: E402



def weapon_kind(look):
    """How a weapon is held, from its look's name: point down, head up, a bow, or in both hands."""
    stem = look.split("_")[0]
    if stem in ("blades", "dirks", "stilettos", "fists"):
        return "none"
    if stem == "bow":
        return "bow"
    if stem == "staff":
        return "staff"
    if stem in ("axe", "mace", "club", "maul"):
        return "upright"
    return "blade"


def _scaled(p, pivot, k):
    """The Part drawn k times its size about `pivot` (forms, trims and pixels)."""
    if k == 1.0:
        return p
    px0, py0 = pivot
    back = lambda x, y: (px0 + (x - px0) / k, py0 + (y - py0) / k)
    q = Part()
    for name, mat, form, trim in p.shapes:
        q.add(name, mat, (lambda form: lambda x, y: form(*back(x, y)))(form),
              (lambda trim: (lambda x, y, h: trim(*back(x, y), h)) if trim else None)(trim))
    for (x, y, mat, tone) in p.pixels:
        q.px(px0 + (x + 0.5 - px0) * k - 0.5, py0 + (y + 0.5 - py0) * k - 0.5, mat, tone)
    q.anchors = dict(p.anchors)
    return q


# every sample point (as gear_sample.render takes them) of the frame's outermost pixels
_SUB = [(i + 0.5) / 4.0 for i in range(4)]
_EDGE = [(x + a, y + b) for x in range(W) for y in (0, H - 1) for a in _SUB for b in _SUB] + \
        [(x + a, y + b) for y in range(1, H - 1) for x in (0, W - 1) for a in _SUB for b in _SUB]


def _inside(p):
    """True when nothing of the Part reaches the frame's outermost pixels (as gear_art.py check asks)."""
    if any(not (1 <= x < W - 1 and 1 <= y < H - 1) for (x, y, _m, _t) in p.pixels):
        return False
    return not any(form(x, y) >= 0 for (_n, _m, form, _t) in p.shapes for (x, y) in _EDGE)


def _swung(p, pivot, degrees):
    """The weapon turned by its swing; if that carries it out of the frame, turned a little less,
    and failing that drawn a little smaller about the hand, so it stays whole in the frame."""
    if not degrees:
        return p
    for k in (1.0, 0.9, 0.8, 0.7, 0.6):
        for frac in (1.0, 0.85, 0.7, 0.55, 0.4, 0.25, 0.1, 0.0):
            q = turn_part(_scaled(p, pivot, k), pivot, degrees * frac)
            if _inside(q):
                return q
    return turn_part(_scaled(p, pivot, 0.6), pivot, degrees * 0.25)


for _k, _fn in list(LOOKS["weapon"].items()):
    LOOKS["weapon"][_k] = (lambda fn, kind: lambda s: _swung(fn(s), s["main"], s.get("swing", {}).get(kind, 0.0)))(
        _fn, weapon_kind(_k))

# What a look is shown with on its sheet, so it is judged as it will be worn.
REFERENCE = {"armor": "bare", "head": "human_m_0"}


if __name__ == "__main__":
    import os
    import sys
    if sys.argv[1:] == ["scrolls"]:     # python3 tools/gear_recipes.py scrolls
        scroll_icons(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets"))
        print("wrote the %d spell scroll icons" % len(SCROLLS))
    if sys.argv[1:] == ["jewels"]:      # python3 tools/gear_recipes.py jewels
        jewel_icons(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets"))
        print("wrote the %d jewellery icons" % len(JEWELS))
