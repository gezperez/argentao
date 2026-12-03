# Splitting the two big files

Status: plan, 2026-12-01. Nothing here is built.

`sim/world.gd` is 4,707 lines with 198 functions. `view/main.gd` is 3,498
lines with 138. Both keep growing, every session edits them, and two
sessions editing one file is the main cause of collisions (see
`docs/PARALLEL.md`). This plan moves the parts that are rarely run and
rarely changed into their own files, **without changing one rule or one
pixel**.

Read `docs/PLAN.md` sections 3.3 and 4 first.

## Where it stands (2026-12-03)

**Done (branch `server-round`, 2026-12-03):** W1 to W7, one commit each
(`d79c3c68`, `a98096a0`, `4c5ef712`, `8eb4c12d`, `41b1a407`, `f65e607a`,
`dc39a997`). Each passed the full suite, `same_world.sh` (33,204
body-checkpoints identical) and the bench (no part slower). `sim/world.gd`
went from 5,512 to 4,282 lines; it did not reach the plan's 2,900 because of
four things the steps found:

- A **static** function cannot call the world's statics from another file
  (it has no `w`). Four armies statics that read `side_group` or `enemies`
  (`rank_for_points`, `points_for`, `war_points_for`, `_change_side`) and
  `_play_time` (reads `TICKS_PER_SECOND`) stayed in the world.
- The `GATHER` table stayed: tests and `sim/events.gd` read it.
- Every moved function that a caller outside the new file uses keeps a
  one-line forward in the world (about 80 of them): the view, tests and
  tools call `World.x` and `w.x`. W6's callers in `sim/ai/`, `sim/events.gd`,
  `sim/outline.gd` and the world itself call `Towns` directly.
- The sections "sides and the law", "who fights whom", "tick" and
  "persistence" are the world's own and stay.

**M1 to M5 (the view) are done too**, one commit each (`84c05a44`,
`519eda5c`, `66648824`, `cf0bd50f`, and M5 after them): `view/map_screen.gd`,
`actors.gd`, `ground.gd`, `creation.gd`, `interface.gd`. `view/main.gd` went
from 5,074 to 3,850 lines. What the view steps found:

- The proof of rule 5, a byte-for-byte equal preview picture, **cannot hold**:
  `tools/gear_preview.gd` writes a different picture each run, even on the
  same code (the ground under the figure differs, and the colour of fully
  transparent pixels). The proof used instead is `tools/robot_all.sh` and a
  look at the robot's screenshots.
- The receiver is called `main`, not `m`: `_paint_area_tab` has a parameter
  named `m`. Constants other functions read (`GEAR_ORDER`, `GEAR_FRAME`,
  `GEAR_SHORT`) stayed in `view/main.gd`; the new files read them as
  `main.GEAR_*`. Functions used as Callables (`_pick`, `_fit_rows`,
  `_centre_creation`) kept their forwards.
- `var x := main.something` does not compile (untyped); those became
  `var x: Type =` or `var x =`.
- A **robot flake that is not from the split**: window 3 of
  `tools/robot_all.sh` (cleric, gladiator) fails "walked up to the teammate"
  and its neighbours about half the time, on `main` before the split too
  (checked at `ce280f7c`: 2 of 4 runs). The cleric and the gladiator pass
  alone. Not investigated.

Not done: D1, D2. The mover used for W2 to W7 is
`tools/split_move.py` (usage in its header): it rewrites the bodies by the
rules of 1.1, writes the new file and leaves the forwards. It stops when a
static function reads a world member. Review each result and run the three
proofs; two things it does not see are a local variable named `w` (W6's
`spot_queue` had two) and a default value with a comma.

Since the plan, both files grew: `sim/world.gd` is 5,501 lines with 229
functions (was 4,707 and 198), `view/main.gd` 5,074 with 206 (was 3,498
and 138). The function lists in sections 1.3 and 2.3 still hold, but
grep each again before moving it: new functions may belong with a group.
Two "Needs" of section 4 are met now: the speed plan is past S6 (W6), and
`tools/same_world.sh` no longer uses `git stash` (rule 4).

