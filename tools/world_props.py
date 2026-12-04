"""The Gear art line's world props (docs/PARALLEL.md; agreed with line B, 2026-12-02).

Line B owns tools/world_art.py: its palette, light and helpers, the first town props, and the index
writer. This file adds the next sets in the same look (muted and weathered, outlines a tone lighter)
and exposes them as PROPS_EXTRA, with the same contract as world_art.PROPS:

    PROPS_EXTRA[kind](look=0) -> (Part, (w, h) in units, (bx, by) base point in units)

The base point is the anchor tile's bottom middle (docs/MAPS.md 3.1, sim/props.gd). Line B's index
writer draws them at PROP_RES pixels a unit into assets/world/props/<kind>_<look>.png and merges them
into assets/world/props/index.json; PROPS_EXTRA_META says what else a kind needs there (looks,
animation frames and their speed). This file imports world_art, never the reverse.

    python3 tools/world_props.py sheet <set>     a sheet of one set to look at: docs/world-art/props-<set>.png
    python3 tools/world_props.py walls-sample    Thornhold's walls in a ring: docs/world-art/town-walls-sample.png
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import world_art as wa                                                     # noqa: E402
import gear_sample as g                                                    # noqa: E402
from gear_sample import Part, ramp, ell, tube, slab, bar, path, cut        # noqa: E402
from PIL import Image, ImageDraw                                           # noqa: E402

block, gable_roof, shingles, one_tile, prop_canvas = wa.block, wa.gable_roof, wa.shingles, wa.one_tile, wa.prop_canvas

# Materials this file adds, in the muted look (seven tones dark to light, shine, dither, texture).
for _name, _hexes, _sh in (
        ("t_straw", ("221a0e", "362a16", "4c3c20", "62502c", "78643a", "8c7848", "a08c5a"), 0.05),
        ("t_rope", ("1e1a14", "2e2820", "40382c", "524838", "665a46", "7a6c56", "8e8068"), 0.05),
        ("t_hull", ("0e0a08", "1a130e", "271c14", "35271b", "443323", "54402c", "664e38"), 0.1),
        ("t_sail", ("38352e", "4e4a40", "656054", "7c7668", "928b7c", "a69e8e", "b8b0a0"), 0.05),
        ("t_clay", ("1e0e08", "32180e", "4a2616", "60341e", "764428", "8a5636", "9e6a46"), 0.1),
        ("t_violet", ("140c1c", "201430", "2e1e44", "3e2a58", "50386e", "644a84", "7a5e98"), 0.9),
        ("t_seaglass", ("0a1a18", "12282a", "1c3a3a", "284e4c", "386460", "4c7c74", "66968a"), 0.9),
        ("t_cap", ("1a1418", "2a2028", "3c3038", "50424a", "665660", "7c6c74", "948490"), 0.2),
        ("t_cactus", ("0e160e", "182418", "223422", "2e442c", "3c5638", "4c6a46", "5e7e56"), 0.1),
        ("t_autumn", ("1c0e08", "30180c", "462412", "5c321a", "744424", "8a5832", "a06e42"), 0.0),
        ("t_dry", ("1e1a10", "2e2818", "403822", "524a2e", "665c3a", "7a6e48", "8e8258"), 0.0),
        ("t_sandstone", ("2a1e14", "40301e", "58442a", "705838", "886c48", "9c805a", "b0946c"), 0.2),
        ("t_ashrock", ("0e0c0c", "181414", "221e1d", "2e2827", "3a3432", "48403e", "58504c"), 0.3)):
    g.MAT[_name] = (ramp(*_hexes), _sh, 0.3, None)


# --- set 1: Thornhold's yard ------------------------------------------------------------------------------

def training_dummy():
    """A straw man on a post, arms of timber, a red target ring on its chest."""
    p, size, (bx, by) = one_tile(50)
    for sg in (-1, 1):                     # the cross-foot
        p.add("foot", "t_timber", bar(bx - sg * 7, by - 1, bx + sg * 7, by - 3, 1.4, 1.0))
    p.add("post", "t_timber", bar(bx, by - 2, bx, by - 40, 1.6, 1.2))
    p.add("arms", "t_timber", bar(bx - 13, by - 31, bx + 13, by - 31, 1.5, 1.2))
    p.add("body", "t_straw", ell(bx, by - 24, 7.4, 10.5, 1.4),
          lambda x, y, h: "t_rope" if abs(y - (by - 15.5)) < 0.9 or abs(y - (by - 33)) < 0.9 else None)
    target = lambda x, y, h: ("t_awn_red" if abs(math.hypot(x - bx, y - (by - 24)) - 3.6) < 1.0
                              or math.hypot(x - bx, y - (by - 24)) < 1.1 else None)
    p.add("target", "t_straw", ell(bx, by - 24, 5.4, 5.4, 1.6), target)
    p.add("head", "undyed", ell(bx, by - 40, 5.2, 5.4, 1.5),
          lambda x, y, h: "t_rope" if abs(y - (by - 36)) < 0.8 else None)
    for dx in (-2, 2):
        p.px(bx + dx, by - 41, "t_timber", 1)
    p.add("arrow", "wood", bar(bx + 3, by - 27, bx + 11, by - 22, 0.5, 1.3))
    p.px(bx + 11, by - 22, "t_awn_white", 4)
    return p, size, (bx, by)


def weapon_rack():
    """A timber rack with a sword, a spear and an axe standing in it."""
    p, size, (bx, by) = one_tile(52)
    for sg in (-1, 1):
        p.add("leg", "t_timber", bar(bx + sg * 11, by - 1, bx + sg * 11, by - 34, 1.5, 1.2))
    p.add("rail_lo", "t_timber", bar(bx - 13, by - 8, bx + 13, by - 8, 1.3, 1.2))
    # the weapons, leaning back against the top rail
    p.add("spear", "wood", bar(bx - 6, by - 6, bx - 5, by - 48, 0.8, 1.3))
    p.add("spearhead", "iron", bar(bx - 5, by - 48, bx - 5, by - 54, 1.6, 1.6, 0.95))
    p.add("blade", "iron", bar(bx + 1, by - 14, bx + 1, by - 40, 1.5, 1.6, 0.6),
          lambda x, y, h: "t_wstone" if abs(x - bx - 1) < 0.4 else None)
    p.add("guard", "brass", bar(bx - 3, by - 12, bx + 5, by - 12, 0.8, 1.4))
    p.add("grip", "t_timber", bar(bx + 1, by - 11, bx + 1, by - 6, 0.9, 1.2))
    p.add("haft", "wood", bar(bx + 7, by - 6, bx + 7, by - 38, 0.9, 1.3))
    p.add("axehead", "iron", cut(ell(bx + 10.5, by - 34, 4.0, 4.4, 1.4), ell(bx + 14.5, by - 34, 1.6, 2.4)))
    p.add("rail_hi", "t_timber", bar(bx - 13, by - 30, bx + 13, by - 30, 1.4, 1.2),
          lambda x, y, h: "t_moss" if wa._patch(x, y, 2.0) > 2.2 else None)
    return p, size, (bx, by)


def timber_stack():
    """Split logs stacked three, two, one, their cut ends toward us."""
    W, H, bx, by = prop_canvas([-1, 0, 2, 1], 34, margin=4)
    p = Part()
    mx = bx - 16.0                                  # the middle of its two tiles (bx is the right one's)
    r = 5.2
    rows = [(3, by - r), (2, by - r * 2.7), (1, by - r * 4.4)]
    for n, y in rows:
        span = (n - 1) * r * 2.05
        for i in range(n):
            x0 = mx - span / 2 + i * r * 2.05
            # the log runs back from its end; we see the bark above it and the cut end in front
            p.add("bark", "t_bark", bar(x0 - 1.0, y - 2.2, x0 + 8.0, y - 4.4, r * 0.9, 1.0))
    for n, y in rows:
        span = (n - 1) * r * 2.05
        for i in range(n):
            x0 = mx - span / 2 + i * r * 2.05
            rings = lambda xx, yy, hh, x0=x0, y=y: ("wood" if int(math.hypot(xx - x0, yy - y) * 0.9) % 2 == 0 else None)
            p.add("end", "w_sand", ell(x0, y, r, r * 0.95, 1.1), rings)
            p.add("rim", "t_bark", cut(ell(x0, y, r, r * 0.95, 1.2), ell(x0, y, r - 1.0, r * 0.95 - 1.0)))
    p.add("axe", "wood", bar(mx + 16, by - 1, mx + 22, by - 14, 0.8, 1.3))
    p.add("axehead", "iron", ell(mx + 22.5, by - 15, 2.8, 2.0, 1.4))
    return p, (W, H), (bx, by)


def fountain(frame=0):
    """A two-tiered stone fountain in a round basin; four frames of falling water and ripples."""
    W, H, bx, by = prop_canvas([-1, -1, 3, 2], 40, margin=4)
    p = Part()
    cy = by - 22                                   # the basin's middle, seen from above and in front
    p.add("wall", "t_wstone", tube(bx, bx, cy, by - 2, 42.0, 42.0, 1.1),
          lambda x, y, h: "t_wstone_lo" if (y > by - 7 and wa._patch(x, y, 1.6) > -0.8) or int(x - bx + 42) % 14 < 1 else None)
    p.add("rim", "t_wstone", cut(ell(bx, cy, 42.0, 16.0, 1.2), ell(bx, cy, 38.0, 13.5)))
    def ripple(x, y, h):                           # broken rings spreading out from the column, frame by frame
        d = math.hypot((x - bx) / 2.6, y - cy)
        if d > 3 and abs((d - frame * 1.6) % 6.4 - 3.2) < 0.4 and (int(math.atan2(y - cy, x - bx) * 9) % 3) != 0:
            return "w_foam"
        return None
    p.add("water", "w_water", ell(bx, cy, 38.0, 13.5, 0.4), ripple)
    # the column and the upper bowl
    p.add("column", "t_wstone", tube(bx, bx, cy - 30, cy, 4.0, 5.0, 1.3),
          lambda x, y, h: "t_moss" if y > cy - 6 and wa._patch(x, y, 2.4) > 0.5 else None)
    p.add("bowl", "t_wstone", ell(bx, cy - 30, 15.0, 5.6, 1.4), lambda x, y, h: "t_wstone_lo" if y > cy - 29 else None)
    p.add("bowl_water", "w_water", ell(bx, cy - 31, 12.0, 3.6, 0.5))
    p.add("spout", "t_wstone", tube(bx, bx, cy - 40, cy - 31, 1.6, 2.4, 1.3))
    p.add("cap", "t_wstone", ell(bx, cy - 41, 2.8, 2.2, 1.6))
    # water: a jet from the spout and curtains falling from the bowl's lip, moving down frame by frame
    for sg in (-1, 1):
        for k in range(5):
            t = ((k + frame * 0.5) % 5) / 5.0
            x = bx + sg * (12.5 + t * 6.0)
            y = cy - 30 + t * t * 26.0
            p.px(x, y, "w_foam", 6 if k % 2 == 0 else 4)
            p.px(x + sg, y + 1, "w_foam", 3)
    for k in range(4):
        y = cy - 44 + ((k * 2 + frame) % 8)
        p.px(bx, y, "w_foam", 6)
    for sg in (-1, 1):                              # splashes where the curtains land
        x = bx + sg * 19
        p.px(x + (frame % 2) * sg, cy - 2, "w_foam", 6)
        p.px(x - sg, cy - 1 - (frame // 2), "w_foam", 4)
    return p, (W, H), (bx, by)


def ship():
    """A moored two-masted ship seen side on, bow to the left: a dark hull, a red stripe, furled
    sails, rigging, a lit stern cabin. Its base covers the water tiles it lies on."""
    W, H, bx, by = prop_canvas([-3, -2, 7, 3], 140, margin=4)        # base as in sim/props.gd
    p = Part()
    L, R = 10.0, W - 10.0
    deck = by - 40.0
    keel = by - 8.0

    def hull(x, y):
        if x < L or x > R or y > keel + 2:
            return -1
        t = (x - L) / (R - L)
        top = deck - 14 * (1 - t) ** 3 - 10 * max(0.0, t - 0.78) / 0.22     # the bow and the stern rise
        bottom = keel - 2 - 20 * (1 - t) ** 4 - 10 * max(0.0, t - 0.85) / 0.15
        if y < top or y > bottom:
            return -1
        e = min(y - top, bottom - y, (x - L) * 0.6, (R - x) * 0.6)
        return 0.6 + 0.6 * min(1.0, e / 4.0)

    def planks(x, y, h):
        if abs(y - (deck + 7)) < 1.6:
            return "t_awn_red"
        if int(y) % 4 == 0:
            return "t_timber"
        if y > keel - 8 and wa._patch(x, y, 1.4) > 0.6:
            return "t_moss"
        return None
    # the masts and sails go behind the hull's rail
    for mx, mh, yard_w in ((L + (R - L) * 0.36, 118, 34), (L + (R - L) * 0.66, 104, 28)):
        p.add("mast", "t_timber", bar(mx, deck + 2, mx, deck - mh, 2.0, 1.2))
        for yy, w in ((deck - mh + 14, yard_w), (deck - mh * 0.55, yard_w * 1.2)):
            p.add("yard", "t_timber", bar(mx - w, yy, mx + w, yy, 1.2, 1.2))
            p.add("sail", "t_sail", ell(mx, yy + 2.5, w * 0.95, 3.4, 1.2),
                  lambda x, y, h, mx=mx: "t_rope" if int(x - mx) % 8 == 0 else None)
        p.add("top", "t_timber", block(mx - 4, deck - mh + 6, mx + 4, deck - mh + 10, 0.9, 0.8))
        # rigging down to the rails
        for tx in (mx - 30, mx + 26):
            p.add("shroud", "t_rope", bar(mx, deck - mh + 10, tx, deck - 2, 0.45, 1.0))
    p.add("stay", "t_rope", bar(L + (R - L) * 0.36, deck - 118, L + 4, deck - 16, 0.45, 1.0))
    p.add("bowsprit", "t_timber", bar(L + 8, deck - 12, L - 6, deck - 22, 1.3, 1.2))
    # the stern cabin, its windows lit
    cx0, cx1 = R - 46, R - 6
    p.add("cabin", "t_hull", block(cx0, deck - 18, cx1, deck + 2, 0.8, 1.0),
          lambda x, y, h: "t_timber" if int(y) % 4 == 0 else None)
    for wx in (cx0 + 8, cx0 + 20, cx0 + 32):
        p.add("window", "t_glow", block(wx - 3, deck - 13, wx + 3, deck - 7, 0.5, 0.6))
    p.add("hull", "t_hull", hull, planks)
    p.add("rail", "t_timber", bar(L + 14, deck - 1, cx0, deck - 1, 1.0, 1.2))
    for px_ in range(int(L + 20), int(cx0), 12):
        p.add("stanchion", "t_timber", bar(px_, deck - 1, px_, deck + 4, 0.6, 1.0))
    for k in range(6):                              # port lids along the stripe
        x = L + 46 + k * 22
        p.add("port", "t_timber", block(x - 3, deck + 11, x + 3, deck + 16, 0.6, 0.6))
    p.add("lantern", "t_glow", block(R - 4, deck - 28, R + 1, deck - 21, 0.8, 1.0))
    p.add("hook", "iron", bar(R - 2, deck - 21, R - 2, deck - 18, 0.5, 1.2))
    # the waterline: foam where the hull meets the sea
    rnd = random.Random(9)
    for x in range(int(L + 4), int(R - 2), 3):
        p.px(x + rnd.uniform(-1, 1), keel - 1 + rnd.uniform(-0.5, 0.5), "w_foam", rnd.choice((3, 4, 5)))
    return p, (W, H), (bx, by)


# --- set 2: the dungeon dressing ----------------------------------------------------------------------------

# The flames are not in the pictures: the view draws them in code (view/fire.gd), where PROPS_EXTRA_META's
# "fire" says where: a list of {"x", "y", "s"}, the flame's base from the prop's base point, in units.

def torch_wall(frame=0):
    """A torch in an iron bracket on a wall's face."""
    p, size, (bx, by) = one_tile(56)
    y0 = by - 26
    p.add("plate", "iron", block(bx - 3, y0 - 2, bx + 3, y0 + 8, 0.8, 0.8))
    p.add("arm", "iron", bar(bx, y0 + 4, bx, y0 - 6, 1.0, 1.2))
    p.add("ring", "iron", cut(ell(bx, y0 - 6, 3.4, 1.6, 1.2), ell(bx, y0 - 6, 2.2, 0.8)))
    p.add("stick", "wood", bar(bx, y0 + 2, bx, y0 - 14, 1.5, 1.2), lambda x, y, h: "t_timber" if y < y0 - 11 else None)
    return p, size, (bx, by)


