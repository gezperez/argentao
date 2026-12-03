extends RefCounted
## The inputs of the creatures' and townsfolk's profiles (docs/AI.md A5,
## A6): (w, e, t) -> float, where t is the target World._choose_target gave
## this tick (creatures), or null.
## Never preload sim/world.gd here.

const Data = preload("res://sim/data.gd")
const Towns = preload("res://sim/towns.gd")


## A town here, with spots to go to (townsfolk, A6).
static func in_town(w, e, t) -> float:
	return 0.0 if Towns.town_spots(w).is_empty() else 1.0


static func has_target(w, e, t) -> float:
	return 1.0 if t != null else 0.0


## It has abilities, and a gaze or a strike from the sky is being gathered.
static func holding_ability(w, e, t) -> float:
	return 1.0 if not e.abilities.is_empty() and (not e.rain.is_empty() or not e.gaze.is_empty()) else 0.0


static func has_abilities(w, e, t) -> float:
	return 0.0 if e.abilities.is_empty() else 1.0


## The target next to it, not at a diagonal.
static func beside(w, e, t) -> float:
	var d: Vector2i = t.pos - e.pos
	return 1.0 if absi(d.x) + absi(d.y) == 1 else 0.0


## An archer or caster, ready, with the target in range.
static func can_cast(w, e, t) -> float:
	var ranged_id: String = Data.NPCS[e.template].get("casts", "")
	return 1.0 if ranged_id != "" and w.tick >= e.cast_at and w.distance(e.pos, t.pos) <= int(Data.CREATURE_SPELLS[ranged_id]["range"]) else 0.0


## A soldier kept to a post, ready to move, more than 2 tiles from it.
static func off_post(w, e, t) -> float:
	return 1.0 if e.guard_post and w.tick >= e.move_at and w.distance(e.pos, e.home) > 2 else 0.0
