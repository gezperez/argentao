# The AI engine: analysis and plan

Written 2026-11-30. Plan only: nothing here is built yet. It replaces the
"brain" half of `docs/PEOPLE.md` section 4 as the thing to build from; the
targeting rules of PEOPLE section 6 (threat, tokens, claims, courage) stay
as they are and move into the engine unchanged. Section 4 designs teams
(you and adventurers, and adventurers among themselves).

Read with `docs/PLAN.md` 3.3 (the invariants: node-free, ticked, seeded,
no `class_name`, saves are JSON).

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
- Shared distance fields for town goals (`World.flow`) and the swap/yield
  rules that make queues work.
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
difference, and the budget in section 5 holds.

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
    "skirmisher": ["combat_beast", "keep_range", "wander"],
    "coward":     ["flee_hurt", "combat_beast", "wander"],
    "guard":      ["combat_beast", "hold_post"],
    "townsfolk":  ["flee_fight", "errand", "idle"],
}
const PACKAGES := {
    "survive": [
        {"do": "flee", "rank": 90, "why": [
            ["foes_on_me", "step", 1],
            ["no_red_potions", "switch"],
            ["hp_share", "below", "flee_at"]]},
    ],
    "field": [
        {"do": "loot", "rank": 20, "why": [["pile_distance", "falling", 8], ["greedy_for_bags", "switch"]]},
        {"do": "hunt", "rank": 20, "why": [["prey_distance", "falling", 12], ["hp_share", "rising"]]},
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
  `switch`, `step`, `below`, `rising`, `falling`, `bell`, `cooldown`.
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

The ranks reproduce today's order exactly (flee 90, current fight 80, new
attacker 75, travelling 70, party 60, assist 55, rest 50, pick a fight 45,
event 40, town 35, return 30, loot and hunt 20, roam 0), so the port
changes no behaviour before anyone tunes a curve.

### 3.3 Actions (`sim/ai/actions/*.gd`)

One small file per action, the same three functions each:

```gdscript
static func start(w, e, m: Dictionary) -> void      # m is e.mind: the action's own state
static func tick(w, e, m: Dictionary) -> int        # RUNNING, DONE or FAILED
static func stop(w, e, m: Dictionary) -> void       # hand back tokens, queue place, claims
```

- First set, ported from today's code: `melee`, `ranged`, `cast`, `flee`,
  `loot`, `rest`, `roam`, `follow`, `town_trip`, `return_home`, `event`,
  `logout`, `errand`, `hold_post`, plus one per chosen creature ability
  (`fury`, `gaze`, `charge`, `rain`, `rally`, `pull`, `pounce`).
- **State lives in `e.mind`**, one dictionary saved and loaded whole. The
  loose fields (`loot_at`, `errand`, `wait_until`, `logout_at`, `gaze`,
  `rain`, `flank_until`) move into it; a new action adds no field to
  `Entity` and no line to the save code.
- `DONE` or `FAILED` makes the agent decide again at once, as
  `e.activity = ""` does today.
- **Abilities become options**, not a `match`: "use `gaze`" is an option
  in the creature's combat package with considerations (ready, in range,
  line of sight) and the `gaze` action. A new ability is one action file
  and one table line.
- Town spots (PEOPLE 5) stay the smart objects they already are: the
  `errand` and `town_trip` actions ask the spot what to do there.

### 3.4 Steering (`sim/ai/steer.gd`)

- `toward`, `away`, `keep_range`, `along_flow`: the only code that calls
  `try_move` for agents. `_step_toward`, `_step_away`, the creature's
  inline stepping and `walk_to` fold into it.
- **Straight step first for everyone** (creatures included): most steps
  need no search.
- **Keep the path.** A search returns the whole route; the agent keeps up
  to 8 steps in `e.mind` and follows them, searching again only when a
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

### 3.5 Scheduler (`sim/ai/scheduler.gd`)

Who thinks when, by how much anyone could notice.

