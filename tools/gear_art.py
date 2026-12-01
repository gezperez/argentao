"""Draws the frames of one look and checks them (docs/GEAR_ART.md 8).

    python3 tools/gear_art.py list                     the looks that have a recipe
    python3 tools/gear_art.py items                    every worn item of the game and whether it is drawn
    python3 tools/gear_art.py render <slot> <look>     frames into assets/gear/, a sheet into docs/gear/
    python3 tools/gear_art.py check <slot> <look>      PASS or FAIL lines; exit 1 on a failure
    python3 tools/gear_art.py outfit <name> armor=<look> helmet=<look> ...   a sheet of several looks worn together
    python3 tools/gear_art.py auras                    the glow pictures into assets/gear/aura/ (GEAR_ART 6)
    python3 tools/gear_art.py icon <slot> <look>       the bag icon into assets/gear/icon/<slot>_<look>.png (GEAR_ART 7)
    python3 tools/gear_art.py icons [sheet.png]        the icon of every look that has frames, and a sheet of them to look at

Slots: armor, head, helmet, shield, weapon. A look's recipe is a function in
tools/gear_recipes.py. Every frame is 56 by 80 pixels and already in place on
that canvas, so the game only stacks the frames of what is worn (in the order
its facing needs) and never has to line anything up.

Frames: <body>_<dir>_<n>.png with body tall or short, dir d l r u, n 0 standing
and 1 to 4 walking: 40 files a look.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import gear_sample as g                      # noqa: E402
from gear_recipes import LOOKS, REFERENCE   # noqa: E402
from PIL import Image, ImageDraw             # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..")
BODIES = ("tall", "short")
DIRS = {"d": "down", "l": "left", "r": "right", "u": "up"}
STEPS = (None, 0, 1, 2, 3)
# Back to front, as the game stacks them (view/main.gd, _draw_gear): keep the two in step.
ORDER = {
    "d": ["armor", "head", "helmet", "shield", "weapon"],
    "u": ["weapon", "shield", "armor", "head", "helmet"],
    "r": ["shield", "armor", "head", "helmet", "weapon"],
    "l": ["weapon", "armor", "head", "helmet", "shield"],
}


def frame(slot, look, body, d, n):
    s = g.pose(body, DIRS[d], STEPS[n])
    im = g.render(LOOKS[slot][look](s), seed=1)
    return im.transpose(Image.FLIP_LEFT_RIGHT) if s["mirror"] else im


def frame_dir(slot, look):
    return os.path.join(ROOT, "assets", "gear", slot, look)


def frame_path(slot, look, body, d, n):
    return os.path.join(frame_dir(slot, look), "%s_%s_%d.png" % (body, d, n))


def worn(parts, body, d, n, cache):
    """The frames of `parts` ({slot: look}) stacked as the game stacks them."""
    out = Image.new("RGBA", (g.W, g.H), (0, 0, 0, 0))
    for slot in ORDER[d]:
        look = parts.get(slot)
        if look is None:
            continue
        key = (slot, look, body, d, n)
        if key not in cache:
            cache[key] = frame(slot, look, body, d, n)
        out.alpha_composite(cache[key])
    return out


def sheet(parts, title, out_path, cache):
    """Every frame of an outfit on one page: a row per body and direction."""
    z, cw, ch = 4, 64, 88
    rows = [(b, d) for b in BODIES for d in "dlru"]
    im = Image.new("RGB", (len(STEPS) * cw * z + 150, len(rows) * ch * z + 30), (14, 13, 15))
    draw = ImageDraw.Draw(im)
    draw.text((8, 8), title, fill=(232, 220, 190))
    for r, (body, d) in enumerate(rows):
        draw.text((8, 30 + r * ch * z + 12), "%s\nfacing %s" % (body, DIRS[d]), fill=(200, 190, 165))
        for c in range(len(STEPS)):
            bg = g.ground(cw, ch, "stone" if body == "tall" else "grass", 3).convert("RGBA")
            bg.alpha_composite(worn(parts, body, d, c, cache), ((cw - g.W) // 2, ch - g.H - 4))
            im.paste(bg.resize((cw * z, ch * z), Image.NEAREST), (150 + c * cw * z, 30 + r * ch * z))
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    im.save(out_path)
    return out_path


def render(slot, look):
    if look not in LOOKS.get(slot, {}):
        sys.exit("no recipe for %s %s: add it to LOOKS in tools/gear_recipes.py" % (slot, look))
    os.makedirs(frame_dir(slot, look), exist_ok=True)
    cache = {}
    for body in BODIES:
        for d in DIRS:
            for n in range(len(STEPS)):
                im = frame(slot, look, body, d, n)
                cache[(slot, look, body, d, n)] = im
                im.save(frame_path(slot, look, body, d, n))
    parts = dict(REFERENCE)
    parts[slot] = look
    out = sheet(parts, "%s: %s   (standing, then the four steps of the walk)" % (slot, look),
                os.path.join(ROOT, "docs", "gear", "%s_%s.png" % (slot, look)), cache)
    print("wrote 40 frames to assets/gear/%s/%s/" % (slot, look))
    print("wrote the sheet %s" % os.path.relpath(out, ROOT))


def palette():
    colours = set()
    for name in g.MAT:
        for c in g.MAT[name][0]:
            colours.add(tuple(c))
    return colours


def check(slot, look):
    """What can be told without eyes. The sheet still has to be looked at."""
    bad = []
    ok = lambda cond, text: bad.append(text) if not cond else None
    allowed = palette() | set(g.EYE_COLOURS.values())
    sizes = {}
    for body in BODIES:
        for d in DIRS:
            for n in range(len(STEPS)):
                path = frame_path(slot, look, body, d, n)
                name = os.path.basename(path)
                if not os.path.exists(path):
                    bad.append("%s is missing: run render first" % name)
                    continue
                im = Image.open(path).convert("RGBA")
                ok(im.size == (g.W, g.H), "%s is %s, not %d by %d" % (name, im.size, g.W, g.H))
                px = im.load()
                solid = 0
                edge = False
                strange = set()
                for y in range(im.size[1]):
                    for x in range(im.size[0]):
                        r, gr, b, a = px[x, y]
                        if a == 0:
                            continue
                        ok(a == 255, "%s has a half-clear pixel at %d,%d" % (name, x, y)) if a != 255 and len(bad) < 30 else None
                        solid += 1
                        if x in (0, im.size[0] - 1) or y in (0, im.size[1] - 1):
                            edge = True
                        if (r, gr, b) not in allowed:
                            strange.add((r, gr, b))
                ok(solid > 0, "%s is empty" % name)
                ok(not edge, "%s touches the edge of the frame: part of it is cut off" % name)
                ok(not strange, "%s uses colours outside the palette: %s" % (name, sorted(strange)[:3]))
                sizes[(body, d, n)] = solid
    # A look should be about as big standing as walking, and exist in every direction.
    for body in BODIES:
        for d in DIRS:
            stand = sizes.get((body, d, 0), 0)
            for n in range(1, len(STEPS)):
                walk = sizes.get((body, d, n), 0)
                ok(stand == 0 or abs(walk - stand) <= max(12, stand * 0.45),
                   "%s facing %s: step %d has %d pixels against %d standing (a part vanishes or balloons)" % (body, DIRS[d], n, walk, stand))
    if slot == "armor":
        for body in BODIES:
            im = Image.open(frame_path(slot, look, body, "d", 0)).convert("RGBA") if os.path.exists(frame_path(slot, look, body, "d", 0)) else None
            if im is not None:
                box = im.getbbox()
                ok(box is not None and 70 <= box[3] <= 76, "%s: the feet end at row %s, not on the ground line (70 to 76)" % (body, box[3] if box else None))
                ok(box is not None and abs((box[0] + box[2]) / 2 - g.W / 2) <= 4, "%s: the body is not centred" % body)
    for line in bad[:40]:
        print("FAIL  " + line)
    print("%s %s: %s" % (slot, look, "PASS" if not bad else "%d problems" % len(bad)))
    return not bad


# The glows (GEAR_ART 6): one picture per shape, white on clear, which the game
# tints with the item's colour and adds to the ground behind the figure. The
# figure's 56 by 80 frame sits in it at (AURA_AT), as in the sample sheets'
# cells; view/main.gd places, turns and drifts them with the same numbers.
AURA_SIZE = (72, 96)
AURA_AT = ((AURA_SIZE[0] - g.W) // 2, AURA_SIZE[1] - g.H - 4)
AURA_SHAPES = ("light", "burst", "bubble")


def aura(shape):
    s = g.pose("tall", "down", None)
    w = AURA_SIZE[0]
    lit = g.glow(shape, (255, 255, 255), s, w).convert("L")
    # glow() puts the frame's top `top` rows down its own picture; move it to AURA_AT.
    top = lit.size[1] - g.H - 4
    out = Image.new("RGBA", AURA_SIZE, (255, 255, 255, 0))
    alpha = Image.new("L", AURA_SIZE, 0)
    alpha.paste(lit, (0, AURA_AT[1] - top))
    out.putalpha(alpha)
    return out


def auras():
    folder = os.path.join(ROOT, "assets", "gear", "aura")
    os.makedirs(folder, exist_ok=True)
    for shape in AURA_SHAPES:
        im = aura(shape)
        im.save(os.path.join(folder, shape + ".png"))
        box = im.getchannel("A").getbbox()
        print("wrote assets/gear/aura/%s.png  %dx%d, lit %s" % (shape, im.size[0], im.size[1], box))
    s = g.pose("tall", "down", None)
    print("figure at %s; centres: light y %.1f, burst y %.1f, bubble y %.1f (tall body)" % (
        AURA_AT, AURA_AT[1] + s["head"] + 5, AURA_AT[1] + s["waist"] - 4, AURA_AT[1] + s["waist"] - 2))


# Bag icons (GEAR_ART 7): 32 by 32, the piece alone from the front, made from
# the look's own front-facing standing frame on the tall body, so the icon and
# the worn piece always agree. Never resampled: placed as is, or made smaller
# by a whole number, so its pixels stay the frame's pixels.
ICON = 32
ICON_SLOTS = ("armor", "helmet", "shield", "weapon")


def _fit(im):
    """`im` cut to its box and halved, thirded... until it fits the icon."""
    im = im.crop(im.getbbox())
    k = 1
    while im.size[0] > ICON * k or im.size[1] > ICON * k:
        k += 1
    if k > 1:
        im = im.resize((max(1, im.size[0] // k), max(1, im.size[1] // k)), Image.NEAREST)
    return im


def icon(slot, look):
    path = frame_path(slot, look, "tall", "d", 0)
    if not os.path.exists(path):
        sys.exit("%s %s has no frames: run render first" % (slot, look))
    im = Image.open(path).convert("RGBA")
    box = im.getbbox()
    if slot == "armor":
        # A torso: shoulders down as far as fits (the legs go first).
        im = im.crop((box[0], box[1], box[2], min(box[3], box[1] + ICON)))
    elif slot == "weapon" and box[2] - box[0] <= box[3] - box[1]:
        # (A pair, wider than tall, stays as held: turned, it falls apart.)
        # Onto a diagonal, its head or point up and to the right. In the frame
        # it hangs from the hand: the end farther from the hand is the head.
        hand = g.pose("tall", "down", None)["hand_y"]
        point_down = box[3] - hand > hand - box[1]
        turned = im.crop(box).rotate(135 if point_down else -45, Image.NEAREST, expand=True)
        im = turned if max(turned.crop(turned.getbbox()).size) <= ICON or max(box[2] - box[0], box[3] - box[1]) > ICON else im
    piece = _fit(im)
    out = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    out.alpha_composite(piece, ((ICON - piece.size[0]) // 2, (ICON - piece.size[1]) // 2))
    folder = os.path.join(ROOT, "assets", "gear", "icon")
    os.makedirs(folder, exist_ok=True)
    out.save(os.path.join(folder, "%s_%s.png" % (slot, look)))
    return out


def icons(sheet_path=None):
    made = []
    for slot in ICON_SLOTS:
        for look in LOOKS.get(slot, {}):
            if os.path.exists(frame_path(slot, look, "tall", "d", 0)):
                made.append(("%s %s" % (slot, look), icon(slot, look)))
    print("wrote %d icons to assets/gear/icon/" % len(made))
    if not sheet_path:
        return
    # A sheet to look at: each icon at 4 times on a slot's dark ground.
    z, cw, ch, per = 4, 32 * 4 + 16, 32 * 4 + 30, 8
    rows = (len(made) + per - 1) // per
    sheet = Image.new("RGB", (per * cw + 8, rows * ch + 8), (14, 13, 15))
    draw = ImageDraw.Draw(sheet)
    for i, (name, im) in enumerate(made):
        x, y = 8 + (i % per) * cw, 8 + (i // per) * ch
        draw.rectangle((x, y, x + 32 * z - 1, y + 32 * z - 1), fill=(36, 32, 30))
        sheet.paste(im.resize((32 * z, 32 * z), Image.NEAREST), (x, y), im.resize((32 * z, 32 * z), Image.NEAREST))
        draw.text((x, y + 32 * z + 4), name, fill=(200, 190, 165))
    sheet.save(sheet_path)
    print("wrote the sheet %s" % sheet_path)


def listing():
    for slot in LOOKS:
        for look in LOOKS[slot]:
            n = len([f for f in os.listdir(frame_dir(slot, look))]) if os.path.isdir(frame_dir(slot, look)) else 0
            print("%-8s %-16s %s" % (slot, look, "40 frames" if n >= 40 else ("%d frames (incomplete)" % n if n else "not drawn yet")))


def items():
    """Every worn item of sim/data.gd, with the look it names and whether that look is drawn."""
    import re
    text = open(os.path.join(ROOT, "sim", "data.gd"), encoding="utf-8").read()
    start = text.index("const ITEMS := {")
    block = text[start:text.index("\n}\n", start)]
    rows = []
    for m in re.finditer(r'^\t"([a-z0-9_]+)": \{(.*)$', block, re.M):
        item, rest = m.group(1), m.group(2)
        slot = re.search(r'"slot": "([a-z]+)"', rest)
        if not slot or slot.group(1) not in ("armor", "helmet", "shield", "weapon"):
            continue
        look = re.search(r'"gear": "([a-z0-9_]+)"', rest)
        name = re.search(r'"name": "([^"]+)"', rest)
        level = re.search(r'"level": (\d+)', rest)
        if look is None:
            state = "TO DO"
        elif look.group(1) not in LOOKS.get(slot.group(1), {}):
            state = "names %s, which has no recipe" % look.group(1)
        elif not os.path.exists(frame_path(slot.group(1), look.group(1), "tall", "d", 0)):
            state = "%s: recipe written, frames not rendered" % look.group(1)
        else:
            state = "done (%s)" % look.group(1)
        rows.append((slot.group(1), int(level.group(1)) if level else 1, item, name.group(1) if name else "?", state))
    rows.sort()
    todo = 0
    for slot, level, item, name, state in rows:
        todo += state == "TO DO"
        print("%-7s L%-3d %-24s %-26s %s" % (slot, level, item, name, state))
    print("%d worn items, %d still to do" % (len(rows), todo))


def outfit(name, pairs):
    parts = dict(REFERENCE)
    for pair in pairs:
        slot, look = pair.split("=")
        if look not in LOOKS.get(slot, {}):
            sys.exit("no recipe for %s %s" % (slot, look))
        parts[slot] = look
    out = sheet(parts, "outfit %s: %s" % (name, ", ".join("%s %s" % kv for kv in parts.items())),
                os.path.join(ROOT, "docs", "gear", "outfit_%s.png" % name), {})
    print("wrote the sheet %s" % os.path.relpath(out, ROOT))


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a or a[0] == "list":
        listing()
    elif a[0] == "items":
        items()
    elif a[0] == "render" and len(a) == 3:
        render(a[1], a[2])
    elif a[0] == "check" and len(a) == 3:
        sys.exit(0 if check(a[1], a[2]) else 1)
    elif a[0] == "auras":
        auras()
    elif a[0] == "icon" and len(a) == 3:
        icon(a[1], a[2])
        print("wrote assets/gear/icon/%s_%s.png" % (a[1], a[2]))
    elif a[0] == "icons" and len(a) <= 2:
        icons(a[1] if len(a) == 2 else None)
    elif a[0] == "outfit" and len(a) >= 3:
        outfit(a[1], a[2:])
    else:
        sys.exit(__doc__)
