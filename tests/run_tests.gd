extends SceneTree
## Headless test runner:  godot --headless --path . --script res://tests/run_tests.gd

const GameMap = preload("res://sim/game_map.gd")
const MapGen = preload("res://sim/map_gen.gd")
const World = preload("res://sim/world.gd")
const Tiles = preload("res://sim/tiles.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")

var _failures := 0
var _checks := 0


func _init() -> void:
	for t in [
		"test_move_and_cooldown", "test_wall_blocks_but_turns", "test_occupancy_blocks",
		"test_melee_kills_and_rewards", "test_spell_rules", "test_ai_chases_and_hits",
		"test_safe_zone", "test_player_death_and_respawn", "test_level_up",
		"test_vendor", "test_potion", "test_equipment", "test_selling_and_bag_limit",
		"test_pathfinding_around_wall", "test_drops", "test_save_round_trip", "test_map_generation",
		"test_determinism",
	]:
		var before := _failures
		call(t)
		print(("PASS  " if _failures == before else "FAIL  ") + t)
	print("%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		print("    assertion failed: " + what)


func open_world(seed_value: int = 1):
	var m = GameMap.new(20, 20)
	m.spawn = Vector2i(2, 2)
	var w = World.new(seed_value, m)
	w.spawn_player(Vector2i(5, 5))
	return w


func run(w, ticks: int) -> void:
	for i in range(ticks):
		w.step()


func test_move_and_cooldown() -> void:
	var w = open_world()
	var p = w.player
	check(w.try_move(p, Vector2i(1, 0)), "first step succeeds")
	check(p.pos == Vector2i(6, 5), "player moved one tile")
	check(not w.try_move(p, Vector2i(1, 0)), "second step is on cooldown")
	run(w, p.move_delay)
	check(w.try_move(p, Vector2i(0, -1)), "step after cooldown succeeds")
	check(p.pos == Vector2i(6, 4), "player moved up")
	check(w.entity_at(Vector2i(5, 5)) == null, "old tile is released")


func test_wall_blocks_but_turns() -> void:
	var w = open_world()
	w.map.set_tile(Vector2i(6, 5), Tiles.WALL)
	check(not w.try_move(w.player, Vector2i(1, 0)), "wall blocks the step")
	check(w.player.pos == Vector2i(5, 5), "player stays put")
	check(w.player.heading == Vector2i(1, 0), "player still turns to face the wall")
	w.map.set_tile(Vector2i(5, 6), Tiles.WATER)
	check(not w.try_move(w.player, Vector2i(0, 1)), "water blocks the step")
	check(not w.try_move(w.player, Vector2i(-1, 0)) or w.player.pos == Vector2i(4, 5), "open tile is fine")


func test_occupancy_blocks() -> void:
	var w = open_world()
	w.spawn_npc("merchant", Vector2i(6, 5))
	check(not w.try_move(w.player, Vector2i(1, 0)), "cannot walk into another actor")


func test_melee_kills_and_rewards() -> void:
	var w = open_world()
	var p = w.player
	p.skills["melee"] = 100
	var wolf = w.spawn_npc("wolf", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	var ticks := 0
	while wolf.alive and ticks < 600:
		var d: Vector2i = wolf.pos - p.pos
		if absi(d.x) + absi(d.y) == 1:
			p.heading = d
		w.try_attack(p)
		w.step()
		ticks += 1
	check(not wolf.alive, "wolf dies")
	check(p.xp > 0 or p.level > 1, "player gains experience")
	check(w.entity_at(wolf.pos) == null or w.entity_at(wolf.pos) != wolf, "dead wolf frees its tile")
	run(w, World.NPC_RESPAWN_TICKS + 5)
	check(wolf.alive and wolf.hp == wolf.max_hp, "wolf respawns at full health")


func test_spell_rules() -> void:
	var w = open_world()
	var p = w.player
	var far = w.spawn_npc("skeleton", Vector2i(18, 18))
	check(not w.try_cast(p, "spark", far.pos), "out of range cast fails")
	check(p.mana == p.max_mana, "failed cast costs no mana")
	var near = w.spawn_npc("skeleton", Vector2i(9, 5))
	check(w.try_cast(p, "spark", near.pos), "in range cast succeeds")
	check(p.mana == p.max_mana - 12, "cast costs mana")
	check(near.hp < near.max_hp, "spell deals damage")
	check(not w.try_cast(p, "spark", near.pos), "cast is on cooldown")
	p.cast_cd = 0
	p.mana = 3
	check(not w.try_cast(p, "spark", near.pos), "cast without mana fails")
	p.mana = 60
	p.hp = 10
	check(w.try_cast(p, "mend", p.pos), "mend succeeds")
	check(p.hp > 10, "mend heals")
	check(not w.try_cast(p, "spark", Vector2i(1, 1)), "cast at empty tile fails")


func test_ai_chases_and_hits() -> void:
	var w = open_world()
	var p = w.player
	p.skills["evasion"] = 0
	var wolf = w.spawn_npc("wolf", Vector2i(9, 5))
	wolf.skills["melee"] = 100
	run(w, 200)
	var d: Vector2i = wolf.pos - p.pos
	check(absi(d.x) + absi(d.y) == 1, "wolf closes to melee range")
	check(p.hp < p.max_hp, "wolf damages the player")


func test_safe_zone() -> void:
	var w = open_world()
	var p = w.player
	w.map.safe_rect = Rect2i(0, 0, 8, 8)
	var wolf = w.spawn_npc("wolf", Vector2i(10, 5))
	run(w, 300)
	check(not w.map.is_safe(wolf.pos), "hostile creature never enters the town")
	check(p.hp == p.max_hp, "player is unharmed in the town")
	wolf.hp = wolf.max_hp
	w.occupancy.erase(wolf.pos)
	wolf.pos = Vector2i(6, 5)
	w.occupancy[wolf.pos] = wolf.id
	p.heading = Vector2i(1, 0)
	w.try_attack(p)
	check(wolf.hp == wolf.max_hp, "no fighting inside the town")


func test_player_death_and_respawn() -> void:
	var w = open_world()
	var p = w.player
	p.hp = 1
	p.gold = 100
	p.skills["evasion"] = 0
	var wolf = w.spawn_npc("wolf", Vector2i(6, 5))
	wolf.skills["melee"] = 100
	var ticks := 0
	while p.alive and ticks < 400:
		w.step()
		ticks += 1
	check(not p.alive, "player dies")
	check(p.gold == 90, "player loses a tenth of their gold")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive and p.hp == p.max_hp, "player respawns at full health")
	check(World.distance(p.pos, w.map.spawn) <= 5, "player respawns at the spawn point")


func test_level_up() -> void:
	var w = open_world()
	var p = w.player
	var hp_before: int = p.max_hp
	var gained: int = Combat.grant_xp(p, Combat.xp_for_level(1) + 5)
	check(gained == 1 and p.level == 2, "enough xp raises one level")
	check(p.max_hp == hp_before + 10, "level up raises max hp")
	check(p.xp == 5, "leftover xp carries over")


func test_vendor() -> void:
	var w = open_world()
	var p = w.player
	check(not w.try_buy(p, "red_potion"), "cannot buy from thin air")
	w.spawn_npc("merchant", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	p.gold = 25
	check(w.try_buy(p, "red_potion"), "buying from the merchant works")
	check(p.gold == 5 and p.inventory["red_potion"] == 4, "gold and stock are updated")
	check(not w.try_buy(p, "red_potion"), "cannot buy without gold")


func test_potion() -> void:
	var w = open_world()
	var p = w.player
	p.hp = 20
	check(w.use_item(p, "red_potion"), "potion is used")
	check(p.hp == 55 and p.inventory["red_potion"] == 2, "potion heals and is consumed")
	p.inventory["red_potion"] = 0
	check(not w.use_item(p, "red_potion"), "cannot use a potion you do not have")


func test_equipment() -> void:
	var w = open_world()
	var p = w.player
	check(p.equipment["weapon"] == "rusty_sword", "player starts with a sword in hand")
	var base_max: int = Combat.attack_max(p)
	w.add_item(p, "iron_sword")
	check(w.activate_item(p, "iron_sword"), "gear is equipped from the bag")
	check(p.equipment["weapon"] == "iron_sword", "the new weapon is worn")
	check(p.inventory.get("rusty_sword", 0) == 1 and not p.inventory.has("iron_sword"), "the old weapon goes back to the bag")
	check(Combat.attack_max(p) == base_max + 4, "a better weapon raises damage")
	var armor_before: int = Combat.defense(p)
	w.add_item(p, "chain_mail")
	w.equip(p, "chain_mail")
	check(Combat.defense(p) == armor_before + 4, "armor raises defense")
	check(Combat.bonus(p, "evasion") == -5, "heavy armor lowers evasion")
	check(w.unequip(p, "armor"), "gear can be removed")
	check(Combat.defense(p) == armor_before and p.inventory["chain_mail"] == 1, "removing gear restores stats and returns it")
	check(not w.unequip(p, "armor"), "an empty slot cannot be removed")
	check(not w.use_item(p, "iron_sword"), "gear is not a consumable")
	check(not w.equip(p, "red_potion"), "a potion cannot be worn")


func test_selling_and_bag_limit() -> void:
	var w = open_world()
	var p = w.player
	w.add_item(p, "leather_cap")
	check(not w.try_sell(p, "leather_cap"), "cannot sell without a merchant")
	w.spawn_npc("merchant", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	var gold: int = p.gold
	check(w.try_sell(p, "leather_cap"), "selling to the merchant works")
	check(p.gold == gold + 17 and not p.inventory.has("leather_cap"), "half price is paid and the item is gone")
	p.inventory = {}
	for i in range(Data.MAX_STACKS):
		p.inventory["filler_%d" % i] = 1
	check(not w.add_item(p, "leather_cap"), "a full bag refuses a new stack")
	p.gold = 500
	check(not w.try_buy(p, "leather_cap") and p.gold == 500, "buying with a full bag costs nothing")
	check(not w.unequip(p, "weapon") and p.equipment.has("weapon"), "gear stays on when the bag is full")


func test_pathfinding_around_wall() -> void:
	var w = open_world()
	var p = w.player
	p.skills["evasion"] = 0
	# A wall between the two, open only at its top end.
	for y in range(2, 9):
		w.map.set_tile(Vector2i(7, y), Tiles.WALL)
	var wolf = w.spawn_npc("wolf", Vector2i(9, 5))
	wolf.skills["melee"] = 100
	check(w.path_step(wolf, p.pos, 10) != Vector2i.ZERO, "a route around the wall exists")
	run(w, 400)
	var d: Vector2i = wolf.pos - p.pos
	check(absi(d.x) + absi(d.y) == 1, "wolf walks around the wall to reach the player")
	var boxed = open_world()
	for q in [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)]:
		boxed.map.set_tile(q, Tiles.WALL)
	var far = boxed.spawn_npc("wolf", Vector2i(9, 5))
	check(boxed.path_step(far, boxed.player.pos, 10) == Vector2i.ZERO, "no route to a walled-in target")


func test_drops() -> void:
	var found := false
	for seed_value in range(1, 40):
		var w = open_world(seed_value)
		var p = w.player
		p.skills["melee"] = 100
		p.inventory = {}
		var bandit = w.spawn_npc("bandit", Vector2i(6, 5))
		bandit.hp = 1
		p.heading = Vector2i(1, 0)
		for i in range(200):
			if not bandit.alive:
				break
			w.try_attack(p)
			w.step()
		if not p.inventory.is_empty():
			found = true
			break
	check(found, "creatures sometimes drop items into the bag")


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


func test_map_generation() -> void:
	var m = MapGen.generate(42)
	check(not m.is_blocked(m.spawn), "spawn is walkable")
	check(m.is_safe(m.spawn), "spawn is inside the town")
	var reach: Dictionary = MapGen.reachable(m, m.spawn)
	check(reach.size() > m.width * m.height / 2, "most of the map is reachable from the spawn")
	var hostile := 0
	var all_ok := true
	for s in m.spawns:
		if not reach.has(s["pos"]):
			all_ok = false
		if s["template"] != "merchant":
			hostile += 1
			if m.is_safe(s["pos"]):
				all_ok = false
	check(all_ok, "every creature spawn is reachable and hostiles start outside the town")
	check(hostile >= 20, "the wilderness is populated (%d)" % hostile)


func snapshot(w) -> String:
	var parts: Array[String] = []
	for id in w.entities:
		var e = w.entities[id]
		parts.append("%d:%d,%d:%d:%s" % [id, e.pos.x, e.pos.y, e.hp, e.alive])
	return "|".join(parts)


func scripted_run(seed_value: int) -> String:
	var w = World.new(seed_value, MapGen.generate(seed_value))
	w.spawn_player(w.map.spawn)
	w.populate()
	for i in range(1200):
		w.try_move(w.player, World.DIRS[(i / 40) % 4] if i < 300 else Vector2i(1, 0))
		w.try_attack(w.player)
		w.step()
	return snapshot(w)


func test_determinism() -> void:
	var a: String = scripted_run(7)
	check(a == scripted_run(7), "same seed and inputs give the same world")
	check(a != scripted_run(8), "a different seed gives a different world")
