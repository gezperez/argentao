# World tiles (B1, second version)

Written by `python3 tools/world_art.py tiles` into `assets/world/`. Redrawn on 2026-12-01 in
the reference's direction (`GROUND-STUDY.md` 1b, owner's choice: B with shadows).

**Every tile is 64 by 64 pixels for its 32-unit square.** The view draws a tile picture into the
square whatever its size; at the game's 2x zoom that is one picture pixel per screen pixel.
Names and counts are unchanged, so the view's table (`WORLD_TILES`) needs no change.

Ground is smooth and fine (narrow seven-tone ramps, soft grain, no checker), calm, and repeats
without a seam. Things you use on a tile (ore, herb, stairs) keep the figures' density (drawn
at 32, shown 2x). **Ore and herb tiles are clear round the rock or plant**, with a soft
see-through shadow under it: the view draws the ground below, the nearest walkable
neighbour's (owner, 2026-12-02), as it does for trees. Stairs carry their own stone frame.

Water and lava: `<kind>_<frame>_<v>`, the frame by the clock, the variation by the position
hash. Others: `<kind>_<v>` by the position hash, `((x * 73856093) ^ (y * 19349663))`.

Trees (`tree_0`, `tree_1`, `pine_0`, `pine_1`) stay props of 48 by 64 at the figures' density.

| Set | Files |
|---|---|
| grass | `grass_0.png`, `grass_1.png`, `grass_2.png`, `grass_3.png` |
| dirt | `dirt_0.png`, `dirt_1.png`, `dirt_2.png`, `dirt_3.png` |
| road | `road_0.png`, `road_1.png`, `road_2.png`, `road_3.png` |
| sand | `sand_0.png`, `sand_1.png`, `sand_2.png`, `sand_3.png` |
| snow | `snow_0.png`, `snow_1.png`, `snow_2.png`, `snow_3.png` |
| ash | `ash_0.png`, `ash_1.png`, `ash_2.png`, `ash_3.png` |
| floor | `floor_0.png`, `floor_1.png`, `floor_2.png`, `floor_3.png` |
| wall | `wall_0.png`, `wall_1.png` |
| water | `water_0_0.png`, `water_0_1.png`, `water_1_0.png`, `water_1_1.png` |
| lava | `lava_0_0.png`, `lava_0_1.png`, `lava_1_0.png`, `lava_1_1.png` |
| herb | `herb_0.png`, `herb_1.png` |
| stairs | `stairs.png` |
| stairs_up | `stairs_up.png` |
| ore | `ore.png` |
| bronze_ore | `bronze_ore.png` |
| silver_ore | `silver_ore.png` |
| gold_ore | `gold_ore.png` |

46 tiles of 64 by 64, plus the four tree props.
