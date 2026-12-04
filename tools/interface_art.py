"""The interface art of PO15 variant B (docs/POLISH.md): nine-patch textures and icons for the game's real interface,
drawn in code with the functions of tools/po15_sample.py (the sample sheet the owner chose from). Writes
assets/ui/*.png and the two spell icons:  python3 tools/interface_art.py
  ui/panel.png      nine-patch (margin 16): bevelled brass frame with corner plates on a wood-plank ground
  ui/slot.png       nine-patch (margin 4): a slot sunk into the panel
  ui/slot_line.png  the same with a white ring, tinted by the game with an item line's colour
  ui/slot_hot.png   nine-patch (margin 6): a quick slot in a brass rim
  ui/slot_lit.png   the same with a warm glow (a margin of 8 round it, drawn outside the slot)
  ui/rule.png, ui/rule_small.png   the jewelled rule under titles
  spell_release.png, spell_break_free.png   64 px, shaded and outlined"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import po15_sample as P
from PIL import Image, ImageDraw

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ui = os.path.join(root, "assets", "ui")
os.makedirs(ui, exist_ok=True)


def save(im, name):
    im.save(os.path.join(ui, name))


# The panel: wood ground inside a bevelled frame (t 7, a gap of 1, corner plates 16 wide).
ground = P.wood(80, 80, 11)
panel = P.framed(ground, True, t=7, gap=1, n=16)
save(panel.convert("RGBA"), "panel.png")

# Slots.
def slot(size, ring=False):
    im = Image.new("RGB", (size, size), (11, 9, 8))
    P.inset_slot(im, (0, 0, size - 1, size - 1), True)
    if ring:
        ImageDraw.Draw(im).rectangle((1, 1, size - 2, size - 2), outline=(255, 255, 255))
    return im.convert("RGBA")

save(slot(24), "slot.png")
save(slot(24, True), "slot_line.png")


def hot(lit):
    n, rim = 40, 4
    glow = 8 if lit else 0
    size = n + glow * 2
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    if lit:
        back = Image.new("RGB", (size, size), (0, 0, 0))
        P.glow(back, (glow - 2, glow - 2, glow + n + 1, glow + n + 1), (255, 190, 70), 6, 1.0)
        P.glow(back, (glow, glow, glow + n - 1, glow + n - 1), (255, 226, 140), 2, 0.7)
        # the glow as an additive-looking warm halo: alpha from its brightness
        a = back.convert("L").point(lambda v: min(255, v * 2))
        halo = Image.new("RGBA", (size, size), (255, 200, 90, 255))
        halo.putalpha(a)
        im.alpha_composite(halo)
    floor = Image.new("RGB", (n, n), (11, 9, 8))
    P.inset_slot(floor, (0, 0, n - 1, n - 1), True)
    im.paste(floor.convert("RGBA"), (glow, glow))
    im.alpha_composite(P.bevel_frame((n, n), rim + 1), (glow, glow))
    for (cx, cy) in ((glow + 2, glow + 2), (glow + n - 3, glow + 2), (glow + 2, glow + n - 3), (glow + n - 3, glow + n - 3)):
        P.rivet(im, cx, cy, 1)
    return im

save(hot(False), "slot_hot.png")
save(hot(True), "slot_lit.png")


# The rule under titles: the large one (200 wide) and a small one for the side panel's name.
def rule(width, half, j):
    im = Image.new("RGBA", (width, 13), (0, 0, 0, 0))
    P.ornament(im, width // 2, 6, half, True)
    return im

save(rule(220, 90, 5), "rule.png")
small = Image.new("RGBA", (220, 9), (0, 0, 0, 0))
P.ornament(small, 110, 4, 80, False)
save(small, "rule_small.png")

# The two action icons.
P.icon("release").save(os.path.join(root, "assets", "spell_release.png"))
P.icon("break").save(os.path.join(root, "assets", "spell_break_free.png"))
print("wrote assets/ui and the two spell icons")
