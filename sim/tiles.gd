extends RefCounted
## Tile ids for the world grid.

const GRASS := 0
const DIRT := 1
const WATER := 2
const TREE := 3
const WALL := 4
const FLOOR := 5


static func blocks(tile: int) -> bool:
	return tile == WATER or tile == TREE or tile == WALL
