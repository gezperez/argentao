# Working in parallel: who builds what, and where

Written 2026-12-01, at commit `198d5f3`. Several sessions work on this
project at once, in the same folder. This file says which lines of work can
run side by side, which files each one owns, and what each one builds.

Read section 1 and 2 whatever your line is. Then read only your own line
in section 3.

## 1. The lines of work

### Where it stands (2026-12-03, end of round)

**Added 2026-12-03:** `docs/TWEAKS.md` (R1 to R5), small rule changes built in
GDScript before ENGINE E4. Built by the Engine line after SV2 (owner: two
sessions only, Engine and Server; the Server line does SV4 meanwhile). R3 and R4
touch `sim/world.gd`, which the Server line rewrites in SV2: agree the
functions first, or build after SV2.

The owner closed the round on 2026-12-03: each line finishes its step,
lands everything on main, and waits. No new steps start until the owner
plans the next round. Every finished branch is in main (`more-tests`,
`maps-thornhold`, `maps-thornhold-tests`, `line-a-city`); three still wait:

| Line | What it does | Its plan | State |
|---|---|---|---|
| **Speed** | the fixes and speed steps | `docs/FIXES.md`, `docs/SPEED.md` | done to S7c; session closed. S8 next; S9, S10 need the owner |
| **Balance** | the journey and the class numbers | `docs/BALANCE.md`, `docs/PLAN.md` 5 | P3 done; session closed. P1, P2, P4 waiting, P5 not started |
| **Gear art** | the art of every worn item | `docs/GEAR_BUILD.md`, the `gear-art` skill | the build list A to Z done. Branch `gear-art-samples`: mounts (and wargs) and the Shoal props, waiting for the owner |
| **A. Gear in the game** (the view) | `view/main.gd`: glows, icons, spell pictures, screens | section 3.A here | done: spells S4, S5 pictures, the Thornhold district rows, the loot pile. Next: mounts in the view, after the owner's yes on the mount art |
| **B. World and creature art** | tiles, walls, water, props | section 3.B here | branch `world-river`: bridge and ford pieces, waiting for the owner |
| **C. More rule tests** | tests for thinly covered rules | section 3.C here | done, in main |
| **Maps** | towns, land, dungeons | `docs/MAPS.md` | done to step 7's sea places, in main. Next and open questions: MAPS 14 |
| **Rules** (items, classes, spells) | rule steps in their own worktrees | `docs/ITEMS.md`, `docs/CLASSES.md`, `docs/SPELLS.md` | C0b, C0c and the outline table in main (92802928); session closed. Next: the class steps C1 on, after the owner's order; SPELLS S6 waits for CLASSES C4 |
| **Design** (the coordinator) | sessions, merges, open decisions | `docs/DECISIONS.md` | session closed 2026-12-03; every line's work is in main or on a waiting branch. The owner plans the next round from DECISIONS 37 to 56 |

**The next round (owner, 2026-12-03): performance and server mode first,
then the rest.** Its plan is `docs/SERVER.md`: the file split, S8 and S9,
then the seam, many players, accounts, the network and a cloud server
(steps SV1 to SV8). The rule plans wait behind it. **Re-planned the same
day in `docs/ENGINE.md`:** the whole simulation goes to C++ (line Engine:
G1 to G3, E0 to E11) beside line Server (SV1 to SV8); S8 is dropped and
S9 is ENGINE E3; rule changes wait for the flip (ENGINE E9).

Each plan starts with a "Where it stands (2026-12-03)" section: what is
done, the next steps and the open questions. `docs/DECISIONS.md` gathers
every open question in one place.

### How it was set up (2026-12-01)

The first table, kept for the history:

| Line | What it does | Its plan | State |
|---|---|---|---|
| **Speed** | the fixes and speed steps | `docs/FIXES.md`, `docs/SPEED.md` | running: on SPEED S2 |
| **Gear art** | the art of every worn item, batch by batch | `docs/GEAR_BUILD.md`, the `gear-art` skill | running: batch A |
| **A. Gear in the game** | glows, bag icons, slot frames | section 3.A here | free to start |
| **B. World and creature art** | tiles, walls, water, creatures in the new style | section 3.B here | free to start |
| **C. More rule tests** | tests for thinly covered rules | section 3.C here | free to start |
| **Design** | open decisions, plans | `docs/DECISIONS.md` | the planning session |

