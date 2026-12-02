# Ground study: making figures stand out from the ground

Written 2026-12-01 by line B, for the owner. **Analysis only: no tile is
redrawn and nothing is committed.** The sample is
`docs/world-art/ground-study.png`, drawn by `python3 tools/world_art.py
ground-study`.

The owner asked for ground more like ImperiumAO's, with "more resolution",
so that characters and the things you can use (creatures, loot, ore, herbs,
doors, stairs, people) stand out from it.

---

## 1. What makes that kind of ground read well

ART.md 4.0 holds: the principles are taken from the notes in `docs/ART.md`
section 2 and from the owner's own description. I did not open, trace or
sample the reference's pictures.

1. **Ground is a surface, figures are objects.** The eye separates the two
   by three things at once. Change all three and figures stand out even
   when they are small or drab.
   - **Value:** the ground sits in a dark, narrow band of brightness, and
     figures use the full range.
   - **Saturation:** the ground is muted, and figures carry the colour
     (ART.md 2: "dark and earthy, with colour kept for what matters").
   - **Fineness:** the ground's texture is finer and softer than the
     figures' shapes.
2. **More pixels in the ground, not more contrast.** "More resolution" means
   finer texture: stones and grass drawn with more, smaller steps of light.
   The texture then reads as material, not as a field of separate little
   objects. The figures keep their bold, chunky pixels, so the difference in
   fineness itself tells them apart.
3. **Detail is placed, not sprinkled.** A flower, a stone or a crack sits
   where it means something, and only now and then. An even sprinkle repeats
   at the same spots and reads as a pattern.
4. **Strong edges belong to objects.** A dark outline and a bright highlight
   on every cobble make each stone compete with the people standing on it.
   On the ground, the outlines between stones should be soft steps, not the
   darkest tone.
5. **Things are anchored.** A soft shadow under every figure and object
   puts it on the ground. Without one, a figure floats over a busy texture
   and merges with it.
6. **Kinds of ground meet softly.** Edges where grass meets road or sand
   blend into each other. This is a quality matter more than a contrast
   one, and we have no such edges yet.
7. **One light.** Light comes from the upper left on everything, as now.
   Shadows fall a little to the lower right.

---

## 1b. What the reference's ground actually looks like (checked 2026-12-01)

The owner asked whether section 1 had been checked against the reference's
real tiles. It had not. So I looked at the in-game pictures on its current
site (imperiumao.com.ar):
- **Ullathorpe:** a town with grass, dirt paths and a cobbled square;
- **Nix:** a city with wide stone paving and lawns;
- **Arghal:** ash ground, dark roads, deep water and a sand shore;
- **Cristal:** a dark cave lit in pools;
- **Veriil:** a dungeon floor of large slabs;
- **a ship's deck** with four characters on it.

I only viewed them: nothing was saved, traced or sampled. The site shows
no snow, lava or open desert, so those three are judged from the same
rules and are not checked.

What every kind of ground there has in common:

1. **It is not chunky pixel art, as ART.md section 2 assumed for the world.**
   The ground of the new client is painted: smooth gradients, fine grain,
   about one texture pixel per screen pixel, and no visible dither pattern.
   Our 32-pixel tiles shown at 2x, with a 4 by 4 dither, are the opposite.
   This is the "more resolution" the owner means.
