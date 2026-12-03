extends RefCounted
## What one player may see (docs/SERVER.md 8.4). Plain data only: ints,
## floats, bools, strings, Vector2i, Arrays and Dictionaries of these. No
## Entity, no GameMap. The C++ engine writes the same shape.

const Body = preload("res://sim/link/body.gd")

var tick := 0
var zone: ZoneInfo = null
## Dictionary id -> Body, everything in the player's zone the player may see.
var bodies := {}
## Vector2i -> Array of item ids (gold as "gold:N").
var ground := {}
var me: Body = null
## The standing facts the panels read.
var question := {}
var facing := {"vendor": false, "crafter": "", "banker": false}
var events: Array = []
var full := true


## The body standing on a tile, or null (what `world.entity_at` was).
func body_at(at: Vector2i):
	for id in bodies:
		var b = bodies[id]
		if b.alive and b.pos == at and not b.ghost:
			return b
	return null


## The static part of the zone in view: what the screen needs to draw and
## to measure. Tiles and props are read through the methods.
class ZoneInfo extends RefCounted:
	var name := ""
	var title := ""
	var kind := "area"
	var biome := ""
	var landmass := ""
	var dungeon := ""
	var floor := 0
	var width := 0
	var height := 0
	var exits := {}
	var safe_rect := Rect2i()
	var cells := PackedInt32Array()
	var props := {}

	func in_bounds(p: Vector2i) -> bool:
		return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height

	func get_tile(p: Vector2i) -> int:
		if not in_bounds(p):
			return 0
		return cells[p.y * width + p.x]
