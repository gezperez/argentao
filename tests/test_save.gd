extends "res://tests/base.gd"
## Saving and loading, a world that goes on the same after a load, determinism.

const TESTS: Array[String] = [
	"test_save_round_trip",
	"test_persistent_world",
	"test_determinism",
]


func test_save_round_trip() -> void:
	var w = open_world()
	var p = w.player
	p.gold = 777
	p.level = 4
	p.xp = 12
	p.skills["melee"] = 61
	p.inventory["blue_potion"] = 9
	p.equipment["helmet"] = "leather_cap"
	w.try_move(p, Vector2i(0, 1))
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	check(w2.load_state(JSON.parse_string(text)), "state loads")
	var q = w2.player
	check(q.gold == 777 and q.level == 4 and q.xp == 12, "progress is restored")
	check(q.skills["melee"] == 61 and q.inventory["blue_potion"] == 9, "skills and items are restored")
	check(q.pos == p.pos and w2.entity_at(q.pos) == q, "position and occupancy are restored")
	check(typeof(q.gold) == TYPE_INT, "numbers come back as integers")
	check(q.equipment.get("helmet", "") == "leather_cap" and q.equipment.get("weapon", "") == "rusty_sword", "equipment is restored")
	check(not w2.load_state({}), "garbage is rejected")


func test_persistent_world() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.max_hp = 1000000
	p.hp = p.max_hp
	# Leave something going in Valemoor's fields: a hurt wolf and a bag.
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var wolf = null
	for id in w.entities:
		if w.entities[id].template == "wolf":
			wolf = w.entities[id]
	wolf.hp = 5
	var wolf_id: int = wolf.id
	w.drop_on_ground(wolf.pos + Vector2i(0, 1), "red_potion", 3, 50)
	w.ground[wolf.pos + Vector2i(0, 1)]["bag"] = true
	w.ground[wolf.pos + Vector2i(0, 1)]["expires"] = -1
	# Go elsewhere; the fields go on without us.
	w.travel("wreck_beach", w.zones["wreck_beach"]["map"].spawn)
	var wolf_at: Vector2i = wolf.pos
	run(w, 600)
	check(wolf.hp > 5, "the wolf left behind healed while we were away (%d)" % wolf.hp)
	# Save, close, open: the same world.
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	check(w2.load_state(JSON.parse_string(text)), "the whole world loads")
	var back = w2.zones["valemoor"]["entities"].get(wolf_id)
	check(back != null and back.template == "wolf" and back.pos == wolf.pos and back.hp == wolf.hp,
		"the same wolf, by its id, where it was and as hurt as it was")
	var bag_found := false
	for at in w2.zones["valemoor"]["ground"]:
		var pile: Dictionary = w2.zones["valemoor"]["ground"][at]
		if pile.get("bag", false) and int(pile["gold"]) == 50 and int(pile["items"].get("red_potion", 0)) == 3:
			bag_found = true
	check(bag_found, "the bag lies where it was, with its gold")
	check(w2.tick == w.tick, "the clock stopped when the game closed, and starts where it was")
	check(world_snapshot(w2) == world_snapshot(w), "every creature in every zone is as it was")
	# And from here the two worlds go on exactly alike.
	run(w, 400)
	run(w2, 400)
	check(world_snapshot(w2) == world_snapshot(w), "and the world goes on exactly as it would have")
	# Events from other zones stay out of the player's way.
	w.events.clear()
	run(w, 200)
	check(w.events.all(func(ev): return ev.has("zone") and w.zones.has(ev["zone"])), "every event is marked with the zone it happened in")


func test_determinism() -> void:
	var a: String = scripted_run(7)
	check(a == scripted_run(7), "same seed and inputs give the same world")
	check(a != scripted_run(8), "a different seed gives a different world")