def torch_stand(frame=0):
    """A torch on an iron stand of three legs."""
    p, size, (bx, by) = one_tile(60)
    for dx in (-6, 0, 6):
        p.add("leg", "iron", bar(bx + dx, by - 1, bx, by - 14, 0.9, 1.2))
    p.add("pole", "iron", bar(bx, by - 14, bx, by - 38, 1.2, 1.2))
    p.add("cup", "iron", tube(bx, bx, by - 44, by - 38, 3.6, 2.4, 1.3))
    p.add("stick", "wood", bar(bx, by - 40, bx, by - 48, 1.6, 1.2), lambda x, y, h: "t_timber" if y < by - 46 else None)
    return p, size, (bx, by)


def brazier(frame=0):
    """An iron bowl of coals on three legs, burning."""
    p, size, (bx, by) = one_tile(46)
    for dx in (-8, 0, 8):
        p.add("leg", "iron", bar(bx + dx, by - 1, bx + dx * 0.6, by - 16, 1.0, 1.2))
    p.add("bowl", "iron", cut(ell(bx, by - 18, 11.0, 7.0, 1.3), lambda x, y: 1 if y < by - 20 else -1),
          lambda x, y, h: "w_rust" if wa._patch(x, y, 2.0) > 1.4 else None)
    p.add("coals", "t_glow", ell(bx, by - 20, 9.6, 2.8, 0.8), lambda x, y, h: "ember" if (int(x) + int(y) + frame) % 3 == 0 else None)
    p.add("lip", "iron", cut(ell(bx, by - 20, 11.0, 3.2, 1.2), ell(bx, by - 20, 9.6, 2.4)))
    return p, size, (bx, by)


def pillar():
    """A carved stone pillar: a square base, a fluted shaft cracked and mossed, a capital."""
    p, size, (bx, by) = one_tile(92)
    p.add("base", "t_wstone", block(bx - 12, by - 9, bx + 12, by - 1, 0.9, 1.0))
    p.add("plinth", "t_wstone", block(bx - 10, by - 13, bx + 10, by - 8, 0.9, 1.0))

    def flutes(x, y, h):
        if wa._patch(x, y, 1.8) > 1.9 and y > by - 40:
            return "t_moss"
        if abs((x - bx) + (y - by) * 0.15 - 3) < 0.5 and by - 70 < y < by - 40:      # a crack
            return "t_wstone_lo"
        return "t_wstone_lo" if (x - bx + 9) % 4.5 < 0.8 else None
    p.add("shaft", "t_wstone", tube(bx, bx, by - 80, by - 12, 8.0, 8.6, 1.2), flutes)
    p.add("capital", "t_wstone", block(bx - 12, by - 88, bx + 12, by - 79, 0.9, 1.0))
    p.add("abacus", "t_wstone", block(bx - 13, by - 92, bx + 13, by - 87, 0.9, 1.0))
    return p, size, (bx, by)


def bones():
    """A skull and scattered bones lying on the floor."""
    p, size, (bx, by) = one_tile(6)
    cy = by - 14
    rnd = random.Random(4)
    for (x0, y0, x1, y1) in ((-10, -4, 2, 2), (-2, 6, 9, 3), (4, -8, 12, -2), (-12, 5, -6, 9)):
        p.add("bone", "bone", bar(bx + x0, cy + y0, bx + x1, cy + y1, 1.0, 0.8))
        for (x, y) in ((x0, y0), (x1, y1)):
            p.add("knob", "bone", ell(bx + x, cy + y, 1.6, 1.4, 0.9))
    for i in range(4):                               # ribs
        p.add("rib", "bone", path([(bx - 2 + i * 3, cy - 2), (bx + i * 3, cy + 1), (bx - 1 + i * 3, cy + 4)], 0.6, 0.7))
    p.add("skull", "bone", ell(bx + 6, cy + 8, 4.4, 3.8, 1.3))
    p.add("jaw", "bone", ell(bx + 6, cy + 11, 2.8, 1.6, 1.0))
    for dx in (-1.5, 1.5):
        p.px(bx + 6 + dx, cy + 8, "t_timber", 0)
    return p, size, (bx, by)


def web():
    """A cobweb across a corner: radial threads and sagging rings."""
    p, size, (bx, by) = one_tile(28)
    ox, oy = bx - 14, by - 30                          # the corner it hangs from
    for k in range(6):
        a = 0.08 + k * (math.pi / 2 - 0.16) / 5
        p.add("thread", "t_awn_white", bar(ox, oy, ox + math.cos(a) * 26, oy + math.sin(a) * 26, 0.35, 0.6))
    for rr in (7, 13, 19, 24):
        pts = [(ox + math.cos(0.08 + k * (math.pi / 2 - 0.16) / 5) * rr, oy + math.sin(0.08 + k * (math.pi / 2 - 0.16) / 5) * rr)
               for k in range(6)]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            mx_, my_ = (x0 + x1) / 2 - 0.6, (y0 + y1) / 2 - 0.6     # each strand sags toward the corner
            p.add("ring", "t_awn_white", path([(x0, y0), (mx_, my_), (x1, y1)], 0.3, 0.6))
    p.add("spider", "w_spider", ell(ox + 12, oy + 11, 1.6, 1.4, 1.2))
    return p, size, (bx, by)


