# World and map design

The design for the whole game world and every screen that shows it. Read
with `docs/PLAN.md` (rules, invariants, how to test).

Owner's direction, 2026-11-30:

- **ImperiumAO is the main reference for structure**, ahead of Argentum
  Online, wherever the two differ. The public source for IAO is its manual
  (manual.imperiumao.com.ar). Argentum Online's open-source server is only
  a fallback for formulas IAO does not document.
- **Everything is ours:** names, places, creatures, numbers, layouts and
  art. We borrow the shape of the world, never its content.
- Difficulty is **regional, not just distance.** Each town sits in its own
  region with its own creatures.
- **Dungeons are themed** and have **floors** that get harder going down.
- The player must always see **where they are and where to go**: minimap,
  world map, dungeon floor maps.

### What we take from IAO (studied 2026-11-30)

Read from the IAO manual (182 creatures with level and home zone, and the
starting-island chapter). Structure only:

1. **A separate starting island.** It works as a guided tutorial in five
   stages: camp, meadow, lake village, spider cave with a queen, beach. Its
   levels are capped, dying there costs nothing, and at the end the player
   picks a home town and sails to the mainland.
2. **Each town has its own region,** named after a climate. Near the town
   the creatures are low level; the far parts of the same region are
   higher. The bands inside one region are wide.
3. **Climate tells the stage of the game:** forests and fields are the
   early game, hills and marsh come next, then snow and desert, and finally
   islands, glaciers and volcanoes.
4. **Coasts are their own strip.** Water creatures there, usually easier
   than the region inland.
5. **Dungeons have 2 to 4 floors with big jumps,** about 8 to 15 levels per
   floor. Each has one strong theme (ice, demons, serpents, pirates) and a
   giant or dragon at the bottom. From level 40 almost all content is in
   dungeons.
6. **Easy dungeons sit in the start zones** (the island's spider cave, and
   catacombs near the first towns).
7. **The map opens with one key** and the quest card sits under the
   minimap with an arrow to the goal.

Where we already differ on purpose: keyboard-first play, single player.

## Where it stands (2026-12-03)

The map work goes on in `docs/MAPS.md` (towns in districts, props, rivers,
new places); its section 14 has its own next steps and questions. This
file keeps the world's shape, the map screens and the phases.

**Done:**
- Phases A to F: A (d5c5dfce), B (1250617a), C, the Isle and the
  tutorial (13cbc0c8), D (c8a5cce9), E (e75fb3f0), F (4ebf83c5).
- Phases G and H (`docs/FACTIONS.md` 10): the armies (3fc01746), the
  event clock, the Border and reputation (dd48ebac), the Relic and the
  Caravan (695c73be).
- Phase W steps 1 to 8: sides at creation (05b07002), the creation
  screen (8734e671), training grounds (f50d0dd3), 30 Mainland areas
  (31851bde), higher gear tiers (ae63cd54), dungeon mines (93db9af5),
  four new dungeons and regional skins (59c0f6c1); their bosses
  (7106b073).
- Since then, by the Maps line (in main at da069c4f): props, trees,
  rivers, shores and landmarks; Thornhold in four districts; the
  Undercroft, the Bog Warrens, the Wreckers' Cave, the Shoal Isles with
  Gullhaven, and the Coiled Temple.

**Next steps:**
1. The Catacombs' shortcut tunnel between Thornhold and Saltmere
   (Phase D, 2.3). Not built. Waits on the owner planning the round.
2. The roster grown to 1,000 online (Phase W). Its condition, far zones
   stepped less often, is built (`docs/SPEED.md` S5, 7ab3b7a0). Waits on
   the owner's word and a measure.
3. The rest of the map work in `docs/MAPS.md` 14: the other towns, cliffs
   and ruins, the last new places, Cinderfall's districts.
4. Bridges and fords drawn in the new style: line B's branch
   `world-river` (aaf3cdc1) waits for the owner's yes.

**Open questions** (section 6 holds the long form):
1. Should the Isle's creatures give less experience (IAO gives a
   quarter)? The tutorial quests now exist, which was the condition.
   Proposed: no.
2. One vault for all bankers (as built, 2.4) or one per town?
3. Town names known from the start, or hidden until visited?
4. The names in section 2: keep, or rename?
5. Build the Catacombs tunnel, or drop it now that the Mainland has 30
   areas and harbours?
6. Grow the roster to 1,000 online now?

---

## 1. Structure

### 1.1 Words used here

