# The engine in C++: the whole simulation compiled

Written 2026-12-03 on branch `server-round`, after SPLIT W1 to W7 and M1
to M5 (`6ec237d4`). The owner's brief: **plan as if every engine of the
game may be rewritten in C++ (or whatever language it needs), then plan the
logic changes that go with it.**

This plan replaces `docs/SPEED.md` S8, S9 and S10 (section 9 says what
happens to each) and re-orders `docs/SERVER.md` (section 8). The rest of
SERVER.md (accounts, network, the headless server, hardening) stands.

## 0. Why the whole simulation, not the inner loops

Measured with `ai_bench` and `BENCH_PROFILE=1` on the evening world
(2026-12-03, one player, outline on):

| Part of a tick | µs |
|---|---|
| The whole tick | about 1,700 |
| The player's zone (full detail) | about 400 |
| Adventurers' decisions and fights, creatures, townsfolk (all zones) | about 1,400 |
| `walk_to` | 103 |
| `near` (the grid) | 83 |
| `find_path` (0.2 calls a tick) | 60 |
| `anyone_near` | 17 |
| `senses` | 8.6 |
| `has_los` | 8 |

S9's list (paths, line of sight, the grid, flow fields) is about 16% of the
tick. Compiling only those gains about a sixth. The cost is spread through
the GDScript decision code and the loops over bodies: there is no single
hot spot left after S1 to S7c.

The server is meant for **about 50 people online at once, each possibly in
a different zone** (SERVER 6.2). Each of them needs their zone in full
detail. At about 400 µs per full zone, 50 full zones are about 20 ms
before the rest of the world, the network and saving: inside the 50 ms tick
on paper, with no room for busy zones, for a small cloud machine slower
than this Mac, or for growth. Compiled code over packed data runs this kind
of code 10 to 50 times faster (SPEED 1.5 measured threads on GDScript
objects at 0.39 times one thread, and plain arrays at 5.9). So the target
of this plan is:

- **50 players in 50 zones, the 3,000-character roster with 600 online,
  under 5 ms a tick on one core** of the server, and
- **zones on several cores** for anything beyond that (step E10).

## 1. The language

**C++20 through Godot's extension (GDExtension).** The owner chose C++
(SERVER 6.1). Rust (through `godot-rust`) would also work and is safer
with memory, but the binding is younger and the owner's answer stands. C#
is out (owner).

Rules for the C++ code:

- **No Godot types in the core.** The core library (`engine/`) builds
  and tests without Godot: plain C++ and the standard library. Only a thin
  binding (`native/`) knows Godot. This keeps the server free to become a
  standalone program later and makes the core testable by itself.
- **Data-oriented.** A zone holds its bodies as arrays of plain fields
  (position, health, timers, target, kind), not one heap object per body.
  Rare or rich state (bags, quests, memory, talk lines) stays in records
  keyed by id.
- **Nothing thrown inside the tick; loaders may throw at start** (parse
  errors of files and saves), so `native/` builds with exceptions on. No
  RTTI and no allocation in the tick where it can be helped (scratch
  buffers reused per zone).
- **Doubles for every non-integer, no fast-math**, 64-bit integers where
  GDScript has `int`. GDScript's `float` is a double and its `int` is 64
  bits; matching them is what lets the port be proven equal (section 4).
- `clang-format` with one style file; warnings as errors.

## 2. The shape

```
            ┌──────────────── Godot ─────────────────┐
 view/      │ the screen: map, bodies, bag, shops... │   reads a snapshot,
 (GDScript) │ talks only to GameLink (SERVER SV1)    │   sends intents
            └───────────────┬────────────────────────┘
                            │ GameLink: in process, or over the network
            ┌───────────────┴────────────────────────┐
 native/    │ the binding: World, Zone, Snapshot,    │   GDExtension classes,
 (C++)      │ Dump, Intent  as Godot classes         │   no rules in here
            └───────────────┬────────────────────────┘
 engine/    ┌───────────────┴────────────────────────┐
 (C++,      │ the rules: zones, bodies, combat, AI,  │   no Godot headers;
  no Godot) │ towns, quests, events, saves, dice     │   builds and tests alone
            └───────────────┬────────────────────────┘
 content/   ┌───────────────┴────────────────────────┐
 (JSON)     │ items, creatures, classes, spells,     │   one source of truth,
            │ maps (maps/ already), the outline table│   read by both engines
            └────────────────────────────────────────┘
```

- **The server** is headless Godot with the extension (SERVER SV6): Godot
  already gives the WebSocket and TLS, the export and the logs. A
  standalone server program (the core plus a small network layer, no
  Godot at all) becomes possible because the core has no Godot in it; it
  is not planned (decision 4 below).
- **The offline game** is the same: the client loads the extension and
  runs the world in process through the in-process GameLink.
- **The tests, the robot and the tools** keep working through a
  GDScript stand-in (section 6) until each is moved.
