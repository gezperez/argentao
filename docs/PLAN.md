# Argentao: plan and handoff

This file is written for an agent picking the project up cold. It says what
exists, how to work in it without breaking it, what the owner wants, and what
to build next, in order, with enough detail to implement. Read sections 1 to 4
before changing anything.

Last updated at commit `f57995b` plus a large uncommitted working tree (see 3.4).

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
godot --headless --path . --script res://tests/run_tests.gd               # rule tests
godot --path . --script res://tools/playtest.gd                           # play-test robot (needs a window, ~3 min)
godot --headless --path . --script res://tools/balance.gd                 # class vs creature simulator
godot --headless --path . --script res://tools/build_maps.gd              # regenerate maps/*.json
python3 tools/make_art.py && godot --headless --path . --import           # regenerate art and sounds
```

Current results: rule tests 46 tests / 837 checks / 0 failures. Robot: 236
checks passed in most runs before the latest additions; see 6.1 for one
intermittent failure and re-run it after any change.

### 3.2 Layout

| Path | What it holds |
|---|---|
| `sim/world.gd` | The whole game simulation (1,100 lines). No nodes, no rendering. |
| `sim/combat.gd` | Pure formulas: hit, evasion, damage, armor, stab, bane, resist, prices, experience. |
| `sim/data.gd` | All content tables: `NPCS`, `ITEMS`, `SPELLS`, `CLASSES`, `RACES`, `QUESTS`, `RECIPES`, `SHOP`, constants. |
| `sim/entity.gd` | One actor (player or creature) and its save/load. |
| `sim/game_map.gd`, `map_loader.gd`, `map_gen.gd`, `dungeon_gen.gd`, `tiles.gd` | Maps: grid, JSON files, generators, tile ids. |
| `view/main.gd` | Renderer, input, interface (1,700 lines). Holds no game rules. |
| `view/art.gd`, `view/overlay.gd` | Asset lookup by logical name; a paint-callback Control. |
| `tests/run_tests.gd` | Headless rule tests. |
| `tools/playtest.gd` | Robot that plays the real game through real input. |
| `tools/balance.gd`, `build_maps.gd`, `make_art.py` | Simulator, map builder, art and sound generator. |
| `maps/*.json` | `overworld` (96x96, town + wilds) and `crypt` (48x40 dungeon). |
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

The working tree is far ahead of `f57995b`. Uncommitted and in use:
creature levels and families, bestiary, item level tiers, stab and bane and
percentage magic resist, the Gladiator class (dagger version, see 7.1), the
dark brass theme, the full interface rebuild, quick slots, console filters,
map exploration and map screen, spell icons, the redraw fix, the experience
rule change, and many new tests and robot checks. Ask the owner to push
before starting large work, so there is a clean base.

## 4. How to work here

### 4.1 Three kinds of test, and what each can see

1. **Rule tests** (`tests/run_tests.gd`): fast, headless, exact. Every rule
   change needs one. They cannot see the screen or input.
2. **Play-test robot** (`tools/playtest.gd`): opens the real game and drives
   it with key presses and clicks, checks game state, reads screen pixels,
   saves screenshots. It finds what rule tests cannot: layout, controls,
   stale drawing. Run it after every interface change.
3. **Balance simulator** (`tools/balance.gd`): every class against every
   creature at three levels of character. Run after number changes. Its gear
   lists are out of date for newer items; update them when you next use it.

### 4.2 Lessons already paid for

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
Two maps loaded from JSON, linked by exits. Town is a safe zone hostile
creatures cannot enter and nobody can fight in. Creatures never stand on exit
tiles. Dying drops a tenth of carried gold on the spot and wakes the
character in town. Loot falls on the ground and expires after five minutes.

### 5.2 Characters
Eight classes (`wanderer`, `warrior`, `mage`, `rogue`, `cleric`, `paladin`,
`hunter`, `gladiator`), five races (`human`, `elf`, `dwarf`, `halfling`,
`orc`), five attributes from a base of 18, ten creation skill points, a name.
Class `mods` multiply attack power, damage, evasion, shield use and ranged.
Health and mana come from class plus constitution and intelligence.

### 5.3 Combat (all in `sim/combat.gd`)
- Hit chance = 50% + (attack power - evasion power) x 0.4%, clamped 10..90%.
- Attack power = weapon skill, plus agility x tier (tier 0 below skill 31,
  then 1, 2, 3 at 31, 61, 91), times the class modifier, plus 2.5 per level
  above 12.
- Damage = (3 x weapon roll + weapon max / 5 x (strength - 15) + own roll)
  x class modifier.
- Armor absorbs a random amount in its min..max range; one blow in six lands
  on the head (helmet), the rest on the body (armor + shield). Minimum 1.
- Shield: adds half the Shields skill to evasion; a missed blow may be
  "blocked", which trains the skill.
- Stab (weapons with `"stab"`): chance by class (`mods.stab`, default 6%),
  x1.6 damage. Bane: +25% against a creature family.
- Bows need ammunition; arrows and spells need line of sight.
- Magic on the player: Resistance skill removes up to half, then warded gear
  removes its percentage.
- Stamina: swings and gathering cost it.

### 5.4 Progression
Skills rise by use. `xp_for_level(level) = round(60 x level^1.5)`. Creatures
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
- Top: console with coloured lines and Combat / Talk / System filters;
  minimap (shows only explored tiles) with the place name.
- Right: name, level line, experience bar, Inventory / Spells tabs, four
  worn-gear squares, 20 bag squares, gold, health / mana / stamina bars, six
  menu buttons, six combat stats, coordinates.
- Bottom of the view: ten quick slots, keys 1 to 9 and 0.
- Windows inside the view: shop / vault / forge list (right), bestiary or
  character sheet (left), map screen (centre).
- Theme constants are at the top of `view/main.gd` (`INK`, `BRASS`,
  `PARCHMENT`, bar colours). Headings use a system serif (Baskerville,
  Cochin, Georgia).
- Keys: WASD/arrows move, Space attack, F gather, G pick up, E talk/trade,
  Tab menu, T target, R shoot/cast, H Mend, I/O tabs, B bestiary,
  K character, N map, M music, F5 save, F9 new character, Esc close menu.
  In a menu a number key puts the highlighted item or spell on that slot.

## 6. Known problems

1. **Intermittent robot failure, cause unknown.** About one run in five, the
   Cleric reaches the merchant with 27 gold instead of 30 and cannot buy a
   hatchet (five checks then fail). It is *not* death during the spell tests
   (a check proves that). Unverified guess: the character dies on the walk
   back to town while a blocked path makes the robot wait without topping
   health up. The failing check now prints the game's last eight messages;
   run the robot until it fails and read them before fixing anything.
2. **Sprites are simple.** Flat shading, one look per class and race. This
   is the part furthest from the owner's taste.
3. **Helmets and armor do not show on the character**; only weapon and
   shield are layered, and shields only front and back.
4. **The Gladiator is the wrong design** (see 7.1).
5. **Balance is a first guess.** Mid and late creatures were tuned once by
   simulator; nothing was tuned after the bestiary's bonus experience.
   Fighting skills also rise slowly early on: a Warrior can kill five wolves
   without gaining a point of Weapons (about 8% per swing at skill 46).
6. **No README section for the newest keys in one place**; the README table
   is roughly current but check it when adding keys.
7. **`assets/` is large in git** (about 1,900 files with imports).

## 7. Roadmap

Build in this order unless the owner says otherwise. Each item lists what to
build, where, and how to prove it works.

### 7.1 Gladiator redesign: the unarmed fighter (owner's request, do first)

**What the owner wants:** a melee class that does not use weapons. It fights
with knuckles and has a chance to paralyse creatures; that chance grows with
a skill for unarmed combat.

**Design (our own numbers):**

- New skill `brawling` ("Brawling"), trained by landing or missing unarmed
  blows. Add it to `SKILL_LABELS`, `CREATION_SKILLS`, the character sheet.
- New item trait `"knuckles": true` on weapon-slot items. A character is
  *unarmed* when the weapon slot is empty **or** holds knuckles. Add
  `Combat.is_unarmed(e)`.
- Unarmed blows use `brawling` instead of `melee` for attack power, and a
  class modifier `mods.unarmed` (Gladiator 1.15; others 0.6). Unarmed damage
  uses a fist roll that grows with level for the Gladiator
  (`2 + level / 2 .. 5 + level`), plus the knuckles' min/max.
- **Paralysis:** on an unarmed hit, chance = `5% + brawling / 5`
  (so 5% at skill 0, 25% at 100), Gladiator only (others 0). The target is
  paralysed for 3 seconds: cannot move, attack or cast. Bosses are immune or
  halve the duration; decide and test.
- **Two hands** (optional second step): Space is the right hand (damage),
  a second key is the left (faster, weaker). Two short sequences give a
  temporary bonus: left-left-right raises damage and speed per hit landed,
  up to five charges, lost on a miss or three seconds without a hit;
  right-right-left gives armor for a few seconds. Build paralysis first and
  ship it; add combos after the owner has played it.
- Gladiator loses `stab` and the dagger start; starts with basic knuckles.
  It may still equip daggers (then it is not unarmed and loses the above).
- Add three or four knuckle items across the level ladder, with icons.
- Remove `twin_blades` or give it to the Rogue.

**Needs first: a status-effect system.** There is none. Add to `entity.gd`
`effects := {}` (name -> ticks left), tick them down in `World.step`, and
check them in `try_move`, `try_attack`, `try_cast`, `try_shoot`,
`try_gather` and `_ai`. Emit events when applied and when they end. Save
them. Draw a marker over affected creatures in the overlay. Build it
generally: 7.3 and spells will reuse it (slow, poison, daze).

**Prove it:** rule tests for `is_unarmed`, brawling training, chance at skill
0 / 50 / 100 measured over many rolls, paralysed creatures neither move nor
attack for the duration and resume after, other classes never paralyse,
boss rule, save round trip. Robot: a keyboard Gladiator campaign that kills
wolves bare-handed and observes at least one paralysis event. Balance run
for Gladiator against Warrior at all three tiers.

### 7.2 Close the known problems
6.1 first (measure, then fix), then update `tools/balance.gd` gear lists and
re-tune after the bestiary's bonus experience.

### 7.3 More trades and artisans
Alchemist (potions from gathered herbs), carpenter (bows, shields, arrows:
move those recipes off the smith), tailor (cloth and leather), cook (food
that restores stamina or grants a short effect via the status system).
Each is an NPC with `crafter` generalised to a `"trade"` id, its own recipe
list, a gold fee per craft, and a skill. Cap trade skills by character level.
Add a herb resource tile.

### 7.4 Bigger dungeons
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

## 8. Questions only the owner can answer

1. Gladiator: should bosses be immune to paralysis, or just resist it?
2. Gladiator: build the two-hand combos, or keep it to paralysis?
3. Server mode: what should change in the world while you are away?
   (respawns only, or also prices, weather, events, creatures growing
   stronger?)
4. Server mode: your Mac only, or a hosted server?
5. Difficulty: the Warrior finishes the bandit quest at level 3 to 4 using
   up to eight potions and sometimes dying once. Harder, easier, or right?
6. Should hunger and thirst exist? The interface left room; the rules have
   none.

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
