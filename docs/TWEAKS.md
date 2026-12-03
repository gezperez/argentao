# Small rule changes: shields, spawns, glows, starting gear

Asked by the owner on 2026-12-03, settled with them question by question
the same day. Written against `73b0d329` on `server-round`.

**When:** now, in GDScript, before the Engine line ports combat (ENGINE E4)
and creatures (E5): the port then copies these rules and nothing is written
twice (owner, 2026-12-03). This is an exception to ENGINE decision 5 ("rule
changes wait for E9") for these small changes only.

**Every step:** one commit; `tools/test_all.sh` at 0 failures; the robot
when the screen can change; these steps change the dice, so each records
a new `same_world` reference in its own commit and says so. After the
combat steps (R2, R3), rebuild the outline table (`tools/build_outline.sh`,
SPEED "Where it stands" step 1) while the outline is still on.

**Shared files:** if ENGINE E1 has landed, the game tables live in
`content/*.json` and `sim/data.gd` only loads them: the data edits below go
into the JSON.

## R1. No glow on creatures (view only)

Today the only creatures drawn with a glow are the 16 bosses
(`view/main.gd` `_draw_boss_glow`, called from `view/actors.gd`
`_paint_glows`). The owner saw a glowing wolf (Greymane, a boss) and took
the glow to mean "this one drops something".

- **Rule (owner):** no creature glows, bosses included, so whether a
  creature will drop something cannot be seen. Drops stay rolled at death
  as today.
- **Kept:** the boss health bar; the glow of worn gear on characters
  (adventurers and the player show the glow of what they wear).
- **Change:** stop calling `_draw_boss_glow`, and delete it; update
  `docs/ART.md` (the lines that promise a glow behind every boss).
- **Proof:** robot; a screenshot near a boss.

## R2. Shields: race joins the block chance

Today a shield already does two things (`sim/combat.gd`):
1. its defense (`min_def`..`max_def`) is taken off every blow to the body;
2. `block_chance`: a blow that would land is stopped on the shield, with
   chance `BLOCK_BASE + Shields skill × BLOCK_PER_SKILL + (level − 1) ×
   BLOCK_PER_LEVEL`, times the class's `shield` aptitude, capped at
   `BLOCK_CAP` (40%).

- **New (owner):** times a race factor. Dwarf **1.10**, Orc **1.05**,
  Human **1.00**, Elf **0.95**, Halfling **0.90**. A new field `"block"`
  on each of `Data.RACES` (default 1.0). The cap stays 40%, applied after.
- Creatures still never block (only characters).
- The creation screen's race text mentions it ("Dwarf: ... blocks well
  with a shield").
- **Tests:** a dwarf blocks more than an orc, an orc more than a human, a
  human more than an elf, an elf more than a halfling, all else equal; the
  cap holds.

## R3. Shields block arrows and thrown weapons too

Today only melee blows can be blocked (`try_attack`, `world.gd` around line
953); arrows and thrown weapons always land if they hit.

- **New (owner):** `try_shoot` and `try_throw` roll the same
  `block_chance` as melee, after the hit roll and before damage. A block
  trains the Shields skill exactly as a melee block does and shows the
  same "block" event. **Spells still pass** a shield.
- **Check after:** hunters and throwers against shield users
  (`tools/compare_classes.gd`); report the change in their win rates to
  the owner; no numbers changed without them.
- **Tests:** an arrow and a thrown dagger can be blocked; a spell cannot.

**Measured at the step** (`tools/compare_missiles.gd`: a hunter, bow or
thrown weapon, at the cap of Archery and Throwing, against a human warrior of
the same level in the stage's gear, Shields and Tactics at the cap; damage per
second before the change, after it, and how long the target lasts). Hunters
and throwers meet shields only in fights with characters: creatures never
block, so `tools/balance.gd` and `tools/compare_classes.gd` (all against
creatures) do not move.

| Level | Missile | Damage/s before | after | Target blocks | Target lasts (s) |
|---|---|---|---|---|---|
| 6 | long bow | 12.2 | 11.2 (-8%) | 8.4% | 18.0 to 19.7 |
| 6 | throwing knife | 3.8 | 3.5 (-8%) | 8.4% | 57.8 to 63.1 |
| 12 | hunting bow | 12.9 | 11.4 (-12%) | 12.0% | 24.5 to 27.8 |
| 12 | throwing axe | 7.7 | 6.8 (-12%) | 12.0% | 40.9 to 46.5 |
| 20 | thornwood bow | 14.3 | 11.9 (-17%) | 16.8% | 31.0 to 37.2 |
| 20 | throwing axe | 10.5 | 8.8 (-17%) | 16.8% | 42.2 to 50.7 |
| 25 | composite bow | 11.7 | 9.4 (-20%) | 19.8% | 44.7 to 55.7 |
| 25 | throwing axe | 12.3 | 9.9 (-20%) | 19.8% | 42.6 to 53.1 |

A shield user's blocks now cost a missile user between 8% (level 6) and 20%
(level 25) of its damage, the same share a melee user has always lost. A dwarf
with a shield blocks 10% more again (R2). No value was changed; the owner
decides whether the hunter's or the thrower's numbers move.

## R4. Creatures appear at random spots

Today each creature has a fixed spot in its map file (2,339 spots over 97
maps) and comes back on it (`e.home`) 20 seconds after it dies.

- **New (owner):** the same number and kinds of creatures per map, but
  each one, when the map is filled and every time it comes back, appears
  on a **random free walkable tile of its own map**, drawn with the world's
  dice (`sim/dice.gd`). Never:
  - on a safe tile (`map.is_safe`: towns and other safe areas);
  - within a few tiles of a player or of the map's exits (the number at
    the step; start with 6);
  - on water or a blocked tile, or where nothing can walk to (the
    tile must be reachable from the map's main walkable area, so nothing
    appears inside closed rooms of props).