**Owner's answers, 2026-12-03:** start it first in the next round
(`docs/SERVER.md`), two sessions side by side (world W1 to W7, view M1 to
M5), M3 moves the ground code as it is, and `tools/make_art.py` may go at
D2.

**Next steps, in order:**
1. (Done: the owner said now, first in the round.)
2. (Done: W1 to W7, one commit each.)
3. (Done: M1 to M5.)
4. D1 (any time): PLAN problems 2 and 3 still say sprites are simple and
   armour is not shown; check them against `docs/GEAR_ART.md` and point
   at it. D2 waits on the gear art list being empty and the owner's yes.

**Open questions for the owner:**
1. Build the split at the start of the next round, with the other lines
   paused on `sim/world.gd` and `view/main.gd` for each step? Or later?
2. World steps and view steps: one session doing both in turn, or two
   sessions side by side (they do not depend on each other)?
3. M3: build `docs/VIEW.md` V1 (tiles drawn once) first, or move the
   ground code as it is?
4. D2: may `tools/make_art.py` go once nothing loads its outputs?

---

## 0. Rules for every step

1. **Nothing changes but where the code lives.** No renamed function, no
   new rule, no tidied logic, no fixed bug. If you see a bug, write it in
   `docs/PLAN.md` section 6 and leave the code as it is.
2. **One step, one commit.** A step moves one group of functions. Commit
   it with the message given in the step, naming files one by one (never
   `git add -A`).
3. **When to start.** Both files are owned by other lines of work. Start a
   step only when `git status --short sim/ view/` shows no uncommitted
   change to the file you will cut, and tell the owner you are starting.
   Work in a worktree of your own:

   ```bash
   git worktree add ../argentao-split -b split
   ```

   Before each step, bring the worktree up to date (`git merge main`).
   After each step, stop and ask the owner to merge it. A split that sits
   unmerged for a day will conflict with everything.
4. **Proof for a `sim/` step**, all three, in the worktree:
   - `tools/test_all.sh` passes.
   - `tools/same_world.sh` says every body matches. (It no longer uses
     `git stash`, since `e4abd0d8`; the worktree is still wanted, so the
     cut file is not edited by others mid-step.)
   - `tools/bench_compare.sh` shows no part slower by more than 0.1 ms.
5. **Proof for a `view/` step:**
   - `tools/robot_all.sh` passes (one full run).
   - The preview picture is the same file as before, byte for byte:

     ```bash
     GEAR_ITEMS=plate_armor,iron_helm,kite_shield,steel_sword GEAR_NAME=split godot --path . --script res://tools/gear_preview.gd
     ```

     Run it before the step, copy `docs/gear/client_split.png` aside, run
     it after, and compare with `cmp`. Do not commit that picture.
6. **Do not move** anything listed under "Stays" in sections 1 and 2.
   Those are the hot paths the speed plan is rewriting.

---

## 1. `sim/world.gd`

### 1.1 The pattern

`sim/events.gd` and `sim/sessions.gd` already show it. A moved function
becomes a `static func` that takes the world as its first argument `w`:

```gdscript
# before, in sim/world.gd
func deposit_gold(e, amount: int) -> bool:
	if not facing_banker(e):
		return false
	e.gold -= amount
	events.append({"type": "bank"})
	return true
```

```gdscript
# after, in sim/bank.gd
static func deposit_gold(w, e, amount: int) -> bool:
	if not facing_banker(w, e):
		return false
	e.gold -= amount
	w.events.append({"type": "bank"})
	return true
```

```gdscript
# and what stays in sim/world.gd, so no caller changes
func deposit_gold(e, amount: int) -> bool:
	return Bank.deposit_gold(self, e, amount)
```

The rewriting rules, applied to every moved body:

