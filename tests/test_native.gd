extends "res://tests/base.gd"
## The C++ Space against GDScript (docs/ENGINE.md E3): find_path, has_los and
## the towns' flow, 1,000 random cases each, same answers. Skipped (with a
## note) when the extension is not built: tools/build_native.sh.

const TESTS: Array[String] = [
	"test_native_space",
	"test_native_grid",
	"test_native_argon2id",
]

const Entity = preload("res://sim/entity.gd")
const Props = preload("res://sim/props.gd")
const Towns = preload("res://sim/towns.gd")
const CASES := 1000


## A random map: grass with water, trees, walls and a prop or two; a safe
## rectangle and some ways out.
func _random_map(rng: RandomNumberGenerator, size: int):
	var m = GameMap.new(size, size)
	m.name = "rand%d" % rng.randi()
	for i in range(size * size / 6):
		var at := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
		m.set_tile(at, [Tiles.WATER, Tiles.TREE, Tiles.WALL, Tiles.PINE, Tiles.ORE][rng.randi_range(0, 4)])
	m.safe_rect = Rect2i(rng.randi_range(0, size / 2), rng.randi_range(0, size / 2), rng.randi_range(2, size / 3), rng.randi_range(2, size / 3))
	for i in range(4):
		m.exits[Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))] = {"to": "x", "at": Vector2i.ZERO, "kind": "gate"}
	for kind in Props.KINDS:
		m.add_prop(kind, Vector2i(rng.randi_range(2, size - 4), rng.randi_range(2, size - 4)))
		break
	m.spawn = Vector2i(1, 1)
	return m


func test_native_space() -> void:
	if not World.native_on:
		print("    note: the native extension is not built (tools/build_native.sh): the C++ Space is not compared")
		check(true, "skipped without the extension")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var diffs := {"path": 0, "los": 0, "flow": 0}
	var routes_found := 0
	for round_i in range(5):
		var size: int = [24, 40, 64, 40, 31][round_i]
		var m = _random_map(rng, size)
		var w = World.new(5, m)
		m.side = "concord"
		check(w._space != null, "the world holds a native Space")
		# Bodies: some standing about (they block), some folk who never move.
		for i in range(size):
			var id: int = 1000 + i
			var c = Entity.new()
			c.id = id
			c.kind = "npc"
			c.move_delay = 0 if i % 5 == 0 else 6
			c.pos = Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
			w.entities[id] = c
			w.occupancy[c.pos] = id
		for n in range(CASES / 5):
			var walker = Entity.new()
			walker.id = 5000
			walker.kind = "npc" if rng.randi_range(0, 3) > 0 else "adventurer"
			walker.hostile = rng.randi_range(0, 1) == 0
			walker.faction = ["", "concord", "host"][rng.randi_range(0, 2)]
			walker.pos = Vector2i(rng.randi_range(-1, size), rng.randi_range(-1, size))
			var goal := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
			var radius: int = rng.randi_range(1, 22)
			var native_route: Array[Vector2i] = w.find_path(walker, goal, radius)
			var space = w._space
			w._space = null
			var gd_route: Array[Vector2i] = w.find_path(walker, goal, radius)
			w._space = space
			if native_route != gd_route:
				diffs["path"] += 1
			if not gd_route.is_empty():
				routes_found += 1
			var a := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
			var b := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
			var los: bool = w.has_los(a, b)
			w._space = null
			var gd_los: bool = w.has_los(a, b)
			w._space = space
			if los != gd_los:
				diffs["los"] += 1
		for n in range(8):
			var goal := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
			if n % 2 == 1 and m.safe_rect.size.x > 0:
				goal = m.safe_rect.position
			w.zones[m.name]["flows"] = {}
			var native_field: PackedInt32Array = w.flow(goal)
			var space = w._space
			w._space = null
			w.zones[m.name]["flows"] = {}
			var gd_field: PackedInt32Array = w.flow(goal)
			w._space = space
			if native_field != gd_field:
				diffs["flow"] += 1
	check(diffs["path"] == 0, "find_path: %d random cases, native routes equal GDScript's" % CASES, str(diffs["path"]) + " differ")
	check(diffs["los"] == 0, "has_los: %d random cases, native answers equal GDScript's" % CASES, str(diffs["los"]) + " differ")
	check(diffs["flow"] == 0, "flow: 40 random fields, native equal GDScript's", str(diffs["flow"]) + " differ")
	check(routes_found > CASES / 4, "enough of the cases have a route (%d)" % routes_found)


