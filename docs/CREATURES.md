# Creatures design

How IridiumAO's creatures are built, from a study of ImperiumAO's bestiary
(182 creatures with level, health, hit, defence, attack power, evasion,
attack speed, special attacks, resistances, drops and home zones, from
manual.imperiumao.com.ar, 2026-11-30). As always: we take the **shape**;
names, numbers, art and abilities are ours. Read with `docs/WORLD.md`
(where creatures live) and `docs/PLAN.md` 5.4 (the stat scale).

## Where it stands (2026-12-03)

**Planned (owner, 2026-12-03, `docs/TWEAKS.md`):** R4, creatures appear on a
random free tile of their map at every (re)spawn, never on a safe tile or
near a player or exit; **bosses keep their lair**; counts and kinds per map
unchanged. R1, no creature glows, bosses included.

**Done:**
- Step 1, model and abilities (World Phase C, 13cbc0c8): creature spells
  apart from character spells, the effects, the status badges, attack
  speed, control share and shrug.
- Step 2, bestiary marks and challenges (13cbc0c8): bronze, silver and
  gold marks at 10, 50 and 250 kills (`BESTIARY_TIERS`, `BOSS_MARKS`) and
  three challenges (`FEATS`). "Alone" was left out: a single-player game
  always meets it.
- Step 3, each region's creatures: Phase D (c8a5cce9), E (e75fb3f0),
  F (4ebf83c5), the regional skins and new dungeons (59c0f6c1), bosses of
  their own for those dungeons (7106b073), and the Maps line's places
  (a8d16727, c0a9747d, Balance's changes 22c23759). `Data.NPCS` now holds
  142 creatures.
- Step 4, materials, in part: rare materials dropped for the finest
  recipes (ITEMS I3 and I5, ee162de1).
- Art: every creature in the new style (8ebcb209, in the game 48828066),
  boss glow and health bar (f7f72b17), the newest ones (a8d16727,
  df4114e3).

**Next steps:**
1. New creatures arrive with the Maps line's next places (`docs/MAPS.md`
   14: the Sealed Gaol, Sunwell, the border forts). Each one goes through
   Balance's check and line B's art, as this round's did.
2. The rest of step 4: materials for crafts not yet built (PLAN 7.3).
   Waits on those craft steps.
3. Check that section 3.3's ladders still match `Data.NPCS` (the table
   was written before most creatures existed). Anyone can do it.

**Open questions:**
1. Do bosses resist paralysis or ignore it? (`docs/DECISIONS.md` 10.)
2. Which boss heals itself? (DECISIONS 21, waits on `docs/AI.md` A9.)
3. Big bosses: drawn big only, or on several tiles? (DECISIONS 25.)
4. Should the Isle's creatures give less experience, as IAO's give a
   quarter, now that the tutorial quests exist? (`docs/WORLD.md` 6,
   question 2.)

---

## 1. What IAO's bestiary teaches

1. **Families with a fixed identity.** Every creature belongs to a family
   (IAO has 31), and the family decides how it fights:
   - canines are fast and go into a rage;
   - big cats attack fast (every 1.4-1.6 s instead of 2 s), dodge a lot and
     leap at you;
   - large beasts (bears, rhinos, elephants) have a lot of health and armour
     and charge;
   - serpents and spiders poison, in three strengths;
   - slimes barely hit but have huge health and evasion;
   - wisps and elementals use magic, shrug off part of every spell and
     resist control;
   - golems have the most armour, crush and shake the ground, and cannot be
     put to sleep;
   - zombies are slow (2.6 s) but hit very hard; skeletons are armoured;
   - spectres see through stealth and cannot be burned;
   - medusas turn you to stone with a look; ogres crush; orc-like warbands
     shout to buff each other; giants throw rocks and stun;
   - dragons breathe over an area and resist almost all control;
   - sea creatures live and move only in water.
2. **Ladders across regions.** The same archetype comes back reskinned and
   stronger in each climate:
   - wolf (10) → winter wolf (14) → shadow wolf (16) → alpha (20) → snow
     warg (25) → arctic wolf (33) → frost wolf (45);
   - wisps in five colours from 20 to 40;
   - slimes of water, earth and wind from 8 to 20;
   - skeletons, then arctic, warrior, guardian and possessed skeletons, from
     12 to 44.
   The player learns a family once and meets it again, harder, in a new
   place.
