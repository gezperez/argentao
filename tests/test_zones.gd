extends "res://tests/base.gd"
## Zones that stand alone (docs/SERVER.md SV3, ENGINE 7.1 and 7.4 T2): each
## zone its own dice, its own events, and a queue of what happens to the
## world, applied when every zone has run.

const TESTS: Array[String] = [
	"test_zone_dice_are_the_zones_own",
	"test_zone_order_does_not_matter",
]


## A world of three zones with creatures, and no players.
func _three():
	var w = linked_world()
	w.remove_player(w.player.id)
	var third = GameMap.new(14, 14)
	third.name = "third"
	third.title = "a third zone"
	third.spawn = Vector2i(3, 3)
	third.spawns.append({"template": "wolf", "pos": Vector2i(8, 8)})
	third.spawns.append({"template": "wolf", "pos": Vector2i(4, 9)})
	w.add_zone(third)
	# An adventurer in each: they hunt, which rolls dice every few ticks.
	for name in w.zones:
		w._use_zone(name)
		adventurer_at(w, Vector2i(6, 6), "warrior", 4)
		adventurer_at(w, Vector2i(9, 3), "mage", 4)
	w._use_zone("overworld")
	# Every zone runs every tick and its creatures are awake and roam.
	w.outline_on = false
	w.far_zones = false
	w.sleeping = false
	w.dormant_zones = false
	return w


func _zone_digest(w, zone_name: String) -> String:
	var z: Dictionary = w.zones[zone_name]
	var rows: Array = []
	for id in z["entities"]:
		var e = z["entities"][id]
		rows.append([id, e.template, e.pos, e.hp, e.move_at, e.attack_at, e.alive])
	return var_to_str([rows, z["rng"].state])


func test_zone_dice_are_the_zones_own() -> void:
	var w = _three()
	var seen := {}
	for name in w.zones:
		w._use_zone(name)
		check(w.rng == w.zones[name]["rng"], "%s rolls its own dice while it is in use" % name)
		seen[w.zones[name]["rng"].state] = true
	check(seen.size() == 3, "three zones, three dice")
	w._use_zone("cave")
	var before: int = w.zones["overworld"]["rng"].state
	var a: int = w.rng.randi()
	check(w.zones["overworld"]["rng"].state == before, "drawing in one zone leaves another's dice alone")
	var w2 = _three()
	w2._use_zone("cave")
	check(w2.rng.randi() == a, "and the dice of a zone are the same in every world of the same seed")


func test_zone_order_does_not_matter() -> void:
	var a = _three()
	var b = _three()
	for i in range(200):
		a.step_begin()
		b.step_begin()
		b._pending.reverse()
		a.step_some(-1)
		b.step_some(-1)
	var moved := 0
	for name in a.zones:
		for id in a.zones[name]["entities"]:
			if a.zones[name]["entities"][id].pos != Vector2i(-1, -1) and a.zones[name]["entities"][id].move_at > 0:
				moved += 1
	check(moved > 0, "the creatures roamed (%d have moved)" % moved)
	for name in a.zones:
		check(_zone_digest(a, name) == _zone_digest(b, name), "%s ends the same whichever zone ran first" % name)
