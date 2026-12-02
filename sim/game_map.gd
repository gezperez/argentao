extends RefCounted
## A rectangular tile grid plus the metadata the simulation needs.

const Tiles = preload("res://sim/tiles.gd")
const Props = preload("res://sim/props.gd")

## Unique id used by exits and saves.
var name := "overworld"
## The name shown to the player.
var title := "the wilds"
## "area" (outdoors, on the world grid) or "floor" (a dungeon floor).
var kind := "area"
## Creature levels found here, [min, max]; (0, 0) when not set.
var levels := Vector2i.ZERO
var biome := ""
## The town's name, or "" when the map has none.
var town := ""
## The landmass this map belongs to ("isle", "mainland"); dungeon floors
## take their entrance's.
var landmass := ""
## A town with a harbour master, from which ships sail between landmasses.
var harbour := false
## The side the town belongs to: "concord", "host", "free", or "" (no town).
var side := ""
## Position on the world grid (areas only).
var grid := Vector2i(-1, -1)
## The dungeon this floor belongs to and its number from 1 (floors only).
var dungeon := ""
var floor := 0
var width := 0
var height := 0
var cells := PackedInt32Array()
## Hostile creatures cannot enter this area and nobody can fight inside it.
var safe_rect := Rect2i(0, 0, 0, 0)
var spawn := Vector2i.ZERO
## Array of {"template": String, "pos": Vector2i}.
var spawns: Array = []
## Vector2i -> {"to": map name, "at": Vector2i, "kind": String}. Stepping on
## the tile travels. Kinds: "gate" (to a neighbouring area), "entrance" (down
## into a dungeon), "down" and "up" (between floors, or up out of floor 1).
var exits := {}
## Props standing on the map (sim/props.gd): anchor Vector2i -> kind.
var props := {}
## Every tile under a prop that blocks walking -> true if it also blocks
## sight; and every tile under any prop -> its anchor. Kept by add_prop and
## remove_prop.
var _prop_solid := {}
var _prop_tiles := {}


func _init(w: int, h: int) -> void:
	width = w
	height = h
	cells.resize(w * h)
	cells.fill(Tiles.GRASS)


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func get_tile(p: Vector2i) -> int:
	if not in_bounds(p):
		return Tiles.WALL
	return cells[p.y * width + p.x]


func set_tile(p: Vector2i, tile: int) -> void:
	if in_bounds(p):
		cells[p.y * width + p.x] = tile


func is_blocked(p: Vector2i) -> bool:
	return not in_bounds(p) or Tiles.blocks(get_tile(p)) or _prop_solid.has(p)


## True when a tile or a prop on it stops arrows, spells and sight.
func blocks_sight(p: Vector2i) -> bool:
	return Tiles.blocks_sight(get_tile(p)) or _prop_solid.get(p, false)


## Puts a prop of `kind` with its anchor on `at`. False (and nothing placed)
## for an unknown kind, a base off the map, or a base overlapping another
## prop's.
func add_prop(kind: String, at: Vector2i) -> bool:
	if not Props.known(kind) or props.has(at):
		return false
	var feet: Array[Vector2i] = Props.footprint(kind, at)
	for t in feet:
		if not in_bounds(t) or prop_on(t) != Vector2i(-1, -1):
			return false
	props[at] = kind
	for t in feet:
		_prop_tiles[t] = at
		if Props.blocks_walk(kind):
			_prop_solid[t] = Props.blocks_sight(kind)
	return true


func remove_prop(at: Vector2i) -> void:
	if not props.has(at):
		return
	var kind: String = props[at]
	props.erase(at)
	for t in Props.footprint(kind, at):
		_prop_solid.erase(t)
		_prop_tiles.erase(t)


## The anchors of the props whose anchor lies in `rect` (for the view, which
## widens the rectangle by the tallest picture). A scan: a zone holds a few
## hundred props at most.
func props_in(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for at in props:
		if rect.has_point(at):
			out.append(at)
	return out


## The anchor of the prop standing on tile `p`, or (-1, -1).
func prop_on(p: Vector2i) -> Vector2i:
	return _prop_tiles.get(p, Vector2i(-1, -1))


## Beginner ground: the Isle of First Light, or a city's training grounds
## (and their dungeons): no fights between characters, free deaths.
func beginner() -> bool:
	return landmass == "isle" or landmass.begins_with("grounds_")


func is_safe(p: Vector2i) -> bool:
	return safe_rect.has_point(p)