| Word | Meaning |
|---|---|
| **World** | Everything. Landmasses of areas, plus dungeons. |
| **Landmass** | A group of areas on one grid: the Isle (start) or the Mainland. Travel between landmasses is by ship from a harbour. |
| **Region** | The areas around one town that share a climate and creature families. A region's band is wide (for example 10-25); each area inside has its own narrower band. |
| **Area** | One outdoor map (96x96 tiles) with a band, a climate, and maybe a town. Neighbours on the grid are joined along their edges. |
| **Coast** | An area (or strip of one) along the sea, with water creatures, a few levels below the inland area next to it. |
| **Town** | A walled part of an area with services. It belongs to a side (Concord or Ember Host) or is free; the side decides who is safe there (`docs/FACTIONS.md`). The **home town** is chosen when leaving the Isle; you wake there after dying. |
| **Dungeon** | An underground place reached from an area. Made of **floors**; the boss is on the last one. |
| **Edge crossing** | Where you walk from one area into the next. IAO-style: most of the edge is open, not a narrow gate. Roads still lead between towns. |

### 1.2 How difficulty works

- Every area and floor has a **level band**. Its creatures are inside it.
  Tests enforce it.
- **Near a town is easier, far from it is harder,** inside each region.
- Regions follow climate: the further from temperate land, the harder.
- Each dungeon floor is well above the one before it.
- A low area can border a high one. The player is warned (4.5), never
  walled in.
- The level-gap rule (PLAN 5.3) already makes out-of-band fights hard.

---

## 2. The world

Max level 50. Two landmasses: the **Isle of First Light** (levels 1 to
15, the tutorial) and the **Mainland** (15 to 50) with seven towns, each
belonging to a side or free (`docs/FACTIONS.md`). Names
are ours and can change (question 6.5).

### 2.1 The Isle of First Light (levels 1-15, tutorial)

Built mostly in Phase A already: Valemoor, Southfields, Greywood, the Old
Cellars and Spider Hollow become the Isle. Thornhold moves to the
Mainland. The bands below are wider than today's; creatures are re-levelled
in Phase C.

```
          col 0             col 1              col 2
       +----------------+-----------------+-----------------+
 row 0 |                | Wreck Beach     |                 |
       |                | 1-3  (coast)    |                 |
       +----------------+--------|--------+-----------------+
 row 1 | Southfields    | Valemoor *      | Greywood        |
       | 3-8   [Cellars]| 1-5  harbour    | 6-12 [Hollow]   |
       +----------------+-----------------+-----------------+
```

| Id | Area | Levels | Climate | Town | Creatures | Dungeon |
|---|---|---|---|---|---|---|
| `wreck_beach` | Wreck Beach | 1-3 | coast | camp (safe) | shore crab (new), field rat | - |
| `valemoor` | Valemoor | 1-5 | meadow | Valemoor, with harbour | field rat, ground beetle, wolf, a pack leader (mini-boss) | - |
| `southfields` | Southfields | 3-8 | meadow | - | wolf, boar, giant rat | Old Cellars |
| `greywood` | Greywood | 6-12 | forest | - | boar, bandit, spider, bandit archer | Spider Hollow |

| Dungeon | Entrance | Floors | Boss |
|---|---|---|---|
| Old Cellars | Southfields | 1: 3-6. 2: 6-9 | Rat Matron (9) |
| Spider Hollow | Greywood | 1: 9-12. 2: 12-14 | Broodmother (15): the Isle's final fight |