3. **Abilities grow with level.** Below level 10, 15% of creatures have a
   special attack; at 10-19, 38%; at 20-29, 74%; at 30-39, 83%; at 40-49,
   91%; at 50+, all of them. Early fights are plain trades of blows; late
   fights are about reading the creature.
4. **Control resistance in steps.** Paralysis lasts 100%, 80%, 60% or 40% of
   normal, and some creatures shrug it off entirely 20%, 40%, 65% or 80% of
   the time. Many are immune to sleep. Strong casters take a flat amount
   off every spell (15, 20 or 30).
5. **Attack speed is part of identity:** 1.4 s (cats, bats, wisps), 2 s
   (most), 2.4-2.6 s (zombies, ogres, golems, dragons).
6. **Roles inside a band.** At the same level there is fodder (low health),
   standard, brutes (2-3x health), elites, mini-bosses (about 10x) and
   bosses (25x or more, with an area attack).
7. **Drops are mostly materials:** pelts, claws, venom sacs and the like,
   used for crafting, plus a rare item (about 1%).
8. **The bestiary is a goal in itself.** Kill counts give bronze, silver
   and gold marks (10, 50 and 250, fewer for big creatures) with a small
   reward each. Each creature also has four challenges: kill it in 15
   seconds, without being hurt, alone, and 10 within 10 minutes.

**IAO's curve, as a shape** (median of the ordinary creatures, health and
top hit; units are IAO's, not ours):

| Levels | Health | Top hit | Defence | With a special attack |
|---|---|---|---|---|
| 1-9 | 200 | 28 | 0 | 15% |
| 10-19 | 400 | 58 | 0 | 38% |
| 20-29 | 1,040 | 148 | 4 | 74% |
| 30-39 | 2,060 | 195 | 8 | 83% |
| 40-49 | 5,500 | 242 | 14 | 91% |

Health roughly doubles every 10 levels and then jumps in the endgame; hit
grows much more slowly. Our own numbers follow this **shape** on our scale
(PLAN 5.4) and are set with `tools/balance.gd`, never copied.

---

## 2. Where we are today

*As it was on 2026-11-30; see "Where it stands" for now.* Seventeen creatures, levels 1 to 20. Each has one blow; three cast one
spell (`casts`). There are no special attacks, no control resistance other
than bosses taking half of paralysis (`BOSS_EFFECT_SHARE`), and one attack
speed for all of them (`ATTACK_DELAY`). The status-effect system
(`Data.EFFECTS`, `World.apply_effect`) exists and only holds paralysed and
steadied.

---

## 3. Our creature model

### 3.0 Movement (owner's report, 2026-11-30)

- **Creatures walk a little slower than characters**, as in IAO:
  characters take 3-4 ticks a tile, creatures at least 6
  (`World.CREATURE_MIN_MOVE_DELAY`, applied when a creature is made).
- **A creature at a diagonal to its target waits one of its steps before
  stepping round to face it** (`Entity.flank_until`). Without this a
  creature mirrored every sidestep and a person could never get past one
  (`test_slip_past_creature` plays it with human timing, a decision every
  0.4 s, and fails without the wait). Face to face, fights are unchanged.

### 3.1 New fields on a creature template

| Field | Meaning | Default |
|---|---|---|
| `role` | `fodder`, `standard`, `brute`, `elite`, `miniboss`, `boss`: scales health and experience | `standard` |
| `attack_delay` | ticks between blows; 12 fast, 16 normal, 21 slow (IAO's 1.4 / 2 / 2.6 s, on our 16-tick swing) | 16 |
| `abilities` | list of ability ids (3.2), each with a chance per blow or a cooldown | none |
| `control` | share of paralysis and other control it takes: 1.0, 0.8, 0.6 or 0.4 | 1.0 (boss 0.5 today) |
| `shrug` | chance to ignore a control effect entirely: 0, 0.2, 0.4, 0.65 or 0.8 | 0 |
| `ward` | flat damage taken off each spell | 0 |
| `traits` | `sees_hidden`, `no_sleep`, `water_only`, `fast_walker`, `regenerates` | none |
| `materials` | crafting drops (3.4) | none |

### 3.2 Creature abilities and spells (ours)

Owner's rule (2026-11-30): **creatures have their own spells, separate from
the characters' spells**, as in IAO (its creature attacks such as poison
bites or petrifying gazes are not in the player spell book). So:
- `Data.CREATURE_SPELLS` holds every creature ability and creature spell.
  Today's creature spells (`hex`, `chill`, `arrow_shot`) move there out of
  `Data.SPELLS`, which keeps only the characters' spells.
