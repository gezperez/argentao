# The view: what a frame costs

Written 2026-12-01, measured on commit `d102ae6`. Short, because the
finding is short: **the view is not the problem. The simulation is.**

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
4 ms fits in one slice). Build it only if S5 is far off.
