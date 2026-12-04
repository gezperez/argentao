# The view: what a frame costs

Written 2026-12-01, measured on commit `d102ae6`. Short, because the
finding is short: **the view is not the problem. The simulation is.**

## Where it stands (2026-12-03)

**Done:**
- V0, the frame timers kept for good, with `tools/frame_probe.gd`
  (a6a860d1, its uid file 18500ede).
- The slow tick that caused the hitches (section 2, point 2) is gone:
  `docs/SPEED.md` S1 to S7c are in main (S5, far zones at a quarter of
  the rate: 7ab3b7a0). So V4 is not needed.
- Line A's view work this round, all in main: the spell pictures for
  SPELLS S4 and S5 (2950ac48), signposts on paths and docks (e4341edc),
  Thornhold's districts on the screen and the gate's sound (f6332c28),
  loot piles drawn with line B's pile (24401782).

**Next steps:**
1. Measure again with V0 (`FRAME_PROF=1`, `tools/frame_probe.gd`). The
   numbers above are from before the new art: layered gear, glows, big
   trees, animated props and their light all came after. Anyone can do
   this; it needs no answer.
2. Mounts in the view (line A). Waits for the owner's yes on the mount
   art (branch `gear-art-samples`, e2a74b98).
3. V1 to V3 only if step 1 shows the view's script over 3 ms a frame.
   V4 is dropped.

**Open questions:**
1. Re-measure now, at the start of the next round, or only when a
   hitch is seen?
2. A mount under a rider is one more large picture per body. If the
   new measure is close to 3 ms, build V1 (tiles drawn once) before
   mounts, or after?

## 1. What was measured

The real game in a window, a new character moved to Valemoor's fields at
9 pm with other players online: 71 bodies in the zone, 15 of them
adventurers, 21 on screen. Twelve seconds after fifteen to settle. Timers
were added to a copy of `view/main.gd` for the run and taken out again.

### 1.1 With no frame limit

146 frames a second. A frame takes 6.9 ms (median), 9.2 ms at the 95th
percentile, 15.6 ms at worst.

| Part of a frame | Time |
|---|---|
| The simulation's share (`step_some`) | 2.40 ms |
| `_draw`: 345 tiles and 21 bodies | 1.20 ms |
| `_paint_chrome`: bars, gold, the minimap | 0.39 ms (the minimap is 0.26 of it) |
| `_paint_overlay`: names, floating numbers | 0.24 ms |
| `_paint_badges` | 0.08 ms |
| `_update_hud` | 0.07 ms |
| `_refresh_panel` | 0.02 ms |
| `_drain_events` | 0.01 ms |
| The engine itself (turning 7,900 shapes into 484 draw calls, the interface) | about 2.5 ms |
| The graphics card | under 0.01 ms |

### 1.2 At 60 frames a second, as played

| | |
|---|---|
| The simulation's share of a frame | 5.4 ms |
| All of the view's script | about 1.9 ms |
| Frames longer than 17.5 ms (a visible hitch) | 9 of 721 (1.2%) |
| The most simulation done in one frame | 15 ms |

### 1.3 Measured again, 2026-12-04 (Client line, PO16)

After the new art, layered gear, big trees, animated props, night (PO12),
the fire in code and the glow (PO22, PO22b), sound. `tools/frame_probe.gd`
with `FRAME_PROF=1`, no frame limit, five seconds to settle and ten measured,
a new warrior; `PROBE_ZONE`, `PROBE_HOUR`. Milliseconds a frame; "view" is
everything but the simulation.

| Where | Frames a second | Median frame | 95th | Ground | Lights (two passes) | `_draw` | Chrome | Overlay | HUD and panel | **View** |
|---|---|---|---|---|---|---|---|---|---|---|
| Valemoor, noon, 22 bodies | 126 | 7.14 | 11.8 | 1.04 | 0.39 | 2.38 | 0.40 | 0.33 | 0.08 | **4.6** |
| Valemoor, 11 pm, 22 bodies | 128 | 7.23 | 11.6 | 1.05 | 0.40 | 2.39 | 0.41 | 0.34 | 0.08 | **4.7** |
| Thornhold, 11 pm, 10 bodies | 144 | 6.89 | 10.1 | 1.05 | 0.21 | 1.78 | 0.33 | 0.20 | 0.07 | **3.6** |
| Undercroft floor 1, 2 bodies | 145 | 6.90 | 7.3 | 0.98 | 0.10 | 0.98 | 0.23 | 0.10 | 0.04 | **2.4** |
| Thornhold fields, noon, 12 bodies | 129 | 7.07 | 10.6 | 1.00 | 0.37 | 2.72 | 0.27 | 0.26 | 0.04 | **4.7** |

The simulation's share is 2.4 to 2.6 ms where the zone is busy (Valemoor,
the fields), 0.8 to 1.2 ms elsewhere. Twenty braziers in view at night cost
0.37 ms more than none (median 6.84 against 6.63 ms).

