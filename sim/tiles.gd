extends RefCounted
## Tile ids for the world grid.

const GRASS := 0
const DIRT := 1
const WATER := 2
const TREE := 3
const WALL := 4
const FLOOR := 5
## Walkable. Usually carries an exit to another map.
const STAIRS := 6
## An ore-bearing rock. Blocks movement; can be mined.
const ORE := 7
## A packed-earth road between gates and towns. Walkable.
const ROAD := 8
## Stairs leading up, out of a dungeon floor. Walkable; carries an exit.
const STAIRS_UP := 9
## Snow-covered ground in the north. Walkable.
const SNOW := 10
## A snow-laden pine: blocks like a tree and can be felled for wood.
const PINE := 11
## Desert sand and volcanic ash. Walkable.
const SAND := 12
const ASH := 13
## Molten rock. Blocks walking, not sight.
const LAVA := 14
## Dungeon mines (PLAN 7.3b): each metal its own rock, harder in turn.
const BRONZE_ORE := 15
const SILVER_ORE := 16
const GOLD_ORE := 17
## A herb patch in the fields (PLAN 7.3): walkable, gathered with a sickle.
const HERB := 18
## Town ground (DECISIONS 54): flagstones for squares, setts for streets, boards
## for quays and piers. All walkable; sounds as the floor, hard edges.
const PAVING := 19
const STREET := 20
const PLANKS := 21


## Arrows and spells cannot pass these. Water blocks walking but not sight.
static func blocks_sight(tile: int) -> bool:
	return tile == TREE or tile == PINE or tile == WALL or tile == ORE or (tile >= BRONZE_ORE and tile <= GOLD_ORE)


static func blocks(tile: int) -> bool:
	return tile == WATER or tile == LAVA or tile == TREE or tile == PINE or tile == WALL or tile == ORE or (tile >= BRONZE_ORE and tile <= GOLD_ORE)
