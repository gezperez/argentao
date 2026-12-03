# Fixes and speed: known problems and the tick's cost

Written 2026-12-01 against commit `e5fe132` (AI plan step T4). A plan for
the implementing session. Every step is built since (see "Where it
stands").

It covers two things:

1. **Speed.** The AI bench is over its budget today. Section 2 lists the
   changes that bring it back, each with what it saved when tried.
2. **Known problems.** Section 3 gives the fix for each open item of
   `docs/PLAN.md` section 6, and for one bug found while reading the code.

## Where it stands (2026-12-03)

Every step of this plan is built. The project is in a wrap-up round; the
owner plans the next one.

**Done:**
- Known problems: F1 teammates heal each other (`e184678b`), F2 followers
  stop circling (`a16dd8c1`), F3 "Wait here" holds (`cec72793`), F4 by P1,
  F5 memory after a death (`177c751e`), F6 invitations (`ad9214cd`), F9 the
  Antidote gone (`831a5c09`), F10 the `.import` files (`f8107dfd`), F11
  the robot (`84d7ccdd`), the town bugs of PLAN problem 29 (`d00d0044`).
  F7 and F8: left as they are, by design.
- Speed: P1 (`d102ae6f`), P2 (`06c5b6f0`), P3 (`297b1e1d`), P4
  (`2abea9b9`), P5 (`d957bcc3`), P6 (`e81a58e0`), budgets and Bench log
  (`d3eade19`), P7 the grid kept up to date (`df4a86d0`). The speed work
  went on in `docs/SPEED.md`.
- The bench builds its world with `tests/base.gd`'s `session_world` (no
  copy left).
- The full suite on `main` (`da069c4f`) has 0 failures.

**Next steps:** no step of this plan is left. What is still open lives in
`docs/PLAN.md` section 6:
1. Problem 27, the Border event errors when only renegades hold the
   crossing. Still in the code (`Events._border_second`). Waits on the
   owner's ruling (question 1 below), then a small fix and a test.
2. Problem 28, a robot flake not root-caused: the cleric sometimes stays
   on the wreck beach with "route 0 steps". Next time it shows, print what
   stands on the tiles round it.
3. "Left to the owner" below: balance (`docs/BALANCE.md`), art
   (`docs/ART.md`, `docs/GEAR_ART.md`), the README key table, the size of
   `assets/`, and roles outside the player's zone.

**Open questions for the owner:**
1. Problem 27: a lone renegade holding the Border crossing counts for the
   Host, or for nobody?
2. Problem 7: is `assets/` in git (about 1,900 files with imports) fine, or
   should large files move out (Git LFS, or built at export)?