def crystal(look=0):
    """A cluster of crystal shards growing from the rock: blue, violet or sea-green."""
    mat = ("crystal", "t_violet", "t_seaglass")[look]
    p, size, (bx, by) = one_tile(44)
    p.add("rock", "w_stone", ell(bx, by - 3, 11.0, 4.0, 0.9))
    rnd = random.Random(look + 2)
    for (dx, h, lean, w) in ((-6, 22, -0.35, 3.0), (5, 18, 0.4, 2.6), (0, 34, 0.05, 3.8), (-2, 14, -0.7, 2.2), (8, 12, 0.8, 2.0)):
        x0, y0 = bx + dx, by - 4
        x1, y1 = x0 + math.sin(lean) * h, y0 - math.cos(lean) * h
        p.add("shard", mat, bar(x0, y0, x1, y1, w, 2.0, 1.0),
              lambda x, y, hh, x0=x0: mat if hh < 1.4 else None)
        p.px(x0 + (x1 - x0) * 0.6 - 0.5, y0 + (y1 - y0) * 0.6, mat, 6)
    return p, size, (bx, by)


def coffin():
    """A wooden coffin on the floor, head away from us (two tiles long), bound in iron."""
    W, H, bx, by = prop_canvas([0, -1, 1, 2], 14, margin=4)          # anchored at its foot (sim/props.gd)
    p = Part()
    top, bot = by - 58, by - 4

    def lid(x, y):
        if y < top or y > bot:
            return -1
        t = (y - top) / (bot - top)
        half = 7.5 + 4.0 * (1 - abs(t - 0.25) / 0.75)       # widest at the shoulders
        d = abs(x - bx) / half
        return 0.9 * (1 - 0.35 * d * d) if d < 1 else -1
    p.add("side", "t_timber", lambda x, y: lid(x, y - 6) if y > top + 6 else -1)
    p.add("lid", "t_hull", lid, lambda x, y, h: "iron" if abs(y - (top + 14)) < 1.0 or abs(y - (bot - 12)) < 1.0
          else ("t_moss" if wa._patch(x, y, 2.0) > 2.0 else None))
    p.add("cross", "t_timber", bar(bx, top + 20, bx, top + 38, 1.1, 0.8))
    p.add("crossbar", "t_timber", bar(bx - 5, top + 26, bx + 5, top + 26, 1.1, 0.8))
    return p, (W, H), (bx, by)


def urn():
    """A clay urn with a dark band and a chipped lip."""
    p, size, (bx, by) = one_tile(32)
    p.add("foot", "t_clay", ell(bx, by - 2, 5.0, 2.0, 0.9))
    p.add("belly", "t_clay", ell(bx, by - 12, 9.0, 10.0, 1.4),
          lambda x, y, h: "t_timber" if abs(y - (by - 14)) < 1.2 else ("t_clay" if False else None))
    p.add("neck", "t_clay", tube(bx, bx, by - 25, by - 20, 4.0, 5.2, 1.3))
    p.add("lip", "t_clay", cut(ell(bx, by - 25, 5.6, 2.0, 1.2), ell(bx + 3.5, by - 26, 1.6, 1.6)))
    p.add("mouth", "t_timber", ell(bx, by - 25, 3.6, 1.2, 0.4))
    for dx in (-5, 0, 5):
        p.px(bx + dx, by - 9, "t_awn_white", 3)
    return p, size, (bx, by)


def mine_cart():
    """A wooden cart bound in iron, on four wheels, heaped with ore."""
    p, size, (bx, by) = one_tile(32)
    for dx in (-8, 8):
        p.add("wheel", "iron", ell(bx + dx, by - 4, 3.6, 3.6, 1.2), lambda x, y, h: "t_timber" if h > 1.0 else None)
    p.add("box", "t_hull", block(bx - 13, by - 20, bx + 13, by - 6, 0.8, 1.0),
          lambda x, y, h: "iron" if abs(x - bx) > 11.5 or abs(y - (by - 13)) < 0.9 or y < by - 19 else
          ("t_timber" if int(x - bx + 13) % 6 < 0.7 else None))
    rnd = random.Random(8)
    for _ in range(8):
        x, y = bx + rnd.uniform(-10, 10), by - 21 - rnd.uniform(0, 4)
        p.add("ore", "w_stone", ell(x, y, rnd.uniform(2.6, 3.6), rnd.uniform(2.2, 3.0), 1.4),
              lambda xx, yy, hh: "w_gold" if (int(xx * 3) + int(yy * 2)) % 7 == 0 else None)
    return p, size, (bx, by)


def rails(mask):
    """A piece of mine track by its neighbours: N=1, E=2, S=4, W=8. Sleepers of timber, two iron
    rails, toward each neighbour (a lone piece runs east and west)."""
    p, size, (bx, by) = one_tile(4)
    cx, cy = bx, by - 16
    if mask == 0:
        mask = 2 | 8
    for bit, (dx, dy) in ((1, (0, -1)), (2, (1, 0)), (4, (0, 1)), (8, (-1, 0))):
        if not mask & bit:
            continue
        x1, y1 = cx + dx * 16, cy + dy * 16
        nx, ny = -dy, dx                              # across the track
        for k in range(3):                            # sleepers
            t = (k + 0.5) / 3.0
            sx, sy = cx + dx * 16 * t, cy + dy * 16 * t
            p.add("sleeper", "t_timber", bar(sx - nx * 8, sy - ny * 8, sx + nx * 8, sy + ny * 8, 1.4, 0.6))
        for sg in (-1, 1):
            p.add("rail", "iron", bar(cx + nx * 5 * sg, cy + ny * 5 * sg, x1 + nx * 5 * sg, y1 + ny * 5 * sg, 0.8, 0.9),
                  lambda x, y, h: "w_rust" if wa._patch(x, y, 2.4) > 1.8 else None)
    return p, size, (bx, by)


def fungi():
    """A cluster of pale mushrooms with dark gills, the kind that grows in deep places."""
    p, size, (bx, by) = one_tile(22)
    for (dx, h, r) in ((-6, 9, 4.2), (2, 14, 5.6), (8, 7, 3.4), (-1, 6, 3.0)):
        x = bx + dx
        p.add("stem", "w_shell", bar(x, by - 1, x, by - h, 1.2 + r * 0.12, 1.2))
        p.add("cap", "t_cap", cut(ell(x, by - h, r, r * 0.7, 1.4), lambda xx, yy, x=x, h=h: 1 if yy > by - h + 0.6 else -1),
              lambda xx, yy, hh: "w_shell" if (int(xx * 2) + int(yy)) % 5 == 0 and hh > 1.0 else None)
        p.add("gill", "t_timber", ell(x, by - h + 0.6, r * 0.9, 0.8, 0.5))
    return p, size, (bx, by)


# --- set 3: the land ----------------------------------------------------------------------------------------

def boulder(look=0):
    """A heavy boulder half sunk in the ground, in its land's stone: grey (moss), snow, sandstone, ash."""
    mat, top = (("w_stone", "t_moss"), ("w_stone", "t_snow"), ("t_sandstone", None), ("t_ashrock", None))[look]
    p, size, (bx, by) = one_tile(30)
    # one irregular rock: a broad body, flattened facets cut off it, two small stones at its foot
    body = cut(cut(ell(bx, by - 11, 14.0, 11.0, 1.6), lambda x, y: 1 if y - (by - 21) < (x - bx - 6) * -0.7 else -1),
               lambda x, y: 1 if y < by - 19 and x < bx - 7 else -1)
    cap = (lambda x, y, h: top if top and h > 0.6 and y < by - 13 + 1.5 * math.sin(x * 0.7) else None)
    p.add("rock", mat, body, cap)
    for (dx, rx, ry) in ((-12, 4.5, 3.2), (11, 3.6, 2.6)):
        p.add("stone", mat, ell(bx + dx, by - 2.5, rx, ry, 1.2))
    p.add("crack", "t_timber", path([(bx + 2, by - 14), (bx + 3, by - 9), (bx + 1, by - 4)], 0.45, 0.6))
    return p, size, (bx, by)


def bush(look=0):
    """A low shrub: green, turned for autumn, or dry and thin."""
    leaf = ("t_leaf", "t_autumn", "t_dry")[look]
    p, size, (bx, by) = one_tile(28)
    rnd = random.Random(look + 41)
    clumps = ((-7, -8, 7), (6, -9, 7), (0, -14, 8), (-3, -5, 6), (4, -4, 6))
    if look == 2:
        for k in range(7):                          # bare twigs through the thin leaves
            a = -math.pi / 2 + (k - 3) * 0.35
            p.add("twig", "t_bark", bar(bx, by - 2, bx + math.cos(a) * 14, by - 2 + math.sin(a) * 18, 0.5, 0.8))
    for (dx, dy, r) in clumps:
        r_ = r * (0.75 if look == 2 else 1.0)
        p.add("leaf", leaf, ell(bx + dx, by + dy, r_, r_ * 0.85, 1.3),
              lambda x, y, h: (leaf if h > 1.0 else None))
    for _ in range(10):
        p.px(bx + rnd.uniform(-10, 10), by - rnd.uniform(4, 20), leaf, 6 if look else 5)
    return p, size, (bx, by)


def palm(look=0):
    """A palm: a ringed, leaning trunk and a crown of drooping fronds, coconuts under them."""
    p, size, (bx, by) = one_tile(104)
    lean = (6.0, -5.0)[look]
    top = (bx + lean, by - 82)
    p.add("trunk", "w_bark", path([(bx, by - 1), (bx + lean * 0.3, by - 40), top], 3.4, 1.3, 0.25),
          lambda x, y, h: "t_timber" if int(y) % 4 == 0 else None)
    rnd = random.Random(look + 51)
    # fronds all round the crown, the far ones first: each arcs up and out, then droops
    fronds = []
    for k in range(11):
        a = k * 2 * math.pi / 11 + rnd.uniform(-0.15, 0.15) + look * 0.3
        fronds.append((math.sin(a), a))
    for depth, a in sorted(fronds):
        L = rnd.uniform(24, 30)
        ux, uy = math.cos(a), math.sin(a) * 0.45          # seen from above and in front: depth squashed
        mx_, my_ = top[0] + ux * L * 0.5, top[1] + uy * L * 0.5 - 5
        ex, ey = top[0] + ux * L, top[1] + uy * L + L * 0.45
        mat = "t_leaf_lo" if depth < 0 else "t_leaf"
        p.add("frond", mat, path([top, (mx_, my_), (ex, ey)], 2.8, 1.2, 0.9),
              lambda x, y, h: "t_leaf_hi" if h > 1.05 else None)
    for dx in (-2.5, 2.5, 0):
        p.add("nut", "t_timber", ell(top[0] + dx, top[1] + 3 + (dx == 0) * 2, 2.2, 2.2, 1.3))
    return p, size, (bx, by)


