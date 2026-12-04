# Art direction: the look to aim for

Written 2026-11-30 as a plan. Most of it has since been built through
`docs/GEAR_ART.md` (characters and gear) and line B of
`docs/PARALLEL.md` (world and creatures): see "Where it stands". This file
stands alone: section 1 is what we have, 2 what ImperiumAO looks like,
3 our direction, 4 the build orders, 5 the questions only the owner can
answer.

Owner (2026-11-30), asked how much art to plan for the new gear: "I want
to follow the same art design as ImperiumAO, check their current website
and older website to see what I mean."

**What "the same art design" means here.** We follow its *style*: how
its world, characters, gear and interface are drawn. We do **not** take
its images: no sprite, icon, logo, texture or screen of its is copied,
traced or recoloured, and none of its named designs (its armours, its
crests) is redrawn. Everything in the game stays ours
(`docs/PLAN.md` ground rule 1). If the owner wants to go further than
style, that is their call to make explicitly (question 1).

Read with `docs/PLAN.md` 2 (the taste: near-black surfaces, one warm
brass accent, serif headings, framed panels, darker and richer art),
5.9 (the interface) and 7.5 (the art pass), and `docs/ITEMS.md` 3.2
(plain, fine, signature and boss gear must look different).

## Where it stands (2026-12-03)

**Polish (`docs/POLISH.md`, after the port):** night is settled as moody
but readable (PO12, ART R4: about 40% darker with a blue tint); a plain
clothes set (PO13); the accepted art still on branches lands (PO14); the
interface trim from a sample sheet (PO15).

**Done** (the steps of 4.1, built by the plans that replaced them):
- R0, the sample: the gear sample sheet, `docs/GEAR_ART.md` G0
  (f1e486d0), and line B's world sample, B0 (124b60ac).
- R1, the pixel pipeline: done by new tools, not by `tools/make_art.py`.
  Characters and gear come from `tools/gear_art.py` (3f78ee93), the
  ground and creatures from `tools/world_art.py`; textures are shown with
  nearest-neighbour filtering.
- R2 and R3, worn gear by line: every worn item drawn, build list A to Z
  (ff1b901e to ce282efc); bag icons (GEAR A2, 4a8f63f8 to f4a3ed1e);
  the line as a frame round its slot (3e24dc9a); glows (a6a860d1,
  2096ab00).
- R4, the world, in part: every tile in the new style (124b60ac, then
  cc412db4), in the game (ac7ffd14); trees (7588c08c, d2d885b9); town
  props and buildings (4151754b, 8308eccb); animated props and their
  light (01295243); the loot pile (ef59a92b).
- R5, creatures and bosses: all creatures redrawn (8ebcb209), in the game
  (48828066); a glow behind every boss and its health bar (f7f72b17; the glow was removed,
  TWEAKS R1);
  the newer creatures as they came (a8d16727, df4114e3).
- R6, the interface, in part: the creation portrait, the minimap and the
  bestiary on the new art (226a3697).

**Next steps:**
1. The owner's yes on the waiting samples: mounts and the Shoal props
   (branch `gear-art-samples`, e2a74b98) and line B's bridge and ford
   pieces (branch `world-river`, aaf3cdc1). Then the mounts in the view
   (line A).
2. R4's night: the world darkened by the clock, light from torches,
   fires and spells. Not started. Waits on the owner planning it.
3. R6's rest: brass frames on bars and panels, gold headings, names over
   heads coloured by side. Not started as a step. Waits on a sample
   sheet and the owner's yes.
4. Packed sheets in place of loose files (`docs/GEAR_ART.md` G8). Not
   started.
5. Line B's clean-up (B3.5): remove the old `tile_*`, `canopy*` and
   creature `actor_*` pictures and their parts of `tools/make_art.py`.
   After the owner is happy with the new art in play.

