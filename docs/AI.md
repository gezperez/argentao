# The AI engine: analysis and plan

Written 2026-11-30 as a plan; most of it is built since (see "Where it
stands"). This file is
the whole AI plan and stands alone: sections 1 to 5 are the design,
section 6 is step-by-step orders for whoever builds it, section 7 the
owner's decisions. It replaces the
"brain" half of `docs/PEOPLE.md` section 4 as the thing to build from; the
targeting rules of PEOPLE section 6 (threat, tokens, claims, courage) stay
as they are and move into the engine unchanged. Section 4 designs teams
(you and adventurers, and adventurers among themselves).

Read with `docs/PLAN.md` 3.3 (the invariants: node-free, ticked, seeded,
no `class_name`, saves are JSON).

## Where it stands (2026-12-03)

The project is in a wrap-up round; the owner plans the next one.

**Done:**
- A0 to A3, bench, senses, steering, dormant creatures (`28d6adbe`).
- H1 to H3 and G1, spells on friends, cures, warrior techniques, the
  level gap (`512893c9`).
- A4 the reasoner (`6a5aa281`), A4b task lists and memory (`9bd0d167`).
- T1 teams (`142313af`), T2 sharing (`6adc1f17`), T3 they ask
  (`ed178ae6`), T5 the team window (`17c3171b`), T4 roles (`e5fe1321`).
- A5 creatures and soldiers (`3bae0ec7`), A6 townsfolk; `sim/brain.gd`
  deleted (`2077c1fd`).
- A7 tiers: replaced by `docs/SPEED.md` S5 (`7ab3b7a0`), and far zones now
  run in outline (SPEED S7).
- Since: prey is a creature no friendly character is already going for
  (`bdb47f0f`).

**Next steps, in order:**
1. A8 overlay and curves: the F3 overlay first (no rule change), then each
   switch made a curve, one at a time, each with the owner's yes and its
   own scenario test. Waits for the owner to put it in a round.
2. A9 a creature that heals itself: only when the owner names one.
3. Small things in `docs/PLAN.md` section 6: the "100 teams" bench case
   (problem 21) is not built; the reasoner's `Callable` cost (problem 19)
   only if speed needs it again.

**Open questions for the owner:**
1. A8: build the overlay now? Which switch becomes a curve first: `flee`,
   `rest`, `pick_fight` or `invite`?
2. A9: which boss or special creature heals itself, if any?
3. Team roles (back members keep range, front first) run only in your
   zone: should far teams follow them too, now that far zones run in
   outline?
4. More spells for friends (blessings), and trading and duels with
   adventurers (section 7, "Still open" 4 and 5): wanted, and when?
5. The choices "chosen by the plan" in section 7 stand unless overruled:
   any to change?

---

## 1. What exists today

Three separate AIs, each written by hand:

| Who | Where | Shape |
|---|---|---|
| Creatures and soldiers | `World._ai`, `_choose_target`, `_use_abilities` (`sim/world.gd` 2371-2602) | One function: target from the threat table, then abilities in a hard-coded `match`, then melee, ranged cast, or walk |
| Adventurers | `Brain.think`, `_decide`, `_act` (`sim/brain.gd`) | A chain of about fifteen `if ... return` rules that sets `e.activity` (a string), then a `match` on that string |
| Townsfolk | `Brain.townsfolk` | A small errand loop |

### 1.1 What is good and must be kept

- Deterministic, node-free, testable headless. 50 rule tests cover it.
- Decisions every `DECISION_TICKS` (10), staggered by id; acting every tick.
- Threat tables with switch margins, attack tokens, claims: sound, standard
  practice, working.
- Shared distance fields for town goals (`World.flow`) and the queues and
  detours that keep walkers apart (nobody swaps places since TWEAKS R6).
- Same rules as the player: agents go through `try_move`, `try_attack`,
  `try_cast`, `use_item`.

### 1.2 What makes it hard to extend

1. **PEOPLE 4.1 was never built.** The design says "utility scores from
   `Data.AI_CURVES`". There is no such table. `_decide` is a priority list
   whose order *is* the design: a new activity means finding the right
   line among fifteen early returns and re-checking every rule below it.
   Personality (`bold`, `greedy`, `loyal`) is spread through the conditions
   as magic numbers.
2. **Creatures cannot share anything with adventurers.** A creature that
   flees when hurt, keeps its distance, heals a pack mate or guards a spot
   needs new branches in `_ai`. Each chosen ability is a `match` arm in
   `_use_abilities`; each has its own bespoke field on `Entity` (`gaze`,
   `rain`, `flank_until`).
3. **State is scattered.** An activity's progress lives in loose `Entity`
   fields (`loot_at`, `errand`, `wait_until`, `logout_at`, `blocked_ticks`,
   `booked`, `goal`), each added to save and load by hand.
4. **No way to see why.** F3 shows the activity name, not the scores or the
   rule that fired.

### 1.3 What it costs (measured)

`godot --headless`, the full world at the evening peak, 2,400 ticks after a
60 second warm-up: 39 zones, 600 adventurers, 872 creatures, 70 townsfolk,
39 soldiers.

| Part | Per tick |
|---|---|
| Whole tick | **14.1 ms average, 25.0 ms worst** (budget: 50 ms) |
| Adventurers | 7.7 ms (deciding 3.3, fighting 2.3, town 0.7, the rest 1.4) |
| Creatures | 4.0 ms |
| Townsfolk | 0.2 ms |
| Cooldowns, effects, regen (the loop itself) | about 2.2 ms |

That is 28% of a core on average and half the budget at worst, before the
world grows to the 1,000 adventurers and 120-150 areas PEOPLE 7.3 aims for.
PEOPLE section 7 still quotes 1.4 ms; that was before adventurers.

Where the time goes:

1. **Every look around scans the whole zone.** `Brain._scan` walks every
   entity of the zone for each decision; `_foes_on` walks it again (every
   tick while fleeing or logging out); `_nearby_pile` walks every pile;
   `_choose_target` walks every fighter; `rally` walks everyone. Cost grows
   with the square of a zone's population, and towns hold 60.
2. **Path searches are thrown away after one step.** `path_step` is a
   breadth-first search with a `Dictionary` and a `Vector2i` queue, run
   again for the next step. Creatures call it on *every* step toward a
   target (no straight-step shortcut as adventurers have). A search that
   finds no way explores the whole radius: 0.38 ms measured at radius 18,
   repeated every 5 ticks while blocked.
3. **Everything runs at full detail everywhere.** A creature in a zone
   with nobody to fight still runs `_ai` and rolls the dice every tick; a
   zone ten maps from the player costs the same as the one on screen.
4. **Small waste in hot paths**: a `Dictionary` built per scan, two
   `sort_custom` calls with lambdas where only the nearest is used,
   untyped `w` and `e` parameters (GDScript cannot use its typed fast paths).

Micro-benchmarks on this machine (Godot 4.7.2), to settle design choices:
a `Callable.call` costs 86 ns against 80 ns for a direct static call, so a
table of functions is free; a `match` on ints is no faster. A packed-array
search is only 1.6 times faster than the `Dictionary` one (236 against
381 microseconds), so the win is in **searching less often**, not in
searching faster.

---

## 2. What the practice says

Research for PEOPLE.md already chose "utility on top, small scripts below",
threat tables, tokens and simulation level of detail. This round looked at
how to build that so it scales and stays easy to extend.

- **Decisions as data (Guild Wars 2: Heart of Thorns).** Each thing an
  agent can do is a *decision* with a list of *considerations*. A
  consideration is one input normalised to 0-1 between two "bookends",
  passed through a response curve; the decision's score is their product.
  Archetypes are just different lists of decisions. Designers built over a
  hundred reusable patterns and assembled new creatures from them in
  minutes.
- **Zero vetoes, cheap first.** Any consideration scoring zero drops the
  decision and stops its scoring at once. So mandatory switches ("not
  rooted", "not mid-action") come first and expensive ones (line of sight,
  path distance) last. The GW2 team credits this ordering for much of
  their performance.
- **A small palette of preset curves**, not free-form ones. Monotonic
  unless a peak is truly wanted (keeping an enemy at arm's length).
- **Runtime and cooldown as considerations**, to stop one decision
  repeating forever or two decisions strobing.
- **Inertia.** A bonus for the decision already running, so the agent
  stays committed until something clearly better appears.
- **Dual utility (Zoo Tycoon 2).** Give each option a *rank* and a
  *weight*: take only the highest rank present, drop options far below the
  best weight, then pick (best, or weighted random for variety). Ranks
  express "survival beats errands" without tuning numbers against each
  other; that is exactly what the order of `_decide`'s rules does today.
- **Proxy variables.** Prefer a cheap stand-in (a time constant, a count
  of allies near) over an exact model; players supply the story.
- **Influence by stamping.** Count friends and foes per map cell once, and
  let every agent read the cells around it, instead of each agent counting
  everyone.
- **Cached, shared, reference-counted flow fields** for goals many walkers
  share; discard when nobody uses them.
- **Scheduling ("egocentric AI").** Give each process a period and an
  offset; pick periods that do not all land on the same tick (primes or
  staggered offsets); give agents far from the player longer periods and
  cheaper behaviour. Decisions once or twice a second are enough.
- **Typed GDScript** uses faster instructions when types are known at
  compile time; the gain needs types everywhere in the hot loop.

Sources are at the end.

### 2.1 Is this the right architecture? (review, 2026-11-30)

Checked against the alternatives, for "clever, and still fast":

| Approach | Verdict here | Why |
|---|---|---|
| **Utility scoring over data** | Keep as the core | Proven at MMO scale (Guild Wars 2); cost per decision is a few multiplications; new behaviour is data |
| **Behaviour trees** | Not needed | Our actions are a handful of steps each; a tree library would add structure with nothing to put in it |
| **GOAP (search-based planning)** | Rejected | A search per agent per decision, times 600 agents; hard to tune; our action space is small. One practitioner's report: too heavy for hundreds of agents in real time |
| **HTN (task decomposition)** | Take the cheap half | Fixed task lists as data give multi-step behaviour with no search (3.8) |
| **Layered group AI** | Add | The literature agrees on one thing: a layer for the group's goal above a reactive layer per agent. The first draft of this plan had no group layer (3.7) |
| **Learned agents, language models** | Rejected | Not deterministic, so they break the seeded simulation and its tests; far too slow for 600 agents twice a second; would need downloads (PLAN ground rule 8) |

So the core stands, and four things were missing for "clever". They are
now in the plan:

1. **A group layer** (3.7): a party or a pack shares a target, a place and
   an intent. Without it, companions are just people standing near you.
2. **Task lists** (3.8): several steps in order, as data, without a planner.
3. **Memory** (3.9): where the enemy was last seen, where it died, who
   helped it. Cheap, and the largest part of seeming clever.
4. **Scoring targets, not only actions** (3.2): the best of a few
   candidates by fit, not the nearest.

And one rule for the cost: **cleverness follows the player.** Tactical
positioning, target scoring and speech run in full only in the player's
zone (tier 0); elsewhere agents use the cheap forms. Nobody sees the
difference, and the targets in section 5 hold.

---

## 3. The engine

One engine for creatures, soldiers, adventurers and townsfolk, in
`sim/ai/`. Five parts per agent, each replaceable on its own, with a group
layer above (3.7), task lists (3.8) and a small memory (3.9):

```
 senses  ->  reasoner  ->  actions  ->  steering
 (what is     (what to      (how, tick    (one step,
  around)      do)           by tick)      paths)
        \________ scheduler (who thinks when) ________/
```

Rules that hold for all of it:

- Still node-free, seeded and deterministic. **Nothing may depend on
  wall-clock time.** Budgets are counts (agents per tick, searches per
  tick), never microseconds; the frame slicing in `step_some` stays the
  only place time is read, and it never changes results.
- Agents still act only through `World.try_*`. The engine holds no rules.
- No `class_name`; scripts are `preload` constants; all functions static.
- Content is data: a new archetype is a table entry, not code.

### 3.1 Senses (`sim/ai/senses.gd`)

- **A grid of buckets per zone**: 8x8-tile cells, each a list of the
  entities standing in it, split into characters, soldiers and creatures.
  Rebuilt once per zone per tick inside the loop `_step_zone` already runs
  (it replaces `_fighters`). Rebuilding beats updating in place: no stale
  entries to chase through `try_move`, `_swap`, `_pull`, death and zone
  travel, and the pass is one append per entity.
- **Counts per cell** for each side (the stamped influence map, at bucket
  resolution): "allies near" and "enemies near" become nine cell reads.
  Added when a consideration first needs them (not in step A1).
- **Ground piles** in the same buckets.
- **A percept per agent**, filled once per decision from the buckets
  around it and reused by every consideration and by the action until the
  next decision: nearest foe on it, nearest enemy character, ally in
  trouble, best prey, nearest pile, counts, own health share. Scratch
  arrays are reused, nothing is allocated per decision, and the nearest of
  each kind is found in the same pass (no sorting).
- Queries: `near(pos, radius, kind)`, `count(pos, radius, side)`. `rally`,
  `_claimed_by_other` and `Events.target_for` use them too.

### 3.2 Reasoner (`sim/ai/reasoner.gd`)

Dual utility over data.

```gdscript
# sim/ai/profiles.gd
const PROFILES := {
    "adventurer": ["survive", "combat", "party", "errands", "field"],
    "beast":      ["combat_beast", "wander"],
    "townsfolk":  ["errand", "idle"],
}   # an illustration: the tables to build are in section 6
const PACKAGES := {
    "survive": [
        {"do": "flee", "rank": 90, "why": [
            ["foes_on_me", "switch"],
            ["no_red_potions", "switch"],
            ["hp_share", "below", "flee_at"]]},
    ],
    "field": [
        {"do": "loot", "rank": 20, "why": [["greedy_for_bags", "switch"], ["pile_distance", "falling", 0, 8]]},
        {"do": "hunt", "rank": 20, "why": [["prey_distance", "falling", 0, 12], ["hp_share", "rising", 0.3, 1.0]]},
        {"do": "roam", "rank": 0,  "why": []},
    ],
}
```

- A **profile** is a list of **packages**; a package is a list of
  **options**; an option names an action, a rank and its considerations.
  A creature template gets `"ai": "beast"` (the default) in `Data.NPCS`.
- A **consideration** is `[input, curve, parameters...]`. Inputs are named
  functions in `sim/ai/inputs.gd` reading the percept (`hp_share`,
  `foes_on_me`, `prey_distance`, `allies_near`, `potions_short`,
  `bag_full`, `odds` for the courage rule, `far_from_home`,
  `event_here`, `session_over`). Curves come from a palette of seven:
  `switch`, `not`, `below`, `above`, `rising`, `falling`, `bell` (their
  formulas are in step A4).
  Parameters may name a personality trait (`"flee_at"` reads boldness), so
  personality lives in the table.
- **Compiled once at load** into arrays of `Callable`s and floats; nothing
  is looked up by name while the game runs.
- **Scoring**: options are walked from the highest rank down. Within an
  option, considerations multiply; a zero ends that option at once.
  Once an option has scored above zero, lower ranks are not scored at
  all. Considerations are listed cheap first; anything needing line of
  sight or a path comes last.
- **Inertia**: the running option's score is multiplied by 1.2, and an
  action may declare a minimum commitment in ticks.
- **Picking**: the best score wins. Weighted random among options within
  25% of the best is opt-in per package, for variety where a wrong choice
  costs nothing (errands, idling); it draws from the world's RNG as today.
- **Targets are scored too.** An option that needs a target (hunt, pick a
  fight, assist, heal) scores up to three candidates from the percept and
  keeps the best: prey by level fit, health left, distance and whether it
  is claimed; an enemy by the odds; an ally by how hurt it is. In tiers 1
  and 2 it takes the nearest, as today.
- **Why**: the winner's name and its considerations' values are kept on
  the agent for the F3 overlay and for tests.

The example above is where the tables end up (after step A8). **The first
port uses only on/off considerations and a different rank per option**, so
it is exactly today's list of rules in today's order and changes no
behaviour; that table is in step A4.

### 3.3 Actions (`sim/ai/actions/*.gd`)

One small file per action, the same three functions each:

```gdscript
static func start(w, e, m: Dictionary) -> void      # m is e.mind: the action's own state
static func tick(w, e, m: Dictionary) -> int        # RUNNING, DONE, FAILED (and HANDOVER, SKIP: section 6)
static func stop(w, e, m: Dictionary) -> void       # hand back tokens, queue place, claims
```

- First set, ported from today's code: `fight` (melee, bow and spell, as
  `Brain._fight` does), `flee`, `loot`, `rest`, `roam`, `follow`,
  `town_trip`, `return_home`, `event`, `logout`, `errand`, `hold_post`,
  the creature's `creature_melee`, `creature_cast`, `creature_chase`,
  `creature_wander`, plus one per chosen creature ability (`fury`,
  `gaze`, `charge`, `rain`, `rally`, `pull`, `pounce`).
- **State lives in `e.mind`**, one dictionary saved and loaded whole: a
  new action adds no field to `Entity` and no line to the save code. The
  existing loose fields (`loot_at`, `errand`, `wait_until`, `logout_at`,
  `gaze`, `rain`, `flank_until`) stay where they are at first, because
  `World` and the view read them; they can move in later, one at a time.
- `DONE` or `FAILED` makes the agent decide again at once, as
  `e.activity = ""` does today.
- **Abilities become options**, not a `match`: "use `gaze`" is an option
  in the creature's combat package with considerations (ready, in range,
  line of sight) and the `gaze` action. A new ability is one action file
  and one table line.
- Town spots (PEOPLE 5) stay the smart objects they already are: the
  `errand` and `town_trip` actions ask the spot what to do there.

### 3.4 Steering (`sim/ai/steer.gd`)

- `toward`, `away`, `keep_range`: `_step_toward`, `_step_away` and the
  creature's inline stepping fold into it. `walk_to` (town flow fields,
  swapping places) stays in `World` as it is.
- **Straight step first for everyone** (creatures included): most steps
  need no search.
- **Keep the path.** A search returns the whole route; the agent keeps up
  to 8 steps (saved fields on `Entity`) and follows them, searching again only when a
  step is blocked or the goal has moved more than 2 tiles.
- **Give up for longer.** After a failed search the agent waits 1 second,
  then 2, then 4 before trying again, in place of every 5 ticks.
- **Searches on packed arrays** with a generation stamp per zone (no
  allocation per search), and a **cap per zone per tick** (8); agents over
  the cap take the straight step or wait a tick.
