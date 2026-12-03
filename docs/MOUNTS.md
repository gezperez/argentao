# Mounts and ships: who rides what

Written 2026-11-30. **Plan only: nothing here is built.** This file
stands alone: section 1 is what we have, 2 what ImperiumAO does, 3 the
design, 4 the build orders, 5 the questions only the owner can answer.

Owner (2026-11-30): "check the mounts and ships logic from IAO, there
should be a couple, and orcs have huargos [wargs], nigromantes
[necromancers] have better mounts."

Read with `docs/PLAN.md` 2 (everything in the game is original: take
structure, never names or numbers) and 7.10 (mounts and boats as built),
`docs/CLASSES.md` (the necromancer and the mercenary are classes still
to be added) and `docs/ART.md` (how things are drawn).

## Where it stands (2026-12-03)

**Done:**

- Before this plan (section 1): horses, boats, Riding and Navigation.
  Rowboats and Navigation `eb2b8abc`; horses and tickets `7106b073`;
  mounts and boats as leveled items `3645be86`. This plan written in
  `d106b786`.
- None of M4 to M10 is built.
- Art samples: the Gear art line drew the mounts under their riders
  (`e2a74b98`, branch `gear-art-samples`, not in `main`): a mule, the
  three horses, a griffin and the three wargs of 3.1. Sheets:
  `docs/gear/mount_ladder_sample.png` and
  `docs/gear/mount_warg_sample.png`. Waiting for the owner's yes;
  nothing is rendered into `assets/` yet.

**Next steps**, in order:

1. The owner's yes on the mount samples (wargs included). Then Gear art
   renders the frames into `assets/gear/mount/` with an `index.json`
   (sizes, seats), and a 64 by 64 bag icon (`assets/item_<id>.png`) for
   the riding horse, war horse, destrier and the three wargs. The mule
   and griffin get one only if they become items (question 2).
2. Line A draws mounts in the game view, reading
   `assets/gear/mount/index.json`: the horse under its rider in place of
   today's look.
3. M4 Who may ride: wargs (needs nothing else; its art is in the
   samples).
4. M5 Ships that fight.
5. M6 Casters' mounts and the bosses' mounts (needs M4; `docs/ITEMS.md`
   I5 is built). Needs art for five more mounts and the three boss
   mounts.
6. M7 The Bone Steed (needs `docs/CLASSES.md` C4), M8 The mercenary at
   sea (needs C5), M9 Adventurers ride (needs M4; `docs/AI.md` A4 is
   built), M10 Adventurers sail (needs M5, M9).

**Open questions for the owner:**