| Tier | Which zones | Decisions | Acting |
|---|---|---|---|
| 0 | The player's | every 10 ticks (today) | every tick |
| 1 | One exit away | every 20 ticks | every tick |
| 2 | The rest | every 40 ticks | every tick |

- Tiers depend only on the zone graph and where the player is: simulation
  state, so determinism holds. A fight left behind still plays out by the
  full rules (owner's requirement in PEOPLE 7); far agents only take
  longer to change their minds.
- **Dormant creatures.** A creature with an empty threat table, no
  ability in progress, and no character or enemy soldier in its bucket or
  the eight around it does nothing that tick: no target choice, no dice.
  It keeps its cooldowns and regen. One wander step per second replaces
  the 3% roll per tick. In a zone with no characters at all, the whole
  creature pass is skipped. This is the biggest single saving for
  creatures and costs nothing visible.
- **Bookkeeping at a lower rate where exact**: cooldown fields become
  "ready at tick N" stamps compared against `w.tick`, so nothing is
  decremented per entity per tick. Regen already runs on tick multiples.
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
- **People** (adventurers only, at most 8 entries, oldest dropped): a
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

- A team is a **group** (3.7) of 2 to 4 characters of one side, you
  included or not. It is a record on the world keyed by roster character,
  not by entity id, so it survives zone changes, death and saving.
- Members share claims (a teammate's creature is yours to strike), are
  never each other's targets, and count as friends in the courage rule.
- **Experience**: a kill's experience is shared among members within 15
  tiles in the same zone. How it is split is the owner's call (question 4).
- **Loot** stays the killer's for the 30 seconds it already does; AI
  teammates never take a pile you own, greedy or not.

### 4.3 Asking, and being asked

**You ask.** Face an adventurer of your side, press E. The same question
box the harbour master uses opens: *Team up*, *Never mind* (trade and
duels can join this list later). The answer comes from a score, like any
other decision:

| Consideration | Effect |
|---|---|
| Same side, not a renegade, team not full | switches: no if any fails |
| Already in a team | no, unless you are being asked into theirs |
| Level gap | 1 within 3 levels, falling to 0 at 10 |
| **Sociable** (a new trait, 0-1, set at birth like bold, greedy, loyal) | the main term: loners score near 0 whatever else is true |
| What it remembers of you (3.9) | raises or lowers |
| Your reputation with the side | raises a little |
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
Greywood?") and a small prompt appears with a key for yes and one for no.
It never pauses the game or takes your input, never appears while you
fight, goes away after 10 seconds (taken as no), and the same person does
not ask again for 10 minutes.

So teams also form between adventurers in the field, not only among
friends who log in together, and you meet both kinds: the one who asks
you first and the one who will not have you.

### 4.4 Together

The team's blackboard (3.7) carries it:

- **Following.** Each member walks to its slot near you. Over 12 tiles
  behind, it runs to catch up and says so; when you take an exit it
  follows through the same exit and arrives beside you (a task list, 3.8).
  Dungeon floors too.
- **Fighting.** Your target, or whatever is on you, is the team's focus.
  Front members engage it first; back members shoot from behind them;
  a mender heals whoever is lowest. **This needs a rule change first:**
  Mend and Greater Mend heal only the caster today (`World.try_cast`), so
  healing a friend is new for you as well (question 8). Everyone still flees,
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
  with *Stay here*, *Follow me*, *Leave team*, *Dismiss <name>*.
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

## 6. Build order

Each step ends with all rule tests passing and a bench run. Steps 1 to 3
change no behaviour and can ship alone.

**A0. Bench and baseline.** `tools/ai_bench.gd` from the script used for
1.3; record the numbers in this file. Add counters to the profile: scans,
path searches, failed searches.

**A1. Senses.** The bucket grid in `_step_zone`; `_scan`, `_foes_on`,
`_nearby_pile`, `_choose_target`'s fighter loop and `rally` read it.
Type the hot functions. Same decisions as before: prove it with a test
that runs two worlds from one seed, old scan against new, and compares.
*Expected: deciding 3.3 ms to under 1 ms.*

**A2. Steering.** `steer.gd`; kept paths, back-off, straight step first
for creatures, packed search, per-tick cap. This changes which tile an
agent steps to in some cases, so tests that pin exact positions may need
their expectations re-read. *Expected: fighting 2.3 ms and creatures
4.0 ms roughly halved.*

**A3. Dormant creatures and stamp cooldowns.** Changes the dice stream
(fewer rolls), so seeded expectations shift once. *Expected: creatures
under 1 ms, bookkeeping under 1 ms.*

**A4. The reasoner, adventurers first.** `reasoner.gd`, `inputs.gd`,
`profiles.gd`, the action files ported from `brain.gd`, `e.mind` with a
save migration from the loose fields. Ranks reproduce `_decide`'s order.
`brain.gd` shrinks to a shim, then goes.

**A4b. Task lists and memory.** `tasks.gd`; `town_trip` as the first
list; last-seen and bad-places memory with a scenario test each.

**A5. Creatures and soldiers on the engine.** `_ai` becomes the `beast`
profile; `_use_abilities` becomes ability options; `guard_post` becomes
`hold_post`. `_choose_target`, tokens and claims are called from the
`melee` action unchanged.

**A6. Townsfolk on the engine.** Errand and idle as options, with
weighted-random picking.

**A7. Tiers.** The scheduler's table; a test that a fight in a far zone
ends the same way with tiers on.

**A8. Overlay and tuning.** F3 detail; then, and only then, replace
switches with curves where behaviour should be softer (flee, rest, the
courage rule), one at a time, each with a scenario test.

**A9. New behaviours, to prove the point.** Each should need only table
lines and at most one action file: a creature that flees when hurt, an
archer that keeps its range, a pack that calls its mates, a healer that
mends allies. Pick with the owner.

### Teams (section 4), after A4b

**T1. The group record, and you in a team.** `group.gd`; `Entity.party`
becomes a team id with a save migration; `World.talk` answers for
adventurers with the question box; the willingness score with the
`sociable` trait; following by slots; the focus; following through exits;
leaving. Tests: a loner refuses and says why; a friendly one accepts;
the team crosses a zone and is still a team; a save round trip keeps it.

**T2. Sharing.** Claims, experience by the owner's rule, loot manners.
Tests on each.

**T3. They ask.** The `social` package and `invite`; teams forming between
adventurers in the field; the prompt for you; the memory of people. Tests:
an invitation never opens mid-fight; a refused one does not repeat for 10
minutes; two compatible adventurers team up on their own.

**T4. Roles.** Front, back and mender packages; resting and town manners;
an AI leader's intent. Packs and event squads move onto the same group
record.

**T5. The interface.** Team panel with health bars, the team menu, a mark
over teammates, their lines in the Talk filter. Keyboard first; the robot
plays through asking, hunting together, a zone change and leaving.

T1 can be built on today's `brain.gd` before the engine if teams should
come sooner; the price is writing its following and focus rules twice,
once there and again in A4.

---

## 7. Open questions for the owner

1. **Far zones thinking slower (A7)**: acceptable? Fights there still use
   the full rules; agents only react up to two seconds later.
2. **A9**: which new behaviours first?
3. **Seeded expectations**: A2 and A3 change the order of dice rolls, so a
   save made before them continues differently after. Saves still load.
4. **Team experience**: split evenly among members near, split by level,
   or everyone gets the full amount? (PLAN ground rule 6 says a creature
   always gives its full experience; a split is a new rule.)
5. **Team size**: 4, as the friends' groups are today?
6. **Teams before the engine?** T1 first on today's code, or in order.
7. **Unsworn and Host players**: may they team with their own side under
   the same rules? (Assumed yes.)
8. **Healing others**: may Mend be cast on a friend (you and clerics
   alike)? Without it a team has no mender role.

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