- **Flow fields for every shared goal**: zone exits, the event point, the
  hunting ground's centre, as town spots have today. At most 16 per zone,
  the least recently used dropped. Rebuilt when fixed folk move (they do
  not, today).

### 3.5 Scheduler (in `World.decision_ticks`)

Who thinks when, by how much anyone could notice.

| Tier | Which zones | Decisions | Acting |
|---|---|---|---|
| 0 | The player's | every 10 ticks (today) | every tick |
| 1 | One exit away | every 20 ticks | every tick |
| 2 | The rest | every 40 ticks | every tick |

Two tiers already exist (`World.decision_ticks`, built 2026-11-30: 10
ticks in the player's zone, 20 elsewhere). Step A7 makes it three.

- Tiers depend only on the zone graph and where the player is: simulation
  state, so determinism holds. A fight left behind still plays out by the
  full rules (owner's requirement in PEOPLE 7); far agents only take
  longer to change their minds.
- **Dormant creatures.** A creature with an empty threat table, no
  ability in progress, and no character (for a soldier: no other soldier
  either) in its bucket or the eight around it does nothing that tick:
  no target choice, no dice. It keeps its cooldowns and regen. One
  wander step per second replaces the 3% roll per tick. Soldiers of
  opposite sides still find each other with no character in the zone
  (event squads fight unwatched). This is the biggest single saving for
  creatures and costs nothing visible.
- **Bookkeeping, later and only if needed**: cooldown fields could become
  "ready at tick N" stamps, so nothing is decremented per entity per
  tick. It touches many files; step A3 says when it is worth doing.
- Offsets stay `id % period`, which spreads agents evenly; periods of 10,
  20 and 40 share ticks only as much as the offsets allow.
- If a later world outgrows this, the next step is PEOPLE 7's batch
  stepping of far zones. Not planned now.

### 3.6 Seeing and testing it

- **F3 overlay**: activity, target, and the winning option with its
  considerations' values; a second press lists the top three options.
- **`tools/ai_bench.gd`**: the measurement in 1.3 as a tool, printing the
  table and exiting non-zero over budget. Run after every AI change.
- **Scenario tests** per option in `tests/run_tests.gd`: build a small
  world, assert the option chosen and the value of the consideration that
  decided it.
- **A table test** like `test_roster`: every profile names existing
  packages, every option an existing action, every consideration an
  existing input and curve, every creature template an existing profile.

### 3.7 Groups (`sim/ai/group.gd`)

A layer above the single agent, used by parties (section 4), creature
packs and event squads.

- **A group is a record on the world**, saved: members, leader, and a
  small **blackboard**: `intent` (hunt, travel, rest, resupply, regroup),
  `focus` (the shared target), `anchor` (where the group is: the leader's
  tile, or a camp), `threats` (who struck a member).
- **Updated once per decision period per group**, not per member. The
  leader's choices write it (an AI leader's reasoner, or what the player
  does); members' considerations read it (`group_focus`, `far_from_anchor`,
  `group_resting`). Coordination costs one small update per group.
- **Roles from what the member is**: front (melee classes), back (archers,
  casters), mender (clerics). A role is a package added to the member's
  profile while it is in a group: front engages the focus first, back
  keeps range behind the front, the mender watches the members' health.
- **Slots, not a blob**: each member has a slot around the anchor (behind
  and beside the leader, by the way the leader faces). Following means
  walking to its slot, so members do not queue in a line or stand on the
  leader's path.
- Packs use the same record: a pack leader's `rally` and "call the pack"
  become group options. Event squads (`guard_post`, escorts) too.

### 3.8 Task lists (`sim/ai/tasks.gd`)

Some options are several actions in order. They are written as data, with
no planner:

```gdscript
const TASKS := {
    "town_trip": ["walk:merchant", "queue", "trade", "if:gold_to_bank", "walk:banker", "queue", "bank", "return_home"],
    "regroup":   ["walk:anchor", "wait:group_ready"],
    "follow_out": ["walk:exit_leader_took", "cross", "walk:slot"],
}
```

The running list and its position live in `e.mind`. A failed step fails
the list and the agent decides again. This replaces the hand-written
`_town` state machine and is how "follow the leader through an exit" and
"go and buy potions, then come back to the party" are written.

### 3.9 Memory (in `e.mind`, small and bounded)

- **Last seen**: where its target was when it lost sight of it; it goes
  there before giving up, in place of forgetting at once.
- **Bad places**: the zone and level band where it last died; `hunt`
  scores that ground lower for a while.
- **People** (adventurers only, at most 8 entries; when full, the entry
  nearest zero is dropped): a
  number from -100 to 100 for characters it has dealt with. Fighting
  beside it, healing it or saving it raises the number; taking its claimed
  kill, leaving it in a fight or striking it lowers it. Used by teams
  (section 4) and by greetings.
- All of it is plain numbers in the save. Nothing is remembered per tick.

---

## 4. Teams

Owner (2026-11-30): "make teams with AI characters of my faction, so they
follow me and we train or fight together; other AI characters could do the
same; some are friendly and ask to team up, others do not want to."
PEOPLE.md listed this under "Later".

### 4.1 What exists

- `Entity.party` holds the leader's entity id. Only `Sessions._bring_friends`
  ever sets it: friends who log in together.
- A member follows the leader when more than 4 tiles away, takes the
  leader's target, and always helps (`brain.gd` 115-131, 585).
- **You cannot join one.** `World.talk` answers only for `kind == "npc"`;
  facing an adventurer and pressing E does nothing.
- The leader is looked up in the member's own zone, so **a party breaks
  the moment its leader changes zone**. Nothing follows through an exit.
- No shared experience, no shared claim, no party interface, no way to
  leave, no invitations between adventurers in the field.

### 4.2 The team

- A team is a **group** (3.7) of 2 to 4 characters, you included or not:
  Concord with Concord, the Ember Host with the Ember Host, renegades
  with renegades or with the Ember Host. It is a record on the world
  that finds its members in any zone, so it survives zone changes, death
  and saving. A member who logs out leaves it.