3. Problem 24: should team roles (back members' spacing, front first) run
   outside the player's zone too, now that far zones run in outline? And
   in a zone with no town, where does the bag guard wait?

## 0. Rules for the implementer

- Read `docs/PLAN.md` sections 2 and 3.3 first. The invariants there hold
  for every step here (node-free deterministic simulation, no `class_name`,
  ids not entities in anything kept on an entity).
- **This file names functions, not line numbers.** The code moves; find
  each function by name and read it before you change it.
- **One step, one commit, only when the owner says to commit.** Never push
  without being told.
- After every step run `tools/test_all.sh`. It must end with 0 failures.
- After every speed step run the bench twice on your change and twice on
  the commit before it, alternating (old, new, old, new). The machine's own
  noise is about 2 ms, so one run proves nothing. Compare the per-part
  lines (`senses`, `creatures`, `a:fight`), not only the average.
- Add a row to the Bench log at the end of `docs/AI.md` after each speed
  step, and update `docs/PLAN.md` section 6 when a known problem closes.
- Where a step says "same world", prove it: run 2,400 ticks of the bench
  world before and after, and compare every body's zone, tile, health and
  target at the end. The earlier steps (A4, A5) did this; do it the same
  way.
- Where a step says "the dice change", seeded worlds will differ from
  before. That is accepted (it was for A3 and G1). Say so in the commit.

## 1. Where the time goes today

Bench: `godot --headless --path . --script res://tools/ai_bench.gd`, seed
7, 82 zones, 600 adventurers, 1,850 creatures, 41 soldiers, 132 townsfolk.

| | Per tick |
|---|---|
| Average tick | 19.9 ms (budget 18.0: **the bench fails**) |
| Median, 99th | 19.6 ms, 25.7 ms |
| Adventurers | 8.0 ms |
| of which fighting | 2.5 ms |
| of which deciding | 2.4 ms (the look around is 1.3 of it) |
| of which reflexes (potions, spells) | 1.7 ms |
| Creatures that think (about 215 a tick) | 3.3 ms |
| Creatures that are idle (about 1,680) | 2.5 ms |
| Grid rebuild (`senses`) | 2.6 ms |
| Timers and regeneration of every body | about 2.5 ms |
| Townsfolk | 0.7 ms |
| Team update at the end of the tick | 0.2 ms |

Three things to know before reading on:

- **About 7.5 ms a tick is spent on bodies that do nothing**: the grid
  rebuild, the idle check and the timers, for 2,600 bodies.
- **Half the zones are empty of characters** (41 of 82 on average), but
  they hold only about 500 of the 2,600 bodies, and none of those is busy.
  Skipping empty zones helps, but it is not the whole answer.
- **The worst tick is noise.** One run showed 99 ms, the next 26 ms with
  the same code. Judge by the average, the median and the 99th.

The profiling itself costs time (two clock reads and a dictionary write
per body). The lines above include it.

## 2. Speed steps

Do them in this order. P1 to P3 change no behaviour. P4 to P6 change
timing slightly. P7 is the large one and comes last.

Tried together in a scratch copy, P1 to P6 took the average from about
19.4 ms to about 16.7 ms on the better of two noisy runs. Expect about
2.5 ms.

### P1. Update a team only on its due tick

*Closes known problem 21, second bullet. Tried: 0.18 to 0.10 ms.*

In `World.step_some`, the loop over `groups` calls `zone_of` and
`_use_zone` for every team every tick, then updates only when
`(tick + gid) % decision_ticks() == 0`.

Change: at the top of the loop body, before anything else, skip the team
when `(tick + int(gid)) % Data.DECISION_TICKS != 0`. `decision_ticks()` is
`DECISION_TICKS` or twice that, so a tick that fails this test can never be
due. Keep the existing `decision_ticks()` test after `_use_zone` as it is.

Same world: yes. Test: `TESTS=ai`.

### P2. Timers worked out once, and the kind of NPC stored on the body

*Tried with P3: together about 1.4 ms.*

In `World._step_zone`, the loop over the zone's bodies:

1. Before the loop, work out three booleans once: `tick % (REGEN_INTERVAL /
   4) == 0`, `tick % REGEN_INTERVAL == 0`, `tick % TICKS_PER_SECOND == 0`.
   Use them inside the loop instead of repeating the modulo per body.
2. Loop with `for e in here.values():` instead of `for id in here.keys():`
   plus a lookup. `values()` is a copy, so bodies added or removed during
   the loop are safe, as with `keys()`. But check one thing first: a body
   removed from `here` earlier in the same loop (a logout, a zone change)
   must not be stepped afterwards. With `keys()` the code did
   `here[id]`, which would have failed on a removed id, so no such case
   can exist today; confirm by reading, and if unsure keep `keys()` and
   skip this point.
3. Add `var npc_role: int = 0` to `sim/entity.gd` (not saved: do not add it
   to save or load). In the loop, for `e.kind == "npc"`: when
   `e.npc_role == 0`, set it to 1 if `is_townsfolk(e)`, 2 if `e.template`
   is `"caravan"` or `"host_caravan"`, else 3. Then branch on the number.
   Today each creature pays two dictionary lookups and builds a two-item
   array every tick for this.

Same world: yes. Test: `tools/test_all.sh`.

### P3. Zones with no character: no grid rebuild, creatures idle at once

*Tried with P2.*

A creature targets only characters; a soldier targets characters and
soldiers. So in a zone with no player, no adventurer and no soldier,
nothing can look at anything.

1. Keep a count on each zone record: `z["watchers"]`, the number of
   bodies in the zone with `kind != "npc"` or `faction != ""` (soldiers
   and caravans count: this is exactly the test `Senses.anyone_near`
   uses). The dead count too: they may come back.
2. Keep it exact. Add one helper `_watch(zone_name, e, +1 or -1)` that
   changes the count when `e` is a watcher, and call it wherever a body
   enters or leaves a zone's `entities`: `_place`, `_switch_zone` (both
   zones), the login in `Sessions`/`World` that sets `where[e.id]`, the
   logout that does `where.erase(e.id)`, `move_to_zone`, the event code in
   `sim/events.gd` that erases from `where`, and loading a save (count
   once per zone after load). Search for every write to a zone's
   `entities` dictionary, not only the places listed here.
3. In `_step_zone`: set a field `_zone_quiet = int(z.get("watchers", 0))
   == 0`. When quiet, do not call `Senses.rebuild`. `Senses.grid()` still
   fills on demand if something asks, so nothing breaks.
4. In `World._dormant`: when `_zone_quiet`, return true right after the
   first two tests (threat, target, gaze, rain, post), without looking at
   the grid.
5. Add a rule test: for every zone of a 600-tick session world, the count
   equals a fresh count of its bodies, checked every 100 ticks.

Same world: yes (in a quiet zone `anyone_near` was already false for every
creature). Prove it.