- A character can never learn or cast a creature spell, and a creature
  never casts from `Data.SPELLS`. A test checks both tables share no id.
- Both use the same status effects (`Data.EFFECTS`: poisoned, bleeding,
  slowed, stone, dread, rooted), so a "poisoned" from a viper and one from
  a future player spell behave the same and are cured the same way.

| Ability | Effect | Used by (families) |
|---|---|---|
| **Venom I / II / III** | on hit, poison: damage every second for 5 s; three strengths | serpents, spiders, scorpions, toads, thornbacks |
| **Rend** | on hit, bleeding for 4 s; stacks twice | big cats, bears, crocodiles, raiders |
| **Fury** | below half health, attacks 30% faster | canines |
| **Pounce** | leaps up to 3 tiles to reach you; the first blow can't be blocked | big cats, raptors |
| **Charge** | runs in a line and knocks you back one tile, dazed 1 s | large beasts, goats |
| **Crush** | slow, heavy blow that stuns 1 s | ogres, golems, giants |
| **Tremor** | stuns everyone within 2 tiles for 1 s (cooldown) | golems |
| **Rally** | gives nearby allies of its family +20% damage for 8 s (cooldown) | warbands, raiders, faction captains |
| **Frost Breath** | cone of 3 tiles; slows movement and attacks for 3 s | frost canines, frost wisps, winter casters |
| **Rot Breath** | cone; poison and -20% healing received for 5 s | ghouls, bog wisps |
| **Stone Gaze** | in sight, after a 1 s warning: stone for 2 s (cannot act) | basilisks, gorgon-like serpents |
| **Dread** | you cannot attack for 2 s; can still move and drink | mummies, banshees, vampires |
| **Root** | cannot move for 3 s, can still act | thornbacks, web lurkers |
| **Thrown Rock** | ranged physical blow, stuns 1 s | giants, trolls |
| **Fire Rain / Frost Rain** | area 5x5 around a tile, less damage away from the centre; telegraphed on the ground first | drakes, dragons, frost wyverns, sea serpents |
| **Bolt** | ranged magic damage (today's `hex` and `chill`) | casters, wisps, spectres |
| **Siren Song** | area: you walk toward her for 2 s | sirens |

Rule of thumb from IAO: no abilities below level 5, at most one below 15,
two from 20, and bosses always have an area attack shown on the ground
before it lands.

### 3.3 Families and ladders

Each family has a look, a sound, a behaviour and a ladder through the
regions of `docs/WORLD.md`. Names are ours. **New** marks creatures that
don't exist yet.

| Family | Identity | Ladder (level, place) |
|---|---|---|
| **Vermin** | weak, come in groups | field rat (1, Isle), giant rat (6, Isle), bone rat (18, Catacombs, new) |
| **Insects** | armoured, slow | ground beetle (2, Isle), carapace beetle (20, Elderwood, new), giant scorpion (32, Ashen Dunes, new, Venom II) |
| **Crustaceans and shore** | coast strips, low threat | shore crab (1, Isle, new), hermit crab (16, Gull Coast, new), reef crab (44, Black Isles, new) |
| **Canines** | fast, Fury | wolf (4, Isle), Greymane, a pack leader (mini-boss 5, Isle, new), grey wolf (15, Thornhold, new), frost wolf (26, Frostmarch, new), snow warg (34, Glacier Reach, new, Frost Breath), rime hound (44, Rime Caverns, new) |
| **Big cats** | fast attacks, high evasion, Pounce, Rend | lynx (20, Elderwood, new), dune stalker (35, Ashen Dunes, new), snow leopard (32, Rimewood, new) |
| **Large beasts** | lots of health and armour, Charge | boar (6, Isle), brown bear (22, Barrow Hills, new, Rend), mountain goat (26, Greyrock Pass, new), polar bear (40, Glacier Reach, new, Rend and Charge), dune rhino (36, Ashen Dunes, new) |
| **Serpents** | poison | adder (5, Isle, Venom I), marsh viper (18, Mirefen, new, Venom II), sand cobra (30, Ashen Dunes, new, Venom II), basilisk (36, Ashen Dunes, new, Venom II and Stone Gaze), sea serpent (47, Black Isles, new, Frost Rain) |
| **Arachnids** | poison, webs, from holes | cellar spider (4), spider (9, Isle, Venom I), web lurker (12, Isle, Root), Broodmother (boss 15), cave weaver (24, Old Catacombs, new, Venom II), black widow (34, Greyrock Pass, new, Venom III) |
| **Slimes** | barely hit, huge health and evasion | bog slime (18, Mirefen, new), mud slime (24, Sunken Fields, new), frost slime (30, Frozen Shore, new) |
| **Amphibians** | poison skin | swamp toad (16, Mirefen, new, Venom I), bull toad (22, Mirefen, new) |
| **Wisps** | magic, Bolt, `ward` 30, control 0.8; one colour per region | marsh wisp (20, Mirefen, new), frost wisp (30, Rimewood, new, Frost Breath), ember wisp (38, Ember Peaks, new) |
| **Plants** | rooted, slow | thornback (24, Elderwood, new, Root and Venom I), carrion bloom (28, Sunken Fields, new, ranged Venom) |
| **Golems** | most armour, Crush, Tremor, no sleep, control 0.6 | rock golem (28, Greyrock Pass, new), ice golem (42, Rime Caverns, new), magma golem (42, Ember Deep, new) |
| **Undead** | slow, hit hard, no sleep | skeleton (20), ghoul (24, Rot Breath), bone guard (30, Sunken Crypt, new, armoured), rime skeleton (33, Glacier Reach, new), Bone Knight (boss 34), tomb mummy (37, Ashen Dunes, new, Dread) |
| **Spectres** | see stealth, magic, can't burn | wraith (26), barrow wight (30, Sunken Crypt, new, Dread), banshee (45, Rime Caverns, new, Dread and paralysis) |
| **Outlaws** | people with gear; drop gold and gear; Rend or Bolt | bandit (8, Isle), bandit archer (9, Isle), hedge mage (17), highwayman (20, Thornhold, new, Rend), smuggler (18, Gull Coast, new), tomb robber (32, Ashen Dunes, new) |
| **Trolls and giants** | big, Thrown Rock, regenerate | snow troll (30, Frostmarch, new, `regenerates`), frost giant (40, Glacier Reach, new, Crush), ash giant (44, Ember Peaks, new) |
| **Fire folk** | fast, burning blows, see stealth | fire imp (40, Ember Deep, new), salamander (40, Ember Peaks, new, burning) |
| **Drakes** | the dragon line: area breath, control 0.4, shrug 0.65 | ice wyvern (44, Rime Caverns, new, Frost Rain), drake (44, Ember Peaks, new, Fire Rain), Rime Wyrm (boss 50), Ashen Dragon (boss 54) |
| **Sea folk** | water only | siren (46, Drowned Hold, new, Siren Song), Leviathan (boss 55, water only) |
| **Pirates** | crews of melee and gunners | cutthroat (44, Black Isles, new, Rend), powder gunner (45, Black Isles, new, ranged), corsair captain (elite 48, new, Rally) |
| **Faction soldiers** | see `docs/FACTIONS.md`; guards, patrols, captains, generals, with Rally | per side, 15-50 |

That is about 80 creatures in all (IAO has 182), enough for every area to
have three to five kinds and every dungeon floor its own.

### 3.4 Drops and materials

- Every family drops a material: pelt (canines, cats, beasts), fang or claw
  (predators), venom sac (serpents, spiders), silk (spiders, already in),
  bone (undead), slime gel, wisp essence, scale (drakes). These feed
  leatherwork and tailoring, alchemy (PLAN 7.3) and the best smithing
  recipes.
- One rare item per creature at about 1%, often its family's signature: a
  basilisk eye ring that resists Stone Gaze, a bear claw talisman.
- Gold comes mainly from outlaws and pirates, as now; beasts drop little or
  no gold.

### 3.5 Bestiary goals

The bestiary (B) already has ranks (5, 20, 60 kills: `BESTIARY_TIERS`) and
three feats (`FEATS`: within 12 s, unhurt, 5 in 3 minutes). Moved to IAO's
shape:
- **Marks** at 10, 50 and 250 kills (fewer for bosses and big creatures,
  set per creature), each paying once: a little gold, then a material
  bundle, then a title ("Wolfbane").
- **Four challenges** per creature, paid once: kill it within 15 seconds of
  the first blow, without losing health, alone (no summons or helpers), and
  10 of them within 10 minutes.

---

## 4. Build order

*Step 1 built 2026-11-30 (WORLD Phase C):* `Data.CREATURE_SPELLS` (creature
bolts moved out of `Data.SPELLS`), effects poisoned, bleeding, slowed,
stone, dread, rooted, dazed and fury; Venom I-III, Rend, Root, Fury, Charge
and Stone Gaze; creature attack speed, `control` and `shrug` (bosses keep
0.5), `ward`; status badges over the health bar. On the Isle: adder (Venom
I), spiders (Venom I), web lurker (Root), Broodmother (Venom II, Root),
Greymane and the Rat Matron (Fury), boar (Charge), bandit (Rend). Shore
crab, adder and Greymane are new. The Isle's creatures were moved to their
1-15 levels along the curves of the creatures already tuned (health
18.5 L^0.84, top hit 3.6 L^0.59, attack 4 L^0.77, evasion 2.9 L^0.93,
experience 7.5 L^1.21).

1. **Model and abilities** (with WORLD Phase C): `Data.CREATURE_SPELLS`
   split out of `Data.SPELLS`; status icons over the health bar (poisoned,
   bleeding, slowed, stone, dread, rooted, paralysed); the new fields, Venom,
   Rend, Fury, Charge, Root and Stone Gaze on top of `Data.EFFECTS`;
   creature attack speed; control share and shrug (bosses move from
   `BOSS_EFFECT_SHARE` to `control`). Re-level the Isle creatures for the
   1-15 bands; add shore crab, adder and Greymane.
2. **Bestiary marks and challenges.** *Built (13cbc0c8).*
3. **Each region's creatures arrive with its WORLD phase** (D, E, F),
   tuned with `tools/balance.gd`: every class must beat each band's
   standard creature at the band's level, and lose to a brute 5 levels up.
   *Built for D, E and F (c8a5cce9, e75fb3f0, 4ebf83c5) and since.*
4. **Materials** arrive with the crafts that use them (PLAN 7.3).

### 4.1 Tests

- Each ability does exactly what its row says (one test per ability), and
  ends on time.
- `Data.SPELLS` and `Data.CREATURE_SPELLS` share no id; a character cannot
  learn or cast a creature spell.
- Control share and shrug: a 0.4-control creature is paralysed for 40% of
  the time; one with 0.8 shrug ignores about 80% of attempts (seeded RNG).
- Attack speed: a 28-tick creature lands blows faster than a 52-tick one.
- Abilities by level: no creature below level 5 has one, none below 15 has
  two (data check).
- Bands: every creature sits inside its area or floor band.
- Bestiary: marks pay once; each challenge pays once and only when its
  condition held.

---

*Northern step built 2026-11-30 (WORLD Phase E):* frost wolf, snow troll
(regenerates), frost slime, frost wisp, walrus, snow leopard, rime skeleton,
snow warg, rime crawler, polar bear, frost giant (thrown rock), ice golem,
winter shaman and ice wyvern (frost rain), rime hound, banshee, and the Rime
Wyrm. A drake drawing (a body with beating wings) joins the art script.

## 5. Owner's answers (2026-11-30)

1. Status effects on you show as icons over the health bar, as in IAO.
2. No slime splitting: stay as close to IAO as possible.
3. Creature spells are separate from character spells (3.2).
4. Names stay ours; the rule is "as close to IAO as we can" in structure.
