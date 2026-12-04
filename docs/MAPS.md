# Maps: what we lack and what to build

Written 2026-12-02 as a study and plan; much of it is built since. **Where
it stands, the next steps and the open questions: section 14.** Read with
`docs/WORLD.md` (the world's layout) and `docs/world-art/` (the art).
The ImperiumAO notes below are taken from its manual
(manual.imperiumao.com.ar), its site's pictures (viewed, never copied) and
old copies of its site on web.archive.org. As always, we take the kinds of
places, never their names, layouts or art (ART.md 4.0).

**Owner's decisions, 2026-12-02:**

- **Trees:** the broadleaf and pine sizes are approved. A tree's picture
  spreads over several tiles, but the tree takes only the one tile its
  trunk stands on. That holds for every tree, the landmark included.
- **Service people stand at their building's door.** Buildings are not
  entered.
- **Town layouts:** by hand for the two capitals, from a template per
  climate for the other towns.
- **Capitals span several maps** (3.6).
- **New places:** all of them, in the order chosen here (3.5, 6).
- **An arena** goes into the plan for later, not now (3.7).
- **Names** of new places are chosen by this plan.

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

- **How layouts are made (owner):** the two capitals are laid out by hand,
  district by district (3.6). Every other town is built from its
  climate's template, with its own services and size.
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
- **Sizes:** other towns about 32 by 24 tiles inside their walls, camps
  about 16 by 12. The capitals are whole maps (3.6).
- **Where the folk stand (owner):** at their building's door, or behind
  their stall. Buildings are solid pictures; nobody walks inside.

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
- **Keep three fields stocked (Speed line, 2026-12-02):** the outline tests
  hunt in the real fields of Southfields, Greywood and the Frozen Shore.
  When reworking the land, keep those three areas' creatures as they are,
  or tell the Speed line first.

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

### 3.5 New places, in order

All seven, from the lowest levels up (owner: all of them; the order and the
names are this plan's). The stretch from 20 to 34, where most characters
spend longest, is filled first. The forts come last because they serve the
armies (FACTIONS, phase G).

| # | Place | Where | Levels | What | Taken from IAO's |
|---|---|---|---|---|---|
| 1 | **the Undercroft** | under Thornhold, entered in its Low Town (3.6) | 15-22, 2 floors | sewers and old vaults under the Concord capital | catacombs under the capitals |
| 2 | **the Bog Warrens** | Mirefen, two entrances | 20-28, 2 floors | a drowned swamp maze of bog creatures | the swamp dungeon with two entrances |
| 3 | **the Wreckers' Cave** | Wreckers' Strand | 20-30, 2 floors | a sea cave of wreckers and their loot | the pirate sea cave |
| 4 | **the Shoal Isles**, with the free fishing port **Gullhaven** and the dungeon **the Coiled Temple** | a new island group in the Strait, by ship from Saltmere and Thornhold | isles 24-32, temple 28-36 (2 floors) | the mid-game islands, a port, and a sunken temple of serpent-folk | the mid-game island town and archipelago |
| 5 | **the Sealed Gaol** | Greyrock Pass | 26-34, 3 floors, mines in the lowest | a prison for mages, broken open | the magical prison with mines below |
| 6 | **Sunwell** | the Dune Sea | 34-40 | a free oasis town, the desert's only one | the desert towns |
| 7 | **Dawnwatch** and **Cinderkeep** | the Marches, facing each other | 28-34 | the Concord fort and the Ember Host fort, where the armies muster | the clan forts and castle |

### 3.6 The capitals span several maps (owner)

The capital's area keeps its outer wall and gates. Its gates lead into the
city's own districts, maps of about 64 by 48 joined edge to edge, as the
training grounds are joined today. Each is laid out by hand.

| Capital | Districts | What stands in each |
|---|---|---|
| **Thornhold** (Concord), 4 districts | **the High Square** | the square with the landmark tree, the temple, the bank, the merchant, the notice board, the Dawn Shrine |
| | **the Low Town** | houses, the inn (cook), the tailor, the carpenter, the alchemist, the way down to the Undercroft |
| | **the Keep** | the marshal, the Dawn Guard's barracks, the pardoner, the healer |
| | **the Harbour** | the harbour master, piers and moored ships, a lighthouse, warehouses |
| **Cinderfall** (Ember Host), 3 districts | **the Ash Market** | the square with its landmark (a dead giant tree of black wood), the bank, the merchant, stalls, the alchemist |
| | **the Forge Ward** | forges and lava channels, the tailor, the carpenter, the stable, the magician |
| | **the Warlord's Hall** | the warlord, the Host guards, the Ember confessor, the healer |

The district maps, how gates lead into them, and their safe zones are map
and rule work in `sim/` (the Speed line's files).

### 3.7 Later: an arena (owner: in the plan, not now)

**the Proving Ring**, in Thornhold's Low Town: a walled ring where you
fight adventurers (PEOPLE.md) and creatures in matches, one against one
and in teams, with a banker and stands. It needs rules of its own
(matches, wagers, what is lost on a defeat) and is designed when the
owner asks for it.

## 4. Trees (the study)

ImperiumAO's trees are about **twice a figure's height**: round trees about
3 by 3.7 tiles, pines about 1.9 by 3.7, and a landmark tree about 8 by 9 in
the town square. Ours are 1.1 figures tall. The crown is built of many leaf
clumps, each lit from the upper left, darker toward the lower right, with
deep gaps; the trunk is slim; the shadow falls to the lower right. No snowy
tree of theirs was found in their new art.

In tiles. **The broadleaf and pine sizes are approved (owner).** The
others follow them and are judged on line B's first sample. A picture
spreads over several tiles, but **every tree takes only the one tile its
trunk stands on**, the landmark included: its trunk is drawn slim enough
to suit one tile (under about 40 units, line B).

| Kind | Size | Looks |
|---|---|---|
| Broadleaf | 3 x 3.5 | 3 |
| Pine | 1.6 x 3.4 | 2 |
| Snowy pine | 1.6 x 3.4 | 2 |
| Bare tree with snow on its boughs | 3 x 3.5 | 2 |
| Dead tree (ash lands, marsh) | 2.2 x 3.2 | 1 |
| Young tree (today's tree, kept) | 1.3 x 1.8 | 2 |
| Landmark, one per town square | 7 x 8 | 1 |

**Which tree grows where (owner, 2026-12-02: "Use the Maps table"):** by
biome. Meadows, plains and islands: broadleaf 70, young 30. Coasts 60/40.
Forests: broadleaf 60, tall pine 25, young 15. Moors: broadleaf 50, tall
pine 30, dead 20. Rock: tall pine 70, dead 30. Marsh: dead 50, broadleaf
30, young 20. Desert and volcanic lands: dead. Snow: snowy pine 75, bare
snowy tree 25; ice and frozen coasts 60/40. The table is
`Props.TREE_KINDS` in `sim/props.gd`; the view draws from it.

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
3. **Thornhold's four districts (3.6),** laid out by hand: the square and
   its landmark tree, the services at their doors, stalls, graveyard,
   harbour. Its look is settled with the owner. Then **Cinderfall's three.**
4. **The other towns** from a template per climate, then the camps.
5. **The land:** rivers, bridges, fords, cliffs, lakes, landmarks; trees
   spread out (the map generator).
6. **Dungeons dressed:** light, chasms, and theme props, one dungeon of
   each theme first.
7. **New places** in the table's order (3.5), each with its creatures.
   Sunwell is built from the desert template made in step 4.
8. Later, when the owner asks: **the Proving Ring** (3.7).

Who does what: maps and their rules are in `sim/` (the Speed line today),
drawing is `view/main.gd` (line A), and art is `tools/world_art.py` (line
B).

## 7. Questions for the owner

Answered on 2026-12-02 (see the top of this file): the tree sizes, doors,
layouts, capitals, new places, the arena and the names. No jail is planned.
The questions opened by later samples are listed in section 14.

- **Tree crowns stay solid** (owner, 2026-12-02): a figure behind a crown
  is hidden by it, as in the reference. No see-through crown.

## 8. Step 3 proposal: Thornhold in four districts

A plan for the owner's yes; no map is built yet. Picture:
`docs/maps/thornhold-plan.png` (drawn by `docs/maps/thornhold_plan.py`;
blocks and labels only, not art).

**The city.** Four district maps of 60 by 44 tiles in a 2 by 2 block, joined
edge to edge by open streets. Each has one gate out to the moor on its own
side. On the Thornhold moor, the town's box becomes the walled city seen
from outside: a ring of wall about 30 by 22 tiles, rooftops inside, and
four gates, each leading into the district on that side. The whole city is
safe ground.

| District | Gate | What stands there (person at the door) |
|---|---|---|
| **the Keep** (north-west) | north | the Keep (marshal), the Dawn Guard barracks (the two guards), a training yard with dummies and racks, an armoury, houses |
| **the Harbour** (north-east) | east | a basin with two piers and moored ships, the dock to the Strait, the harbour office (harbour master), two warehouses, a yard of crates and barrels, a lighthouse, houses |
| **the Low Town** (south-west) | west, and a south postern to Kingsmeadow (the training grounds) | the inn (cook), the tailor, the carpenter with a timber yard, the alchemist, the graveyard with a chapel and a crypt (the way down to the Undercroft, place 1 of 3.5), houses and gardens |
| **the High Square** (south-east) | south, the road to Saltmere | the paved square with the landmark tree, stalls, a well and the notice board; the temple (healer), the bank (banker), the shop (merchant), the Dawn Shrine (pardoner); houses and a garden |

**Props it needs from line B,** beyond the first set (section 3.1). Base in
tiles; the picture rises above it:

| Kind | Base | Blocks | Notes |
|---|---|---|---|
| keep | 10 x 7 | all | the marshal's hall, towers at the corners |
| barracks | 10 x 5 | all | |
| great_temple | 12 x 7 | all | the capital's temple |
| shrine | 6 x 5 | all | the Dawn Shrine |
| bank_large, inn_large | 7 x 5 | all | the capital's bank and inn |
| shop | 6 x 4 | all | sign over the door |
| workshop | 5 x 4 | all | three looks: tailor, carpenter, alchemist (by its sign) |
| harbour_office | 6 x 4 | all | |
| warehouse | 10 x 6 | all | |
| armoury | 6 x 4 | all | |
| chapel | 4 x 4 | all | with a bell |
| crypt | 3 x 2 | all | its door is the way down |
| lighthouse | 3 x 3 | all | |
| ship | 6 x 2 | all | moored, on water |
| fountain | 2 x 2 | walk | |
| training_dummy, weapon_rack | 1 x 1 | walk | |
| timber_stack | 2 x 1 | walk | |
| town_wall | 1 x 1 | all | joins its neighbours (16 masks), with gate and tower pieces |
| rooftops | 4 x 3 | all | the city seen from the moor, several looks |

Tiles: **paving** (the square, streets) and **planks** (piers, the quay).

**Rule work in sim/ (this line's files):** the city's districts as a small
landmass of their own (as the training grounds are), the gates between the
moor and each district, the dock moved to the Harbour, the path to
Kingsmeadow moved to the Low Town's postern, each person's spot at their
door (in `world_spec.gd`), and the safe zone over all four districts. Tests:
every gate and door reachable, every person on their door tile, the dock
and the postern lead where they did. The Speed line's three fields are not
touched.

## 9. Step 5, the land: first part (sample for the owner)

Built in the map generator, **not yet applied to `maps/`** (waiting for the
owner's yes on `docs/maps/land-sample.png`, today beside after: a plan view,
crowns drawn at their real width, not the game's art).

- **Trees spaced** (`MapGen._space_trees`): trees inside an area stand at
  least three tiles apart (two in forests), so each big crown shows. Forests
  keep four dense stands each, as walls. The edge rows are left alone.
- **Rivers** (`MapGen._rivers`): in green country (meadow, forest, moor,
  marsh, plain), 4 in 10 shared edges carry a river. Both areas place it at
  the same spot, so it flows on across the edge. Two mouths are joined around
  the town; a lone one ends in a lake. A river enters straight for six tiles,
  so travellers never arrive in it.
- **Bridges and fords:** where a road crosses, the road stays and a
  **bridge** prop lies on it; every 26 tiles a **ford** (walkable, a prop
  drawn over it), and more fords wherever a river would cut ground off.
  Every area keeps at least 99.5% of its ground reachable.
- **Owner's yes (2026-12-02): every area rebuilt** (80250a68). Two of the
  Speed line's slow tests fail on the new maps (the outline's calibration
  on Southfields' spaced trees, and save-and-load staying alike) and are
  with the Speed line; the rebuilt maps land after them.

Next in step 5: lakes with reeds, cliffs with ramps in the hills, and
landmarks (standing stones and ruins on the moors, a dead wood, a frozen
wood, an oasis, an old watchtower per region). Art from line B: the bridge
and ford pieces (sample with the owner; the bridge's mask counts road
tiles too).

## 10. Step 6, dungeons dressed by theme (sample for the owner)

Built in the dungeon generator (`DungeonGen._dress`), **not yet applied to
`maps/`**, waiting for the owner's yes on `docs/maps/dungeons-sample.png`
(one floor per theme; a plan view, not the game's art).

| Theme | Dungeons | Light | Things |
|---|---|---|---|
| cellar | the four Cellars | wall torches in every room | barrels, crates, bones |
| webs | Spider Hollow, Ashweb Hollow | dim: the entrance and the boss's room only | webs, bones |
| roots | the Oakshade Burrows, the Rootdeep | dim | fungi, webs, bones |
| sea | the Brine Hollow, the Drowned Hold | wall torches | crates, barrels, bones |
| crypt | the Sunken Crypt, the Old Catacombs, the Sunken Tomb | wall torches, braziers in big rooms | coffins, urns, bones, pillars |
| mine | the Highcrag Mines | torch stands | crates, mine carts, barrels; rails along the corridors |
| ice | the Rime Caverns | glowing crystals | crystals, pillars |
| fire | the Ember Deep, the Obsidian Vault | braziers | pillars, bones |

- Lights stand only in rooms; corridors are dark. A floor has at most 20
  lights (the view draws 24), shared out about two a room, four in the
  boss's room.
- Nothing blocking stands where a corridor enters a room, on stairs, or on
  a creature's spot, and every floor tile stays reachable (tested on every
  floor of every dungeon: `test_props_dungeons`).
- The rooms, stairs and creatures are as before: the dressing has its own
  dice.

## 11. Step 7 plans: the Undercroft and the Bog Warrens (for the owner)

Plans only; nothing built. Picture: `docs/maps/new-places-plan.png` (drawn by
`docs/maps/new_places_plan.py`; rooms and who lives there, not art).

### 11.1 The Undercroft (under Thornhold, levels 15-22)

- **Entrance:** the crypt in Thornhold's Low Town graveyard (section 8),
  so it is built with Thornhold's districts.
- **Floor 1, the Sewers (15-19), theme "sewer":** long tunnels with a water
  channel down the middle and a walkway beside it; wall torches only at
  the junctions. Rooms: a cistern, rat nests, a smugglers' den (with a
  fence who buys and sells, a merchant), an outfall, a sluice room, an old
  drain.
- **Floor 2, the Old Vaults (18-22), theme "crypt":** the city's first
  burials. An ossuary, the hall of names, a chapel of bones, a sealed vault
  kept by a **vault guard** (mini-boss, level 22), and the boss's court.
- **Creatures:** existing: bone rat (18), bog slime (18), smuggler (18),
  marsh viper (18), skeleton (22), ghoul (24, a few on floor 2). New:
  **sewer rat** (15-16, a pack beast; or a tint of the giant rat, no new
  art), **vault guard** (22).
- **Boss: the Gutter King** (level 23): a hulking rat-man who keeps a
  swarm. Uses abilities that exist: rend, rally (calls his rats to him),
  venom_1 (a plague bite).
- **Loot hooks for ITEMS:** the Gutter King's own pieces at 5 to 7% (ITEMS
  3.5: a dungeon boss's pieces), e.g. a crown-like helm of the rodent
  family; common drops rat hide and tallow. In the sealed vault, **the
  coffer**: a chest prop with a loot table of its own (gold, old Thornhold
  jewellery). Chests are a new rule: question 2.

### 11.2 The Bog Warrens (Mirefen, levels 20-28)

- **Entrances:** two, in the north and the south of Mirefen; floor 1 joins
  them, so it is also a way through the marsh.
- **Floor 1, the Drowned Ways (20-25), theme "marsh":** pools of water that
  block, boardwalks across them, reeds. Rooms: a reed bank, the black pool,
  a sunk hamlet (the drowned dead), the mire, a toad hollow, the wisp light.
- **Floor 2, Nettle's Hollow (24-28):** root-choked, with fungi and webs;
  the drying racks, the toad pens, and the witch's hut on an island in the
  still water, reached by one boardwalk.
- **Creatures:** existing: marsh viper (18), bog slime (18), marsh wisp
  (20), bull toad (22), ghoul (24, as the drowned). New: **bog hag** (26).
- **Boss: Old Nettle, the bog witch** (level 29). Abilities that exist:
  root (the bog's vines), venom_2 (her brews), dread_touch.
- **Loot hooks for ITEMS:** her own pieces at 5 to 7% (a shawl, a crooked
  staff); always a handful of witch's herbs (an alchemy material);
  common drops toad skin and bog myrrh.

### 11.3 What the two need

- **Props (line B):** sewer grate, nest (flat), boardwalk (flat, joins),
  reeds, lily pads (flat, on water), drying rack, the witch's hut (a
  3 by 2 building), the coffer (a chest). Light in the marsh from glowing
  fungi; marsh wisps could glow too (line A's view).
- **Creatures (line B's art, the creature data):** sewer rat, vault guard,
  the Gutter King, bog hag, Old Nettle. Drafted in 640c4482 (set aside
  until their dungeons land). Balance checked them against the curves
  (2026-12-02): all fit, with one change to make when they land, the sewer
  rat's evasion 42 → 36 (fodder should not dodge better than a wolf).
- **Rules (this line, sim/):** the two new themes in the dungeon generator
  (sewer channels with walkways; marsh pools with boardwalks), a dungeon
  with two entrances, an entrance inside a town district, and the dungeon
  specs in `world_spec.gd`. The creatures' templates go in `sim/data.gd`
  (whose line adds them: the coordinator's call).

### 11.4 Questions for the owner

1. The two plans as drawn: yes, or changes?
2. **Chests:** a coffer in the sealed vault with a loot table of its own
   (a new rule: opening it, what it holds, how often it refills). Yes, or
   leave chests out?
3. **Order:** the Undercroft needs Thornhold's districts first. If
   Thornhold waits, build the Bog Warrens first?

### 11.5 Built (owner's yes, 2026-12-02)

Both places are in the maps: `undercroft_1`, `undercroft_2`,
`bog_warrens_1`, `bog_warrens_2`, with their five creatures in
`Data.NPCS` (the sewer rat's evasion 36, as Balance asked).

- **The Undercroft** is entered by stairs inside Thornhold's walls, by its
  south-west corner, until Thornhold's districts are built; then its
  stairs move to the Low Town's crypt. Floor 1 is the sewer theme (water
  channels beside the tunnels), floor 2 the crypt theme, with the vault
  guard alone in the room before the Gutter King's.
- **The Bog Warrens** have two ways in from Mirefen (north and south halves),
  each to its own stairs on floor 1. Floor 1 is the marsh theme (pools,
  lily pads, boardwalks, reeds), floor 2 the hollow (fungi, webs, drying
  racks, Old Nettle's hut with its door open).
- Bands widened to hold their creatures: the Undercroft 15-19 and 18-24, the
  Bog Warrens 18-25 and 22-29 (every creature inside its floor's band).
- These two are dressed already; the other dungeons stay plain until the
  owner's yes on the dungeon sample (`DungeonGen.DRESS_ALL`).
- New dungeons take seeds of their own (`build_maps.gd` LATE_DUNGEONS), so
  every dungeon built before keeps its floors exactly.
- New props without art yet (the view skips them): grate, nest, boardwalk,
  lily pad, reeds, drying rack, hut. The coffer waits for the owner.
- Tests: `test_maps_new_places`. Known red, not from these maps: Speed's
  `test_far_progress`; and test_world's "no sealed-off rooms" counts tiles,
  not props, so it trips on these two dressed floors (fix asked of Speed).

### 11.6 Their drops (ITEMS' proposal, 2026-12-02, waiting for the owner)

By ITEMS' rules (I3, I5): bosses under level 40 drop only their family's
signature, and only when it is within 10 levels below them; the Gutter
King (23) and Old Nettle (29) are above theirs. So, within the rules:

- **The Gutter King:** the Gutter Crown, an amulet or ring (agility +2,
  magic resist 5, level 20) at 3%; iron ore always.
- **Old Nettle:** the Hag's Charm, an amulet (intelligence +2, magic
  resist 6, level 25) at 3%; herbs.
- **Sewer rat:** Gnawbone Knuckles at 0.5% (the vermin signature), red
  potion, hide. **Vault guard:** iron ore 30%, blue potion 30%. **Bog hag:**
  bluebell 30%, red potion 20%.

Owner's choices: (1) the two bosses' own pieces as **jewels** (within the
rules) or as a **second gear signature** of their family (a crown-like
helm, a shawl: a rule change); (2) **witch's herbs** as a new material with
a new alchemy recipe, or Old Nettle drops existing herbs (bluebell,
sunroot).

## 12. Step 5, the land: second part (sample for the owner)

In the area generator (`MapGen._landmarks`), **switched off** (`MapGen.LANDMARKS`)
until the owner's yes on `docs/maps/land-sample-2.png`; a rebuild leaves
the maps as they are until then.

- **Shores:** reeds on land beside water (more in a marsh), lily pads on
  water beside land, in green country.
- **Landmarks by climate,** from props that exist: bushes in meadows,
  plains and woods; on a moor, bushes, boulders and a ring of eight
  standing stones; boulder clusters on rock; cacti and an oasis (a pool
  ringed by palms) in the desert.
- Never on a road, stairs, a herb, anyone's spot, the edge rows or the
  town; a blocking one only where it cuts nothing off (checked on its
  neighbours). Reachable ground is unchanged in every area.
- Still to come in step 5: cliffs with ramps, ruins and watchtowers, a dead
  wood and a frozen wood (they need new props and art).

## 13. Step 7 plans: the Wreckers' Cave and the Shoal Isles (for the owner)

Plans only; nothing built. Picture: `docs/maps/places-2-plan.png` (drawn by
`docs/maps/places_2_plan.py`).

### 13.1 The Wreckers' Cave (Wreckers' Strand, levels 18-31)

- **Entrance:** in the cliffs of the Wreckers' Strand.
- **Floor 1, the Sea Caves (18-25), theme "sea":** tide pools that block,
  a wrecked hulk, wall torches where the wreckers live. Rooms: the tide
  mouth, the tide pool, the hulk, the salt store, the lantern room, the
  drowned gallery.
- **Floor 2, the Wreckers' Hall (22-31):** their hall and hoard. The
  landing, the plunder hold, the sea door, the rope walk, and the boss's
  hall where the false lights burn.
- **Creatures:** existing: smuggler (18), ghoul (24, the drowned). New:
  **tide crab** (24, crustacean), **wreck looter** (22, humanoid),
  **drowned sailor** (26, undead).
- **Boss: the Lamplighter** (level 30, humanoid): she lures ships onto the
  rocks with false lights. Abilities that exist: rally (her looters),
  rend, and powder shot as her bolt.
- **Loot hooks for ITEMS:** her own piece (ITEMS' rule makes it a jewel,
  e.g. a lantern charm) at 3%; plunder: gold, cloth, iron ore. As a boss
  of 30 she may also drop a rare material (abyssal pearl fits the sea).

### 13.2 The Shoal Isles (a new landmass, levels 24-32)

- **By ship** from Saltmere and Thornhold (their harbour masters list it);
  Gullhaven's dock leads to the Strait.
- **Two areas** joined edge to edge across a sand bar: **Gullhaven Isle**
  (west, 24-28: flats, gull cliffs) and **the Outer Shoals** (east, 28-32:
  the reef wall, the temple steps).
- **Gullhaven:** a free fishing port: harbour master, merchant (fishing
  gear), banker, healer, cook. Built as a plain town now, and from the coast
  template when the towns get theirs (step 4).
- **Creatures:** new: **shoal crab** (26, crustacean), **gull harpy** (28),
  **coilkin** (28, serpent-folk, raiders on the reef).

### 13.3 The Coiled Temple (the Outer Shoals, levels 28-37)

- **Floor 1, the Sunken Nave (28-33), theme "sunken":** pillars standing in
  shallow pools, braziers, urns, serpent carvings. The drowned porch, the
  font, the shed skins, the choir, the nave, the vestry.
- **Floor 2, the Coil (32-37):** the inner temple winds inward to the
  Queen's pool; her dais is an island reached by two walkways.
- **Creatures:** existing: sand cobra (30), basilisk (36). New: **coilkin**
  (28), **coil priestess** (32, a caster).
- **Boss: the Coiled Queen** (level 36, serpent): abilities that exist:
  stone gaze (as the basilisk), venom_3 and rend.
- **Loot hooks for ITEMS:** her own jewel at 3%, a rare material always
  (abyssal pearl), shed scales as a common material.

### 13.4 What they need

- **Creatures (line B's art, the data here):** tide crab, wreck looter,
  drowned sailor, the Lamplighter; shoal crab, gull harpy, coilkin, coil
  priestess, the Coiled Queen.
- **Props:** wreckage (a hulk's ribs, blocks), a false-light lantern (a
  light), serpent carvings (pillar looks), nets.
- **Rules (this line):** a new landmass with two areas and a harbour town,
  its dock on the Strait, the harbour masters' lists; two dungeon themes
  ("sea" exists; "sunken" new: pillars in pools).

### 13.5 Questions for the owner

1. The three plans as drawn: yes, or changes?
2. The names (the Lamplighter, the Coiled Queen, Gullhaven, coilkin): keep?

## 14. Where things stand (2026-12-03, end of round)

Built (owner's yes), in main since 8c7c1e53 (landed 2026-12-03):
props on maps; trees; the land (spaced trees, rivers, bridges, fords,
shores and landmarks); Thornhold in four districts; the Undercroft and the
Bog Warrens; the Wreckers' Cave, the Shoal Isles with Gullhaven, and the
Coiled Temple, with their fourteen creatures.

Dungeon dressing for the seventeen older dungeons is on (`DungeonGen.DRESS_ALL`
true, owner's yes, DECISIONS 43; maps rebuilt with `tools/build_maps.gd` on
2026-12-04, only dungeon files changed).

Open questions for the owner:

1. Dress the seventeen older dungeons (`DungeonGen.DRESS_ALL`, sample
   `docs/maps/dungeons-sample.png`): yes, or keep them plain?
2. The new bosses' pieces, as jewels or a second gear signature, and Old
   Nettle's herbs: `docs/ITEMS.md` questions 1 and 2.
3. **Chests** (11.1, 11.4 question 2): a coffer in the Undercroft's
   sealed vault with a loot table of its own (gold, old Thornhold
   jewellery). A new rule: how it opens, what it holds, how often it
   refills. Yes, or leave chests out? The coffer has no art and is not
   placed until then.
4. The second set's plans and names (13.5): answered by building them;
   rename any you dislike.
5. Paving, planks and Thornhold's town walls (8) are not built or
   drawn: `docs/ART.md` open questions 7 and 8.

Next in the plan: step 4 (the other towns from climate templates), the
rest of step 5 (cliffs, ruins, watchtowers, dead and frozen woods), step 7's
last places (the Sealed Gaol, Sunwell, the border forts Dawnwatch and
Cinderkeep), and Cinderfall's districts.