**Open questions:**
1. Night: wanted now, and how dark? (R4.)
2. *(Settled: big bosses are only drawn big, DECISIONS 25; the interface
   in today's look and the world in the older, earthier one, DECISIONS 24.)*
3. *(Settled with 2.)*
4. The interface trim (R6): a sample sheet first, or is the interface
   good enough as it is?
5. *(Settled: the tool draws everything and any piece may be redrawn by
   hand later, DECISIONS 4; two bodies, tall and short, DECISIONS 26.)*
6. **Soft edges between kinds of ground** (grass to road, sand, water;
   `docs/world-art/GROUND-STUDY.md` option F): (a) edge and corner pieces,
   about 13 per pair of kinds (line B), with a neighbour lookup in the
   view (line A); (b) cheaper, a soft blended border drawn by the view
   alone; (c) keep hard square edges.
7. **Paving and planks** (`docs/MAPS.md` 8: town squares and streets;
   piers and quays) are not drawn: (a) line B draws them as 64-pixel
   tiles in today's ground style, once the rules have the tile ids; (b)
   reuse the cobbled floor and the boardwalk for now.
8. **Town walls** for Thornhold's ring (MAPS 8: `town_wall`, 16 joins,
   gate and tower pieces) are neither a prop nor drawn: (a) a prop with
   its 16 joins and gate and tower looks (line B draws, the Maps line
   adds the kind); (b) walls as a tile kind; (c) leave the city unwalled.
9. **The first town buildings** (small and middle houses, temple, bank,
   inn, smithy) lack the detail Thornhold's have (eaves, sills, dormers,
   steps, lanterns, ivy, front gables): (a) redraw them with the same
   recipe so all towns match (a sample sheet first); (b) keep them.


### Drawn for the Client line (DECISIONS 53 to 56, 2026-12-04)

The owner said yes to all four; the art is drawn and in `assets/`. Each
needs rules and map work before it shows in the game, which is the Client
line's (it wires them in); nothing below is in `sim/` or the maps yet.

**54, paving and planks** (`python3 tools/world_art.py town-ground`;
sample `docs/world-art/town-ground-sample.png`). Three new ground kinds,
64 by 64, four looks each, picked by the position hash like the rest:
- `assets/world/paving_0..3.png`: flagstones for town squares.
- `assets/world/street_0..3.png`: setts for streets.
- `assets/world/planks_0..3.png`: boards for quays and piers. The boards
  run east and west; a pier running north and south looks right as it is
  (boards across a walker going north), so no turned set is drawn.
*Wired 2026-12-04 (Client line): `Tiles.PAVING` 19, `STREET` 20, `PLANKS` 21 (map characters `p`, `q`, `k`), the view's tile table, Thornhold's four districts (squares paving, streets setts, piers planks with no boardwalk props), maps rebuilt. Harbour towns' quays elsewhere are not placed yet.* Needs (done): three walkable tile ids in `sim/tiles.gd` (PAVING, STREET, PLANKS;
sound and footsteps as FLOOR for paving and street, as the bridge for
planks), their rows in `view/main.gd`'s tile table (`["paving", 4]`,
`["street", 4]`, `["planks", 4]`), the minimap colours, and the maps
(Thornhold's squares and streets, MAPS 8; the harbour towns' quays) to
place them.

**53, soft edges** (`python3 tools/world_art.py ground-edges`; sample
`docs/world-art/ground-edges-sample.png`, hard edges left, soft right).
95 see-through overlays, 64 by 64, in `assets/world/edges/` with an
`index.json`. Kinds rank road < dirt < sand < grass < snow; a higher kind
spills a ragged lip onto a lower neighbour. For each tile the view draws
the tile, then for every higher kind round it:
- `<kind>_<mask>.png`, mask = the sides where that kind lies (N=1, E=2,
  S=4, W=8; 1 to 15);
- `<kind>_<ne|se|sw|nw>.png` for a diagonal neighbour of that kind when
  neither side beside that corner is.
