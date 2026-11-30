extends RefCounted
## A rectangular tile grid plus the metadata the simulation needs.

const Tiles = preload("res://sim/tiles.gd")

## Unique id used by exits and saves, and the name shown to the player.
var name := "overworld"
var title := "the wilds"
var width := 0
var height := 0
var cells := PackedInt32Array()
## Hostile creatures cannot enter this area and nobody can fight inside it.
var safe_rect := Rect2i(0, 0, 0, 0)
var spawn := Vector2i.ZERO
## Array of {"template": String, "pos": Vector2i}.
var spawns: Array = []
## Vector2i -> {"to": map name, "at": Vector2i}. Stepping on the tile travels.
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


func is_safe(p: Vector2i) -> bool:
	return safe_rect.has_point(p)