## The senses grid kept in C++ (Senses.near, anyone_near) answers as the
## GDScript buckets do, in the same order, through bodies moving, dying,
## coming back and changing zone.
func test_native_grid() -> void:
	if not World.native_on:
		print("    note: the native extension is not built: the grid is not compared")
		check(true, "skipped without the extension")
		return
	var was: bool = World.native_grid
	World.native_grid = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var diffs := {"near": 0, "anyone": 0}
	var asked := 0
	var yes := 0
	for round_i in range(4):
		var size: int = [40, 30, 64, 24][round_i]
		var w = senses_world(rng, size)
		Senses.near(w, Vector2i(1, 1), 3, Senses.ALL, [])
		var g: Dictionary = w.zones[w.map.name]["grid"]
		check(g.has("ns"), "the zone's grid has its native mirror")
		var bodies: Array = w.entities.values()
		for n in range(CASES / 4):
			# Something moves, dies or comes back.
			for k in range(3):
				var c = bodies[rng.randi_range(0, bodies.size() - 1)]
				match rng.randi_range(0, 3):
					0, 1:
						c.pos = Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
					2:
						c.alive = not c.alive
					3:
						c.pos = c.pos + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			var at := Vector2i(rng.randi_range(-2, size + 1), rng.randi_range(-2, size + 1))
			var radius: int = rng.randi_range(0, 30)
			var kinds: int = rng.randi_range(1, 15)
			var arrivals: bool = rng.randi_range(0, 1) == 0
			var a: Array = []
			var b: Array = []
			Senses.near(w, at, radius, kinds, a, arrivals)
			var ns = g["ns"]
			g.erase("ns")
			Senses.near(w, at, radius, kinds, b, arrivals)
			if ids_in_order(a) != ids_in_order(b):
				diffs["near"] += 1
			var e = bodies[rng.randi_range(0, bodies.size() - 1)]
			g["ns"] = ns
			var near_native: bool = Senses.anyone_near(w, e)
			g.erase("ns")
			var near_gd: bool = Senses.anyone_near(w, e)
			g["ns"] = ns
			asked += 1
			if near_gd:
				yes += 1
			if near_native != near_gd:
				diffs["anyone"] += 1
	check(diffs["near"] == 0, "Senses.near: %d random queries, native lists equal GDScript's, in order" % CASES, str(diffs["near"]) + " differ")
	check(diffs["anyone"] == 0, "Senses.anyone_near: %d random questions, same answers" % asked, str(diffs["anyone"]) + " differ")
	World.native_grid = was
	check(yes > asked / 10 and yes < asked, "and both answers occur (%d of %d yes)" % [yes, asked])


## The Argon2id of native/ against the reference implementation's own test
## vectors (phc-winner-argon2 src/test.c, tag 20190702: "password",
## "somesalt", 32 bytes). Skipped when the extension is not built.
func test_native_argon2id() -> void:
	if not ClassDB.class_exists("ArgentaoPassword"):
		print("    note: the native extension is not built (tools/build_native.sh): Argon2id is not tested here")
		check(true, "skipped without the extension")
		return
	var n = ClassDB.instantiate("ArgentaoPassword")
	var pw := "password".to_utf8_buffer()
	var salt := "somesalt".to_utf8_buffer()
	check(n.argon2id(pw, salt, 256, 2, 1, 32).hex_encode() == "9dfeb910e80bad0311fee20f9c0e2b12c17987b4cac90c2ef54d5b3021c68bfe", "the reference vector m=256 t=2 p=1")
	check(n.argon2id(pw, salt, 256, 2, 2, 32).hex_encode() == "6d093c501fd5999645e0ea3bf620d7b8be7fd2db59c20d9fff9539da2bf57037", "the reference vector m=256 t=2 p=2")
	check(n.argon2id(pw, salt, 65536, 2, 1, 32).hex_encode() == "09316115d5cf24ed5a15a31a3ba326e5cf32edc24702987c02b6566f61913cf7", "the reference vector m=65536 t=2 p=1")
	check(n.argon2id("differentpassword".to_utf8_buffer(), salt, 65536, 2, 1, 32).hex_encode() == "0b84d652cf6b0c4beaef0dfe278ba6a80df6696281d7e0d2891b817d8c458fde", "another password")
	check(n.argon2id(pw, "diffsalt".to_utf8_buffer(), 65536, 2, 1, 32).hex_encode() == "bdf32b05ccc42eb15d58fd19b1f856b113da1e9a5874fdcc544308565aa8141c", "another salt")
	check(n.argon2id(pw, "short".to_utf8_buffer(), 256, 2, 1, 32).is_empty() and n.argon2id(PackedByteArray(), salt, 256, 2, 1, 32).is_empty() and n.argon2id(pw, salt, 4, 2, 1, 32).is_empty(), "refused parameters give nothing")
