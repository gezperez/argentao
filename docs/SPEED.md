# Speed: making the world cheap to run

Written 2026-12-01, against commit `cec7279` (FIXES F3). A plan for the
implementing session. S0 to S7c are built since (see "Where it stands").

**The goal.** The whole world runs 20 times a second in GDScript on one
core. Today a tick costs about 19.9 ms of the 50 ms there are, and it grows
with every zone and adventurer added. This plan brings it under 5 ms with
the rules unchanged, then under 2 ms, so the world can grow several times
over.

**How it relates to the other plans.**

- `docs/FIXES.md` steps P1 to P7 come first. This plan starts where they
  end and assumes P7 (the grid kept up to date) is built.
- Step S5 here replaces step A7 (tiers) of `docs/AI.md`.

## Where it stands (2026-12-03)

The Speed session is finished and archived. The project is in a wrap-up
round; the owner plans the next one.

**Done:**
- S0 measure honestly (`fff1ccfd`), S1 the player's zone first
  (`198d5f33`), S2 timers as ticks (`ff5b423d`), S3 awake lists
  (`5b8c9e64`), S4 typed hot paths (`ec855f38`), S5 far zones at a quarter
  rate (`7ab3b7a0`).
- S6 cheaper decisions, points 1 to 3 (`bc67ee61`); point 4 tried and not
  kept (`e4abd0d8`).
- S7 the outline: built off (`0b4794cb`), calibrated (`62ba91a6`),
  switched on (`e04b2c79`). `World.outline_on` is true on `main`.
