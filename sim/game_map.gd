extends RefCounted
## A rectangular tile grid plus the metadata the simulation needs.

const Tiles = preload("res://sim/tiles.gd")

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
	return not in_bounds(p) or Tiles.blocks(get_tile(p))


## Beginner ground: the Isle of First Light, or a city's training grounds
## (and their dungeons): no fights between characters, free deaths.
func beginner() -> bool:
	return landmass == "isle" or landmass.begins_with("grounds_")


func is_safe(p: Vector2i) -> bool:
	return safe_rect.has_point(p)