**Waiting, not to be started yet:** `docs/ITEMS.md` steps I1 to I3,
`docs/CLASSES.md` step C0, `docs/SPELLS.md` step S0. They change rules in
`sim/world.gd` and `sim/entity.gd`, where the Speed line is rewriting every
timer (SPEED S2, about 190 places). Start them only after the commit
"SPEED S2" is in `git log`, and then each in its own worktree.

## 2. Rules for sharing one folder

1. **Files have owners.** Edit only the files your line owns (the table
   below). If you believe you must change another line's file, stop and
   tell the owner what and why.

   | Files | Owner |
   |---|---|
   | `sim/` (all of it but the map builder below), `tests/base.gd`, the existing `tests/test_*.gd`, `tools/ai_bench.gd`, `tools/same_world.*`, `tools/balance.gd`, `tools/playtest.gd` | Speed |
   | `tools/gear_recipes.py`, `assets/gear/<slot>/`, `docs/gear/`, one `"gear"` key per item line in `sim/data.gd`, and `tools/world_props.py` (the small, yard, dungeon and land props: it imports `world_art`, never the reverse, and exposes `PROPS_EXTRA`, which line B's index writer merges into `assets/world/props/`) | Gear art |
   | `view/main.gd`, `view/art.gd`, `tools/gear_art.py`, `tools/gear_preview.gd`, `tools/frame_probe.gd`, `assets/gear/aura/`, `assets/gear/icon/`, and one `"aura"` key per item line in `sim/data.gd` | A |
   | `tools/world_art.py`, `assets/world/` (tiles, walls, trees, buildings, the first props, and the indexes it writes), `docs/world-art/` | B |
   | `maps/`, the map builder (`sim/world_spec.gd`, `sim/map_gen.gd`, `sim/dungeon_gen.gd`, `sim/map_loader.gd`, `sim/game_map.gd`, `sim/props.gd`), `docs/MAPS.md` (owner, 2026-12-02) | Maps |
   | `tools/journey.gd` and `docs/BALANCE.md` | Balance |
   | Rule steps of `docs/ITEMS.md`, `docs/SPELLS.md`, `docs/CLASSES.md` | built in their own worktrees, merged into main by fast-forward on the owner's yes |
   | `tests/test_town.gd` (new) and its one line in `tests/run_tests.gd` | C |
   | `docs/*.md` plans | Design; each line may edit its own plan's notes |

   `tools/gear_sample.py` is the drawing library. Gear art and A may **add**
   to it (a new form, a new material); nobody changes what is there without
   telling the others, because every stored frame depends on it.

2. **`sim/data.gd` is shared by three lines.** Each may touch only its own
   key on an item's line (`"gear"` for Gear art, `"aura"` for A). Never
   reformat, reorder or re-indent anything in that file. Commit such an
   edit soon after making it.

3. **Never use `git stash`, `git checkout -- <file>`, `git reset --hard` or
   `git clean`.** Other sessions have uncommitted work in this folder and
   these commands would take it. (The Speed line's `tools/same_world.sh`
   stashes `sim/` for a few seconds and puts it back; that is its own
   affair.)

4. **Commit only your own files, named one by one.** Never `git add -A`,
   `git add .` or `git commit -a`. Before committing, run `git status
   --short` and check that every file you are about to commit is yours.
   Commit when the owner of the project said you may; never push unless
   told.

5. **If a file you own shows changes you did not make,** stop and say so.
   Do not overwrite them.

6. **A test that fails in a file you do not own is not yours to fix.** Say
   which test and why you think it failed. The Speed line is mid-change:
   its tests may be red for a while through no fault of yours. Judge your
   own work by the tests your line names.

7. **The machine is shared.** The Speed line measures tick times and other
   sessions make them noisy. Do not run long loops of rendering or many
   game windows at once. If asked to pause while it measures, pause.

8. **Everything drawn is ours.** No other game's images, shapes or colours
   (`docs/ART.md` 4.0).

## 3. The free lines

### 3.A Gear in the game

What the Gear art line produces is the worn figure. This line makes the
rest of an item show: its glow, its picture in the bag, and its line.

Read first: `docs/GEAR_ART.md` sections 2a, 6 and 7; `view/main.gd`
functions `_draw_actor`, `_draw_gear`, `_gear_textures`, `_add_slot`;
`tools/gear_art.py` whole; `tools/gear_preview.gd` whole.

**A1. Glows in the game.**

- Data: an item may carry `"aura": {"shape": "<shape>", "colour":
  "<rrggbb>"}`. Shapes: `light`, `burst`, `bubble` (GEAR_ART 6.1).
- Art: three grey pictures, one per shape, written by a new command
  `python3 tools/gear_art.py auras` into `assets/gear/aura/<shape>.png`.
  The shapes exist as code in `glow()` of `tools/gear_sample.py`; draw each
  in white on clear, about 72 by 96 pixels, so the view can tint it.
- View: in `_draw_gear`, before the figure's parts, for each of the
  weapon and the shield (only those two slots carry a glow, GEAR_ART 6.2)
  whose item has an `"aura"`: draw its picture behind the figure, tinted
  with the item's colour, with additive blending (a `CanvasItemMaterial`
  with `blend_mode = BLEND_MODE_ADD` on a child node, or
  `RenderingServer` calls; read how the meditation aura is drawn in
  `_draw_meditation` and reuse its way if it adds light). Two at most, the
  larger first.
