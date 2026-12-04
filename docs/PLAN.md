# IridiumAO: plan and handoff

This file is written for an agent picking the project up cold. It says what
exists, how to work in it without breaking it, what the owner wants, and what
to build next, in order, with enough detail to implement. Read sections 1 to 4
before changing anything.

Brought up to date 2026-12-03 at `61fe7574` (SPLIT D1). It is a handoff:
short, with a pointer to the plan that holds each detail. The sections below
"Where it stands" (1 to 9) were written earlier and are still right unless
they say otherwise; each plan's own "Where it stands" beats this file.

## Where it stands (2026-12-03, Server, Engine and Client lines running)

**The name.** The game is **IridiumAO** (visible name only, owner
2026-12-03). Everything internal stays `argentao`: the repository, the
`ARGENTAO_DATA` variable, Docker names, file names, and Godot's
`app_userdata/` folder (still `Argentao` for older data, `IridiumAO` for the
new one). Anything new that a player reads says IridiumAO.

**The round.** Performance and server mode first, built by three lines in
their own worktrees, merged by a coordinator into `server-round` and from
there to `main` after a full run: the **Engine line** (`docs/ENGINE.md`),
the **Server line** (`docs/SERVER.md`) and the **Client line**
(`docs/CLIENT.md`). `docs/PARALLEL.md` says who does what and how they
merge; `docs/DECISIONS.md` holds every question and the owner's answers
(open ones only there).

**Done, with its plan:**
- Earlier lines, all finished: AI (`docs/AI.md`), Fixes, Speed S0 to S7c,
  Balance B0 to B6 and P3, Items I1 to I8, Spells S0 to S5, Classes C0 to
  C0c, Maps to step 7, gear art A to Z, the file split (`docs/SPLIT.md` W1
  to W7 and M1 to M5).
- Small rule changes (`docs/TWEAKS.md`): R1 to R7 built (no creature glow,
  race in the shield block, shields block missiles, creatures at random
  spots, starting kits, nobody swaps tiles, everyone blocks).
- Server (`docs/SERVER.md`): SV1 to SV8 built: the `GameLink` seam
  (`sim/link/`), many players in one world, zones that stand alone, accounts
  and saves, the network (WebSocket, `server/`), the headless server and
  admin channel, the online client (`view/online.gd`), hardening (limits,
  name filter, forged-intent checks, password reset by mail, backups,
  TLS through a reverse proxy: `docs/DEPLOY.md`). CL2 ("update needed",
  `sim/link/versions.gd`, UPDATE_NEEDED 39). The client ships no `server/`:
  the rules the screen checks are `sim/link/account_rules.gd`.
- Engine (`docs/ENGINE.md`): G1 to G3 (full orders, one dice place, dump and
  recording), E0 toolchain (`engine/` plain C++20, `native/` the
  GDExtension, `tools/build_native.sh`), E1 content as `content/*.json` read
  by both engines, E2 and E3 (zones, space), E4 and E4a (combat formulas,
  recording replay), E4b begun (effects and timers). Rules are frozen in
  GDScript except fixes; the port copies them.
- Client (`docs/CLIENT.md`): CL0 to CL7: the macOS app, signed update list,
  content updates without reinstalling, whole-app updates with rollback,
  the update screen and its tests.
- Testing (`docs/TESTING.md`): test by what changed (`tools/test_changed.sh`,
  `tools/robot_changed.sh`), shorter long tests, shards by measured time,
  one heavy run at a time (`tools/heavy_lock.sh`), a tree that passed is not
  tested again. A full `tools/test_all.sh` takes about a minute.
- Polish (`docs/POLISH.md`): section 6 done (bugs, flakes, stale docs) and
  PO20 (the view calls the pure `sim/link/rules.gd`); the rest waits for
  after the port.