What it says: the view's script is now 4.6 to 4.7 ms in the busy zones,
over the 3 ms that the rule of step 3 sets for building V1 (the ground now
draws on its own layer, 1.0 ms, and `_draw` doubled to 2.4 ms with the
bodies and props). The frame is still 7 ms (126 frames a second) and 60 a
second needs 16.7 ms, so nothing is slow today; the rule says V1 (tiles drawn
once) is the first thing to build when mounts add a large picture per body,
or when a slow machine is found. `_draw` is the part to look at first:
props (`_draw_prop_row`, a fire per torch) and bodies.

## 2. What it means

1. **The view's own script is under 2 ms a frame.** Redrawing every tile
   every frame sounds wasteful and costs 1.2 ms. It is not worth
   restructuring today.
2. **The simulation takes three times as long as the view** in each
   frame, and it is what causes the hitches. A tick costs about 20 ms and
   the view hands it out 6 ms a frame (`FRAME_SLICE_US`). At 60 frames a
   second there are three frames to a tick, so 18 ms of room for 20 ms of
   work: when the next tick comes due, the rest of the old one is run all
   at once in one frame. That frame is the hitch.
3. **So `docs/SPEED.md` is also the fix for smoothness.** At 15 ms a tick
   (after the FIXES steps) the work fits in three slices. Step S1 there
   (your zone first) then makes your own zone's part land in the first
   slice of every tick.
4. **The art plan is safe.** Layered gear (ART R2) would draw about six
   layers a body: with 21 bodies on screen that is about a hundred more
   textures a frame, against 345 tiles already drawn. No concern.
5. **The graphics card is idle.** Nothing here is limited by it.

## 3. Steps, in case the view ever needs them

None of these is urgent. They are listed so the measurements are not
done twice. Do V0 if anything here is built; the rest only if a later
measurement shows the view over 3 ms a frame.

### V0. Keep the timers

*Built (a6a860d1).*

Add the frame timers for good, behind a flag that costs nothing when
off: a `var frame_prof := {}` and a helper on the main scene, filled only
when `OS.get_environment("FRAME_PROF") == "1"`, around `step_some`,
`_draw`, `_paint_chrome`, `_paint_overlay`, `_update_hud` and
`_refresh_panel`. A tool `tools/frame_probe.gd` (no `--headless`: it must
draw) starts the game on a throwaway save, moves the character to a zone
named by `PROBE_ZONE`, waits fifteen seconds, measures twelve, and prints
the two tables above. `PROBE_FPS=60` caps the frame rate. It skips the
creation screen by filling `main._draft` and calling `main._begin()`.

### V1. Tiles drawn once, not every frame

*Saves about 1 ms of script and perhaps 1 ms of the engine's share.*

The ground does not change from one frame to the next; only the camera
moves. Godot keeps a node's drawing until the node asks to redraw.

- Move the tiles and ground piles out of the main node's `_draw` into a
  child node of their own (`Node2D`, in world coordinates, below the
  bodies).
- It draws the tiles of the screen plus a margin of four on every side,
  and asks to redraw only when: the camera's tile has moved more than
  the margin since it last drew; the zone changed; a tile changed (ore
  mined, herb picked, a tree felled: the simulation already emits events
  for these, or compare a per-zone change counter); or a pile appeared
  or went.
- Bodies, effects and floating text stay on the main node and redraw
  every frame as now.

Test: the robot's screenshots before and after are the same picture
(compare three of them pixel for pixel).

### V2. The minimap on change

*Saves about 0.25 ms.*

`_paint_minimap` draws the map texture, the exits and their labels and
every dot every frame. Draw it into its own `Overlay` control and ask it
to redraw when the player's tile changes, when the zone changes, and
otherwise four times a second (for other bodies' dots).

### V3. Bars and gold on change

*Saves about 0.1 ms.*

`_paint_chrome` (without the minimap) redraws the bars and gold every
frame. Keep a signature of what it shows (health, mana, stamina, gold,
level, effects) as `_panel_sig` already does for the side panel, and
redraw when it differs.

### V4. A fairer slice

*Changes no total, removes hitches while the tick is still heavy.*

Today a frame gives the simulation 6 ms, and a tick that is not finished
when the next is due is completed in one go. Instead, when a tick is
still running: give it `max(6 ms, what is left of 14 ms after last
frame's drawing)`, so a frame with room to spare uses it. And when the
next tick is due while the old one runs, finish the old one but start
the new one on the *next* frame, not in the same one. Measure with V0:
frames over 17.5 ms should fall from 1.2% to near none.

This becomes pointless once `docs/SPEED.md` S5 is in (a tick of about
4 ms fits in one slice). Build it only if S5 is far off. *S5 is in
(7ab3b7a0): not to be built.*
