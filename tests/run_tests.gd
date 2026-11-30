extends SceneTree
## Headless test runner:  godot --headless --path . --script res://tests/run_tests.gd

const GameMap = preload("res://sim/game_map.gd")
const MapGen = preload("res://sim/map_gen.gd")
const World = preload("res://sim/world.gd")
const Tiles = preload("res://sim/tiles.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const DungeonGen = preload("res://sim/dungeon_gen.gd")

var _failures := 0
var _checks := 0


func _init() -> void:
	for t in [
		"test_move_and_cooldown", "test_wall_blocks_but_turns", "test_occupancy_blocks",
		"test_melee_kills_and_rewards", "test_spell_rules", "test_ai_chases_and_hits",
		"test_safe_zone", "test_player_death_and_respawn", "test_level_up",
		"test_vendor", "test_potion", "test_equipment", "test_selling_and_bag_limit",
		"test_pathfinding_around_wall", "test_drops", "test_ground_loot", "test_bank", "test_map_files", "test_travel", "test_death_in_dungeon",
		"test_classes", "test_dungeon_generation", "test_shipped_maps",
		"test_kill_quests", "test_fetch_quest", "test_gathering", "test_crafting",
		"test_races_and_attributes", "test_combat_rules", "test_item_rules", "test_stamina", "test_creation",
		"test_archery", "test_line_of_sight", "test_creature_casters", "test_roster", "test_exits_stay_clear", "test_save_round_trip", "test_map_generation",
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
	check(w.ground.has(Vector2i(5, 5)) and w.ground[Vector2i(5, 5)]["gold"] == 10, "the lost gold lies where the player fell")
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
	check(Combat.attack_max(p) > base_max + 8, "a better weapon raises damage a lot")
	check(Combat.weapon_range(p) == Vector2i(4, 7), "the weapon's own range is what is rolled")
	var armor_before: Vector2i = Combat.body_defense(p)
	var evasion_before: float = Combat.evasion_power(p)
	w.add_item(p, "chain_mail")
	w.equip(p, "chain_mail")
	check(Combat.body_defense(p) == armor_before + Vector2i(3, 6), "armor adds its defense range")
	check(Combat.evasion_power(p) == evasion_before - 5.0, "heavy armor lowers evasion")
	w.add_item(p, "wooden_shield")
	w.equip(p, "wooden_shield")
	check(Combat.body_defense(p) == armor_before + Vector2i(4, 8), "a shield stacks with armor on the body")
	check(Combat.head_defense(p) == Vector2i.ZERO, "but neither protects the head")
	w.unequip(p, "shield")
	check(w.unequip(p, "armor"), "gear can be removed")
	check(Combat.body_defense(p) == armor_before and p.inventory["chain_mail"] == 1, "removing gear restores stats and returns it")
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
	var found_item := false
	for seed_value in range(1, 60):
		var w = open_world(seed_value)
		var p = w.player
		p.skills["melee"] = 100
		p.inventory = {}
		p.gold = 0
		var bandit = w.spawn_npc("bandit", Vector2i(6, 5))
		bandit.hp = 1
		p.heading = Vector2i(1, 0)
		for i in range(200):
			if not bandit.alive:
				break
			w.try_attack(p)
			w.step()
		check(p.gold == 0 and p.inventory.is_empty(), "loot never goes straight into the bag")
		check(w.ground.has(Vector2i(6, 5)), "a bandit always leaves gold where it died")
		if w.ground.has(Vector2i(6, 5)) and not w.ground[Vector2i(6, 5)]["items"].is_empty():
			found_item = true
			break
	check(found_item, "creatures sometimes drop items")


func test_ground_loot() -> void:
	var w = open_world()
	var p = w.player
	p.gold = 0
	p.inventory = {}
	check(not w.try_pickup(p), "nothing to pick up on an empty tile")
	w.drop_on_ground(Vector2i(6, 5), "iron_sword", 1, 25)
	w.drop_on_ground(Vector2i(6, 5), "red_potion", 2, 5)
	check(not w.try_pickup(p), "loot on another tile is out of reach")
	w.try_move(p, Vector2i(1, 0))
	check(w.try_pickup(p), "loot under your feet is picked up")
	check(p.gold == 30, "piles of gold add up")
	check(p.inventory.get("iron_sword", 0) == 1 and p.inventory.get("red_potion", 0) == 2, "items go to the bag")
	check(not w.ground.has(Vector2i(6, 5)), "an emptied pile is removed")
	for i in range(Data.MAX_STACKS - p.inventory.size()):
		p.inventory["filler_%d" % i] = 1
	w.drop_on_ground(p.pos, "leather_cap", 1, 7)
	check(w.try_pickup(p) and p.gold == 37, "gold is still collected with a full bag")
	check(w.ground.has(p.pos) and w.ground[p.pos]["items"].has("leather_cap"), "items that do not fit stay on the ground")
	run(w, World.LOOT_TICKS + World.TICKS_PER_SECOND)
	check(not w.ground.has(p.pos), "loot disappears after a while")


func test_bank() -> void:
	var w = open_world()
	var p = w.player
	p.gold = 100
	check(not w.deposit_gold(p, 50), "no banking without a banker")
	w.spawn_npc("banker", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	check(w.deposit_gold(p, 60) and p.gold == 40 and p.bank_gold == 60, "gold is deposited")
	check(not w.deposit_gold(p, 41), "cannot deposit more than you carry")
	check(w.withdraw_gold(p, 10) and p.gold == 50 and p.bank_gold == 50, "gold is withdrawn")
	check(not w.withdraw_gold(p, 51), "cannot withdraw more than is stored")
	check(w.deposit(p, "red_potion") and w.deposit(p, "red_potion"), "items are deposited")
	check(p.inventory["red_potion"] == 1 and p.bank["red_potion"] == 2, "counts move between bag and vault")
	check(w.withdraw(p, "red_potion") and p.bank["red_potion"] == 1, "items are withdrawn")
	check(not w.deposit(p, "iron_sword"), "cannot deposit what you do not have")
	# Death takes a tenth of carried gold and never touches the vault.
	p.gold = 200
	p.hp = 1
	p.skills["evasion"] = 0
	p.heading = Vector2i(0, 1)
	var wolf = w.spawn_npc("wolf", Vector2i(5, 6))
	wolf.skills["melee"] = 100
	for i in range(400):
		if not p.alive:
			break
		w.step()
	check(not p.alive and p.gold == 180 and p.bank_gold == 50, "the vault is safe from death")
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.bank_gold == 50 and w2.player.bank.get("red_potion", 0) == 1, "the vault is saved")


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
		if Data.NPCS[s["template"]]["hostile"]:
			hostile += 1
			if m.is_safe(s["pos"]):
				all_ok = false
	check(all_ok, "every creature spawn is reachable and hostiles start outside the town")
	check(hostile >= 20, "the wilderness is populated (%d)" % hostile)


func new_char(class_id: String, race_id: String = "human", points: Dictionary = {}):
	var w = World.new(11, GameMap.new(14, 14))
	w.spawn_player(Vector2i(5, 5), class_id, race_id, "", points)
	return w


func test_races_and_attributes() -> void:
	var human = new_char("warrior").player
	for key in Data.ATTRIBUTES:
		check(human.attrs[key] == Data.BASE_ATTRIBUTE, "a human has base %s" % key)
	var dwarf = new_char("warrior", "dwarf").player
	var elf = new_char("warrior", "elf").player
	var orc = new_char("warrior", "orc").player
	check(dwarf.attrs["constitution"] == 22 and dwarf.attrs["intelligence"] == 14, "a race shifts attributes")
	check(dwarf.max_hp > human.max_hp and elf.max_hp < human.max_hp, "constitution sets health")
	check(dwarf.hp_gain > human.hp_gain, "and health gained per level")
	check(dwarf.max_sta > human.max_sta, "and stamina")
	check(Combat.attack_max(orc) > Combat.attack_max(human), "strength adds melee damage")
	check(Combat.evasion_power(elf) > Combat.evasion_power(human), "agility adds evasion")
	human.skills["melee"] = 40
	elf.skills["melee"] = 40
	check(Combat.attack_power(elf) > Combat.attack_power(human), "agility adds attack power once skilled")
	var elf_mage = new_char("mage", "elf").player
	var orc_mage = new_char("mage", "orc").player
	var mage = new_char("mage").player
	check(elf_mage.max_mana > mage.max_mana and orc_mage.max_mana < mage.max_mana, "intelligence sets mana")
	check(elf_mage.mana_gain > orc_mage.mana_gain, "and mana gained per level")
	check(new_char("warrior", "elf").player.max_mana == 0, "a class without magic has no mana, whatever its race")
	var w = new_char("wanderer", "halfling")
	var w2 = new_char("wanderer", "orc")
	check(Combat.buy_price(w.player, "iron_sword") < 160 and Combat.buy_price(w2.player, "iron_sword") > 160, "charisma moves buying prices")
	check(Combat.sell_price(w.player, "iron_sword") > Combat.sell_price(w2.player, "iron_sword"), "and selling prices")
	check(Combat.buy_price(human, "iron_sword") == 160 and Combat.sell_price(human, "iron_sword") == 80, "base charisma pays list price and sells at half")
	for race in Data.RACES:
		var total := 0
		for key in Data.RACES[race]["mods"]:
			check(Data.ATTRIBUTES.has(key), "race %s only changes real attributes" % race)
			total += int(Data.RACES[race]["mods"][key])
		check(absi(total) <= 4, "race %s is roughly balanced (%d)" % [race, total])
	var text: String = JSON.stringify(w2.save_state())
	var w3 = new_char("wanderer")
	w3.load_state(JSON.parse_string(text))
	check(w3.player.race_id == "orc" and w3.player.attrs["strength"] == 23 and w3.player.max_sta == w2.player.max_sta, "race, attributes and stamina are saved")


func test_combat_rules() -> void:
	var w = new_char("warrior")
	var p = w.player
	var wolf = w.spawn_npc("wolf", Vector2i(9, 9))
	p.skills["melee"] = 30
	var low: float = Combat.attack_power(p)
	p.skills["melee"] = 31
	check(Combat.attack_power(p) >= low + 18.0, "passing skill 30 brings agility into attack power")
	check(is_equal_approx(Combat.hit_chance(p, wolf), clampf(0.5 + (Combat.attack_power(p) - 15.0) * 0.004, 0.1, 0.9)), "hit chance is 50% moved by the power difference")
	p.skills["melee"] = 100
	wolf.skills["evasion"] = 0
	check(is_equal_approx(Combat.hit_chance(p, wolf), 0.9), "nobody hits more than nine times in ten")
	p.skills["melee"] = 0
	wolf.skills["evasion"] = 500
	check(is_equal_approx(Combat.hit_chance(p, wolf), 0.1), "or less than one in ten")
	var mage = new_char("mage").player
	mage.skills["melee"] = 60
	p.skills["melee"] = 60
	check(Combat.attack_power(mage) < Combat.attack_power(p), "class decides how well skill turns into attack power")
	mage.equipment = {"weapon": "rusty_sword"}
	p.equipment = {"weapon": "rusty_sword"}
	check(Combat.attack_max(mage) < Combat.attack_max(p), "and how hard the same weapon hits")
	p.equipment = {}
	check(Combat.weapon_range(p) == Vector2i(Combat.FIST_MIN, Combat.FIST_MAX), "no weapon means fists")
	p.level = 20
	var old: float = Combat.evasion_power(p)
	p.level = 12
	check(old == Combat.evasion_power(p) + 20.0, "levels past twelve add power")
	# Armor: every blow loses a roll inside the armor's range, never less than 1 gets through.
	p.equipment = {"armor": "chain_mail", "helmet": "leather_cap"}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for i in range(400):
		seen[Combat.absorb(rng, p)] = true
	var keys: Array = seen.keys()
	keys.sort()
	check(keys == [1, 2, 3, 4, 5, 6], "absorbed damage stays inside the armor and helmet ranges (%s)" % str(keys))
	wolf.min_hit = 1
	wolf.max_hit = 1
	wolf.skills["melee"] = 500
	var worst := 0
	for i in range(100):
		worst = maxi(worst, Combat.roll_melee(rng, wolf, p))
	check(worst == 1, "a hit that armor fully absorbs still does 1")
	# Shields
	check(Combat.block_chance(p) == 0.0, "no shield, no block")
	p.equipment["shield"] = "wooden_shield"
	p.skills["defense"] = 30
	p.skills["evasion"] = 30
	check(is_equal_approx(Combat.block_chance(p), 0.5), "block chance weighs shield skill against tactics")
	var with_shield: float = Combat.evasion_power(p)
	p.equipment.erase("shield")
	check(with_shield == Combat.evasion_power(p) + 15.0, "a shield adds half the shield skill to evasion")
	# Spells
	var caster = new_char("mage").player
	var plain: Vector2i = Combat.spell_range(caster, Data.SPELLS["spark"], "min", "max")
	caster.equipment = {}
	var bare: Vector2i = Combat.spell_range(caster, Data.SPELLS["spark"], "min", "max")
	caster.level = 10
	check(plain.y > bare.y, "a staff strengthens spells")
	check(Combat.spell_range(caster, Data.SPELLS["spark"], "min", "max").y > bare.y, "and so does level")


func test_item_rules() -> void:
	var w = new_char("mage")
	var p = w.player
	w.add_item(p, "chain_mail")
	w.add_item(p, "wooden_shield")
	w.add_item(p, "leather_cap")
	check(not w.equip(p, "chain_mail") and not p.equipment.has("armor"), "a mage cannot wear chain mail")
	check(p.inventory.get("chain_mail", 0) == 1, "refused gear stays in the bag")
	check(not w.equip(p, "wooden_shield"), "or carry a shield")
	check(w.equip(p, "leather_cap"), "but light gear is fine")
	var k = new_char("warrior")
	k.add_item(k.player, "oak_staff")
	k.add_item(k.player, "chain_mail")
	check(not k.equip(k.player, "oak_staff") and k.equip(k.player, "chain_mail"), "a warrior is the other way round")
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		check(not item.has("armor"), "%s uses a defense range, not a flat number" % id)
		if item.has("slot"):
			check(Data.SLOTS.has(item["slot"]), "%s goes in a real slot" % id)
			if item["slot"] == "weapon":
				check(int(item["min_hit"]) <= int(item["max_hit"]), "%s has a sane damage range" % id)
			else:
				check(int(item["min_def"]) <= int(item["max_def"]), "%s has a sane defense range" % id)
		for c in item.get("forbidden", []):
			check(Data.CLASSES.has(c), "%s forbids a real class" % id)
	for id in Data.CLASSES:
		var hero = new_char(id).player
		for slot in hero.equipment:
			check(Combat.can_use(hero, hero.equipment[slot]), "%s can use its own starting %s" % [id, slot])
		for spell in Data.CLASSES[id]["spells"]:
			check(Data.SPELLS.has(spell), "%s knows a real spell" % id)
		check((hero.max_mana > 0) == (not Data.CLASSES[id]["spells"].is_empty()), "%s has mana exactly when it has spells" % id)


func test_stamina() -> void:
	var w = new_char("warrior")
	var p = w.player
	var full: int = p.sta
	check(full == 60 + 18 * 2, "stamina comes from constitution")
	w.try_attack(p)
	check(p.sta == full - World.ATTACK_STAMINA, "a swing costs stamina")
	p.sta = 2
	run(w, World.ATTACK_DELAY)
	var bandit = w.spawn_npc("bandit", Vector2i(6, 5))
	bandit.skills["melee"] = 0
	p.heading = Vector2i(1, 0)
	check(not w.try_attack(p) and bandit.hp == bandit.max_hp, "too tired to swing")
	run(w, 400)
	check(p.sta > 20, "stamina comes back with rest")
	w.map.set_tile(Vector2i(5, 6), Tiles.TREE)
	w.add_item(p, "hatchet")
	p.heading = Vector2i(0, 1)
	run(w, World.GATHER_DELAY)
	p.sta = 1
	check(not w.try_gather(p) and not p.inventory.has("wood"), "too tired to work")


func test_creation() -> void:
	var plain = new_char("paladin").player
	var w = new_char("paladin", "dwarf", {"melee": 6, "defense": 4})
	var p = w.player
	check(p.skills["melee"] == plain.skills["melee"] + 6 and p.skills["defense"] == plain.skills["defense"] + 4, "creation points are added to skills")
	var greedy = new_char("paladin", "human", {"melee": 50, "magic": 50}).player
	check(greedy.skills["melee"] == plain.skills["melee"] + Data.CREATION_POINTS and greedy.skills["magic"] == plain.skills["magic"], "no more than the allowance can be spent")
	var cheat = new_char("paladin", "human", {"smithing": 10, "melee": -5}).player
	check(cheat.skills["smithing"] == 0 and cheat.skills["melee"] == plain.skills["melee"], "only fighting skills, and never negative")
	var named = World.new(1, GameMap.new(10, 10))
	check(named.spawn_player(Vector2i(2, 2), "cleric", "elf", "  Maren  ").display_name == "Maren", "the chosen name is used")
	check(World.new(1, GameMap.new(10, 10)).spawn_player(Vector2i(2, 2), "cleric").display_name == "Cleric", "with no name the class is the name")
	var cleric = new_char("cleric")
	check(not cleric.try_cast(cleric.player, "greater_mend", cleric.player.pos), "greater mend is locked below level 4")
	cleric.player.level = 4
	cleric.player.hp = 1
	check(cleric.try_cast(cleric.player, "greater_mend", cleric.player.pos) and cleric.player.hp >= 50, "and heals a lot at level 4")
	check(Data.CLASSES.size() == 7 and Data.RACES.size() == 5, "seven classes and five races")


func test_archery() -> void:
	var w = new_char("hunter")
	var p = w.player
	var arrows: int = p.inventory["arrow"]
	check(Combat.is_ranged(p), "a hunter starts with a bow in hand")
	var boar = w.spawn_npc("boar", Vector2i(9, 5))
	boar.aggro_range = 0
	boar.skills["evasion"] = 0
	p.skills["archery"] = 100
	check(not w.try_shoot(p, Vector2i(8, 8)), "shooting at nothing does nothing")
	check(w.try_shoot(p, boar.pos), "a shot at a creature in range is loosed")
	check(p.inventory["arrow"] == arrows - 1, "each shot uses one arrow")
	check(p.sta == p.max_sta - World.ATTACK_STAMINA, "and costs stamina")
	check(not w.try_shoot(p, boar.pos), "shots have a cooldown")
	check(p.heading == Vector2i(1, 0), "the archer turns to face the target")
	for i in range(40):
		run(w, World.ATTACK_DELAY)
		p.sta = p.max_sta
		if boar.alive:
			w.try_shoot(p, boar.pos)
	check(not boar.alive and (p.xp > 0 or p.level > 1), "arrows kill and give experience")
	var far = w.spawn_npc("boar", Vector2i(13, 13))
	far.aggro_range = 0
	run(w, World.ATTACK_DELAY)
	var before: int = p.inventory["arrow"]
	check(not w.try_shoot(p, far.pos) and p.inventory["arrow"] == before, "out of range costs no arrow")
	var near = w.spawn_npc("boar", Vector2i(6, 5))
	near.aggro_range = 0
	p.heading = Vector2i(1, 0)
	run(w, World.ATTACK_DELAY)
	check(not w.try_attack(p) and near.hp == near.max_hp, "a bow cannot be swung like a sword")
	p.inventory.erase("arrow")
	run(w, World.ATTACK_DELAY)
	check(not w.try_shoot(p, near.pos), "no arrows, no shot")
	var hunter_power: float = Combat.ranged_power(p)
	var mage = new_char("mage").player
	mage.skills["archery"] = 100
	check(Combat.ranged_power(mage) < hunter_power, "class decides how well archery skill is used")
	var k = new_char("warrior")
	check(not Combat.is_ranged(k.player) and not k.try_shoot(k.player, Vector2i(6, 5)), "no bow, no shot")
	# Buying arrows comes in bundles; crafting them makes several.
	var shop = new_char("hunter")
	shop.spawn_npc("merchant", Vector2i(6, 5))
	shop.spawn_npc("smith", Vector2i(5, 6))
	var h = shop.player
	h.heading = Vector2i(1, 0)
	h.gold = 100
	var had: int = h.inventory["arrow"]
	check(shop.try_buy(h, "arrow") and h.inventory["arrow"] == had + 20 and h.gold == 80, "arrows are bought twenty at a time")
	check(not shop.try_sell(h, "arrow") and h.gold == 80, "and cannot be sold back")
	h.heading = Vector2i(0, 1)
	h.quests["ore"] = {"state": "done", "progress": 0}
	shop.add_item(h, "wood", 2)
	check(shop.craft(h, "arrow") and h.inventory["arrow"] == had + 35, "one piece of wood makes fifteen arrows")


func test_line_of_sight() -> void:
	var w = new_char("hunter")
	var p = w.player
	p.skills["archery"] = 100
	var boar = w.spawn_npc("boar", Vector2i(9, 5))
	boar.aggro_range = 0
	check(w.has_los(p.pos, boar.pos), "open ground gives a clear line")
	w.map.set_tile(Vector2i(7, 5), Tiles.WATER)
	check(w.has_los(p.pos, boar.pos), "water does not block sight")
	w.map.set_tile(Vector2i(7, 5), Tiles.WALL)
	check(not w.has_los(p.pos, boar.pos), "a wall does")
	var arrows: int = p.inventory["arrow"]
	check(not w.try_shoot(p, boar.pos) and p.inventory["arrow"] == arrows, "no shot through a wall")
	var m = new_char("mage")
	var target = m.spawn_npc("skeleton", Vector2i(9, 5))
	m.map.set_tile(Vector2i(7, 5), Tiles.TREE)
	check(not m.try_cast(m.player, "spark", target.pos) and m.player.mana == m.player.max_mana, "no spell through a tree")
	m.map.set_tile(Vector2i(7, 5), Tiles.GRASS)
	check(m.try_cast(m.player, "spark", target.pos), "and it works once the way is clear")
	check(w.has_los(Vector2i(2, 2), Vector2i(3, 3)) and w.has_los(Vector2i(2, 2), Vector2i(2, 2)), "neighbours always see each other")


func test_creature_casters() -> void:
	var w = new_char("warrior")
	var p = w.player
	var mage = w.spawn_npc("hedge_mage", Vector2i(10, 5))
	mage.move_delay = 0
	run(w, 300)
	check(p.hp < p.max_hp, "a casting creature hurts the player from a distance")
	check(mage.pos == Vector2i(10, 5), "without having to walk up")
	check(p.skills["resistance"] > 0, "being hit by magic trains resistance")
	# Resistance and warded gear cut magic; armor does not.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var plain = new_char("warrior").player
	plain.skills["resistance"] = 0
	check(Combat.resist(rng, plain, 40) == 40, "with no resistance all of it lands")
	plain.skills["resistance"] = 100
	check(Combat.resist(rng, plain, 40) == 20, "full resistance halves it")
	plain.equipment["helmet"] = "warded_circlet"
	check(Combat.resist(rng, plain, 40) == 16, "warded gear takes a flat amount off")
	plain.equipment["armor"] = "plate_armor"
	check(Combat.resist(rng, plain, 40) == 16, "plate does nothing against magic")
	# A wall protects from casters and archers alike.
	var hidden = new_char("warrior")
	for y in range(0, 14):
		hidden.map.set_tile(Vector2i(8, y), Tiles.WALL)
	hidden.spawn_npc("bandit_archer", Vector2i(10, 5))
	hidden.spawn_npc("wraith", Vector2i(10, 7))
	run(hidden, 300)
	check(hidden.player.hp == hidden.player.max_hp, "nothing shoots or casts through a wall")
	# Arrows from creatures are physical: armor stops them, resistance does not.
	var shot = new_char("warrior")
	shot.player.equipment = {"armor": "plate_armor", "helmet": "iron_helm"}
	shot.player.skills["resistance"] = 100
	var archer = shot.spawn_npc("bandit_archer", Vector2i(10, 5))
	archer.move_delay = 0
	run(shot, 400)
	var lost: int = shot.player.max_hp - shot.player.hp
	check(lost > 0 and shot.player.skills["resistance"] == 100, "arrows are not magic")
	check(mage.max_mana == 0 and mage.alive, "creatures cast without mana")


func test_roster() -> void:
	for id in Data.NPCS:
		var n: Dictionary = Data.NPCS[id]
		for drop in n.get("drops", []):
			check(Data.ITEMS.has(drop[0]) and float(drop[1]) > 0.0 and float(drop[1]) <= 1.0, "%s drops a real item" % id)
		if n.has("casts"):
			check(Data.SPELLS.has(n["casts"]) and Data.SPELLS[n["casts"]].has("range"), "%s uses a real attack spell" % id)
		for qid in n.get("quests", []):
			check(Data.QUESTS.has(qid), "%s gives a real quest" % id)
		if n["hostile"]:
			check(int(n["min_hit"]) <= int(n["max_hit"]) and int(n["hp"]) > 0 and int(n["xp"]) > 0, "%s has sane numbers" % id)
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		if item.get("ranged", false):
			check(Data.ITEMS.has(item["ammo"]) and int(item["range"]) > 1, "%s has real ammunition and reach" % id)
	for id in Data.SHOP:
		check(Data.ITEMS.has(id), "the merchant sells a real item (%s)" % id)
	var over = MapLoader.load_file("res://maps/overworld.json")
	var crypt = MapLoader.load_file("res://maps/crypt.json")
	var seen := {}
	for m in [over, crypt]:
		for s in m.spawns:
			seen[s["template"]] = true
	for id in Data.NPCS:
		check(seen.has(id), "%s appears somewhere in the world" % id)
	check(Data.NPCS.size() >= 14 and Data.ITEMS.size() >= 28, "a broad roster (%d creatures and folk, %d items)" % [Data.NPCS.size(), Data.ITEMS.size()])


func test_exits_stay_clear() -> void:
	# A corridor whose only way to the player runs over the exit tile.
	var w = new_char("warrior")
	var p = w.player
	for y in range(0, 14):
		for x in range(0, 14):
			if y != 5:
				w.map.set_tile(Vector2i(x, y), Tiles.WALL)
	var door := Vector2i(7, 5)
	w.map.exits[door] = {"to": "nowhere", "at": Vector2i(1, 1)}
	var wolf = w.spawn_npc("wolf", Vector2i(10, 5))
	var stood_on_door := false
	for i in range(400):
		w.step()
		if wolf.pos == door:
			stood_on_door = true
	check(not stood_on_door, "a chasing creature never stands on an exit")
	check(wolf.pos.x > door.x, "so it stays on its side of the door (%s)" % wolf.pos)
	check(not w.try_move(wolf, Vector2i(-1, 0)) or wolf.pos != door, "and cannot be pushed onto it either")
	check(w.path_step(wolf, p.pos, 12) == Vector2i.ZERO, "its pathfinding does not route over the exit")
	var over = MapLoader.load_file("res://maps/overworld.json")
	var crypt = MapLoader.load_file("res://maps/crypt.json")
	for m in [over, crypt]:
		for s in m.spawns:
			check(not m.exits.has(s["pos"]), "no creature starts on an exit in %s" % m.name)


func kill_in_front(w, template: String) -> void:
	var p = w.player
	p.heading = Vector2i(1, 0)
	var npc = w.spawn_npc(template, p.pos + p.heading)
	npc.hp = 1
	npc.skills["melee"] = 0
	p.skills["melee"] = 100
	p.hp = p.max_hp
	for i in range(300):
		if not npc.alive:
			break
		w.try_attack(p)
		w.step()
	w.entities.erase(npc.id)


func test_kill_quests() -> void:
	var w = open_world()
	var p = w.player
	check(not w.talk(p), "nobody to talk to in an empty field")
	w.spawn_npc("warden", Vector2i(5, 4))
	p.heading = Vector2i(0, -1)
	check(w.has_quest_for(p), "the warden has work")
	kill_in_front(w, "wolf")
	p.heading = Vector2i(0, -1)
	check(w.talk(p) and p.quests["wolves"]["state"] == "active", "talking takes the first quest")
	check(p.quests["wolves"]["progress"] == 0, "kills before taking the quest do not count")
	var gold: int = p.gold
	for i in range(4):
		kill_in_front(w, "wolf")
	kill_in_front(w, "bandit")
	check(p.quests["wolves"]["progress"] == 4, "only the right creature counts")
	p.heading = Vector2i(0, -1)
	w.talk(p)
	check(p.quests["wolves"]["state"] == "active", "an unfinished quest cannot be handed in")
	kill_in_front(w, "wolf")
	kill_in_front(w, "wolf")
	check(p.quests["wolves"]["progress"] == 5, "progress stops at the goal")
	p.heading = Vector2i(0, -1)
	var level: int = p.level
	var xp: int = p.xp
	w.talk(p)
	check(p.quests["wolves"]["state"] == "done", "a finished quest is handed in")
	check(p.gold == gold + 40 and (p.xp != xp or p.level != level), "the reward is paid")
	check(not p.quests.has("bandits"), "the next quest is not taken automatically")
	w.talk(p)
	check(p.quests.has("bandits") and p.quests["bandits"]["state"] == "active", "talking again offers the next quest")
	for i in range(4):
		kill_in_front(w, "bandit")
	p.heading = Vector2i(0, -1)
	var shields: int = int(p.inventory.get("wooden_shield", 0))
	w.talk(p)
	check(int(p.inventory.get("wooden_shield", 0)) == shields + 1, "item rewards are handed over")
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.quests["wolves"]["state"] == "done" and w2.player.quests["bandits"]["state"] == "done", "the quest log is saved")
	check(typeof(w2.player.quests["wolves"]["progress"]) == TYPE_INT, "quest progress comes back as an integer")


func test_fetch_quest() -> void:
	var w = open_world()
	var p = w.player
	w.spawn_npc("smith", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	check(w.facing_crafter(p) and w.has_quest_for(p), "the smith has a job before lending the forge")
	w.talk(p)
	check(p.inventory.get("pickaxe", 0) == 1, "taking the quest gives a pickaxe")
	w.add_item(p, "iron_ore", 3)
	w.talk(p)
	check(p.quests["ore"]["state"] == "active" and p.inventory["iron_ore"] == 3, "three lumps are not enough")
	w.add_item(p, "iron_ore", 3)
	w.talk(p)
	check(p.quests["ore"]["state"] == "done" and p.inventory["iron_ore"] == 2, "four lumps are taken, the rest kept")
	check(not w.has_quest_for(p), "the smith has nothing more to ask")
	check(w.talk(p), "the smith still answers")


func test_gathering() -> void:
	var w = open_world()
	var p = w.player
	p.heading = Vector2i(1, 0)
	check(not w.try_gather(p), "nothing to gather from grass")
	w.map.set_tile(Vector2i(6, 5), Tiles.TREE)
	check(not w.try_gather(p) and not p.inventory.has("wood"), "no wood without a hatchet")
	w.add_item(p, "hatchet")
	run(w, World.GATHER_DELAY)
	check(w.try_gather(p), "chopping with a hatchet works")
	check(not w.try_gather(p), "gathering has a cooldown")
	for i in range(60):
		run(w, World.GATHER_DELAY)
		w.try_gather(p)
	check(int(p.inventory.get("wood", 0)) >= 10, "sixty swings give plenty of wood (%d)" % int(p.inventory.get("wood", 0)))
	check(p.skills["woodcutting"] > 0, "woodcutting rises with use")
	w.map.set_tile(Vector2i(6, 5), Tiles.ORE)
	w.add_item(p, "pickaxe")
	w.map.set_tile(Vector2i(5, 6), Tiles.WATER)
	w.add_item(p, "fishing_rod")
	for i in range(40):
		run(w, World.GATHER_DELAY)
		p.heading = Vector2i(1, 0) if i % 2 == 0 else Vector2i(0, 1)
		w.try_gather(p)
	check(p.inventory.has("iron_ore") and p.inventory.has("raw_fish"), "rocks give ore and water gives fish")
	p.hp = 50
	check(w.use_item(p, "raw_fish") and p.hp == 62, "fish can be eaten")
	check(not w.try_move(p, Vector2i(1, 0)), "an ore rock blocks the way")


func test_crafting() -> void:
	var w = open_world()
	var p = w.player
	w.add_item(p, "wood", 10)
	w.add_item(p, "iron_ore", 30)
	check(not w.craft(p, "wooden_shield"), "no forging away from the smith")
	w.spawn_npc("smith", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	check(w.craft(p, "wooden_shield"), "a shield is forged")
	check(p.inventory["wood"] == 6 and p.inventory["wooden_shield"] == 1, "materials are consumed")
	check(p.skills["smithing"] == 1, "smithing rises with each piece")
	check(not w.craft(p, "steel_sword") and not p.inventory.has("steel_sword"), "advanced pieces need skill")
	check(p.inventory["iron_ore"] == 30, "a refused craft costs nothing")
	p.skills["smithing"] = 10
	check(w.craft(p, "steel_sword") and p.inventory["iron_ore"] == 20 and p.inventory["wood"] == 4, "with skill it works")
	p.inventory["wood"] = 0
	check(not w.craft(p, "iron_sword"), "missing materials stop the craft")
	check(not w.craft(p, "red_potion"), "only known recipes can be forged")
	check(w.equip(p, "steel_sword") and Combat.weapon_range(p) == Vector2i(6, 10), "forged gear can be worn")
	for id in Data.RECIPES:
		check(Data.ITEMS.has(id), "recipe %s makes a real item" % id)
		for need in Data.RECIPES[id]["needs"]:
			check(Data.ITEMS.has(need), "recipe %s uses a real material" % id)
	for qid in Data.QUESTS:
		var q: Dictionary = Data.QUESTS[qid]
		check(Data.NPCS.has(q["target"]) if q["kind"] == "kill" else Data.ITEMS.has(q["target"]), "quest %s has a real target" % qid)


## A two-zone world: a 20x20 field linked at (10, 10) to a small cave.
func linked_world():
	var w = open_world()
	var cave = GameMap.new(12, 12)
	cave.name = "cave"
	cave.title = "a test cave"
	cave.spawn = Vector2i(3, 3)
	cave.spawns.append({"template": "skeleton", "pos": Vector2i(9, 9)})
	cave.exits[Vector2i(3, 3)] = {"to": "overworld", "at": Vector2i(10, 10)}
	w.map.exits[Vector2i(10, 10)] = {"to": "cave", "at": Vector2i(3, 3)}
	w.add_zone(cave)
	return w


func walk_to(w, target: Vector2i) -> void:
	var p = w.player
	var from_zone: String = p.zone
	for i in range(400):
		if p.pos == target or p.zone != from_zone:
			return
		var d: Vector2i = target - p.pos
		var dir := Vector2i(signi(d.x), 0) if d.x != 0 else Vector2i(0, signi(d.y))
		w.try_move(p, dir)
		w.step()


func test_map_files() -> void:
	var m = MapGen.generate(5)
	m.exits[Vector2i(4, 4)] = {"to": "crypt", "at": Vector2i(7, 8)}
	var copy = MapLoader.from_dict(JSON.parse_string(JSON.stringify(MapLoader.to_dict(m))))
	check(copy.width == m.width and copy.height == m.height, "size survives a round trip")
	check(copy.cells == m.cells, "every tile survives a round trip")
	check(copy.safe_rect == m.safe_rect and copy.spawn == m.spawn, "town and spawn survive")
	check(copy.spawns.size() == m.spawns.size() and copy.spawns[3]["pos"] == m.spawns[3]["pos"], "creature spawns survive")
	check(copy.exits[Vector2i(4, 4)]["to"] == "crypt" and copy.exits[Vector2i(4, 4)]["at"] == Vector2i(7, 8), "exits survive")
	check(copy.name == "overworld" and copy.title == m.title, "names survive")
	check(MapLoader.load_file("res://maps/does_not_exist.json") == null, "a missing file gives null")
	check(MapLoader.from_dict({}) == null, "an empty document gives null")


func test_travel() -> void:
	var w = linked_world()
	var p = w.player
	var field_wolf = w.spawn_npc("wolf", Vector2i(17, 17))
	check(w.entities.size() == 2, "the field holds the player and a wolf")
	walk_to(w, Vector2i(10, 10))
	check(p.zone == "cave" and w.map.name == "cave", "stepping on an exit changes map")
	check(p.pos == Vector2i(3, 3) and w.entity_at(p.pos) == p, "the player arrives at the exit's target")
	check(w.entities.size() == 2 and not w.entities.has(field_wolf.id), "the cave has its own creatures")
	check(not w.zones["overworld"]["entities"].has(p.id), "the player left the field")
	check(not w.zones["overworld"]["occupancy"].has(Vector2i(10, 10)), "the tile left behind is free")
	var wolf_pos: Vector2i = field_wolf.pos
	run(w, 200)
	check(field_wolf.pos == wolf_pos, "maps the player is not on are frozen")
	w.try_move(p, Vector2i(1, 0))
	run(w, p.move_delay)
	w.try_move(p, Vector2i(-1, 0))
	check(p.zone == "overworld" and p.pos == Vector2i(10, 10), "walking back onto the exit returns")
	var text: String = JSON.stringify(w.save_state())
	w.travel("cave", Vector2i(5, 5))
	var saved_cave: String = JSON.stringify(w.save_state())
	var w2 = linked_world()
	w2.load_state(JSON.parse_string(saved_cave))
	check(w2.player.zone == "cave" and w2.map.name == "cave" and w2.player.pos == Vector2i(5, 5), "the map is saved and restored")
	check(w2.entities.has(w2.player.id), "a loaded player is registered in the restored map")
	check(not w.travel("nowhere", Vector2i(1, 1)), "travel to an unknown map fails")
	check(text != saved_cave, "saves differ between maps")


func test_death_in_dungeon() -> void:
	var w = linked_world()
	var p = w.player
	w.travel("cave", Vector2i(8, 9))
	p.hp = 1
	p.gold = 50
	p.skills["evasion"] = 0
	for id in w.entities:
		w.entities[id].skills["melee"] = 100
	for i in range(400):
		if not p.alive:
			break
		w.step()
	check(not p.alive, "the cave skeleton kills the player")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive and p.zone == "overworld" and w.map.name == "overworld", "the dead wake up on the starting map")
	check(w.entity_at(p.pos) == p and World.distance(p.pos, w.map.spawn) <= 5, "and stand at its spawn point")
	check(w.zones["cave"]["ground"].has(Vector2i(8, 9)), "the dropped gold stays in the cave")
	check(not w.zones["cave"]["entities"].has(p.id), "the player is no longer registered in the cave")


func test_classes() -> void:
	for id in Data.CLASSES:
		var m = GameMap.new(12, 12)
		var w = World.new(3, m)
		var p = w.spawn_player(Vector2i(5, 5), id)
		var c: Dictionary = Data.CLASSES[id]
		check(p.max_hp == c["hp"] and p.max_mana == c["mana"] and p.class_id == id, "%s starts with its own stats" % id)
		for slot in p.equipment:
			check(Data.ITEMS[p.equipment[slot]]["slot"] == slot, "%s starting gear sits in the right slot" % id)
		var hp: int = p.max_hp
		Combat.grant_xp(p, Combat.xp_for_level(1))
		check(p.max_hp == hp + int(c["hp_gain"]), "%s grows by its own amount per level" % id)
		p.inventory["red_potion"] = 99
		check(not Data.CLASSES[id]["inventory"].has("red_potion") or Data.CLASSES[id]["inventory"]["red_potion"] != 99, "class data is not shared with characters")
	var w = World.new(3, GameMap.new(12, 12))
	var warrior = w.spawn_player(Vector2i(5, 5), "warrior")
	var target = w.spawn_npc("skeleton", Vector2i(8, 5))
	check(not w.try_cast(warrior, "spark", target.pos) and warrior.mana == warrior.max_mana, "a warrior cannot cast")
	var w2 = World.new(3, GameMap.new(12, 12))
	var mage = w2.spawn_player(Vector2i(5, 5), "mage")
	var dummy = w2.spawn_npc("skeleton", Vector2i(8, 5))
	check(not w2.try_cast(mage, "firebolt", dummy.pos), "firebolt is locked below level 3")
	mage.level = 3
	check(w2.try_cast(mage, "firebolt", dummy.pos) and dummy.hp < dummy.max_hp, "firebolt works at level 3")
	var w3 = World.new(3, GameMap.new(12, 12))
	var rogue = w3.spawn_player(Vector2i(5, 5), "rogue")
	check(rogue.move_delay < warrior.move_delay, "the rogue is faster on its feet")
	var text: String = JSON.stringify(w2.save_state())
	var w4 = World.new(3, GameMap.new(12, 12))
	w4.spawn_player(Vector2i(5, 5), "mage")
	w4.load_state(JSON.parse_string(text))
	check(w4.player.class_id == "mage" and w4.player.mana_gain == 12, "class and growth are saved")


func test_dungeon_generation() -> void:
	for seed_value in [1, 2, 3, 99]:
		var m = DungeonGen.generate(seed_value)
		var reach: Dictionary = MapGen.reachable(m, m.spawn)
		check(m.get_tile(m.spawn) == Tiles.STAIRS, "the way out is on the spawn tile")
		var ok := true
		var bosses := 0
		for s in m.spawns:
			if not reach.has(s["pos"]):
				ok = false
			if s["template"] == "bone_knight":
				bosses += 1
		check(ok, "every dungeon creature can be reached (seed %d)" % seed_value)
		check(bosses == 1 and m.spawns.size() >= 8, "one boss and a real population (seed %d)" % seed_value)
		var floors := 0
		for tile in m.cells:
			if tile != Tiles.WALL:
				floors += 1
		check(reach.size() == floors, "no sealed-off rooms (seed %d)" % seed_value)


func test_shipped_maps() -> void:
	var over = MapLoader.load_file("res://maps/overworld.json")
	var crypt = MapLoader.load_file("res://maps/crypt.json")
	check(over != null and crypt != null, "both shipped maps load")
	if over == null or crypt == null:
		return
	check(not over.is_blocked(over.spawn) and over.is_safe(over.spawn), "the overworld spawn is a safe, open tile")
	check(over.exits.size() == 1 and crypt.exits.size() == 1, "each map has one exit")
	var reach: Dictionary = MapGen.reachable(over, over.spawn)
	for at in over.exits:
		var e: Dictionary = over.exits[at]
		check(reach.has(at), "the crypt entrance can be walked to")
		check(e["to"] == crypt.name and not crypt.is_blocked(e["at"]), "it leads to an open crypt tile")
		check(crypt.exits.has(e["at"]) and crypt.exits[e["at"]]["at"] == at, "and the crypt leads back to it")
	var w = World.new(1, over)
	w.spawn_player(over.spawn)
	w.populate()
	w.add_zone(crypt)
	check(w.zones["crypt"]["entities"].size() == crypt.spawns.size(), "the crypt is populated")
	var names := {}
	for id in w.entities:
		names[w.entities[id].template] = true
	check(names.has("merchant") and names.has("banker") and names.has("wolf"), "the town folk and the wilds are populated")
	check(names.has("warden") and names.has("smith"), "the quest givers are in town")
	check(over.cells.has(Tiles.ORE), "there is ore to mine")
	for map_data in [over, crypt]:
		for s in map_data.spawns:
			check(Data.NPCS.has(s["template"]), "map creature %s exists in the data" % s["template"])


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
