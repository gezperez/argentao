# Spells: every spell, for every class

Written 2026-11-30 as a plan; steps S0 to S5 are built since (see
"Where it stands" below). This file
stands alone: sections 1 and 2 are the analysis, 3 the rules, 4 the full
list, 5 the build orders, 6 the questions only the owner can answer.

Owner (2026-11-30): "yes [a separate plan file with every spell for all
fifteen classes], use IAO as reference for spells."

**What "reference" means here** (`docs/PLAN.md` ground rule 1): we take
from ImperiumAO *how its spell book is built*: which kinds of spell
exist, how they are spread over the classes, what gates them, how costs
grow. **Every name, number, price and line of text below is ours.** No
spell of ours carries one of its names or its figures.

Read with `docs/CLASSES.md` (the fifteen classes), `docs/ITEMS.md` 3.9
and I7 (the magician and scrolls) and `docs/AI.md` H1 to H3 (spells on
friends, cures, the warrior's spells). **Where those files say which
class learns which spell, this file now decides.**

## Where it stands (2026-12-03)

**Done** (all in `main`):

- S0 Kinds and gates: `69f0fad8`.
- S1 The common ladder: `5bb55d4e`.
- S2 Groups: `bff2b61f`.
- S3 Revive, Veil, Homeward Gate: `a9a66f8b`; in the view `2f9a3972`.
- S4 Warrior spells beyond the two: `20af31c7`.
- S5 Signatures of the mage, cleric and paladin: `d9ddcaf6`.
- Art: scroll icons `86d16b5c` (S0 to S3) and `acd3e3d9` (S5); how the
  spells look in the view `f99b6782` (S0 to S3) and `2950ac48` (S4, S5).
- The balance tools use S4 and S5: `a2c8a9e1`.

**Next steps**, in order:

1. S6 Summons (Raise Bones). Waits on `docs/CLASSES.md` C4, the
   necromancer, which waits on the owner's class order. Its branch
   `claude/spells-s6` holds nothing yet but a merge of `main`.
2. S7 Signatures of the new classes: built with each class, C1 to C7
   (the berserker's with C1, and so on).
3. The spells of pile B (4.7) wait until the owner moves any into the
   first set.

**Open questions for the owner:**

1. Firebolt's gate: Magic 20 (built in S0; a new mage casts it from
   about level 10, where it was level 3), or lower?
2. Should the wanderer get a signature spell of its own?
3. Names: every spell name is a proposal. Any to rename?
4. Prices: nearly free at the bottom, about 10,000 gold at Magic 100.
   Dearer?
5. Any spell to move between pile A and pile B (4.7)?

---

## 1. What exists today

Four spells (`Data.SPELLS`): Spark and Firebolt (damage), Mend and
Greater Mend (healing oneself). A class has the spells listed in its
entry, gated by character level. Seven more are planned elsewhere and
not built: healing others (AI.md H1), Cure Poison, Purify and Release
(H2), Break Free and Frenzy (H3).

What the rules already have that spells can use: status effects with
timers (`Data.EFFECTS`: paralysed, rooted, slowed, poisoned, bleeding,
burning, dazed, dread, stone, fury), a creature-only spell book with
bolts, area "rains" with a warning, charges and pulls, hiding
(`World.try_hide`, `e.hidden`), meditation to regain mana, ghosts and
resurrection by a priest (`World.resurrect`), a Magic skill that rises
with use and is capped by level (`Combat.skill_cap`).

---

## 2. How ImperiumAO's spell book is built

From its manual's magic chapter and fifteen class pages (read
2026-11-30; 131 entries across the class pages).

- **A common ladder.** Every class with mana learns the same core: five
  or six damage spells of rising strength, two heals, cure poison,
  remove paralysis, immobilise, paralyse, resurrect, invisibility. What
  differs between classes on these is how hard they hit with them, not
  whether they have them.
- **Three group ladders above it**, each with spells at about Magic 63,
  90 and 100: one for the half-fighters (paladin, assassin, berserker,
  monk), one for the half-casters (cleric, druid, bard, necromancer and
  the mage), one for the pure casters (mage, priest).
- **Area spells** for casters and half-casters from about Magic 75.
- **Signatures**: two to twelve spells that only one class has, mostly
  at Magic 75 to 100. They are what a class is for: the druid's eight
  shapes, the priest's group heals, the bard's auras and choruses, the
  necromancer's curse and its raising of a spirit, the paladin's
  blessings on its own weapon.
- **The gate is the Magic skill**, from 0 to 100. The skill rises by
  casting and its cap rises with level (100 at level 40), so the skill
  is also a level gate.
- **Costs**: the common ladder costs a flat amount of mana. The top
  spells cost a **share of the caster's maximum mana** (25% to 80%), so
  they stay dear whatever the class.
- **The classes with no mana** (warrior, gladiator, hunter, mercenary)
  have four to seven "abilities" that spend energy: a cry that frees
  them from holds, one that heals a little, one that pins a creature in
  place, one that toughens, and one or two of their own.
- **Scrolls**: every spell is learned from a scroll bought from the
  magic master of any city, one tab per class. Prices run from almost
  nothing to a fortune. A handful are not sold and come from elsewhere.
- **Born knowing**: its magic classes start with three (a small bolt,
  the light heal, cure poison). **Ours start with one**, the small bolt
  (owner, 2026-11-30).
- **Damage grows with level**, a few per cent a level; the target's
  magic resistance takes a share off. Ours does both already
  (`Combat.spell_scale`, `Combat.resist`).
- **Tags** on each spell say what it may be cast on: allies, enemies,
  creatures only, oneself; area; control; improvement; shape.

---

## 3. Our rules

