# World and map design

The design for the whole game world and every screen that shows it. Read
with `docs/PLAN.md` (rules, invariants, how to test). Owner's direction,
2026-11-30:

- Difficulty is **regional, not just distance.** The world has several
  towns (safe zones). Each town sits in its own region with its own
  creatures; you explore, come across a town, and the land around it has
  its own character and level band.
- **Dungeons are themed** (one icy, one with dragons, and so on) and have
  **sub-levels** (floors) that get harder going down.
- The player must always be able to see **where they are and where to go**:
  a minimap, a map that opens, and maps of dungeon floors.
- Everything is ours: names, places, creatures, layouts. Other games in the
  genre are inspiration for *structure* only.

---

## 1. Structure

### 1.1 Words used here

| Word | Meaning |
|---|---|
| **World** | Everything. A graph of areas and dungeons. |
| **Area** | One outdoor map (96x96 tiles). It has a level band, a biome, and maybe a town. Areas sit on a grid; neighbours on the grid are joined at their edges. |
| **Town** | A walled, safe part of an area. Has services (merchant, banker, others). The last town visited is where you wake after dying. |
| **Province** | A group of neighbouring areas that share a theme (biome, creature families). Used for naming and art, not for rules. |
| **Dungeon** | An underground place reached from an area. Made of **floors**. |
| **Floor** | One map of a dungeon. Floor 1 is entered from the surface; each floor has stairs down (except the last) and up. The boss is on the last floor. |
| **Gate** | A gap in an area's edge that leads to the neighbouring area. Roads run between gates and towns. |

### 1.2 How difficulty works

- Every area and floor has a **level band**, e.g. 3-6. Its creatures are
  inside that band. Tests enforce it.
- Bands are **not** a function of distance from the start. A low area can
  border a high one (a road from a level 3-6 forest into level 12-16
  wasteland). The player is warned (section 4.5), not walled in.
- From the start there are **two or three ways forward**, each a different
  theme and band, so the player chooses.
- Inside a dungeon each floor is harder than the one above.
- The level gap rule (PLAN 5.3) already makes out-of-band fights hard; no
  extra mechanism is needed.

---

## 2. The world (first full version)

Twelve areas on a 5 x 4 grid, four towns, five dungeons with 13 floors in
all, covering levels 1 to about 30. Max level is 50; section 2.4 reserves
room for the rest.

### 2.1 The grid

North is up. `*` marks an area with a town. Lines are roads (gates).

```
            col 0              col 1               col 2               col 3              col 4
         +----------------+-----------------+------------------+------------------+----------------+
 row 0   |                | Glacier Reach   | Frostmarch *     | Rimewood         |                |
         |                | 14-18  [D4]     | 10-14  Rimeholt  | 10-13            |                |
         |                |       |---------|-------|----------|-------           |                |
         +----------------+-----------------+-------|----------+------------------+----------------+
 row 1   |                | Barrow Hills    | Thornhold *      | Mirefen          |                |
         |                | 8-11   [D3]     | 5-9    Thornhold | 6-9              |                |
         |                |       |---------|-------|----------|-------           |                |
         +----------------+-----------------+-------|----------+------------------+----------------+
 row 2   |                | Southfields     | Valemoor *       | Greywood         | Ashen Road     |
         |                | 1-3    [D1]     | 1-3    Valemoor  | 3-6    [D2]      | 12-16          |
         |                |       |---------|------------------|------------------|-------         |
         +----------------+-----------------+------------------+------------------+-------|--------+
 row 3   |                |                 |                  | Ember Peaks      | Cinderfall *   |
         |                |                 |                  | 20-25  [D5]      | 15-20 Cinderfall|
         |                |                 |                  |---------------------------|        |
         +----------------+-----------------+------------------+------------------+----------------+
```

Column 0 is left empty on purpose: room to grow west (section 2.4).

### 2.2 Areas

