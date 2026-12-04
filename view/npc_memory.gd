extends RefCounted
## Where the player last saw each named, friendly NPC, per zone, for the full
## map screen. With near-only updates (docs/SCALE.md 13) the server sends only
## the bodies inside a box round the player, so a body missing from the
## snapshot is out of view, not dead: the map keeps the last place it was seen.
## A body that should be inside the box and is not there is gone (dead or
## moved away) and is forgotten.

## The half-size of the box inside which a body is always sent (tiles).
const BOX_HALF := Vector2i(20, 15)

## zone name -> {body id -> {"pos": Vector2i, "name": String}}
var seen := {}


## Takes this frame's bodies of `zone`, the player's tile `me`.
func update(zone: String, bodies: Dictionary, me: Vector2i) -> void:
	if not seen.has(zone):
		seen[zone] = {}
	var mem: Dictionary = seen[zone]
	for id in bodies:
		var e = bodies[id]
		if e.kind == "npc" and not e.hostile and e.alive:
			mem[id] = {"pos": e.pos, "name": e.display_name}
		else:
			mem.erase(id)
	for id in mem.keys():
		if bodies.has(id):
			continue
		var p: Vector2i = mem[id]["pos"]
		if absi(p.x - me.x) <= BOX_HALF.x and absi(p.y - me.y) <= BOX_HALF.y:
			mem.erase(id)


## The remembered NPCs of a zone: id -> {"pos", "name"}.
func of(zone: String) -> Dictionary:
	return seen.get(zone, {})
