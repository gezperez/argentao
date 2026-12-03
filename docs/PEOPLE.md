# People: townsfolk, adventurers and the AI behind them

Owner's direction (2026-11-30): the sides need other people in the world.
Towns should be alive, with people you can watch walking to the merchant to
buy something. Not everyone should attack *you* when others of your side
stand nearby. This document designs that, before Phase H's faction events
(which these people will contest).

Read with `docs/FACTIONS.md` (sides, law, points), `docs/CREATURES.md`
(abilities) and `docs/PLAN.md` (the simulation's rules: node-free, ticked,
seeded, tested headless).

## Where it stands (2026-12-03)

**Done** (all in `main`):

- The design and the 10,000 gold rule: `4f6b9dde`.
- P1 Everyone can fight everyone: `a506942b`.
- P2 Adventurers: `c4215173`.
- P3 Living towns: `ae3b8841`.
- P4 The roster and sessions: `2d5e7d2c`.
- P5 The sides at war: `a5fe0e68`.
- Built on top since, in `docs/AI.md`: the reasoner (A4 `6a5aa281`),
  creatures and townsfolk on the same engine (A5 `3bae0ec7`, A6
  `2077c1fd`, which deleted `sim/brain.gd` named in P2), and teams with
  you (T1 `142313af` to T5 `17c3171b`).

**Next steps** (nothing is planned yet for the next round; these are
what this file still leaves open):

1. Grow the online peak from 600 to 1,000 (7.3, 7.6; `PEAK` in
   `sim/sessions.gd`). Waits on the owner and on the frame time
   (`docs/SPEED.md` work).
2. Trading with adventurers and duels (8, "Later"). Not planned in any
   file yet (`docs/AI.md`, its open question 5).