- Members share claims (a teammate's creature is yours to strike), are
  never each other's targets, and count as friends in the courage rule.
- **Experience**: a kill's experience is split evenly among the members
  within 15 tiles in the same zone, whatever their levels. A creature
  still gives its whole experience; the team divides it, with no bonus.
- **Loot** stays the killer's for the 30 seconds it already does; AI
  teammates never take a pile you own, greedy or not.

### 4.3 Asking, and being asked

**You ask.** Face an adventurer of your side, press E. The same question
box the harbour master uses opens: *Team up*, *Never mind* (trade and
duels can join this list later). The answer comes from a score, like any
other decision:

| Consideration | Effect |
|---|---|
| May team with you (4.2), team not full | switches: no if any fails |
| Already in a team | no |
| Level gap | 1 within 3 levels, falling to 0 at 10 |
| **Sociable** (a new trait, 0-1, set at birth like bold, greedy, loyal) | the main term: loners score near 0 whatever else is true |
| What it remembers of you (3.9) | raises or lowers |
| Time left in its session | 0 under 10 minutes |
| Busy (town trip under way, fleeing) | "ask me later" |

It says yes above a bar and tells you why when not, in its own voice: "I
hunt alone.", "You're a bit green for where I'm headed.", "I'm about to
turn in.", "After what you did at the Marches? No." No dice: the same
person in the same state gives the same answer, so asking again does
nothing until something changes.

**They ask.** `invite` is an option in a `social` package for sociable
adventurers hunting alone: someone of its side and level is hunting the
same ground, or has just fought beside it. To another adventurer, the
other's score answers at once. To you, it says a line aloud ("Anyone for
Greywood?") and a small prompt appears with a key for yes; doing nothing is no.
It never pauses the game or takes your input, never appears while you
fight, goes away after 10 seconds (taken as no), and the same person does
not ask again for 10 minutes.

So teams also form between adventurers in the field, not only among
friends who log in together, and you meet both kinds: the one who asks
you first and the one who will not have you.

### 4.4 Together

The team's blackboard (3.7) carries it:

- **Following.** Each member walks to its slot near you. Over 12 tiles
  behind, it drops what it is doing to catch up and says so; when you take an exit it
  follows through the same exit and arrives beside you (a task list, 3.8).
  Dungeon floors too.
- **Fighting.** Your target, or whatever is on you, is the team's focus.
  Front members engage it first; back members shoot from behind them;
  a mender heals whoever is lowest. Mend and Greater Mend heal only the
  caster today; step H1 lets them reach any character of the caster's
  faction, for you as well. Everyone still flees,
  drinks and uses abilities by its own rules.
- **Resting.** Out of a fight, hurt members sit when you stand still, and
  say when they are ready. They do not hold you: walk on and they come.
- **Town.** In a town, members run their own errands and regroup at the
  gate you leave by. A member short of potions in the field tells you
  first ("I'm nearly out."), and goes alone and returns if you do not turn
  back.
- **When you die**, they hold the ground near your bag for a minute, then
  wait for you for five.
- **With an AI leader** the same rules run with the leader's reasoner
  writing the intent: it picks the hunting ground, calls rests when a
  member is low, and leads the town trip when half the team is short.

### 4.5 Leaving

- You: a team menu (a key, and a panel listing members with their health)
  with *Wait here*, *Follow me*, *Leave the team*; E on a member offers
  *Part ways*. You always lead a team you are in.
- They leave by themselves, saying why: their session ends; you lead them
  somewhere far above or below their level; you strike your own side;
  what they remember of you drops below a bar (you keep leaving them in
  fights); the leader stays offline.
- Parting on good terms raises what they remember of you: next time they
  greet you by name and are likelier to ask.

### 4.6 Cost

One blackboard update per team per half second; a follower's decision is
three considerations and a slot lookup; members of a team share one flow
field toward the anchor. Teams of adventurers off-screen run the same code
in the cheaper tiers. No measurable change to the budget is expected;
`tools/ai_bench.gd` gets a case with 100 teams to prove it.

---

## 5. Targets

| | Today | After |
|---|---|---|
| Average tick, today's world | 14.1 ms | 5 ms or less |
| Worst tick | 25.0 ms | 12 ms or less |
| 1,000 adventurers, 120 areas | not measured (projected over 30 ms) | 15 ms or less |
| A new creature behaviour | edit `World._ai` | one line in `Data.NPCS` |
| A new activity | edit `_decide`, `_act`, `Entity`, save, load | one action file, one table entry |
| A new chosen ability | a `match` arm and an `Entity` field | one action file, one table entry |

The "after" numbers are goals to verify with `tools/ai_bench.gd`, not
measurements.

---

## 6. Build orders

Written so that someone who has not seen the design discussion can build
each step alone. Read 6.0 before any step. Do the steps in the order of
6.1; do one step per sitting; finish it (tests, bench, notes) before the
next.

### 6.0 Rules for whoever builds this

**Before you write anything**

1. Read `docs/PLAN.md` sections 2, 3.3 and 4. They are not optional.
2. Read sections 1 and 3 of this file, and section 4 before any T step.
3. Open the functions the step names and read them whole. **This file
   names functions, not line numbers**: the code moves. Find them with a
   search for `func name`.
4. Run the tests and the bench, and keep the output to compare against:

```bash
tools/test_all.sh                                               # all rule tests (~35 s)
TESTS=ai godot --headless --path . --script res://tests/run_tests.gd   # the AI group while working
godot --headless --path . --script res://tools/ai_bench.gd      # exists after A0
```

**While you work**

- **Port, do not redesign.** Where a step says "same behaviour", the game
  must make the same choices as before. Improving a rule is a different
  step (A8) and needs the owner.
- **Nothing reads the clock.** No `Time.*` in any decision. Budgets are
  counts. (`Time.get_ticks_usec` stays only inside `if w.profile:`.)
- **Whatever changes behaviour must be saved.** `test_persistent_world`
  loads a save and checks the world goes on exactly as the saved one
  would. A kept path, a back-off timer, a memory entry, a team: all go in
  the save. The only things not saved are pure caches that are rebuilt
  identically from saved state (the bucket grid, flow fields).
- **Saves come back as floats.** Cast every number with `int()` on load.
  Dictionary keys come back as strings: convert them (`int(key)`).
- **Old saves must still load.** Read new fields with `.get(name, default)`.
- **Ties are broken the same way everywhere**: nearer first, then lower
  entity id. Never rely on the order a `Dictionary` happens to iterate in
  for a choice between two candidates.
- **Dice**: draw from `w.rng` only, and only when the old code drew at
  that point, unless the step says the dice stream may change.
- **GDScript**: no `class_name`; scripts refer to each other with
  `const X = preload("res://...")`; all engine functions are `static`;
  never write `:=` for a value read from a `Dictionary` or an untyped
  call (give the type: `var d: int = int(x["n"])`); type every local in
  hot loops.
- **Nothing in `sim/ai/` may preload `sim/world.gd`** (`world.gd`
  preloads them; the other way round is a cycle). Reach the world through
  the `w` parameter: `w.is_character(e)`, `w.distance(a, b)`.
- **`w.distance` is the larger of the two axis differences** (a king's
  move), so a "radius" is a square. Being *next to* something for a blow
  is a different test in the code (`absi(d.x) + absi(d.y) == 1`, no
  diagonals). Keep both as they are.
- **Tests call some of `Brain`'s inner functions directly**
  (`Brain._decide`, `_scan`, `_nearby_pile`, `_find_prey`,
  `_brave_enough`, in `test_adventurers` and `test_war`). When a step
  replaces one, point the test at the replacement and keep its checks
  word for word.
- Agents act only through `World.try_move`, `try_attack`, `try_shoot`,
  `try_cast`, `use_item`, `try_pickup`. The engine never changes health,
  position or inventory itself.
- **A test fails after your change**: find out what the test means before
  touching it. If the step says the dice stream changes and the test
  pinned an exact number, re-derive the number and say so in your notes.
  Never loosen a check to make it pass. If you cannot tell, stop and ask.
- **Do not commit or push** unless the owner says so (PLAN ground rule 7).
  Someone else may be editing the same files: re-read a file right before
  you edit it.

**When a step is finished**

- All rule tests pass. New tests are in the `TESTS` list of their group's
  file, `tests/test_ai.gd` for this plan (a test not in that list never
  runs).
- The bench is no slower than before the step; write its numbers under
  "Bench log" at the end of this file with the date and the step.
- If the step touched anything the player sees, run the robot
  (`godot --path . --script res://tools/playtest.gd`, about 3 minutes,
  needs a window).
- Tick the step in 6.1 and add one line saying what differed from the
  plan, if anything.

**Stop and ask the owner when**: a rule in this file contradicts the code
in a way that changes what the player experiences; a number marked
"tunable" feels wrong in play; a step would need a new key that is
already taken (check `_unhandled_input` and `_held_input` in
`view/main.gd`).

### 6.1 Order

| # | Step | Changes behaviour? | Needs |
|---|---|---|---|
| 1 | A0 Bench (done 2026-11-30: also prints median, 99th and the worst tick's number; the world it measures is now 82 zones, budgets raised by the owner to 18,000 / 45,000 us) | no | - |
| 2 | A1 Senses (done 2026-11-30: far moves and comebacks are told to the grid with `Senses.touch`, new piles with `piles_changed`; `e.percept` is emptied after each decision, or adventurers hold each other and are never freed; `_find_prey` and `_friend_in_trouble` left as they were, unused by the game) | no (ties only) | A0 |
| 3 | A2 Steering (done 2026-11-30: the kept path is tried **before** the straight step, see the note in A2; beside a goal it may not step onto, a walker stands still without counting a failure; a found route never ends on the goal unless `onto`; the old blind step after a failed search is gone; over the search budget a walker waits a tick without penalty; `_return` clears `blocked_ticks` too; `keep_range` is written but not used yet) | paths only | A1 |
| 4 | A3 Dormant creatures (done 2026-11-30: between its decision ticks a creature with no grudge, no target and nothing under way sleeps without looking at all, since `_choose_target` only looks round at a decision; the grid is read only on its decision tick. So every idle creature, not only lonely ones, wanders by the once-a-second rule. The rings cover `aggro_range + PAD`, not `aggro_range`: one ring up to 6 tiles, two up to 14. `test_tutorial`'s `step_outside` now picks ground clear of wild creatures: under the new dice a Valemoor wolf wandered over and took the tile `kill_in_front` uses) | dice stream | A1 |
| 5 | H1 Spells on friends (done 2026-11-30: the heal event carries `from`; a friend's reflex looks only at characters that were hurt or ailing when the zone's tick began (`Senses.needy`), so one hurt mid-tick is noticed a tick later; the cheap checks come first, so the reflex costs almost nothing when nobody is in need) | yes: new rule | - |
| 5b | H2 Cures and learned spells (done 2026-11-30, owner's choices: names and numbers as listed; gates by level for now; Cure Poison learned from a scroll by any class with mana, as SPELLS.md's ladder has it, not given to cleric and paladin; Scroll of Cure Poison 100 gold, Scroll of Release 1,500; both scrolls in every merchant's list; adventurers learn each at about 40%, by name. The alchemist's Antidote already existed and was left alone. The magician (ITEMS.md I7) is not built) | yes: new spells | H1 |
| 5b | H3 Warrior spells (warrior, gladiator, hunter) (done 2026-11-30: the tools train Magic for classes with a spell that costs mana, not "has range", so the paladin's training is unchanged; a technique breaks hiding and meditation like a cast; Frenzy's icon is a colour in `Data.EFFECTS`. `compare_classes.gd` does not model Frenzy) | yes: new rule | H2 |
| 5c | G1 The far stronger are left alone (done 2026-11-30, as written; no existing test needed changing) | yes: new rule | - |
| 6 | A4 Reasoner, adventurers (done 2026-12-01: the code had two rules the table lacked, both kept as rows: `meditate` (rank 48: a caster under a third of its mana, nothing on it, not fighting, sits down and rests) and `keep_meditating` (rank 47: while meditating it keeps whatever it was doing). Each action returns `HANDOVER` by setting the next activity only, without running it that tick, as the old code did. No action needed `start` or `stop` yet, so actions have only `tick`. The reflexes went to `sim/ai/reflexes.gd`, the shared results and `step_toward` to `sim/ai/act.gd` (so the reasoner can preload the actions), and what a winning option also does to `sim/ai/effects.gd`. `test_adventurers`' claimed-creature check now asks `Senses.look`'s prey, which is what the game hunts with; the old `_find_prey` was already unused. About 0.4 ms a tick slower, see the Bench log) | no | A1, A2 |
| 7 | A4b Task lists, memory (done 2026-12-01. Tasks: on their own, 2,400 ticks of the bench world match A4 adventurer by adventurer, errands included. A `walk` step only books on the tick it joins a queue and walks from the next, as `_town` did; steps that finish at once run on in the same tick. A trip starts from its first step whenever the town option wins (`Tasks.start` also clears a wait left by an interrupted trip; before, a stale `wait_until` cut the next trip's first wait short). `Tasks.run` takes any list, for tests. Memory: `last_seen` also keeps the target's id, so an old target's spot is never searched for a new one; giving up forgets the target (`target_id = -1`), otherwise `keep_fighting` would pick it straight back up. `died_at` keeps the adventurer's own level (`_adventurer_dies` does not know the killer). Prey too strong after a death makes `hunt` score 0 instead of picking a weaker prey. People's ids are kept as strings, as the save brings them back) | small | A4 |
| 8 | T1 Teams: you and them (done 2026-12-01. `follow_out` is one action, not a task list: it is one step repeated (to the exit, across) and needs no list; dock exits are skipped, adventurers cannot sail. A member told to wait does not join the team's fight (`team_fight` has `holding` off), it only defends itself. A follower reads the leader's current target and fresh blow at once (`Group.focus_now`); with only the half-second update, it helped you first (`assist`) and then kept that fight, so `team_fight` never won. A map with no level band (0, 0) gives no `band` reason to leave. Two lines added for the answers to "Wait here" and "Follow me" (`team_hold`, `team_follow`). The bench case with 100 teams (section 4.6) is not built: T1 does not ask for it. Found and fixed on the way: `_load_world` makes each creature with a fresh id before giving it its saved one; when a body already loaded held that fresh id, it was overwritten and lost. Ids are now moved past every saved id first. `test_war`'s "friends log in together" still finds 5 or more members) | yes: new feature | A4b |
| 9 | T2 Sharing (done 2026-12-01, as written. A teammate's kill tells you "<Name> killed the <creature> (+N xp)." only when you share it (in range). `test_team_sharing` in `tests/test_ai.gd`. The bench was not run: the change is a few lines in `_kill` and one pile rule) | yes | T1 |
| 10 | T3 They ask (done 2026-12-01. "Running roam or hunting, not in a fight" is read as: its last decision was `roam` or `hunt` and nothing is on it (`may_invite`). "Not in a fight" for a candidate is: not fighting or fleeing, and no blow dealt or taken for 5 seconds (`INVITE_CALM`, the player's rule, used for everyone). Whom it asked is noted when the option wins; the player's own checks (no question open, room, no other invitation) come after, in the action, so a refusal there still counts as asked. Between adventurers the answer is spoken in a bubble (`World.speak`), not told to your console. `Group.invitee` gets the nearby characters from the input (group.gd cannot preload senses.gd, which preloads it). In the bench world, 29 invitations were heard in 3 minutes (speech is limited to one line in 20 seconds, so more were made); teams went from 73 to 69 as sessions ended, 6 of them with three members. Robot: section `team_invite`, passes in the game) | yes | T2 |
| 11 | A5 Creatures on the engine (done 2026-12-01. One `abilities` option walks `e.abilities` in its own order and hands each ready one of the seven kinds to `ability_<kind>.gd` (`use(w, e, t, id, sp) -> bool`), instead of one option per ability id: tests set a creature's abilities by hand, and a table per ability list would need a cache keyed by the list. The creatures' walk is its own (`Reasoner.think_creature`): their inputs take the target, not a percept (`sim/ai/creature_inputs.gd`), and their actions are `tick(w, e, target)`. `Profiles.SETTINGS` records "every tick, no inertia". `World._use_abilities` stays as a one-line wrapper over `Reasoner.creature_abilities`, so the tests that call it are untouched. Same world: 2,400 ticks of the bench world, every creature, soldier and adventurer the same as the old `_ai` at all 48 checkpoints; a check run confirmed the old run never touched the new code. All the tests the step names pass untouched; robot warrior flow 75 of 75. About 0.6 ms a tick slower, see the Bench log) | no | A4 |
| 12 | A6 Townsfolk on the engine (done 2026-12-01. Profile `townsfolk`: `errand` (while the place has a town) and `idle`, walked every tick like the creatures'. The errand's list (pick, walk, stay) is not kept in `e.mind`: townsfolk are saved without a mind, so the step is read from the errand fields World already saves (no errand: pick; waiting: stay; else walk), and a loaded town goes on the same. `_next_errand`'s pick, dice and all, is `errand.gd`'s `_pick`. `sim/brain.gd` is deleted; `SPEAK_EVERY` is in `sim/data.gd`. `Reasoner.think` is the one way in for adventurers and townsfolk; creatures go straight to `Reasoner.think_creature`, because World's branch already knows the kind (asking again cost 0.15 ms a tick). Same world: 2,400 ticks, all 2,623 bodies and 1,054 errands as with the old routine. `test_living_towns` passes untouched) | no | A4 |
| 13 | T4 Roles (done 2026-12-01. Rogue, not in the plan's list, is `front` ("fast and hard to hit"). The back rule is read by weapon: archers and casters keep further from the target than the nearest front teammate (`Steer.keep_range`, lo = its distance + 1); a back blade (the assassin) waits until a front teammate is beside the target, then strikes; read literally it could never strike. Only in the player's zone (`Group.front_distance`). The mender rule is in `Reflexes._mana_friend`. `team_rest` (52) sits a hurt member while its leader has not moved for 40 ticks (`moved_tick`), or when its AI leader's intent is `rest`; it says `team_ready` back above `REST_UNTIL` (`Group.member_notes`). Town: the town option's `in_team` switch became `town_allowed` (alone; leader in a town here; two minutes short of potions in the field; or leading a `resupply`); the trip ends at the member's place (`follow_slot`), not home. Lines from teammates go to your console only when you are in that team, else a bubble (`Group.tell`). The guard after your death is `g["guard"]`: to the bag for 60 s, then the nearest safe ground (`safe_rect`, else the bag), ended when you are up again here; leaving after 5 minutes is T1's `gone`. `_needs_town` moved to `Group.needs_town` for the intent. `test_team_roles`; T1's and A4's team-fight checks now expect `team_fight_front` for a warrior and test `team_fight` with a mage. Robot: the team sections wait for a calm moment and read the console's last lines (it keeps 40)) | yes | T3, A5, H1 |
| 14 | T5 Team interface (done 2026-12-01, owner's choice: a window opened by a Team button in the side panel and by L (L, C, Q, V, X and Z were free), not a panel always shown: the fixed layout has no room for one. It lists you or "not in a team" with how to join; one row per member, leader first and marked "*", level, class, a health bar, a mana bar for casters, the zone when elsewhere, "dead". While open, 1 is Wait here / Follow me, 2 Leave the team, Esc or L closes (the quick slots' 1 and 2 wait). Teammates have brass names and a brass ring; F3 adds the team's id, intent, focus and "waiting". Console: "<Name> joins you.", "<Name> leaves: <its line>", "You leave the team." under Talk. Leaving is `World.leave_team`, the orders `World.set_team_hold`, the rows `World.team_rows`. Robot: section `team_panel` (Team button, L, both rows with bars, Wait here by click and Follow me by 1, a shared kill at +50 of 100, Leave the team by click, Esc); it does not cross a zone, which the rule tests do) | view only | T1 (may come any time after) |
| 15 | A7 Tiers (replaced by `docs/SPEED.md` S5, built 2026-12-01) | far zones only | A5 |
| 16 | A8 Overlay and curves | yes, one curve at a time | A6 |
| 17 | A9 A special creature heals itself (optional) | yes | A5 |

Steps 1 to 4 are pure speed and can ship without the rest. G1 stands
alone, and H2 and H3 need only H1; they can be built at any point. H1 stands
alone and can be built at any point.

---

### A0. Bench

**Goal:** a repeatable measurement, so every later step can prove itself.

**Build** `tools/ai_bench.gd` (`extends SceneTree`, work in `_init`, end
with `quit(code)`):

1. Build the full world exactly as `session_world(600, 20.0)` does in
   `tests/run_tests.gd` (copy that function's body; seed 7).
2. Step 1,200 ticks to warm up. Then set `w.profile = true`,
   `w.prof = {}`, step 2,400 ticks, timing each `w.step()`.
3. Print: counts of entities by kind (player, adventurer, creature,
   soldier, townsfolk); average and worst tick in microseconds; every
   key of `w.prof` divided by 2,400, largest first.
4. Exit 1 if the average is over `BUDGET_AVG_US` or the worst over
   `BUDGET_WORST_US` (constants at the top; start them at 16,000 and
   30,000, and lower them as steps land).

**Also add counters** (only counted when `w.profile`): `n:scans` in
`Brain._scan`, `n:path` in `World.path_step`, `n:path_failed` where it
returns `Vector2i.ZERO`, `n:decide` in `Brain._decide`.

**Done when:** it runs headless in about a minute and its numbers are in
the Bench log. Expect roughly the table in 1.3 (the far zones now decide
half as often, see 3.5, so "deciding" may already be lower).

---

### A1. Senses

**Goal:** nobody walks the whole zone to look around.

**Read first:** `World._step_zone`, `World._choose_target`,
`World._use_abilities` (the `rally` arm), `Brain._scan`, `Brain._foes_on`,
`Brain._nearby_pile`, `Brain._brave_enough`.

**New file `sim/ai/senses.gd`:**

```gdscript
const CELL := 8          # tiles per bucket side
const PAD := 2           # extra tiles searched, for those who moved this tick

## Rebuilds the zone in use's buckets. Called once at the top of World._step_zone.
static func rebuild(w) -> void

## Entities of `kinds` within `radius` tiles (by w.distance) of `at`,
## alive now. Appends to `out` (cleared first). kinds: bit flags below.
static func near(w, at: Vector2i, radius: int, kinds: int, out: Array) -> void
const CHARS := 1       # player and adventurers (not ghosts)
const SOLDIERS := 2    # kind "npc" with faction != "" (the caravan too, as in _fighters today)
const CREATURES := 4   # kind "npc", faction "", hostile
const FOLK := 8        # the rest: townsfolk, and fixed folk (faction "", not hostile)

## Piles on the ground within `radius` of `at`: appends their tiles to `out`.
static func piles_near(w, at: Vector2i, radius: int, out: Array) -> void

## What an adventurer sees for one decision. Fills and returns e.percept.
static func look(w, e) -> Dictionary
```

- The grid lives on the zone record: `w.zones[w.map.name]["grid"]`, a
  `Dictionary` with `"cols"`, `"rows"` and four arrays of arrays (one
  inner array per bucket, per kind), plus `"piles"`. Create it once per
  zone; on each rebuild `clear()` the inner arrays, do not make new ones.
  It is a cache: not saved.
- `rebuild` walks `w.entities` once and appends each living entity to
  its bucket. Piles: rebuild the pile buckets in the same call.
- `near` visits the buckets covering the square `radius + PAD` around
  `at`, and keeps those with `w.distance(c.pos, at) <= radius`,
  `c.alive`, and `w.entities.get(c.id) == c`, **as they are now**: since
  the rebuild an entity may have moved, died, logged out or left the
  zone (`log_out` and `move_to_zone` leave `alive` true). Results are sorted by nothing; callers pick with the tie
  rule.
- `_fighters` in `World` goes away: `_choose_target` calls
  `near(self, e.pos, e.aggro_range, CHARS | SOLDIERS, scratch)`.
- `look` returns the same six things `Brain._scan` returns today, plus
  what the other scans compute, in one pass over
  `near(w, e.pos, 12, CHARS | SOLDIERS | CREATURES, ...)`:

| Key | Meaning (same rule as today, in the function named) |
|---|---|
| `foes` | Array, nearest first: creatures targeting it within 8, characters with threat on it within 8 (`_scan`) |
| `enemies` | Array, nearest first: characters it could fight within 10 (`_scan`) |
| `allies`, `hostiles` | counts, as `_scan` |
| `ally_foe` | the **nearest** creature within 8 targeting a friendly character (today: the first found; this is the tie rule changing) |
| `prey` | nearest fitting creature (`_scan`'s rules for level, home, safe ground, claims) |
| `pile` | nearest tile it may loot (`_nearby_pile`'s rules), or `Vector2i(-1, -1)` |
| `hp_share` | `float(e.hp) / maxi(1, e.max_hp)` |

  "Nearest first" for the two arrays: one insertion pass keeping order by
  (distance, id); no `sort_custom`.
- `e.percept` is a new field on `Entity` (a `Dictionary`, not saved,
  refilled at each decision). `Brain._foes_on` (used every tick by
  `_flee` and `_logging_out`) becomes a fresh
  `near(w, e.pos, 8, CREATURES | SOLDIERS, ...)` filtered by
  `c.target_id == e.id`. It is **not** the percept's `foes`: that list
  also holds characters, and may be 10 ticks old.
- `rally` uses `near(..., CREATURES | SOLDIERS | FOLK, ...)` and the same
  family filter as today (captains rally soldiers).
- **Three choices change from "first found" to the tie rule** in this
  step, and nothing else may: `ally_foe` (above); `pile` (today
  `_nearby_pile` returns the first qualifying pile in dictionary order,
  now the nearest); and equal threat in `_choose_target` (today the first
  entry added wins; add `THREAT_NEAR` to candidates in ascending id order
  so equal threat falls to the lower id).

**Tests** (add `test_senses`):

1. Build a 40x40 world with 60 entities of mixed kinds at seeded random
   tiles. For 100 seeded random points and radii 1 to 14, check
   `Senses.near` returns exactly the ids a brute-force loop over
   `w.entities` returns (compare as sorted id lists).
2. Move an entity one tile after `rebuild` without rebuilding; check
   `near` still finds it at its new tile and not beyond the radius.
3. Kill an entity after `rebuild`; check `near` omits it.
4. For an adventurer among creatures and characters, check each key of
   `look` against a brute-force reference written in the test using the
   table above and the tie rule.

**Expected:** `a:decide` from about 3.3 ms to under 1 ms. Existing tests
pass unchanged; if one fails, it depended on dictionary order for a tie:
check it against the tie rule and note it.

---

### A2. Steering

**Goal:** search for a path rarely; keep what a search finds.

**Read first:** `World.path_step`, `World.walk_to`, `World.flow`,
`Brain._step_toward`, `Brain._step_away`, the stepping at the end of
`World._ai`, `World.try_move`.

**New file `sim/ai/steer.gd`:**

```gdscript
## One step toward `goal`. `onto`: may step onto the goal tile itself.
## `radius`: how far a search may look. True when it moved.
static func toward(w, e, goal: Vector2i, radius: int, onto: bool = false) -> bool
## One step to the neighbouring tile furthest from `from`. False if cornered.
static func away(w, e, from: Vector2i) -> bool
## Keeps between `lo` and `hi` tiles of `at`: away when closer, toward when further.
static func keep_range(w, e, at: Vector2i, lo: int, hi: int) -> bool
```

`toward`, in this order:

1. `e.move_cd > 0` or `w.tick < e.path_wait`: return false.
   **Built in a different order (2026-11-30):** kept path first, then the
   straight step. In the order below, a route round a wall steps sideways
   and the next tick's straight step undoes it: the walker sways forever.
   The old `_step_toward` had the same fault.
2. **Straight step**: the step along the longer axis, then the other
   axis, if the tile is walkable, is not an exit (`w.map.exits`), and is
   not the goal (unless `onto`). This is `Brain._step_toward`'s first two
   tries, now used by creatures too.
3. **Kept path**: if `e.path` is not empty and `e.path_goal` is within 2
   tiles of `goal`, take its first step. If `try_move` succeeds, drop
   that step and return true. If not, clear the path and go on.
4. **Search**, if the zone has searches left this tick
   (`w.searches_left > 0`, reset to 8 in `_step_zone`): call
   `w.find_path(e, goal, radius)` (below). Each caller passes the radius
   its old code used: `mini(HUNT_RADIUS + 6, distance + 6)` for
   adventurers, `e.aggro_range + 4` for a creature chasing, `20` for a
   guard walking back to its post. Keep at most the first 8 steps in
   `e.path`, set `e.path_goal = goal`, take the first.
5. **Nothing found**: `e.path_fails += 1`;
   `e.path_wait = w.tick + mini(80, 20 * (1 << mini(e.path_fails - 1, 2)))`
   (1, 2, then 4 seconds); `e.blocked_ticks += 1`. A successful step sets
   `e.path_fails = 0`, `e.blocked_ticks = 0`.

`World.find_path(e, goal, radius) -> Array[Vector2i]` is `path_step`
returning every step of the route (walk back from the goal through a
"came from" array), with the same rules about blocked tiles, occupied
tiles, safe ground and exits. Use two `PackedInt32Array`s the size of the
map, kept on the zone record and reused: `stamp` (which search last
touched the tile) and `from` (the direction index it was reached by), and
a search counter in place of clearing. `path_step` stays as a thin
wrapper returning the first step, for callers not yet moved.

**New `Entity` fields, saved** in `to_npc_dict` and read in
`from_npc_dict` with defaults: `path` (list of `[x, y]` steps),
`path_goal`, `path_wait` (0), `path_fails` (0).

**Move callers:** `Brain._step_toward` and `_step_away` become calls to
`Steer`; the stepping at the end of `World._ai` (after the diagonal wait)
becomes `Steer.toward(self, e, p.pos)`; the guard walking back to its
post too. `walk_to` (town flow fields, swapping) stays as it is.

**`Brain._return` makes camp when `e.blocked_ticks > 20`** (about 6
seconds of failed steps today). With the longer waits that would take
over a minute: change that test to `e.path_fails >= 3` (7 seconds), and
the reset beside it to `e.path_fails = 0`.

**The diagonal wait in `_ai` (`flank_until`) must stay.** It is what lets
the player slip past a creature (`test_slip_past_creature`).

**Tests** (add `test_steering`):

1. Around a wall: an agent reaches a goal behind a wall; `n:path` for the
   walk is 1 or 2, not one per step.
2. Walled in: with no route, three failed searches come at least 20, 40
   and 80 ticks apart.
3. Budget: 30 blocked agents in one zone make at most 8 searches in one
   tick.
4. Save in the middle of a kept path, load, step both worlds 100 ticks:
   same positions.
5. `test_pathfinding_around_wall`, `test_ai_chases_and_hits`,
   `test_slip_past_creature` still pass.

**Expected:** `a:fight` and `creatures` roughly halved. Agents may take a
different, equally short route than before; tests that pin an exact tile
on a route need their expectation re-derived.

---

### A3. Dormant creatures

**Goal:** a creature with nobody near costs almost nothing.

**Read first:** `World._ai`, `World._choose_target`, `World._step_zone`.

In `_step_zone`, before calling `_ai(e)` for a creature or soldier, call
`_dormant(e)` and skip `_ai` when it is true:

```gdscript
## Nothing to do this tick: no grudge, no ability under way, nobody to fight near.
func _dormant(e) -> bool:
    if not e.threat.is_empty() or e.target_id >= 0:
        return false
    if not e.gaze.is_empty() or not e.rain.is_empty() or e.guard_post:
        return false
    return not Senses.anyone_near(self, e)
```

`Senses.anyone_near(w, e)`: true if any bucket among `e`'s own and the
eight around it holds a character, or (when `e.faction != ""`) a soldier.
Constant time: read nine bucket sizes. That ring is safe for an
`aggro_range` up to `CELL` (8). The largest `"aggro"` in `Data.NPCS` is 9
today (five templates): for a creature whose `aggro_range` is over
`CELL`, read the 25 buckets two rings out. `test_dormant` also checks
that no template's aggro exceeds `2 * CELL`.

The `caravan` template is skipped by `_step_zone` today
(`elif e.template == "caravan": pass`; `Events` moves it). It stays
skipped in this step and in A5 and A6.

A dormant creature still gets its cooldowns, effects and regen (those
are above the `_ai` call). It wanders once a second: when
`(tick + e.id) % TICKS_PER_SECOND == 0` and it is hostile or a soldier,
with chance 0.45, one step in a random direction within `WANDER_RADIUS`
of home (the old 3% per tick, taken once a second).

**This changes how many dice are rolled**, so worlds from the same seed
differ from before this step. Tests that pin an outcome of a long seeded
run may need re-deriving.

**Tests** (add `test_dormant`): a wolf 30 tiles from anyone makes no
`_choose_target` calls in 200 ticks (count with a profile counter); it
still wanders within its radius; a character walking to 6 tiles wakes it
and it attacks; two opposing soldiers with no character in the zone
still find each other and fight; a creature holding a `gaze` finishes it.

**Expected:** `creatures` under 1 ms. **Measured (2026-11-30): it did not.** An idle creature was already cheap between decisions; nearly all creature time is the ones fighting. A3 saves about 0.6 ms of creature time (seeds 7 to 9, on against off). A first version that read the grid every tick made creatures slower (7.5 ms against 4.3).

*Not in this step:* turning cooldown counters into "ready at tick"
stamps. It touches every `move_cd`, `attack_cd`, `cast_cd`, `item_cd`
read in `sim/` and `view/` and the save. Do it only if the bench shows
the loop itself (tick total minus the named parts) above 1.5 ms after A5,
and as its own step.

---

### H1. Spells on friends

**Owner (2026-11-30):** "they need to be able to cast good spells onto
other members of their own faction, not only as teams."

**Read first:** `World.try_cast` (the `heal_min` branch), `Data.SPELLS`,
`view/main.gd` where `KEY_H` and `KEY_T` are handled, `Brain._drink`.

**Rule.** A spell with `"friendly": true` in `Data.SPELLS` may be cast on
the caster or on a **friend**. Today those are `mend` and `greater_mend`;
later blessings use the same path.

```gdscript
## Someone `a` may help with a spell: itself, a character of the same side,
## or a teammate (T1). Never a ghost or the dead.
func friend(a, b) -> bool:
    if b == null or not b.alive or b.ghost or not is_character(b):
        return false
    return a == b or a.side == b.side or (a.group >= 0 and a.group == b.group)
```

(`a.group` arrives with T1; until then leave that clause out.) Same
`side` means the exact id: `concord` with `concord`, `host` with `host`,
`unsworn` with `unsworn`.

**In `try_cast`**, the `heal_min` branch (today it ignores `target_pos`
and heals the caster): the target is
`entity_at(target_pos)` when that is a `friend` other than the caster;
otherwise the caster (so every existing call keeps working). For another
target: within `int(spell.get("reach", 6))` tiles and in line of sight
(`has_los`), else refuse with "Too far away." / "You cannot see them."
for the player. Allowed inside towns. Add `"reach": 6` and
`"friendly": true` to both spells (6 is tunable), and read it as
`int(spell.get("reach", 6))`. **Do not name the key `"range"`**: the code
tells attack spells apart by `sp.has("range")` (`Brain._attack_spell`,
and five places in `view/main.gd` and `tools/balance.gd`), and would
start "attacking" with Mend.

Keep the order of the dice in that branch: the heal roll, then
`Combat.try_raise(rng, e, "magic")`. The level and mana checks above the
branch already apply.

**Threat:** every creature or soldier that has the healed character in
its `threat` table adds `amount * 100 * Data.THREAT_HEAL_PCT / 100`
threat on the healer (new constant, 50). Damage adds `dmg * 100` in
`_damage`, so a heal counts as half the same amount of damage. Healing yourself adds none, as today.

**Events:** `_emit("heal", {"pos": target.pos, "amount": amount, "from": e.pos})`.
When the player is healed by someone else, also `_tell` it:
"<Name> mends you (+N)."

**Player controls** (keyboard first; confirm the keys are free in
`view/main.gd` before using them, and ask the owner if not):

- A **friendly target**, separate from the creature target: Shift+T picks
  the nearest friend within 8 tiles, again for the next (teammates
  first, then by distance). Today `KEY_T` ignores Shift, so write the
  branch: `if event.shift_pressed: _cycle_friend() else: _cycle_target()`.
  A left click on a friend picks it as the friendly target and does
  **not** attack or set the creature target, while safe mode is on. With
  safe mode off a click attacks, as today. It shows a soft ring under them. It clears when they die, go
  beyond 12 tiles, or on Esc.
- H casts Mend on the friendly target if there is one in range and
  sight; otherwise on you, as today. Document both in `README.md`.

**Adventurers.** Until A4, in `Brain.think` after `_drink`: a character
whose class has a friendly spell, with mana for it and `cast_cd == 0`,
casts it on itself below `REST_BELOW` health (clerics do not heal
themselves at all today), else on the nearest friend within range and
sight below 50% health, if `w.rng.randf() < 0.3 + 0.7 * e.loyal`
(teammates: always, from T1). **This is a reflex, like drinking a
potion**: it runs every tick, also in the middle of a fight, and it
stays a reflex in A4 (next to `_drink` in `Reasoner.think`), not a
ranked option. Draw the dice only when a hurt friend was found.

**Tests** (add `test_friendly_spells`): a cleric heals a same-side
character 4 tiles away and loses the mana; cannot heal one of another
side, a ghost, a creature, or through a wall, and falls back to itself
when the tile holds no friend; healing in town works; a wolf fighting
the healed character gains threat on the healer; a level 1 cleric cannot
cast `greater_mend` on anyone; an adventurer cleric heals a hurt
same-side adventurer nearby.

---

### H2. Cures and learned spells

> **Later decisions (2026-11-30).** Which class learns which spell, its
> gate (the Magic skill, not a level), its cost and its price are now
> set in `docs/SPELLS.md`; where the tables below differ, that file
> wins. Cure Poison and Release are on the common ladder there (every
> class with mana); Purify stays the cleric's alone. The mechanism in
> this step (learned spells, scrolls, the cure branch, casting while
> held) is unchanged.

**Owner (2026-11-30):** "we should have *curar veneno* and *remover
parálisis*, in case another creature or AI character immobilises me."
"If you get paralysed you can cast remove paralysis on yourself. Any
class with mana can buy and learn the remove paralysis spell, and cast
it on yourself or other players. Clerics can have a spell that removes
[bleeding] and other statuses while also healing an amount; only clerics
with that spell can remove it. No potion."

**Read first:** `Data.EFFECTS`, `Data.CREATURE_SPELLS`, `Data.SPELLS`,
`Data.CLASSES`, `World._blocked`, `World.apply_effect`,
`World._tick_effects`, `World.try_cast`, `World.set_hot`,
`World.activate_item`, `World.use_item`, `World.try_buy`, the paralysing
blow in `World.try_attack`, and `_use_hot` and the Spells tab in
`view/main.gd`.

**What can hold or hurt you over time today** (all of `Data.EFFECTS`;
20 ticks a second). Nothing is permanent: every effect ends by itself.

| Effect | Stops | Lasts | Who causes it | Removed by |
|---|---|---|---|---|
| `poisoned` | nothing; 2, 5 or 10 damage a second | 5 s | `venom_1..3` on a creature's blow | **Cure Poison**, **Purify**, **Break Free** |
| `paralysed` | moving, attacking, casting, shooting, gathering | 3 s, then `steadied` for 2 s (cannot be paralysed again) | a gladiator's unarmed blow, yours or an adventurer's | **Release**, **Break Free** (H3, on yourself) |
| `rooted` | moving | 3 s | `root` on a blow | **Release**, **Break Free** |
| `slowed` | nothing; steps take half again as long | 3 s | `frost_bite`, `frost_bolt`, `frost_rain` | **Release**, **Break Free**, **Purify** |
| `bleeding` | nothing; 3 a second, stacks twice | 4 s | `rend` | **Purify**, **Break Free** |
| `burning` | nothing; 6 to 8 a second | 3 to 4 s | `burn`, `fire_bolt`, `fire_rain` | **Purify**, **Break Free** |
| `dazed` | everything | 1 s | `charge`, `crush`, `thrown_rock`, `siren_song` | nothing: over before a cure lands |
| `stone` | everything | 2 s | `stone_gaze`, after a 1 s warning | nothing: break line of sight during the warning |
| `dread` | attacking, casting, shooting | 2 s | `dread_touch` | nothing: you can still walk away |

**No antidote potion** (owner). Warriors, gladiators and hunters shake
poison off with Break Free (H3), at a price in health and stamina.

**The three spells** (`Data.SPELLS`; names are ours; numbers tunable):

```gdscript
"cure_poison": {"name": "Cure Poison", "mana": 12, "cooldown": 20, "level": 5,
    "friendly": true, "reach": 6, "cures": ["poisoned"]},
"purify": {"name": "Purify", "mana": 35, "cooldown": 40, "level": 10,
    "friendly": true, "reach": 6, "heal_min": 30, "heal_max": 45,
    "cures": ["bleeding", "burning", "poisoned", "slowed"]},
"release": {"name": "Release", "mana": 20, "cooldown": 30, "level": 8,
    "friendly": true, "reach": 6, "cures": ["paralysed", "rooted", "slowed"],
    "through_hold": true, "learned": true},
```

None has `"range"` or `"min"` (see H1 on why not `"range"`).

| Spell | Who has it |
|---|---|
| Cure Poison | by class: cleric, paladin |
| Purify | by class: **cleric only** |
| Release | **not by class**: any class with mana buys and learns it |

**Learned spells** (new):

- `Entity.learned: Array` of spell ids, saved in `to_dict` / `from_dict`.
- One function answers "does it know this spell?", and **every place
  that reads `Data.CLASSES[...]["spells"]` to ask that must call it**:

```gdscript
## The spells a character may cast: its class's, and those it has learned.
func spells_of(e) -> Array      # class spells first, then e.learned
func knows(e, spell_id: String) -> bool
```

  Today those places are: `World.try_cast`, `World.set_hot`,
  `Brain._attack_spell`, two in `view/main.gd` (`_attack_spell` and the
  Spells tab), and `tools/balance.gd`, `tools/compare_classes.gd`.
  Search for `["spells"]` to find them all. Leave the two tests that
  read the class table itself (`test_classes`, `test_gladiator`): they
  are about the class, and stay true.
- **A scroll** teaches it: `Data.ITEMS["scroll_release"] = {"name":
  "Scroll of Release", "teaches": "release", "price": 1500}` (price
  tunable), sold by every town's merchant (`Data.SHOPS` lists and
  `Data.SHOP`). In `World.use_item`, an item with `"teaches"` is handled
  **before** the lines that set `item_cd` and call `_take` (today the
  item is taken first, then its effect applied):
  - refuse, keeping the scroll, with a message, when the reader's class
    has no mana (`int(Data.CLASSES[e.class_id]["mana_gain"]) == 0`:
    "You have no gift for magic."), is under the spell's level ("You need
    level 8 to learn Release."), or knows it already;
  - else add the id to `e.learned`, take one scroll, and
    `_emit("info", {"text": "You learn Release."})`.
- A spell with `"learned": true` is never in a class's list; a check in
  `test_roster` enforces it.

**In `try_cast`**, a branch for spells with `"cures"`, using H1's target
rule (a `friend` on the tile within `reach` and in sight, else the
caster). It must come **before** the plain heal branch, because Purify
has both `cures` and `heal_min`:

1. Refuse, spending nothing, when the target has none of the listed
   effects **and** (the spell has no `heal_min`, or the target is at full
   health). For the player `_tell` "Nothing to cure."
2. Else spend the mana and set `cast_cd`. For each listed effect on the
   target: erase it from `effects`, `effect_power` and `effect_source`
   and `_emit("effect_end", ...)` as `_tick_effects` does.
3. If the spell has `heal_min`: heal as the heal branch does (same roll,
   same event, same threat on the healer as H1).
4. `Combat.try_raise(rng, e, "magic")`, then
   `_emit("cure", {"pos": target.pos, "from": e.pos, "spell": spell_id})`.
5. **Removing `paralysed` also sets `steadied`** for
   `Data.STEADIED_TICKS`, exactly as when it runs out in `_tick_effects`.
   Otherwise a gladiator paralyses again on the next blow.

Put the removal in one function, `World.cure(target, effects: Array) ->
int` (how many were removed, with rule 5 inside): H3 uses it too.

**Casting while held** (owner: "if you get paralysed you can cast remove
paralysis on yourself"). Near the top of `try_cast`,
`_blocked(e, "cast")` refuses the cast. Change it to: refuse unless the
spell has `"through_hold": true` **and** every effect on `e` that blocks
`cast` is in the spell's `cures`. So Release works while paralysed (on
yourself or on a friend), but not while dazed, turned to stone or in
dread; and no other spell works through a hold.

**Player controls.** The spells go in the quick slots like any spell.
They are cast at the friendly target (H1) when there is one with
something to cure, else at yourself. No new keys. Today `_use_hot`
casts any spell without `"range"` at the player's own tile
(`world.try_cast(p, id, p.pos)`): pass the friendly target's tile there
when one is set, for these and for the Mends. The Spells tab lists
`world.spells_of(p)`.

**Adventurers.**

- Who has learned Release: decided at birth without dice, in
  `Adventurers.outfit`: a class with mana, level 8 or more, and
  `absi(hash("rel|%s" % name)) % 100 < 40` (tunable: 40% of them).
- The reflex of H1, same place and order: drink, heal, then cure; one
  cast per tick at most; dice only when a target was found.
  - Itself first: `release` when paralysed or rooted with a foe on it;
    `purify` when bleeding or burning under 60% health; `cure_poison`
    (or `purify`) when poisoned under 70% health.
  - Then a friend in reach and sight with the same needs, by H1's rule
    (teammates always; others on the loyalty roll).

**View:** the effect icons already show what holds you. Add three spell
icons and the scroll (`tools/make_art.py`), and a short flash for `cure`.

**Tests** (add `test_cures`):

1. A poisoned cleric casts Cure Poison: `poisoned` is gone from
   `effects`, `effect_power` and `effect_source`; mana and cooldown are
   spent; no more poison damage arrives.
2. Cure Poison with nothing to cure: refused, no mana spent.
3. Purify on a bleeding, burning, hurt friend: both effects gone and
   health raised. On a healthy target with no effect: refused. On a hurt
   target with no effect: it heals.
4. Only a cleric can cast Purify. A mage cannot cast Release until it
   reads the scroll; afterwards it can, and `learned` survives a save
   round trip.
5. A warrior reading the scroll is refused and keeps it. A level 5 mage
   is refused. Reading it twice is refused the second time.
6. A paralysed mage that knows Release casts it on itself: it works and
   the mage is `steadied`. The same mage cannot cast Spark while
   paralysed.
7. A dazed mage cannot cast Release; nor one both paralysed and dazed.
8. A cleric that knows Release frees a rooted same-side character 4
   tiles away; not one of another side; not through a wall.
9. A warrior paralysed by a gladiator's fists and released by a friend
   cannot be paralysed again while `steadied`.
10. Quick slots: a learned spell can be set (`set_hot`); an unlearned
    one cannot.
11. An adventurer cleric purifies a bleeding teammate and cures its own
    poison under 70% health.
12. `test_roster` / `test_item_rules` pass with the new entries.

---

### H3. Warrior spells: paid in health and stamina

**Owner (2026-11-30):** "Warrior classes will have a spell to remove
[paralysis] but it costs health and stamina." "A spell that increases
attack speed, also at a health and stamina cost." "The warriors can have
the spells in the same place as magic classes." "Warrior, hunter and
gladiators should have this type of spells." Paladin: "no warrior
spells." "Make the break free remove poison and any other diminishing
stat like bleeding."

**Read first:** H2; `World.try_cast` from its first line; `World.try_attack`
and `World.try_shoot` (stamina, `attack_cd`); `World._cooldown_scale`;
the `fury` entry of `Data.EFFECTS`; `test_classes` and `test_gladiator`;
`tools/compare_classes.gd` and PLAN 5.10 (the melee balance targets).

**Same place as every other spell.** They are entries in `Data.SPELLS`,
listed in the class's `"spells"`, shown in the Spells tab, put in quick
slots as kind `"spell"`, and cast through `World.try_cast`. What differs
is the price: no `"mana"`; instead `"hp_pct"` and `"sta"`.

```gdscript
# Data.SPELLS (numbers tunable; check them against the balance targets)
"break_free": {"name": "Break Free", "level": 8, "hp_pct": 10, "sta": 25, "cooldown": 200,
    "cures": ["paralysed", "rooted", "slowed", "poisoned", "bleeding", "burning"],
    "through_hold": true, "self_only": true},
"frenzy": {"name": "Frenzy", "level": 12, "hp_pct": 8, "sta": 30, "cooldown": 600,
    "effect": "frenzy", "ticks": 200, "self_only": true},
# Data.EFFECTS
"frenzy": {"name": "Frenzy", "blocks": [], "haste": 0.75, "icon": "..."},
```

| Class | Gets |
|---|---|
| warrior, gladiator, hunter | Break Free (level 8), Frenzy (level 12) |
| mercenary, once it exists (`docs/CLASSES.md`; owner: "also as a warrior class") | the same |
| paladin, and every class with mana | neither |

More spells of this kind are proposed in `docs/SPELLS.md` 4.6.

- **Break Free**: on yourself only. Ends paralysis, roots, slows, poison,
  bleeding and burning, through `World.cure` (H2), so after a paralysis
  you are `steadied`. It works while paralysed or rooted. It does not
  work while dazed, turned to stone or in dread (1 to 2 seconds each;
  the hold rule of H2 decides this with no extra code).
- **Frenzy**: 10 seconds of faster blows. `haste` 0.75 multiplies the
  time between attacks in `_cooldown_scale(e, true)`, as a creature's
  `fury` does. A second use while it runs is refused.
  **For the hunter:** `try_shoot` sets `e.attack_cd = ATTACK_DELAY` with
  no scale, so Frenzy would do nothing for a bow. Change it to
  `int(round(ATTACK_DELAY * _cooldown_scale(e, true)))`, as `try_attack`
  does with `attack_delay`. Owner (2026-11-30): "Frenzy should work the
  same for bows." Bows then follow the same speed rules as melee in
  full, so being slowed also slows shooting, as it already slows blows.

**In `try_cast`** (one path for all spells; these are the differences
for a spell that has `"sta"`):

1. **Cooldown.** These cooldowns are long (10 and 30 seconds) and must
   not lock the character's other spells or share `cast_cd`. Keep them
   per spell: `Entity.spell_ready` (a new `Dictionary`, spell id to tick,
   saved). Refuse when `tick < int(e.spell_ready.get(id, 0))` ("Not ready
   yet."). They neither read nor set `cast_cd`.
2. **Held.** The hold rule of H2, unchanged: `_blocked(e, "cast")`
   refuses unless the spell has `through_hold` and every effect blocking
   `cast` is in its `cures`.
3. **Target.** `"self_only": true`: the target is the caster, whatever
   tile was given.
4. **Nothing to do.** Break Free with none of its effects on you:
   refuse, spending nothing ("Nothing to shake off."). Frenzy while
   `frenzy` is running: refuse.
5. **Price**, in place of the mana check:
   `hp_cost = maxi(1, e.max_hp * int(spell["hp_pct"]) / 100)`. Refuse
   when `e.hp <= hp_cost` ("You are too hurt.") or
   `e.sta < int(spell["sta"])` ("You are too tired."). **It never kills
   its user.**
6. **Pay**: `e.hp -= hp_cost` directly (not through `_damage`: no
   threat, no armour, no death), `e.sta -= sta`, set `spell_ready[id]`.
7. **Effect**: `cure(e, cures)` or `apply_effect(e, effect, ticks)`.
8. **No Magic practice** (`Combat.try_raise(rng, e, "magic")` is skipped:
   these are feats of the body) and so no dice.
9. `_emit("technique", {"pos": e.pos, "spell": id, "hp": hp_cost})`.

**Tests that must change, by the owner's decision.** Two checks say
today that only classes with mana have spells. Reword them; do not
delete them:

- `test_classes`: "has mana exactly when it has spells" becomes "has
  mana exactly when it has a spell that costs mana" (a spell with a
  `"mana"` key).
- `test_gladiator`: "and has no magic" becomes
  `g.max_mana == 0` and none of its spells has a `"mana"` key.

Also check everything that treats "has spells" as "is a caster":
`tools/compare_classes.gd` and `tools/balance.gd` test
`Data.CLASSES[...]["spells"].is_empty()`; `Brain._attack_spell` and the
view's `_attack_spell` pick by `sp.has("range")`, which these spells do
not have, so they are safe. Change the two tools to ask "has a spell
with `range`".

**The Spells tab** shows the price where the mana cost goes: "10%
health, 25 stamina", and the seconds left when one is not ready.

**Adventurers** (the reflex after drinking, H1; no dice):

- Break Free when paralysed or rooted with a foe on it; or when
  poisoned, bleeding or burning under 50% health with health to spare
  for the price.
- Frenzy when in a fight with health over 70% and stamina over 60%,
  against a target with more than half its health.

**Balance.** Frenzy gives a third more blows for 10 seconds of every 30,
for health. Run `tools/compare_classes.gd` and `tools/balance.gd` before
and after, with the bots using it by the rule above; if a target of
PLAN 5.10 is no longer met, report the numbers to the owner and do not
retune other things to compensate.

**Tests** (add `test_warrior_spells`):

1. A paralysed level 8 warrior casts Break Free: free, `steadied`,
   health down by 10% of its maximum, stamina down by 25, `cast_cd`
   untouched, Magic practice unchanged.
2. A poisoned, bleeding, burning warrior: all three gone after one cast.
3. Health at or under the price: refused, nothing spent. Too little
   stamina: refused.
4. Nothing to shake off: refused, nothing spent. Dazed: refused.
5. Twice in a row: the second is refused until 200 ticks have passed.
6. Frenzy: the next `attack_cd` after a blow is three quarters of the
   usual; after 200 ticks it is back; a second use while it runs is
   refused. The same for a hunter's shot.
7. Hunter and gladiator have both; paladin, mage, cleric, assassin and
   wanderer have neither; a level 7 warrior cannot cast Break Free.
8. Aimed at a friend's tile, Break Free still acts on the caster only.
9. `spell_ready` and a running `frenzy` survive a save round trip.
10. A warrior cannot read the Scroll of Release (no mana).
11. An adventurer gladiator paralysed in a fight breaks free.

---

### G1. The far stronger are left alone

**Owner (2026-11-30):** "no creature needs to flee, but if my character
has much more level than the creature, make it not attack me first;
attack if I attack."

**Read first:** `World._choose_target` (the loop that adds
`Data.THREAT_NEAR`), `World._damage` (where blows add threat),
`World.hostile_to`.

**Rule.** A creature starts fights only with characters it is not far
below. New constant `Data.AGGRO_LEVEL_GAP := 10` (tunable). In
`_choose_target`, in the loop that adds `THREAT_NEAR` to whoever stands
within `aggro_range`, skip a candidate when **all** of these hold:

- the creature is a beast: `e.faction == ""` (soldiers always fight the
  other side, whatever the levels);
- it is not a boss: `not e.boss` (a boss defends its lair from anyone);
- the candidate is a character and
  `candidate.level >= e.level + Data.AGGRO_LEVEL_GAP`.

Nothing else changes, and that is the whole point:

- **Strike it and it fights back.** A blow, spell or arrow adds threat in
  `_damage`, and from then on the threat table rules as today.
- **Heal someone it is fighting and it may turn on you** (H1's threat).
- It still attacks a weaker character beside you. A teammate ten levels
  below you is not protected by your presence.
- The same rule serves adventurers: a level 40 adventurer walks through
  wolves untouched.
- Do not touch `hostile_to` or `_valid_target`: the creature must stay a
  valid target and a valid attacker, it only does not *start*.

Its neighbours stay calm: striking one creature does not rouse the
others (there are no packs).

**Dormancy (A3):** such a creature stays awake while a character is in
its buckets but does nothing. That is correct and cheap; do not add a
level test to `_dormant`.

**View:** a creature that will not start on you shows its name in a
muted grey (the view may call a new `World.ignores(creature, player)`
holding the three conditions above; no rule lives in the view).

**Tests** (add `test_level_gap`):

1. A level 1 rat and a level 20 character standing next to it for 200
   ticks: the rat's `target_id` stays -1 and its `threat` empty.
2. The character strikes it: within one decision it targets the
   character and attacks.
3. The same rat attacks a level 5 character at once.
4. A level 10 creature and a level 19 character: attacked (gap 9); level
   20: left alone (gap 10).
5. A boss attacks whatever the gap. A soldier attacks an enemy of any
   level.
6. With a level 5 and a level 30 character both in range, the rat goes
   for the level 5 one.

**This changes the dice stream and seeded outcomes** (fewer fights
start). Existing tests where a high-level character expects to be
attacked by a weak creature must lower the character's level or strike
first; say which you changed.

---

### A4. The reasoner, adventurers first

**Goal:** `Brain._decide` and `Brain._act` become tables and small files,
making the **same choices as today**.

**Read first:** all of `sim/brain.gd`; `Entity.to_adventurer_dict`,
`Entity.load_mind`; section 3.2 and 3.3 of this file.

**New files**

```
sim/ai/reasoner.gd     think(w, e); decide(w, e); compile(profile)
sim/ai/inputs.gd       one static func per input: (w, e, p: Dictionary) -> float
sim/ai/curves.gd       the palette
sim/ai/profiles.gd     PROFILES, PACKAGES (data only)
sim/ai/actions/<name>.gd   start / tick / stop
```

**Curves** (`x` is the input, already a float; each returns 0 to 1):

| Name | Parameters | Value |
|---|---|---|
| `switch` | - | 1 if x > 0 else 0 |
| `not` | - | 1 if x <= 0 else 0 |
| `below` | t | 1 if x < t else 0 |
| `above` | t | 1 if x >= t else 0 |
| `rising` | lo, hi | clamp((x - lo) / (hi - lo), 0, 1) |
| `falling` | lo, hi | 1 - rising |
| `bell` | centre, width | max(0, 1 - abs(x - centre) / width) |

A parameter may be a number or the name of a function in `inputs.gd`
taking `(w, e, p)` (for example `flee_at`, which is today's
`Brain._flee_at`). `compile` turns names into `Callable`s once.

**Scoring** (`Reasoner.decide`):

```
p = Senses.look(w, e)
best = none
for option in e's compiled options, highest rank first:
    if best exists and option.rank < best.rank: stop
    score = option.weight (1.0 unless given)
    for consideration in option.why:          # in the order written
        score *= curve(input(w, e, p))
        if score == 0: break
    if option is the one running: score *= 1.2
    if score > best.score (or equal and it is the one running): best = option
if best differs from the running option, or the running action ended:
    stop the old action, start the new one
e.mind["why"] = best.name
```

Options are sorted once at compile time, by rank descending, keeping the
written order within a rank.

**The adventurer's table.** Every rank is different, so this is exactly
today's order of rules; every consideration is a `switch`, `not`,
`below` or `above`, so this is exactly today's conditions. Each row names
the lines of `_decide` it replaces; copy the condition from there, do not
re-invent it.

| Rank | Option | True when (from `_decide` / `think`) | Action |
|---|---|---|---|
| 90 | `flee` | foes not empty, `hp_share < flee_at`, no red potions | `flee` |
| 80 | `keep_fighting` | current target valid: alive, `_can_harm`, not `peaceful`, within `HUNT_RADIUS + 4` | `fight` |
| 75 | `defend` | foes not empty; target = `foes[0]` | `fight` |
| 70 | `keep_errand` | running `town_trip` with an errand, or running `return_home` and further than `ROAM_RADIUS / 2` from home | (the running one) |
| 60 | `leader_fight` | has a leader whose target is valid for it; target = that | `fight` |
| 58 | `follow` | has a leader further than 4 tiles | `follow` |
| 55 | `assist` | `ally_foe` exists, and (in a party, or a roll under `0.4 + 0.6 * loyal`) | `fight` |
| 50 | `rest` | `hp_share < REST_BELOW` and not fighting | `rest` |
| 45 | `pick_fight` | `_brave_enough` returns someone; target = that | `fight` |
| 44 | `keep_resting` | running `rest` and `hp_share < REST_UNTIL` | `rest` |
| 40 | `event` | `Events.answers(w, e)` | `event` |
| 35 | `town` | `_needs_town(w, e)` | `town_trip` |
| 30 | `go_home` | further than `ROAM_RADIUS` from home | `return_home` |
| 25 | `loot` | `pile` is set | `loot` |
| 20 | `hunt` | `prey` exists; target = that | `fight` |
| 0 | `roam` | always | `roam` |

**Logging out is not in the table.** Today it is checked every tick,
before deciding: `if e.session_end >= 0 and w.tick >= e.session_end and
_logging_out(w, e): return`. Keep it exactly so, as a pre-check in
`Reasoner.think` after the reflexes: while `_logging_out` returns true
there is no decision (so no threat decay) and no action. Move
`_logging_out` whole into `sim/ai/actions/logout.gd` as one function; it
sets `e.activity` to `"leaving"` or `"logout"` itself. When it is
interrupted (returns false) with one of those two activities left, today
the agent roams until its next decision: keep that (treat those two
names as `roam`).

**The order inside `Reasoner.think`**, every tick: dead, return;
`_drink`; the heal reflex (H1); the logout pre-check; decide if due;
run the action.

Things to keep exactly:

- **The roll in `assist`** must be the last consideration of that option,
  so the dice are drawn only when `ally_foe` exists, as today.
- **Before scoring**, each decision: the threat decay loop at the top of
  `_decide`.
- **Every tick, before anything**: `_drink` (a reflex, not an option).
- **Speech belongs to the option, not the action** (six options share
  `fight`). An option may carry `"say": "<situation>"`, spoken every time
  it wins, or `"say_on_change": "<situation>"`, spoken only when it was
  not already running. Today: `flee` and `event` speak on a change;
  `assist` (`"assist"`), `pick_fight` (`"taunt"`) and `town`
  (`"to_town"`) speak every time. `World.speak` draws dice when it is not
  throttled, so getting this wrong shifts the dice.
- **The greeting**: after scoring, whenever `roam` wins (every decision,
  not only on entering it), run the last lines of `_decide` as they are,
  in the same order, so the dice are drawn only when the player is
  within 3 tiles and not an enemy.
- **What each rule also does** (copy from `_decide`):
  - `target_id = -1` is set by `follow`, `event`, `town`, `go_home` and
    `roam`. It is **not** set by `flee`, `rest`, `loot`, `keep_errand`,
    `keep_resting`: a target left behind makes `keep_fighting` win later.
  - `town` calls `w.book(e, "merchant")`. `loot` sets `e.loot_at`.
  - `Brain._leader` clears `e.party` when the leader is dead or not in
    this zone.
  - "Not fighting" in `rest` is literally `e.activity != "fight"`.
  - "In a party" in `assist` is `e.party >= 0`, the leader included.
- **When decisions happen**: when
  `(w.tick + e.id) % w.decision_ticks() == 0`, or when `e.activity == ""`.
  An action that returns `DONE` or `FAILED` sets `e.activity = ""`, and
  the decision comes **at the top of the next tick**, never in the same
  one. `World` also sets `e.activity = ""` on death, log in and log out:
  that must keep meaning "decide now".
- **Handing over without deciding.** Three places today switch activity
  directly, with no decision, no threat decay and no dice: `_flee` to
  `rest` when nothing is on it any more; `_town` to `return` when the
  errand is done; `_event` to `fight` with a target (`_engage`). Give
  actions a fourth result for this: `tick` may return `HANDOVER` after
  setting `m["next"] = "<action name>"` (and `e.target_id` if needed);
  the reasoner starts that action on the same tick and scores nothing.
- **Each action has an `ACTIVITY` constant**, the string written to
  `e.activity`, separate from its file name, because the view (F3),
  `World.yields` and the tests read it. Keep today's strings: `fight`,
  `flee`, `loot`, `town` (file `town_trip.gd`), `return` (file
  `return_home.gd`), `rest`, `event`, `follow`, `roam`.

**Actions.** Each file ports one function of `brain.gd` unchanged:

| File | From | Notes |
|---|---|---|
| `fight.gd` | `_fight`, `_attack_spell` | `DONE` when the target is gone |
| `flee.gd` | `_flee` | hands over to `rest` when nothing is on it (see "Handing over") |
| `loot.gd` | `_loot` | |
| `rest.gd` | (nothing: stands still) | |
| `roam.gd` | `_roam` | |
| `follow.gd` | the `"follow"` arm of `_act` | |
| `town_trip.gd` | `_town` | hands over to `return_home`; becomes a task list in A4b |
| `return_home.gd` | `_return` | |
| `event.gd` | `_event` | hands over to `fight` with the event's target |
| `logout.gd` | all of `_logging_out` | called by the pre-check, not by an option |

`const RUNNING := 0`, `DONE := 1`, `FAILED := 2`, `HANDOVER := 3` in
`reasoner.gd`.

**`e.mind`.** A new `Dictionary` on `Entity`, saved whole inside
`to_adventurer_dict()["mind"]` under the key `"state"` and read back in
`load_mind` (cast numbers; vectors are stored as `[x, y]`). New state
goes there. **Do not move the existing loose fields** (`loot_at`,
`errand`, `wait_until`, `logout_at`...) in this step: `World` and the
view read them. They can move later, one at a time.

**`brain.gd`** keeps `townsfolk`, `_next_errand` and `SPEAK_EVERY`
(`World.speak` reads it); `think` becomes one line calling
`Reasoner.think`. Delete the rest only when the tests pass. The tests
that call `Brain._decide`, `_scan`, `_nearby_pile`, `_find_prey` and
`_brave_enough` are re-pointed (6.0).

**Tests**

1. Every existing test passes with its checks untouched (only the
   function a check calls may change, see 6.0): `test_adventurers`,
   `test_living_towns`, `test_sessions`, `test_war`, `test_events`,
   `test_events_h2`, `test_everyone_fights` are the ones that exercise it.
2. Add `test_reasoner`: one small scene per row of the table, asserting
   `e.mind["why"]` (for example: hurt, attacked, no potions gives `flee`;
   the same with one potion gives `defend`).
3. Add `test_ai_tables`: every profile names packages that exist, every
   option an action file that exists, every consideration an input and a
   curve that exist; ranks within the adventurer profile are distinct.
4. **Same-world check**: before deleting the old code, run the bench
   world 2,400 ticks with the old `Brain.think` and with the new one from
   the same seed, and compare every adventurer's zone, tile, health and
   level. They must match. If they do not, the port has a difference:
   find it (bisect by tick), do not accept it.

---

### A4b. Task lists and memory

**Task lists** (`sim/ai/tasks.gd`), section 3.8. A list is an array of
step strings; a step is `verb` or `verb:argument`. `e.mind["task"]` holds
`{"name", "at"}`. `Tasks.tick(w, e) -> int` runs the current step's
function; `DONE` moves to the next step; the list is `DONE` after the
last, `FAILED` if any step fails. Steps needed now: `walk:<spot>`
(`World.book` + `walk_queue`), `trade`, `bank`, `wait:<ticks>`,
`if:<input>` (skips to the step after the next `end` when the input is
0), `end`, `return_home`. Rewrite `town_trip.gd` as this list, which is
`Brain._town` step for step:

```gdscript
"town_trip": ["walk:merchant", "trade", "wait:40",
              "if:gold_to_bank", "walk:banker", "bank", "wait:40", "end",
              "return_home"]
```

- `walk:<spot>`: `w.book(e, spot)` if not booked, then `w.walk_queue(e)`
  each tick until it returns true; then turn to face the spot's folk.
- `trade`: `w.adventurer_shop(e)` and `w.speak(e, "shop")`. `bank`:
  `w.adventurer_bank(e)`.
- `wait:40` ends with `w.unbook(e)` and `e.errands_done += 1`, as
  `_town` does after each counter.
- `gold_to_bank`: `e.gold > (9000 if e.rich else 800)` and the town has a
  banker.
- `return_home` clears `e.errand` and hands over to `return_home`.

Check `test_living_towns` still passes: same trip, same waits.

**Memory**, section 3.9, in `e.mind`:

- `"last_seen": [x, y, tick]`: set by `fight.gd` each tick it has line of
  sight to its target. When the target is alive but out of sight and
  reach, `fight.gd` walks to that tile first, and gives up (`FAILED`)
  when it gets there or after 100 ticks.
- `"died_at": {"zone", "level", "tick"}`: set in
  `World._adventurer_dies`. The `hunt` option's prey must be at most
  that level minus 1 while it stands in that zone, for 10 minutes of
  ticks.
- `"people": {id: value}` with at most 8 entries (drop the one nearest
  zero when full), values -100 to 100. One function changes it:
  `Memory.note(e, other_id, amount)`. Hooks, all in `World`. The three
  that fire on a creature's death go in `_kill` **above** the lines that
  clear `target.threat`, `target_id`, `tokens` and `claimed_by`: they
  read those. "Had threat on it" means threat of 100 or more (one point
  of damage); merely standing near adds 50 and does not count.

| When | Who notes whom | Amount |
|---|---|---|
| A creature dies and two friendly characters both had threat on it | each the other | +10 |
| A friendly spell heals it (H1) | healed notes healer | +15 |
| A creature targeting it dies to someone else while it was under 30% health | it notes the killer | +25 |
| Someone kills a creature it had claimed (`claimed_by`) | it notes the killer | -20 |
| A character strikes it (`_damage`, source a character) | it notes the striker | -60 |

  Only adventurers keep this memory. The player is remembered like
  anyone else, by entity id.

**Tests** (add `test_memory`, `test_tasks`): each hook changes the value
by its amount; a ninth person pushes out the entry nearest zero; a save
round trip keeps it; a target that breaks line of sight is followed to
where it was last seen; a list with a failing step fails; `if:` skips.

---

### T1. Teams: you and them

Design: section 4. Read it first.

**Read first:** `World.talk`, `World.question`, `World.answer`,
`World._can_harm`, `World._claimed_by_other`, `World.move_to_zone`,
`World.travel`, `World.log_out`, `World.save_state` / `load_state`,
`Sessions._bring_friends`, `Adventurers.describe`.

**Data** (`sim/data.gd`): `TEAM_MAX := 4`, `TEAM_XP_RANGE := 15`,
`TEAM_ACCEPT := 0.35` (tunable), `TEAM_LEASH := 12`.

**Who may team with whom** (owner, 2026-11-30):

```gdscript
## Concord with Concord. The Ember Host with the Ember Host. Renegades
## (side id "unsworn") with renegades and with the Ember Host.
static func team_side(side: String) -> String:
    return "concord" if side == "concord" else "ash"   # host and unsworn

static func can_team(w, a, b) -> bool:
    return a != b and w.is_character(a) and w.is_character(b) \
        and team_side(a.side) == team_side(b.side)
```

In the code a renegade and a Host character are **enemies**
(`World.side_group`). A team overrides that between its members only:
Host soldiers and guards still attack a renegade teammate, and Host
towns still refuse them. That is intended.

**The record** (`sim/ai/group.gd`; `w.groups := {}`, `w._next_group := 1`
on `World`; `e.group := -1` on `Entity`, replacing `e.party`):

```gdscript
{"id": 3, "kind": "team", "leader": 17, "members": [17, 40, 52],
 "intent": "hunt", "focus": -1, "anchor": [x, y], "anchor_zone": "greywood",
 "hold": false, "formed": 12345}
```

```gdscript
static func form(w, leader, member) -> int          # new team of two; returns its id
static func join(w, gid: int, e) -> bool            # false when full or not can_team with the leader
static func leave(w, e, why: String) -> void        # says the "team_leave_<why>" line; disbands a team left with one member
static func mates(a, b) -> bool                     # a.group >= 0 and a.group == b.group
static func leader_of(w, e)                         # entity or null, in any zone
static func update(w, g: Dictionary) -> void        # refreshes focus and anchor
```

- **Finding a member in any zone.** Add `w.where := {}` (entity id to
  zone name), set wherever an entity enters a zone (`_place`,
  `move_to_zone`, `_switch_zone` for the player, and `log_in`, which
  puts a saved body straight into `entities`) and erased where one
  leaves the world (`log_out`, and `Events._end`, which erases squads
  and the caravan). At the end of `load_state`, rebuild it whole from
  `zones` (loading renumbers some ids). Add `func body_by_id(id: int)`
  returning `zones[where[id]]["entities"].get(id)` or null (not `body_of`:
  that name is taken, and takes a roster index). Use it for every team
  lookup; `w.entities.get(id)` only sees the zone in use.
- **The player always leads a team it is in.** Adventurers' own teams
  are led by whoever formed them.
- **Save:** `groups` and `next_group` in `save_state`; `group`,
  `last_hit` and `last_hit_tick` in `Entity.to_dict` / `from_dict` (the
  player is saved only through those). On load cast ids with `int()`.
  **The player's id changes on load** (`from_dict` does not restore it):
  wherever a saved id may be the player's (a team's `leader` and
  `members`, `people`, `asked`, `invite`), map
  `int(state["player_id"])` to `player.id`.
- **Logging out and in.** `log_out` stores the whole body in the roster
  (`to_adventurer_dict`) and `log_in` rebuilds it, perhaps hours later
  on another tile. So: `World.log_out` calls
  `Group.leave(self, e, "session")` itself, before it builds that
  dictionary; and `log_in` resets `group = -1`, the kept path
  (`path`, `path_goal`, `path_wait`, `path_fails`), `last_hit`, and in
  `mind` the running action, the task and `last_seen`. It keeps
  `people`, `died_at`, `asked` and `sociable`. An old save's
  `party` (a leader's entity id) becomes a team: for each distinct
  leader id, form one with its followers.
- `Sessions._bring_friends` calls `Group.form` / `join` in place of
  setting `party`. Friends are of any side today; from now on a friend
  brings the character of theirs that `can_team` with the leader
  (nearest in level, as today), and does not come if none can. `test_war`
  expects at least five party members in `session_world(300, 21.0)`; if
  the count falls short for this reason, say so and ask before changing
  the number.
- `Group.update` runs once per team from the end of `World.step_some`
  (where `Sessions.check` and `Events.tick` run), before the last
  `_use_zone` there. For each team: `_use_zone(where[leader])` first,
  **then** test `(w.tick + g["id"]) % w.decision_ticks() == 0`
  (`decision_ticks` looks at the zone in use), and do the searches below
  in that zone:
  - `anchor`, `anchor_zone`: the leader's tile and zone.
  - `focus`: the leader's `target_id` if that is alive and in the
    leader's zone; else `leader.last_hit` if hit within the last 100
    ticks and alive; else the nearest creature whose `target_id` is a
    member; else -1. (`last_hit`, `last_hit_tick`: new saved fields on
    `Entity`, set in `World._damage` when the source is a character.)

**Rules that change for teammates**

- `_can_harm(a, b)`: after the existing "safe mode off" line for the
  player, return false when `Group.mates(a, b)`. (With safe mode off the
  player's blow lands; then `Group.leave(w, player, "betrayal")`, each
  member notes -60, and the renegade rule applies as it already does.)
- `_claimed_by_other(creature, pc)`: false when the claimant is a
  teammate.
- `Senses.look`: a teammate is never in `foes` or `enemies`, always
  counts in `allies`; a creature on a teammate is always `ally_foe`
  material.
- ~~`World.yields`: teammates let each other past~~ removed by TWEAKS R6 (nobody swaps places).

**Asking.** In `World.talk`, when the faced entity is an adventurer:
`ask = {"kind": "team", "who": npc.id}` and return true. Put this branch
**before** the guard `npc.kind != "npc"` (which returns false, and after
which the code indexes `Data.NPCS[npc.template]`), and after a check that
the player is not a ghost. `answer` empties `ask` before its `match`:
copy `ask["who"]` into a local first (as it does for `army`), then check
that body is still alive and in the zone. In `question`:

- not a teammate: speaker = their name, text = "<class>, level N.",
  options `[["team", "Team up"], ["later", "Never mind"]]`;
- a teammate: options `[["hold", "Wait here"]` or `["follow", "Follow me"]`,
  `["dismiss", "Part ways"]`, `["later", "Nothing"]]`.

In `answer`, `"team"` calls `Group.ask(w, player, them)`, which computes
the score below, forms or joins on yes, and emits a `talk` event with
their line either way.

**Willingness** (`Group.willing(w, asker, them) -> Dictionary` returning
`{"score", "reason"}`; no dice):

| Check, in this order | Result |
|---|---|
| not `can_team` | 0, `side` |
| they are in a team already | 0, `taken` |
| asker's team has `TEAM_MAX` | 0, `full` |
| they are fleeing, or on a town trip | 0, `busy` |
| `them.session_end >= 0 and them.session_end - w.tick < 12000` (10 minutes; -1 means no session) | 0, `leaving` |
| otherwise | `sociable * level_term * memory_term`, reason = the smallest of the three terms |

- `sociable`: new trait, 0 to 1, on `Entity`, saved in the mind. **No
  new dice**: `describe` is called thousands of times in a row, and one
  more draw would change every character after the first. Derive it:
  `absi(hash("soc|%s|%d" % [name, level])) % 100 / 100.0` in
  `Adventurers.describe`, and read it in `Adventurers.outfit` with
  `spec.get("sociable", 0.5)` (old saves' specs do not have it).
- `level_term`: gap = `abs(asker.level - them.level)`; 1 up to 3, falling
  to 0 at 10.
- `memory_term`: `clampf(1.0 + people.get(asker.id, 0) / 100.0, 0.0, 2.0)`.
- Yes when `score >= Data.TEAM_ACCEPT`. Lines in `Data.SPEECH`:
  `team_yes`, `team_no_side`, `team_no_taken`, `team_no_full`,
  `team_no_busy`, `team_no_leaving`, `team_no_sociable` ("I hunt
  alone."), `team_no_level`, `team_no_memory`; and for later steps
  `team_leave_session`, `team_leave_band`, `team_leave_side`,
  `team_leave_memory`, `team_leave_gone`, `team_leave_dismissed`,
  `team_leave_betrayal`, `team_wait`, `team_ask`, `team_ready`,
  `team_potions`. Three lines each, ours.
- **Lines the player must see** (answers, leaving) do not go through
  `World.speak`: it is silent for 20 seconds after the speaker's last
  line. Pick the line from the table and
  `_emit("talk", {"text": "<Name>: <line>"})`.

**Following** (options added to the adventurer profile by a `team`
package while `e.group >= 0` and it is not the leader; these replace
`leader_fight` and `follow` from A4):

| Rank | Option | True when | Action |
|---|---|---|---|
| 72 | `team_cross` | leader is in another zone and not `hold` | task `follow_out` |
| 71 | `team_catch_up` | not `hold`, in the leader's zone, further than `TEAM_LEASH` from its slot | `follow_slot` |
| 60 | `team_fight` | the team's `focus` is valid for it (`_can_harm`, not `peaceful`, same zone) | `fight` |
| 58 | `team_follow` | not `hold`, further than 1 tile from its slot, and not fighting | `follow_slot` |

- **Slots.** Member number k (its place in `members`, leader excluded,
  from 0) stands at `anchor + OFF[k]`, with `h` the leader's heading and
  `p` its perpendicular `Vector2i(-h.y, h.x)`:
  `OFF = [-h - p, -h + p, -2 * h]`. If that tile is not walkable, use
  `w._free_near(tile)`. `follow_slot` is
  `Steer.toward(w, e, slot, 20, true)`. `team_catch_up` carries
  `"say_on_change": "team_wait"` ("Wait for me!") and, being above
  `keep_errand` and `team_fight`, pulls a member out of whatever it was
  doing short of fleeing or a fight it is already in.
- **`follow_out`** (task list): find the exit toward the leader: the
  tile in `w.map.exits` whose `"to"` is `anchor_zone`, nearest to the
  member (each entry is `{"to": zone name, "at": Vector2i, "kind": ...}`).
  If the zone has no such exit (the leader is two zones on), use the
  routing the quest arrow uses, `World.way_toward(goal)`, with two
  changes: give it a `from: Vector2i` parameter (it measures from
  `player.pos` today) and treat a harbour master's tile as "no way"
  (adventurers cannot sail: the member stays, and leaves the team by the
  `gone` rule if the leader does not return).
  Walk to a tile **next to** the exit, not onto it (`Steer.toward`
  refuses exit tiles, and stepping on one does nothing for an
  adventurer: only the player travels that way). Once next to it, call
  `w.move_to_zone(e, <the exit's "to">, <the exit's "at">)`; repeat
  until in the leader's zone. `move_to_zone` sets `e.home` to where it
  lands: correct for a follower.
- While in a team, an adventurer's `go_home`, `town` and `event` options
  are off (add a `not in_team` consideration to each). T4 gives them
  team manners.
- `hold`: set by "Wait here": members stay where they are and defend
  themselves; "Follow me" clears it.

**Leaving** (`Group.leave`), checked at each decision for members:

| When | `why` |
|---|---|
| its session is over (the `logout` option fires) | `session` |
| the leader has been in a zone whose level band is more than 8 above or below its level for 60 seconds | `band` |
| the leader is not `can_team` with it any more (turned renegade from the Concord) | `side` |
| `people[leader]` is below -40 | `memory` |
| the leader has been dead or absent for 5 minutes | `gone` |
| the player picks "Part ways" | `dismissed` |
| a teammate strikes it (in `World._damage`, beside the call to `_turn_renegade`) | `betrayal`: the striker is put out of the team |

`log_out` records the zone and tile it stands on, and `log_in` puts it
back there. So that a follower does not end up living where you parted:
`log_in` stores `mind["from"] = {"zone", "pos"}`; an adventurer that
leaves a team in another zone than that sets `e.session_end = w.tick`
(it logs out by the normal rule) and `mind["go_home"] = true`, and
`log_out` then writes `mind["from"]` into the record's `zone` and `pos`.

**Tests** (add `test_teams`):

1. A sociable adventurer (`sociable` 0.9, same side, same level) says
   yes; `player.group == a.group`; the player leads.
2. A loner (`sociable` 0.1) says no with reason `sociable`; asking again
   gives the same answer.
3. Level gap 12: no, reason `level`. Another side: no, reason `side`. A
   renegade and a Host character: yes. A Concord and a renegade: no.
4. A fifth member is refused: reason `full`.
5. Teammates cannot harm each other with safe mode on; a creature
   claimed by one may be struck by the other.
6. The player walks 20 tiles: the member ends within 2 tiles of its slot.
7. The player strikes a wolf: the member's `mind["why"]` becomes
   `team_fight` and its target is the wolf.
8. The player travels to another zone: within 30 seconds the member is
   in that zone, in the team, near the player. (Two-zone world as in
   `test_travel`.)
9. Save and load: the team, its leader and `hold` are the same; an old
   save with `party` loads into a team.
10. The member's session ends: it says its line, leaves, the team of one
    disbands (`player.group == -1`).
11. Friends who log in together still form a team (the `party` checks
    are in `test_war`; change them to `group`).
12. A sociable adventurer never placed by sessions (`session_end == -1`)
    is not refused as `leaving`.
13. A member that logs out is out of the team before its body is stored;
    logged in again it has `group == -1` and still remembers the player.

---

### T2. Sharing

**Read first:** the end of `World._kill` (from `var earned`),
`Combat.grant_xp`, `World.loot_owned_by_other`, `World._count_kill`.

**Experience** (owner, 2026-11-30: "split evenly, so higher levels don't
benefit, but lower levels get the right amount"). In `_kill`, for a
creature killed by a character in a team:

1. `sharers` = the killer plus every teammate alive, in the same zone,
   within `Data.TEAM_XP_RANGE` tiles of the creature.
2. `share = earned / sharers.size()` (integer division); the killer also
   gets the remainder. `earned` here is `Combat.kill_xp` only.
3. Each sharer gets its share through `Combat.grant_xp`, with the same
   level-up event or line the killer gets today.
4. The player's bestiary bonus (`_record_kill`) is the player's alone, on
   top, and only for the player's own kills.
5. Work out `sharers` and `share` **before** the line
   `"You killed the %s (+%d xp)."` is built (it is built right after
   `var earned` today), so the line shows the killer's own share. The
   others get the `"level"` line when they level, and no 15% `"kill"`
   line (no extra dice).
6. Messages: the killer's line shows its own share. When a teammate
   kills, the player gets `info`: "<Name> killed the <creature> (+N xp)."

No bonus for being in a team, and no level-difference term: a creature
still gives its whole experience (PLAN ground rule 6); a team divides it.

**Kill quests:** a teammate's kill within range counts for the player's
kill quests (`_count_kill`). The bestiary counts only the player's own.

**Loot:** piles keep their 30-second owner. An adventurer never picks up
a pile whose `owner` is a teammate while that teammate is within
`TEAM_XP_RANGE`, whatever the timer says (add to `Senses.look`'s pile
rule). The player may always take a teammate's pile after its timer.

**Tests** (add `test_team_sharing`): two in range split 100 as 50/50;
three split 100 as 34/33/33 with 34 to the killer; a teammate 20 tiles
away gets nothing and the killer gets all; a level 30 and a level 10
get the same number; a teammate's kill advances the player's kill quest
but not the bestiary; a greedy teammate leaves the player's pile alone.

---

### T3. They ask

**Read first:** `World.speak`, `Data.SPEECH`, how the view draws and
answers `world.question()`.

**The `social` package** (adventurer profile), one option:

| Rank | Option | True when | Action |
|---|---|---|---|
| 22 | `invite` | not in a team; running `roam` or hunting (not in a fight this decision); `sociable >= 0.6`; a candidate exists; has not asked anyone for 3 minutes | `invite` |

**Candidate:** the nearest character within 8 tiles with `can_team`,
level gap 5 or less, not in a fight, not in a town errand, and either in
no team or leading one with room; with `people[candidate] >= 10`, or any
candidate at all when `sociable >= 0.85`; and not asked by this
adventurer in the last 10 minutes (`mind["asked"][id] = tick`, at most 8
entries).

**The `invite` action:**

- To an adventurer: it speaks `team_ask`; the other answers by
  `Group.willing(w, asker, other)` at once and speaks its line; on yes,
  `Group.form(w, asker, other)` (the asker leads), or `join` when the
  other leads a team with room.
- To the player: it speaks `team_ask`; `w.invite = {"from": id,
  "until": w.tick + 200}` (saved). **Only when** the player has no open
  question, has dealt or taken no damage for 100 ticks, and has room.
  The view shows one line near the quick slots: "<Name> asks to team up:
  Y". `World.accept_invite()` (the Y key; confirm it is free) forms or
  joins with **the player leading**. It lapses by itself after 10
  seconds; a lapse counts as no and is not held against the player.

**Tests** (add `test_team_invites`): two compatible sociable adventurers
hunting 5 tiles apart with `people` at 10 are a team within 60 seconds;
two loners never are; an invitation to the player sets `w.invite` and
lapses after 200 ticks with no team; it is never set while the player
fights; accepting makes the player the leader; the same adventurer does
not ask the same person twice within 10 minutes.

---

### A5. Creatures and soldiers on the engine

**Goal:** `World._ai` and `World._use_abilities` become profiles and
actions. **Same behaviour.**

**Read first:** `World._ai`, `_choose_target`, `_take_token`,
`_use_abilities`, `_charge`, `_pounce`, `_pull`, `_rain_falls`;
`docs/CREATURES.md` 3.

- `_choose_target`, `_set_target`, `_take_token`, `_valid_target` stay in
  `World`, unchanged. The reasoner calls `_choose_target(e)` first, each
  tick, exactly where `_ai` does, and puts the result in the percept.
- Profile `beast` (the default; `Data.NPCS[template].get("ai", "beast")`):

| Rank | Option | True when | Action |
|---|---|---|---|
| 90 | `finish_ability` | has a target, and `e.rain` or `e.gaze` is set (rain is checked first) | `ability_hold` (the top of `_use_abilities`) |
| 80 | one option per id in `e.abilities` whose kind is `fury`, `gaze`, `charge`, `rain`, `rally`, `pull` or `pounce`, in that order | has a target; ability ready; the test in its `match` arm | `ability_<kind>.gd` |
| 60 | `melee` | target next to it (not diagonal) | `creature_melee` |
| 55 | `cast` | template has `casts`, `cast_cd == 0`, in range | `creature_cast` |
| 50 | `chase` | has a target | `creature_chase` |
| 20 | `post` | no target, `guard_post`, `move_cd == 0`, further than 2 from home | `hold_post` |
| 0 | `wander` | no target | `creature_wander` |

The reasoner needs three things for this profile that A4 did not:

- **`"every": 1`** on the profile: it decides every tick.
- **No inertia** (`"inertia": 1.0`): the running option gets no bonus.
- **A fifth result, `SKIP`**: the action did nothing that ends the turn;
  go on to the next option in written order, in the same tick. With it,
  walking the options top to bottom is exactly `_ai`:
  - `ability_fury` and `ability_rally` always return `SKIP` (their
    `match` arms have no `return true`); the loop goes on to the next
    ability, as today.
  - `ability_charge` and `ability_pounce` return `SKIP` when `_charge` /
    `_pounce` return false.
  - `creature_melee`: `flank_until = -1`, face the target,
    `if _take_token(e, p, "melee"): try_attack(e)`, and the turn ends
    **whether or not it got a token**.
  - `creature_cast`: only `_take_token(e, p, "ranged") and try_cast(...)`
    ends the turn (then set the heading and
    `move_cd = maxi(move_cd, move_delay)`). With no token or a refused
    cast it returns `SKIP` and the creature moves in the same tick.
  - `creature_chase`: `if e.move_cd > 0: return` **first**; then the
    diagonal wait (`flank_until`); then `Steer.toward`. The wait must not
    start while `move_cd > 0`, or `test_slip_past_creature` changes.
  - `creature_wander` is `_ai`'s own rule, dice and all:
    `(e.hostile or e.faction != "") and e.move_cd == 0 and rng.randf() < 0.03`,
    in that order. The once-a-second rule of A3 is only for the dormant
    branch in `_step_zone`.
- Abilities of kind `on_hit` and `bolt` (most of `e.abilities`: `rend`,
  `venom_*`, `crush`...) get no option: the `match` ignores them today.
- With no target, nothing above `post` applies: `_ai` returns before
  `_use_abilities`, so a gathered gaze or rain just waits.
- The `caravan` stays outside (A3).

- Do not put creatures on the 10-tick period: melee timing would
  change. Their option list is short and all switches; A3's dormancy
  keeps the idle ones free.
- One action file per chosen ability kind (`ability_fury.gd`,
  `ability_gaze.gd`, `ability_charge.gd`, `ability_rain.gd`,
  `ability_rally.gd`, `ability_pull.gd`, `ability_pounce.gd`), each the
  body of its `match` arm.
- `e.gaze`, `e.rain`, `e.flank_until` stay as fields (the view draws
  from the first two).
- Soldiers use `beast` too; nothing else is needed for them.

**Tests:** `test_creature_abilities`, `test_creature_casters`,
`test_ai_chases_and_hits`, `test_slip_past_creature`,
`test_everyone_fights`, `test_events`, `test_events_h2`, `test_dormant`
pass untouched. Run the same-world check of A4 (old `_ai` against the
new, same seed, 2,400 ticks, every creature's tile and health). Extend
`test_ai_tables`: every template's `ai` names a profile; each of the
seven chosen ability kinds has an action file.

---

### A6. Townsfolk on the engine

Profile `townsfolk`: `errand` (rank 10, a task list: pick, walk, stay)
and `idle` (rank 0). `Brain._next_errand`'s weighted pick stays as it is,
dice and all, inside the `errand` action's `start`. `test_living_towns`
passes untouched. After this `sim/brain.gd` is deleted: move
`SPEAK_EVERY` to `sim/data.gd` (`World.speak` reads it). `World` calls
`Reasoner.think` for every kind **except the `caravan` template**, which
`Events` moves and `_step_zone` skips.

---

### T4. Roles

Needs H1 (menders), A5 (packs).

- **Role** from class, in `Data.CLASSES[id]["role"]`: `front` (warrior,
  paladin, gladiator, wanderer), `back` (hunter, mage, assassin),
  `mender` (cleric). Check the class list in `Data.CLASSES` and give
  every class one. `docs/CLASSES.md` plans seven more classes and gives
  each its role (berserker, mercenary, monk: `front`; druid, bard,
  necromancer: `back`; priest: `mender`); its bard's songs and its
  priest's healing are built on this team layer.
- **Packages added while in a team:**
  - `front`: its own option `team_fight_front` at rank 62, same test as
    `team_fight` (ranks are fixed when the tables are compiled; an
    option never changes rank while the game runs).
  - `back`: in `fight.gd`, when in a team, `Steer.keep_range` so that a
    front teammate is nearer the target than it is, when one exists.
    Tier 0 only (the player's zone); elsewhere today's rule.
  - `mender`: no new option. H1's heal reflex, when in a team, looks at
    teammates first: any under 60% health in reach and sight, lowest
    health share first, no loyalty roll. (A ranked option would sit
    below `keep_fighting` and a cleric in a fight would never heal.)
- **Resting:** option `team_rest` (rank 52): not in a fight, its
  `hp_share < REST_BELOW`, and the leader has not moved for 40 ticks. It
  says `team_ready` when back above `REST_UNTIL`. If the leader moves
  off, `team_catch_up` (rank 71, T1) gets a resting member up.
- **Town:** when the leader stands on safe ground, members' `town`
  option is on again (their own errands by their own needs), and after
  it they return to their slot. A member short of potions in the field
  says `team_potions` once per 5 minutes; if still short after 2
  minutes, it goes to the nearest town of its side in that zone and
  comes back (task list); with no such town in the zone, it stays.
- **When the player dies:** members' `hold` is set at the bag for 60
  seconds (they defend it), then they wait at the nearest safe ground in
  the zone; after 5 minutes without the player in the zone: `leave`
  with `gone`.
- **An AI leader** sets `intent`: `rest` when any member is under
  `REST_BELOW` and nobody is fighting (members sit, the leader waits);
  `resupply` when half the team passes `_needs_town` (the leader's
  `town` option turns on; members follow and shop); else `hunt`.
- **Packs are not built** (owner, 2026-11-30: every creature near you
  attacks by the usual rule, G1 included). The group record (3.7) can
  hold a pack later without change.

**Tests** (add `test_team_roles`): a warrior and a hunter teammate: the
warrior reaches the focus first and the hunter ends further from it than
the warrior; a cleric teammate heals the lowest member before attacking;
hurt members sit when the player stands still and stand up when the
player walks 13 tiles away; in town a member short of potions buys and
returns to its slot.

---

### T5. Team interface

View only (`view/main.gd`); no rules here. Keyboard first, mouse too.

- **Panel:** under the minimap or at the top of the side panel (fit the
  fixed layout, PLAN 5.9): one row per member: name, level, class, a
  health bar, a mana bar for casters, and the zone's name when they are
  elsewhere. The leader is marked.
- **Marks:** a brass ring under teammates; their names in brass.
- **Menu:** E on a teammate opens the question box (T1). A key for the
  team itself (confirm one is free) opens: *Wait here* / *Follow me*,
  *Leave the team*.
- **The invitation line** (T3) and the friendly target ring (H1).
- **Console:** team lines ("<Name> joins you.", "<Name> leaves: ...")
  under the Talk filter.
- **F3:** for teammates also show the team's intent and focus.
- **Robot** (`tools/playtest.gd`): add a pass that asks a sociable
  adventurer (place one with `sociable` 1.0 through the robot's own
  save), hunts one creature together, checks the experience was halved,
  crosses a zone, and parts ways.
- `README.md`: the new keys.

---

### A7. Tiers

**Replaced by `docs/SPEED.md` S5** (built 2026-12-01): zones more than one
exit from the player's run every fourth tick, on a clock of their own.
What follows is the earlier idea, kept for the record.

`World.decision_ticks()` already gives the player's zone 10 ticks and
every other zone 20 (built 2026-11-30). This step makes it three tiers:

- Tier 0: the player's zone: `DECISION_TICKS`.
- Tier 1: a zone one exit from it (`map.exits` targets, both ways):
  twice that.
- Tier 2: the rest: four times that.

Compute the tier of each zone when the player changes zone, keep it on
the zone record (a cache). Target scoring (3.2), ranged spacing (T4) and
speech run only in tier 0: guard them with `w.tier() == 0`.

**Tests:** a fight left in a far zone ends with the same winner with
tiers on and off (same seed; health may differ); teams' `Group.update`
follows the leader's zone's tier.

---

### A8. Overlay and curves

- F3: activity, target, `mind["why"]`; pressing again lists the three
  best options with each consideration's value. `Reasoner.decide` keeps
  those only when `w.debug_ai` is set (do not build strings otherwise).
- Then replace switches with curves, **one at a time, each with the
  owner's yes and its own scenario test**: `flee` (falling on health,
  rising with foes), `rest`, `pick_fight` (the odds as `rising`),
  `invite`. With curves in, options that should compete get the same
  rank (for example `loot` and `hunt` both 20) and weights.

---

### A9. A special creature that heals itself (optional)

Owner (2026-11-30): no creature flees; every creature near you attacks
by the usual rule (with G1's level gap); "maybe if we have some boss or
special creature we can make it cast heal on himself." Keeping range,
packs and healing each other are **not** wanted now.

Build only when the owner names the creature. It must need only table
lines and one action file; if it needs more, the engine is missing
something: fix the engine, not the creature.

- `Data.CREATURE_SPELLS`: a new kind, `"mend"`:
  `{"name": ..., "kind": "mend", "heal_pct": 20, "below": 0.4, "cooldown": 400, "warn": 20}`.
- An ability option at rank 80 like the others (A5): ready, and
  `hp_share` below `below`. The action gathers for `warn` ticks (shown
  to the player like a gaze, so it can be answered with burst damage),
  then heals `heal_pct` of its maximum health.
- Test: the creature heals once under 40%, not again before the
  cooldown; killing it during the warning prevents the heal.

### A10. Adventurers live like players (after the whole C++ port)

Owner (2026-12-04), looking at a town square of only townsfolk: AI
adventurers should live like real players. **Planned, not started: built
after the whole C++ refactor (ENGINE E7 to E11 done), in C++ only**
(ENGINE 7.6: before E9 every AI change is made twice). It changes how the
world plays, so `same_world` and the recordings differ: new baselines, and
the owner sees towns and a death before it goes in.

Today (checked 2026-12-04): a town trip walks to the merchant, sells loot,
buys back only the kit (red and blue potions, arrows), banks gold above 800
(9,000 if rich) and walks home; a death drops the bag and 30 s later the
adventurer is back home restocked from its bank (a stand-in for the ghost's
walk to a priest); only a player's teammate near a reviver stays a ghost.
Adventurers spend almost all their time in the wilds, so town squares show
townsfolk only.

What A10 adds, each its own slice, data-driven where it can be:
1. **Time in town.** Between hunts an adventurer rests, chats, walks between
   shops, waits for friends: town squares hold adventurers like players.
2. **Death as a player.** A ghost walks to the nearest priest and is raised
   (or by a teammate's Revive), then goes back for its bag if it is worth it.
3. **Real shopping.** Buys gear upgrades for its class by level and budget,
   from the same shop list, prices and rules as a player; sells what it
   cannot use; repairs.
4. **The bank as a player.** Withdraws when it needs gold for an upgrade or
   a restock, keeps savings otherwise.
5. **Meeting up.** Forms or joins a team in town before heading out (T3's
   asks), and regroups there after a wipe.
6. Quests and crafting, as far as adventurers do not already (to check
   against ENGINE E7c and E7d first).

Rules: every action goes through the same world calls a player's input
uses (no shortcuts), the E10 rules of ENGINE 7.6 hold (own zone, read-only
percept, intents applied in order, zone dice), and town load stays inside
the SCALE 18 budget.

---

### Bench log

| Date | After step | Avg tick | Worst tick | Notes |
|---|---|---|---|---|
| 2026-11-30 | (before A0, first measurement) | 14.1 ms | 25.0 ms | 600 adventurers, 872 creatures, 39 zones; before far zones decided half as often |
| 2026-11-30 | A0 (`tools/ai_bench.gd`, 3 runs) | 17.0 ms | 32-40 ms (one run 161 ms) | Bigger world: 82 zones, 600 adventurers, 1,850 creatures, 41 soldiers, 132 townsfolk. Median 16.3 ms, 99th 26.6-27.1 ms, 3-6 ticks over 30 ms. Per tick: adventurers 7.2 ms (fight 2.1, decide 1.9, town 1.7), creatures 5.7, townsfolk 0.4. Counts per tick: 28.7 decisions, 28.7 scans, 9.9 path searches, 1.8 failed. Worst tick is noisy; compare averages. Over the starting budgets (16,000 / 30,000 us); owner raised them to 18,000 / 45,000 |
| 2026-11-30 | A1 (3 runs) | 14.5 ms | 24-29 ms | Median 14.0 ms, 99th 20.5 ms, none over 30 ms. Adventurers 5.1 ms (decide 1.5), creatures 5.4, grid rebuild (`senses`) 1.7. About 1.4 ms of the gain is luck: on seed 7 the old pile choice let a town queue jam form (town 1.6 ms, 1.8 failed paths a tick); with the nearest pile it does not (0.24 ms, 0.8). Other seeds (`BENCH_SEED`) jam either way, with no pattern, so it is not a behaviour change. Like for like the gain is about 1 ms. The grid is exact: 3,600 ticks with buckets and with a walk over the whole zone, same choices, end in the same world |
| 2026-11-30 | A2 (3 runs) | 12.4 ms | 21-24 ms | Before A2 (same day): 14.6 ms. Median 11.9 ms, 99th 17.2 ms. Searches 8.8 to 0.5 a tick, failed 0.8 to 0.1. Creatures 5.4 to 4.3 ms, adventurers 5.1 to 4.2 (fight 2.1 to 1.3): a third less, not the half the plan hoped. At tick 3,600 the activities match A1's (fight 197 against 190), one walker in ~2,600 is waiting out a failed search, 150 follow a kept path |
| 2026-11-30 | A3 (seeds 7, 8, 9, against the same code with dormancy off) | 13.8 / 12.4 / 13.2 ms (off: 13.0 / 12.8 / 13.3) | 24-30 ms | Creatures think 188 times a tick instead of ~1,500; creature time 4.6 to 4.0 ms on every seed. The averages move with town jams (town time 1.4 / 0.35 / 0.77 ms on, 0.08 / 0.02 / 0.64 off); without town time A3 saves 0.3 to 0.8 ms. The dice changed, so seed 7 is not comparable with the rows above |
| 2026-12-01 | H1, H2, H3, G1, and the town walking fix | 14.3 / 14.3 ms (seeds 7, 8) | about 24 ms | Town jams gone: town time 0.004 to 0.01 ms a tick on seeds 7 to 9 (was up to 1.4). The spell reflex first cost 1.8 ms a tick; with `Senses.needy` and cheap checks first, adventurers are back to about 5.5 ms. The grid rebuild rose 0.3 ms (it lists who is in need). Fights last longer now that clerics heal: fight time 1.4 to 1.7 ms |
| 2026-12-01 | A4 (seed 7, 3 runs each, alternated with the H/G commit) | 17.0 / 17.5 / 18.7 ms (H/G: 16.8 / 18.7 / 18.1) | 26-40 ms (spikes to 180-330 ms in both) | The machine was noisy all day (the H/G commit measured 14.8 to 18.7 ms), so compare like for like: adventurers 6.95 against 6.53 ms (about 6% more), decisions 2.07 against 1.82 ms. Alone, a decision costs 31 us against 25 (look 20): calling the inputs as `Callable`s costs what the old chain of `if`s did not. Brought down from 37 us by walking a flat, typed table and doing on and off curves inline. Same world: 2,400 ticks, 28,800 snapshots of every adventurer (zone, tile, health, level, activity, target) identical to the H/G commit |
| 2026-12-01 | A4b (seed 7, 3 runs each, alternated with A4) | 21.0 / 16.2 / 17.1 ms (A4: 23.9 / 15.8 / 17.6) | - | The first pair ran on a busy machine (both 5 ms slow). Like for like on the other two: fight time 2.20 / 2.31 against 1.90 / 2.05 ms (about 0.3 ms more: a line-of-sight check for fighters not beside their target, and fights that go on searching), adventurers 6.67 / 6.96 against 6.35 / 6.76. Path searches 0.7 against 0.6 a tick |
| 2026-12-01 | T1 (seed 7, 2 runs each, alternated with A4b) | 15.9 / 15.8 ms (A4b: 15.4 / 17.8) | - | The second A4b run hit a slow spell (a 20 ms zone); like for like on the first pair: adventurers 6.76 against 6.43 ms. The end of each tick grew to 258-277 us against 26, most likely the team update (one zone switch per team, every tick; not measured on its own). Teams are only the friends who log in together so far |
| 2026-12-01 | T3 (seed 7, 2 runs each, alternated with T2) | 18.8 / 17.0 ms (T2: 19.4 / 16.1) | - | A noisy machine: one pair faster, one 0.4 ms slower (adventurers 7.24 against 6.87 ms, decisions 2.23 against 2.09). Within the noise; the invite option is gated by its cheap inputs first |
| 2026-12-01 | A5 (seed 7, 2 runs each, alternated with T5) | 16.8 / 16.8 ms (T5: 16.0 / 17.4) | - | Creatures 5.15 / 5.15 ms against 4.35 / 4.65: about 0.6 ms more, the price of walking the table through Callables (as A4 for adventurers). The same creatures think (n:ai 217.7 in all four runs) |
| 2026-12-01 | A6 (seed 7, 2 runs alternated with A5, then one after the change below) | 17.4 / 17.2 / 17.1 ms (A5: 16.9 / 16.8) | - | Townsfolk 0.56 ms against 0.33 (the table walk, as for creatures). Creatures first went 0.15 ms slower through the one entry point; called directly again, 5.16 ms, A5's level |
| 2026-12-01 | T4 (seed 7, 2 runs each, alternated with A6) | 19.3 / 17.3 ms (A6: 17.1 / 19.2) | - | Too noisy to say: one pair 2.3 ms slower, the other 2.0 ms faster (adventurers 7.81 / 7.19 against 6.94 / 7.56) |
| 2026-12-01 | FIXES F1, F2, F3 (no speed change intended, not benched apart) and P1 (seed 7; P1's skip off and on, alternated twice) | P1 on: 17.5 / 18.7 ms (off: 19.6 / 20.3) | 25-32 ms | P1 measured on the new `teams` line (the team update at the end of the tick): 0.201 / 0.214 ms off, 0.086 / 0.095 on, about 0.12 ms saved (the file expected 0.08). The averages move with the machine's noise. Same world: `tools/same_world.sh`, 31,476 body-checkpoints identical |
| 2026-12-01 | FIXES P2 (seed 7, `tools/bench_compare.sh`, old and new alternated twice) | 17.7 / 19.5 ms (before: 17.6 / 19.2) | 23-48 ms | Creatures 4.78 / 5.16 ms against 5.16 / 5.58: about 0.4 ms saved (the NPC kind kept on the body). The averages drifted up through the four runs (17.6, 17.7, 19.2, 19.5 in order) and adventurers, untouched, went up with them: the machine, not the change. The timers worked out once have no bench line of their own. Same world: 31,476 body-checkpoints identical. The file expects about 1.4 ms from P2 and P3 together |
| 2026-12-01 | FIXES P3 (seed 7, `tools/bench_compare.sh`, alternated twice) | 19.5 / 16.7 ms (before: 19.2 / 17.1); median 17.5 / 16.1 (before 18.1 / 16.5) | 22-62 ms | Grid rebuild (`senses`) 2.22 / 1.80 ms against 2.68 / 2.26: about 0.46 ms saved, as quiet zones (no character, soldier or caravan) skip it. Creatures mixed (5.20 / 4.51 against 5.06 / 4.63). With P2 about 0.9 ms of the 1.4 the file expected for both (P2's timers have no line). Same world: 31,476 body-checkpoints identical. `test_watchers` forces every way in and out (logouts, logins, a zone change, travel, an event's soldiers, a load) and fails if the logout or the event ending stops counting |
| 2026-12-01 | FIXES P4 (seed 7, alternated twice; the dice change) | 19.0 / 17.6 ms (before: 18.0 / 17.8) | 23-45 ms | Fight time (`a:fight`) 2.24 / 2.09 ms against 2.56 / 2.53: 0.32 / 0.44 ms saved (the file expected 0.42 with P5). The averages moved with a 45 ms spike in one run. The sight memory is saved (a loaded world must have it) |
| 2026-12-01 | FIXES P5 (seed 7; P5's condition off and on, alternated twice; the dice change) | on: 17.8 / 17.8 ms (off: 18.7 / 18.6) | - | New line `a:reflexes`: 1.80 / 1.79 ms off, 1.23 / 1.23 on, 0.56 ms saved (the file expected 0.57). Adventurers 8.14 / 8.11 to 7.37 / 7.38 ms |
| 2026-12-01 | FIXES P6 (seed 7, alternated twice) | 18.2 / 17.6 ms (before: 17.9 / 17.5) | - | No measurable gain: `a:decide` 2.48 / 2.40 against 2.45 / 2.42. One look is about 22 us (bucket walk 9.3, pile search 6.4, the per-body part P6 touched 6.3), about 29 a tick: 0.65 ms in all. Same world: identical. Committed as is (owner) |
| 2026-12-01 | After FIXES P1 to P6: budgets set (seeds 7, 7, 7, 8, 9) | 17.5 / 17.5 / 17.7 / 17.9 / 17.8 ms | 26-83 ms | Median 17.1 to 17.8 ms, 99th 22.1 to 23.8. From FIXES section 1's 19.9 ms, about 2 ms saved (the file hoped for 16.7: P6 gave nothing). New budgets: average 18,000 us (unchanged: lower would fail on the noise), and the **99th-percentile tick, 25,000 us, in place of the worst (45,000)**, which is noise. The bench now builds its world with `session_world` of `tests/base.gd` (with a seed). One more run hit 38.7 ms at the 99th while another program used a full core: a busy machine can trip even the 99th |
| 2026-12-01 | FIXES P7 (seed 7, alternated twice; the dice may change) | 13.8 / 14.0 ms (before: 15.1 / 15.0) | 99th 17.8 / 19.2 (before 19.7 / 19.8) | About 1.1 ms saved (the file expected 2). `senses` 1.59 ms to 0.09: the grid is no longer rebuilt. Part of it moves elsewhere: `a:reflexes` 1.11 to 1.52 ms (the healers' `needy` list is now built on first request, once per zone and tick, from the character buckets) and the setter on every move. The machine was quieter than for the P6 rows: compare within a row |
| 2026-12-01 | SPEED S0: the bench without the profiler, three seeds, two more worlds | evening, profiler off: 13.16 / 12.86 / 12.75 ms (seeds 7, 8, 9; median 12.86). Profiled: 14.04 / 13.81 / 13.73 | 99th 17.1 / 16.8 / 17.1 ms | The profiler's own cost: about 0.9 ms a tick; budgets now apply to the unprofiled run. **Quiet** (100 online, 4 am): 4.49 ms (99th 6.1). **Big** (164 zones, every zone twice, 1,200 online): 25.36 ms (99th 33.2): the cost about doubles with the world, over budget (not a budgeted world). The player's zone (`zone_player`): 0.25 to 0.36 ms a tick on the evening world, 0.67 on the big one |
| 2026-12-01 | SPEED S1 (seed 7, alternated twice, profiler off; the dice change) | 12.98 / 12.98 ms (before: 13.08 / 13.09) | 99th 17.1 / 16.6 (before 17.4 / 17.1) | About 0.1 ms saved (the file expected 0.2 to 0.4): events of zones other than the player's are no longer built (the bench now sets `far_events` false, as the game does). The player's zone is stepped first, then its neighbours: no bench gain, a key press no longer waits on other zones |
| 2026-12-01 | SPEED S2 (seed 7, profiler off, alternated three times; same world) | 13.96 / 16.77 / 13.65 ms (before: 13.73 / 13.71 / 15.32) | 99th 18.8 / 43.5 / 17.9 (before 18.2 / 18.3 / 26.1) | **No measurable gain** (the file expected 0.5 ms): the clean runs give 13.65 to 13.96 against 13.7. Every body is still visited; the turn mark that keeps the world the same costs about what the four countdowns did. The Claude app used over four cores during these runs, hence the 16.8 and 15.3 ms outliers. Same world: 31,476 body-checkpoints identical. Its use is S3 |
| 2026-12-01 | SPEED S3 (seed 7, profiler off, alternated twice; the dice change) | 12.02 / 11.18 ms (before: 14.06 / 14.02) | 99th 15.8 / 14.7 (before 19.7 / 18.3) | **About 2.4 ms saved** (the file expected 2 to 3). `creatures` 4.97 / 4.52 to 3.46 / 3.00 ms. Up to 1,549 bodies asleep or waiting to respawn; `tools/check_awake.gd`: 120 checks over 2,400 ticks, none wrong |
| 2026-12-01 | SPEED S4 (seed 7, profiler off, alternated three times; same world) | 13.83 / 12.48 / 12.70 ms (before: 17.87 / 12.69 / 12.65) | 99th 29.5 / 17.8 / 18.5 | **About 0.1 to 0.2 ms**, under a third of the file's 10 to 15% (1.2 to 1.8 ms). The first round ran while another program used a full core. Same world: identical. Types on the bodies in the ten named functions and their hottest locals |
| 2026-12-01 | After SPEED S0 to S4, before S5 (seeds 7, 8, 9) | profiler off: 12.70 / 12.37 / 12.12 ms (median 12.37). Profiled: 13.33 / 13.67 / 12.94 | 99th 17.0 / 15.5 / 15.6 ms | Taken with the machine's load at 6 to 9 (other programs, one at a full core): the alternated comparisons of each step are the reliable gains (P7 1.1, S1 0.1, S2 0, S3 2.4, S4 0.1 to 0.2 ms). Per part (seed 7, profiled): adventurers 7.42 ms, creatures 3.25, townsfolk 0.59, teams 0.10, senses 0.09. The player's zone: 0.23 to 0.37 ms |
| 2026-12-01 | SPEED S5 (seed 7, profiler off, alternated twice; the dice change) | 6.52 / 8.28 ms (before: 14.96 / 12.84) | 99th 9.8 / 18.1 (before 35.6 / 17.9) | **About 6 ms saved, the tick about halved** (the file hoped for a third). Adventurers 7.5 / 9.7 to 4.3 / 4.3 ms; creatures 3.1 / 4.1 to 1.5 / 1.5. A loaded machine (load about 7) during these runs: the per-part lines are the steadier measure |
| 2026-12-02 | SPEED S6, points 1 to 3 (seed 7, profiler off, alternated twice; same world) | 6.41 / 6.35 ms (before: 6.60 / 6.65) | - | **About 0.25 ms** (the file expected 0.5). Creatures 1.52 to 1.34 ms (the hand-written walk); `a:decide` unchanged at 1.82 (the team gate and the pure-input cache are lost in the noise). The look is 1.09 of those 1.83 ms (60%): point 4 waits for the owner (see SPEED S6). Machine load about 10 |
| 2026-12-02 | SPEED S6 point 4 tried (seed 7, profiler off, alternated twice; the dice change) | 8.37 / 7.40 ms (before: 5.69 / 6.19) | - | **Slower; not kept.** `a:decide` 1.69 / 1.70 to 1.79 / 1.78 ms, adventurers +0.15 ms (the averages swung with machine load; the per-part lines are the measure). Only 18% of decisions could skip the full scan |
| 2026-12-02 | SPEED S7 calibrated, outline on against off (same code, profiler off, twice each; machine load 7 to 70) | evening: 1.75 / 1.50 ms on, 6.59 / 5.86 off | 99th 5.4 / 3.2 on | **The tick about a quarter** (the file hoped 1.5 to 2 ms). Every zone twice with the same 600 online: 1.82 / 1.81 ms (+3%): it no longer grows with the world. With 1,200 online (all in the original zones): 3.7 / 3.5 on, 11.0 / 12.5 off. Not yet on in the game: the table is rebuilt after Balance's batch first |

---

## 7. Owner's answers, and what is still open

**Answered (2026-11-30):**

1. **Team experience:** split evenly among the members near the kill.
   "Higher levels don't benefit, but lower levels get the right amount."
   (T2)
2. **Spells on friends:** good spells may be cast on any character of the
   caster's own faction, in a team or not. (H1)
3. **Team size:** 4 at most.
4. **Who may team:** only your own faction: Concord with Concord, the
   Ember Host with the Ember Host. Renegades (the code's `unsworn`) may
   team with renegades and with the Ember Host. (T1)
5. **Far zones decide less often:** taken as accepted; it is already in
   the code (`World.decision_ticks`).
6. **Plan first.** Nothing here is to be built until the owner says so.
7. **No creature flees.** A creature does not attack first someone far
   above its level; it fights back if struck. (G1)
8. **Cures:** *curar veneno* is **Cure Poison**, *remover parálisis* is
   **Release**, for when a creature or an adventurer holds you. (H2)
9. **Release** can be cast on yourself while paralysed, and on others.
   Any class with mana buys and learns it; it is not given by class. (H2)
10. **Clerics** get a spell that heals and removes bleeding and other
    statuses (**Purify**). Statuses are temporary, so only a cleric with
    it removes bleeding early. (H2)
11. **No antidote potion.**
12. **Warrior, gladiator and hunter** get spells paid in health and
    stamina, kept in the same place as every other spell: **Break Free**
    (ends paralysis, roots, slows, poison, bleeding and burning on
    yourself) and **Frenzy** (attack speed). The paladin gets neither.
    More may come later. (H3)
13. **Creatures:** all attack by the usual rule; no fleeing, ranges or
    packs for now. Perhaps a boss or special creature that heals itself.
    (A9, optional)

**Chosen by the plan, for the owner to overrule:**

- The player always leads a team it is in.
- An adventurer already in a team refuses a new one.
- A teammate's kill counts for your kill quests, not for your bestiary.
- No experience bonus for being in a team.
- A renegade teamed with a Host character is still attacked by Host
  soldiers and refused by Host towns.
- Mend reaches 6 tiles and needs line of sight; healing someone draws
  half the healed amount as threat from what is fighting them.
- Keys: Shift+T for a friendly target, Y to accept an invitation, one
  more for the team menu. To be confirmed free when built.
- "Much more level" is 10 levels or more; bosses and soldiers are not
  bound by it.
- Release and Break Free also clear roots and slows; neither works
  against being dazed, turned to stone or in dread (1 to 2 seconds).
- Cure Poison by class: cleric and paladin. Purify removes bleeding,
  burning, poison and slows.
- Break Free at level 8, Frenzy at level 12. Their cooldowns are per
  spell and do not lock other spells.
- Warrior spells do not train the Magic skill (owner agreed), and
  their cooldowns are their own (owner agreed).
- Bows follow melee's speed rules in full: Frenzy speeds shots (owner),
  and so a slow slows them, as it already slows blows.
- Two existing tests say "only classes with mana have spells"; they are
  reworded to "spells that cost mana" (H3).
- All spell and technique numbers (costs, cooldowns, levels, the
  scroll's price, Frenzy's speed and length) are first guesses.

**Still open:**

1. **Frenzy's numbers** (a third more blows for 10 seconds of every 30,
   for 8% health and 30 stamina) against the melee balance targets.
   (Answered 2026-12-03, `docs/BALANCE.md` B5: 4% health, 25 stamina, a
   third faster.)
2. **A9:** which boss or special creature heals itself, if any.
3. **Dice order:** A3 and G1 change the order of dice rolls, so a save
   made before them plays out differently afterwards. It still loads.
4. **More spells** later (blessings, others).
5. **Trading and duels with adventurers** (PEOPLE.md "Later"): the same
   question box can offer them; not planned here.

---

## Sources

- [Choosing Effective Utility-Based Considerations](http://www.gameaipro.com/GameAIPro3/GameAIPro3_Chapter13_Choosing_Effective_Utility-Based_Considerations.pdf) (Mike Lewis, Game AI Pro 3; Guild Wars 2: Heart of Thorns)
- [Dual-Utility Reasoning](http://www.gameaipro.com/GameAIPro2/GameAIPro2_Chapter03_Dual-Utility_Reasoning.pdf) (Kevin Dill, Game AI Pro 2)
- [An Introduction to Utility Theory](http://www.gameaipro.com/GameAIPro/GameAIPro_Chapter09_An_Introduction_to_Utility_Theory.pdf) (David Graham, Game AI Pro)
- [Modular Tactical Influence Maps](http://www.gameaipro.com/GameAIPro2/GameAIPro2_Chapter30_Modular_Tactical_Influence_Maps.pdf) (Dave Mark, Game AI Pro 2)
- [Crowd Pathfinding and Steering Using Flow Field Tiles](http://www.gameaipro.com/GameAIPro/GameAIPro_Chapter23_Crowd_Pathfinding_and_Steering_Using_Flow_Field_Tiles.pdf) (Elijah Emerson, Game AI Pro)
- [More AI in Less Processor Time: "Egocentric" AI](https://www.gamedeveloper.com/programming/more-ai-in-less-processor-time-egocentric-ai) (Game Developer)
- [Flow field optimization, 3K to 10K agents](https://epheria.github.io/en/posts/FlowFieldOptimization3Kto10K.en) (spatial hashing)
- [Static typing in GDScript](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html) and [GDScript progress report: typed instructions](https://godotengine.org/article/gdscript-progress-report-typed-instructions) (Godot)
- [Integrating HTN planning and behavior trees for multi-agent coordination](https://ojs.aaai.org/index.php/AIIDE/article/view/13044) (Neufeld, Mostaghim, Brand, AIIDE 2020)
- [Engineering hybrid intelligence: lessons from Iron Reclamation's AI](https://itch.io/devlog/1081913/engineering-hybrid-intelligence-lessons-from-building-iron-reclamations-ai.amp) (one developer's report)
- [A good companion: balancing emotions and practicality](https://gamedeveloper.com/design/a-good-companion---balancing-emotions-and-practicality-when-designing-companion-characters) (Game Developer)
- Earlier sources: `docs/PEOPLE.md`, end of file.