**Next, in order (owner's round):**
1. Engine: E4b onward to the flip (its "Where it stands" and the order near the end of `docs/ENGINE.md`).
2. Server: the browser spike and hosting need the owner's choices first
   (`docs/SERVER.md` section 6).
3. Then FACTIONS 12, CLASSES C0d and the new classes, chests, art, and
   `docs/POLISH.md` (sound, title screen, key rebinding, signed app, chat,
   friends, trading, night).
4. Waiting on the owner: Balance P1, P2, P4; Speed S8 to S10; AI A8, A9;
   mounts in the game (art accepted, MOUNTS M4 on); `world-river`.

**Open problems** (section 6): 5 (mainland balance: BALANCE P4), 6 (README
keys), 7 (`assets/` size), 28 (a robot flake that did not show again).

**Open questions for the owner:** only in `docs/DECISIONS.md`.

---

## 1. What this is

A single-player, top-down, tile-based fantasy RPG for macOS on Apple Silicon,
built with Godot 4.7 in GDScript. It belongs to the genre that grew out of the
open-source Argentum Online lineage: grid movement, real-time melee and
spells, skills that rise by use, classes and races, gathering and crafting,
a town that is a safe zone.

Repository: `~/Apps/argentao`, remote `github.com/gezperez/argentao` (public),
branch `main`.

## 2. Ground rules from the owner

These are decisions already made. Do not reopen them.

1. **Everything in the game is original.** Names, creatures, items, numbers,
   maps, art, music and interface art are ours. System *ideas* from the genre
   are fine to use (how drops, classes, skills or trades work). Do not copy
   another game's item lists, creature lists, stats tables, maps, sprites,
   interface skin or name. The owner uses a specific commercial game as a
   *taste reference* (what they like), not as a source to copy.
2. **The taste to aim for:** near-black surfaces, one warm brass accent,
   serif headings, framed panels, darker and richer art. See 5.9.
3. **Interface layout is fixed** (owner supplied a reference): message console
   and minimap across the top, game view below, full-height side panel on the
   right, quick-slot bar along the bottom of the view. See 5.9.
4. **Keyboard first.** The owner plays with as little trackpad as possible.
   Every feature must be fully usable from the keyboard. The mouse must also
   keep working.
5. **Melee classes matter most** to the owner (Warrior, Gladiator, Paladin).
   Test and tune those first.
6. **Experience rule:** a creature always gives its full experience, at any
   character level. Progress slows only because each level needs more
   experience than the last. Do not add level-difference penalties.
7. **Commit or push only when the owner says so.** End commit messages with
   `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>` (use your own
   model's line if the harness gives you one). The remote is public.
8. Do not download files or install software without the owner's OK.

## 3. Project snapshot

### 3.1 Run, test, tools

```bash
godot --path ~/Apps/argentao                                              # play
tools/test_all.sh                                                          # every rule test, all cores (~1 min); tools/test_changed.sh picks by changed files
TESTS=ai godot --headless --path . --script res://tests/run_tests.gd      # one group or test while working (seconds)
TESTS=quick godot --headless --path . --script res://tests/run_tests.gd   # all but the 3 slow tests (~45 s)
godot --path . --script res://tools/playtest.gd                           # play-test robot (needs a window, ~4 min)
PLAYTEST_ONLY=teams godot --path . --script res://tools/playtest.gd       # one section (with the one that makes its character), ~1 min
PLAYTEST_ONLY=cleric PLAYTEST_REPEAT=5 godot --path . --script res://tools/playtest.gd   # a flow 5 times over, for flaky checks
godot --headless --path . --script res://tools/balance.gd                 # class vs creature duels (BALANCE_CLASSES=warrior,gladiator to narrow)
godot --headless --path . --script res://tools/compare_classes.gd         # melee balance targets (section 5.10); exit 0 = all met
godot --headless --path . --script res://tools/ai_bench.gd               # AI speed: full world, 2,400 ticks (~1 min); exit 0 = within budget
godot --headless --path . --script res://tools/build_maps.gd              # regenerate maps/*.json
python3 tools/make_art.py && godot --headless --path . --import           # regenerate art and sounds
```

What to run for a change: `tools/test_changed.sh` picks the test groups from
the files you changed (the full suite for anything in `sim/` or `content/`),
`tools/robot_changed.sh` the robot sections (`docs/TESTING.md` has the
table). `tools/test_all.sh` is the full suite (about a minute, every core),
`tools/robot_all.sh` the full robot; both queue behind one lock so only one
heavy run goes at a time on this Mac. `tools/same_world.sh` proves a change
left the game as it was. Compare speed with `tools/bench_compare.sh`.

### 3.2 Layout

| Path | What it holds |
|---|---|
| `sim/world.gd` | The game simulation (about 5,500 lines, with the parts below split out). No nodes, no rendering. |
| `sim/bank.gd`, `armies.gd`, `quests.gd`, `travel.gd`, `crafts.gd`, `towns.gd` | Parts of the world's rules moved out of `sim/world.gd` by `docs/SPLIT.md` W1 to W6: the bank; armies and faction points; quests, talk and the bestiary's records; harbours, horses and tickets; gathering, crafting, meditation and hiding; living towns. Static functions taking the world as `w`; the world keeps a one-line forward for each one the view, tests or tools call. The player's team (W7) is at the end of `sim/ai/group.gd`. |
| `sim/combat.gd` | Pure formulas: hit, evasion, damage, armor, stab, bane, resist, prices, experience. |
| `sim/data.gd` | All content tables: `NPCS`, `ITEMS`, `SPELLS`, `CLASSES`, `RACES`, `QUESTS`, `RECIPES`, `SHOP`, constants. |
| `sim/entity.gd` | One actor (player or creature) and its save/load. |
| `sim/world_spec.gd` | The world layout: areas, towns, creatures, dungeons and floors. The one place to edit the world. |
| `sim/game_map.gd`, `map_loader.gd`, `map_gen.gd` (areas), `dungeon_gen.gd` (floors), `tiles.gd` | Maps: grid, JSON files, generators, tile ids. |
| `sim/link/` | The seam between the screen and the world (`GameLink`: `LocalLink` in process, `NetLink` over a WebSocket), the wire format, `rules.gd` and `account_rules.gd` (pure helpers the screen shares), `versions.gd`. Pure, no nodes. |
| `server/` | The headless game server: accounts and saves, the network, limits, admin channel, mailer. Never shipped in the client. |
| `content/*.json` | The game tables as data (`sim/data.gd` loads them through `sim/content.gd`; the C++ engine reads the same files). |
| `engine/`, `native/` | The C++ port: `engine/` plain C++20 with no Godot headers, `native/` the GDExtension. Built by `tools/build_native.sh`; skipped by the tests when not built. |
| `deploy/`, `docs/DEPLOY.md` | Reverse-proxy example, backup and restore scripts, hosting notes. |
| `view/main.gd` | Renderer, input, interface (about 5,000 lines). Holds no game rules. |
| `view/map_screen.gd`, `actors.gd`, `ground.gd`, `creation.gd`, `interface.gd` | Parts of the view moved out of `view/main.gd` by `docs/SPLIT.md` M1 to M5: the map screen and minimap; characters, creatures' gear, glows and auras; tiles and ground; character creation; building the interface. Static functions taking the main scene as `main`. |
| `view/art.gd`, `view/overlay.gd` | Asset lookup by logical name; a paint-callback Control. |
| `tests/run_tests.gd` | Headless rule tests: the runner (TESTS, TEST_SHARD). |
| `tests/test_*.gd` | The rule tests, one file per group (combat, items, world, factions, people, ai, save), each listing its tests in `TESTS`. Helpers in `tests/base.gd`. |
| `tools/test_all.sh`, `test_changed.sh`, `robot_all.sh`, `robot_changed.sh`, `same_world.sh`, `heavy_lock.sh` | The test runners (see 3.1). |
| `tools/playtest.gd` | Robot that plays the real game through real input. |
| `tools/balance.gd`, `build_maps.gd`, `make_art.py` | Simulator, map builder, art and sound generator. |
| `maps/*.json` | One file per area (96x96) and per dungeon floor (48x40), plus `world.json`, the index the game loads. Built by `tools/build_maps.gd`. |
| `assets/` | Generated PNGs and WAVs (about 930 images) plus Godot `.import` files. |

### 3.3 Invariants. Breaking these breaks the project.

- **The simulation is node-free and deterministic.** `sim/` never touches the
  scene tree, time, or input. It advances in fixed ticks, 20 per second
  (`World.TICKS_PER_SECOND`), from one seeded `RandomNumberGenerator`.
  Same seed and same calls give the same world. A test asserts this.
- **The view holds no rules.** It calls `world.try_*` and draws state. If you
  find yourself computing damage or prices in `view/`, move it to `sim/`.
- **The view drains `world.events`** each frame for sounds, floating text and
  console lines. New feedback goes through events.
- **Only the zone the player is in is simulated.** `world.map`, `entities`,
  `occupancy`, `ground` always point at that zone (`_use_zone`).
- **Saves are JSON.** Every number comes back as a float: cast with `int()`
  in `from_dict`. Tests check integer round trips.
- **No `class_name`.** Scripts reference each other with `preload` constants,
  so headless `--script` runs work without an editor scan.
- **GDScript typing:** do not use `:=` on values read from dictionaries or
  untyped calls; give an explicit type or leave it untyped.
- **Content is data.** A new creature, item, spell, class, race, quest or
  recipe is an entry in `sim/data.gd`, a sprite or icon in
  `tools/make_art.py`, and tests. `test_roster` and `test_item_rules` check
  every table entry automatically.

### 3.4 Uncommitted work

Last push: `fe63050`. Uncommitted on top of it: skills start at 0 and are
earned by practice, capped by level (5.4); max level 50; Resistance's level
term; creation skill points removed; creature fighting skills rescaled;
both balance tools train only the skills a class uses; level 1 field rats
and ground beetles; difficulty rings around the single overworld
(`GameMap.regions`, `test_regions`), which `docs/WORLD.md` Phase A replaces.
Ask the owner to push before starting large work, so there is a clean base.
(2026-12-03: all of this is committed; nothing listed here waits.)

## 4. How to work here

### 4.1 Three kinds of test, and what each can see

1. **Rule tests** (`tests/test_*.gd`, run by `tests/run_tests.gd`): fast,
   headless, exact. Every rule change needs one. They cannot see the screen
   or input. While working, run the group you touch (`TESTS=ai`, seconds);
   before a commit, `tools/test_all.sh` (all of them, ~35 s). A new test
   goes in its group file's `TESTS` list (a test not listed never runs).
   Three tests are slow because they run the whole world for thousands of
   ticks (`SLOW` in the runner); building the world is only 0.4 s of it,
   so they are run in parallel rather than from a saved world.
2. **Play-test robot** (`tools/playtest.gd`): opens the real game and drives
   it with key presses and clicks, checks game state, reads screen pixels,
   saves screenshots. It finds what rule tests cannot: layout, controls,
   stale drawing. Run it after every interface change.
3. **Balance simulator** (`tools/balance.gd`): every class against every
   creature at three levels of character. Run after number changes. Its gear
   lists are out of date for newer items; update them when you next use it.

### 4.2 Lessons already paid for

- **ImperiumAO first.** The owner prefers ImperiumAO's design to Argentum
  Online's wherever they differ (2026-11-30). Its public manual,
  `manual.imperiumao.com.ar`, documents classes, spells, crafts, the full
  bestiary (level and home zone of each creature), the starting island and
  a damage calculator. Read it before designing a system; take structure,
  never names or numbers. `docs/WORLD.md` opens with what the world takes
  from it.
- **The genre's own logic is open source.** For formulas IAO does not
  document, Argentum Online's server is AGPL-3.0 at
  `github.com/ao-libre/ao-server` (`Codigo/*.bas`, Latin-1 VB6). Read it to
  understand a mechanic (how a skill rises, how a roll works), then design
  ours; never copy its tables, names or numbers. A sparse, shallow clone of
  `Codigo` is about 3 MB. ImperiumAO's own client is closed: its terms forbid
  taking it apart.

- **Measure before explaining.** Several wrong diagnoses here came from
  guessing. When a check fails, print the state at the moment of failure
  (who is on the tile, which keys are down, the game's log) before changing
  code.
- **Frames are not game time.** The display refresh rate changes how many
  ticks pass per frame. The robot must wait on game state
  (`wait_until(func(): return p.cast_cd == 0)`), never on a frame count.
- **A held key can move two tiles.** Walking helpers re-plan every step and
  confirm arrival after the character has stopped.
- **Painted interface must be told to redraw.** `_chrome` and `_overlay` are
  drawn by callbacks; `_process` calls `queue_redraw()` on both. Forgetting
  this froze the bars, gold and experience on screen while the rules were
  fine. Any new painted layer needs the same call and a robot check that
  reads its pixels.
- **A robot screenshot can be stale** if the window is hidden; the robot
  forces a draw before reading pixels (`screen_image()`).
- **Robot clicks are delivered in one step** (`root.push_input`) so the real
  mouse cursor cannot interrupt them.
- **Check that a check can fail.** A new check that passes first time proves
  little. Run it against the unfixed code when you can.
- **Do not leave orphan nodes.** A `Control` created and never added to the
  tree leaks and prints a shutdown warning.
- **Quitting:** the game stops audio and waits 0.3 s of real time before
  quitting, or the audio thread reports a leak. Forced quits in tests
  (`--quit-after`) print a harmless leak notice.

### 4.3 The robot's liberties

On parts that test controls, it tops the character's health up so a stray
creature does not turn a menu test into a survival test (`top_up`,
`wait_until(..., keep_alive)`). The Warrior and Gladiator campaigns turn this
off and must survive on their own. Keep that distinction.

## 5. What exists today

### 5.1 World
Built by `docs/WORLD.md` Phase A: four areas on the world grid (Valemoor,
the start town; Southfields; Greywood; Thornhold, a second town) joined by
gates and roads, and three dungeons (the Old Cellars and Spider Hollow with
two floors, the Sunken Crypt with one for now). Every map has a level band
its creatures stay inside. Towns are safe zones hostile creatures cannot
enter and nobody can fight in. Creatures never stand on exit tiles. Dying
drops a tenth of carried gold on the spot and wakes the character in the
last town it walked into (`entity.home_zone`). `world.visited` records the
maps the character has set foot on. Loot falls on the ground and expires
after five minutes.

### 5.2 Characters
Eight classes (`wanderer`, `warrior`, `mage`, `rogue`, `cleric`, `paladin`,
`hunter`, `gladiator`), five races (`human`, `elf`, `dwarf`, `halfling`,
`orc`), five attributes from a base of 18, and a name. **Every skill starts
at 0 for every class** (owner's rule); there are no creation skill points.
Class `mods` multiply attack power, damage, evasion, shield use and ranged.
Health and mana come from class plus constitution and intelligence.

### 5.3 Combat (all in `sim/combat.gd`)
- Hit chance = 50% + (attack power - evasion power) x 0.4% + level gap,
  clamped 10..90%. Level gap = (attacker level - defender level) x 1%,
  capped at plus or minus 10% (`LEVEL_GAP_*`): being above a creature makes
  your blows land more and its blows miss more; a higher-level boss lands
  more on you. Owner's request. Experience is not affected (rule 2.6).
- Attack power = weapon skill, plus agility x tier (tier 0 below skill 31,
  then 1, 2, 3 at 31, 61, 91), times the class modifier, plus 1 per level
  above the first (`LEVEL_POWER`). Evasion power gets the same level term.
- Damage = (3 x weapon roll + weapon max / 5 x (strength - 15) + own roll)
  x class modifier.
- Armor absorbs a random amount in its min..max range; one blow in six lands
  on the head (helmet), the rest on the body (armor + shield). Minimum 1.
- Shield block: a blow that would land is stopped. Chance = (5% + Shields x
  0.2% + (level - 1) x 0.2%) x the class's `mods.shield` (planned, TWEAKS
  R2: x the race's `block`, dwarf 1.10 to halfling 0.90; R3: arrows and
  thrown weapons can be blocked too, spells not), capped at 40%
  (`BLOCK_*`). Every blow taken with a shield up trains Shields. Shields no
  longer add to evasion. Owner's request, same shape as paralysis. Before
  this, a block only relabelled a blow that had already missed and stopped
  no damage.
- Stab (weapons with `"stab"`): chance by class (`mods.stab`, default 6%),
  x1.6 damage. Bane: +25% against a creature family.
- Bows need ammunition; arrows and spells need line of sight.
- Magic on the player: Resistance removes Resistance x 0.5% plus (level - 1)
  x 0.2% of it, capped at 60% (`RESIST_*`; owner: grow slightly with level,
  balance later), then warded gear removes its percentage.
- Stamina: swings and gathering cost it.
- Unarmed (no weapon, or a weapon with `"knuckles"`): attack power uses the
  Brawling skill and `mods.unarmed` (default 0.6) in place of Weapons and
  `mods.attack`/`mods.damage`. The roll is the fist range (`FIST_MIN..MAX`,
  or the class's `"fist"`: [min, max, per-level min, per-level max]) plus
  the knuckles' own range. Unarmed swings train Brawling.
- Paralysis (class with `"paralyse": true`, unarmed only): each hit has
  5% + Brawling x 0.2% + (level - 1) x 0.2%, capped at 35%, to paralyse
  for 3 s. The owner asked for it to grow with both, the skill mainly and
  the level slightly (Brawling 100 at level 20: 28.8%). Bosses: half as long.
  After a paralysis the creature is "steadied" for 2 s and cannot be
  paralysed again. Constants in `sim/data.gd` (`PARALYSE_*`,
  `BOSS_EFFECT_SHARE`, `STEADIED_TICKS`).
- Status effects (`Data.EFFECTS`): `entity.effects` maps name to ticks
  left; each effect lists the actions it blocks (`move`, `attack`, `cast`,
  `shoot`, `gather`). `World.apply_effect`, `has_effect`, `_blocked`,
  ticked in `step`, cleared on death and respawn, saved. Events `effect`
  and `effect_end`. Reuse this for any slow, poison or daze.

### 5.4 Progression
- **Skills are earned, not chosen.** All start at 0 (`spawn_player` builds
  them from `Data.SKILL_LABELS`).
- **Practice** (`Combat.try_raise`): each use earns 50 practice on a success
  and 20 on a failure; the next point costs `200 x 1.05^skill` (200 for the
  first, 2,293 at 50). Leftover practice carries over; saved per skill in
  `entity.practice`. Uses that train: a swing (weapon skill, success = hit),
  being swung at (Tactics, success = dodge), a blow landing while holding a
  shield (Shields, success = blocked), a shot (Archery), a cast (Magic), a
  spell hitting you (Resistance), each gathering attempt (success = found),
  each piece forged (Smithing). Modelled on the open-source genre logic
  (4.2), with our own numbers. Not adopted from it (owner's call, section
  8): each skill point also granting character experience.
- **Cap by level** (owner's rule, `Combat.skill_cap`): a skill can be
  trained to `100 x level / MAX_LEVEL`, so 2 points a level, 100 at level
  50 (`MAX_LEVEL`). Practice stops at the cap. `entity.skill_base` keeps
  the starting values (all 0 today); the cap climbs from there, so the code
  still works if a class is ever given a head start.
- **Max level 50.** Experience past it is discarded.
- **Creature fighting skills** were scaled down (Weapons x0.46, Tactics
  x0.55) to match characters who now start at 0. A level-L character
  trained to its cap has about 2L in a skill plus L from level, so a creature
  of level L should sit near that.
- `xp_for_level(level) = round(60 x level^1.5)`. Creatures
have a level and a family; neither changes the experience they give
(rule 2.6). Bestiary: per creature, kill count, three ranks (5 / 20 / 60
kills) paying gold x creature level, and three one-time feats (fast kill,
unhurt kill, five in three minutes) each paying the creature's experience
again.

### 5.5 Items and economy
30 items. Gear has a slot, min/max ranges, optional `level`, `forbidden`
classes, and traits. Merchant (buy, sell at half, charisma shifts prices),
banker (40-stack vault, safe from death), smith (forge unlocks after a
quest; 13 recipes gated by Smithing).

### 5.6 Quests
Warden: wolves, then bandits, then the crypt boss. Smith: bring four ore.
Kill and fetch quests only.

### 5.7 Gathering
Hold F facing a tree, ore rock or water, with the right tool in the bag.

### 5.8 Exploration and quick slots
`world.explored` records seen tiles per map (sight radius 9), saved as
base64. Ten quick slots per character hold items or spells, saved.

### 5.9 Interface
- Top: the console across the whole view, with coloured lines and Combat /
  Talk / System filters.
- Right: name, level line, experience bar, Inventory / Spells tabs, four
  worn-gear squares, 20 bag squares, gold, health / mana / stamina bars, six
  small menu buttons in two rows; at the bottom, the place name, x and y and
  a few combat stats on the left, and on the right the place line (band
  coloured green / yellow / red against the character's level) over the
  minimap (explored tiles only, gate labels naming the neighbouring areas,
  markers for stairs and entrances). Owner's layout (docs/WORLD.md 4.1).
- Over the view: a banner naming each new place on entering it, and
  signpost lines in the HUD naming where each nearby way out leads.
- Bottom of the view: ten quick slots, keys 1 to 9 and 0.
- Windows inside the view: shop / vault / forge list (right), bestiary or
  character sheet (left), map screen (centre).
- Theme constants are at the top of `view/main.gd` (`INK`, `BRASS`,
  `PARCHMENT`, bar colours). Headings use a system serif (Baskerville,
  Cochin, Georgia).
- Keys: WASD/arrows move, Space attack, F gather, G pick up, E talk/trade,
  Tab menu, T target, R shoot/cast, H Mend, I/O tabs, B bestiary,
  K character, N map, M sound on/off (default off), F5 save, F9 new character, Esc close menu.
  In a menu a number key puts the highlighted item or spell on that slot.

### 5.10 Melee balance targets (owner's direction)

The owner's rule: **the Gladiator deals the most damage; the Warrior has
more stats and is clearly the sturdier.** Measured by
`tools/compare_classes.gd` at four stages (level 1, 6, 12, 20, with skills
and gear of that tier), against wolf, bandit, skeleton, ghoul and boss:

| Target | Range | Now (L1 / L6 / L12 / L20) |
|---|---|---|
| Gladiator damage per second / Warrior's | 1.20 to 1.45 | 1.43 / 1.25 / 1.23 / 1.39 |
| Warrior health / Gladiator's | at least 1.2 | 1.33 / 1.42 / 1.47 / 1.51 |
| How long the Warrior lasts / the Gladiator (health / damage taken per second) | at least 1.5 | 1.67 / 2.04 / 2.12 / 2.20 |

The last row ignores paralysis, which protects the Gladiator in practice;
`tools/balance.gd` duels include it. In those duels (after the block and
level-gap rules) the Warrior beats the level 12 boss 99% of the time using
about a full health bar; the Gladiator wins 97% using about one and a half. A first version of this table targeted damage taken per second
alone (at least 1.3x); it was changed because at level 1 that ignored the
Warrior's extra health.

What was changed to get there: Gladiator `mods.unarmed` 1.15 to 1.0, fist
growth slowed to `[1, 2, 0.1, 0.2]`, evasion `mods.evasion` 1.1 to 0.95 and
Tactics 32 to 24, health 110 to 105 (+10 a level); Warrior health 130 to 140
(+16 a level), Tactics 20 to 26, starts with leather armor and a wooden
shield; iron knuckles 2-3 to 3-5.

Rules for future tuning: change numbers only in `sim/data.gd`, run
`compare_classes.gd` and `BALANCE_CLASSES=warrior,paladin,gladiator
balance.gd`, and keep the table above current. **The Paladin is the weakest
melee class at every stage** (less damage than the Warrior and no tougher),
and the block rule made it weaker: it lost the evasion its shield gave. It
now beats the level 12 boss 86% of the time (was 98%) and, at level 1, a
level 9 skeleton 35% (was 77%). It needs its own pass and its own targets.

## 6. Known problems

1. **The cleric's 27 gold: watched, not seen again (FIXES F11,
   2026-12-01).** The robot now notes every change of the character's
   gold with the section and the console's last lines. Ten cleric runs and
   every full run since showed only expected changes (shop, quests, loot,
   the bank). The hatchet purchase that failed has moved to the `wood`
   flow, out of the normal run. If 27 comes back, its note says where.
2. **Sprites are simple: done (docs/GEAR_ART.md G0 to G7, 2026-12-03).**
   Characters are drawn in the chosen design (3f78ee93), two bodies, with
   striking and casting frames.
3. **Helmets and armor do not show on the character: done.** All 252 worn
   items have art (docs/GEAR_BUILD.md A to Z), drawn layered on the body.
4. **Paladin balance: done (docs/BALANCE.md B4, 2026-12-02).** The owner set
   its damage to about 0.80 of the Warrior's (`mods.damage` 0.92); its
   lasting is fine. `compare_classes.gd` checks it.
5. **The early game (docs/BALANCE.md, 2026-12-02).** `tools/journey.gd`
   plays every class through the Isle's quests. Greymane and the
   Broodmother were retuned (Greymane health 297, Attack 13, Evasion 14;
   the Broodmother venom only, health 472, hits 12-20). With potions
   bought freely, the tool shows no deaths for any class. **The robot
   disagrees on the bandits:** its Warrior keeps the wolves above half
   health (three runs of three) but dies on the bandit quest in two runs of
   three, drinking 8 to 11 potions. The tool rests between fights and meets
   one creature at a time; it must learn packs and no rest (BALANCE B3)
   before the bandits are judged.
   **Balance is otherwise a first guess** outside the melee targets. Mid and late
   creatures were tuned once by simulator; nothing was tuned after the
   bestiary's bonus experience.
   Fighting skills also rise slowly early on: a Warrior can kill five wolves
   without gaining a point of Weapons (about 8% per swing at skill 46).
   (2026-12-03: B3 closed, `af34ec55`: the owner keeps the bandits at
   aggro 6. What is left is BALANCE P4, the mainland, and P5, early
   skill growth.)
6. **No README section for the newest keys in one place**; the README table
   is roughly current but check it when adding keys.
7. **`assets/` is large in git** (about 1,900 files with imports).
8. **A paralysis not found in the console: not seen again (FIXES F11,
   2026-12-01).** The gladiator now gets a quiet start (`settle()`) and
   its own wolves; the print the earlier note describes is kept. No
   failure in any run since.
9. **What the AI bench found (docs/AI.md steps A0 and A1, 2026-11-30).**
   Numbers are in the Bench log at the end of `docs/AI.md`; measure with
   `godot --headless --path . --script res://tools/ai_bench.gd`
   (`BENCH_SEED=n` for another world).
   - **The world outgrew the AI plan.** The plan was written for 39 zones
     and 872 creatures; the bench world now has 82 zones, 1,850 creatures,
     600 adventurers. The first bench was over the plan's starting budgets
     (16,000 / 30,000 us); the owner raised them to 18,000 / 45,000. After
     FIXES P1 to P6 (2026-12-01) the bench budgets the average (18,000 us)
     and the 99th-percentile tick (25,000 us) instead of the worst, which
     is noise (26 to 173 ms with the same code). A busy machine (another
     program on a core) can push even the 99th over: rerun before
     believing a failure. Lower them again as speed steps land.
   - **Towns jam.** On some worlds a town's queue (`walk_queue`, `book`)
     jams: about 1.4 ms a tick of "town" time and one failed path search a
     tick, for minutes. Whether it forms depends on the seed and on small
     choices (on seed 7 the old "first pile found" made one; the nearest
     pile does not; seeds 8 to 10 jam either way). Not a speed bug but a
     behaviour one: adventurers stand stuck in town. Look at it with A2
     (steering) or before.
   - **The grid rebuild costs 1.7 ms a tick** (`senses` in the bench):
     every zone, every tick, ~2,600 bodies. Most zones are small, so a
     plain walk over the zone would be about 0.5 to 1 ms faster today.
     Options: rebuild only the zones where someone looks this tick, or keep
     the buckets up to date on each move instead of rebuilding. Worth it
     once A2 and A3 lean on the grid; measure first.
   - **Deciding is 1.5 ms a tick, not under 1 ms** as A1 hoped. What is
     left is the decision itself, not the look around; A4 is the step that
     can cut it.
   - **The worst tick is noisy** (one run hit 161 ms, the others 30 to
     40). Compare averages and the median, not the worst tick.
   - **Nearest pile loots a bit more** on some seeds (seed 8: looting time
     58 to 143 us a tick). Harmless so far; watch it if adventurers seem
     greedy.
   - **Watch for reference cycles.** Entities are `RefCounted`: a field on
     one that holds others (as `e.percept` does during a decision) keeps
     them all alive forever. A1 empties `e.percept` after each decision;
     A4's memory and T1's teams must store ids, not entities.
   - **Dead code:** `Brain._find_prey` and `Brain._friend_in_trouble` are
     used only by a test. Fold them into `Senses` or remove them in A4.
     (Closed: `sim/brain.gd` was deleted in A6.)
   - **The bench copies `session_world`** from `tests/run_tests.gd`;
     change both together.
   - **The robot passed 330 of 330 after A3** (2026-11-30), with the new
     ties, routes and dice; busy Valemoor held 110 frames a second.
   - **Adventurers used to sway at walls (fixed in A2).** The old
     `Brain._step_toward` took the straight step before following a search,
     so a route round a wall was undone the next tick and the adventurer
     stepped back and forth. Old notes about adventurers stuck by walls or
     "making camp" may describe this, not the maps. The AI plan's A2 text
     had the same order; it now carries a note.
   - **Town walking is not budgeted.** `World.walk_to` still searches with
     `path_step` on every blocked step, outside A2's 8 searches a zone a
     tick (the plan keeps it as it is). If towns jam again, look there.
   - **A3 saved little (about 0.6 ms).** The plan expected creatures under
     1 ms; but an idle creature was already cheap, and almost all creature
     time is creatures that are fighting. The next real gains are in the
     fight itself (`_ai` with a target, `_use_abilities`, `try_attack`) and
     the grid rebuild (1.7 ms). A3 also changed the dice: seeded worlds
     differ from before.
   - **Town jams are now the biggest swing in the bench** (0 to 1.4 ms a
     tick depending on the seed). With A3 they were a little higher on all
     three seeds tried; three seeds cannot tell if that is real. Fix town
     queues before trusting small bench differences.
   - **Tests that drop the character into a live zone can be hit by
     wandering creatures** (A3 found one: `test_tutorial`'s
     `step_outside`). Helpers that spawn something next to the character
     should check the tile is free.
   - **Town jams: cause found and fixed (2026-12-01).** `World.walk_to`,
     outside a town's flow field, searched only 24 tiles and then took a
     blind step; from further off it never found the way and stood still
     for good. An adventurer that had booked the merchant from the field
     then held the head of the queue for ever, and the whole line waited
     (Valemoor, seeds 4 and 7 of `test_living_towns`; seed 4 failed on
     the A3 commit too). It now steers with A2's `Steer.toward`. Still a
     weakness: a walker books its place when it sets off, so the line
     waits while the head walks in; it now arrives, but a long walk still
     holds the counter.
   - **A2 cut a third, not half,** of creature and fight time (plan's
     guess). The rest is the fighting itself; see the Bench log.
10. **The robot is flaky: fixed in the robot (FIXES F11, 2026-12-01).**
    The causes were the robot's, not the game's:
    - The melee chain: creatures from the section before. Each controls
      section now starts with `settle()` (full health, mana and stamina,
      no recent fight, hostile creatures near put away), and the melee
      check places its own wolf.
    - "Valemoor is full of people": all of Valemoor's online characters
      were in town; the count was one look at a moving crowd. It now
      keeps the most seen over the section's watch, still wanting 10.
    - The character walked out of the zone: the robot walks by holding
      keys, which can carry it a tile past where it meant to stop, so a
      route ending beside an exit could leave the zone (the cleric ended
      on the wreck beach and waited for a teammate it could not reach).
      Routes now keep a tile off exits and the map's edge unless the walk
      is meant to leave, and `settle()` moves a character standing on the
      edge inward.
    - "loot was picked up with G" assumed 30 gold to start; the bank
      section may have taken some. It now compares with what the
      character had before the hunt.
    - Hiding: failed tries cost stamina, so 40 presses could all come
      after the character was too tired. Stamina is topped up and each
      press waits for the next try.
    A section that runs past 150 s is now reported as STUCK, with where
    the character is, and ends its window.
11. **`compare_classes.gd` meets every target (docs/BALANCE.md P3,
    2026-12-03).** The Gladiator's level-1 damage was 1.46 times the
    Warrior's; its Leather Wraps now roll 0-2, and it is 1.26. The tool
    still does not model Frenzy (it measures one blow).
12. **Frenzy: retuned (docs/BALANCE.md B5, 2026-12-03).** The owner took
    4% health, 25 stamina, blows a third faster: a won fight costs the
    Gladiator 14.1% less health, the Warrior 5.5% less. The late techniques
    (War Cry, Eclipse Fist, Piercing Shot) now cost more than they give;
    BALANCE proposes the same treatment (P1).
13. **The Antidote: removed 2026-12-01 (docs/FIXES.md F9).** As the owner
    said in `docs/AI.md` H2; Cure Poison and Break Free cover poison. An
    old save's antidotes are dropped on load.
14. **Missing `.import` files: committed 2026-12-01 (docs/FIXES.md F10).**
    1,496 `.import` files and 53 missing script `.uid` files. Art runs
    should keep running `godot --import` and commit what it makes.
15. **Simple icons**: Release and Break Free (chains drawn as grey blobs)
    are placeholders below the owner's art taste (`docs/ART.md`).
16. **Scrolls are sold by merchants** until the magician of ITEMS.md I7
    exists; I7 moves them. Spells still gate by level; SPELLS.md S0 moves
    them all to Magic gates. (Closed: I7 `57967cdb`, S0 `69f0fad8`.)
17. **A healer notices a friend hurt during a tick on the next tick**
    (`Senses.needy` is built as each zone's tick begins): 1/20 s. Since
    FIXES P5 (2026-12-01) it looks for a friend every 4 ticks, so a friend
    is healed up to 0.2 s later; itself, at once. (Teammates: who may be
    healed now follows FIXES F1, item 26.) Closed: left as it is (FIXES
    F8).
18. **"the HUD says so": fixed in the robot (FIXES F11, 2026-12-01).** It
    was the meditation check: F6 never sat the character down because a
    creature from the section before struck it first. `settle()` before
    F6; the checks are now "the HUD says dead" and "the HUD says
    meditating", and a failed F6 prints the console.
19. **The reasoner (AI A4) costs about 0.4 ms a tick more than the rules it
    replaced** (adventurers 6.95 against 6.53 ms, like for like). A decision
    takes 31 us instead of 25; about 20 of either is the look
    (`Senses.look`). The rest is the inputs being called one by one as
    `Callable`s, about 0.2 to 0.4 us each where an inline `if` cost 0.05.
    Already halved once (flat typed table, on/off curves inline). Ideas if
    it matters: let an input that several options share (`hp_share`,
    `foes_on_me`) be worked out once per decision and kept in the percept;
    or skip a whole package when its first input is off (the `party` rows
    need a party). Measure with the bench alternated against the previous
    commit: the machine's own noise is about 2 ms.
    A6 adds 0.23 ms for the townsfolk (0.56 against 0.33 ms), the same
    table walk.
    A5 adds about 0.6 ms more on the creatures' side (5.15 against about
    4.5 ms): each creature walks its seven options through Callables every
    tick. Ideas: call the inputs directly (one `match` on the option's
    index, the table stays data), or skip the options that need a target
    in one test when there is none.
    A4b added about 0.3 ms of fight time (line of sight every tick).
    Fixed 2026-12-01 (docs/FIXES.md P4): sight every 4 ticks, the attack
    spell remembered; fight time 2.56 / 2.53 to 2.24 / 2.09 ms.
20. **Memory is written but mostly unread (AI A4b).** `e.mind["people"]`
    fills from the hooks, but nothing uses it until the teams (T1-T3) and
    greetings. (Fixed 2026-12-01, docs/FIXES.md F5: `died_at` keeps the
    killer's level, and after a death the prey pick itself leaves out
    anything as strong, so the adventurer hunts a weaker creature instead
    of nothing.)
21. **Teams, what T1 leaves for later (2026-12-01).**
    - Since T5 the team window (L or the Team button) shows your team; you
      ask with E, sociable adventurers ask you (Y) and each other. Teams
      you are not in show only in F3 (team id, intent, focus).
    - Fixed 2026-12-01 (docs/FIXES.md P1): the team update skips a team on
      the ticks it cannot be due, before switching zones. Measured with
      its own bench line (`teams`): 0.20 / 0.21 ms a tick to 0.086 /
      0.095.
    - A member that crosses into another zone gets its `home` there
      (`move_to_zone`). If it leaves the team away from where it came in,
      it ends its session at once and logs out by the normal rule (up to
      ten seconds standing in the field), to come back where it came in.
      By design (FIXES F7): walking home across zones needs routing that
      does not exist.
    - The "100 teams" bench case of `docs/AI.md` 4.6 is not built.
22. **Fixed 2026-12-01 (docs/FIXES.md F2): followers have no places any
    more.** One stays where it is within 2 tiles of its leader and walks
    straight toward it from 3 (`off_leader`, `follow_slot.gd`); with nothing
    else to do it stands (`team_stay`, `stay.gd`); `Group.slot` is gone. Seen
    in the game: robot screenshots at every step, out and straight back
    past it; it trails 2-3 tiles on one side and changes side once as you
    pass, never round you. The robot's teams section then needed a way to
    talk to a teammate it cannot face (one that makes way swaps places
    with you): E with nobody in front now talks to the adventurer beside
    you. The history, kept for reference:
    **Teammates circle round you instead of following (2026-12-01, found
    in a screen recording of the robot).** Over six seconds, a single
    follower goes above the character, then right, left, lower left, right,
    left, lower right: it runs round you. Two causes, both in T1's code:
    - Its place (`Group.slot`) is worked out from the leader's *facing*
      (`leader.heading`), which turns every time the leader turns, even
      standing still. Each turn moves the place to another side, and the
      follower runs there. The anchor is only refreshed every half second,
      while the facing is read live, which makes it worse.
    - At its place the follower has nothing to do, so `roam` wins and it
      takes random steps away; `team_follow` then pulls it back.
    The robot's teams section (`PLAYTEST_ONLY=teams`) fails because of it:
    it cannot catch the circling teammate to talk to it again ("walked up
    to the teammate" and the six checks after it). The first half passes in
    the real game: E opens "Team up", 1 says yes, the answer is in the
    console, and the teammate stays within 3 tiles as you walk.
    Tried, and all taken back (the owner fixes it later):
    1. Places from the way the leader last *travelled* (`g["facing"]`,
       set in `Group.update` from the anchor's move), not its facing; and
       an option `team_stay` (rank 1, follower, action `rest`) so a
       follower at its place stands still. Rule tests passed, including
       "turning on the spot does not move its place" and "standing by you
       it stays put (within 1 tile over 200 ticks)". **In the game it still
       circled** (owner's screenshot): whenever the leader walks back
       toward the follower, "behind" becomes the far side of the leader,
       so the follower runs round it. A place fixed behind the leader
       circles on every reversal.
    2. With that, `team_follow` only past 2 tiles from the place: the
       robot then reached the teammate in one run of two; the circling
       stayed.
    3. Not tested: no fixed places at all. A follower stays where it is
       while within 2 tiles of the leader; further off, it walks to the
       free tile within 2 of the leader nearest to itself, so it never
       has to go round. This drops the plan's formation (`OFF`), which T4
       (front and back members) would then need another way.
    Robot runs with attempt 1 and 2: `PLAYTEST_ONLY=teams PLAYTEST_REPEAT=3`
    shows it in about 3 minutes. The robot also learned to wait for a
    calm moment before walking up to a teammate (`_catch`).
    Since T3 teams also form by themselves in the field (about 70 at
    any time in the busy world), so adventurers following each other
    circle too, wherever teams are.
23. **Invitations (AI T3), small things left (2026-12-01).**
    - Fixed 2026-12-01 (docs/FIXES.md F6): a try that finds the player
      unable to see an invitation (a question open, a full team, another
      invitation waiting) no longer counts as asked; it tries again in 20
      seconds.
    - Its "Anyone for a hunt?" goes through `World.speak`, silent for 20
      seconds after its last line, so an invitation may come with no
      spoken line; the line above your quick slots always shows.
    - Nothing shows an invitation between two adventurers to you except
      the bubbles; teams that form far away are invisible until T5.
24. **Roles (AI T4), what to watch (2026-12-01).**
    - Fixed 2026-12-01 (docs/FIXES.md F3): a member told to wait notes its
      tile (`mind["hold_at"]`) and stays there (`team_hold`, rank 59,
      `hold_here.gd`), fighting what attacks it and going back after.
    - Back members' spacing and the front-first rule run only in your
      zone, so teams elsewhere fight by the old rule (as the plan says,
      until A7's tiers).
    - The bag guard waits at the town's `safe_rect` when the zone has one;
      a zone with no town keeps them by the bag for the whole wait.
    - Teammates still circle (known problem 22), and T4 makes them move
      more: resting, regrouping, guarding.
25. **The robot's team sections: fixed in the robot (FIXES F11,
    2026-12-01).** The placed adventurers are too tough to be killed and
    the robot walks back beside them between waits. An invitation that
    came and lapsed while the robot walked (more likely with several
    windows at once) left the adventurer unwilling to ask again for ten
    minutes; the robot now lets it ask once more. The follow checks skip a
    run where the follower fought, during the walk or the wait after it.

26. **Fixed 2026-12-01 (docs/FIXES.md F1): the Ember Host and renegades
    could not heal each other.** `World.friend` allowed only the same
    side, though the two may team up. Owner's rule: healing follows who
    may team up, in a team or not; the Concord heals only the Concord.
27. **The Border event errors when only renegades hold the crossing
    (found 2026-12-01, during FIXES P3).** `Events._border_second` counts
    the side holding the crossing with `w._group_of(e)`, which is
    "renegade" for an unsworn character, but `ev["progress"]` has only
    "concord" and "host": `ev["progress"]["renegade"]` raises an error and
    that second's tally is lost (seen as four script errors in a test).
    The rules say renegades side with the Host here and there; which side
    a lone renegade should count for (the Host, or nobody) is the owner's
    call. Found by `test_watchers`, which now starts the Caravan instead.
    **Fixed (2026-12-03):** the owner ruled "for nobody" (DECISIONS 48);
    `Events._border_second` ignores anyone who is not of the Concord or the
    Host; `test_events` checks it.
28. **Two robot flakes left (2026-12-01, during SPEED S3).**
    - The cleric sometimes stays on the wreck beach at (48, 48), its walk
      to Valemoor finding no route ("route 0 steps"); seen before S3 too.
      The watchdog now ends that window as STUCK after 150 s and says
      where. Not root-caused: print what stands on the tiles round it.
      (2026-12-03: four copies of the `teams` section side by side, 34 of
      34 each, so "walked up to the teammate" did not fail; watch for it
      after R6/R7.)
    - Once, a gladiator after the cleric saw no paralysis in 17 wolves
      (5% or more a blow, so very unlikely by luck); three gladiator runs
      alone and the next full runs passed. Watch for it again.
    - Seen again in S5: the hunter at Valemoor's spawn (48, 48) gave up
      walking to its kill's loot at (48, 67). Found (2026-12-02): a rat
      asleep on the loot (since S3 a sleeper never moves). Fixed: a
      creature does not fall asleep on a pile (`World._may_sleep`). And `PLAYTEST_ONLY=hunting` alone failed "there is a wolf
      to hunt": its setup (`creation`) left it on the wreck beach, where
      there are none. Fixed 2026-12-03: its setup is now creation, panels
      and town (84 of 84 alone).
    - 2026-12-03, after the Maps line's land and Thornhold's districts:
      two robot sections failed on `main`, both the robot's own
      assumptions, not the game. The keyboard warrior stepped down into a
      blocked tile at Valemoor's arrival point (now any free neighbour,
      a3b7bb10); the hunter flow looked for Thornhold on the "mainland"
      landmass and for its harbour master in the High Square (now
      `city_thornhold`, and the Harbour district). Warrior flow 74 of 74,
      hunter flow 172 of 172 on `main`.
29. **Five rule bugs found by tests/test_town.gd (2026-12-01, Line C):
    fixed the same day ("Town bugs" in docs/FIXES.md, `test_town_fixes`).**
    1. `World.sail` takes the fare, then refuses the trip: from Thornhold,
       `sail("saltmere")` with 1,000 gold returns false and leaves 500.
       Not reachable in play today (the harbour master offers only other
       landmasses), but any new caller would hit it.
    2. The healer weakens burning instead of curing it: `_heal_for_gold`
       cures poison and bleeding, then clears every effect's strength, so
       burning stays and falls from 6 damage to 1.
    3. "Your pardon is ready" always names the Dawn Shrine in Thornhold,
       even for a Host renegade whose pardon is in Cinderfall.
    4. The Ember Confessor always asks "Ask the Concord's pardon?",
       whichever side the renegade left.
    5. The Warlord tells a Concord citizen the Ember Host takes only those
       "to follow no one (Unsworn)": the join rule (side "host") is right,
       the text is out of date.
    And the owner's ruling: the harbour master refuses a renegade in an
    enemy town, as the merchant, banker and healer do (fixed with these).

## 7. Roadmap

Build in this order unless the owner says otherwise. Each item lists what to
build, where, and how to prove it works.

**Next: see "Where it stands" at the top** and `docs/PARALLEL.md` for the
lines of work. The world (`docs/WORLD.md`), sides (`docs/FACTIONS.md`),
creatures (`docs/CREATURES.md`) and people (`docs/PEOPLE.md`) are built;
their files hold what is left. The rest of this section is the older
roadmap, kept for the details of each item.

### 7.1 Gladiator redesign: DONE (paralysis; no combos, DECISIONS 22)

Built: status effects, Brawling, four knuckles (leather wraps, iron
knuckles, spiked knuckles, steel cestus; the last three can be forged),
unarmed combat, paralysis with the boss and steadied rules, sheet lines, a
console line and a turning ring under paralysed creatures, a knuckles layer
on the hands, rule tests (`test_gladiator`, `test_brawling`,
`test_effects`, including measured paralysis rates) and a keyboard
Gladiator in the robot that must see a paralysis in the real game. Twin
blades are now a Rogue and Wanderer weapon. See 5.3 and 5.10.

Not built, and not planned: the two-hand combos (DECISIONS 22).

### 7.2 Close the known problems
6.1 first (measure, then fix), then update `tools/balance.gd` gear lists and
re-tune after the bestiary's bonus experience.

### 7.3 More trades and artisans

*Built 2026-11-30 (owner's pick):*
- **The trades:** every recipe belongs to a trade (`Data.RECIPES[...]["trade"]`,
  `Data.TRADES`). Each artisan (NPC with `"trade"`) works only its own,
  trained by its own skill: the smith's Forge (Smithing), the carpenter's
  Workbench (Carpentry), the tailor's Loom (Tailoring), the alchemist's
  Still (Alchemy), the cook's Kitchen (Cooking). The panel lists recipes up
  to 10 points above your skill.
- **Where the artisans are:** in most towns and in every training grounds'
  camp (`FOLK_SPOTS` grew to 12).
- **Herbalism:** herb patches (tile `HERB`, walkable) grow in the fields,
  30 an area in green country and 10 elsewhere. Gathered with F and a
  sickle (sold by merchants): redleaf 60%, bluebell 35%, sunroot 5% (more
  with skill). A patch rests 45 s after giving.
- **Alchemy:**
  - 2 redleaf: 2 red potions. 2 bluebell: 2 blue potions.
  - Antidote: cures poison.
  - Greater red and blue potions (90 health, 75 mana), with sunroot.
- **Carpentry:** arrows, short, long, composite and war bows, the wooden
  shield and the staves. They are no longer forged.
- **Tailoring:** leather cap and armour, studded and shadow leather, mage,
  silk and archmage's robes, from hides and spider silk.
- **Cooking:**
  - Cooked fish and roast meat: health and stamina.
  - Hunter's stew: "Well fed" for 2 minutes, with health back each second
    and stamina twice as fast.
  - Beasts (wolf, boar, bear...) drop raw meat.
- **Throwing:**
  - Throwing knives (smith, 10 for one iron ore; sold too) and throwing
    axes (level 10).
  - Thrown with R, or by clicking a creature, when you have no bow, one
    used up a throw like an arrow.
  - Range 5 and 4. The chance grows with Throwing; rogues, assassins and
    hunters are a little better. Every throw trains it.

*Original plan:*
Alchemist (potions from gathered herbs), carpenter (bows, shields, arrows:
move those recipes off the smith), tailor (cloth and leather), cook (food
that restores stamina or grants a short effect via the status system).
Each is an NPC with `crafter` generalised to a `"trade"` id, its own recipe
list, a gold fee per craft, and a skill. Cap trade skills by character level.
Add a herb resource tile.

### 7.3a Character creation screen, IAO-style (owner, 2026-11-30)

*Screen built 2026-11-30 (Phase W, step 2):*
- **Layout:** name on top, then three columns:
  - **Left:** class, gender and race buttons, and head arrows. Gender and
    head are stored on the character and wait for art.
  - **Middle:** the portrait with the class and race descriptions, and the
    city of origin: Thornhold or Saltmere for the Concord, Cinderfall for
    the Host. The city sets the faction, and a line says what it means.
  - **Right:** the note on names and what the character starts with.
- **Attributes:** shown, not assigned. Each shows the race's change in
  green or red and the final value; the class's main attributes are
  highlighted; a line names what the class leans on and the two best races
  for it.
- **Buttons:** Back, and Create, which stays disabled until a name and a
  city are chosen.
- **Keyboard:** Tab and Enter throughout.
- **City of origin:** saved on the character (`origin`); the Isle's ship
  takes a newcomer home to it.
- *Training grounds built 2026-11-30 (Phase W, step 3):*
  - **Start:** you begin in your city of origin. A road (an exit inside the
    walls) leads to its training grounds, on a landmass of their own:
    - Thornhold: Kingsmeadow and Oakshade.
    - Saltmere: Tidegrass and the Saltmarsh.
    - Cinderfall: Emberfield and the Cinder Barrens.
  - **What each city's grounds hold:**
    - A fields area (levels 1-8) with a camp, a Trainer and a priest.
    - A wilds area (6-12).
    - Two small dungeons: cellars with the Rat Matron, and a hollow with
      the Broodmother.
    - Exactly the Isle's creatures, so every start is equal.
  - **The Trainer** gives the same quests everywhere: wolves, Greymane,
    bandits, the Broodmother.
  - **Beginner ground** (`GameMap.beginner()`): the Isle and every
    `grounds_*` landmass. No fights between characters there, and free
    deaths.
  - **Leaving:** a newcomer who walks out of a town into the open field of
    a world area stops being a beginner.
  - **Adventurers** born in a city's grounds are of its faction.
  - The Isle stays, reached by ship as before.
One screen like IAO's creation window (our own art and words), in
place of today's list of buttons:
- **Name** at the top, with a short note on choosing a fitting name.
- **Class**, **gender** and **race** as drop-down lists; **head**: arrows
  through the heads of that race and gender (needs head sprites per race
  and gender: art pass, 7.5).
- **Attributes shown, not assigned:** Strength, Agility, Intelligence,
  Charisma and Constitution, each with the race's modifier (e.g. "+3") and
  the final value, updating as race and class change, so you can see
  which race suits which class. **No points to spend** (owner): the values
  come straight from the base and the race. A line under them says what
  the class leans on (warrior: Strength and Constitution; mage:
  Intelligence...), the best races for it marked.
- **A portrait** in the middle: the class's figure in the chosen race and
  gender, with the class's one-line description.
- **City of origin, which is also your faction** (owner, 2026-11-30):
  - **At least one city for each faction**, taken from that faction's own
    towns: the Concord starts in **Thornhold** or **Saltmere**, the Ember
    Host in **Cinderfall**.
  - **The free towns** (Eldergrove, Duskwater, Rimeholt, Gallowsport) are
    not starts. They stay places to find while exploring, and the better
    ones are kept for later in the game.
  - Picking a city sets your faction and your home, and a line says what
    it means ("The Concord: the Dawn Guard, the knights' towns; enemies of
    the Host").
  - **You cannot start as a renegade (today's Unsworn).** You become one in
    play (FACTIONS 11).
- **Back** and **Create**; Create stays disabled until a name and a city
  are chosen. All keyboard-friendly (Tab through the fields, arrows in the
  lists, Enter to create), like the rest of the game.
- Not taken from IAO: the pet or familiar box (no pets in our design).

What it changes in the rules (owner, 2026-11-30): **you start in the city
you chose**, not on a shared Isle. **Each city of origin has its own
training grounds next to it**, playing the part the Isle of First Light
plays today:
- One or two areas beside the city (and a small first dungeon) for
  levels 1 to about 15, where nobody fights other characters (as on the
  Isle today: no player kills while you learn).
- **Creatures equal or similar in strength** in every starting region, so
  no city is an easier start. The families are the same, dressed for the
  place: rats, crabs, wolves and boars near Thornhold; marsh rats, leeches
  and bog wolves near Duskwater; snow hares, ice wolves and frost boars
  near Rimeholt, and so on. Each has the same levels, hit points, damage,
  experience and drops as its counterpart: one table of beginner families
  (`Data.STARTER_FAMILIES`) and a skin per region.
- The same first quests in every city (the warden's wolves, the smith's
  ore and forge, the first dungeon), told with that city's names, so the
  tutorial is the same wherever you start.
- Leaving the training grounds works like leaving the Isle today: past
  level 15 you are moved on (the level cap of a beginner area). The harder
  areas of that region, and the rest of the world, open up from there.
- **The Isle of First Light stays** (owner, 2026-11-30) as a place
  players can go to (by ship, as today), no longer the start. Its
  beginner rules (no fights between characters, the level 15 cap for
  newcomers) stay. **Each starting city (Thornhold, Saltmere, Cinderfall)
  gets new training grounds generated for it**, in its own style, beside
  it.
- The harbour master's "Whom do you follow?" (FACTIONS 4) goes away: the
  faction is chosen at creation (Concord or Host). Renegades come only
  from play (FACTIONS 11).
- Adventurers (PEOPLE 7.6) are born in the training grounds of their own
  city too, so each city has its newcomers.

This is world work: it belongs with Phase W (growing the world), since
each of the six cities needs one or two new areas and a small dungeon.
Tests: every race and class shows its attribute values; the city sets the
side and the home town and puts you in its training grounds; the starting
regions' creatures match in level, health, damage and experience; nobody
fights other characters there; Create needs a name and a city; the robot
creates a character with the keyboard only.

### 7.3b Mines in dungeons: bronze, silver, gold (owner, 2026-11-30)

*Built 2026-11-30 (Phase W, step 6):*
- **Three rocks:** tiles `BRONZE_ORE`, `SILVER_ORE` and `GOLD_ORE`, drawn
  as rock with bronze, silver or gold flecks. They give `bronze_ore`,
  `silver_ore` and `gold_ore`.
- **Harder rock** (`World.GATHER`):

  | Rock | Mining needed | Chance per swing | Stamina | Rest after a find |
  |---|---|---|---|---|
  | Bronze | 0 | 0.30 + skill | 4 | 20 s |
  | Silver | 30 | 0.15 + skill | 6 | 60 s |
  | Gold | 60 | 0.07 + skill | 8 | 3 min |

  "+ skill" is 0.006 for each point of Mining. The rest is per face, saved
  with the world.
- **Mine chambers:** up to 8 faces along the edges of a middle room, never
  sealing anything off. They are on these floors:
  - Bronze: the cellars' second floors and the hollows' first floors (the
    Isle's and every city's training grounds).
  - Silver: the Sunken Crypt floor 2 and the Old Catacombs floor 1.
  - Gold: the Rime Caverns floor 2 and the Ember Deep floor 3.
- **Smith recipes:**
  - From bronze (Smithing 30-40): Knight's sword, Battle axe, Studded
    cestus, Kite shield, Great helm, Full plate.
  - From silver and gold (60-70): Runed sword, Great axe, Dragonbone
    cestus, Runed plate, Runed circlet.
- **Iron:** the surface iron rocks stay as the tutorial's vein.
Ore moves underground. Some dungeon floors get **mine chambers**: a room
or two of rock faces among the creatures, placed by the dungeon generator
(a `"mines"` entry on the floor in `sim/world_spec.gd`). The rock is told
apart by colour, and each metal is its own rock, a separate tile:
- **Bronze rock** (new tile `BRONZE_ORE`): the easiest, from Mining 0; on
  the upper floors (the Old Cellars, Spider Hollow).
- **Silver rock** (`SILVER_ORE`): needs more Mining (about 30) and gives
  ore more slowly; on middle floors (the Sunken Crypt, Old Catacombs).
- **Gold rock** (`GOLD_ORE`): the hardest (Mining about 60), slowest and
  rarest; on deep floors (the Rime Caverns, Ember Deep).

Harder rock: a lower chance per swing at the same skill, more stamina per
swing, and a longer wait before the face gives ore again. Each gives its
own ore (`bronze_ore`, `silver_ore`, `gold_ore`), which the smith works
into better gear: bronze for low-level weapons and armour, silver and gold
for higher tiers and the forging of jewellery later. Today's surface
`ORE` rocks and `iron_ore` either become bronze or stay as a small
tutorial vein near Valemoor (decide when building). Tests: each rock needs
its skill; bronze yields more often than silver, and silver more often
than gold, at the same skill; the mine chambers exist on the floors listed.
The robot's mining walk stays out of the default run (owner: keep runs
fast).

### 7.9b Bosses, the Host's caravan, new quests, HUD (owner's pick, built 2026-11-30)

- **Bosses of the new dungeons:**
  - The **Rootwarden** (the Rootdeep, 30): roots, crush, venom; it
    regenerates.
  - The **Stone Foreman** (the Highcrag Mines, 34): stone gaze, crush,
    charge.
  - The **Sand King** (the Sunken Tomb, 40): dread touch, rend, stone
    gaze.
  - The **Obsidian Matriarch** (the Obsidian Vault, 50): fire rain,
    charge, burn.

  They drop the new ores and gear.
- **The Caravan has two roads** (`Events.CARAVAN_ROUTES`):
  - Concord: Saltmere to Thornhold.
  - Host: Cinderfall to its new fort town **Ashgate**, on the Cinder
    Coast.

  The Host's wagon is guarded by Ember soldiers and waylaid by Concord
  ones. The wagon picks the gate facing the way it came on arrival, and
  its escort makes way for it.
- **Quests:**
  - **Southwatch's Ranger:** weavers, wraiths, the Rootwarden, the Stone
    Foreman.
  - **Blackreach's Steward:** drakes, infernals, the Sand King, the
    Obsidian Matriarch.
  - **The Quartermasters** (Concord in Saltmere, Host in Ashgate): a
    captain to kill, then a standing order (5 enemy soldiers). They pay
    faction points and reputation.
  - **Quest rules:** a quest can be for one faction only (`"side"`) and
    repeatable (`"repeat"`), and pay `"points"` and `"reputation"`.
- **HUD and sheet:**
  - Badges at the bottom left of the view: SAFE or UNSAFE, MEDITATING,
    HIDDEN, WELL FED, RELIC, RENEGADE, BEGINNER.
  - The character sheet groups the 23 skills: Combat, Body and mind,
    Gathering, Trades.

### 7.10 Mounts and boats (owner, 2026-11-30; analysis, to build)

The owner's direction: no paid ship passages. Instead **horses** (mounts
for now) and **boats**, both bought with gold.

**Horses: analysis.**
- **Where you get one:** a **stable master** (new NPC) in the faction
  cities and some free towns sells horses in tiers that need a level and
  cost real gold:
  - Riding horse: level 10, about 5,000.
  - War horse: level 25, about 15,000.
  - Destrier: level 40, about 40,000.

  The horse goes in a new equipment slot, **Mount**, as a permanent item
  that is never dropped on death (see the questions).
- **Mounting:** a key (proposed **J**) mounts and dismounts. You cannot
  mount in a town (its safe area), on a dungeon floor, as a ghost, or in
  the middle of a fight. Walking into a town or down into a dungeon
  dismounts you by itself, with a line in the console.
- **Riding** (the skill on the owner's list, 7.9):
  - **Speed:** a horse cuts the time a step takes by 30-45% by tier.
  - **Damage:** +1 to +4 to melee hits by tier, scaled by Riding.
  - **Armour:** +1 to +4 to body armour by tier.
  - **Training:** every minute ridden trains Riding, and Riding makes the
    bonuses grow toward the tier's full value.
  - **Ranged:** bows and spells work mounted.
- **What it touches:**
  - `try_move` (speed).
  - `Combat.attack_min`/`max` and `body_defense` (bonuses).
  - Exits into dungeons and towns (dismount).
  - The view: a rider is drawn on a horse; the horse is a placeholder
    until the art pass.
  - Saving: the mount and whether you are mounted.
  - Adventurers can ride later (AI work, owner's).
- **Balance:** the damage and armour bonuses join `compare_classes.gd`.

**Boats: analysis.** Water blocks walking today. Two levels:
1. **A boat for inland and coastal water:**
   - **Where you get one:** a **shipwright** (new NPC) in harbour towns
     sells a Rowboat (about 3,000), which also goes in the Mount slot.
   - **Using it:** carrying one, walking into water from the shore puts
     you in the boat. You move over water tiles, and stepping onto land
     leaves the boat at the shore.
   - **Navigation** (on the skill list): it trains while sailing and
     makes the boat faster.
   - **Fishing from the boat** reaches fish further out.
   - **Danger:** sea creatures (sea serpents, reef crabs) attack boats
     near them.
2. **Ships for the open sea between landmasses:** today the Isle, the
   Mainland and the Black Isles are separate grids joined only by harbour
   masters. Without paid passages, the way between them is by water:
   - **Sea areas** (new maps, mostly water with islets and reefs) between
     the landmasses' harbours, where a **ship** is needed (the Rowboat is
     for coasts).
   - A **Sloop** (about 12,000, Navigation 20) and a **Galleon** (about
     40,000, Navigation 50, faster, sturdier) at the shipwright.
   - Harbour masters stop selling passages and point you to the shipwright.
   - The **Spy ships** event (FACTIONS 7) fits here later.

**M1 built 2026-11-30 (horses and tickets):**
- **The horses** are bag items, `"mount"` and permanent:
  - Riding horse: level 10, 5,000; steps take 70% of the time; +1 hit,
    +1 armour.
  - War horse: level 25, 15,000; 62%; +2, +3.
  - Destrier: level 40, 40,000; 55%; +4, +4.

  The bonuses are half with Riding 0 and full with Riding 100. Riding
  trains with every step ridden.
- **Stable masters** (`"sells"`: a vendor list of their own) are in
  Saltmere, Cinderfall, Valemoor, Eldergrove, Rimeholt, Southwatch,
  Blackreach and Ashgate.
- **J** mounts the best horse your level allows, or dismounts:
  - Not in a town, a dungeon, as a ghost, mid-fight, meditating or hidden.
  - Walking into a town or going underground dismounts you.
  - Dying dismounts you and keeps the horse.
  - The horse is drawn under the rider (art later), with a MOUNTED badge.
- **Ship tickets:**
  - Isle and Mainland 300, Mainland and Black Isles 900, Isle and Black
    Isles 1,100.
  - A newcomer's first passage off the Isle is free.
  - Reputation takes up to 20% off in your faction's towns.
  - The harbour master's list shows each price.

**M2 built 2026-11-30 (the rowboat):**
- **Where you get one:** shipwrights (Valemoor, Blackreach, Ashgate,
  Gallowsport) sell the Rowboat (level 5, 3,000), a permanent bag item.
- **Using it:**
  - Carrying one, stepping into water boards it; stepping onto land leaves
    it at the shore. A rider dismounts first.
  - Each stroke trains Navigation, which makes it faster (-0.3% a stroke's
    time per point).
  - Creatures cannot follow you onto the water. A boat is drawn under you,
    with a SAILING badge.
- **Limits:** an area's edges cannot be crossed by water yet.

**M3 built 2026-11-30 (the open sea):**
- **Three sea areas** on their own landmass, `the_sea`: the Strait (15-24,
  hermit crabs and smugglers on its islets), the Open Sea (44-50, reef
  crabs and sea serpents) and the Black Waters (44-50, cutthroats and
  corsair captains).
  - Made by `MapGen.generate_sea`: open water and islets, with lanes that
    keep all the water one sea.
  - Every shared edge is open on the water.
- **Docks:**
  - A dock inside Valemoor, Thornhold, Saltmere and Gallowsport leads out:
    Valemoor to the Strait's west side, Thornhold and Saltmere to its east
    side, Gallowsport to the Black Waters.
  - A dock needs a ship: the **Sloop** (level 15, Navigation 20, 12,000) or
    the **Galleon** (level 30, Navigation 50, 40,000, faster), both from
    the shipwright.
  - Sailing onto a sea area's dock tile brings you ashore in that town.
- **Sailing:** a rowboat does for coasts and lakes, not the open sea.
  Adventurers do not log in at sea.
- **Tickets:** the harbour masters still sell them (quick trips between
  harbour cities can come later, owner). M3 is world work, like Phase W.

**Owner's answers (2026-11-30):**
- **On death:** mounts and ships are **kept** (permanent, never dropped).
- **Key:** M if free; it is not (sound), so **J**.
- **Harbour masters:** they stay and sell **ship tickets** (a price per
  trip). Quick trips between harbour cities can come later. Your own
  boats and ships are for the water you sail yourself.

### 7.4 Bigger dungeons (superseded by docs/WORLD.md)
Several linked areas per dungeon, a locked door with a key or lever, a
mid-boss, the boss at the end, a chest. Needs door and chest tiles, keys as
items, and `map.exits` already supports linking. Minimap and map screen
already work per map.

### 7.5 Art pass toward the owner's taste
Richer sprites: more shading bands, armour trim, darker palette; helmets and
armor as layers like weapons; creatures with more distinct silhouettes.
`tools/make_art.py` draws everything; keep the logical names.

### 7.6 Content and pacing
More creatures per family, gear to fill the level ladder to 20+, more
quests (escort, deliver, collect-from-family), a second overworld region.

### 7.7 Ship
Title screen, settings (volume, key rebinding), signed arm64 `.app`. Needs
Godot export templates (a large download: ask first) and `maps/*.json`
added to the export filter.

### 7.8 Server mode (future; plan only)

**What the owner wants:** the world keeps running while they are away; log
out, log in, switch characters.

**The plan is `docs/SERVER.md`** (steps SV1 to SV8, with the speed steps
S8 to S10 and the split first). Several people online at once, each in
their own zone, was the owner's answer. **The engine itself goes to C++:
`docs/ENGINE.md`** (2026-12-03), which replaces SPEED S8 to S10 and sets
the order of the two lines, Engine and Server.

**Owner's answer, 2026-12-03:** plan it so that being connected or not
changes nothing, and host it on a **cloud server with account creation and
login** (stages 1 to 5 are all wanted; stage 1, the seam, first). The Mac
only version is not the target.

**Is it easy?** The hard part is already done: the simulation has no
rendering, no input and no clock of its own, and it is deterministic. What
is missing is everything around it. This is a medium-to-large project, not
a weekend, and it should be done in the stages below so the single-player
game keeps working throughout.

**Stage 1: a seam (do this even if the server never ships).** Today
`view/main.gd` holds a `World` and calls it directly. Introduce a small
interface the view talks to instead: send an intent (`move`, `attack`,
`cast`, `use`, `buy`...), receive state and events. First implementation:
in-process, wrapping `World` exactly as now. Nothing visible changes; all
tests and the robot must still pass. This is the step that makes the rest
possible.

**Stage 2: the world runs without a player.**
- Simulate every zone, not just the player's (or every zone with something
  happening). Today other zones are frozen.
- Decide what "keeps going" means and build only that: creature respawns,
  resource regrowth, merchant stock and prices, day and night, roaming
  bosses. The owner must choose; see section 8.
- Drive ticks from a loop with real time, with catch-up after a pause.
- Autosave on a timer and on logout.

**Stage 3: accounts and characters.** An account has several characters;
log in, pick one, play, log out, pick another. Characters persist as JSON
files or SQLite rows. The world state persists separately from characters.

**Stage 4: a real server process.** Run the simulation with
`godot --headless` (the Linux export for hosting). Client and server talk
over WebSocket or ENet: intents up, snapshots and events down. The second
implementation of the Stage 1 interface is the network one. Start on
`localhost`.

**Stage 5 (only if hosted off the Mac):** authentication, TLS behind a
reverse proxy, rate limits, backups, a deploy script.

**Cost.**

| Where it runs | Money | Catch |
|---|---|---|
| On the owner's Mac as a background service | Nothing | Only runs while the Mac is on and awake. |
| A small cloud server (1 vCPU, 1 GB) | Roughly 4 to 7 US dollars a month | Needs Stage 5; someone has to keep it updated. |

The simulation is light (one world, a few hundred creatures, 20 ticks a
second), so the smallest server tier is enough. Network traffic for one
player is negligible. These prices are typical for small providers and
should be checked when the time comes.

**Risks:** every direct read of `world.*` in the view (there are many) has
to go through the seam; the robot reaches into `main.world` and will need
the in-process implementation kept for tests; saves need a version number
and migration once a world lives for months.

### 7.9 The full skill set (owner's list, plan only)

The owner supplied the skill list they want the game to grow toward: 30
skills. This maps it onto ours. Skill *ideas* are genre staples; names,
formulas and numbers here are ours. Each new skill follows the house shape
already used by paralysis and block: **a base, plus the skill (main
driver), plus a little per level, capped**, trained by use through
`Combat.try_raise`, saved in `entity.skills`, listed in
`Data.SKILL_LABELS`, shown on the character sheet (K), with rule tests and
a robot check that the effect happens in the real game.

**Already built (11):** Tactics (`evasion`), Weapons (`melee`), Brawling
(`brawling`, martial arts), Shields (`defense`), Archery (`archery`,
projectile weapons), Magic (`magic`), Resistance (`resistance`, magic
resistance), Fishing, Mining, Woodcutting, Smithing.

**Resistance, as it stands** (the owner asked for this; it exists): spells
cast at the character (creatures with `"casts"` in `Data.NPCS`, today the
Hedge Mage's Hex and the Wraith's Chill) lose `Resistance x 0.5% + (level
- 1) x 0.2%` (cap 60%), then warded gear removes its `magic_resist` percent
(cap 75%). Armor does nothing against magic; physical shots (the Bandit
Archer's) ignore Resistance and are stopped by armor. Every spell that hits
trains it. The level term was the owner's answer; to be balanced later.

**Built 2026-11-30 (owner's pick):** Meditation, Survival, Stabbing, Luck
and Hiding. Each is trained by use and capped by level like the rest:
- **Meditation (F6):**
  - You sit down; each second brings back 1% of your mana, +0.04% per
    point (5% at 100). It trains every second.
  - Moving, attacking, casting or being hit stands you up, and it stops by
    itself when the mana is full. You cannot start it within a few seconds
    of a fight.
  - **The aura changes every 10 levels**, six styles: a blue ring, motes
    circling, green motes rising, a violet rune circle, golden rays, a
    crown of light.
  - Casting adventurers low on mana meditate too.
- **Survival:** after 5 s without fighting, each regeneration step also
  brings back 0.4% of health and stamina, +0.02% per point. It trains
  while mending. *(To change, owner 2026-12-04: TWEAKS R8 — it trains by
  spending stamina, and the skill speeds stamina back in and out of a
  fight.)*
- **Stabbing:** the deep wound's chance is a skill: 4% + 0.25% per point +
  0.1% per level, times the class's aptitude (rogue 1.6, hunter 1.0,
  others 0.6), capped at 45%. Every blow with a stabbing weapon trains it.
- **The Assassin** (owner, 2026-11-30), a ninth class, the dagger
  specialist:
  - Stabbing aptitude 2.0, the best, and its deep wounds cut 1.3 times
    deeper than other classes'.
  - Frail: 80 health and +8 a level (Rogue 90/+9, Paladin 115/+12), and no
    magic.
  - Gear rule (`Data.CLASSES.assassin.gear`, checked in
    `Combat.can_use`): stabbing weapons only, no shield, light armour and
    caps only.
  - A little better at hiding than the Rogue.
  - It borrows the Rogue's sprites until it has art of its own
    (`"art": "rogue"`).
- **Luck:**
  - Kills: +0.3% drop chance per point, and +0.2% gold per point.
  - Gathering: 0.2% per point of an extra find.
  - Trained by killing and gathering.
- **Hiding (O; the spells tab moved to U):**
  - Each press is a try (15% + 0.6% per point, rogue +15%, hunter +10%,
    capped at 90%), a moment apart, costing a little stamina. It trains
    whether it works or not: you keep pressing.
  - Hidden, creatures and adventurers lose track of you, and your next
    blow hits 1.5 times harder.
  - Moving, acting or being hit gives you away. You are drawn faint.

**To add, in order of value for a single-player game:**

| # | Skill | What it does here | Needs first |
|---|---|---|---|
| 1 | Meditation | A key to sit and meditate: mana returns much faster while still; interrupted by moving or being hit. | Nothing |
| 2 | Survival | Faster health and stamina recovery out of combat; better results from food. Later: campfires. | Nothing (food: 7.3 cook) |
| 3 | Stabbing | Turns stab from a class number into a skill: chance = base + skill + level, class aptitude scales it. | Nothing |
| 4 | Thrown weapons | Throwing knives and axes: consumable, ranged, uses the shot code with its own skill. | Items, art |
| 5 | Hiding | Hide for 5 s (Hiding 0) to 15 s (cap), walking at 70% speed (TWEAKS R7): creatures lose track; an attack or a hit ends it, the first blow from hiding hits harder; 10 s rest before hiding again. Rogue and Hunter aptitude. | A "hidden" status effect |
| 6 | Herbalism (botany) | Gather herbs and roots from trees and plants for alchemy and cooking. | Herb resource (7.3) |
| 7 | Alchemy, Carpentry, Tailoring | Crafting trades at their artisans (7.3); each recipe list gated by its skill. | 7.3 |
| 8 | Luck | Small bonus to drop chances and rare finds. Passive, trained by killing and gathering. | Nothing |
| 9 | Taming | Tame a beast as a companion that follows and fights. | Companion AI |
| 10 | Riding | Mounts: faster travel. | Taming or stables, mount art |
| 11 | Enchanting, Disenchanting | Add a property to gear from materials; break gear down into materials. | Item instances with properties |
| 12 | Music | Instruments that calm or slow creatures, or buff the player. | A class that wants it |
| 13 | Spell power (magic attack) | Only if Magic is split into casting and power; otherwise merge into Magic. | A decision |
| 14 | Navigation | Boats on water maps. | Sea maps, boats |

**Skip in single player unless the owner says otherwise:** Leadership
(parties of players) and Stealing (other players; against townsfolk it
would need a crime system).

**Decided by the owner:** skills are capped by level (5.4), every class
starts every skill at 0, and there are no creation points, so new skills
need no creation-screen work: add the key to `Data.SKILL_LABELS` and train
it with `Combat.try_raise(rng, e, key, success)`. All skills, gathering
included, share the same cap.

## 8. Questions only the owner can answer

None open here: every question this section held is answered in
`docs/DECISIONS.md` (the Gladiator's bosses and combos 10 and 22, server mode
30 and 31, hunger and thirst 32, new skills 33, experience per skill point
12, skill caps 11, difficulty through BALANCE). Open questions are kept in
DECISIONS only.

## 9. How to add things (recipes for common changes)

- **A creature:** entry in `NPCS` (level, family, stats, drops, optional
  `casts`); a look in `tools/make_art.py`; a spawn in `sim/map_gen.gd` or
  `dungeon_gen.gd`; rebuild maps and art; `test_roster` covers the rest.
- **An item:** entry in `ITEMS`; an icon function in `make_art.py` `ITEMS`;
  add to `SHOP`, a drop table or a recipe; `test_item_rules` checks ranges.
- **A class:** entry in `CLASSES` with `mods`; a look in `LOOKS` and in
  `PLAYER_CLASSES`; update the class-count assertion in `test_creation`;
  add it to the robot if it is a melee class.
- **A spell:** entry in `SPELLS`; add to class lists; an icon in
  `spell_icons()`.
- **A key:** handle in `_unhandled_input`, list in the help lines in
  `_start_world`, add to the README table and to 5.9 here, add a robot check.
- **A painted interface element:** draw it in `_paint_chrome`, and add a
  robot check that reads its pixels.