- Movement: the burst turns slowly, the bubble's picture drifts (a small
  offset that cycles), the light pulses in strength. Drive all three from
  `world.tick` and the frame time so they are smooth, and so two
  characters do not pulse in step (offset by `e.id`).
- A glow shows only when the character is drawn from gear frames.
- To try it: put an `"aura"` on `steel_sword` and on `kite_shield`
  **in your working copy only**, run the preview, look, then decide with
  the owner which real items get one. Do not commit test auras.
- Preview: `tools/gear_preview.gd` already saves pictures; they must show
  the glow. Add one more column to its sheet if the glow is cut off.
- Checks: a rule test is not needed (no rule changes). The view must not
  slow down: measure a frame before and after with a glowing character on
  screen (`docs/VIEW.md` section 1 says how it was measured; add its step
  V0, the timers behind `FRAME_PROF=1`, as part of this step).

**A2. Bag icons from the recipes.**

- Tool: a new command `python3 tools/gear_art.py icon <slot> <look>`
  writes `assets/gear/icon/<slot>_<look>.png`, 32 by 32: the piece alone,
  seen from the front, centred and as large as fits (GEAR_ART 7). Render
  the look's front-facing standing frame on the tall body, cut to its
  bounding box, and scale it down by a whole number or place it as is; a
  weapon is turned onto a diagonal. Add `icons` to do every look that has
  frames.
- View: in `_add_slot` and the two other places that load `"item_" + id`
  (search `_art.texture("item_"`), prefer the gear icon when the item has a
  `"gear"` look and the icon file exists; else the old icon. One small
  helper, `_item_icon(item_id)`, used in all three places.
- Check: the robot's checks that read icons (search `tools/playtest.gd`
  for `icon`) still pass; if one compares pixels of an old icon, tell the
  Speed line, which owns that file.

**A3. The item's line on its slot.**

- A thin frame round an inventory or worn slot shows the item's line
  (GEAR_ART 7): none for sold, brass for crafted, the creature's colour for
  dropped, the boss's colour for boss gear, the side's colour for army
  gear.
- The line is not in the data yet (`docs/ITEMS.md` I2 adds `"source"`).
  Until then: army items (`"army"` key) get their side's colour; everything
  else no frame. Write the code so it reads `"source"` when it appears.

**A4. Poses the frames lack (only if the owner asks).** Striking and
casting frames (GEAR_ART 8.3). This changes `tools/gear_sample.py`'s
poses and every stored look must be rendered again, so agree it with the
Gear art line first.

Done when: a character with a glowing sword walks in the real game with
its glow behind it in all four directions; the bag shows the new icons for
items that have looks; the frame measurement is no worse than before by
more than 0.3 ms.

### 3.B World and creature art

The characters are now pixel art; the ground, walls and creatures are
still the older smooth art. This line brings them to the same style.

Read first: `docs/ART.md` sections 2, 3 and R4, R5; `docs/GEAR_ART.md`
sections 2a, 3 and 4 (the same art line applies: light from the upper
left, materials in seven tones, dither on hard things, smooth on skin and
fur); `tools/gear_sample.py` (reuse its forms, materials and `render`);
how tiles and creatures are drawn in `view/main.gd` (`_draw_tile`,
`_tile_texture`, `_draw_actor`) **without changing it**.

**B0. A sample sheet, and stop.** One picture,
`docs/world-art/sample.png`, made by a new tool `tools/world_art.py`:

- ground: grass, cobbles, dirt, sand, each in four variations, shown
  tiled 6 by 4 so the repeat can be judged;