| In the old body | In the new body |
|---|---|
| a world variable (`events`, `tick`, `rng`, `entities`, `map`, `player`, ...) | `w.` before it |
| a call to a function that also moved to this file | the same call with `w` as first argument |
| a call to a function that stayed in the world | `w.` before it |
| `self` | `w` |
| a constant used only by the moved group | move the constant to the new file |
| a constant other code also uses | leave it in the world; write `w.NAME` |
| `Data`, `Combat`, `Tiles`, `Entity` | add the same `preload` line at the top of the new file |

Three things that go wrong:

- **Never `preload("res://sim/world.gd")` in a new file.** The world
  preloads the new file; the two would load each other.
- **`w` is untyped**, so `var x := w.tick` does not compile. Write
  `var x: int = w.tick` (PLAN 3.3, the typing rule).
- **A missed `w.`** shows only when that line runs. After moving, search
  the new file for every world variable name in the list at the top of
  `sim/world.gd` (the `var` lines) and check each use has `w.` before it.

Which functions keep a forward in the world: every one that a file other
than the new one calls. For each moved function, run this and look:

```bash
grep -rn "\.deposit_gold(" view tools tests sim
```

No hit outside `sim/world.gd`: no forward is needed, and the calls inside
the world become `Bank.deposit_gold(self, ...)`. A function whose name
starts with `_` and has no outside caller never gets a forward.

Each new file starts with `extends RefCounted`, a `##` comment saying what
it holds and which plan section it implements, then its `preload` lines.
Add `const Bank = preload("res://sim/bank.gd")` (and so on) beside the
other preloads at the top of the world.

### 1.2 Stays in the world

Do not move these sections or functions:

- `# --- zones`, `# --- setup`, `# --- queries`, `# --- status effects`,
  `# --- actions`, `# --- tick`, `# --- who fights whom`,
  `# --- persistence`, `# --- sessions`.
- From "sides and the law": `side_group`, `_group_of`, `enemies`,
  `hostile_to`, `enemy_town`, `peaceful`, `serves`, `_damage`, `_kill`,
  `_remember_kill`, `_adventurer_dies`, `_can_harm`. The senses and the
  reasoner call these for every body.
- `drop_on_ground`, `loot_owned_by_other`, `try_pickup`, `equip`,
  `unequip`, `activate_item`.

### 1.3 Steps

Do them in this order; the first is the smallest and proves the pattern.

**W1. The bank → `sim/bank.gd`.**
Functions: `facing_banker`, `deposit`, `withdraw`, `deposit_gold`,
`withdraw_gold`. Forwards for all five (the view and `test_items` call
them). Commit: `SPLIT W1: the bank in its own file`.

**W2. Armies → `sim/armies.gd`.**
Functions: `npc_name_for`, `rank_title`, `army_title`, `points_for_rank`,
`rank_for_points`, `can_promote`, `_recruiter`, `gear_due`, `_holds`,
`hand_gear`, `join_army`, `promote`, `leave_army`, `_drop_army`,
`pardon_wait`, `_change_side`, `renounce`, `pay_pardon`, `pardon`,
`_turn_renegade`, and from the law section `points_for`,
`_faction_points`, `war_points_for`, `_war_points`.
`_kill` stays in the world and calls the points functions as
`Armies._faction_points(self, ...)`. Forwards for `army_title`,
`points_for_rank`, `pardon_wait`, `war_points_for`, and any other the
grep finds. Commit: `SPLIT W2: armies and faction points in their own file`.

**W3. Quests and talk → `sim/quests.gd`.**
Functions: `has_quest_for`, `quest_progress`, `talk`, `heal_price`,
`_heal_for_gold`, `shop_list`, `question`, `answer`, `_play_time`,
`_offer_renounce`, `_offer_pardon`, `nearest_priest`, `tracked_quest`,
`locate`, `quest_goal`, `way_toward`, `_finish_quest`, `_count_kill`,
`marks_for`, `_record_kill`.
`way_toward` is called by the AI action `sim/ai/actions/follow_out.gd`:
change that call to `Quests.way_toward(w, ...)` there and add the preload,
so the AI does not pay for a forward. Commit:
`SPLIT W3: quests, talk and the bestiary in their own file`.

