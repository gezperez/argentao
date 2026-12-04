# Factions design

Owner's direction (2026-11-30): design the factions and the faction towns,
following ImperiumAO's structure. IAO's factions are built around players
fighting players; IridiumAO began single player, so every rival is a computer
side (soldiers, patrols, caravans, squads). Names, titles, items and numbers
here are ours. Read with `docs/WORLD.md` (where the towns are) and
`docs/PLAN.md` (rules, tests).

## Where it stands (2026-12-03)

**Done** (all in `main`):

- The sides, town law, death bags, points: World Phases C `13cbc0c8`,
  D `c8a5cce9` and F `4ebf83c5`.
- The armies, ranks and faction gear: Phase G `3fc01746`.
- Events and reputation: Phase H1 `dd48ebac` (clock, Border,
  reputation), H2 `695c73be` (Relic, Caravan). The Host's caravan to
  Ashgate, the factions' quartermasters and the ticket discount:
  `7106b073`.
- Two starting factions, renegades, safe mode and pardons: Phase W step
  1 `05b07002` (section 11). The Warding Knot that saves the bag:
  `docs/ITEMS.md` I8 `fba5ee57`.

**New rules (owner, 2026-12-03): section 12 below.** Kills of adventurers
replace points, entry and ranks; cities are no-fight; everyone starts
Concord. Where section 12 and an older section disagree, section 12 wins.
It is not built yet.

**Next steps** (nothing is planned yet for the next round; these are
what this file still leaves open):

1. Spy ships as a fourth event: waits on ships that fight
   (`docs/MOUNTS.md` M5).
2. Adventurers carrying the Relic between areas.
3. Army gear for adventurers in an army (`docs/PEOPLE.md` P5: "army
   gear later"), and army gear for the new classes (`docs/CLASSES.md`,
   its open question on army gear).
4. Whatever the owner answers below.

**Open questions for the owner:**

1. *Answered 2026-12-03:* no fighting anywhere inside a city; fighting
   only on unsecure maps outside cities (section 12).
