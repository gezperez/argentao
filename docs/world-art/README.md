# World and creature art (docs/PARALLEL.md 3.B)

`python3 tools/world_art.py sample` draws `sample.png` and `water.gif` here.

**B0 approved by the owner on 2026-12-01** (round 1 of the sample).

What the approved sample settles:

- Tiles are 32 by 32 and repeat without a seam; four variations each, picked
  by the game's own position hash.
- Soft ground (grass, dirt, sand, water) is a lit height field with no
  outline; cobbles, walls, props and creatures are forms drawn with
  `tools/gear_sample.py`'s `render`, so they get its outline.
- Creature frames are 56 wide like a character's, bottom-anchored the same way
  (feet end 7 rows above the frame's bottom). Low beasts 56 by 56; bipeds use
  the character's 56 by 80.
- Trees are props of 48 by 64 standing on their tile (the view needs a change
  to draw them over the ground: step B3).
- World materials are named `w_*` and added to the library's table at run
  time; `tools/gear_sample.py` is not changed.

Known weak spots to improve during B1 and B2: the wolf facing down is boxy,
the spider in profile is busy, the pines are plain, sand ripples repeat the
same pattern, and there are no edges between kinds of ground yet.

## B1: tiles (approved by the owner on 2026-12-01)

`python3 tools/world_art.py tiles` writes every tile the game draws into
`assets/world/` (50 pictures; a running Godot added their `.import` files),
a sheet `tiles.png` and the listing `TILES.md`. The sample above is
unchanged by it. Not used by the game until B3.

Line B is done for now (docs/PARALLEL.md 3.B). Next: B3 (switching the view
to these files) is to be planned with the owner, since it changes
`view/main.gd` and `view/art.gd`, which line A owns; B2 (creatures) waits for
the owner's word.

## B2: creatures (drawn 2026-12-01, waiting for the owner)

`python3 tools/world_art.py creatures-sample` drew the 30-creature sample
(`creatures-sample.png`, `creatures-walk.gif`), which the owner approved for
the spread. `python3 tools/world_art.py creatures` draws all 127 creatures of
Data.NPCS (12 frames each) into `assets/world/creatures/<id>/`, the overview
`creatures.png` and the listing `CREATURES.md` (about 10 minutes). Colours
come from each creature's `color` in `sim/data.gd`; people wear the gear
line's recipes (called, never changed).