Water instead gets `shore_*` the same way for any land beside it
(shallows and foam); lava, walls, floors and the new paving keep hard
edges. `edges_for()` in `tools/world_art.py` is the lookup written out as
the reference. Needs: only the view (`view/main.gd`'s ground pass, line
A's part of option F); no rules or map change. The overlays are static,
so water's two frames still show under them.

**55, town walls** (`python3 tools/world_art.py props-extra town_wall
town_tower town_gate`, drawn in `tools/world_props.py`; sample
`docs/world-art/town-walls-sample.png`, every piece in
`docs/world-art/props-walls.png`). Three props of one tile each in
`assets/world/props/` with their `index.json` entries, all `joins` and
`joins_with` each other, picked by neighbour mask (N=1, E=2, S=4, W=8) as
the fence and the bridge are:
- `town_wall_0..15`: the curtain wall, a walk and battlements on top,
  its arms toward each neighbour (a lone piece, mask 0, runs east-west).
- `town_tower_0..15`: the same arms under a round tower with a slate cone
  and a flag; for the ring's corners and every few tiles along a run.
- `town_gate_0`: a gate in a wall running east-west; the way goes north
  and south through its arch. `town_gate_1`: a gate in a wall running
  north-south; the way goes east and west under the walk (the passage is
  hidden under the wall, as walking through a gateway should look).
  The view picks look 0 when the gate has an east or west wall neighbour,
  else 1 (index key `gate`).
The pictures are one tile wide and end at the tile's foot, so arms meet
the next piece without a seam. *Wired 2026-12-04 (Client line): the three kinds are in `sim/props.gd`, `MapGen._build_city` rings the moor's city with wall pieces (a tower at each corner and every 6 tiles), `town_gate` stands on each of the four gate tiles, maps rebuilt; test `test_city_wall_on_the_moor`.* Needs (done): a `town_wall` kind in the props
rules (MAPS 8 table: 1 by 1, blocks all) with `town_tower` the same and
`town_gate` blocking nothing (or only its two wall sides), the view's
join lookup treating the three as one family (`joins_with`), and
Thornhold's moor ring (about 30 by 22 tiles, four gates) placed on the
map.

**56, the first town buildings** (`python3 tools/world_art.py
first-town`; sample `docs/world-art/first-town-sample.png`, each as it
was beside the new). `house_s`, `house_m`, `temple`, `bank`, `smithy` and
`inn` redrawn with Thornhold's recipe: the small house a front gable,
dormers on the rest, timber framing and braces, shutters and flower
boxes, lamps by the doors, steps, a round window and lancets on the
temple, columns, pediment, barred windows and a coin sign on the bank, an
awning, anvil, quench tub and hammer sign on the smithy, the mug sign and
a barrel on the inn. Same footprints, the same file names; only their
`index.json` entries changed (two pictures grew two units at the top, so
their base point moved with the picture). Needs: nothing in the rules or
maps; the robot's pixel shots of towns will differ and want new
references (Client line).

---

## 1. What we have

*As it was on 2026-11-30, before this plan.*

All art is drawn by a script (`tools/make_art.py`, about 1,500 lines):
about 2,600 character and creature frames, 290 weapon overlays, 126 item
icons, 41 tiles. See `docs/art-sheet.png` and `docs/screenshot.png`.

- **Smooth, rounded, bright.** Shapes are soft-edged with a thin
  outline, flat fills and one highlight: a clean cartoon.
- **Short, round figures**: the head is about a third of the height.
- **Clothes are a colour.** A class is a body in its colour. Only the
  weapon and shield are separate layers; a helmet or an armour does not
  change how the character looks.
- **Flat ground**: one texture per kind of tile, evenly lit.
- **Icons** are small clean drawings on a transparent ground.
- **The interface** is already close to the owner's taste: near-black
  panels, brass lines, a serif for names.

---

## 2. What ImperiumAO looks like

Looked at on 2026-11-30: its current site (imperiumao.com.ar), its site
of 2015 and 2016 and its wiki of 2013 (through the Internet Archive).

**The world and its people**

- **Pixel art, shown as pixels.** Everything is drawn small and shown
  with hard square pixels; nothing is smoothed. Its new site shows a
  character enlarged many times and every pixel is plain to see.
- **Dark and earthy, with colour kept for what matters.** Ground,
  walls and roofs are muted: moss, slate, mud, worn wood, cold stone.
  Strong colour is kept for gear, magic, banners and names.
- **Textured ground.** Cobbles, planks, patterned floors, grass with
  tufts and flowers; many small variations of each. Buildings have
  roofs, doors and shadows; trees and props stand over the ground.
- **Light.** Torches and magic glow against the dark; night scenes are
  truly dark.
- **Figures are taller and leaner** than ours, more like people than
  dolls, and small on the screen.
- **You see what someone wears.** The character is built in layers:
  body, head, helmet, armour, weapon, shield. Every armour and helmet
  has its own look on the body, so gear is read at a glance from across
  the screen. This is the heart of its appeal.
- **Ornate gear.** Its showcase knight: banded gold plate over crimson,
  a jewelled crown-helm, a shield with a heraldic beast, a blade shaded
  in steps of steel. Metal is drawn with bands of light and dark, trim
  in a second metal, cloth in a deep colour underneath.
- **Sets in colours.** The same armour shape appears in several
  colours (red, blue, gold, white, green, black) as different pieces,
  and each piece exists for tall and short bodies and for men and
  women.
- **Bosses are big**: several times a character's size, with a framed
  health bar. **No glow on any creature, bosses included** (owner,
  2026-12-03, TWEAKS R1: a glow must not hint at a drop); characters keep
  their worn gear's glow.
- **Names float over heads**, coloured by side (blue, red).

**Its item icons** (old wiki): a small square on black; the piece seen
from the front, an armour drawn as a torso; told apart by shape first
and colour second.

**Its interface**

- 2015: black stone, riveted iron frames, a gold blackletter title with
  a metal bevel, grey stone buttons, news on parchment inside a dark red
  patterned border. Heavy and medieval.
- Today: near-black fading to warm brown, thin brass borders, headings
  in gold capitals with a soft gradient, brass buttons, a fine rule with
  a small diamond in the middle. The same world, cleaner.

**Something its old wiki confirms for `docs/ITEMS.md`**: its armour
list gives a price for pieces a merchant sells, and for others says
"smithing" in place of a price: those are separate pieces, better than
the sold ones at their level, some of them named variants of a sold
armour. That is the owner's rule (sold and crafted are different things)
in the game he has in mind.

---

## 3. Our direction

### 3.1 Seven rules

1. **Pixels.** Art is drawn at its true small size on a grid and
   scaled up by whole numbers with no smoothing. No soft edges, no
   gradients: shading is done in a few flat steps.
2. **A dark world, bright gear.** Tiles and buildings use muted, earthy
   colours. Saturated colour is spent only on gear, spells, sides and
   danger.
3. **Fixed palettes.** Every material has a ramp of four or five steps
   from dark to light (iron, steel, bronze, brass, silver, gold,
   leather, cloth in each dye, bone, scale, frost, ash). A piece of
   art uses ramps, never loose colours. One list in the script.
4. **Leaner figures.** The head is about a quarter of the height.
5. **You wear what you wear.** The character is layered: body, head,
   armour, helmet, weapon, shield. Every armour and helmet family has a
   look on the body, and every line of gear a variant of it.
6. **One light.** Light falls from the upper left on everything;
   outlines are a dark step of the piece's own colour, not black.
7. **The interface keeps its taste** (near-black, one brass accent,
   serif headings, framed panels) and gains what the reference has:
   thin brass frames around bars and slots, a diamond ornament on
   rules, gold capitals for headings.

### 3.2 How the four lines of gear look

`docs/ITEMS.md` 3.2 asks that plain, fine, signature and boss gear be
told apart by eye. Per family, the same silhouette family, with:

| Line | Metal and cloth | Detail | On the icon |
|---|---|---|---|
| **Plain** (sold) | iron and steel greys, raw leather, undyed cloth | none: straight edges, plain rivets | the piece alone |
| **Fine** (crafted) | darker steel or bronze with **brass or silver trim**; dyed cloth | a second metal on edges and guards, engraving lines, a gem at tiers 4 and 5 | the same, with the trim |
| **Signature** (dropped) | **the creature's own matter**: bone, chitin, scale, hide with fur, frost, ash, web | an irregular silhouette: spikes, teeth, frayed edges | the piece with a hint of its origin |
| **Boss** | a colour no other gear has, with **one glowing accent** | a silhouette unlike anything sold or made | the piece with the glow |
| **Army** | the side's colours (exists) | the side's crest | as today |

Tier shows by richness within a line: more bands, more trim, a deeper
dye, as the level rises.

### 3.3 Sizes (to settle in step R0)

Today's art is drawn at one size by the script and the view scales it.
The proposal: tiles and icons on a 32 by 32 grid; characters on 32 wide
by 48 high; bosses 64 by 64 and up; everything shown at twice or three
times its size by whole-number scaling. R0 tries this on a sample
before anything else changes.

---

## 4. Build orders

### 4.0 Rules for whoever builds this

Read `docs/PLAN.md` sections 2, 3.3, 4 and 7.5, and section 6.0 of
`docs/AI.md`. In addition:

- **Ours only.** Draw from the rules in section 3. Do not open the
  reference's images while drawing, do not sample colours from them, do
  not reproduce a recognisable piece of theirs.
- **The script draws everything** (`tools/make_art.py`, then
  `godot --headless --path . --import`). No downloaded art, no outside
  tools, unless the owner says so (PLAN ground rule 8; question 2).
- **Logical names stay.** The game asks `view/art.gd` for art by name.
  Keep every name; change what is drawn.
- **Show before you spread.** Each step first makes a small sample
  sheet (a PNG in `docs/`), the owner says yes, and only then is the
  rest converted. Art is taste: do not convert two thousand frames on a
  guess.
- **The robot reads pixels** (`tools/playtest.gd`): after each step run
  it and fix the checks that looked for the old colours, saying which.
- Art changes no rules: the rule tests must pass untouched.

### 4.1 Order

| # | Step | What the owner sees | Needs |
|---|---|---|---|
| 1 | R0 A sample sheet | one page: a warrior in three armours, a sword in four lines, four tiles, two panels | - |
| 2 | R1 The pixel pipeline | the whole game in hard pixels and the new palette, shapes unchanged | R0 approved |
| 3 | R2 Worn gear | armour and helmets show on characters | R1 |
| 4 | R3 Gear icons and looks by line | plain, fine, signature and boss pieces told apart | R2; `docs/ITEMS.md` I4, I5 |
| 5 | R4 The world | textured ground, buildings, props, night | R1 |
| 6 | R5 Creatures and bosses | leaner, darker creatures; big bosses | R1 |
| 7 | R6 Interface trim | brass frames, ornaments, headings | R1 |

### R0. A sample sheet

> For characters and gear, the sample is `docs/GEAR_ART.md` step G0. This
> step still covers tiles and the interface trim.

One image, `docs/art-sample.png`, drawn by a small new script
(`tools/art_sample.py`) so nothing in the game changes yet:

- a warrior facing down at the proposed size, shown at three times:
  bare, in plain mail, in fine mail, in a signature armour;
- one sword as plain, fine, signature and boss, as icons and in hand;
- grass, cobbles, a wall and water, four variations of each, tiled;
- a slot, a health bar and a panel heading in the interface trim;
- the palette ramps, labelled.

The owner compares it with the look they have in mind and says what to
change. Repeat until yes. **Nothing after this step starts without it.**

### R1. The pixel pipeline

**Read first:** `tools/make_art.py` whole; `view/art.gd`; how the view
scales sprites (search `texture_filter`, `scale` in `view/main.gd`).

- A fixed palette at the top of the script: named ramps (3.1 rule 3).
  Replace every loose colour with a ramp step. `tone()` and `speckle()`
  pick neighbouring steps of a ramp in place of mixing colours.
- Draw at true size on an integer grid; remove anti-aliasing; outlines
  one pixel wide in the ramp's darkest step.
- The view shows textures with nearest-neighbour filtering and
  whole-number scale (the project setting for the default texture
  filter, and any per-node filter).
- Keep every shape as it is in this step: same figures, same tiles,
  only in pixels and the new colours. That makes the change easy to
  judge and to undo.
- Check: `docs/art-sheet.png` regenerated; the robot's full run.

### R2. Worn gear

> **Replaced (2026-12-01) by `docs/GEAR_ART.md`.** The owner's reference
> pictures showed each armour is one whole drawing of the body, not thin
> layers on a bare one. Build from that file (its steps G0 to G8); the
> text below is kept only as history.

**Read first:** how weapons and shields are overlaid today (`weapon()`
in the script; the drawing of an actor in `view/main.gd`), PLAN 7.5.

- A character is drawn as layers in this order: body (race, gender,
  skin), legs, armour, head and hair, helmet, shield, weapon. Each
  layer is its own image per direction and frame, named so the view can
  stack them (`armor_<look>_<dir>_<frame>`...).
- Each armour family (plate, mail, leather, robe) and helmet family
  (helm, cap, circlet) gets one `look`; an item names its look and its
  ramps (`"look": "mail", "ramp": "steel", "trim": "brass"`), so a new
  piece of gear is a new colouring, not a new drawing. This is how the
  reference gets many armours from few shapes.
- Leaner bodies (3.1 rule 4) come in here, with the layers.
- The class no longer decides the outfit: a new character wears its
  starting gear and looks like it.
- Adventurers, townsfolk and soldiers are drawn the same way from what
  they wear.
- The number of images grows (layers times directions times frames).
  Measure the import time and the memory before and after; say so.
- Check: a robot pass equips each armour family and reads that the
  character's pixels changed; a character with nothing on is drawn bare
  (in underclothes), not invisible.

### R3. Gear by line

> **Replaced (2026-12-01) by `docs/GEAR_ART.md`** sections 5 to 7.

With `docs/ITEMS.md` I4 (fine) and I5 (signature, boss):

- The script draws an icon and a worn look from the item's `family`,
  `line`, `ramp`, `trim` and an optional `motif` (bone, scale, frost,
  ash, web, fur...), by the table in 3.2. Adding a piece of gear is
  then a line of data with art for free; only a boss piece needs a
  drawing of its own.
- Before drawing each line, the one-line description per family that
  ITEMS I4 step 3 asks for, approved by the owner.
- Check (`test_item_lines` in ITEMS): no two items of different lines
  share an icon.

### R4. The world

- Four to six variations of each ground tile, chosen by position so a
  field does not repeat; edges where two kinds of ground meet.
- Buildings with roofs and doors, drawn as props over the ground;
  props: barrels, fences, signs, torches.
- Night: the view darkens the world by the clock (`World.hour` exists)
  and torches, fires and spells light a circle. A rule-free view
  effect; off in the robot's pixel checks unless a check is about it.
- Maps do not change; only how their tiles are drawn. If a prop needs
  a place on a map, that is `sim/world_spec.gd` and a map rebuild:
  propose it, do not slip it in.

### R5. Creatures and bosses

- Creatures redrawn in the palette, leaner and darker, each family
  with a silhouette of its own (PLAN 7.5).
- Bosses two to three times a character's size (no glow: TWEAKS R1), a
  framed health bar at the top of the view while one
  is fighting you.
- A boss's size is art only: it still stands on one tile unless the
  owner asks for big bodies in the rules (question 4).

### R6. Interface trim

- Brass frames one pixel wide around slots, bars and panels; a diamond
  ornament in the middle of rules; headings in gold capitals; the
  health, mana and stamina bars in framed troughs.
- Names over heads coloured by side (Concord, Ember Host, renegade,
  team).
- The layout does not move (PLAN ground rule 3).

---

## 5. Questions for the owner

All six are answered in `docs/DECISIONS.md` (23 how close: in ideas and
still original; 4 who draws; 24 old or new; 25 big bosses; 27 worn gear
first; 26 bodies). Open ones are kept in DECISIONS only.

---

## Sources

- [ImperiumAO](https://imperiumao.com.ar/), its current site, viewed
  2026-11-30: the home page's character showcase, world backdrop and
  feature panels (factions, bosses, trades, world).
- Its older site and wiki through the Internet Archive:
  [home, 2016](https://web.archive.org/web/20160202081755/http://www.imperiumao.com.ar/es/),
  [screenshots, 2016](https://web.archive.org/web/20161221182606/http://www.imperiumao.com.ar/es/screenshots.php),
  [wiki: armours, 2013](https://web.archive.org/web/20130927003146/http://wiki.imperiumao.com.ar/index.php?title=Armaduras).
- Looked at for style only. No image, colour value or named design was
  taken from them.
