extends RefCounted
## The static part of a zone as the screen needs it (docs/SERVER.md 8.4):
## names, kind, size, exits, tiles and props, with the read-only questions
## the screen asks of a map. Plain data. The in-process link hands out the
## map's live `cells` and `props`; the network link will send changes.

const Tiles = preload("res://sim/tiles.gd")

var name := ""
var title := ""
var kind := "area"
var biome := ""
var landmass := ""
var dungeon := ""
var town := ""
var side := ""
var floor := 0
var levels := Vector2i.ZERO
var grid := Vector2i(-1, -1)
var harbour := false
var width := 0
var height := 0
var exits := {}
var safe_rect := Rect2i()
var spawn := Vector2i.ZERO
var cells := PackedInt32Array()
var props := {}
## Tiles that stop sight because of a prop on them.
var prop_solid := {}


## The static part of a `GameMap`. `into` is a ZoneInfo to fill again (the
## live containers of a map in play are handed on each time).
static func from_map(m, into = null):
	var zi = into
	if zi == null:
		zi = new()
		zi.name = m.name
		zi.title = m.title
		zi.kind = m.kind
		zi.biome = m.biome
		zi.landmass = m.landmass
		zi.dungeon = m.dungeon
		zi.town = m.town
		zi.side = m.side
		zi.floor = m.floor
		zi.levels = m.levels
		zi.grid = m.grid
		zi.harbour = m.harbour
		zi.width = m.width
		zi.height = m.height
		zi.exits = m.exits
		zi.safe_rect = m.safe_rect
		zi.spawn = m.spawn
		zi.prop_solid = m._prop_solid
	zi.cells = m.cells
	zi.props = m.props
	return zi


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func get_tile(p: Vector2i) -> int:
	if not in_bounds(p):
		return Tiles.WALL
	return cells[p.y * width + p.x]


func is_safe(p: Vector2i) -> bool:
	return safe_rect.has_point(p)


func props_in(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for at in props:
		if rect.has_point(at):
			out.append(at)
	return out


func blocks_sight(p: Vector2i) -> bool:
	return Tiles.blocks_sight(get_tile(p)) or prop_solid.get(p, false)


func has_los(a: Vector2i, b: Vector2i) -> bool:
	var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(1, steps):
		var t: float = float(i) / float(steps)
		var q := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
		if blocks_sight(q):
			return false
	return true