**W4. Travel → `sim/travel.gd`.**
Functions: `harbours_abroad`, `sail`, `_harbour`, `harbour_question`,
`sail_options`, `answer_harbour`, `try_ride`, `dismount`, `ticket_price`,
`_boat_of`. Commit: `SPLIT W4: harbours, horses and tickets in their own file`.

**W5. Crafts → `sim/crafts.gd`.**
Functions: `try_gather`, `facing_crafter`, `craft`, `crafter_trade`,
`_pick_herb`, `try_throw`, `try_meditate`, `_meditate_second`, `try_hide`,
`_act_breaks_stillness`, `_still_broken`. The `GATHER` table moves with
them if nothing else reads it (grep `GATHER\b` first; `GATHER_DELAY` and
`GATHER_STAMINA` follow the same test). Commit:
`SPLIT W5: gathering, crafting, meditation and hiding in their own file`.

**W6. Living towns → `sim/towns.gd`.**
Functions: `is_townsfolk`, `town_spots`, `flow`, `steps_to`, `yields`,
`_walk_goal`, `_swap`, `walk_to`, `spot_queue`, `book`, `unbook`,
`walk_queue`, `adventurer_shop`, `adventurer_bank`.
These are called from `sim/ai/` many times a tick. In this step the AI
files call the new file directly (`Towns.walk_to(w, e, ...)`), each with
its own preload; forwards stay only for the view, the tests and the
tools. This is the one step where the bench matters: if any part is
slower by more than 0.1 ms, undo the step and report. Commit:
`SPLIT W6: living towns in their own file`.

**W7. Small groups.**
- `set_team_hold`, `_mark_hold`, `leave_team`, `team_rows`,
  `_adventurer_beside`, `accept_invite` → the end of `sim/ai/group.gd`
  (it already holds the teams), same pattern.
- `_seen`, `reveal`, `is_explored`, `explored_share`, `set_hot`,
  `clear_hot`, `first_free_hot` stay: they are short.
- Put a correct `# --- ` heading over what is left. Today `equip` sits
  under "bank" and the quest tracker under "armies".

Commit: `SPLIT W7: the player's team beside the teams; headings put right`.

**Done when:** the world is about 2,900 lines, the three proofs pass after
every step, and `docs/PLAN.md` section 3.2 (the layout) lists the new
files with one line each.

---

## 2. `view/main.gd`

### 2.1 What makes it harder

The robot (`tools/playtest.gd`) reads the main scene's variables by name:
`main._log`, `main._creation`, `main._trade`, `main._layer`, `main._hud`
and about forty more. So:

- **Every `var` stays in `view/main.gd`.** Only function bodies move.
- **A function a tool calls keeps a forward** (`_draw_gear_check`, for
  one). Check with `grep -n "main\.<name>" tools/*.gd`.
- **Functions connected to a signal or passed as a `Callable` stay**, or
  keep a forward, because the connection names the main scene.
- Godot's own functions stay: `_ready`, `_process`, `_draw`,
  `_unhandled_input`, `_notification`.

### 2.2 The pattern

A moved function takes the main scene as `m`, and the canvas it draws on
when it draws:

```gdscript
# view/actors.gd
extends RefCounted
## Characters and creatures as drawn in the world: the body, worn gear,
## glows and auras. Moved out of view/main.gd; no rules here.

static func draw_horse(m, c: CanvasItem, origin: Vector2, e) -> void:
	c.draw_texture(m._art.texture("horse"), origin)
```

```gdscript
# view/main.gd
const Actors = preload("res://view/actors.gd")

func _draw_horse(origin: Vector2, e) -> void:
	Actors.draw_horse(self, self, origin, e)
```

The rewriting rules are those of section 1.1 with `m.` in place of `w.`.
A drawing call (`draw_texture`, `draw_rect`, `draw_string`, ...) with
nothing before it becomes `c.draw_...`; one already written `c.draw_...`
or `layer.draw_...` keeps its own canvas.

