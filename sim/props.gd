extends RefCounted
## Props: things standing on a map's tiles (docs/MAPS.md 3.1): buildings,
## wells, stalls, fences, graves. A map lists them as [kind, x, y], where
## (x, y) is the anchor: the bottom middle tile of the prop's base (for an
## even width, the right one of the two middle tiles).
##
## Per kind:
##   "base"   [dx, dy, w, h]: the tiles it stands on, from the anchor.
##   "blocks" "all" (walking and sight), "walk" (walking only) or "none".
##   "shadow" whether the view draws its soft shadow.
##   "door"   [dx, dy] (buildings): the tile in front where its service
##            person stands, from the anchor. Always left walkable.
## Pictures and their sizes are the art's (assets/world/props/index.json).

const KINDS := {
	# Buildings (meadow timber for now; other climates are looks of the same kinds).
	"house_s": {"base": [-1, -1, 3, 2], "blocks": "all", "shadow": true, "door": [0, 1]},
	"house_m": {"base": [-2, -2, 4, 3], "blocks": "all", "shadow": true, "door": [0, 1]},
	"temple": {"base": [-3, -3, 6, 4], "blocks": "all", "shadow": true, "door": [0, 1]},
	"bank": {"base": [-2, -2, 5, 3], "blocks": "all", "shadow": true, "door": [0, 1]},
	"smithy": {"base": [-2, -2, 4, 3], "blocks": "all", "shadow": true, "door": [0, 1]},
	"inn": {"base": [-2, -2, 5, 3], "blocks": "all", "shadow": true, "door": [0, 1]},
	# A capital's buildings (docs/MAPS.md 8).
	"keep": {"base": [-5, -6, 10, 7], "blocks": "all", "shadow": true, "door": [0, 1]},
	"barracks": {"base": [-5, -4, 10, 5], "blocks": "all", "shadow": true, "door": [0, 1]},
	"great_temple": {"base": [-6, -6, 12, 7], "blocks": "all", "shadow": true, "door": [0, 1]},
	"shrine": {"base": [-3, -4, 6, 5], "blocks": "all", "shadow": true, "door": [0, 1]},
	"bank_large": {"base": [-3, -4, 7, 5], "blocks": "all", "shadow": true, "door": [0, 1]},
	"inn_large": {"base": [-3, -4, 7, 5], "blocks": "all", "shadow": true, "door": [0, 1]},
	"shop": {"base": [-3, -3, 6, 4], "blocks": "all", "shadow": true, "door": [0, 1]},
	"workshop": {"base": [-2, -3, 5, 4], "blocks": "all", "shadow": true, "door": [0, 1]},
	"harbour_office": {"base": [-3, -3, 6, 4], "blocks": "all", "shadow": true, "door": [0, 1]},
	"warehouse": {"base": [-5, -5, 10, 6], "blocks": "all", "shadow": true, "door": [0, 1]},
	"armoury": {"base": [-3, -3, 6, 4], "blocks": "all", "shadow": true, "door": [0, 1]},
	"chapel": {"base": [-2, -3, 4, 4], "blocks": "all", "shadow": true, "door": [0, 1]},
	"crypt": {"base": [-1, -1, 3, 2], "blocks": "all", "shadow": true, "door": [0, 1]},
	"lighthouse": {"base": [-1, -2, 3, 3], "blocks": "all", "shadow": true},
	# The city seen from the moor: roofs inside its walls.
	"rooftops": {"base": [-2, -2, 4, 3], "blocks": "all", "shadow": false},
	# The square.
	"landmark_tree": {"base": [0, 0, 1, 1], "blocks": "all", "shadow": true},
	"well": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"stall": {"base": [-1, 0, 2, 1], "blocks": "walk", "shadow": true},
	"lamp_post": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"notice_board": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	# Thornhold's city wall on its moor (DECISIONS 55): pieces that join by neighbour, a tower at the
	# corners and every few tiles, a gate that blocks nothing (the way goes through its arch).
	"town_wall": {"base": [0, 0, 1, 1], "blocks": "all", "shadow": false},
	"town_tower": {"base": [0, 0, 1, 1], "blocks": "all", "shadow": false},
	"town_gate": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	# Yards and gardens.
	"fence": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"barrel": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"crate": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"anvil": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"flower_bush": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"crop_bed": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	# The graveyard.
	"headstone": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	# Thornhold's yards and harbour.
	"training_dummy": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"weapon_rack": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"timber_stack": {"base": [-1, 0, 2, 1], "blocks": "walk", "shadow": true},
	"fountain": {"base": [-1, -1, 3, 2], "blocks": "walk", "shadow": true},
	"ship": {"base": [-3, -2, 7, 3], "blocks": "all", "shadow": true},
	# Dungeon dressing. A wall torch is anchored on its wall tile and drawn on
	# the wall's face.
	"torch_wall": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"torch_stand": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"brazier": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"pillar": {"base": [0, 0, 1, 1], "blocks": "all", "shadow": true},
	# The Coiled Temple's pillars, carved with serpents (a theme's "pillar").
	"serpent_pillar": {"base": [0, 0, 1, 1], "blocks": "all", "shadow": true},
	"bones": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"web": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"crystal": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"coffin": {"base": [0, -1, 1, 2], "blocks": "walk", "shadow": true},
	"urn": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"mine_cart": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"rails": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"fungi": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": true},
	# The Undercroft and the Bog Warrens (docs/MAPS.md 11).
	"grate": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"nest": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"boardwalk": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"lily_pad": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"reeds": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"drying_rack": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"hut": {"base": [-1, -1, 3, 2], "blocks": "all", "shadow": true, "door": [0, 1]},
	# The Wreckers' Cave (docs/MAPS.md 13): a wrecked hull's ribs, nets, and
	# the false lights (a lantern on a pole: it gives light).
	"wreckage": {"base": [-1, 0, 2, 1], "blocks": "walk", "shadow": true},
	"nets": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"lantern": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	# Rivers (sim/map_gen.gd): a bridge lies on a road tile where it crosses
	# water, a ford on a walkable tile across a river. Both drawn flat; their
	# pictures join their neighbours.
	"bridge": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	"ford": {"base": [0, 0, 1, 1], "blocks": "none", "shadow": false},
	# The land.
	"boulder": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"bush": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"palm": {"base": [0, 0, 1, 1], "blocks": "all", "shadow": true},
	"cactus": {"base": [0, 0, 1, 1], "blocks": "walk", "shadow": true},
	"standing_stone": {"base": [0, 0, 1, 1], "blocks": "all", "shadow": true},
}