1. The mount samples: yes as drawn, or changes? Do the wargs look right?
2. The samples hold a **mule** and a **griffin** that are not in this
   plan or in the game (we sell three horses). Add them as mounts, or
   keep them as art only? ITEMS proposes a ladder for every rider but
   orcs (2026-12-03):

   | Mount | Level | How | Step | Hit / def | Magic resist |
   |---|---|---|---|---|---|
   | Mule | 3 | shop, 800 gold | 85% | none | none |
   | Riding horse, war horse, destrier | 10, 25, 40 | as today | as today | as today | none |
   | Dawn Charger (Concord), Ember Nightmare (Host) | 45 | army, rank 8 | 52% | +5 / +5 | 3 |
   | Griffin | 45 | 1% from the Ashen Dragon | 48% | +7 / +7 | 6 |

   If the ladder is wanted:
   - a. Does the griffin take the Cinder Charger's place as the Ashen
     Dragon's mount (3.4, keeping three boss mounts), or come as a
     fourth boss mount from another boss?
   - b. A mount above the destrier that is not dropped: an army charger
     by rank (proposed), a crafted one, or none?
   - c. Does the griffin fly (crossing rivers and cliffs: world work of
     its own), or only have the best numbers (proposed)?
   - d. Is magic resistance what a top mount adds (as M6 plans for
     casters' mounts)?
3. A swimming mount like IAO's sea turtle: wanted later?
4. Flying: anything like IAO's paid dragon flights, or ship tickets
   are enough? (The griffin could be either a mount or a flight.)
5. The proposed names (Warg, War Warg, Dire Warg, Grey Palfrey, Moon
   Courser, Ash Warg, Pale Warg, Bone Steed, Rimefang, Glasshorn, Cinder
   Charger): keep or rename?

---

## 1. What we have (built, PLAN 7.10)

**Mounts.** Three horses, sold by stable masters in eight towns:

| Horse | Level | Price | Step takes | Blow | Armour |
|---|---|---|---|---|---|
| Riding horse | 10 | 5,000 | 70% | +1 | +1 |
| War horse | 25 | 15,000 | 62% | +2 | +3 |
| Destrier | 40 | 40,000 | 55% | +4 | +4 |

- A horse is a permanent item in the bag: never dropped on death.
- J mounts the best horse your level allows (`World.try_ride`), or
  dismounts. Not in a town, underground, as a ghost, in the middle of a
  fight, meditating or hidden. Entering a town or going underground
  dismounts you.
- The **Riding** skill rises with every step ridden; the bonuses are
  half at Riding 0 and whole at 100 (`Combat.mount_bonus`).
- **Anyone may ride any horse.** Race and class do not matter.
- Adventurers do not ride.

**Boats.** Three, sold by shipwrights:

| Boat | Level | Navigation | Price | Where |
|---|---|---|---|---|
| Rowboat | 5 | 0 | 3,000 | coasts and lakes |
| Sloop | 15 | 20 | 12,000 | the open sea |
| Galleon | 30 | 50 | 40,000 | the open sea, faster |

- Permanent bag items. Stepping into water boards the best you can
  handle (`World._boat_of`); stepping onto land leaves it.
- **Navigation** rises with every stroke and makes the boat faster.
- Creatures on land cannot follow you onto water. Three sea areas hold
  sea creatures. Harbour masters still sell passages.
- A boat gives nothing in a fight.

---

## 2. What ImperiumAO does

From its wiki of 2014 (riding and navigation pages, through the Internet
Archive) and its manual today.

**Mounts**

- **Two grades of mount for everyone**, a plain one and a reinforced
  one that doubles the bonus to damage and defence. The reinforced one
  comes in two versions, one for the fighting classes and one for the
  magic classes (the same numbers, a different animal), and each in a
  build for tall and for short races.
- **Orcs ride wargs, and only wargs**: a warg and a reinforced warg,
  with the horses' numbers. No other race may ride a warg; an orc may
  ride no horse. Today's manual says the same ("the only race that rides
  wargs; in exchange it cannot ride horses nor the sea turtle"), and its
  starting island lends an orc a practice warg where others get a horse.
- **The necromancer has a mount of its own, the best**: the reinforced
  mount's damage and half again its defence, at a higher price. It needs
  a third grade of riding that only necromancers can learn. An orc
  necromancer cannot have it.
- **One rare mount** with magic resistance, not sold for gold.
- **Riding is a grade you buy**: three manuals (novice, advanced,
  expert), each with a level it asks, sold by the mount merchant. The
  grade decides which mounts you may ride. *(Ours is a skill that grows
  with riding; we keep ours.)*
- **A mount is never lost on death and cannot be stolen.**
- **Mounted, you cannot** enter buildings, meditate or hide.
- Today it also has **a sea turtle**, a mount that swims.

**Ships**

- **Three**: a boat, a galley, a galleon. The same three steps as ours.
- **They ask Navigation** (today 60, 80 and 100; then a grade bought as
  a manual). Today the carpenter makes them.
- **In 2014 the two larger ships were the mercenary's alone**: the
  mercenary is the class of the sea.
- **A ship adds damage and defence of its own**, rising with its size:
  you fight from it.
- Ships are never lost on death.

---

## 3. The design

We already have "a couple" of each: three mounts, three ships. What IAO
has that we lack is **who may ride what**: mounts that belong to a race
and to a class.

### 3.1 Wargs for orcs

- **An orc rides wargs and nothing else; nobody else rides a warg.**
- Three wargs, in step with the three horses (levels 10, 25, 40, the
  same prices). Proposed names: **Warg**, **War Warg**, **Dire Warg**.
- **A warg is slightly better than the horse of its level** (owner,
  2026-11-30: "wargs need to have slightly more armour and damage"):
  one more added to the damage of each hit and one more to armour, at
  the same speed and price. (IAO gives them the horse's numbers.)

  | Warg | Level | Step takes | Damage | Armour |
  |---|---|---|---|---|
  | Warg | 10 | 70% | +2 | +2 |
  | War Warg | 25 | 62% | +3 | +4 |
  | Dire Warg | 40 | 55% | +5 | +5 |

- The stable master shows an orc the wargs and everyone else the
  horses.
- An orc character made before this that owns a horse keeps it in the
  bag and can sell it back; it can no longer mount it.

### 3.2 The necromancer's mount

- **One more mount, the best in the game, for necromancers only**: the
  **Bone Steed** (proposed name), level 40, dearer than the Destrier
  (60,000). The Destrier's speed and damage bonus, and half again its armour
  (+6 against +4), as IAO's has half again the defence.
- It arrives with the necromancer class (`docs/CLASSES.md` C4).
- **An orc necromancer rides it too** (owner, 2026-11-30: "orc nigros
  use nigros mounts"). In IAO it could not. So the rule is: an orc
  rides wargs and nothing else, **except** that an orc necromancer may
  also ride the necromancer's mount.

### 3.3 Mounts for casters

Owner (2026-11-30): yes. IAO's reinforced mount comes in a fighter's
and a caster's version with the same numbers. Ours makes the difference
real, since a damage bonus is useless to a mage: at the war tier and the
top tier, a second mount for the classes with a caster's or
half-caster's magic group (`docs/SPELLS.md` 3.1) that gives **magic
resistance in place of the damage bonus**, with the same speed and
armour. Proposed names: **Grey Palfrey** (level 25), **Moon Courser**
(level 40), and for orcs **Ash Warg** and **Pale Warg**. Anyone of the
right race may buy either kind; the stable master shows each class its
own kind first.

### 3.4 Mounts you cannot buy

Owner (2026-11-30): "yes, drop mounts, super rare."

- **A few mounts come only from bosses**, far rarer than a boss's gear:
  **1% a kill** as a first guess (a boss's gear is 4% a piece,
  `docs/ITEMS.md` 3.5). No guarantee after many kills.
- **Three, one for each kind of rider** (owner, 2026-11-30: "three is
  fine, one for each type: mage, warg and for the rest"):

  | Mount | Who rides it | Better than the best bought mount of its kind by |
  |---|---|---|
  | a **caster's** mount | the classes with a caster's or half-caster's magic group, any race but orc | more magic resistance |
  | a **warg** | orcs, of any class | more damage and armour |
  | a mount **for the rest** | every other class, any race but orc | more damage and armour |

  Which boss drops which (owner, 2026-11-30: "analyse this yourself,
  you choose"). The three are the three highest bosses on land, so the
  best mounts come from the hardest fights, and each beast is shaped by
  its boss's lair:

  | Mount (proposed name) | For | Dropped by | Why this boss | What it is |
  |---|---|---|---|---|
  | **Rimefang** | orcs | the Rime Wyrm (level 50, the Rime Caverns) | its lair is full of rime hounds: a great hound of the ice is at home there | a white warg with frost in its coat. Damage +6, armour +6 |
  | **Glasshorn** | casters | the Obsidian Matriarch (level 50) | obsidian, volcanic glass, is what turns a spell aside | a black stag with horns of glass. No damage bonus, armour +4, the most magic resistance of any mount |
  | **Cinder Charger** | everyone else | the Ashen Dragon (level 54, the highest boss on land) | the fighter's prize from the hardest fight | an ash-grey war horse with embers in its mane. Damage +5, armour +5 |

  All three step as fast as the Destrier. Numbers are first guesses:
  each is one step above the best bought mount of its kind.

  The sea's bosses (the leviathan, the kraken of 3.5) drop no mount: a
  mount is a land beast. They drop boss gear like the rest.
- The usual rules about who rides what hold: these are the best mount
  of each kind, not an exception to the kinds.
- Like every mount they are never lost on death.
- The bestiary shows a boss's mount as "???" until it first drops.

### 3.5 Ships

- **The mercenary is the class of the sea** (it arrives with
  `docs/CLASSES.md` C5). In place of IAO's old rule that only it may
  sail the larger ships, which would shut every other class out of our
  sea areas: a mercenary needs **half the Navigation** for the Sloop and
  the Galleon, and sails any boat a fifth faster.
- **Fights on the water** (owner, 2026-11-30: "water fights are
  possible"). Aboard a boat you strike, shoot and cast as on land,
  against sea creatures and against anyone else afloat. **A ship helps
  in the fight**: the Sloop and the Galleon add to damage and armour as
  a mount does on land (first guess: the war horse's and the destrier's
  numbers), scaled by Navigation as a mount's are by Riding. The
  Rowboat adds nothing. Today the sea creatures attack you in a boat
  that gives you nothing back.
- **Who you fight there** (owner, 2026-11-30: "adventurers, and
  creatures as leviathans etc."):
  - **Sea creatures**, the great ones included (owner, 2026-11-30:
    "leviathans on open water and water inside some dungeons is fine;
    add a new great sea creature, kraken for example"):
    - **Leviathans** are a kind of creature of deep water, not one
      boss: the one at the bottom of the Drowned Hold stays where it
      is, in the dungeon's water, and others swim the Open Sea and the
      Black Waters as rare, dangerous creatures a ship can fight.
    - **The Kraken** is new, and is the sea's boss: one, in the Open
      Sea, reached and fought only from a ship. It fights with its
      arms: it drags a ship toward it (the `pull` kind of ability
      exists), holds it fast (`rooted`), and crushes (`dazed`). Level
      55, with the leviathan the highest in the game.
    - Sea serpents and reef crabs stay as they are.
  - **Adventurers.** They do not sail today. A few of level 15 and up
    will own a ship, start at a harbour and cross the sea areas; those
    of the other side attack you by the courage rule as on land (step
    M10, after `docs/AI.md` is built).
- **Who makes them**: the shipwright sells them today. IAO has the
  carpenter build them. With `docs/ITEMS.md` (sold and crafted are
  different things), a better ship of each size could be the
  carpenter's fine piece later; not planned now.
- **A swimming mount** (IAO's sea turtle): not planned; the rowboat
  does that job. (Open question 2.)

### 3.6 Things that stay

- Riding and Navigation stay skills that grow with use; no manuals.
- Mounts and ships are never dropped on death.
- The rules for when you may mount (not in town, underground, mid-fight,
  as a ghost) stay.
- The key (J), the stable masters and the shipwrights stay.

### 3.7 Adventurers ride

PLAN 7.10 left this for the AI work. With `docs/AI.md` built:

- An adventurer of level 10 or more owns the best mount its level, race
  and class allow if it is rich, the plain one otherwise, and none one
  time in three (decided from its name, no dice).
- It mounts to travel: walking back to its hunting ground, going to
  town, following a leader more than 6 tiles ahead. It dismounts at a
  town's edge, as the rules already force.
- It fights mounted if it is mounted when a fight starts, as you may.
- A teammate without a mount falls behind a mounted leader: the leader
  that is an adventurer waits; you are told once ("<Name> has no
  mount.").

---

## 4. Build orders

### 4.0 Rules for whoever builds this

Read `docs/PLAN.md` sections 2, 3.3, 4 and 7.10, and section 6.0 of
`docs/AI.md`: its rules apply here unchanged. Names and numbers are
proposals: show the owner the list for each step before art. Every
mount needs an icon and a look under its rider (`docs/ART.md`).

### 4.1 Order

| # | Step | Needs |
|---|---|---|
| 1 | M4 Who may ride: wargs | - |
| 2 | M5 Ships that fight | - |
| 3 | M6 Casters' mounts; the boss's mount | M4; `docs/ITEMS.md` I5 for the boss's |
| 4 | M7 The Bone Steed | M4; `docs/CLASSES.md` C4 |
| 5 | M8 The mercenary at sea | M5; `docs/CLASSES.md` C5 |
| 6 | M9 Adventurers ride | M4; `docs/AI.md` A4 |
| 7 | M10 Adventurers sail | M5; M9 |

### M4. Who may ride: wargs

**Read first:** `World.try_ride`, `World.dismount`, `Combat.mount_bonus`,
the mount items and the `stable_master` in `sim/data.gd`, how a vendor's
`"sells"` list is shown (`World.shop_list` and the shop window in
`view/main.gd`), the mount tests in `tests/run_tests.gd`.

- A mount item may carry `"races": [...]` (who may ride it; absent
  means everyone) and `"not_races": [...]`. The three horses get
  `"not_races": ["orc"]`; three new items `warg`, `war_warg`,
  `dire_warg` get `"races": ["orc"]`, `"mount": true`,
  `"permanent": true`, and the horses' levels, prices and speeds, with
  the damage and armour of the table in 3.1.
- One function decides: `World.can_ride(e, item_id) -> bool` (a mount,
  the level, the race, and later the class). `try_ride` uses it to pick
  the best; with a mount in the bag that the character may not ride and
  none it may, the message says why ("An orc rides a warg, not a
  horse.").
- The stable master's `"sells"` gains the wargs. `World.shop_list`
  (or the view's list) hides the mounts the buyer may not ride;
  `World.try_buy` refuses them with the same message.
- An old save: an orc mounted on a horse is dismounted on load.
- `Combat.mount_bonus` is unchanged: a warg is a mount.
- Tests (add `test_mount_races`): an orc cannot mount a horse and can
  mount a warg; a human the other way round; the stable master's list
  for an orc holds wargs only; a warg adds one more to damage and one
  more to armour than the horse of its level at Riding 100; the
  existing mount tests pass untouched.
- The robot: an orc buys and rides a warg.

### M5. Ships that fight

**Read first:** `World._boat_of`, where `e.sailing` is set and read,
`Combat.mount_bonus` and its callers.

- The Sloop and the Galleon get `"hit"` and `"def"` (the war horse's and
  the destrier's). `Combat.mount_bonus` also answers for a character
  that is sailing: the boat in use, scaled by Navigation as a mount is
  by Riding (`0.5 + navigation * 0.005`). Keep which boat is in use on
  the character (`e.boat`, saved) if it is not already, so the bonus
  does not search the bag on every blow.
- Tests: aboard a Galleon at Navigation 100 a hit has the full bonus,
  at 0 half; aboard a Rowboat none; ashore none.
- **Leviathans at sea, and the Kraken.** Read first how sea creatures
  are placed (`MapGen.generate_sea`, the sea areas in
  `sim/world_spec.gd`), how a creature that lives on water moves and
  is struck from a boat today, and the leviathan's template.
  - A creature template may carry `"water": true`: it stands and moves
    only on water tiles. Check how sea serpents do it today and use the
    same rule; do not write a second one.
  - **Sea leviathans**: a new template (`sea_leviathan`: the dungeon
    boss's kin, not a boss, level 50, the leviathan's look), two or
    three in the Open Sea and the Black Waters, far apart, slow to
    return. The dungeon's `leviathan` is untouched.
  - **The Kraken**: a new boss template (`"boss": true`, level 55,
    `"water": true`, family `sea folk` or its own), one in the Open
    Sea, in open water far from the docks. Abilities from kinds that
    exist: a `pull` (its own entry in `Data.CREATURE_SPELLS`, longer
    reach than the siren's), `root` and `crush` on its blows, and a
    `rain` for the water it throws. A pull drags a boat over water
    tiles only: read `World._pull` and make it refuse a land tile for a
    target that is sailing.
  - Its drops follow `docs/ITEMS.md`: boss gear at 4% a piece and a
    rare material, no mount.
  - Bestiary entries, a place line when you near it, and art
    (`docs/ART.md` R5: a boss is drawn big).
  - Tests: a sea leviathan and the Kraken never leave water; a
    character in a Sloop can strike them and be struck; the Kraken's
    pull moves a ship toward it and never onto land; a character with
    only a Rowboat cannot reach the Open Sea to meet it (as today);
    the dungeon leviathan's tests pass untouched.
- Balance: the sea areas' creatures were tuned against a character with
  no ship bonus. Run the fights in the three sea areas before and after
  and report.

### M6. Casters' mounts; the boss's mount

- A mount may carry `"magic_resist"`; `Combat` adds it where a worn
  piece's `magic_resist` is added, scaled by Riding like the rest.
- Two caster mounts by 3.3 (and two caster wargs with the same change,
  so an orc mage is not left out).
- A mount may carry `"classes"` or `"magic_groups"` as a hint only: the
  stable master lists the kind that suits the buyer first. Nothing
  forbids the other kind.
- The bosses' mounts (3.4): three items with `"source": "drop"`,
  `"line": "boss"` (`docs/ITEMS.md`), each on one boss's table at 1%:
  Glasshorn on the Obsidian Matriarch (`"not_races": ["orc"]`, magic
  resistance above the Moon Courser's), Rimefang on the Rime Wyrm
  (`"races": ["orc"]`, one more to damage and armour than the Dire
  Warg), and the Cinder Charger on the Ashen Dragon
  (`"not_races": ["orc"]`, one more to damage and armour than the
  Destrier). Show the owner the names and numbers of 3.4 before art.
- Tests: a mage on a Moon Courser has the resistance and no damage bonus;
  an orc mage may buy the Pale Warg and not the Moon Courser; of the
  three bosses' mounts an orc may ride only the warg, and a human only
  the other two; over 20,000 seeded kills a boss's mount drops about
  one time in a hundred.

### M7. The Bone Steed

With the necromancer (`docs/CLASSES.md` C4):

- `bone_steed`: `"classes": ["necromancer"]`, **no race limit**, level
  40, 60,000, the Destrier's speed and damage bonus, armour +6.
  `World.can_ride` checks `classes`. An orc necromancer may ride it:
  the rule "an orc rides only wargs" lives in the horses'
  `"not_races"`, and this mount has none.
- Sold by the stable master, shown only to necromancers.
- Tests: a necromancer rides it and a mage cannot; an orc necromancer
  rides it, and still cannot ride a Destrier; an orc mage rides
  neither.

### M8. The mercenary at sea

With the mercenary (`docs/CLASSES.md` C5): `"sea": true` on the class;
`_boat_of` halves a ship's `nav` for it; its boat steps take four
fifths of the time. Tests: a mercenary with Navigation 25 sails a
Galleon and a warrior does not; its strokes are faster.

### M9. Adventurers ride

By 3.7, on the AI engine (`docs/AI.md` A4 and T1):

- `Adventurers.outfit` gives a mount by the rule in 3.7, through
  `can_ride`, decided from the name without dice.
- Two reflexes in the reasoner: mount when the running action is
  `return_home`, `town_trip` or a follow with the goal more than 6 tiles
  away and `try_ride` would succeed; no explicit dismount (the rules do
  it).
- The team leader's wait: an adventurer leader's `team_follow` anchor
  does not move on while a member without a mount is more than 8 tiles
  behind.
- Tests: an orc adventurer never has a horse; a rich level 40 warrior
  has a Destrier; a mounted adventurer walking home covers the ground
  in fewer ticks than one on foot; it is on foot inside a town.

### M10. Adventurers sail

After M9. Today adventurers never log in at sea and never cross water.

- A few adventurers of level 15 or more (one in ten, by name, no dice)
  own a Sloop, and of level 30 or more a Galleon, with the Navigation
  to sail it.
- Their sessions may start at a harbour town with the errand of
  crossing: a task list (`docs/AI.md` 3.8) that walks to the dock,
  boards, sails the sea area to the dock on the far side, and lands.
- Afloat they fight by the same options as on land; `Steer` already
  moves over whatever tiles `World.try_move` allows, so read how
  `try_move` treats water for a character with a boat and make sure the
  path search uses the same test.
- Sea creatures treat them as they treat you.
- Tests: an adventurer with a Sloop crosses the Strait from one dock to
  the other; one without never enters the water; two adventurers of
  opposite sides afloat fight; a kill at sea drops its bag on the water
  tile, where a boat can reach it (check that a pile on water can be
  picked up, and fix it if not).

---

## 5. The owner's answers, and what is still open

**Answered (2026-11-30):**

1. **Orc necromancers ride the necromancer's mount.**
2. **Casters' mounts**, with magic resistance in place of the damage
   bonus: yes.
3. **Mounts that only bosses drop**: yes, "super rare"; three, one for
   casters, one warg, one for the rest.
4. **Fights on the water are possible**: ships add to damage and
   armour; you fight sea creatures such as leviathans, and adventurers
   who sail.
5. **Wargs are slightly better than horses**: a little more damage and
   armour.
6. **Leviathans** swim the open sea and the water inside some
   dungeons; **a new great sea creature, the Kraken**, is the sea's
   boss.
7. **Which boss drops which mount**: left to the plan; chosen in 3.4.

**Still open:**

1. (Settled: 1% a kill, and the three mounts of 3.4 as chosen.)
2. **A swimming mount** like IAO's sea turtle: wanted later?
3. **Flying**: IAO also has paid dragon flights between platforms. We
   have ship tickets. Anything like it wanted?

---

## Sources

- ImperiumAO wiki through the Internet Archive, 2014:
  [riding](https://web.archive.org/web/2014/http://wiki.imperiumao.com.ar/index.php?title=Equitaci%C3%B3n)
  (the manuals, the mounts by race and class, the necromancer's mount)
  and
  [navigation](https://web.archive.org/web/2014/http://wiki.imperiumao.com.ar/index.php?title=Navegaci%C3%B3n)
  (the three ships, their attack and defence, the mercenary).
- [ImperiumAO manual](https://manual.imperiumao.com.ar/) today: races
  (`/razas/orco`: wargs only; `/razas/enano`, `/razas/gnomo`: no wargs),
  crafts (`/oficios/carpinteria`: the ships and the Navigation they
  ask), first steps (the practice warg and boat), the subscription page
  (dragon flights).
- Structure only. No name, number or image is taken from them.