### 2.3 Steps

**M1. The map screen → `view/map_screen.gd`.**
`_paint_map`, `_paint_world_tab`, `_paint_area_tab`, `_paint_dungeon_tab`,
`_paint_minimap`. Commit: `SPLIT M1: the map screen in its own file`.

**M2. Actors → `view/actors.gd`.**
`_draw_actor`, `_draw_swing`, `_draw_gear_check`, `_draw_gear`,
`_gear_textures`, `_paint_glows`, `_draw_aura`, `_draw_meditation`,
`_paint_badges`, `_draw_horse`, `_draw_boat`, `_paint_status_badges`.
The constants `GEAR_ORDER`, `GEAR_FRAME` and `GEAR_SHORT` move with them;
`tools/gear_art.py` mirrors `GEAR_ORDER`, so change the comment there that
says where the table lives. Commit: `SPLIT M2: actors and worn gear in their own file`.

**M3. Tiles and ground → `view/ground.gd`.**
`_paint_ground`, `_draw_tile`, `_draw_herb`, `_draw_flecks`, `_draw_loot`,
`_draw_canopy`. If `docs/VIEW.md` V1 (tiles drawn once) is being built at
the same time, do V1 first and move the result.
Commit: `SPLIT M3: tiles and ground in their own file`.

**M4. Character creation → `view/creation.gd`.**
`_show_creation` and the functions only it calls. The robot reads
`main._creation` and `main._draft`: those variables stay in the main scene
and the moved code writes `m._creation`, `m._draft`.
Commit: `SPLIT M4: character creation in its own file`.

**M5. Building the interface → `view/interface.gd`.**
`_build_theme`, `_build_interface`. This is 220 lines that assign dozens
of main-scene variables; move it last, and only if M1 to M4 went cleanly.
Commit: `SPLIT M5: the interface is built in its own file`.

**Done when:** the main scene is about 2,200 lines and both proofs of
rule 5 pass after every step.

---

## 3. Two small clean-ups

**D1. `docs/PLAN.md` brought up to date.** Not a code change. Known
problems 2 and 3 (simple sprites, armour not shown) point at
`docs/GEAR_ART.md`; problem 5 points at `docs/BALANCE.md`; the roadmap's
"Next" paragraph names the lines of work in `docs/PARALLEL.md`; section
3.2 lists every file under `sim/`, `view/` and `tools/` that exists today.

**D2. The old sprite tool.** `tools/make_art.py` (1,573 lines) draws the
sprites that the gear art and the world art replace. Do **not** delete it
in this plan. When every worn item has a look (`python3 tools/gear_art.py
items` shows nothing to do) and world art step B3 is committed, list which
of its outputs the game still loads (`grep -rn "assets/" view/art.gd`) and
ask the owner before removing anything.

---

## 4. Order and size

| Step | Lines moved | Risk | Needs |
|---|---|---|---|
| W1 bank | 60 | low | world.gd free |
| W2 armies | 430 | low | W1 |
| W3 quests | 520 | low | W2 |
| W4 travel | 200 | low | W3 |
| W5 crafts | 250 | low | W4 |
| W6 towns | 310 | medium: called by the AI | W5, and the speed plan past S6 |
| W7 small groups | 100 | low | W6 |
| M1 map screen | 300 | low | main.gd free |
| M2 actors | 330 | medium: the gear art depends on it | M1, gear batches done |
| M3 ground | 120 | low | M2, VIEW V1 decided |
| M4 creation | 300 | medium: the robot drives it | M3 |
| M5 interface | 220 | medium | M4 |
| D1 plan update | - | none | any time |

The world steps and the view steps do not depend on each other.

## 5. Starting prompt

```text
Read docs/SPLIT.md sections 0 and 1, then build step W1 only, in the worktree that section 0 describes. Nothing may change but where the code lives. Run the three proofs, commit the step on the split branch with the message the plan gives, and stop: tell me the proofs' results and wait for me to merge. Do not push.
```