## Which tree grows on a tree tile, by the map's biome (owner, 2026-12-02:
## "Use the Maps table"): {tile: {biome: [[kind, share], ...]}}, "*" for any
## other biome. "tree" is the young tree (the smaller picture). Trees are
## dead in the volcanic lands (the only ones with ash ground) and the
## desert's edges, half of a marsh's, and some on moors and rock. Kinds are
## the art's (assets/world/trees.json). The rules do not care: a tree blocks
## one tile.
const TREE_KINDS := {
	3: {  # Tiles.TREE
		"meadow": [["broadleaf", 70], ["tree", 30]],
		"plain": [["broadleaf", 70], ["tree", 30]],
		"isle": [["broadleaf", 70], ["tree", 30]],
		"coast": [["broadleaf", 60], ["tree", 40]],
		"forest": [["broadleaf", 60], ["pine_tall", 25], ["tree", 15]],
		"moor": [["broadleaf", 50], ["pine_tall", 30], ["dead", 20]],
		"rock": [["pine_tall", 70], ["dead", 30]],
		"marsh": [["dead", 50], ["broadleaf", 30], ["tree", 20]],
		"desert": [["dead", 100]],
		"volcanic": [["dead", 100]],
		"*": [["broadleaf", 70], ["tree", 30]],
	},
	11: {  # Tiles.PINE, the snow biomes
		"ice": [["pine_snow", 60], ["bare_snow", 40]],
		"frozen_coast": [["pine_snow", 60], ["bare_snow", 40]],
		"*": [["pine_snow", 75], ["bare_snow", 25]],
	},
}


## The tree kind standing on tree tile `tile` at `p` in a map of `biome`,
## picked the same way every time by the tile's position. "" for a tile
## that is not a tree.
static func tree_kind(tile: int, biome: String, p: Vector2i) -> String:
	if not TREE_KINDS.has(tile):
		return ""
	var table: Dictionary = TREE_KINDS[tile]
	var choices: Array = table.get(biome, table["*"])
	var total := 0
	for c in choices:
		total += int(c[1])
	var roll: int = (absi(p.x * 73856093 ^ p.y * 19349663) >> 3) % total
	for c in choices:
		roll -= int(c[1])
		if roll < 0:
			return c[0]
	return choices[-1][0]


static func known(kind: String) -> bool:
	return KINDS.has(kind)


## The tiles a prop of `kind` anchored at `at` stands on.
static func footprint(kind: String, at: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var b: Array = KINDS[kind]["base"]
	for dy in range(int(b[3])):
		for dx in range(int(b[2])):
			out.append(at + Vector2i(int(b[0]) + dx, int(b[1]) + dy))
	return out


static func blocks_walk(kind: String) -> bool:
	return KINDS[kind]["blocks"] != "none"


static func blocks_sight(kind: String) -> bool:
	return KINDS[kind]["blocks"] == "all"


## The door tile of a building anchored at `at`, or (-1, -1) for other props.
static func door(kind: String, at: Vector2i) -> Vector2i:
	if not KINDS[kind].has("door"):
		return Vector2i(-1, -1)
	var d: Array = KINDS[kind]["door"]
	return at + Vector2i(int(d[0]), int(d[1]))