2. **The ground has very low local contrast.**
   - **Grass:** an even, fine green with no tufts that stand out.
   - **Cobbles** (Ullathorpe's square): small grey stones whose joints are
     only a shade darker than the stones, with no highlight on each stone.
   - **Paving** (Nix): large, pale, flat slabs.
   - **Ash** (Arghal): near-black with a fine speckle.
   - **Dungeon slabs** (Veriil): dark, with faint joints.
3. **Brightness varies by place, not within a tile.** Nix's paving is pale,
   Arghal's ash is near-black and Ullathorpe's grass is a mid green. Inside a
   town the ground is one calm value, and the contrast is spent on objects.
4. **Paths are soft.** Dirt paths and roads have irregular, blended edges
   where they meet grass, never a straight square edge. Sand meets water
   with a pale foam line. This is the edges step (F below), and it is a
   large part of the look.
5. **Detail is in objects, not in the ground.** Flower bushes, stalls,
   fences, gravestones, lamps, barrels and trees carry the contrast and the
   colour, and each casts a soft shadow to one side. The ground between them
   stays plain.
6. **Light shapes the places underground.** Cristal and Veriil are mostly
   darkness, with pools and corridors of coloured light. What matters sits
   in the light. This is our night and light step (ART.md R4), not a tile
   matter.
7. **Figures are small and read by value against a calm ground.** On the
   deck, the four characters are darker than the smooth, pale planks, and
   need no outline.

How this changes section 1: points 1 to 6 there hold, and the check makes
them stronger. It adds two things:
- the ground should be smooth (little or no dither), not only finer;
- soft edges between kinds of ground are part of the look, not a later
  extra.

## 2. What our B1 tiles do instead

Judged against line A's in-game screenshots of B3.1 and B3.3 (Valemoor,
Southwood, Kingsmeadow), and measured. The numbers are from a check of the
tile and frame pictures:
- **brightness:** the average, 0 to 255;
- **contrast:** how far pixels spread from that average;
- **busyness:** the average difference between neighbouring pixels;
- **saturation:** how strong the colour is, 0 to 1.

| Picture | Brightness | Contrast | Busyness | Saturation |
|---|---|---|---|---|
| floor (cobbles) | 52 | **30** | **16.5** | 0.15 |
| grass | 67 | 11 | 8.6 | 0.43 |
| road | 74 | 12 | 12.0 | 0.38 |
| sand | 124 | 16 | 10.5 | 0.36 |
| snow | **176** | 17 | 14.7 | 0.14 |
| porter (a drab townsman) | 77 | 54 | 22.3 | 0.45 |
| merchant (bright robe) | 109 | 61 | 26.4 | 0.65 |
| rat | **70** | 54 | 42.2 | 0.21 |

Where figures get lost:

- **The town square is the worst place.**
  - The cobbles are almost as busy as the people on them: 16.5 against
    22 to 27.
  - Every stone carries the darkest tone as its outline and a lit top, the
    same one-pixel build as a figure's outline.
  - A stone is about 8 pixels, half a head. Ground and figure work at the
    same scale, so the eye cannot separate them.
  - People in drab clothes (porters, citizens, children, the fisher)
    dissolve into the stones. Only the brightly dressed survive (merchant,
    banker, priest).
- **No shadows anywhere.** Figures look pasted on, which is worst on the
  cobbles.
- **The field is mostly fine**, because grass is calm (busyness 8.6). But:
  - The flowers sit on one tile variation in four, always at the same
    spots, so across a field they make a regular dotted pattern that reads
    as noise.
  - Small, drab creatures sharing the grass's brightness vanish. The rat
    (70 against grass 67) is nearly invisible under its own name label in
    Kingsmeadow.
- **Snow will hide pale creatures.** At 176 it is as bright as a polar bear,
  a snow warg or a frost wolf. Not seen in a screenshot yet, but certain from
  the values.
- **The road is a little busy** for a surface people walk on, because of its
  pebbles.

---

## 3. The options