- **Builds:** macOS Apple Silicon (the owner's Mac and the client), Linux
  x86_64 and arm64 (the server). The browser client (SERVER 6.4) is a thin
  client and does not run the engine, so no WebAssembly build is needed;
  if the offline game is ever wanted in a browser, the core builds with
  Emscripten because it has no Godot and no threads it cannot do without.

## 3. What gets ported, and what does not

The sim is 19,529 lines today. Of them:

| Part | Lines | What happens |
|---|---|---|
| Rules: `world.gd` and the files split from it, `entity.gd`, `combat.gd`, `events.gd`, `sessions.gd`, `adventurers.gd`, `outline.gd`, `ai/` | about 12,000 | ported to `engine/` |
| Map generators: `map_gen.gd`, `city_gen.gd`, `dungeon_gen.gd` | about 1,500 | **stay in GDScript** as build tools: the world loads its 97 maps from `maps/` and does not call them during play (checked 2026-12-03) |
| `world_spec.gd` | 529 | its `AREAS` table is read during play (sessions, sides): exported to `content/` like `data.gd` |
| `data.gd` (2,403 lines, 30 tables) | data | exported to `content/*.json` by a tool; both engines read the JSON (E1) |
| `outline_table.gd` (2,371 lines) | data | exported to JSON the same way; or dropped with the outline (decision 3) |
| `game_map.gd`, `map_loader.gd`, `tiles.gd`, `props.gd` | about 500 | ported (the engine loads maps itself) |

Expect about 20,000 to 25,000 lines of C++ for the 12,000 of rules, plus
the binding and the tests.

## 4. How the port is proven

The project's strength is its proofs: about 60,000 rule checks in
`tools/test_all.sh` and `tools/same_world.sh` (33,204 body checkpoints).
The port keeps both and adds one that only a port can have: **the two
engines side by side, tick by tick.**

1. **Bit-for-bit, then free.** The C++ engine reproduces the GDScript
   engine exactly: the same dice, the same order, the same numbers. Then
   `same_world` can run the GDScript world and the C++ world from one seed
   and compare every body at every checkpoint. A difference is found at
   the tick and body where it starts, not as a vague change in balance.
   After the flip (E9) the GDScript rules are retired and the C++ engine is
   free to change rules like any other step. (Decision 6: the alternative,
   "new dice, proven by statistics", is cheaper and much weaker.)
2. **What "the same" needs**, found by reading `sim/` on 2026-12-03:
   - **The dice.** Godot's `RandomNumberGenerator` is PCG32; `randi_range`
     (96 uses), `randf` (45) and `randf_range` (3) have exact formulas in
     Godot's source (`core/math/random_pcg.*`). The engine copies them.
     The Godot source files were downloaded as reference (engine/THIRD_PARTY.md).
   - **Known difference: zone order after a load.** A fresh world walks
     zones in insertion order; the game's own save is written with
     `JSON.stringify`, which sorts keys, so a *loaded* world walks them
     sorted. The C++ loader keeps the order of the file it is given
     (`World::zone_order`), so it equals whichever GDScript world made the
     file; tools/save_dump.gd writes unsorted to prove it. Do not chase
     this as a bug.
   - **`hash()`** (11 uses: seeds for the roster, the outline, map rivers,
     an adventurer's sociability and signature, talk lines, event rolls,
     the map check). Godot's string hash is a fixed formula; the engine
     copies it. The array hash in `world.gd` (the map check) is replaced
     by a hash of the map file at E1.
   - **Order.** A Godot `Dictionary` keeps insertion order; where the
     rules walk a dictionary the engine uses an insertion-ordered map.
     Sorts: 15 places; all but one give a full order (ties broken by id).
     The exception, `adventurers.gd:180` (shop items by price), sorts with
     Godot's unstable sort: step G1 adds a tie-break first.
   - **Float functions.** `sin`, `cos`, `pow` (11 uses) give the same
     answer from the same C library on one platform. The server runs on
     Linux only, so equality is checked on Linux and on the Mac each, not
     across them.
   - **Strings used as keys** (583 `.get("...")` and `.set("...")` reads,
     13 meta fields, 39 `.call(` and 19 `Callable`): the engine turns them
     into fields, enum values and function tables. Each one is a place to
     check by hand; the dump (below) is what catches a mistake.
3. **The dump.** One text format both engines write: every body (id,
   zone, tile, health, mana, timers, target, intent, bag hash), every
   zone's dice state, the events of the tick. `same_world` grows a mode
   that runs both engines and compares dumps (`tools/same_engine.sh`).
4. **Recorded cases per system.** Before a system is ported, a recording
   mode in GDScript writes the inputs and outputs of its functions
   (for example every blow of 2,400 ticks: attacker, defender, dice state,
   result). The C++ system replays them all and must give the same answers.
   This proves a system long before the whole engine runs.
5. **The rule suite moves last.** The 10,193 lines of tests call `w.` in
   1,712 places (124 distinct names). They keep running through the
   GDScript stand-in of section 6 against the C++ engine. A test is
   rewritten in C++ only when it is cheaper than keeping its stand-in.

## 5. The port, step by step (line "Engine")

Every step: the game plays as before, `tools/test_all.sh` at 0 failures,
the robot passing, one commit per step. Steps E0 to E3 can start now; E4
on wait for SERVER SV3 (section 8), because SV3 changes the shape the port
copies.

**G. Preparation in GDScript** (small, before E2):
- **G1.** Full orders everywhere: the tie-break in `adventurers.gd:180`.
  Changes the dice once if any tie happens; records a new reference.
- **G2.** All dice through one place (`sim/dice.gd`: `range`, `chance`,
  `unit`, `pick`), so every one of the 144 dice calls has one C++
  counterpart and the recording of section 4.4 can log them.
  Same world.
- **G3.** The dump format of section 4.3 written from GDScript, and the
  recording mode of 4.4. Same world.

**E0. The toolchain** (days). `scons` and the `godot-cpp` sources, and the
Godot source files for the dice (downloads: each named with its source
and size first; the owner's yes is in SERVER 6.5). `engine/` builds with
CMake or scons into a static library and a test program; `native/` builds
the extension for macOS arm64 and Linux x86_64 and arm64. A test loads the
library in Godot and calls one function. The build is a script in `tools/`
that the test script runs.

**E1. Content as data** (a week). A tool exports `data.gd`'s 30 tables and
`outline_table.gd` to `content/*.json`; `data.gd` then loads the JSON
(one source of truth, same world). The engine loads the same files and the
97 map files and `world_spec.gd`'s `AREAS`. A test: both engines hash
every table and every map to the same number.

**E2. The core state** (a week). Ids, the zone (bodies as arrays, rich
state in records), the 148 fields of `entity.gd` sorted into hot (arrays)
and cold (record), the dice of section 4.2, the clock and timers as ticks,
saves read into the engine (the save format stays JSON, same files).
Test: load a save in both engines, dump, compare.

#### E2 design proposal (Engine line, 2026-12-03, for review; nothing built)

*What E1 and E3 showed that shapes this:* the boundary between GDScript and
C++ costs about 0.2 to 0.5 µs a call and more with arrays, so anything the
rules do per body per tick must run entirely inside C++ (E3's grid in C++
gave nothing while bodies lived in GDScript, see its line above). E2 is where
bodies move across. The 148 `var` lines of `sim/entity.gd` (counted
2026-12-03) are the list below.

**1. Ids and handles.** A body keeps its integer `id` (32 bits; GDScript's
`_next_id` counts up from 1 and ids are never reused: saved in `next_id`).
The engine finds a body by `id` through one table per world
(`id -> (zone, slot)`), and everything that refers to a body (target,
claimed_by, group members, threat, errands) stores the `id`, never a slot
or pointer, exactly as GDScript does today. A body moves zones by being
removed from one zone's arrays and appended to the other's (as `World.
_move_to_zone` does now); its id stays.

**2. A zone is arrays (struct of arrays), in the order GDScript walks them.**
`w.entities` is a Dictionary and Godot keeps insertion order: erase then
insert puts the key last. Rules that walk `entities.values()` (the zone
step, `_fill` of the grid, the far zones) depend on it, and the port is
proven tick by tick, so the order has to be reproduced exactly. The zone
therefore keeps its bodies in an **append-only vector of rows with
tombstones**, compacted when more than half are tombstones (order kept), the
way an insertion-ordered map is built. No free-list reuse of slots (it would
change the walk order). The senses grid (`engine::Grid`, already written)
files `id`s and reads positions from the rows. The occupancy map becomes a
`width * height` array of `int32` ids per zone (-1: empty); `engine::Space`
then reads it directly instead of receiving the Dictionary.

**3. The 148 fields, sorted** (by how often the tick reads them; counted by
script against `sim/entity.gd`, 2026-12-03: **62 hot, 17 warm, 67 cold, 2 left
to the engine**):

- **Hot row** (62 plain fields, one row per body in the zone's arrays; all
  read or written in the tick's decisions, fights and moves): `id kind
  template faction side family` (enums, below), the flags `alive hostile
  vendor banker crafter boss hidden ghost meditating mounted sailing
  safe_mode rich fight_seen guard_post`, `pos prev_pos heading goal home
  loot_at` (x, y), `hp max_hp mana max_mana sta max_sta level hp_gain
  mana_gain regen`, `min_hit max_hit armor attack_delay move_delay
  aggro_range`, the timers as int64 ticks (`move_at attack_at cast_at item_at
  wait_until flank_until last_turn moved_tick last_hit_tick respawn_at
  blocked_ticks decisions`), `target_id claimed_by group fight_seen_id
  activity cell tokens`.
- **Warm block** (17 fields, per body, read in fights, not every tick):
  `skills attrs worn_applied equipment effects effect_power effect_source
  ability_ready threat percept bold greedy loyal last_hit xp_reward gold_min
  gold_max`. The map-like ones (`skills attrs equipment effects
  effect_power effect_source ability_ready threat`) are **insertion-ordered
  small maps**: GDScript walks a Dictionary in insertion order, and
  erase-then-set puts the key last, so the container keeps exactly that
  (an inline small-vector of key/value pairs, 8 inline and a heap fallback
  past that, no cap and no failure). Never "sorted by id".
- **Cold record** (67 fields, one heap record per body, keyed by id,
  touched on rare events: shopping, banking, quests, saving): `class_id
  race_id grandfathered spill gate_at next_blow home_zone newcomer points
  side_changes army rank armies_joined pardon_left concord_kills
  display_name color first_blow_tick hurt_player xp gold inventory bank
  bank_gold quests bestiary hotbar learned spell_ready abilities control
  shrug ward gaze sure_blow rain kit mind speak_ready errand booked path
  path_goal path_wait path_fails errands_done record war_kills reputation
  carrying tint ambush last_fight hide_ready former_side gender head origin
  sociable _legacy_party npc_role fight_spell fight_spell_key session_end
  logout_at skill_base practice`. Every map-like field here (`inventory
  bank quests bestiary reputation record war_kills points practice
  skill_base`) is also an insertion-ordered map. Fields the fights read per
  blow (`shrug ward gaze sure_blow rain`) and the route `path` move to the
  warm block if the first profile of E4 asks.
- **Left to the engine** (2): `zone` (which zone's arrays hold the row) and
  `_grid_ref` (the grid is the engine's own).

Strings (names, template ids, item ids) are interned to integers once at
load from `content/`, numbered in the JSON key order of their table, and
every `for id in Data.X` walk in the rules runs over that same order. The
cold record keeps the text a save needs. The row sizes are not estimated
here: the timers are int64 and the first commit measures `sizeof` of the
three structs.

What is fixed now is the rule: **a field is hot if the decision code of any
tick reads it for a body that is not the one acting.** The exact placement
of the warm and cold fields is settled when E4 to E7 need them.

**4. The dice and the clock.** `engine::Dice` holds the world's PCG32 state
(and each far zone's own, `z["rng"]`) with the formulas of Godot's
`random_pcg` (E4 asks for those Godot source files); `sim/dice.gd` (G2)
already has one function per draw kind to mirror. The tick counter and all
timers are `int64` ticks, as now.

**5. Saves.** The save stays JSON with the same keys. E2 reads it into the
engine (and E8 writes it): `load_state` parses with `engine::json` (written
in E1; it keeps integers and whole floats apart), fills the zones' arrays in
the saved order, and `save_state` writes the same text. The test the plan
already names: load a save in both engines, dump (G3's format), compare;
then save from both and compare the files.

**6. No proxies before E9.** Until the flip, GDScript owns the live state
and the C++ engine runs **its own copy**, loaded from a save or from a G3
dump, for recorded-case replay and shadow runs (sections 4 and 5). The
stand-in proxies (section 6) exist only from E9 on: a hybrid where the live
tick reads C++ rows through proxies would pay the boundary cost E3 measured
on every field.

**Answered by the coordinator (2026-12-03), E2 approved to build:** (1) enums
from interned strings, numbered in JSON key order; (2) effects, `threat` and
every other map-like field are insertion-ordered small maps with no fixed
cap (above); (3) the player is a normal body; (4) exceptions: nothing is
thrown inside the tick, loaders may throw at start (section 1 says so).
The first E2 commit (the zone layout and the save loader with its
two-engine dump test) goes to the coordinator for review before E2 goes on.

**E3. Space** (a week; this was S9). The grid (`near`, `anyone_near`),
`find_path`, `has_los`, `walk_to`'s steering and the towns' flow fields.
Pure functions over packed arrays, so **they are wired into the GDScript
engine at once** behind the same names, with the GDScript version as a
fall-back when the library is missing. Each: 1,000 random cases against
GDScript, same world on 2,400 ticks, the bench twice. The first speed the
owner can measure.

**E4. Bodies and blows** (two weeks). Starts after `docs/TWEAKS.md` R2 to
R5 have landed. Combat (`combat.gd`), effects and
timers, spells, items and the bag, death, the ground, respawns. Proven by
the recorded blows and casts of section 4.4.

**E5. Creatures** (one to two weeks). Creature inputs, wander, chase,
flee, packs, casting. Recorded decisions replayed.

**E6. Adventurers** (three to four weeks: the largest). Senses, inputs,
reflexes, the reasoner, tasks, profiles, memory, steer, groups and the
player's team, every action in `ai/actions/`. Recorded decisions replayed;
then a decision shadow (decided 2026-12-04): in the bench, every adventurer
decision and action choice is made by GDScript and also by C++ from the same
snapshot (body, percept, group, dice state), compared live through the
GDExtension for 2,400 ticks; a difference stops the run and writes the case.
The zone-level shadow run (both engines ticking, compared by dump) needs the
C++ side to own bodies, ground and towns, so it moves to the end of E7.

**E7. The world around them** (three to four weeks). Towns, travel and
harbours, quests, the bank, crafts, armies and war points, events (the
Border, the War Muster), sessions and the roster, adventurers' arrival and
growth, the tiers and the outline (unless decision 3 drops them).
At the end of E7: the first zone-level shadow run: zones of the bench world
ticked by both engines side by side for 2,400 ticks, compared by dump.

**E8. Saving** (a week). The engine writes the save itself, the same JSON,
version number and migration step (needed anyway by SERVER SV4).

**E9. The flip** (two weeks). The C++ engine runs the tick. `World` and
`Entity` in GDScript become the stand-in of section 6. `same_engine` runs
clean on 2,400 ticks of the bench world and the whole rule suite passes
through the stand-in. The GDScript rules are deleted in their own commit
(tagged, so they can be read in history). From here every rule change is
C++.

**E10. Zones on several cores** (one to two weeks). Needs SERVER SV3
(each zone its own dice, events and queue of "things for the world").
A pool of threads runs the zones of a tick side by side; the queues are
applied in a fixed zone order after. Test: the same world on 1, 2 and 8
threads, dump for dump.

**E11. Measured against the target.** A bench mode with N robot players
in N zones (`tools/bench_players.sh`, new), on this Mac and on a cloud
machine of the size SERVER section 2 names: 50 players under 5 ms a tick
on one core. Then decide how far to grow the world (more adventurers, more
zones, the outline off).

**After E11 (not part of this plan):** AI A10, "adventurers live like players" (`docs/AI.md` A10), is planned for after the whole C++ refactor and is written in C++ only. Nothing in E7 to E11 changes for it.

### 5.1 Scale check of E7 to E10 (Engine line, 2026-12-04; owner's target of 10,000 players over several machines, DECISIONS 670c0bab and 28bdf998; SCALE.md 19)

The test is the two rules of section 4 on a feature: a zone's step reads and writes only its own zone (what crosses zones is a message applied in a fixed order), and nothing global is read or written inside the tick. Fixed ground: blows, shots, casts, threat and sight never leave a zone (DECISIONS 28bdf998), so the C++ zone step needs no other zone's rows for them. What crosses zones is travel, chat, teams, trade, friends, events and armies. **State of the C++ port today** (grep of `engine/src/zone_step.cpp`, `team.cpp`, `think.cpp`, `spells.cpp`, `kill.cpp`): the zone step touches `Zone`, `Env`, `Runtime` and the read-only parts of `World` (the name tables, factions, sides); it reads no other zone, no `groups`, `event`, `roster`, `where` or `tick` of the world; the dice are the zone's own (`z.rng`, set and stored around every draw); `Runtime` (the grid, occupancy, walkers, chars, needy cache) is per zone; the only statics are `const` tables. Where today's World or the port breaks the rules, and the slice that fixes it:

| # | Place | Breaks | Fixed by |
|---|---|---|---|
| 1 | One `World` object holds `zones`, `entities`, `groups`, `where`, `event`, `roster`, `tick` (GDScript `sim/world.gd`; C++ `engine::World` mirrors it as saved) | one owner for everything | E7: each slice that ports a world-owned rule (teams `group|...`, events, roster, armies, war points, bank, quests) takes its inputs as a message list and writes an outbox, never a read of `w.groups` or another zone. E9: the stand-in keeps the world-owned parts (groups, event, roster, hour) in one `WorldState` apart from `Zone`s, reached by message calls only. The audit of SCALE 19.5(1) is made over `engine::World` at the end of E7h |
| 2 | Global ids: `World::next_id` is one counter | ids would clash across machines | the E7 slice that ports spawning (adventurer arrival, a creature's spawn, event spawns) allocates from the zone's own id range (SV3 names it); respawn keeps the id; a body that travels keeps its id and is written to the destination's table. The range is saved with the zone (E8). Until then the C++ port never allocates an id (it only respawns) |
| 3 | `World.rng` and the world dice (five places in `world.gd`) | rolls depend on the order of all zones | the zone step already uses only `z.rng`. The five world-level rolls (arrival, event rolls, outline catch-up and the like) each move to the zone they happen in when their rule is ported (E7d arrival, E7e events, outline); `World::rng` is then unused and removed at E9. SV3 changes the dice once: a new reference world, in its own commit |
| 4 | Cross-zone reads: `Group.leader_zone`, `front_distance`, `Events.zones_of`, the armies' counts, `where`, the party panel, trade's "close by" | a zone reading another zone's bodies | E7: they are recorded answers today, listed in "Recorded world answers still to port". Each becomes a message or its reply when ported: a team's member in another zone is a `group` message and the leader's zone a field of the team (world state), never a scan of rows; the zones an event holds come in the `event` message; war points leave the zone as an outbox line. Inside one process a shortcut behind the same function is allowed, as SCALE 19.5(4) says |
| 5 | One tick loop: `_zone_order`, `_apply_outboxes` and the players settled "in order of id" before the zone loop | ordering across zones | `zoneclock::order` (ported) is a pure list of zones; E10 runs the zones of one tick on threads and applies outboxes in that fixed order after. Per-player settling (respawn changing zone, pardon timers) moves into the zone the player is in, plus a `travel` message when it changes zone: the E7 slice for respawn and the pardon |
| 6 | Interned names: `World::names` | a table written during the tick would need a lock | frozen after the load (`nm()` throws on an unknown name); the content is read at start and never grows. Any later slice that wants a new name at run time (a new effect, a new skill) must add it at load. Stays that way |
| 7 | `Runtime::needy`, the senses grid, the walkers, `chars` | per zone and rebuilt, no sharing | nothing to fix; keep them in `Runtime`, never in a static. The shadow tools (`zone_shadow`) build one per zone |
| 8 | World clock and economy: `hour`, the weekend flag, the price table, the event timer | read from shared variables | E7 (towns, shops, events): they arrive in the zone as a `clock` message with the tick; a zone never reads the world's `tick` itself (the step takes `Env::tick`) |
| 9 | Saves: one world file | a machine cannot save only its zones | E8 writes per zone (the zone's rows, its dice and clock, its id range) plus the world-owned part; the same JSON for the stand-in |
| 10 | Tests and recordings assume one tick | no per-zone replay | the E7 shadows already run per zone (`zone_shadow`), and the recordings are per rule; E7h adds the inbox (messages with their tick) to what a zone's run is made from, so a zone can be replayed alone |

Also said for every later slice: no static mutable state, no iteration over an unordered container where the order shows, no wall clock; the last bullet of 7.5 ("What a feature must respect so E10 stays possible") stands.

## 6. The GDScript stand-in during the port

From E9, `sim/world.gd` and `sim/entity.gd` become thin classes over the
engine: `w.entities`, `w.player`, `e.hp`, `e.tile`... read and write the
engine's fields through the binding. Only the 124 names the tests use and
the 88 names the view reads need a stand-in; the rest is deleted. The view
stops needing it when SERVER SV1 (GameLink) is done; the tests keep it as
long as they are in GDScript. The robot drives the game through the view,
so it never notices the engine changed.

## 7. The logic changes

The port itself changes no rule. These are the changes the new engine
needs or makes possible, in three groups.

### 7.1 Shape changes: done in GDScript first, so the port copies them

These are SERVER SV2 and SV3. They change how the world is organised, not
its rules, and the tests prove them today.

1. **Many players** (SV2). `World.player` becomes a set of players. Every
   rule that says "the player" says "a player": tiers and zone order from
   all players' zones (nobody online: outline, or full if decision 3 drops
   the outline), one event queue per player, asks, invites, pardon waits,
   respawns, `visited`, `explored` and the harbour question on the
   player's own body. Real players are targets of other players on
   unsecure maps (level-10 protection, SERVER 6.7).
2. **No "zone in use"** (part of SV3). `_use_zone` swaps `map`,
   `entities`, `occupancy` and `ground`; every function instead gets the
   zone it works on. In C++ this is natural; doing it in GDScript first
   makes the port a translation.
   **Coordinator, 2026-12-03, at SV3's review: moved to the port (E4 on).**
   In GDScript it means changing every rule in `world.gd` at once, in the
   file the Engine line is editing; the C++ zone objects do it naturally.
   The port reads `_use_zone`'s swap as "this zone's rows" and passes the
   zone explicitly.
3. **Zones that stand alone** (SV3). Each zone its own dice (seeded from
   the world's seed and the zone's name), its own event list, its own
   range of new ids, and a queue of "things for the world" (a body leaving
   for another zone, a team or side change, a war point, a bank or market
   change), applied in a fixed zone order when all zones have run. Changes
   the dice once: a new reference world, in its own commit.
4. **Intents** (SV1, SV2). A player's actions arrive as intents queued by
   GameLink and applied at the start of their zone's step, so the order is
   the same every run, and so the server can check each one (distance,
   cooldown, cost, line of sight, whose bag) before it happens.

### 7.2 Engine changes: done in C++ during the port

5. **Typed bodies.** The 148 fields of `Entity` become typed fields; the
   583 string-keyed reads and the meta fields become fields or enums;
   templates, classes, spells and items are numbered at load
   (names stay in the content files and the saves).
6. **Snapshots** (SERVER SV1, SV5). The engine writes, for each player,
   what they may see: their zone's bodies, ground and map changes, their
   own stats and bag, their events. Only what changed since the last one.
   The in-process GameLink and the network one send the same thing.
7. **A real-time loop** (SV6). 20 ticks a second from the server's clock,
   catching up at most a few ticks after a pause, never more; the length
   of every tick logged; an alert when one runs long.
8. **Saving while running.** A save is a copy of the changed zones and
   characters taken between ticks and written by another thread, so an
   autosave never stalls the world (S7c's changed-zones-only, kept).

### 7.3 Simplifications the speed allows (each the owner's call)

9. **The outline and the quarter rate** (SPEED S5, S7, S7b). They exist
   because GDScript could not run the whole world in full. In GDScript the
   full world at full rate cost about 19.9 ms a tick before the speed
   steps (SPEED, top); compiled at 10 to 20 times, about 1 to 2 ms, less
   with S2 to S6's savings ported. If E11 confirms it, **the whole world runs full rules at full
   rate**: one rule set instead of two, no outline table to rebuild after
   every rule change, no "same lives" calibration, and adventurers of
   opposite sides fight each other everywhere again (the one loss S7 had).
   Sleeping zones (S7c, far zones kept as records) stay: they cost nothing.
   Decision 3.
10. **The world can grow.** With the tick at a few ms, more adventurers and
    more zones cost little. How many is a game question for after E11.

### 7.4 The tick itself: what is sound and what changes

Read on 2026-12-03 (`World.step_begin`, `step_some`, `_step_zone`,
`view/main.gd` 830 to 1000).

**Sound, and kept:** one tick is a fixed order (the player's zone, the
zones beside it, the rest, then a "finish" phase for sessions, events and
teams); every body's timers are "ready at tick N" (S2); idle bodies sleep
(S3); once-a-second work runs per zone when a second boundary was crossed;
the cross-zone work (sessions, events, teams) already sits in the finish
phase, after every zone has run. That last point is the right shape for
zones on several cores.

**To change**, in the step named:

- **T1. Player actions arrive at any moment** (SV1, SV2). The view calls
  `world.try_move`, `try_attack`, `try_cast`... straight from key presses,
  and the tick is spread over frames (`step_some` with a time budget), so
  an action can land between two slices of a tick, while other zones are
  still to run. `_turns_open` and `_due` exist to patch the timers for
  that. With intents queued and applied at the start of the player's zone
  step, the patch goes, and the result no longer depends on frame timing.
  A server requires this.
- **T2. A body that changes zone mid-tick can act twice** (SV3). Bodies
  move to their new zone at once; if that zone has not run yet the body
  is stepped again, and `_extra_turn` takes one tick off every timer to
  make up for it. With zone changes in the "things for the world" queue
  (applied after all zones), a body acts once per tick by construction,
  and `_extra_turn` goes.
  **Done in SV3 (`9a5154f8`, 2026-12-03):** the outbox, and `_extra_turn` is
  gone (docs/SERVER.md 14). Per-zone dice are `c4ae965c`. Not done: removing
  `_use_zone` itself and a range of ids per zone (14, "what is not here"): E4
  starts from a world whose zone state is reached through the zone record.
- **T3. Whoever is older acts first** (after E9: it changes the dice). Bodies act in the order they were added to their
  zone, every tick. Two blows in one tick: the older body's lands first,
  always. Harmless between creatures; unfair between two real players.
  Fix: start each tick's walk at a place in the list that turns with the
  tick (cheap, same for everyone over time), or shuffle with the zone's
  dice. Recommended: the turning start.
  **Answered 2026-12-03: yes, rotate.** Each tick the zone's walk starts
  `tick mod n` places into its list of bodies. Built in C++ right after
  the flip (E9), once the tick-by-tick proof against GDScript is done; it
  records a new reference world in its own commit.
- **T4. The clock belongs to the view** (SV6, E9). `view/main.gd` decides
  when a tick starts and slices it over frames. The server has no view:
  the engine gets its own fixed-step loop (20 a second from the server's
  clock, at most a few ticks of catch-up, the length of each logged). The
  offline game calls the same loop; slicing over frames is no longer
  needed once a whole tick costs about 1 ms.
- **T5. One player's needs in the tick's start** (SV2). Pardon wait,
  respawn and the Homeward Gate are settled for `player` alone in
  `step_begin`; they become per player, in that player's zone step.
  *SV2 (2026-12-03):* they are now per player but still in `step_begin`,
  in order of player id (a zone step cannot move a body to a zone the tick's
  order was worked out without). They move into the zone step when SV3's
  "things for the world" queue exists; the port settles them the same way.
  The event key for one player is `to_player`; events carry `target_id`,
  `source_id` and `mine_id` and the link makes `on_player`/`by_player`/`mine`
  for its own player.
- **T6. Three clocks** (`tick`, the zone's `ztick`, `_zone_step`, and
  `per_step` stretching chances) come from the quarter rate (S5). If the
  owner's answer to decision 3 retires it (E11), every zone runs every
  tick and one clock is left.
- **T7. Small things the port does anyway** (E2 to E6): the body's kind
  (`npc_role`) worked out at spawn, not in the loop; ground items expire
  from a queue sorted by time, not a scan of all ground each second; the
  grid kept up to date as bodies move, not rebuilt per zone per tick; the
  profile timers compiled out of a normal build; no copy of the body list
  each tick.

Not changed: a body decides and acts in the same turn, so later bodies see
earlier ones' moves this tick. Deciding on the tick's start for everyone
and acting after would be fairer still and would let one zone use several
cores, but it changes how every fight plays; not worth it at 50 players.

### 7.5 Rule changes already decided: after the port, in C++ only

Decided by the owner on 2026-12-03 (`docs/DECISIONS.md`) and **not built
in GDScript**, so they are written once:

- FACTIONS 12 (kills decide the sides, ranks, no fighting in cities, the
  Unsworn, pardons);
- CLASSES C0d (the wanderer goes; old saves become warriors: with E8's
  migration) and the mercenary, monk, necromancer and bard;
- the Gladiator's paralysis, disarm and weapon drop;
- chests; level-10 protection against players (SERVER 6.7).

Each comes after the system it touches is ported (FACTIONS 12 after E7,
the classes after E4 and E6), and before the flip only if the GDScript
side is no longer the reference for that system. The simplest rule:
**rule changes wait for E9.** Decision 5.

### 7.6 AI changes during and after the port

The AI is `sim/ai/*` and `content/profiles.json`; its C++ twin is `engine/` (`decide`, `act`, `reflex`, `tasks`, `senses`, `steer`, `think`).

- **Before E9 an AI change is made twice and re-proven.** The GDScript is the reference, the C++ must equal it. A change to a rule (a new input, option, action, a different step of the reasoner) is: (1) the GDScript, (2) the C++ twin, (3) the affected recordings re-made (`tools/record_e*.sh`; the replays compare every choice and dice draw) and the shadows run (`tools/native_test.sh`: replays, zone shadow, percept shadow). A change that only turns a number in a content table (a weight in `profiles.json`, a constant in `content/`) needs no code in either language, both read the table; it still changes what the bodies choose, so the recordings are re-made. Smarter AI work that is not urgent should wait for E9 or be done as table changes.
- **After E9 it is made once.** The rule is C++ only (section 7.5's rule: rule changes wait for E9). The proof is the unit tests of the rule plus `same_engine` and the dump on the bench world; because the change alters what bodies do, the baselines are re-taken, with the owner's yes when it changes the world's behaviour (7.4). No shadow, no second copy.
- **What a feature must respect so E10 (and anything after it) stays possible.** A zone's step reads and writes only its own zone: no reads of another zone's rows, no global or static state; what crosses zones is a thing for the world's queue, applied in a fixed zone order. Everything it needs about others is read from the tick's percept (`senses`), which only reads the rows; what it decides is an intent applied through the world's calls (`try_move`, `try_attack`...), never a write into another body. Dice come from the zone's own stream in the order the rows are walked (SV3: a zone has its own dice); no wall clock, no thread-dependent order, no iteration over an unordered container where the order shows. Per-body state lives in the body's rows (plain data, no strings in the hot row). Parallel decisions inside a zone (every body decides from the same read-only percept, intents applied in id order, a dice stream per body) are not part of E10; they would change the rules (bodies would see each other's moves one tick late) and need the owner's yes, but a feature written in this shape costs nothing to move there.

## 8. What happens to SERVER.md's order

```
 now ─┬─ Engine:  G1-G3 ─ E0 ─ E1 ─ E2 ─ E3 ──────────┬─ E4 ─ E5 ─ E6 ─ E7 ─ E8 ─ E9 flip ─ E10 ─ E11
      │                                               │                             │
      └─ Server:  SV1 seam ─ SV2 many players ─ SV3 ──┘   SV4 accounts ─ SV5 network ─ SV6 ─ SV7 ─ SV8
                  (GDScript engine)                         (unchanged by the engine swap)
                                                                                    │
                                                         rules round (7.5) in C++ ──┘ after E9
```

- **Phase A (the split): done.** SPLIT D1 and D2 are still open in
  `docs/SPLIT.md` and are small.
- **TWEAKS R1 to R5** (`docs/TWEAKS.md`, owner 2026-12-03): small rule
  changes built in GDScript **before E4**, so the port copies them. G3's
  recordings are made again after they land.
- **S8: dropped.** Every item in it is GDScript code the port replaces.
- **S9 is E3.** Same functions, same proofs, now the first step of the
  port instead of the last word.
- **S10 is decided: yes.** It is E0 to E10 of this plan.
- **SV1 to SV3 stay in GDScript and come first.** They change the shape
  the port copies; doing them after would mean porting a one-player,
  one-zone-at-a-time engine and then changing it in C++. SV3 also gives
  the new reference world the port is proven against.
- **SV4 to SV8 go ahead on the GDScript engine** through GameLink and do
  not notice the swap. A server with a handful of players can run on the
  GDScript engine before E9; 50 need the C++ one.

## 9. Lines of work (sessions)

| Line | Owns | Steps |
|---|---|---|
| **Engine** | `engine/`, `native/`, `content/`, `tools/same_engine.*`, `tools/bench_players.*`, the G steps' files | G1 to G3, E0 to E11 |
| **Server** | `sim/link/` (new), the view's reads, accounts, network, `server/`, `tools/server_*` | SV1 to SV8 |

`sim/world.gd` is shared: SV2 and SV3 rewrite parts of it, and E4 on reads
it as the reference. While SV2 and SV3 run, the Engine line works only on
G, E0 to E3. From E4 on, the GDScript rules are frozen except for SV fixes
the two lines agree on; a change there is a change to the port's
reference and must be re-recorded.

**Added 2026-12-03 (owner):** a third line, **Client**, builds the client
icon, install and updater (`docs/CLIENT.md` CL0 to CL7). After TWEAKS R7 the
Engine line fixes `tools/gear_art.py items`, then starts the E2 pieces that do
not depend on the zone shape; E4 follows SV3.

**Started 2026-12-03:** two Sonnet sessions, each in its own worktree from
`server-round`: Engine (`engine-line`: G1 to G3, E0, E1, E3, then a
written E2 design for review) and Server (`server-line`: SV1). One commit
per step, the full suite and the robot after each. The coordinator merges
green branches and reviews the risky steps (E2, E6, E9, SV3, SV8); at E2
the Engine line runs on Opus or comes back for a design review first. G2
is merged before SV2 starts.

**After E11:** `docs/POLISH.md` (owner, 2026-12-03); its section 6 fixes
may be taken by an idle line before that.

## 10. Sizes, honestly

| Step | Size | Risk |
|---|---|---|
| G1 to G3 | days | low |
| E0 toolchain | days | low; the downloads need naming first |
| E1 content as data | a week | low |
| E2 core state | a week | medium: 148 fields to sort |
| E3 space (was S9) | a week | low: pure functions |
| E4 bodies and blows | two weeks | medium |
| E5 creatures | one to two weeks | medium |
| E6 adventurers | three to four weeks | high: the most code and the most strings |
| E7 the world around them | three to four weeks | medium |
| E8 saving | a week | medium: saves live for months |
| E9 the flip | two weeks | high: everything at once |
| E10 several cores | one to two weeks | medium: needs SV3 |
| **Total for the Engine line** | **about four to five months** of one line's steady work | |

SV1 to SV3 (weeks) run beside E0 to E3, so the engine line is not waiting.

## 11. Open decisions for the owner

1. **A core with no Godot in it** (`engine/` builds alone, a thin binding
   in `native/`)? Recommended: yes. It costs a binding layer and buys
   tests without Godot and a possible standalone server.
   **Answered 2026-12-03: yes, no Godot in `engine/`.** Data crosses the
   binding once a tick as a snapshot, not field by field.
2. **Content to JSON, `data.gd` retired as the source** (E1)? Recommended:
   yes; both engines must read one source.
   **Answered 2026-12-03: the owner left it to the faster and simpler
   choice, so JSON is the one source.** Speed is the same either way (the
   tables load once at start; numbered at load, E2), and one source needs
   no tool to keep two copies in step. The comments in `data.gd` move into
   a `"_note"` field or `content/README.md`.
3. **Drop the outline and the quarter rate once the engine is fast**
   (7.3)? Recommended: yes if E11 confirms it; one rule set everywhere.
   **Answered 2026-12-03: if running a map costs about the same as not
   running it, every map runs normally.** E11 measures the whole world on
   full rules at full rate, sleeping zones included; if it stays inside
   the target (50 players under 5 ms a tick on one core), the outline, the
   quarter rate and sleeping zones are all retired and every map runs
   normally. Whatever does not fit keeps the cheaper way, and E11 says
   which.
4. **The server: headless Godot with the extension** (recommended, it is
   SERVER SV6), **or a standalone program** (smaller and faster to start,
   but the network, TLS and logs must be written again)?
   **Answered 2026-12-03: headless Godot.** Built so it stays fast: not
   Godot's high-level multiplayer (RPCs of Godot values), but a plain
   `WebSocketPeer` per client carrying binary packets that the engine
   encodes in C++ (`native/`), only what changed and only the player's
   zone. Godot runs the loop and the sockets; no per-player work in
   GDScript. A standalone server stays possible because the core has no
   Godot in it.
5. **Rule changes (7.5) wait for the flip** and are written only in C++?
   Recommended: yes; doing them in GDScript first means doing them twice.
   **Answered 2026-12-03: yes, they wait for E9 and are written in C++
   only.** The game's rules stay as they are during the port.
6. **A bit-for-bit port proven tick by tick** (recommended, section 4.1),
   or a port with new dice proven only by statistics (cheaper, much
   weaker)?
   **Answered 2026-12-03: bit-for-bit,** proven tick by tick against the
   GDScript engine (section 4).
7. **The map generators** stay GDScript build tools (the maps ship as
   files and play never calls them), or are ported too? Recommended: stay.
   **Answered 2026-12-03: they stay GDScript build tools.**

All seven are answered (2026-12-03). The Engine line can start with G1.

## Where it stands (Engine line)

- **E4 is done** (E4a combat formulas, E4b damage, effects, kills, the ground, respawn and `use_item`, E4c spells and techniques). Last big recording of E4 (on f761bbeb, before E5): 37,246 lines, 29,664,235 bytes, SHA-256 `ef039eb584c3cf1c0f02f12769fd1e2d9618287bf7395fbd7b82e04a9aef0894`, 4,363 casts, 0 differ; the details are in the slices below. The SHA changes with each new line kind and after rule changes (FACTIONS 12.8): the current one is the last in this list.
- **E6a, memory and the decision core** (`engine/include/engine/decide.h`, `engine/src/decide.cpp`, namespace `engine::decide`): `Reasoner.decide`: the grudges fade (x9/10, dropped under 50), then the profile's options (from `content/profiles.json`, with a new `activities` map: action file to activity, checked by a test against the actions' `ACTIVITY`) sorted by rank, scored highest rank first (teamless bodies skip the options gated on `follower` / `in_team`; the pure inputs asked once a decision; the curves switch, not, below, above, rising, falling, bell; the running option x1.2 with the tie going to it), and the winner applied (speak, target, activity, its extra, why); and `Memory`: `note` (8 people, -100..100, the entry nearest zero makes room) and `level_cap`. What the inputs answer is recorded context until E6b: each comes back as a reaction `ask:input,bits@before@after` (the float's IEEE bits), the chosen target as `target:input,id`; `check_leave`, `member_notes`, `say:situation` and `then:name` are reactions too, and the team id after `check_leave` and when scoring (`g1`, `g2`) are context. Lines: `decide|dice before|tick|profile|creature before|context|dice after|creature after|reactions`, `memory|id|kind|other|amount|people before|people after`, `cap|died_at or -|zone|tick|result`. Small recording `tests/data/e6_small.rec`: 13,243 lines, 4.4 MB (6,600 decisions of 30 adventurers, 31,000 asks, teams, 6,643 memory lines): 0 differ. Big run (every 4th adventurer), `adventurers.rec`: 7966 lines, 4494988 bytes, SHA-256 `0509de52e6c8e032285f1bd5b97c1ffba46bbc7d66ff2cbcdfe62600baf9c7d9`: 0 differ: 1,654 roam, 891 keep_fighting, 354 team_stay, 136 hunt, 135 loot, 47 defend, 16 assist, 2 invite and others). Not yet seen in either recording: flee, event, town (they come with E6b's inputs, when the scenes can set them up).
- **E6b, senses and inputs** (`engine/src/decide.cpp`, `eval()` and `who()`; `sim/recorder.gd` `decide_body`, `decide_percept`): the pure inputs of `sim/ai/inputs.gd` are computed in C++ from recorded context instead of coming back as answers: foes_on_me, hp_share, red_potions, flee_at, in_team, follower, holding, guarding, leader_elsewhere, beyond_leash, off_leader, is_front, team_rest_due, town_allowed, sociable, may_invite, ally_foe, party_or_loyal (it draws dice), fighting, caster, mana_short, meditating, resting, brave (the courage rule), beyond_roam, pile, prey, errand_under_way, gold_to_bank, and the targets who_first_foe / who_ally_foe / who_prey / who_brave. The context a decision starts with now holds the body's facts (hp, mana, potions, the bold/loyal/greedy/sociable floats as IEEE bits, level, side, errand, position, home, gold, meditating, asked_at, short_since) and a `percept` (foes on it, the ally-foe and prey ids, the pile, the counts of allies and hostiles, the enemies as `[id, level, hp, max_hp, enemies(e, c)]`, the team's leader, hold, intent, guard flag, leader position and role, the banker flag). The `ask` hook computes the input in C++, resets the dice to the recorded state, takes the recorded answer and fails the replay when the bits or the dice differ; targets are cross-checked the same way. Still recorded answers (the world's own questions, until E7/E9): target_valid, event_here, needs_town, invite_candidate, focus_valid, who_focus. Host rules: the Server line's two Host-adventurer lines (`_can_harm`, the greed gate of `brave_enough` skipped for Host members) are in the recorded `brave` context; the C++ target code needs the same two lines when it covers characters (E7). Small recording `tests/data/e6_small.rec` now has a second scene (`_decisions_extra`: a town with a merchant, an event on, a pressed group with wolves on it, out of potions) so that flee (180), event (120) and town (240) decisions appear beside fight, rest, follow, roam: 8,083 lines, 6.5 MB, 4,020 decisions: 0 differ. Big run `adventurers.rec`: 7,966 lines, 7,445,497 bytes (percept context), SHA-256 `0d72050ee14654ef52b15bd3b2e5e09636c289c016eef944bb7af5aa624eb8a2`: 0 differ (the bench does not reach flee, event or town: only the small recording has them). Suites green (test_all, same_world 44,532 checkpoints).
- **E6e2, the player's side of the teams** (`engine/src/team.cpp`, the same `team::run`; `sim/ai/group.gd` wrappers `form`, `join`, `say`, `ask`, `leader_died`, `set_team_hold`, `leave_team`, `team_rows`, `accept_invite` over an underscore body each): `form` (the new team of two: id from `_next_group`, anchor, zone, formed, the "joins you" talk to the players of it), `join` (full, taken, or not allowed to team with the leader: refused; else appended and told), `say` (only the reaction `emit_say` to each player of the team or to the room; the line itself is picked by Godot's `hash`, which stays the world's), `ask` (the score from `willing` as a reaction `answer`, then `say` no, `join` or `form`, `say` yes: calls of the rules above), `leader_died` (the guard: where the leader fell, the safe ground clamped into the zone's safe rectangle with `free_near` as the world's answer, `GUARD_TICKS` in the checked constants), `set_team_hold` (the `hold_at` of each member in the zone, the first teammate's line), `leave_team` (calls `leave`, the talk), `team_rows` (the window's rows, leader first, missing bodies skipped) and `accept_invite` (lapsed, too late, join or form, the line). Lines `group|rule|...` as in E6e, teams as the text `id:leader:members:intent:focus:ax,ay:zone:hold:formed`. Small recording: `_teams_player` scene in `tests/data/e6_small.rec` (now 11,284 lines, 9.5 MB): asks 19 (6 yes: forming and joining until a team is full, then refused), 17 joins (15 yes), 22 forms, 10 invitations (3 taken up), holds 7, rows 7, leader's death 2 (with and without safe ground), leaving 2: 0 differ. Bench `groups.rec` 16,775 lines, 12,089,617 bytes, SHA-256 `f9c25fc8555884d7062af449a8da00b771661bd42e53fa41bc8bf04efabbc7be` (the bench has one such rule only; its adventurers do not talk to a player): 0 differ. The `form`, `join`, `say` and `willing` reactions of E6f's `invite` and of E6e's decide line can now take these rules in E6g; not in this step: the `damage` reactions (betrayal, memory notes) and the kill's `remember_kill`, which wait for E7's damage and kill (they touch the world's entities).
- **Scale research and this plan (`docs/SCALE_RESEARCH.md` items 4 to 6 and 8; Engine line, 2026-12-04)**: **item 8, the data-oriented layout** is E2's hot/warm/cold rows, built in E7 (the zone's arrays) and live from E9; nothing new, but E7 must keep a body's hot row free of strings and heap pieces so a thread can read a zone. **Item 5, the AI levels of detail** (full reasoner near players, a slower one in neighbouring zones, scheduled outcomes far away): the outline is already one level and the tiers of E7 are the others; a cap per level and the slower reasoner are new rules and go in **E9 or after** (they change what a body does, so `same_world` differs and the owner must say yes first); the ported tiers themselves change nothing. **Item 6, the staggered reasoner** (decide every N ticks, phase `id % N`): it changes the rules (decisions come later, dice are drawn at other ticks), so every `same_world` and recording differs from the first tick: **owner's yes needed**, and it can only be tried after E9, on the C++ engine, with its own baseline (a flag, off by default, so the proof of E9 stays against the unstaggered rules). Reflexes and movement every tick would stay. **Item 7, the grid-event wake-ups** (sleepers woken by the grid's events): E5e's sleep and wake rules are already ported; the shared per-cell grid is **E7** (it is the Space's occupancy), and waking from its events instead of from a scan is a change of rule order: **E9 or after, owner's yes**. **E10** is where the zones' threads and the per-zone grid pay for themselves.
- **The committed recordings are gzipped (2026-12-04)**: `tests/data/*.rec.gz` (about 1.7 MB for the five, was 41 MB); `engine/build/replay` reads plain or `.gz` (through `gzip -dc`), and `tools/record_small.gd` writes `.gz` when `RECORD_OUT` ends in it. Earlier entries below name the files without `.gz`.
- **E7a, first commit: the row layout is fixed** (`engine/include/engine/rows.h`, `ROWS_VERSION` 1): the hot row `Hot` (352 bytes: 32 int64 amounts, delays, timers and ids of other bodies, then 18 int32 ids, interned names and tiles, then `kind`, `live` and 15 flags) with `static_assert`s on its size and where each field sits, and `view(zone)` returning `{version, rows, count}` (tombstones included, `live` false). The occupancy array and the grid cells join the view with the zone step, under the same version rule. The loader and the dump are unchanged (same fields, moved only).
- **E7a, second commit: the body upkeep of the zone's step** (`engine/include/engine/upkeep.h`, `engine/src/upkeep.cpp`, namespace `engine::upkeep`; `World._upkeep` over `_upkeep_rules` writes the line): the stamina over the ticks since the zone last ran (`REGEN_INTERVAL / 4`, double when fed), the health and mana step, survival out of a fight (its gain and the practice that trains the skill: `try_raise`, `practice_needed`, `skill_cap`), meditation each second (gain, training, standing up when the mana is full) and an effect's regeneration. Pure arithmetic, no dice; the effects' bite, the respawn and the body's turn are the other rules of the loop. Line `upkeep|tick|last|body before|body after` (+ `upkeep|k|{...}`, the constants it reads, checked by C++; the floats as bits); not recorded: the `tell` and the `meditate` event the end of a meditation emits (events are compared at E7h). Small recording `tests/data/e7a_small.rec.gz` (scene `_upkeep`, `RECORD_SET=upkeep`: 44 hurt, tired, drained bodies over 160 ticks: 7,200 lines, 612 changes, 7 survival and 8 meditation points gained, 27 meditations ended): 0 differ. Bench: 1 body in 32 (the `blows` family): 0 differ, same world; bench blows now 31.8 MB (all four 126 MB, bench plus replay 21 s).
- **E7a, third commit: the zone's clock and who runs** (`engine/include/engine/zoneclock.h`, `engine/src/zoneclock.cpp`, namespace `engine::zoneclock`; lines written from `World._step_zone`'s prologue and `World._zone_order`): the zone's own step count (`steps`, `ztick`), when it last ran (`last`), the seconds and stamina/regen boundaries crossed since (`seconds`, `sta_n`, `regen_n`), its step length (`FAR_EVERY` for tier 1, else 1) and how often its bodies decide (`decision_steps`: `DECISION_TICKS` with a player in the zone, else twice that over the step, at least 1); and the tiers: `_work_tiers` (the key that says "nothing changed", the breadth-first distance from the player zones over the map's exits, tier 0 within `NEAR_EXITS`, 1 beyond when far zones are on, 2 from `OUTLINE_EXITS` when outline is on and the zone is not held by an event, the `as_of`, `far_since` and the into/out-of-outline moves it asks the world for) and `_zone_order` (the player zones, the zones their exits lead to, then the fixed far order: tier 2 skipped, tier 1 on every `FAR_EVERY`th tick by its place in the list). Pure integer arithmetic, no dice. The outline's own work (`Outline.enter`, `catch_up`, `leave`) is what the C++ returns as a change list to the world; it is not ported here (E7e/E8). Lines `zclock|tick|{inputs}|{outputs}` and `zorder|tick|{inputs}|{outputs}` (+ `zclock|k|{...}`, the constants, checked by C++); inputs are the zone list in the dictionary's order with each zone's tier, `as_of` and exits, the player zones, the flags and the key the world kept (`|` written `~`). **Recorded world answer still to port:** the zones an event holds (`Events.zones_of`: E7e). Small recording `tests/data/e7a_zones.rec.gz` (scene `_zones`, `RECORD_SET=zones`: a chain of nine zones, the player moving along it, a zone added, far and outline turned off and on: 5,076 zone steps, 1,400 orders, 10 tier recomputations covering all three tiers, 12 entries into outline, 12 out of it, 10 first `as_of`, 18 `far_since`): 0 differ. Bench: a zone step every 16th tick and an order every 64th (the `blows` family; an order line carries the whole zone graph, 140 KB): 750 zone steps and 37 orders, 0 differ, same world; bench blows now 37.1 MB (all four 131 MB, bench plus replay 24 s).
- **E7 scope note (Engine line, 2026-12-04; for the coordinator, nothing built).** From E7 the C++ side owns the world, so the proof changes: until now each rule was replayed from a line with the world's answers recorded; from E7a the engine holds its own copy of the world (loaded from a save, as E2 reads it) and ticks it beside GDScript, and what a commit proves is dump equality, not recorded answers. The recorded answers still listed below (the senses, the team, the towns, the exits, the events) disappear one by one as their owner lands, and none stays recorded at E9. Commits in order, each with the suite, `same_world` and `native_test` green and its own check:
  - **E7a, the zone and its step** (`engine/include/engine/rows.h`, `zone.h`, `zone.cpp`): the hot, warm and cold rows of E2's design as structs, the append-only row vector with tombstones, the id table, the occupancy array, the grid filed from the rows, the zone's own dice, and `Zone::step` in the order of `World.step` (clear, clock, who is awake, creatures, adventurers, effects, respawns, the dead list) with every body's turn still the E5/E6 code over the real row. Check: load a save of the bench world, step both engines 300 ticks with the world's calls into rules not yet ported (towns, quests...) answered from the GDScript side's recorded answers, dump every 100 ticks; the first dump equality over moving bodies. **The row layout is fixed here** (below).
    - **Progress and slice plan of E7a** (2026-12-04). Done as commits: rows.h (the layout), the body upkeep, the zone clock and who runs (tiers, order). **Slice 4 (the dead list, respawning and sleeping creatures) is folded into the next one**, not built alone: its rules were ported at E4b (`rest_dead`, `respawn_due`, `respawn`) and E5e (`_may_sleep`, `_dormant`, `_idle`, the sleep/idle/think choice) and are proven by recorded lines (`due`, `respawn`, `idle`); what it still lacked is only the glue over a real `engine::Zone` (dead and asleep lists, `dead_next`, the rows' alive and respawn tick), and that glue can only be proven by dump equality once whole bodies run on the rows, which a fourth line replay cannot show. So the next slice is **creatures and adventurers' turns over the real rows with the glue**, proven by the **first zone shadow** (`tools/zone_shadow.gd`, small, creature-only scene: GDScript saves, C++ loads the save into `engine::Zone`, both step N ticks, the dump is compared); committed in steps, the first being the glue plus creatures with no senses, then senses, then adventurers: whatever passes is committed before the next piece is tried.
    - **E7a, the first zone shadow: the glue and creatures with no senses** (`engine/include/engine/zone_step.h`, `engine/src/zone_step.cpp`, `engine/apps/zone_shadow.cpp`, `tools/zone_shadow.gd`; `Zone` gains `tier` and `dead_next`). `zone_step::step(Zone&, Runtime&, Env&, World&)` is `World._step_zone` for a zone no character is near and where nobody dies: the zone clock (`zoneclock::step` writing `steps` and `last`), the upkeep of every body (`upkeep::run` on the row), the asleep set, and the creature dispatch of E5e (`idle::dispatch`, now with a `mover` callback so the wander step is the engine's own) with `try_move` done on the rows and the occupancy array (walls, bodies, ways out, towns, `move_at` by `_after`, `moved_tick`, the heading). **No recorded answers**: the map's flags (`GameMap.native_flags`) come from the spec file, the rest from the save. What it cannot do yet it names and stops on (`unsupported`: the dead and their respawn, effects, creatures that think, characters). The proof is the new one: GDScript builds the scene, saves at tick WARM and runs TICKS more; C++ loads the save, runs the same ticks (the ones the zone ran: every tick near, every `FAR_EVERY`th far) and its dump of the zone (zone line and bodies) must equal GDScript's byte for byte. Scenes: 30 creatures in a 36x28 field with trees and a pond, a third of them hurt (awake, mending), `SLEEP=1` (they fall asleep and stay), `SLEEP=0` (all wander), and each of those with the zone two exits from the player (tier 1: 100 steps in 400 ticks): 0 differ in all four; every body changes over the run. In `tools/native_test.sh`. Next: the dead and their respawn (the glue the fold was for), then creatures that think, over senses.
    - **E7a, the dead and their respawn on the rows** (`zone_step::kill_creature`, the dead-list and respawn part of `zone_step::step`; the shadow gains KILLS, RANDOM and the piles). `kill_creature` is `World._kill` for a creature struck dead by nothing a character did (killer = itself: the kill rules of E4b over the row, the gold and drops on the zone's own dice, the pile and its owner on the creature's tile, `rest_dead`); the step now sweeps the ground each second, works `_respawn_due` over the dead list and respawns a creature as `_tick_respawn_rules` does: a random spot of `World._spawn_tiles_of` (the largest 4-connected open area from the map's flags, a way out's six tiles away, never within six of a player; a free draw within twelve tries, the spot becomes its home) for the hostile creatures that take one (`spawns_anywhere`), else the nearest free tile to its home. Not on the rows yet, because they do not matter to the dump: `first_blow_tick`, `hurt_player`, the gaze and the rain (a creature's ability state). The shadow strikes a creature dead every KILLS ticks (between the ticks: GDScript `w._kill(e, e)`, C++ `kill_creature` at the same tick) and compares the zone line, every body and every pile on the ground (the load dump's `pile` lines). 0 differ in: near, sleeping creatures (a third of them awake); far (tier 1) 1,500 ticks with 136 strikes; random spots off; and 7,000 ticks with 175 strikes (the ground sweep of expired piles at 6,000 ticks). Still stopping with a named reason: effects, creatures that think, characters. Next: creatures that think over senses.
    - **E7a, creatures that think, (a): target choice, chase and wander over the rows** (`zone_step::think`, in `engine/src/zone_step.cpp`; the shadow's new scene `SCENE=soldiers`). A creature the dispatch sends to think (`idle::dispatch` says "think") now runs `World._choose_target` and the beast turn on the rows: `targeting::choose_target` with its context built from the rows (exists, valid, distance, and who is near from the senses grid: characters and soldiers in the creature's aggro range, in id order, those that came back to life this tick left out as `Senses.near(..., arrivals=false)` does; `World._valid_target` and `hostile_to` over `group_of`: a soldier fights the other side's group, a creature only characters, nobody a hidden body or one on safe ground unless a soldier of the map's own side), then `creature::turn` driven by the rows: it gained `steer_fn` and `move_fn` callbacks (as `idle::Context` has its `mover`), and `steer::Context` gained `clear_fn`, `move_fn` and `route_fn` (`Steer._clear` over the flags and the occupancy array, `try_move`, `Space::find_path` with the occupied tiles and `avoid_safe`); the recorded path of both is unchanged (all earlier replays 0 differ). A walker's state (path, goal, waits, fails) lives in the zone runtime (`Runtime::walkers`, made from the saved record on first use; `blocked_ticks` is on the row) and the zone's search budget per step (`Steer.SEARCHES_PER_TICK`) is reset at each step. A soldier's step no longer stops the zone unless something sleeps in it (`_wake_round`: not built; it would wake the sleepers within two rings). The turn stops, naming it, where the world's own work is still missing: a creature's melee, its casts, its abilities (the (b) commit), a character target given up (tokens, (c)), a creature of another profile. **Proof:** the zone shadow's `row` lines now also hold the faction's name ("-" for none: a creature with no side has faction -1, which is how the faction-0 loader bug would show up; `tools/native_test.sh` also asserts it per scene), decisions, flank, blocked ticks, the threat table in its order and the steering state (waits, fails, goal, kept path). Scene `soldiers`: the watched zone plus two camps of guards (Concord and Host) `GAP` tiles apart; they pick each other as targets and walk at each other until the first blow (`GAP=7 TICKS=19`: 8 soldiers with targets; `GAP=6 SOLDIERS=10 TICKS=16 SEED=4`: 20), the thirty wandering creatures beside them; the earlier watched scenes now also run thinking creatures (a creature near a watched zone thinks: wander over `creature::turn`) and still give 0 differ. Next: (b) the melee, the damage and the kill with a creature as the killer.
    - **E7a, creatures that think, (b): the blow, the damage and the kill with a creature as killer** (`zone_step::try_attack` in `engine/src/zone_step.cpp`; `creature::Context::attack_fn`). A creature beside a target that is not a character now strikes: `World.try_attack` over the rows (the attack delay by `_after` without the step flag, the body on the tile it faces from the occupancy array, `_can_harm` and `peaceful` for two non-characters, `combat::roll_melee` with both bodies read from the rows, and a creature's `melee` and `evasion` skills, which the loader now makes from the template as `spawn_npc` does), then `_damage`: the target wakes, its threat on the striker grows by 100 a point of damage, its hit points fall, and at zero `kill_creature` runs with the striker as the killer (a soldier killing a soldier: the pile, the dead list and `rest_dead` as before, now inside the step: its sets and dice written to the zone and read back around the call). A blow at a character, a creature's casts and its abilities still stop the step by name. The checks of an attack's turn (`blocks`, shield, stab, paralyse, on-hit abilities) are zero for a creature with no effects, abilities or gear, which is all this scene reaches; each stops the step by name when it would not be (effects on either body). **Not on the rows:** `last_fight` of a creature (read only by characters: the gate, the calm of travel, mending), and the events (`hit`, `miss`, `block`, `death`: E7b's queue, with the weapon key). **Proof:** scene `soldiers` with `SOLDIER_HP` (the soldiers start hurt: the save keeps hp, not max_hp) so the fights end in deaths: 0 differ over 3,000 ticks with 10 a side and over 7,000 with kills, deaths, piles and respawns by the soldiers' homes (and creatures struck dead by the harness among them); two of these are in `tools/native_test.sh`. The first run found two slips of mine, both fixed here: a creature's blow reads its `melee` and `evasion` skills (the loader had none), and the heading the turn sets must reach the row before the blow. The shadow's `decisions` is compared as the count since the save (neither engine keeps it across a save). Next: (c) tokens, threat and effects on the rows, closing the unchecked-field list.
    - **E7a, creatures that think, (c): effects on the rows (the bite of a blow, its tick and its end)** (`apply_effect_row`, `tick_effects_row` and `damage_row` in `engine/src/zone_step.cpp`). A creature's on-hit abilities (`rend`, `burn`, venom: kind `on_hit`) now run after a blow that landed: `Dice.unit < chance` per ability in the template's order, then `effects::apply_effect` (the engine's own rules: the shrug, a boss's half share, the stacking of a bite's power up to its stacks, `_due` for the end) on the target's row, whose `effects`, `effect_power` and `effect_source` keep the order they were put on in (the Warm `SmallMap`s). The step ticks a creature's effects before its upkeep as `World._tick_effects` does: a bite each second (`_damage` from its source, the threat on it, the kill when it falls) and the effect's end; a body that a bite kills goes on through its upkeep and dispatch that tick as the world's loop does (its hit points come back to 1: the quirk is the world's and is kept). `damage_row` is now the one `_damage` for blows and bites. Built effects: bleeding, burning and poison (damage over time; they change nothing a body may do); any other effect (a slow, a ward, a veil, paralysis, a blind) still stops the step by name, as do the creature's other abilities (the turn stops: `the ability X`). A creature's `turn` over the rows now lets on-hit abilities through. **Proof:** the shadow's `row` lines hold `fx name:until:power:source` in order; scenes of Concord and Ember soldiers (`CAMP_A`, `CAMP_B`: `concord_soldier` with rend, `ember_soldier` with burn, `ember_raider`) fighting to the death over 3,000 and 4,000 ticks, with kills and respawns: 0 differ (two in `tools/native_test.sh`). **Tokens** are a character's (`take_token` is true for any other target), so they come with the character target, (d). Next: (d) a character target: the player takes the blows.
    - **E7a, creatures that think, (d): a character target (the player takes the blows)** (`try_attack`'s character branch, `CharState` and `char_state` in `engine/src/zone_step.cpp`; `upkeep::try_raise`). A creature beside a character now strikes it: `can_harm` and `peaceful`, `combat::roll_melee` with the character's body (`combat::Body` read from the save's record into `Runtime::chars`, one per character row, with an `upkeep::Body` for its practice and `last_fight`), the character's evasion and defense practised through `upkeep::try_raise` (the skills on the Warm skills table), `block_chance`, `last_fight` of the character set by the blow, `hurt_player` of the striker (kept in `Runtime::hurt_player`, cleared when the creature respawns as `World.respawn` does: found by the first long run), the damage through `damage_row`. The attack **tokens** of the senses are now built: `take_token` on a character target, released when the target changes, written back into `CharState::tokens` (held by id, kind and until). The step's player branch runs the character's upkeep (`upkeep::run` over `CharState::ub`) and stops only if it is meditating. **Stops by name, still:** the death of a character (the player's death and the ghost: E7b), an effect on a character (a bite or a spell that lands on it: E7b with the character's effects), a hidden or meditating target, casts, the abilities that are not on-hit, and any effect not built. The scene keeps to creatures without such abilities (wolf, rat, skeleton, beetle). **Proof:** scene `SCENE=hunted` (the watched zone with the player at `PX,PY` with `PLAYER_HP` points; its `row` line holds the character's skills, practice, `last_fight` and tokens, and `hurt` for the creatures): 0 differ over 400 and 3,000 ticks with kills, respawns and the player's skills rising (evasion 40, defense 10 after 400 ticks); three variants are in `tools/native_test.sh`. A run with the player dying (SEED=9, 3,000 ticks, a hard spot) stops at the death by name, as it should. The shadow's `hurt_player` is now compared (it was in the unchecked list); `tokens` too.
    - **E7a, e0: the warm block, versioned (`WARM_VERSION` = 1)** (`engine/include/engine/world.h`: `Warm`, `Name`, `World::names`; the loader in `engine/src/world.cpp`). The Server line reads this layout. **Names are numbers**: a skill, attribute, effect, slot, item, ability, readied-blow kind, class or race is a `Name` (`int32_t`) in the table `World::names.<kind>`, numbered in the order of its content file (`skill_labels.json`, `attributes.json`, `effects.json`, `slots.json`, `items.json`, the abilities of `npcs.json` in first-seen order, the `next_blow` kinds of `spells.json`, `classes.json`, `races.json`), the same numbers for both engines and the Server line; sides use `World::sides` (numbered as met). **The block**, per body, in the order of the zone's hot rows (`z.warm[i]` beside `z.hot[i]`): `skills`, `attrs`, `effects` (value: the tick it ends), `effect_power`, `effect_source` (a body id), `ability_ready` (the tick it is ready): `SmallMap<Name, int64_t>`; `equipment`: `SmallMap<Name, Name>` (slot to item); `threat`: `SmallMap<int64_t, int64_t>` (body id to threat); `reputation`: `SmallMap<Name, int64_t>` (side to -100..100); `next_blow` (`what` a blow kind or -1, `left`, `until` an absolute tick, `ticks`); `gate_at` (absolute tick, 0: none); `class_id`, `race_id` (-1: none); `xp_reward`, `gold_min`, `gold_max`. A `SmallMap` keeps its pairs in insertion order, eight inline and the rest on the heap, with `size`, `at(i)` and `find`. `static_assert(sizeof(Warm) == 1448)` makes a change that forgets to bump `WARM_VERSION` fail to compile. **Not in the block, and where it is:** the inventory and the display name (cold, `z.cold[i]`: they are strings), a player's private part (the cold record, `saved`), a character's practice and tokens (the zone runtime until E7b), and a creature's `gaze` and `rain`. **Changed under it:** the zone step, the loader and the shadow's rows read names through `World::names`; nothing the proofs print changed. **Proof:** `tools/native_test.sh` now compares, for every body of the bench world (3,700), one `warm` line by name (class, race, gate, blow, reputation, skills, attributes, equipment, effects with power and source, abilities ready) of the C++ loader against GDScript's own fields (`tools/save_dump.gd` gives three adventurers a reputation, a gate and a readied blow so that those fields are not empty): 0 differ; every zone shadow still gives 0 differ. Next: e1a, `look` and `foes_on` over the rows.
    - **E7a, e1a: what an adventurer sees, over the rows** (`engine/include/engine/senses.h`, `engine/src/senses.cpp`, namespace `engine::senses`). `Senses.look` and `Senses.foes_on` run over a zone's rows and its senses grid: `look(area, row)` answers the foes (nearest first: creatures targeting it within 8, characters with threat on it within 8), an ally's foe, the nearest fitting prey (level, home range, safe ground, claims, nothing a teammate is already going for, nothing as strong as what killed it here lately: `Memory.level_cap`, read from the saved `mind.state.died_at`), the enemies it could fight within 10, the counts of allies and hostiles, and the tile to loot (`pile_for`: the nearest pile within 5 tiles, a death bag within 8 only for the greedy, never a pile that is still someone else's kill or a teammate's near its owner). The rules it reads are now in C++ over rows, the same as `World`'s: `can_harm` (both characters: not on the Isle, not a ghost, a player under level 10 is safe, safe mode, teammates, the Host's adventurers strike any character, the Unsworn anyone; two non-characters: soldiers of opposite sides; a character and a non-character: the claim of a creature, a soldier's side, a beast's hostility), `peaceful` (safe ground, the map's side), `_claimed_by_other` and `enemies`. (The creature step's own copy of these rules in `try_attack` still stands; E7b folds it into this one.) **Proof, the percept shadow** (`tools/percept_dump.gd`, `engine/apps/percept_shadow.cpp`, `tools/native_test.sh`): the bench world runs 600 ticks in GDScript, is saved with each zone's facts (size, flags, the map's side, whether it is a beginners' land); GDScript writes what `Senses.look` and `foes_on` see for each of its 600 adventurers, the C++ side loads the save and computes the same over its rows; the lines must be equal: 0 differ (96 zones, 29 with foes, 377 with prey, 58 with hostiles). Longer runs (1,800 ticks, seed 3) found one slip, now fixed: the died-at memory is under `mind.state`, not `mind`. Not yet built: the other results of the adventurer's tick (reflexes' `needy`, `entity`, `ghost_mate`, the team's `ward`), which come with e1b.
    - **E7a, e1b, first piece: the adventurer's phases can be driven by the world** (`calls::Log::world`, `reflex::Context::world`, `decide::Context::world`). The three funnels through which a phase asks the world something (the acts and the task list through `calls::Log::call`, the reflexes through their own `call`, the decision through `nested`) take an optional function that answers the call itself, drawing the dice as the world does, in place of the recording's next answer; the reaction is noted as before. With the function unset nothing changes (all replays 0 differ, `tools/native_test.sh` exit 0). Next in e1b: the chain of four bodies built from a row (the reflex, decide, act and task bodies from the hot row, the warm block, the saved record and the inventory), the decision's context from `senses::look`, and the answers of the world for the wilderness (a step, a blow, a pickup, a potion) in the zone step; whatever needs the towns, the bank, quests or events stops the step by name. The proof is a scene of adventurers among creatures in the zone shadow, as for the creatures.
    - **What the shadow's dump does and does not check** (the coordinator asked that nothing stay unchecked by E7h). The E2 dump holds position, hp, mana, alive, target, the four timers, wait, activity and the bag. The zone shadow now adds, per body: heading, home (a random respawn changes it), the dead's respawn tick, `claimed_by`, whether it rests, and where it came from and when it moved (`prev_pos` and `moved_tick`, compared only for bodies that moved during the run: neither engine keeps them across a save), and the dead list in order. **Not checked yet, each with the slice that closes it:** `first_blow_tick` (set by `_damage`: not on the rows; E7b bodies, with the weapon key; `hurt_player` is checked since (d)), `gaze` and `rain` (a creature's ability state, set by its casts: not on the rows; E7b with the spells' state), (the senses' attack tokens, a character's, are checked since (d); the threat table since (a)), `effects` and their power and source (damage over time: on the rows and in the shadow since (c); the others in E7b), `last_turn` and `dead_next` (turn bookkeeping derived at each step: recomputed from the save by both engines, compared by their effects on `move_at` and the respawn), `last_hit`, `last_fight` (the fight's memory: E7b), the zone's asleep list for bodies that are not dead (checked as `rest`), and the grid's cells (derived data: filed from the rows, checked by the senses' answers from E7b on). Each of these goes into the shadow's `row` line in the slice named, and E7h's whole-world shadow compares all of them.
    - **E7a, the senses grid over the rows and a watched zone** (`Runtime::grid`, `idle::Context::near_fn`; scene `watched`). The zone's `Grid` (E3) is filed from the rows by `Entity._regrid`'s planes (characters, soldiers, hostile creatures, the rest), kept as bodies move, die and come back, and `Senses.anyone_near` is its candidates over the rows (a live body in the rings round the creature; for a soldier the other soldiers too) in place of the recorded answers. A player standing still in the zone (whole, not meditating: nothing of its own happens in the step) makes the zone watched (not quiet, `decision_steps` 10): the creatures sleep, idle and wander by what the grid says. Scene `watched`: a 64x40 field, the player in a far corner, 0 differ over 600 ticks asleep-or-awake and 1,500 ticks with 115 strikes. A creature the grid says someone is near to **stops the step with its id** (it thinks: next); a soldier or character that moves also stops it (it wakes the sleepers round it, `Entity._wake_round`: built with the soldiers' scene). **A fix the work found:** the loader interned an empty `side` as faction 0, so every creature looked like a soldier to the rows; now `-1` as rows.h says (the dump never showed it).
    - **What the Server line needs of the warm block** (their answer for S5, 2026-12-04; nothing is needed before E7a ends). The update builder reads what `LocalLink._body(e, false)` sends. Hot covers the most of it. Not in Hot, in the order they gave: (1) equipment, slot to item id, up to about 8 interned ids per body (the looks); (2) effects (interned effect id and ticks left) and the cooldowns per ability key for characters; (3) identity strings as ids with one shared table the builder can resolve: display_name, class_id, race_id, gender, head, army, rank, color, tint, carrying, errand, booked; (4) threat (set of ids), reputation, next_blow, gate_at; (5) relations are computed per viewer, so `World.enemies`, `ignores` and `friend` are to be exported as functions over the rows (faction, side, group, aggro_range), not as fields. A player's own private part (skills, inventory, bank, quests) stays a cold record read with one call per player per tick. **Plan:** at the end of E7a the warm block gets a layout with its own version (`WARM_VERSION`, static_asserts like Hot), readable by index, with strings interned in one shared table; the relation functions are exported in a header the Server line includes. They write S5 against rows loaded from a save meanwhile.
  - **E7b, bodies, ground, senses and the team dictionary**: damage, kill, loot, ground piles and `use_item` wired over real rows (E4 pieces called by the world, not by lines), `Senses` (`look`, `near`, `foes_on`, `needy`, `target_valid`, `focus_valid`, `who_focus`, the percept) over the grid, and the teams as records in the world (`groups: id -> Team`, ids from `_next_group`): `team::run` takes the real team instead of the JSON snapshot, so `check_leave`, `member_notes`, `invite_candidate`, `form`, `join`, `say`, `willing`, the `damage` reactions (betrayal, memory notes) and `remember_kill` stop being reactions. What stays outward: the lines a player is told (`emit_say`, `emit_join`, `emit_leave`, `emit_you_leave`...) are events queued for the view/server in a fixed order; the line text is still picked by Godot's `hash` until the text tables move. Check: the E4 to E6g recordings replay with fewer reactions (the replay builds a small world from the line's snapshots), the decision shadow of E6g runs with these answers computed by C++, same 0 differ.
  - **E7c, towns, the bank and crafts**: town spots, queues (`book`, `unbook`, `walk_queue`, `walk_to`), the flow fields (E3), `adventurer_shop`, `bank.gd`, `crafts.gd` and the stillness rules (`act_breaks_stillness` and the rest), `needs_town`, the banker flag. Check: the town scenes of `e6g_small` and the bench from tick 60,000 shadowed with the town calls in C++.
  - **E7d, travel, harbours and quests**: `travel.gd` (gates, docks, the way between zones, `move_zone`, `exits_to`, `way_toward`), `quests.gd` (`Quests.way_toward`, progress, rewards that touch bodies). Check: the zones scenes of `e6g_small`, then a bench with all zones ticked.
  - **E7e, armies, war points and events**: `armies.gd` (sides, renegades, pardon, `_turn_renegade` in full), the Border, the War Muster and the other events of `events.gd` (`event_here`, `event_target`, `event_spot`), the caravan. Check: a bench world run to a war event, dump equal.
  - **E7f, sessions and the roster, arrival and growth**: `sessions.gd` (`start_sessions`, `log_in`, `log_out`, who is online, `session_end`), the roster, `adventurers.gd` (spawn, populate, growth, the arrival of newcomers: draws dice, so it goes in the same order). Check: 20,000 ticks of the bench world dump equal.
  - **E7g, tiers and the outline** (unless the owner's decision 3 drops them): `outline.gd` and `outline_table.gd`, the far zones' own step and dice. If decision 3 drops them this commit is not built.
  - **E7h, the zone-level shadow run**: both engines tick the bench world side by side from tick 0 and from a later save (tick 20,000 and 60,000), 2,400 and 3,000 ticks, compared by dump every 100 ticks and every tick of the last three, then per-kind counts as in E6g; `tools/zone_shadow.gd` through a new `ArgentaoWorld` extension class. A difference stops the run and writes the case (the tick, the first differing body and field). E7 is done when this is 0 differ on the three starts.
  - **Recorded in E7**: the recordings of E4 to E6g stay as they are (replayed by `native_test`); E7a to E7g add no families, they add dump comparisons and the case file of the shadow; the lines that carried the world's answers lose their reactions as each owner lands (the replay keeps reading the old ones until E9, then they are deleted with the GDScript rules).
  - **Size of tests/data** (41 MB now, from five plain `.rec`): I propose to **gzip every committed recording** (`*.rec.gz`) and make `replay` read both (it opens `gzip -dc` through `popen`: no new dependency). Measured: `e6g_small.rec` 10.6 MB gzips to 0.47 MB (the lines repeat their bodies); the five would be about 2 MB in the tree, and `record_small.gd` plus a two-line script in `tools/` regenerate and compress them. Regenerating in `native_test` instead would cost about 90 s of every run (the scenes), so no. Git already stores the plain ones compressed (a few MB in a clone), so this mostly fixes the working tree; the old plain blobs stay in history unless the owner wants history rewritten (not proposed). I do this before E7a's first commit.
  - **The row layout the Server line reads** (S5 native update builder, S7 snapshot phase on E10's pool): fixed in **E7a**, in `engine/include/engine/rows.h`. The hot row is a struct of plain fields (no strings, no heap pieces, int64 ticks, int32 ids, enums interned in the order of the content files), the zone keeps one array per zone with rows in the order GDScript walks bodies, tombstones included until compaction, plus the occupancy array (`width * height` int32 ids). The header carries `ROWS_VERSION`, `static_assert`s on `sizeof` and `offsetof` of every field, and a `Zone::view()` returning `{rows pointer, count, tombstone flags, occupancy, grid cells}` read-only. The warm block (effects, threat, skills...) and the cold record are not promised to the Server line until the update builder names what it needs; a field it needs moves to the hot row before the end of E7a, after that a change bumps `ROWS_VERSION`. S7's rule: the snapshot phase runs between ticks of its own zone and only reads; a tick never runs on a zone while its snapshot reads it (E10 enforces that by phases, not locks).
  - **Events the view reads (from the Server line, 2026-12-04)**: the `hit`, `miss` and `block` events carry a `weapon` key (SERVER.md 8.7, `World.weapon_kind()`, server-round 53fcb74f). When C++ builds these events (E7b queues them, E9 owns them) it must keep that key with the same values; `same_world` does not see it, so E7h's shadow also compares the event lists of the last three ticks.
  - **Size**: three to four weeks as in section 10; the risk is E7b (senses and the team dictionary are the most code) and E7f (arrival and growth draw dice in many places).
- **E6g, the tick assembled and the decision shadow** (`engine/include/engine/think.h`, `engine/src/think.cpp`, namespace `engine::think`; the extension class `ArgentaoThink` in `native/src/argentao_think.cpp`; `tools/decision_shadow.gd`): `think::check` runs one adventurer's whole tick in C++ as `Reasoner._think_adventurer` does: the potion, the spell, the logout pre-check when the session is over (a busy logout ends the tick), the decision when `(ztick + id) % decision steps == 0` or there is no activity, then the action by `act::action_name`, and for a town trip the task list and the dispatch of its result (`act::finish`). The four families' bodies are kept in step on one chain (what a phase changes, the next reads; what the world changes between phases, health, mana, potions, comes from the recording), and each phase's start is checked against the recorded body. The order of phases is decided from the tick's inputs, not read from the line. Line `think|dice before|tick|ztick|decision steps|session end|body after|dice after|[phases]` (each phase `{p, b (the body at its start, null when unchanged), rx, r, n, pf, ctx}`); while `Recorder.think_every` > 0 the phases write into that line instead of their own. The step counters a town walk leaves (`blocked_ticks`, `path_fails`) are now part of the `walk_queue` and `walk_to_spawn` answers (old 5- and 4-part answers still read). The decision shadow runs the bench world in GDScript and hands each whole tick to `ArgentaoThink.check` (`WARM`, `TICKS`, `EVERY`, `OUT`); `tools/native_test.sh` runs 300 ticks of it and replays `tests/data/e6g_small.rec` (the actions' scenes and logouts as whole ticks, 2,828 of them, 10.6 MB, 0 differ). Results, all 0 differ: bench from tick 0, 300 ticks, 4,650 whole ticks; from tick 20,000, 2,400 ticks, every 4th adventurer 31,260 whole ticks (every one: 141,252, which found the `blocked_ticks` gap, now closed); from tick 60,000, 3,000 ticks, every adventurer, 185,075 whole ticks (the first 60,000 ticks take 4 minutes). Seen from tick 60,000: actions fight 26,601 (done 325, failed 16), roam 106,068, stay 34,591 (done 177), rest 10,923, town trip 3,750 (list started and run; the list never ended in that window), follow_slot 1,551, loot 1,325, return_home 260, invite 5; decisions roam 11,998, team_stay 3,324, keep_fighting 1,917, keep_meditating 895, meditate 499, defend 406, keep_errand 336, loot 282, team_follow 239, hunt 232, keep_resting 166, rest 63, assist 41, team_fight_front 33, team_fight 25, go_home 13, invite 5, team_catch_up 76; logouts 9,000 free, 1 busy. The bench still has no flee, event, guard, hold or cross: the small recording `e6g_small.rec` has them (flee 16, event 66, guard 169, hold_here 43, follow_out 256, return_home 225, invite 20, town trips 393 with 381 task phases, handovers; logouts 631 busy, 69 free). Not in this step: the team rules (`check_leave`, `member_notes`, `form`, `join`, `say`, `willing`) stay recorded reactions in the assembly, since the team's dictionary is the world's (E7).
- **E6f, the actions** (`engine/include/engine/act.h`, `engine/src/act.cpp`, namespace `engine::act`; `sim/ai/reasoner.gd` `act` writes the line around the dispatch, `errand.gd` and `town_trip.gd` their own): `fight` (the target kept or dropped, the sight look every 4 ticks or at once for a new target, where it last saw it and the search of `SEARCH_TICKS` 100, the front teammate kept between a back member and the target, the ranged stand-off with `keep_range` and `away`, the point-blank shot, the remembered spell with its `keep_away`, reach and opener, the melee blow, the wait behind the front), `flee`, `loot`, `rest`, `roam` (the 5% a tick over `per_step`, the direction and the radius: both draws in C++), `follow_slot`, `follow_out` (the nearest gate to the leader's zone with `_closer`'s tie rule, else the way the quests point, across when beside it), `invite` (the player's path with its question, calm and room; the adventurer's with `willing`; `try_soon`'s memory in `asked_at` and `asked`), `guard`, `stay`, `hold_here`, `town_trip` (the end when the errand is gone, and the start of its list; the steps are the `task` lines of E6d), `return_home` (camp where it stands after three failed searches), `event` (its target, the border's centre, the point) and `idle`; and the townsperson's `errand` (the pick by weight with its dice, the booking, the stay, the 10-second give-up). `keep_range` is finished here. Line `act|action|dice before|tick|body before|body after|result|dice after|reactions` (the `Reasoner.act` dispatch is in it: DONE and FAILED end the activity, HANDOVER starts `next`; the town trip with its list running writes a short line, result -1, and then its `task` line); one more line `act|k|{...}` carries the constants the actions read, which C++ checks against its own. Each walk is a reaction `steer:toward,x,y,radius,onto` or `steer:away,x,y` with `ok/x/y/heading/path_fails/blocked_ticks` (the walk itself is proven by the E5c `steer` lines); a blow, a shot and a cast answer `ok/heading`. Small recording `tests/data/e6f_small.rec` (scene `_actions` of `tools/record_small.gd`, `RECORD_SET=actions`: a field with a wall, a gap and a sealed pocket; fighters near, far, behind the wall, at range, casting and in teams; fleeing, loot with bags, roaming, following, staying, guarding, holding, returning home, invitations to adventurers and the player; three zones with a dock that is no way; a relic and a border event; a town with its folk and trips): 7,725 lines, 7.4 MB, 0 differ. Coverage: every action ends each way it can except `join` (no recorded case: a team with room that said yes), and `errand` book and give-up are rare. Big run: `adventurers.rec` 33,207 lines, 27,918,009 bytes, SHA-256 `ae04a45eb133ad4e20c89f7b592b19285d71b4cc4c614935ea634b38c7801954`, 15,600 act lines (every 16th adventurer's action, every 8th townsperson's errand: 6,600 errands, 5,395 roams, 2,928 fights, 225 rests, 163 loots, 134 stays, 69 follows; no flee, event, invite, guard, hold, return, cross or town trip in the bench: they are only in the small recording, which E6g's longer shadow must reach): 0 differ; all four families 122 MB, bench plus replay 22 s. Added to the recorded world answers (below): the asks and calls of the actions.
- **E6e, the team rules** (`engine/include/engine/team.h`, `engine/src/team.cpp`, namespace `engine::team`; `sim/ai/group.gd` has a recording wrapper over a `_rule` for each): `willing` (would they join: side, taken, full, busy, leaving, then the level, memory and sociable terms, the score as its float bits), `invitee` (whom to ask), `team_intent` (rest, resupply, hunt), `member_notes` (the team rest ending, short of potions, `tell`), `check_leave` (the leader gone for five minutes, the wrong side, a leader remembered under -40, a level band for a minute; each leaving is a `leave:why` reaction), `leave` (the team after, the next leader with the player first, a team of one disbanded, the go-home flag for someone far from where it logged in; each talk line to a player is an `emit_leave:player,why` reaction: the line itself is picked by Godot's `hash`, which stays the world's), `update` (the anchor, the intent, the guard, the focus: the leader's target, else its fresh blow, else the nearest creature on a member) and `focus_now`, and `ward_of` (the mender's pick, lowest health share then nearer then lower id). Each rule runs in C++ over the snapshot of what it reads, recorded as a line `group|rule|dice before|tick|input|output|dice after|reactions` (the output is a text each language writes the same way; the input carries the rules' constants, which C++ checks against its own so the two cannot drift). The families: `groups.rec` is no longer empty. Small recording `tests/data/e6_small.rec`, with a team scene (`_teams`: 14 adventurers of mixed side, level, sociability and memory, three teams one of them the player's, creatures on them, the leader gone, a wrong side, a dislike, wrong ground, leaving by each why): 11,136 lines, 9.4 MB, 3,000 team rules (willing 182, invitee 28, update 90, leave 16 and the rest): 0 differ. Big run `groups.rec`: 16,774 lines, 11,847,380 bytes, SHA-256 `cd8334bc272cecf52171dbfe2652836d616da6008ec42bd53a0a70be3d295bf4`: 0 differ (`check_leave` and `member_notes` every decision of every 4th adventurer in a team, `ward_of` 2,500, `update` 1,564, `invitee` 1,013); all four families 102 MB, bench plus replay 17 s. Not in this step (the player's team and Group's world side, with the Server line's rules around it): `form`, `join` and `ask` (the dictionary of the team and the talk, short), `say`, `leader_died`, `set_team_hold`, `leave_team`, `team_rows`, `accept_invite`; the reactions of `damage` (betrayal, memory notes) and the kill's `remember_kill` get their C++ part with them. The decide line's `check_leave`, `member_notes` and `invite_candidate` are still reactions there: they take the new rules when E6g puts decide together (the near list `Senses.near` stays E7).
- **E6d, tasks, effects and logout** (`engine/include/engine/tasks.h`, `engine/src/tasks.cpp`, `engine/include/engine/calls.h`; `sim/ai/tasks.gd`, `sim/ai/effects.gd`, `sim/ai/actions/logout.gd`): `calls.h` is the shared way of E6c on: a rule asks the world in its own order, the answers and the dice after each come from the recording, and every reaction it makes is compared. **Tasks.tick** (the `town_trip` list in C++: walk to the merchant's queue, trade, wait, the banker's queue when there is gold to bank, home; `book`, `unbook`, the wait, errands done, the handover with `next` = `follow_slot` in a team or `return_home`): line `task|dice before|tick|body before|body after|result|dice after|reactions`; the world's calls are `book:spot`, `walk_queue=ok/x/y/heading`, `ask:folk,spot=fx/fy/ex/ey`, `shop=heading`, `say:shop`, `bank`, `unbook`, `ask:gold_to_bank`. **Logout.run**: line `logout|...` the same; `ask:foes_on`, `ask:entity`, `leave:session`, `ask:safe_here`, `log_out=1/0` (whether it stored the body: no roster entry, no effect), `ask:town_open`, `ask:steps_to_spawn`, `walk_to_spawn=x/y/heading`; the 10 seconds standing in the field (`LOGOUT_TICKS`), the walk into a town within 25 steps, never mid-fight, never on an errand. **Effects** (the `then` of an option, inside the decide line): `note_team_rest`, `note_invitee` (the invitee id comes as context `invitee`; at most eight asked, the oldest goes), `book_merchant` (errand, queue place, the `town_trip` task from its first step), `set_loot_at` (the pile's tile, `pile_y` added to the percept) and `greet` (`ask:greet_players,n` then the rolls drawn in C++ and `say:greet`) are applied to the body, which is now compared for them too; `meditate` is the world's (`try_meditate`). The `then` reaction now has the dice after the effect on both sides. Small recording `tests/data/e6_small.rec`, with two scenes added (`_tasks_and_logouts`: eight adventurers on town trips with the banker branch, ten logging out in town, near it, in the field, pressed, fighting, in a team): 9,723 lines, 8.6 MB, 360 task lines (8 trips done, 4 to the bank), 700 logouts: 0 differ. The bench does not reach town trips or logouts in 2,400 ticks (only the small recording has them); its effects (1,654 greet, 58 meditate, 135 set_loot_at, 2 note_invitee) replay: `adventurers.rec` 17,606 lines, 13,065,017 bytes, SHA-256 `774e39fb6a1977ce6fe71d76a21ecb71f1f4981867f8184bf63ad43c9d664e8f`: 0 differ. Bench run and replay of all four families take 15 s. Added to the recorded world answers: tasks `walk_queue`, `folk`, `shop` (the shop's trade and the heading it leaves), `book` and `unbook` (the queues), `gold_to_bank`; logout `foes_on`, `entity`, `safe_here`, `town_open`, `steps_to_spawn`, `log_out`, `walk_to_spawn`, `leave` (towns, the queue and the walk: E7; the team's leave: E6e); decisions `greet_players` (players near: E7).
    - **E7a, e1b (2 and 3): an adventurer's tick in the zone step** (`engine/include/engine/adventurer.h`, `engine/src/adventurer.cpp`, `adventurer_tick` in `engine/src/zone_step.cpp`, `think::run`, `think::Chain`). The step now runs the adventurers it holds: effects stop it (not built), upkeep, then `think::run` (the live twin of `think::check`: the drink and spell reflexes, the logout pre-check, the decision when `(ztick + id) % steps == 0` or it has no activity, the act, the task list) over a chain of four bodies made from the row, the warm block and the saved record on first use (`adventurer::make_chain`, `refresh` each tick, `write_back` to the row). The world's answers come from the rows: `ask` of `fight_target`, `los` (`Space::has_los`), `front_d` (-1 outside a team), `ranged` (the worn weapon), `spell` ("-" without mana), `needy` ("-" when nobody hurt is near), `per_step`; `steer toward/away` (the creature's steer machinery, now one helper pair `walker_of`/`steer_context` used by both), `move` (`try_move` for a character: stops by name on a ghost, a mounted, sailing or meditating one, a gate opening, or water with a boat in the bag); the decision's `target_valid`, `greet_players`, `invite_candidate` (only "nobody within 10"), `say:*` (`World.speak`: its dice and `speak_ready`, kept in `CharState`), `needs_town` and `event_here` (false when the zone has none); the percept is `senses::look`. Whatever else the phases ask (towns, bank, quests, events, casts, shots, blows by a character, pickups, potions, teams, a hurt ally near) stops the step by name, never answers wrong. **Proof** (`SCENE=adventurers` of the zone shadow: `CREATURES=n` how many creatures, `ADV=n` adventurers, `CLASSES=a,b` to keep to classes whose fights are built): one adventurer alone in the field, 1,500 to 3,000 ticks on seeds 5 to 12, 0 differ (it decides about 150 times, roams, steers around the trees; the saved record, the row, the walker's path and `speak_ready` are compared). Next: e2 (a blow of a character: `try_attack` for a character striking a creature or a character, `try_shoot`, `try_cast`, the pickup and the potions), then e3 (its death, effects on a character, teams).
    - **E7a, e2 (1): a character's melee blow on a creature, potions, words** (`try_attack_char` and the `attack`, `use`, `say` calls of `adventurer_tick` in `engine/src/zone_step.cpp`). `World.try_attack` for a character striking a creature: the bow's \"no use up close\", the stamina (5), the facing tile, `can_harm` and `peaceful` over the rows, `roll_melee` with the character's body against the creature's, the Melee or Brawling raise, a stabbing weapon's deep blow (Stabbing raise, `stab_aptitude`, the class's `stab_damage`), then `_damage` (wake, last fight, `last_hit` and its tick, threat, the claim); the reflexes' asks `entity`, `foes_on`, `npc_on_me`, `ghost_mate` (no team: none); `use` of a potion (heal, mana, stamina; the item delay; the bag) and `say` (`World.speak`). Stops by name: a kill by a character (next: `_kill` with a character killer: experience, levels, luck, the memory of the kill), a blow on a character, a paralysing or readied blow, a hidden attacker, an effect on the creature, a soldier struck. **Proof**: `SCENE=adventurers CLASSES=warrior ADV=1` with 30 creatures (the four without abilities), 0 differ up to the first kill (229 ticks on seed 5, 69 on seed 7, over blows, potions and the Melee raise); two of them are in `native_test.sh`.
    - **E7a, e2 (2): a character kills a creature; the pickup** (`kill_creature` with a character killer, the `pickup`, `foe` and `loot_ground` answers). The kill runs `kill::kill_creature` with the killer's row as `kill::Char` (level, experience, hit points and mana gains, luck and its practice, the next word) and writes back what it did to the killer: experience, level-ups (rows, the combat and upkeep bodies), luck, `speak_ready`; the pile it leaves is owned by the killer. `_remember_kill`'s memory notes are not built: a kill that two friends fought, one that saves a body under 30% health, one of what another character had claimed, and a kill by a character in a team or by a player stop by name. The pickup (`World.try_pickup`: the owner's rule, the gold into the saved record, the items while the bag has fewer than 20 stacks, the pile gone when empty). The shadow also compares experience and gold. **Proof**: 6 seeds of one sturdy warrior (`ADV_HP=3000`) among 30 creatures for 2,000 ticks, 0 differ (it kills, levels, loots; experience 42 and gold 16 on one run); two in `native_test.sh`. Next, e3: the death of a character, effects on a character (and the soldiers' and the casters' blows).
    - **E7a, e2 (3): adventurers strike each other; the memories** (`try_attack_char` against a character, `memory_note`, `_remember_kill`, `invite_candidate` over the grid). A character's blow on a character: the target's Evasion raise (every blow aimed at it), the shield's block (dice only with a shield), the wake, both last-fights, the threat on an adventurer and `Memory.note(target, striker, -60)` on its saved mind (`people`, at most 8, the entry nearest zero makes room); a kill remembers as `_remember_kill` does (two friends who both fought it +10 each way, the one it was attacking under 30% +25 for the killer, the claimant -20). `invite_candidate` is answered over the grid (characters within 8 of its own side group; none: 0, some: stops by name). Stops by name: a blow between two of the same side (a renegade), between characters in teams, on a player, on one meditating, hidden or in a gate or with an effect, a death. The scene takes `ADV_SIDES=concord,host` so a Host adventurer strikes a Concord one; the shadow compares each adventurer's `people`. **Proof**: two adventurers striking each other for 600 ticks and three among ten creatures for 3,000 ticks (the friends' memories), 0 differ over seeds 5 to 8 (seed 7 reaches a death at tick 2,495, which stops: e3); two in `native_test.sh`. Next: e3 (a character's death, effects on a character), then shots and casts.
    - **E7a, e3 (1): an adventurer's death by a creature** (`kill_character` in `engine/src/zone_step.cpp`). `_kill_rules` and `_adventurer_dies` over the rows: it stops breathing and leaves the grid, says its word (`died`), remembers where and at what level it died (`mind.state.died_at`: what the percept's level cap reads), is filed on the dead list (the step's own sleeping set too), loses its activity and target, and out in the open (not safe ground, or an enemy's town) drops its bag, worn gear and purse under 10,000 in a bag on its tile that never expires. Stops by name: a death by a character (the war points), of a player, in a team (a raiser near), with an effect, of a Relic carrier, with permanent or constitution/intelligence gear (`refresh_worn`), and its coming back (the next slice). Also fixed: `Memory.note`'s `people` lives in the record's `mind.state` (the earlier runs began with none, so the slip showed nowhere). **Proof**: the sturdy warrior now frail (`ADV_HP=40`) among 30 creatures, 5 seeds x 500 ticks with deaths at ticks 27 to 300, 0 differ (the dead list, the bag with its four items, `died_at`, the rows); two in `native_test.sh`. Next: its coming back (restock, the camp), effects on a character, then shots and casts.
    - **E7a, e3 (2): an adventurer comes back** (`tick_respawn` for a character, `restock`). Once its time is up it stands at the free tile nearest its home, with full health, mana and stamina, no effects, its timers ready, and is restocked from its kit (`mind.kit`: worn gear, red and blue potions and arrows, never fewer than it has). Its mind starts the new life undecided (the chain's activity and target cleared at death, as `e.activity = ""`). Stops by name: a player coming back, and a restock over gear that gives constitution or intelligence (`refresh_worn`). **Proof**: the frail warriors of e3 (1) for 1,500 ticks, 5 seeds, each dying, returning and fighting on, 0 differ; two in `native_test.sh` (replacing the 500-tick ones). Next: effects on a character, then shots and casts.
    - **E7a, e4 (1): damage over time on a character** (`apply_effect_row`, `damage_row`, `tick_effects_row` now for any body). A creature's on-hit ability (venom, a rending blow) puts bleeding or poison on an adventurer as on a creature (a character takes the whole length, shrugs nothing); each second the effect bites through `_damage` (the fight is on, the hit points fall, a death by it is `kill_character` with the creature as killer); effects tick before the upkeep, and a body that dies of one thinks no more that tick. A death clears what was on it. Still stopping by name: any effect but bleeding, burning and poison (slow, ward, veil, paralysis, regen), a bite on a character who is hidden, meditating or in a gate, a bite on a player. **Proof**: the sturdy and the frail warrior among 30 to 40 creatures that now include spiders and bandits, 13 runs of 1,500 to 2,500 ticks, effects on the rows at the end of 5 of them, 0 differ; three in `native_test.sh`. Next: shots, then casts.
    - **E7a, e4 (2): a character's shot** (`try_shoot_char`; `land_blow_char` is the tail `try_attack_char` had, now shared). `World.try_shoot` over the rows: the bow's ammo in the bag, its range (Chebyshev), the line of sight, the town's peace, stamina 5, the next shot after `ATTACK_DELAY`, one arrow out of the bag, the heading toward the target, `roll_shot` (the arrow's own roll too), Archery raised on hit or miss, the shield's chance to stop it (Shields raised), then `_damage` as for a blow. The adventurer's own call is `shoot x,y` returning `ok/heading` and `ask ranged` was built already. Stops by name: a readied blow (Piercing Shot), a shot while meditating, hidden or in a gate; the shot's event is E7b. **Proof**: hunters (bow) among 30 creatures at 60 and 3,000 health, hunter against hunter and warrior of the two sides, 6 runs of 2,500 to 3,000 ticks with Archery rising to 182 and the arrows counted off, 0 differ; three in `native_test.sh`. Next: casts.
    - **E7a, e5 (1): a character's casts: bolt, heal and cure on itself** (`try_cast_char`, `spell_body`, `spell_write_back`, `attack_spell_char`, `opener_char` in `engine/src/zone_step.cpp`; `spells::Context::live` in `engine/include/engine/spells.h`). The E4c cast engine, which until now replayed the recording's nested `damage` and `apply_effect`, runs live: with `live` set each nested call is done by the zone step as the cast reaches it (the bolt's damage through `land_blow_char`, its effect through `apply_effect_row`), on the shared dice. The body a cast reads (`spells::Body`) is built from the rows and the record (`learned`, `spell_ready`, `skill_base`, the gate's grandfathered spells), and what it changed goes back before the first nested call (mana, the shared cooldown, hit points, effects, Magic and Resistance with their practice). The adventurer's `ask spell` (the strongest bolt it may cast), `ask opener` (ward or aura, a bolt on its own cooldown, snare and bind), `ask needy` (the list of needy bodies within 6, made once a tick like `Senses.needy`) and `cast` answer from the rows. Also fixed: a potion drunk by the reflex now reaches the phases after it in the same tick (the chain kept the mana it began the tick with, so a caster that had just drunk a blue potion went on to strike with its blade). Stops by name: any other kind of spell (hold, ward, area, revive, gate, veil, aura, a technique or a spell on its own cooldown), a heal or cure on another body, a spell on a player or on a body that is meditating, hidden or in a gate, a blow-less hit. **Proof**: mage, cleric, paladin, wanderer and assassin among 30 creatures (10 seeds of 2,500 ticks, Magic rising to 251), frail and sturdy, and mage, cleric and hunter of two sides together, 0 differ; five in `native_test.sh`. Next: heals on others, the other kinds of spell.
    - **E7a, e5 (2): meditation** (`then:meditate`, the upkeep of a seated adventurer, `_act_breaks_stillness` and `_still_broken`). `Crafts.try_meditate` over the rows: it sits down when it has mana to gather, is not mounted, a ghost or hidden, and has not fought in the last 50 ticks. Each second `upkeep::run` (already proven for the recording) adds its mana, raises Meditation and stands it up when the mana is full; the new Meditation goes to the warm skills. A step, a blow, a shot or a cast stands it up (the move succeeded first, as in the world); a blow that lands on it, a spell too, breaks it where `_damage` does (after the dodge and the shield, not before). Stops by name: a player seated, a body hidden or in a gate struck, cast on or moving. **Proof**: the five caster classes and the hunter among 25 to 30 creatures (35 runs of 3,000 to 5,000 ticks, sturdy and frail), and mage, cleric and hunter of two sides together, 0 differ; two in `native_test.sh`. Also `ask needy` now answers with the list (hurt creatures count, friends come from the side rule), so a hurt friend within 6 reaches the heal on another body, which stops by name.
    - **E7a, e5 (3): a heal or a cure on another body** (`try_cast_char`; `Live::phase` in `engine/include/engine/think.h`). `World._friendly_target`: a friend (same side, or host and unsworn together) on the tile, within the spell's reach (6) and in sight, else the caster itself; the E4c cast engine heals it (`Aim::Other`), and what `_mend` does around it is done on the rows from the cast's reactions: the healed adventurer remembers the healer (+15), and every creature that had threat on the one healed puts half the heal on the healer. Also fixed: the reflex reads a cast's answer as a bare `1` or `0` (`Recorder.reflex_react`), the act as `ok/heading`; `think::run` now says which phase it is in (`live.phase`), so a self-heal that worked is no longer read as one that failed (which sent the reflex on to heal a friend, with the loyalty roll the world never rolled). Stops by name: a heal on a player. Teams (an adventurer with a character of its side near to ask) are the next stop in same-side runs. **Proof**: cleric, paladin and mage of one side among 14 creatures at 120 health (8 seeds of 3,500 ticks, memory of the healers on the rows, 0 differ wherever teams did not stop the run); two in `native_test.sh`.
    - **E7a, e6: effects that change numbers** (`cb_fx`, `fx_blocks`, `fx_scale` in `engine/src/zone_step.cpp`; `slow`, `haste`, `blocks`, `regen` in `engine/include/engine/effects.h`). Every effect of `content/effects.json` but the hide of a body (hidden, veiled) is built on any body: the combat formulas read the effects a body carries (blinded, war cry, ward, blessing), `World._blocked` stops a step, a blow or a shot (rooted, paralysed, stone), `_cooldown_scale` stretches or shortens the move, blow and shot cooldowns (slowed, frenzy, fury), the cook's stew mends each second, and a hold that ends leaves the body steadied. The scene runs take `KINDS=` to put the creatures with a rooting, crushing or poisonous bite among the adventurers. Stops by name stay for the creatures' own abilities (fury, casts). **Proof**: rooting and crushing creatures (thornback, rock golem, vault guard, tide crab, rootwarden) with spiders and bandits on warrior, paladin and mage at 2,000 health (6 seeds of 1,500 ticks, rooted and poisoned bodies in flight at the end, 0 differ); the full `native_test.sh` is green; two runs added. **Built, unproven:** the regen (stew) and the steadied hold after a paralysis are in by the GDScript text and no run has shown either; they stay listed here until a scene reaches them (a stew eaten in the scene; a creature that paralyses and a hold that ends).
    - **E7a, e7: teams of adventurers** (`Team`, `Runtime::teams` in `engine/include/engine/zone_step.h`; the teams block of `engine/src/zone_step.cpp`: `load_teams`, `team_form`, `team_join`, `team_leave`, `team_willing`, `team_invitee`, `team_check_leave`, `team_member_notes`, `team_update`, `team_focus_now`, `team_ward_of`, `team_intent`; `World::next_group`, `Env::level_lo/level_hi`). `sim/ai/group.gd` over the rows for teams whose members are all in the zone and none a player: an adventurer asks the nearest it would team with (`Group.invitee`), the answer is `willing` (side, taken, full, busy, leaving, level, memory, sociable), a yes forms a team (the asker leads) or joins the asked one's, words from both through `World.speak`; each decision starts with `check_leave` (the leader gone 5 minutes, the side, the memory of the leader, the level band) and `member_notes` (ready after a rest, short of potions) as the nested calls of the decision, and the look is taken again after them; the team's blackboard (`update`: anchor, intent rest/resupply/hunt, focus) runs after the zone on the decision steps; the percept of a member carries its team (leader, hold, guard, role); the focus input, the follow, stay and front-distance asks, the mender's `ward` and the ghost mate are answered over the rows; a kill by a member shares its experience with the teammates alive within 15 of the creature (`kill::kill_creature`'s `team`), and a blow between characters of other teams is the plain one. The scene runs take `SOCIABLE=` (it asks anyone) and the dump gains the `team` lines, each adventurer's `group`, its `gone_since`, `band_since`, team rest, `short_since`, `potions_said`, `asked` and `asked_at`. Stops by name: a team with a player in it, a team spread over zones, an invitation to a player, a guard after a player's death, a ghost to raise, a member that leaves away from where it logged in, the team's need of a town, a kill of a character by a character (war points). **Proof**: same-side teams of cleric, paladin, mage, warrior and hunter among creatures (14 complete runs of 2,500 to 7,500 ticks over 10 seeds, teams forming and hunting among creatures, 0 differ; a run that reached the death of the far-off player stopped by name there, as before; whether a kill was shared or a member died in a team was not counted per run); four runs in `native_test.sh`. Not yet seen in a run: a team leaving by `check_leave` (gone, band, memory) and the mender's `ward`; both are in by the GDScript text. Tell the Server line: `engine::World` gained `next_group` (not a row, no version bump).
    - **E7a, e8: war points for a character that kills a character** (`war_points` in `engine/src/zone_step.cpp`, called from `kill_character` when the killer is an adventurer). The kill of a body of another side by an adventurer counts for the killer's side: the war kills, army kills, ember kills and concord kills in its saved `character`, and the war points of its side, through the same rules as `sim` (a renegade blow between two of one side stays a stop by name). Proof: scene runs with four to six adventurers of two sides (`ADV_SIDES=concord,concord,host,host...`, HP 250 to 300, `SOCIABLE=0.95`), seeds 5 to 9 and 21 to 26: 0 differ in every run that reaches the end, with the war counters nonzero in the dump; seeds 21, 24 and 26 stop by name at a blow between two of the same side (a renegade). Three of these runs are in `tools/native_test.sh`. Stops by name added: a war-point kill by an army member, and the `pvp_kills` stat is not kept (it is the world's, reached by message in E8). Next: hold, ward, area and aura spells, techniques, readied blows.
- **E6c, reflexes** (`engine/include/engine/reflex.h`, `engine/src/reflex.cpp`, namespace `engine::reflex`; `sim/ai/reflexes.gd` has a recording wrapper per public function, `drink` and `spells`, over `_drink_rules` and `_spells_rules`): the potions (red under `drink_at`, blue under `mana_drink_at`, the item cooldown, `out_of_potions`), and one spell a tick: a caster's heal of itself, its cure (`_cure_for`: Release, Purify, Cure Poison by the effect and the health share), the revive of a teammate's ghost, a mender's ward, a friend in need within 6 tiles every 4th tick (nearest first, the loyalty roll `0.3 + 0.7 * loyal` drawn in C++), and a warrior's techniques (Break Free, Second Wind, Pin, War Cry, Eclipse Fist, Piercing Shot, Frenzy). The spell gates, costs and cooldowns read `content/spells.json`. The world is recorded context in order: each question or call is a reaction `kind:args=value@dice before@dice after` (`ask:foes_on,id=0/1`, `ask:entity,id=alive/npc/flee/hp/max_hp/x/y`, `ask:npc_on_me`, `ask:ghost_mate,reach=x/y`, `ask:ward,6=x/y`, `ask:needy,6=` the list `id/distance/hp/max_hp/in world/friend/sight/x/y/effects` joined by `+`, `cast:spell,x,y=0/1`, `use:item=count left`, `say:situation=`); C++ asks in the same order, takes the dice after each from the recording and fails the replay when its reactions or final dice differ. A reflex does not change the body itself (its effects are the nested casts and uses, their own lines), so the line has no "after" body. Line: `reflex|drink or spells|dice before|tick|ztick|body|dice after|reactions`; the body is what the reflex reads (hp, mana, potions, level, Magic, the spells it knows and may cast, cooldowns, effects, activity, target, the loyalty float as bits). Recording: in the bench every 4th adventurer when hurt, with an effect on it, every 4th tick of a fight, a friend in need near, and a quiet sample (1 in 24); in the small scenes all of them. Small recording `tests/data/e6_small.rec` has a third scene (`_reflexes`: 15 casters in two teams with ghosts and a wolf on them, 12 warriors, hunters and gladiators with fighting and fleeing targets, 40 steps): 11,270 lines, 9.5 MB, 2,160 reflexes (heals of itself and others, Purify, Cure Poison, 10 revives, Break Free, Second Wind, War Cry, Eclipse Fist, Piercing Shot, Frenzy, the last red potion): 0 differ. Big run `adventurers.rec`: 17,606 lines, 12,148,695 bytes, SHA-256 `9796d3dbdb4944e4aa289d0e1b51de7813752fd1c70c85d96147f6d8c91cca79`, 9,640 reflex lines: 0 differ; all four families 90 MB.
- **Reach of the bench (E6g saw it: from tick 60,000 it has town trips and logouts, still no flee, event, guard, hold or cross)**: in 2,400 ticks the bench reaches neither town trips nor logouts, and has no flee, event or town decision, and no flee, event, invite, guard, hold, return, cross or town-trip action (only `tests/data/e6_small.rec` and `tests/data/e6f_small.rec` have them). The E6g decision shadow must run long enough, or start from a later save, to reach them, and say in its report how many of each it saw.
- **Recorded world answers still to port** (kept up to date; the step is the proposed owner, E9 is the flip, none may reach it recorded): decisions: `target_valid`, `focus_valid`, `who_focus` (the senses over the Space: E7); `Senses.look` (the percept: built over the rows in e1a, to be called by the step in e1b); `invite_candidate` (a team's ask: E6e; "nobody near" is answered over the rows since e1b); `needs_town` and the town spots / banker flag (towns: E7); `event_here` (Events.answers: E7 with the events). Reflexes: `foes_on`, `entity`, `npc_on_me`, `ghost_mate`, `needy` (Senses over the zone's grid: E7), `ward` (Group.ward_of: E6e), the ok of `cast` and the count left after `use` (the world's try_cast and use_item with their aims, range and sight: E7), `say` (World.speak: E6e with the team's talk). The cast and use lines of E4 already prove what the casts and potions do once the world has let them through. Actions (E6f): `fight_target`, `los` (World.has_los: E3 proves the search, E7 the call), `front_d` (Group.front_distance: E6e's team part), `ranged` (Combat.is_ranged on the body: E7), `spell` (the remembered spell with its cost, range and reach) and `opener` (a ward, an area, a snare, a bind: E7 with the spells' state), the ok and heading of `shoot`, `cast` and `attack` (the world's blows: E7), `foe` (Senses.foes_on: E7), `loot_ground` and `pickup` (the ground: E7), `leader` and `leader_zone` (Group.leader_of and the zones: E6e/E7), `exits_to`, `way_toward` and `move_zone` (the map's exits and Quests.way_toward: E7), `guard` (the team's guard: E6e), `invitee`, `willing` (the rule is proven by the group line; the ask comes with the team part), `set_invite` (the player's invitation, a field of the player: E7), `join`, `form` (the rules exist since E6e2; E6g puts them in the action), `event_target`, `event_spot` (Events: E7), `per_step` (the zone step: E7), `move` (try_move: E7); errand: `town_spots`, `goal_ok`, `occupied`, `qwalk`, `swalk`, `book`, `unbook` (the town: E7), `say` (World.speak: with the team's talk).
- **E6.0, tidy before E6**: the one change is `content/profiles.json` (new, canonical form, 101 lines: `constants`, `profiles`, `settings`, `packages`): the option tables of `sim/ai/profiles.gd` moved out of it; `profiles.gd` now loads the table and keeps its names (`PROFILES`, `SETTINGS`, `PACKAGES`, `DRINK_AT`... as `static var` read from `constants`), so no other file changed; the comments that stood among the options are in `content/NOTES.md` (section profiles). Files touched: `sim/ai/profiles.gd`, `content/profiles.json`, `content/NOTES.md`, `tests/test_data.gd` (profiles joins the canonical-form depth list; new `test_profiles_table`). **Three tidy items of the scope note were dropped** after reading the code: the percept stays Entity refs (the recorder writes them as ids and snapshots, no change to the hot path), the Group outputs (say/tell/_emit) get their reaction hooks in place (as the E4 and E5 hooks did) instead of a split, and the `then` callbacks are already names in the table. Proof: same_world 44,532 identical, native_test 141 tables hash the same in both engines (was 140), full suite as before.
- **Recordings by family** (before E6): `tools/record_e4.sh` writes one bench run into `export/recording/blows.rec` (E4 lines with their `S` snapshots), `creatures.rec` (E5: target, turn, steer, idle), `adventurers.rec` and `groups.rec` (empty until E6), by `Recorder.write_families`, and replays each; `blows.meta` lists lines, bytes and SHA-256 of each. Commit 4dc26318, seed 7, 2,400 ticks (the whole run and recording take about 15 s): blows 36,048 lines, 28,189,962 bytes, SHA-256 `20137131162e0413e9914accac3219746d9b94ccb6fd9f3609d77f1e1d47cfc8`; creatures 94,542 lines, 54,185,595 bytes, SHA-256 `637e5de9f2ba64a3186869a1208d2117ad26b5d916842b4e422145cec305993d`; both 0 differ (the sums equal the single file's 130,590 lines).
- **E5a, a creature's target** (`engine/include/engine/targeting.h`, `engine/src/targeting.cpp`): `_choose_target`: the current target kept only if it is there and valid, the decision phase (`ztick`, `decision_steps`, or at once when hit with no target), threat fading (x95/100), dropped when gone, invalid or beyond aggro range + 6, +50 for each valid character or soldier in aggro range (ascending ids, the level-gap `ignores`), the best by threat (a tie goes to the key added first: the threat table keeps its insertion order, so the recording writes it as `[id, threat]` pairs, since JSON objects lose it), the switch margin (110 % in melee, 130 % at range), `_set_target`. No dice. World context recorded: for every body asked about whether it exists, whether it is a valid target (`_valid_target`: alive, not hidden, hostile, not in a safe tile), its distance, the near candidates and the distance to the current target; reaction `token_release:old,id`. Line: `target|tick|ztick|steps|creature before|context|result id|creature after|reactions`. Small recording (5,695 lines, 7.7 MB): 720 decisions, 52 switches: 0 differ. Big recording (68,218 lines, 40,038,773 bytes, SHA-256 `4a30ea1b9aad6ef5f046c7a720a2ad0e1af09c9367d908675efd2b24c4842c3f`): 30,972 decisions, 652 changes of target, 86 reactions: 0 differ. **Re-recorded after FACTIONS 12.8 step 2** (no fighting in cities, level-10 floor; server-round bdec768a): 64,414 lines, 36,251,208 bytes, SHA-256 `c0cff306fe2cecf652acc229ed7b15617cb17a98952d7303c9c1ce399481961e`, 3,976 casts, 30,972 decisions: 0 differ; the small recording is unchanged (its scenes do not meet the new rules): 0 differ. test_all 0 failures here except Client's `test_title_screen` (a missing icon asset in this worktree), same_world 44,532 identical.
- **E5b, the beast turn** (`engine/include/engine/creature.h`, `engine/src/creature.cpp`, namespace `engine::creature`): `_creature_turn` for a creature with no abilities: the token (`_take_token`: `TOKEN_TICKS` 60, `MELEE_TOKENS` 3, `RANGED_TOKENS` 2), melee, cast, chase, the flank wait, the HoldPost steer and the wander (chance 0.03, `WANDER_RADIUS` 6, `per_step`, `GATE_CALM_TICKS` 200). Dice are drawn in the GD order, each in its own statement. World calls stay on their own proven lines and come back as reactions: `attack:id`, `cast:id,spell,tx,ty,ok`, `steer:id,gx,gy,radius,onto`, `move:id,dx,dy,ok`. Context recorded: tick, zone step, turns open, whether there is a target, who holds a token, the nested dice and results. Line: `turn|dice before|tick|zone step|turns open|has target|creature before|target before|context|dice after|creature after|target after|reactions`. Two small recordings now, one per step family: `tests/data/e4_small.rec` (E4 scenes, 4,975 lines, 7.0 MB) and `tests/data/e5_small.rec` (2,220 targets, 1,000 turns, 213 attacks, 72 casts, 376 steers, 7 moves; 3,588 lines, 2.1 MB), both 0 differ; `RECORD_SET=creatures` records the second. Oracle for E5c: `Steer.toward` and occupancy stay recorded context until E7/E9 (`Space` holds only static tile flags). **For E8 (saving), FACTIONS 12.8 step 3**: per-character `army_kills` and `ember_kills` ints are saved on Entity; `points` is gone (ignored on load); `rank` is 1..10; when neither counter is present and the army is non-empty, load sets the counter to 300|500 + (rank-1)*100. The `faction_points` kill reaction is now a no-op in GD (kept in C++, same lines). Merged server-round steps 3 and 4 (8c5e54e3) before this tip. Big recording (after steps 3 and 4: 98,021 lines, 56,564,976 bytes, SHA-256 `128b850d18279f980b518786cc67f032203949e2477a96c674afbd58a9e5947b`): 37,118 decisions, 24,855 turns, 3,808 casts, 623 kills: 0 differ.
- **E5c, steering decisions** (`engine/include/engine/steer.h`, `engine/src/steer.cpp`, namespace `engine::steer`): `Steer.toward` (the kept path while the goal moved at most 2 tiles, the straight step, the other axis, the search budget `searches_left`, the first route step and the kept `KEEP_STEPS` 8, the 20/40/80 tick wait after a failed search, `path_fails`, `blocked_ticks`) and `Steer.away`. Decisions only: what the world answers stays recorded context until E7/E9: each `_clear` answer, the route `find_path` found, the free neighbours (`away`), and each `try_move` (comes back as reaction `move:id,dx,dy,ok@before@after`). The walker's position and `move_at` are inputs; after a step they are not compared. Line: `steer|dice before|tick|searches before|searches after|mode|goal or from|radius|onto|walker before|context|result|walker after|reactions`; recorded for every creature and every 32nd body. Small creatures recording: 4,943 lines, 2.6 MB, 1,355 steers (21 searches, 3 failed, 224 kept paths, 12 away): 0 differ. Big recording: 102,429 lines, 58,216,067 bytes, SHA-256 `3a58a5a56418c66f18692b9795bb109fc76bcec4ba338cdc1f7b15a588929cc0`, 4,408 steers: 0 differ. `keep_range` (adventurers, E6) is not ported.
- **E5d, abilities** (in `engine/src/creature.cpp`, the `turn` of E5b now covers creatures with abilities): `AbilityHold` (a strike from the sky or a gaze being gathered: wait, then `rain_falls`, or the gaze lands if the target is alive, in range and in sight) and `Abilities.tick` over the seven kinds in `e.abilities` order, each ready one by its rule: fury (under half health, no fury on: once a life), gaze, charge, pounce, rain, rally, pull; `on_hit` and `bolt` kinds are skipped as in GD. Recorded context: each `has_los` answer in the order asked (`los`), the allies a rally reaches (`rally`, ids in order); the world's work comes back as reactions `rain_falls:id`, `apply:id,effect,ticks[,0,source]`, `charge:id,ok`, `pounce:id,ok`, `pull:id,x,y,steps` (the geometry of charge and pounce is the world's until E7/E9; their `ok` is recorded). The abilities' state (ready times, gaze, rain) is its own 14th field of the `turn` line, compared apart. The `ability` event emits stay in GD. A charge or pounce that fails un-freezes the mark so the rest of the turn is recorded. Small creatures recording: 10,155 lines, 8.5 MB, 1,620 ability turns (46 rains, 16 gazes, 26 rallies, 56 furies): 0 differ. Big recording: 114,692 lines, 76,637,560 bytes, SHA-256 `05db0ac958acc277a83fad6e1956ca68a1fbaeb04a826eb22e1ac96142956dbd`, 37,118 turns (every creature turn now): 0 differ.
- **E5e, asleep, idle or thinking** (`engine/include/engine/idle.h`, `engine/src/idle.cpp`, namespace `engine::idle`): `World._creature_dispatch` for a creature or soldier each tick: falls asleep (`_may_sleep`: no target, grudge, effect, gaze, rain, rested, every timer ready, not on loot; only when `sleeping`, no faction, no post, on its decision tick, and the zone quiet or nobody near), or is dormant (`_dormant`) and idles (`_idle`: once a second, 45 % a step of the wander, nested `try_move` as reaction `move:id,dx,dy,ok`), or goes on to its turn (E5b to E5d). Recorded context: whether loot lies under it and each `Senses.anyone_near` answer in the order asked. Guard posts are the `guard_post` flags of these tests and of the E5b `HoldPost` branch (no separate step was needed). Line: `idle|dice before|tick|ztick|zone step|decision steps|ticks per second|quiet|sleeping|creature|near answers|outcome|dice after|reactions`; the big recording writes every 8th creature's (all would be too many lines); the small scenes write all. Small creatures recording: 10,858 lines, 8.8 MB, 384 idle lines (64 sleep, 170 idle, 150 think): 0 differ. Big recording: 130,590 lines, 82,375,557 bytes, SHA-256 `78e25738c9ea7c1b48ac995d3cd474d0b8b2e33b83c643ec0ffbc51773d6bf14`, 15,898 idle lines: 0 differ. **E5 is done** (E5a to E5e).

- **G1** (33ef0e5f): the shop-item sort in `adventurers.gd` is price, then id. No tie occurred in the reference world: same world identical, no new reference.
- **G2**: all 91 dice calls of `sim/` (not the three map generators) go through `sim/dice.gd` (`between`, `unit`, `unit_between`, `normal`; each consumes the RNG exactly as the call it wraps). Same world (33,204 checkpoints identical), test_all at 0 failures. `chance` and `pick` were left out: every draw today is one of the four kinds above, and a `chance` would only wrap `unit(rng) < p`.
- **G2 fix** (aca166fd): `Dice` is a preloaded const like the project's other scripts, not a `class_name` (a fresh worktree, as `same_world.sh` builds, has no class cache).
- **G3**: `sim/dump.gd` (the 4.3 format: `tick`, `zone`, `body`, `event` lines), `sim/recorder.gd` (4.4: every `Combat.roll_melee` and `roll_shot` as `kind|dice before|attacker|defender|chance|result|dice after`, off in play: one flag test), `tools/dump_run.gd` (bench world, `DUMP_OUT`, `RECORD_OUT`, `TICKS`, `DUMP_EVERY`), test `test_dump_and_recording`. The bench world's 2,400 ticks give about 4,300 recorded blows and a 75,000-line dump. Same world.
- **E1, GDScript half**: 40 tables of `sim/data.gd` (every Dictionary and Array constant; the plan said 30), the outline's duel table (`outline.json`, `outline_meta.json`) and `world_spec.gd`'s `AREAS` are `content/*.json` (42 files); `data.gd`, `outline_table.gd` and `world_spec.gd` load them through `sim/content.gd` (`static var`, same names). Numbers: integers plain, fractions as written, a whole float as `{"$f": 3}` (Godot's JSON parser returns every number as a float; the C++ loader must read the same three forms). Comment lines that stood inside the tables are in `content/NOTES.md`. `tools/export_content.gd` is the one-time export; `build_outline.gd` now writes the JSON and `OutlineTable.rules_hash()` hashes `content/*.json` plus `combat.gd` (the outline's HASH note was kept quiet by recording the new hash). Same world identical (33,204), test_all at 0 failures, `test_content_files` checks every file is canonical. Loading takes about 30 ms at start. `test_outline_same_lives` (OPTIONAL, by name only) fails on the old tree too: not caused by this. Still to do for E1: the C++ loader and the two-engine hash test, after E0.
- **E0, the toolchain** (owner's yes, 2026-12-03, for godot-cpp, scons 4.11.1 and cmake 4.5.1): `engine/` is plain C++20 with no Godot headers (CMake: static library `argentao_engine` and the test program `engine_tests`); `native/` is the GDExtension, built with scons, compiling the engine's sources in and one class, `ArgentaoEngine` (`version()`). godot-cpp is the commit **327ba4aadfd28837d46d7524e8e69283b9af0c62** (master, 2026-12-03, zip from codeload.github.com), with the bindings **generated from Godot 4.7.2's own `extension_api.json`** (`godot --dump-extension-api`, in `native/api/`). Not in git: `.venv/` (scons, cmake), `native/godot-cpp/`, `native/api/`, `native/bin/`, `engine/build/`. `tools/build_native.sh [release]` does the whole build and writes `native/bin/argentao.gdextension`; `tools/native_test.sh` (called by `test_all.sh`) runs `engine_tests` and `tests/native_check.gd`, and says "skipped" when nothing is built. macOS arm64 built and run here; the Linux recipes (x86_64, arm64) are in the script, not run. Only the debug library is built so far. No `class_name` in anything the extension or the engine touches (preload consts only).
- **E1, C++ half**: `engine/` has a JSON reader and writer (`json.h`: integers, fractions and `{"$f": n}` as `sim/content.gd` reads and writes them, key order kept, Godot's 15-digit float format), `md5.h`, and `content.h` (loads a table or one of the 97 map files). `content_hash` (C++) and `tools/content_hash.gd` print the MD5 of each file's canonical text; `tools/native_test.sh` compares them: **140 tables and maps hash the same in both engines**, and `engine_tests` also checks that C++ writes seven content files byte for byte as they are on disk. The maps are loaded as data (JSON values); the engine's own map structure comes with E2 and E3.
- **E3, space**: `engine/` has `Space` (find_path, has_los, flow over per-zone tile flags: blocked, blocks sight, safe, exit) and `Grid` (the senses buckets: `near` and the candidates of `anyone_near`, same bucket order); `native/` exposes them as `ArgentaoSpace`. In GDScript the same names stay: `World.find_path`, `World.has_los`, `Towns.flow`, `Senses.near`, `Senses.anyone_near`, each using the native one when the extension is built and `ARGENTAO_NATIVE` is not `0`, else the old code, untouched (`GameMap.rev` and `native_flags()` hand maps over; the world's occupancy goes in as its own Dictionary). `tests/test_native.gd`: 1,000 random cases each against GDScript (find_path routes, has_los, 40 flow fields, near lists in order and anyone_near through moves, deaths and revivals): all equal. Same world identical (33,204) with the extension on, with the grid on, and with it off; test_all at 0 failures in all three. The engine is built with `-ffp-contract=off` (has_los uses float lerp; fused multiply-add would differ), exceptions on in the extension (the file readers throw). **Speed (tools/bench_compare.sh, bench world, 600 adventurers, 1,984 creatures, debug-built extension, old = pure GDScript):** townsfolk 170 to 108 µs a tick (1.6 times faster, from the flow fields); the p99 tick 3.0 to 2.7 ms; the average tick 1,540 to 1,500 µs (about 3%); the rest is the AI deciding in GDScript, which E4 on moves. find_path is called 0.2 times a tick here, has_los is cheap. **The grid in C++ gives no gain yet and is off by default** (`ARGENTAO_NATIVE_GRID=1` turns it on): every move of a body is mirrored across the boundary while bodies live in GDScript; it pays once bodies live in C++ (E2).
- **E2, first commit (zone layout and save loader)**: `engine/include/engine/{small_map,world}.h`, `engine/src/world.cpp`: `World` holds zones; each `Zone` keeps three parallel vectors in act order, `hot` (352 bytes), `warm` (2,328) and `cold` (408), plus an id to slot map and the asleep and dead lists (so not a full structure of arrays yet; hot is the only one the AI loop must walk). Map-like fields are insertion-ordered `SmallMap`s (8 inline, then heap). `load_save(root, save_json)` reads a save the GDScript game wrote (creatures and people from `content/npcs.json` plus the saved dict, adventurers from `character` + `mind`, the player as a normal body; timers made absolute from the zone's `saved_at`) and `dump(world)` writes the lines of 4.3. `tools/save_dump.gd` runs the bench world 300 ticks and writes its save and its dump; `tools/native_test.sh` feeds the save to `engine/build/load_dump` and diffs: 2,865 lines (600 adventurers, 2,167 creatures, the player, 96 zones, all with bags) equal on the first run. Second commit: `World::zone_order` keeps the save's zone order (the walk order; `zones` stays a name-sorted map for the dump; the game's own `JSON.stringify` sorts keys, so a loaded GDScript world walks sorted too, while tools/save_dump.gd writes the test save unsorted to prove the order is kept); ground piles and worked tiles are parsed (`Pile`, `Worked`, in order); move and attack delays come from `npcs.json` / `classes.json` plus the three constants of world.gd and data.gd (`ATTACK_DELAY`, `CREATURE_MIN_MOVE_DELAY`, `CREATURE_ATTACK_NORMAL`, named in `world.h`), checked against GDScript on every body (2,797 lines of delays and piles equal). **Dice**: `engine/include/engine/dice.h` ports Godot's RandomPCG (4.7.2 `core/math/random_pcg.*`, read as reference, not vendored) and the four draws of `sim/dice.gd` (`between`, `unit`, `unit_between`, `normal`, with Godot's float arithmetic); `tools/native_test.sh` compares results bit for bit and the state after every draw against GDScript, 5 seeds including negative and extreme ones, 5,000 draws each. Still strings: warm keys and activities (E4). The warm part is large because of 8 inline slots in eight maps; E4 will show which maps can shrink.
- **Commits of the Engine line (read from git, 2026-12-03):** G1 `33ef0e5f`, G2 `5d51387a` (+ fix `aca166fd`), G3 `25294432`, E1 GDScript half `f1971baa`, E0 `8dc9b8f6`, E1 C++ half `36859eb8`, E3 `29db7f5e`, E2 design proposal `4a80ed14`. **Stopped before E2's implementation, as told:** the proposal above waits for review.
- **E4, recording redo (before E4a)**: `sim/recorder.gd` now writes self-contained lines: `S|n|json` snapshots of what the combat formulas read of a body (class, race, family, level, skills, attributes, worn attributes, equipment, effects and powers, hit range, armour, mount, practice), then `melee`, `shot` (with ammo and pierce) and `shield` lines that name their snapshots (R2, R3 and R7 are in the current rules; `damage`, `effect`, `use`, `cast` and `respawn` lines come with E4b and E4c; respawn is proven by the same-world dump of the C++ zone, because its spot depends on the zone's occupancy, exits, safe tiles and players). `tools/record_small.gd` writes the committed small recording (`tests/data/e4_small.rec`, 337 KB, 2,451 lines: every class and race at levels 1 and 40, attacker and defender, against creatures and each other, melee, arrows, pierce and the shield). `tools/record_e4.sh` writes the big one (bench world seed 7, 2,400 ticks) into `export/recording/` (not committed), with `blows.meta` (commit, seed, ticks, lines, size, SHA-256). **Big recording of 2026-12-03:** made on the tree of the commit after merge `72a55363`, seed 7, 2,400 ticks, 9,667 lines, 3,890,356 bytes, SHA-256 `46697f521dea3315105c5d9dc227936b6319fec99fde82532e73638f41e16c62`. Also fixed in this commit: after SV3 `w.rng` is the dice of the zone in use, so `sim/dump.gd` writes `w.world_dice` on its first line (the C++ loader reads the world's own dice; the native test had started to differ). Same world identical (44,532 checkpoints), test_all at 0 failures.
- **E4a, combat formulas**: `engine/include/engine/combat.h`, `engine/src/combat.cpp`: `Body` (what the formulas read of a body), `Tables` (classes, items, races from `content/`), and `hit_chance`, `shot_chance`, `block_chance`, `attack_power`, `ranged_power`, `evasion_power`, `roll_melee`, `roll_shot` (absorb, bane, war cry, mount, unarmed and fists included) as pure functions over a `Dice`; every dice draw is its own statement, because C++ does not fix the order arguments are evaluated in. The constants that are not in `content/` (level gap, block, bane, war cry, fists, base attribute) are in `combat.h`. `engine/build/replay` replays a recording: the small committed one (2,451 lines: 1,280 melee, 640 shots, 250 shield tries) inside `tools/native_test.sh`, and the big one (9,667 lines: 4,374 melee, 426 shots, 27 shield tries) by `tools/record_e4.sh`: **0 differ in both**, on chance, result and dice state after (a corrupted result is caught). `tools/intern_dump.gd` and `engine/build/intern_dump` number the skills, effects and slots by the order of their content files in each engine; `native_test.sh` fails if one number differs (50 names equal). Not yet in C++: `damage`, effects and timers, death, the ground, respawn, items (E4b), spells (E4c).
- **E4b, first slice: effects and timers** (owner's scope for E4b, coordinator 2026-12-03: port `_damage` and `_kill` with an ordered list of reactions, no runtime hand-back; the reactions list is written with the damage slice). `engine/include/engine/effects.h`: `Table` (content/effects.json), `FxBody` (what the effect rules read and write of a body: hp, alive, hidden, hide_ready, shrug, control, last_turn, whether it sleeps, effects as absolute ticks, powers, sources), `due` (World._due, with the turns-open rule), `apply_effect` (steadied stops paralysis, shrug draws a die, control shortens harmful effects, damage-over-time powers stack, a longer run is not cut short) and `expire_effects` (regeneration, time-outs, paralysed gives steadied, Veil and R7's hide give the body back its sight, a hide's end starts its rest). Recording: `effect` and `expire` lines carry the body's state before and after as JSON; `engine/build/replay` checks result, state and dice. **Small recording** (1,787 lines, 346 KB): 131 effect applications (every effect on creatures and adventurers, with and without a shrug and a control factor, a steadied target, a turn open or not) and 180 expiries: 0 differ (a changed hp is caught). **Big recording of this commit**: 13,546 lines, 5,714,715 bytes, SHA-256 `1acff1d71ed8f3f1abeee472b98ec6bedfbb528070f8a9648d4ec05e60a54110`, 206 effects and 3,520 expiries replayed, 153 skipped (a poison, bleed or burn bites: that calls `_damage`, the next slice), 0 differ. Not yet: damage-over-time, `_damage`, `_kill`, ground, respawn, items.

- **E4b, second slice: damage and damage over time.** `engine::effects::damage(tick, target, source, dmg, owner_alive, reactions)` is `World._damage` up to (not including) `_kill`: wake, R7's ambush ×1.5 and the end of a hide, a meditation or a gate by a hit, `first_blow_tick`, `hurt_player`, last_hit, threat, the claim of a creature when its claimant is not alive, and the hp. It returns whether the target is at 0 hp; the caller then runs `_kill` (next slice). `tick_effects` replaces `expire_effects`: regeneration, the poison, bleed and burn bites (each calls `damage` with the effect's source, or the body itself when the source is gone; a bite that kills returns false and is skipped by the replay until `_kill` is ported), then the expiries. **No hand-back at run time:** everything `_damage` does to a body other than target and source is a **reaction**, listed in order in `reactions`; the recording writes them as `kind:args@dice before@dice after` after the `damage` line's results, and `replay` checks kind, order and args (and counts which kinds move the dice). Reactions of this slice (none draws dice; the E-step that ports each into C++ is in the last column):

  | reaction | args | what GDScript does | draws dice | ported by |
  |---|---|---|---|---|
  | `reputation` | source, -5 | `Events.change_reputation` | no | E5 (events) |
  | `renegade` | source | `Armies._turn_renegade`: side becomes `unsworn` (done in C++ on the body), army dropped, pardon wait, safe mode off, messages | no | E5 (armies) |
  | `betrayal` | source, target | `Group.leave` the source (group -1 done in C++), the team's members and the dissolved team, `Group.say`, and `Memory.note(m, source, -60)` for each other member | no | E6 (AI, groups) |
  | `memory_note` | target, source, -60 | `Memory.note(target, source, -60)` | no | E6 (AI memory) |

  Left for the `_kill` slice (they draw dice or write the world): `speak`, `count_kill`, `record_kill`, `faction_points`, `war_points`, `adventurer_dies`, `player_drops`. Replay compares the target's and source's whole state except the target's team (`group`), which the betrayal reaction owns. `sources before/after` of an `expire` list the bodies the target names (effect sources, claimant); "after" holds only those still named. **Small recording** (1,941 lines, 709 KB): + 100 hits (every reaction kind, ambush, a hidden/meditating/gating target, a claimed creature with and without a live claimant, self-damage, poison, bleed and burn bites by source, by self, with a claimant): 0 differ. **Big recording of this commit** (merged server-round `7df3fbf1`): 17,145 lines, 14,852,808 bytes, SHA-256 `f63e2a664a265832e1e9f4650ea2d522dfc1b554dca0bae4fafa97b325fb19d2`, 206 effects, 3,673 expiries (the 153 old skipped bites now replayed), 3,599 damage lines, 0 skipped, 0 differ. test_all 0 failures. Not yet: `_kill`, ground, respawn, items.
- **E4b, third slice: `_kill`, the creature branch.** `engine/include/engine/kill.h`, `engine/src/kill.cpp`: `kill::kill_creature(speech, dice, tick, turns_open, target, creature, killer, team, faction)` is World._kill for an npc: clears the target's effects, hp 0, dead, asleep (`_rest_dead`'s flag), respawn time (`due`), threat and claim cleared; rolls the gold, scales it by the killer's luck, rolls every drop in order, raises Luck (`try_raise_luck`), shares the experience with the teammates that are alive and near (`team`, filtered by the caller: the group's members in order), levels the killer and each teammate (`grant_xp`), and draws the killer's words (`speak`: one die for the line when an adventurer may speak; the 0.15 die for a kill word). The constants of sim/data.gd it reads are in `kill.h` (a wrong one shows in the replay). **Results, not callbacks:** `Result` holds the respawn tick, the ground deposits (World.drop_on_ground calls, in order: next slice builds the piles), the pile's owner and `owned_until`, the signature/boss drops found, and the ordered reactions. Recording: a `kill` line holds the creature's numbers, the target, killer and teammates before and after (`kill_state`: level, xp, gains, luck and practice, speak_ready, side, pardon), dice before/after, result, deposits and reactions; `replay` checks all of it and the dice. Reactions of `_kill` (none draws dice but `speak`, which C++ runs itself):

  | reaction | args | what GDScript does | draws dice | ported by |
  |---|---|---|---|---|
  | `remember_kill` | target, killer | `_remember_kill`: friends who both fought it +10 each way, the saved one +25 for the killer, the claimant -20 | no | E6 (AI memory) |
  | `count_kill` | player, creature | `Quests._count_kill` (a teammate who is a player too) | no | E5 (quests) |
  | `record_kill` | player, creature | `Quests._record_kill` (bestiary, quest progress; returns the xp bonus) and the bestiary's `found` list | no | E5 (quests) |
  | `faction_points` | player, creature | `_faction_points` (the war wallet) | no | E5 (factions) |
  | `reputation` | player, -25 | `Events.change_reputation` for killing one's own side (only reachable when a DoT kills it: a blow already made the striker a renegade) | no | E5 |
  | `grant_xp` | player, xp | the player's experience, plus `record_kill`'s bonus: replay does not compare a player killer's level, xp or gains | no | E5 (quests) |
  | `speak` | adventurer, situation (0 level, 1 kill), line | `speak` (text goes to the event list: E9) | yes, one `between`, done in C++ | done |

  Events (`_emit("death")`, the level lines) are not part of the result yet: they are the world's event list (E9). Death of an adventurer and of a player (`_adventurer_dies`, the player's drops and ghost) are still GDScript and have no line. **Small recording** (2,073 lines, 942 KB): 166 hits and 66 kills (an adventurer alone or with a teammate and the player near, a player killer, a renegade, a creature killed by another creature and by itself, killers one xp short of a level, luck from 0 to 33, a speaker and one who may not speak, creatures with and without gold and signature drops): 0 differ; a changed deposit is caught. **Big recording of this commit** (on 288e80a1): 17,733 lines, 15,949,753 bytes, SHA-256 `6b916eca12a42e8173fd9e49a01741115e27898cab4b0c88d88b5a31a243f833`, 588 kills, 74 speak reactions drawing dice: 0 differ. test_all 0 failures, same world identical (44,532). Not yet: the ground and the respawn (next), `use_item`.
- **E4b, fourth slice: the ground, the dead list and respawn.** `engine/include/engine/ground.h`, `engine/src/ground.cpp`, on the E2 `Zone` (`ground` piles in creation order, `Pile`): `ground::drop` (World.drop_on_ground: stack items, add gold, expires `tick + LOOT_TICKS`, a bag stays), `apply_kill` (a creature's deposits and the owner of its pile), `owned_by_other` (loot_owned_by_other), `sweep` (the once-a-second erase of expired piles, order kept; GDScript's loop is now `_sweep_ground`), `rest_dead` and `respawn_due` (the dead list, `dead_next` and the asleep set, in the list's order). `respawn::tick_respawn` is `_tick_respawn`: the body is reset (hp, mana, stamina, effects, delays, first blow, hurt player), placed on a free tile near home (`free_near`, scanning rings of radius 0 to 5, row by row) or, for an npc that may spawn anywhere (R4), on a random spot (`_random_spot`: up to 12 `between` draws over the zone's spawn tiles, a draw is refused when the tile is occupied or a player is within 6, and the tile becomes its home); no spot: try again in a second. **Context the world gives** (so the proof needs no map): the recording writes the 11×11 walkable window round the origin, the number of spawn tiles and, per draw, the tile, whether it was occupied and whether a player was near; C++ replays the draws (one `between` each, the dice must end equal) and takes occupancy from the record. Reactions of a respawn (strings `kind:id`, no dice): `switch_zone` (a player whose home is another zone), `senses_touch`, `restock` (adventurer; draws no dice in this slice): ported by E6/E5. `sim/recorder.gd` lines: `kill` now also holds the pile before and after and the dead list's size and `dead_next`; `respawn`, `due` (the dead list and each body's outcome; the respawn lines inside it come first), `sweep` (only when a pile goes) and `owned` (only a pile with an owner). **Small recording** (2,292 lines, 1.05 MB): 72 kills, 72 respawns (random spot and home), 2 due, 1 sweep, 132 owner checks (true and false): 0 differ; a changed dice, owner result, sweep or next respawn is caught. **Big recording of this commit** (on 4090a539): 32,514 lines, 18,077,402 bytes, SHA-256 `8ea50713376314576fcfb4f1505811de2c63875930e9f08240fa7a088fe3dda5`: 588 kills, 534 respawns, 498 due, 13,749 owner checks, 0 differ. test_all 0 failures, same world identical (44,532). The player's respawn (zone switch and the wake-up message), adventurer death and `Adventurers.restock` stay GDScript. Not yet: `use_item`.
- **E4b, fifth slice: `use_item`.** `engine/include/engine/items.h`, `engine/src/items.cpp`: `items::Table` (content/items.json, spells.json, classes.json; `spell_classes` is Combat.spell_classes: a list, or a word such as "common" or "casters" mapped through each class's `magic_group`, in the order of classes.json), `UseBody` (the effect fields plus the class, level, Magic skill, mana, stamina, `item_at`, learned and grandfathered spells and the bag), `after` (World._after: the zone's step, `_due` when it is 1) and `use_item`: refused for a dead body, an item not held, gear, a thrown weapon or one used too soon; a scroll is refused for a class the spell leaves out, a class with no mana, a spell under its gate (Magic and level, grandfathered spells pass) or one already known, else taught and used up; otherwise heal, mana, stamina (capped at the maximum), cures, and the item's effect through `apply_effect` (its shrug die included, `effect` ticks 600 unless the item says), the stack lowered. Messages (`_tell`, `_emit("heal")`) are events: E9. The recording writes a `use` line (state before and after, the zone step, the dice); the `effect` line of the effect the item applies comes first. **Small recording** (2,405 lines, 1.2 MB): 105 uses (potions, food with an effect, scrolls taught and refused for each reason, the gate at Magic 0 and 100, zone step 1 and 3, a dead body, an item not held): 0 differ. **Big recording of this commit** (on ea29ff7b): 32,883 lines, 18,553,359 bytes, SHA-256 `e5c69d9f7b3c42fc24d83190555916b2473b8b039cf51e230f739f5ccc4232df`, 369 uses: 0 differ. test_all 0 failures, same world identical (44,532). **E4b is done**; E4c (spells and techniques) is next, and the E4b reactions (reputation, renegade, betrayal, memory notes, remember_kill, quest counts, faction points, restock, senses) stay with E5/E6.

- **E4c, first slice: `try_cast` and the spells of one target (bolt, heal, cure).** `engine/include/engine/spells.h`, `engine/src/spells.cpp`: `spells::Table` (spells.json, creature_spells.json, the effects that block casting), `Body` (the effect state, the combat snapshot, mana, cooldowns, learned spells) and `cast`: alive, spell in the book, creatures' bolts on the shared cooldown, a character's known spell, the gate (Magic and level, grandfathered), a hold that blocks casting (`through_hold` cures), the spell's own cooldown or the shared one, mana (`mana_pct` too), then the kind: **bolt** (raw roll scaled by level and staff, physical = absorb, a character target = Resistance with its practice and blessed, a creature = half absorb and ward), **heal** (`heal_pct` or a roll; `_mend`), **cure** (ends effects, paralysis leaves steadied; refused with nothing to cure; its heal). Pay (mana, cooldown through `after`), end of stillness (meditation, hiding gives an ambush, a gate closes) and Magic practice are C++'s. The world around is recorded context: the aim (`none`, `self`, `other`: range, sight, the law, the town's peace) and the nested calls, `damage` and `apply_effect`, which stay on their own proven lines and come back as reactions with the dice before and after (`damage:target,dmg,alive@b@a`, `effect:target,name,ticks,power@b@a`); a heal on another also lists `memory_note` and `threat_drawn` (the fights it draws onto the healer: E5/E6). The `cast` line: `cast|dice before|tick|turns open|zone step|spell|aim|caster before|target before|dice after|result|caster after|target after|reactions`; the states after are taken just before the first nested call. Left for the next slices: hold, ward, aura, veil, area, revive, gate, technique (a spell with `sta`), event texts (E9). **Small recording** (3,867 lines, 4.6 MB): 1,177 casts, 354 that went off (bolts on creatures and characters, heals and cures on a friend and on self, creature bolts on resisting, warded and blessed characters), the rest refused for each gate: 0 differ. **Big recording** (37,172 lines, 28,861,762 bytes, SHA-256 `84eeabde2421f933a697ca08cc3bea36349433c6208912d1a73c9b97505b9df0`): 4,289 casts, 0 differ. same_world 44,532 identical; test_all: 0 failures except the Server line's `test_net_login_moves_old_hash` here (this worktree's native library lacks Argon2id, not rebuilt on purpose).
- **E4c, second slice: hold, ward, aura, veil.** Same `cast` line and core. **hold**: the effect on a foe (nested `effect`), then the blow-less `damage` (nested) and the threat (`threat_add`, a reaction: mana x 100, creatures and adventurers). **ward**: `effect` for the spell's effect and each of `effects`, the readied next blow as a reaction `next_blow:caster,what,until,ticks` (the caster's `next_blow` field belongs to E7). **aura**: one `effect` per body touched; who is in reach (the teammates, World._cast_aura) is recorded context: the replay takes the list from the line's effect reactions. **veil**: the `veiled` effect, then reaction `hide:id` (the hidden flag and the event are the world's). Small recording 5,244 lines (7.4 MB): 2,177 casts, 0 differ; big recording 37,196 lines, 28,913,352 bytes, SHA-256 `cc446604801dd6a71b63f68ed1cb8c88439e367b4050b5ef32ae4ba9cc03daf5`, 4,313 casts, 0 differ. test_all 0 failures, same_world 44,532 identical. Left: area, revive, gate, technique.
- **E4c, third slice: area, revive, gate, technique. E4c is done.** **area** (Hailfall): the world chooses who is struck (reach, sight, the law, friends and teammates left out: context); the `cast` line then carries a JSON array of bodies before and after (aim `area`, the after of each taken at its own hit); each one takes a roll, the resist or half-absorb-and-ward of a bolt, a nested `damage` and, alive, the effect chance die and a nested `effect`. **revive**: the ghost the world found is the target; the cast pays, practises and lists `resurrect:id,share` (resurrect itself, walkable tile and zone lists, is E7). **gate**: only a player, not a ghost, not with the Relic, calm for 10 s (`last_fight`); sets `gate_at`; the trip home is the world's. **technique** (spells with `sta`): refusals (creatures only, not hurt, nothing to shake off, already running, too hurt, too tired), health and stamina paid, own cooldown, end of stillness, cure, effect on self or on the held creature (nested `effect` + blow-less `damage`), heal share, readied blow as `next_blow:id,what,until`. Small recording 4,975 lines (7.0 MB; the earlier cast scenes slimmed): 1,841 casts, 0 differ; big recording 37,246 lines, 29,664,235 bytes, SHA-256 `ef039eb584c3cf1c0f02f12769fd1e2d9618287bf7395fbd7b82e04a9aef0894`, 4,363 casts, 0 differ. test_all 0 failures, same_world 44,532 identical. What stays as reactions (E5 to E9): memory notes and threat from heals, `threat_add`, `next_blow` and `hide` fields, `resurrect`, the gate's trip home, event texts.
