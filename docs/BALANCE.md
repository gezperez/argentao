# Balance: the early game first

Status: 2026-12-02. B0, B1 and B2 done (section "Measured with the
owner's potion rule"). B3 done: bandit aggro 7 → 6, the owner's choice,
and no lower (section "B3: bandits join less"). B4 done (Paladin
damage 0.92). B5 done: Frenzy at 4% health, 25 stamina, a third faster
(section "B5: Frenzy"). B6
done: the owner dropped the brute half of the band rule, and every class
beats every mainland standard (section "B6: the bands above the Isle").
2026-12-03: P3 done (the Gladiator's level 1); P1, P2, P4 wait for the
owner; P5 not started (section "Proposals for PLAN section 6's open
balance problems").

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

## Where it stands (2026-12-03)

The Balance session is finished and archived. The project is in a wrap-up
round; the owner plans the next one.

**Done:**
- B0 the journey tool and B1 the targets (`89cc113e`, `38c8e5d0`).
- B2 Greymane and the Broodmother (`df7db7b2` to `7b6473fa`).
- B3 the robot and the bandits: aggro 7 to 6 (`7cb9fb69`), closed by the
  owner (`af34ec55`).
- B4 the Paladin: `mods.damage` 0.92 (`bed0c34c`), checked by
  `compare_classes.gd` (`8dd1345c`).
- B5 Frenzy: 4% health, 25 stamina, a third faster (`b96784fb`,
  `cecd3184`, `54b84640`), closed by the owner (`3d8429d9`).
- B6 the bands above the Isle (`b381a366`), closed when the owner dropped
  the brute rule (`38e499dc`).
- The tools cast the SPELLS S4 techniques and S5 signatures; spells
  measured at 20 to 50; proposals P1 to P5 (`a2c8a9e1`).
- P3 the Gladiator at level 1: Leather Wraps roll 0-2 (`ff22afb7`,
  recorded `3b089159`). `compare_classes.gd` meets every target.

**Next steps, in order** (each as section 0 says: one number, one run):
1. P1 the late techniques (War Cry, Eclipse Fist, Piercing Shot) pay for
   themselves, as Frenzy now does. Waits for the owner's yes.
2. P2 casters and the Warrior from level 40. Waits for the owner's answer
   (question 2 below).
3. P4 a mainland journey, levels 15 to 50 region by region. Waits for the
   owner's yes, then the owner's targets for the mainland.
4. P5 early skill growth: print points gained per quest and hunt. Not
   started; any change to `PRACTICE_*` only on the owner's word.
5. CLASSES C0b and C0c (on branch `claude/classes-c0bc`) change the
   assassin and remove the rogue: rerun `compare_classes.gd` and the
   tiers once they are in `main`.

**Open questions for the owner:**
1. P1: retune the late techniques the way Frenzy was (health cost 10% to 6
   to 4, then stamina, then strength), with the target "10 to 15% less
   health lost, never fewer wins"?
2. P2: may the Mage and Cleric come out of a fight with less damage than
   the Warrior from level 40? If not, is "no class loses less health than
   the Warrior at the same tier" the target, tuned on their late spells?
3. P4: build the mainland journey? Then: what deaths and pace (for
   example kills per level) should the mainland have?
4. P5: is early growth of fighting skills right as it is (Weapons 2 of 6
   on the wolves, 7 of 10 at Greymane), or should it be faster?
5. `compare_classes.gd` measures single blows: should it learn Frenzy and
   the techniques, or is `balance.gd` the judge for those?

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

## Measured, 2026-12-01

`tools/journey.gd` (step B0), 40 runs per class, at commit `124b60a` plus
the uncommitted `sim/` work in the folder that day, with the hunting step
the owner asked for (B1 answer 4). Whole table in about 4 minutes, most of
it the Broodmother's lost fights; `JOURNEY_UNTIL=<quest>` stops each run
after that quest. (The first table, without hunting, took 69 s and
differed only in the bandit and Broodmother rows.)

```bash
godot --headless --path . --script res://tools/journey.gd
```

"Hunted" and "Hunt deaths" are the kills and deaths of the hunt before
the quest: when the quest's creature is more than 2 levels above the
character, it fights Isle creatures of its own level until it is 2 below.
"Taken" is health lost per kill as a share of full health (over 100%
means potions were drunk). "Hit by" is the creature's chance to land a
blow before the shield's block. A quest is abandoned after 10 deaths
("gave up"): its deaths are then a floor, not a measure, and that run goes
on to the next quest without the reward.

| Class | Quest | Hunted | Hunt deaths | Level in | Skill / cap | Hit % | Hit by % | Swings | Taken | Potions | Deaths | Worst |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wanderer | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| wanderer | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 5.9 | 8% | 0.0 | 0.00 | 0 |
| wanderer | pack | 0.0 | 0.00 | 5.0 | 3/10 | 45 | 55 | 46.6 | 184% | 4.7 | ≥ 2.80 | 10 (gave up 11 of 40) |
| wanderer | bandits | 2.3 | 0.00 | 6.0 | 9/12 | 44 | 54 | 9.8 | 23% | 0.0 | 0.00 | 0 |
| wanderer | brood | 87.0 | 0.00 | 13.0 | 24/26 | 47 | 50 | 0.0 | 0% | 4.8 | ≥ 10.00 | 10 (gave up 40 of 40) |
| warrior | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 5.4 | 1% | 0.0 | 0.00 | 0 |
| warrior | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.5 | 7% | 0.0 | 0.00 | 0 |
| warrior | pack | 0.0 | 0.00 | 5.0 | 7/10 | 47 | 52 | 47.1 | 96% | 2.1 | 0.00 | 0 |
| warrior | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 53 | 14.9 | 31% | 0.2 | 0.00 | 0 |
| warrior | brood | 85.9 | 0.00 | 13.0 | 24/26 | 48 | 49 | 60.0 | 156% | 6.5 | ≥ 9.00 | 10 (gave up 36 of 40) |
| mage | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.3 | 2% | 0.0 | 0.00 | 0 |
| mage | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 46 | 54 | 4.9 | 13% | 0.0 | 0.00 | 0 |
| mage | pack | 0.0 | 0.00 | 5.0 | 4/10 | 45 | 55 | 31.7 | 185% | 3.5 | ≥ 3.70 | 10 (gave up 13 of 40) |
| mage | bandits | 2.9 | 0.00 | 6.0 | 7/12 | 43 | 56 | 7.2 | 28% | 0.1 | 0.00 | 0 |
| mage | brood | 86.4 | 0.00 | 13.0 | 24/26 | 44 | 56 | 0.0 | 0% | 3.8 | ≥ 10.00 | 10 (gave up 40 of 40) |
| rogue | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.8 | 6% | 0.0 | 0.00 | 0 |
| rogue | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 10.5 | 30% | 0.2 | 0.00 | 0 |
| rogue | pack | 0.0 | 0.00 | 5.0 | 8/10 | 48 | 51 | 60.6 | 320% | 5.6 | ≥ 0.85 | 10 (gave up 3 of 40) |
| rogue | bandits | 0.7 | 0.00 | 6.0 | 10/12 | 45 | 52 | 18.1 | 89% | 4.2 | 0.00 | 0 |
| rogue | brood | 86.6 | 0.00 | 13.0 | 24/26 | 48 | 46 | 69.0 | 258% | 4.0 | ≥ 9.90 | 10 (gave up 39 of 40) |
| assassin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 52 | 51 | 5.0 | 4% | 0.0 | 0.00 | 0 |
| assassin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 50 | 53 | 8.3 | 26% | 0.0 | 0.00 | 0 |
| assassin | pack | 0.0 | 0.00 | 5.0 | 7/10 | 51 | 51 | 42.7 | 250% | 6.0 | ≥ 2.25 | 10 (gave up 9 of 40) |
| assassin | bandits | 2.1 | 0.00 | 6.0 | 10/12 | 48 | 52 | 13.4 | 73% | 3.4 | 0.07 | 1 |
| assassin | brood | 86.9 | 0.00 | 13.0 | 24/26 | 52 | 47 | 0.0 | 0% | 5.0 | ≥ 10.00 | 10 (gave up 40 of 40) |
| cleric | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| cleric | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 6.1 | 7% | 0.0 | 0.00 | 0 |
| cleric | pack | 0.0 | 0.00 | 5.0 | 3/10 | 45 | 55 | 46.6 | 168% | 3.5 | ≥ 0.62 | 10 (gave up 2 of 40) |
| cleric | bandits | 0.4 | 0.00 | 6.0 | 8/12 | 44 | 55 | 10.3 | 22% | 0.0 | 0.00 | 0 |
| cleric | brood | 85.7 | 0.00 | 13.0 | 24/26 | 46 | 52 | 0.0 | 0% | 3.2 | ≥ 10.00 | 10 (gave up 40 of 40) |
| paladin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.0 | 2% | 0.0 | 0.00 | 0 |
| paladin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 9.8 | 17% | 0.0 | 0.00 | 0 |
| paladin | pack | 0.0 | 0.00 | 5.0 | 8/10 | 47 | 52 | 56.4 | 192% | 5.2 | 0.07 | 3 |
| paladin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 17.7 | 60% | 2.5 | 0.00 | 0 |
| paladin | brood | 86.1 | 0.00 | 13.0 | 24/26 | 47 | 51 | 77.2 | 223% | 4.2 | ≥ 9.22 | 10 (gave up 36 of 40) |
| hunter | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.3 | 3% | 0.0 | 0.00 | 0 |
| hunter | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 7.3 | 20% | 0.0 | 0.00 | 0 |
| hunter | pack | 0.0 | 0.00 | 5.0 | 7/10 | 47 | 53 | 37.6 | 195% | 4.5 | ≥ 3.00 | 10 (gave up 12 of 40) |
| hunter | bandits | 2.8 | 0.00 | 6.0 | 10/12 | 45 | 53 | 12.6 | 59% | 2.0 | 0.10 | 2 |
| hunter | brood | 87.3 | 0.00 | 13.0 | 24/26 | 48 | 50 | 0.0 | 0% | 3.0 | ≥ 10.00 | 10 (gave up 40 of 40) |
| gladiator | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.5 | 1% | 0.0 | 0.00 | 0 |
| gladiator | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.2 | 10% | 0.0 | 0.00 | 0 |
| gladiator | pack | 0.0 | 0.00 | 5.0 | 7/10 | 47 | 53 | 38.5 | 115% | 2.4 | 0.00 | 0 |
| gladiator | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 12.1 | 32% | 0.3 | 0.00 | 0 |
| gladiator | brood | 85.1 | 0.00 | 13.0 | 24/26 | 48 | 50 | 44.4 | 123% | 5.2 | ≥ 8.60 | 10 (gave up 33 of 40) |

Deaths over the whole line, average of a run, and the level each class
ends at (the Broodmother counts 10 in every run, see below):

| Class | Deaths a run | Ends at level |
|---|---|---|
| wanderer | 12.80 | 13.0 |
| warrior | 9.00 | 13.1 |
| mage | 13.70 | 13.0 |
| rogue | 10.75 | 13.0 |
| assassin | 12.32 | 13.0 |
| cleric | 10.62 | 13.0 |
| paladin | 9.30 | 13.1 |
| hunter | 13.10 | 13.0 |
| gladiator | 8.60 | 13.2 |

**The tool can fail.** With the wolf's top hit raised to 90 for the run
only (`JOURNEY_SET=wolf.max_hit=90`, which sets the number on each wolf the
tool spawns, so `sim/data.gd` was never edited), the Warrior's wolf quest
goes from 0 deaths and 7% health a kill to 1.8 deaths (worst run 5) and
69% a kill; the Mage's from 0 to 2.9 deaths. Two runs of the same command
print the same table.

What the table says:

1. **The shore and the wolves are easy for everyone**: no deaths, no
   potions. The Rogue and the Assassin lose 26 to 30% of their health a
   wolf, the rest 7 to 20%.
2. **Greymane is the hard step, not the bandits.** Met at level 5, it
   costs every class 1 to 3 full health bars and most of the potions.
   The Warrior and Gladiator never die, the Paladin almost never (0.07);
   the Wanderer, Mage, Hunter and Assassin die 2 to 4 times on average and
   a quarter to a third of their runs reach the 10-death wall.
3. **The bandits (level 8) are met at level 6 and are fine**: 0 to 0.15
   deaths, the Rogue and Assassin drink about 4 potions. The data's level
   8 is the current one; PLAN section 6's "level 5" is from before the Isle
   (`13cbc0c` raised bandits from level 5, 70 health, hits 5-11).
4. **The Broodmother is out of reach even after hunting.** The quests
   alone bring a character to level 8. Hunting to level 13 takes about 86
   kills (bandits, spiders, web lurkers) and costs no deaths. At level 13
   only the Warrior, Rogue, Paladin and Gladiator ever win, and only in a
   few runs: 33 to 40 runs of 40 reach the 10-death wall for every class.
5. **The tool does not agree with the robot note in PLAN section 6**
   (Warrior at 8% health after five wolves, three deaths on bandits). That
   note is older than the Isle: then the Warrior met wolves at level 1 (no
   shore quest) and bandits were weaker but met at a lower level. It also
   fought wolves back to back without resting, and in packs. The tool
   rests between fights and meets one creature at a time, as this plan
   asks. Step B3's robot run is the real check; until then, read the
   tool's "taken" as the cost of one fight, not of a quest walked.

### Questions for the owner (step B1)

1. **The targets.** Do these hold? (PLAN section 8, question 5.)

   | Quest kind | Deaths, average | Potions | Worst run |
   |---|---|---|---|
   | Ordinary creatures at or under the character's level | 0 | 1 or 2 | 0 deaths |
   | Ordinary creatures above the character's level | under 0.3 | 3 or 4 | 1 death |
   | A quest boss (Greymane, the Broodmother) | under 0.7 | most of the bag | 2 deaths |

   Measured against them today: the shore and the wolves pass for every
   class, with no potions at all. The bandits pass for every class (the
   first table, without hunting, had the Hunter at a worst run of 3). Greymane passes for the
   Warrior and the Gladiator only; the Paladin (worst run 3), the Cleric
   (0.62, but 2 runs of 40 gave up) and the Rogue (0.85) are close, the
   rest far. The Broodmother fails for everyone.
2. **Casters in the first five levels.** May they be weaker than the melee
   classes? Today at Greymane the Mage dies 3.7 times, the Wanderer 2.8,
   the Hunter 3.0, against 0 for the Warrior.
3. **The bandit quest: at level 4, or after some hunting?** By quests
   alone it is met at level 6 and is easy. If it is meant for level 4, it
   is not reached that early by the quest line as it is.
4. **The Broodmother: how much hunting before her?** The quests bring a
   character to level 8; she is level 15. Is she meant after hunting to
   about level 13-15 (then the tool should be given a hunting step, and her
   row today says nothing), or near level 8-10 from the quests (then she
   or the quests' experience must move, step B2a)?

### The owner's answers (2026-12-01)

1. **The targets hold** as proposed (the table in question 1).
2. **Casters** may drink more potions than the melee classes in the first
   five levels, but must meet the same death targets.
3. **The bandits stay as they are**: met at level 6, and fine.
4. **The Broodmother is the Isle's last boss, meant after hunting to about
   level 13.** The tool therefore hunts: before a quest whose creature is
   more than 2 levels above the character, it fights Isle creatures of its
   own level until it is 2 below.

Next, by the owner's order: B2 for Greymane only, until every class meets
the boss target (under 0.7 deaths, worst run 2) while the Warrior still
needs at least one potion.

## Measured after B2: Greymane, 2026-12-01

Four numbers on Greymane's line, one at a time, each its own commit
(`df7db7b`, `22d59e7`, `cbc212f`, `f414e46`):

| Change | Why (B2's reading of the row) | Greymane row after it, 40 runs |
|---|---|---|
| health 330 → 297 | 31 to 60 swings a kill at a fine hit chance (B2c) | Wanderer, Rogue, Assassin, Hunter each one run at the wall |
| melee 20 → 16 | B2b, a fifth | the Assassin keeps one run at the wall, Hunter worst 3 |
| melee 16 → 13 | B2b, a second fifth | no wall; one Rogue run dies 4 times |
| evasion 18 → 14 | B2b, a fifth | **every class meets the boss target**; Warrior 1.2 potions |

Tried and not kept (through `JOURNEY_SET`, `sim/data.gd` untouched):
health 267 and 240, and top hit 11. Each brought the Warrior under one
potion before it fixed the worst runs.

Before the numbers, two fixes to the tool (`38c8e5d`). Without them one
death with an empty bag made every retry hopeless, and that alone put
runs at the 10-death wall:

- after a death it wakes in town and restocks;
- when it buys potions it first sells its loot (hides, meat, spare gear),
  as the robot does.

These fixes alone moved the old Greymane rows (Mage 3.70 → 1.38 deaths,
Hunter 3.00 → 1.70). `JOURNEY_SET` now also reaches a creature's Attack
and Evasion, which live in its skills.

Checks after every change: `TESTS=data,combat` pass (570 checks).
`compare_classes.gd` exits 1, but on a miss that was there before the
first change and is unchanged by all four (its output is byte-identical):
at level 1 the Gladiator deals 1.46× the Warrior's damage, over its range.
It does not fight Greymane. Not ours to fix; reported.

The whole line now (Brood potions count every retry, each restocked with
the gold of 86 hunting kills):

| Class | Quest | Hunted | Hunt deaths | Level in | Skill / cap | Hit % | Hit by % | Swings | Taken | Potions | Deaths | Worst |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wanderer | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| wanderer | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 5.9 | 8% | 0.0 | 0.00 | 0 |
| wanderer | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 41.3 | 157% | 4.4 | 0.15 | 2 |
| wanderer | bandits | 0.0 | 0.00 | 6.0 | 8/12 | 44 | 54 | 10.1 | 23% | 0.0 | 0.00 | 0 |
| wanderer | brood | 85.6 | 0.00 | 13.0 | 24/26 | 47 | 50 | 0.0 | 0% | 30.9 | ≥ 10.00 | 10 (gave up 40 of 40) |
| warrior | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 5.4 | 1% | 0.0 | 0.00 | 0 |
| warrior | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.5 | 7% | 0.0 | 0.00 | 0 |
| warrior | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 49 | 39.4 | 79% | 1.2 | 0.00 | 0 |
| warrior | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 53 | 15.1 | 31% | 0.1 | 0.00 | 0 |
| warrior | brood | 86.0 | 0.00 | 13.0 | 24/26 | 48 | 49 | 59.9 | 145% | 39.9 | ≥ 7.20 | 10 (gave up 23 of 40) |
| mage | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.3 | 2% | 0.0 | 0.00 | 0 |
| mage | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 46 | 54 | 4.9 | 13% | 0.0 | 0.00 | 0 |
| mage | pack | 0.0 | 0.00 | 5.0 | 4/10 | 47 | 53 | 23.4 | 130% | 2.1 | 0.00 | 0 |
| mage | bandits | 0.0 | 0.00 | 6.0 | 5/12 | 42 | 57 | 7.2 | 27% | 0.0 | 0.00 | 0 |
| mage | brood | 82.8 | 0.00 | 13.0 | 24/26 | 44 | 56 | 0.0 | 0% | 21.5 | ≥ 10.00 | 10 (gave up 40 of 40) |
| rogue | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.8 | 6% | 0.0 | 0.00 | 0 |
| rogue | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 10.5 | 30% | 0.2 | 0.00 | 0 |
| rogue | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 48 | 53.1 | 261% | 5.5 | 0.00 | 0 |
| rogue | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 52 | 18.2 | 89% | 4.5 | 0.00 | 0 |
| rogue | brood | 86.2 | 0.00 | 13.0 | 24/26 | 48 | 46 | 79.3 | 328% | 39.0 | ≥ 9.68 | 10 (gave up 37 of 40) |
| assassin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 52 | 51 | 5.0 | 4% | 0.0 | 0.00 | 0 |
| assassin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 50 | 53 | 8.3 | 26% | 0.0 | 0.00 | 0 |
| assassin | pack | 0.0 | 0.00 | 5.0 | 7/10 | 52 | 49 | 37.6 | 213% | 5.4 | 0.07 | 1 |
| assassin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 48 | 52 | 13.7 | 74% | 3.8 | 0.05 | 1 |
| assassin | brood | 86.0 | 0.00 | 13.0 | 24/26 | 52 | 47 | 46.0 | 174% | 47.9 | ≥ 9.55 | 10 (gave up 37 of 40) |
| cleric | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| cleric | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 6.1 | 7% | 0.0 | 0.00 | 0 |
| cleric | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 39.6 | 137% | 2.9 | 0.00 | 0 |
| cleric | bandits | 0.0 | 0.00 | 6.0 | 7/12 | 43 | 55 | 10.1 | 24% | 0.0 | 0.00 | 0 |
| cleric | brood | 85.5 | 0.00 | 13.0 | 24/26 | 46 | 52 | 70.0 | 142% | 21.4 | ≥ 9.93 | 10 (gave up 39 of 40) |
| paladin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.0 | 2% | 0.0 | 0.00 | 0 |
| paladin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 9.8 | 17% | 0.0 | 0.00 | 0 |
| paladin | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 50 | 50.5 | 163% | 4.3 | 0.00 | 0 |
| paladin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 17.7 | 59% | 2.5 | 0.00 | 0 |
| paladin | brood | 86.2 | 0.00 | 13.0 | 24/26 | 47 | 51 | 74.6 | 244% | 33.3 | ≥ 7.90 | 10 (gave up 26 of 40) |
| hunter | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.3 | 3% | 0.0 | 0.00 | 0 |
| hunter | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 7.3 | 20% | 0.0 | 0.00 | 0 |
| hunter | pack | 0.0 | 0.00 | 5.0 | 7/10 | 48 | 50 | 33.5 | 170% | 4.3 | 0.12 | 2 |
| hunter | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 53 | 12.2 | 56% | 2.1 | 0.07 | 1 |
| hunter | brood | 86.0 | 0.00 | 13.0 | 24/26 | 48 | 50 | 0.0 | 0% | 30.0 | ≥ 10.00 | 10 (gave up 40 of 40) |
| gladiator | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.5 | 1% | 0.0 | 0.00 | 0 |
| gladiator | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.2 | 10% | 0.0 | 0.00 | 0 |
| gladiator | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 50 | 33.0 | 88% | 1.4 | 0.00 | 0 |
| gladiator | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 12.3 | 31% | 0.3 | 0.00 | 0 |
| gladiator | brood | 84.8 | 0.00 | 13.0 | 24/26 | 48 | 50 | 47.1 | 151% | 32.4 | ≥ 7.38 | 10 (gave up 27 of 40) |

| Class | Deaths a run | Ends at level |
|---|---|---|
| wanderer | 10.15 | 13.0 |
| warrior | 7.20 | 13.4 |
| mage | 10.00 | 13.0 |
| rogue | 9.68 | 13.1 |
| assassin | 9.68 | 13.1 |
| cleric | 9.93 | 13.0 |
| paladin | 7.90 | 13.3 |
| hunter | 10.20 | 13.0 |
| gladiator | 7.38 | 13.3 |

What is left. Every quest up to the bandits meets its target for every
class. **The Broodmother does not.** After hunting to level 13 (about 86
kills, no deaths) the Warrior, Paladin and Gladiator win in a third to a
half of the runs. The Rogue, Assassin and Cleric win in one to three, and
the Wanderer, Mage and Hunter never. She is the next B2 step.

## B2: the Broodmother, stopped (2026-12-01)

Measured on `main` at `c5d3664` (ITEMS I1-I2 merged; through the bandits
it changes only the Cleric's rows, and only a little). Trials through
`JOURNEY_SET`, 20 runs a class; `sim/data.gd` was not changed. She is level
15, so B2b (Attack, Evasion: creatures of level 10 and under) is closed;
only B2c (health, hits) is open. Deaths a run at the Broodmother, worst run
in brackets (10 = the wall):

| Her numbers | Warrior | Paladin | Gladiator | Cleric | Mage | Rogue | Wanderer | Assassin | Hunter |
|---|---|---|---|---|---|---|---|---|---|
| as now: 799 health, hits 14-24 | 7.2 | 7.9 | 7.4 | 9.9 | 10 | 9.7 | 10 | 9.6 | 10 |
| health 719 | 5.0 | 3.25 | 5.65 | 9.55 | 10 | 8.75 | 10 | 8.9 | 10 |
| health 647 | 3.0 | 1.7 (8) | 2.35 (8) | 7.65 | 6.0 | 5.0 | 9.6 | 6.95 | 10 |
| health 582 | 0.8 (3) | 0.45 (2) | 1.05 (5) | 3.5 | 1.0 (7) | 2.15 | 8.7 | 4.4 | 9.8 |
| health 524 | 0.55 (3) | 0.15 (1) | 0.6 (5) | 0.45 (3) | 0.1 (1) | 1.05 (5) | 4.25 | 2.95 | 8.2 |
| health 524, top hit 22 | 0.3 (2) | 0.55 (3) | 0.65 (7) | 0.2 (1) | 0.1 (2) | 0.85 (3) | 2.95 (9) | 2.1 (5) | 8.0 |
| health 524, top hit 20 | 0.4 (3) | 0.15 (1) | 0.25 (2) | 0.3 (3) | 0.05 (1) | 0.45 (2) | 2.3 | 1.6 (5) | 7.5 |
| health 472 | 0.25 (2) | 0.15 (1) | 0.3 (3) | 0.05 (1) | 0 | 0.65 (3) | 1.2 (5) | 2.15 | 7.2 |
| health 472, top hit 20 | 0.1 (2) | 0.1 (1) | 0.2 (2) | 0.05 (1) | 0 | 0.3 (2) | 0.9 (5) | 1.05 (3) | 4.9 |
| health 425, top hit 22 | 0.05 (1) | 0.05 (1) | 0.25 (3) | 0 | 0 | 0.35 (1) | 0.45 (2) | 0.85 (3) | 2.95 |

Not her numbers, as now (799, 14-24):

| Instead | Warrior | Paladin | Gladiator | Cleric | Mage | Rogue | Wanderer | Assassin | Hunter |
|---|---|---|---|---|---|---|---|---|---|
| hunt to level 14 (`JOURNEY_HUNT_GAP=1`) | 4.7 | 1.9 | 4.0 | 9.55 | 10 | 4.8 | 10 | 7.35 | 10 |
| hunt to level 15 (`JOURNEY_HUNT_GAP=0`) | 0.55 (3) | 0.55 (3) | 1.1 (8) | 5.95 | 9.1 | 1.45 (7) | 9.05 | 5.05 | 10 |
| 5 red potions for every class (`JOURNEY_POTIONS=5`) | 6.95 | 7.5 | 7.9 | 10 | 10 | 9.15 | 10 | 9.95 | 10 |

Why it stops here (rule 1 of section 0):

1. **Passing every class but the Hunter takes about half her health and a
   tenth of her hits** (near 425 health, top hit 20-22). Even then the
   Assassin and Gladiator are on the edge. On the curve of
   `docs/CREATURES.md` 4, a standard level-15 creature has about 180
   health. At 425 she would be 2.4 times that; Greymane, the Isle's other
   boss, is about 4 times its level's standard. That is a change to what
   she is, not a tuning step.
2. **The Hunter cannot pass with the tool's bot.** `balance.gd`'s bot,
   copied as the plan asks, shoots from where it stands: next to her. It
   never steps back, so a bow gives no edge, and each fight ends with her
   near half health. Only a bot that keeps its distance would measure the
   Hunter, and the plan forbids a cleverer bot without the owner.
3. **Neither more levels nor more potions are enough.** Hunting to her
   own level helps the three toughest classes only. The 5-potion cap
   changes nothing: the classes that lose, lose with potions left
   unbought for want of gold, or die between two drinks.

Questions for the owner:

1. **Cut her (about 425 health, top hit 22), or keep her as a wall** that
   only the toughest classes beat, and only after hunting past level 13?
2. **Her two abilities** (venom: 30% of her blows poison for 5 a second;
   root) are part of her line but are not numbers. Should B2 look at them,
   for example dropping root, before her health?
3. **The Hunter:** may the tool's bot keep its distance with a bow? Then
   all the Hunter's rows are measured again (Greymane included).

The owner's answers (2026-12-01):

1. **Not a wall.** She is the last quest of the starting island; a wall
   there stops most classes from leaving. But the smallest cut that meets
   the target, nearer 472 health (with a top hit of 20 if needed) than
   425, so that more of who she is survives.
2. **Her abilities first:** remove root alone (one change, one run),
   keep venom, measure every class. Then cut health in steps from there.
3. **The bot may keep its distance with a bow** (the owner allowed it).
   The smallest change to `tools/journey.gd` that lets a ranged class step
   back and shoot from range; then every Hunter row is measured again,
   Greymane's included.

Done so far on these answers (`main` at `7ab3b7a0`-`3a6dd52d`, before
ITEMS I3-I5; through the bandits I3-I5 changes nothing measurable):

- **The bow keeps its distance** in `tools/journey.gd`: next to the
  creature it steps away (or aside) instead of shooting. On the empty floor
  no creature catches it: the Hunter now has 0 deaths on every quest,
  Broodmother included, and takes almost no damage. That is the empty
  floor's limit (no packs, no walls), not a measure of the Hunter. No
  Greymane conclusion changes: the Hunter decided none of its four steps
  (melee 13 was for an Assassin run at the wall, evasion 14 for a Rogue run
  of 4 deaths).
- **Her trials without root** (venom kept), deaths a run (worst run):

  | Her numbers | Warrior | Paladin | Gladiator | Cleric | Mage | Rogue | Wanderer | Assassin |
  |---|---|---|---|---|---|---|---|---|
  | no root, 799 (40 runs) | 4.95 | 7.2 | 5.53 | 10 | 9.75 | 9.28 | 10 | 9.5 |
  | no root, 647 | 0.4 (2) | 3.05 | 1.25 | 8.05 | 6.55 | 4.7 | 9.15 | 6.15 |
  | no root, 582 | 0.2 (2) | 1.0 (6) | 0.2 (2) | 2.6 | 1.4 (7) | 2.65 (9) | 7.8 | 4.9 |
  | no root, 524 | 0.1 (2) | 0.5 (5) | 0.2 (2) | 0.2 (1) | 0.15 (2) | 1.3 (5) | 3.8 | 2.0 (6) |
  | no root, 472 | 0.1 (2) | 0.35 (5) | 0.05 (1) | 0.1 (1) | 0.05 (1) | 0.4 (2) | 1.85 | 1.45 (5) |
  | no root, 472, top hit 22 | 0.1 (2) | 0.1 (1) | 0 | 0.05 (1) | 0 | 0.2 (2) | 0.9 (4) | 0.9 (6) |
  | no root, 472, top hit 20 | 0.05 (1) | 0.1 (2) | 0 | 0.05 (1) | 0 | 0.1 (2) | 0.8 (3) | 0.7 (4) |
  | no root, 472, hits 13-20 | 0.1 (2) | 0.1 (1) | 0 | 0.05 (1) | 0 | 0.2 (1) | 0.85 (5) | 0.75 (3) |
  | no root, 472, hits 12-20 | 0 | 0 | 0 | 0 | 0 | 0 | 0.4 (3) | 0.65 (4) |

  20 runs a class unless marked. Root alone is worth little; health is
  what moves the rows. Closest so far: no root, 472 health, hits 12-20,
  where only the Wanderer's and the Assassin's worst runs (3, 4) still
  miss "worst run 2".

Final trials, 40 runs a class, on `main` at `2096ab00` (after ITEMS
I3-I5: creatures drop materials, not shop gear; through the bandits this
changes nothing measurable), no root:

| Her numbers | Wanderer | Assassin | every other class |
|---|---|---|---|
| 472 health, hits 12-20 | 0.40 (3) | 0.65 (4) | 0.03 or under, worst 1 |
| 425 health, hits 14-20 | 0.12 (1) | 0.70 (4) | 0.05 or under, worst 1 |

The Assassin does not move with her health. Every fight it loses ends
with all 5 of its potions drunk, about 1,000 gold unspent, and her at 20 to
180 health. Allowed 8 potions (`JOURNEY_POTIONS=8`) it passes at 472 and
hits 12-20 (0.12, worst 1); at 524 it still does not (0.42, worst 3). The
Wanderer, allowed 5 potions instead of its 3, passes too (0.07, worst 1).
So the last misses are the tool's rule "buy up to the number the class
started with", not her numbers. The smallest cut that meets the target
for every other class is the one chosen.

## Measured after B2: the Broodmother, 2026-12-02

Her line is now: abilities venom only (root removed), health 472 (was
799), hits 12-20 (were 14-24). One commit per number:

| Commit | Change | 20 runs after it (deaths, worst run) |
|---|---|---|
| `991fe0c3` | root removed | Warrior 6.4, Gladiator 5.45; the rest worse |
| `8b85b0a7` | health 799 → 472 | Wanderer 1.9 (7), Assassin 1.55 (7); Warrior, Cleric, Gladiator 0 |
| `9ae08380` | top hit 24 → 20 | Wanderer 0.65 (3), Assassin 0.65 (4); the rest 0.15 or under |
| `15397c5a` | bottom hit 14 → 12 | see the table below (40 runs) |

Root went in by accident inside `991fe0c3` ("GEAR U"): Gear art committed
`sim/data.gd` from the working copy while the root change sat there
under test. The empty commit `519279e4` is the one made for it here,
which found nothing left to commit. After each change: `TESTS=data,combat`
pass (578 checks); `compare_classes.gd` exits 1 on the same pre-existing
Gladiator/Warrior miss, byte-identical to before the first change.

The Hunter's rows are measured with the bow keeping its distance (owner,
2026-12-01). On the empty floor it is never caught: 0 deaths everywhere.
That is the floor's limit, not a measure of the Hunter.

The whole line now, 40 runs, `main` at `9ae08380` plus the bottom hit
(committed as `15397c5a`):

| Class | Quest | Hunted | Hunt deaths | Level in | Skill / cap | Hit % | Hit by % | Swings | Taken | Potions | Deaths | Worst |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wanderer | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| wanderer | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 5.9 | 8% | 0.0 | 0.00 | 0 |
| wanderer | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 41.3 | 157% | 4.4 | 0.15 | 2 |
| wanderer | bandits | 0.0 | 0.00 | 6.0 | 8/12 | 44 | 54 | 10.0 | 23% | 0.0 | 0.00 | 0 |
| wanderer | brood | 85.7 | 0.00 | 13.0 | 24/26 | 47 | 50 | 42.8 | 134% | 5.2 | 0.40 | 3 |
| warrior | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 5.4 | 1% | 0.0 | 0.00 | 0 |
| warrior | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.5 | 7% | 0.0 | 0.00 | 0 |
| warrior | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 49 | 39.4 | 79% | 1.2 | 0.00 | 0 |
| warrior | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 53 | 15.0 | 32% | 0.2 | 0.00 | 0 |
| warrior | brood | 86.0 | 0.00 | 13.0 | 24/26 | 48 | 49 | 44.5 | 98% | 3.9 | 0.00 | 0 |
| mage | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.3 | 2% | 0.0 | 0.00 | 0 |
| mage | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 46 | 54 | 4.9 | 13% | 0.0 | 0.00 | 0 |
| mage | pack | 0.0 | 0.00 | 5.0 | 4/10 | 47 | 53 | 23.4 | 130% | 2.1 | 0.00 | 0 |
| mage | bandits | 0.0 | 0.00 | 6.0 | 5/12 | 42 | 57 | 7.2 | 29% | 0.0 | 0.00 | 0 |
| mage | brood | 82.8 | 0.00 | 13.0 | 24/26 | 44 | 56 | 26.7 | 123% | 2.4 | 0.00 | 0 |
| rogue | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.8 | 6% | 0.0 | 0.00 | 0 |
| rogue | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 10.5 | 30% | 0.2 | 0.00 | 0 |
| rogue | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 48 | 53.1 | 261% | 5.5 | 0.00 | 0 |
| rogue | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 52 | 18.1 | 89% | 4.5 | 0.03 | 1 |
| rogue | brood | 86.2 | 0.00 | 13.0 | 24/26 | 48 | 46 | 52.6 | 234% | 4.1 | 0.03 | 1 |
| assassin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 52 | 51 | 5.0 | 4% | 0.0 | 0.00 | 0 |
| assassin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 50 | 53 | 8.3 | 26% | 0.0 | 0.00 | 0 |
| assassin | pack | 0.0 | 0.00 | 5.0 | 7/10 | 52 | 49 | 37.6 | 213% | 5.4 | 0.07 | 1 |
| assassin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 48 | 52 | 13.3 | 70% | 3.5 | 0.00 | 0 |
| assassin | brood | 85.9 | 0.00 | 13.0 | 24/26 | 52 | 47 | 33.4 | 151% | 7.6 | 0.65 | 4 |
| cleric | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| cleric | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 5.9 | 7% | 0.0 | 0.00 | 0 |
| cleric | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 40.1 | 132% | 2.6 | 0.00 | 0 |
| cleric | bandits | 0.0 | 0.00 | 6.0 | 7/12 | 43 | 55 | 9.7 | 22% | 0.0 | 0.00 | 0 |
| cleric | brood | 85.4 | 0.00 | 13.0 | 24/26 | 46 | 52 | 36.4 | 82% | 1.6 | 0.00 | 0 |
| paladin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.0 | 2% | 0.0 | 0.00 | 0 |
| paladin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 9.8 | 17% | 0.0 | 0.00 | 0 |
| paladin | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 50 | 50.5 | 163% | 4.3 | 0.00 | 0 |
| paladin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 18.1 | 59% | 2.4 | 0.00 | 0 |
| paladin | brood | 86.2 | 0.00 | 13.0 | 24/26 | 47 | 51 | 52.3 | 173% | 4.2 | 0.00 | 0 |
| hunter | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.2 | 0% | 0.0 | 0.00 | 0 |
| hunter | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 54 | 6.9 | 0% | 0.0 | 0.00 | 0 |
| hunter | pack | 0.0 | 0.00 | 5.0 | 6/10 | 48 | 54 | 36.7 | 0% | 0.0 | 0.00 | 0 |
| hunter | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 59 | 11.9 | 0% | 0.0 | 0.00 | 0 |
| hunter | brood | 80.0 | 0.00 | 13.0 | 24/26 | 48 | 64 | 40.6 | 5% | 0.0 | 0.00 | 0 |
| gladiator | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.5 | 1% | 0.0 | 0.00 | 0 |
| gladiator | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.2 | 10% | 0.0 | 0.00 | 0 |
| gladiator | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 50 | 33.0 | 88% | 1.4 | 0.00 | 0 |
| gladiator | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 12.2 | 30% | 0.4 | 0.00 | 0 |
| gladiator | brood | 84.9 | 0.00 | 13.0 | 24/26 | 48 | 50 | 35.7 | 99% | 2.9 | 0.00 | 0 |

| Class | Deaths a run | Ends at level |
|---|---|---|
| wanderer | 0.55 | 14.0 |
| warrior | 0.00 | 14.0 |
| mage | 0.00 | 14.9 |
| rogue | 0.05 | 14.1 |
| assassin | 0.72 | 14.0 |
| cleric | 0.00 | 14.3 |
| paladin | 0.00 | 14.0 |
| hunter | 0.00 | 15.0 |
| gladiator | 0.00 | 14.2 |

Every quest meets its target for every class except one run each of the
Wanderer (3 deaths) and the Assassin (4) at the Broodmother. Both pass
with more potions (above).

**Question for the owner:** the tool buys red potions up to the number
the class started with (Wanderer 3, Mage 2, Assassin 5). With 1,000 gold
in hand at level 13, may the tool carry more before a boss (for example
up to 8, for every class)? Or should the Broodmother's numbers come down
further for the Assassin? Cutting her health to 425 did not help it.

## Measured with the owner's potion rule, 2026-12-02

The owner's answer to the potion-cap question: "Anyone can buy as many
potions as they want." The tool's rule is now: **before every quest and
every hunting fight, and after a death, it sells its loot and buys red
potions up to 20, as far as its gold goes** (`POTIONS_WANTED` in
`tools/journey.gd`; the game has no limit on one stack, and
`Data.MAX_STACKS` counts kinds of item, not items). 40 runs, `main` at
`2fc739fa` (after ITEMS I3-I6), with the Broodmother as committed in
`15397c5a` (venom only, 472 health, hits 12-20):

| Class | Quest | Hunted | Hunt deaths | Level in | Skill / cap | Hit % | Hit by % | Swings | Taken | Potions | Deaths | Worst |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wanderer | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| wanderer | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 5.9 | 8% | 0.0 | 0.00 | 0 |
| wanderer | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 42.5 | 168% | 4.5 | 0.00 | 0 |
| wanderer | bandits | 0.0 | 0.00 | 6.0 | 8/12 | 44 | 54 | 10.0 | 23% | 0.0 | 0.00 | 0 |
| wanderer | brood | 85.7 | 0.00 | 13.0 | 24/26 | 47 | 50 | 44.8 | 151% | 6.2 | 0.00 | 0 |
| warrior | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 5.4 | 1% | 0.0 | 0.00 | 0 |
| warrior | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.5 | 7% | 0.0 | 0.00 | 0 |
| warrior | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 49 | 39.4 | 79% | 1.2 | 0.00 | 0 |
| warrior | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 53 | 15.0 | 32% | 0.2 | 0.00 | 0 |
| warrior | brood | 86.0 | 0.00 | 13.0 | 24/26 | 48 | 49 | 44.5 | 98% | 4.0 | 0.00 | 0 |
| mage | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.3 | 2% | 0.0 | 0.00 | 0 |
| mage | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 46 | 54 | 4.9 | 13% | 0.0 | 0.00 | 0 |
| mage | pack | 0.0 | 0.00 | 5.0 | 4/10 | 47 | 53 | 23.4 | 130% | 2.1 | 0.00 | 0 |
| mage | bandits | 0.0 | 0.00 | 6.0 | 5/12 | 42 | 57 | 7.2 | 29% | 0.0 | 0.00 | 0 |
| mage | brood | 82.8 | 0.00 | 13.0 | 24/26 | 44 | 56 | 25.9 | 114% | 2.6 | 0.00 | 0 |
| rogue | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.8 | 6% | 0.0 | 0.00 | 0 |
| rogue | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 10.5 | 30% | 0.2 | 0.00 | 0 |
| rogue | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 48 | 53.5 | 262% | 7.1 | 0.00 | 0 |
| rogue | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 52 | 18.5 | 90% | 6.3 | 0.00 | 0 |
| rogue | brood | 86.3 | 0.00 | 13.0 | 24/26 | 48 | 46 | 54.5 | 255% | 11.3 | 0.00 | 0 |
| assassin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 52 | 51 | 5.0 | 4% | 0.0 | 0.00 | 0 |
| assassin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 50 | 53 | 8.3 | 26% | 0.0 | 0.00 | 0 |
| assassin | pack | 0.0 | 0.00 | 5.0 | 7/10 | 52 | 49 | 39.5 | 225% | 5.5 | 0.00 | 0 |
| assassin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 48 | 52 | 13.3 | 70% | 3.6 | 0.00 | 0 |
| assassin | brood | 85.9 | 0.00 | 13.0 | 24/26 | 52 | 47 | 36.5 | 192% | 7.1 | 0.00 | 0 |
| cleric | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.1 | 1% | 0.0 | 0.00 | 0 |
| cleric | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 5.9 | 7% | 0.0 | 0.00 | 0 |
| cleric | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 40.1 | 132% | 2.9 | 0.00 | 0 |
| cleric | bandits | 0.0 | 0.00 | 6.0 | 7/12 | 43 | 55 | 9.7 | 22% | 0.0 | 0.00 | 0 |
| cleric | brood | 85.4 | 0.00 | 13.0 | 24/26 | 46 | 52 | 36.3 | 82% | 1.7 | 0.00 | 0 |
| paladin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.0 | 2% | 0.0 | 0.00 | 0 |
| paladin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 9.8 | 17% | 0.0 | 0.00 | 0 |
| paladin | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 50 | 50.4 | 163% | 4.8 | 0.00 | 0 |
| paladin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 18.4 | 61% | 2.8 | 0.00 | 0 |
| paladin | brood | 86.2 | 0.00 | 13.0 | 24/26 | 47 | 51 | 52.8 | 175% | 8.8 | 0.00 | 0 |
| hunter | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.2 | 0% | 0.0 | 0.00 | 0 |
| hunter | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 54 | 6.9 | 0% | 0.0 | 0.00 | 0 |
| hunter | pack | 0.0 | 0.00 | 5.0 | 6/10 | 48 | 54 | 36.7 | 0% | 0.0 | 0.00 | 0 |
| hunter | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 59 | 11.9 | 0% | 0.0 | 0.00 | 0 |
| hunter | brood | 80.0 | 0.00 | 13.0 | 24/26 | 48 | 64 | 40.6 | 5% | 0.0 | 0.00 | 0 |
| gladiator | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.5 | 1% | 0.0 | 0.00 | 0 |
| gladiator | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.2 | 10% | 0.0 | 0.00 | 0 |
| gladiator | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 50 | 33.0 | 88% | 1.4 | 0.00 | 0 |
| gladiator | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 12.2 | 30% | 0.4 | 0.00 | 0 |
| gladiator | brood | 84.9 | 0.00 | 13.0 | 24/26 | 48 | 50 | 35.7 | 99% | 2.9 | 0.00 | 0 |

| Class | Deaths a run | Ends at level |
|---|---|---|
| wanderer | 0.00 | 14.0 |
| warrior | 0.00 | 14.0 |
| mage | 0.00 | 15.0 |
| rogue | 0.00 | 14.0 |
| assassin | 0.00 | 14.0 |
| cleric | 0.00 | 14.3 |
| paladin | 0.00 | 14.0 |
| hunter | 0.00 | 15.0 |
| gladiator | 0.00 | 14.2 |

**Every class meets every target, with no deaths at all.** The Broodmother
is done as she is. Greymane's rows are unchanged in deaths (all 0 now);
the classes that were short of potions drink a few more.

## B3: the robot, 2026-12-02

Three windows, each the robot's Warrior flow then its Gladiator flow
(`warrior,gladiator`), on `main` at `2fc739fa`. The robot's own fight
numbers are printed only on a failed check, so the run used an uncommitted
copy of `tools/playtest.gd` with one note line after each hunt (deleted
after; no check or fight changed).

| Run | Warrior, five wolves | Warrior, four bandits | Gladiator, three wolves |
|---|---|---|---|
| 1 | level 2, lowest 76%, 0 potions | level 6, **1 death**, 11 potions, lowest 4% | lowest 80%, 0 potions |
| 2 | level 2, lowest 63%, 0 potions | level 6, 0 deaths, 8 potions, lowest 41% | lowest 53%, 0 potions |
| 3 | level 2, lowest 81%, 0 potions | level 6, **1 death**, 9 potions, lowest 1% | lowest 41%, 1 potion |

All three runs passed their checks but one: in run 3 the Gladiator's "its
blows paralysed a creature" failed (three wolves, 5% a blow: a chance the
check does not allow for; Speed's file, reported).

B3's rule: the Warrior finishes the wolves above half health (yes, three
of three) **and the bandits without dying in at least two of three (no:
one of three).** The tool says the bandits cost the Warrior 0.2 potions
and no deaths; the robot drinks 8 to 11 and dies in two runs of three. "If
the tool says fine and the robot says no, the tool is wrong: fix the
tool (B0), not the numbers."

What the tool leaves out that the robot meets in Greywood: **several
bandits at once** (12 bandits and 6 archers in the area, aggro 7) and
**no rest between kills** (the robot fights on with what health it has;
the tool rests to full before each fight). The robot reaches the bandits
at the same level (6) as the tool. Proposed fix to the tool, for the
owner's or coordinator's yes before it is made: within a kill quest, no
rest between kills (health and mana as the fight left them, plus the
regeneration of the walk to the next, about 10 s), and for creatures that
come in groups (bandits), a second one joins when the first is at half
health. Then B2 is measured again for the rows that move.

## B3: the tool fixed, 2026-12-02

Agreed by the coordinator (2026-12-02): within a kill quest the tool no
longer rests between kills. It starts the quest full, and after a death it
wakes full; between kills it only walks, 200 ticks (10 s) of the world's
own regeneration, poison included (`WALK_TICKS`). Creatures in `GROUPS`
(the bandit) bring a second when the first is at half health, and the bot
fights the first still standing. Hunting between quests still rests before
each fight. 40 runs, `main` at `f7f72b17`, with SPEED S7's uncommitted
work in `sim/world.gd` and `sim/events.gd` present in the folder:

| Class | Quest | Hunted | Hunt deaths | Level in | Skill / cap | Hit % | Hit by % | Swings | Taken | Potions | Deaths | Worst |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wanderer | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 2.9 | 1% | 0.0 | 0.00 | 0 |
| wanderer | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 6.4 | 7% | 0.0 | 0.00 | 0 |
| wanderer | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 42.6 | 175% | 4.8 | 0.00 | 0 |
| wanderer | bandits | 0.0 | 0.00 | 6.0 | 8/12 | 44 | 54 | 13.9 | 60% | 8.2 | 0.10 | 1 |
| wanderer | brood | 85.7 | 0.00 | 13.0 | 24/26 | 47 | 50 | 44.3 | 140% | 5.5 | 0.00 | 0 |
| warrior | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 5.6 | 1% | 0.0 | 0.00 | 0 |
| warrior | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.2 | 7% | 0.0 | 0.00 | 0 |
| warrior | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 49 | 40.4 | 80% | 1.4 | 0.00 | 0 |
| warrior | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 53 | 15.0 | 37% | 5.7 | 0.00 | 0 |
| warrior | brood | 85.8 | 0.00 | 13.0 | 24/26 | 48 | 49 | 43.0 | 91% | 3.2 | 0.00 | 0 |
| mage | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 2.7 | 1% | 0.0 | 0.00 | 0 |
| mage | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 46 | 54 | 4.0 | 7% | 0.0 | 0.00 | 0 |
| mage | pack | 0.0 | 0.00 | 5.0 | 4/10 | 46 | 53 | 23.1 | 131% | 2.2 | 0.00 | 0 |
| mage | bandits | 0.0 | 0.00 | 6.0 | 5/12 | 42 | 58 | 7.0 | 30% | 2.8 | 0.15 | 1 |
| mage | brood | 82.2 | 0.00 | 13.0 | 24/26 | 44 | 56 | 25.4 | 110% | 2.4 | 0.00 | 0 |
| rogue | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.8 | 6% | 0.0 | 0.00 | 0 |
| rogue | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 9.8 | 27% | 0.8 | 0.00 | 0 |
| rogue | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 48 | 54.1 | 272% | 7.3 | 0.00 | 0 |
| rogue | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 52 | 17.6 | 99% | 9.9 | 0.65 | 4 |
| rogue | brood | 86.0 | 0.00 | 13.0 | 24/26 | 48 | 46 | 55.3 | 264% | 11.9 | 0.00 | 0 |
| assassin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 52 | 51 | 5.0 | 4% | 0.0 | 0.00 | 0 |
| assassin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 50 | 53 | 7.7 | 23% | 0.4 | 0.00 | 0 |
| assassin | pack | 0.0 | 0.00 | 5.0 | 7/10 | 52 | 49 | 38.1 | 221% | 5.4 | ≥ 0.25 | 10 (gave up 1 of 40) |
| assassin | bandits | 0.2 | 0.00 | 6.0 | 10/12 | 48 | 52 | 12.7 | 80% | 9.3 | 0.30 | 6 |
| assassin | brood | 86.0 | 0.00 | 13.0 | 24/26 | 52 | 47 | 37.0 | 202% | 7.6 | 0.00 | 0 |
| cleric | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 2.6 | 0% | 0.0 | 0.00 | 0 |
| cleric | wolves | 0.0 | 0.00 | 3.0 | 0/6 | 46 | 54 | 5.8 | 5% | 0.0 | 0.00 | 0 |
| cleric | pack | 0.0 | 0.00 | 5.0 | 2/10 | 47 | 53 | 43.0 | 146% | 3.2 | 0.00 | 0 |
| cleric | bandits | 0.0 | 0.00 | 6.0 | 6/12 | 43 | 55 | 12.9 | 48% | 9.3 | 0.42 | 1 |
| cleric | brood | 85.0 | 0.00 | 13.0 | 24/26 | 46 | 52 | 36.0 | 91% | 2.2 | 0.00 | 0 |
| paladin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 6.0 | 2% | 0.0 | 0.00 | 0 |
| paladin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 10.1 | 16% | 0.1 | 0.00 | 0 |
| paladin | pack | 0.0 | 0.00 | 5.0 | 8/10 | 49 | 50 | 46.6 | 152% | 4.3 | 0.00 | 0 |
| paladin | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 18.2 | 77% | 11.0 | 0.10 | 1 |
| paladin | brood | 86.1 | 0.00 | 13.0 | 24/26 | 47 | 51 | 54.0 | 177% | 8.8 | 0.00 | 0 |
| hunter | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.3 | 0% | 0.0 | 0.00 | 0 |
| hunter | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 54 | 7.0 | 0% | 0.0 | 0.00 | 0 |
| hunter | pack | 0.0 | 0.00 | 5.0 | 7/10 | 48 | 54 | 36.4 | 0% | 0.0 | 0.00 | 0 |
| hunter | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 59 | 11.8 | 8% | 0.3 | 0.00 | 0 |
| hunter | brood | 80.0 | 0.00 | 13.0 | 24/26 | 48 | 63 | 41.0 | 4% | 0.0 | 0.00 | 0 |
| gladiator | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.7 | 1% | 0.0 | 0.00 | 0 |
| gladiator | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 7.9 | 10% | 0.0 | 0.00 | 0 |
| gladiator | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 51 | 33.9 | 95% | 1.7 | 0.00 | 0 |
| gladiator | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 54 | 12.4 | 40% | 4.9 | 0.05 | 1 |
| gladiator | brood | 85.2 | 0.00 | 13.0 | 24/26 | 48 | 50 | 36.0 | 104% | 3.2 | 0.00 | 0 |

| Class | Deaths a run | Ends at level |
|---|---|---|
| wanderer | 0.10 | 14.0 |
| warrior | 0.00 | 14.0 |
| mage | 0.15 | 15.0 |
| rogue | 0.65 | 14.0 |
| assassin | 0.55 | 14.0 |
| cleric | 0.42 | 14.5 |
| paladin | 0.10 | 14.0 |
| hunter | 0.00 | 15.0 |
| gladiator | 0.05 | 14.2 |

What moved: the bandits. The Warrior now drinks 5.7 potions there (was
0.2) and still never dies. The Rogue (0.65, worst 4), the Cleric (0.42)
and the Assassin (0.30, worst 6) now miss "ordinary creatures above the
character's level: under 0.3 deaths, worst run 1". The Mage, Wanderer,
Paladin and Gladiator die rarely (0.05 to 0.15) but have a worst run of 1,
so they pass. One Assassin run of 40 also reached the wall at Greymane.
The Broodmother rows stay at 0 deaths.

**The robot still disagrees for the Warrior:** 0 deaths in the tool, 2 runs
of 3 with a death in the robot (8 to 11 potions; the tool's Warrior drinks
5.7). What the robot meets that the tool still does not: Greywood's
archers (shooting from range while it fights), more than two bandits at
once, and the walk east past spiders and archers. No creature number was
changed; the coordinator asked for a report first.

## B3: Greywood as the robot meets it, and the bandits (2026-12-02)

Agreed by the coordinator: the journey now meets Greywood as the robot does
(`52f2c340`). Up to three bandits fight at once, each joining when the
last is at half health; a bandit archer joins one fight in two, shooting
from 5 tiles; and every time the character sets out (first, and after
waking from a death) it meets a spider on the way. A melee character walks
up to a creature that shoots. The bandits' row, 40 runs, `main` at
`f95f63a0` (deaths a run, worst run in brackets, potions):

| Class | Bandits | Potions |
|---|---|---|
| Warrior | 0.95 (4) | 16.0 |
| Gladiator | 0.45 (2) | 10.3 |
| Mage | 0.25 (2) | 4.4 |
| Hunter | 1.10 (4) | 11.3 |
| Cleric | 1.48 (3) | 12.9 |
| Wanderer | 1.52 (4) | 12.7 |
| Paladin | 2.08 (4) | 17.3 |
| Rogue | 2.55 (6) | 12.9 |
| Assassin | 3.25 (8) | 15.0 |

**The tool and the robot now agree** for the Warrior: 0.95 deaths a run
with 16 potions in the tool, about 0.67 (two runs of three with a death)
with 8 to 11 in the robot. The tool is a little the harsher.

**The bandits are then far from their target** (ordinary creatures above
the character's level: under 0.3 deaths, worst run 1, 3 or 4 potions).
Trials through `JOURNEY_SET`, 40 runs, through the bandit quest only,
`main` at `d4366d6a` (CLASSES C0 landed during the last three):

| Change | Warrior | Gladiator | Mage | Hunter | Cleric | Wanderer | Paladin | Rogue | Assassin |
|---|---|---|---|---|---|---|---|---|---|
| bandit Attack 23 → 18 | 0.93 (2) | 0.35 | 0.23 | 1.25 | 1.27 | 1.27 | 2.17 | 2.62 | 3.17 (10) |
| bandit top hit 15 → 13 | 0.82 | 0.38 | 0.28 | 1.15 | 1.38 | 1.30 | 2.02 | 2.67 | 3.12 (10) |
| bandit health 104 → 94 | 0.75 | 0.12 | 0.17 | 0.88 | 0.88 | 1.18 | 2.02 | 2.00 | 1.55 (7) |
| archer harmless | 0.68 | 0.23 | 0.12 | 0.72 | 1.18 | 1.38 | 0.88 | 1.48 | 3.17 (8) |
| spider harmless | 0.85 | 0.33 | 0.10 | 1.48 | 0.42 | 1.12 | 0.62 | 0.85 | 1.82 (7) |
| both harmless | 0.40 | 0.25 | 0 | 0.70 | 0.38 | 1.07 | 0.15 | 0.62 | 1.60 (7) |
| bandit health 84 | 0.40 (2) | 0.05 | 0.07 | 0.80 | 0.45 | 0.72 | 0.20 | 0.53 | 1.07 (10) |
| health 84, top hit 13 | 0.30 (2) | 0.05 | 0.07 | 0.68 | 0.35 | 0.57 | 0.35 (5) | 0.47 | 0.97 (5) |
| health 84, top hit 13, Attack 18 | 0.28 (2) | 0.05 | 0 | 0.78 | 0.33 | 0.57 | 0.20 | 0.65 | 0.68 (3) |

(The first three rows ran before the Paladin's damage cut, `bed0c34c`.) Even health 84 (two tenths), top hit 13 and Attack 18
together leave the Hunter, Wanderer, Rogue and Assassin above 0.5, with
about 10 potions each. No bandit number has been committed.

**Question for the owner:** three bandits at once, with an archer, is what
the robot meets in Greywood. Meeting "ordinary creatures above your level:
under 0.3 deaths" against that crowd would take a third or more off a
level-8 creature that fills Greywood. Three ways:

1. **Cut the bandit** that far (health 84 or less, hits 7-13, Attack 18
   or less), knowing every Greywood fight gets easier.
2. **Judge Greywood's crowd by the boss target** (under 0.7 deaths, worst
   run 2, most of the bag), since it is a fight against several at once.
   With health 84 and top hit 13, the Assassin (0.97, worst 5), the
   Paladin (worst run 5) and the Hunter (worst run 3) would still miss.
3. **Fewer at once in the game:** lower the bandit's `aggro` (7 tiles) so
   fewer join, and let the tool meet two, not three. That changes the
   world, not only the fight; the robot would show it.

## B3: bandits join less (2026-12-02)

The owner's answer to the Greywood question: **"Bandits join less"**:
lower the bandit's `aggro`, leave its fighting numbers alone.

The tool's crowd now comes from the map (`2e3f1be6`): each bandit fight
starts at one of Greywood's bandit spawn points, drawn at random, and the
bandits and archers within the bandit's aggro of it join. At aggro 7 a
spawn point has 0.67 other bandits in range on average (at most 2) and an
archer one time in three; at 6, 0.50; at 5, 0.33. This is gentler than
what the robot meets (bandits wander, and the walk east pulls more): at
aggro 7 the tool's Warrior dies 0.12 a run, the robot's in two runs of
three. So the robot judged the number:

| Bandit aggro | Robot's Warrior on the bandits, three runs |
|---|---|
| 7 (was) | 1 death, 11 potions / 0 deaths, 8 / 1 death, 9 |
| **6** | 0 deaths, 7 potions / 0 deaths, 4 / 0 deaths, 9 |
| 5 | 1 death, 11 potions / 0 deaths, 11 / 0 deaths, 8 |

At 6 the Warrior clears the bandits without dying in three runs of three:
B3's rule is met. **Committed: `7cb9fb69`, bandit aggro 7 → 6.** (At 5
the robot did no better: three runs are noisy.)

The whole line now, 40 runs, `main` at `7cb9fb69` (SPEED's uncommitted
work in `sim/world.gd`, `sim/ai/group.gd`, `sim/outline.gd` present):

| Class | Quest | Hunted | Hunt deaths | Level in | Skill / cap | Hit % | Hit by % | Swings | Taken | Potions | Deaths | Worst |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wanderer | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 2.9 | 1% | 0.0 | 0.00 | 0 |
| wanderer | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 6.4 | 7% | 0.0 | 0.00 | 0 |
| wanderer | pack | 0.0 | 0.00 | 5.0 | 3/10 | 47 | 52 | 42.6 | 175% | 4.8 | 0.00 | 0 |
| wanderer | bandits | 0.0 | 0.00 | 6.0 | 8/12 | 44 | 54 | 13.3 | 52% | 9.8 | 0.42 | 1 |
| wanderer | brood | 82.9 | 0.00 | 13.0 | 24/26 | 47 | 50 | 43.8 | 135% | 5.0 | 0.00 | 0 |
| warrior | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 5.6 | 1% | 0.0 | 0.00 | 0 |
| warrior | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 8.2 | 7% | 0.0 | 0.00 | 0 |
| warrior | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 49 | 40.4 | 80% | 1.4 | 0.00 | 0 |
| warrior | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 46 | 53 | 15.7 | 41% | 8.0 | 0.10 | 2 |
| warrior | brood | 83.2 | 0.00 | 13.0 | 24/26 | 48 | 49 | 42.3 | 90% | 3.4 | 0.00 | 0 |
| mage | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 2.7 | 1% | 0.0 | 0.00 | 0 |
| mage | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 46 | 54 | 6.0 | 9% | 0.0 | 0.00 | 0 |
| mage | pack | 0.0 | 0.00 | 5.0 | 5/10 | 46 | 53 | 33.0 | 154% | 2.8 | 0.00 | 0 |
| mage | bandits | 0.0 | 0.00 | 6.0 | 7/12 | 42 | 57 | 10.4 | 48% | 4.8 | 0.07 | 1 |
| mage | brood | 80.8 | 0.00 | 13.0 | 24/26 | 44 | 56 | 38.6 | 173% | 5.0 | 0.00 | 0 |
| rogue | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.3 | 2% | 0.0 | 0.00 | 0 |
| rogue | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 6.4 | 10% | 0.0 | 0.00 | 0 |
| rogue | pack | 0.0 | 0.00 | 5.0 | 4/10 | 48 | 51 | 42.0 | 188% | 4.8 | 0.00 | 0 |
| rogue | bandits | 0.0 | 0.00 | 6.0 | 9/12 | 45 | 52 | 13.6 | 62% | 9.8 | 0.33 | 2 |
| rogue | brood | 83.1 | 0.00 | 13.0 | 24/26 | 48 | 46 | 43.4 | 157% | 5.8 | 0.00 | 0 |
| assassin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 52 | 51 | 5.0 | 4% | 0.0 | 0.00 | 0 |
| assassin | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 50 | 53 | 7.7 | 23% | 0.4 | 0.00 | 0 |
| assassin | pack | 0.0 | 0.00 | 5.0 | 7/10 | 52 | 49 | 38.1 | 221% | 5.4 | ≥ 0.25 | 10 (gave up 1 of 40) |
| assassin | bandits | 0.2 | 0.00 | 6.0 | 10/12 | 49 | 52 | 13.3 | 77% | 11.3 | 0.42 | 3 |
| assassin | brood | 84.4 | 0.00 | 13.0 | 24/26 | 52 | 47 | 36.6 | 195% | 7.3 | 0.00 | 0 |
| cleric | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 2.6 | 0% | 0.0 | 0.00 | 0 |
| cleric | wolves | 0.0 | 0.00 | 3.0 | 0/6 | 46 | 54 | 5.8 | 5% | 0.0 | 0.00 | 0 |
| cleric | pack | 0.0 | 0.00 | 5.0 | 2/10 | 47 | 53 | 43.0 | 146% | 3.2 | 0.00 | 0 |
| cleric | bandits | 0.0 | 0.00 | 6.0 | 6/12 | 43 | 55 | 13.1 | 44% | 9.8 | 0.53 | 3 |
| cleric | brood | 82.2 | 0.00 | 13.0 | 24/26 | 46 | 52 | 37.4 | 92% | 2.2 | 0.00 | 0 |
| paladin | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 3.2 | 1% | 0.0 | 0.00 | 0 |
| paladin | wolves | 0.0 | 0.00 | 3.0 | 1/6 | 46 | 54 | 6.7 | 7% | 0.0 | 0.00 | 0 |
| paladin | pack | 0.0 | 0.00 | 5.0 | 5/10 | 48 | 52 | 41.6 | 123% | 3.1 | 0.00 | 0 |
| paladin | bandits | 0.0 | 0.00 | 6.0 | 9/12 | 45 | 54 | 14.9 | 50% | 8.8 | 0.12 | 1 |
| paladin | brood | 83.1 | 0.00 | 13.0 | 24/26 | 47 | 51 | 44.2 | 112% | 4.2 | 0.00 | 0 |
| hunter | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.3 | 0% | 0.0 | 0.00 | 0 |
| hunter | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 54 | 7.0 | 0% | 0.0 | 0.00 | 0 |
| hunter | pack | 0.0 | 0.00 | 5.0 | 7/10 | 48 | 54 | 36.4 | 0% | 0.0 | 0.00 | 0 |
| hunter | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 46 | 58 | 11.8 | 18% | 3.8 | 0.12 | 2 |
| hunter | brood | 78.2 | 0.00 | 13.0 | 24/26 | 48 | 62 | 40.9 | 5% | 0.0 | 0.00 | 0 |
| gladiator | shore | 0.0 | 0.00 | 1.0 | 0/2 | 49 | 51 | 4.7 | 1% | 0.0 | 0.00 | 0 |
| gladiator | wolves | 0.0 | 0.00 | 3.0 | 2/6 | 47 | 53 | 7.9 | 10% | 0.0 | 0.00 | 0 |
| gladiator | pack | 0.0 | 0.00 | 5.0 | 7/10 | 49 | 51 | 33.9 | 95% | 1.7 | 0.00 | 0 |
| gladiator | bandits | 0.0 | 0.00 | 6.0 | 10/12 | 45 | 53 | 11.8 | 36% | 5.2 | 0.05 | 1 |
| gladiator | brood | 83.0 | 0.00 | 13.0 | 24/26 | 48 | 50 | 36.1 | 100% | 3.0 | 0.00 | 0 |

| Class | Deaths a run | Ends at level |
|---|---|---|
| wanderer | 0.42 | 14.3 |
| warrior | 0.10 | 14.2 |
| mage | 0.07 | 14.2 |
| rogue | 0.33 | 14.3 |
| assassin | 0.68 | 14.2 |
| cleric | 0.53 | 14.5 |
| paladin | 0.12 | 14.2 |
| hunter | 0.12 | 15.0 |
| gladiator | 0.05 | 14.3 |

**Left on the bandits:** in the tool the Wanderer (0.42), Rogue (0.33),
Assassin (0.42, worst run 3) and Cleric (0.53, worst 3) are still above
"under 0.3 deaths, worst run 1"; the other five classes meet it. The tool
gives aggro 5 as Wanderer 0.30, Rogue 0.28, Assassin 0.40, Cleric 0.30.
One Assassin run of 40 still reaches the wall at Greymane.

**The owner's answer (2026-12-03): do not lower the aggro further.** The
bandits stay at aggro 6; the Wanderer, Rogue, Assassin and Cleric keep
their small excess on the bandits in the tool. **B3 is closed.**

## B5: Frenzy, measured (2026-12-02)

`balance.gd` at level 12 (an uncommitted copy that can switch Frenzy off
and prints totals; deleted after), Warrior and Gladiator, against the
creatures both versions beat at least 90% of the time. Health lost a duel,
Frenzy on against off (negative is better):

| Frenzy | Warrior | Gladiator | Gladiator's wins (sum of win %) |
|---|---|---|---|
| as now: 8% health, 30 stamina, a quarter faster | +8.9% | +3.0% | 5,146 → 5,012 |
| health 6% | +3.1% | -2.5% | → 5,021 |
| health 4% | -2.0% | -6.4% | → 5,038 |
| health 4%, stamina 25 | -2.1% | -7.5% | → 5,083 |
| health 4%, stamina 25, a third faster | **-5.5%** | **-14.1%** | → 5,097 |

The agreed order (health cost, then stamina, then speed) is used up. The
Gladiator reaches the target (10 to 15% less health lost), with wins a
hair under (5,097 against 5,146); the Warrior saves 5.5%. Nothing is
committed for B5. **Question for the owner:** go a little faster still
(blows at 0.6 of their time), drop the health cost to 0, or accept the
Warrior's 5.5%?

**Why the Gladiator gains more (the owner asked, 2026-12-03).** The
numbers are health lost in a fight the character wins, as a share of its
full health, with Frenzy pressed against without it, Frenzy's own health
cost included; averaged over the creatures each class beats 90% of the
time or more either way, at level 12. With the agreed numbers (4% health,
25 stamina, blows a third faster): the Warrior loses 36.1% instead of
38.2% (5.5% less), the Gladiator 40.2% instead of 46.8% (14.1% less).

- **More extra blows.** For 10 seconds every blow comes a third sooner.
  The Warrior swings every 0.80 s, about 12 blows in 10 s, so Frenzy adds
  about 6; the Gladiator swings every 0.60 s, about 17, so it adds about 8.
- **Its blows stop the creature.** At level 12 each Gladiator blow has a
  12% chance to paralyse; the Warrior's none. More blows, more often the
  creature cannot hit back.
- **It is frailer.** 215 health and armour 4-8 against the Warrior's 316
  and 7-13: the Gladiator loses more each second, so every second Frenzy
  takes off a fight saves a larger share of its health.
- **The cost weighs more on the Warrior's gain.** Frenzy costs 4% of full
  health for both. The Warrior's fights already cost only 38%: before the
  cost it saves about 6 points and keeps 2; the Gladiator saves about 11
  and keeps 7 (the bot presses Frenzy about once a fight).

The three ways, restated (estimates to measure before committing):

1. **Faster still** (blows 0.6 of their time, 40% faster): more for both,
   the Gladiator more again; it may pass 15% for the Gladiator.
2. **No health cost:** gives back the 4 points to both: about 16% for the
   Warrior, about 22% for the Gladiator (over the 15% top).
3. **Accept** the Warrior's 5.5% and the Gladiator's 14.1%.

**The owner's answer (2026-12-03): commit the tried Frenzy, and accept the
Warrior's 5.5%.** Committed one number at a time: health cost 8% → 4%
(`b96784fb`), stamina 30 → 25 (`cecd3184`), blows a third faster, haste
0.75 → 0.67 (`54b84640`). The two tests that pinned three quarters now read
the haste from the data (`bc97ca08`). `tools/test_all.sh` passes. **B5 is
closed.**

## Spells in the tools (after SPELLS S0 to S3, 2026-12-02)

Asked by the coordinator: `tools/balance.gd` and `tools/journey.gd` now buy
the scrolls a character could afford and cast what they know.

- **Buying:** the scrolls of fighting spells (bolts, area, heals, holds,
  wards) that the class may learn and whose gate it meets, cheapest first,
  while the gold lasts; cures, Revive, Veil and the Gate are not bought.
  `balance.gd`'s tiers carry the gold a character of that level has spare
  in the journey after its potions: 30 at level 1, 110 at level 6, 800 at
  level 12. The journey buys with what is left after its 20 potions.
  `BALANCE_SCROLLS=0` / `JOURNEY_SCROLLS=0` buy none.
- **Casting** (`spell_to_cast`, `heal_to_cast` in `balance.gd`, used by
  both): a ward at the start of a fight if it is not on; a hold on a foe
  that moved away since the last tick and is not held; else the strongest
  bolt or area spell in range; the strongest heal when health is low and
  no potion is left. Warrior techniques (S4) are not in `main` yet.
- `BALANCE_TIER=3` runs one tier alone (B6 asked for it).
- Both tools fight in a one-zone world with the character in it, so SPEED
  S7's outline (far zones on simpler rules) never applies to them.

What a character learns at the tiers (Magic grows 2 a level, so Magic 24
at level 12): Mend at level 6, Mend and Firebolt at level 12, for the
Wanderer, Mage, Rogue, Cleric and Paladin. The Warrior, Gladiator, Hunter
and Assassin have no mana and learn none. **No S1 to S3 spell is reached
at these tiers:** Frost Shard needs Magic 30 (level 15), Arc Bolt 40
(level 20), Snare and Bind 60 (level 30), and most cost 600 gold or more.

Measured, `main` at `86d16b5c` to `6fbf4c71`:

| Level 12, `balance.gd`, scrolls off → on | Average wins | Health lost (creatures won 90%+ both ways) |
|---|---|---|
| Mage | 59.0% → 66.1% | 100% → 66% |
| Cleric | 60.6% → 61.2% | 53% → 46% |
| Wanderer | 63.0% → 63.4% | 50% → 48% |
| Rogue | 61.9% → 62.8% | 56% → 54% |
| Paladin | 65.4% → 65.6% | 38% → 37% |

The journey with and without scrolls: identical through the bandits (the
potions take the gold first); at the Broodmother the Mage drinks 2.9
potions instead of 5.0 and the Cleric 1.6 instead of 2.2; deaths are
unchanged. PLAN 5.10's melee targets do not move (the Warrior and Gladiator
learn nothing, the Paladin's damage is its own).

**To measure S1 to S3 at all, `balance.gd` needs B6's tiers** (levels 20,
30, 40, 50), with each tier's gear and a gold budget for the mainland,
which the journey cannot give (it ends on the Isle). Proposed for the
coordinator's yes: build B6's tiers now, with the gold rule "every scroll
the class may learn and whose gate it meets" (no gold limit) at 20 and
above, as the upper bound of what a player there could have.

## B6: the bands above the Isle, stopped for the owner (2026-12-02)

Started on the coordinator's yes. `tools/balance.gd` now has:

- **Tiers 20, 30, 40 and 50** with `auto_gear`: for each slot the
  highest-level shop or forge item of a family the class may use (bows only
  for the Hunter, staffs only for the Mage, knuckles only for the Gladiator),
  the dearer on a tie (`BALANCE_PLAIN_GEAR=1`: the cheaper); every scroll the
  class may learn and whose gate it meets; skills trained to the level's
  cap; 8 red potions. A character above level 15 is no longer a newcomer
  (the Isle's cap would stop it levelling).
- **The band rule, `BALANCE_BANDS=1`**, region by region (the areas of
  `WorldSpec` and their dungeon floors): every creature from level 15 up
  that is not a boss, its role read from its health against the curve
  (18.5 L^0.84): standard 0.8 to 1.6 of it, brute 1.8 to 4. A class must
  win at least 80% against a standard at the standard's level, and at most
  50% against a brute from five levels below it. 40 duels a cell; each cell
  is wins % / health lost %. About 70 s for all classes.
- For sizing only, never data: `BALANCE_CREATURE_SCALE=k` multiplies the
  creature's health and hits; `BALANCE_NO_JEWELS=1` leaves rings and amulets
  off.

**Result on `main` at `99e9423c`: every class wins 100% of its fights
against every standard and every brute of the mainland.** 81 cells break
the rule, all of them brutes (9 brutes, 9 classes); no standard breaks it.
Health lost: about 10% against a standard of the character's own level,
16 to 42% for the Warrior against a brute five levels up. Excerpt (Warrior,
Mage, Assassin; wins / health lost):

| Creature | Level | Role | Warrior | Mage | Assassin |
|---|---|---|---|---|---|
| grey wolf | 15 | standard | 100/11 | 100/7 | 100/22 |
| lynx | 20 | standard | 100/12 | 100/11 | 100/17 |
| brown bear | 22 | brute | 100/28 | 100/37 | 100/83 |
| bull toad | 22 | brute | 100/25 | 100/34 | 100/74 |
| snow troll | 30 | brute | 100/17 | 100/25 | 100/50 |
| dune rhino | 36 | brute | 100/16 | 100/31 | 100/33 |
| ash giant | 44 | brute | 100/22 | 100/63 | 100/33 |
| elder drake | 48 | brute | 100/42 | 100/103 | 100/63 |
| drowned one | 50 | standard | 100/8 | 100/0 | 100/5 |

What it is not: the rings and amulets (identical without them), the gear
line (the plain line gives nearly the same), the scrolls (only the Mage
leans on them; without them it still wins every fight, losing more health).
What it is: a character with its skills at the level's cap and the shop gear
of its level is far above the mainland's creatures. On the Isle the
journey's characters never buy gear (they fight in their starting kit),
which is why the Isle's numbers had to come *down*.

How far the creatures would have to move (health and hits multiplied,
this run only):

| Scale | Warrior against brutes five levels up | Mage | Assassin | Cells breaking |
|---|---|---|---|---|
| 1 (as now) | wins 100% | 100% | 100% | 81 |
| 1.5 | wins 100%, loses 19-63% health | 100% | 80-100% | 27 of 27 (3 classes) |
| 2 | wins 95-100%, loses 37-111% health | 0-100% | 10-100% | 21 of 27 |

The rule "loses to a brute five levels up" would take roughly tripling the
mainland's creatures, every region. **That is not "a creature at a time"
inside B2c's limits, so nothing was changed.** Questions for the owner:

1. **Is the character the rule should measure right?** Skills at the
   level's cap and the best shop gear of the level is what a careful player
   can have. A looser reading (skills a third below cap, gear ten levels
   behind) would close part of the gap without touching creatures.
2. **Or should the mainland's creatures rise** (health and hits, and the
   experience with them), all regions together, by a factor to be measured
   (around 2 to 3)?
3. **Or is the rule too strict?** "Loses to a brute five levels up" may be
   meant for a lone brute without potions; with 8 potions every class
   survives.

**The owner's answer (2026-12-03): "Drop that rule."** A prepared
character may beat a brute five levels up; only "every class beats the
band's standard creature" stays. `balance.gd`'s band check now tests
standards alone. Result on `main` at `c6a55f23`: all 44 standards from
level 15 up, nine classes, 40 duels a cell: **every class wins 100%**, the
most health lost 35% (the ghoul). No cell breaks the rule, so no creature
changes. **B6 is done** for the creatures in `main`; the Maps line's five
draft creatures get the same check when they land.

## Spells at the higher tiers (SPELLS S1 to S5, 2026-12-03)

Asked by the coordinator. The bot now also uses SPELLS S4's warrior
techniques and S5's class signatures: Second Wind as a heal, Pin as a hold,
War Cry and Hallowed Ground and Oathguard as wards, Eclipse Fist and
Piercing Shot readying the next blow, spells paid in a share of mana. A
spell is cast only when it is ready (its own cooldown or the shared one),
paid for, and, if it costs health, only above 40% health plus its cost and
against a foe no more than five levels below (`castable`, `spell_to_cast`,
`heal_to_cast` in `balance.gd`, shared by `journey.gd`).
`BALANCE_TECHNIQUES=0` turns the techniques off (Break Free and Frenzy keep
their own rule); `BALANCE_FIGHTS` sets duels a cell.

What each class knows at the tiers (every scroll it may learn and whose
gate it meets): at 20 Frost Shard and Arc Bolt join Mend, Greater Mend and
Firebolt; at 30 Snare, Bind and Envenom or Ember Lash; at 40 Thunderclap,
Hailfall and Blind; at 50 Sunwrath, Glacial Maw and Second Skin. The
Warrior, Gladiator and Hunter have their techniques; the Assassin nothing.

All creatures, 30 duels a cell, nothing new (no scrolls, no techniques)
against everything, `main` at `76fea12a` to `df4114e3` (the Maps line's
nine creatures landed during the run). Average wins over all creatures,
then health lost against the creatures won 90% or more both ways:

| Level | Class | Wins: nothing new → all | Health lost |
|---|---|---|---|
| 20 | Mage | 75.8% → 88.5% | 66.8% → 23.4% |
| 20 | Cleric | 83.5% → 86.9% | 42.5% → 20.6% |
| 20 | Wanderer | 82.1% → 84.9% | 37.9% → 23.9% |
| 20 | Rogue | 85.3% → 86.7% | 35.9% → 28.2% |
| 20 | Paladin | 84.1% → 84.4% | 30.4% → 25.5% |
| 20 | Warrior, Gladiator, Hunter | no change (±1) | no change |
| 20 | Assassin | 71.4% → 71.4% | 43.5% → 43.5% |
| 30 | Mage | 88.2% → 95.6% | 40.5% → 15.9% |
| 30 | Cleric | 93.7% → 95.1% | 20.7% → 9.9% |
| 30 | Warrior | 94.7% → 95.0% | 13.3% → 13.3% |
| 40 | Mage | 94.0% → 100% | 23.7% → 7.6% |
| 40 | Warrior | 99.6% → 99.9% | 9.7% → **12.8%** |
| 40 | Gladiator | 99.5% → 99.1% | 9.7% → **13.1%** |
| 40 | Hunter | 96.0% → 96.0% | 10.8% → **14.0%** |
| 50 | Mage | 98.0% → 100% | 12.1% → 0.6% |
| 50 | Warrior | 100% → 100% | 6.3% → **7.6%** |
| 50 | Gladiator | 100% → 100% | 6.9% → **8.3%** |
| 50 | Hunter | 100% → 100% | 9.1% → **10.6%** |

What it says:

1. **The spells help the classes with mana most, the Mage above all**: a
   third of the health it lost at level 20, almost none at 50.
2. **The late techniques cost more than they give.** War Cry, Eclipse Fist
   and Piercing Shot (level 32, 10% health each) make the Warrior, Gladiator
   and Hunter lose 1 to 3 points more health at 40 and 50, with no wins
   gained: the same shape Frenzy had before B5.
3. **From level 40 the Mage and Cleric lose less health than the Warrior**
   (7.6% and 4.3% against 12.8% at 40).
4. **PLAN 5.10's targets do not move**: `compare_classes.gd` measures single
   blows and casts nothing (Warrior, Paladin, Gladiator).

## Proposals for PLAN section 6's open balance problems (2026-12-03)

For the owner's yes, each step as the steps above: measure, one number at
a time, the full suite before each commit.

**P1. The late techniques pay for themselves** (point 2 above). Target as
Frenzy's: the same fight won with 10 to 15% less health lost when the
technique is used, never fewer wins. Order: War Cry, Eclipse Fist and
Piercing Shot's health cost 10% → 6 → 4, then their stamina, then their
strength. Tool: `balance.gd` at level 40 with `BALANCE_TECHNIQUES` 0 and 1.

**P2. Casters and the Warrior late** (point 3 above). Owner's question:
may the Mage and Cleric come out of a fight with less damage than the
Warrior from level 40 (the Warrior is "clearly the sturdier" against the
Gladiator in PLAN 5.10, not against casters)? If not: a target such as "no
class loses less health than the Warrior at the same tier", tuned on the
casters' late spells (Thunderclap, Sunwrath, Glacial Maw: their damage).

**P3. Gladiator at level 1 (PLAN problem 11).** It deals 1.46 times the
Warrior's damage (target 1.20 to 1.45). One number: its fist growth's
first step or its starting knuckles, measured with `compare_classes.gd`.
No owner answer needed: the target is PLAN 5.10's.
**Done 2026-12-03 (`ff22afb7`):** the Leather Wraps (the Gladiator's
starting weapon only) roll 0-2 instead of 1-2. Level 1: 1.26 (was 1.46);
levels 6 to 38 unchanged (1.21 to 1.44). `compare_classes.gd` now meets
every target and exits 0. Cutting their top (1-1) overshot to 1.14; the
class's own hit, fists or unarmed modifier would have pushed level 6 (1.21)
under 1.20. The test that pinned the wraps' roll reads it from the data.

**P4. The mainland's difficulty and pace (PLAN problem 5, "mid and late
creatures tuned once").** B6 showed a prepared character beats every
mainland standard, losing at most 35%. That is one creature at a time. A
mainland journey, as the Isle's: levels 15 to 50 region by region, buying
gear and scrolls with the gold it earns, crowds by each region's spawn
points, the bestiary's bonus experience counted. It prints deaths, potions
and kills per level by region. Then the owner's targets for the mainland
(deaths as on the Isle; a pace, such as kills per level).

**P5. Early skill growth (PLAN problem 5).** "A Warrior can kill five
wolves without gaining a point of Weapons." The journey now shows the
Warrior at Weapons 2 of 6 on the wolves and 7 of 10 at Greymane: it rises.
Proposed: print the points gained per quest and per hunt in the journey,
then the owner says whether early growth is right. `PRACTICE_*` change
every class, so only on the owner's word.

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

**Proposal for the owner (2026-12-02), not yet answered.** Where the
Paladin stands today (`compare_classes.gd` on `main` at `df189bf7`, its
own numbers per level, the heal not counted):

| Level | Damage / Warrior's | Health / Warrior's | Lasts / the Warrior |
|---|---|---|---|
| 1 | 0.78 | 0.82 | 0.69 |
| 6 | 0.82 | 0.80 | 0.77 |
| 12 | 0.83 | 0.78 | 0.77 |
| 20 | 0.82 | 0.77 | 0.73 |
| 25 | 0.83 | 0.77 | 0.61 |
| 38 | 0.84 | 0.76 | 0.67 |

Proposed: the three targets of the table above, unchanged. The damage
target (0.85 to 0.95) is close: a few points. Lasting as long as the Warrior
*with* its heal (1.0 to 1.15) is far: without the heal it lasts a quarter
to a third less. The heal must make up the rest, or its health and armour
must rise. Proposed order, one number at a time: its `mods.damage`
first (damage), then `hp` and `hp_gain` (lasting), then the heal's power
only if both are spent. Before any number moves, `compare_classes.gd`
learns to count the heal (one Mend per cooldown, as `balance.gd`'s bot
casts it); the owner's yes is needed for the targets and the order.

**The owner's answer (2026-12-02):** the Paladin's damage about 0.80 of
the Warrior's ("make it 80%"); its lasting is fine as it is: no lasting
target, no change to its health or heal. One number, its `mods.damage`,
measured with `compare_classes.gd`, which gains the row "paladin / warrior:
deals 0.78 to 0.82". Today it deals 0.82 to 0.85 (`mods.damage` 0.95); the
damage roll is multiplied by it before armour, so about 0.92 should land
near 0.80. To be measured and committed after SPEED S7 is in `main`.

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

**Proposal for the owner (2026-12-02), not yet answered.** Today
(PLAN problem 12, `balance.gd` level 12): with Frenzy the Warrior wins 14
more duels out of 86 and takes a little more damage; the Gladiator loses
about 1.4 points of wins a duel; it costs 8% health and 30 stamina, lasts
10 s with blows a quarter faster, every 30 s. Proposed target: **the same
fight won with 10 to 15% less health lost when Frenzy is used**, for the
Warrior and the Gladiator at level 12, and never fewer wins. Proposed order,
one number at a time: its health cost (8% to 6, then 4), then its
stamina (30 to 25), then its speed (a quarter to a third faster) only if
the costs alone do not reach it. Its 10 s and its cooldown stay.

**The owner's answer (2026-12-02): yes**, to the target and the order
("buff this"). After B4, and after SPEED S7 is in `main`.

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

2026-12-03: B0 to B6 are done. The proposals P1 to P5 come next: P3 is
done; P1, P2 and P4 wait for the owner; P5 is not started.

## 4. Starting prompt

```text
Read docs/BALANCE.md sections 0 and 1, then build step B0 only: the tool tools/journey.gd. Other sessions are working in this folder: create only that file, change nothing under sim/, never use git stash. Show me the table it prints and the proof that it can fail, then do step B1: put the table in the plan and ask me the questions there. Do not commit or push.
```