| Option | What it does | Who | Cost |
|---|---|---|---|
| **A. Calmer ground** | Half the contrast, a step darker. Cobble outlines become soft steps, flowers and pebbles rarer and less regular. The same 32-pixel tiles, the same palette. | line B only | Small: one pass over the tile recipes, about 10 seconds to redraw. No change to the view. |
| **B. More detail per tile** | The ground drawn at 64 by 64 pixels for each 32-unit tile. The view already draws any tile picture into the 32-unit square, and at the game's 2x zoom a 64-pixel tile shows one picture pixel per screen pixel, as the old art did. Figures keep their 2x pixels. Done with A, or it gets busier, not calmer. | line B only, if nothing goes wrong | Medium: every tile recipe gets a size setting (about 150 lines); ore, herb and stairs keep their objects at the figures' size on the finer ground. The project already draws with sharp pixels (`default_texture_filter=0`, nearest). Four times the memory per tile, about 50 tiles, which is negligible. |
| **C. Shadows** | A soft dark oval under every figure, creature, loot pile, ore and herb, drawn on the ground before the figures. | line A (view) | Small: about 20 lines in the ground pass, one draw per thing in view. The ore and herb tiles could carry theirs in the picture (line B). |
| **D. Outlines on interactive things** | A dark rim one pixel wide round every figure and object. | either | Baked into the pictures (line B for creatures, the gear line for characters): about 10 minutes to redraw the creatures. Or a shader in the view (line A): a few lines, no redraw, and it can be limited to what is targeted or under the mouse. **Breaks a rule of the art line** (GEAR_ART 3.4: outlines in the piece's own darkest tone, never black), so the owner decides. |
| **E. Placed detail** | Eight variations instead of four, most of them plain. Flowers, stones and cracks come rarer and from a second hash, so there is no regular pattern. | line B only | Small. |
| **F. Edges between kinds** | Grass fading into road, sand and water edges. | line B for the art, line A for choosing by neighbours | Larger: about 13 pieces per pair of kinds, and a neighbour lookup in the view. A step of its own, later. |
| **G. Snow and sand a step darker** | So pale creatures keep their outline on them. | line B only | Part of A. |

**Only line B's tool and art:** A, B, E, G, the ore and herb shadows, and
outlines baked into creature frames.

**Needs line A's view code:** C (shadows), D as a shader (outlines or a
target highlight), and the neighbour lookup for F.

---

## 4. The sample

`docs/world-art/ground-study.png` shows one scene at the game's zoom: a
town square with the merchant, a character and a porter, a road, and a
field with a wolf, a rat, loot and an iron rock. It is drawn four ways, and
the figures and objects are identical in all four.

- **NOW:** the B1 tiles as they are, with no shadows.
- **A:** the same 32-pixel tiles, calmer and darker, with shadows under
  everything.
- **B:** the ground at 64 pixels per tile, calmer, with shadows.
- **C:** as B, plus a dark rim round every figure and object.

What the sample shows:
- **A alone** already lifts the porter off the cobbles and makes the rat
  findable.
- **B** gives the ground the finer, material look the owner asked for, and
  the figures look crisper against it, because the two are drawn at
  different fineness.
- **C** separates figures most, but makes everything heavier and breaks the
  outline rule.

---

## 5. Recommendation

**The owner chose B with shadows (2026-12-01).** The check of the reference
in section 1b adds three things to how B should be drawn:

1. **Smooth, not dithered.** The 64-pixel ground uses little or no dither:
   soft gradients and fine grain instead of the 4 by 4 checker. The figures
   keep their dithered, chunky look, so the difference helps them stand out.
2. **One calm value per place.**
   - Town paving: pale or mid, even.
   - Cobbles: joints only a shade darker than the stones, no highlight on
     each stone.
   - Grass: an even, fine green.
   - Ash and dungeon floors: dark.
   - Snow and sand: a step down from white, so pale creatures keep their
     shape.
3. **Soft edges between kinds of ground** (F) should follow soon after B,
   because square edges between grass and road will stand out more on
   smooth, fine ground than they do now.

The rest of the original recommendation follows.

**B with C's shadows:** the ground at 64 pixels per tile, calmed, with
shadows under every figure and object. This is what the owner asked for,
it costs line B one pass over the tile tool and line A a few lines for
shadows, and it keeps the art line's rules.

Leave the outlines for now. If something still gets lost, a highlight on
the targeted or hovered creature (a view shader, line A) helps more than a
rim on everything.

Placed detail (E) and darker snow and sand (G) go into the same tile pass.
Edges between kinds (F) are a later step of their own.

If the owner agrees, the tile pass would be:
1. the tool gets the size setting, and the calm and placed-detail rules;
2. all tiles are redrawn at 64 pixels;
3. a sheet and in-game screenshots are shown;
4. line A switches nothing, since the names stay the same.

Shadows are a separate small step for line A.