- **Not random (owner):** **bosses keep their lair** (their fixed spot);
  townsfolk, guards, soldiers, caravans and adventurers are not creatures
  and keep their own rules.
- The new spot becomes the creature's `home`, so its wandering and leash
  are around where it appeared.
- **Far zones in outline or asleep (S7, S7c):** a creature that comes back
  there gets its random spot when the zone wakes, with the dice it would
  have used; check `sim/outline.gd`'s respawn path at the step.
- **Tests:** over many respawns on one map, creatures land on many
  different tiles, never on a safe tile, never near a player or exit;
  bosses always on their lair; counts per map unchanged.
- **Found at the step (`aeefd64d`, not merged):** spread over the whole
  map, creatures are met far less often: in `test_far_progress`, 20
  level-4 adventurers earned 3,533 XP against 35,066 before (about a
  tenth).
- **Owner, 2026-12-03: keep spawns anywhere on the map and add creatures.**
  Raise each non-boss map's creature count (same kinds, in the same
  shares) by one factor. **Owner, same day: not too many more; lower XP is
  fine.** The factor is at most **1.5** (rounded up per kind, so a kind with
  one creature may get two); encounters need not come back to today's rate.
  `test_far_progress` takes the XP measured at the chosen factor as its new
  reference (recorded in the test with the date and this section), and its
  tolerance goes back to 10%. Report the factor used and the tick
  cost (ms per tick in the 600-adventurer world, before and after) to the
  owner. Bosses stay one, on their lair. The "counts per map unchanged"
  test becomes "counts per map are the file's count times the factor".

## R5. Everyone starts dressed

Today adventurers buy shop gear for their level (`Adventurers.outfit`), but
a class whose slot has nothing at its level wears nothing there: mages have
no body piece until level 12 (the cheapest robe is the level-12 Wool robe),
and in a 600-adventurer world 9 low-level mages walked about without one. A
new character starts with only a weapon for every class except the
warrior.

