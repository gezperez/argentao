"""The recipes: one function per look, per slot (docs/GEAR_ART.md 8.1).

A recipe takes a pose `s` (which way the figure faces and which step of the
walk it is on) and returns a Part: rounded forms with materials, trim rules
and a few pixels set by hand. Every position must come from `s`, never from
fixed numbers, so the one recipe gives every direction, step and body.

To add a look: write its function here, add it to LOOKS under its slot, then
    python3 tools/gear_art.py render <slot> <look>
The skill in .claude/skills/gear-art/SKILL.md walks through the whole job.
"""
from gear_sample import (Part, MAT, ell, tube, slab, bar, path, kite, cut, limbs2,
                         knight_body, head_soft, helm_soft, shield2, sword2)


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
    },
}

# What a look is shown with on its sheet, so it is judged as it will be worn.
REFERENCE = {"armor": "bare", "head": "human_m_0"}
