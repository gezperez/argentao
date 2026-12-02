# Maps: what we lack and what to build

Written 2026-12-02, a study and plan only: nothing is built. Read with
`docs/WORLD.md` (the world's layout) and `docs/world-art/` (the art).
The ImperiumAO notes below are taken from its manual
(manual.imperiumao.com.ar), its site's pictures (viewed, never copied) and
old copies of its site on web.archive.org. As always, we take the kinds of
places, never their names, layouts or art (ART.md 4.0).

## 1. In short

**We already have about as many places as ImperiumAO has.** It has 12
cities and about 17 dungeons, plus catacombs under its three capitals. We
have 11 towns and 4 training camps, and 17 dungeons with 38 floors, in 83
maps.

**What we lack is what is in them.** Our towns are walled empty
rectangles of floor, about 22 by 14, with the townsfolk standing on it. Our
dungeons are rooms and corridors of plain wall and floor. Our maps have 19
kinds of tile and nothing else: no buildings, no props.

## 2. ImperiumAO compared with ours

| | ImperiumAO | Ours |
|---|---|---|
| Towns | 12. Each has a temple, a bank, an auction, mail, crafters, and a square. Capitals are large; the old Imperial capital spans four maps (slums, centre, palace, port). | 11 towns, each the same walled box with its folk inside. |
| Town look | Houses drawn as large pictures with roofs, chimneys and doors. Paved squares with a giant tree. Market stalls with awnings, fences, lamp posts, barrels, flower bushes, planters, crop beds, a scarecrow, a washing line, a well, a monolith, and a graveyard with a chapel. | Floor tiles and wall tiles. |
| Ports | 10 port towns with docks, piers, moored boats and a lighthouse. | 4 harbour towns; a dock is an exit on the town's edge, not drawn. |
| Desert towns | 2, both ports. | None: the Ashen Dunes and the Dune Sea have no town. |
| Island towns | One at level 30, mid-game. | One, Gallowsport, at 44-50 (endgame). |
| Dungeons | Themed: a swamp with two entrances, a pirate sea cave, a magical prison with mines in its basement, an ice cave, a volcano, a gorgon archipelago, a drow refuge, a desert pyramid and temple, and a jungle ruin. | Themed by name, all drawn alike: cellars, hollows, a crypt, catacombs, ice caves, a volcano, mines, a tomb, a vault, roots, a pirate hold. |
| Dungeon look | Torches lighting pools of the dark, chasms, pillars, statues, ferns, crystals, ghost lights. | Plain wall and floor. |
| Under towns | Catacombs or sewers under each capital. | Cellars on the training grounds, none under a town. |
| Special places | An arena, a jail, clan forts and a castle, ruins, a dead forest, a frozen forest, waterfalls, lakes, a town cemetery map, an orc fort, an abandoned fort, mills. | The Isle (as their island). The Marches have soldiers but no forts. |
| Water and land | Rivers, streams, waterfalls, lakes, reefs, cliffs and bridges. | Water in round patches; no rivers, bridges or cliffs. |
| Map size | Not documented. The old maps were probably 100 by 100. | 96 by 96. |

## 3. The plan

### 3.1 Props: things standing on the map (needed by everything else)

- A map gains a list of **props**: `{"kind", "pos"}`, each prop standing on
  a tile. A prop kind says whether it **blocks** walking, sight, both or
  neither, and how many tiles it blocks (a house blocks its whole base).
- The view draws props like the new trees: a picture standing on its tile,
  sorted row by row with the figures, with a soft shadow to the lower
  right. A small index per prop (picture size, base point, blocked tiles),
  written by line B's tool, tells the view where each one stands.
- Trees become the first props (section 4).

### 3.2 Towns rebuilt

- **Every town gets a layout:** a gate on each road, paved streets, a
  square with the **landmark tree**, and one building per service
  (temple, bank, smithy with an anvil outside, an inn with the cook, a
  tailor, a carpenter, an alchemist, a stable). Houses, gardens and stalls
  fill the rest. A **graveyard** just outside the walls.
- **Harbour towns** get a drawn dock: a pier, moored boats, crates and a
  lighthouse in the larger ones.
- **Each climate has its own look:** timber in the meadows, grey stone on
  the moors, log and steep roofs in the snow, mud brick in the desert,
  black stone in the volcanic lands, stilts and boardwalks in the marsh.
- **Sizes:** the two sides' capitals (Thornhold, Cinderfall) about 44 by 34 tiles, other
  towns about 32 by 24, camps about 16 by 12.
- **Where the folk stand:** at their building's door or stall. Whether you
  can walk into buildings is question 2.

### 3.3 The land between towns

- **Rivers** crossing areas, with **bridges** where roads cross and
  **fords** (shallow water you can walk) elsewhere.
- **Cliffs** (rock faces that block) in the hills and mountains, with ramps.
- **Lakes** with reeds, **waterfalls** where a river meets a cliff.
- **Landmarks** by climate: farms and a mill near meadow towns, standing
  stones and ruins on the moors, a dead wood on Ashfall Moor, a frozen wood
  in Hoarfell, an oasis in the desert, an abandoned watchtower in each
  region.
- **Fewer, larger trees** (the tree study): a tree every 2 or 3 tiles in
  woods, with dense stands left as walls.

### 3.4 Dungeons dressed by theme

- **Light:** torches and braziers lighting pools in the dark, as in the
  reference.
- **Chasms:** a new tile that blocks walking but not sight.
- **Theme props:** webs and egg sacs (hollows), bones, coffins and urns
  (crypt, catacombs, tomb), ice crystals and frozen pillars (Rime
  Caverns), lava cracks and obsidian (Ember Deep, Obsidian Vault), rails,
  carts and timber props (mines), roots and fungi (Rootdeep), wrecked hulls,
  nets and chests (Drowned Hold).
- **Rooms with a purpose:** a boss hall, a guard room, a shrine. Not just
  rooms and corridors.

### 3.5 New places (names are placeholders)

| Place | Where | Levels | What | Taken from IAO's |
|---|---|---|---|---|
| Thornhold Undercroft | under Thornhold, entered inside the town | 15-22, 2 floors | sewers and old vaults under the Concord capital | catacombs under the capitals |
| The Bog Warrens | Mirefen, two entrances | 20-28, 2 floors | a drowned swamp maze | the swamp dungeon with two entrances |
| The Wreckers' Cave | Wreckers' Strand | 20-30, 2 floors | a sea cave of wreckers and their loot | the pirate sea cave |
| The Sealed Gaol | Greyrock Pass | 26-34, 3 floors, mines in the lowest | a prison for mages, broken open | the magical prison with mines below |
| Sunwell | the Dune Sea | 34-40 | a free oasis town, the desert's only one | the desert towns |
| The Middle Isles | a new island group in the Strait | 24-32 | a fishing port (free) and a serpent-folk ruin dungeon, 28-36 | the mid-game island town and archipelago |
| Two border forts | the Marches | 28-34 | a Concord fort and an Ember Host fort facing each other; armies muster there (FACTIONS, phase G) | the clan forts and castle |

## 4. Trees (the study)

ImperiumAO's trees are about **twice a figure's height**: round trees about
3 by 3.7 tiles, pines about 1.9 by 3.7, and a landmark tree about 8 by 9 in
the town square. Ours are 1.1 figures tall. The crown is built of many leaf
clumps, each lit from the upper left, darker toward the lower right, with
deep gaps; the trunk is slim; the shadow falls to the lower right. No snowy
tree of theirs was found in their new art.

Proposed (in tiles; each tree still blocks only the tile its trunk stands
on):

| Kind | Size | Looks |
|---|---|---|
| Broadleaf | 3 x 3.5 | 3 |
| Pine | 1.6 x 3.4 | 2 |
| Snowy pine | 1.6 x 3.4 | 2 |
| Bare tree with snow on its boughs | 3 x 3.5 | 2 |
| Dead tree (ash lands, marsh) | 2.2 x 3.2 | 1 |
| Young tree (today's tree, kept) | 1.3 x 1.8 | 2 |
| Landmark, one per town square | 7 x 8 | 1 |

Snow lies on the upper face of each tier or bough, white on the lit side,
pale blue on its lower edge, with the dark green showing beneath. The full
study, with line B's notes, is in the shared notes folder
(`trees-study.md`); the sizes are pictured in `tree-sizes.png` there.

## 5. New tile kinds and props (for line B)

**Tiles:** paving (town squares and streets), wooden planks (docks,
bridges, boardwalks), shallow water (fords, walkable), cliff (blocks),
chasm (blocks walking, not sight), mud (marsh), ice, a cave floor for each
dungeon theme, and the soft edges between kinds already planned
(GROUND-STUDY F).

**Props:**

- **Buildings,** in six climate looks: a small, medium and large house, a
  temple, a bank, a smithy, an inn, a stable, a tower, a chapel with a bell,
  and a palace for each capital.
- **Walls:** town wall pieces, gates and towers, and the forts' walls.
- **Square:** the landmark tree, a well, a fountain, a statue, a monolith,
  lamp posts, a notice board, and market stalls with awnings in three
  colours.
- **Yards:** fences, hedges, barrels, crates, sacks, a cart, an anvil, a
  forge, flower bushes, planters, crop beds, a scarecrow, a washing line,
  and a haystack.
- **Graveyard:** headstones, crosses and a crypt door.
- **Water:** a pier, a moored boat, a bridge, reeds, lily pads, rocks in
  the sea, and a waterfall.
- **Land:** all the trees above, boulders, bushes, palm trees, cacti,
  standing stones, and ruined walls.
- **Dungeons:** wall torches, standing torches, braziers, pillars (whole
  and broken), statues, bones, webs, crystals, rails and a mine cart,
  coffins, urns, roots, fungi, and wreckage.

## 6. Order

Each step is shown to the owner as a sample before the whole set is made.

1. **Trees** (line B's art, line A's view). No map change.
2. **Props on maps:** the data (Speed line: `sim/`, after its S7), the
   view's drawing and sorting (line A), and a first set of town props (line
   B).
3. **One model town: Thornhold,** with its square, landmark tree, services
   in buildings, stalls and graveyard. Its look is settled with the owner.
4. **The other towns,** climate by climate, then the camps.
5. **The land:** rivers, bridges, fords, cliffs, lakes, landmarks; trees
   spread out (the map generator).
6. **Dungeons dressed:** light, chasms, and theme props, one dungeon of
   each theme first.
7. **New places,** in the table's order (3.5), each with its creatures.

Who does what: maps and their rules are in `sim/` (the Speed line today),
drawing is `view/main.gd` (line A), and art is `tools/world_art.py` (line
B).

## 7. Questions for the owner

1. **Trees:** yes to the sizes in section 4? When your character stands
   behind a crown, should it turn half see-through? Should the landmark
   tree block 2 by 1 tiles (matching its thick trunk), or keep one tile
   with a slimmer trunk?
2. **Buildings:** solid pictures, with each service's person at the door
   (simpler), or enterable, with the roof hidden while you are inside (as
   in the reference, much more work)?
3. **Town layouts:** drawn by hand, one per town (each different, slower),
   or built from a template per climate (faster, more alike)? Proposed: by
   hand for the capitals, from templates for the rest.
4. **Capitals:** one larger map each (proposed), or spread over several
   maps as the reference's capital is?
5. **New places:** which of section 3.5 do you want, and in what order?
6. **An arena and a jail:** wanted? The reference has both; we have
   neither.
7. **Names** in section 3.5 are placeholders. Keep or rename?