- S7b far zones only when asked (`50bc0f2a`).
- S7c point 1, changed zones only at an autosave (`32ca021b`); points 2
  and 3, far zones sleep as their records (`99e9423c`, with the Maps
  line's `41a9d3cf`).
- A fix after: outline sessions that end mid-fight log out on time
  (`e197637c`).
- The tick on the evening world: about 1.5 to 2.7 ms with the outline on
  (target was under 2 ms; the range is machine load).

**Superseded 2026-12-03 by `docs/ENGINE.md`** (the whole simulation in
C++): S8 is dropped (the port replaces that code), S9 is ENGINE E3, S10 is
ENGINE E0 to E11. S5 and S7 (the quarter rate and the outline) may be
retired once the compiled engine is measured (ENGINE 7.3). The list below
is kept for the history.

**Next steps, in order:**
1. Rebuild the outline table: done (`b81aea9b`, 2,360 entries, its hash
   matches `sim/data.gd` and `sim/combat.gd`), in `main` since 92802928.
   Rebuild again whenever the rules change.
2. Then calibrate "same lives" again (`test_outline_same_lives`, optional,
   about a quarter of an hour). It failed after CLASSES C0 and ITEMS I8
   changed the full rules (see S7b). Waits on step 1.
3. S8 small things. The owner's call: profiling puts them under a third
   of their target.
4. S9 compiled inner loops, then S10. Both need the owner's yes
   (downloads and a build step).
5. Left from S7c point 4: start-up still builds the whole world; far zones
   start as records only if the outline learns to work on records and
   `maps/world.json` carries a map header (Maps line's files). Not
   planned yet.

**Open questions for the owner:**
1. S8: build it now, or leave it until the world needs the time?
2. S9: may the session download `scons` and the `godot-cpp` sources and
   add a build step per platform? Or not until the world holds several
   thousand characters?
3. S10: is it wanted at all? If so, C++ or C# (section 3, S10 point 1)?
   And should its point 3 (each zone its own dice and event list, in
   GDScript) be built first, alone?
4. If "same lives" misses its limits after the rebuild: calibrate the
   outline again, or accept wider limits (gold is already within 30% or
   1,500)?
5. S7c point 4 (start-up that does not grow with the world): worth a step
   of its own, shared with the Maps line?

## 0. Rules for the implementer

- Read `docs/PLAN.md` sections 2 and 3.3 and `docs/FIXES.md` section 0
  first. All of it holds here: find functions by name, one step one
  commit, commit only when the owner says, never push unasked.
- **Every step ends with three proofs:** `tools/test_all.sh` at 0
  failures; the bench, twice on the change and twice on the commit before
  it, alternating; and the step's own test, written before the change
  where the step says so.
- **"Same world" steps** must leave every body's zone, tile, health and
  target identical after 2,400 ticks of the bench world (`tools/same_world.sh`,
  if it exists by then; else as A4 and A5 did).
- **"The dice change" steps** make seeded worlds differ from before. That
  is accepted. Say so in the commit.
- **Stop and ask the owner** before S9 and S10 (S5 and S7 were agreed on
  2026-12-01): each changes
  what the game does, or needs software downloaded.
- If a step's gain, measured, is under a third of what this file expects,
  stop and report before going on. The later steps are sized on the
  earlier ones.

## 1. What was measured

All on the bench world (seed 7): 82 zones, 600 adventurers, 1,850
creatures, 41 soldiers, 132 townsfolk. Machine: 10 cores.

### 1.1 Where a tick goes

See `docs/FIXES.md` section 1. In short: adventurers 8.0 ms, creatures
that think 3.3, idle creatures 2.5, the grid rebuild 2.6, every body's
timers about 2.5, townsfolk 0.7.

### 1.2 Almost nothing happens near the player

Zones by how many exits they are from the player's:

| Exits away | Zones | Bodies |
|---|---|---|
| 0 (the player's) | 1 | 50 |
| 1 | 1 | 68 |
| 2 | 3 | 111 |
| 3 | 5 | 171 |
| 4 or more | 72 | 2,224 |

**95% of the bodies are two or more exits away.** All of them run at the
same rate as the zone on screen.

### 1.3 Most creatures have nothing to do

Of about 1,360 living creatures at any moment:

- 197 are busy (a target, a grudge, an effect, or hurt).
- 305 are idle with a character near enough to matter.
- **856 are idle with no character anywhere near.**

About 490 more are dead and waiting to come back. Each of these 1,350
bodies is still visited every tick.

### 1.4 Events nobody reads

The world emits 31.5 events a tick. 0.35 of them are in the player's
zone. The view throws the rest away (`_drain_events` in `view/main.gd`),
after each has been built as a dictionary, often with a formatted text.

### 1.5 GDScript, measured on this machine

| Test | Result |
|---|---|
| Three timers counted down per body, untyped code | 277 ns a body |
| The same, typed (`e: Entity`) | 235 ns |
| One "is it ready yet" comparison per body | 55 ns |
| The same loop on plain number arrays (`PackedInt32Array`) | 67 ns against 175 for objects |
| 8 threads working on 8 separate sets of objects | **0.39 times** the speed of one thread |
| 8 threads working on 8 separate number arrays | 5.9 times the speed of one |

Two conclusions that shape the plan:

- **Threads make object code slower.** Our bodies are objects
  (`sim/entity.gd`), so "one zone per core" in GDScript would lose time.
  Threads pay only on plain number arrays or in compiled code (S9, S10).
- **Not doing the work beats doing it faster.** A comparison is five
  times cheaper than a countdown; not visiting the body is free.

### 1.6 Tools on this machine

`clang` and Xcode are installed. `scons`, `cmake`, `cargo` and `dotnet`
are not, and Godot is the standard build, not the .NET one. Compiled code
(S9, S10) therefore needs downloads, which need the owner's OK.

## 2. Targets

| After | Average tick (bench world) | What it buys |
|---|---|---|
| FIXES P1 to P7 | about 15 ms | Back under budget |
| S1 to S4 | about 10 ms | Idle bodies cost nothing |
| S5 | about 4 ms | Far zones at a quarter rate |
| S6 | about 3.5 ms | Cheaper decisions |
| S7 | about 1.5 to 2 ms, **and no longer growing with the world** | Far zones in outline |
| S8 to S10 | under 1 ms, or ten times the population | Only if the game needs it |

These are estimates from the measurements above, not promises. Each step
states its own expected gain; the Bench log records what it really gave.

The player's own zone must stay under 2 ms a tick throughout, so a frame
never waits on it.

## 3. Steps

### S0. Measure honestly

*No gain. Do it first: every later number depends on it.*

1. **Bench without the profiler.** With `w.profile` on, every body costs
   two clock reads and a dictionary write. Add `BENCH_PROFILE=0` to
   `tools/ai_bench.gd`: same run with `w.profile` left false. Print both
   averages when run without it set (run the measure loop twice: 2,400
   ticks profiled, then 2,400 not). Budgets apply to the unprofiled one.
2. **Three seeds in one command.** `BENCH_SEEDS=7,8,9` runs each and
   prints the three averages and their median.
3. **Fail on the 99th, not the worst.** The worst tick is machine noise
   (99 ms one run, 26 ms the next, same code). Budget the average and the
   99th percentile.
4. **Two more worlds**, chosen by `BENCH_WORLD`:
   - `quiet`: `online_peak` 100, hour 4.0. Shows what an empty night
     costs.
   - `big`: every zone added twice under a second name (`<name>_b`, with
     its exits pointing at the `_b` copies), `online_peak` 1,200. Shows
     how the cost grows. If doubling zones is awkward, document why and
     use `online_peak` 1,200 alone.
5. **The player's zone on its own line**: time `_step_zone` for the
   player's zone separately (`prof["zone_player"]`).
6. Record all of it in the Bench log before any other step.

### S1. The player's zone first; far events not built

*Expected: 0.2 to 0.4 ms, and a more responsive game. The dice change.*

1. **Order.** `World.step_begin` sets `_pending = zones.keys()`: the
   player's zone runs wherever it happens to sit in that list, and the
   view spreads a tick over several frames (`step_some(FRAME_SLICE_US)`).
   So a key press can wait several frames for its zone. Build the list
   as: the player's zone, then the zones its exits lead to, then the rest
   in their usual order.
2. **Events.** New field `World.far_events := true`. In `World._emit`,
   when it is false and the event's zone is not the player's and
   `data.get("global", false)` is false, return without appending.
   `view/main.gd` sets it false after creating the world; tests and tools
   keep the default.
3. **The texts.** Hits and misses are 23 of the 31.5 events a tick. Find
   where `"hit"` and `"miss"` are emitted. If the dictionary or a text is
   built before `_emit` is called, wrap that in `if far_events or
   map.name == player.zone:` (add a small helper `_heard() -> bool`). Do
   the same for `"heal"`, `"shot"`, `"spell"`, `"effect"`, `"effect_end"`.
4. Check every test and tool that reads `w.events` still passes (they
   use the default, so they should).

Test: a world with `far_events` false, a fight in another zone for 200
ticks: `w.events` holds nothing from that zone, and the fight ends the
same as with it true (same world apart from the list).

**Built 2026-12-01.** About 0.1 ms saved (12.98 against 13.08 ms,
alternated twice): under the 0.2 to 0.4 expected, above a third of it.
`_emit` drops far events; fourteen emits of hits, misses, heals, shots,
spells and effects are wrapped in `_heard()` so their dictionaries are not
built. The bench now sets `far_events` false, as the game does (checked
with `in`, so it still runs on older commits). Test `test_far_events`.

### S2. Timers as "ready at tick N"

*Expected by itself: about 0.5 ms. It is what makes S3 and S5 possible.
Same world, if done exactly.*

Today each body has countdowns (`move_cd`, `attack_cd`, `cast_cd`,
`item_cd`, `respawn_in`, and ticks left per effect) that `_step_zone`
decrements every tick. A body with every countdown at zero is still
visited to find that out.

1. **Fields.** In `sim/entity.gd` replace the four cooldowns with
   `move_at`, `attack_at`, `cast_at`, `item_at`: the tick from which the
   body may act again. Ready means `w.tick >= e.move_at`.
2. **Every use changes** (about 190 uses in 17 files, tests and the
   robot included; search each name):
   - `e.move_cd > 0` becomes `w.tick < e.move_at`.
   - `e.move_cd == 0` becomes `w.tick >= e.move_at`.
   - `e.move_cd = n` becomes `e.move_at = w.tick + n`.
   - `e.move_cd = 0` (tests do this to act at once) becomes `e.move_at =
     0`.
   - Where a file has no `w` (the entity itself, `combat.gd`), pass the
     tick in.
3. **Exactness.** Today a countdown set to `n` during tick `T` reads zero
   on the body's turn at tick `T + n`. `move_at = T + n` gives the same.
   The one case that differs: a countdown set on a body by *another*
   body later in the same tick's loop was decremented one tick later than
   one set earlier. Search for places that set another body's cooldown (a
   stun, a pull, a charge) and note in the commit whether any exists; if
   so the dice change, which is accepted.
4. **The view** reads cooldowns for the quick-slot dimming and bars. Give
   `World` small helpers (`cooldown_left(e, "move") -> int`) and use them
   there.
5. **Saves.** Keep the save format: write `max(0, at - tick)` under the
   old key, and on load set `at = tick + saved`. Old saves then load
   unchanged. Add a save test: save mid-cooldown, load, the body is ready
   at the same tick.
6. **Effects.** `e.effects[name]` holds ticks left, counted down in
   `_tick_effects`. Change it to the tick the effect ends. `_tick_effects`
   then only: bites once a second for damage over time, mends for
   `regen` effects, and ends those whose tick has come (same events, same
   follow-ups such as `steadied`). `apply_effect`, the cures, the sheet
   and HUD lines and the saves change as in points 2, 4 and 5.
7. **Respawn.** `respawn_in` becomes `respawn_at`. Each zone record keeps
   a list `z["dead"]` of ids waiting. `_step_zone` no longer visits the
   dead in its main loop: once a second it walks `z["dead"]` and calls
   `_tick_respawn` for those due (which no longer counts down). The
   player's respawn stays in `step_begin`. A ghost's `move_at` needs no
   ticking any more.
8. **Per-second work by crossing, not by modulo.** `_step_zone` uses
   `tick % TICKS_PER_SECOND == 0`, `tick % REGEN_INTERVAL == 0` and
   `tick % (REGEN_INTERVAL / 4) == 0`. Keep on each zone record the tick
   it last ran (`z["last"]`). Replace each test with "a boundary was
   crossed since `z["last"]`": `tick / N != last / N`. While zones run
   every tick this is the same thing; S5 needs it.

Tests: everything existing; the save tests of point 5; a check that after
this step `_step_zone` contains no countdown.

**Built 2026-12-01. Same world** (31,476 body-checkpoints identical over
2,400 ticks). **No measurable gain** (13.65 to 13.96 ms against 13.7 on
the clean runs; the file expected 0.5): the body is still visited, and
keeping the world the same costs a mark per visit. Different from the
file:
- Exactness needed more than the file said. A timer set on a body whose
  turn this tick has not come yet (a swap, a spell's effect, a death)
  once ran one tick sooner; and a body that changes zone into one not yet
  stepped was stepped twice and counted down twice. Each body keeps
  `last_turn`; `World._due(e, n)` takes a tick off when its turn is still
  to come (only while a tick is under way, `_turns_open`), and
  `_extra_turn` brings every timer a tick nearer on a second visit.
- Point 7 (a per-zone list of the dead, walked once a second) is left to
  S3: respawning once a second, or anywhere but in the body's own turn,
  would change the world. The dead stay in the loop and compare
  `tick >= respawn_at`.
- Saves keep the old keys as ticks left; the player's tick is restored
  before the player loads. `test_save_timers` (written first, passing on
  the old code too) and the busy save test compare timers as ticks left.
- Effects hold the tick they end at; `has_effect` is `effects.has`. The
  view reads `cooldown_left` and `effect_left`.

### S3. Awake lists: idle bodies are not visited at all

*Expected: 2 to 3 ms. The dice change (creatures out of sight stop
wandering).*

After S2 an idle creature with no character near needs nothing: no
timers, no regeneration (it is at full health), no thought. So do not
loop over it.

1. **The list.** Each zone record gets `z["awake"]`, a dictionary of ids
   (insertion order is the stepping order; never iterate it in any other
   order). `_step_zone` loops over `z["awake"].keys()` only.
2. **Always awake:** the player, every adventurer (alive or ghost), every
   townsfolk, every soldier (41 of them: not worth the care), anything
   with `guard_post`.
3. **A creature is awake while any of these holds:** it has a target, a
   grudge (`threat`), an effect, a gaze or rain under way, less than full
   health, a timer still running, or a character or enemy soldier within
   its reach (the test `Senses.anyone_near` makes today).
4. **Going to sleep.** At its own decision tick, a creature for which
   none of point 3 holds is removed from `awake`. Never mid-tick from
   another body's turn.
5. **Waking.** One function `World.wake(e)`: adds the id if alive and in
   this zone. Call it from:
   - `_damage` (the one struck), `apply_effect` (the one affected),
     `_set_target` and wherever `threat` is added to.
   - `_tick_respawn` and `_place` (a new or returning body is awake until
     its first decision says otherwise).
   - **A character changing bucket.** In `Senses.moved` (FIXES P7), when
     a character or soldier enters a new bucket: wake every creature in
     the buckets within `R` rings of it, where `R` is the rings
     `anyone_near` would use for the largest `aggro_range` in the zone
     (work it out once per zone, keep it on the grid record).
   - A body arriving in the zone (`move_to_zone`, `travel`, a login):
     the same wake-around as a bucket change.
6. **Sleeping creatures do not wander.** Nobody is near to see it. They
   stand where they were. (Awake idle creatures still wander by
   `creature_wander`.) `World._idle` and `World._dormant` go: the
   decision of point 4 replaces them.
7. **Saves.** `awake` is not saved. After a load every body is awake;
   the lists settle within one decision round.
8. **The safety test, written first.** A debug check
   `World.check_awake()`: for every creature not in `awake`, assert that
   point 3 is false, measuring "within reach" by true distance
   (`aggro_range`), not buckets. Run it every 20 ticks through 2,400
   ticks of the bench world: zero failures. Keep it as a rule test on a
   600-tick world.
9. **A behaviour test:** a sleeping wolf; an adventurer walks toward it
   from 30 tiles; the wolf has a target no later than it would have with
   every body awake (run both, compare the tick).

**Built 2026-12-01.** About 2.4 ms saved (12.02 / 11.18 ms against 14.06 /
14.02, alternated twice); creatures 4.7 to 3.2 ms. Different from the file:
- A set of sleepers (`z["asleep"]`) in place of an awake list: the loop
  skips the ids in it. Every body added to a zone in any way is awake
  without a hook; waking is one erase.
- `_dormant` and `_idle` stay, for an awake creature with nothing to do
  between its decisions (it wanders cheaply instead of thinking every
  tick); at its decision tick with nothing on it and nobody near, it
  falls asleep instead.
- Waking round a character is in `Entity._regrid` (P7 made the setter
  the single place a body changes bucket): two rings, creatures and
  beasts. A hit (`_damage`) and an effect (`apply_effect`) wake too;
  threat and targets are only ever added to bodies already awake.
- The dead wait in `z["dead"]`, out of the loop, checked when the next
  is due (S2's point 7, done here).
- **Sleep is saved** (sorted ids, and the dead in their order) against
  point 7 of this step: without it a loaded world parts from the saved
  one, which `test_sessions`, `test_persistent_world` and
  `test_save_busy_world` require it not to.
- Tests: `test_awake` (written first; `check_awake` every 20 ticks over
  600), `test_sleeper_wakes`; both fail when the wake on moving is
  removed. `tools/check_awake.gd` runs it over 2,400 ticks of the bench
  world: 0 wrong. `test_dormant` now expects a sleeper to stand still.

### S4. Typed code in the hot paths

*Expected: 10 to 15% of whatever GDScript time is left. Same world.*

Measured: typed property access is about 15% faster. Almost every
function in `sim/ai/` takes untyped `w, e`.

1. `sim/ai/*.gd` and the actions may not preload `sim/world.gd` (it
   would be circular), so `w` stays untyped. But `e` can be typed: add
   `const Entity = preload("res://sim/entity.gd")` and write `e: Entity`,
   `c: Entity`, `t: Entity` in signatures and loops. Check first that
   `entity.gd` preloads nothing from `sim/ai/`.
2. Type the locals in the hottest functions: `Senses.near`, `Senses.look`,
   `Reasoner.decide`, `_walk_profile`, `Fight.tick`, `Steer.toward`,
   `World._step_zone`, `_choose_target`, `try_move`, `find_path`.
3. Type the arrays that hold bodies where they are created
   (`Array[Entity]`), unless that forces a copy on a hot path.
4. Turn on the editor warning for untyped declarations in those files if
   it can be set per file; otherwise leave a comment at the top of each.

Do this after S3 so it is measured on the code that is left.

**Built 2026-12-01. Same world.** About 0.1 to 0.2 ms (12.48 / 12.70 ms
against 12.69 / 12.65 on the quieter rounds), under a third of what this
file expected. `e: Entity` in the signatures of `Senses.look` and
`anyone_near`, `Reasoner.decide` and `_walk_profile`, `Steer.toward`,
`Fight.tick`, `World._choose_target`, `try_move`, `find_path`; typed loop
variables in `Senses.near`, `look` and `_step_zone`; typed body locals in
`Fight.tick`, `look` and `_choose_target`. The time left is mostly in
calls (`Callable`s, dictionary reads), not property access. Godot sets the
untyped-declaration warning per project, so each file says so at the top.

### S5. Far zones at a quarter of the rate

*Expected: the tick falls to about a third (about 10 ms to about 4).
Owner's OK needed: far fights are resolved in coarser steps. The dice
change. Replaces `docs/AI.md` step A7.*

95% of the bodies are two or more exits from the player. Run their zones
every fourth tick.

1. **Tiers.** Each zone record gets `z["tier"]`: 0 for the player's zone
   and every zone one exit from it; 1 for the rest. Work them out (a walk
   over `map.exits`, 82 zones) when the world is built and whenever the
   player changes zone. Constants in `sim/data.gd`: `FAR_EVERY := 4`,
   `NEAR_EXITS := 1`.
2. **Which zones run.** In `step_begin`, `_pending` holds the tier 0
   zones, then each tier 1 zone whose turn it is: `(tick + index) %
   FAR_EVERY == 0`, where `index` is the zone's position in a fixed list
   made once (so a quarter of the far zones run each tick, evenly).
3. **A zone's own clock.** This is the trap of the step. Many places
   stagger work by `(tick + e.id) % N`. In a zone that runs only when
   `tick % 4` has one value, some ids would never match and those bodies
   would never decide. Give each zone a count of its own steps,
   `z["steps"]`, held in a world field `ztick` while the zone is in use
   (set by `_use_zone` or at the top of `_step_zone`). Replace every
   staggering test in `sim/` (search `tick +` and `tick %`; about ten
   places: `Reasoner._think_adventurer`, `_choose_target`, the creature's
   sleep decision of S3, `Group.update`'s caller, P4 and P5 of FIXES)
   with `ztick` in place of `tick`. **Durations and "ready at" times stay
   on `tick`.** Only "whose turn is it" moves to `ztick`.
4. **How often minds decide.** `decision_ticks()` today is 10 near the
   player and 20 elsewhere, in ticks. In zone steps: 10 at tier 0, 5 at
   tier 1 (5 steps of 4 ticks is the same 20 ticks). Rename it
   `decision_steps()`.
5. **Per-second work** already goes by crossings (S2 point 8). Where one
   step can now cross a boundary it could not before (none do at
   `FAR_EVERY` 4 with periods of 10, 20 and 40 ticks, but write it for
   the general case): apply the work once per boundary crossed.
6. **Acting late must not slow fights.** A body ready at tick 101 in a
   zone that next runs at tick 104 acts 3 ticks late. If its next
   readiness were counted from 104, far fights would run about 9% slow.
   When a body acts, count the next delay from when it *became* ready,
   not from now, but never more than one zone step back:
   `next_at = maxi(old_at, tick - FAR_EVERY + 1) + delay`. Put this in
   one helper used wherever an `_at` field is set after acting (attacks,
   casts, shots, moves, items). At tier 0 it changes nothing.
7. **Movement.** A body moves at most one tile per zone step, so
   anything with a move delay under 4 ticks is slower in far zones. List
   which bodies that is (mounted adventurers, perhaps) in the commit. If
   it matters, let a far body take up to `FAR_EVERY / delay` steps in
   one turn; otherwise accept it.
8. **Path searches** stay 8 per zone step.
9. **Crossing between tiers.** A body that walks from a tier 1 zone into
   a tier 0 one simply runs more often. Nothing to convert: its timers
   are ticks.
10. **When the player travels**, tiers are worked out again at once. A
    zone that just became tier 0 runs from the next tick.
11. **Tests, the first two written before the change:**
    - *Fairness.* 200 duels of a level 10 warrior against a wolf at tier
      0 and 200 at tier 1 (same seeds): win rate within 3 points, mean
      length within 10%.
    - *Progress.* 20 adventurers hunting for 12,000 ticks in a tier 0
      zone and the same in a tier 1 zone: experience gained within 10%,
      deaths within 2 of each other.
    - *Nobody starves.* In a tier 1 zone over 400 ticks every living
      adventurer decides at least 3 times and every awake creature at
      least once.
    - *Arrival.* The player walks into a tier 1 zone mid-fight: the fight
      goes on, nobody jumps tile, no timer is negative.
12. Update `docs/AI.md` A7 to point here.

**Built 2026-12-01.** About 6 ms saved: the tick about halves (6.52 / 8.28
ms against 14.96 / 12.84, alternated twice, on a loaded machine); the file
hoped for a third. Adventurers and creatures each take about half the
time. Different from the file, or not foreseen:
- **Acting late, three cases, not one.** The file's rule (count from when
  the body became ready, at most one zone step back) gives every body
  that was ready *before* the step a full step's head start, every time.
  Roaming adventurers then moved a quarter more often than near ones.
  `World._after`: a body ready within this step counts from that tick (a
  late blow, the file's case); one ready before it counts from the
  step's first tick for blows, spells and items (held back by the step),
  and from its middle for steps taken after waiting by choice.
- **Chances a tick.** Roaming (5% a tick) and a creature's wandering (3%)
  are rolled once per call: `World.per_step(p)` makes them a chance over
  the ticks one step covers. Without it far adventurers moved half as much
  and gained a quarter less experience.
- **Decisions:** the player's zone decides every 10 ticks, its neighbours
  every 20 (as before), far zones every 5 of their steps (20 ticks).
- **Saves keep the zone's clock** (`steps`, `last`) and timers *signed*
  ("ready 2 ticks ago" is -2): the acting-late rule reads that history, so
  without it a loaded world parted from the saved one. A grid filled
  afresh after a load no longer wakes sleepers (only a real move or an
  arrival does), for the same reason.
- **The tests:** fairness clears both fields so only the duellists draw
  on the dice (200 duels, 49 ticks either way); progress sums three seeds
  (one seed alone differs by 10% with every zone running every tick).
  Also `test_far_nobody_starves` and `test_far_arrival`; bodies count
  their decisions (`decisions`, not saved).
- **Point 7, movement:** creatures step every 6 ticks at the quickest,
  so none is slowed. Rogues and assassins (3 ticks a step) and mounted
  characters (2 to 3) take at most one step per far-zone step: a quarter
  to a half slower in far zones. Accepted.
- Tiers are worked out again at the next tick's start after the player
  changes zone (`_work_tiers`, from `_zone_order`); a zone becoming near
  runs from that tick.
- **Later (2026-12-03): one prey for two.** `test_far_progress` came to
  fail every run (far 14% behind). Measured over nine seeds: far 10%
  behind near, but 2.5% with every zone running every tick. The cause:
  a far zone's adventurers decide in 5 phases (every 5 steps) where a
  neighbour's decide in 20, so several pick at once, and nearest prey is
  the same creature for neighbours (286 same-moment picks against 25 in
  a near zone). All but one walk there for nothing and turn back at the
  first blow's claim. Now prey is a creature no friendly character in
  sight is already going for (teammates excepted; `Senses.look`): one
  after another, even within a step, each sees the earlier ones' choice.
  Six seeds: far 3.5% behind (2.5% with every zone every tick before);
  near zones about 1% less experience, from fewer wasted walks.

### S6. Cheaper decisions

*Expected: about 0.5 ms after S5 (it was about 1.5 before). Same world.
Closes known problem 19.*

1. **Whole packages skipped.** `Reasoner.decide` walks every option of
   every package. Eight of them are for teams and start with the
   `follower` or `in_team` input. Add an optional gate per package in
   `Profiles`: `GATES := {"team": "in_team"}`. When compiling, mark each
   option with its package's gate; in `decide`, work each gate out once
   and skip its options when it is off. (An option outside the team
   package that uses `["in_team", "not"]` is untouched.)
2. **Shared inputs once.** `foes_on_me`, `hp_share`, `fighting`,
   `follower`, `holding` are each asked by several options. Give the
   compiled table, per consideration, a cache slot number for inputs
   marked "pure" in a list in `inputs.gd`; in `decide`, keep a small
   array of answers for this decision and ask each pure input once. Not
   pure: anything that rolls dice (`party_or_loyal`) or writes into the
   percept (`brave`, `focus_valid`, `invite_candidate`).
3. **Creatures without Callables.** `Reasoner._walk_profile` calls each
   input and action through a `Callable`. For the `"beast"` profile write
   the same walk by hand in one function (`_creature_turn(w, e, t)`):
   plain `if`s in the table's order, calling the action files directly.
   The table stays in `Profiles` as the description, and a test proves
   the two agree: 2,400 ticks of the bench world through the table walk
   and through the hand-written one end in the same world. Townsfolk the
   same way if the bench shows it is worth it.
4. **The look.** After FIXES P6, measure again. If `Senses.look` is still
   over half of a decision, split it: the cheap part every decision
   (foes on me, my target), the full scan (prey, ally in trouble,
   enemies, piles) every second decision unless the cheap part found
   something.

**Built 2026-12-02 (points 1 to 3). Same world.** About 0.25 ms (6.41 /
6.35 ms against 6.60 / 6.65), under the 0.5 expected but above a third.
Nearly all from the creatures' hand-written walk (`_creature_turn`;
creatures 1.52 to 1.34 ms; `test_creature_turn` fails when one of its
lines is broken). Different from the file:
- The gate is per option, not per package: "assist" sits in the team
  package but needs no team. An option is skipped when the body has no
  team and its first consideration is `follower` or `in_team` switched on
  (it would score 0 there, before any input with a side effect).
- Pure inputs asked once: `foes_on_me`, `hp_share`, `fighting`,
  `follower`, `holding`, `in_team`. Neither this nor the gate shows in
  the bench.
- **Point 4 tried and not kept (2026-12-02, the owner said build it if
  fine).** The look is 60% of a decision (1.09 of 1.83 ms a tick). Built
  as asked: the full scan every second decision; between, only who fights
  it (`foes_now`, checked equal to the full look's foes), the rest reused
  from the last scan by id. It was slower: `a:decide` 1.69 / 1.70 ms
  before, 1.79 / 1.78 after (alternated twice). Only 18% of decisions
  could use the cheap look (a target or a foe needs the full one, which
  then also paid for the cheap scan), and every full look wrote its
  reuse record. Reverted; a cheaper split would need the full scan itself
  made cheaper first.

### S7. The far world in outline

*Expected: the tick falls to about 1.5 to 2 ms and stops growing with the
world. Owner's OK needed: this is a second, simpler set of rules for
places you are not. The dice change. The largest step that stays in
GDScript.*

S.T.A.L.K.E.R. does this: characters near the player are simulated in
full, the rest "offline", by cheaper rules that give the same kind of
result. 72 of our 82 zones are four or more exits away.

1. **A third tier.** `z["tier"] = 2` for zones `OUTLINE_EXITS := 4` or
   more exits from the player. Their bodies stay real entities with real
   tiles, health, bags and levels, but the zone does not run
   `_step_zone`. Once a second (staggered by zone) it runs
   `Outline.second(w, zone)`, in a new file `sim/outline.gd`.
2. **What a second in outline does, per adventurer there:**
   - *Hunting* (the default): it holds a current fight as three numbers
     in `e.mind`: the creature's id, the tick it ends, and its outcome,
     all drawn when the fight starts from a table (point 4). When the end
     tick comes: the creature is really killed (dead, on the zone's dead
     list, to respawn as usual); the adventurer really gains the
     experience, loses the health and potions, and takes the loot
     straight into its bag (no pile on the ground). Or the adventurer
     really dies (`_adventurer_dies`, bag on the ground at its tile).
     Then it picks the next creature: a living one of fitting level
     within its roaming radius, by the same rule as `Senses.look`'s prey.
   - *Resting:* under 60% health after a fight it waits until the
     regeneration it would have had brings it to 85%.
   - *Town trip:* short of potions or with a full bag, in a zone with a
     town: it is "in town" for a time (the walk there and back at its
     speed, plus a wait), then `Adventurers.restock` and back to its
     home tile.
   - *Teams:* a team hunts as one: one fight at a time, the table read
     for the leader with the members' levels added as the full rules
     would (experience split by the existing function). Keep it simple
     and note the simplification.
   - *Sessions* (logging in and out) are untouched: `Sessions` already
     runs once per check for the whole world.
   - *Characters of the other side* in the same outline zone: no fights
     between them in outline. Note it; it is the one thing lost.
   - *Events* (the caravan, the Relic, the Border): a zone an event is
     running in is never tier 2. Give `Events` a way to name its zones.
3. **Creatures in outline do nothing** but be alive, dead or respawning.
4. **The table.** A new tool `tools/build_outline.gd` runs the real
   rules: for each class, each level band (1-5, 6-10, and so on) and
   each creature template of fitting level, 200 real duels fought by a
   real adventurer (made with `spawn_adventurer`, so its own AI, potions
   and spells decide; `tools/balance.gd`'s `duel` is the model to start
   from, but check whether it drives a bot by hand). It writes
   `sim/outline_table.gd`: per entry the mean and spread of the fight's
   length in ticks, health lost, potions used, and the chance of death.
   `Outline` draws from it. Regenerate it whenever combat numbers change;
   a rule test fails if the table is older than `sim/data.gd` and
   `sim/combat.gd` by a stored hash of both.
5. **Coming back to full rules.** When a zone's tier drops below 2 (the
   player came within 3 exits): every adventurer mid-fight in outline is
   placed beside its creature with the health each would have at this
   point of the fight (linear between start and outcome), target set;
   one "in town" is placed at the merchant's spot; activities are
   cleared so each decides afresh; everyone is awake (S3). From 3 exits
   away the player cannot see this happen.
6. **Going into outline:** fights under way are converted the other way:
   the outcome is drawn now, with the time left scaled by the creature's
   remaining health. Piles on the ground stay and expire by their ticks.
7. **Tests, written first:**
   - *Same lives.* For each of six classes at levels 5, 15 and 30: 20
     adventurers for 24,000 ticks under full rules and in outline, same
     zone. Experience per hour, deaths per hour and gold per hour within
     15%.
   - *No seam.* A zone in outline for 6,000 ticks comes back to full
     rules: every body on a walkable tile, nobody inside another, no
     health above its maximum, no target that is dead.
   - *The bench's `big` world* (S0) costs no more than 25% above the
     normal one.

**Built 2026-12-02, switched OFF (`World.outline_on := false`) until
calibrated.** Everything is in: the third tier (`OUTLINE_EXITS := 4`, never
a zone an event is in: `Events.zones_of`), `sim/outline.gd` (hunting from
the table, rest, town trips, logouts, respawns, a team hunting as its
leader), `enter` and `leave` on a change of tier, the table
(`tools/build_outline.sh`: 1,800 entries, 200 real duels each, 18 minutes
on four cores; `test_outline_table` checks its hash of `sim/data.gd` and
`sim/combat.gd`), `test_outline_no_seam` (passes) and the optional
`test_outline_same_lives`. With the outline off the world is the same as
before (same-world proof identical).

**ON in the game since 2026-12-02** (`World.outline_on := true`), after the
table was rebuilt for the wave of CLASSES C0, ITEMS I8, SPELLS S0 to S3 and
Balance's numbers. Two more calibrations then: an aggressive creature above
the adventurer's prey levels comes at it only from within its own aggro
range (without that, level 30 experience ran 26% high), and the gold check
is within 30% or 1,500 (full rules pick up 94% of what drops; gold comes
from which creatures die, and at level 30 almost none drops). Same lives
then: experience -7%, +5%, -12% at levels 5, 15, 30. `test_adventurers`
and `test_far_events` keep full rules everywhere (outline off), since they
watch far zones run. Bench, outline on, load 19 to 30 on the machine:
evening 1.98 to 2.72 ms, every zone twice 2.15 to 2.45.

Earlier: **calibrated 2026-12-02; OFF until the final table rebuild** (after
Balance's batch: the table's hash check fails once the outline is on). Same
lives now passes, and the bench meets the targets:

| | Outline off | Outline on |
|---|---|---|
| Evening world (600 online) | 5.9 to 6.6 ms | **1.5 to 1.8 ms** |
| Every zone twice, same 600 online | - | 1.81 ms (+3% on the evening world) |
| Every zone twice, 1,200 online | 11.0 to 12.5 ms | 3.5 to 3.7 ms |

The 1,200-online `big` world doubles the crowd near the player, not the
world: the roster logs everyone into the original zones (the copies are
not in `maps/world.json`). `BENCH_PEAK=600` measures the zones alone: the
tick no longer grows with the world. (Load on the machine 7 to 70 during
these runs, from other sessions' builds.)

What the calibration changed, each found by measuring:
- Rest as the full rules: only below 60% health (the rest option stops
  scoring there), not to 85%; the heal spell on itself below 60% and a red
  potion below 40%, as the reflexes do; and every calm second regains
  health (base and Survival), 1 mana and 4 stamina, as the timers give.
- Town trips only when the full rules make one (`Group.needs_town`: a
  town with a merchant in the zone), away for the walk there and back and
  the waits, then the full rules' own `adventurer_shop` and
  `adventurer_bank` (sell the loot, buy potions, bank).
- **Aggressive creatures come at the adventurer**: its next fight may be
  an aggressive creature up to `AGGRESSIVE_ABOVE` (4) levels above it, as
  under full rules (a level 30 crew killed 193 snow wargs of level 34;
  in outline, before this, 54). The table covers them (aggressive
  creatures up to 6 above a band's middle: 2,277 entries).
- The test hunts with the crew alone (the map's own adventurers took kills
  it counted as the crew's), and judges gold within 15% or 1,000, whichever
  is more (its income is small and one death drops a purse).

Same lives after calibration (24,000 ticks, 20 adventurers of six classes):

| Level | Experience full / outline | Deaths | Gold full / outline |
|---|---|---|---|
| 5 | 19,393 / 17,509 (-10%) | 0 / 0 | 567 / 440 |
| 15 | 31,380 / 27,356 (-13%) | 0 / 0 | 5,358 / 6,341 |
| 30 | 212,808 / 226,910 (+7%) | 1 / 0 | -269 / 401 |

Before the calibration, **same lives failed**:

| Level | Experience full / outline | Gold full / outline | Deaths |
|---|---|---|---|
| 5 | 17,246 / 15,725 (-9%) | 551 / 267 | 0 / 1 |
| 15 | 25,212 / 25,444 (+1%) | 5,102 / 6,083 | 0 / 0 |
| 30 | 151,183 / 89,381 (-41%) | -2,255 / -1,496 | 5 / 5 |

At level 30, outline adventurers spent 53% of their time resting, 35%
with no free prey and 12% fighting. Two things to calibrate before
switching it on: **rest** (full rules heal faster than the base rate:
healers' spells on themselves, potions), and **town trips** (full rules
pay for potions; the outline's restock is free). Then the optional test,
and the bench on the evening and `big` worlds.

Different from the file: a team hunts as its leader (members keep beside
it and share the kill by `_kill`'s rule; without that `test_war`'s parties
scattered); `tier_world` reaches its far field through a stepping zone
(two exits: still tier 1), and `test_far_fairness` fights 600 duels (200
swung by about 10% between dice streams); a zone that never ran saves no
step count.

### S7b. The far world only when asked

*Expected: the cost of a tick stops depending on the size of the world at
all. After S7. The dice change. Agreed by the owner 2026-12-01.*

After S7 a far zone still costs something every second for each
adventurer in it. That is small, but it grows with the world. To make it
flat, do not run far zones at all: remember when each was last brought up
to date, and catch it up when someone needs it.

1. Each zone record keeps `z["as_of"]`: the tick its outline was last
   worked out to.
2. `Outline.catch_up(w, zone, to_tick)` runs the outline's seconds from
   `as_of` to `to_tick` in one go. For long gaps it does not loop second
   by second: it works in whole fights (each has a length drawn from the
   table), so an hour away is a few hundred draws per adventurer, not
   72,000 steps.
3. A zone is caught up when: it comes within `OUTLINE_EXITS` of the
   player (before it switches to full rules); a body is about to enter or
   leave it (a team crossing, a login or logout placed there); an event
   needs it; the world map or a ranking asks about it; or the game saves.
   Catch-ups triggered by the player's travel are spread over the frames
   of the walk toward it, nearest zone first, one zone a frame at most.
4. Far zones are otherwise never in `_pending`.
5. Each far zone draws from its own dice stream (seeded from the world's
   seed and the zone's name), so the order zones are caught up in does
   not change what happens in them.
6. Tests: a zone caught up once after 12,000 ticks and one caught up
   every 200 ticks end with experience, deaths and gold within 15% of
   each other and of the full rules; the bench's `big` world (S0) costs
   within 5% of the normal one per tick.

**Built 2026-12-02** (first skipped, then asked for: the world is to grow).
Far zones do not run at all; `Outline.catch_up(w, to_tick)` brings one up
to date from its `as_of`, going from one moment something happens to the
next (a fight ends, a creature is due back, an adventurer is ready:
`ol_next`; calm regeneration counted since `ol_at`). Each far zone has its
own dice (`Outline.zone_rng`, seeded from the world's seed and its name),
saved with it. The outline's cost: 0.32 ms a tick to 0.04 (evening world,
outline on); the tick 1.6 ms.

When a far zone is caught up, different from the file:
- When it comes near (before `leave`), when a login or a move puts a body
  in it, and **when it is due**: its first session to end, at most
  `MAX_STALE` (5 minutes) after its last catch-up. Who is online is counted
  from the bodies, so a far adventurer whose session is over must log out
  on time; Sessions lowers a zone's due time when it ends a session there.
- Not at a save: a far zone is saved as of its last catch-up (`as_of`,
  `due` and its dice are in the save) and goes on from there after a load.
- Catch-ups at the player's travel are not spread over frames: one zone's
  catch-up of five minutes is a few milliseconds.
- Tests: `test_outline_catch_up` (a zone caught up once after 12,000
  ticks and one caught up every 200 end identical: 13,596 experience,
  3,248 gold, no deaths); `test_outline_no_seam` checks at the hand-back
  itself. The `big` world with the same 600 online: 1.94 / 1.52 ms against
  1.60 / 1.60 (machine load about 10; within noise of flat).
- `test_outline_same_lives` fails again, from the table, not the catch-up:
  CLASSES C0 and ITEMS I8 changed the full rules since the table was built
  (level 30 full-rules experience 212,808 then, 167,773 now). The rebuild
  after the change wave settles it.

### S7c. Saving and loading that do not grow with the world

*Measured today (82 zones): maps load in 276 ms, the world takes 61 MB,
a save is 4.0 MB, and gathering it stops the game for 32 ms at every
autosave. All four grow in step with the world. After S7b.*

1. **Save only what changed.** Each zone record gets a `dirty` flag, set
   when anything in it changes and cleared when it is written. The save
   becomes a folder: one file for the character and the world's own state
   (clock, dice, roster, teams), and one file per zone. An autosave
   gathers and writes only dirty zones; with S7b that is the handful near
   the player. Old single-file saves still load (read once, written back
   in the new form). `tests/test_save.gd` must pass unchanged in meaning.
2. **Maps on demand.** A zone's map is loaded when the zone first comes
   within `OUTLINE_EXITS` and may be dropped when it has been far for
   five minutes. The outline needs only each zone's list of creatures,
   level range and town, which `maps/world.json` can carry (the map
   builder writes it).
3. **Far bodies as records.** A far zone's creatures and adventurers are
   kept as the plain dictionaries the save already uses, and made into
   full bodies when the zone comes near. The outline works on the
   records.
4. Tests: start-up time and memory in the bench's `big` world within 10%
   of the normal one; a save taken in the `big` world gathers in under
   5 ms on the main thread.

**Point 1 built 2026-12-02** (S7b and S7c asked for after all: the world
is to grow). Zones carry `dirty` (set when a zone runs, is caught up, a
body comes or goes, a team changes, a session there is ended); the
autosave gathers `save_state(true)`, only the changed zones, and the view
keeps the save as `save.json` (the head) and `save_zones/<zone>.json`.
Each zone file has `saved_at` (its timers count from it) and the save's
id (zone files of an earlier character are left out). Old single-file
saves load and are written back in the new form. `test_save_changed_zones`:
a changed-zones save over the last full one goes on exactly. Gathering at
an autosave, outline on: evening world 55 ms full, **16 ms** changed only
(10 zones); every zone twice, 191 ms full, **25 ms** (10 zones). Not the
5 ms of point 4: the head alone is 6 ms (the roster: 3,000 characters,
1.1 MB, written whole) and the ten zones near the player always run.
Points 2 and 3 wait for the Maps line (map loading is in its files).

**Points 2 and 3 built 2026-12-02, as sleeping zones.** A zone in outline
for `sleep_after` ticks (five minutes) and untouched for 20 seconds
sleeps: its bodies, ground, clocks and dice become the record a save
keeps (`zone_part`, held as text), its map's tiles and props are let go
(the map object stays: title, exits, spawns and the rest are read for far
zones), and `where` still says where each body is. Anything that needs
the zone wakes it: `_use_zone` (a catch-up, a login, a move) and
`bodies_of` (`body_by_id`, `body_of`, events): the tiles come again from
`maps/`, the bodies from the record, as a load makes them, taking no id,
no dice and no change mark from the world. A map that is not exactly its
file (tests build their own) never sleeps. `dormant_zones` off keeps every
zone whole. `test_dormant_same`: a world whose far zones sleep (72 of 82)
ends exactly where one keeping them whole ends, and its save, sleeping
zones written from their records, loads and goes on the same.
Evening world after 1,600 ticks (machine load about 27): 50.5 MB instead
of 79.1, 354 bodies in memory instead of about 2,600, a changed-zones save
gathers in 9 ms instead of 28. A save's first full gathering costs more
(each record is read back, about 1 ms a zone). **Not met, point 4's start
-up:** the world is still built whole (populate needs each map's tiles,
and the sessions log people into far zones at once); zones sleep five
minutes later. Starting far zones as records needs the outline to work on
records (it works on bodies) and a map header in `maps/world.json`
(building tiles is 412 of the 500 ms maps take); not built.

Earlier, before S7b was asked for: **not built, it rests on S7b, which was
skipped (2026-12-02).** Measured
on the evening world: gathering a save takes 35 to 38 ms on the main
thread at each autosave (every 30 seconds); turning it into text (112 to
320 ms) already runs on a thread (`view/main.gd` `autosave`); the save is
about 4 MB. Without S7b every outline zone with adventurers changes each
second, so saving only changed zones (point 1) would still gather most of
the world; point 3 is for zones that do not run at all (S7b); point 2,
maps on demand, now lies in the Maps line's files. Waiting for the owner:
build S7b after all, or leave both.

### S8. Small things, when the list above is done

*Expected: a few tenths of a millisecond each. Same world unless said.*

- **Scratch arrays.** `Senses.look` makes four arrays and a dictionary
  per decision; `_choose_target` sorts with a new lambda each time;
  `e.threat.keys()` and `ground.keys()` copy. Reuse arrays kept on the
  world where the function cannot be re-entered, and name the lambda
  once.
- **The percept as fields.** `e.percept` is a dictionary with eight
  string keys built per decision and read through `p["foes"]`. A small
  script object with typed fields is quicker to read. Measure first.
- **`_take_token`** walks the target's tokens three times a blow; once
  is enough.
- **`_free_near`** scans up to 121 tiles with a distance test each; walk
  ring by ring instead.
- **`town_spots()`** is fetched through two dictionary lookups on every
  call; hold it in a world field while the zone is in use.
- **`Data.NPCS[e.template]`** is looked up per creature per tick for its
  `"ai"` and `"casts"`. Store both on the entity when it is made
  (unsaved, as `npc_role` in FIXES P2).

### S9. Compiled code for the inner loops

*Expected: the parts moved run 10 to 50 times faster (published Godot
comparisons vary; measure on ours). Worth it only once S1 to S7 are in
and the game still needs more: after them these loops are a small share.
Owner's OK needed: downloads and a build step.*

**What it needs.** A C++ extension for Godot (GDExtension) needs
`scons` and the `godot-cpp` sources, both downloads; `clang` and Xcode
are here already. The built library is one file per platform and must be
built for every platform the game ships on.

**What to move, in this order, each behind the same function it has
today:**

1. `World.find_path` (breadth-first search over the zone's tiles).
2. `World.has_los`.
3. The grid: buckets, `near`, `anyone_near`.
4. The flow fields of towns.

**How.**

- Each takes and returns plain data: the map's blocked tiles as a
  `PackedByteArray`, occupancy as a `PackedInt32Array` of ids per tile
  (new: today it is a dictionary; keep both in step, or move occupancy
  wholly), positions as `PackedInt32Array`.
- Keep the GDScript version of each as the reference. A rule test runs
  both on 1,000 random cases per function and on 2,400 ticks of the
  bench world: same answers, same world.
- The game must still run without the library (fall back to GDScript
  with a console note), so a missing build never blocks anyone.

### S10. The whole simulation compiled, and zones on several cores

*Expected: 10 times or more beyond S9, and near-linear use of the cores.
The largest step by far: months, not days. Do it only if the game is to
hold several thousand characters in full detail.*

This is what large games do: the simulation is compiled code over packed
data, and independent regions run on different cores.

**Why it has to be both at once.** Measured here: threads on GDScript
objects run at 0.39 times the speed of one thread, and at 5.9 times on
plain arrays. So zones on several cores is only possible once a zone's
state is plain arrays in compiled code. There is no half step in
GDScript.

**Shape.**

1. **Language.** C++ through GDExtension (as S9), or C# (needs the .NET
   build of Godot and the .NET SDK, both downloads; simpler to write,
   several times slower than C++, and the view pays a cost on every call
   across languages). Decide with the owner; S9's experience will tell.
2. **Data.** One zone is one object holding its bodies as arrays of
   numbers (tile, health, timers, target, kind), not one object per
   body. Rare or rich state (bags, quests, memory) stays in dictionaries
   keyed by id.
3. **No shared state inside a zone's tick.** Today a zone's tick reads
   and writes world fields: the one dice stream (`rng`, used in 118
   places), `events`, `groups`, `where`, `roster`, `stats`, `_next_id`,
   and the "zone in use" fields that `_use_zone` swaps. For zones to run
   side by side each needs: its own dice stream (seeded from the world
   seed and the zone's name); its own event list, joined after; and a
   queue of "things for the world" (a body leaving for another zone, a
   team change, a war point) applied in a fixed zone order once all
   zones have run. This part can and should be done **in GDScript
   first**, as its own step, with the zones still run one after another:
   it is testable, it changes the dice once, and it is the hard part.
4. **The view** reads bodies every frame. It must read a snapshot handed
   over at the end of the tick, not the live arrays.
5. **Tests.** The whole rule suite runs against the compiled simulation
   through the same `World` interface. Same seed and calls give the same
   world on one core and on eight.

**Before deciding on S10,** build point 3 alone and measure S9. If S1 to
S7 hold the tick under 2 ms for the world the owner wants, S10 is not
needed.

## 4. Not worth doing

- **One zone per thread in GDScript.** Measured slower, see 1.5.
- **A second Godot process for the far world.** It would need the whole
  world sent across every time the player moves; S7 gets the same result
  in one process.
- **Rewriting bodies as number arrays in GDScript** without compiling.
  Array loops are 2.6 times faster than object loops, but every rule
  would have to be rewritten to read arrays, and S3 already removes most
  of the loops.
- **Lowering the tick rate of the whole world** (10 a second). It halves
  the cost and makes the player's own zone feel sluggish. S5 does it
  only where nobody is looking.
- **Fewer adventurers.** The world is meant to feel full; the steps
  above make full affordable.

## 5. Order and decisions

| # | Step | Expected tick after | Behaviour | Size | Owner's OK |
|---|---|---|---|---|---|
| - | FIXES P1 to P7 | about 15 ms | timing only | done | given |
| 0 | S0 measure honestly | - | none | small | - |
| 1 | S1 player's zone first, far events | about 14.7 | dice | small | - |
| 2 | S2 timers as ticks | about 14 | same world | large (190 uses) | - |
| 3 | S3 awake lists | about 11.5 | dice | medium | - |
| 4 | S4 typed hot paths | about 10 | same world | medium | - |
| 5 | S5 far zones at a quarter rate | about 4 | far fights coarser | medium | given |
| 6 | S6 cheaper decisions | about 3.5 | same world | medium | - |
| 7 | S7 the far world in outline | 1.5 to 2 | second rule set far away | large | given |
| 7b | S7b far zones only when asked | the same, at any world size | far world caught up on demand | medium | given |
| 7c | S7c saves and maps that do not grow | no hitch at autosave | none seen | medium | - |
| 8 | S8 small things | a little less | same world | small | - |
| 9 | S9 compiled inner loops | less again | same world | large, a build step | **yes, downloads** |
| 10 | S10 compiled simulation, many cores | under 1, or 10 times the world | same rules | very large | **yes** |

S2 before S3 and S5: both depend on timers being ticks. S3 before S5:
measure the awake lists at full rate first, where a mistake is easy to
see.

## 6. For the owner

1. **S5 (answered 2026-12-01: yes, build it):** may fights far from you
   be resolved in steps of a fifth of a second instead of a twentieth? Results stay fair (the test demands
   it); they are just less fine-grained where nobody watches.
2. **S7 (answered 2026-12-01: yes, build it after S5 has been played):**
   may places four or more exits from you run by simpler rules
   (fights drawn from a table made by the real rules), switching to full
   rules before you can see them? This is what lets the world grow
   without growing the cost. The one loss: adventurers of opposite sides
   do not fight each other in those far places.
3. **S9, S10:** compiled code needs build tools downloaded and a build
   for each platform. Not needed unless the world is to hold several
   thousand characters at once.
4. **(Answered 2026-12-01: as large as there is content for; S7b and
   S7c make size free.) How big should the world get?** The targets in section 2 are for
   today's 82 zones and 600 adventurers. If the aim is two or three
   times that, S7 is the step that matters; if ten times, S10.
