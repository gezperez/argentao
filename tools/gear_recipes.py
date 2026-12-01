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
from gear_sample import (Part, MAT, H, ramp, ell, tube, slab, bar, path, kite, cut, limbs2,
                         knight_body, head_soft, helm_soft, shield2, sword2)

# Materials the build list (docs/GEAR_BUILD.md) needs that the library does not
# have yet: seven tones dark to light, shine, dither, texture, as in MAT.
MAT.setdefault("shadow", (ramp("08060c", "120c1a", "1c1428", "281e38", "362a4a", "4a3a60", "64507c"), 0.2, 0.9, None))
MAT.setdefault("rune", (ramp("041a24", "0a3444", "125a70", "1e88a0", "3cbcd0", "86e8f0", "e0fcff"), 1.0, 0.5, None))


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
    return p


def _short_blade(p, s, hx, hy, lean, name, blade, guard, grip, length, half, guard_w,
                 curve, rune, hole=None):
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
    p.add(name + "pommel", guard, keep(ell(hx - ux * 3.6, hy - uy * 3.6, 1.2, 1.2, 2.6)))
    if rune:
        x, y = pts[2]
        if not hole or hole(x + 0.5, y + 0.5) < 0:
            p.px(x, y, "rune", 5)


def dagger_soft(s, blade="iron", guard="iron", grip="leather", length=12.0, half=2.4, guard_w=3.2,
                curve=0.0, twin=False, rune=False):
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
    _short_blade(p, s, hx, hy, lean, "", blade, guard, grip, length, half, guard_w, curve, rune)
    return p


# slot -> look -> recipe
LOOKS = {
    "armor": {
        "bare": bare,
        "plate_fine": knight_body,
    },
    # heads are named <race>_<m or f>_<face number>; the game falls back to
    # <race>_m_0, then human_m_0, when one is not drawn
    "head": {
        "human_m_0": lambda s: head_soft(s),
        "human_m_1": lambda s: head_soft(s, hair="hair_red"),
        "dwarf_m_0": lambda s: head_soft(s, hair="hair_red", beard=True),
        "orc_m_0": lambda s: head_soft(s, "skin_orc", "hair_grey"),
    },
    "helmet": {
        "helm_crested": lambda s: helm_soft(s, "steel", "brass", "crimson"),
        "helm_iron": lambda s: helm_soft(s, "iron", None, None),
        "cap_leather": lambda s: cap_leather(s),
    },
    "shield": {
        "kite_cross": lambda s: shield2(s, "crimson", "brass"),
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
        "sword_runed": lambda s: sword_one(s, "dsteel", "silver", "dleather", 30.0, 2.6, guard_w=5.6,
                                           runes=3, rune_pommel=True),
    },
}

# What a look is shown with on its sheet, so it is judged as it will be worn.
REFERENCE = {"armor": "bare", "head": "human_m_0"}
