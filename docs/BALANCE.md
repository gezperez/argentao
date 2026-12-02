# Balance: the early game first

Status: plan, 2026-12-01. Nothing here is built.

`docs/PLAN.md` section 6 lists four balance problems that have no plan:

- **The early game is hard** (problem 5). With every skill at 0 the
  robot's Warrior falls to 8% health killing five wolves and dies three
  times on the bandit quest.
- **Mid and late creatures were tuned once**, before the bestiary's bonus
  experience, and never again (problem 5).
- **The Paladin is the weakest melee class at every stage** (5.10).
- **Frenzy only pays for itself** (problem 12).

This plan measures first, gets the owner's targets, then changes numbers
one at a time. Read `docs/PLAN.md` sections 4.2 ("Measure before
explaining"), 5.4 and 5.10 before starting.

---

## 0. Rules for every step

1. **Numbers only, and only in `sim/data.gd`.** No new rule, no change to
   `sim/combat.gd` or `sim/world.gd`. If a target cannot be reached with
   numbers, stop and report: that is a design question for the owner.
2. **One number, one run.** Change one thing, run the tool, write the
   result down. Never change three numbers and then measure.
3. **Never change a number the owner fixed:** the experience rule (a
   creature always gives its full experience), the skill cap by level
   (`Combat.skill_cap`), the melee targets of PLAN 5.10. After every
   change, `godot --headless --path . --script res://tools/compare_classes.gd`
   must still exit 0.
4. **Other sessions edit `sim/data.gd`.** Change only the lines of the
   creatures, quests and constants a step names, commit them by file name
   as soon as a step is proven, and never reformat a line.
5. **A test that pins a number you changed** is updated to the new number,
   in the same commit. Any other failing test is not yours: report it.
6. **What the tools cannot see.** They fight on an empty floor, one
   creature at a time, rested between fights. The real game has packs,
   walking and bad luck. The robot is the last word (step B3).

---

## 1. What is known today

Read from the code on 2026-12-01; check each before relying on it.

- **Skills are capped by level** (`Combat.skill_cap`): from a base of 0
  the cap is `100 × level / 50`, so 6 at level 3 and 16 at level 8. A new
  character cannot train its way past an early creature.
- **Practice** (`Combat.try_raise`): a success earns 50, a failure 20; the
  first point costs 200 and each next one 5% more
  (`Data.PRACTICE_FIRST_POINT`, `PRACTICE_GROWTH`).
- **The chance to hit** (`Combat.hit_chance`) is 50%, plus 0.4% for each
  point of attack power over the defender's evasion power, plus the level
  gap (`Data.LEVEL_GAP_PER_LEVEL`, capped), held between 10% and 90%.
- **The Isle's quest line** (`Data.QUESTS`) and what it asks:

  | Quest | Creature | Its level | Health | Hit | Reward |
  |---|---|---|---|---|---|
  | `shore` | 5 shore crabs | 1 | 22 | 1-3 | 400 xp |
  | `wolves` | 5 wolves | 3 | 56 | 4-9 | 500 xp |
  | `pack` | Greymane | 5 | 330 | 6-12 | 700 xp |
  | `bandits` | 4 bandits | 8 | 104 | 7-15 | 2,500 xp |
  | `brood` | the Broodmother | 15 | 799 | 14-24 | 5,000 xp |

  The bandit has Attack 23 and Evasion 22 and the Rend ability. PLAN
  section 6 calls bandits "level 5"; the data says 8. One of the two is
  out of date: step B1 settles it by measuring.
- **The Warrior starts** with 140 health, a rusty sword, leather armour, a
  leather cap, a wooden shield and five red potions.
- **`tools/balance.gd`** fights every class against every creature at
  three fixed tiers (levels 1, 6 and 12). It never plays a character
  *through* the levels, so it cannot show what a new player meets.

---

## 2. Steps

### B0. A tool that plays the first hours

New file `tools/journey.gd`, run headless:

```bash
godot --headless --path . --script res://tools/journey.gd
JOURNEY_CLASSES=warrior,mage JOURNEY_RUNS=20 godot --headless --path . --script res://tools/journey.gd
```

What it does, for each class and each of `JOURNEY_RUNS` seeds (default 40):

1. Makes one world on an empty floor and one new character, exactly as
   `tools/balance.gd` does in `build()` with its first tier (level 1,
   skills 0, the class's own starting gear and potions).
2. Walks the Isle's kill quests in the order of the table above. For each
   quest it spawns the creature, fights it with the same bot loop as
   `balance.gd`'s `duel()` (copy that loop; do not write a cleverer bot),
   and repeats until the quest's count is reached.
3. **Keeps the character between fights.** Experience, levels, practice,
   skills, gold, loot and potions carry over. This is the whole point.
4. Between two fights, sets health, mana and stamina to full (a rest).
5. On a death: counts it, restores the character to full, and fights that
   creature again. Nothing is lost (Isle deaths cost nothing).
6. When a quest's count is reached, grants the quest's `xp`, `gold` and
   `item` from `Data.QUESTS`, as the world does when it is handed in.
7. Before each quest, buys red potions with the gold it has, up to the
   number the class started with. Read the price from `Data.ITEMS`.

What it prints, one row per class and quest, averaged over the runs:

| Column | Meaning |
|---|---|
| level in | the character's level when the quest starts |
| skill | its main fighting skill then, and that skill's cap |
| hit % | its chance to hit the creature, from `Combat.hit_chance` |
| hit by % | the creature's chance to hit it |
| swings | blows it needs for one kill |
| taken | health lost in one kill, as a share of full health |
| potions | potions drunk in the quest |
| deaths | deaths in the quest |
| worst | the largest number of deaths any single run had |

It ends with one line per class: total deaths and the level reached.

Three rules for the tool itself:

- It is seeded: two runs print the same table.
- It changes nothing in `sim/`. If it needs something the world does not
  offer, do it in the tool (as `balance.gd` does).
- **Check that it can fail** (PLAN 4.2): raise the wolf's `max_hit` to 90
  in your working copy, run it, see deaths on the wolf quest, and put the
  number back.

**Done when:** the table prints for all classes in under two minutes, and
the Warrior's rows roughly agree with what the robot saw (close to death
on wolves, deaths on bandits). If they do not agree at all, the tool is
missing something the real game has; say what, and stop.

Commit: `BALANCE B0: a tool that plays the first quests (tools/journey.gd)`.

### B1. Show the owner, and agree targets

Put the table in this file under a new heading "Measured, <date>", and
ask the owner the question below. **Stop here until answered.**

The proposal to put to the owner (PLAN section 8, question 5, was never
answered):

| Quest kind | Deaths, average | Potions | Worst run |
|---|---|---|---|
| Ordinary creatures at or under the character's level | 0 | 1 or 2 | 0 deaths |
| Ordinary creatures above the character's level | under 0.3 | 3 or 4 | 1 death |
| A quest boss (Greymane, the Broodmother) | under 0.7 | most of the bag | 2 deaths |

And two things only the owner can say: whether casters may be weaker
than melee classes in the first five levels, and whether the bandit quest
is meant to be done at level 4 or after some hunting.

### B2. Find which number is to blame

Measure before explaining. From the B0 table, for the first quest that
misses its target, read the row:

- **"level in" is far below the creature's level:** the quest line jumps.
  The fix is in the quests or the creature's level (B2a).
- **"hit %" is under 35:** the character cannot land blows. The fix is the
  creature's `evasion` (B2b).
- **"hit by %" is over 65:** it is hit too often. The fix is the
  creature's `melee` (B2b).
- **"swings" is high though "hit %" is fine:** the creature has too much
  health for its level (B2c).
- **"taken" is high though "hit by %" is fine:** it hits too hard (B2c).

Then try, in this order, and keep the first that reaches the targets:

**B2a. The gap between quests.** Compare each quest's creature level with
"level in". Where the gap is more than 2, either lower the creature (the
bandit from 8 toward 5, moving its health, hits, Attack, Evasion and
experience along the curves in `docs/CREATURES.md` section 4: health
`18.5 × L^0.84`, top hit `3.6 × L^0.59`, attack `4 × L^0.77`, evasion
`2.9 × L^0.93`, experience `7.5 × L^1.21`), or raise the experience the
quest before it pays. Lowering a creature changes every place it appears:
grep its id in `sim/world_spec.gd` and `maps/` and check its area's level
band still holds (`tests/test_data.gd` checks bands).

**B2b. Attack and Evasion of the Isle's creatures.** A new character has
skills near 0 and a cap of 2 a level, so a creature's Evasion of 22 is a
wall. Lower the creature's `evasion` or `melee` by a fifth at a time.
Only creatures of level 10 and under.

**B2c. Health or hits of one creature.** Move by a tenth at a time.

Do **not** touch, without the owner: `PRACTICE_*`, `LEVEL_GAP_*`,
`BLOCK_*`, class health, starting gear, potion strength. Those change
every class at every level.

After each change: `tools/journey.gd`, then `compare_classes.gd`, then
`TESTS=data,combat godot --headless --path . --script res://tests/run_tests.gd`.

Commit each kept change on its own: `BALANCE B2: <creature>: <what> from <old> to <new>`,
and add the new table under "Measured".

### B3. The robot agrees

Run the robot's Warrior and Gladiator flows three times
(`PLAYTEST_ONLY=<the sections that fight wolves and bandits> tools/robot_all.sh 3`;
find the section names in `tools/playtest.gd`). The Warrior should finish
the wolves above half health and the bandits without dying in at least
two runs of three. If the tool says fine and the robot says no, the tool
is wrong: fix the tool (B0), not the numbers.

Update PLAN section 6, problem 5, with what was changed.

### B4. The Paladin

PLAN 5.10 says it needs its own targets. Propose these to the owner, then
tune `Data.CLASSES["paladin"]` (its `mods`, health, hits) one number at a
time against `compare_classes.gd`:

| Target | Range |
|---|---|
| Paladin damage per second / Warrior's | 0.85 to 0.95 |
| How long the Paladin lasts / the Warrior, counting its own heal | 1.0 to 1.15 |
| Wins against the level 12 boss in `balance.gd` | 93% or more |

Add the three rows to `compare_classes.gd` so the exit code checks them,
and to the table in PLAN 5.10. Commit: `BALANCE B4: the Paladin's targets, and its numbers`.

### B5. Frenzy

PLAN problem 12 says its numbers (8% health, 30 stamina, 10 seconds, a
quarter faster) are the owner's call, so **ask first**, with this
proposal: using it should win the same fight with 10 to 15% less health
lost. Then measure with `balance.gd` at level 12 with and without Frenzy
(problem 12 has the method) and move one number at a time: its cost and
cooldown are on its line in `Data.SPELLS`, its speed on its line in
`Data.EFFECTS`. Commit: `BALANCE B5: Frenzy is worth pressing`.

### B6. The bands above the Isle

Only after `docs/ITEMS.md` I1 to I3 are merged (gear by family changes
what each class can wear).

1. Add tiers to `tools/balance.gd` at levels 20, 30, 40 and 50, each with
   the gear a class can buy or forge at that level (read the shops in
   `sim/world_spec.gd`). Add `BALANCE_TIER=4` to run one tier alone: the
   full table is slow.
2. The rule (`docs/CREATURES.md` section 4, step 3): every class beats
   each band's standard creature at the band's level, and loses to a
   brute five levels up.
3. Print the cells that break the rule. Fix them a creature at a time,
   as in B2c. Commit per region: `BALANCE B6: <region>`.

---

## 3. Order

| Step | Changes rules? | Needs the owner | Needs |
|---|---|---|---|
| B0 the journey tool | no: a new tool | no | - |
| B1 targets | no | **yes: stop and ask** | B0 |
| B2 the early numbers | numbers | no, inside the limits of B2 | B1 |
| B3 the robot | no | no | B2 |
| B4 Paladin | numbers | **yes: its targets** | - |
| B5 Frenzy | numbers | **yes: its target** | - |
| B6 higher bands | numbers | no | ITEMS I1 to I3 merged |

B0 touches no file anyone else owns and can start today.

## 4. Starting prompt

```text
Read docs/BALANCE.md sections 0 and 1, then build step B0 only: the tool tools/journey.gd. Other sessions are working in this folder: create only that file, change nothing under sim/, never use git stash. Show me the table it prints and the proof that it can fail, then do step B1: put the table in the plan and ask me the questions there. Do not commit or push.
```