### 3.1 Who has which spell

1. **The common ladder**: every class with mana may learn it.
2. **Three groups** on top:
   - **Half-fighters**: paladin, assassin, berserker, monk, wanderer.
   - **Half-casters**: cleric, druid, bard, necromancer.
   - **Casters**: mage, priest. Casters also learn the half-casters'
     group spells.
3. **Signatures**: only their class.
4. **Warrior spells**, paid in health and stamina, for the classes with
   no mana: warrior, gladiator, hunter, mercenary (owner: "also as a
   warrior class"). The assassin is not one: the owner gave it mana
   (`docs/CLASSES.md` 2.3).

### 3.2 Gates

- **Mana classes: the Magic skill.** A scroll says "Magic 45". Since the
  skill's cap climbs with level, no separate level is needed. Today's
  four spells are gated by level (Firebolt 3, Greater Mend 4): they move
  to Magic gates. *(IAO's way, taken because the owner asked to follow
  it; question 2.)*
- **Warrior spells: character level**, as already decided (Break Free 8,
  Frenzy 12). Those classes have no Magic skill to speak of.
- A character may read a scroll only when it meets the gate; the
  magician shows the gate and greys out what is beyond reach.

### 3.3 Costs

- **Mana**, a flat amount, for most. Our pools are about a fifth of
  IAO's (a level 50 mage has about 700), and the amounts below are on
  our scale, continuing from Spark 12, Firebolt 22, Greater Mend 30.
- **A share of maximum mana** for the top spells (marked "25%"), so a
  class with a small pool pays as dearly as one with a large pool.
- **Health and stamina** for warrior spells (AI.md H3). Some cost
  stamina only (a spell that heals must not cost health).
- **Cooldown**: the common ladder shares the caster's cast cooldown, as
  today. Signatures, warrior spells, shapes, songs and summons have
  their own cooldown each (`Entity.spell_ready`, AI.md H3).

### 3.4 Strength

- Damage and healing use today's formula: the spell's range times
  `Combat.spell_scale` (3% a level, plus the staff's bonus), then the
  target's resistance.
- Each step of a ladder is about half again as strong as the one
  before, for about a third more mana, so higher spells are better mana
  for damage as well as bigger.
- Class differences come from the class, not the spell: the `"heal"`
  and `"cast"` mods of `docs/CLASSES.md`, the staff, the priest's
  chain. A paladin's Firebolt is the mage's Firebolt cast by someone
  with little mana, no staff bonus and a slower Magic skill.

### 3.5 Kinds of spell

Each spell has a `"kind"`; the engine has one piece of code per kind.

| Kind | What it does | Exists? |
|---|---|---|
| `bolt` | damage to one target in range and sight; may carry an effect | yes |
| `heal` | restores health to a friend or oneself | yes for oneself; others in AI.md H1 |
| `cure` | removes listed effects | AI.md H2 |
| `hold` | puts a control effect on one target (rooted, paralysed, blinded, asleep) | effects exist; casting them is new |
| `area` | a `bolt` or `hold` on everything hostile within a radius of a point | new for characters (creatures have "rains") |
| `ward` | a helpful effect on oneself or a friend for a time | new |
| `aura` | a `ward` on every teammate within reach, once | new; needs teams |
| `song` | an `aura` kept up while the mana lasts | CLASSES.md C6 |
| `shape` | the caster becomes a beast for a time | CLASSES.md C7 |
| `summon` | a creature that fights for the caster for a time | new (5, S6) |
| `revive` | raises a ghost | the priest's service exists; as a spell, new |
| `veil` | hides the caster | hiding exists; as a spell, new |
| `gate` | takes the caster to its home town | new |

New effects needed, beyond those in `Data.EFFECTS`:

| Effect | Does | Ended by |
|---|---|---|
| `blinded` | hit chance and spell range halved | time; Purify |
| `asleep` | cannot act; **any damage wakes it**; creatures only, never bosses | time; damage |
| `withered` | healing received halved (CLASSES.md C4) | time; Purify |
| `warded` | armour up | time |
| `shielded` | a share of each blow is absorbed, up to a total | time; the total |
| `blessed` | magic resistance up | time |
| `renewed` | health returns each second | time |
| `inspired` | more damage to creatures, less from them | time |
| `veiled` | as `hidden`, but lasts its time whatever the caster does short of attacking | time; attacking |
| `disarmed`, `frenzy` | (CLASSES.md C3; AI.md H3) | |

---

## 4. The list

Ninety-three spells. **Names are proposals in our own words; numbers
are first guesses on our scale.** "M" is the Magic skill needed; "Cost"
is mana unless it says otherwise; ranges are before level scaling.
Prices follow the gate: about 10 gold per point of Magic squared over
ten (Magic 20: 400; Magic 60: 3,600; Magic 100: 10,000), the first two
nearly free.

### 4.1 The common ladder (every class with mana)

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Spark** | bolt | 0 | 12 | 12-20. *Known from birth; exists* |
| **Mend** | heal | 0 | 15 | 22-34. *Exists* |
| **Cure Poison** | cure | 10 | 12 | ends poison |
| **Firebolt** | bolt | 20 | 22 | 22-36. *Exists; today the mage's alone* |
| **Frost Shard** | bolt | 30 | 30 | 32-52; slows half the time |
| **Greater Mend** | heal | 35 | 30 | 50-75. *Exists; today the cleric's alone* |
| **Arc Bolt** | bolt | 40 | 40 | 48-76 |
| **Release** | cure | 45 | 20 | ends paralysis, roots, slows; works while held (AI.md H2) |
| **Snare** | hold | 60 | 40 | rooted 4 s |
| **Bind** | hold | 60 | 55 | paralysed 3 s, then the target cannot be paralysed for 2 s |
| **Thunderclap** | bolt | 70 | 55 | 72-112 |
| **Revive** | revive | 75 | 70 | raises a ghost beside you, at a quarter health |
| **Veil** | veil | 85 | 60 | hidden for 20 s, or until you attack |

The owner agreed to this ladder (2026-11-30), including that Firebolt
and Greater Mend stop being the mage's and the cleric's alone, and
asked for Revive ("yes, add revive spell logic").

Release keeps what the owner decided: bought and learned by any class
with mana, usable on oneself while paralysed.

### 4.2 Half-fighters (paladin, assassin, berserker, monk, wanderer)

Cheap for what they do, because these classes have little mana.

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Ember Lash** | bolt | 60 | 25 | 40-60; short range (4) |
| **Scouring Wind** | bolt | 90 | 35 | 60-90; short range; slows |
| **Second Skin** | ward | 100 | 40 | `warded`: armour up for 30 s |

### 4.3 Half-casters (cleric, druid, bard, necromancer) and casters

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Envenom** | hold | 50 | 35 | poisons: damage each second for 8 s |
| **Balefire** | bolt | 60 | 45 | 56-88; burns |
| **Blind** | hold | 65 | 60 | `blinded` 6 s |
| **Hailfall** | area | 75 | 60 | 40-60 to all hostile within 2 tiles of a point; slows |
| **Cinder Rain** | area | 80 | 75 | 55-80, radius 2; burns |
| **Sunwrath** | bolt | 90 | 70 | 90-140 |
| **True Sight** | ward | 100 | 80 | for 30 s the caster sees the hidden and the veiled within 8 tiles |

### 4.4 Casters only (mage, priest)

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Rime Flare** | bolt | 60 | 60 | 70-105; slows |
| **Glacial Maw** | bolt | 90 | 90 | 110-165; roots 2 s |
| **Deep Veil** | veil | 90 | 50 | as Veil, 40 s |
| **Homeward Gate** | gate | 100 | 80% | after 5 s standing still, takes you to your home town; not in a fight |

### 4.5 Signatures

**Mage**

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Immolate** | bolt | 100 | 35% | 120-180 and burns hard |
| **Dread Wail** | area | 100 | 65% | `dread` 4 s on all hostile within 3 tiles of the caster |
| **Wellspring** | ward | 100 | 30 stamina | mana returns each second for 20 s; long cooldown |
| **Ruin** | area | 90 | 100 | 90-130, radius 3. Also the necromancer's |
| **Cataclysm** | bolt | 100 | 150 | 180-260; the strongest single blow in the game; long cooldown |

**Priest**

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Radiance** | heal | 65 | 45 | 80-120, half the usual cooldown |
| **Breath of Dawn** | aura | 65 | 110 | heals every teammate within 5 tiles for 50-75 |
| **Sacred Word** | bolt | 75 | 110 | 100-150; half again against the undead |
| **Starfall** | area | 77 | 90 | 60-90, radius 2 |
| **Life Dome** | aura | 100 | 30% | `shielded` on every teammate within 5 tiles for 15 s |
| **Heaven's Call** | revive | 100 | 60% | raises every dead teammate within 6 tiles, at half health |

**Cleric**

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Purify** | cure, heal | 25 | 35 | heals 30-45 and ends bleeding, burning, poison, slows, blindness, withering (AI.md H2: the cleric's alone, by the owner) |
| **Restore** | heal | 65 | 45 | 90-135 |
| **Smite** | bolt | 75 | 30 | 60-90; double against the undead |
| **Hallowed Ground** | aura | 100 | 90 | `blessed`: magic resistance up for teammates within 5 tiles, 30 s |
| **Sanctify** | heal | 100 | 110 | heals to full; long cooldown |
| **Rekindle** | revive | 100 | 80 | raises a ghost at full health |

**Paladin**

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Blessed Edge** | ward | 0 | 25% | the next blow that lands disarms its target for 3 s (level 10) |
| **Font of Life** | heal | 75 | 25% | heals a third of maximum health; long cooldown |
| **Oathguard** | ward | 85 | 60 | `warded` and `blessed` on oneself, 20 s |
| **Judgement** | bolt | 90 | 60% | the next melee blow adds 80-120 that armour does not stop |
| **Sure Strike** | ward | 100 | 30% | the next three blows cannot miss. Also the cleric's |

**Berserker**

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Unbound** | ward | 75 | 40 stamina | damage up a quarter, armour down a quarter, 15 s |
| **Stormcall** | bolt | 75 | 60 | 80-120 |
| **Wild Rush** | bolt | 100 | 35% | runs up to 4 tiles in a line at a target and dazes it 1 s |
| **Bloodsong** | ward | 100 | 45 | blows a third faster for 10 s (the berserker's Frenzy, paid in mana) |

**Monk**

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Spirit Tether** | ward | 80 | 25% | for 20 s, half the damage a chosen friend takes falls on the monk instead |
| **Inner Flame** | bolt | 90 | 70 | 80-120 |
| **Iron Poise** | ward | 100 | 45% | `warded` strongly, 20 s |
| **Stillness** | ward | 100 | 50% | mana and stamina return fast for 15 s; ends if the monk acts |
| **Vigour** | ward | 100 | 70 | maximum health up a fifth for 60 s |
| **Clear Mind** | cure | 100 | 80 | ends every harmful effect on oneself but stone |

**Bard** (songs are kept up: the cost is per second)

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Chorus of Hope** | song | 40 | 4 a second | `renewed` on the team within 6 tiles |
| **Marching Air** | song | 70 | 5 a second | stamina returns faster; steps a little quicker |
| **War Verse** | song | 100 | 6 a second | `inspired` |
| **Dirge** | area | 80 | 100 | `dread` 4 s on creatures within 4 tiles |
| **Cradle Song** | area | 90 | 110 | `asleep` 10 s on creatures within 3 tiles; not bosses |
| **Echo** | ward | 100 | 75% | the bard's next spell is cast twice |

**Druid** (a shape costs a share of mana and lasts until it ends)

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Wolf Shape** | shape | 20 | 50% | quick: faster steps and blows, a little more damage, less armour; 3 min |
| **Mending Ring** | aura | 45 | 90 | heals teammates within 4 tiles for 40-60 |
| **Tortoise Shape** | shape | 75 | 40% | slow, much armour, steady health return; 3 min |
| **Lynx Shape** | shape | 75 | 40% | the hardest blows; frail; 3 min |
| **Quake** | area | 80 | 60 | 50-75 within 3 tiles of the caster; slows |
| **Barkskin** | ward | 85 | 35% | `shielded` on oneself |
| **Bear Shape** | shape | 100 | 110 | much health and armour, heavy blows; 3 min |
| **Sunlance** | bolt | 100 | 70% | 160-230; long cooldown |

**Necromancer**

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Wither** | hold | 50 | 40 | `withered` 10 s: healing received halved |
| **Raise Bones** | summon | 60 | 30% | a skeleton fights for you for 2 min; one at a time |
| **Deep Venom** | hold | 75 | 70 | a stronger poison, 10 s |
| **Swarm** | area | 100 | 50% | bleeding on all hostile within 2 tiles of a point |
| **Grave Flame** | bolt | 100 | 75% | 150-220 and burns |
| **Raise the Fallen** | summon | 100 | 80% | two stronger skeletons, 2 min |
| **Malison** | hold | 100 | 90 | `withered` and `slowed` and `blinded`, 6 s |

**Assassin** (it has mana now, a little more than the paladin)

| Spell | Kind | M | Cost | What it does |
|---|---|---|---|---|
| **Shadowstep** | veil | 60 | 30% | hidden at once, even in the thick of a fight, for 5 s |
| **Hamstring** | hold | 85 | 50 | rooted 4 s, at short range (3); cheaper and sooner than waiting for Snare to matter |
| **Death Mark** | hold | 90 | 60 | for 10 s the marked target takes a quarter more from the assassin's stabs |
| **Shadow Seal** | hold | 100 | 55 | the target cannot hide or be veiled, and cannot cast, for 4 s |

**Wanderer**: no signatures. It is the class that has a little of
everything. (The rogue class is removed: `docs/CLASSES.md` 2.4.)

### 4.6 Warrior spells (health and stamina; by level)

For warrior, gladiator, hunter and mercenary. The first two are decided (AI.md H3); the rest are proposals on
IAO's pattern (a cry that frees, a breath that heals, a pin, a
toughening, one of each class's own).

| Spell | Level | Cost | Who | What it does |
|---|---|---|---|---|
| **Break Free** | 8 | 10% health, 25 stamina | all | ends paralysis, roots, slows, poison, bleeding, burning on oneself; works while held. *Decided* |
| **Frenzy** | 12 | 8% health, 30 stamina | all | blows and shots a third faster for 10 s. *Decided* |
| **Second Wind** | 16 | 40 stamina | all | heals a fifth of maximum health; long cooldown |
| **Pin** | 20 | 5% health, 20 stamina | all | roots one creature 4 s; creatures only |
| **Brace** | 26 | 30 stamina | warrior, gladiator, mercenary | `warded`, 15 s |
| **War Cry** | 32 | 10% health, 30 stamina | warrior | damage up a fifth for 10 s |
| **Eclipse Fist** | 32 | 10% health, 30 stamina | gladiator | the next unarmed blow surely paralyses |
| **Piercing Shot** | 32 | 10% health, 30 stamina | hunter | the next shot ignores armour |
| **Blood Price** | 32 | 20% health | warrior, mercenary | the next three blows add the health paid, shared among them |

### 4.7 What to build first, and what could go

Owner (2026-11-30): "we should think what we can remove, I am not sure."
Then: **"pile A for now"**: the first set below is what gets built; the
rest waits.

The list above has ninety-three spells. Each costs an icon, a cast
effect, a scroll, a rule for when adventurers use it, and a share of
every balance run. This is a proposal for cutting it to **a first set
of fifty-seven**, by four rules:

1. **Keep what a class is for.** Two to four signatures each: the ones
   that make the class play differently from its neighbours.
2. **Drop the second of anything.** Where two spells do the same job at
   different strengths, keep one.
3. **Drop what needs its own machinery for one spell.**
4. **Keep everything the owner asked for by name** (cures, Release, the
   warrior's two, Revive, raised skeletons, songs, shapes).

| Group | Keep (first set) | Leave for later, or drop |
|---|---|---|
| Common ladder (13) | all thirteen | - |
| Half-fighters (3) | Ember Lash, Second Skin | Scouring Wind (a second short bolt) |
| Half-casters (7) | Envenom, Blind, Hailfall, Sunwrath | Balefire (the ladder has bolts enough), Cinder Rain (a second area), True Sight (needs "see the hidden" for one spell) |
| Casters (4) | Glacial Maw, Homeward Gate | Rime Flare (a second bolt), Deep Veil (a longer Veil) |
| Mage (5) | Immolate, Cataclysm | Dread Wail, Wellspring, Ruin |
| Priest (6) | Radiance, Breath of Dawn, Life Dome | Sacred Word, Starfall (the priest heals; others bring damage), Heaven's Call (Revive is enough) |
| Cleric (6) | Purify, Restore, Hallowed Ground | Smite, Sanctify, Rekindle |
| Paladin (5) | Blessed Edge, Font of Life, Oathguard | Judgement, Sure Strike |
| Assassin (4) | Shadowstep, Death Mark | Hamstring (Snare does it), Shadow Seal |
| Berserker (4) | Unbound, Wild Rush | Stormcall, Bloodsong (a second Frenzy) |
| Monk (6) | Spirit Tether, Iron Poise, Clear Mind | Inner Flame, Stillness, Vigour |
| Bard (6) | Chorus of Hope, War Verse, Cradle Song | Marching Air, Dirge, Echo (casting twice touches every kind) |
| Druid (8) | Wolf Shape, Bear Shape, Mending Ring, Barkskin | Tortoise and Lynx Shapes (two shapes prove the machinery), Quake, Sunlance |
| Necromancer (7) | Wither, Raise Bones, Deep Venom | Swarm, Grave Flame, Raise the Fallen, Malison |
| Warrior spells (9) | Break Free, Frenzy, Second Wind, Pin, and one each: War Cry (warrior), Eclipse Fist (gladiator), Piercing Shot (hunter), Blood Price (mercenary) | Brace |
| **Total** | **57** | **36** |

Of the first set, the classes that exist today need **thirty-eight**
(the common ladder, the groups, the mage's, cleric's, paladin's and
assassin's, and the warrior spells but the mercenary's); the other
nineteen arrive with the seven new classes, one class at a time.

Nothing in the "later" column is lost: each is a table entry of a kind
the first set already builds, except True Sight and Echo, which need
machinery of their own.

---

## 5. Build orders

### 5.0 Rules for whoever builds this

Read `docs/PLAN.md` 2, 3.3 and 4, and section 6.0 of `docs/AI.md`:
its rules apply here unchanged. In addition:

- **Build the first set only** (the "Keep" column of 4.7). The owner
  chose it as a whole; names and numbers are still proposals, so show
  each step's spells (name, numbers) to the owner before art.
- **One kind at a time.** Each step builds the code for one `"kind"`
  with its first spell and its tests; the other spells of that kind are
  then table entries.
- **Spells are data.** A spell is an entry in `Data.SPELLS` with
  `"kind"` and the keys its kind reads. If a spell needs an `if` naming
  it in the rules, its kind is missing a key: add the key.
- **Numbers**: start from section 4, then run `tools/balance.gd` and
  `tools/compare_classes.gd`. Report to the owner; do not retune
  creatures or other classes to fit a spell.
- **Every spell needs** an icon, a cast effect in the view
  (`tools/make_art.py`), a scroll (ITEMS.md I7) and a line in
  `test_roster`.
- **Adventurers** use each kind by a reflex or an option of the AI
  engine (AI.md); a spell the AI never uses is not finished. Say in each
  step when the AI casts it.

### 5.1 Order

| # | Step | Builds | Needs |
|---|---|---|---|
| 1 | S0 Kinds and gates | `"kind"` on every spell; Magic gates; per-spell cooldowns; shares of mana | AI.md H2 (learned spells), ITEMS.md I7 (scrolls) |
| 2 | S1 The common ladder | the bolts, Snare, Bind | S0; AI.md H1, H2 |
| 3 | S2 Groups | half-fighters, half-casters, casters: `area`, `ward` kinds; `blinded` | S1 |
| 4 | S3 Revive, Veil, Gate | three small kinds | S1 |
| 5 | S4 Warrior spells beyond the two | Second Wind, Pin, Brace, the class ones | AI.md H3 |
| 6 | S5 Signatures of the classes we have | mage, cleric, paladin | S2; `aura` needs AI.md T1 |
| 7 | S6 Summons | Raise Bones | CLASSES.md C4; AI.md T1 |
| 8 | S7 Signatures of the new classes | with each class in CLASSES.md | each class's step |

### S0. Kinds and gates

**Read first:** `World.try_cast` whole, `Data.SPELLS`, `Combat.skill_cap`,
AI.md H2 and H3.

- Every entry of `Data.SPELLS` gets `"kind"`. `try_cast` becomes: the
  checks every spell shares (alive, known, gate, hold rule, cooldown,
  price, target), then `match spell["kind"]` calling one function per
  kind. Today's damage branch is `bolt`, the heal branch `heal`, the
  cure branch `cure`.
- **Gate**: `"magic": N` in place of `"level"` for mana spells:
  `int(e.skills.get("magic", 0)) >= N`, with the message "You need Magic
  N to cast <name>." Spells with `"sta"` keep `"level"`.
- **Old characters**: a spell already known stays known and castable
  even if the new gate is above the character's Magic (set a
  `"grandfathered"` list on the character when the save loads).
- **A share of mana**: `"mana_pct": 35` costs
  `maxi(1, e.max_mana * 35 / 100)`.
- **Cooldown of its own**: `"own_cooldown": true` uses
  `Entity.spell_ready` (AI.md H3) and leaves `cast_cd` alone.
- **Who**: `"who": "common"`, a group name (`"half_fighters"`,
  `"half_casters"`, `"casters"`), or a list of class ids. The scroll's
  class list (ITEMS.md I7) is worked out from it and from
  `Data.CLASSES[id]["magic_group"]` (a new key: `"half_fighter"`,
  `"half_caster"`, `"caster"`, or `""` for classes with no mana).
- Tests: every spell has a kind the engine knows and a gate; a mage with
  Magic 19 cannot cast Firebolt and with 20 can; a share-of-mana spell
  costs more for a larger pool; `test_spell_rules` passes with its
  checks unchanged.

**Built (2026-12-02).** Every spell has `"kind"` (bolt, heal, cure, ward;
`World.SPELL_KINDS`), `"who"`, and a gate: `"magic"` for mana spells (Spark
0, Mend 0, Cure Poison 10, Firebolt 20, Purify 25, Greater Mend 35, Release
45), `"level"` for Break Free (8) and Frenzy (12), which also have
`"own_cooldown"`. `try_cast` does the shared checks, then one function per
kind. `Combat.meets_gate`, `gate_text`, `spell_cost` (`"mana_pct"`) and
`spell_classes` are used by the world, the AI, the view and the scrolls,
whose class lists are now worked out from `"who"` (still today's limits:
Firebolt the mage's, Greater Mend and Purify the cleric's, until S1). The
magic group is the `"magic_group"` key of each class entry (folded in
once CLASSES C0 landed), read through `Combat.magic_group`; the rogue, in
no group of the plan, is a half-fighter. A character that knows a
spell its Magic does not reach (an older save) keeps it castable
(`Entity.grandfathered`, worked out on load).

What changes in play: a new mage casts Firebolt at Magic 20, which its
skill cap allows from about level 10 (it was level 3); a cleric's Greater
Mend asks Magic 35, Release Magic 45.

### S1. The common ladder

- Firebolt and Greater Mend lose their class limits (`"who": "common"`).
  This gives every class with mana a second bolt and the better heal:
  run the balance tools and report.
- Frost Shard, Arc Bolt, Thunderclap: `bolt` entries (an effect on a
  bolt already works for creatures: use the same keys, `"effect"`,
  `"effect_chance"`, `"effect_ticks"`).
- **`hold`**: needs a target the caster may harm, range, sight; applies
  `"effect"` for `"ticks"` through `apply_effect` (so creatures' control
  shares and bosses' shorter holds apply as they do today). Snare, Bind.
  Bind follows the paralysis rules: no effect on the `steadied`.
- **Player controls**: all spells cast from the quick slots or the
  Spells tab at the creature target, the friendly target (AI.md H1) or
  oneself, by what the spell's kind allows. No new keys.
- **Adventurers**: `fight.gd` already picks its strongest bolt it has
  mana for (`_attack_spell`); extend it to open with Snare on a fleeing
  target and Bind on a character about to cast, when it knows them.
- Tests: each bolt's damage lies in its scaled range over 1,000 seeded
  casts; Frost Shard slows about half the time; Snare stops a wolf
  moving and not striking; Bind on a boss lasts half as long; a second
  Bind inside the 2 seconds does nothing.

**Built (2026-12-02, owner's yes on the numbers).** Firebolt and Greater
Mend are `"who": "common"`. New: Frost Shard (Magic 30, 30 mana, 32-52,
range 7, 1.4 s, slows 3 s half the time), Arc Bolt (40, 40, 48-76, 7,
1.5 s), Thunderclap (70, 55, 72-112, 7, 1.8 s), Snare (60, 40, rooted 4 s,
range 6, 2 s), Bind (60, 55, paralysed 3 s, range 6, 3 s); scrolls 600,
1,200, 4,000, 2,500 and 3,000 gold at the magician. The new kind `hold`
(`World._cast_hold`) goes through `apply_effect` and counts as a hostile
act with no blow (`_damage(..., no_hit)`, plus threat). Holds are never
picked as "the strongest attack" (AI, view, balance tools: bolts only).
Adventurers open with Snare on a target running away and Bind on a
character that could cast (`Fight._opener`); their remembered attack spell
now also follows their Magic.

Balance tools: `tools/balance.gd` gives each class only its starting spells
(Spark since ITEMS I7), so it cannot show what Firebolt and Greater Mend for
everyone change; `compare_classes` is melee only. Measuring it needs the
tools to model bought spells: Balance's call.

### S2. Groups

- **`area`**: a point within range and sight; everything the caster may
  harm within `"radius"` (by `w.distance`) takes the spell as a `bolt`
  or `hold` would, each resisting on its own. Use `Senses.near` (AI.md
  A1) if built. Never hits friends or teammates. Each creature struck
  gains threat on the caster.
- **`ward`**: applies a helpful effect to the caster or a friend.
  Effects that change a number (`warded`, `blessed`, `shielded`) are
  read in one place each in `Combat`; list the places in your notes.
- **`blinded`**: halves hit chance (melee and ranged) and spell range.
- Adventurers: an `area` when three or more hostile creatures stand
  within its radius of its target; `ward`s when a fight starts.
- Tests: Hailfall on three wolves and a teammate standing together
  hurts the three and not the teammate; a blinded archer's range is
  halved; Second Skin's armour is gone after 30 seconds; True Sight
  shows a hidden assassin within 8 tiles and not at 9.

**Built (2026-12-02, owner's yes on the numbers).** The groups of pile A
for the classes that exist: Ember Lash (half-fighters, bolt, Magic 60, range
4), Second Skin (half-fighters, ward, Magic 100, armour +4 for 30 s),
Envenom (half-casters, hold, Magic 50, poison 8 a second for 8 s), Blind
(half-casters, hold, Magic 65, blinded 6 s), Hailfall (half-casters, area,
Magic 75, 40-60 within 2 of a point, slows 3 s), Sunwrath (half-casters,
bolt, Magic 90), Glacial Maw (casters, bolt, Magic 90, roots 2 s); scrolls
2,000 to 9,000 gold. True Sight is not in pile A, so its test waits with it;
Homeward Gate comes with S3's `gate`.

New kinds: `area` (`World._cast_area`: a point in reach and sight; every
foe the caster may harm within the radius, never friends or teammates,
even with safe mode off; each resists and turns on the caster) and `ward`
for mana spells (`World._cast_ward`: on a friend in reach, else the caster).
`apply_effect` now keeps a power on any effect given one, not only on damage
over time.

Where the number-changing effects are read, one place each:
- `warded`: `Combat.absorb` (its power on every blow, characters and
  creatures).
- `blinded`: hit chance in `Combat._sight`, used by `Combat.hit_chance` and
  `Combat.shot_chance`; reach in `Combat.reach`, used by `World.try_shoot`,
  `World._foe_target` (bolts, holds), `World._cast_area`, the creatures'
  gaze and rain (`World`), and the AI's fight spell (`fight.gd`).

Adventurers: a ward on themselves when a fight starts, an area spell when
three foes or more stand within its radius of the target (`Fight._opener`).

### S3. Revive, Veil, Gate

- **`revive`** (asked for by the owner): the target is a ghost
  (`e.ghost`) who is a friend, within range. A ghost stands on no tile
  that others need and `entity_at` may not return it: find how the view
  lets the player click the priest as a ghost (`World.touch_priest`) and
  how ghosts are stored, and target a ghost by **its tile** among the
  zone's characters, nearest to the tile given. Calls the same code the priest's service uses
  (`World.resurrect`), with the spell's share of health. Nothing the
  ghost dropped comes back by itself: its bag lies where it fell, which
  is where a teammate raises it, so it can pick it up. Adventurers who
  know it raise a dead teammate, and **you**: with a caster in your
  team, dying is no longer a walk to town. An adventurer teammate that
  can cast it does so as soon as no creature is on it; one that cannot
  waits by your bag as `docs/AI.md` 4.4 says. Adventurers do not become
  ghosts today (they wake at home after a while,
  `World._adventurer_dies`): for a **teammate** of the player that dies
  within 12 tiles of a living teammate who knows Revive, keep its body
  as a ghost for 60 seconds so it can be raised; after that it goes home
  as today.
- **`veil`**: sets `veiled` (see 3.5). Read `World.try_hide` and the
  places `e.hidden` is tested; `veiled` counts as hidden in each, and
  ends on any attack or harmful spell by the caster.
- **`gate`**: starts a 5-second count (`e.gate_at`, saved) cancelled by
  moving, being struck or acting; then `World.travel` to the home town's
  spawn (`e.home_zone`). Refused in a fight, as a ghost, or carrying the
  Relic.
- Tests: Revive raises a ghost at a quarter health and not an enemy's;
  Veil lasts 20 seconds through walking and ends on a blow; Gate takes
  the player home after 100 ticks still, and a blow cancels it.

**Built (2026-12-02, owner's yes on the numbers).** Revive (common, Magic
75, 70 mana, reach 6, a quarter of health, 3 s, scroll 6,000), Veil (common,
Magic 85, 60 mana, 20 s, 2 s, scroll 7,500), Homeward Gate (casters, Magic
100, 80% of mana, 5 s still, 5 s, scroll 10,000).

- `revive`: the ghost nearest the tile aimed at, within reach and sight, a
  teammate or not of the other side, raised by `World.resurrect` with the
  spell's share (a priest still gives all). An adventurer raised leaves its
  zone's dead list at once. A teammate of the player dying within 12 tiles
  of a living teammate who knows Revive waits a ghost for 60 seconds
  (`GHOST_WAIT_TICKS`), then goes home as before; a ghost's state is not
  saved for adventurers (after a load it simply goes home). Adventurers
  raise a teammate's ghost, the player's included, as soon as no creature
  is on them (`Reflexes._revive_reflex`). From the view, Revive aimed at
  yourself takes the nearest friendly ghost in reach.
- `veil`: `hidden` plus the effect `veiled`; while veiled, walking and
  blows taken do not break the hiding, the caster's own act does
  (`_act_breaks_stillness`), and so does the time running out. Every place
  that tests `hidden` is unchanged.
- `gate`: `Entity.gate_at` (saved as the ticks left); moving, acting or
  being struck closes it (`_gate_closes` in the stillness breaks); refused
  within 10 s of a blow (`GATE_CALM_TICKS`), as a ghost or with the Relic;
  only the player travels.

### S4. Warrior spells beyond the two

Entries only (the price, hold and cooldown rules are AI.md H3's), plus:

- "The next blow" spells (Eclipse Fist, Piercing Shot, Blood Price, and
  the paladin's Blessed Edge, Judgement and Sure Strike): one mechanism,
  `Entity.next_blow` (a small saved dictionary: what, how many blows
  left, until when), read in `try_attack` and `try_shoot` where the blow
  lands, cleared when used up or timed out.
- Pin is a `hold` limited to creatures (`"creatures_only": true`).
- Balance: these raise the melee classes' damage. Run the tools; report
  against PLAN 5.10.

**Built (2026-12-02, owner's yes on durations and cooldowns).** For the
warrior, gladiator and hunter, with the class at their level: Second Wind
(16, 40 stamina, a fifth of health back, 60 s), Pin (20, 5% health and 20
stamina, roots a creature 4 s at range 5, never a character, 15 s); War Cry
(warrior, 32, damage a fifth higher for 10 s, 60 s), Eclipse Fist
(gladiator, 32, the next fist blow that lands within 10 s surely
paralyses, 30 s), Piercing Shot (hunter, 32, the next shot that lands
within 10 s ignores armour, 30 s). Blood Price waits for the mercenary;
Brace is not in pile A.

`Entity.next_blow` ({what, left, until}, saved as ticks left) is read where
a blow lands (`try_attack`) and where a shot is rolled (`try_shoot`,
`Combat.roll_shot`'s `pierce`), spent when used, dropped when stale
(`World.next_blow_is`). War Cry is read in `Combat._melee_damage`
(`Data.WAR_CRY_DAMAGE`). Techniques may now take a target (Pin) and may cost
stamina only. Adventurers: Second Wind under half health, Pin on a creature
running away, their own spell when a fight starts.

Balance: `tools/balance.gd` casts only Break Free and Frenzy and
`compare_classes` none, so neither shows these against PLAN 5.10; that
needs the tools to cast them (Balance's call).

### S5. Signatures of the classes we have

Mage, cleric, paladin: entries of kinds built above, plus **`aura`**
(Hallowed Ground): a `ward` applied to every teammate within reach
(`Group.mates`, AI.md T1). Without a team an aura reaches the caster
only.

**Built (2026-12-02, owner's yes on strengths, cooldowns and prices).**
Pile A's signatures for the classes that exist: the mage's Immolate (Magic
100, 35% of mana, 120-180, burns 12 a second for 6 s) and Cataclysm (100,
150 mana, 180-260, 60 s of its own); the cleric's Restore (65, 45 mana,
90-135 on a friend) and Hallowed Ground (aura, 100, 90 mana, blessed +20%
magic resistance on teammates within 5 tiles for 30 s; alone, the caster);
the paladin's Blessed Edge (Magic 0 and level 10, 25% of mana: the next blow
that lands within 10 s disarms for 3 s), Font of Life (75, 25% of mana, a
third of health) and Oathguard (85, 60 mana, warded +4 and blessed +20% for
20 s). Scrolls 1,500 to 10,000 gold, offered to the class only.

New: the kind `aura` (`World._cast_aura`); the effects `blessed` (read in
`Combat.resist`) and `disarmed` (cannot strike or shoot); a gate of Magic
and level together; heals by a share of health (`"heal_pct"`); wards with
several effects (`"effects"`) or a readied blow. Adventurers open with a
ward or aura not running, or a bolt with a cooldown of its own when ready;
such bolts are never their usual bolt.

### S6. Summons

Owner (2026-11-30): the necromancer should raise skeletons "if we can".
We can, on top of teams.

- A `summon` spell names a creature template (new, not in any zone's
  spawn list, giving no experience, gold or drops) and a time.
- The raised creature gets `owner` (the caster's id, saved) and
  `expires` (a tick). It is scaled to the caster: its level is the
  caster's minus 5; its health and blows come from the template times
  that level.
- **Whose side it is on**: every rule that asks "may A harm B", "is B my
  enemy", "may B be targeted here" asks it of the **owner** instead
  (`World._can_harm`, `enemies`, `hostile_to`, `_valid_target`,
  `peaceful`, `friend`). One helper, `World.master(e)`, returns the
  owner's body or `e` itself.
- **What it does**: it is a member of a group of kind `"summon"` led by
  its owner (AI.md 3.7): it stands in a slot beside the owner, takes the
  owner's focus as its target, and follows through exits. It does not
  count toward a team's four.
- **Credit**: its kills are its owner's (experience, claims, loot
  ownership, war points). Threat from its blows goes to itself, so it
  draws attackers off its master: that is its use.
- **It ends** when its time is up, its owner dies, logs out or casts the
  spell again, or it is killed. Ending removes it from the world
  (`where`, the grid, the group). No corpse, no respawn.
- **One at a time** per caster (two for Raise the Fallen).
- Not in towns: the spell is refused on safe ground, and a summon whose
  master enters a town waits at the gate.
- Adventurer necromancers raise one when a fight starts and they have
  the mana.
- Tests: a raised skeleton attacks what its master attacks and never its
  master's side; a guard of the master's side does not attack it; its
  kill pays its master the experience; it vanishes at its time, on its
  master's death, and when raised again; it follows its master to
  another zone; a save round trip keeps it and its time; killing it pays
  nothing.

### S7. Signatures of the new classes

Built with each class (`docs/CLASSES.md` C1 to C7): the priest's and
monk's with C2 and C3, the necromancer's with C4 and S6, the bard's
songs with C6, the druid's shapes with C7, the berserker's with C1.

---

## 6. The owner's answers, and what is still open

**Answered (2026-11-30):**

1. **The common ladder: yes.** Every class with mana may learn
   Firebolt and Greater Mend.
2. **The assassin has mana**, like a paladin: it is a half-fighter with
   signatures of its own, not a warrior class.
3. **Revive: yes.**
4. **The list is too long**: "we should think what we can remove". The
   first set of fifty-seven in 4.7 is what gets built ("pile A for
   now").

**Still open:**

1. (Settled: the first set of 4.7 is built; the rest waits. Move a
   spell between the two columns whenever you like.)
2. *(Settled, built in S0: the Magic skill for mana spells, character
   level for warrior spells.)*
3. **The wanderer** has no signature spells. Give it one?
4. **Names**: every spell name here is a proposal. Rename freely.
5. **Prices**: nearly free at the bottom, about 10,000 gold at Magic
   100. Dearer?

---

## Sources

- [ImperiumAO manual, magic](https://manual.imperiumao.com.ar/magia) and
  its fifteen [class pages](https://manual.imperiumao.com.ar/clases)
  (each lists the class's spells with mana, energy, the Magic skill
  needed and whether a shop sells the scroll), and two spell pages
  (`/magia/metamorfosis-lobo`, `/magia/arma-magica`), read 2026-11-30.
  Taken: the shape of the spell book (the common ladder, the three
  groups, signatures, the Magic gate, share-of-mana costs, energy
  abilities for classes with no mana, what a shape changes). Not taken:
  any spell's name, words, numbers or price.
