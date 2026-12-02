# B3: the new world art in the game (approved plan)

Approved by the owner on 2026-12-01. One plan for line A and line B, merged
from line B's draft and line A's. The B0, B1 and B2 art it uses is in
`assets/world/` (commits `124b60ac`, `8ebcb20`).

## Who does what

- **Line A** does everything in `view/main.gd`, as the owner decided.
  `view/art.gd` needs no change, because `Art.texture(name)` loads
  `res://assets/<name>.png` and so already reaches `world/grass_0` and
  `world/creatures/wolf/d_1`.
- **Line B** owns `tools/world_art.py` and `assets/world/`. It has run the Godot
  import of all the new pictures and committed the `.import` files. It writes
  the creature data file below, and redraws anything the view turns out to
  need: another size, a new name, the region-skin frames later.

## The owner's answers

- **Order:** B3.1, then B3.3, then B3.2. Each is committed on its own and shown
  before the next starts.
- **Trees** are drawn in the back-to-front pass with the actors.
- **The click box** grows to each creature's drawn picture.
- **A key switches back to the old art** while the new one is judged. It is
  removed in B3.5.
- **The boss glow and health bar** come later (B3.4).
- **Region skins** (the Ember Wolf's, say) stay a multiply of the new frame, as
  today.

## The creature data file

`assets/world/creatures/index.json` is written by `python3 tools/world_art.py
creatures`, every time the creatures are drawn. `python3 tools/world_art.py
creatures-index` rewrites it alone, from the frames on disk. The view reads it
once.

Each key is a `Data.NPCS` id, all 127 of them:

```json
"wolf": {"frame": [56, 56], "feet": 49, "top": 20, "top_any": 15,
         "bbox": [19, 20, 39, 49], "boss": false}
```

| Key | Meaning |
|---|---|
| `frame` | width and height of every one of its 12 frames, in pixels |
| `feet` | the row just below the feet, always `height - 7`; it lands 4 px above the tile's bottom |
| `top` | the first drawn row of the standing frame facing down (`d_0`) |
| `bbox` | `d_0`'s drawn box `[x0, y0, x1, y1]`; x1 and y1 are one past the last pixel |
| `top_any` | the highest drawn row over all 12 frames (wings flapping, a raised step), for a label that never touches the figure |
| `bbox_any` | the drawn box over all 12 frames, `[x0, y0, x1, y1]` like `bbox`; for the click box, since side views of long creatures are much wider than `d_0` |
| `boss` | true for the bosses of `Data.NPCS` |

## The steps

Each step ends with `TESTS=quick`, one short robot run, the frame probe before
and after, and screenshots of the real game.

**B3.1 Tiles.**

- `_tile_texture` prefers `world/<kind>_<v>`: four variations for most kinds,
  two for wall and herb.
- Water and lava use `world/<kind>_<frame>_<v>`, with the same position hash
  and clock as today.
- Ore and herb tiles already hold their rock or plant, so the flecks and the
  drawn herb are not painted over them.
- The old pictures stay as the fallback. The full list of names is in
  `docs/world-art/TILES.md`.

**B3.3 Creatures and townsfolk.**

- Anyone not drawn from gear frames gets `world/creatures/<template>/<d>_<n>`,
  with the same walk cycle.
- Each frame is drawn 1:1 at its own size. It is centred on its tile, with the
  frame's bottom 3 px below the tile's bottom:
  `top = origin.y + TILE + 3 - height`. This is the gear frames' rule.
- Tint, the hidden fade, the ghost and the seated drop keep working.
- Names, titles and speech bubbles sit over the creature's real top, taken from
  `index.json`.
- The click box grows to the drawn picture.
- Wisps and spirits hover a little above the feet line on purpose.
- The old sprite stays as the fallback.

**B3.2 Trees as props.**

- The 48 by 64 trees are drawn in the same back-to-front pass as the actors,
  row by row. Grass goes under a tree and snow under a pine.
- The picture's bottom centre sits on the tile's bottom centre.
- Someone north of a tree is behind it; someone south of it is in front.
- This also stops the leaves covering a gear figure's head.
- `_draw_canopy` stays only for the old art.

**B3.4 Bosses (later).**

- A soft glow behind each boss in its colour, and a framed health bar at the top
  of the view while it fights you.
- **Note:** the light glow picture (`assets/gear/aura/light.png`) is 72 by 96,
  sized for a character. Bosses are 80 to 128 px wide or more, so the glow must
  be scaled up, or line B draws a larger light picture.

**B3.5 Clean-up (line B, after some days of play).**

- Remove the old `tile_*`, `canopy*` and creature `actor_*` pictures and their
  parts of `tools/make_art.py`, keeping what classes and items still use.
- Remove the switch key.

## Checks

- **Rule tests:** untouched; art changes no rule.
- **The robot:** reads pixels only from the side panel. No check is expected to
  change; if one does, it is reported to the Speed line, which owns
  `tools/playtest.gd`.
- **Frame time:** no worse by more than 0.3 ms, measured with
  `tools/frame_probe.gd` (`FRAME_PROF=1`) in Valemoor and in a busy forest.
  Measure only when no other Godot is running.
