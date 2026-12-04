# Classes: the seven still missing

Written 2026-11-30 as a plan; steps C0, C0b and C0c are built
since (1, "Where it stands"). This file
stands alone: sections 1 to 3 are the analysis and the design, section 4
is step-by-step orders for whoever builds it, section 5 the questions
only the owner can answer.

Owner (2026-11-30), after seeing ImperiumAO's class table in
`docs/ITEMS.md`: "add the other missing classes and the info needed to
the plan files."

Read with `docs/PLAN.md` 2 (everything in the game is original: take
structure from the genre, never names of things, lists or numbers), 5.2
and 5.10 (classes; the melee balance targets), `docs/ITEMS.md` 3.3 (what
each class may wear) and 3.9 (spells are bought from a magician), and
`docs/AI.md` 4 and T4 (teams and roles).

---

## 1. Where it stands (2026-12-03)

**Planned (owner, 2026-12-03, `docs/TWEAKS.md`):** R5 a starting kit per class
(the table in TWEAKS R5; new classes get theirs in their own step); R2 the
race scales the shield block (dwarf 1.10, orc 1.05, human 1.00, elf 0.95,
halfling 0.90); R3 shields block arrows and thrown weapons. Hunters and
throwers are measured after R3.

**Done:**

- C0 One entry per class: `7c432b41`, in `main`. Its "choices to
  confirm" (under C0) are not yet seen by the owner.
- C0b The assassin gains mana: `155a3820`, and C0c The rogue is removed:
  `0f5f170f`. Both in `main` since 92802928 (2026-12-03), with the outline
  table rebuilt (`b81aea9b`).
- Steps this file needs from others, built: `docs/ITEMS.md` I1, I6, I7;
  `docs/AI.md` H1, H2 (`512893c9`) and T1 (`142313af`).

**Owner's decisions, 2026-12-03:** remove the **wanderer**, and do **not**
build the **berserker**, the **priest** or the **druid** (the cleric stays
the healer, the warrior and mercenary the physical classes). That leaves
seven classes now, plus four to build:

| Now (after C0d) | To build, in this order |
|---|---|
| warrior, paladin, gladiator, hunter, mage, cleric, assassin | C5 mercenary (second, since it is nearly free), C3 monk, C4 necromancer (with `docs/SPELLS.md` S6), C6 bard (with `docs/ITEMS.md` I9) |

Steps C1 (berserker), C2 (priest) and C7 (druid) are withdrawn: their
sections below stay for the record. Army gear for the new classes: the
nearest existing kind; crafted top gear for each is welcome, but little
time goes on shop items.

**Next steps**, in order:

1. C0d the wanderer is removed (below): the owner's order.
2. C5 Mercenary, C3 Monk, C4 Necromancer, C6 Bard. Each class: its spell
   list in this file and the owner's yes before building; then tests,
   balance run, robot; then the next.
3. Later: each class's own art (`tools/make_art.py`); until then it
   borrows a look (4.0).

**Open questions for the owner:**

1. C0's three choices: `"prefers": ""` for a class with no preferred
   weapon; the old draw order kept for seeds. Keep them? (The wanderer's
   weight 0 goes with the wanderer.)
2. Each new class's spell list and numbers: shown to the owner at its
   step (4.0); the first is the mercenary's.
3. C0d: what class does an old saved wanderer become: the warrior
   (proposed)?

**We have eight classes** (`Data.CLASSES`): wanderer, warrior, mage,
assassin, cleric, paladin, hunter, gladiator. The rogue is removed (C0c);
the wanderer goes in C0d (DECISIONS: the wanderer is removed).

**ImperiumAO has fifteen.** Eight match ours; its thief (not playable
there yet) is our rogue; our wanderer is our own. **Seven are missing
here:**

| IAO class | Its role, in its manual's words | Mana | What makes it itself |
|---|---|---|---|
| **Berserker** | the most physical damage up close | a little | hits more reliably with melee weapons than any other class; nothing else special |
| **Mercenary** | hybrid: melee and ranged (axes and harpoons) | none | an axe blow, and a harpoon shot, also hits creatures within 2 tiles for a third of the damage; creatures only |
| **Druid** | hybrid of magic and blows, with shape-changing | a lot | takes a beast's shape for a time; carrying the right amulet renews the shape at half the mana; staffs **and** bows |
| **Bard** | support and control: shield, paralysis, magic | a lot | fights with martial arts and knuckles; blows can paralyse (rarely); the best shield-blocker of all; playing an instrument strengthens its group |
| **Monk** | endurance and support (martial arts) | medium | martial arts; blows can disarm; much health; no shield |
| **Priest** | the main healer: much mana, little health | the most | the strongest and fastest healing; casts faster than anyone; no blow to speak of; spells in a row on one target grow stronger |
| **Necromancer** | magic damage, and stabbing | a lot | a caster that stabs with daggers; poisons; makes wounds hard to heal |

Other things its class pages tell us, useful for all of ours:

- **Healing done differs by class**: druid, monk and priest heal 12%
  more, the bard 8% more.
- **Time between spells differs by class**: the priest's is about a
  tenth shorter than anyone's.
- **How well a class hides differs** (thief best, casters worst).
- Spells: each class may learn a set (25 to 47 of them), nearly all
  bought, each asking a minimum Magic skill.

### 1.1 What our code needs before any new class

Found by reading `sim/` on 2026-11-30 (it moves fast: search again):