- a wall, water (two frames of movement), a tree and a pine;
- three creatures at their true size, facing down, right and up: a wolf, a
  skeleton and a spider, drawn with the same forms method, friendly-simple
  like the characters (plain dark eyes, no detailed faces);
- one of the gear line's characters standing on the grass beside the wolf,
  for scale and to judge that they belong together.

Tiles are 32 by 32. Creatures use a frame large enough for them; say what
size you chose and why. Show the owner. **Nothing else starts until the
owner says yes to the sample.** Expect two or three rounds.

**B1. Tiles.** Every tile id the game draws (`sim/tiles.gd`), with
variations, into `assets/world/`. They are not used by the game yet.

**B2. Creatures.** One recipe per creature shape (four-legged beast,
biped, spider, serpent, drake, blob), with colour and size variants for
the 127 entries of `Data.NPCS`, four directions, standing and two walking
frames. Bosses larger.

**B3. Into the game.** Switching the game to the new files is a change to
`view/main.gd` and `view/art.gd`, which line A owns. When B1 is approved,
tell the owner; that step is planned then, not now.

Done for now when: the sample is approved and B1 is drawn and listed.

### 3.C More rule tests

The rule tests are thin outside combat: 28 tests for combat, 5 for people,
6 for factions. This line adds tests for rules that have none. It finds
bugs; it does not fix them.

Work in your own worktree so a half-written test never breaks another
session's run:

```bash
git worktree add -b more-tests ../argentao-tests HEAD
```

Read first: `tests/base.gd` (helpers; do not edit it), `tests/test_factions.gd`
and `tests/test_data.gd` as models, `docs/PLAN.md` section 4 (how tests
are written here).

Write `tests/test_town.gd`, group `town`, registered with one line in
`tests/run_tests.gd`. One test function per rule area; each check says in
plain words what it proves. Find the rule's code by searching `sim/world.gd`
for the section named:

| Area | Section of `sim/world.gd` | What to prove |
|---|---|---|
| The bank | "bank" | deposit and withdraw move gold exactly; never below zero; banked gold survives death; a town that will not serve you will not bank for you |
| Buying and selling | search `func try_buy`, `try_sell` | prices follow `Combat.buy_price` and `sell_price`; a full bag refuses; an item marked `no_sell` cannot be sold; a bundle gives its count |
| Healing for gold | search `_heal_for_gold` | the price is one gold per two health missing; nothing is charged at full health; too little gold changes nothing |
| Armies and ranks | "armies" | joining needs the level and points; rank gear is given once; leaving and rejoining follow the rules in `docs/FACTIONS.md` 5 |
| The law | "sides and the law" | striking your own side makes you a renegade; a pardon costs what the Keeper says and takes its time; safe mode stops the blow |
| The harbour | search `_harbour` | a ticket costs its price by route (`Data.TICKET_PRICES`); arriving puts you on a free tile; no ticket without the gold |
| Quests | "quests" | each kind (kill, fetch, visit) completes and pays once; a quest of the other side is not offered |

Rules:

- Do not test timers or cooldowns (`move_cd`, `attack_cd` and the like):
  the Speed line is renaming them and such a test would break on merge.
- A check that fails because the game is wrong is a **finding**. Leave the
  check out of the committed file (the suite must stay at 0 failures) and
  list it in your report with the exact case, what happened and what the
  rule says should happen.
- Run only your group while working: `TESTS=town godot --headless --path .
  --script res://tests/run_tests.gd`. Before reporting, run `TESTS=quick`
  once in your worktree.

Done when: the seven areas have tests, the group passes, and the findings
are listed. The owner decides when the branch is merged.

## 4. Starting prompts

**Line A:**

```text
Read docs/PARALLEL.md sections 1 and 2, then 3.A, and build line A (gear in the game): step A1 first. Other sessions are working in this folder: follow the file ownership table exactly, never use git stash, and commit only your own files by name. Show me the real-game picture of a glowing character before you go on to A2. Do not commit test auras. Do not push.
```

**Line B:**

```text
Read docs/PARALLEL.md sections 1 and 2, then 3.B, and build step B0 only: the world and creature sample sheet. Other sessions are working in this folder: touch only tools/world_art.py, assets/world/ and docs/world-art/, never use git stash. Show me the sample and wait for my answer. Do not commit or push.
```

**Line C:**

```text
Read docs/PARALLEL.md sections 1 and 2, then 3.C, and build line C (more rule tests) in its own worktree as that section says. Do not edit anything under sim/ or tests/base.gd. When the seven areas are tested, report the findings and wait. Do not merge or push.
```