3. Army gear for adventurers who serve in an army (P5: "army gear
   later").
4. A friends list (7.6: "later").

**Open questions for the owner:**

1. Raise the online peak to 1,000 now, or keep 600 until the world grows
   again?
2. Trading and duels with adventurers: wanted in the next round? Which
   first?
3. Should adventurers in an army wear their army's gear, as you do?
4. A friends list: wanted?

---

## 1. What we want

1. **Living towns.** Townsfolk and adventurers walk the streets with a
   purpose: to the merchant to buy potions, to the banker, to the smith,
   to the healer, to the harbour, or just to the square to wait. You can
   see where each one is going and why.
2. **Other adventurers.** Characters like you, controlled by the game:
   name, race, class, level, skills, gear, potions, a side and a home town.
   They hunt in places that suit their level, come back to resupply, travel,
   level up over time, and die and wake like you.
3. **Fights that spread out.** A creature or an enemy fights whoever makes
   most sense, not always you. If allies of yours stand nearby, the enemy
   splits its attention, and your allies help you.
4. **The sides feel populated.** Enemy-side adventurers decide whether to
   attack you by the odds (your level, their friends, yours), as players do
   in IAO. Killing them pays faction points as IAO's player kills do.
5. **Same rules as you.** No cheating: the same cooldowns, stamina,
   potion delay, skill caps, level-gap rule and town law.

---

## 2. What the best practice says (research, 2026-11-30)

- **Pick the architecture by the job.** Behavior trees are the most used
  and the easiest to read, but every reaction has to be written by hand.
  GOAP plans sequences of actions itself; it pays off only with a large
  action space and is heavy to tune. Utility AI scores every option and
  picks the best; it suits many agents with emergent but believable
  choices, at the cost of tuning curves. Most shipped games mix them: a
  utility layer picks *what* to do, a small scripted layer does *how*.
  Choice for us: **utility on top, small state machines below** (section 4).
- **Smart objects and smart areas.** The place advertises the action and
  holds its details (a shop counter knows how buying works), so one "use"
  action serves many places and new places need no new AI. This is how
  daily life is simulated in open worlds. Choice for us: **town spots**
  (section 5).
- **Threat tables (MMO aggro).** Each fighter keeps a table of who has
  threatened it (damage done, healing given to its foes, nearness) and
  attacks the top of it, switching only when someone clearly passes the
  current target. Choice for us: **every fighter has a threat table; the
  player is just another entry** (section 6).
- **Attack tokens.** A target holds a few "tokens"; an attacker must hold
  one to strike. Those without one keep moving, flank or pick another
  target. Used in DOOM (2016) and many action games to stop swarming.
  Choice for us: **a melee and a ranged token pool per target** (section 6).
- **Simulation level of detail (S.T.A.L.K.E.R.'s A-Life).** Only agents
  near the player run fully ("online"); the rest run a cheap "offline"
  layer where fights are settled by chance, so the world keeps moving
  off-screen. Choice for us: **online in your zone, offline elsewhere**
  (section 7).

Sources: see the end of this document.

---

## 3. Who lives in the world

| Kind | Fights? | Moves? | Examples |
|---|---|---|---|
| **Fixed folk** | no | stays at its spot | merchant, banker, smith, healer, harbour master, recruiters (today's folk) |
| **Townsfolk** | no (flees) | walks town routines | porter, citizen, fisher, guard off duty, child |
| **Adventurers** | yes | hunts, travels, shops | "Brann, level 23 dwarf warrior of the Concord" |
| **Soldiers** | yes | patrols, guards | today's guards, patrols, captains, generals |
| **Creatures** | yes | wanders, hunts | today's creatures |

Townsfolk and adventurers are new. Soldiers and creatures move to the new
targeting (section 6). Fixed folk stay as they are, but become **town spots**
that others walk to.

### 3.1 Adventurers

- Made from the same tables as you: `Data.CLASSES`, `Data.RACES`, gear from
  `Data.ITEMS`, skills grown by practice, the level cap and curve. An
  adventurer is an `Entity` with `kind = "adventurer"`.
- **Side** (Concord, Unsworn, or Host army member), **home town** (one of
  their side's or a free one), and later an **army and rank** (Phase G).
- **Personality** (three numbers, 0-1, set at birth, saved): *bold*
  (fights longer, attacks at worse odds), *greedy* (hunts longer, sells
  more, loots), *loyal* (helps allies, answers faction events).
- **Names** from original syllable lists per race (no names from IAO or AO).
- **A population like a busy server** (owner, 2026-11-30: IAO had about a
  thousand players online). See 7.3 for the numbers and how the world grows
  to hold them. Spread by level like a real server: many low, fewer high
  (7.4). New ones are born on the Isle now and then and work their way up.
- **Wealth** (7.4): a few carry the best gear money buys, and gold; when
  one dies in the open, its bag is worth running to.

### 3.2 Townsfolk

- Cheaper than adventurers: no gear, no skills, a few hit points; they flee
  any fight. A town has 4-10 depending on size.
- They give the town its life: walking between spots, waiting at the
  counter, sitting at the fountain, leaving through the gate and coming
  back.

---

## 4. The brain

Two layers, both in `sim/` (node-free, seeded, tested headless).

### 4.1 Top: what to do (utility)

Every **decision tick** (staggered: each agent every 10 ticks, half a
second) an adventurer scores the activities it could do and keeps the best,
with a small bonus for the one it is already doing (so it does not flicker
between two).

| Activity | Rises with | Falls with |
|---|---|---|
| **Hunt** (in a zone of its band) | full health and supplies, greed, xp to gain | low potions, full bag |
| **Resupply** (town: sell, buy potions, bank) | few potions, full bag, gold to spend | being far from a town of its side or a free one |
| **Heal** (healer, or rest in town) | low health, poison, bleeding | gold short for the healer (rests instead) |
| **Travel** (to a better hunting zone) | zone band below or above its level | being mid-fight |
| **Fight** (an enemy or creature in sight) | threat on it, boldness, allies near | low health, enemies outnumbering |
| **Assist** (help an ally under attack) | loyalty, the ally's health falling | own low health |
| **Flee** | health under a threshold that boldness lowers | being cornered |
| **Answer an event** (Phase H) | loyalty, side | distance, low level for the event |
| **Idle in town** | nothing better to do | anything else |

Each score is a product of simple curves (0 to 1) on a few inputs, kept in
one table (`Data.AI_CURVES`) so it can be tuned without code. Townsfolk use
the same layer with only *Errand*, *Idle* and *Flee*.

### 4.2 Bottom: how to do it (small state machines)

Each activity is a short script of steps, run every tick:

- **Hunt**: pick a creature of its band nearby (with no other adventurer
  already on it: the claim rule in 6.4) → walk to it → fight → loot → next.
- **Resupply**: walk to the merchant's spot → wait for the counter → sell
  loot, buy potions to its target count → walk to the banker if carrying
  gold above its comfort → leave town.
- **Heal**: walk to the healer → pay → or sit at a rest spot until well.
- **Travel**: route over the zone graph (exits and harbours, as the quest
  arrow does: `World.way_toward`) → walk to the next exit → cross.
- **Fight / Assist**: combat micro (6.5).
- **Flee**: walk away from the threat toward the nearest safe town or exit;
  drink a potion when it can.

All walking uses the existing `path_step` (breadth-first, bounded), plus
**route caches to town spots and exits** per map, built once, so a hundred
walkers do not each search the whole map.

### 4.3 Seeing what they think

- An **AI debug overlay** (F3, off by default): over each agent its
  activity and target ("Resupply: merchant", "Hunt: wolf"), and its threat
  table's top entry.
- **They talk** (owner's answer: yes). Short lines in a speech bubble over
  the head for three seconds, also in the console's Talk filter:
  - **Situations:** shopping ("Twenty red potions, please."), low supplies
    ("Out of potions again..."), heading out ("Anyone for Greywood?"),
    meeting a friend of the side ("Dawn keep you!"), taunting an enemy
    ("Run back to Cinderfall!"), asking for help when hurt ("Help me,
    over here!"), thanks after help, looting a rich bag ("Mine!"), dying,
    levelling up, a faction event starting.
  - **Little exchanges** between two people nearby: a question and an
    answer ("Anyone for Greywood?" / "I'll come."), sometimes leading to
    a party forming (P5).
  - Lines come from tables per situation, side and personality (a bold
    Unsworn taunts, a loyal Concord citizen greets), in our own words.
  - **Rate limits** so it never floods: each person speaks at most once in
    20 seconds, at most three bubbles on screen at once, nearest first.

---

## 5. Living towns: town spots

Every town gets **spots**: tiles that advertise an action and a capacity.
They are generated with the town (`map_gen`) and saved with the map.

| Spot | Action | Capacity | Who uses it |
|---|---|---|---|
| Merchant's counter | buy, sell | 1 at the counter, 3 waiting | adventurers, townsfolk |
| Bank | deposit, withdraw | 1 + 2 waiting | adventurers |
| Forge | craft | 1 | adventurers with materials |
| Healer | heal for gold | 1 + 2 | wounded adventurers |
| Harbour | sail | any | travelling adventurers |
| Recruiter | join, rank up | 1 | adventurers at the level |
| Fountain, benches | idle, rest | 4 | everyone |
| Gate | leave, arrive | any | everyone |

- A walker books a spot (or a place in its queue) before walking there,
  so they do not pile up at the counter.
- **Getting past each other** (the owner's earlier report of being blocked
  by creatures applies here too): two friendly walkers facing each other
  swap tiles; a walker blocked for a second by a friendly one steps aside;
  any townsperson or same-side adventurer yields to you (moves aside when
  you push against it). Nobody friendly can block a doorway.
- Townsfolk have a **routine**: a loop of 3-6 errands (counter, fountain,
  gate, bench...), each with a wait, with some randomness so two towns
  never look alike.

---

## 6. Fighting with more than one target

### 6.1 Generalised combat

Today a creature can only fight the player (`_can_harm` refuses anything
between two entities of the same kind; the creature AI only looks at
`player`). This changes first (phase P1):

- Any two entities can fight if the rules allow it: creatures against
  adventurers and you; soldiers against enemy-side adventurers and
  soldiers; adventurers against creatures and enemy-side adventurers.
- Rules that today ask "is this the player?" (stamina, potions, Resistance
  skill, death bags, faction points, home town) ask "is this a character?"
  (player or adventurer).

### 6.2 Threat tables

- Every fighter keeps `threat`: entity id -> number.
- Damage dealt to it adds its amount; healing a foe of it adds half the
  healing; being in its aggro range adds a little each second (so the
  nearest is picked when nobody has struck yet); threat decays slowly.
- It attacks the top of the table; it switches only when another passes
  the current target by 10% in melee range or 30% at range (MMO practice),
  so targets do not flicker.
- Clerics drawing threat by healing, and warriors by standing in front
  and hitting hard, comes out of this naturally.

### 6.3 Attack tokens

- Each character carries **3 melee tokens and 2 ranged tokens**. An
  attacker must hold one of its target's tokens to swing or shoot at it;
  it releases the token after a few seconds or when it stops attacking.
- Without a token an attacker picks the next target on its threat list
  (often one of your allies), or circles and waits.
- So a pack of wolves on you and two friends spreads out instead of all
  biting you, and a big fight reads clearly. Creatures with "boss" ignore
  tokens (a boss fights whom it likes).

### 6.4 Claims (IAO's "esa criatura es tuya")

- The first character to strike a creature claims it (a ring on the floor,
  as IAO draws). Same-side characters do not join a claimed fight unless
  the claimer asks for help by falling below half health (adventurers
  "ask" automatically). Enemy-side characters may steal it.
- Kill experience and loot go to whoever did most damage, with a share to
  helpers, as IAO splits experience (70% by damage, 30% to the last blow).
- *Owner's answer:* keep it. Nobody of your side takes a creature you are
  fighting.

### 6.5 Combat micro for adventurers

- Melee classes close in and hold a token; casters and hunters keep their
  range and step back when something reaches them.
- Potions: a red potion under 40% health (only with the item cooldown, as
  you); a blue one under 30% mana for casters.
- Clerics heal allies under 60% within range.
- Gladiators use their paralysis like you do; nobody reads your keys.

### 6.6 Allies and the courage rule

- **Assist:** an adventurer of your side within 8 tiles who sees you
  attacked joins in (loyalty decides how readily). So do soldiers of your
  side.
- **Courage:** before attacking an enemy-side character (you included), an
  adventurer weighs the odds: its level and health against yours, and the
  number of its allies against yours within 10 tiles. A lone low-level
  Unsworn does not charge three Concord knights. Bold ones take worse odds.
- **The Unsworn and the Host fight anyone** in the open (owner's answer):
  an Unsworn or Host adventurer may attack Concord characters, other
  Unsworn and Host characters alike, out of town. The law in towns
  (FACTIONS 3) still holds. Concord adventurers never attack Concord
  characters.
- **Kills between sides** pay faction points as IAO's player kills
  (FACTIONS 5.1, adapted): killing an enemy-side adventurer pays 5 to 25
  by their standing (citizen, army member), no more than once in a while
  for the same one, and nothing for one far below your level.

---

### 6.7 What a dead adventurer drops

Owner's answer: as you would, an adventurer killed outside a safe place
loses everything it carries and wears except **permanent items** (faction
gear, and any item marked `"permanent"` or `"no_drop"` later), into a bag
where it fell. **Gold:** if it carried less than 10,000 gold, all of it
drops into the bag; with 10,000 or more, none drops (big purses are kept
hidden). Anyone may pick the bag up; it lasts until picked up or until the
zone is left for a long while (offline bags fade after 30 minutes).

## 7. Population and the world off-screen

**Phase M, built 2026-11-30 (owner: "never having to save"; "if I come back
to where they were fighting, the same ones should be there"; "time stops
when the game is closed"):**
- **The whole world runs every tick, with the full rules**, not only your
  zone (`World.step` steps every zone). Measured: 39 zones and about 900
  creatures cost about 1.4 ms a tick on an Apple Silicon Mac, some 3% of a
  core at 20 ticks a second. A fight you leave goes on without you and is
  where it ended (or still going) when you return.
- **The save is the whole world**: every creature and person in every zone
  (by id, where, how hurt, effects, cooldowns, abilities, targets), every
  pile on the ground, the clock, the dice's state and the order things act
  in. A loaded world goes on *exactly* as the saved one would have
  (`test_persistent_world`).
- **The game saves itself** every 30 seconds, on changing zone, on losing
  focus and on closing, to a temporary file put in place afterwards (a
  crash never spoils the save). There is no save key or button any more.
- **Time stops while the game is closed** (owner's choice, and the usual
  practice for single-player persistent worlds): you come back to the world
  just as you left it, at once, with nothing lost while away.
- Events from other zones are marked with their zone; the view shows only
  yours.

The "offline" layer below is therefore **only a fallback**: if the full
population ever costs more than the tick allows, zones far from you will
step in batches (several ticks at once, less often) with the same rules,
before anything is ever settled by chance.

### 7.1 Records and bodies

- The world keeps a **roster**: one record per adventurer (and per
  townsperson, lighter), saved with the game: name, race, class, level,
  xp, side, home, personality, gold, potions, gear summary, current zone,
  current activity and its progress.
- **Online**: in your current zone, each record has a body (an `Entity`)
  and runs the full brain every tick.
- **Offline**: elsewhere, records advance on a coarse clock (every 5
  seconds of play): a hunting adventurer gains experience at its zone's
  rate, with a chance of dying set by its level against the zone's band
  (it then wakes at home); travelling ones move one zone at a time along
  the zone graph; town errands take a fixed time.
- **Crossing over**: entering a zone gives bodies to its records at
  plausible places (townsfolk at their routine's current spot, hunters in
  the field near creatures of their band); leaving takes them back into
  records, keeping health, potions and progress.

### 7.2 Budgets

- Online caps per zone as in 7.3 (up to 40 adventurers and 20 townsfolk
  in a town, 25 adventurers elsewhere); the rest of a busy zone stays
  offline and "passes through" (arrives later).
- Decisions every 10 ticks, staggered; paths from caches; offline updates
  for at most a few records per tick. The simulation must still run at 20
  ticks a second with a full zone on an Apple Silicon Mac.

### 7.3 How many, and a bigger world

- **Our world today:** 39 maps, about 228,000 tiles (21 areas of 96x96 and
  18 dungeon floors). Argentum's open-source world, the same lineage as
  IAO, is 317 maps of 100x100, about 3.2 million tiles: **ours is about 7%
  of it**. A thousand players on 317 maps is three a map on average, with
  crowds in the towns and the popular hunting grounds.
- **Population target:** **600 adventurers** in the roster at launch of
  P4, growing to **1,000** as the world grows (below). That keeps IAO's
  density once the world is IAO-sized, and makes today's small world feel
  crowded (on purpose: towns should feel busy).
- **Online at once** (bodies in your zone): up to **40 adventurers and 20
  townsfolk** in a town, **25 adventurers** in a hunting area or dungeon
  floor. The rest of a busy zone "queues" offline and drifts in and out.
  This is the performance budget P2 and P3 must prove (7.2): 20 ticks a
  second with a full town.
- **Offline cost:** a record is a few numbers; 1,000 of them updated a few
  at a time every tick cost almost nothing.
- **Growing the world (a new phase, W):** to reach IAO's scale, each
  region gets more areas around the same towns: the Isle 4 to 8, the
  Concord heartland 8 to 20, the north 4 to 14, the south-east 5 to 16,
  the Black Isles 1 to 6, plus more dungeon floors and side dungeons (mines,
  caves, ruins) near towns, toward 120 to 150 areas and 60 floors. Same
  generators and spec, so this is mostly content and balance.

### 7.4 Levels and wealth, like a real server

- **Levels** (shares of the roster): 1-14 on the Isle 30%, 15-24 25%, 25-34
  20%, 35-44 15%, 45-50 10%. The offline simulation keeps this shape: new
  adventurers are born on the Isle as others climb, and few reach the top.
- **Wealth:** most carry what their level can afford; **one in ten is
  rich**: the best bought and forged gear for its level and class, extra
  potions, and gold (some above the 10,000 that stays hidden, some just
  below it). Rich ones are drawn a little more richly (gear on the sprite)
  so you can tell. When one dies in the open, the bag is worth running to,
  and other adventurers may run for it too.

### 7.6 Sessions: people log in and out (owner, 2026-11-30)

"They should not always be the same ones: now and then some log out and
others log in." Like a real server, the world has many more characters
than are ever online at once.

- **Accounts and characters.** The roster holds about **3,000 characters
  belonging to about 1,800 "players"** (some players have two or three
  characters, never two online at once). At most about 1,000 are online
  together once the world has grown (600 at first, 7.3).
- **Who is online follows the clock of your own computer**, as a real
  server's population follows the hour: fewest at 5 in the morning (about
  35% of the peak), rising through the day, most between 8 pm and
  midnight. Weekends a little busier. Time stops when the game is closed,
  but when you play at night the towns are fuller than in the morning.
  Tests set the hour themselves.
- **Each player has habits**, set at birth and saved: the hours they like
  to play, how often (most days, a few times a week, rarely) and for how
  long (a short visit of 20 to 40 minutes, a usual 1 to 2 hours, or a long
  grind of 3 to 5). Friends (the same small group) tend to come and go
  together and play side by side (parties, P5).
- **Logging in.** Every few seconds the world compares how many are online
  with what the hour calls for. When short, it picks offline characters
  whose habits fit the hour and brings them in **where they logged out**
  (or at the nearest free tile, or in their home town if that spot is now
  inside a fight). They fade in, as a character appearing.
- **Logging out is never abrupt.** A character whose session is over
  first finishes what it is doing: it does not leave mid-fight; it walks
  to a town if it is close, or else stands out of danger for **10 seconds**
  (as Argentum makes a player wait to log out in the field) and then fades
  out. A ghost may log out as a ghost and come back one.
- **While offline they stay as they were**: same level, gear, gold, place.
  Only online characters live, level up and die, as real players do. A bag
  dropped by someone who then logs out stays on the ground (and you may
  find it).
- **New players and old ones.** Now and then someone creates a new
  character, who starts on the Isle (keeping the level pyramid, 7.4). Some
  stop playing for good after a while; their characters stay in the roster
  and rarely, or never, come back.
- **What you notice:** the faces in Valemoor change through the evening;
  the hunter you passed an hour ago is gone and someone new is at the
  merchant; at night the Marches fill with fights, in the morning they are
  quiet. Friends of yours from an earlier session may show up again
  (later: a friends list).
- **Cost:** offline characters are records; logging in and out is
  creating and removing a body. Online caps per zone (7.3) still hold: a
  login into a full zone waits until someone leaves it.
- **Tests:** at a fixed hour the online count tracks the curve; nobody
  logs out mid-fight or in danger without the 10 seconds; a character logs
  in where it logged out with the same state; the same player never has
  two characters online; over a simulated evening most faces change.

This belongs to **P4** (the roster), which now also builds sessions.

### 7.5 Determinism

Each record has its own seeded RNG stream, so a saved game reloads into the
same world and tests stay reproducible.

---

## 8. Build phases

**P1: everyone can fight everyone.** *Built 2026-11-30:* `World.is_character`,
`_choose_target` (threat with decay, nearness, switch margins; decisions
every 10 ticks, staggered; only characters and soldiers scanned),
`_take_token` (3 melee, 2 ranged per character; bosses and soldier-on-soldier
fights need none), claims (`claimed_by`, the green ring under yours),
soldiers of the two sides fighting each other in the Marches, rain hitting
everyone it is hostile to, kills by soldiers giving no levels. Fight state
is saved. The whole world costs about 1.7 ms a tick. Planned as: Generalise combat (6.1), threat tables
(6.2), attack tokens (6.3), claims (6.4). Creatures and soldiers pick
targets from their threat table. Tests: a wolf pack on three characters
spreads out; threat switching follows the margins; a boss ignores tokens;
soldiers of two sides fight each other in the Marches; existing tests and
the robot stay green (you are still attacked when alone).

**P2: adventurers in one zone.** *Built 2026-11-30:* `sim/adventurers.gd`
makes them (class by weight, race, an original name, a level leaning low in
the area's band, Concord or 40% Unsworn off the Isle, boldness, greed,
loyalty, one in ten rich with the best gear its level buys and 5k-15k gold)
and `sim/brain.gd` runs them (drink at 40%, flee by boldness, fight, assist
a friend, rest, loot, hunt unclaimed prey of a fitting level near their
camp, roam; archers and casters keep range, cornered archers shoot
point-blank). Four per area in the open. They talk in bubbles. When one
dies, everything not permanent falls in a bag, and so does its gold under
10,000. It comes back at its camp after 30 s, restocked. A kill's drop is
the killer's for 30 s: nobody else can pick it up. F3 shows what each one
is doing. Adventurers are saved whole, and the world loads exactly as it
was. 84 adventurers in the whole world cost about 3.7 ms a tick.
Planned as: the `adventurer` kind, the utility layer
and the Hunt, Fight, Flee, Assist and Heal activities; combat micro;
courage; a debug overlay. Tests: an adventurer drinks at 40%, flees by its
boldness, assists an ally, keeps range as a caster, does not steal a
claimed creature; a two-minute headless soak in Greywood with five
adventurers has none stuck.

**P3: living towns.** *Built 2026-11-30:* every town has 4-10 townsfolk
(citizen, porter, fisher, child) walking a routine of errands: the
merchant, banker and healer (with queues: one at the counter, the rest a
couple of tiles off, in the order they came), the fountain, benches and
gates, staying a while at each. Spots come from where the folk stand
(`World.town_spots`). Walkers share one distance field per goal
(`World.flow`). Fixed folk count as walls. Friendly walkers swap places
when it costs the other no ground. Later arrivals in a line make way for
earlier ones. You are always let past: walking into a townsperson or a
friendly adventurer swaps places. Adventurers short of potions or with a
full bag walk to town, queue, sell their loot, buy back their potions and
arrows, bank gold above what they carry (800, or 9,000 for the rich),
and walk back to their hunting ground. F3 shows each walker's errand and
place in line. Planned as: Town spots and queues, townsfolk routines, Resupply
and Idle, swapping and yielding (including yielding to you). Tests: a town
runs ten minutes headless with nobody stuck and every errand finished; the
merchant serves one at a time; you are never blocked by a friendly walker
for more than a second. The robot photographs a busy Valemoor.

**P4: the roster and sessions.** *Built 2026-11-30:* `sim/sessions.gd`
holds a roster of 3,000 characters belonging to 1,800 players. Levels
follow the pyramid (30% below 15). Each player has habits: a favourite
hour, how often they play (most days, a few times a week, rarely) and
session lengths (20-40 min, 1-2 h, 3-5 h). A character is only made in
full the first time it logs in. Every 5 s the world compares who is online
with what the hour of your computer asks for, from 35% of the peak at 5 am
to all 600 in the evening, weekends a little more. It logs in players
whose habits fit the hour, at most 8 per check. They appear where they
left or, the first time, in the field of a zone that suits their level
(the Isle only below 15; 40 a town, 25 elsewhere). When the hour asks for
fewer, some wrap up. A session that ends never ends mid-fight: in town the
character leaves at once, near a town it walks in first, and in the field
it stands still for 10 s. While offline a character stays exactly as it
left. Now and then a new player starts on the Isle, and now and then one
quits for good. The roster is saved with the world. 593 online cost about
11 ms a tick for the whole world. Other people's fights stay off your
console (only nearby deaths and what involves you). Planned as: (600 online at most, about 3,000 characters;
7.6: logging in and out by the hour of your clock and each player's habits). Records, online and offline,
crossing over, travel and harbours, births on the Isle, saving. Tests: an
hour of offline time moves levels and zones plausibly (no level-1 in the
Rime Caverns); entering a zone shows its people; save and load gives the
same world.

**P5: the sides at war.** *Built 2026-11-30:* characters (you and
adventurers) fight each other out of town and off the Isle: the Concord
only strikes the Unsworn and the Host; the Unsworn and the Host strike
anyone. The towns' law still holds. Struck by a character, an adventurer
fights back (threat that fades a tenth per decision). **Courage:** level
times health times (1 + friends near) against the enemy's, with everyone
hostile counted. The bold need odds of 0.7, the timid 1.3, and an Unsworn
picking on its own side needs more and must be greedy. Kills between
characters pay points: 5 + level/5, +10 for an army's member, at most
25, a quarter for one's own side, nothing below level 13 or more than 5
levels down, and once per victim every 10 minutes. Unsworn kills of
Concord count toward the pardon's wait. **Parties:** about a third of
players are in groups of 2-4 with the same hours. When one logs in,
friends often follow next to them, with their character nearest the
leader's level. Members follow the leader, take on the leader's target and
always help each other. **Armies:** 40% of Concord adventurers at 45+
serve in the Dawn Guard, and 40% of Unsworn at 50 in the Ember Host (since
Phase W step 1 the Host's army is inside the Host faction, level 45), each
at a rank with matching points (titles over their names; army gear later).
In the Marches the sides fight to the death on their own.
*Performance:* with about 600 online the game keeps 20 ticks a second at
about 115 fps on average. A world step costs about 20 ms in the game
(11 ms headless), so a frame with a step can take about 40 ms.
**Done (H1):** one tick's zones are spread over the frames until the next
tick (6 ms a frame), so the worst frame went from about 40 ms to about
12 ms with 600 online. Stepping far zones less often stays the fallback
(7).
Planned as: Enemy-side adventurers by the courage rule,
faction points for kills between sides, parties of 2-4, armies' members
among them. Tests: kill rules and points; a party travels and fights
together; the Marches see skirmishes on their own.

Then **Phase H**'s events, with adventurers taking part by side (*built
2026-11-30*, `dd48ebac`, `695c73be`), and
**Phase W** (*steps 1 to 6 built*, `05b07002` to `93db9af5`; the roster
still peaks at 600 online), growing the world toward IAO's size and the roster to 1,000. Phase W also gives each
city of origin its own training grounds for levels 1-15, with matching
creatures, in place of the shared Isle (owner, 2026-11-30; docs/PLAN.md
7.3a). Adventurers are then born in their city's grounds.

**Later (owner, 2026-11-30: keep it in the plan):** talking to
adventurers. (Teaming up with them is built: `docs/AI.md` T1 to T5,
from `142313af`. Trading and duels are not.) Trading with them (they sell spare loot and potions, buy what
they need), forming a party with them (they follow, fight beside you and
share experience as IAO's groups do), and duels (a challenge both accept,
outside towns, no loss on death, no faction points).

---

## 9. Owner's answers (2026-11-30) and what is still open

1. *Population:* more, like IAO's busy server: 600 at P4, 1,000 as the
   world grows (7.3), many low-level and few high (7.4), some rich.
2. *Claims:* yes, nobody of your side takes your creature (6.4).
3. *Same-side fights:* the Unsworn and the Host fight anyone in the open
   (6.6).
4. *Loot:* a dead adventurer drops everything but permanent items; gold
   under 10,000 drops, 10,000 or more does not (6.7).
5. *Speech:* yes, they talk (4.3).

6. *The gold rule is yours too:* built 2026-11-30 (`Data.GOLD_KEPT_FROM`).
7. *Talking to adventurers* waits until after P5 (section 8, "Later").

## Sources

- [Are behavior trees a thing of the past?](https://gamedeveloper.com/programming/are-behavior-trees-a-thing-of-the-past-) (Game Developer)
- [NPC Behavior, final report: BT, GOAP and utility AI compared](https://jihunkimcode.github.io/Files/NPC%20Behavior%20Final%20Report.pdf)
- [Attack token system: group combat that feels fair](https://www.strayspark.studio/blog/attack-token-system-ue5-group-combat-that-feels-fair)
- [Battle circle AI](https://code.tutsplus.com/battle-circle-ai-let-your-player-feel-like-theyre-fighting-lots-of-enemies--gamedev-13535t) (Tuts+)
- [Interview: inside the AI of S.T.A.L.K.E.R.](https://www.gamedeveloper.com/game-platforms/interview-inside-the-ai-of-i-s-t-a-l-k-e-r-i-) (Game Developer)
- [Smart Areas: a modular approach to simulation of daily life in an open world game](https://www.scitepress.org/Papers/2014/49211/)
- [Using behavior objects to manage complexity in virtual worlds](https://ar5iv.labs.arxiv.org/html/1508.00377)
- [Threat (World of Warcraft wiki)](https://warcraft.wiki.gg/wiki/threat) and [Hate (video games)](https://en.wikipedia.org/wiki/Hate_(video_games))