**Isle rules (from IAO's island):**
- The character cannot pass **level 15** on the Isle: experience stops
  there until they leave (IAO's cap).
- **Dying on the Isle costs nothing:** you wake at the nearest safe place
  with all your items.
- A **guided quest line in five stages** walks through every system:
  1. Wreck Beach: the camp, gear, first fights, gathering.
  2. Valemoor fields: hunting, the bestiary, the pack leader.
  3. Valemoor town: trading, the bank, spells or skills, smithing.
  4. Greywood and Spider Hollow: the Broodmother.
  5. The harbour: choose a side and a home town, and sail.
  The quest card sits under the minimap with an arrow to the goal.
- **Leaving:** the harbour master asks whom you follow and where you sail
  (`docs/FACTIONS.md` section 4). Reaching level 15 also opens the
  question. You can sail back to visit; the cap only applies while you are
  a newcomer.

### 2.2 The Mainland (levels 15-50)

Each town has its own region and a side (`docs/FACTIONS.md` section 3).
North is up. `C` Concord town, `H` Ember Host town, `F` free town.

```
           col 0            col 1             col 2             col 3             col 4
       +---------------+----------------+----------------+----------------+---------------+
 row 0 |               | Glacier Reach  | Frostmarch     | Rimewood       | Frozen Shore  |
       |               | 36-44 [Rime C.]| 26-32 Rimeholt F| 28-34         | 30-36 (coast) |
       +---------------+----------------+----------------+----------------+---------------+
 row 1 | Barrow Hills  | Thornhold      | Mirefen        | Elderwood      | Greyrock Pass |
       | 22-28 [Crypt] | 15-20 Thornhold C| 18-24 Duskwater F| 15-21 Eldergrove F| 24-30   |
       +---------------+----------------+----------------+----------------+---------------+
 row 2 | Gull Coast    | Saltmere       | Sunken Fields  | the Marches    | Ashen Dunes   |
       | 15-18 (coast) | 15-20 Saltmere C| 20-26 [Catac.]| 28-34 border   | 30-38         |
       +---------------+----------------+----------------+----------------+---------------+
 row 3 |               |                |                | Ember Peaks    | Cinderfall    |
       |               |                |                | 40-46 [Ember D]| 34-40 Cinderfall H|
       +---------------+----------------+----------------+----------------+---------------+
   Black Isles (by ship from Saltmere or Gallowsport): 44-50, Gallowsport F, [Drowned Hold]
```

| Region | Town (side) | Areas (bands) | Climate | Creature families |
|---|---|---|---|---|
| Concord heartland | Thornhold (Concord capital), Saltmere (Concord) | Thornhold 15-20, Saltmere 15-20, Gull Coast 15-18, Barrow Hills 22-28, Sunken Fields 20-26 | moor, coast, fields | bandits, hedge mages, shore beasts, undead |
| Free east | Eldergrove (Unsworn town), Duskwater (free) | Elderwood 15-21, Mirefen 18-24, Greyrock Pass 24-30 | woods, marsh, rock | wild beasts, bog creatures, outlaws |
| North | Rimeholt (free) | Frostmarch 26-32, Rimewood 28-34, Frozen Shore 30-36, Glacier Reach 36-44 | snow, ice | frost wolves, snow trolls, ice spirits, frost giants |
| The Marches | - | the Marches 28-34 | scarred plain | Concord and Host forts, patrols; the Border event |
| Host lands | Cinderfall (Ember Host) | Ashen Dunes 30-38, Cinderfall 34-40, Ember Peaks 40-46 | desert, volcano | sand stalkers, fire imps, Host raiders, drakes |
| Endgame | Gallowsport (free) | Black Isles 44-50 | islands | pirates, leviathans, the oldest drakes |

A new character picks Thornhold, Saltmere, Eldergrove or Duskwater
(FACTIONS 4): all four sit in 15-24 land. The coast strip of each region is
a few levels below the area inland of it.

### 2.3 Dungeons

| Dungeon | Entrance | Theme | Floors (levels) | Boss |
|---|---|---|---|---|
| Old Cellars | Isle: Southfields | vermin | 3-6, 6-9 | Rat Matron (9) |
| Spider Hollow | Isle: Greywood | webs | 9-12, 12-14 | Broodmother (15) |
| Old Catacombs | Sunken Fields | undead, tunnels | 18-22, 22-26 | Catacomb Warden (26). Also a shortcut tunnel between Thornhold and Saltmere. |
| Sunken Crypt | Barrow Hills | undead | 22-26, 26-30, 30-34 | Bone Knight (34) |
| Rime Caverns | Glacier Reach | ice | 36-40, 40-44, 44-48 | Rime Wyrm (50) |
| Ember Deep | Ember Peaks | fire, dragons | 40-44, 44-47, 47-50, lair | Ashen Dragon (54) |
| Drowned Hold | Black Isles | pirates, sea | 44-48, 48-50 | Leviathan (55) |

Jumps of 4 to 8 levels per floor. From level 40 most content is in the
three deep dungeons.

### 2.4 Towns

| Town | Side | Services |
|---|---|---|
| Valemoor (Isle) | free | merchant, banker, warden (tutorial quests), smith, harbour master |
| Thornhold | Concord capital | merchant, banker, healer, quest giver, Dawn Guard marshal, pardon shrine |
| Saltmere | Concord | merchant (fishing gear), banker, harbour (Isle, Black Isles) |
| Eldergrove | free, Unsworn town | merchant, banker, quest giver, renounce |
| Duskwater | free | merchant, banker, alchemist (PLAN 7.3) |
| Rimeholt | free | merchant (cold-weather stock), banker, smith |
| Cinderfall | Ember Host | merchant, banker, Host warlord (recruiter) |
| Gallowsport | free | merchant, banker, harbour |

All bankers share one vault. Each town has its own shop list
(`Data.SHOPS[town]`).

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
  "landmasses": [{"id": "isle", "title": "Isle of First Light", "grid": [3, 2]},
                 {"id": "mainland", "title": "the Mainland", "grid": [5, 4]}],
  "areas": [
    {"id": "valemoor", "title": "Valemoor", "landmass": "isle", "grid": [1, 1], "levels": [1, 3],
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

- **Waking after death:** in the home town (`entity.home_zone`, saved).
  Today it is the last town entered; from Phase C the harbour master sets
  it when leaving the Isle, and on the Isle you wake at the nearest safe
  place.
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

**World tab**: the grid of the current landmass (2.1 or 2.2); Page Up
and Page Down switch landmass once both are known.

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

### 4.5 Dungeon level requirement (IAO-style)

Owner's direction (2026-11-30), replacing a confirm box that froze the
character while creatures kept hitting: as in IAO, a dungeon floor the
character is too low for simply refuses.
- Each floor asks for its lowest creature level less 5
  (`World.entry_level`, `ENTRY_GAP`), never below 1. The Sunken Crypt
  (9-20) asks for level 4.
- Stepping on its entrance or stairs down below that level does nothing but
  print "You must be level 4 to enter the Sunken Crypt, floor 1." (at most
  every two seconds while pushing). The character stays free to move.
- The signpost next to the door adds "(needs level 4)".
- Open edges between areas never refuse; the place line's colour and the
  signposts show the danger.

---

## 5. Build phases

Each phase ends with the game playable, rule tests and the robot green, and
`tools/compare_classes.gd` still meeting its targets.

**Phase A: foundations.** *Built 2026-11-30.* `world_spec.gd`,
`map_gen.gd` (areas), multi-floor `dungeon_gen.gd`, `build_maps.gd`,
`maps/world.json`; four areas, the Old Cellars and Spider Hollow (2 floors
each), new creatures; roads and gates, waking town, `visited`, tiles
`ROAD` and `STAIRS_UP`; minimap at the bottom right of the side panel,
place line, entering banner, signposts. The Sunken Crypt is attached to
Thornhold with one floor until Phase D.


**Phase B: the map screen and open edges.** *Built 2026-11-30.* Open edges
(`MapGen.edge_pattern`, shared by both areas; about 78 of 96 tiles open per
side, closed at corners and in a few tree stretches; crossings that cannot
be walked to on both sides are closed by `build_maps.gd`); the map screen's
World, Area and Dungeon tabs (Tab and Shift+Tab, arrows, Enter, N or Esc;
the character does not walk while it is open); the IAO-style dungeon level requirement (4.5). Planned as:
- World, Area and Dungeon tabs (4.2), one World view per landmass; dungeon
  level requirement (4.5).
- Edge crossings IAO-style: most of each shared edge is open (water, cliffs
  and trees break it up); stepping off the edge lands on the matching tile
  of the neighbour. Roads stay, as guides between towns.

**Phase C: the Isle of First Light** (with FACTIONS 10, first part).
*Built 2026-11-30 (13cbc0c8).* Built: landmasses (`WorldSpec.LANDMASSES`,
`GameMap.landmass`, one World tab per landmass with PgUp/PgDn), Wreck Beach
(coast biome: sea on its open sides) with the castaways' camp as the start,
Thornhold moved to the Mainland (re-banded 9-14 until Phase D), the Isle's
bands and creatures re-levelled to 1-15, the level 15 cap for newcomers
(`Entity.newcomer`, `Data.ISLE_LEVEL_CAP`), free deaths on the Isle, and
harbour masters in Valemoor and Thornhold who sail between the two. The
tutorial quest line: Old Corrin at the camp (crabs, then the road south),
the warden (wolves, Greymane, the smith, bandits, the Broodmother, the
harbour), the smith (ore); "visit" quests handed in to the person they
send you to; quest experience set so the Isle ends at level 13-15
(`test_tutorial`). The quest card (top right of the view, with the quest's
"hint") and IAO's quest arrow (over the goal, or at the view's edge
pointing at the way out toward it, or at the harbour master when only a
ship gets there: `World.quest_goal`, `way_toward`). The Isle harbour master
asks a newcomer whom they follow (Concord or Unsworn) and where to sail
(`harbour_question`, `answer_harbour`; Saltmere, Eldergrove and Duskwater
are offered once Phase D builds them, until then every side may sail to
Thornhold). The crypt quest moved to a Marshal in Thornhold. Planned as:
- Landmasses in the spec and `world.json`; `wreck_beach` (coast tiles,
  shore crab); Thornhold leaves the Isle.
- Isle rules: level 15 cap, free deaths, waking at the nearest safe place;
  creatures re-levelled to the 1-15 bands.
- The five-stage tutorial quest line, the quest card under the minimap
  with an arrow to the goal.
- Harbour master: choose a side and a home town, sail.

**Phase D: the Concord heartland and the free east (15-34)** (with FACTIONS
10, second part). *Built 2026-11-30:* the eight areas and four towns of
section 2.2 (marsh and rock biomes; Thornhold, Saltmere, Eldergrove,
Duskwater with their sides), the Old Catacombs (2 floors) and the Sunken
Crypt moved to Barrow Hills with 3 floors, nineteen new creatures and the
undead re-levelled to 22-34, per-town shops (`Data.SHOPS`), the healer in
Thornhold, the Free Speaker in Eldergrove and the Dawn Shrine in Thornhold.
The Catacombs' shortcut tunnel between Thornhold and Saltmere waits. Planned
as: Thornhold, Saltmere, Gull Coast, Barrow Hills, Sunken
Fields, Elderwood, Mirefen, Greyrock Pass; towns Thornhold, Saltmere,
Eldergrove, Duskwater with their own shops and sides; the Old Catacombs and
the Sunken Crypt (3 floors); the healer.

**Phase E: the north (26-50).** Frostmarch, Rimewood, Frozen Shore,
Glacier Reach, Rimeholt; snow and ice tiles and creatures; the Rime
Caverns. *Built 2026-11-30:* tiles `SNOW` and `PINE` (snow biomes turn
grass and trees into them; pines are felled for wood), Rimeholt (free, with
a smith and a cold-weather shop), the Rime Caverns (36-40, 40-44, 44-50;
the last floor's band reaches 50 so the Rime Wyrm sits inside it), and
seventeen frost creatures. New abilities: regeneration (snow troll), bolts
that carry an effect (frost bolt slows, thrown rock dazes), frost bite,
and frost rain, a 5x5 strike marked on the ground before it falls
(`World.marked_ground`).

**Phase F: the Marches, the Host lands and the endgame (28-55).** The
Marches, Ashen Dunes, Cinderfall, Ember Peaks, the Black Isles and
Gallowsport; ash and sand tiles; the Ember Deep and the Drowned Hold.
*Built 2026-11-30:* the Marches (Concord and Ember soldiers face each other,
with war hounds and deserters), the Ashen Dunes (desert: `SAND`), Cinderfall
(the Ember Host's town, with Host guards; volcanic: `ASH` and `LAVA`), Ember
Peaks, and the Black Isles as a third landmass with Gallowsport (free); the
Ember Deep (4 floors, 40-54, the Ashen Dragon) and the Drowned Hold (2
floors, 44-55, the Leviathan); twenty-six new creatures; burning, fire bolt
and fire rain, powder shot, the captain's rally and the siren's song. A
harbour master with more than one harbour abroad asks where to.

**Phases G and H: armies, then faction events and reputation**
(`docs/FACTIONS.md` section 10). *Built: G (3fc01746), H1 (dd48ebac),
H2 (695c73be).*

**Phase W: growing the world toward IAO's size** (owner, 2026-11-30).
*Built so far:*
- **Steps 1-3:** starting factions and renegades (FACTIONS 11), the
  IAO-style creation screen, and each starting city's training grounds
  (PLAN 7.3a).
- **Step 4:** the Mainland grows from 16 to **30 areas** (a 6x5 grid), 71
  maps in all. The new areas:
  - Hoarfell (snow, 30-36)
  - Wreckers' Strand (coast, 18-24)
  - the Fenlands (marsh, 18-24)
  - Scorched Steppe (plain, 31-38)
  - Icebound Strait (frozen coast, 40-46)
  - Highcrag (rock, 26-34)
  - the Dune Sea (desert, 34-40)
  - the Obsidian Coast (volcanic, 44-50), with the free town **Blackreach**
  - the Southern Reach (coast, 24-30)
  - Southwood (forest, 22-28), with the free town **Southwatch**
  - Ashfall Moor (moor, 36-42)
  - the Lava Fields (volcanic, 42-48)
  - the Cinder Coast (volcanic, 40-46)
  - the Burning Shore (volcanic, 46-50)

  The two new free towns are kept for exploring and sell the widest
  choice, with a smith.
- **Performance:** minds outside your zone decide every 20 ticks instead
  of 10 (they still move and fight every tick). With about 600 online,
  the whole world costs about 14 ms a tick headless. In the game, frames
  average 7 ms, and the worst is under 12 ms.

*Still to do in Phase W:*
- ~~Higher gear tiers~~ *Built (step 5):* 24 new items in two tiers,
  levels 20-25 and 35-38, for every class. They are small steps above the
  level 12 gear and below the armies' gear (Dawnblade I does 7-11):
  - Weapons: Knight's sword, Runed sword, Battle and Great axe, Assassin's
    and Shadow blades, Studded and Dragonbone cestus, Composite and War
    bow, Holy and Sanctified mace, Ash and Runed staff.
  - Armour: Full plate, Runed plate, Scale mail, Studded and Shadow
    leather, Silk and Archmage's robes, Great helm, Runed circlet, Kite
    shield.
  - Where they are sold: the first tier is spread over the faction and
    north towns; Southwatch has the whole first tier; Blackreach has both
    tiers.
  - `tools/compare_classes.gd` checks them at levels 25 and 38.
  - Saving now writes the file on a thread: the world is copied on the
    main thread (about 30 ms), and turning it into text (about 100 ms for
    the whole world) no longer stalls play.
- ~~More dungeons~~ *Built (step 7):* four new two-floor dungeons. 79
  maps in all, 38 of them dungeon floors:
  - the Rootdeep (Southwood, 22-30)
  - the Highcrag Mines (Highcrag, 28-34, silver)
  - the Sunken Tomb (the Dune Sea, 34-40)
  - the Obsidian Vault (the Obsidian Coast, 44-50, gold)

  Their last guardians are strong creatures of the place. **Bosses of
  their own** wait for creature design. *Built since (7106b073): the
  Rootwarden, the Stone Foreman, the Sand King, the Obsidian Matriarch.*
- ~~Creatures dressed by region~~ *Built (step 8):* the training grounds'
  creatures take a name and a tint by city (`Data.REGION_SKINS`), with
  the same template and strength everywhere:
  - Saltmere: Dock Rat, Marsh Wolf, Brinefang, Wrecker...
  - Cinderfall: Ash Rat, Ember Wolf, Blackmane, Scavenger...
  - Thornhold keeps the plain ones. The tint is laid over the sprite until
    the art pass.
- **The roster grown to 1,000 online:** waits. With 600 online the world
  costs about 14 ms a tick headless; 1,000 would need far zones stepped
  less often first (PEOPLE 7).

### 5.1 Tests each phase must add

- World integrity: every area in `world.json` has a file; grid neighbours
  are joined both ways along open edges; every crossing, entrance and
  stair is reachable from the entry point; every floor reachable from its
  entrance; no exit tile holds a creature.
- Bands: every creature is inside its area or floor band; each floor's band
  starts above the floor before it; coasts sit below their inland
  neighbour.
- Towns: each town has a safe zone with its listed services; no hostile
  creature spawns inside it.
- Isle: experience stops at the level cap there; dying there keeps every
  item; the harbour sets the home town and moves the character.
- Waking: dying anywhere on the Mainland wakes the character in the home
  town.
- UI (robot): the minimap names every neighbour; crossing an edge shows
  the banner; the World tab shows visited areas and `?` for neighbours; the
  Dungeon tab lists floors and draws only reached ones; the quest arrow
  points at the goal; all of it by keyboard.

---

## 6. Questions for the owner

1. *Answered: the Isle cap is 15, as in IAO.*
2. Should the Isle's creatures give less experience (IAO gives a quarter,
   because the tutorial steps give most of it)? Proposed: no, until the
   tutorial quests exist. *They exist now (13cbc0c8): still open.*
3. Should all bankers share one vault, or one per town?
4. Should town names be known from the start (as on a map bought on the
   Isle), or hidden until visited?
5. The names in section 2 are placeholders of ours. Keep, or rename?
6. *Answered: factions as in IAO, designed in `docs/FACTIONS.md`.*