1. **Class names are written into the rules.** `Adventurers._uses` and
   `_choose_gear` test `class_id == "hunter"`, `"mage"`, `"gladiator"`;
   `World` picks army armour by `class_id in ["mage", "cleric"]`;
   `Data.ARMY_WEAPON`, `Data.CLASS_ATTRIBUTES`, `Data.THROW_APTITUDE`
   and `Adventurers.CLASS_WEIGHTS` are separate tables keyed by class.
   A new class today means finding every one of them.
2. **Several things a class is are not in its entry**: what it trains,
   what it prefers to wield, its team role (`docs/AI.md` T4), how well
   it heals, how fast it casts.
3. **Art**: each class needs a look. The assassin already borrows the
   rogue's (`"art": "rogue"`), so a class can start on another's art.
4. **The creation screen** lists the classes; it must hold fifteen.
5. **Balance tools** (`tools/compare_classes.gd`, `tools/balance.gd`)
   play each class with a simple bot that must know how the class
   fights.

---

## 2. The design

### 2.1 One entry says everything about a class

Step C0 moves every class fact into `Data.CLASSES[id]`, so a new class
is one entry plus its own mechanic, if it has one. New keys (the old
scattered tables and `if` lines go):

| Key | Meaning | Replaces |
|---|---|---|
| `"attributes": [a, b]` | the two it leans on, for the creation screen | `Data.CLASS_ATTRIBUTES` |
| `"practises": [...]` | the fighting skills an adventurer of it has trained | `Adventurers._uses` |
| `"prefers": "<family>"` | the weapon family it chooses when it can | the `if` lines in `_choose_gear` |
| `"role": "front" / "back" / "mender"` | its place in a team | `docs/AI.md` T4 |
| `"army_weapon"`, `"army_body"` | which army gear it is issued | `Data.ARMY_WEAPON`, the test in `World` |
| `"weight"` | how common it is among adventurers | `Adventurers.CLASS_WEIGHTS` |
| `"throw"` | its knack for throwing | `Data.THROW_APTITUDE` |
| `"gear"` | the families it may use | `docs/ITEMS.md` I1 |
| `"mods"`: `"heal"`, `"cast"` | how much it heals (1.0 usual), and its time between spells (1.0 usual; lower is faster) | new |

### 2.2 The seven, as ours

Names of classes are common words of the genre and stay. Every number
below is a first guess, set between the nearest classes we have; the
balance tools decide.

