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


## Arrows and spells cannot pass these. Water blocks walking but not sight.
static func blocks_sight(tile: int) -> bool:
	return tile == TREE or tile == WALL or tile == ORE


static func blocks(tile: int) -> bool:
	return tile == WATER or tile == TREE or tile == WALL or tile == ORE
