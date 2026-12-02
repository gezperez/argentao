# World tiles (B1)

Written by `python3 tools/world_art.py tiles` into `assets/world/`. Not used by the game yet:
switching the view to them is step B3 (`docs/PARALLEL.md` 3.B).

Every tile is 32 by 32 and repeats without a seam. Where a kind has variations, the view picks one by
its position hash, `((x * 73856093) ^ (y * 19349663))` as today; water and lava pick the frame by the
clock and the variation by the hash. Trees are props of 48 by 64.

| Set | Files | How the game uses them |
|---|---|---|
| grass | `grass_0.png`, `grass_1.png`, `grass_2.png`, `grass_3.png` | Tiles.GRASS; a variation by the position hash |
| dirt | `dirt_0.png`, `dirt_1.png`, `dirt_2.png`, `dirt_3.png` | Tiles.DIRT |
| road | `road_0.png`, `road_1.png`, `road_2.png`, `road_3.png` | Tiles.ROAD: packed earth, paler and smoother than dirt |
| sand | `sand_0.png`, `sand_1.png`, `sand_2.png`, `sand_3.png` | Tiles.SAND |
| snow | `snow_0.png`, `snow_1.png`, `snow_2.png`, `snow_3.png` | Tiles.SNOW |
| ash | `ash_0.png`, `ash_1.png`, `ash_2.png`, `ash_3.png` | Tiles.ASH |
| floor | `floor_0.png`, `floor_1.png`, `floor_2.png`, `floor_3.png` | Tiles.FLOOR: the cobbles of the sample |
| wall | `wall_0.png`, `wall_1.png` | Tiles.WALL |
| water | `water_0_0.png`, `water_0_1.png`, `water_1_0.png`, `water_1_1.png` | Tiles.WATER: <frame>_<variation>; the frame by the clock, the variation by the position hash |
| lava | `lava_0_0.png`, `lava_0_1.png`, `lava_1_0.png`, `lava_1_1.png` | Tiles.LAVA: <frame>_<variation>; the frame by the clock, the variation by the position hash |
| stairs | `stairs.png`, `stairs_up.png` | Tiles.STAIRS (down) and Tiles.STAIRS_UP |
| ore | `ore.png`, `bronze_ore.png`, `silver_ore.png`, `gold_ore.png` | Tiles.ORE (iron, in the fields), BRONZE_ORE, SILVER_ORE, GOLD_ORE (mines): rock and ground in one |
| herb | `herb_0.png`, `herb_1.png` | Tiles.HERB: the patch and its grass in one |
| trees | `tree_0.png`, `tree_1.png`, `pine_0.png`, `pine_1.png` | Tiles.TREE (on grass) and Tiles.PINE (on snow): props of 48 by 64; draw the ground, then the prop, its bottom centre on the tile's bottom centre |

50 files in all.