| Id | Area | Grid | Levels | Biome | Town | Creatures (level) | Dungeon |
|---|---|---|---|---|---|---|---|
| `valemoor` | Valemoor | 2,2 | 1-3 | meadow | Valemoor (start) | field rat (1), ground beetle (1), wolf (2), boar (3) | - |
| `southfields` | Southfields | 1,2 | 1-3 | meadow | - | field rat (1), ground beetle (1), wolf (2) | D1 Old Cellars |
| `greywood` | Greywood | 3,2 | 3-6 | forest | - | boar (3), bandit (5), spider (6), bandit archer (6) | D2 Spider Hollow |
| `thornhold` | Thornhold | 2,1 | 5-9 | moor | Thornhold | bandit (5), bandit archer (6), hedge mage (9), skeleton (9) | - |
| `mirefen` | Mirefen | 3,1 | 6-9 | marsh | - | spider (6), bog lurker (7, new), hedge mage (9) | - |
| `barrow_hills` | Barrow Hills | 1,1 | 8-11 | moor | - | skeleton (9), hedge mage (9), grave hound (10, new) | D3 Sunken Crypt |
| `frostmarch` | Frostmarch | 2,0 | 10-14 | snow | Rimeholt | frost wolf (10, new), snow troll (12, new) | - |
| `rimewood` | Rimewood | 3,0 | 10-13 | snow forest | - | frost wolf (10), snow troll (12), ice sprite (11, new) | - |
| `glacier_reach` | Glacier Reach | 1,0 | 14-18 | ice | - | snow troll (12), ice elemental (15, new), frost giant (17, new) | D4 Rime Caverns |
| `ashen_road` | Ashen Road | 4,2 | 12-16 | ash | - | cinder hound (12, new), ash ghoul (14, new) | - |
| `cinderfall` | Cinderfall | 4,3 | 15-20 | volcanic | Cinderfall | ash ghoul (14), fire imp (16, new), magma golem (19, new) | - |
| `ember_peaks` | Ember Peaks | 3,3 | 20-25 | volcanic | - | magma golem (19), drake (22, new), salamander (21, new) | D5 Ember Deep |

The start has three ways forward: west to Southfields (same band, the first
dungeon), east to Greywood (3-6), north to Thornhold (5-9, the second town).

### 2.3 Dungeons and floors

Each floor is its own map. Floors get harder going down; the boss waits on
the last floor.

| Id | Dungeon | Entrance | Theme | Floors (levels, creatures) | Boss |
|---|---|---|---|---|---|
| D1 `old_cellars` | Old Cellars | Southfields | vermin | 1: 2-4 rats, beetles, giant rat (new). 2: 3-5 giant rats, cellar spider (new) | Rat Matron (5) |
| D2 `spider_hollow` | Spider Hollow | Greywood | webs | 1: 5-7 spiders, cellar spiders. 2: 6-9 spiders, web lurker (new) | Broodmother (9) |
| D3 `sunken_crypt` | Sunken Crypt | Barrow Hills | undead | 1: 9-12 skeletons, ghouls. 2: 12-15 ghouls, wraiths. 3: 15-20 wraiths, bone guards (new) | Bone Knight (20) |
| D4 `rime_caverns` | Rime Caverns | Glacier Reach | ice | 1: 14-17 frost wolves, ice elementals. 2: 16-19 ice elementals, frost giants. 3: 18-22 frost giants, rime wraiths (new) | Rime Wyrm (22) |
| D5 `ember_deep` | Ember Deep | Ember Peaks | fire, dragons | 1: 20-24 salamanders, magma golems. 2: 23-27 drakes, fire imps. 3: 26-30 drakes, elder drake (new) | Ashen Dragon (30) |

The existing crypt (one floor) becomes D3 floor 1 to 3. Existing creatures
keep their stats; new ones follow the scale in PLAN 5.4 (Weapons about 3 x
level, Tactics about 2.5 x level).

### 2.4 Room to grow (levels 30 to 50)

Not built in the first version. Reserved on the grid and in the data:
- **West (column 0):** a coast with a port town; sea areas once Navigation
  exists (PLAN 7.9).
- **Far north and far south:** two more provinces at 30-40.
- **Endgame:** a final province and dungeon at 40-50.

### 2.5 Towns