| Class | Like our... | Health | Mana | Blows | Weapons | Armour | Shield | Role |
|---|---|---|---|---|---|---|---|---|
| Berserker | warrior, traded for offence | under the warrior's | a little (as the paladin) | the best `attack` mod (1.1), `damage` as the warrior | sword, axe, knife | mail, leather | light | front |
| Mercenary | warrior with reach | as the paladin | none | a little slower, `ranged` 0.9 | axe, thrown weapons, knife | plate, mail, leather | both | front |
| Druid | mage and hunter | as the cleric | under the mage's | weak | staff, bow, knife | robe, leather | light | back |
| Bard | gladiator and cleric | as the cleric | as the cleric | weak; unarmed like the gladiator, far fewer paralysing blows | knuckles, knife | robe, leather | both, with the best `shield` mod (1.2) | back |
| Monk | gladiator, tougher, gentler | above the paladin's | as the paladin | weak; unarmed | knuckles, knife | robe, leather | none | front |
| Priest | cleric, all healing | the lowest (under the mage's) | the most | none worth the name | staff, knife | robe | none | mender |
| Necromancer | mage with a dagger | as the mage | just under the mage's | weak, but it stabs | staff, dagger, knife | robe | light | back |

What each needs that does not exist yet:

**Berserker.** Nothing new: an entry with its own `mods`. It is the
simplest, and the first to build.

**Priest.**
- `"heal": 1.12` and `"cast": 0.9` in its `mods`, read by the healing
  branch of `World.try_cast` and where `cast_cd` is set.
- **Spells in a row** (structure from IAO): each spell cast on the same
  target within 10 seconds of the last is 4% stronger than the one
  before, up to 16%. Two saved fields on the caster (the target's id,
  the count, the tick of the last one).
- It starts with the small damage spell like every class with mana
  (`docs/ITEMS.md` 3.9), and buys the healing ones.

**Monk.**
- Unarmed fighting as the gladiator has it (`"unarmed"` mod, `"fist"`).
- **Disarming blows**: a new effect, `disarmed` (the victim's weapon
  does nothing for 3 seconds: it strikes as if unarmed, and cannot
  shoot). The chance grows with Brawling as the gladiator's paralysis
  does, far lower (a few per cent at 100). Creatures with no weapon are
  not affected; say so in the bestiary where it matters.
- `"heal": 1.12`.

**Necromancer.**
- It stabs: a `"stab"` mod as the assassin's kind of fighting has, and
  the `dagger` family.
- Two spells of its own: **a poison** (puts `poisoned` on the target;
  the effect exists) and **a wasting curse**, a new effect, `withered`:
  healing received is halved for 10 seconds. Both answer to the cures of
  `docs/AI.md` H2 (the poison to Cure Poison and Purify; add `withered`
  to Purify's list).
- **It raises skeletons** to fight beside it (owner, 2026-11-30: "also
  raising skeletons to fight if we can"). A raised skeleton is a
  summoned creature that follows its master, fights its master's target
  and is gone after two minutes. The machinery is `docs/SPELLS.md` S6,
  built on the team layer of `docs/AI.md`.

**Mercenary.**
- **Sweeping blows**: with an `axe` in hand, each landed blow also
  strikes every creature within 2 tiles of the one struck, for a third
  of the damage. Creatures only, never characters (as in IAO), so it
  changes hunting and not duels. Each creature struck gains threat on
  the mercenary as from any blow.
- **Thrown weapons**: throwing exists (`Data.THROW_*`,
  `THROW_APTITUDE`). The mercenary gets the best knack for it, and its
  throws sweep like its axe.
- No mana: it is a warrior class (owner, 2026-11-30), with the
  health-and-stamina spells of `docs/AI.md` H3 and `docs/SPELLS.md` 4.6.

**Bard.**
- Unarmed fighting with knuckles, and the gladiator's paralysing blow at
  a tenth of its chance.
- The best `shield` mod.
- **Songs**: a new kind of spell, bought like the others. A song is
  kept up, not cast once: while it plays, the bard and its teammates
  within 6 tiles have one bonus (faster stamina, a little magic
  resistance, a little more damage...). One song at a time; it costs
  mana each second and ends when the bard is paralysed, dazed, out of
  mana, or casts another. **It needs teams** (`docs/AI.md` T1): alone, a
  song helps only the bard.
- **Instruments** (owner, 2026-11-30: "also instruments to play, that
  can sleep creatures"): items anyone may play, that put the creatures
  around to sleep; a bard who plays well also inspires its team. They
  are designed in `docs/ITEMS.md` 3.10 and built in its step I9.

**Druid.**
- Staffs and bows both; `"heal": 1.12`.
- **Shapes**: a new kind of spell. Taking a shape lasts a set time and
  changes the druid's numbers and look to a beast's: a wolf (fast,
  bites), a bear (much health and armour, slow)... In a shape it cannot
  cast or shoot, and strikes with the shape's own blow. It ends by
  itself, on death, or when the druid casts the shape again.
- **Kept shapes** (structure from IAO): each shape names a token, an
  amulet (`docs/ITEMS.md` 3.6); carrying it, the shape renews itself for
  half the mana when it runs out.
- The largest piece of new machinery: a shape replaces attack, damage,
  armour, speed, health and the sprite for a while, and must be saved
  and survive zone changes. Built last.

### 2.3 The assassin gains mana

Owner (2026-11-30): "it should have mana, like a paladin, check IAO
balance for that."

- **What IAO's balance says** (level 50, human, no gear): its assassin
  has **about a tenth more mana than its paladin** (1,051 against 954)
  and **about a tenth less health** (449 against 495). It is in the
  half-fighters' spell group with the paladin, berserker and monk, and
  has four spells of its own.
- **Ours today**: no mana, no spells ("no magic", by the owner's earlier
  design), 80 health and 8 a level, against the paladin's 115 and 12,
  30 mana and 4 a level.
- **The change**: mana 50 at the start and 4 a level (246 at level 50,
  against the paladin's 226: a tenth more). Health stays as it is: ours
  is already frailer than IAO's ratio, on purpose (it is the frail
  class), and raising it would shift the melee balance. Its
  `"magic_group"` is `half_fighter`. It starts with the small damage
  spell and buys the rest; its signatures are in `docs/SPELLS.md` 4.5.
- It is **not** a warrior class: no Break Free or Frenzy. It learns
  Release like every class with mana.
- This is step C0b in section 4. Its `"about"` line changes ("no magic"
  goes), and the test that says a class has mana exactly when it has a
  spell that costs mana keeps passing.

### 2.4 No thief, and no rogue

Owner (2026-11-30): "remove thieves", then "remove rogue class."

- ImperiumAO's thief is not added, and nothing in the game steals.
- **Our rogue is removed.** What it was (quick, hard to hit, hiding,
  stabbing) the assassin already is, and the assassin now has the
  little magic the rogue had.
- That leaves **eight classes today and fifteen when this plan is
  built**: ImperiumAO's fourteen without the thief, and our wanderer.
- **Characters that are rogues** (a saved player, adventurers in the
  roster) become assassins: see step C0c and open question 1.
- The assassin's look is the rogue's art today (`"art": "rogue"`): the
  art stays, under the assassin's name.

### 2.5 Spells

Every spell of every class, with its gate and cost, is in
`docs/SPELLS.md` (owner, 2026-11-30: its own plan file, built on
ImperiumAO's pattern). In short:

- Every class with mana starts with one small damage spell and may
  learn a **common ladder** of bolts, heals, cures and holds.
- Each belongs to one of three groups with a few spells of their own:
  **half-fighters** (paladin, assassin, berserker, monk, wanderer),
  **half-casters** (cleric, druid, bard, necromancer), **casters**
  (mage, priest). The group is a key in the class's entry,
  `"magic_group"`.
- Each has **signature** spells no other class learns: the priest's
  group heals, the bard's songs, the druid's shapes, the necromancer's
  curses and raised skeletons, and so on.
- The classes with no mana (warrior, gladiator, hunter, mercenary) have
  **warrior spells** paid in health and stamina.

### 2.6 In the world

- **Adventurers** of the new classes appear by their `"weight"`; the
  common ones stay common (warrior 20), the new ones start at 6 to 10.
- **Roles in a team** (`docs/AI.md` T4) come from `"role"`. With a
  priest or a bard beside you a team plays differently: that is the
  point of them.
- **Armies** issue each class the weapon and body named in its entry.
  New weapon kinds need no new army gear: bard and monk take the
  knuckles, druid and necromancer and priest the staff, berserker the
  sword, mercenary the sword until army axes exist (open question 3).
- **Sides and races**: any class in any side, any race, as today.

---

## 3. Targets

| | Today | After |
|---|---|---|
| Classes | 9 | 15 (the rogue goes, seven come) |
| A new class with no new mechanic | an entry, plus edits in five other places | one entry |
| Healers | cleric | cleric, priest; druid, monk and bard in support |
| Classes that change how a team plays | none | priest, bard |

---

## 4. Build orders

### 4.0 Rules for whoever builds this

Read `docs/PLAN.md` sections 2, 3.3, 4 and 5.10 first, and section 6.0
of `docs/AI.md`: its rules about tests, saves, dice, GDScript and when
to stop and ask apply here unchanged. In addition:

- **One class at a time**, each its own step, each finished (tests,
  balance run, robot) before the next.
- **Numbers come from neighbours and from the tools.** Start each class
  from the row in 2.2. Then run `tools/compare_classes.gd` and
  `tools/balance.gd` with the class added to their lists and a bot that
  fights as the class does. A melee class must land inside the targets
  of PLAN 5.10 relative to the warrior, gladiator and paladin; report
  the numbers to the owner with each class. Never retune an existing
  class or a creature to make room.
- **Spells, names and lines of text are ours.** Write each class's
  spell list (name, kind, cost, level, numbers) into this file under its
  step and get the owner's yes before building it.
- **Art** follows `docs/ART.md`. Once its step R2 is built a character
  looks like what it wears, so a class needs no art of its own. Until
  then a new class starts on an existing look through `"art"`
  (berserker and mercenary: warrior; monk and bard: gladiator; priest:
  cleric; druid and necromancer: mage), told apart by its colour. Its
  own art is a later, separate job (`tools/make_art.py`).
- `test_classes` checks every entry of `Data.CLASSES` by itself (starting
  gear usable, spells real, mana rule). A new class must pass it
  untouched.

### 4.1 Order

| # | Step | New machinery | Needs |
|---|---|---|---|
| 1 | C0 One entry per class | none (a refactor) | best after `docs/ITEMS.md` I1 |
| 2 | C0b The assassin gains mana | none | C0 |
| 2 | C0c The rogue is removed | none | C0, C0b |
| 2 | C1 Berserker | none | C0 |
| 3 | C2 Priest | heal and cast mods; spells in a row | C0; `docs/AI.md` H1 (healing others) |
| 4 | C3 Monk | the `disarmed` effect | C0 |
| 5 | C4 Necromancer | a poison spell; the `withered` effect; raised skeletons | C0; `docs/AI.md` H2 (cures); `docs/SPELLS.md` S6 (summons) |
| 6 | C5 Mercenary | sweeping blows and throws | C0 |
| 7 | C6 Bard | songs; inspiring with an instrument | C0; `docs/AI.md` T1 (teams); `docs/ITEMS.md` I9 (instruments) |
| 8 | C7 Druid | shapes | C0; `docs/ITEMS.md` I6 (amulets) |

Every class with mana also needs `docs/ITEMS.md` I7 (the magician) to
buy its spells; until that is built, list its spells in `"spells"` as
classes do today.

### C0. One entry per class

**Read first:** `Data.CLASSES`, `Data.CLASS_ATTRIBUTES`,
`Data.ARMY_WEAPON`, `Data.THROW_APTITUDE`, `Adventurers.CLASS_WEIGHTS`,
`Adventurers._uses`, `Adventurers._choose_gear`, the army body choice in
`World` (search `"robe" if e.class_id in`), the creation screen in
`view/main.gd`, both balance tools.

- Add the keys of 2.1 to each entry of the table with **today's
  values**, read from the tables and `if` lines they replace.
- Change each reader to use the entry. Then delete the old tables.
- Search `sim/`, `view/` and `tools/` for every class id in quotes
  (`"warrior"`, `"mage"`...) outside `Data.CLASSES` itself and the
  tests; each one left must be justified in your notes.
- **No behaviour changes.** Proof: `Adventurers.describe` and `outfit`
  give the same character for the same seed before and after (a test
  compares 500 seeded adventurers field by field against values recorded
  before the change).
- The creation screen lists classes from the table, scrolls when they
  do not fit, and stays fully usable from the keyboard.
- New test `test_class_table`: every class has every key of 2.1; its
  `prefers` is a family it may use; its `role` is one of the three; its
  weight is positive.

**Built (2026-12-02), not yet seen by the owner.** Every entry has the
keys of 2.1; `CLASS_ATTRIBUTES`, `ARMY_WEAPON`, `ARMY_ARMOUR` (which had
replaced the `"robe" if` test), `THROW_APTITUDE`, `CLASS_WEIGHTS`,
`PRACTISED` and `_uses` are gone. Proof: `tests/test_class_table.gd`
(`test_class_table`, `test_adventurers_unchanged`, against
`tests/fixtures/adventurers_c0.txt`, recorded before the change; SPELLS
S0 retired the second, since its Magic gates change adventurers' spells).
Choices to confirm:
- `"prefers": ""` for a class with none (any weapon it may use but a
  bow): six classes had no preference, and any family would change them.
- The wanderer's `"weight"` is 0: no adventurer is a wanderer today.
  The test allows 0 for it alone.
- `Adventurers.DRAW_ORDER` keeps the old order classes are drawn in;
  in the table's order the same seed would give another class.
- `"practises"` lists `"magic"` where the class has mana today (the old
  rule); C0b must add it to the assassin's.
- `"mods"` `"heal"` and `"cast"` are 1.0 everywhere and read by nothing yet.

Class ids left in quotes outside `Data.CLASSES` and the tests: the
scrolls' `"classes"` (item data, I7); `STAB_APTITUDE` and `HIDE_APTITUDE`
(class tables 2.1 does not name); `SPELLS_BEFORE_SCROLLS` (old saves);
`DRAW_ORDER` (seeds); the wanderer as the default class of an entity,
of `spawn_player` and of a save with an unknown class; the warrior as the
creation screen's first choice; and in tools, characters made on purpose
(`compare_classes`' three melee classes, the robot's flows, the
benches, the previews, `make_art.py`'s looks).

### C0b. The assassin gains mana

- In `Data.CLASSES["assassin"]`: `"mana": 50`, `"mana_gain": 4`,
  `"spells": ["spark"]`, `"magic_group": "half_fighter"`, two blue
  potions in its starting bag, and a new `"about"` line. Health, blows,
  gear and stabbing stay exactly as they are.
- Adventurer assassins get Magic among the skills they have practised.
- A save made before this: an assassin's `max_mana` is worked out again
  from its class and level when the save loads (find how `max_mana` is
  built at creation and on levelling, and use the same sum), and it
  learns Spark.
- Tests: `test_classes` passes untouched; a new assassin has 50 mana and
  casts Spark; a level 20 assassin loaded from an old save has the mana
  of 19 levels' gain; its health and its stab numbers are unchanged
  (compare with values recorded before the change).
- Balance: run `tools/compare_classes.gd` and `tools/balance.gd` with a
  bot that opens with Spark and then stabs; report against PLAN 5.10.

### C0c. The rogue is removed

**Do C0b first**: the assassin must have its mana before rogues are
turned into assassins.

**Read first:** every use of `"rogue"` in `sim/`, `view/`, `tools/` and
`tests/` (about 75; most are in `sim/data.gd`: item `forbidden` lists,
which `docs/ITEMS.md` I1 removes anyway, the class entry, and the class
tables that C0 folds into it).

- Remove `Data.CLASSES["rogue"]` and its rows in every table keyed by
  class. Keep the rogue's **art** files and the assassin's
  `"art": "rogue"` as they are (renaming art is a separate, optional
  job).
- **Old saves.** The owner has no rogue character, so there is no
  player to convert. Adventurers in a saved world may be rogues:
  wherever a character is loaded (`Entity.from_dict`, the adventurer
  bodies and the roster's specs in `World.load_state`), a `class_id` of
  `"rogue"` becomes `"assassin"`; take off anything the assassin may
  not use (into the bag, or onto the ground if it is full) and work out
  `max_mana` again as in C0b. A saved **player** who is a rogue gets
  the same treatment, silently: it costs nothing to handle and a save
  must never fail to load.
- **Adventurers**: `Adventurers.CLASS_WEIGHTS` (or the `"weight"` key
  after C0) loses the rogue; give its weight to the assassin so the
  share of dagger-fighters in the world stays the same. `describe`
  draws the class from the weights with one roll: the roll stays, only
  the table changes, but which class each roll gives shifts for every
  later character. Say so in your notes; seeded tests that pin an
  adventurer's class need re-deriving.
- The creation screen lists eight classes.
- Tests: `test_classes` runs over what is left; rewrite the tests that
  make a rogue (search `"rogue"` in `tests/run_tests.gd`) to use the
  assassin where they are about stabbing or hiding, and delete only
  checks that are about the rogue as such, listing each in your notes;
  a new test loads a world saved with a rogue adventurer (build the
  dictionary in the test) and finds an assassin with the same level
  and gold, wearing nothing it may not use, with mana.
- The robot (`tools/playtest.gd`) and the balance tools: remove the
  rogue from their class lists.

### C0d. The wanderer is removed

*Owner, 2026-12-03. **Built 2026-12-04 (Server line).*** Do it like C0c, after C0b and C0c (done).

**Done:** `content/classes.json` and `content/spells_before_scrolls.json` lose the wanderer; `content/outline.json` loses its 295 entries (the
other entries are untouched; a duel of one class does not depend on another, and the table is still flagged older than the rules by its
hash, as before: rebuild with `tools/build_outline.sh` in the next wave). The default class (`Entity.class_id`, `spawn_player`,
`add_player`, `view/main.gd` fallbacks) is the warrior. `Data.class_now(id)` maps old names (`rogue` -> assassin, `wanderer` -> warrior) in
the character list, `player_restore`, the roster and the zone parts. `Entity.from_dict`: a saved wanderer becomes a warrior: what the
warrior may not use goes to the bag (or `spill`, set down by the world), health and stamina are worked out as the warrior's at the same
fraction, mana is 0, and the Spark (and Mend in a save from before scrolls) it could cast stays learned. Tests: `test_wanderer_removed`;
`test_class_table` now wants every weight above 0; seven classes. Recordings: `e4`, `e5`, `e6`, `e6f`, `e6g` carry the old default class (creature bodies say `wanderer`): the Engine line re-makes them with its
`body_block.cpp` default change in one commit after this lands (their request); until then those replays of `native_test.sh` differ
(checked: re-recorded here they replay 0 differ). `e8_intents` was re-recorded.

**Read first:** every use of `"wanderer"` (about 300 lines; most are rows
of `sim/outline_table.gd`, which is rebuilt; the rest are in `sim/data.gd`
(the class entry, `SPELLS_BEFORE_SCROLLS`), `sim/entity.gd:15` and
`sim/world.gd:292` (the default `class_id`), `view/main.gd:343` and `:353`
(fallbacks when loading), the tests `tests/base.gd`, `test_class_table`,
`test_combat`, `test_ai`, `test_items`, `test_town`, and `tools/make_art.py`).

- Remove `Data.CLASSES["wanderer"]` and its rows in every table keyed by
  class. The wanderer's art files stay.
- **The default class.** Wherever the code falls back to `"wanderer"`
  (`Entity.class_id`, `spawn_player`, the loaders in `view/main.gd`), it
  falls back to the **warrior** (proposed; open question 3 above).
- **Old saves.** A saved player or adventurer with `class_id` `"wanderer"`
  becomes a warrior: take off what the warrior may not use (into the bag,
  or onto the ground if it is full) and work out health and mana again. A
  save must never fail to load.
- **Tests:** the many tests that build a default character now get a
  warrior; those pinned to the wanderer's numbers are re-derived, each
  listed in your notes. A new test loads a saved wanderer and finds a
  warrior.
- **The outline table** is rebuilt without the wanderer (the Speed
  line's tool); the robot and the balance tools drop it from their lists.
- The creation screen lists seven classes.

### C1. Berserker

- The entry, from its row in 2.2: `attack` 1.1, `damage` 1.1,
  `evasion` 0.9, `shield` 0.5; health gain between the paladin's and the
  warrior's; a little mana; starts with a sword, leather armour, the
  small damage spell; no shield.
- `"about"`: one line in our words.
- Tests: `test_classes` and `test_class_table` pass; a berserker lands
  more blows than a warrior of the same level and skill on the same
  target over 2,000 seeded swings; it cannot wear plate or carry a heavy
  shield.
- Balance: report its numbers against PLAN 5.10. It should out-damage
  the warrior and die sooner.

### C2. Priest

**Read first:** `World.try_cast` (both branches), where `cast_cd` is
set, `Combat.spell_range`.

- `mods["heal"]` (default 1.0): multiplies the amount in the healing
  branch, for every class. `mods["cast"]` (default 1.0): multiplies the
  cooldown set after any spell that costs mana.
- Spells in a row: `Entity.chain_target`, `chain_count`, `chain_tick`
  (saved). After a damage or healing spell lands on another character or
  creature: if it is the same target and within 200 ticks of the last,
  `chain_count = mini(chain_count + 1, 4)`, else 0. The spell's amount
  is multiplied by `1 + 0.04 * chain_count`. Only for classes with
  `"chain": true` (the priest).
- The entry: the lowest health, the most mana, `attack` and `damage`
  0.4, `"heal": 1.12`, `"cast": 0.9`, `"chain": true`, role `mender`.
- Its third healing spell: propose it first.
- Adventurer priests use `docs/AI.md` H1's heal reflex; nothing more.
- Tests: the same Mend heals 12% more from a priest than from a mage of
  the same level; its `cast_cd` after a spell is nine tenths of a
  mage's; five spells in a row on one target scale 0, 4, 8, 12, 16%, and
  a sixth stays at 16%; a pause of more than 10 seconds or a new target
  starts over; the chain survives a save round trip.

### Spell lists for the owner's yes (draft, Server line, 2026-12-04)

The first set of `docs/SPELLS.md` 4.7 ("pile A", chosen by the owner) is the base; names and numbers are SPELLS 4.5/4.6's, shown here per
class so each can be said yes or no to. **Nothing below is built until the owner says yes class by class**, in the build order
C5, C3, C4, C6. "M" is the Magic skill that opens the spell (0 to 100+), "cost" is mana (or stamina / health for warrior spells). Every
class also gets the **common ladder** of its magic group (SPELLS 4.2) except where a line says none.

**C5 Mercenary** (a physical class, no mana, magic group `""`; the warrior's spell list plus one of its own)

| Spell | Level | Cost | What it does |
|---|---|---|---|
| Break Free | 8 | 10% health, 25 stamina | ends paralysis, roots, slows, poison, bleeding, burning on itself (the warrior's; already data) |
| Frenzy | 12 | 4% health, 25 stamina | blows and shots faster for 10 s (already data) |
| Second Wind | 16 | 40 stamina | heals a fifth of maximum health; long cooldown (the warrior spells' proposal) |
| Pin | 20 | 5% health, 20 stamina | roots one creature 4 s; creatures only |
| **Blood Price** | 32 | 20% health | its own: the next three blows add the health paid, shared among them |

Questions: is Brace (SPELLS 4.6, `warded` 15 s, warrior, gladiator, mercenary) left out as 4.7 says? Is Blood Price's cost right?

**Owner, 2026-12-04: yes to C5 as drafted, and add Brace** (level 26, 30 stamina, `warded` 15 s). Brace is built for
the three classes SPELLS 4.6 gives it to: warrior, gladiator and mercenary. Blood Price stays at 20% health.

**C3 Monk** (half-fighter's mana, unarmed; its own spells are wards and a cure; common ladder of the half-fighters)

| Spell | M | Cost | What it does |
|---|---|---|---|
| **Spirit Tether** | 80 | 25% mana | for 20 s, half the damage a chosen friend takes falls on the monk instead |
| **Iron Poise** | 100 | 45% mana | `warded` strongly, 20 s |
| **Clear Mind** | 100 | 80 mana | ends every harmful effect on itself but stone |

Left for later (SPELLS 4.7): Inner Flame (a bolt), Stillness, Vigour. Its machinery is the `disarmed` effect and the unarmed blow (C3
above): the owner's yes on three spells plus that.

**Owner, 2026-12-04: yes to C3 as drafted** (Spirit Tether, Iron Poise, Clear Mind, with the `disarmed` effect and the
unarmed blow). Built after C5.

**C4 Necromancer** (a caster's mana, `dagger` family; withering is its machinery, summons come with SPELLS S6)

| Spell | M | Cost | What it does |
|---|---|---|---|
| **Wither** | 50 | 40 mana | `withered` 10 s on one target: healing it receives is halved |
| **Raise Bones** | 60 | 30% mana | a skeleton fights for it for 2 min; one at a time; refused on safe ground |
| **Deep Venom** | 75 | 70 mana | a stronger poison, 10 s |

Left for later: Swarm, Grave Flame, Raise the Fallen, Malison. Question: the skeleton's strength (a creature template; level and health
by the necromancer's level) and whether it may follow into another zone (proposed: no, it ends).

**Owner, 2026-12-04:** the skeleton does not follow into another zone; it ends there. Its level and health grow
with the necromancer's level. **Yes to C4 as drafted** (Wither, Raise Bones, Deep Venom). Built after C3.

**C6 Bard** (cleric-like mana and health; songs are kept up and cost mana each second; needs teams and instruments, ITEMS I9)

| Spell | M | Cost | What it does |
|---|---|---|---|
| **Chorus of Hope** | 40 | 4 mana a second | `renewed` (health regeneration) on the team within 6 tiles |
| **War Verse** | 100 | 6 mana a second | `inspired` (damage up) on the team within 6 tiles |
| **Cradle Song** | 90 | 110 mana | creatures within 3 tiles fall `asleep` 10 s; not bosses |

Left for later: Marching Air, Dirge, Echo. Question: songs need an instrument item (ITEMS I9): bought from a shop, or does the bard sing
bare-handed until I9?

**Owner, 2026-12-04: yes to C6 as drafted, and songs need an instrument.** The bard is built with or after ITEMS I9,
not before.

**Asked of the owner:** yes or no per class (C5, C3, C4, C6), and the answers to the questions under each. A class's build then follows
its section above (tests, balance run, robot), one class at a time.

### C3. Monk

**Read first:** the paralysing blow in `World.try_attack`,
`Combat.paralyse_chance`, `Combat.is_unarmed`, `Data.EFFECTS`.

- `Data.EFFECTS["disarmed"]`: harmful, `"icon"`, blocks `shoot`; and
  where a weapon's numbers are read for a blow, a disarmed character
  uses its unarmed numbers. Three seconds. Creatures: only those whose
  template is marked `"armed": true` (mark the soldiers, bandits,
  skeletons and the like; propose the list).
- `"disarm": true` on the class; `Combat.disarm_chance(e)`: unarmed
  only; base 1%, plus 0.05 per point of Brawling (6% at 100), tunable.
  Rolled after a landed blow, as the paralysis is, and only when the
  dice would be drawn today in the same place (it adds one draw per
  monk's blow; say so in your notes).
- The entry: health above the paladin's, mana as the paladin's,
  `unarmed` 1.0, `evasion` 1.1, `"heal": 1.12`, no shield, role `front`.
- Tests: over 5,000 seeded blows at Brawling 100 the disarms are within
  a fifth of 6%; a disarmed warrior strikes with its fists' numbers and
  a disarmed hunter cannot shoot; a wolf cannot be disarmed; Release and
  Break Free (`docs/AI.md` H2, H3) do **not** end it (it is not a hold).

### C4. Necromancer

- `Data.EFFECTS["withered"]`: harmful; healing received (spells,
  potions, regeneration) is halved. One place computes "healing
  received": make it a function, `World.heal(target, amount, source)`,
  and send every heal through it (the heal branch, potions, the
  healer's service, regeneration, Purify). Add `withered` to Purify's
  `cures` (`docs/AI.md` H2).
- Two spells, proposed first: the poison (applies `poisoned` with a
  power set by level, through `apply_effect`), the curse (applies
  `withered` for 200 ticks). Both are attack spells: they need a
  `"range"`, line of sight and a target the caster may harm, like Spark.
- The entry: as the mage, a little less mana, `"stab"` 0.2, the `dagger`
  family, role `back`.
- Adventurer necromancers: in `fight`, open with the curse on a
  character that has healed in the last 5 seconds, the poison on a
  target above half health, then its damage spell.
- Tests: a withered character healed for 40 gains 20, from a spell and
  from a potion; Purify removes it; the poison ticks as a creature's
  venom of the same power does; a necromancer with a dagger stabs, with
  a staff does not.

### C5. Mercenary

**Read first:** `World.try_attack` from the hit roll to `_damage`; the
throwing code (search `THROW_`).

- `"sweep": true` on the class. After a blow lands with a weapon of
  family `axe` (and after a throw lands), for each creature (kind `npc`,
  not a townsperson, that the mercenary may harm) within 2 tiles of the
  one struck: `_damage(c, maxi(1, dmg / 3), e)`. Never a character. No
  hit roll, no on-hit effects, no skill practice for the extra targets.
  Use `Senses.near` (`docs/AI.md` A1) if it exists, else a loop.
- The entry: health as the paladin's, no mana, `attack` 0.95,
  `damage` 1.0, a slower `attack_delay` (18), `"throw"` the best,
  role `front`; starts with an axe and throwing weapons.
- Add `break_free` and `frenzy` (`docs/AI.md` H3) to its spells: the
  owner made it a warrior class.
- Tests: an axe blow on one of three wolves standing together hurts all
  three, the others by a third; with a sword, only one; a character
  standing beside the wolf is not hurt; the wolves struck all gain
  threat on the mercenary; a kill made by the sweep pays experience and
  loot as any kill.
- Balance: it will clear groups faster than the warrior. Report hunting
  speed against packs of three and five, and single-target numbers
  against PLAN 5.10.

### C6. Bard

**Needs** teams (`docs/AI.md` T1) for `Group.mates`.

- Spells with `"song": true`: `try_cast` starts it instead of resolving
  it: `e.song = id` (saved); casting it again stops it. Each second
  (`tick % 20 == 0`, in `_step_zone` beside regeneration) a singing bard
  pays `mana_per_second` or the song ends; it also ends on `paralysed`,
  `dazed`, `stone`, death and zone change.
- A song's bonus is an effect (`Data.EFFECTS`, not harmful) kept on the
  bard and on each teammate within 6 tiles, refreshed each second for 30
  ticks, so it fades a moment after they part. Bonuses use keys the
  rules already read (`haste`, a stamina gain, `magic_resist`), or new
  ones applied in one place each; list them when chosen.
- The paralysing blow: `"paralyse": true` and a class scale,
  `"paralyse_scale": 0.1`, multiplied in `Combat.paralyse_chance`.
- The entry: `"shield": 1.2`, `unarmed` 0.8, mana and health as the
  cleric's, `"heal": 1.08`, role `back`.
- Adventurer bards sing the song that fits (in a fight: the fighting
  one; resting: the restful one) and stop out of mana.
- The view: a note over a singing bard, the effect's icon on those it
  reaches.
- Tests: the song costs mana each second and stops at none; a teammate
  5 tiles away has the effect and one 8 tiles away loses it within 2
  seconds; a stranger of the same side beside the bard does not get it;
  a paralysed bard stops singing; a second song replaces the first; the
  song survives a save round trip.

### C7. Druid

The largest. Propose the shapes (which beasts, their numbers, which
amulet keeps each) before building.

- `Data.SHAPES`: for each shape its `name`, `look` (a creature's
  sprite), `ticks`, and the numbers it sets while worn: `attack_delay`,
  `min_hit`, `max_hit`, `armor`, `move_delay`, a health bonus, and
  `"token"` (an amulet's id).
- Spells with `"shape": "<id>"`: sets `e.shape = id`,
  `e.shape_until = tick + ticks` (saved). Casting it again ends it.
- While in a shape: `try_cast` (except the shape spell itself) and
  `try_shoot` refuse ("Not in this shape."); the numbers above replace
  the character's own **wherever they are read**, through one function
  each in `Combat` (do not write the shape's numbers onto the entity:
  ending the shape must need no undoing); the view draws `look`.
- At `shape_until`: if the worn amulet is the shape's token and the
  druid has half the spell's mana, pay it and renew; else end.
- It ends on death. It is kept across zones and saves.
- The health bonus: added to `max_hp` through the same kind of function;
  on ending, `hp` is capped to the true maximum.
- Adventurer druids take a shape when a fight starts and they have the
  mana; heal by H1's reflex only out of a shape.
- Tests: in the bear's shape the druid has the shape's armour and
  cannot cast or shoot; when it ends every number is exactly what it
  was; with the token worn and mana enough it renews at half cost, with
  no token it ends; dying ends it; a save round trip keeps it; the
  robot takes a shape and checks the sprite changed.

---

## 5. The owner's answers, and what is still open

**Answered (2026-11-30):**

1. **All of ImperiumAO's classes**, but **no thief** ("remove
   thieves") **and no rogue** ("remove rogue class"): the seven are to
   be built; nothing steals; the rogue is removed (2.4, step C0c).
2. **The mercenary is a warrior class**: Break Free and Frenzy.
3. **Spells get their own plan file**, on IAO's pattern:
   `docs/SPELLS.md`.
4. **The necromancer raises skeletons**, "if we can": `docs/SPELLS.md`
   S6.
5. **The bard has songs and instruments**; instruments put creatures to
   sleep: `docs/ITEMS.md` 3.10 and I9.
6. **The assassin has mana, like a paladin**, by IAO's balance: 2.3 and
   step C0b.

**Answered (2026-12-03):**

7. **Remove the wanderer** (step C0d), and **do not build the berserker,
   the priest or the druid.** Seven classes remain, four are to build.
8. **Order:** mercenary, monk, necromancer, bard.
9. **Army gear** for the new classes: the nearest existing kind; each may
   have crafted top gear, with little time on shop items.

**Still open:**

1. (Settled: the owner has no rogue; rogue adventurers in old saves
   become assassins.)
2. What an old saved wanderer becomes (C0d; the warrior proposed).

---

## Sources

- [ImperiumAO manual, classes](https://manual.imperiumao.com.ar/clases):
  the index and the fifteen class pages (`/clases/berserker`,
  `/mercenario`, `/druida`, `/bardo`, `/monje`, `/sacerdote`,
  `/nigromante`, `/ladron` and the eight we already have), read
  2026-11-30. Structure only: roles, what makes each class itself, which
  families it uses. No names of items or spells, and no numbers, are
  taken from it.
