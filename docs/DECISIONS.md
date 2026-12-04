# Decisions waiting for the owner

Written 2026-12-01. Every question the plan files leave open, in one
place, each with a recommendation. Answer in any form ("1 yes, 2 no, 7:
the second") and the answers are written back into the plan each came
from.

How to read it: **bold** is the question; *Recommended* is what the plans
do if you say nothing; the last line names what waits on it.

---

## Where it stands (2026-12-03)

All 56 questions are answered or void (2026-12-03, in session): see
"Answered by the owner" below. The old list of what was open follows, kept
for the history.

13 of the 36 are answered or done: 1, 2, 3, 5, 6, 7, 8, 9, 13, 14, 15,
26, 27. Question 4 is answered in part. Still open, and what waits:

- 4: who draws faces and boss pieces. Waits: nothing now; the tool drew
  every piece, and any one can be replaced later.
- 10: bosses resist or are immune to paralysis. Waits: one constant.
- 11: skill caps at level 50 or 40. Waits: nothing; 50 stays.
- 12: experience per skill point. Waits: nothing; none is given.
- 16: order of the new classes. Waits: CLASSES, after C0.
- 17: army gear for the new classes. Waits: each new class's step.
- 18: a signature spell for the wanderer. Waits: a SPELLS step.
- 19: scroll prices. Waits: a character played to Magic 50.
- 20: spell names. Waits: nothing.
- 21: which boss heals itself. Waits: `docs/AI.md` A9 (optional).
- 22: the gladiator's two-hand combos. Waits: nothing; not planned.
- 23: how close to ImperiumAO. Waits: nothing; the plan's way holds.
- 24: old or new look. Waits: the world and interface art.
- 25: big bosses on several tiles. Waits: ART R5 (creatures, bosses).
- 28: a swimming mount. Waits: nothing; boats do it.
- 29: paid flights. Waits: nothing; ship tickets do it.
- 30: what changes while you are away. Waits: server mode (PLAN 7.8).
- 31: your Mac or a hosted server. Waits: server mode (PLAN 7.8).
- 32: hunger and thirst. Waits: nothing; none planned.
- 33: new skills, and Leadership and Stealing. Waits: PLAN 7.9.
- 34: trading and duels with adventurers. Waits: `docs/AI.md`, later.
- 35: `assets/` large in git. Waits: GEAR_ART G8 (packed sheets).
- 36: the README's key table. Waits: the next keys added.

### Answered by the owner, 2026-12-03 (in session)

- **37:** the file split goes first in the next round.
- **38:** two sessions side by side (world steps W1 to W7, view steps M1 to
  M5), each in its own worktree. SPLIT open questions: 3, move the ground
  code as it is (VIEW V1 later); 4, `tools/make_art.py` may go at D2.
- **39:** mounts and wargs accepted as drawn, the mule and the griffin
  too (branch `gear-art-samples`). MOUNTS question 2, the ladder, is next.
- **40:** the Shoal Isles' props accepted (same branch).
- **41:** bridges and fords accepted (branch `world-river`).
- **43:** dress the seventeen older dungeons: turn `DungeonGen.DRESS_ALL`
  on (torches, pillars, crates, bones, webs, rails, light pools; rooms,
  stairs and creatures unchanged).
- **44:** the new bosses drop jewels within today's rules; Old Nettle's
  herbs are the existing herbs. No second gear signature.
- **45:** no fighting anywhere inside a city, for everyone; fighting only
  on unsecure maps. (More than a square: the whole city.)
- **46 and the factions' whole shape:** replaced by kills. Everyone starts
  Concord; Dawn Guard at level 35 and 300 kills of Unsworn or Ember
  adventurers; Ember Host from Unsworn at level 35 and 500 kills; ten
  ranks each, one more per 100 kills; faction gear only from rank. Written
  in `docs/FACTIONS.md` section 12, with two small questions left there.

- **47:** Firebolt keeps its Magic 20 gate.
- **48:** the Border is one faction against the other; an Unsworn cannot
  take part, so a lone Unsworn at the crossing counts for nobody.
- **49:** P1 yes, retune War Cry, Eclipse Fist and Piercing Shot as Frenzy
  was (10 to 15% less health lost, never fewer wins). P2: no class loses
  less health than the Warrior at the same tier, from level 40. P4: build
  the mainland journey tool and measure first; the owner sets the deaths
  and pace targets from the numbers.
- **50:** S8 now. S9 yes: scons and the `godot-cpp` sources may be
  downloaded and a build step per platform added (name each file and its
  source before each download). S10 not decided.
- **51:** the online peak stays at 600.
- **52:** chests, random and modest ("nothing too strong"): creatures
  sometimes drop a chest to open for random loot, and the Undercroft's
  sealed vault gets a fixed coffer with the same kind of table.
- **53:** soft edges between kinds of ground: drawn edge pieces (line B,
  then the view).
- **54:** draw paving and plank tiles for squares, streets and quays.
- **55:** town walls: a joining prop with gate and tower pieces.
- **56:** redraw the first town buildings with Thornhold's detail.

- **10:** bosses keep resisting paralysis (half as long). **11:** skill
  caps stay at 50. **12:** a skill point gives no experience.
- **16:** order of the new classes: mercenary, monk, necromancer, bard.
  **17:** army gear: the nearest existing kind (crafted top gear for each
  is fine; little time on shop items).
- **Classes:** the **wanderer is removed** (CLASSES C0d), and the
  **berserker, priest and druid are not built**. Seven classes remain
  (warrior, paladin, gladiator, hunter, mage, cleric, assassin), four are
  to build (mercenary, monk, necromancer, bard). **18** (a signature spell
  for the wanderer) is void.
- **19:** scroll prices stay until a caster is played to Magic 50.
  **21:** the Catacomb Warden heals itself (AI A9). **22:** the gladiator's
  blows keep their chance to paralyse, which works on everything (bosses
  resist, half as long); they gain a smaller chance to disarm (temporary,
  the `disarmed` effect) and a still smaller chance that the weapon falls
  to the floor as a pickup, anyone may take it; both only on adventurers.
  No two-hand combos. (A new rule: `docs/CLASSES.md` and the gladiator's
  numbers in `docs/BALANCE.md` P1 to be written when built.)
- **23:** closer to ImperiumAO, **in ideas and still original**: take the
  kinds of creatures, the gear tiers and themes and the art direction
  (mood, palette, proportions) as far as they go; names, lists, numbers
  and pictures stay our own (PLAN 2, rule 1 holds). The plans CREATURES,
  ITEMS and ART get a pass for ideas worth taking.
- **24:** the interface in today's look (near-black, thin brass); the world
  in the older, earthier look. **25:** big bosses are only drawn big (one
  tile for the rules). **28:** a swimming mount later. **29:** no paid
  flights.
- **30 and 31:** plan **server mode** so that being connected or not
  changes nothing: the world always runs, hosted on a **cloud server** with
  **account creation and login** (PLAN 7.8 stages 1 to 5, all wanted;
  the stage 1 seam first). Which things keep going while nobody is
  connected (PLAN 8) is still to settle.
- **32:** no hunger and thirst. **33:** Leadership and Stealing stay out.
  **34:** duels and trading with adventurers, both later. **35:** `assets/`
  is left until G8 packs sheets. **36:** the README's key table is updated
  when keys change. **4:** the tool's art stays for faces and boss pieces;
  any piece may be replaced by hand later. **20:** spell names: nothing
  waits on it.
- **The next round, 2026-12-03:** performance (compiled code) and server
  mode first, then the rest; **several people online at the same time**,
  each in their own zone. Planned in `docs/SERVER.md`, which ends with
  its answers in section 6: C++ (no C#); built for about 50 online; 10
  characters per account, with an email; macOS plus a browser thin client
  tried by a spike after SV5; downloads yes (each named first); hosting
  decided at SV6; characters under level 10 cannot be attacked by other
  people.
- **Factions, small:** a kill's rank follows the counter by itself;
  adventurers all start Concord (FACTIONS 12).

Every numbered question, 1 to 56, is answered or void. What is left is
not a question but work: the next round's steps (the split, the faction
rules of FACTIONS 12, CLASSES C0d, server mode, the mainland journey,
S8 and S9, chests, the art waiting on the owner's yeses, now given).

### The engine in C++ (2026-12-03): `docs/ENGINE.md` section 11

The owner asked to plan the whole simulation in C++. Open, asked one at a
time:

1. A core with no Godot in it (`engine/`) and a thin binding (`native/`)?
   **Answered: yes, no Godot in the core** (data crosses the binding once a
   tick as a snapshot).
2. Content to JSON, `data.gd` retired as the source?
   **Answered: the faster and simpler choice, so JSON in `content/` is the
   one source** (same speed: loaded once; no copies to keep in step).
3. Drop the outline and the quarter rate once the engine is fast?
   **Answered: if running a map costs about the same as not, every map runs
   normally** (full rules, full rate, no sleeping zones), measured at
   ENGINE E11 against 50 players under 5 ms a tick.
4. The server as headless Godot with the extension, or a standalone
   program? **Answered: headless Godot**, with plain WebSocket peers and
   binary packets encoded in C++ (not the high-level multiplayer).
5. Rule changes (FACTIONS 12, CLASSES C0d and the four classes, the
   Gladiator, chests, level-10 protection) wait for the flip, C++ only?
   **Answered: yes, they wait for ENGINE E9 and are written in C++ only.**
6. A bit-for-bit port proven tick by tick, or new dice proven by
   statistics? **Answered: bit-for-bit, tick by tick.**
7. The map generators stay GDScript build tools? **Answered: yes, they
   stay.** All seven answered; the Engine line starts with G1.

Also answered: **T3 (ENGINE 7.4), turn order: rotate** the start of each
tick's walk through a zone's bodies, so the oldest body does not always act
first.

### Polish (2026-12-03): `docs/POLISH.md`

Answered by the owner, one at a time: **sound** (effects and music);
**shipping**: title screen, settings, key rebinding, a signed macOS app;
**with others**: chat, friends, reports and bans, trading (duels later);
**night**: moody but readable (about 40% darker, blue tint, lights stand
out); **a plain clothes set** for townsfolk and the cheapest shop items.
**When: after the C++ port**; small bug, flake and doc fixes (POLISH 6) any
time.

### Passwords (2026-12-03, SERVER SV4)

PBKDF2-SHA256 now; **argon2id later in `native/`**: the owner said yes to
downloading the reference argon2 sources for it (before SV8).

### Argon2id now (2026-12-03)

- **The Server line builds Argon2id passwords now**, in `native/` (owner,
  after SV1 to SV8 were done).
- Old PBKDF2 hashes keep working and are rehashed with Argon2id at the next
  login.
- Where the library is not built, the server keeps PBKDF2 and says so in its
  log.
- The argon2 reference sources are a download, named and approved by the
  owner in the Server line's session.

### Testing (2026-12-03): `docs/TESTING.md`

- **Per step, test by what changed:** rules or data mean the full suite.
  Other areas run their own groups. The robot runs only through
  `robot_changed.sh`. Docs need nothing.
- **At merge:** a fast-forward needs nothing. A real merge runs the changed
  areas. The full suite runs once per batch (every 3 merges or hourly) and
  before main.
- **Faster runs** (TS1 to TS5, by the Server line after PO20): pick tests by
  changed files, shorten the four long tests, shard by measured time, one
  heavy run at a time on the Mac, and never test the same tree twice.

### The game's name (2026-12-03)

- **The game is called IridiumAO** (owner). The name players see is
  `IridiumAO`: the window title, the start menu, the app (`IridiumAO.app`),
  mails, the README, the plans' titles.
- **Inside names stay** to avoid churn mid-port: the repository and folder
  `argentao`, the C++ classes `ArgentaoEngine` and `ArgentaoSpace`, the
  library `libargentao`, `ARGENTAO_*` settings, the server's file and user
  names.
- Godot keeps a game's own files under its name, so they moved to
  `app_userdata/IridiumAO`. The old folder was copied there on the owner's
  Mac and kept.

### Client install and updates (2026-12-03): `docs/CLIENT.md`

- **Testers:** only the owner for now. **Platforms:** macOS on Apple
  Silicon only.
- **Updates:** our own updater, in the game, with a signed manifest. Content
  and scripts come as a pack with no reinstall; a new engine or library
  replaces the whole app.
- **Online needs the latest version;** offline still plays the installed
  one.
- **Icon:** an iridium crystal on a shield, smooth and painted-looking,
  drawn as an SVG by a tool; three samples for the owner's pick first
  (CLIENT CL0).
- **Built by a third session, the Client line**, from 2026-12-03, beside
  Engine and Server.

### Small rule changes (2026-12-03): `docs/TWEAKS.md`

Answered by the owner, one at a time:
- **Glows:** no creature glows, bosses included, so a coming drop cannot
  be seen; characters keep the glow of the gear they wear.
- **Spawns:** creatures appear on a random free tile of their map each time
  they (re)spawn, never in a safe area or near a player or exit; **bosses
  keep their lair**. Spread out, they were met about ten times less;
  **owner: keep them anywhere on the map and add creatures** until the
  encounter rate is closer to today's, **but not too many: at most 1.5
  times; lower XP is fine** (TWEAKS R4).
- **Shields:** race scales the block chance: dwarf 1.10, orc 1.05, human
  1.00, elf 0.95, halfling 0.90. Shields also block **arrows and thrown
  weapons**; spells still pass.
- **Starting gear:** every class starts with a kit (weapon, body, Leather
  cap, Wooden shield where it can); a new level-1 **Cloth robe** for the
  robe classes; adventurers fall back to the kit when no shop piece fits.
- **Blocking:** nobody swaps tiles with anybody, in towns and between
  teammates too; everyone blocks like creatures do (TWEAKS R6).
- **Hiding:** you can walk while hidden, at 70% speed; it lasts 5 s at
  Hiding 0 up to 15 s at the cap; an attack, a cast or being hit ends it;
  then 10 s before hiding again (TWEAKS R7).
- **When:** now in GDScript, before ENGINE E4 ports combat (the port then
  copies them).

### New questions from the plans (2026-12-03)

Each plan's "Where it stands (2026-12-03)" section has its own list with
the details; these are the ones that decide the next steps. Numbered on
from 36 so answers can name them.

**The next round**

37. **Which line goes first?** Balance (P1, P2, P4), speed (S8 to S10),
    the file split (SPLIT), more content (classes C1 on, spells S6,
    maps' next places), or art (mounts, night). (PLAN)
38. **The split: when, and how many sessions?** At the start of the next
    round with the other lines paused on `sim/world.gd` and
    `view/main.gd`, or later; one session or two side by side. (SPLIT)

**Waiting on a yes for samples already drawn**

39. **Mounts and wargs** (branch `gear-art-samples`): yes as drawn? The
    samples also hold a **mule** and a **griffin**, which are in no
    plan: real mounts, or art only? ITEMS proposes a ladder (mule at
    level 3, army chargers and the griffin at 45) with four choices in it
    (MOUNTS question 2). (MOUNTS, GEAR_ART)
40. **The Shoal Isles' props** (same branch): yes? (GEAR_ART)
41. **Bridges and fords** (branch `world-river`): yes? (WORLD, ART)
42. *Withdrawn:* the cast pose was never an open question. The cast
    frame (main hand raised) is drawn for every piece and in the game.
43. **Dress the seventeen older dungeons** (`DungeonGen.DRESS_ALL`,
    sample `docs/maps/dungeons-sample.png`)? (MAPS 14)

**Rules**

44. **The new bosses' own pieces:** jewels within today's rules, or a
    second gear signature (a rule change)? And Old Nettle's herbs: a new
    material, or the existing herbs? Their drops wait on this, and so do
    the Lamplighter's and the Coiled Queen's (MAPS 13). (ITEMS, MAPS 11.6)
45. **A no-fight square in each capital** for everyone? Today rivals
    fight in Thornhold's High Square. (FACTIONS)
46. **Army entry at level 45 and 2,000 points:** keep as endgame, or
    lower (30 to 35)? (FACTIONS)
47. **Firebolt's Magic 20 gate** (a new mage casts it from about level 10,
    it was level 3): keep or lower? (SPELLS)
48. **Problem 27:** a lone renegade holding the Border crossing counts
    for the Host, or for nobody? (PLAN, FIXES)
49. **Balance P1, P2, P4:** retune the late techniques as Frenzy was; may
    casters lose less health than the Warrior from level 40; build the
    mainland journey (15 to 50), with what deaths and pace? (BALANCE)

**Speed and the world's size**

50. **S8 now or later?** Profiling says it is under a third of its
    target. **S9 and S10** (compiled code, downloads, a build per
    platform): wanted at all? (SPEED)
51. **The online peak:** raise it from 600 to 1,000 now? (PEOPLE, WORLD)

**Added later**

52. **Chests:** a coffer in the Undercroft's sealed vault, with its own
    loot (gold, old Thornhold jewellery), a new rule; or no chests?
    (MAPS 14)

53. **Soft edges between kinds of ground:** edge pieces (line B and the
    view), a blended border in the view alone, or hard edges? (ART 6)
54. **Paving and planks** for squares, streets and quays: draw them as
    tiles, or reuse cobbles and boardwalk for now? (ART 7, MAPS 8)
55. **Town walls** round Thornhold: a joining prop with gate and tower
    pieces, a tile kind, or no walls? (ART 8, MAPS 8)
56. **Redraw the first town buildings** with Thornhold's detail so all
    towns match, or keep them? (ART 9)

Smaller ones, answered when their step comes: AI A8 (the overlay and
the first curve), the Isle's experience (WORLD 6), one vault or one per
town (WORLD 6), the instruments in one step or two (ITEMS I9), clothes
and masks as items (GEAR_ART), gnome bodies (GEAR_ART 2a), night (ART
R4), re-measuring the view (VIEW).

---

## A. Blocking work that is close

These hold up steps the implementing session will reach soon.

1. **Far fights in coarser steps?** Zones two or more exits from you
   would run every fourth tick. Fights there are fair (a test demands win
   rates and progress within 10% of the full rules) but resolved in
   steps of a fifth of a second.
   **Answered 2026-12-01: yes.** It takes the tick from about 10 ms to
   about 4. `docs/SPEED.md` S5 may be built without asking again.

2. **Simpler rules far away?** Zones four or more exits from you would
   run by a table made from the real rules, and switch to the full rules
   before you can see them. The one loss: adventurers of opposite sides
   do not fight each other there.
   **Answered 2026-12-01: yes.** Built after S5 has been played with for
   a while. Fights between the sides in those far zones are left out, as
   planned (not asked for). `docs/SPEED.md` S7 may be built without
   asking again.

3. **How big should the world get?** Today: 82 zones, 600 adventurers at
   the peak.
   - About the same: stop the speed work after S6.
   - Two or three times: S7 is needed.
   - Ten times: compiled code (S9, S10), which needs build tools
     downloaded and a build per platform.
   **Answered 2026-12-01: size should not cost anything.** Two steps
   were added for that and agreed: `docs/SPEED.md` S7b (far zones worked
   out only when something needs them) and S7c (saving only what
   changed, maps loaded on demand). With them the world can be as large
   as there is content for. Compiled code (S9, S10) stays unplanned
   unless many more characters are wanted around you at once.

4. **Who draws the art?**
   - The script, as now (no downloads, consistent, slow to make
     beautiful).
   - You or an artist draw the pieces that matter most by hand (the
     player's gear, bosses), the script the rest.
   - An image tool.
   **Partly answered 2026-12-01:** the owner sent reference pictures and
   asked for the whole gear art to be designed: `docs/GEAR_ART.md`. The
   tool draws the sample sheet (its step G0); who draws faces and boss
   pieces is decided on seeing it. Any single picture can be replaced by
   a hand-drawn one later.

5. **The Antidote: remove it?** You said "no antidote potion"; the
   alchemist's Antidote already existed. Cure Poison and Break Free now
   cover poison.
   *Recommended: remove it (FIXES F9), as you said.*
   Done 2026-12-01: removed (`docs/FIXES.md` F9).

6. **Commit about 1,000 missing `.import` files?** Godot expects them in
   git; earlier art runs skipped them.
   *Recommended: yes, once.*
   Done 2026-12-01: committed (`docs/FIXES.md` F10).

---

## B. Balance

Numbers only you can judge by playing.

7. **Frenzy:** a third more blows for 10 seconds of every 30, for 8%
   health and 30 stamina. Measured: it roughly pays for itself, no more
   (warrior slightly ahead, gladiator slightly behind).
   *Recommended: lower the health cost to 5%.* A technique that only
   breaks even will not be used.
   Waits: nothing; one constant.
   **Answered 2026-12-03:** the owner took the tried Frenzy: 4% health,
   25 stamina, blows a third faster (`docs/BALANCE.md` B5, `3d8429d9`).

8. **The gladiator at level 1** deals 1.46 times the warrior's damage;
   the target is 1.2 to 1.45.
   *Recommended: leave it.* It is 0.01 over, at level 1 only.
   Done 2026-12-03: put inside the target anyway. Its Leather Wraps roll
   0-2; level 1 is now 1.26 (`docs/BALANCE.md` P3, `ff22afb7`).

9. **The early game is hard.** With every skill at 0, the warrior ends
   five wolves at 8% health and dies about three times on the bandit
   quest.
   - Lower early creatures' damage.
   - Lower the first quests' creature levels (bandits are level 5).
   - Leave it.
   *Recommended: the second.* The creatures stay dangerous later; only
   the first hour eases.
   Waits: a balance pass.
   **Answered 2026-12-01 to 2026-12-03:** no level is lowered. The
   bandits stay at level 6 (`docs/BALANCE.md` B1, `89cc113e`); Greymane
   and the Broodmother were retuned (B2); the bandits join less, aggro 6,
   and no lower (B3, closed in `af34ec55`).

10. **Bosses and paralysis:** they resist it (half as long). Immune
    instead?
    *Recommended: keep resisting.* Immunity would switch the gladiator's
    main tool off in exactly the fights that matter.

11. **Skill caps** reach 100 at level 50. The genre's reference reaches
    100 at level 40.
    *Recommended: keep 50.*

12. **Should a skill point also give character experience?** The
    genre's reference gives 50 a point; we give none.
    *Recommended: no.* It would speed levelling for crafters and change
    every balance number.

---

## C. Items (`docs/ITEMS.md`)

13. **The class table of gear** (its section 3.3): yes as drawn? Where
    it differs from ImperiumAO: gladiator and hunter in lighter armour,
    with few or no shields.
    *Recommended: yes.*
    Waits: ITEMS I1 (gear families).
   **Answered 2026-12-01: yes, as drawn.** Built in ITEMS I1c
   (`0f40b0e4`).

14. **Drop chances:** 0.5% for a common creature's signature piece, 3%
    for a mini-boss's, 4% for each top piece on a boss.
    *Recommended: keep.* At 0.5% a piece takes about 200 kills.
   **Answered 2026-12-01: kept.** Built in ITEMS I3 and I5 (`ee162de1`).

15. **How much better is better?** A crafted ("fine") piece is half a
    tier above the sold one; a dropped ("signature") piece a whole tier.
    *Recommended: keep.* Enough to want, not enough to make shops
    pointless.
    Waits: ITEMS I4 and I5.
   **Answered 2026-12-01: kept**, in exact numbers (`docs/ITEMS.md` 6,
   answer 17). Built in ITEMS I4 (`04302aa8`) and I5 (`ee162de1`).

---

## D. Classes and spells

16. **Order of the new classes:** berserker, priest, monk, necromancer,
    mercenary, bard, druid.
    *Recommended: keep, but the mercenary second.* It is a warrior class
    and nearly free once the berserker exists; the necromancer and bard
    wait on summons and instruments.

17. **Army gear for the new classes:** their own axes and armours, or
    the nearest existing kind?
    *Recommended: the nearest existing kind.*

18. **The wanderer has no signature spells.** Give it one?
    *Recommended: yes, one.* Every other class with mana has some.

19. **Scroll prices:** nearly free at the bottom, about 10,000 gold at
    Magic 100.
    *Recommended: keep until someone has played to Magic 50.*

20. **Spell names:** all proposals. Rename any you dislike; nothing
    waits on it.

21. **Which boss or special creature heals itself, if any?**
    *Recommended: one, the Catacomb Warden (an undead boss, level 26): it
    suits it, and it comes early enough to teach the idea.*
    Waits: `docs/AI.md` A9 (optional).

22. **Gladiator's two-hand combos:** build them, or keep the class to
    paralysis?
    *Recommended: not now.* The class works; the spell plan gives it
    more.

---

## E. Art (`docs/ART.md`)

23. **How close to ImperiumAO?** The plan follows its style and draws
    everything anew.
    *Recommended: as planned.* Closer than style means copying, which
    the project rules forbid.

24. **Its old look or its new one?** 2015: heavy stone and iron,
    blackletter, parchment. Today: near-black, thin brass, clean
    capitals.
    *Recommended: today's for the interface (planned), the older,
    earthier one for the world itself.*

25. **Big bosses:** only drawn big, or standing on several tiles?
    *Recommended: only drawn big.* Several tiles touches movement, path
    finding and every "beside" rule.

26. **Bodies:** one shape per gender, or per race too?
    *Recommended: one per gender, with the dwarf and gnome drawn
    shorter by scaling.* Per race multiplies every piece of gear by
    five.
    **Answered 2026-12-01:** two bodies, tall and short; every armour is
    drawn for the short one too (no scaling). Women share the body with
    a woman's head (`docs/GEAR_ART.md` 2.3, `f1e486d0`).

27. **Start with worn gear** (R2) straight after the pipeline (R1)?
    *Recommended: yes.* It is the step that most changes how the game
    feels.
    Done 2026-12-01: worn gear came first, as `docs/GEAR_ART.md`, which
    replaced R2 (`3f78ee93`).

---

## F. Mounts and travel (`docs/MOUNTS.md`)

28. **A swimming mount**, like the reference's sea turtle?
    *Recommended: later.* Boats already cover water.

29. **Paid flights** between far places?
    *Recommended: no.* Ship tickets do this job.

---

## G. The world over time

30. **What changes while you are away?** Respawns only, or also prices,
    weather, events, creatures growing stronger?
    *Recommended: what already happens (adventurers level, events run),
    nothing more for now.*

31. **Your Mac only, or a hosted server?**
    *Recommended: your Mac only.* A server is a different project.

32. **Hunger and thirst?** The interface left room; the rules have
    none.
    *Recommended: no.* Food already gives a bonus; a need would be a
    chore.

33. **New skills:** which first, and keep Leadership and Stealing out?
    *Recommended: keep both out* (no thief class; teams need no
    Leadership skill). Order as the classes need them.

34. **Trading and duels with adventurers?** The question box that asks
    "Team up?" could offer them.
    *Recommended: duels later, trading no.* Trading needs prices an
    adventurer can reason about.

---

## H. Housekeeping

35. **`assets/` is large in git** (about 1,900 files).
    *Recommended: leave it until the art plan's pipeline (R1) packs
    sprites into sheets.*

36. **The README's key table** is roughly current.
    *Recommended: bring it up to date when the next keys are added.*

---

## Already decided, listed so nobody asks again

- The first set of 57 spells is built; the other 36 wait.
- Spells gate by level for now; the Magic gate comes with SPELLS S0.
- Boss mounts: 1% a kill, the three chosen in MOUNTS 3.4.
- No rogue; rogues in old saves become assassins.

## Bans (owner, 2026-12-03)

- The owner bans through the admin channel. A ban covers an account, an
  internet address, or both. A banned player is kicked and refused at login.
- Built by the Server line before FACTIONS 12 on the server.

## Player kills count for rank (owner, 2026-12-03)

- Killing a real player counts toward faction rank like killing an
  adventurer, with the same rule: kills of someone 10 or more levels below
  do not count. FACTIONS 12.8.

## The level-10 floor covers adventurers (owner, 2026-12-03)

- Neither players nor computer-run adventurers may attack a player under
  level 10. Creatures still can.
- The kill gap is "10 or more levels below" (SERVER.md 6.7); FACTIONS 12.3
  is read the same way.

## Size: 1,000 players online at once (owner, 2026-12-04)

- The server must hold about **1,000 real players at once**, not 50
  (replaces SERVER 6 point 2). The first load measurement (Server line,
  2026-12-04) held about 20 to 25 in one zone on one core.
- A scalability study comes first (Server line, with the Engine line):
  where the time and memory go, and what moves to C++ or to more cores or
  machines to reach 1,000. Hosting waits for its answer.

## Scaling: start S1 and S2 (owner, 2026-12-04)

- After reading the Server line's SCALE.md summary: start **S1** (cut each
  connection's snapshot history, share data; memory) and **S2** (one update
  block per zone per tick, shared by its players). Server-only; no rule
  changes. The other SCALE.md questions (10 Hz send, interest radius, zone
  caps, hosting) are asked one at a time.
- Interest radius: each player gets only what is within or a little beyond
  their view (about 28 x 17 tiles), plus their party and the minimap on
  their own channel (owner, 2026-12-04; SCALE.md question 2, step S4).

## Music direction (owner, 2026-12-04)

- The mood of The Lord of the Rings films: orchestral fantasy, strings and
  horns, choirs, Celtic and folk instruments; calm towns, epic bosses,
  haunting dungeons. Not that score itself (copyrighted): free-licensed
  tracks in that mood, each download approved by the owner (POLISH PO3).
- Music by place (owner, 2026-12-04): dungeons get more mysterious music;
  cities their own (calm) music; unsafe zones (the wilds, where fights
  happen) a different, tenser track.
- 10 Hz send (SCALE S3): not now; revisit after S4 with real numbers, only
  if movement stays as smooth (owner, 2026-12-04).

## 2026-12-04: send at 10 Hz (SCALE S3)

The owner chose to send snapshots 10 times a second now that S4 is built. The rules still tick at 20 Hz; only what is sent to players halves. The client smooths movement between updates. The Server line builds S3 (behind a flag at first, like S4); the Client line does the smoothing. Order: S3 alongside S5's planning; flip with S4's flip or right after, once the robots pass.

## 2026-12-04: character names are unique

The owner chose unique character names across the server, compared ignoring case. Creating a character whose name is taken is refused with a clear message. Existing duplicates (test data only so far) get a number added once, at load. A deleted character's name becomes free again. The Server line builds it (create check, a name index, the one-time fix); the Client line shows the refusal in character creation.

## 2026-12-04: city lights, dressing and paths (PO19)

The owner approved the night look and asked for more torches and dressing in the cities and paths on the maps. The Client line does it as PO19, with already-drawn props, before and after screenshots per town.

## 2026-12-04: Resend sends the password-reset mail

The owner chose Resend's free plan (3,000 a month, 100 a day, no footer; paid from about $20 a month for 50,000) for the reset codes of SERVER.md 13.8. The Server line writes `server/resend_mailer.gd`, a `Mailer` subclass that POSTs to Resend's HTTPS API from a worker thread, with the API key and the sender address read from the server's config (never the repository) and tests against a fake endpoint. Signing up, the key and the domain's DNS records (SPF, DKIM) are the owner's, once the domain is bought with the hosting; until then the server keeps "no mail service".

## 2026-12-04: new accounts must confirm their email first

The owner chose that a new account cannot log in until its email address is confirmed. At sign-up the server mails a code (same form, hash-only storage, expiry and try limits as the reset code of SERVER.md 13.8, through the same Mailer, Resend); the account exists but is "unconfirmed" and login answers "confirm your email first" with the code form and a "send the code again" button (rate-limited). Entering the code confirms the account and logs in. Unconfirmed accounts are deleted after 7 days, freeing their name and email. Changing the email (if ever added) needs a new confirmation. With no mail service set up (local or test servers), the server is started with a flag that skips confirmation, so offline and test play keep working; the real host must run with mail. Existing accounts count as confirmed. Server line builds the server part; Client line the screens.

## 2026-12-04: a more natural fire glow (PO22b)

The owner approved the new flames (PO22, merged) and asked for the glow to look more natural and real. The Client line does PO22b with before and after pictures for the owner's yes.

## 2026-12-04: 10,000 human players is the long-term target

The owner approved 10,000 simultaneous human players in one persistent world, plus creatures, monsters and AI characters (not counted against it), as the long-term architectural target: to be shown by progressive load tests, not claimed. Milestones: first 1,000 to 2,000 players on one machine (S5 native builder at E9, S7 threads at E10, benchmarked); then S9, the gateway and distributed zone servers, as a separate milestone.

Rules, from now on:
1. Each zone's simulation stays authoritative and deterministic; replayability and correctness are never traded for concurrency.
2. Snapshots, AI decisions and pathfinding are parallelised from read-only world views, with results applied in a fixed order.
3. Design for several machines now, build them after the one-machine milestone.
4. Zones talk only through well-defined message queues; every zone has one clear authoritative owner.
5. Cross-zone and cross-machine interactions (chat, teams, trade, friends, events, armies, travel) work the same wherever zones run. Combat across a map edge does not exist (areas join by gates on their edges); see the decision below.
6. A player moving between machines is never disconnected (the gateway keeps the connection).
7. No assumption that limits horizontal scaling (no global singletons in the tick, no cross-zone reads outside the queues).
8. No per-place population caps and no copies; time dilation only as an emergency fallback; a progressive overload ladder (ambient AI, far pathfinding, environment, far replication) before it, each level recorded as an input. A whole-server connection limit with a login queue remains.

The Server line folds this into SCALE.md (replacing section 18's caps) and plans S9's design note; the Engine line checks E7 to E10 against rules 4 and 7.

## 2026-12-04: 96x96 areas stay; no fighting across a map edge

The owner confirmed the world keeps its separate 96x96 areas joined by gates on their edges, and there is no fighting, seeing or targeting across a map edge. A zone is therefore a closed unit for combat: blows, shots, casts, threat and line of sight never leave it. What crosses zones is only travel through a gate, chat, teams, trade, friends, events and armies, all through the message queues. This replaces rule 5's "must not prevent it" above: the S9 design needs no cross-machine combat, and a zone (or a group of whole zones) is the unit a machine owns.

## 2026-12-04: adventurers live like players (AI A10), after the C++ port

The owner asked for AI adventurers that live like real players: time in towns, death as a ghost walking to a priest, real gear shopping, the bank, meeting up. Planned as docs/AI.md A10, built after the whole C++ refactor (E7 to E11), in C++ only, with new baselines and the owner's look at towns and a death before it goes in.

## 2026-12-04: build the ambient ladder (SCALE 18.12, ladder A)

The owner said yes to building ladder A of the agreed overload design: under load, the server thins what NPCs and the ground do, only in zones where no player is, a step at a time. It is built in GDScript first, off by default (level 0 changes nothing, so existing recordings and same_world stay equal), and logged as inputs with replay tests; the C++ side follows with the port. Ladder R (far replication, server-only) goes with it. Dilation (slowing a zone's time, and players' intents waiting for the zone's step) is not decided yet: it is asked when it comes up.

## 2026-12-04: town buildings placed by who works there

The redrawn temple, bank, smithy and inn (DECISIONS 56) were on no map. The owner said yes to placing them in towns where the priest, banker, smith and innkeeper stand (Client line, after the mounts in the view).