- **New (owner):** every class starts with a kit: its weapon, a body
  piece, a Leather cap, and a Wooden shield if the class may use a shield
  and its starting weapon leaves a hand free (the bow does not). Set in
  each class's `"equipment"` in `Data.CLASSES`:

  | Class | Weapon (today's) | Body | Head | Shield |
  |---|---|---|---|---|
  | Warrior | Rusty sword | Leather armour | Leather cap | Wooden shield |
  | Paladin | Rusty sword | Leather armour | Leather cap | Wooden shield |
  | Cleric | Oak staff | Cloth robe (new) | Leather cap | Wooden shield |
  | Mage | Oak staff | Cloth robe (new) | Leather cap | - |
  | Assassin | Dagger | Leather armour | Leather cap | - |
  | Hunter | Short bow | Leather armour | Leather cap | - |
  | Gladiator | Leather wraps | Leather armour | Leather cap | - |
  | Wanderer | Rusty sword | Leather armour | Leather cap | Wooden shield |

  (The wanderer is to be removed, CLASSES C0d; until then it has a kit.
  New classes get a kit in their own step.)
- **A new item, the Cloth robe:** level 1, robe family, plain line, sold
  on the Isle of First Light; a little less than the Wool robe in every
  number (proposal: defense 0 to 1, spell bonus 5, magic resist 3, price
  40). Its art is drawn with the `gear-art` skill (one item per run) and
  checked in the real game.
- **Adventurers:** `_choose_gear` falls back to the class's kit piece for
  a slot when no shop item fits its level, so no adventurer is without a
  body piece. The kit after a death (`e.kit`) follows from this.
- **Tests:** every class's new character wears a weapon, body and head
  piece; no adventurer in a 600-adventurer world is without a body piece.

## R6. Everyone blocks everyone (added 2026-12-03)

The owner saw characters passing through one another. Today a body can stand
on another's tile in three ways (PEOPLE 5, AI T1):
- the player walking into a townsperson, a teammate or a friendly adventurer
  that is not fighting or fleeing swaps tiles with it (`world.gd` `try_move`,
  `Towns.yields`, `Towns._swap`);
- walkers in towns and adventurers swap with friendly walkers in their way
  (`Towns.walk_to`);
- a caravan's escort makes way for its wagon.

- **Rule (owner):** nobody swaps, anywhere, towns and teammates included.
  Characters, adventurers, townsfolk, guards, soldiers and caravans block one
  another exactly as creatures do. That is how you get close to someone and
  corner them to attack.
- **Kept:** a walker blocked for a moment steps around (the existing
  `blocked_ticks` detour in `walk_to`); queues at shops and counters wait in
  line instead of swapping; ghosts still pass through everything.
- **Remove:** `Towns._swap`, `World._swap` and the swap branches in
  `try_move` and `walk_to`. `yields` goes if nothing else uses it. Update
  PEOPLE section 5 and AI T1.
- **Watch at the step:** jams. Run the 600-adventurer world and the town robot
  windows; count walkers stuck more than 10 seconds at doors, shop counters,
  bridges and town gates, before and after. If some spots jam for good, fix
  them with a better detour (a wider way round, or waiting for the other to
  move first), never by bringing swapping back. Report the counts to the
  owner.
- **Tests:** the player cannot walk onto a townsperson, a teammate or a
  friendly adventurer; two adventurers walking at each other in a corridor
  both get past within some seconds by detour or one backing off; a crowded
  shop queue still gets served; no two bodies ever share a tile.

## Order and who

**Owner, 2026-12-03: after SV2 (landed, `17901a60`), R1 to R5 are built
by the Engine line itself, so the round keeps two sessions (Engine and
Server); E4 follows them.** (Before: wait for SV2, then one Rules session for
R1 to R5) (from a `server-round` that has ENGINE E1, so the data edits go
into `content/*.json`).

R1 (view, small) → R2 and R3 (combat, one commit each) → R5 (data and the
new robe's art) → R4 (spawns, the largest). Then R6 (blocking), added later the
same day, by the Engine line after the R4 rework. All before ENGINE E4 starts
porting combat; the Engine line is told when each lands so its recordings
(G3) are made after them.

The Server line is on SV2, which rewrites parts of `sim/world.gd`; R3 and R4
touch `world.gd` too (`try_shoot`, `try_throw`, respawn and `populate`).
Whoever builds this agrees the functions with the Server line first
(`docs/PARALLEL.md` rule 1), or builds after SV2 lands.