### P4. Fighters remember their attack spell; line of sight every 4 ticks

*Closes known problem 19, last paragraph. Tried with P5: fight time 2.48
to 2.06 ms.*

In `sim/ai/actions/fight.gd`, `tick`:

1. `attack_spell(w, e)` runs every tick for every fighter without a bow,
   warriors included, and builds a new array each time (`w.spells_of`).
   Call it only when `e.max_mana > 0`, and remember its answer. `e.mind`
   is saved whole (`entity.gd`, `"state": mind.duplicate(true)`), so do
   not keep it there: add unsaved fields to `sim/entity.gd`,
   `var fight_spell := ""` and `var fight_spell_key := -1`. The key is
   `e.level * 100 + e.learned.size()`; work the spell out again only when
   the key differs.
2. `w.has_los` runs every tick for a fighter not beside its target. Run
   it when `(w.tick + e.id) % 4 == 0`, or when the remembered answer is
   for another target, and remember the answer in two more unsaved
   fields: `var fight_seen := true` and `var fight_seen_id := -1` (the
   target's id).

Behaviour: a shot or spell may start or stop up to 0.2 s later when
someone steps behind a wall. The dice change.

Test: `TESTS=ai` and the fight tests in `TESTS=people`; a new check that a
caster whose target walks behind a wall stops casting within 5 ticks.

**Built 2026-12-01.** As written, with two differences found by the tests:

- The sight memory is **saved** (`fight_seen`, `fight_seen_id` in
  `to_npc_dict`). Unsaved, `test_persistent_world` failed: between looks
  it decides whether a fighter shoots, so a loaded world lost it, looked
  early and went another way. The attack spell stays unsaved (it follows
  from level and learned spells).
- `last_seen` (AI A4b memory) is noted only on a real look, not on the
  remembered answer: otherwise a fighter whose target had just stepped
  behind a wall noted the hidden tile and went round to it (`test_memory`
  caught it).

Test `test_fight_sight_every_4`. Bench: fight time 2.56 / 2.53 ms to
2.24 / 2.09.

### P5. Healers look for a hurt friend every 4 ticks

*Tried with P4: reflex time 1.73 to 1.16 ms.*

In `sim/ai/reflexes.gd`, `spells`: call `_mana_friend(w, e)` only when
`(w.tick + e.id) % 4 == 0`. `_mana_self` stays every tick: a caster still
heals itself at once.

Behaviour: a friend is healed up to 0.2 s later. The dice change.

Test: `TESTS=ai`; the H1 tests that count ticks until a heal may need
their limit raised by 4.

**Built 2026-12-01**, as written. The H1, H2 and T4 tests that call the
reflex once at an arbitrary tick now move the world to the healer's look
tick first (`friend_look_tick` in `tests/base.gd`); their checks are
unchanged. New test `test_heal_friend_every_4`. A new bench line,
`a:reflexes`. Measured with the condition switched off and on: reflexes
1.80 / 1.79 ms to 1.23 / 1.23, whole tick about 0.8 to 0.9 ms less.

### P6. Cheaper look around

*Not tried. Estimate: 0.3 to 0.5 ms of the 1.3.*

In `sim/ai/senses.gd`:

1. `near()`: the test `w.entities.get(c.id) == c` runs for every body
   found. It guards against a body that left the zone since the rebuild.
   Keep it, but do it last, after `c.alive` and the distance test (it is
   already last in the `and`; check the order is alive, distance, then the
   lookup, and write the distance inline as `maxi(absi(dx), absi(dy))`
   instead of calling `w.distance`).
2. `look()`: it calls `w.distance(c.pos, e.pos)` once, then
   `insert_nearest` and `nearer` work the same distance out again. Pass
   the distance in, or keep the best distance in a local variable beside
   `prey` and `ally_foe`.
3. `look()`: for a character, `w._can_harm(e, c)` and `w.peaceful(e, c)`
   run before the cheap tests. Put `Group.mates(c, e)` first (a teammate
   is never a foe: count it as an ally and `continue`).

Same world: yes. Prove it.

**Built 2026-12-01, no measurable gain** (owner: commit as is). Same
world: 31,476 body-checkpoints identical. Bench: `a:decide` 2.45 / 2.42 ms
to 2.48 / 2.40, inside the noise. Measured afterwards, one look costs about
22 us: the bucket walk 9.3 (64 bucket lists visited to find 3.6 bodies),
the pile search 6.4 (4.9 with its buckets up to date; 14 piles a zone),
the per-body tests and the result 6.3, the only part this step touched.
About 29 looks a tick: 0.65 ms in all, not the 1.3 assumed. A later
look at it could skip townsfolk in the walk (they never pass its tests),
tighten the bucket loop, stop the pile buckets being rebuilt at every grid
rebuild, and find the pile only when looting is considered: about 0.25 ms.
P7 and docs/SPEED.md S3 go at the same costs more directly.

### P7. Keep the grid up to date instead of rebuilding it

*Not tried. Estimate: about 2 ms (the rebuild is 2.6 ms; P3 already
removes the empty zones' share).*

This is the largest gain left and the largest change. Do it only after P1
to P6 are in and measured, and tell the owner the numbers first.

Today `Senses._fill` empties and refills every bucket of every zone every
tick, and searches PAD (2) extra tiles because bodies move after the
rebuild. Instead:

1. Give each body its bucket: `var cell: int = -1` on the entity (not
   saved).
2. One function `Senses.moved(w, e)`: works out the bucket for `e.pos`;
   if it differs from `e.cell`, removes `e` from the old bucket and
   appends it to the new one. Call it from every place that writes a
   body's `pos`: `try_move`, `_swap`, `_ghost_move`, the pull, charge and
   pounce code, `_tick_respawn`, `travel`, `_place`, logins, and
   `move_to_zone`. Search for `.pos = ` across `sim/`.
3. One function `Senses.gone(w, e)`: removes `e` from its bucket. Call it
   when a body dies or leaves the zone. A dead body is not in the grid; a
   respawn adds it back through `moved`.
4. `_fill` stays for two cases only: the first use of a zone's grid, and
   a zone whose records were replaced (a load; the existing `is_same`
   test). It sets every body's `cell`.
5. PAD becomes 0 and the `loose` list goes: buckets are always exact.
6. `arrived` stays as it is (cleared when the tick changes), set from
   `moved` when the body was not alive or not here before.
7. `needy` can no longer come from the rebuild. Build it on first request
   in a zone's tick: walk only the character buckets (slot 0), keep the
   tick on the grid record, reuse it for the rest of that tick.
8. Removing from a bucket is `Array.erase`, which walks the bucket. A
   bucket holds a handful of bodies, so this is fine.

Same world: no. Without PAD the order bodies are found in can differ, and
`near()` returns in bucket order. The existing test that compares the
grid with a walk over the whole zone (3,600 ticks, same choices) must
still pass: it checks who is found, not the order. The dice may change.

Tests: the `test_senses` group; a new check that after 1,200 ticks of a
session world every living body is in exactly one bucket, the one its
tile belongs to, and no dead body is in any.

**Built 2026-12-01.** About 1.1 ms a tick saved (13.8 / 14.0 ms against
15.1 / 15.0, alternated twice; the file expected 2): the rebuild's 1.5 ms
is gone, but the `needy` list built on request costs 0.4 ms in
`a:reflexes`, and the move hook a little. Different from the file:
- Not a call at each of the fifteen places that write `pos`: `pos` and
  `alive` are setters on the entity (`Entity._regrid`), so no write can
  be missed, tests' included. The body holds its grid through a WeakRef
  to a small holder the zone keeps: a direct link would be a cycle Godot
  never frees.
- `touch()` stays, for a body arriving from another zone; it files it in
  this zone's grid. Spawns and departures still refill a zone (its
  record count changed), and `near()` keeps its cheap "alive and of this
  zone" guard, because a leave and an arrival in the same tick keep the
  count the same.
- New check `test_grid_exact` (fails when the `alive` hook is removed).
  The grid's link and bucket are listed as unsaved in `test_save`; the
  stale `fight_seen` lines there (saved since P4) are gone.

### After the speed steps

- Set the bench budgets just above the new numbers
  (`BUDGET_AVG_US`, `BUDGET_WORST_US` in `tools/ai_bench.gd`). The worst
  tick is noisy: budget it at three times the 99th, or change the bench
  to fail on the 99th instead of the worst and say so in the Bench log.
- `tools/ai_bench.gd` copies `session_world` from `tests/base.gd`. Give
  `session_world` a seed parameter (default 7) and have the bench
  `preload("res://tests/base.gd")` and call it, if `base.gd` can be
  loaded from a tool script; if not, leave the copy and its comment.

### Not worth doing

- **Rolling the roamers' dice once a second** (`roam.gd`): tried, saved
  nothing. The cost is the call, not the dice.
- **Sleeping creatures far from any character inside a busy zone:** with
  600 adventurers there are about 15 per busy zone and almost every tile
  is within reach of one. It would help only at quiet hours.
- **Replacing the reasoner's `Callable`s with a `match`** (known problem
  19): about 1 ms across adventurers and creatures by the Bench log's own
  numbers, at the price of the table no longer being plain data. Leave it
  unless the steps above are not enough.

