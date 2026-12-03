# Items: who can use what, and where it comes from

Written 2026-11-30 as a plan; steps I1 to I8 are built since (see "Where
it stands" below). This file is the
whole itemization plan and stands alone. Sections 1 to 4 are the analysis
and the design, section 5 is step-by-step orders for whoever builds it,
section 6 the questions only the owner can answer.

Owner (2026-11-30): "We need to think about the itemization: per class,
level restriction, items that can only be dropped by chance from some
creatures, items that can only be forged. Check ImperiumAO."

Read with `docs/PLAN.md` 2 (everything in the game is original: take
structure from the genre, never names, lists or numbers), 3.3 (content is
data) and 7.3 (trades), and `docs/CREATURES.md` 3.4 (drops).

## Where it stands (2026-12-03)

**Planned (owner, 2026-12-03, `docs/TWEAKS.md` R5):** a new level-1 **Cloth
robe** (robe family, plain line, sold on the Isle; art by the `gear-art`
skill), and every class's starting `"equipment"` becomes a kit: weapon,
body piece, Leather cap, Wooden shield where the class and weapon allow.
Adventurers fall back to the kit when no shop piece fits their level.

**Done** (all in `main`):

- I1 Families: `5477cd78` (I1a), `a80ac1e4` (I1b), `0f40b0e4` (I1c, the
  class table of 3.3).
- I2 Sources: `ca988613`.
- I3 Drops put right and I5 Found gear, together: `ee162de1`.
- I4 The fine line: `04302aa8`.
- I6 Jewellery: `fac339fa`; its icons `2fc739fa`.
- I7 The magician and scrolls: `57967cdb`.
- I8 The Warding Knot: `fba5ee57`; its icon `31b8fa08`.
- I0 (the item report tool) was never built: the steps went ahead
  without it.

**Next steps**, in order:

(CLASSES C0b and C0c, the assassin's mana and the rogue removed, are in
`main` since 92802928; the rogue left the scrolls' `"classes"` and the starting
kits.)

1. Drops for the new places of `docs/MAPS.md` 11.6 (the Gutter King,
   Old Nettle, sewer rat, vault guard, bog hag) and of the second set,
   MAPS 13 (the Wreckers' Cave, the Shoal Isles, the Coiled Temple: nine
   creatures with placeholder drops, in main since c0a9747d). Waits on
   the owner's two choices below.
2. I9 Instruments. Waits on `docs/CLASSES.md` C6 (the bard) for its
   bard part; the rest (the pipe, sleep, the Music skill) could go
   first if the owner wants.
3. Each new class (CLASSES C1 to C7) brings its starting kit and its
   scrolls into the items: checked by `test_classes`, no step here.
4. I0, only if a later step needs the report.

**Open questions for the owner:**

1. The new bosses' own pieces: **jewels** (within today's rules: the
   Gutter Crown, the Hag's Charm) or a **second gear signature** of
   their family (a crown-like helm, a shawl: a rule change)?
   (`docs/MAPS.md` 11.6.) The same choice decides the Lamplighter's
   (level 30: a lantern charm) and the Coiled Queen's (level 36: her
   jewel) (MAPS 13). Both also drop the abyssal pearl, an existing
   material (the Leviathan's; masterwork bow and leathers), and the Queen
   sheds scales as a common material.
2. Old Nettle's herbs: **witch's herbs**, a new material with a new
   alchemy recipe, or the **existing herbs** (bluebell, sunroot)?
3. Instruments: build I9 in two parts (sleep now, the bard's part with
   C6), or wait and build it whole with the bard?
4. Art for the gear still to come (I9's instruments, the new classes'
   kits): drawn by the Gear art line as before, one item per run, with
   the owner's yes on each sample?

---

## 1. What exists today

Measured from `sim/data.gd` on 2026-11-30 with a script (step I0 turns it
into a tool; the tables move fast, so re-run it before building).

- **119 items**: 58 are army gear (Dawn Guard and Ember Host, by rank),
  47 are other gear, 14 are potions, tools, ammunition and materials.
- **Four slots** (`Data.SLOTS`): weapon, shield, helmet, armour.
- **Who may use an item**: a `"forbidden"` list of classes on the item
  (`Combat.can_use`), plus one special rule for the assassin
  (`Data.CLASSES["assassin"]["gear"]`: stabbing weapons only, no shield,
  a short list of armours and helmets by id).
- **Level**: an optional `"level"` on the item; `World.equip` refuses
  below it. Army gear also needs the army and the rank
  (`Combat.army_allows`).
- **Five trades** exist (`Data.TRADES`: smithing, carpentry, tailoring,
  alchemy, cooking), each recipe naming its trade, materials and skill.
- **Drops**: each creature has `"drops": [[item, chance], ...]`, rolled
  independently on its death. The bestiary shows them with their chances.
- **Death**: out of town you drop everything that is not `"permanent"`.

### 1.1 What is wrong with it

1. **Every piece of gear is sold in a shop.** All 47 non-army pieces are
   on some merchant's list. There is no item you must find, and no item
   you must make: every forged piece is also for sale. Hunting and
   crafting give nothing gold cannot.
2. **Drops are shop gear, and often the wrong gear.** The level 54 dragon
   and the level 55 leviathan drop level 12 plate armour at 80%. A level
   45 banshee drops a level 6 circlet. No creature drops anything that is
   only its own.
3. **Gear stops at level 38.** The level cap is 50. Above 38 there is
   only army gear (levels 45 and 50), so a character who serves no army
   has nothing to earn for twelve levels.
4. **The ladder has holes.** By family and level band:

| Family | 1-8 | 10-15 | 20-25 | 30 | 35-38 | 45 |
|---|---|---|---|---|---|---|
| Sword | 2 | 1 | 1 | - | 1 | - |
| Axe | 1 | - | 1 | - | 1 | - |
| Mace | 1 | - | 1 | - | 1 | - |
| Dagger and blades | 2 | - | 1 | - | 1 | - |
| Knuckles | 3 | 1 | 1 | - | 1 | - |
| Staff | 1 | - | 1 | - | 1 | - |
| Bow | 2 | - | 1 | - | 1 | - |
| Plate | - | 1 | 1 | - | 1 | - |
| Mail | 1 | - | 1 | - | - | - |
| Leather | 1 | - | 1 | - | 1 | - |
| Robe | 1 | - | 1 | - | 1 | - |
| Helm | 1 | - | 1 | - | - | - |
| Cap | 1 | - | - | - | - | - |
| Circlet | 1 | - | - | 1 | - | - |
| Shield | 2 | - | 1 | - | - | - |

5. **Class rules are written item by item.** Nineteen items carry their
   own forbidden list. They disagree with each other (the iron sword
   forbids the mage; the steel sword forbids the mage and the cleric),
   and a new class means editing every list. The assassin's armour is a
   list of item ids, so a new leather armour is not wearable by the
   assassin until someone remembers to add it.
6. **No jewellery.** No ring, no amulet: nothing small and rare to find.

---

## 2. What ImperiumAO does

Structure only (PLAN ground rule 1). From its public manual, read
2026-11-30; it has no chapter on items, so this is put together from its
pages on classes, crafts, factions, combat and creatures.

- **Families, not lists.** A class may use whole families of gear
  (swords, axes, daggers, staffs, bows, knuckles; robes or armour). Its
  class pages count how many of each family a class may use. There are
  two body-armour tracks, robe and armour, and every class ends up with
  about the same number of usable pieces.
- **A minimum level on every piece**, in bands: starter, 15, 22, 30, 35,
  40, 45, under a level cap of 50. Race never restricts gear.
- **The source changes with the band.** Low gear is sold. The 35 and 40
  bands are **crafted**, at a fixed cost per piece in ingots and gold.
  The 45 band comes **only from bosses**. Army gear sits beside it: bound
  to the rank, never dropped, a little stronger in attack and weaker in
  defence.
- **Each trade makes its own things.** Armour smith: armour, helmets,
  shields. Weapon smith: blades, axes, knuckles. Carpenter: staffs, bows,
  arrows. Tailor: robes, hats and light armours, from hides and silk that
  only creatures drop. Alchemist: potions.
- **Drop tables are "a common material and a rare prize".** A common
  creature drops crafting material often and one or two pieces of gear at
  well under 1%. A dungeon boss drops pieces of its own at 5 to 7%. A
  world boss drops materials always and a top armour at 5%.
- **Spells are items too**: scrolls bought from a magic master, by class
  and Magic skill, consumed when learned. (Our Scroll of Release in
  `docs/AI.md` H2 already works this way.)
- **Jewellery**: a ring slot and an amulet slot.
- **Death insurance**: a pendant, crafted at great cost or dropped by
  bosses, that saves everything once and breaks.

Its drop chances are for a server of thousands of players; ours must be
far kinder, because one player does all the killing.

Sources are at the end.

---

## 3. The design

### 3.1 Five rules

1. **Every item has one source, and only one**, written on it and
   enforced by a test: sold, crafted, dropped, army, quest, or starting
   kit. A sold piece is never crafted or dropped; a crafted piece is
   never sold or dropped; a dropped piece is never sold or crafted
   (owner, 2026-11-30). They are three different sets of things, each
   with its own names and its own look.
2. **At the same level, how you got it tells how good it is.** A
   merchant sells a plain piece for every level up to 40. A crafted
   piece of that level is better. A dropped one is better still, and
   rare. Above 40, nothing is sold or made: the best must be found.
3. **A class uses families, not items.** One table says which families
   each class may use.
4. **Every class has something to wear in every slot it may use at every
   tier.** A test fails when a hole opens.
5. **A creature's best drop is its own.** Each creature family has one
   piece that comes from nowhere else.

### 3.2 Three lines of gear

Owner (2026-11-30): "there can be gear sold for levels 30 to 40, but
there should be drops and crafted items for those same levels that may
be better." "Crafted items must be different than the sold ones,
therefore why they are better, and will make them have cooler designs
that fit the atmosphere of the game." "Of course drop gear needs to be
different to sold or crafted gear."

| Line | Where it comes from | How good | How it looks |
|---|---|---|---|
| **Plain** | merchants only | the baseline for its level | simple, workmanlike: what a town smith keeps on the rack |
| **Fine** | crafted only (smith, carpenter, tailor) | better than plain at the same level | its own design: richer, made to order, in the game's own style (PLAN 2: near-black, one warm brass accent, darker and richer) |
| **Signature** | dropped only, each by one creature family | better than fine at the same level, and rare | its own design, marked by the creature it came from: bone, scale, frost, ash |
| **Boss** | dropped only, by bosses, level 45 | the best there is | the most striking in the game |

No piece is in two lines. Each has its own name, numbers, icon and look
on the character.

| Tier | Level | Plain (sold) | Fine (crafted) | Signature (dropped) |
|---|---|---|---|---|
| 1 | 1-8 | yes | - | yes |
| 2 | 10-15 | yes | yes | yes |
| 3 | 20-25 | yes | yes | yes |
| 4 | 30 | yes | yes | yes |
| 5 | 35-40 | yes | yes, each needing a material only a creature drops | yes |
| 6 | 45 | - | - | boss gear only |
| Army | 45, 50 | by rank in an army (exists, unchanged) | | |

How much better, as a first guess: in its main number (damage range,
defence range, spell bonus) a **fine** piece stands half-way to the
plain piece of the next tier; a **signature** piece equals the plain
piece of the next tier and carries a trait of its own (3.5). So a
level 30 signature sword is as strong as the level 35 sword a merchant
sells, five levels early.

**Lesser creatures drop gear too** (owner, 2026-11-30: "lesser
creatures can drop drop gear, that is better than the shop gear or
craft gear for their level"). Signatures start at tier 1: a rat or a
wolf has its own rare piece, better than anything a low-level character
can buy or have made.

Gold buys a full plain outfit at every level up to 40. What gold cannot
buy is the better one.

**What this does to today's game.** Today the smith and the other
artisans make the very pieces the merchants sell. Under the rule above
each such piece must be one or the other. The plan: they **stay sold**
(they are the plain line) and **their recipes are retired**; the
artisans get the fine line to make instead, from tier 2 up, so each
trade still has something to make at every skill. Tier 1 has no fine
line: the first thing the smith teaches you to forge becomes the first
fine piece (level 10).

### 3.3 Families and classes

Each piece of gear gets a `"family"`. A class lists the families it may
use. `"forbidden"` lists and the assassin's id lists go away.

| Slot | Families |
|---|---|
| Weapon | `sword`, `axe`, `mace`, `dagger` (stabbing blades), `knuckles`, `staff`, `bow` |
| Armour | `plate`, `mail`, `leather`, `robe` |
| Helmet | `helm`, `cap`, `circlet` |
| Shield | `shield` (light), `great_shield` (heavy) |
| Ring, amulet (3.6) | `ring`, `amulet`: open to every class |

**Big weapons and shields (owner, 2026-12-01).** A weapon marked
`"two_handed": true` may be carried only with a **light** shield (the
`shield` family: bucklers, small round shields, a caster's book), never
with a `great_shield`. This is how ImperiumAO does it: its big sword goes
with its small "arcane" shield, not with its tower shield. It applies to:

- greatswords, great axes and double axes, halberds and other polearms,
  great hammers;
- **every bow**;
- staves (a caster's off-hand piece counts as a light shield).

One-handed weapons go with any shield the class may use. Equipping a
two-handed weapon while a great shield is worn takes the shield off (it
goes to the bag, or the weapon is refused if the bag is full); equipping a
great shield while a two-handed weapon is held is refused with a line
saying why. A class that may not use light shields at all simply carries
none with a big weapon. Tests: each of those cases; an adventurer's
starting kit never breaks the rule.

**What ImperiumAO does, class by class** (owner asked for its table;
read from the fifteen class pages of its manual on 2026-11-30). It has
four melee families of twenty weapons each (sword, axe, dagger, staff),
bows, knuckles, two body tracks (armour, robe) and two head tracks (helm,
hat). Counts are "usable of total".

| IAO class | Melee | Bows | Knuckles | Body | Head | Shields |
|---|---|---|---|---|---|---|
| Warrior | sword, axe, dagger | - | - | armour | helm | 11 of 11 |
| Berserker | sword, axe, dagger | - | - | armour | helm | 8 |
| Mercenary | axe, dagger | - | - | armour | helm | 11 |
| Paladin | sword, dagger | - | - | armour | helm | 11 |
| Cleric | sword, dagger | - | - | armour **and** robe (29 of 39) | helm **and** hat (16 of 18) | 11 |
| Gladiator | dagger | - | all | armour | helm | 10 |
| Hunter | dagger | all | - | armour | helm | 10 |
| Assassin | dagger | - | - | armour, plus two stealth armours | helm | 11 |
| Mage | staff, dagger | - | - | robe | hat | 1 (a trinket, not a shield) |
| Priest | staff, dagger | - | - | robe | hat | 1 |
| Necromancer | staff, dagger | - | - | robe | helm **and** hat | 10 |
| Druid | staff, dagger | all | - | robe | hat | 8 |
| Bard | dagger | - | all | robe | hat | 8 |
| Monk | dagger | - | all | robe | hat | 1 |

What to take from it:

- **Daggers are everyone's.** The other melee families are a class's
  identity: one or two each. (Stabbing is strong only for the assassin
  and the necromancer, so a dagger in other hands is a weak weapon.)
- **Bows and knuckles are all or nothing**: a class has every one or
  none.
- **Two body tracks and two head tracks.** Fighters wear armour and
  helms, casters robes and hats. Only the cleric wears both.
- **Shields separate the classes within a track**: the pure casters
  carry none.
- **Rings and amulets are nearly open** (6 to 9 rings of 11, 12 amulets
  of 20 for everyone; the druid alone uses all the amulets).

**Our table, on that pattern.** We have families IAO does not: the
`mace` (the cleric's and paladin's weapon against the undead), and three
weights of armour (`plate`, `mail`, `leather`) where IAO has one. The
plain `knife` is everyone's; the stabbing `dagger` is not.

| Class | Weapons | Armour | Helmet | Shield |
|---|---|---|---|---|
| Warrior | sword, axe, knife | plate, mail, leather | helm, cap | both |
| Paladin | sword, mace, knife | plate, mail, leather | helm, cap | both |
| Gladiator | knuckles, knife | mail, leather | helm, cap | none |
| Hunter | bow, knife | mail, leather | helm, cap | light |
| Assassin | dagger, knife | leather | cap, circlet | none |
| Cleric | mace, staff, knife | mail, leather, robe | helm, cap, circlet | both |
| Mage | staff, knife | robe | cap, circlet | none |
| Wanderer | sword, mace, staff, bow, knife | mail, leather, robe | helm, cap, circlet | light |
| *Berserker* | sword, axe, knife | mail, leather | helm, cap | light |
| *Mercenary* | axe, thrown, knife | plate, mail, leather | helm, cap | both |
| *Druid* | staff, bow, knife | robe, leather | cap, circlet | light |
| *Bard* | knuckles, knife | robe, leather | cap, circlet | both |
| *Monk* | knuckles, knife | robe, leather | cap, circlet | none |
| *Priest* | staff, knife | robe | cap, circlet | none |
| *Necromancer* | staff, dagger, knife | robe | cap, circlet | light |

The seven in italics are the classes still to be added; they are
designed in `docs/CLASSES.md`. `thrown` is a family for thrown weapons
(throwing already exists in the rules).

**What this takes away from today** (the forbidden lists are looser than
this; each line needs the owner's yes, open question 2):

- Warrior and paladin: no bows, no knuckles. Warrior: no maces.
  Paladin: no axes.
- Gladiator: no swords, axes or maces (it fights with its fists, as its
  paralysing blows need), and no wooden shield.
- Hunter: no swords, no knuckles.
- Cleric: no knuckles, no iron sword.
- Mage: no knuckles, no leather.
- The wanderer (the unspecialised start) keeps a wide choice but loses
  plate, axes, knuckles, stabbing daggers and heavy shields.

**Where we knowingly differ from IAO**: its gladiator, hunter and
assassin wear full armour and carry shields; ours stay lighter, because
our melee balance targets (PLAN 5.10) were tuned that way. Say if you
want IAO's version.

Step I1 builds the mechanism with **today's rules unchanged** first, and
switches to this table as a second, separate change, so anything that
breaks is easy to see.

### 3.4 What each trade makes

Trades exist. This fixes who makes which family, so every family has a
maker for the fine line:

| Trade | Makes | From |
|---|---|---|
| Smithing | sword, axe, mace, dagger, knuckles; plate, mail; helm; shields; rings and amulets | ore (bronze, silver, gold, iron) |
| Carpentry | staff, bow, arrows | wood |
| Tailoring | robe, leather, cap, circlet | hide, silk |

**Rare materials** (new, drop-only, no use but crafting): each fine
recipe of level 35 to 40 needs one, from a creature of level 30 or more. Five or six in
all, each shared by a few recipes and dropped by one or two creature
families at a fair chance (10 to 25%). This is what makes "can only be
forged" also mean "you had to go and hunt for it".

### 3.5 Drops

A creature's table has up to three kinds of entry. **Creatures never
drop a piece a merchant sells or an artisan makes** (owner,
2026-11-30):

| Kind | What | Chance (first guess) |
|---|---|---|
| Common | A crafting material, a potion | 10-50% |
| **Signature** | A piece that drops from this family and nowhere else | 0.5% common creature, 3% mini-boss |
| **Tier 6** | The best gear of all, from bosses only | 4% for each piece on a boss's table |

Rules, each a test:

- No creature drops a `shop` or `craft` piece of gear. (Today nearly
  every creature drops shop gear: those entries go; a creature that
  loses its only gear drop gets a material or its signature instead.)
- A signature's level is within 10 below the level of the creature that
  drops it, and creatures of every level have one, the weakest
  included.
- Every signature and every tier 6 piece is in at least one creature's
  table and in no shop and no recipe.
- Each of the eight bosses has two or three tier 6 pieces on its table,
  each rolled on its own, and always drops a rare material.
- **The best gear is rare on purpose** (owner, 2026-11-30: "the drops on
  really good items should be low, so you need to try a lot"). There is
  no guaranteed drop after so many kills. With three pieces at 4%, a
  boss gives something about one kill in nine, and a given piece about
  one kill in twenty-five; a common creature gives its signature about
  once in two hundred kills.
- The bestiary lists a creature's signature as "???" until it first
  drops, with its chance, so you know there is something to try for.

A **signature piece** is of its creature's level band and equals the
plain piece of the next tier in its main number (so it beats both the
plain and the fine piece of its own level), with one trait of its own taken from what exists
(`stab`, `bane`, `magic_resist`, `evasion`, `spell_bonus`) or, later, an
effect on hit. About twenty in all: one per creature family.

### 3.6 Jewellery

Owner (2026-11-30): "we can have them to enhance some attributes."

Two new slots, `ring` and `amulet`, open to every class (IAO keeps them
nearly open too). Each raises one or two of the five attributes
(`Data.ATTRIBUTES`: strength, agility, intelligence, constitution,
charisma) by a point or two; the best also carry magic resistance. About
five rings and five amulets: the plain ones crafted by the smith from
silver and gold, the best dropped as signatures. Built late (step I6):
it adds interface work.

### 3.7 Things that stay as they are

- Level requirements (`"level"`, `World.equip`).
- Army gear and its rules.
- Death: you drop what is not permanent, found gear included (owner:
  "everything drops for now"). 3.8 adds the one way to insure it.
- Selling: merchants buy anything not marked `no_sell` at half price,
  signature and tier 6 pieces included.
- Adventurers wear what their level and wealth allow
  (`Adventurers._choose_gear`): sold gear for most; crafted gear for the
  rich; a signature piece for one in twenty of level 20 or more, so
  that killing a dangerous adventurer can pay as a boss does.

### 3.8 The item that saves everything once

Owner (2026-11-30): "have an expensive item that saves everything and
breaks."

- One item, carried in the bag (it takes no slot). Proposed name: the
  **Warding Knot**. If you die where you would drop your things and you
  carry one, **nothing drops** and one Knot is destroyed.
- Sold only by the magician (3.9), at a price that hurts: first guess
  the cost of a full tier 3 outfit (about 5,000 gold; tunable). Not
  crafted, not dropped.
- It cannot be banked around: it only works from the bag, and like
  everything in the bag it would drop too, were it not what saves you.
- Adventurers do not carry it: their bags must stay worth winning.
- The death message says the Knot broke. The side panel shows a small
  mark while you carry one.

### 3.9 Spells are bought from a magician

Owner (2026-11-30): "magic or semi-magic classes should have a small
damage spell to use and earn magic skills, but the rest is sold at a
magician in cities."

- **Every class with mana starts knowing one small damage spell** and
  nothing else. Today that is Spark, which the mage, cleric and wanderer
  have; the paladin gains it (it starts with only Mend today, and so
  cannot train Magic by fighting), and the assassin with its new mana.
- **Every other spell is a scroll**, bought from a new townsperson, the
  **magician**, in each city: Mend, Firebolt, Greater Mend, and the
  cures and Release of `docs/AI.md` H2. Reading it teaches the spell and
  uses up the scroll.
- A scroll says **which classes may learn it and what Magic skill it
  asks** (warrior spells ask a level). The magician shows only the
  scrolls your class may learn, with the price and the gate.
- This is the "learned spells" mechanism already planned in
  `docs/AI.md` H2 (`Entity.learned`, `World.knows`, the Scroll of
  Release). Build that first; this step moves the class's other spells
  onto it.
- **Which class learns which spell, its gate, cost and price** are in
  `docs/SPELLS.md`: a common ladder for every class with mana, three
  groups, and each class's own signatures.
- **A character made before this** keeps every spell its class and
  level gave it (they are written into `learned` when the save loads).
- **Adventurers** know every spell their class may learn at their
  level; they do not shop for scrolls.
- The warrior's Break Free and Frenzy (`docs/AI.md` H3) come with the
  class and level, not from the magician, unless the owner prefers
  otherwise (open question 5).

### 3.10 Instruments

Owner (2026-11-30): "also instruments to play, that can sleep
creatures." The pattern is ImperiumAO's; the numbers are ours.

- **Anyone may play one.** An instrument is an item used from the bag or
  a quick slot; it takes no gear slot. Four of them, each better than
  the last: a pipe, a drum, a horn, a lute (common words; proposed
  names). **Made by the carpenter** from wood and gold, crafted only.
- **A new skill, Music** (0 to 100, rising with use, capped by level
  like every skill). The better instruments ask a Music of their own.
- **Playing**: costs stamina, then the instrument rests a while. Each
  play either comes off or does not, on one roll: when it does, **every
  creature within its circle falls asleep**; when it does not, none. More
  Music means it comes off more often and the circle is wider.
- **Asleep** (a new effect, `docs/SPELLS.md` 3.5): the creature does
  nothing; **any damage wakes it**. Creatures only, never characters,
  never bosses. So an instrument is for getting out of trouble, or for
  fighting a pack one at a time.

| Instrument | Music needed | Circle | Comes off | Sleeps | Rests |
|---|---|---|---|---|---|
| Pipe | 0 | 3 to 5 tiles | 50 to 90% | 10 s | 60 s |
| Drum | 15 | 3 to 6 | 45 to 88% | 12 s | 50 s |
| Horn | 30 | 4 to 7 | 40 to 86% | 15 s | 40 s |
| Lute | 50 | 4 to 8 | 35 to 85% | 18 s | 30 s |

  (First guesses. The low end of each range is at the Music it asks,
  the high end at Music 100.)
- **The bard's inspiration** (`docs/CLASSES.md`): when a bard's play
  comes off, the bard and every teammate in the circle are `inspired`
  for 60 seconds: a little more damage to creatures and a little less
  from them, more with a better instrument (4% for the pipe to 8% for
  the lute). A play that fails takes it away.
- Adventurers: a bard plays when three or more creatures are on its
  team; anyone carrying one plays it when fleeing.

---

## 4. Targets

| | Today | After |
|---|---|---|
| Gear gold can buy | all of it | the plain line, to level 40 |
| Gear that must be crafted | none | the fine line at levels 10 to 40 (about 60 pieces), each its own design |
| Pieces that are both sold and crafted, or sold and dropped | nearly all | none |
| Gear that must be found | none | signatures at every tier from 2, and all of tier 6 (about 35 pieces), rare |
| Spells | given by the class | one to start, the rest bought as scrolls |
| Highest non-army gear | level 38 | level 45 |
| Holes in the ladder | 40 of 90 cells | none a class needs |
| A new class | edit 19 item lists | one row in a table |

---

## 5. Build orders

### 5.0 Rules for whoever builds this

Read `docs/PLAN.md` sections 2, 3.3 and 4 first, and section 6.0 of
`docs/AI.md`: its rules about tests, saves, dice, GDScript and when to
stop and ask apply here unchanged. In addition:

- **Names and numbers are ours.** Do not take an item name, a stat line
  or a drop chance from ImperiumAO or Argentum Online. When a step asks
  for new items, write the list with names and numbers into this file
  under the step, and **get the owner's yes before making art or code**.
- **New numbers come from neighbours.** A new piece's main number
  (damage range, defence range, spell bonus) lies between the same
  family's pieces of the tiers below and above; where there is no tier
  above, continue the family's last step. Then run
  `tools/balance.gd` and `tools/compare_classes.gd`; if a target of
  PLAN 5.10 breaks, report it, do not retune creatures to compensate.
- **Every item needs art**: an icon, and a look on the character where
  the family has one (`tools/make_art.py`, then re-import). A missing
  icon fails `test_roster`.
- The tables in `sim/data.gd` are being edited by other work. Re-run the
  item report (I0) before each step and work from its output, not from
  the numbers in section 1.

### 5.1 Order

| # | Step | Changes play? | Needs |
|---|---|---|---|
| 1 | I0 Item report tool | no | - |
| 2 | I1 Families | no at first; then the confirmed table of 3.3 | I0 |
| 3 | I2 Sources and their tests | no | I1 |
| 4 | I3 Drops put right | yes | I2 |
| 5 | I4 The fine line (crafted, levels 10 to 40) | yes | I2 |
| 6 | I5 Found gear (signatures, tier 6) | yes | I3 |
| 7 | I6 Jewellery | yes | I2 |
| 8 | I7 The magician and scrolls | yes | `docs/AI.md` H2 |
| 9 | I8 The Warding Knot | yes | I7 (the magician sells it) |
| 10 | I9 Instruments | yes | carpentry (exists); `docs/CLASSES.md` C6 for the bard's part |

### I0. Item report

`tools/item_report.gd` (`extends SceneTree`, headless, ends with `quit()`):
prints one line per non-army item with slot, family (after I1), level,
price, sources (in a shop list, in a recipe, in a creature's drops with
the creature and its level, in a class's starting kit, a quest's reward),
and the classes that may use it; then the grid of section 1.1 (families
by level band); then, per class and band, the slots with nothing to
wear. Sources are read from `Data.SHOP`, `Data.SHOPS`, `Data.RECIPES`,
`Data.NPCS[...]["drops"]`, `Data.CLASSES[...]["inventory"/"equipment"]`
and `Data.QUESTS[...]["item"]`. Paste its grid into section 1.1 with the
date.

### I1. Families

**Read first:** `Combat.can_use`, `Data.CLASSES`, `test_item_rules`,
`test_classes`, `Adventurers._choose_gear`.

- Add `"family"` to every item with a slot, by the table in 3.3.
- Add to every class `"gear": {"weapon": [...], "armor": [...],
  "helmet": [...], "shield": [...]}` from the table in 3.3 (an empty
  list means none of that slot).
- `Combat.can_use(e, item_id)` becomes: no slot, or not a character:
  true; else the item's family is in the class's list for its slot.
- Remove every `"forbidden"` and the assassin's old `gear` rule.
- `Adventurers._choose_gear` has class rules of its own (hunters take
  only ranged weapons, mages only staffs, gladiators only knuckles):
  keep them, as "preferred family" in the class
  (`"prefers": "bow"`), not as `if` lines.
- **First with today's rules.** Fill each class's lists so that the new
  `can_use` answers exactly as the old one for every class and item: a
  test builds the full grid class × item with both and must find no
  difference. Only then delete the old code.
- **Then the table of 3.3**, as a separate change, once the owner has
  confirmed it: replace the lists, and update the tests that relied on
  the old permissions (list them in your notes). Characters wearing
  something their class may no longer use keep it on until they take it
  off; `World.equip` refuses to put it back. Adventurers are outfitted
  by the new table. Run the balance tools: the gladiator and hunter lose
  nothing they used, but check.
- `test_item_rules`: every geared item has a family that exists; every
  class lists only families that exist; its "forbids a real class" check
  goes.

**Built (2026-12-01), army armour.** With the table of 3.3, army plate fits
only the warrior and the paladin, so each army gained mail and leather
(owner's yes, 2026-12-01), numbered on the army plate's pattern: one step
past the shop's best piece of the family, tier 2 one more on max.
`Data.ARMY_ARMOUR` says which family each class is given: warrior, paladin
plate; mage, cleric robe; wanderer, hunter, gladiator mail; rogue,
assassin leather.

| Id | Name | Def | Evasion | Rank |
|---|---|---|---|---|
| dawn_mail_1 / ember_mail_1 | Dawn Mail / Ember Mail | 6-9 | -4 | 1 |
| dawn_mail_2 / ember_mail_2 | Radiant Mail / Ashen Mail | 6-10 | -4 | 15 |
| dawn_leather_1 / ember_leather_1 | Dawn Leathers / Ember Leathers | 4-6 | +4 | 1 |
| dawn_leather_2 / ember_leather_2 | Radiant Leathers / Ashen Leathers | 4-7 | +4 | 15 |

Level 45 (Dawn Guard) and 50 (Ember Host), permanent, unsold, like the
army plate. No art yet: the Gear art line draws them.

### I2. Sources

- Add `"source"` to every item: `"shop"`, `"craft"`, `"drop"`, `"army"`,
  `"quest"`, `"kit"`, or `"material"` (ore, wood, hide...; these may be
  gathered, dropped and sold freely).
- First pass: label what exists by where it is found today (in a shop
  list: `shop`; else in a recipe: `craft`; else in a class kit: `kit`;
  army: `army`). Nothing moves yet.
- New test `test_item_sources`. The three sets are disjoint:
  - `shop`: in at least one shop list; **no recipe; in no drop table**.
  - `craft`: has a recipe; in no shop list; in no drop table.
  - `drop`: in at least one drop table; in no shop list; no recipe.
  - `army`: has `army` and `rank`; in none of the three.
  - No item in a shop list has a level above 40.
- **These checks fail today** (most gear is both sold and forged, and
  dropped as well). In this step the test only lists and counts the
  offenders, and the count must not grow; I3 clears the drops, I4 the
  recipes, and from then on the test fails on any offender.
- Shop lists: pieces of level 20 and up only in the large towns' lists
  in `Data.SHOPS`; which towns, the owner decides (open question 5).
- Add `"line"` to every geared item: `"plain"`, `"fine"`,
  `"signature"` or `"boss"` (army gear: `"army"`). Everything that
  exists today is `plain`. The test checks `plain` goes with `shop`
  (or `kit`), `fine` with `craft`, `signature` and `boss` with `drop`.

### I3. Drops put right

**Read first:** `Data.NPCS` drops, `World._kill`, the bestiary panel in
`view/main.gd`, `docs/CREATURES.md` 3.4.

- New test `test_drop_rules` with the rules of 3.5.
- Remove every `shop` piece of gear from every drop table. Materials,
  potions, arrows and gold stay. Where a creature is left with nothing
  but gold, give it a material that fits it (propose the list). Bosses
  lose their level 12 plate here and gain their real prizes in I5.
- Until I5 adds the signatures, creatures drop no gear at all: say so
  to the owner before shipping I3 alone, or build I3 and I5 together.
- Tests that expect a creature to drop a shop piece (search the tests
  for `drops`, `leather_armor`, `long_bow`...) must be rewritten around
  a material or, after I5, a signature; list each in your notes.

**Built (2026-12-01, owner's yes).** Every `shop` and
`kit` piece leaves every drop table (the kit's rusty sword too: plain gear
never drops). Creatures that would keep only gold and potions get a
material that fits them; spirits keep potions only.

| Creatures | New drop |
|---|---|
| rat matron | hide 60% |
| bandit, highwayman, deserter | iron ore 20% |
| hedge mage, winter shaman | bluebell 30% |
| smuggler, cutthroat | silk 20% |
| skeleton, ghoul, bone guard, rime skeleton | iron ore 20% |
| bone knight | silver ore 50% |
| catacomb warden | bronze ore 100% |
| tomb mummy | silk 30% (its wrappings) |
| basilisk, elder drake | hide 50% |
| frost giant, ash giant | iron ore 50% |
| siren | raw fish 40% |
| corsair captain | gold ore 50% |
| patrols, raiders, soldiers | iron ore 15% |
| captains | bronze ore 30% |
| generals | silver ore 100% |

### I4. The fine line (crafted, levels 10 to 40)

**Read first:** `Data.RECIPES`, `Data.TRADES`, `World.craft`, the forge
quest in `Data.QUESTS`, the robot's forging pass in `tools/playtest.gd`,
`docs/PLAN.md` 2 (the taste to aim for) and 7.5 (art).

1. **Fill the plain line** where the report (I0) shows a hole a class
   needs: at level 30 almost every family, and the missing mail, helm
   and shield at 35 to 40. Sold, `line` `plain`. Numbers by the
   neighbours rule (5.0). Propose the list first.
2. **The fine line**: for every family, one `fine` piece at each of
   tiers 2 to 5, `source` `craft`, in no shop and no drop table. **Each
   is a new item**: its own id, name, numbers, icon and look. Main
   number: half-way between the plain piece of its level and the plain
   piece of the next tier (at the top, continue the family's last step
   by half). Recipes in the right trade (3.4), with skills that climb
   with the tier (about 10, 30, 45 to 50, 60 to 70) and metals to match
   (iron, bronze, bronze and silver, silver and gold). Propose the list
   (names, numbers, recipes) first.
3. **Their designs.** The owner wants crafted gear to look better than
   shop gear and to fit the game, in ImperiumAO's style of art. How each
   line looks (plain: bare iron and leather; fine: darker metal with
   brass trim; signature: the creature's own matter; boss: a glowing
   accent) is in `docs/ART.md` 3.2, and its step R3 makes the script
   draw a piece from its family, line and colours. Before drawing, write a line of art
   direction per family for each line ("plain sword: a straight iron
   blade, leather grip; fine sword: darker steel, a brass guard, a
   fuller down the blade...") and get the owner's yes. Then
   `tools/make_art.py`: an icon and a worn look for every fine piece.
4. **Retire the recipes of plain pieces**: every recipe whose result is
   a `shop` item is removed. The forge quest and the robot's forging
   pass, which make a plain piece today, are changed to make the
   first fine piece of that trade; trade skills now rise on fine
   pieces.
5. **Rare materials**: five or six new `material` items, each added to
   the drops of one or two creature families of level 30 or more at 10
   to 25%, and one to every level 35 to 40 fine recipe. Propose the
   list (name, creatures, which recipes) first.
6. `test_item_sources` now fails on any offender. Add
   `test_item_ladder`: for every class and every tier, each slot the
   class may use has at least one `plain` piece it can wear, and from
   tier 2 a `fine` piece too. And `test_item_lines`: within a family
   and tier, plain < fine < signature in the main number, and no two
   items of different lines share a name or an icon.
7. Adventurers: `_choose_gear` takes `fine` pieces only for the rich,
   so the roster does not all wear the better line.

**Built (2026-12-01, owner's yes on each part).** Art direction (point 3)
is the Gear art line's: no art keys yet.

*How much better* (open question 3). The shop ladder moves by one point
or none between many tiers, so "half-way to the next tier" rounds onto
the next tier itself. Proposed rule: a fine piece takes the half-way main
number **rounded down**, and when that leaves it level with the shop
piece, one "better made" point instead: +1 melee (swords, daggers,
knuckles, maces), +2 melee (axes), +1 range (bows), +2 spell (staves),
+1 spell and +1 resist (robes), +2 resist (circlets), +1 evasion (armour,
helmets, shields). So in the main number plain ≤ fine ≤ the next tier
(and its signature), and a fine piece always beats the shop piece of its
level.

*1. Filling the shop line* (37 pieces, sold, line plain): every gear
family gets a shop piece at each tier 2 to 5. Numbers by the neighbours
rule (half-way between the tiers either side; at the top, one more
step); caps, light shields and circlets, which have one shop piece today,
on a hand-set ladder. Each is sold in every town that sells its family
now (and in the two free towns).

| Id | Name | Level | Numbers |
|---|---|---|---|
| `broadsword` | Broadsword | 30 | 7-11, melee 10 |
| `bearded_axe` | Bearded axe | 12 | 6-10 |
| `broad_axe` | Broad axe | 30 | 6-11 |
| `flanged_mace` | Flanged mace | 12 | 4-7 |
| `wardens_mace` | Warden's mace | 30 | 5-8, melee 5 |
| `paired_dirks` | Paired dirks | 12 | 5-7, melee 7 |
| `stilettos` | Stilettos | 30 | 5-8, melee 9 |
| `bronze_cestus` | Bronze cestus | 30 | 5-7, melee 8 |
| `yew_staff` | Yew staff | 12 | 1-3, spell 19 |
| `bound_staff` | Bound staff | 30 | 2-3, spell 25 |
| `hunting_bow` | Hunting bow | 12 | 5-8, range 8 |
| `horn_bow` | Horn bow | 30 | 5-9, range 9 |
| `banded_plate` | Banded plate | 30 | def 6-11, evasion -10 |
| `ring_mail` | Ring mail | 12 | def 4-7, evasion -5 |
| `splint_mail` | Splint mail | 30 | def 4-8, evasion -5 |
| `lamellar_mail` | Lamellar mail | 38 | def 4-9, evasion -5 |
| `hardened_leather` | Hardened leather | 12 | def 2-4 |
| `boiled_leather` | Boiled leather | 30 | def 3-5 |
| `cloth_robe` | Cloth robe | 1 | def 0-1, spell 5, resist 3 (TWEAKS R5) |
| `wool_robe` | Wool robe | 12 | def 1-3, spell 13, resist 8 |
| `scholars_robe` | Scholar's robe | 30 | def 2-3, spell 18, resist 11 |
| `nasal_helm` | Nasal helm | 12 | def 3-6 |
| `barred_helm` | Barred helm | 30 | def 3-7 |
| `visored_helm` | Visored helm | 38 | def 3-8 |
| `padded_cap` | Padded cap | 12 | def 1-4 |
| `hide_cap` | Hide cap | 22 | def 2-4 |
| `fur_hood` | Fur hood | 30 | def 2-5 |
| `rangers_hood` | Ranger's hood | 38 | def 3-5 |
| `copper_circlet` | Copper circlet | 12 | def 0-1, resist 14 |
| `bronze_circlet` | Bronze circlet | 22 | def 1-2, resist 16 |
| `gilded_circlet` | Gilded circlet | 38 | def 1-2, resist 20 |
| `iron_buckler` | Iron buckler | 12 | def 1-3 |
| `round_shield` | Round shield | 22 | def 2-3 |
| `steel_buckler` | Steel buckler | 30 | def 2-4 |
| `runed_buckler` | Runed buckler | 38 | def 3-4 |
| `heater_shield` | Heater shield | 12 | def 2-5, evasion -3 |
| `pavise` | Pavise | 30 | def 2-6, evasion -2 |
| `runed_tower_shield` | Runed tower shield | 38 | def 2-7, evasion -2 |

*2. The fine line* (64 pieces, crafted only, line fine): one per gear
family at each tier 2 to 5, the knife excepted. Names by trade and tier:
smith Blackened, Brass-bound, Silver-chased, Masterwork; carpenter
Blackwood, Brass-bound, Silver-inlaid, Masterwork; tailor Dark-dyed,
Brass-stitched, Silver-threaded, Masterwork. Skills 10, 30, 48, 65 (70
for heavy armour at tier 5); the first fine piece of each trade needs
skill 0, so a beginner still has something to train on (blackened
blades, blackwood staff, dark-dyed hood). Metals iron; bronze and iron;
bronze and silver; silver and gold, plus one rare material (I5) at tier 5.

| Id | Name | Level | Numbers | Trade, skill | Needs |
|---|---|---|---|---|---|
| `blackened_sword` | Blackened sword | 10 | 6-10, melee 9 | smithing 10 | iron 8, wood 1 |
| `brass_bound_sword` | Brass-bound sword | 22 | 6-11, melee 10 | smithing 30 | bronze 6, iron 4, wood 1 |
| `silver_chased_sword` | Silver-chased sword | 30 | 7-11, melee 11 | smithing 48 | bronze 4, silver 4, wood 1 |
| `masterwork_sword` | Masterwork sword | 35 | 7-11, melee 11 | smithing 65 | silver 6, gold 2, wood 1, obsidian shard 1 |
| `blackened_axe` | Blackened axe | 12 | 6-10, melee 2 | smithing 10 | iron 8, wood 2 |
| `brass_bound_axe` | Brass-bound axe | 22 | 6-10, melee 2 | smithing 30 | bronze 6, iron 4, wood 2 |
| `silver_chased_axe` | Silver-chased axe | 30 | 6-11, melee 2 | smithing 48 | bronze 4, silver 4, wood 2 |
| `masterwork_axe` | Masterwork axe | 35 | 6-11, melee 2 | smithing 65 | silver 6, gold 2, wood 2, obsidian shard 1 |
| `blackened_mace` | Blackened mace | 12 | 4-7, melee 1 | smithing 10 | iron 8, wood 1 |
| `brass_bound_mace` | Brass-bound mace | 22 | 4-7, melee 5 | smithing 30 | bronze 6, iron 4, wood 1 |
| `silver_chased_mace` | Silver-chased mace | 30 | 5-8, melee 6 | smithing 48 | bronze 4, silver 4, wood 1 |
| `masterwork_mace` | Masterwork mace | 35 | 5-8, melee 6 | smithing 65 | silver 6, gold 2, wood 1, rime heart 1 |
| `blackened_blades` | Blackened blades | 12 | 5-7, melee 8 | smithing 0 | iron 4 |
| `brass_bound_blades` | Brass-bound blades | 22 | 5-7, melee 9 | smithing 30 | bronze 3, iron 2 |
| `silver_chased_blades` | Silver-chased blades | 30 | 5-8, melee 10 | smithing 48 | bronze 2, silver 2 |
| `masterwork_blades` | Masterwork blades | 35 | 5-8, melee 10 | smithing 65 | silver 3, gold 1, obsidian shard 1 |
| `blackened_knuckles` | Blackened knuckles | 12 | 4-7, melee 7 | smithing 10 | iron 4, hide 1 |
| `brass_bound_knuckles` | Brass-bound knuckles | 22 | 4-7, melee 8 | smithing 30 | bronze 3, iron 2, hide 1 |
| `silver_chased_knuckles` | Silver-chased knuckles | 30 | 5-7, melee 9 | smithing 48 | bronze 2, silver 2, hide 1 |
| `masterwork_knuckles` | Masterwork knuckles | 35 | 5-7, melee 9 | smithing 65 | silver 3, gold 1, hide 1, rime heart 1 |
| `blackwood_staff` | Blackwood staff | 12 | 1-3, spell 20 | carpentry 0 | wood 8, iron 2 |
| `brass_bound_staff` | Brass-bound staff | 22 | 1-3, spell 23 | carpentry 30 | wood 10, bronze 3 |
| `silver_inlaid_staff` | Silver-inlaid staff | 30 | 2-3, spell 26 | carpentry 48 | wood 12, bronze 2, silver 2 |
| `masterwork_staff` | Masterwork staff | 35 | 2-3, spell 29 | carpentry 65 | wood 14, silver 3, gold 1, grave salt 1 |
| `blackwood_bow` | Blackwood bow | 12 | 5-8, range 9 | carpentry 10 | wood 8, iron 2, silk 2 |
| `brass_bound_bow` | Brass-bound bow | 22 | 5-8, range 9 | carpentry 30 | wood 10, bronze 3, silk 4 |
| `silver_inlaid_bow` | Silver-inlaid bow | 30 | 5-9, range 10 | carpentry 48 | wood 12, bronze 2, silver 2, silk 5 |
| `masterwork_bow` | Masterwork bow | 35 | 5-9, range 10 | carpentry 65 | wood 14, silver 3, gold 1, silk 6, abyssal pearl 1 |
| `blackened_plate` | Blackened plate | 12 | def 5-9, evasion -9 | smithing 10 | iron 20, hide 2 |
| `brass_bound_plate` | Brass-bound plate | 25 | def 6-10, evasion -9 | smithing 30 | bronze 15, iron 10, hide 2 |
| `silver_chased_plate` | Silver-chased plate | 30 | def 6-11, evasion -9 | smithing 48 | bronze 10, silver 10, hide 2 |
| `masterwork_plate` | Masterwork plate | 38 | def 6-11, evasion -9 | smithing 70 | silver 15, gold 5, hide 2, dragon scale 1 |
| `blackened_mail` | Blackened mail | 12 | def 4-7, evasion -4 | smithing 10 | iron 16, hide 1 |
| `brass_bound_mail` | Brass-bound mail | 22 | def 4-7, evasion -4 | smithing 30 | bronze 12, iron 8, hide 1 |
| `silver_chased_mail` | Silver-chased mail | 30 | def 4-8, evasion -4 | smithing 48 | bronze 8, silver 8, hide 1 |
| `masterwork_mail` | Masterwork mail | 38 | def 4-9, evasion -4 | smithing 70 | silver 12, gold 4, hide 1, dragon scale 1 |
| `dark_dyed_leathers` | Dark-dyed leathers | 12 | def 2-4, evasion +1 | tailoring 10 | hide 9, iron 3 |
| `brass_stitched_leathers` | Brass-stitched leathers | 20 | def 2-4, evasion +1 | tailoring 30 | hide 12, bronze 3 |
| `silver_threaded_leathers` | Silver-threaded leathers | 30 | def 3-5, evasion +1 | tailoring 48 | hide 15, silver 3 |
| `masterwork_leathers` | Masterwork leathers | 35 | def 3-5, evasion +4 | tailoring 65 | hide 18, gold 3, abyssal pearl 1 |
| `dark_dyed_robe` | Dark-dyed robe | 12 | def 1-3, spell 14, resist 8 | tailoring 10 | silk 9, iron 3 |
| `brass_stitched_robe` | Brass-stitched robe | 22 | def 1-3, spell 16, resist 10 | tailoring 30 | silk 12, bronze 3 |
| `silver_threaded_robe` | Silver-threaded robe | 30 | def 2-3, spell 19, resist 11 | tailoring 48 | silk 15, silver 3 |
| `masterwork_robe` | Masterwork robe | 38 | def 2-3, spell 21, resist 12 | tailoring 65 | silk 18, gold 3, grave salt 1 |
| `blackened_helm` | Blackened helm | 12 | def 3-6, evasion +1 | smithing 10 | iron 8, hide 1 |
| `brass_bound_helm` | Brass-bound helm | 25 | def 3-6, evasion +1 | smithing 30 | bronze 6, iron 4, hide 1 |
| `silver_chased_helm` | Silver-chased helm | 30 | def 3-7, evasion +1 | smithing 48 | bronze 4, silver 4, hide 1 |
| `masterwork_helm` | Masterwork helm | 38 | def 3-8, evasion +1 | smithing 65 | silver 6, gold 2, hide 1, rime heart 1 |
| `dark_dyed_hood` | Dark-dyed hood | 12 | def 1-4, evasion +1 | tailoring 0 | hide 3, iron 1 |
| `brass_stitched_hood` | Brass-stitched hood | 22 | def 2-4, evasion +1 | tailoring 30 | hide 4, bronze 1 |
| `silver_threaded_hood` | Silver-threaded hood | 30 | def 2-5, evasion +1 | tailoring 48 | hide 5, silver 1 |
| `masterwork_hood` | Masterwork hood | 38 | def 3-5, evasion +1 | tailoring 65 | hide 6, gold 1, war-banner thread 1 |
| `dark_dyed_circlet` | Dark-dyed circlet | 12 | def 0-1, resist 15 | tailoring 10 | silk 2, iron 1 |
| `brass_stitched_circlet` | Brass-stitched circlet | 22 | def 1-2, resist 17 | tailoring 30 | silk 3, bronze 1 |
| `silver_threaded_circlet` | Silver-threaded circlet | 30 | def 1-2, resist 19 | tailoring 48 | silk 4, silver 1 |
| `masterwork_circlet` | Masterwork circlet | 38 | def 1-2, resist 21 | tailoring 65 | silk 5, gold 1, grave salt 1 |
| `blackened_buckler` | Blackened buckler | 12 | def 1-3, evasion +1 | smithing 10 | iron 8, wood 2 |
| `brass_bound_buckler` | Brass-bound buckler | 22 | def 2-3, evasion +1 | smithing 30 | bronze 6, iron 4, wood 2 |
| `silver_chased_buckler` | Silver-chased buckler | 30 | def 2-4, evasion +1 | smithing 48 | bronze 4, silver 4, wood 2 |
| `masterwork_buckler` | Masterwork buckler | 38 | def 3-4, evasion +1 | smithing 65 | silver 6, gold 2, wood 2, war-banner thread 1 |
| `blackened_tower_shield` | Blackened tower shield | 12 | def 2-5, evasion -2 | smithing 10 | iron 12, wood 3 |
| `brass_bound_tower_shield` | Brass-bound tower shield | 22 | def 2-5, evasion -1 | smithing 30 | bronze 9, iron 6, wood 3 |
| `silver_chased_tower_shield` | Silver-chased tower shield | 30 | def 2-6, evasion -1 | smithing 48 | bronze 6, silver 6, wood 3 |
| `masterwork_tower_shield` | Masterwork tower shield | 38 | def 2-7, evasion -1 | smithing 70 | silver 9, gold 3, wood 3, dragon scale 1 |

*4. Recipes retired*: every recipe whose result is sold (37 of them: the
plain weapons, armour, helmets and shields). Arrows, potions, food and
thrown weapons keep theirs. The forge quest only asks for ore, so it is
unchanged; the robot's forging pass tries the first fine smithing recipe.

*5. Rare materials*: the six from I5, already dropped by the bosses and
by creatures of level 30 and up; each goes into two or three tier 5
recipes (obsidian shard: sword, axe, blades; rime heart: mace, knuckles,
helm; dragon scale: plate, mail, tower shield; war-banner thread:
buckler, hood; grave salt: staff, robe, circlet; abyssal pearl: bow,
leathers).

### I5. Found gear

0. Like the fine line, every signature and boss piece is **a new item
   with its own design**; write the art direction per piece (what of
   its creature shows in it) and get the owner's yes before drawing.
1. **Signatures**: one per creature family (`family` on the creature
   template), about twenty. For each: the family, the creature that
   drops it, its level band, the piece, its trait. Propose the list
   first. `source` is `drop`; chance by 3.5.
2. **Tier 6** (level 45): one piece per gear family, dropped by the
   eight bosses (each boss two or three pieces at 4% each, rolled
   separately), and every boss always drops one rare material.
3. **No guaranteed drop** (owner: the best gear must be rare). Do not
   add a kill counter that forces one.
4. **Bestiary**: a signature or tier 6 piece shows as "???" with its
   chance until it first drops for the player; then by name. Keep a
   `"found"` list in the killer's bestiary entry for that creature, set
   when the piece drops; saved with the bestiary.
5. Adventurers: one in twenty of level 20 or more carries a signature of
   its band, chosen without dice from its name (as `docs/AI.md` does for
   traits), so `Adventurers.describe`'s dice do not shift.
6. Tests: every `drop` item is in a table; a boss's table has a tier 6
   piece and a rare material; over 10,000 seeded kills of one creature
   the signature's count is within a fifth of its chance; the bestiary
   shows "???" before the first drop and the name after; a save round
   trip keeps `"found"`.

**Built (2026-12-01, owner's yes).** The eight tier 6 bosses drop no
signature (the corsair captain excepted, as listed).

*Chances* (open question 2): a signature 0.5% from a common creature, 3%
from a mini-boss (the bosses below level 40: Greymane, the Rat Matron,
the Broodmother, the Catacomb Warden, the Rootwarden, the Bone Knight,
the Stone Foreman; and the corsair captain, an elite); each tier 6 piece
4%, rolled on its own. Luck raises them as it raises every drop.

*Signatures.* One per creature family, 22 in all. A creature of the
family drops it when its level is from the piece's level to ten above.
Main number: the plain piece of the next tier of its gear family (where
the family has no next tier, one more step of its ladder); plus one trait.

| Family | Piece (id) | Slot, family | Level | Dropped by | Main number | Trait |
|---|---|---|---|---|---|---|
| beast | Greypelt Jerkin (`greypelt_jerkin`) | armour, leather | 1 | rat, wolf, giant rat, boar; Greymane, Rat Matron 3% | def 2-4 | evasion +3 |
| arachnid | Broodfang (`broodfang`) | weapon, dagger | 8 | spider, web lurker; Broodmother 3% | 5-7, melee 8, stab | evasion +3 |
| crustacean | Hermit's Shell Helm (`hermit_shell_helm`) | helmet, helm | 10 | hermit crab | def 3-6 | magic resist 6 |
| humanoid | Highwayman's Sabre (`highwayman_sabre`) | weapon, sword | 10 | bandit archer, hedge mage, smuggler, highwayman, Concord patrol | 6-11, melee 9 | evasion +3 |
| insect | Carapace Buckler (`carapace_buckler`) | shield, light | 12 | carapace beetle | def 2-4 | magic resist 5 |
| vermin | Gnawbone Knuckles (`gnawbone_knuckles`) | weapon, knuckles | 12 | bone rat | 4-7, melee 7 | evasion +3 |
| amphibian | Toadskin Cap (`toadskin_cap`) | helmet, cap | 14 | bull toad | def 2-4 | magic resist 6 |
| slime | Gelshield (`gelshield`) | shield, light | 20 | frost slime | def 2-3 | magic resist 8 |
| wisp | Wisplight Staff (`wisplight_staff`) | weapon, staff | 20 | marsh wisp, frost wisp | 2-3, spell +28 | magic resist 6 |
| plant | Thornwood Bow (`thornwood_bow`) | weapon, bow | 20 | thornback; Rootwarden 3% | 5-9, range 9 | evasion +3 |
| troll | Trollbone Club (`trollbone_club`) | weapon, mace | 22 | snow troll | 5-8, melee 5 | magic resist 6 |
| undead | Gravewarden's Bulwark (`gravewarden_bulwark`) | shield, great | 24 | ghoul, bone guard, rime skeleton; Catacomb Warden, Bone Knight 3% | def 3-5, evasion -2 | magic resist 6 |
| feline | Stalker's Claws (`stalker_claws`) | weapon, knuckles | 25 | snow leopard, dune stalker | 5-7, melee 8 | evasion +4 |
| serpent | Basilisk Eye Circlet (`basilisk_eye_circlet`) | helmet, circlet | 28 | sand cobra, basilisk | def 1-2, magic resist 18 | evasion +3 |
| reptile | Salamander Helm (`salamander_helm`) | helmet, helm | 30 | salamander | def 4-7 | magic resist 8 |
| golem | Golemheart Plate (`golemheart_plate`) | armour, plate | 32 | ice golem, magma golem; Stone Foreman 3% | def 6-11, evasion -10 | magic resist 6 |
| giant | Giantsplitter (`giantsplitter`) | weapon, axe | 34 | frost giant, ash giant | 6-11 | bane giant |
| spirit | Shroud of the Wailing (`wailing_shroud`) | armour, robe | 36 | banshee, flame wraith | def 2-4, spell +24, magic resist 15 | evasion +3 |
| demon | Infernal Brand (`infernal_brand`) | weapon, staff | 40 | fire imp, infernal | 2-4, spell +34 | magic resist 6 |
| drake | Drakescale Mail (`drakescale_mail`) | armour, mail | 40 | drake, ice wyvern, elder drake | def 5-9, evasion -4 | magic resist 8 |
| pirate | Corsair's Cutlass (`corsair_cutlass`) | weapon, sword | 40 | cutthroat, powder gunner; corsair captain 3% | 8-12, melee 10 | evasion +3 |
| sea folk | Sirenscale Leathers (`sirenscale_leathers`) | armour, leather | 40 | siren | def 4-6, evasion +3 | magic resist 6 |

*Tier 6* (level 45, "boss" line). One piece per gear family but the
knife, sixteen in all, two on each of eight bosses at 4% each: the five
bosses of level 40 and up, the two generals and the corsair captain.
Main numbers: two steps past the shop's best piece of the family, and
above the family's signatures; plus one trait.

| Boss | Pieces |
|---|---|
| Sand King (40) | Crown of the Sand King (circlet: def 1-3, magic resist 22; evasion +4); Sceptre of Dunes (staff: 2-4, spell +38; magic resist 8) |
| Obsidian Matriarch (50) | Obsidian Fang (dagger: 6-9, melee 10, stab; evasion +4); Obsidian Aegis (great shield: def 3-6, evasion -2; magic resist 8) |
| Rime Wyrm (50) | Wyrmbone Bow (bow: 5-10, range 9; evasion +3); Wyrmscale Hauberk (mail: def 6-10, evasion -4; magic resist 10) |
| Ashen Dragon (54) | Ashen Dragonplate (plate: def 7-12, evasion -8; magic resist 10); Cinderwing Axe (axe: 7-12; bane drake) |
| Leviathan (55) | Leviathan Hide (leather: def 4-7, evasion +4; magic resist 8); Abyssal Cowl (cap: def 3-5; magic resist 10) |
| Concord general (48) | Lightbringer Maul (mace: 6-9, melee 6, bane undead; magic resist 6); Marshal's Greathelm (helm: def 4-8; magic resist 6) |
| Ember general (48) | Pyre Vestments (robe: def 3-4, spell +28, magic resist 18; evasion +3); Cinderfists (knuckles: 5-9, melee 8; evasion +3) |
| Corsair captain (48) | Captain's Sabre (sword: 8-13, melee 10; evasion +3); Corsair's Buckler (light shield: def 3-5; evasion +4) |

*Rare materials* (3.4: drop-only, crafting only, for I4's level 35-40
recipes). Six, each boss always dropping one, and some creatures of level
30 and up at 10-25%:

| Material | Bosses (always) | Creatures |
|---|---|---|
| Grave salt (`grave_salt`) | Sand King | tomb mummy 15%, drowned one 15% |
| Obsidian shard (`obsidian_shard`) | Obsidian Matriarch | magma golem 15% |
| Rime heart (`rime_heart`) | Rime Wyrm | ice golem 15%, frost giant 10% |
| Dragon scale (`dragon_scale`) | Ashen Dragon | drake, elder drake 15% |
| Abyssal pearl (`abyssal_pearl`) | Leviathan | siren 15%, sea serpent 10% |
| War-banner thread (`banner_thread`) | both generals, corsair captain | captains 10% |

**Art** (5.0 point 0): every new piece needs its own design, and the
owner's yes on each before drawing: that is the Gear art line's step.

### I6. Jewellery

- `Data.SLOTS` gains `ring` and `amulet`; families `ring`, `amulet`,
  usable by every class.
- A piece carries `"attrs": {"strength": 1, ...}`. Find where a
  character's attributes are read for its numbers (maximum health and
  stamina, hit and evasion, spell power, prices) and make each read go
  through one function, `Combat.attr(e, name)`, that adds the worn
  pieces' bonuses to `e.attrs[name]`. Values derived once and stored
  (such as `max_sta`, set when the character is made) must be
  recomputed on equip and unequip: list every such value in your notes.
  `magic_resist` on a piece already works.
- About ten pieces: propose the list first. Smith recipes from silver
  and gold for the plain ones; the best are `drop`.
- Interface: two more slots in the equipment panel, keyboard reachable;
  the robot equips a ring and checks the bonus on screen.
- Saves: an old save has no such slots; it must load.

**Built (2026-12-02, owner's yes).** Ten pieces; the full proposal with
the reasoning is in the I6 notes.

| Id | Name | Slot | Attributes | Extra | Level | Source |
|---|---|---|---|---|---|---|
| `silver_band` | Silver band | ring | strength +1 | | 10 | smith, skill 20: silver 2 |
| `twisted_silver_ring` | Twisted silver ring | ring | agility +1 | | 10 | smith, skill 20: silver 2 |
| `gold_signet` | Gold signet | ring | charisma +2 | | 25 | smith, skill 40: silver 2, gold 2 |
| `silver_pendant` | Silver pendant | amulet | constitution +1 | | 15 | smith, skill 25: silver 3 |
| `gold_locket` | Gold locket | amulet | intelligence +1, constitution +1 | | 30 | smith, skill 50: silver 2, gold 3 |
| `tideglass_ring` | Tideglass ring | ring | agility +2 | resist 6 | 40 | siren 0.5% |
| `ember_seal` | Ember seal | ring | strength +2, constitution +1 | resist 5 | 42 | infernal 0.5% |
| `troll_heart_amulet` | Troll-heart amulet | amulet | constitution +2 | | 25 | snow troll 0.5% |
| `wailing_lantern` | Wailing lantern | amulet | intelligence +2 | resist 8 | 40 | banshee 0.5% |
| `sun_kings_medallion` | Sun King's medallion | amulet | charisma +2, intelligence +1 | resist 6 | 45 | Sand King 4% |

Owner (2026-12-01): "a creature can drop more than 1 item" (a jewel comes
besides a family's gear signature); "that we have available gear for
every level range doesn't mean that every item needs to be in the shops"
(jewellery is not sold, so the shop ladder leaves it out).

`Combat.attr` adds the worn pieces' attributes. The numbers worked out
from constitution and intelligence once and stored (maximum health and
its gain per level, maximum mana and its gain per level, maximum stamina)
move by the difference on equip, unequip, death and an adventurer's
restock (`Combat.refresh_worn`), as if the piece had always been worn, so
taking it off at any later level gives back exactly what it gave. The
worn-gear row has six smaller slots (the amulet's tag is "Am"); the
character sheet shows what is worn ("+1 worn").

### I7. The magician and scrolls

**Needs** `docs/AI.md` H2 (`Entity.learned`, `World.spells_of`,
`World.knows`, scrolls taught through `World.use_item`).

- A new fixed townsperson, the `magician` (`Data.NPCS`, with a
  `"mage_shop": true` flag as merchants have `vendor`), placed in every
  town that has a merchant (`sim/world_spec.gd`; then rebuild the maps).
- One scroll item per spell: `"scroll_<spell id>"` with
  `"teaches": "<spell id>"`, `"classes": [...]` and `"price"`; the level
  comes from the spell. `use_item` refuses a class not in the list
  ("A warrior cannot learn this.").
- The magician's list is every scroll (`Data.SCROLLS`, or the items
  with `teaches`); the view shows the player only those its class may
  learn. Buying goes through `World.try_buy` with the magician in place
  of the merchant; scrolls leave the merchants' lists.
- `Data.CLASSES[...]["spells"]` shrinks to the one starting spell for
  classes with mana (`["spark"]`), and stays as it is for warrior,
  gladiator and hunter once H3 gives them theirs.
- **Loading an older save**: for the player and every adventurer body,
  add to `learned` each spell the class listed before this step whose
  level they have reached. Keep the old lists in a constant
  (`Data.SPELLS_BEFORE_SCROLLS`) for that purpose only.
- **Adventurers** (`Adventurers.outfit`): `learned` = every spell whose
  scroll names their class and whose level they have reached.
- Tests: a new mage knows only Spark; buys and reads Mend; cannot read
  Greater Mend (not its class) and keeps the scroll; a paladin starts
  with Spark; an old save's mage still casts Firebolt; a level 20
  adventurer cleric knows Greater Mend; every spell that is not a
  starting spell or a warrior spell has exactly one scroll; the robot
  buys and reads a scroll with the keyboard.

**Built (2026-12-02, owner's yes on the scrolls and on "Spark only").**

| Scroll | Classes | Level | Price |
|---|---|---|---|
| Mend | wanderer, mage, rogue, cleric, paladin | 1 | 60 |
| Firebolt | mage | 3 | 250 |
| Greater Mend | cleric | 4 | 400 |
| Purify | cleric | 10 | 1200 |
| Cure Poison | every class with mana | 5 | 100 |
| Release | every class with mana | 8 | 1500 |

Class lists are written out (SPELLS S0 will derive them) and match who had
each spell before. The magician is a vendor with its own `"sells"` list and
`"mage_shop"`; `World.shop_list` shows each class only the scrolls it may
learn, so the shop window needs no change. It stands in the eleven towns
with a merchant, on a new thirteenth folk spot (the maps rebuilt; only the
towns changed, their ambient citizens moving with the longer folk lists).
Scrolls left the merchants. A save without the `"scrolls"` mark is older:
its characters learn their class's old spells up to their level
(`Data.SPELLS_BEFORE_SCROLLS`). Adventurers know every spell their class's
scrolls teach at their level.

### I8. The Warding Knot

**Read first:** the player's branch of `World._kill` (where the bag is
dropped), `World._adventurer_dies`.

- `Data.ITEMS["warding_knot"]`: `"saves_on_death": true`, `source`
  `shop`, sold only by the magician, `"price"` about 5,000 (tunable).
  Add it to the exceptions of the "no shop item above level 25" test by
  having no level.
- In `_kill`, at the point where the player's things would be dropped
  (not on the Isle, not in a town where nothing is lost): if the bag
  holds a Knot, take one, drop nothing, and say so in the death message
  ("Your Warding Knot breaks: you keep everything.").
- Adventurers never carry one (`Adventurers.outfit`, `restock`).
- Tests: dying in the open with a Knot keeps every item and removes one
  Knot; with two, one is left; in a safe town the Knot is not used;
  a Knot in the bank does nothing.

**Built (2026-12-02).** Owner: the Knot costs **10,000 gold**; it keeps
**everything, gold included**; and the mark is built with it (a "WARDED"
badge with the others at the bottom left of the view, "WARDED x2" for two).
Only the magician sells it, to every class. `_kill` takes one Knot and drops
nothing where the player's things would have dropped; on the Isle and in a
safe town the Knot is not used, and one in the vault does nothing.

### I9. Instruments

**Read first:** `World.use_item`, `World.apply_effect`, `World._ai` (or
the reasoner of `docs/AI.md` if built), how a skill rises
(`Combat.try_raise`), `Data.TRADES` and the carpenter's recipes.

- Four items with `"instrument": {"music": N, "radius": [lo, hi],
  "chance": [lo, hi], "ticks": T, "rest": R, "inspire": P}`, source
  `craft`, carpentry recipes (wood and a fee in gold), in no shop.
- A new skill `music` beside the others (creation, caps, practice, the
  skills panel). It rises on a play that comes off.
- `Data.EFFECTS["asleep"]`: blocks everything; `"harmful": true`;
  `"wakes_on_damage": true`. In `World._damage`, a target with
  `asleep` loses it before the damage is applied (the blow lands).
  A sleeping creature is skipped by the AI and holds no attack token.
- `World.play(e, item_id)` (called from `use_item` for an item with
  `"instrument"`): refuse under the Music it asks, without the stamina
  (30), or before `tick >= e.spell_ready["play"]`; pay; set the rest.
  One roll on `w.rng`: chance and radius are the `lo` value plus the
  share of the way from the Music asked to 100 times `hi - lo`. On
  success: `apply_effect(c, "asleep", ticks)` for every creature within
  the radius (kind `npc`, hostile, not a boss, not a soldier of a
  side), practice for Music, `_emit("music", {"pos", "radius",
  "good": true})`. On failure: the event with `"good": false`.
- The bard's part (needs `docs/AI.md` T1): a class with
  `"inspires": true` applies `inspired` to itself and its teammates in
  the radius on success, and removes it from them on failure.
- The instrument is not used up.
- Tests: with a seeded world, a pipe at Music 0 comes off about half
  the time over 2,000 plays and the circle is 3; at Music 100, about
  nine in ten and 5; sleeping wolves do not move or strike and wake when
  struck; a boss and a character in the circle are not affected; a
  second play before the rest is refused; a lute is refused under Music
  50; a warrior may play; a bard's good play inspires a teammate 4
  tiles away and a bad one removes it.

---

## 6. The owner's answers, and what is still open

**Answered (2026-11-30):**

1. **The best gear drops rarely**: "you need to try a lot to get the
   best gear." No guaranteed drop. (3.5)
2. **Death**: everything drops, for now; and an expensive item saves
   everything once and breaks. (3.8)
3. **Jewellery**: rings and amulets that raise attributes. (3.6)
4. **Spells**: classes with mana start with a small damage spell to
   train Magic; the rest is sold by a magician in the cities. (3.9)
6. **Instruments** to play, that put creatures to sleep. (3.10)
8. **Where gear comes from**: merchants sell gear for every level up to
   40, 30 to 40 included; crafted and dropped pieces of the same levels
   are better. Level 45 gear only drops from bosses. (3.2)
12. **Lesser creatures drop their own gear too**, better than what is
    sold or made for their level. (3.2)
13. **The art follows ImperiumAO's style**: `docs/ART.md`.
10. **Three different sets of gear.** Crafted pieces are different
    items from sold ones, with better designs that fit the game;
    dropped pieces are different from both. Nothing is in two sets.
    (3.1, 3.2)
11. **No rogue class** (`docs/CLASSES.md` 2.4).
9. **The assassin has mana**, like a paladin (`docs/CLASSES.md` 2.5), so
   it starts with the small damage spell and buys scrolls like the rest.
7. **Spells follow IAO's pattern**, in their own file: `docs/SPELLS.md`.
   The gate on a scroll is the Magic skill, as there.
5. **Class rules**: asked for ImperiumAO's own table: it is in 3.3, with
   ours drawn on its pattern, waiting for a yes.

**Answered (2026-12-01):**

14. **The class table in 3.3**: "yes, as drawn", lighter gladiator and
    hunter included. Built in I1 (second change); the army gained mail
    and leather for the classes that cannot wear its plate.
15. **The drop chances**: kept at 0.5% for a common creature's
    signature, 3% for a mini-boss's, 4% for each tier 6 piece. Built in
    I3 and I5.
16. **Where gear is sold** (was open question 5's "which towns"):
    "every city needs to sell equipment for every range of levels";
    the pieces may differ from town to town. Built in I2.

17. **How much better** (was open question 3): a fine piece takes the
    half-way main number rounded down, plus one "better made" point
    where that leaves it level with the shop's piece; a signature is the
    next tier's shop piece plus a trait. Built in I4 and I5.

**Still open:**

8. **How much art first** is asked in `docs/ART.md` (its question 5):
   with gear drawn from its family, line and colours, sixty crafted
   pieces cost far less than sixty drawings. (Overtaken, 2026-12-03:
   the Gear art line draws the gear one item per run, into
   `assets/gear/`.)

---

## Sources

- [ImperiumAO manual](https://manual.imperiumao.com.ar/): classes
  (`/clases/...`), crafts (`/oficios/herreria`, `/carpinteria`,
  `/sastreria`, `/alquimia`, `/fundicion`), combat (`/combate`),
  factions (`/facciones`), magic (`/magia`), creatures (`/criaturas/...`),
  first steps (`/primeros-pasos`).
- [Argentum Online server data, `obj.dat`](https://raw.githubusercontent.com/ao-libre/ao-server/master/Dat/obj.dat)
  (AGPL-3.0): the lineage's item fields (forbidden-class lists, craft
  skill thresholds, "does not drop" flags). Read for structure only.