def cactus(look=0):
    """A desert cactus: a tall one with two arms, or a squat round one with a flower."""
    p, size, (bx, by) = one_tile(56 if look == 0 else 24)
    ribs = lambda x, y, h: "t_cactus" if h > 1.1 else ("t_dry" if int(x * 2) % 3 == 0 else None)
    if look == 0:
        p.add("trunk", "t_cactus", tube(bx, bx, by - 48, by - 1, 4.4, 5.0, 1.3), ribs)
        p.add("tip", "t_cactus", ell(bx, by - 48, 4.4, 3.0, 1.3))
        for sg, y0, h in ((-1, 30, 14), (1, 22, 12)):
            elbow = (bx + sg * 10, by - y0)
            p.add("arm", "t_cactus", path([(bx + sg * 3, by - y0 + 6), (bx + sg * 9, by - y0 + 4), elbow,
                                            (elbow[0], by - y0 - h)], 3.0, 1.3), ribs)
            p.add("armtip", "t_cactus", ell(elbow[0], by - y0 - h, 3.0, 2.2, 1.3))
    else:
        p.add("ball", "t_cactus", ell(bx, by - 10, 10.0, 9.0, 1.4), ribs)
        p.add("flower", "t_awn_red", ell(bx + 2, by - 19, 2.6, 1.8, 1.4))
    for k in range(10):                             # spines
        p.px(bx + random.Random(k + look).uniform(-6, 6), by - random.Random(k * 7 + look).uniform(4, 44 if look == 0 else 16),
             "w_shell", 5)
    return p, size, (bx, by)


def standing_stone(look=0):
    """A tall standing stone, leaning a little, lichened; the second look is carved with old marks."""
    p, size, (bx, by) = one_tile(72)
    lean = (0.06, -0.05)[look]

    def stone(x, y):
        if y < by - 66 or y > by - 1:
            return -1
        t = (by - y) / 65.0
        cx = bx + (by - y) * lean
        half = 9.0 - 3.0 * t ** 1.5
        if y < by - 60:                              # a rounded top
            half *= math.sqrt(max(0.0, 1 - ((by - 60 - y) / 6.0) ** 2))
        d = abs(x - cx) / max(half, 0.1)
        return 1.2 * (1 - 0.4 * d * d) if d < 1 else -1

    def face(x, y, h):
        if wa._patch(x, y, 1.6) > 1.6:
            return "t_moss"
        if look == 1:
            cx = bx + (by - y) * lean
            for (u, v) in ((0, 18), (0, 30), (0, 42)):
                if abs(math.hypot(x - cx - u, y - (by - v)) - 3.0) < 0.6:
                    return "t_wstone_lo"
            if abs(x - cx) < 0.5 and by - 46 < y < by - 14:
                return "t_wstone_lo"
        return None
    p.add("stone", "t_wstone", stone, face)
    p.add("grass", "w_tuft", ell(bx, by - 1, 11.0, 2.6, 0.5))
    return p, size, (bx, by)


# --- the Undercroft and the Bog Warrens (docs/MAPS.md 11) ---------------------------------------------------

def grate():
    """A sewer grate in the floor: iron bars in a stone frame over dark water, rust at the joins."""
    p, size, (bx, by) = one_tile(4)
    cy = by - 16
    p.add("frame", "t_wstone", block(bx - 13, cy - 13, bx + 13, cy + 13, 0.5, 1.2))
    p.add("pit", "w_water", block(bx - 10, cy - 10, bx + 10, cy + 10, 0.2, 1.0),
          lambda x, y, h: "w_mortar" if (int(x) + int(y)) % 4 == 0 else None)
    for k in range(-3, 4):
        p.add("bar", "iron", bar(bx + k * 3.0, cy - 10, bx + k * 3.0, cy + 10, 0.7, 0.8),
              lambda x, y, h: "w_rust" if wa._patch(x, y, 2.6) > 1.4 else None)
    p.add("crossbar", "iron", bar(bx - 10, cy, bx + 10, cy, 0.8, 0.9))
    return p, size, (bx, by)


def nest():
    """A rat nest on the floor: a ring of straw and twigs, gnawed bones and a scrap of rag in it."""
    p, size, (bx, by) = one_tile(4)
    cy = by - 15
    rnd = random.Random(61)
    p.add("bed", "t_straw", cut(ell(bx, cy, 13.0, 9.0, 0.6), ell(bx, cy, 6.0, 3.6)),
          lambda x, y, h: "t_timber" if (int(x * 1.3) + int(y * 2.1)) % 5 == 0 else None)
    p.add("hollow", "w_dirt", ell(bx, cy, 6.0, 3.6, 0.2))
    for _ in range(9):                                # twigs sticking out of the ring
        a = rnd.uniform(0, 2 * math.pi)
        r0, r1 = rnd.uniform(7, 9), rnd.uniform(11, 14)
        p.add("twig", "t_bark", bar(bx + math.cos(a) * r0, cy + math.sin(a) * r0 * 0.68,
                                    bx + math.cos(a) * r1, cy + math.sin(a) * r1 * 0.68, 0.5, 0.6))
    p.add("bone", "bone", bar(bx - 3, cy - 1, bx + 3, cy + 1, 0.8, 0.8))
    p.add("rag", "undyed", ell(bx + 4, cy + 2, 2.4, 1.4, 0.5))
    return p, size, (bx, by)


def boardwalk(mask):
    """A boardwalk over the marsh by its neighbours: N=1, E=2, S=4, W=8. Planks laid across the way,
    a post at each joint (a lone piece runs east and west)."""
    p, size, (bx, by) = one_tile(4)
    cx, cy = bx, by - 16
    if mask == 0:
        mask = 2 | 8
    wet = lambda x, y, h: "t_moss" if wa._patch(x, y, 2.2) > 1.9 else ("w_bark" if (int(x) + int(y)) % 7 == 0 else None)
    across_ew = bool(mask & (2 | 8)) and not (mask & (1 | 4)) or (mask & (2 | 8)) == (2 | 8)
    for k in range(-3, 4):                              # the joint's own planks, across the way it runs
        t = k * 2.6
        if across_ew:
            p.add("hubplank", "t_timber", bar(cx + t, cy - 9, cx + t, cy + 9, 1.1, 0.6), wet)
        else:
            p.add("hubplank", "t_timber", bar(cx - 9, cy + t, cx + 9, cy + t, 1.1, 0.6), wet)
    for bit, (dx, dy) in ((1, (0, -1)), (2, (1, 0)), (4, (0, 1)), (8, (-1, 0))):
        if not mask & bit:
            continue
        nx, ny = -dy, dx
        for k in range(3):                              # three planks toward this neighbour
            t = 9.5 + k * 2.4
            x0, y0 = cx + dx * t, cy + dy * t
            p.add("plank", "t_timber", bar(x0 - nx * 9, y0 - ny * 9, x0 + nx * 9, y0 + ny * 9, 1.0, 0.6), wet)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.add("post", "w_bark", ell(cx + sx * 9.5, cy + sy * 9.5, 1.5, 1.4, 1.0))
    return p, size, (bx, by)


def lily_pad(look=0):
    """Lily pads floating on still water, a flower among them in the second look."""
    p, size, (bx, by) = one_tile(4)
    cy = by - 16
    rnd = random.Random(look + 71)
    for (dx, dy, r) in ((-6, -4, 5.0), (5, 3, 4.2), (-2, 7, 3.4)):
        x, y = bx + dx, cy + dy
        notch = rnd.uniform(0, 2 * math.pi)
        p.add("pad", "t_leaf", cut(ell(x, y, r, r * 0.7, 0.4),
                                   lambda xx, yy, x=x, y=y, notch=notch: 1 if abs((math.atan2((yy - y) / 0.7, xx - x) - notch + math.pi) % (2 * math.pi) - math.pi) < 0.25 else -1),
              lambda xx, yy, h: "t_leaf_hi" if h > 0.32 else None)
    if look == 1:
        for a in range(5):
            ang = a * 2 * math.pi / 5
            p.add("petal", "w_flower", ell(bx - 6 + math.cos(ang) * 1.6, cy - 5 + math.sin(ang) * 1.1, 1.4, 1.0, 1.0))
        p.px(bx - 6, cy - 5, "w_bloom", 5)
    return p, size, (bx, by)


def reeds():
    """A clump of reeds and cattails standing in the shallows."""
    p, size, (bx, by) = one_tile(46)
    rnd = random.Random(81)
    stalks = []
    for k in range(11):
        x0 = bx + rnd.uniform(-10, 10)
        h = rnd.uniform(26, 42)
        lean = rnd.uniform(-5, 5)
        stalks.append((x0, h, lean, k))
    for x0, h, lean, k in sorted(stalks, key=lambda t: t[0] * 0.1 + t[3] % 2):
        mat = "t_dry" if k % 4 == 0 else "w_tuft"
        p.add("stalk", mat, path([(x0, by - 1), (x0 + lean * 0.4, by - h * 0.6), (x0 + lean, by - h)], 0.7, 1.0))
        if k % 3 == 0:                                   # a cattail's brown head
            p.add("cattail", "t_hull", bar(x0 + lean * 0.9, by - h * 0.92, x0 + lean * 0.97, by - h * 0.78, 1.4, 1.3))
    for k in range(5):                                   # long leaves bending out
        x0 = bx + rnd.uniform(-8, 8)
        sg = rnd.choice((-1, 1))
        p.add("blade", "w_tuft", path([(x0, by - 1), (x0 + sg * 4, by - 16), (x0 + sg * 10, by - 22)], 1.0, 1.0, 0.7))
    return p, size, (bx, by)


def drying_rack():
    """A witch's drying rack: a frame of poles, herb bundles hanging head down, a toad skin stretched."""
    p, size, (bx, by) = one_tile(46)
    for sg in (-1, 1):
        p.add("pole", "w_bark", bar(bx + sg * 12, by - 1, bx + sg * 11, by - 40, 1.3, 1.1))
    p.add("bar", "w_bark", bar(bx - 13, by - 38, bx + 13, by - 38, 1.1, 1.1))
    p.add("bar2", "w_bark", bar(bx - 12, by - 24, bx + 12, by - 24, 1.0, 1.1))
    rnd = random.Random(91)
    for k, x in enumerate((bx - 8, bx - 3, bx + 2, bx + 7)):
        mat = ("w_herb", "t_dry", "w_flower", "w_herb")[k]
        p.add("string", "t_rope", bar(x, by - 38, x, by - 35, 0.3, 0.8))
        p.add("bundle", mat, bar(x, by - 35, x + rnd.uniform(-0.6, 0.6), by - 28, 1.6, 1.0, 0.4))
    p.add("skin", "t_cactus", lambda x, y: (0.6 if abs(x - bx) < 7 - abs(y - (by - 17)) * 0.6 and by - 23 < y < by - 11 else -1),
          lambda x, y, h: "t_dry" if (int(x) + int(y)) % 4 == 0 else None)
    for sg in (-1, 1):
        p.add("tie", "t_rope", bar(bx + sg * 7, by - 18, bx + sg * 11, by - 24, 0.3, 0.8))
    return p, size, (bx, by)