| Town | Area | Services | Notes |
|---|---|---|---|
| Valemoor | valemoor | merchant, banker, warden (quests), smith (forge) | Start. |
| Thornhold | thornhold | merchant, banker, healer (new: restores health for gold), second quest giver | |
| Rimeholt | frostmarch | merchant (cold-weather stock), banker, smith | |
| Cinderfall | cinderfall | merchant, banker, alchemist (PLAN 7.3) | |

All bankers share one vault (genre convention). Each town's merchant has
its own stock list (`Data.SHOPS[town]` replaces the single `Data.SHOP`).

---

## 3. Data model

### 3.1 Files

```
maps/world.json            index: grid, areas, dungeons, start
maps/<area id>.json        one per area
maps/<dungeon id>_<n>.json one per dungeon floor (n = 1, 2, 3)
```

`maps/world.json`:

```json
{
  "start": "valemoor",
  "grid": [5, 4],
  "areas": [
    {"id": "valemoor", "title": "Valemoor", "grid": [2, 2], "levels": [1, 3],
     "biome": "meadow", "town": "Valemoor", "dungeon": ""}
  ],
  "dungeons": [
    {"id": "old_cellars", "title": "Old Cellars", "entrance": "southfields",
     "floors": ["old_cellars_1", "old_cellars_2"], "levels": [2, 5]}
  ]
}
```

Each map file gains: `kind` (`area` or `floor`), `levels` ([min, max]),
`biome`, `town` (name or empty), `grid` ([col, row], areas only),
`dungeon` and `floor` (floors only). Exits keep their current shape
(`{"pos", "to", "at"}`) plus `"kind"`: `gate`, `entrance`, `down`, `up`.

### 3.2 Where the design lives in code

- **`sim/world_spec.gd` (new):** the tables in sections 2.2, 2.3 and 2.5 as
  constants: areas (id, title, grid, levels, biome, town, folk, creatures
  with counts, dungeon), dungeons (floors with levels, creatures, boss).
  This is the one place a designer edits.
- **`sim/area_gen.gd` (replaces `map_gen.gd`):** builds an area from its
  spec: biome ground and features, the town if any (centre), gates on the
  sides that have neighbours, roads from each gate to the centre (the
  roads also guarantee every gate is reachable), creatures scattered
  outside the town apron.
- **`sim/dungeon_gen.gd`:** builds one floor from its spec: rooms and
  corridors, stairs up in the first room, stairs down (or the boss) in the
  last.
- **`tools/build_maps.gd`:** reads the spec, generates every map, links
  gates between grid neighbours (the exit on one side lands one tile inside
  the opposite gate), links entrances and stairs, writes the files and
  `maps/world.json`.
- **`view/main.gd`:** loads `maps/world.json` instead of the `MAPS` list.

### 3.3 New tiles

`SNOW` (walkable, snow biome ground), `ASH` (walkable, volcanic ground),
`ROAD` (walkable, drawn as a path), `STAIRS_UP` (walkable, exit). Existing
`STAIRS` becomes "down". Map file letters: `*` snow, `%` ash, `=` road,
`<` stairs up. Each needs art in `tools/make_art.py` and a minimap colour.

### 3.4 Rules that change

- **Waking after death:** at the last town the character entered
  (`entity.home_zone`, saved), not always the start.
- **Exploration** (already per map): add `world.visited` (set of area and
  floor ids the character has stepped into), saved. The world map shows
  only visited areas in full.
- **Creature levels** must sit inside their area or floor band (test).

---

## 4. Map interface

Three ways to see the world, from small to large. All work from the
keyboard; the mouse also works.

### 4.1 Minimap (bottom right of the side panel, always on)

Owner's correction (2026-11-30): the minimap sits at the **bottom right of
the side panel**, as in the genre's classic layout, not in the top strip.
The top strip then holds only the console, across the whole game view.

The side panel (316 x 720) is rearranged to make room:

```
+----------------------------------+
|        Name                      |  name, level, experience bar
|  Level 7 Human Warrior   [xp ==] |
| [Inventory] [Spells]             |  tabs
|  W  S  H  A                      |  worn gear
|  [][][][][]                      |  bag, 4 rows of 5
|  [][][][][]                      |
|  [][][][][]                      |
|  [][][][][]                      |
|  Gold 1,234                      |
|  [ Health  140/140 ]             |  bars
|  [ Mana     60/60  ]             |
|  [ Stamina  96/96  ]             |
|  [B][K][N][F5][M][F9]            |  menu: one row of small key buttons
| +----------+ +------------------+|
| | Valemoor | |  GREYWOOD 3-6    ||  area name and band, coloured
| | x 48     | | +--------------+ ||
| | y 52     | | |   minimap    | ||  about 180 x 130
| | Hit 10-16| | |      *       | ||
| | Armor 2-5| | +--------------+ ||
| +----------+ +------------------+|
+----------------------------------+
```

- **Right block:** the minimap (about 180 x 130), with the place name and
  its level band in a strip above it (coloured against your level: green
  below you, yellow around you, red above you; "safe" in towns; in a
  dungeon "Sunken Crypt, floor 2 of 3").
- **Left block:** map name, x and y, and two lines of combat stats. The
  full stats stay on the character sheet (K).
- **Menu buttons** shrink to one row of small buttons showing their key
  (Bestiary B, Character K, Map N, Save F5, Sound M, New F9).
- The quick-slot bar stays along the bottom of the game view.

The minimap itself:

```
        ^ Thornhold 5-9
   +------------------------+
   |  . . . # # # . .       |
   |  . . [town] . . . *    |   * = you
   |  . . . . . . . . v     |   v = dungeon entrance
   +------------------------+
 < Southfields     Greywood >
```

- Shows the current area or floor, explored tiles only (as now).
- **Gate labels at the edges:** the neighbour's name and level band, so the
  way to every neighbour is always visible. Where there is not room for the
  full label, an arrow and the name; the band shows on hover or in the
  signpost (4.4).
- Markers: you (white), town (outline), dungeon entrance, stairs, people
  (blue), creatures within sight (red).
- Clicking the minimap opens the map screen (4.2) on the Area tab.

### 4.2 Map screen (key N, or the Map button)

Opens over the game view with three tabs. Tab or Left/Right switches tabs;
N or Esc closes.

**World tab**: the grid of section 2.1.

```
+------------------------------------------------------------------+
|  WORLD          Area          Dungeon                            |
|                                                                  |
|        [ ?  ]------[Frostmarch*]------[ ?  ]                     |
|                         |                                        |
|        [ ?  ]------[Thornhold *]------[Mirefen ]                 |
|                         |              6-9                       |
|        [Southfields]--[Valemoor *]---[Greywood ]---[ ?  ]        |
|          1-3   v       1-3  @ you      3-6   v                   |
|                                                                  |
|  Cursor: Greywood · levels 3-6 · 82% explored · Spider Hollow    |
|  @ you   * town   v dungeon   ? not yet visited   colours: band  |
+------------------------------------------------------------------+
```

- Each **visited** area is a cell with its name, band (coloured as in
  4.1), a town mark, and a dungeon mark once its entrance has been seen.
- Areas **not yet visited** but next to a visited one show as `?` with
  their road, so the player knows a way exists. Others are hidden.
- **You are here** marker; your **waking town** marked.
- **Cursor:** arrow keys move a cursor over cells; the line below shows the
  cell's name, band, explored share, town services and dungeons. Enter on
  a cell opens it in the Area tab. Mouse: hover and click do the same.
- Later: quest targets highlight their area.

**Area tab**: today's map screen, for the current area or the one picked
on the World tab: explored tiles, you, gates with destination names, town,
people, dungeon entrances, explored share.

**Dungeon tab**: only for dungeons whose entrance has been found.

```
+------------------------------------------------------------------+
|  World          Area          DUNGEON: Sunken Crypt              |
|                                                                  |
|   Floor 1  9-12   [explored 74%]                                 |
|   Floor 2 12-15   [explored 31%]   <- you are here               |
|   Floor 3 15-20   [not reached]                                  |
|                                                                  |
|   +-----------------------------+                                |
|   |  floor 2 map: rooms seen,   |                                |
|   |  stairs up <, stairs down v,|                                |
|   |  you @                      |                                |
|   +-----------------------------+                                |
+------------------------------------------------------------------+
```