## 3. Known problems

Numbers are those of `docs/PLAN.md` section 6.

### F1. The Host and renegades cannot heal each other (new)

`World.friend(a, b)` returned `a == b or a.side == b.side`. A Host
character and a renegade (`unsworn`) may team up, but neither could heal
the other.

**Owner's rule (2026-12-01):** healing between sides follows who may team
up. The Ember Host and renegades heal each other, in a team or not; the
Concord heals only the Concord. (The first version of this step allowed
it between teammates only; the owner corrected it.)

Fix: `friend` is true for the same side, or when both are of the Host or
renegades.

Test (`tests/test_ai.gd`, `test_team_heals_across_sides`): a Host cleric's
Mend heals a renegade at 30%, out of a team and in one; a Concord cleric
heals neither a Host warrior nor a renegade. (A friendly spell aimed at
someone who is not a friend is not refused: it lands on the caster, as it
always has.)

### F2. Teammates circle round you (problem 22)

**Cause.** A follower has a fixed place behind its leader
(`Group.slot`). Whichever way "behind" is worked out, it jumps to the far
side whenever the leader turns back, and the follower runs round to it.
Standing at its place, the follower has nothing to do, so `roam` wins and
it steps away at random. Two fixes were tried and taken back (see the
problem's notes); both kept a fixed place.

**Fix: no places.** A follower stays where it is while near the leader,
and walks straight toward the leader when it is not.

1. `sim/ai/inputs.gd`:
   - New helper `_leader_gap(w, e) -> int`: the leader's body from
     `Group.leader_of`; if null or in another zone (`w.zone_of(l.id) !=
     w.map.name`), return 0; else `w.distance(e.pos, l.pos)`. Read the
     leader's tile live, not the team's `anchor` (refreshed only every
     half second).
   - `beyond_leash` returns `_leader_gap - Data.TEAM_LEASH`.
   - Replace `off_slot` with `off_leader`: 1.0 when the gap is 3 or more,
     else 0.0.
   - Delete `_slot_distance`.
2. `sim/ai/actions/follow_slot.gd` (keep the file name and `ACTIVITY :=
   "follow"`, so saves and the profile need no change):
   - Leader null or in another zone: `DONE`.
   - Gap 3 or more: `Steer.toward(w, e, leader.pos, SEARCH, false)` and
     `RUNNING`. Note `onto` is false: it never steps onto the leader.
   - Gap 2 or less: do not move. Return `RUNNING` while the leader moved
     in the last 10 ticks (`w.tick - leader.moved_tick < 10`), so a
     follower trailing a walking leader does not decide again at every
     step; else `DONE`.
3. New action `sim/ai/actions/stay.gd`, `ACTIVITY := "stay"`: stands
   still. Returns `DONE` when it has no leader here or the gap is 3 or
   more (so it decides again on the next tick and `team_follow` wins);
   else `RUNNING`. Register it in `Reasoner.ACTIONS` and in the `match`
   of `Reasoner.act`.
4. `sim/ai/profiles.gd`, package `"team"`:
   - `team_follow`: replace `["off_slot", "switch"]` with `["off_leader",
     "switch"]`.
   - `team_catch_up` keeps its considerations (its input changed).
   - New last row: `{"name": "team_stay", "rank": 1, "do": "stay", "why":
     [["follower", "switch"], ["holding", "not"]]}`. Rank 1 is above
     `roam` (0) and below `loot` (25), `hunt` (20) and `invite` (22): a
     follower still loots and hunts near you, and no longer wanders.
5. `sim/ai/group.gd`: delete `slot`. Nothing else may call it; search.
   Leave `anchor` and `anchor_zone` on the record (`follow_out` and the
   guard use the zone).
6. Tests (`tests/test_ai.gd`, `test_teams`): the check "you walk 20
   tiles: it ends beside its place" becomes "it ends within 2 tiles of
   you". Add:
   - Leader stands still 200 ticks, turning on the spot every 10: the
     follower's tile never changes.
   - Leader walks 10 tiles east then 10 west, straight back through the
     follower's side: the follower's distance from the leader never
     exceeds 4, and it never stands on the far side of the leader from
     where it was (its tile changes at most 12 times in the whole walk
     back).
   - Three followers, leader walks 20 tiles: all three end within 2.
7. Robot: `PLAYTEST_ONLY=teams PLAYTEST_REPEAT=3` must pass, "walked up
   to the teammate" included. Record the screen or watch it once: the
   rule tests passed for both earlier attempts while the game still
   circled.

**Built 2026-12-01.** As written, plus one thing the step did not expect:
in the game you could not face a teammate to talk to it, because a
friendly adventurer makes way when you press toward it (you swap places),
so "walked up to the teammate" could never pass. Of three fixes offered
(the owner left the choice to the implementer), the smallest:
**E with nobody in front talks to the adventurer beside you** (teammate
first, then the lower id) and turns you to it (`World._adventurer_beside`;
test `test_talk_beside`). Movement is unchanged. Robot, `PLAYTEST_ONLY=teams
PLAYTEST_REPEAT=3`, with screenshots at every step (`PLAYTEST_FOLLOW_SHOTS=1`):
no circling in any run; one run of three passed whole; the others failed
on "it waits where it was" (F3, next) and on the cleric's walk from the
camp failing on the wreck beach (F11). The robot's own follow checks skip
a run where the follower fought (fighting comes first).

### F3. "Wait here" members wander off (problem 24, first bullet)

A member told to wait has every team option switched off, so it hunts,
loots and roams round its home.

Fix:

1. `World.set_team_hold(true)`: for each member in the player's zone, set
   `m.mind["hold_at"] = [m.pos.x, m.pos.y]`. On `false`, erase it. Do the
   same in the other place that writes `g["hold"]` (the question's answer
   in `World`; search for `["hold"] =`).
2. New option in package `"team"`: `{"name": "team_hold", "rank": 59,
   "do": "hold_here", "clear_target": true, "why": [["follower",
   "switch"], ["holding", "switch"], ["fighting", "not"]]}`. Rank 59 is
   below `defend` (75) and `keep_fighting` (80): it still fights what
   attacks it, and goes back afterwards.
3. New action `sim/ai/actions/hold_here.gd`, `ACTIVITY := "hold"`: reads
   `hold_at`; more than 1 tile from it, `Steer.toward` it (`onto` true);
   else stands. `DONE` when `hold_at` is gone. Register it as in F2.
4. `rest` (rank 50) and `team_rest` (52) are below 59, so a waiting
   member does not sit. That is fine: it regenerates standing.

Test: a member told to wait, a wolf spawned 6 tiles away attacks it: it
kills the wolf and is back on its tile within 100 ticks; 600 ticks later
it is still there.

**Built 2026-12-01**, as written. Test `test_wait_here_holds` (a wolf
attacks the waiting member; it kills it, is back within 100 ticks, still
there 600 ticks later; the dead wolf is removed so a respawn does not come
back for it). Robot `PLAYTEST_ONLY=teams PLAYTEST_REPEAT=3`: 3 of 3 passed,
78 checks, which also meets F2's robot condition. A member told to wait
while in another zone gets no `hold_at`; its `team_hold` then ends at once
(`DONE`) and it decides again each tick until "Follow me".

### F4. Team update cost (problem 21, second bullet)

Done by P1.

### F5. Memory after a death (problem 20)

1. `World._kill` calls `_adventurer_dies(target)`. Add the killer:
   `_adventurer_dies(target, killer)`. In it, `died_at["level"]` is the
   killer's level when the killer is not null and not the target; else
   the adventurer's own, as now.
2. Today `Senses.look` picks the nearest fitting prey, then the option's
   `prey_allowed` refuses it if it is too strong for where the adventurer
   died, and the adventurer hunts nothing. Move the test into the pick:
   in `look()`, in the condition that accepts a creature as prey, add
   `not Memory.too_soon(w, e, c.level)`. `senses.gd` must preload
   `memory.gd` for this; check `memory.gd` preloads nothing that preloads
   `senses.gd` (today it preloads nothing). Work `too_soon`'s zone and
   time test out once per look, not per creature: add
   `Memory.level_cap(w, e) -> int` returning the highest level allowed
   (a large number when there is no recent death here) and compare
   against it.
3. Remove the `prey_allowed` consideration from `hunt` and delete the
   input.

Test: an adventurer of level 10 dies to a level 9 creature; back at the
same spot with a level 9 and a level 6 creature near, it hunts the level
6 one. The dice do not change; choices do.

**Built 2026-12-01.** As written. `Memory.level_cap` is taken once per
look and folded into the prey pick's top level (`mini(level + 2, cap)`);
`prey_allowed` is gone from `inputs.gd` and the `hunt` option. Not
foreseen: `test_memory` killed its adventurer with an ordinary wolf, so
its checks now give that wolf the adventurer's level, 5, to keep their
meaning. An adventurer killed by itself (its own spell) keeps its own
level. `_kill` is never called without a killer.

### F6. Invitations to a busy player (problem 23, first bullet)

`Effects.note_invitee` marks the player as asked when the option wins. If
`invite.gd` then finds the player busy, the adventurer still waits 10
minutes before asking that player again and 3 minutes before asking
anyone.

Fix, in `sim/ai/actions/invite.gd`: in each of the two places that return
`FAILED` because the player cannot see an invitation now, set both
memories so the next try comes in 20 seconds: `m["asked_at"] = w.tick -
Group.ASK_EVERY_TICKS + 400`, and `m["asked"][str(them.id)] = w.tick -
Group.ASK_AGAIN_TICKS + 400`.

The other two bullets of problem 23 stay as they are (a silent
invitation still shows above the quick slots; far teams show in F3).

Test: the player in a fight; an adventurer's invite fails; 400 ticks
later, the player calm, it asks.

**Built 2026-12-01.** Both returns (busy, and a full team) go through one
helper, `_try_soon`. Not as the file expected: a player in a fight never
reaches `invite.gd`, because `Group.invitee` already skips a fighting or
recently fighting player. The refusals that do happen are a question open,
another invitation waiting, or a full team. So the test uses a waiting
invitation: without the fix it fails (10 minutes), with it the adventurer
asks within 30 seconds of the other one going.

### F7. Leaving a team in another zone (problem 21, third bullet)

A member that leaves its team in a zone it did not log in to ends its
session at once. Leave this as it is: walking home across zones needs
routing between zones that does not exist. Close the bullet as "by
design" in PLAN.md.

### F8. The healer's one-tick delay (problem 17)

Leave it: 1/20 s. P5 makes it up to 4 ticks by choice. Close it, with
F1 covering its second sentence.

### F9. The Antidote (problem 13)

The owner said no antidote potion (`docs/AI.md` section 7, answer 11).
Remove the item `"antidote"` from `Data.ITEMS` and its entry in
`Data.RECIPES`; search `sim/`, `view/`, `tests/` and `tools/` for the id
and remove each use (shop lists, loot tables, tests). A save holding one:
on load, drop inventory entries whose id is not in `Data.ITEMS` (check
whether `entity.gd` already does this; if not, add it there, for every
unknown id).

**Built 2026-12-01.** The item, its recipe and its test are gone; nothing
else used the id (no shop list, loot table or tool). `entity.gd` did not
drop unknown ids, so `from_dict` now leaves out any item not in
`Data.ITEMS` from the bag, the vault, what is worn and the quick slots
(an emptied slot stays, so the others keep their keys). The test loads a
save with antidotes in all three.

### F10. Missing `.import` files (problem 14)

Commit them all once. Godot's own advice is to keep `.import` files in
git (they hold each file's import settings) and to ignore only the
`.godot/` folder. Run `godot --headless --path . --import`, check
`git status` shows only new `.import` files under `assets/`, and ask the
owner before committing about 1,000 files.

**Built 2026-12-01** (the owner said to go on without asking). The import
made 1,496 `.import` files, all under `assets/`, and also 53 `.uid` files
for scripts (Godot 4's script ids). The repository already tracked 24
`.uid` files, so the missing ones are committed with the imports. Nothing
else changed.

### Town bugs (PLAN problem 29, built 2026-12-01)

The owner's order after SPEED S5: one step for Line C's five bugs and the
harbour rule, each with a check in `test_town_fixes` (`tests/test_town.gd`,
seven of its nine checks fail on the code before).
- `World.sail` checks that the trip can be made before taking the fare.
- The harbour master refuses those its town will not serve (`serves`): a
  renegade in an enemy town (owner's ruling). A citizen still sails.
- The healer ends every effect that bites over time (poison, bleeding,
  burning) with its strength and source, and leaves the rest alone.
- "Your pardon is ready" and the pardon's question and answer name the
  side the renegade left and its keeper (`pardon_place`, `pardon_keeper`):
  the Ember Confessor in Cinderfall for the Host.
- The Warlord names the side its army takes (`Data.SIDE_NAMES`).
`test_change_sides` expected the old "Keeper" for the Host's pardon, and
`test_south` sailed from Saltmere as a renegade: both updated. Also
reviewed, from ITEMS I1 and I2: `bfe164e` (`Senses.anyone_near` counts only
living bodies of the zone; it still never says no when someone is near)
and `1f34433` (in a town queue the later one makes way): both stand.

### F11. The robot is flaky (problems 1, 8, 10, 18, 25)

These share one cause: the robot's checks run in the live world, where a
creature may wander in, an adventurer may walk off, or the character may
be hurt from the section before. Fix the robot, not the game.

1. **A quiet start for each controls section.** New robot helper
   `settle(radius := 12)`: heals the character to full health, mana and
   stamina; sets `p.last_fight` far in the past; and kills every hostile
   creature within `radius` tiles with a long `respawn_in`, except ones
   the section placed itself (pass them in). Call it at the top of each
   section that tests keys rather than the world: spells and melee, the
   forge, meditation and hiding, the gladiator's paralysis.
2. **Problem 18** (F6 does not sit the character): `settle()` before F6
   fixes the likely cause. Also rename the two checks called "the HUD
   says so" to "the HUD says dead" and "the HUD says meditating", and
   print the console's last line when F6 fails.
3. **Problem 1** (the cleric's 27 gold). The note's guess, a death on the
   walk, cannot be right: a character who dies with under 10,000 gold
   drops all of it (`World._kill`), leaving 0, not 27. Three gold went
   somewhere. Known costs of 3: a healer mending 5 or 6 missing health
   (`World.heal_price`, one gold per two points), or a bundle of throwing
   knives. Do not guess further: at the end of every section, `note()`
   the character's gold and health, run `PLAYTEST_ONLY=cleric
   PLAYTEST_REPEAT=10`, and read where the gold drops. If it is the
   healer, the robot pressed E facing the healer while hurt; `settle()`
   (full health, so the price is 0) hides it, but fix the walk too.
4. **Problem 10, the melee chain** (the wolf never closes in). With
   `settle()` the section places its own wolf beside the character; keep
   the prints the problem's notes ask for until five runs in a row pass.
5. **Problem 10, "Valemoor is full of people".** The check counts once,
   at one moment, and wants 10. First find out where the others are:
   when it fails, print for every adventurer whose `home_zone` is
   Valemoor's zone its zone, activity and whether it is alive. Then
   choose: if they are simply out hunting, wait up to 30 seconds for the
   count (`wait_until`) and lower it to what the print shows is always
   reached; if they are stuck or dead, that is a game bug to report, not
   a number to lower.
6. **Problem 25** (team sections). After each wait for the placed
   adventurer to ask, walk beside it with `_catch` before waiting again.
   Give the placed adventurer `home` at its tile and enough health that
   a creature cannot kill it; `settle()` first.
7. **Problem 8** (a paralysis not in the console): keep the print the
   notes describe; with `settle()` and the gladiator's own creature it
   should either stop or show its cause.

Done when: the full robot passes five runs in a row, and
`PLAYTEST_ONLY=teams,team_invite,team_panel PLAYTEST_REPEAT=5` passes.

**Built 2026-12-01.** Items 1 to 7 as written, with what the prints
showed (PLAN problems 1, 8, 10, 18 and 25 say each in full):
- Item 3: ten cleric runs never showed 27 gold; the gold watcher stays.
- Item 5: everyone was in town; the count now keeps the most seen over
  the watch, at 10.
- Not foreseen here: the robot could walk out of the zone (a held key
  carries it a tile past an exit), and that was the stuck cleric. Routes
  keep a tile off exits; `settle()` moves it off the edge.
- Also not foreseen: a lapsed invitation, the loot check's 30 gold, and
  hiding running out of stamina (each fixed in the robot).
Robot speed, asked for during this step: `tools/robot_all.sh` runs one
full run split by flow over four windows (about 90 s instead of five
minutes); `tools/robot_changed.sh` runs only the sections a change can
affect, spread over windows, and nothing when `tools/same_world.sh` proved
the change; a watchdog ends a section stuck for 150 s. By the owner's
choice, gathering and crafting left the normal run (flows `wood` and
`smithing`, run by name), the Greymane fight is skipped, and the busy
world watches 5 + 5 s in a shared run. Verification: five full runs in
a row passed (79 to 107 s each, 0 failures); the three team sections
passed five times each; `wood` and `smithing` pass (21 s); unit tests 0
failures.

### Left to the owner

- **5, 11, 12:** balance (the hard early game, the gladiator's 1.46 at
  level 1, Frenzy's numbers). 11 done (BALANCE P3, `ff22afb7`), 12 done
  (BALANCE B5, `3d8429d9`); 5 still open in `docs/BALANCE.md`.
- **2, 3, 15:** art, in `docs/ART.md`.
- **6, 7:** the README's key table; the size of `assets/` in git.
- **16:** scrolls move to the magician in `docs/ITEMS.md` step I7 (built,
  `57967cdb`).
- **24, other bullets:** roles only in the player's zone until A7; the
  bag guard in a zone with no town.

### Already closed, to tidy in PLAN.md

In problem 9: the town jams (fixed 2026-12-01), the swaying at walls
(fixed in A2), and the dead code in `Brain` (the file was deleted in A6).
Move those bullets out of the open list. (Done 2026-12-03: marked
closed in place in PLAN.md, with problems 17 and 21's third bullet.)

## 4. Order

| # | Step | Changes behaviour | Size |
|---|---|---|---|
| 1 | F1 teammates heal each other | yes (a bug) | one line and a test |
| 2 | F2 followers stop circling | yes | medium |
| 3 | F3 "Wait here" holds | yes | small |
| 4 | P1 team update when due | no | three lines |
| 5 | P2 timers and NPC kind | no | small |
| 6 | P3 quiet zones | no | medium (the count must be exact) |
| 7 | P4 fighters' spell and sight | timing | small |
| 8 | P5 healers every 4 ticks | timing | one line |
| 9 | P6 cheaper look | no | small |
| 10 | Budgets lowered, Bench log | - | - |
| 11 | F11 the robot | robot only | medium |
| 12 | F5, F6, F9, F10 | small | small each |
| 13 | P7 grid kept up to date | order of finds | large; ask the owner first |