def hut():
    """Old Nettle's hut: crooked timber walls on a stone footing, a sagging thatch thick with moss,
    a crooked chimney, the door standing open, a lit window, charms hanging from the eaves."""
    W, H, bx, by = prop_canvas([-1, -1, 3, 2], 70, margin=6)
    p = Part()
    L, R = 8.0, W - 8.0
    B = by
    wall_top = B - 34
    lean = 0.06                                       # the whole hut leans a little to the right

    def crooked(form):
        return lambda x, y: form(x - (B - y) * lean, y)
    p.add("footing", "t_wstone", block(L, B - 5, R, B, 0.6, 1.0),
          lambda x, y, h: "t_moss" if wa._patch(x, y, 1.8) > 1.0 else None)
    p.add("wall", "t_hull", crooked(block(L + 2, wall_top, R - 2, B - 4, 0.7, 1.0)),
          lambda x, y, h: "t_timber" if int(x + (B - y) * lean) % 7 == 0 else
          ("t_moss" if y > B - 14 and wa._patch(x, y, 1.6) > 0.4 else None))
    # the open door: a dark doorway, the door itself swung outward on the left
    dx0 = bx - 6 + (B - (B - 12)) * lean
    p.add("doorway", "mane_dark" if "mane_dark" in g.MAT else "t_timber", crooked(block(bx - 6, B - 26, bx + 6, B - 4, 0.3, 0.6)))
    p.add("door", "t_timber", crooked(block(bx - 13, B - 26, bx - 7, B - 4, 0.7, 0.6)),
          lambda x, y, h: "iron" if abs(y - (B - 20)) < 0.8 or abs(y - (B - 10)) < 0.8 else None)
    # a lit window
    wx = bx + 24
    p.add("wframe", "t_timber", crooked(block(wx - 6, wall_top + 8, wx + 6, wall_top + 18, 0.9, 0.8)))
    p.add("window", "t_glow", crooked(block(wx - 4, wall_top + 10, wx + 4, wall_top + 16, 0.5, 0.6)),
          lambda x, y, h: "t_timber" if abs(x - (B - y) * lean - wx) < 0.6 else None)
    # the thatch: a sagging gable, straw combed in lines, moss in patches
    rt, rb = wall_top - 40, wall_top + 6
    ridge = rt + (rb - rt) * 0.42

    def sag(form):
        return lambda x, y: form(x, y - 3.0 * math.sin(math.pi * (x - L) / (R - L)))
    p.add("roof", "t_straw", sag(gable_roof(L - 6, R + 6, rt, rb, ridge, 0.32)),
          lambda x, y, h: "t_moss" if wa._patch(x, y, 3.2) > 1.7 else ("t_dry" if int(x * 0.8 + y * 0.3) % 3 == 0 else None))
    cx_ = R - 22
    p.add("chimney", "t_wstone", path([(cx_, ridge + 4), (cx_ + 2, rt + 4), (cx_ - 1, rt - 8)], 3.6, 1.0),
          lambda x, y, h: "t_moss" if y > rt + 2 and wa._patch(x, y, 2.0) > 0.8 else None)
    # charms on strings from the eaves: a bone, a feather, a tiny skull
    for k, x in enumerate((L + 10, L + 22, R - 12)):
        y0 = rb - 1
        p.add("cord", "t_rope", bar(x, y0, x, y0 + 7 + k * 2, 0.3, 0.8))
        mat = ("bone", "undyed", "bone")[k]
        p.add("charm", mat, ell(x, y0 + 8 + k * 2, 1.4 if k != 1 else 0.9, 1.6 if k != 1 else 2.4, 1.2))
    return p, (W, H), (bx, by)


# --- the index's view of these kinds ------------------------------------------------------------------------

# --- set 5: the Wreckers' Cave and the Coiled Temple (docs/MAPS.md 13) ---------------------------------------

def _barnacles(p, pts, rnd):
    for (x, y) in pts:
        p.px(x + rnd.uniform(-0.6, 0.6), y, "w_shell", rnd.choice((3, 4, 5)))