- Lists the floors with their bands; Up/Down picks a floor and shows its
  map (explored tiles, stairs up and down, you if on it). Floors not yet
  reached are listed but not drawn.
- Opens on your current floor when you are in the dungeon.

### 4.3 Entering a place

- Crossing a gate or stairs shows a short banner over the view for two
  seconds: name, band (coloured), "safe" for towns, floor number in
  dungeons. The console gets the same line (System filter).
- First visit to an area adds it to the World tab with a short console
  note.

### 4.4 Signposts

Standing next to a gate or a dungeon entrance, the HUD line shows where it
leads and its band: "East: Greywood, levels 3-6". This is what lets a
player decide before crossing.

### 4.5 Danger warning

Stepping through a gate into an area whose minimum level is 5 or more above
the character's level asks once: "Ashen Road is for levels 12-16. You are
level 4. Go on? (Enter / Esc)". The player can always go; the warning only
appears the first time.

---

## 5. Build phases

Each phase ends with the game playable, rule tests and the robot green, and
`tools/compare_classes.gd` still meeting its targets.

**Phase A: foundations.**
- `world_spec.gd`, `area_gen.gd`, multi-floor `dungeon_gen.gd`,
  `build_maps.gd`, `maps/world.json`.
- Areas `valemoor`, `southfields`, `greywood`, `thornhold`; dungeons D1 (2
  floors) and D2 (2 floors). New creatures: giant rat, cellar spider, web
  lurker, Rat Matron, Broodmother.
- Gates, roads, waking town, `visited`, tiles `ROAD` and `STAIRS_UP`.
- Move the minimap to the bottom right of the side panel and rearrange
  the panel (4.1); gate labels and place line; entering banner (4.3);
  signposts (4.4). The console takes the whole top strip.
- Replaces the single-overworld rings built on 2026-11-30 (`GameMap.regions`,
  `MapGen.REGIONS`, `test_regions`).

**Phase B: the map screen.** World, Area and Dungeon tabs (4.2), danger
warning (4.5).

**Phase C: the north and the crypt.** `mirefen`, `barrow_hills`,
`frostmarch`, `rimewood`, `glacier_reach`; D3 (3 floors, from today's
crypt) and D4. Snow and ice tiles and creatures. Towns Thornhold
(healer) and Rimeholt; per-town shops.

**Phase D: the south-east.** `ashen_road`, `cinderfall`, `ember_peaks`, D5;
ash tile and fire creatures; Cinderfall's alchemist (with PLAN 7.3).

**Phase E: levels 30 to 50** (2.4).

### 5.1 Tests each phase must add

- World integrity: every area in `world.json` has a file; grid neighbours
  are joined both ways; every gate, entrance and stair is reachable from
  the area's or floor's entry point; every floor reachable from its
  entrance; no exit tile holds a creature.
- Bands: every creature's level is inside its area or floor band; each
  floor's band is above the one before it.
- Towns: each town area has a safe zone with its listed services; no
  hostile creature spawns inside it.
- Waking: dying in any area or floor wakes the character in the last town
  entered.
- UI (robot): the minimap names every gate's destination; crossing a gate
  shows the banner and changes the place line; the World tab shows visited
  areas and `?` for their neighbours; the Dungeon tab lists floors and
  draws only reached ones; all of it by keyboard.

---

## 6. Questions for the owner

1. Is a 5 x 4 grid of 96 x 96 areas the right scale, or should areas be
   smaller (more of them) or larger (fewer)?
2. Should all bankers share one vault (genre convention), or one vault per
   town?
3. Should unvisited areas be hidden entirely, or should town names be known
   from the start (as if from a map bought in Valemoor)?
4. Should some gates or dungeons be locked until a quest or level (for
   example the Ember Deep until level 20)?
5. The names in sections 2.2 and 2.3 are placeholders of ours. Keep, or
   rename?
