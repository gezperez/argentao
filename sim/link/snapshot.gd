extends RefCounted
## What one player may see (docs/SERVER.md 8.4). Plain data only: ints,
## floats, bools, strings, Vector2i, Arrays and Dictionaries of these. No
## Entity, no GameMap. The C++ engine writes the same shape.

const Body = preload("res://sim/link/body.gd")
const ZoneInfo = preload("res://sim/link/zone_info.gd")

var tick := 0
var zone: ZoneInfo = null
## Dictionary id -> Body, everything in the player's zone the player may
## see. `bodies[me.id]` is `me` itself, so `e == me` works inside one
## snapshot.
var bodies := {}
## Vector2i -> {"items": {id: count}, "gold": int, "expires": tick}.
var ground := {}
## Set by `LocalLink.wire_snapshot`: `ground` and `marked_ground` are the zone's frozen copies for this
## tick (made once, shared by every viewer, never changed), so `Wire.snapshot_to_state` need not copy them.
var frozen := false
## Set by `LocalLink.wire_snapshot`: the zone's kept bodies (id -> {"b", "f", "nm"}); "nm" is the tick of the last change to a body
## beyond its motion, which the send budget reads to hold a body back without comparing it.
var changes := {}
var me: Body = null
## Set only by `LocalLink.wire_snapshot` (the server): id -> the sparse
## dictionary of every other body, already as `Wire` sends it. `bodies` then
## holds only `me`. The dictionaries are shared between the players of a zone.
var other_sparse := {}
## The open question ({"text", "options"...}) or empty.
var question := {}
## What the player faces: vendor, banker, the crafter's trade ("" none) and
## whether that crafter is free to trade (no quest to hand in).
var facing := {"vendor": false, "banker": false, "crafter": "", "crafter_free": false}
var events: Array = []
## Spell ids the player knows, shop stock the faced vendor sells.
var spells: Array = []
var shop: Array = []
## Active quests' progress, qid -> count.
var quest_progress := {}
## The quest the card follows: {"id", "progress", "goal"} or empty.
var tracked := {}
## Where the card's arrow points on this map: (-1, -1) for nowhere.
var guide_tile := Vector2i(-1, -1)
## {"from": id, "name": String} while someone asks the player to team up.
var invite := {}
## The player's team: {"rows": [...], "hold": bool}.
var team := {"rows": [], "hold": false}
## The standing event (relic, caravan, border) as the panels read it, or {}.
var world_event := {}
## Rain marks: Array of {"centre", "radius", "left"}.
var marked_ground: Array = []
## Maps stood on (name -> true) and seen tiles (name -> flags), and the
## start zone's name.
var visited := {}
var explored := {}
var start_zone := ""
var full := true


## The body standing on a tile, or null (what `world.entity_at` was).
func body_at(at: Vector2i):
	for id in bodies:
		var b = bodies[id]
		if b.alive and b.pos == at and not b.ghost:
			return b
	return null


## Whether the player has seen this tile of the zone in view.
func is_explored(at: Vector2i) -> bool:
	if not zone.in_bounds(at):
		return false
	var seen: PackedByteArray = explored.get(zone.name, PackedByteArray())
	return seen.size() > 0 and seen[at.y * zone.width + at.x] == 1