2. Enemy-town merchants refuse service (ours, not IAO's). Keep?
3. Should the side change which creatures attack you (for example Ember
   cultists ignore Host members), or only faction soldiers?
4. Names (Concord, Ember Host, Dawn Guard, the towns, the ranks; the
   renegades still keep the id `unsworn`): keep, or rename?
5. *Answered 2026-12-03:* entry is level 35 plus kills, not points; the
   Ember Host and the Dawn Guard each have ten ranks from kills
   (section 12, which replaces 5.1 to 5.3).

---

## 1. What we take from IAO, and what we drop

**Taken (structure):**
- Two great sides. Every character is born a citizen of the lawful side
  and decides when leaving the starting island whether to stay or go
  unsworn.
- Three standings: the lawful side's citizens, the unsworn, and the dark
  side's army. Unsworn and the dark army count as one side.
- Each side has an **army** you enlist in late (level 45 lawful, level 50
  dark), with **15 ranks**, each rank paying experience; faction armour at
  the first and last rank and a faction weapon in five tiers.
- **Faction points** open the army and the ranks; a separate **faction
  reputation** only comes from faction events and gives trade perks and a
  title.
- **Every town belongs to a side or is free.** The town's side decides who
  is protected in it and what you lose when you die there.
- **Changing sides** has a level floor, a gold price, and loses part of the
  points left behind; going back to the lawful side needs a pardon with a
  wait.
- **Faction events:** a buried relic, a supply caravan, a border zone to
  hold, and (once ships exist) spy ships.
- Each side has its own meditation glow colour, changing every 10 levels.

**Dropped (only make sense with other players):** population balancing,
seasons, weekly merit ranking, faction chat, clans, staff warnings, paid
shortcuts with real money.

**Changed for single player:** points come from enemy-side NPCs, faction
quests and events against computer squads instead of other players. The
pardon wait counts play time, not real time.

---

## 2. The sides

| | The Concord | The Unsworn | The Ember Host |
|---|---|---|---|
| Role (IAO shape) | the lawful realm and its army | free folk, no master | the dark army |
| Colour | blue and white | grey and silver | red and black |
| Army | **the Dawn Guard** | none | **the Ember Host** itself |
| How you join | born into it | choose it when leaving the Isle, or renounce later | be Unsworn, level 50, enough points |
| Home town | Thornhold (or Saltmere if chosen) | Eldergrove (or Duskwater if chosen) | Cinderfall |
| Enemies | Unsworn and Host | Concord | Concord |

- Concord citizens can never harm each other or Concord NPCs (the attack
  key does nothing on them).
- Unsworn and Host are one side for points and towns. Outside towns an
  Unsworn may still attack Host or Unsworn NPCs, but it pays a quarter of
  the points and costs reputation (section 6).

---

## 3. Towns and the law in them

| Town | Side | Region (WORLD.md 2.2) | Who is protected inside | Notes |
|---|---|---|---|---|
| Valemoor | Isle (free) | Isle of First Light | everyone; no fighting | tutorial town, harbour |
| Thornhold | Concord, **capital** | temperate west | Concord | Dawn Guard recruiter, the Concord's pardon shrine |
| Saltmere | Concord | south coast | Concord | trade and frontier port; caravan start |
| Eldergrove | free, **Unsworn town** | eastern woods | everyone; no fighting | renounce here |
| Duskwater | free | marsh | everyone; no fighting | |
| Rimeholt | free | north | everyone; no fighting | |
| Gallowsport | free | Black Isles | everyone; no fighting | pirate haven |
| Cinderfall | **Ember Host** | south-east | Unsworn and Host | Host recruiter; Concord characters are attacked here |

**Law in a side's town (single-player version):**
- **Your side's town:** its guards protect you; enemy patrols never enter.
- **Enemy side's town:** you may walk in, but its guards attack you on
  sight and its merchants, banker and smith refuse to serve you.
- **Free towns:** no fighting at all, everyone is served.

**Death is a ghost (IAO, owner 2026-11-30):** off the Isle the dead walk
as ghosts. A ghost sees everything and walks anywhere (through ways out
too) but touches nothing: no fighting, using, picking up, trading or
talking. Creatures pay it no mind, and it takes up no tile: whoever walks
onto it pushes it to the tile they came from. There is no timer: you live
again by standing beside a priest or healer (every town has one) and
right-clicking them, which brings you back at full health. The quest arrow
points to the nearest one meanwhile. On the Isle you still wake by yourself
after a few seconds, as on IAO's island. A ghost is saved as a ghost.

**What you lose when you die (IAO rule):**

| Where you die | You lose |
|---|---|
| The Isle | nothing |
| A free town or your side's town | nothing |
| Open land, a dungeon, an enemy town | everything you carry that is not permanent; it lies in a bag where you fell until you pick it up (single player, so nobody else takes it) |

- **Gold** (owner's rule, 2026-11-30, replacing IAO's "gold is never
  lost"): a purse under 10,000 gold falls into the bag whole; 10,000 or
  more is kept whole (`Data.GOLD_KEPT_FROM`). The same for adventurers
  (`docs/PEOPLE.md` 6.7).
- Faction armour and weapons never drop. A one-use charm saves the bag:
  the Warding Knot, built (`docs/ITEMS.md` I8).

---

## 4. Leaving the Isle

At the harbour, or as soon as the character reaches the Isle cap (level
15), the harbour master asks:

1. **"Whom do you follow?"** Concord, or no one (Unsworn). The Host is not
   offered.
2. **"Where do you sail?"** Concord: Thornhold (the capital, for the Dawn
   Guard) or Saltmere (trade and the frontier). Unsworn: Eldergrove (the
   Unsworn town) or Duskwater (the free marsh town).
3. "Not yet" asks again next time.

Choosing Unsworn here is free and does not count as a change of side.

---

## 5. Faction points, armies and ranks

### 5.1 Points

Each side keeps its own wallet of points (Concord wallet, Host-side
wallet). You earn into the wallet of the side you are on.

| Source | Points |
|---|---|
| Enemy-side soldier, guard or battle-mage | 10-20 |
| Enemy-side captain | 100 |
| Enemy-side general (a named boss in a fort; respawns once per in-game day) | 300 |
| Faction quest (from your side's quest giver) | 50-150 |
| Faction event (section 7) | 100-250, scaled by part played |

- Enemy-side NPCs below level 13 pay nothing; an enemy more than 5 levels
  under you pays nothing (IAO's "no farming the weak" rule).

### 5.2 Joining an army

| Army | Needs | Recruiter |
|---|---|---|
| Dawn Guard | Concord citizen, level 45, **2,000** points | Marshal in Thornhold |
| Ember Host | Host member, level 45, **2,000** points (was Unsworn, level 50, 3,000, until Phase W step 1; section 11) | Warlord in Cinderfall |

- On joining: rank by points (can start above rank 1), faction armour tier
  1 and weapon tier I for your class, and once in a life a large experience
  gift (about a third of a level at 45).
- **Ranks are not automatic:** talk to your recruiter; each talk raises one
  rank if you have the points. Each rank pays experience. Needs a free bag
  slot when the rank brings new gear; otherwise nothing is lost.
- **Leaving:** the Dawn Guard, free (you stay a citizen). The Ember Host
  costs the renounce price and leaves you Unsworn. Faction gear stays but
  cannot be worn outside the army.

### 5.3 Ranks (15 each, every rank +350 points)

| Rank | Dawn Guard | Ember Host | Gear |
|---|---|---|---|
| 1 | Sworn Blade | Cinderborn | armour I, weapon I |
| 2 | Shieldbearer | Raider | |
| 3 | Sergeant | Flamecaller | |
| 4 | Lieutenant | Reaver | weapon II |
| 5 | Captain | Warlord's Hand | |
| 6 | Vanguard | Scorcher | |
| 7 | Warden of the Dawn | Ashbringer | |
| 8 | Knight | Cinder Knight | weapon III |
| 9 | Knight-Errant | Herald of Ash | |
| 10 | Crown Guard | Pyre Marshal | |
| 11 | Herald of Light | Soulburner | weapon IV |
| 12 | High Knight | Harbinger | |
| 13 | Lord Protector | Lord of Embers | |
| 14 | Paragon | Prince of Ruin | |
| 15 | Dawnbringer | Ashen Sovereign | armour II, weapon V |

The title shows before the army's name: "Knight of the Dawn Guard".

### 5.4 Faction gear

- **Armour:** two tiers. Mage and cleric get robes; every other class gets
  armour. About 10% better than the best crafted piece at the same level.
- **Weapon:** one type per class, five tiers. Warrior and paladin a sword,
  gladiator knuckles, rogue a dagger, mage and cleric a staff, hunter a
  bow. Each tier needs its rank to wear.
- Never drops, cannot be sold or destroyed. A new tier replaces the old.

---

## 6. Changing sides

| Change | Needs | Cost |
|---|---|---|
| Concord to Unsworn ("renounce", at Eldergrove) | level 25, alive | gold (our number, about a level's worth of hunting) |
| Leave the Dawn Guard | - | free, still a citizen |
| Leave the Ember Host | - | the renounce price; you become Unsworn |
| Unsworn to Concord ("pardon", at the Thornhold shrine) | level 25, not in the Host | a wait of 2 hours of play, +5 minutes per Concord soldier killed since renouncing (cap 10 hours); or pay gold per hour left |

- **Points when changing:** the wallet you leave keeps its points minus a
  loss that grows with each change: 15%, 25%, 35%, 45%, 55%, then 60%. You
  use the other side's wallet (zero if you were never there). Choosing
  Unsworn on the Isle, leaving an army and Unsworn to Host are not changes.
- Changing side or army moves your home town to that side's home:
  Thornhold, Eldergrove or Cinderfall.

---

## 7. Faction events (single player)

*Phase H1 built 2026-11-30* (`sim/events.gd`):
- **The clock:** an event every 20-30 minutes of play, announced in the
  console and on a banner from anywhere.
- **The Border:**
  - A 6x6 crossing near the middle of the Marches, outlined in gold.
  - A posted squad of the side against yours, 4 soldiers who keep to
    their post.
  - Progress for a side only while it alone is inside (characters and
    soldiers). It freezes with both inside.
  - 180 s wins, within 20 minutes.
  - Whoever of the winning side stood inside earns 150 points, plus
    reputation up to 50 by their time there (full from 90 s).
  - A line in the HUD shows the counts.
- **Adventurers answer:** level 20 or more in the Marches, by loyalty.
- **Saving:** the event is saved with the world.
- *H2, built 2026-11-30:*
  - **The clock** now picks among the three events.
  - **The Relic:**
    - Buried in an open area of the Mainland, its mark a gold cross;
      eight digs with F bring it up.
    - The carrier can't enter towns, go underground or take a ship.
    - A squad of 3 soldiers of the other side hunts the carrier and
      follows from area to area.
    - When the carrier falls, the Relic lies there, one dig from being
      taken.
    - Brought to just outside Thornhold (Concord) or Cinderfall (Host
      side), it pays the carrier 200 points and 60 reputation.
    - Lost after 40 minutes.
  - **The Caravan:**
    - A Supply Caravan (2,500 health, does not fight) leaves Saltmere's
      north gate with 3 Concord soldiers.
    - 4 Host soldiers wait halfway to the edge.
    - It rolls about a tile a second, slower when hurt, crosses into
      Thornhold's area and makes for its south gate.
    - Everyone within 8 tiles takes part. On arrival the Concord side earns
      150 points and 40 reputation, scaled by the health left; if it is
      plundered, the Host side earns them in full.
    - 25 minutes.
  - **Adventurers who answer:** they strike the enemy's carrier or caravan,
    or go to the mark or beside the caravan.
  - *Not yet:* adventurers carrying the Relic between areas. (The Host's
    caravan, Cinderfall to the fort town of Ashgate, was built after
    this, in `7106b073`.)

A world clock starts an event about every 20-30 minutes of play, one at a
time. The console announces it (System filter) and the minimap and map
screen mark the area. Only taking part pays.

| Event | What happens | Pays |
|---|---|---|
| **The Relic** | A relic is buried in a named area (the area, not the tile). Dig it up (hit the dig mark), then carry it to a drop point outside a town of your side. An enemy squad hunts the carrier; carrying it you cannot use travel or enter safe zones. Lost after 40 minutes. | 200 points; reputation up to 60 |
| **The Caravan** | A supply caravan travels a road between two towns of one side (Concord: Saltmere to Thornhold; Host: Cinderfall to a Host fort). If it is yours, escort it against ambushers; if it is the enemy's, ambush it past its escort. It slows when hit. 25 minutes. | 150 points, scaled by its remaining health; reputation up to 40 |
| **The Border** | A 6x6 capture zone appears in the Marches (WORLD.md 2.2). Hold it for 180 seconds in total; an enemy squad contests it (progress freezes while both sides are inside). 20 minutes. | 150 points; reputation up to 50 |
| **Spy ships** | Later, with sailing (PLAN 7.9). | |

Unsworn take part on the Host's side, as in IAO.

---

## 8. Reputation

*Built 2026-11-30 (H1):*
- **Benefits:** from 100 to 2,000, up to 8% off buying and +20% when
  selling.
- **Penalties:** -5 for striking a soldier of your own side, -25 for
  killing one.
- **Limit:** at most +100 at once.
- **Legend:** shown on the character sheet, with a golden ring under a
  Legend (1,500 and up).
- **Ship passage discount:** built with ship tickets (`7106b073`,
  `World.ticket_price`).

- One per side, separate from points; only rises in events (and faction
  quests later), at most 100 per event.
- Hitting your own side's NPCs costs 5, killing one costs 25.
- Benefits grow from 100 to 2,000: better prices when selling to merchants
  (up to +20% of what they pay now), up to 8% off when buying, cheaper
  passage on ships from your side's towns.
- At 1,500: the title "Legend of the <side>" and a golden aura. Lost below
  1,500.

---

## 9. Data model

- `entity`: `side` ("concord", "unsworn", "host"), `army` (bool), `rank`,
  `points` ({"concord": n, "host": n}), `reputation` (same shape),
  `side_changes`, `pardon_left` (seconds of play), `faction_kills` (since
  renouncing). All saved.
- `Data.FACTIONS` (sides, colours, recruiter, home), `Data.RANKS`,
  `Data.FACTION_GEAR` (per class and tier), `Data.FACTION_EVENTS`.
- `WorldSpec`: each town gains `"side"`: "concord", "host" or "free".
- NPC templates gain `"side"` (guards, patrols, captains, generals).
- `sim/faction.gd` (new, node-free): who may attack whom, points for a
  kill, rank from points, change-of-side costs, death-loss rule by place.
- The view shows the side in the character sheet (K): side, army and rank,
  points, reputation; titles before the name; side colour on the name
  label.

---

## 10. Build phases (fitted into WORLD.md section 5)

- **With WORLD Phase C (the Isle):** `side` on the character (everyone
  starts Concord), the harbour master's two questions, Isle deaths cost
  nothing. *Built 2026-11-30* (`Entity.side`, `Data.SIDE_HOMES`,
  `World.harbour_question`, `answer_harbour`).
- **With WORLD Phase D (temperate west and coast):** *built 2026-11-30*
  (`World.enemies`, `hostile_to`, `peaceful`, `enemy_town`, `serves`,
  death bags, `points_for`, `renounce`, `pardon`; Concord guards in
  Thornhold and Saltmere, Concord patrols on their land, Ember raiders in
  Greyrock Pass so a Concord character has someone to earn points from
  before the Host lands exist). Town sides and the law
  in them; the death-loss table and the bag at the place of death (gold no
  longer lost); Concord guards and patrols; Eldergrove and Duskwater;
  renouncing and the pardon; faction points from enemy-side NPCs.
- **With WORLD Phase F:** *built 2026-11-30:* Cinderfall's law (Host
  guards; a Concord character is attacked and refused service there),
  Concord and Ember soldiers in the Marches.
- **Phase G: armies.** Dawn Guard and Ember Host, recruiters, 15 ranks,
  faction gear, the Host's fort and generals. *Built 2026-11-30:*
  `Data.ARMIES`, `RANKS`, 58 faction items (five weapon kinds in five
  tiers and two armour tiers, plate or robe, per army; 10% over the best
  bought or forged gear, 5% more per tier; permanent, unsellable, kept on
  death, worn only in the army at its rank), the Marshal in Thornhold and
  the Warlord in Cinderfall (join, one promotion per talk, collect owed
  gear, leave), the joining experience paid once per army, titles over
  the name, captains (100 points) and generals (300, back after 20
  minutes) in the Marches. Renouncing leaves the Dawn Guard; the pardon
  leaves the Host.
- **Phase H: events and reputation.** Event clock, Relic, Caravan, Border;
  reputation and its perks; meditation glow colours. *Built 2026-11-30:*
  H1 (clock, Border, reputation) and H2 (Relic, Caravan); see 7 and 8.

### 10.1 Tests

- Attack rules: a Concord citizen cannot hit a Concord NPC; an Unsworn can
  hit a Host NPC outside towns for a quarter of the points; nobody fights in
  a free town.
- Town law: enemy-town guards attack; enemy-town merchants refuse; own-town
  guards help.
- Death loss: nothing on the Isle or in a free or own town; everything but
  permanent gear outside; gold never; the bag can be picked up again.
- Points: the level floor and the 5-level rule; wallet loss per change
  (15, 25, ... 60%); army entry needs and rank by points; one rank per talk;
  gear needs a free slot.
- Pardon: the wait grows per kill and counts only play time.
- Events (Phase H): each pays only participants and ends on its timer.

---

## 11. Questions for the owner

1. Army entry at **45 and 50** like IAO keeps the armies as endgame. Keep,
   or lower (for example 30 and 35) so the army is reached sooner?
   (Both armies ask 45 and 2,000 points since Phase W step 1; still
   open whether to lower them.)
2. Enemy-town merchants refusing service is ours, not IAO's (IAO only
   exposes you to players there). Keep?
3. Dying outside safe places loses everything you carry (IAO). Too harsh
   for single player, or keep it since the bag stays where you fell?
   (Answered: everything drops for now, and the Warding Knot saves it
   once; `docs/ITEMS.md` 6, answer 2.)
4. Should the side affect which creatures attack you (for example Ember
   cultists ignore Host members), or only faction soldiers?
5. Names (Concord, Unsworn, Ember Host, Dawn Guard, towns, ranks) are
   placeholders of ours. Keep, or rename?


---

## 11. Renegades and safe mode (owner, 2026-11-30)

*Built 2026-11-30 (Phase W, step 1):*
- **Two factions to start in:** you choose the Concord or the Ember Host
  at creation (`Data.FACTIONS`), and the Isle's harbour master asks only
  where to sail (Thornhold or Saltmere, or Cinderfall).
- **Renegades:**
  - They keep the id `unsworn` and form their own group (`renegade`),
    enemies of both factions. No town of a faction serves them.
  - The Free Speaker no longer sells a way out.
- **Safe mode (P):**
  - On by default, it refuses strikes on your own faction, with a message.
  - With it off, the first strike on your own (character or soldier) makes
    you a renegade. You leave the army, the wallet stays, and the guards
    turn on you.
- **Pardons:** the Dawn Shrine (Thornhold) pardons renegades of the
  Concord; the Ember Confessor (Cinderfall) pardons those of the Host. The
  wait counts up for each soldier of the faction left that you kill, and
  you return to the old wallet.
- **The Ember Host's army:** now inside the Host faction (level 45, 2,000
  points). Leaving any army is free.
- **Adventurers:** 58% Concord, 42% Host, and 6% of those off the Isle are
  renegades.

Plan. This changes who the sides are:
- **Two factions to start in:** the **Concord** (Thornhold or Saltmere)
  and the **Ember Host** (Cinderfall). Both are chosen at creation
  (PLAN 7.3a). The Host stops being something only a level-50 Unsworn can
  join.
- **Renegades** (today's **Unsworn**; the name can change, "Renegades" or
  similar): not a starting choice. You become one in play.
- **Safe mode** (IAO's *seguro*): a toggle, **on by default**, with its own
  key and an icon in the side panel. While it is on you cannot strike
  anyone of your own faction (characters or soldiers), nor start a fight
  with a character who is not your enemy. A strike that would do it is
  refused with a message ("Safe mode is on: S to turn it off").
- **Becoming a renegade:** with safe mode off, striking someone of your own
  faction makes you a renegade at once:
  - You leave your faction and your army, and the points of its wallet
    stay behind, as in a change of side (6).
  - Your old faction's guards and soldiers attack you, and its towns
    will not serve you (`enemy_town`).
  - A line in the console and a banner say so.
- **Renegades** fight anyone out of towns, as the Unsworn do now (PEOPLE
  6.6). The free towns serve them. They earn points from kills like
  today's Unsworn, and can be hunted by both factions.
- **The way back:** a pardon, like today's Dawn Shrine for the Concord (a
  wait in play time, longer for each kill of your old faction since, or
  paid in gold), and a Host equivalent in Cinderfall. You return to the
  faction you left, without your old army rank.
- **Adventurers:** made Concord or Host by their city (PEOPLE 7.6), and a
  few turn renegade in play: greedy ones that lose their temper, by the
  same rule.
- **What changes in today's rules:**
  - The side choice at the harbour goes away.
  - The Ember Host's requirement (Unsworn, level 50) becomes an army
    inside the Host faction (like the Dawn Guard for the Concord).
  - The Unsworn's "anyone may attack" moves to renegades.
  - The pardon applies to renegades.
- **Tests:**
  - Safe mode on refuses striking your own faction.
  - Off, the first strike makes you a renegade: guards turn on you and
    towns refuse you.
  - Renegades fight anyone out of town.
  - The pardon brings you back without your rank.
  - Creation offers only Concord and Host cities.

---

## 12. Kills decide the sides (owner, 2026-12-03)

Replaces sections 5.1 to 5.3 (points, entry, ranks), the Ember Host's
entry in section 2, and the creation choice in section 11. Not built yet.

### 12.1 Where you may fight

- **Inside a city nobody may fight**, whatever the side. No strike, no
  spell on a person. (Thornhold's High Square no longer lets rivals
  fight.)
- Fighting between people happens only on **unsecure maps**, outside
  cities.

### 12.2 The three standings

| | Concord | Unsworn | Ember Host |
|---|---|---|---|
| How you get there | everyone starts here | on an unsecure map, safe mode off, you strike a Concord or an army member | level 35 and 500 kills, as an Unsworn |
| Who may attack you | Unsworn and Ember | everyone | everyone |
| Whom you may attack | Unsworn and Ember | everyone | everyone, other Ember too |
| Army | the Dawn Guard: level 35 and 300 kills | none; an Unsworn cannot join the Dawn Guard | the Host is the army |

- **Everyone starts Concord**, in Thornhold or Saltmere. The Cinderfall
  start and the choice at creation go away.
- A Concord cannot hit a Concord: the first strike with safe mode off
  makes you Unsworn at once (section 11, renegades; Unsworn replaces
  "renegade").
- A Dawn Guard member who strikes a Concord or a Dawn Guard member the
  same way loses the army and becomes Unsworn.
- Only an Unsworn can become Ember Host: a Concord cannot reach 500 kills
  without being one, because most of those kills are on Concord.

### 12.3 Kills

- **A kill is the death of a character** (an adventurer, or a real player:
  owner, 2026-12-03) by your hand. Creatures, soldiers and guards do not count.
- **A character 10 or more levels below you does not count** (owner,
  2026-12-03; "10 or more", as SERVER.md 6.7).
- Two counters, kept for life and saved:
  - *Army kills:* characters of the Unsworn or the Ember Host.
  - *Ember kills:* every character: Unsworn, Concord, Dawn Guard or Ember
    (an Ember killing an Ember counts).
- A Concord's kills of Concord cannot happen (you turn Unsworn first), so
  they never count towards the army. If you are pardoned back into the
  Concord, the Ember kills you made stay in their counter and the army
  counter stays as it was.

### 12.4 Joining and ranks

| | Dawn Guard | Ember Host |
|---|---|---|
| Needs | Concord, level 35, **300** army kills | Unsworn, level 35, **500** Ember kills |
| Recruiter | Marshal in Thornhold | Warlord in Cinderfall |
| Rank | 1 at 300, +1 for every 100 more kills, **10 at 1,200** | 1 at 500, +1 for every 100 more, **10 at 1,400** |

- All kills made before joining count: someone with 600 army kills who
  joins is at once rank 4 (300 gives rank 1, 400 rank 2, 500 rank 3, 600
  rank 4).
- Rank follows the counter: it needs no talk with the recruiter once you
  are in (owner's answer 1 at the end of this section).
- **Ten ranks each** (the fifteen of 5.3 are cut to ten), each with its
  own name; the title shows before the name.

| Rank | Dawn Guard (kills) | Ember Host (kills) |
|---|---|---|
| 1 | Sworn Blade (300) | Cinderborn (500) |
| 2 | Shieldbearer (400) | Raider (600) |
| 3 | Sergeant (500) | Flamecaller (700) |
| 4 | Lieutenant (600) | Reaver (800) |
| 5 | Captain (700) | Scorcher (900) |
| 6 | Vanguard (800) | Ashbringer (1,000) |
| 7 | Knight (900) | Cinder Knight (1,100) |
| 8 | High Knight (1,000) | Herald of Ash (1,200) |
| 9 | Lord Protector (1,100) | Prince of Ruin (1,300) |
| 10 | Dawnbringer (1,200) | Ashen Sovereign (1,400) |

*The names are proposed, taken from the old list (5.3).*

### 12.5 Gear

- **Faction gear comes only from rank**, never from anything else (kept
  from 5.4: never drops, cannot be sold).
- Proposed tiers across ten ranks: armour I at rank 1 and armour II at
  rank 10; weapon I at rank 1, II at 3, III at 5, IV at 7, V at 10.
- The experience gift on joining stays.

### 12.6 Leaving, losing and pardons

- A Dawn Guard member who breaks the law (12.2) loses the army and becomes
  Unsworn. Kills stay.
- An Ember member may leave; the renounce price stays and you become
  Unsworn.
- **Pardons exist for everyone Unsworn**, including a former Ember Host
  member: you must first be Unsworn (leave the Host), then the Dawn Shrine
  in Thornhold takes you back to the Concord, with the wait of section 6.
- After a pardon you are Concord and must join the Dawn Guard again at the
  Marshal; your army kills still count.
- Faction **events** (Relic, Caravan, Border) stay; **reputation** stays.
  Events are one faction against the other, so an Unsworn cannot take
  part: a lone Unsworn at the Border counts for nobody (owner, 2026-12-03).
  Points as a currency go away.

### 12.7 What changes in the code

- `entity.side`: "concord", "unsworn", "host" (the "renegade" group is the
  Unsworn); `army` stays. The `points` wallets and `Data.RANKS` (15) go,
  replaced by two kill counters and ten ranks per army.
- `sim/faction.gd`: who may attack whom; no fighting in a city for anyone;
  the kill rule (a character, not 10 or more levels below).
- Creation: Concord only. The Host's adventurers: today 42% of
  adventurers are Host; they now come from Unsworn adventurers with
  enough kills (PEOPLE, a follow-up).
- Tests: the kill rule, rank from kills (600 gives rank 4 at once),
  strike in a city refused, Concord strike makes Unsworn, the army lost
  and regained, pardon of a former Host member, gear from rank only.

**Answered (owner, 2026-12-03):**
1. Rank follows the kill counter by itself: the rank and title change the
   moment the count passes the next 100, with no visit to the recruiter.
2. Adventurers all start Concord; some turn Unsworn in play, and some of
   those reach the Ember Host by kills. The Host starts small and grows.
   (Today's 42% Host at the start goes away; PEOPLE follows.)

### 12.8 Build steps (Server line, proposed 2026-12-03; GDScript rules, the Engine line ports later)

Scope measured: `renegade` 32 places, `.points` 15, `RANKS` 10, `"host"` 28,
`.army` 36, `faction` 101 across `sim/`, `server/`, `view/`; `tests/data/e4_small.rec`
is a recording the C++ engine replays, so every step that changes what a
fight does re-records it (the Engine line is told first). One commit each,
tests with it:

1. **Rules only, nothing wired** (`sim/link/rules.gd`, pure and testable):
   standing of an entity (`concord`/`unsworn`/`host`), `may_attack(a, b,
   in_city, safe_mode)`, the level floor (a character under level 10 cannot
   be attacked by another person on any map), `kill_counts(killer, victim)`
   (a character, not 10 or more levels below), rank from a kill count for
   both armies (600 gives rank 4). Tests: the whole 12.2 table, 12.3 and 12.4.
2. **Fighting rules in the world**: no strike or spell on a person inside a
   city; the first strike with safe mode off against a Concord turns a
   Concord Unsworn; a Dawn Guard member doing it loses the army. Re-record
   `e4_small.rec` only if a recorded fight changes.
3. **Counters and ranks**: two kill counters per character, saved (a save
   migration: points and old ranks go, army kills start at 0), rank follows
   the counter, joining at the Marshal (Concord, level 35, 300 army kills)
   and the Warlord (Unsworn, level 35, 500 Ember kills), leaving, pardon
   at the Dawn Shrine. Faction gear only from rank (12.5).
4. **Creation and people**: Concord only at creation (no Cinderfall start,
   no choice); adventurers all start Concord, some turn Unsworn in play (PEOPLE
   follow-up; the 42% Host start goes away); view texts and the standing
   shown in the UI (Client line).

**Answered (owner, 2026-12-03, DECISIONS eb6c1f29):** kills of real players
count toward rank like adventurers, with the same 10-level rule. (12.3's
"an adventurer (a computer-run character)" reads: any character.)

**Step 1 done** (2026-12-03): `sim/link/rules.gd` has `standing`, `may_attack`
(`"no"`, `"yes"` or `"unsworn"`), `kill_counts` and `rank_from_kills`, tested
by group `standings` (`tests/test_standings.gd`); nothing in the world calls
them yet. The kill gap is "10 or more" (`Rules.KILL_GAP`, owner's answer).
The level floor covers computer-run adventurers too (owner, DECISIONS
dd4131ec): neither players nor adventurers may attack a player under level 10;
creatures still can.

**Step 2 done** (2026-12-03): in `sim/world.gd`, `_can_harm` refuses any
character's blow at a player under level 10 (adventurer AI never picks such a
player as prey, since it targets only where `_can_harm` holds), and `peaceful`
now holds between two characters whenever either stands in a city, whatever the
side (guards and soldiers keep their old town law). The Concord-strikes-Concord
turn to Unsworn, and the Dawn Guard member losing the army, already existed
(`_turn_renegade`, FACTIONS 11). Fights between characters change, so
`tests/data/e4_small.rec` and same_world may differ.

**Step 3 done** (2026-12-03): faction points are gone; two kill counters per
character (`army_kills`: victims of the Unsworn or the Host; `ember_kills`: every
character; both for life, saved). Rank follows the counter by itself
(`Armies.sync_rank` after each counted kill; `Rules.rank_from_kills`, 10 ranks, the
titles of 12.4 in `content/ranks.json`); the new rank's gear is collected at the
recruiter ("Collect your gear"; weapon tiers at ranks 1, 3, 5, 7, 10, armour at 1
and 10, the items' `rank` remapped 1/4/8/11/15 to 1/3/5/7/10). Joining: the Dawn
Guard needs a Concord, level 35 and 300 army kills; the Ember Host an Unsworn (or
a Host-side body without army), level 35 and 500 Ember kills, and joining makes the
side `host`. Leaving the Dawn Guard is free; leaving the Host costs the renounce
price (3,000 gold) and makes you Unsworn with the Concord as `former_side`, so the
Dawn Shrine's pardon is the way back. Kills stay. Soldiers' deaths pay nothing
(the engine's `faction_points` reaction is kept as a no-op); events and faction
quests pay reputation only. Kills of the same victim within `WAR_REPEAT_TICKS` do
not count twice. A Host body striking a Host body is no longer a renegade
(`_turn_renegade` is for the Concord only); Host adventurers do not hunt each
other yet (a PEOPLE follow-up).
**Save migration** (`Entity.from_dict`): a save with neither counter: a member
keeps its rank (counter set to entry + (rank - 1) * 100, rank clamped to 10),
anyone else starts at 0; `points` is ignored and no longer written. Tested by
`test_old_save_points_become_kills`.

**Step 4 done** (2026-12-03): creation is Concord only. `World.character_new`
ignores the faction asked for (an old client may still send "host") and
refuses a city that is not a start (`content/origin_cities.json` gets
`"start": true/false`; Cinderfall is false; `Data.start_cities()`); the creation
screen (`view/creation.gd`) lists only the start cities and says everyone starts
in the Concord. Adventurers are all born Concord (the old 58/42 draw is kept
as a discarded draw so every later draw of a world keeps its place); 6% of
those not on the Isle or the grounds are Unsworn; at level 35 a Concord may
serve in the Dawn Guard and an Unsworn in the Ember Host (so the Host starts
small and grows with the Unsworn; a Host member's side is `host`). Roster
characters born in a city's grounds are Concord, and none is born in
Cinderfall's. Tests that made a Host player at creation make a Concord and set
the side by hand (`test_net_blow_changes_health`). Host adventurers still do
not hunt each other (PEOPLE follow-up).

**FACTIONS 12 is done** (steps 1 to 4, 2026-12-03).

**Host adventurers hunt each other** (done 2026-12-03, Server line, PEOPLE
follow-up). `World._can_harm`: an adventurer of the Host may strike any
character that is not a teammate (before: not its own side); the city law
(`peaceful`), the Isle, ghosts and the level floor (a player under level 10)
are unchanged. A Host *player* is still bound by safe mode. The courage rule
(`Inputs.brave_enough`): an Ember Host member needs no greed to pick on its
own side (others still do), and only goes for one it clearly outweighs (the
same odds bar plus 0.4). Its kill counts as any Host victim does (army and
Ember counters) and does not turn it renegade. Not changed: an adventurer
under level 10 is not protected (the floor is for players, SERVER 6.7), and
area spells still skip a friend (`friend`: Host and Unsworn count as friends
for healing), so a Host mage's area spell does not hit another Host member
while its bolts do. Tests: `test_host_adventurers_hunt_each_other`. same_world:
identical at t=2400 (44,532 body checkpoints): the world starts without Host
adventurers in range of each other; the full suite and the engine replays
(`e4_small`, `e5_small`: 0 differ) are unchanged.