def _curve(pts, n=12):
    """A smooth bent line through a quadratic Bezier's control points (three or four of them)."""
    out = []
    for i in range(n + 1):
        t = i / n
        if len(pts) == 3:
            (x0, y0), (x1, y1), (x2, y2) = pts
            out.append(((1 - t) ** 2 * x0 + 2 * t * (1 - t) * x1 + t * t * x2, (1 - t) ** 2 * y0 + 2 * t * (1 - t) * y1 + t * t * y2))
        else:
            (x0, y0), (x1, y1), (x2, y2), (x3, y3) = pts
            a, b, c, d = (1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3
            out.append((a * x0 + b * x1 + c * x2 + d * x3, a * y0 + b * y1 + c * y2 + d * y3))
    return out


def wreckage(look=0):
    """What the sea left of a ship, two tiles wide. Look 0: a hulk's ribs rising from the keel, a few
    planks still nailed on, weed and barnacles at the foot. Look 1: a stove-in bow on its side, a
    snapped mast, a block and tackle and a cask in the spill."""
    W, H, bx, by = prop_canvas([-1, 0, 2, 1], 50, margin=4)          # base as in sim/props.gd
    p = Part()
    rnd = random.Random(31 + look)
    weed = lambda x, y, h: "t_moss" if wa._patch(x, y, 1.6) > 1.3 and y > by - 14 else None
    cx = bx - 16.0                                                      # the middle of the two tiles
    if look == 0:
        p.add("sand", "w_sand", ell(cx, by - 4, 30.0, 5.0, 0.6))
        # the hulk lies along the two tiles: its ribs curve up and in like a cage, the far side's
        # ribs showing between the near ones; the stem and sternpost stand at the ends
        for i, x in enumerate((cx - 18, cx - 6, cx + 6, cx + 18)):
            hgt = 34 - abs(i - 1.5) * 4
            p.add("rib_far", "t_hull", path(_curve([(x + 4, by - 8), (x + 11, by - 8 - hgt * 0.6), (x + 5, by - 8 - hgt)]), 1.6, 1.1, 0.4), weed)
        p.add("keel", "t_hull", bar(cx - 30, by - 6, cx + 30, by - 8, 2.6, 1.2), weed)
        p.add("stem", "t_timber", path(_curve([(cx - 29, by - 6), (cx - 36, by - 24), (cx - 30, by - 40)]), 2.4, 1.3, 0.35), weed)
        p.add("sternpost", "t_timber", bar(cx + 30, by - 8, cx + 31, by - 30, 2.2, 1.3, 0.3), weed)
        for i, x in enumerate((cx - 20, cx - 8, cx + 4, cx + 16)):
            hgt = 40 - abs(i - 1.5) * 5
            p.add("rib", "t_timber", path(_curve([(x, by - 6), (x - 10, by - 6 - hgt * 0.4), (x - 5, by - 6 - hgt * 0.9), (x + 2, by - 6 - hgt)]),
                                          2.3, 1.3, 0.5),
                  lambda xx, yy, h: "t_hull" if h < 0.5 else weed(xx, yy, h))
        for (x0, x1, y) in ((cx - 29, cx - 6, by - 13), (cx - 28, cx - 14, by - 20), (cx + 2, cx + 24, by - 12)):
            p.add("plank", "t_hull", bar(x0, y, x1, y - 2, 2.0, 1.0), lambda x, y_, h: "t_timber" if h > 0.9 else None)
            p.px(x0 + 2, y - 0.2, "iron", 2)
            p.px(x1 - 2, y - 1.8, "iron", 2)
        _barnacles(p, [(cx + rnd.uniform(-28, 28), by - 7 - rnd.uniform(0, 3)) for _ in range(14)], rnd)
        for x in (cx - 20, cx + 6, cx + 16):                          # weed hanging from the ribs
            p.add("weed", "t_moss", bar(x - 3, by - 20, x - 4, by - 10, 0.8, 1.0, 0.5))
    else:
        p.add("sand", "w_sand", ell(cx, by - 4, 30.0, 5.0, 0.6))
        # the bow on its side: a curved shell of planks, its stem post up
        def bow(x, y):
            if y > by - 4 or y < by - 34:
                return -1
            t = (by - 4 - y) / 30.0
            left, right = cx - 26 + 10 * t * t, cx + 12 - 2 * t
            if x < left or x > right:
                return -1
            e = min(x - left, right - x, (y - (by - 34)) * 0.8)
            return 0.6 + 0.6 * min(1.0, e / 5.0)
        p.add("hull", "t_hull", bow, lambda x, y, h: "t_timber" if int(y) % 4 == 0 else
              ("t_moss" if wa._patch(x, y, 1.4) > 1.2 and y > by - 16 else None))
        p.add("hole", "t_ashrock", lambda x, y: 0.1 if ((x - (cx - 7)) / 6.0) ** 2 + ((y - (by - 16)) / 5.0) ** 2 + 0.25 * math.sin(x * 1.7 + y) < 1 else -1)
        for a in range(0, 360, 45):                                     # splintered planks round the hole
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            p.add("splinter", "t_timber", bar(cx - 7 + ca * 7.5, by - 16 + sa * 6.2, cx - 7 + ca * 4.0, by - 16 + sa * 3.4, 0.8, 1.2, 0.9))
        p.add("stem", "t_timber", path(_curve([(cx - 26, by - 6), (cx - 33, by - 22), (cx - 26, by - 38)]), 2.2, 1.3, 0.3))
        p.add("mast", "t_timber", bar(cx + 4, by - 8, cx + 28, by - 30, 2.2, 1.2),
              lambda x, y, h: "t_hull" if x > cx + 25 else None)
        for k in range(3):                                              # the snapped top
            p.add("snap", "t_timber", bar(cx + 27, by - 29, cx + 30 + k, by - 33 + k * 2, 0.7, 1.2, 0.8))
        p.add("shroud", "t_rope", path([(cx + 16, by - 19), (cx + 22, by - 10), (cx + 30, by - 6)], 0.5, 1.0))
        p.add("block", "wood", ell(cx + 22, by - 8, 2.4, 3.2, 1.3), lambda x, y, h: "iron" if abs(y - (by - 8)) < 0.6 else None)
        p.add("cask", "wood", tube(cx + 30, cx + 30, by - 11, by - 2, 4.0, 4.0, 1.3),
              lambda x, y, h: "iron" if abs(y - (by - 3.5)) < 0.8 or abs(y - (by - 9.5)) < 0.8 else None)
        _barnacles(p, [(cx + rnd.uniform(-24, 10), by - 5 - rnd.uniform(0, 8)) for _ in range(12)], rnd)
    return p, (W, H), (bx, by)


def lantern(frame=0):
    """The wreckers' false light: a ship's lantern hung from a crossarm on a post driven into a cairn,
    swaying a little; a red rag tied below to look like a harbour light."""
    p, size, (bx, by) = one_tile(66)
    sway = (0.0, 1.0, 0.0, -1.0)[frame % 4]
    for (dx, dy, r) in ((-6, -3, 4.2), (5, -3, 4.0), (0, -6, 4.4), (-3, -9, 3.4), (3, -10, 3.2)):
        p.add("stone", "t_wstone", ell(bx + dx, by + dy, r, r * 0.8, 1.2), lambda x, y, h: "t_moss" if h < 0.4 and y > by - 6 else None)
    p.add("post", "t_timber", bar(bx - 1, by - 8, bx - 1, by - 58, 1.7, 1.2), lambda x, y, h: "t_hull" if int(y) % 7 == 0 else None)
    p.add("arm", "t_timber", bar(bx - 2, by - 54, bx + 12, by - 54, 1.2, 1.2))
    p.add("brace", "t_timber", bar(bx - 1, by - 46, bx + 7, by - 54, 0.8, 1.2))
    hx = bx + 10 + sway
    p.add("chain", "iron", bar(bx + 10, by - 54, hx, by - 48, 0.5, 1.2))
    p.add("cap", "iron", tube(hx, hx, by - 49, by - 46, 1.6, 3.6, 1.3))
    p.add("glass", "t_glow", block(hx - 3.2, by - 46, hx + 3.2, by - 37, 0.9, 1.0),
          lambda x, y, h: "w_gold" if h > 0.85 and abs(x - hx) < 1.2 else None)
    for dx in (-3.2, 0, 3.2):
        p.add("bar", "iron", bar(hx + dx, by - 46, hx + dx, by - 37, 0.45, 1.3))
    p.add("foot", "iron", tube(hx, hx, by - 37, by - 35, 3.6, 2.6, 1.3))
    p.add("rag", "t_awn_red", path([(bx - 1, by - 30), (bx + 3 + sway * 0.6, by - 27), (bx + 4 + sway, by - 22)], 1.4, 1.2, 0.5))
    p.px(hx, by - 42, "w_gold", 6)
    return p, size, (bx, by)


def serpent_pillar(look=0):
    """The Coiled Temple's pillars, stone gone green with the sea. Look 0: a great serpent coiled up
    the shaft, its head rearing over the capital. Look 1: scales carved down the shaft and two
    serpent heads holding up the capital, gems for eyes."""
    p, size, (bx, by) = one_tile(96)
    stone, low = "t_wstone", "t_wstone_lo"
    weath = lambda x, y, h: ("t_seaglass" if wa._patch(x, y, 1.8) > 1.6 else
                             ("t_moss" if y > by - 22 and wa._patch(x + 7, y, 2.2) > 1.3 else None))
    p.add("base", stone, block(bx - 12, by - 9, bx + 12, by - 1, 0.9, 1.0), weath)
    p.add("plinth", stone, block(bx - 10, by - 13, bx + 10, by - 8, 0.9, 1.0), weath)
    if look == 0:
        p.add("shaft", stone, tube(bx, bx, by - 80, by - 12, 7.4, 8.0, 1.2),
              lambda x, y, h: low if (x - bx + 9) % 4.5 < 0.8 else weath(x, y, h))
        p.add("capital", stone, block(bx - 12, by - 88, bx + 12, by - 79, 0.9, 1.0), weath)
        # the coil: a fat band winding round the shaft, the near turns over it, scales on its back
        turns = 3.2
        n = 60
        pts = []
        for i in range(n + 1):
            t = i / n
            a = t * turns * 2 * math.pi
            pts.append((bx + 9.5 * math.sin(a), by - 16 - 60 * t, math.cos(a)))
        for i in range(n):
            (x0, y0, z0), (x1, y1, z1) = pts[i], pts[i + 1]
            if z0 > -0.15:                                          # only the turns in front show
                p.add("coil", "t_verdigris", bar(x0, y0, x1, y1, 3.8 - 1.4 * (i / n), 1.6),
                      lambda x, y, h: "t_seaglass" if h < 0.6 else (low if (int(x * 1.3) + int(y)) % 3 == 0 else None))
        # the head rears over the capital, jaws open, a forked tongue
        hx, hy = bx + 4, by - 92
        p.add("neck", "t_verdigris", path([(pts[-1][0], pts[-1][1]), (bx + 10, by - 84), (hx, hy + 2)], 3.0, 1.6, 0.1))
        p.add("head", "t_verdigris", ell(hx, hy, 6.4, 4.0, 1.6), lambda x, y, h: "t_seaglass" if h < 0.6 else None)
        p.add("jaw", "t_verdigris", bar(hx - 2, hy + 3, hx - 9, hy + 5, 1.5, 1.4, 0.4))
        p.add("snout", "t_verdigris", bar(hx - 2, hy - 1, hx - 10, hy, 2.4, 1.6, 0.4))
        p.add("tongue", "t_awn_red", bar(hx - 10, hy + 2.5, hx - 15, hy + 3.5, 0.5, 1.2))
        p.px(hx - 15, hy + 2.6, "t_awn_red", 4)
        p.px(hx - 15, hy + 4.4, "t_awn_red", 4)
        p.add("eye", "gem_red", ell(hx - 3, hy - 1.6, 1.1, 0.9, 2.0))
        p.add("fang", "bone", bar(hx - 8, hy + 1.2, hx - 8, hy + 3.4, 0.5, 1.2, 0.8))
    else:
        scale = lambda x, y, h: (low if ((int((x - bx) / 3.0) + (int(y / 2.5) % 2) * 0.5) % 1.0 == 0 and
                                         abs(((x - bx) + (int(y / 2.5) % 2) * 1.5) % 3.0 - 1.5) > 1.0) else weath(x, y, h))
        p.add("shaft", stone, tube(bx, bx, by - 80, by - 12, 7.6, 8.2, 1.2), scale)
        p.add("band", "t_verdigris", tube(bx, bx, by - 50, by - 46, 8.6, 8.6, 1.3))
        p.add("capital", stone, block(bx - 14, by - 90, bx + 14, by - 81, 0.9, 1.0), weath)
        for sg in (-1, 1):                                          # two heads hold up the capital
            x0 = bx + sg * 6
            p.add("neck", "t_verdigris", path([(bx + sg * 4, by - 70), (x0 + sg * 6, by - 76), (x0 + sg * 8, by - 80)], 3.2, 1.6, 0.2))
            p.add("head", "t_verdigris", ell(x0 + sg * 9, by - 79, 4.6, 3.4, 1.6), lambda x, y, h: "t_seaglass" if h < 0.6 else None)
            p.add("snout", "t_verdigris", bar(x0 + sg * 11, by - 79, x0 + sg * 16, by - 77, 2.0, 1.6, 0.4))
            p.add("eye", "gem_red", ell(x0 + sg * 10, by - 80.5, 1.0, 0.8, 2.0))
            p.add("fang", "bone", bar(x0 + sg * 14, by - 76, x0 + sg * 14, by - 74, 0.5, 1.2, 0.8))
        p.add("abacus", stone, block(bx - 15, by - 95, bx + 15, by - 89, 0.9, 1.0), weath)
    return p, size, (bx, by)


def nets(look=0):
    """A fishing net left on the floor, with its cork floats and rope. Look 0: heaped; look 1:
    spread out to dry, a float and a lead weight at its edge."""
    p, size, (bx, by) = one_tile(4)
    cy = by - 15
    rnd = random.Random(17 + look)
    holes = lambda x, y: -1 if (abs((x + y) % 4.0 - 2.0) < 0.7 or abs((x - y) % 4.0 - 2.0) < 0.7) else 1
    if look == 0:
        for (dx, dy, rx, ry) in ((-5, 2, 10.0, 6.0), (6, 0, 9.0, 6.0), (0, -4, 8.0, 5.0)):
            p.add("heap", "t_rope", cut(ell(bx + dx, cy + dy, rx, ry, 1.0), holes))
        p.add("rope", "t_rope", path([(bx - 12, cy + 6), (bx - 4, cy + 9), (bx + 6, cy + 8), (bx + 13, cy + 3)], 0.8, 1.2))
        for (dx, dy) in ((-9, -1), (-2, -5), (7, -3), (11, 3), (-6, 5)):
            p.add("float", "t_clay", ell(bx + dx, cy + dy, 2.0, 1.4, 1.4), lambda x, y, h: "t_straw" if h > 1.0 else None)
    else:
        p.add("spread", "t_rope", cut(ell(bx, cy, 14.0, 9.0, 0.5), holes))
        p.add("edge", "t_rope", cut(ell(bx, cy, 14.5, 9.4, 0.8), ell(bx, cy, 13.2, 8.2)))
        for a in range(0, 360, 60):
            x, y = bx + 14 * math.cos(math.radians(a)), cy + 9 * math.sin(math.radians(a))
            p.add("float", "t_clay" if a % 120 else "iron", ell(x, y, 1.8, 1.3, 1.4))
        p.add("weed", "t_moss", bar(bx - 4, cy - 2, bx + 3, cy + 3, 0.9, 1.0, 0.5))
        p.add("fish", "w_ice", ell(bx + 5, cy - 3, 2.6, 1.0, 1.2))
    return p, size, (bx, by)



# --- Thornhold's town walls (DECISIONS 55, ART 8, MAPS 8 town_wall) -------------------------------
#
# Three joining kinds, one tile each, picked by neighbour mask (N=1, E=2, S=4, W=8) as the fence and
# the bridge are; each joins any of the three:
#   town_wall_<mask>   a curtain wall with a walk and battlements, its arms toward each neighbour
#   town_tower_<mask>  the same arms under a round tower with a slate cone and a flag (corners and
#                      every few tiles along a run)
#   town_gate_0        a gate in a wall running east and west: an arch through it, the passage going
#                      north and south, a raised portcullis, a banner over it
#   town_gate_1        a gate in a wall running north and south: the walk bridges the passage, which
#                      goes east and west under a small slate roof, the gate leaves open on both sides
# The canvas is exactly one tile wide and ends at the tile's foot, so arms run off its edges and
# meet the next piece without an outline; the wall rises WALL_H units above its footprint.

WALL_H = 34.0             # units the wall rises
WALL_T = 7.0              # half its thickness
wa._shifted("t_wstone", "t_wstone_hi", 1, 0.3)


def _wall_canvas(up):
    W, H = 32, 32 + up
    return Part(), (W, H), (16, H)


def _union(*forms):
    def f(x, y):
        return max(fn(x, y) for fn in forms)
    return f


def _blotch(x, y):
    """Soft patches that repeat every tile, so grime and moss meet across pieces."""
    k = 2 * math.pi / 32.0
    return math.sin(x * k * 2 + 0.7) + math.sin(y * k * 3 + x * k) + math.sin((x - y) * k + 2.1)


def _wall_boxes(mask, cx, cy):
    t = WALL_T
    boxes = [(cx - t, cy - t, cx + t, cy + t)]
    if mask & 1:
        boxes.append((cx - t, cy - 18, cx + t, cy - t))
    if mask & 4:
        boxes.append((cx - t, cy + t, cx + t, cy + 18))
    if mask & 2:
        boxes.append((cx + t, cy - t, cx + 18, cy + t))
    if mask & 8:
        boxes.append((cx - 18, cy - t, cx - t, cy + t))
    return boxes


def _face_trim(foot):
    """Courses of dressed stone, every other a joint staggered, grime and moss at the foot."""
    def t(x, y, h):
        up = foot - y                         # height above the ground
        if up < 7 + 2 * math.sin(x * 0.5) and _blotch(x, y) > -0.6:
            return "t_moss" if _blotch(x * 1.3, y) > 1.4 else "t_wstone_lo"
        r = int(up / 5.5)
        if up % 5.5 < 0.7:
            return "t_wstone_lo"
        if (x + (r % 2) * 8) % 16 < 0.7:
            return "t_wstone_lo"
        if _blotch(x, y * 0.7) > 2.2:
            return "t_wstone_lo"
        return None
    return t


def _top_trim(x, y, h):
    """The wall-walk: large flags, a joint every 8 units both ways, moss in the cracks here and there."""
    if (x % 8) < 0.6 or (y % 8) < 0.6:
        return "t_moss" if _blotch(x, y) > 1.9 else "t_wstone"
    return None


def _wall_body(p, mask, cx, cy, hole=None):
    """The faces of every box (one form), then the tops (one form), then the battlements."""
    H = WALL_H
    boxes = _wall_boxes(mask, cx, cy)
    faces = [block(x0, y1 - H, x1, y1 + 2, 0.7, 0.8) for (x0, y0, x1, y1) in boxes]
    face = _union(*faces)
    if hole:
        face = cut(face, hole)
    foot = cy + WALL_T
    p.add("wallface", "t_wstone", face, _face_trim(foot))
    tops = [block(x0, y0 - H, x1, y1 - H, 0.9, 0.6) for (x0, y0, x1, y1) in boxes]
    p.add("walltop", "t_wstone_hi", _union(*tops), _top_trim)
    # battlements: a low parapet and merlons along every outer edge of the walk
    t = WALL_T
    segs = []                                       # (axis, fixed, a, b): footprint lines
    for (sg, bit_out, bit_a, bit_b) in ((-1, 1, 8, 2), (1, 4, 8, 2)):      # north and south edges
        y = cy + sg * t
        if not mask & bit_out:
            segs.append(("h", y, cx - t, cx + t))
        for bit, (a, b) in ((8, (cx - 18, cx - t)), (2, (cx + t, cx + 18))):
            if mask & bit:
                segs.append(("h", y, a, b))
    for (sg, bit_out) in ((-1, 8), (1, 2)):                                   # west and east edges
        x = cx + sg * t
        if not mask & bit_out:
            segs.append(("v", x, cy - t, cy + t))
        for bit, (a, b) in ((1, (cy - 18, cy - t)), (4, (cy + t, cy + 18))):
            if mask & bit:
                segs.append(("v", x, a, b))
    for (ax, fixed, a, b) in segs:
        if ax == "h":
            yy = fixed - H + (-1.2 if fixed < cy else 1.2)
            p.add("parapet", "t_wstone", block(a, yy - 3.2, b, yy + 1.2, 0.8, 0.5),
                  lambda x, y, h: "t_wstone_lo" if y > yy - 0.2 else None)
            x = a - (a % 8) + 1.5
            while x < b:
                if x + 4.5 > a and x < b:
                    p.add("merlon", "t_wstone", block(max(a, x), yy - 6.5, min(b, x + 4.5), yy + 1.2, 1.0, 0.5),
                          lambda xx, y, h: "t_wstone_lo" if y > yy - 0.2 else None)
                x += 8
        else:
            xx_ = fixed + (-1.2 if fixed < cx else 1.2)
            p.add("parapet", "t_wstone", block(xx_ - 1.4, a - H - 2.0, xx_ + 1.4, b - H, 0.8, 0.5))
            y = a - (a % 8) + 1.5
            while y < b:
                if y + 4.0 > a:
                    p.add("merlon", "t_wstone", block(xx_ - 1.8, max(a, y) - H - 4.5, xx_ + 1.8, min(b, y + 4.0) - H, 1.0, 0.5))
                y += 8


def _seam_fix(im, mask, cx, cy):
    """Where an arm runs into the next piece north or south, the walk carries on: no outline across it."""
    px = im.load()
    k = wa.PROP_RES
    x0, x1 = int((cx - WALL_T - 3) * k), int((cx + WALL_T + 3) * k)
    if mask & 1:
        r = int(round((cy - 18 - WALL_H) * k))
        for y in range(max(0, r - 2), r + 3):
            for x in range(x0, x1):
                if 0 <= x < im.width and px[x, y][3]:
                    px[x, y] = px[x, r + 4]
    if mask & 4:
        r = int(round((cy + 16 - WALL_H) * k))
        for y in range(r - 3, r + 3):
            for x in range(x0, x1):
                if 0 <= x < im.width and px[x, y][3] and px[x, r - 5][3]:
                    px[x, y] = px[x, r - 5]
    return im


def town_wall(mask):
    """A curtain wall piece by its neighbours (any of town_wall, town_tower, town_gate)."""
    p, size, (bx, by) = _wall_canvas(int(WALL_H) + 10)
    cx, cy = bx, by - 16
    if mask == 0:
        mask = 2 | 8                                 # a lone piece runs east and west
    _wall_body(p, mask, cx, cy)
    return p, size, (bx, by), lambda im: _seam_fix(im, mask, cx, cy)


def town_tower(mask):
    """The wall's arms toward each neighbour, and a round tower over the joint."""
    up = int(WALL_H) + 26 + 30 + 20
    p, size, (bx, by) = _wall_canvas(up)
    cx, cy = bx, by - 16
    _wall_body(p, mask, cx, cy)
    r = 11.5
    yb = cy + r * 0.55 + 2
    yt = yb - WALL_H - 14
    wa.tower(p, cx, yb, yt, r, cone=20.0, window_y=yt + 12)
    p.add("towerfoot", "t_wstone_lo", ell(cx, yb - 1.0, r + 0.4, 2.6, 0.4))
    return p, size, (bx, by), lambda im: _seam_fix(im, mask, cx, cy)


def town_gate(look):
    """0: a gate in a wall running east and west (the way goes north and south through an arch).
    1: a gate in a wall running north and south (the way goes east and west under the walk)."""
    if look == 0:
        p, size, (bx, by) = _wall_canvas(int(WALL_H) + 14)
        cx, cy = bx, by - 16
        foot = cy + WALL_T
        aw, ah = 9.0, 25.0                           # half the arch's width, its height
        ay = foot - ah + aw

        def hole(x, y):
            if abs(x - cx) > aw or y < foot - ah:
                return -1
            if y < ay and ((x - cx) / aw) ** 2 + ((y - ay) / aw) ** 2 > 1:
                return -1
            return 1
        _wall_body(p, 2 | 8, cx, cy, hole)
        # the passage seen through the arch: dark, the far end's light on the floor, the portcullis up
        p.add("passage", "w_mortar", cut(block(cx - aw, foot - ah, cx + aw, foot + 2, 0.4, 0.4), lambda x, y: -hole(x, y)),
              lambda x, y, h: "t_wstone_lo" if y > foot - 5 else None)
        for k in range(-3, 4):
            gx = cx + k * 2.6
            p.add("portcullis", "iron", bar(gx, foot - ah + 1, gx, foot - ah + 8 - abs(k) * 0.6, 0.55, 1.0))
        p.add("pbar", "iron", bar(cx - aw + 1, foot - ah + 5, cx + aw - 1, foot - ah + 5, 0.55, 1.0))
        p.add("voussoir", "t_wstone_hi", cut(ell(cx, ay, aw + 2.6, aw + 2.6, 0.9), lambda x, y: 1 if y > ay or (((x - cx) / aw) ** 2 + ((y - ay) / aw) ** 2) < 1 else -1))
        p.add("keystone", "t_wstone_hi", block(cx - 1.8, ay - aw - 3.2, cx + 1.8, ay - aw + 1.0, 1.1, 0.5))
        for sg in (-1, 1):                           # lanterns either side of the arch
            wa.lantern(p, cx + sg * (aw + 6) + (4 if sg < 0 else 0), foot - ah + 4)
        for sg in (-1, 1):                           # the gate leaves, swung open against the passage walls
            p.add("leaf", "t_timber", block(cx + sg * aw - (2.2 if sg > 0 else 0), foot - ah + aw * 0.6, cx + sg * aw + (0 if sg > 0 else 2.2), foot, 0.7, 0.5),
                  lambda x, y, h: "iron" if abs(y - (foot - 6)) < 0.6 or abs(y - (foot - 15)) < 0.6 else None)
        return p, size, (bx, by)
    up = int(WALL_H) + 30
    p, size, (bx, by) = _wall_canvas(up)
    cx, cy = bx, by - 16
    _wall_body(p, 1 | 4, cx, cy)
    # the gatehouse roof over the walk, wider than the wall
    rt, rb = cy - WALL_T - WALL_H - 14, cy + WALL_T - WALL_H + 3
    ridge = rt + (rb - rt) * 0.42
    p.add("gfront", "t_wstone", block(cx - 12, rb - 3, cx + 12, rb + 7, 0.8, 0.8), _face_trim(rb + 7))
    p.add("gwin", "t_glass", block(cx - 1.4, rb + 0.5, cx + 1.4, rb + 5, 0.4, 0.5))
    p.add("groof", "t_slate", wa.gable_roof(cx - 14.5, cx + 14.5, rt, rb, ridge), wa.shingles("t_slate", "t_slate_lo", rt, 4.0, 6.0))
    p.add("gridge", "t_slate_lo", bar(cx - 14.5, ridge, cx + 14.5, ridge, 1.3, 1.3))
    p.add("geaves", "t_timber", bar(cx - 14.5, rb - 1, cx + 14.5, rb - 1, 1.2, 1.1))
    wa.flag(p, cx, ridge)
    # the passage's mouths and the open leaves either side of the wall, on the ground
    for sg in (-1, 1):
        x = cx + sg * (WALL_T + 1.5)
        p.add("mouth", "w_mortar", block(x - 1.5, cy - WALL_T - 4, x + 1.5, cy + WALL_T, 0.4, 0.5))
        p.add("leaf", "t_timber", block(x + sg * 1.5 - 1.2, cy - WALL_T - 6, x + sg * 1.5 + 1.2, cy - WALL_T + 2, 0.8, 0.5),
              lambda xx, y, h: "iron" if int(y) % 4 == 0 else None)
    return p, size, (bx, by), lambda im: _seam_fix(im, 1 | 4, cx, cy)


WALL_KINDS = ("town_wall", "town_tower", "town_gate")
WALL_JOIN = {"joins": True, "joins_with": list(WALL_KINDS), "shadow": None}


PROPS_EXTRA = {
    "training_dummy": lambda look=0: training_dummy(),
    "weapon_rack": lambda look=0: weapon_rack(),
    "timber_stack": lambda look=0: timber_stack(),
    "fountain": lambda look=0: fountain(look),
    "ship": lambda look=0: ship(),
    "torch_wall": lambda look=0: torch_wall(look),
    "torch_stand": lambda look=0: torch_stand(look),
    "brazier": lambda look=0: brazier(look),
    "pillar": lambda look=0: pillar(),
    "bones": lambda look=0: bones(),
    "web": lambda look=0: web(),
    "crystal": lambda look=0: crystal(look),
    "coffin": lambda look=0: coffin(),
    "urn": lambda look=0: urn(),
    "mine_cart": lambda look=0: mine_cart(),
    "rails": lambda look=0: rails(look),
    "fungi": lambda look=0: fungi(),
    "boulder": lambda look=0: boulder(look),
    "bush": lambda look=0: bush(look),
    "palm": lambda look=0: palm(look),
    "cactus": lambda look=0: cactus(look),
    "standing_stone": lambda look=0: standing_stone(look),
    "grate": lambda look=0: grate(),
    "nest": lambda look=0: nest(),
    "boardwalk": lambda look=0: boardwalk(look),
    "lily_pad": lambda look=0: lily_pad(look),
    "reeds": lambda look=0: reeds(),
    "drying_rack": lambda look=0: drying_rack(),
    "hut": lambda look=0: hut(),
    "wreckage": lambda look=0: wreckage(look),
    "lantern": lambda look=0: lantern(look),
    "serpent_pillar": lambda look=0: serpent_pillar(look),
    "nets": lambda look=0: nets(look),
    "town_wall": lambda look=0: town_wall(look),
    "town_tower": lambda look=0: town_tower(look),
    "town_gate": lambda look=0: town_gate(look),
}

# What else a kind's index entry needs (line B's writer reads it): "looks" pictures (default 1); for
# an animation, "frames" pictures played at "fps" (each frame is a look: <kind>_<frame>.png); "light"
# for what gives light: its radius in units and its colour (one colour, or one per look), which the
# view (line A) uses as it chooses; "joins" and "flat" as for line B's fence and crop bed; "shadow"
# None for no shadow.
PROPS_EXTRA_META = {
    "fountain": {"looks": 4, "frames": 4, "fps": 6},
    "torch_wall": {"looks": 1, "fire": [{"x": 0, "y": -41, "s": 1.4}], "light": {"radius": 64, "colour": "ffa040"}, "shadow": None},
    "torch_stand": {"looks": 1, "fire": [{"x": 0, "y": -49, "s": 1.4}], "light": {"radius": 64, "colour": "ffa040"}},
    "brazier": {"looks": 1, "fire": [{"x": -4, "y": -21, "s": 0.8}, {"x": 0, "y": -21, "s": 1.1}, {"x": 4, "y": -21, "s": 0.8}],
                "light": {"radius": 88, "colour": "ff8a30"}},
    "crystal": {"looks": 3, "light": {"radius": 40, "colour": ["5cacec", "8a5cc8", "62c4b0"]}},
    "rails": {"looks": 16, "joins": True, "flat": True, "shadow": None},
    "bones": {"flat": True, "shadow": None},
    "web": {"shadow": None},
    "boulder": {"looks": 4},
    "bush": {"looks": 3},
    "palm": {"looks": 2},
    "cactus": {"looks": 2},
    "standing_stone": {"looks": 2},
    "grate": {"flat": True, "shadow": None},
    "nest": {"flat": True, "shadow": None},
    "boardwalk": {"looks": 16, "joins": True, "flat": True, "shadow": None},
    "lily_pad": {"looks": 2, "flat": True, "shadow": None},
    "wreckage": {"looks": 2},
    "lantern": {"looks": 4, "frames": 4, "fps": 3, "light": {"radius": 72, "colour": "ffa850", "at": {"x": 10, "y": -41}}},
    "serpent_pillar": {"looks": 2},
    "nets": {"looks": 2, "flat": True, "shadow": None},
    "town_wall": dict(WALL_JOIN, looks=16),
    "town_tower": dict(WALL_JOIN, looks=16),
    "town_gate": dict(WALL_JOIN, looks=2, gate=["north-south", "east-west"]),
}

SETS = {
    "yard": ("training_dummy", "weapon_rack", "timber_stack", "fountain", "ship"),
    "dungeon": ("torch_wall", "torch_stand", "brazier", "pillar", "bones", "web", "crystal", "coffin", "urn",
                "mine_cart", "rails", "fungi"),
    "land": ("boulder", "bush", "palm", "cactus", "standing_stone"),
    "warrens": ("grate", "nest", "boardwalk", "lily_pad", "reeds", "drying_rack", "hut"),
    "shoals": ("wreckage", "lantern", "serpent_pillar", "nets"),
    "walls": WALL_KINDS,
}


def _pictures(kind):
    meta = PROPS_EXTRA_META.get(kind, {})
    out = []
    for v in range(meta.get("looks", 1)):
        im, base = wa.draw_prop(PROPS_EXTRA[kind](v), ss=2 if kind == "ship" else None)
        out.append((v, im, base))
    return out


def sheet(name):
    """docs/world-art/props-<name>.png: every picture of a set at the game's size, on grass (the
    ship on water)."""
    grass = [wa.at_res(wa.hd_grass, wa.HD, v) for v in range(4)]
    cells = []
    for kind in SETS[name]:
        for v, im, base in _pictures(kind):
            cw, ch = max(im.width + 16, 80), im.height + 12
            bg = Image.new("RGBA", (cw, ch))
            if kind == "ship":
                bg.alpha_composite(Image.new("RGBA", (cw, ch), (24, 52, 64, 255)))
            elif name == "warrens" and kind in ("lily_pad", "reeds", "boardwalk"):
                bg.alpha_composite(Image.new("RGBA", (cw, ch), (24, 46, 44, 255)))
            elif name in ("dungeon", "warrens", "shoals"):
                bg.alpha_composite(Image.new("RGBA", (cw, ch), (36, 34, 33, 255)))
            else:
                for ty in range(0, ch, 64):
                    for tx in range(0, cw, 64):
                        bg.paste(grass[(tx // 64 + ty // 64) % 4], (tx, ty))
            bg.alpha_composite(im, ((cw - im.width) // 2, ch - im.height - 6))
            cells.append(("%s %d" % (kind, v), bg))
    W_ = 1500
    x = y = 10
    rowh = 0
    placed = []
    for label, c in cells:
        if x + c.width > W_ - 10:
            x, y, rowh = 10, y + rowh + 26, 0
        placed.append((label, c, x, y))
        x += c.width + 12
        rowh = max(rowh, c.height)
    im = Image.new("RGB", (W_, y + rowh + 44), (12, 11, 13))
    d = ImageDraw.Draw(im)
    for label, c, x, y in placed:
        d.text((x, y + 16), label, fill=(210, 198, 170))
        im.paste(c.convert("RGB"), (x, y + 30))
    out = os.path.join(wa.OUT, "props-%s.png" % name)
    im.save(out)
    print("wrote", os.path.relpath(out, wa.ROOT), im.size)
    return out



def walls_sample(cache=None):
    """docs/world-art/town-walls-sample.png: a walled town's corner at the game's zoom: a ring of wall
    with towers at its corners and along it, a gate in its south side and one in its east side, a
    road through each, paving and houses inside, people at the south gate."""
    cache = {} if cache is None else cache
    z = 2
    cols, rows = 16, 12
    x0, y0, x1, y1 = 1, 2, 13, 9                  # the ring's tiles
    ring = {}
    for x in range(x0, x1 + 1):
        ring[(x, y0)] = "town_wall"
        ring[(x, y1)] = "town_wall"
    for y in range(y0, y1 + 1):
        ring[(x0, y)] = "town_wall"
        ring[(x1, y)] = "town_wall"
    for at in ((x0, y0), (x1, y0), (x0, y1), (x1, y1), (7, y0), (x0, 5), (4, y1), (10, y1)):
        ring[at] = "town_tower"
    ring[(7, y1)] = "town_gate"
    ring[(x1, 5)] = "town_gate"
    grass = [wa.at_res(wa.hd_grass, wa.HD, v) for v in range(4)]
    road = [wa.at_res(wa.hd_road, wa.HD, v) for v in range(4)]
    pave = [wa.at_res(wa.hd_paving, wa.HD, v) for v in range(4)]
    street = [wa.at_res(wa.hd_street, wa.HD, v) for v in range(4)]
    sc = Image.new("RGBA", (cols * 64, rows * 64))
    for y in range(rows):
        for x in range(cols):
            if x0 < x < x1 and y0 < y < y1:
                t = pave if (5 <= x <= 9 and 4 <= y <= 6) else (street if x == 7 or y == 5 else grass)
            elif x == 7 and y > y1 or y == 5 and x > x1:
                t = road
            elif (x, y) in ring and ring[(x, y)] == "town_gate":
                t = street
            else:
                t = grass
            sc.paste(t[wa.vary(x, y) % 4], (x * 64, y * 64))

    def piece(kind, look):
        if (kind, look) not in cache:
            cache[(kind, look)] = wa.draw_prop(PROPS_EXTRA[kind](look))
        return cache[(kind, look)]

    def mask_of(x, y):
        return (1 if (x, y - 1) in ring else 0) | (2 if (x + 1, y) in ring else 0) | \
               (4 if (x, y + 1) in ring else 0) | (8 if (x - 1, y) in ring else 0)
    things = []
    for (x, y), kind in ring.items():
        m = mask_of(x, y)
        look = (0 if m & 10 else 1) if kind == "town_gate" else m
        im, (bx, by) = piece(kind, look)
        things.append((y, 0, x, im, bx, by))
    for (kind, x, y) in (("house_s", 4, 4), ("house_m", 11, 4), ("well", 8, 6), ("house_s", 4, 7), ("lamp_post", 9, 7)):
        im = Image.open(os.path.join(wa.ROOT, "assets", "world", "props", "%s_0.png" % kind)).convert("RGBA")
        import json
        base = json.load(open(os.path.join(wa.ROOT, "assets", "world", "props", "index.json")))[kind]["base"]
        things.append((y, 0, x, im, base[0] * 2, base[1] * 2))
    cre = os.path.join(wa.ROOT, "assets", "world", "creatures")
    figs = [(wa.character(), 8, 11), (Image.open(os.path.join(cre, "porter", "l_0.png")), 15, 5)]
    for (im, x, y) in figs:
        things.append((y, 1, x, im.convert("RGBA"), None, None))
    for (y, fig, x, im, bx, by) in sorted(things, key=lambda q: (q[0], q[1])):
        if fig:
            wa._put_fig(sc, im, x, y)
        else:
            sc.alpha_composite(im, (int((x * 32 + 16) * z - bx), int((y + 1) * 32 * z - by)))
    sheet = Image.new("RGB", (sc.width + 20, sc.height + 60), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), "Town walls (DECISIONS 55): town_wall, town_tower and town_gate, one tile each, joined by neighbour mask "
                    "like the fence and the bridge. At the game's zoom.", fill=(232, 220, 190))
    d.text((10, 24), "A gate in the south wall (the way runs north and south through the arch) and one in the east wall "
                     "(the way runs east and west under the walk). The layout is a sketch.", fill=(210, 198, 170))
    sheet.paste(sc.convert("RGB"), (10, 46))
    out = os.path.join(wa.OUT, "town-walls-sample.png")
    sheet.save(out)
    print("wrote", os.path.relpath(out, wa.ROOT), sheet.size)
    return out


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "sheet":
        sheet(sys.argv[2])
    elif len(sys.argv) > 1 and sys.argv[1] == "walls-sample":
        walls_sample()
    else:
        print(__doc__)
