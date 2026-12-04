extends "res://tests/base.gd"
## Zones that stand alone (docs/SERVER.md SV3, ENGINE 7.1 and 7.4 T2): each
## zone its own dice, its own events, and a queue of what happens to the
## world, applied when every zone has run.

const TESTS: Array[String] = [
	"test_zone_dice_are_the_zones_own",
	"test_zone_order_does_not_matter",
	"test_zone_events_and_outbox",
	"test_change_of_zone_waits_for_the_end_of_the_tick",
	"test_a_body_acts_once_a_tick",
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


func test_zone_events_and_outbox() -> void:
	var w = _three()
	var p = w.add_player("cave", Vector2i(5, 5), "warrior", "human", "Cavey")
	w.step()
	p.inbox.clear()
	w.events.clear()
	w.step_begin()
	w.step_some(0)
	var first: String = w._ran[0]
	var other: String = "overworld" if first != "overworld" else "third"
	w._use_zone(other)
	w._emit("info", {"text": "a word for everyone", "global": true})
	check(w.zones[other]["events"].size() == 1 and w.events.is_empty(), "during a tick an event goes to its zone's own list")
	check(w.zones[other]["outbox"].size() == (1 if other != "cave" else 0) or other == "cave", "and one for a player of another zone waits in the outbox")
	var heard_mid: bool = p.inbox.any(func(ev): return ev.get("text", "") == "a word for everyone")
	check(not heard_mid or other == "cave", "that player has not heard it yet")
	w.step_some(-1)
	check(p.inbox.any(func(ev): return ev.get("text", "") == "a word for everyone"), "they hear it when the zones have run")
	check(w.events.any(func(ev): return ev.get("text", "") == "a word for everyone") and w.zones[other]["events"].is_empty() and w.zones[other]["outbox"].is_empty(), "the world's list has it and the zone's are empty again")
	# Events of one tick come zone by zone, in the order the zones ran.
	var a = _three()
	var groups_ok := true
	var busy := 0
	for i in range(150):
		a.events.clear()
		a.step_begin()
		var order: Array = a._pending.duplicate()
		a.step_some(-1)
		var last_index := -1
		var seen := {}
		for ev in a.events:
			var at: int = order.find(ev["zone"])
			if at < 0:
				continue
			busy += 1
			if at < last_index or (seen.has(ev["zone"]) and at != last_index):
				groups_ok = false
			last_index = at
			seen[ev["zone"]] = true
	check(busy > 0, "the zones made events (%d)" % busy)
	check(groups_ok, "and they are listed zone by zone, in the order the zones ran")


func test_change_of_zone_waits_for_the_end_of_the_tick() -> void:
	var w = _three()
	w.step()
	w.step_begin()
	w.step_some(0)
	var from: String = w._ran[0]
	var to := ""
	for z in w._pending:
		to = z
		break
	check(to != "" and to != from, "one zone has run (%s), another is waiting (%s)" % [from, to])
	w._use_zone(from)
	var b = adventurer_at(w, Vector2i(7, 7), "warrior", 4)
	b.last_turn = -5
	var at: Vector2i = w.zones[to]["map"].spawn
	check(w.travel(to, at, b), "a travel asked for in the middle of a tick is accepted")
	check(w.zones[from]["entities"].has(b.id) and not w.zones[to]["entities"].has(b.id) and b.zone == from, "but the body stays where it is until the zones have run")
	w.step_some(-1)
	check(w.zones[to]["entities"].has(b.id) and not w.zones[from]["entities"].has(b.id) and b.zone == to, "then it arrives")
	check(b.last_turn == -5, "and it was not stepped in the zone it arrived in during that tick")
	w.step()
	check(b.last_turn == w.tick, "the next tick it acts there")


func test_a_body_acts_once_a_tick() -> void:
	var w = _three()
	var b = adventurer_at(w, Vector2i(3, 3), "warrior", 4)
	w.step()
	var steps := {}
	for i in range(60):
		w.step_begin()
		w._use_zone("overworld")
		# Send it round the zones at every tick, in whichever order they run.
		var to: String = ["overworld", "cave", "third"][i % 3]
		w.travel(to, w.zones[to]["map"].spawn, b)
		var turns := 0
		while not w._pending.is_empty():
			var before: int = b.last_turn
			w.step_some(0)
			if b.last_turn == w.tick and before != w.tick:
				turns += 1
		steps[turns] = steps.get(turns, 0) + 1
	check(steps.keys().all(func(t): return t <= 1), "over 60 ticks of travelling, a body never acted twice in one tick: %s" % str(steps))
