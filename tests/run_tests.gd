extends SceneTree
## Headless test runner:  godot --headless --path . --script res://tests/run_tests.gd

const GameMap = preload("res://sim/game_map.gd")
const Adventurers = preload("res://sim/adventurers.gd")
const Brain = preload("res://sim/brain.gd")
const MapGen = preload("res://sim/map_gen.gd")
const World = preload("res://sim/world.gd")
const Sessions = preload("res://sim/sessions.gd")
const Events = preload("res://sim/events.gd")
const Tiles = preload("res://sim/tiles.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
const DungeonGen = preload("res://sim/dungeon_gen.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Steer = preload("res://sim/ai/steer.gd")
const Reasoner = preload("res://sim/ai/reasoner.gd")
const Reflexes = preload("res://sim/ai/reflexes.gd")
const Inputs = preload("res://sim/ai/inputs.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const Curves = preload("res://sim/ai/curves.gd")
const Effects = preload("res://sim/ai/effects.gd")
const Tasks = preload("res://sim/ai/tasks.gd")
const Memory = preload("res://sim/ai/memory.gd")
const Act = preload("res://sim/ai/act.gd")
const Group = preload("res://sim/ai/group.gd")
const Fight = preload("res://sim/ai/actions/fight.gd")

var _failures := 0
var _checks := 0


## Slow tests left out of the default run (owner, 2026-11-30); run them by
## name, e.g. TESTS=test_gathering.
const OPTIONAL: Array[String] = ["test_gathering"]


func _init() -> void:
	for t in [
		"test_move_and_cooldown", "test_wall_blocks_but_turns", "test_occupancy_blocks",
		"test_melee_kills_and_rewards", "test_spell_rules", "test_ai_chases_and_hits",
		"test_safe_zone", "test_player_death_and_respawn", "test_level_up",
		"test_vendor", "test_potion", "test_equipment", "test_selling_and_bag_limit",
		"test_pathfinding_around_wall", "test_drops", "test_ground_loot", "test_bank", "test_map_files", "test_travel", "test_death_in_dungeon",
		"test_classes", "test_dungeon_generation", "test_world", "test_home_town", "test_visited", "test_dungeon_level", "test_isle", "test_creature_abilities", "test_tutorial", "test_mainland", "test_faction_law", "test_change_sides", "test_north", "test_south", "test_armies", "test_persistent_world", "test_ghost", "test_everyone_fights", "test_adventurers", "test_living_towns", "test_sessions", "test_war", "test_events", "test_events_h2", "test_training_grounds", "test_mines", "test_new_skills", "test_assassin", "test_trades", "test_new_quests", "test_horses_and_tickets", "test_boats", "test_sea", "test_slip_past_creature",
		"test_kill_quests", "test_fetch_quest", "test_crafting",
		"test_races_and_attributes", "test_combat_rules", "test_item_rules", "test_stamina", "test_creation",
		"test_archery", "test_line_of_sight", "test_creature_casters", "test_roster", "test_exits_stay_clear",
		"test_levels_and_families", "test_bestiary", "test_item_tiers_and_traits", "test_gladiator",
		"test_exploration", "test_quick_slots", "test_brawling", "test_effects", "test_skill_caps", "test_practice",
 "test_save_round_trip", "test_map_generation",
		"test_senses", "test_steering", "test_dormant", "test_friendly_spells", "test_cures", "test_warrior_spells", "test_level_gap", "test_reasoner", "test_ai_tables", "test_tasks", "test_memory", "test_teams", "test_determinism",
	] + OPTIONAL:
		# TESTS=test_a,test_b runs only those (also the slow ones left out of
		# the default run: test_gathering).
		var only: String = OS.get_environment("TESTS")
		if only != "" and not (t in only.split(",")):
			continue
		if only == "" and t in OPTIONAL:
			continue
		var before := _failures
		call(t)
		print(("PASS  " if _failures == before else "FAIL  ") + t)
	print("%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, what: String, detail: String = "") -> void:
	_checks += 1
	if not cond:
		_failures += 1
		print("    assertion failed: " + what + (("  [" + detail + "]") if detail != "" else ""))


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


## The owner's report (2026-11-30): a creature in your way mirrors every
## sidestep, so you can never get past. A person steps aside, then walks on.
func test_slip_past_creature() -> void:
	# As in the report: caught between two creatures on a road, the player
	# dodges up and down (back to the road each time) trying to get east.
	for template in ["wolf", "spider", "boar", "bandit"]:
		for alternate in [false, true]:
			var w = open_world()
			var p = w.player
			p.hp = 100000
			p.max_hp = 100000
			var foe = w.spawn_npc(template, Vector2i(6, 5))
			w.spawn_npc(template, Vector2i(4, 5))
			run(w, 10)
			var start_x: int = foe.pos.x
			var past := false
			var side := Vector2i(0, -1)
			for t in range(400):
				# A person decides about every 0.4 s (8 ticks), not every tick.
				if t % 8 != 0:
					w.step()
					continue
				# Step aside when something is in front, otherwise walk east.
				if w.entity_at(p.pos + Vector2i(1, 0)) != null:
					if w.try_move(p, side):
						if alternate:
							side = -side
					elif p.move_cd == 0:
						side = -side
				else:
					w.try_move(p, Vector2i(1, 0))
				w.step()
				if p.pos.x > start_x + 1:
					past = true
					break
			check(past, "a character can slip past two %ss in its way (%s)" % [template, "dodging up and down" if alternate else "stepping aside"])
	# Creatures are always a little slower than characters.
	var slowest_class := 0
	for c in Data.CLASSES:
		slowest_class = maxi(slowest_class, int(Data.CLASSES[c]["move_delay"]))
	var w2 = open_world()
	var fastest := 1000
	for id in Data.NPCS:
		if Data.NPCS[id]["hostile"]:
			var e = w2.spawn_npc(id, Vector2i(10, 10))
			fastest = mini(fastest, e.move_delay)
			w2.occupancy.erase(e.pos)
			w2.entities.erase(e.id)
	check(fastest > slowest_class, "every creature walks slower than every class (%d ticks a tile against %d)" % [fastest, slowest_class])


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
	check(p.gold == 0, "a purse under 10,000 gold is lost")
	check(p.inventory.is_empty() and p.equipment.is_empty(), "everything carried and worn is dropped out in the open")
	var bag: Dictionary = w.ground.get(Vector2i(5, 5), {})
	check(bag.get("bag", false) and int(bag["expires"]) == -1 and bag["items"].size() > 0 and int(bag["gold"]) == 100,
		"into a bag, with the gold, that stays where the player fell")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	# Off the Isle the dead walk as ghosts until a priest raises them (IAO).
	check(not p.alive and p.ghost, "the dead player walks as a ghost, with no timer to wake")
	check(w.resurrect(p) and p.alive and p.hp == p.max_hp and w.entity_at(p.pos) == p, "a priest's raising brings it back at full health")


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
	p.level = 20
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
	# Enough health to outlast the walk: this is about the route, not the fight.
	p.max_hp = 100000
	p.hp = p.max_hp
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
	# A purse of 10,000 or more is kept whole; the vault is never touched.
	p.gold = 12000
	p.hp = 1
	p.skills["evasion"] = 0
	p.heading = Vector2i(0, 1)
	var wolf = w.spawn_npc("wolf", Vector2i(5, 6))
	wolf.skills["melee"] = 100
	for i in range(400):
		if not p.alive:
			break
		w.step()
	check(not p.alive and p.gold == 12000 and p.bank_gold == 50, "a purse of 10,000 or more and the vault are safe from death")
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
		if s["template"] != "adventurer" and Data.NPCS[s["template"]]["hostile"]:
			hostile += 1
			if m.is_safe(s["pos"]):
				all_ok = false
	check(all_ok, "every creature spawn is reachable and hostiles start outside the town")
	check(hostile >= 20, "the wilderness is populated (%d)" % hostile)


func new_char(class_id: String, race_id: String = "human"):
	var w = World.new(11, GameMap.new(14, 14))
	w.spawn_player(Vector2i(5, 5), class_id, race_id, "")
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
	human.skills["evasion"] = 40
	elf.skills["evasion"] = 40
	check(Combat.evasion_power(elf) > Combat.evasion_power(human), "agility adds evasion, once there is Tactics to multiply")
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
	check(is_equal_approx(Combat.hit_chance(p, wolf), clampf(0.5 + (Combat.attack_power(p) - float(wolf.skills["evasion"])) * 0.004 - 0.01 * (wolf.level - p.level), 0.1, 0.9)),
		"hit chance is 50% moved by the power difference and by the level gap (one point per level the wolf is above you)")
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
	var old_attack: float = Combat.attack_power(p)
	p.level = 10
	check(is_equal_approx(old, Combat.evasion_power(p) + 10.0) and is_equal_approx(old_attack, Combat.attack_power(p) + 10.0),
		"each level adds a point of attack and of evasion power, from the start")
	# The level gap: being above a creature helps both ways, and is capped.
	p.skills["melee"] = 60
	p.skills["evasion"] = 30
	var foe = w.spawn_npc("bandit", Vector2i(11, 11))
	p.level = foe.level
	var even_hit: float = Combat.hit_chance(p, foe)
	var even_miss: float = 1.0 - Combat.hit_chance(foe, p)
	p.level = foe.level + 5
	check(Combat.hit_chance(p, foe) > even_hit, "five levels above a creature, your blows land more often")
	check(1.0 - Combat.hit_chance(foe, p) > even_miss, "and its blows miss you more often")
	check(is_equal_approx(Combat.level_gap(p, foe), 0.05) and is_equal_approx(Combat.level_gap(foe, p), -0.05), "one point per level of gap, each way")
	p.level = 60
	check(is_equal_approx(Combat.level_gap(p, foe), Data.LEVEL_GAP_CAP), "never more than the cap")
	var boss = w.spawn_npc("bone_knight", Vector2i(12, 12))
	p.level = 5
	check(Combat.level_gap(boss, p) > 0.0, "a higher-level boss lands more on you")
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
	# Shields: block grows with the Shields skill and a little with level.
	p.level = 1
	check(Combat.block_chance(p) == 0.0, "no shield, no block")
	p.equipment["shield"] = "wooden_shield"
	p.skills["defense"] = 0
	check(is_equal_approx(Combat.block_chance(p), 0.05), "a warrior with no Shields skill blocks 5%")
	p.skills["defense"] = 50
	check(is_equal_approx(Combat.block_chance(p), 0.15), "15% at Shields 50")
	p.level = 21
	check(is_equal_approx(Combat.block_chance(p), 0.19), "19% at Shields 50 and level 21")
	p.skills["defense"] = 100
	p.level = 200
	check(is_equal_approx(Combat.block_chance(p), Data.BLOCK_CAP), "never above the cap")
	p.level = 21
	p.skills["defense"] = 50
	var bare_evasion: float = Combat.evasion_power(p)
	p.equipment.erase("shield")
	check(is_equal_approx(bare_evasion, Combat.evasion_power(p)), "a shield blocks rather than adding to dodging")
	var glad = new_char("gladiator").player
	glad.equipment["shield"] = "wooden_shield"
	glad.skills["defense"] = 50
	glad.level = 21
	check(Combat.block_chance(glad) < 0.19 * 0.5, "a class with little shield aptitude blocks far less with the same skill")
	check(Combat.block_chance(w.spawn_npc("wolf", Vector2i(13, 13))) == 0.0, "creatures never block")
	# Measured in the world: blocks stop blows that would have landed.
	var bw = new_char("warrior")
	var guard = bw.player
	guard.skills["defense"] = 100
	guard.skills["evasion"] = 0
	guard.level = 20
	var biter = bw.spawn_npc("bandit", Vector2i(6, 5))
	biter.skills["melee"] = 1000
	biter.heading = Vector2i(-1, 0)
	var landed := 0
	var blocked := 0
	for i in range(3000):
		guard.hp = guard.max_hp
		biter.attack_cd = 0
		bw.events.clear()
		bw.try_attack(biter)
		for ev in bw.events:
			if ev["type"] == "block":
				blocked += 1
			elif ev["type"] == "hit":
				landed += 1
	var rate: float = float(blocked) / float(maxi(1, blocked + landed))
	check(absf(rate - Combat.block_chance(guard)) < 0.03, "measured: %.3f of sure hits blocked, expected %.3f" % [rate, Combat.block_chance(guard)])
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
	k.player.level = 20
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
		# Owner (2026-11-30, docs/AI.md H3): warrior classes have spells too,
		# paid in health and stamina; mana goes with spells that cost mana.
		var mana_spells := 0
		for spell in Data.CLASSES[id]["spells"]:
			if Data.SPELLS[spell].has("mana"):
				mana_spells += 1
		check((hero.max_mana > 0) == (mana_spells > 0), "%s has mana exactly when it has a spell that costs mana" % id)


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
	# Every class, every race: every skill starts at 0.
	for class_id in Data.CLASSES:
		for race_id in Data.RACES:
			var fresh = new_char(class_id, race_id).player
			var all_zero := true
			for key in Data.SKILL_LABELS:
				if int(fresh.skills.get(key, -1)) != 0:
					all_zero = false
			check(all_zero and fresh.skills.size() == Data.SKILL_LABELS.size(), "a new %s %s has every skill at 0" % [race_id, class_id])
	var named = World.new(1, GameMap.new(10, 10))
	check(named.spawn_player(Vector2i(2, 2), "cleric", "elf", "  Maren  ").display_name == "Maren", "the chosen name is used")
	check(World.new(1, GameMap.new(10, 10)).spawn_player(Vector2i(2, 2), "cleric").display_name == "Cleric", "with no name the class is the name")
	var cleric = new_char("cleric")
	check(not cleric.try_cast(cleric.player, "greater_mend", cleric.player.pos), "greater mend is locked below level 4")
	cleric.player.level = 4
	cleric.player.hp = 1
	check(cleric.try_cast(cleric.player, "greater_mend", cleric.player.pos) and cleric.player.hp >= 50, "and heals a lot at level 4")
	check(Data.CLASSES.size() == 9 and Data.RACES.size() == 5, "nine classes (the Assassin joined) and five races")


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
	for i in range(80):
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
	shop.spawn_npc("carpenter", Vector2i(5, 6))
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
	# Checked early: a mage left alone kills a new character in about ten seconds.
	run(w, 100)
	check(p.alive and p.hp < p.max_hp, "a casting creature hurts the player from a distance")
	check(mage.pos == Vector2i(10, 5), "without having to walk up")
	check(p.skills["resistance"] > 0 or int(p.practice.get("resistance", 0)) > 0, "being hit by magic trains resistance")
	# Resistance and warded gear cut magic; armor does not.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var plain = new_char("warrior").player
	plain.skills["resistance"] = 0
	check(Combat.resist(rng, plain, 40) == 40, "with no resistance all of it lands")
	plain.skills["resistance"] = 100
	check(Combat.resist(rng, plain, 40) == 20, "full resistance halves it")
	plain.equipment["helmet"] = "warded_circlet"
	check(Combat.resist(rng, plain, 40) == 17, "warded gear removes its percentage on top")
	plain.equipment["armor"] = "plate_armor"
	check(Combat.resist(rng, plain, 40) == 17, "plate does nothing against magic")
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
			check(Data.CREATURE_SPELLS.has(n["casts"]) and Data.CREATURE_SPELLS[n["casts"]]["kind"] == "bolt", "%s casts a real creature spell" % id)
		for ability in n.get("abilities", []):
			check(Data.CREATURE_SPELLS.has(ability), "%s: its %s is a creature ability" % [id, ability])
		# IAO's rule of thumb: plain fights early, more tricks later.
		var count: int = n.get("abilities", []).size()
		if n.get("hostile", false):
			check((int(n["level"]) >= 5 or count == 0) and (int(n["level"]) >= 15 or count <= 1),
				"%s (level %d) has %d abilities: none below 5, at most one below 15" % [id, int(n["level"]), count])
		for qid in n.get("quests", []):
			check(Data.QUESTS.has(qid), "%s gives a real quest" % id)
		if n["hostile"]:
			check(int(n["min_hit"]) <= int(n["max_hit"]) and int(n["hp"]) > 0 and int(n["xp"]) > 0, "%s has sane numbers" % id)
	# Creature spells and character spells never share an id (owner's rule).
	for spell_id in Data.CREATURE_SPELLS:
		check(not Data.SPELLS.has(spell_id), "%s is a creature spell only" % spell_id)
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		if item.get("ranged", false):
			check(Data.ITEMS.has(item["ammo"]) and int(item["range"]) > 1, "%s has real ammunition and reach" % id)
	for id in Data.SHOP:
		check(Data.ITEMS.has(id), "the merchant sells a real item (%s)" % id)
	var seen := {}
	var maps: Dictionary = all_maps()
	for name in maps:
		for s in maps[name].spawns:
			seen[s["template"]] = true
	for id in Data.NPCS:
		# Event-only figures (the caravan) appear when their event starts.
		if Data.NPCS[id].get("event_only", false):
			continue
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
	var maps: Dictionary = all_maps()
	for name in maps:
		var m = maps[name]
		var clear := true
		for s in m.spawns:
			if m.exits.has(s["pos"]):
				clear = false
		check(clear, "no creature starts on an exit in %s" % name)


func test_levels_and_families() -> void:
	var w = new_char("warrior")
	var p = w.player
	for id in Data.NPCS:
		if Data.NPCS[id]["hostile"]:
			check(int(Data.NPCS[id].get("level", 0)) > 0 and str(Data.NPCS[id].get("family", "")) != "", "%s has a level and a family" % id)
	var wolf = w.spawn_npc("wolf", Vector2i(9, 9))
	check(wolf.level == int(Data.NPCS["wolf"]["level"]) and wolf.family == "beast" and not wolf.boss, "a creature carries its level and family")
	check(w.spawn_npc("bone_knight", Vector2i(11, 11)).boss, "the boss is marked as one")
	check(Combat.kill_xp(p, wolf) == wolf.xp_reward, "a creature gives its full experience")
	for level in [5, 10, 20, 40, 60]:
		p.level = level
		check(Combat.kill_xp(p, wolf) == wolf.xp_reward, "and still all of it at level %d" % level)
	# Progress slows because each level asks for more, not because kills pay less.
	var last := 0
	var rising := true
	for level in range(1, 40):
		if Combat.xp_for_level(level) <= last:
			rising = false
		last = Combat.xp_for_level(level)
	check(rising, "every level needs more experience than the one before")
	check(Combat.xp_for_level(10) > Combat.xp_for_level(1) * 10, "and the climb steepens (level 10 needs %d, level 1 needs %d)" % [Combat.xp_for_level(10), Combat.xp_for_level(1)])
	# Killing really moves the character's experience, at any level.
	var kw = open_world()
	var hero = kw.player
	hero.level = 30
	hero.newcomer = false
	var before: int = hero.xp
	kill_in_front(kw, "wolf")
	check(hero.xp - before >= int(Data.NPCS["wolf"]["xp"]) or hero.level > 30, "a kill adds experience even far above the creature's level (%d)" % (hero.xp - before))
	# The order of the world: tougher creatures are higher level.
	check(int(Data.NPCS["wolf"]["level"]) < int(Data.NPCS["bandit"]["level"]) and int(Data.NPCS["ghoul"]["level"]) < int(Data.NPCS["bone_knight"]["level"]), "levels rise with danger")


## All the experience a character has earned, across level-ups.
func total_xp(e) -> int:
	var total: int = e.xp
	for level in range(1, e.level):
		total += Combat.xp_for_level(level)
	return total


func test_bestiary() -> void:
	var w = open_world()
	var p = w.player
	check(p.bestiary.is_empty(), "the bestiary starts empty")
	var gold: int = p.gold
	var xp_total: int = p.xp
	kill_in_front(w, "wolf")
	check(p.bestiary.has("wolf") and p.bestiary["wolf"]["kills"] == 1, "a kill is written down")
	check(p.bestiary["wolf"]["fast"] and p.bestiary["wolf"]["clean"], "a quick, unhurt kill earns both feats")
	check(p.bestiary["wolf"]["rank"] == 0 and p.gold == gold, "one kill is not a rank")
	for i in range(8):
		kill_in_front(w, "wolf")
	check(p.bestiary["wolf"]["rank"] == 0 and not p.bestiary["wolf"]["spree"], "nine kills are not yet a mark nor a spree")
	kill_in_front(w, "wolf")
	check(p.bestiary["wolf"]["rank"] == 1, "ten kills reach the bronze mark (IAO's)")
	check(p.gold == gold + 5 * int(Data.NPCS["wolf"]["level"]), "which pays gold by the creature's level (%d)" % (p.gold - gold))
	check(p.bestiary["wolf"]["spree"], "ten kills within ten minutes are a spree")
	check(World.marks_for("wolf") == [10, 50, 250] and World.marks_for("greymane") == Data.BOSS_MARKS, "bosses have their own, lower marks")
	var bw = open_world()
	kill_in_front(bw, "greymane")
	check(bw.player.bestiary["greymane"]["rank"] == 1, "one kill of a boss is its bronze mark")
	check(not p.bestiary.has("bandit"), "other creatures are tracked separately")
	# Feats pay once: three feats on a wolf are three extra wolves' worth of experience.
	var w2 = open_world()
	var q = w2.player
	kill_in_front(w2, "wolf")
	var first: int = total_xp(q)
	var wolf_xp: int = int(Data.NPCS["wolf"]["xp"])
	check(first == wolf_xp * 3, "the first kill paid for itself and two feats (%d)" % first)
	kill_in_front(w2, "wolf")
	check(total_xp(q) == first + wolf_xp, "the second paid only for itself")
	# A slow, bloody kill earns no feat.
	var w3 = open_world()
	var r = w3.player
	r.heading = Vector2i(1, 0)
	var boar = w3.spawn_npc("boar", Vector2i(6, 5))
	r.max_hp = 1000000
	r.hp = r.max_hp
	boar.skills["melee"] = 500
	r.skills["melee"] = 100
	r.skills["evasion"] = 0
	w3.try_attack(r)
	run(w3, Data.FEAT_FAST_TICKS + 20)
	r.hp = r.max_hp
	boar.hp = 1
	for i in range(200):
		if not boar.alive:
			break
		r.hp = r.max_hp
		w3.try_attack(r)
		w3.step()
	check(not boar.alive and r.bestiary["boar"]["kills"] == 1, "the slow fight still counts as a kill")
	check(not r.bestiary["boar"]["fast"] and not r.bestiary["boar"]["clean"], "but earns neither the fast nor the clean feat")
	var text: String = JSON.stringify(w.save_state())
	var w4 = open_world()
	w4.load_state(JSON.parse_string(text))
	var back: Dictionary = w4.player.bestiary["wolf"]
	check(back["kills"] == 10 and back["rank"] == 1 and back["spree"] and typeof(back["kills"]) == TYPE_INT, "the bestiary is saved")
	check(Data.BESTIARY_TIERS.size() == 3 and Data.FEATS.size() == 3, "three ranks and three feats")


func test_item_tiers_and_traits() -> void:
	var w = new_char("warrior")
	var p = w.player
	w.add_item(p, "iron_sword")
	check(not w.equip(p, "iron_sword") and p.equipment["weapon"] == "rusty_sword", "better gear waits for the level it needs")
	check(p.inventory.get("iron_sword", 0) == 1, "and stays in the bag meanwhile")
	p.level = 4
	check(w.equip(p, "iron_sword"), "at that level it can be worn")
	var tiers := 0
	for id in Data.ITEMS:
		if Data.ITEMS[id].has("level"):
			tiers += 1
			# Gear, or a thrown weapon with a level to use it well.
			var leveled: bool = Data.ITEMS[id].has("slot") or Data.ITEMS[id].get("throw", false) or Data.ITEMS[id].get("mount", false) or Data.ITEMS[id].get("boat", false)
			check(leveled and int(Data.ITEMS[id]["level"]) > 1, "%s is gear (or a mount, boat, thrown weapon) with a real level" % id)
	check(tiers >= 10, "gear forms a ladder (%d tiered pieces)" % tiers)
	# Stabbing: only with a stabbing weapon, and far likelier for the classes trained in it.
	check(Combat.stab_chance(p) == 0.0, "a sword does not stab")
	p.equipment["weapon"] = "dagger"
	var plain: float = Combat.stab_chance(p)
	var rogue = new_char("rogue").player
	rogue.equipment["weapon"] = "dagger"
	# Stabbing is a trained skill now (PLAN 7.9): trained the same, the
	# rogue's aptitude makes it far likelier.
	p.skills["stabbing"] = 80
	rogue.skills["stabbing"] = 80
	plain = Combat.stab_chance(p)
	check(plain > 0.0 and Combat.stab_chance(rogue) > plain * 2.5, "trained the same, a rogue stabs far more often than a warrior")
	var rw = new_char("rogue")
	var thief = rw.player
	thief.equipment["weapon"] = "dagger"
	thief.skills["melee"] = 100
	var dummy = rw.spawn_npc("bone_knight", Vector2i(6, 5))
	dummy.skills["evasion"] = 0
	dummy.skills["melee"] = 0
	dummy.min_hit = 0
	dummy.max_hit = 0
	thief.heading = Vector2i(1, 0)
	thief.skills["stabbing"] = 60
	var stabs := 0
	for i in range(1200):
		thief.sta = thief.max_sta
		thief.hp = thief.max_hp
		rw.events.clear()
		rw.try_attack(thief)
		for ev in rw.events:
			if ev["type"] == "stab":
				stabs += 1
		rw.step()
	check(stabs >= 8, "stabs really happen in a long fight (%d)" % stabs)
	# Bane: a weapon made against a family hits it a quarter harder.
	var cw = new_char("cleric")
	var c = cw.player
	c.level = 5
	cw.add_item(c, "blessed_mace")
	check(cw.equip(c, "blessed_mace") and Combat.bane(c) == "undead", "the mace is made against the undead")
	var skeleton = cw.spawn_npc("skeleton", Vector2i(8, 8))
	var bandit = cw.spawn_npc("bandit", Vector2i(9, 9))
	for foe in [skeleton, bandit]:
		foe.skills["evasion"] = -500
		foe.armor = 0
	var rng := RandomNumberGenerator.new()
	var totals := {"undead": 0, "humanoid": 0}
	for foe in [skeleton, bandit]:
		rng.seed = 9
		for i in range(300):
			totals[foe.family] += maxi(0, Combat.roll_melee(rng, c, foe))
	check(totals["undead"] > totals["humanoid"] * 1.15, "it hits the undead harder than the living (%d vs %d)" % [totals["undead"], totals["humanoid"]])
	# Warded gear removes a percentage of magic.
	var mage = new_char("mage").player
	check(Combat.resist(rng, mage, 100) == 100, "no ward, no reduction")
	mage.equipment["armor"] = "mage_robe"
	mage.equipment["helmet"] = "warded_circlet"
	check(Combat.resist(rng, mage, 100) == 82, "robe and circlet together take eighteen percent")


func test_gladiator() -> void:
	var w = new_char("gladiator")
	var g = w.player
	var k = new_char("warrior").player
	check(g.attack_delay < k.attack_delay, "a gladiator swings faster than a warrior")
	var glad_mana := false
	for spell in Data.CLASSES["gladiator"]["spells"]:
		if Data.SPELLS[spell].has("mana"):
			glad_mana = true
	check(g.max_mana == 0 and not glad_mana, "and has no magic")
	check(g.equipment.get("weapon", "") == "leather_wraps" and Combat.is_unarmed(g), "it starts fighting unarmed, in leather wraps")
	check(int(g.skills["brawling"]) == 0 and int(k.skills["brawling"]) == 0, "like every class it starts with Brawling at 0")
	# The warrior is the sturdier of the two (targets in docs/PLAN.md and tools/compare_classes.gd).
	check(k.max_hp >= g.max_hp * 1.2, "the warrior has more health")
	k.skills["evasion"] = 40
	g.skills["evasion"] = 40
	check(Combat.evasion_power(k) > Combat.evasion_power(g), "and, trained the same, dodges better")
	check(Combat.body_defense(k).y > Combat.body_defense(g).y, "and starts better armored, with a shield")
	w.add_item(g, "plate_armor")
	w.add_item(g, "tower_shield")
	w.add_item(g, "twin_blades")
	g.level = 20
	check(not w.equip(g, "plate_armor") and not w.equip(g, "tower_shield"), "it cannot wear heavy plate or a tower shield")
	check(not w.equip(g, "twin_blades"), "and twin blades are a rogue's weapon now")
	w.add_item(g, "dagger")
	check(w.equip(g, "dagger") and not Combat.is_unarmed(g), "it may still pick up a dagger")
	var gladiator_stab: float = Combat.stab_chance(g)
	g.class_id = "rogue"
	var rogue_stab: float = Combat.stab_chance(g)
	g.class_id = "gladiator"
	check(Combat.paralyse_chance(g) == 0.0 and gladiator_stab < rogue_stab, "but then it neither paralyses nor stabs well")
	# Swing rate measured, not assumed: count swings over the same time.
	var counts := {}
	for id in ["gladiator", "warrior"]:
		var cw = new_char(id)
		var c = cw.player
		var swings := 0
		for i in range(240):
			c.sta = c.max_sta
			if cw.try_attack(c):
				swings += 1
			cw.step()
		counts[id] = swings
	check(counts["gladiator"] > counts["warrior"], "over the same time it gets more swings in (%d vs %d)" % [counts["gladiator"], counts["warrior"]])


## A creature that stands still, cannot dodge, and will not die or fight back.
func dummy_for(w, at: Vector2i):
	var dummy = w.spawn_npc("skeleton", at)
	dummy.max_hp = 10000000
	dummy.hp = dummy.max_hp
	dummy.skills["evasion"] = -500
	dummy.aggro_range = 0
	dummy.move_delay = 0
	return dummy


## Swings unarmed at a dummy and returns {"hits", "paralyses"}. The dummy's
## effects are cleared before each swing so every hit gets a fair chance.
func swing_at_dummy(class_id: String, brawling: int, swings: int) -> Dictionary:
	var w = new_char(class_id)
	var g = w.player
	var dummy = dummy_for(w, Vector2i(6, 5))
	g.heading = Vector2i(1, 0)
	var hits := 0
	var paralyses := 0
	for i in range(swings):
		g.skills["brawling"] = brawling
		g.sta = g.max_sta
		g.attack_cd = 0
		dummy.effects.clear()
		w.events.clear()
		w.try_attack(g)
		for ev in w.events:
			if ev["type"] == "hit":
				hits += 1
			elif ev["type"] == "effect" and ev["effect"] == "paralysed":
				paralyses += 1
	return {"hits": hits, "paralyses": paralyses}


func test_brawling() -> void:
	var w = new_char("gladiator")
	var g = w.player
	g.level = 20
	check(Combat.is_unarmed(g), "knuckles count as fighting unarmed")
	g.equipment.erase("weapon")
	check(Combat.is_unarmed(g), "so do bare hands")
	w.add_item(g, "iron_sword")
	g.equipment["weapon"] = "iron_sword"
	check(not Combat.is_unarmed(g), "a sword does not")
	check(not Combat.is_unarmed(w.spawn_npc("wolf", Vector2i(10, 10))), "creatures are never 'unarmed' in this sense")
	for id in Data.ITEMS:
		if Data.ITEMS[id].get("knuckles", false):
			check(Data.ITEMS[id]["slot"] == "weapon" and Data.ITEMS[id]["look"] == "knuckles", "%s is worn in the hand and drawn as knuckles" % id)
	# Attack power comes from Brawling when unarmed, from Weapons otherwise.
	g.skills["brawling"] = 100
	g.skills["melee"] = 0
	var armed: float = Combat.attack_power(g)
	g.equipment["weapon"] = "leather_wraps"
	check(Combat.attack_power(g) > armed + 100.0, "unarmed, Brawling drives attack power (%d vs %d)" % [int(Combat.attack_power(g)), int(armed)])
	var warrior = new_char("warrior").player
	warrior.level = 20
	warrior.equipment = {"weapon": "leather_wraps"}
	warrior.skills["brawling"] = 100
	check(Combat.attack_power(warrior) < Combat.attack_power(g), "a class not trained for it gets less from the same Brawling")
	check(Combat.attack_max(warrior) < Combat.attack_max(g), "and hits softer with the same knuckles")
	# The gladiator's fists grow with level; everyone else's stay the same.
	var young = new_char("gladiator").player
	check(Combat.fist_range(young) == Vector2i(1, 2), "a new gladiator's fists roll 1 to 2")
	check(Combat.fist_range(g) == Vector2i(3, 6), "a level 20 gladiator's roll 3 to 6")
	check(Combat.fist_range(warrior) == Vector2i(Combat.FIST_MIN, Combat.FIST_MAX), "a warrior's fists do not grow")
	check(Combat.weapon_range(young) == Combat.fist_range(young) + Vector2i(1, 2), "knuckles add their own roll to the fists")
	# Training follows the way of fighting.
	var tw = new_char("gladiator")
	var tg = tw.player
	dummy_for(tw, Vector2i(6, 5))
	tg.heading = Vector2i(1, 0)
	for i in range(300):
		tg.sta = tg.max_sta
		tg.attack_cd = 0
		tw.try_attack(tg)
	check(int(tg.skills["brawling"]) > 0 and int(tg.skills["melee"]) == 0, "unarmed swings train Brawling, not Weapons (%d, %d)" % [int(tg.skills["brawling"]), int(tg.skills["melee"])])
	tg.level = 20
	tw.add_item(tg, "dagger")
	tw.equip(tg, "dagger")
	var brawl: int = int(tg.skills["brawling"])
	for i in range(300):
		tg.sta = tg.max_sta
		tg.attack_cd = 0
		tw.try_attack(tg)
	check(int(tg.skills["melee"]) > 0 and int(tg.skills["brawling"]) == brawl, "a dagger trains Weapons instead")
	# The chance to paralyse, by the formula and by measurement.
	var c = new_char("gladiator").player
	for pair in [[0, 0.05], [50, 0.15], [100, 0.25], [150, 0.25]]:
		c.skills["brawling"] = pair[0]
		check(is_equal_approx(Combat.paralyse_chance(c), pair[1]), "at Brawling %d the chance is %d%%" % [pair[0], int(pair[1] * 100)])
	check(Combat.paralyse_chance(warrior) == 0.0, "a warrior's fists never paralyse")
	# Level adds a little on top of the skill.
	c.skills["brawling"] = 0
	c.level = 11
	check(is_equal_approx(Combat.paralyse_chance(c), 0.07), "ten levels add two points (%.3f)" % Combat.paralyse_chance(c))
	c.skills["brawling"] = 50
	c.level = 20
	check(is_equal_approx(Combat.paralyse_chance(c), 0.188), "Brawling 50 at level 20 gives 18.8%% (%.3f)" % Combat.paralyse_chance(c))
	check(Combat.paralyse_chance(c) - 0.15 < 0.15 - 0.05, "and the skill still matters more than the level")
	c.skills["brawling"] = 100
	c.level = 100
	check(is_equal_approx(Combat.paralyse_chance(c), Data.PARALYSE_CAP), "it never passes the cap")
	c.level = 1
	for pair in [[0, 0.05, 0.02], [100, 0.25, 0.035]]:
		var r: Dictionary = swing_at_dummy("gladiator", pair[0], 3000)
		var rate: float = float(r["paralyses"]) / float(maxi(1, r["hits"]))
		check(r["hits"] > 2000 and absf(rate - pair[1]) < pair[2], "measured at Brawling %d: %.3f of %d hits paralysed" % [pair[0], rate, r["hits"]])
	var none: Dictionary = swing_at_dummy("warrior", 100, 1500)
	check(none["hits"] > 1000 and none["paralyses"] == 0, "a warrior fighting unarmed never paralyses (%d hits)" % none["hits"])


func test_effects() -> void:
	for id in Data.EFFECTS:
		for action in Data.EFFECTS[id]["blocks"]:
			check(["move", "attack", "cast", "shoot", "gather"].has(action), "%s blocks a real action" % id)
	# A paralysed creature next to the player neither strikes nor walks.
	var w = new_char("warrior")
	var p = w.player
	p.skills["evasion"] = 0
	var wolf = w.spawn_npc("wolf", Vector2i(6, 5))
	wolf.skills["melee"] = 500
	w.events.clear()
	check(w.apply_effect(wolf, "paralysed", 60), "a creature can be paralysed")
	check(w.events.any(func(ev): return ev["type"] == "effect" and ev["effect"] == "paralysed"), "and the world says so")
	run(w, 59)
	check(p.hp == p.max_hp and wolf.pos == Vector2i(6, 5), "for three seconds it neither bites nor moves")
	check(w.has_effect(wolf, "paralysed"), "it is still paralysed on the last tick")
	w.events.clear()
	run(w, 1)
	check(not w.has_effect(wolf, "paralysed") and w.has_effect(wolf, "steadied"), "then it wears off and the creature is steadied")
	check(w.events.any(func(ev): return ev["type"] == "effect_end"), "the end is announced too")
	check(not w.apply_effect(wolf, "paralysed", 60), "a steadied creature cannot be paralysed again at once")
	run(w, 80)
	check(p.hp < p.max_hp, "freed, it bites again")
	check(not w.has_effect(wolf, "steadied") and w.apply_effect(wolf, "paralysed", 60), "once steadiness wears off it can be paralysed again")
	check(not w.apply_effect(wolf, "paralysed", 10) and int(wolf.effects["paralysed"]) == 60, "a shorter paralysis does not cut a longer one short")
	check(not w.apply_effect(wolf, "dizzy", 60), "an unknown effect is refused")
	# A paralysed creature further away does not chase.
	var cw = new_char("warrior")
	var far = cw.spawn_npc("wolf", Vector2i(9, 5))
	cw.apply_effect(far, "paralysed", 60)
	run(cw, 55)
	check(far.pos == Vector2i(9, 5), "a paralysed creature does not chase")
	# Bosses resist.
	var boss = cw.spawn_npc("bone_knight", Vector2i(2, 12))
	check(boss.control <= Data.BOSS_EFFECT_SHARE and cw.apply_effect(boss, "paralysed", 60) and int(boss.effects["paralysed"]) == int(60 * boss.control),
		"a boss shakes paralysis off in half the time or less (%.1f)" % boss.control)
	# A paralysed character can do nothing.
	var kw = new_char("cleric")
	var k = kw.player
	kw.map.set_tile(Vector2i(5, 6), Tiles.TREE)
	kw.add_item(k, "hatchet")
	var foe = kw.spawn_npc("bandit", Vector2i(6, 5))
	foe.aggro_range = 0
	check(kw.apply_effect(k, "paralysed", 100), "a character can be paralysed")
	check(not kw.try_move(k, Vector2i(-1, 0)) and k.pos == Vector2i(5, 5), "it cannot move")
	k.heading = Vector2i(1, 0)
	check(not kw.try_attack(k) and foe.hp == foe.max_hp, "or attack")
	check(not kw.try_cast(k, "spark", foe.pos) and k.mana == k.max_mana, "or cast")
	k.heading = Vector2i(0, 1)
	check(not kw.try_gather(k) and not k.inventory.has("wood"), "or work")
	var hw = new_char("hunter")
	var target = hw.spawn_npc("boar", Vector2i(8, 5))
	target.aggro_range = 0
	hw.apply_effect(hw.player, "paralysed", 100)
	check(not hw.try_shoot(hw.player, target.pos) and int(hw.player.inventory["arrow"]) == 80, "or shoot")
	var text: String = JSON.stringify(kw.save_state())
	var kw2 = new_char("cleric")
	kw2.load_state(JSON.parse_string(text))
	check(int(kw2.player.effects.get("paralysed", 0)) == 100 and typeof(kw2.player.effects["paralysed"]) == TYPE_INT, "effects are saved")
	# Death clears effects.
	w.apply_effect(wolf, "paralysed", 60)
	wolf.hp = 1
	p.heading = Vector2i(1, 0)
	p.skills["melee"] = 500
	wolf.skills["evasion"] = -500
	for i in range(40):
		if not wolf.alive:
			break
		p.attack_cd = 0
		p.sta = p.max_sta
		w.try_attack(p)
	check(not wolf.alive and wolf.effects.is_empty(), "a creature that dies loses its effects",
		"alive %s, effects %s, at %s, tile holds %s" % [wolf.alive, wolf.effects, wolf.pos, w.entity_at(wolf.pos)])
	run(w, World.NPC_RESPAWN_TICKS + 5)
	check(wolf.alive and wolf.effects.is_empty(), "and comes back without them")


func test_skill_caps() -> void:
	var w = new_char("warrior")
	var p = w.player
	check(p.skill_base["melee"] == 0 and p.skill_base["mining"] == 0, "every skill starts, and is recorded, at 0")
	# Every skill's cap rises 100 / MAX_LEVEL = 2 a level, to 100 at the top.
	check(Data.MAX_LEVEL == 50, "the highest level is 50")
	for pair in [[1, 2], [10, 20], [25, 50], [49, 98], [50, 100], [70, 100]]:
		p.level = pair[0]
		check(Combat.skill_cap(p, "mining") == pair[1] and Combat.skill_cap(p, "melee") == pair[1],
			"every skill's cap at level %d is %d (%d)" % [pair[0], pair[1], Combat.skill_cap(p, "mining")])
	check(Combat.skill_cap(w.spawn_npc("wolf", Vector2i(10, 10)), "melee") == Combat.SKILL_CAP, "creatures have no cap")
	# Practice: the cap stops it, a higher level lets it go on.
	var rng := RandomNumberGenerator.new()
	p.level = 1
	p.skills["mining"] = 0
	for i in range(2000):
		Combat.try_raise(rng, p, "mining")
	check(p.skills["mining"] == 2, "at level 1 Mining stops at 2 however much it is used (%d)" % p.skills["mining"])
	p.level = 5
	for i in range(2000):
		Combat.try_raise(rng, p, "mining")
	check(p.skills["mining"] == 10, "at level 5 it can go on to 10 (%d)" % p.skills["mining"])
	p.skills["melee"] = 90
	p.level = 1
	check(not Combat.try_raise(rng, p, "melee") and p.skills["melee"] == 90, "a skill already above its cap is kept but does not rise")
	# Levels stop at the maximum.
	var top = new_char("gladiator").player
	top.newcomer = false
	for i in range(80):
		Combat.grant_xp(top, Combat.xp_for_level(top.level))
	check(top.level == Data.MAX_LEVEL and top.xp == 0, "no level beyond %d (reached %d)" % [Data.MAX_LEVEL, top.level])
	var hp_at_top: int = top.max_hp
	Combat.grant_xp(top, 1000000)
	check(top.level == Data.MAX_LEVEL and top.max_hp == hp_at_top, "and more experience changes nothing there")
	# Resistance grows mainly with the skill, slightly with level.
	var r = new_char("mage").player
	check(Combat.resist_share(r) == 0.0, "no Resistance at level 1 resists nothing")
	r.level = 21
	check(is_equal_approx(Combat.resist_share(r), 0.04), "twenty levels resist 4%% on their own (%.3f)" % Combat.resist_share(r))
	r.skills["resistance"] = 100
	check(is_equal_approx(Combat.resist_share(r), 0.54), "Resistance 100 at level 21 resists 54%% (%.3f)" % Combat.resist_share(r))
	r.level = 200
	check(is_equal_approx(Combat.resist_share(r), Data.RESIST_CAP), "never more than the cap")
	# Saves keep starting values and practice; saves from before caps still load.
	p.level = 10
	p.practice["fishing"] = 123
	var text: String = JSON.stringify(w.save_state())
	var w2 = new_char("cleric")
	w2.load_state(JSON.parse_string(text))
	check(w2.player.skill_base["melee"] == 0 and w2.player.practice.get("fishing", 0) == 123 and typeof(w2.player.practice["fishing"]) == TYPE_INT,
		"starting values and practice are saved")
	var old: Dictionary = JSON.parse_string(text)
	old["player"].erase("skill_base")
	var w3 = new_char("cleric")
	w3.load_state(old)
	check(w3.player.skill_base["mining"] == int(w3.player.skills["mining"]), "an older save takes its current skills as the start")


func test_practice() -> void:
	var w = new_char("warrior")
	var p = w.player
	p.level = 50
	var rng := RandomNumberGenerator.new()
	check(Combat.practice_needed(0) == 200 and Combat.practice_needed(1) == 210 and Combat.practice_needed(50) == 2293, "a point costs 200, then 5%% more each (50 costs %d)" % Combat.practice_needed(50))
	# Four successes buy the first point; ten failures do too.
	for i in range(3):
		check(not Combat.try_raise(rng, p, "melee", true), "success %d of 4 earns practice but no point yet" % (i + 1))
	check(Combat.try_raise(rng, p, "melee", true) and p.skills["melee"] == 1, "the fourth success buys the first point")
	check(int(p.practice["melee"]) == 0, "and the practice spent is gone")
	var fails := 0
	while not Combat.try_raise(rng, p, "evasion", false):
		fails += 1
	check(fails == 9 and p.skills["evasion"] == 1, "ten failures buy the first point too (%d before it)" % fails)
	check(int(p.practice["evasion"]) == 0, "with nothing left over")
	# Practice carries over: a point bought with more than needed keeps the rest.
	p.practice["magic"] = 190
	check(Combat.try_raise(rng, p, "magic", true) and int(p.practice["magic"]) == 40, "practice left over carries to the next point")
	# Creatures never train.
	var wolf = w.spawn_npc("wolf", Vector2i(10, 10))
	check(not Combat.try_raise(rng, wolf, "melee") and wolf.practice.is_empty(), "creatures do not practise")
	# In the world: swinging trains the weapon skill, being swung at trains Tactics.
	var fw = new_char("warrior")
	var fighter = fw.player
	fighter.level = 50
	var foe = fw.spawn_npc("bandit", Vector2i(6, 5))
	foe.hp = 1000000
	foe.max_hp = 1000000
	fighter.heading = Vector2i(1, 0)
	for i in range(800):
		fighter.attack_cd = 0
		fighter.sta = fighter.max_sta
		fighter.hp = fighter.max_hp
		fw.try_attack(fighter)
		fw.step()
	check(fighter.skills["melee"] > 0 and fighter.skills["evasion"] > 0, "fighting trains Weapons and being attacked trains Tactics (%d, %d)" % [fighter.skills["melee"], fighter.skills["evasion"]])
	# Shields train on blows that land on the shield, so use an even fight.
	var sw = new_char("warrior")
	var holder = sw.player
	holder.level = 5
	var biter = sw.spawn_npc("bandit", Vector2i(6, 5))
	for i in range(800):
		holder.hp = holder.max_hp
		holder.skills["evasion"] = 0
		sw.step()
	check(holder.skills["defense"] > 0, "holding a shield while hit trains Shields (%d, practice %d)" % [holder.skills["defense"], int(holder.practice.get("defense", 0))])
	check(fighter.skills["archery"] == 0 and fighter.skills["magic"] == 0, "and nothing that was not used")


func test_exploration() -> void:
	var m = GameMap.new(60, 40)
	var w = World.new(1, m)
	var p = w.spawn_player(Vector2i(5, 5))
	check(w.is_explored(Vector2i(5, 5)) and w.is_explored(Vector2i(5 + Data.SIGHT, 5 + Data.SIGHT)), "what is in sight at the start is known")
	check(not w.is_explored(Vector2i(5 + Data.SIGHT + 1, 5)) and not w.is_explored(Vector2i(50, 30)), "what is out of sight is not")
	check(not w.is_explored(Vector2i(-1, 0)) and not w.is_explored(Vector2i(60, 0)), "nothing outside the map is ever known")
	var before: float = w.explored_share()
	check(before > 0.0 and before < 0.2, "a new character has seen a small part of the map (%.3f)" % before)
	for i in range(12):
		w.try_move(p, Vector2i(1, 0))
		run(w, p.move_delay)
	check(p.pos.x == 17 and w.is_explored(Vector2i(17 + Data.SIGHT, 5)), "walking reveals the map ahead")
	check(w.explored_share() > before, "and the known share grows")
	check(w.is_explored(Vector2i(5, 5)), "what was seen stays known after walking away")
	check(w.reveal() == 0, "standing still reveals nothing new")
	var share: float = w.explored_share()
	var text: String = JSON.stringify(w.save_state())
	var w2 = World.new(1, GameMap.new(60, 40))
	w2.spawn_player(Vector2i(5, 5))
	w2.load_state(JSON.parse_string(text))
	check(is_equal_approx(w2.explored_share(), share) and w2.is_explored(Vector2i(17 + Data.SIGHT, 5)), "the explored map is saved")
	# Each map keeps its own record.
	var lw = linked_world()
	var field_share: float = lw.explored_share()
	lw.travel("cave", Vector2i(3, 3))
	check(lw.explored.has("cave") and lw.explored.has("overworld"), "each map has its own record")
	check(lw.explored_share() != field_share or lw.map.name == "cave", "and its own share")
	lw.travel("overworld", Vector2i(10, 10))
	check(is_equal_approx(lw.explored_share(), field_share) or lw.explored_share() > field_share, "coming back finds the old map still known")
	# A save from a differently sized map is ignored rather than trusted.
	var w3 = World.new(1, GameMap.new(20, 20))
	w3.spawn_player(Vector2i(5, 5))
	w3.load_state(JSON.parse_string(text))
	check(w3.explored["overworld"].size() == 400, "a record of the wrong size is thrown away")


func test_quick_slots() -> void:
	var w = new_char("cleric")
	var p = w.player
	check(p.hotbar.size() == Data.HOTBAR_SLOTS, "there are ten quick slots")
	check(p.hotbar[0] == {"kind": "item", "id": "red_potion"} and p.hotbar[1] == {"kind": "item", "id": "blue_potion"}, "the first two start with the potions")
	var k = new_char("warrior").player
	check(k.hotbar[0].get("id", "") == "red_potion" and k.hotbar[1].is_empty(), "a class with no blue potions leaves that slot empty")
	check(w.first_free_hot(p) == 2, "the next free slot is the third")
	check(w.set_hot(p, 5, "spell", "spark") and p.hotbar[5] == {"kind": "spell", "id": "spark"}, "a known spell can be put on a slot")
	check(not w.set_hot(p, 6, "spell", "firebolt") and p.hotbar[6].is_empty(), "a spell the class does not know is refused")
	check(not w.set_hot(p, 6, "item", "no_such_thing") and not w.set_hot(p, 6, "dance", "spark"), "nonsense is refused")
	check(not w.set_hot(p, 10, "item", "red_potion") and not w.set_hot(p, -1, "item", "red_potion"), "there is no eleventh slot")
	check(w.set_hot(p, 7, "item", "red_potion") and p.hotbar[0].is_empty() and p.hotbar[7]["id"] == "red_potion", "putting something on a new slot moves it")
	check(w.clear_hot(p, 5) and p.hotbar[5].is_empty() and not w.clear_hot(p, 5), "a slot can be emptied once")
	w.set_hot(p, 3, "spell", "mend")
	var text: String = JSON.stringify(w.save_state())
	var w2 = new_char("cleric")
	w2.load_state(JSON.parse_string(text))
	var q = w2.player
	check(q.hotbar.size() == Data.HOTBAR_SLOTS and q.hotbar[7] == {"kind": "item", "id": "red_potion"} and q.hotbar[3] == {"kind": "spell", "id": "mend"} and q.hotbar[0].is_empty(), "quick slots are saved exactly")
	# An old save with no quick slots still loads with ten.
	var old: Dictionary = JSON.parse_string(text)
	old["player"].erase("hotbar")
	var w3 = new_char("cleric")
	w3.load_state(old)
	check(w3.player.hotbar.size() == Data.HOTBAR_SLOTS, "a save from before quick slots existed still gets ten")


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
	gold = p.gold
	w.talk(p)
	check(p.quests["wolves"]["state"] == "done", "a finished quest is handed in")
	check(p.gold == gold + 40 and (p.xp != xp or p.level != level), "the reward is paid")
	check(not p.quests.has("pack"), "the next quest is not taken automatically")
	w.talk(p)
	check(p.quests.has("pack") and p.quests["pack"]["state"] == "active", "talking again offers the next quest")
	kill_in_front(w, "greymane")
	p.heading = Vector2i(0, -1)
	w.talk(p)
	check(p.quests["pack"]["state"] == "done", "Greymane's quest is handed in")
	# "Iron and fire" is a visit, handed in to the smith; mark it done here.
	p.quests["smithy"] = {"state": "done", "progress": 1}
	w.talk(p)
	check(p.quests.has("bandits") and p.quests["bandits"]["state"] == "active", "then the bandits")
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
	check(not w.craft(p, "iron_sword"), "no forging away from the smith")
	w.spawn_npc("smith", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	check(not w.craft(p, "wooden_shield"), "a wooden shield is the carpenter's work now (PLAN 7.3)")
	check(w.craft(p, "iron_sword"), "a sword is forged")
	check(p.inventory["wood"] == 9 and p.inventory["iron_ore"] == 26 and p.inventory["iron_sword"] == 1, "materials are consumed")
	check(int(p.practice.get("smithing", 0)) == Data.PRACTICE_SUCCESS and p.skills["smithing"] == 0, "each piece forged is practice toward Smithing")
	check(not w.craft(p, "steel_sword") and not p.inventory.has("steel_sword"), "advanced pieces need skill")
	check(p.inventory["iron_ore"] == 26, "a refused craft costs nothing")
	p.skills["smithing"] = 10
	check(w.craft(p, "steel_sword") and p.inventory["iron_ore"] == 16 and p.inventory["wood"] == 7, "with skill it works")
	p.inventory["wood"] = 0
	check(not w.craft(p, "iron_sword"), "missing materials stop the craft")
	check(not w.craft(p, "red_potion"), "only known recipes can be forged")
	p.level = 20
	check(w.equip(p, "steel_sword") and Combat.weapon_range(p) == Vector2i(6, 10), "forged gear can be worn")
	for id in Data.RECIPES:
		check(Data.ITEMS.has(id), "recipe %s makes a real item" % id)
		for need in Data.RECIPES[id]["needs"]:
			check(Data.ITEMS.has(need), "recipe %s uses a real material" % id)
	for qid in Data.QUESTS:
		var q: Dictionary = Data.QUESTS[qid]
		check(Data.NPCS.has(q["target"]) if q["kind"] in ["kill", "visit"] else Data.ITEMS.has(q["target"]), "quest %s has a real target" % qid)
		check(str(q.get("hint", "")) != "", "quest %s has a line for the quest card" % qid)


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
	m.exits[Vector2i(4, 4)] = {"to": "crypt", "at": Vector2i(7, 8), "kind": "entrance"}
	var copy = MapLoader.from_dict(JSON.parse_string(JSON.stringify(MapLoader.to_dict(m))))
	check(copy.width == m.width and copy.height == m.height, "size survives a round trip")
	check(copy.cells == m.cells, "every tile survives a round trip")
	check(copy.safe_rect == m.safe_rect and copy.spawn == m.spawn, "town and spawn survive")
	check(copy.spawns.size() == m.spawns.size() and copy.spawns[3]["pos"] == m.spawns[3]["pos"], "creature spawns survive")
	check(copy.exits[Vector2i(4, 4)]["to"] == "crypt" and copy.exits[Vector2i(4, 4)]["at"] == Vector2i(7, 8), "exits survive")
	check(copy.name == m.name and copy.title == m.title, "names survive")
	check(copy.kind == "area" and copy.levels == m.levels and copy.town == m.town and copy.grid == m.grid and copy.biome == m.biome,
		"kind, levels, town, grid and biome survive")
	check(copy.exits[Vector2i(4, 4)]["kind"] == "entrance", "the kind of a way out survives")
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
	# The rest of the world runs on (Phase M): the field's wolf lives its
	# life without the player, and does not hunt a player who is elsewhere.
	var wolf_pos: Vector2i = field_wolf.pos
	field_wolf.hp = 1
	# The cave's skeleton may come for the player meanwhile; this is about the field.
	p.max_hp = 1000000
	p.hp = p.max_hp
	var hp_before: int = p.hp - 100000
	run(w, 2000)
	check(field_wolf.pos != wolf_pos, "maps the player is not on keep running (the wolf wandered)")
	check(field_wolf.hp > 1, "and it healed meanwhile")
	check(p.alive and p.zone == "cave" and p.hp >= hp_before, "while the player in the cave lived on there")
	# Clear the cave's skeleton out of the way, and stand back on the stairs.
	for id in w.entities.keys():
		if w.entities[id] != p:
			w.occupancy.erase(w.entities[id].pos)
			w.entities.erase(id)
	w.occupancy.erase(p.pos)
	p.pos = Vector2i(3, 3)
	w.occupancy[p.pos] = p.id
	run(w, p.move_delay)
	w.try_move(p, Vector2i(1, 0))
	run(w, p.move_delay)
	w.try_move(p, Vector2i(-1, 0))
	check(p.zone == "overworld" and p.pos == Vector2i(10, 10), "walking back onto the exit returns (%s %s alive %s)" % [p.zone, p.pos, p.alive])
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
	check(p.ghost and p.zone == "cave" and not w.occupancy.has(p.pos) or w.occupancy.get(p.pos, -1) != p.id, "a ghost stays where it fell, taking up no tile")
	check(w.zones["cave"]["ground"].has(Vector2i(8, 9)), "the dropped bag stays in the cave")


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
	for dungeon_id in WorldSpec.DUNGEONS:
		var floors: Array = WorldSpec.DUNGEONS[dungeon_id]["floors"]
		for n in range(1, floors.size() + 1):
			for seed_value in [1, 2, 99]:
				var m = DungeonGen.generate(seed_value, dungeon_id, n)
				var label: String = "%s floor %d, seed %d" % [dungeon_id, n, seed_value]
				var reach: Dictionary = MapGen.reachable(m, m.spawn)
				check(m.get_tile(m.spawn) == Tiles.STAIRS_UP and m.kind == "floor" and m.floor == n, "%s: entered on its stairs up" % label)
				var last: bool = n == floors.size()
				if last:
					var bosses := 0
					for s2 in m.spawns:
						if s2["template"] == floors[n - 1]["boss"]:
							bosses += 1
					check(bosses == 1 and not m.has_meta("down"), "%s: the last floor has the boss and no way down" % label)
				else:
					check(m.has_meta("down") and m.get_tile(m.get_meta("down")) == Tiles.STAIRS and reach.has(m.get_meta("down")), "%s: stairs down, reachable" % label)
				var ok := true
				for s2 in m.spawns:
					if not reach.has(s2["pos"]):
						ok = false
				check(ok and m.spawns.size() >= 6, "%s: every creature can be reached (%d)" % [label, m.spawns.size()])
				var open := 0
				for tile in m.cells:
					# Walkable tiles (a mine's rock faces are solid).
					if not Tiles.blocks(tile):
						open += 1
				check(reach.size() == open, "%s: no sealed-off rooms" % label)


## Every map in the shipped world, by name, loaded from maps/.
func all_maps() -> Dictionary:
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var maps := {}
	for name in index["maps"]:
		maps[str(name)] = MapLoader.load_file("res://maps/%s.json" % name)
	return maps


## The shipped world, loaded the way the game loads it.
func shipped_world(class_id: String = "warrior"):
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(7, first)
	w.spawn_player(first.spawn, class_id)
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	return w


func test_world() -> void:
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var maps: Dictionary = all_maps()
	check(index["start"] == WorldSpec.START and maps.has(WorldSpec.START), "the world starts in %s" % WorldSpec.START)
	check(index["areas"].size() == WorldSpec.AREAS.size() and index["dungeons"].size() >= 2, "every area and dungeon is in the index")
	for name in maps:
		check(maps[name] != null, "%s loads" % name)
	var start = maps[WorldSpec.START]
	check(start.town != "" and start.is_safe(start.spawn), "the start has a town and you begin inside it")
	for name in maps:
		var m = maps[name]
		# At sea "reachable" and "open" mean by ship, on the water.
		var reach: Dictionary = MapGen.reachable_water(m, m.spawn) if m.biome == "sea" else MapGen.reachable(m, m.spawn)
		# Every way out can be walked (or sailed) to, and leads somewhere real and open.
		for at in m.exits:
			var e: Dictionary = m.exits[at]
			var there = maps.get(e["to"])
			check(reach.has(at), "%s: its %s at %s can be reached" % [name, e["kind"], at])
			var open_there: bool = there != null and (there.get_tile(e["at"]) == Tiles.WATER if there.biome == "sea" else not there.is_blocked(e["at"]))
			check(open_there, "%s: its %s leads to an open tile in %s" % [name, e["kind"], e["to"]])
			if there != null:
				# And there is a way straight back near where you arrive.
				var back := false
				for at2 in there.exits:
					if there.exits[at2]["to"] == name and World.distance(at2, e["at"]) <= 1:
						back = true
				check(back, "%s -> %s: a way back next to where you arrive" % [name, e["to"]])
		# Creatures sit inside the map's level band; towns are safe and hold their folk.
		var in_band := true
		var hostile := 0
		for s2 in m.spawns:
			if s2["template"] == "adventurer":
				continue
			var n: Dictionary = Data.NPCS[s2["template"]]
			if n["hostile"]:
				hostile += 1
				if int(n["level"]) < m.levels.x or int(n["level"]) > m.levels.y:
					in_band = false
					print("    out of band: %s (level %d) in %s %s" % [s2["template"], int(n["level"]), name, m.levels])
				if m.is_safe(s2["pos"]):
					in_band = false
		check(in_band and hostile > 0, "%s: %d creatures, all inside levels %d-%d and outside any town" % [name, hostile, m.levels.x, m.levels.y])
		if m.kind == "area":
			check((m.town != "") == (m.safe_rect.size.x > 0), "%s: a safe zone exactly when it has a town" % name)
	# Areas next to each other on the grid are joined by a gate both ways.
	for id in WorldSpec.AREAS:
		for side in WorldSpec.neighbours(id):
			var other: String = WorldSpec.neighbours(id)[side]
			var joined := false
			for at in maps[id].exits:
				if maps[id].exits[at]["to"] == other and maps[id].exits[at]["kind"] == "gate":
					joined = true
			check(joined, "%s has a gate %s to %s" % [id, side, other])
			# IAO-style open edges: most of the shared edge can be crossed,
			# the same number of crossings each way, and never at a corner.
			var here_count := 0
			var corner := false
			for at in maps[id].exits:
				if maps[id].exits[at]["to"] == other and maps[id].exits[at]["kind"] == "gate":
					here_count += 1
					var along: int = at.x if side in ["north", "south"] else at.y
					if along < MapGen.EDGE_CORNER or along >= 96 - MapGen.EDGE_CORNER:
						corner = true
			var back_count := 0
			for at in maps[other].exits:
				if maps[other].exits[at]["to"] == id and maps[other].exits[at]["kind"] == "gate":
					back_count += 1
			check(here_count >= 48 and here_count == back_count and not corner,
				"%s -> %s: an open edge, %d crossings each way, none at a corner" % [id, other, here_count])
	# Dungeons: the entrance is in its area, floors go down in order and
	# each floor's band starts above the one before.
	for d in index["dungeons"]:
		var area = maps[d["entrance"]]
		var entered := false
		for at in area.exits:
			if area.exits[at]["kind"] == "entrance" and area.exits[at]["to"] == d["floors"][0]:
				entered = true
		check(entered, "%s is entered from %s" % [d["id"], d["entrance"]])
		for k in range(1, d["floors"].size()):
			var above = maps[d["floors"][k - 1]]
			var below = maps[d["floors"][k]]
			check(below.levels.x > above.levels.x, "%s: floor %d is harder than floor %d" % [d["id"], k + 1, k])
			var down := false
			for at in above.exits:
				if above.exits[at]["kind"] == "down" and above.exits[at]["to"] == below.name:
					down = true
			check(down, "%s: stairs down from floor %d to %d" % [d["id"], k, k + 1])
	# The Isle's hub, Valemoor, offers more than one way forward, each a
	# different band.
	var bands := {}
	for side in WorldSpec.neighbours("valemoor"):
		var a: Array = WorldSpec.AREAS[WorldSpec.neighbours("valemoor")[side]]["levels"]
		bands["%d-%d" % [a[0], a[1]]] = true
	check(WorldSpec.neighbours("valemoor").size() >= 3 and bands.size() >= 2, "Valemoor has several ways forward of different difficulty")


func test_home_town() -> void:
	var w = shipped_world()
	var p = w.player
	check(p.home_zone == "" and w.start_zone == WorldSpec.START, "a new character wakes in the start town")
	# Walk into Thornhold's town: it becomes home.
	var thorn = w.zones["thornhold"]["map"]
	w.travel("thornhold", thorn.safe_rect.position + Vector2i(thorn.safe_rect.size.x / 2, thorn.safe_rect.size.y - 1) + Vector2i(0, 1))
	var inside: Vector2i = p.pos + Vector2i(0, -1)
	check(thorn.is_safe(inside) and not w.map.is_blocked(inside), "there is a way into Thornhold's town")
	run(w, p.move_delay)
	check(w.try_move(p, Vector2i(0, -1)) and thorn.is_safe(p.pos), "the character walks in")
	check(p.home_zone == "thornhold", "and Thornhold is now home")
	# Die in a dungeon: wake in Thornhold, not in the start town.
	w.travel("old_cellars_1", w.zones["old_cellars_1"]["map"].spawn)
	p.hp = 1
	p.skills["evasion"] = 0
	var foe = w.spawn_npc("giant_rat", w.map.spawn + Vector2i(1, 0))
	if foe == null or w.map.is_blocked(foe.pos):
		foe = w.spawn_npc("giant_rat", w._free_near(w.map.spawn + Vector2i(2, 0)))
	foe.skills["melee"] = 500
	for i in range(600):
		if not p.alive:
			break
		w.step()
	check(not p.alive, "the character dies in the cellars")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive and p.zone == "thornhold" and w.map.is_safe(p.pos), "and wakes in Thornhold (%s)" % p.zone)
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.home_zone == "thornhold", "home is saved")


func test_visited() -> void:
	var w = shipped_world()
	check(w.visited.keys() == [WorldSpec.START], "a new character has seen only the start")
	w.events.clear()
	w.travel("greywood", Vector2i(2, 48))
	var said: Array = w.events.filter(func(ev): return ev["type"] == "travel")
	check(said.size() == 1 and said[0]["first"] and said[0]["zone"] == "greywood", "the first visit is announced as such")
	check(w.visited.has("greywood"), "travelling records the visit")
	w.travel(WorldSpec.START, Vector2i(93, 48))
	w.events.clear()
	w.travel("greywood", Vector2i(2, 48))
	check(not w.events.filter(func(ev): return ev["type"] == "travel")[0]["first"], "a second visit is not")
	w.travel("old_cellars_1", w.zones["old_cellars_1"]["map"].spawn)
	check(World.place_name(w.map) == "the Old Cellars, floor 1", "a floor is named with its number")
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.visited.has("greywood") and w2.visited.has("old_cellars_1") and w2.visited.has(WorldSpec.START), "visits are saved")


## docs/CREATURES.md 3.2: each creature ability does what its row says.
func test_creature_abilities() -> void:
	var w = open_world()
	var p = w.player
	p.max_hp = 100000
	p.hp = p.max_hp
	# Venom: poisoned, a bite every second, then it ends.
	var adder = w.spawn_npc("adder", Vector2i(12, 12))
	check(w.apply_effect(p, "poisoned", 100, 4, adder) and int(p.effect_power["poisoned"]) == 4, "venom poisons with its power")
	w.events.clear()
	run(w, World.TICKS_PER_SECOND * 3)
	var bites: Array = w.events.filter(func(ev): return ev["type"] == "hit" and ev["on_player"])
	check(bites.size() == 3 and bites.all(func(ev): return int(ev["amount"]) == 4), "poison bites 4 a second, three times in 3 seconds (%d bites)" % bites.size())
	run(w, 100)
	check(not p.effects.has("poisoned") and not p.effect_power.has("poisoned"), "and wears off")
	# Rend stacks twice, no more.
	var bandit = w.spawn_npc("bandit", Vector2i(14, 14))
	for i in range(4):
		w.apply_effect(p, "bleeding", 80, 3, bandit, 2)
	check(int(p.effect_power["bleeding"]) == 6, "rending stacks to twice its power (%d)" % int(p.effect_power["bleeding"]))
	p.effects.clear()
	p.effect_power.clear()
	# Slowed: longer cooldowns after moving and swinging.
	w.apply_effect(p, "slowed", 100)
	run(w, p.move_delay + 2)
	w.try_move(p, Vector2i(0, 1))
	check(p.move_cd == int(round(p.move_delay * 1.5)), "slowed: a step takes half as long again (%d)" % p.move_cd)
	p.effects.clear()
	# Root: no walking, but still fighting.
	w.apply_effect(p, "rooted", 60)
	run(w, p.move_delay + 2)
	var at: Vector2i = p.pos
	check(not w.try_move(p, Vector2i(1, 0)) and p.pos == at, "rooted: cannot walk")
	check(w.try_attack(p), "but can still swing")
	p.effects.clear()
	# Stone and dread.
	w.apply_effect(p, "stone", 40)
	check(not w.try_attack(p) and not w.try_move(p, Vector2i(1, 0)), "stone: nothing at all")
	p.effects.clear()
	run(w, 20)
	w.apply_effect(p, "dread", 40)
	check(not w.try_attack(p), "dread: no attacking")
	run(w, p.move_delay + 2)
	check(w.try_move(p, Vector2i(0, 1)), "but walking away is fine")
	p.effects.clear()
	# Fury below half health, once a life.
	var mane = w.spawn_npc("greymane", Vector2i(3, 3))
	mane.hp = mane.max_hp / 2 - 1
	w._use_abilities(mane, p)
	check(mane.effects.has("fury"), "below half health Greymane flies into a fury")
	var swing_cd: float = mane.attack_delay * w._cooldown_scale(mane, true)
	check(swing_cd < mane.attack_delay, "and swings faster")
	mane.effects.clear()
	w._use_abilities(mane, p)
	check(not mane.effects.has("fury"), "only once a life")
	# Charge: in a straight line, stops next to you, knocks you back, dazes.
	var cw = open_world()
	var q = cw.player
	q.max_hp = 100000
	q.hp = q.max_hp
	var boar = cw.spawn_npc("boar", Vector2i(9, 5))
	check(cw._use_abilities(boar, q), "a boar in line charges")
	check(boar.pos == Vector2i(5, 5) and q.pos == Vector2i(4, 5), "it knocks you back a tile and takes your place (boar %s, you %s)" % [boar.pos, q.pos])
	check(q.effects.has("dazed"), "and dazes you")
	check(not cw._use_abilities(boar, q), "then it waits for its cooldown")
	# Stone gaze: a warning, then stone if still in sight.
	var gw = open_world()
	var r = gw.player
	var looker = gw.spawn_npc("adder", Vector2i(8, 5))
	looker.abilities = ["stone_gaze"]
	gw.events.clear()
	check(gw._use_abilities(looker, r) and gw.events.filter(func(ev): return ev["type"] == "ability").size() == 1, "the gaze is announced before it lands")
	check(not r.effects.has("stone"), "nothing happens at once")
	gw.tick += int(Data.CREATURE_SPELLS["stone_gaze"]["warn"])
	gw._use_abilities(looker, r)
	check(r.effects.has("stone"), "then you turn to stone")
	r.effects.clear()
	looker.ability_ready.clear()
	gw._use_abilities(looker, r)
	gw.map.set_tile(Vector2i(6, 5), Tiles.WALL)
	gw.tick += int(Data.CREATURE_SPELLS["stone_gaze"]["warn"])
	gw._use_abilities(looker, r)
	check(not r.effects.has("stone"), "breaking line of sight in time saves you")
	# Control share and shrug.
	var sw = open_world()
	var tough = sw.spawn_npc("wolf", Vector2i(9, 9))
	tough.control = 0.4
	sw.apply_effect(tough, "paralysed", 60)
	check(int(tough.effects["paralysed"]) == 24, "a 0.4-control creature is paralysed for 40% of the time")
	tough.effects.clear()
	tough.shrug = 0.8
	var took := 0
	for i in range(200):
		tough.effects.clear()
		if sw.apply_effect(tough, "rooted", 30):
			took += 1
	check(took > 20 and took < 60, "one that shrugs 80%% of the time takes about one in five (%d of 200)" % took)
	# Creatures and characters keep to their own spells.
	var mw = new_char("mage")
	var caster = mw.spawn_npc("hedge_mage", Vector2i(9, 9))
	check(not mw.try_cast(mw.player, "hex", caster.pos), "a character cannot cast a creature spell")
	check(not mw.try_cast(caster, "spark", mw.player.pos), "a creature cannot cast a character spell")
	# Ward takes a flat amount off each spell.
	caster.ward = 1000
	var before: int = caster.hp
	mw.player.mana = 1000
	mw.try_cast(mw.player, "spark", caster.pos)
	check(caster.hp == before - 1 or caster.hp == before, "a ward of 1000 leaves a spell at its minimum (%d)" % (before - caster.hp))


## Puts the character next to a person of this kind in the current zone,
## facing them. Returns whether one was found.
func face_npc(w, template: String) -> bool:
	var p = w.player
	for id in w.entities:
		var n = w.entities[id]
		if n.kind == "npc" and n.template == template and n.alive:
			for d in World.DIRS:
				if w.is_walkable(n.pos - d):
					w.occupancy.erase(p.pos)
					p.pos = n.pos - d
					w.occupancy[p.pos] = p.id
					p.heading = d
					return true
	return false


## Moves the character to open ground outside any town, with room east of
## it for kill_in_front, and out of reach of the zone's own creatures (a
## wanderer that comes to fight would take the tile kill_in_front uses;
## since A3 the dice that move wanderers differ). Failing that, the first
## open ground.
func step_outside(w) -> void:
	var p = w.player
	var first := Vector2i(-1, -1)
	for y in range(4, w.map.height - 4):
		for x in range(4, w.map.width - 4):
			var t := Vector2i(x, y)
			if w.is_walkable(t) and w.is_walkable(t + Vector2i(1, 0)) and not w.map.is_safe(t) and not w.map.is_safe(t + Vector2i(1, 0)) \
					and not w.map.exits.has(t) and not w.map.exits.has(t + Vector2i(1, 0)):
				if first.x < 0:
					first = t
				if _wild_near(w, t, 16):
					continue
				_put_player(w, t)
				return
	if first.x >= 0:
		_put_player(w, first)


func _put_player(w, t: Vector2i) -> void:
	w.occupancy.erase(w.player.pos)
	w.player.pos = t
	w.occupancy[t] = w.player.id


func _wild_near(w, at: Vector2i, radius: int) -> bool:
	for id in w.entities:
		var c = w.entities[id]
		if c.alive and c.kind == "npc" and c.hostile and w.distance(c.pos, at) <= radius:
			return true
	return false


## The Isle's tutorial (docs/WORLD.md 2.1): the quests run in order from
## Old Corrin to the harbour master, the card's goal points the way, and
## the experience brings a newcomer close to the level 15 cap.
func test_tutorial() -> void:
	var w = shipped_world()
	var p = w.player
	p.max_hp = 100000
	p.hp = p.max_hp
	check(face_npc(w, "castaway_elder") and w.talk(p) and p.quests.has("shore"), "Old Corrin, at the camp, gives the first quest")
	check(w.tracked_quest(p) == "shore", "the card follows it")
	var goal: Dictionary = w.quest_goal(p, "shore")
	check(goal.get("zone", "") == "wreck_beach" and w.entity_at(goal["pos"]) != null and w.entity_at(goal["pos"]).template == "shore_crab",
		"and points at a shore crab on the beach")
	step_outside(w)
	for i in range(5):
		kill_in_front(w, "shore_crab")
	goal = w.quest_goal(p, "shore")
	check(w.entity_at(goal.get("pos", Vector2i(-1, -1))) != null and w.entity_at(goal["pos"]).template == "castaway_elder", "done: the card points back to Corrin")
	face_npc(w, "castaway_elder")
	w.talk(p)
	w.talk(p)
	check(p.quests["shore"]["state"] == "done" and w.tracked_quest(p) == "to_valemoor", "then sends the character south")
	goal = w.quest_goal(p, "to_valemoor")
	check(goal.get("zone", "") == "valemoor", "the warden is in Valemoor")
	var way: Vector2i = w.way_toward("valemoor")
	check(way.x >= 0 and w.map.exits.has(way) and w.map.exits[way]["to"] == "valemoor" and w.map.get_tile(way) == Tiles.ROAD,
		"and the card points at the road out there (%s)" % way)
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	face_npc(w, "warden")
	w.talk(p)
	check(p.quests["to_valemoor"]["state"] == "done" and not p.quests.has("wolves"), "the warden takes the visit, and nothing more at once")
	var order: Array = []
	var steps := {"wolves": "wolf", "pack": "greymane", "bandits": "bandit", "brood": "broodmother"}
	for i in range(12):
		face_npc(w, "warden")
		w.talk(p)
		var qid: String = w.tracked_quest(p)
		if qid == "" or order.has(qid):
			continue
		order.append(qid)
		var q: Dictionary = Data.QUESTS[qid]
		if q["kind"] == "kill":
			step_outside(w)
			for k in range(int(q["count"])):
				kill_in_front(w, q["target"])
		elif q["kind"] == "visit":
			check(face_npc(w, q["target"]) and w.talk(p) and p.quests[qid]["state"] == "done", "%s is handed in to the %s" % [qid, q["target"]])
			if q["target"] == "smith":
				# The smith's own quest: mine the ore, bring it.
				face_npc(w, "smith")
				w.talk(p)
				p.inventory["iron_ore"] = 4
				face_npc(w, "smith")
				w.talk(p)
		if qid == "set_sail":
			break
	check(order == ["wolves", "pack", "smithy", "bandits", "brood", "set_sail"], "the warden's quests run in order (%s)" % str(order))
	check(p.level >= 13 and p.level <= Data.ISLE_LEVEL_CAP, "the tutorial and its kills bring a newcomer to level %d (13 to %d expected)" % [p.level, Data.ISLE_LEVEL_CAP])


## The Mainland's towns (docs/WORLD.md 2.2-2.4) and the lynx's pounce.
func test_mainland() -> void:
	var w = shipped_world()
	var p = w.player
	var sides := {}
	for name in w.zones:
		var m = w.zones[name]["map"]
		if m.landmass == "mainland" and m.town != "":
			sides[m.town] = m.side
	check(sides.get("Thornhold", "") == "concord" and sides.get("Saltmere", "") == "concord"
		and sides.get("Eldergrove", "") == "free" and sides.get("Duskwater", "") == "free", "the four towns and their sides (%s)" % str(sides))
	# The healer in Thornhold mends for gold.
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	check(face_npc(w, "healer"), "Thornhold has a healer")
	p.hp = p.max_hp - 40
	p.gold = 100
	w.apply_effect(p, "poisoned", 100, 3)
	var price: int = World.heal_price(p)
	check(price == 20 and w.talk(p) and p.hp == p.max_hp and p.gold == 80 and not p.effects.has("poisoned"),
		"40 health and a poison mended for 20 gold (%d)" % price)
	p.hp = p.max_hp - 40
	p.gold = 5
	w.talk(p)
	check(p.hp == p.max_hp - 40 and p.gold == 5, "not without the gold")
	# Each town has its own shop list.
	check(w.shop_list().has("plate_armor") and not Data.SHOP.has("plate_armor"), "Thornhold's merchant sells plate, Valemoor's does not")
	check(face_npc(w, "merchant"), "Thornhold has a merchant")
	p.gold = 100000
	check(not w.try_buy(p, "fishing_rod"), "and will not sell what is not on its list")
	check(w.try_buy(p, "steel_sword"), "but sells what is")
	# A newcomer of the Ember Host sails for Cinderfall and lands in town.
	var u = shipped_world()
	u.player.side = "host"
	u.travel("valemoor", u.zones["valemoor"]["map"].spawn)
	face_npc(u, "harbour_master")
	u.talk(u.player)
	check(u.answer_harbour("cinderfall") and u.player.zone == "cinderfall" and u.map.is_safe(u.player.pos) and u.player.side == "host",
		"a newcomer of the Host lands in Cinderfall, safe in town (%s)" % u.player.zone)
	# Pounce: a lynx two to three tiles away in a line leaps next to you, and
	# its next blow cannot be blocked.
	var lw = open_world()
	var q = lw.player
	var lynx = lw.spawn_npc("lynx", Vector2i(8, 5))
	check(lw._use_abilities(lynx, q) and lynx.pos == Vector2i(6, 5) and lynx.sure_blow, "the lynx pounces next to you")
	check(not lw._use_abilities(lynx, q), "then waits for its cooldown")


## docs/FACTIONS.md 2-3 and 5.1: who fights whom, the law in towns, and
## faction points.
func test_faction_law() -> void:
	# A citizen of the Concord in Thornhold: the guards are friends.
	var w = shipped_world()
	var p = w.player
	p.side = "concord"
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	var guard = null
	for id in w.entities:
		if w.entities[id].template == "concord_guard":
			guard = w.entities[id]
	check(guard != null and not w.hostile_to(guard, p) and not w._can_harm(p, guard), "a Concord citizen and the guards leave each other be")
	check(not w.enemy_town(p) and w.serves(p), "and the town serves them")
	# An Unsworn in Thornhold: an enemy town.
	var u = shipped_world()
	var q = u.player
	q.side = "unsworn"
	q.max_hp = 100000
	q.hp = q.max_hp
	var home_before: String = q.home_zone
	u.travel("thornhold", u.zones["thornhold"]["map"].spawn)
	check(u.enemy_town(q) and not u.serves(q), "Thornhold will not serve an Unsworn")
	check(face_npc(u, "merchant") and not u.try_buy(q, "red_potion"), "its merchant refuses to sell")
	var g2 = null
	for id in u.entities:
		if u.entities[id].template == "concord_guard":
			g2 = u.entities[id]
	check(u.hostile_to(g2, q) and u._can_harm(q, g2), "its guards and the Unsworn are enemies")
	# Put the Unsworn next to a guard, inside the town: the guard attacks.
	u.occupancy.erase(q.pos)
	q.pos = u._free_near(g2.pos + Vector2i(1, 0))
	u.occupancy[q.pos] = q.id
	var hp: int = q.hp
	run(u, 200)
	check(q.hp < hp, "a guard fights an enemy even inside its own town")
	q.pos = u.map.spawn
	u.try_move(q, Vector2i(0, 1))
	check(q.home_zone == home_before, "an enemy town never becomes home")
	# A free town: nobody fights.
	var f = shipped_world()
	var r = f.player
	r.side = "unsworn"
	f.travel("elderwood", f.zones["elderwood"]["map"].spawn)
	var patrol = f.spawn_npc("concord_patrol", f.map.spawn + Vector2i(1, 0))
	check(f.peaceful(patrol, r) and not f.enemy_town(r), "in a free town even enemies keep the peace")
	# Faction points.
	var k = open_world()
	var hero = k.player
	hero.side = "host"
	hero.level = 15
	hero.newcomer = false
	kill_in_front(k, "concord_patrol")
	check(int(hero.points.get("host", 0)) == 16, "one of the Host earns 10 + level/3 for a Concord patrol (%d)" % int(hero.points.get("host", 0)))
	hero.level = 30
	kill_in_front(k, "concord_patrol")
	check(int(hero.points.get("host", 0)) == 16, "nothing for one more than five levels below")
	# Striking your own takes safe mode off, and makes a renegade (FACTIONS 11).
	hero.level = 26
	kill_in_front(k, "ember_raider")
	check(int(hero.points.get("host", 0)) == 16 and hero.side == "host", "with safe mode on, it will not strike its own")
	hero.safe_mode = false
	kill_in_front(k, "ember_raider")
	check(hero.side == "unsworn" and hero.former_side == "host" and int(hero.points.get("host", 0)) == 16 and int(hero.points.get("renegade", 0)) > 0,
		"safe mode off, striking its own makes it a renegade; the Host wallet stays behind (%s)" % str(hero.points))
	var c = open_world()
	var cit = c.player
	cit.side = "concord"
	cit.level = 26
	cit.newcomer = false
	check(c._can_harm(cit, c.spawn_npc("ember_raider", Vector2i(12, 12))) and not c._can_harm(cit, c.spawn_npc("concord_patrol", Vector2i(14, 14))),
		"a Concord citizen may strike the Host, never the Concord")
	kill_in_front(c, "ember_raider")
	check(int(cit.points.get("concord", 0)) == 18, "and earns points in the Concord's wallet (%d)" % int(cit.points.get("concord", 0)))
	var text: String = JSON.stringify(c.save_state())
	var c2 = open_world()
	c2.load_state(JSON.parse_string(text))
	check(int(c2.player.points.get("concord", 0)) == 18, "points are saved")


## docs/FACTIONS.md 6: renouncing the Concord and the pardon back.
## Renegades and safe mode (FACTIONS 11): nobody buys their way out; you
## turn renegade by striking your own with safe mode off, and come back by
## the pardon of the faction you left.
func test_change_sides() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	p.level = 30
	p.points = {"concord": 1000}
	w.travel("elderwood", w.zones["elderwood"]["map"].spawn)
	check(face_npc(w, "free_speaker"), "Eldergrove has a Free Speaker")
	w.talk(p)
	check(w.question().is_empty() and p.side == "concord", "the Free Speaker sells no way out")
	# Out in the field, a Concord patrol in front.
	var k = open_world()
	var h = k.player
	h.side = "concord"
	h.level = 30
	h.newcomer = false
	h.points = {"concord": 1000}
	h.army = "dawn_guard"
	h.rank = 3
	var patrol = k.spawn_npc("concord_patrol", h.pos + Vector2i(1, 0))
	h.heading = Vector2i(1, 0)
	h.attack_cd = 0
	k.try_attack(h)
	check(patrol.hp == patrol.max_hp and h.side == "concord" and h.safe_mode, "with safe mode on, nobody strikes their own")
	k.toggle_safe_mode(h)
	check(not h.safe_mode, "P turns safe mode off")
	for i in range(40):
		h.attack_cd = 0
		h.sta = h.max_sta
		k.try_attack(h)
		if h.side == "unsworn":
			break
	check(h.side == "unsworn" and h.former_side == "concord" and h.army == "" and int(h.points["concord"]) == 1000,
		"striking its own makes a renegade: out of the army, the Concord wallet left as it was")
	check(k.hostile_to(patrol, h) and k.enemies(patrol, h), "and the Concord's soldiers now fight it")
	# Killing soldiers of the faction left lengthens the pardon.
	h.concord_kills = 0
	h.level = 18
	kill_in_front(k, "concord_patrol")
	check(h.concord_kills == 1 and World.pardon_wait(h) == Data.PARDON_TICKS + Data.PARDON_PER_KILL, "each soldier of the faction left that it kills adds to the wait")
	# The pardon in Thornhold, for a renegade of the Concord.
	p.side = "unsworn"
	p.former_side = "concord"
	p.pardon_left = -1
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	check(face_npc(w, "pardoner"), "Thornhold has the Dawn Shrine")
	w.talk(p)
	check(w.question().get("speaker", "") == "Keeper", "the keeper offers the pardon")
	w.answer("yes")
	check(p.pardon_left == Data.PARDON_TICKS, "asking starts the wait (%d)" % p.pardon_left)
	w.talk(p)
	check(w.question()["options"][0][0] == "pay", "while waiting, paying to hasten it is offered")
	w.answer("later")
	p.pardon_left = 3
	run(w, 3)
	check(p.pardon_left == 0, "the wait runs with play time")
	w.talk(p)
	check(p.side == "concord" and p.home_zone == "thornhold" and p.former_side == "" and int(p.points["concord"]) == 1000,
		"then the pardon: back to the Concord, Thornhold home, its wallet waiting")
	# A renegade of the Host asks in Cinderfall, not here.
	p.side = "unsworn"
	p.former_side = "host"
	p.pardon_left = -1
	w.talk(p)
	check(w.question().is_empty() and p.side == "unsworn", "the Dawn Shrine does not pardon a renegade of the Host")
	w.travel("cinderfall", w.zones["cinderfall"]["map"].spawn)
	check(face_npc(w, "ember_confessor"), "Cinderfall has its Ember Confessor")
	w.talk(p)
	check(w.question().get("speaker", "") == "Keeper", "who offers the Host's pardon")
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.former_side == "host" and w2.player.side == "unsworn", "being a renegade is saved")


## The north (docs/WORLD.md Phase E): snow ground, Rimeholt, and the frost
## creatures' tricks.
func test_north() -> void:
	var w = shipped_world()
	var fm = w.zones["frostmarch"]["map"]
	var snow := 0
	var grass := 0
	var pines := 0
	for y in range(fm.height):
		for x in range(fm.width):
			match fm.get_tile(Vector2i(x, y)):
				Tiles.SNOW: snow += 1
				Tiles.GRASS: grass += 1
				Tiles.PINE: pines += 1
	check(snow > 2000 and grass == 0 and pines > 50, "Frostmarch lies under snow among pines (%d snow, %d grass, %d pines)" % [snow, grass, pines])
	check(fm.town == "Rimeholt" and fm.side == "free", "with Rimeholt, a free town")
	check(Tiles.blocks(Tiles.PINE) and Tiles.blocks_sight(Tiles.PINE) and not Tiles.blocks(Tiles.SNOW), "pines block like trees, snow is open ground")
	check(World.GATHER.has(Tiles.PINE), "and pines can be felled for wood")
	# A snow troll heals itself.
	var t = open_world()
	var troll = t.spawn_npc("snow_troll", Vector2i(15, 15))
	troll.hp = 10
	run(t, World.TICKS_PER_SECOND * 3)
	check(troll.hp >= 10 + 3 * troll.regen, "a snow troll regenerates %d a second (%d)" % [troll.regen, troll.hp])
	# A frost bolt can chill.
	var b = open_world()
	var q = b.player
	q.max_hp = 100000
	q.hp = q.max_hp
	var wisp = b.spawn_npc("frost_wisp", Vector2i(9, 5))
	var chilled := false
	for i in range(20):
		wisp.cast_cd = 0
		q.effects.clear()
		b.try_cast(wisp, "frost_bolt", q.pos)
		if q.effects.has("slowed"):
			chilled = true
	check(chilled, "a frost wisp's bolt can slow you")
	# Frost rain: marked first, then strikes the patch, less far from its centre.
	var r = open_world()
	var hero = r.player
	hero.max_hp = 100000
	hero.hp = hero.max_hp
	var wyvern = r.spawn_npc("ice_wyvern", Vector2i(9, 5))
	check(r._use_abilities(wyvern, hero) and r.marked_ground().size() == 1, "the wyvern marks the ground first")
	var before: int = hero.hp
	check(r.marked_ground()[0]["centre"] == hero.pos and r.marked_ground()[0]["radius"] == 2, "a 5x5 patch round where you stood")
	r.tick += int(Data.CREATURE_SPELLS["frost_rain"]["warn"])
	r._use_abilities(wyvern, hero)
	check(hero.hp < before and hero.effects.has("slowed") and r.marked_ground().is_empty(), "then the rain falls on you and slows you")
	# Stepping out of the patch in time avoids it.
	wyvern.ability_ready.clear()
	hero.effects.clear()
	r._use_abilities(wyvern, hero)
	r.occupancy.erase(hero.pos)
	hero.pos += Vector2i(0, 3)
	r.occupancy[hero.pos] = hero.id
	before = hero.hp
	r.tick += int(Data.CREATURE_SPELLS["frost_rain"]["warn"])
	r._use_abilities(wyvern, hero)
	check(hero.hp == before and not hero.effects.has("slowed"), "stepping out of the marked patch in time avoids it")


## The south and the endgame (docs/WORLD.md Phase F).
func test_south() -> void:
	var w = shipped_world()
	var tiles := {}
	for zone in ["ashen_dunes", "cinderfall"]:
		var m = w.zones[zone]["map"]
		var counts := {}
		for y in range(m.height):
			for x in range(m.width):
				var t: int = m.get_tile(Vector2i(x, y))
				counts[t] = int(counts.get(t, 0)) + 1
		tiles[zone] = counts
	check(int(tiles["ashen_dunes"].get(Tiles.SAND, 0)) > 3000 and int(tiles["ashen_dunes"].get(Tiles.GRASS, 0)) == 0, "the Ashen Dunes are sand")
	check(int(tiles["cinderfall"].get(Tiles.ASH, 0)) > 3000 and int(tiles["cinderfall"].get(Tiles.LAVA, 0)) > 0 and int(tiles["cinderfall"].get(Tiles.WATER, 0)) == 0,
		"Cinderfall is ash, with lava for water")
	check(Tiles.blocks(Tiles.LAVA) and not Tiles.blocks_sight(Tiles.LAVA), "lava blocks walking, not sight")
	var cf = w.zones["cinderfall"]["map"]
	check(cf.town == "Cinderfall" and cf.side == "host", "Cinderfall is the Ember Host's town")
	# The Host's town turns away a Concord citizen and serves an Unsworn.
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	w.travel("cinderfall", cf.spawn)
	check(w.enemy_town(p) and not w.serves(p), "Cinderfall refuses a follower of the Concord")
	p.side = "host"
	check(not w.enemy_town(p) and w.serves(p), "and serves its own")
	p.side = "unsworn"
	check(w.enemy_town(p) and not w.serves(p), "but not a renegade")
	# The Black Isles: a third landmass, by ship.
	check(w.zones["black_isles"]["map"].landmass == "black_isles" and w.zones["black_isles"]["map"].town == "Gallowsport", "the Black Isles and Gallowsport")
	w.travel("saltmere", w.zones["saltmere"]["map"].spawn)
	face_npc(w, "harbour_master")
	w.talk(p)
	var dest: Array = w.question().get("options", []).map(func(o): return o[0])
	check(dest.has("valemoor") and dest.has("black_isles"), "Saltmere's harbour master asks where to (%s)" % str(dest))
	p.gold += 1000
	check(w.answer("black_isles") and p.zone == "black_isles", "and sails to the Black Isles, ticket paid")
	# Burning, from a salamander's blow or a fire bolt.
	var b = open_world()
	var q = b.player
	q.max_hp = 100000
	q.hp = q.max_hp
	var imp = b.spawn_npc("fire_imp", Vector2i(9, 5))
	var burned := false
	for i in range(30):
		imp.cast_cd = 0
		q.effects.clear()
		b.try_cast(imp, "fire_bolt", q.pos)
		if q.effects.has("burning") and int(q.effect_power.get("burning", 0)) == 6:
			burned = true
	check(burned, "a fire imp's bolt can set you burning, 6 a second")
	# A captain rallies his crew.
	var c = open_world()
	var cap = c.spawn_npc("corsair_captain", Vector2i(10, 10))
	var mate = c.spawn_npc("cutthroat", Vector2i(12, 10))
	var far = c.spawn_npc("cutthroat", Vector2i(19, 19))
	c._use_abilities(cap, c.player)
	check(mate.effects.has("fury") and not far.effects.has("fury") and not cap.effects.has("fury"), "the captain rallies the crew near him, not himself")
	# A siren's song draws you in.
	var sw = open_world()
	var hero = sw.player
	var siren = sw.spawn_npc("siren", Vector2i(10, 5))
	var start: Vector2i = hero.pos
	check(sw._use_abilities(siren, hero) and hero.pos == start + Vector2i(2, 0) and hero.effects.has("dazed"), "a siren's song pulls you two steps toward her (%s)" % hero.pos)
	# The basilisk carries the stone gaze.
	check(Data.NPCS["basilisk"]["abilities"].has("stone_gaze"), "the basilisk turns to stone with a look")


## docs/FACTIONS.md 5: the Dawn Guard and the Ember Host.
func test_armies() -> void:
	var w = shipped_world("warrior")
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	p.points = {"concord": 2000}
	p.level = 44
	p.quests["crypt"] = {"state": "done", "progress": 1}
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	check(face_npc(w, "marshal") and w.talk(p) and w.question().is_empty(), "below level 45 the Marshal turns you away")
	p.level = 45
	w.talk(p)
	check(w.question().get("text", "").contains("Sworn Blade"), "at 45 with 2000 points he offers a place, as Sworn Blade")
	var xp_before: int = total_xp(p)
	check(w.answer("yes") and p.army == "dawn_guard" and p.rank == 1, "joined the Dawn Guard at rank 1")
	check(World.army_title(p) == "Sworn Blade of the Dawn Guard", "titled %s" % World.army_title(p))
	check(int(p.inventory.get("dawn_sword_1", 0)) == 1 and int(p.inventory.get("dawn_plate_1", 0)) == 1, "with the sword and plate of the first tier")
	check(total_xp(p) >= xp_before + Data.JOIN_XP, "and the joining experience")
	check(w.equip(p, "dawn_sword_1") and w.equip(p, "dawn_plate_1"), "a member can wear them")
	# Promotion: one rank per talk, with gear at rank 4.
	p.points["concord"] = World.points_for_rank("dawn_guard", 5)
	face_npc(w, "marshal")
	w.talk(p)
	w.answer("promote")
	check(p.rank == 2, "asking for promotion gives one rank, not all at once")
	for r in range(2):
		w.talk(p)
		w.answer("promote")
	check(p.rank == 4 and int(p.inventory.get("dawn_sword_2", 0)) == 1, "at rank 4 the second-tier sword comes")
	check(not p.equipment.values().has("dawn_sword_1") and int(p.inventory.get("dawn_sword_1", 0)) == 0, "and replaces the first")
	w.talk(p)
	w.answer("promote")
	w.talk(p)
	check(not w.answer("promote") and p.rank == 5, "no rank beyond the points")
	# Faction gear is not lost on death, nor worn by outsiders.
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn)
	w._kill(p, p)
	check(p.equipment.values().has("dawn_plate_1") and int(p.inventory.get("dawn_sword_2", 0)) == 1, "faction gear stays on death")
	w.resurrect(p)
	var other = shipped_world("warrior").player
	other.level = 50
	other.inventory["dawn_sword_1"] = 1
	check(not Combat.army_allows(other, "dawn_sword_1"), "an outsider cannot wear it")
	# Leaving the Dawn Guard is free; the gear stays but comes off.
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	face_npc(w, "marshal")
	p.gold = 10
	w.talk(p)
	check(w.answer("leave") and p.army == "" and p.side == "concord" and p.gold == 10, "leaving the Dawn Guard is free; still a citizen")
	check(not p.equipment.values().has("dawn_plate_1") and int(p.inventory.get("dawn_plate_1", 0)) == 1, "the gear comes off and stays in the bag")
	check(not w.equip(p, "dawn_plate_1"), "and cannot be worn outside the army")
	var xp_rejoin: int = total_xp(p)
	w.talk(p)
	w.answer("yes")
	check(p.army == "dawn_guard" and total_xp(p) == xp_rejoin, "rejoining gives no joining experience twice (%d)" % (total_xp(p) - xp_rejoin))
	# The Ember Host's army: the Host faction, level 45, 2000 points (FACTIONS 11).
	var h = shipped_world("gladiator")
	var q = h.player
	q.newcomer = false
	q.side = "host"
	q.level = 45
	q.points = {"host": 2000}
	h.travel("cinderfall", h.zones["cinderfall"]["map"].spawn)
	check(face_npc(h, "warlord"), "Cinderfall has the Warlord")
	h.talk(q)
	check(h.answer("yes") and q.army == "ember_host" and int(q.inventory.get("ember_knuckles_1", 0)) == 1, "a gladiator joins the Host and gets its knuckles")
	h.talk(q)
	check(h.answer("leave") and q.army == "" and q.side == "host", "leaving the army is free, and keeps you in the Host")
	# A full bag holds a joining back.
	var f = shipped_world("warrior")
	var r = f.player
	r.newcomer = false
	r.level = 45
	r.points = {"concord": 2000}
	r.quests["crypt"] = {"state": "done", "progress": 1}
	for i in range(Data.MAX_STACKS):
		r.inventory["filler_%d" % i] = 1
	f.travel("thornhold", f.zones["thornhold"]["map"].spawn)
	face_npc(f, "marshal")
	f.talk(r)
	check(not f.answer("yes") and r.army == "", "no room in the bag: no joining yet")
	# Captains and generals pay their own points.
	var k = open_world()
	var hero = k.player
	hero.max_hp = 1000000
	hero.hp = hero.max_hp
	hero.side = "concord"
	hero.level = 40
	hero.newcomer = false
	kill_in_front(k, "ember_captain")
	check(int(hero.points.get("concord", 0)) == 100, "an Ember captain is worth 100 points (%d)" % int(hero.points.get("concord", 0)))
	kill_in_front(k, "ember_general")
	check(int(hero.points.get("concord", 0)) == 400, "a general 300")
	check(int(Data.NPCS["ember_general"]["respawn"]) == 24000, "and a general returns only after twenty minutes")


## Phase M (owner, 2026-11-30): the whole world lives while you play and is
## saved whole; closing the game stops time; coming back finds the same
## world, the same creatures where they were, and it goes on exactly as it
## would have.
func world_snapshot(w) -> String:
	var parts: Array[String] = []
	for zone_name in w.zones:
		var ents: Dictionary = w.zones[zone_name]["entities"]
		var ids: Array = ents.keys()
		ids.sort()
		for id in ids:
			var e = ents[id]
			parts.append("%s:%d:%s:%d,%d:%d:%s" % [zone_name, id, e.template, e.pos.x, e.pos.y, e.hp, e.alive])
		parts.append("%s:ground:%d" % [zone_name, w.zones[zone_name]["ground"].size()])
	return "|".join(parts)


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


## IAO's ghost (owner, 2026-11-30): dying off the Isle leaves you a ghost
## who sees everything and touches nothing, is pushed aside by whoever walks
## onto its tile, and lives again at a priest.
func test_ghost() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	w.travel("southfields", w.zones["southfields"]["map"].spawn)
	w._kill(p, p)
	check(not p.ghost and not p.alive, "on the Isle the dead simply wake again, as IAO's island does")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive, "and wake at a safe place")
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn + Vector2i(0, 6))
	var fell: Vector2i = p.pos
	w._kill(p, p)
	check(p.ghost and not p.alive, "off the Isle the dead walk as ghosts")
	run(w, World.PLAYER_RESPAWN_TICKS * 3)
	check(p.ghost and p.zone == "barrow_hills", "no timer brings a ghost back")
	check(not w.occupancy.has(p.pos) and w.entity_at(p.pos) == null, "a ghost takes up no tile")
	# It sees and walks, but touches nothing.
	run(w, p.move_delay)
	var moved := false
	for d in World.DIRS:
		if not moved and w.try_move(p, d):
			moved = true
	check(moved, "a ghost walks")
	# And keeps walking: twenty steps across the field, not just one.
	var walked := 0
	for i in range(400):
		w.step()
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
			if p.move_cd == 0 and w.try_move(p, d):
				walked += 1
				break
		if walked >= 20:
			break
	check(walked >= 20, "a ghost keeps walking, step after step (%d steps)" % walked)
	check(not w.try_attack(p) and not w.try_pickup(p), "but cannot fight or pick anything up")
	p.inventory["red_potion"] = 1
	check(not w.use_item(p, "red_potion"), "nor use anything")
	# Creatures ignore it.
	var skel = w.spawn_npc("skeleton", w._free_near(p.pos + Vector2i(2, 0)))
	var hp: int = skel.hp
	run(w, 60)
	check(not w.hostile_to(skel, p) or not p.alive, "creatures pay a ghost no mind")
	# Whoever walks onto a ghost's tile pushes it aside.
	w.occupancy.erase(skel.pos)
	skel.pos = p.pos + Vector2i(1, 0)
	w.occupancy[skel.pos] = skel.id
	skel.move_cd = 0
	var ghost_at: Vector2i = p.pos
	if w.is_walkable(ghost_at) and w.try_move(skel, Vector2i(-1, 0)):
		check(skel.pos == ghost_at and p.pos == ghost_at + Vector2i(1, 0), "walking onto a ghost pushes it to where the walker came from")
	else:
		check(false, "the skeleton could step onto the ghost's tile")
	# The living cannot hear it, except a priest.
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	check(face_npc(w, "merchant") and w.talk(p) and p.ghost, "a merchant does not hear a ghost")
	check(not w.serves(p), "and no trade is possible")
	check(face_npc(w, "healer") and w.talk(p) and p.ghost, "talking to the healer does nothing: a ghost is not heard")
	var healer = w.entity_at(p.pos + p.heading)
	var far_spot: Vector2i = w._free_near(healer.pos + Vector2i(3, 0))
	var here: Vector2i = p.pos
	p.pos = far_spot
	check(not w.touch_priest(p, healer.pos) and p.ghost, "right-clicking a priest from afar does nothing")
	p.pos = here
	check(w.touch_priest(p, healer.pos) and p.alive and not p.ghost and p.hp == p.max_hp, "standing beside the healer, a right click raises it, at full health")
	check(w.entity_at(p.pos) == p, "standing on its tile again")
	# Every town has someone who raises the dead.
	for zone_name in w.zones:
		var m = w.zones[zone_name]["map"]
		if m.town != "":
			var holy := false
			for s2 in m.spawns:
				if s2["template"] in ["priest", "healer"]:
					holy = true
			check(holy, "%s has a priest or healer" % m.town)
	# A ghost is saved as a ghost.
	w.travel("greywood", w.zones["greywood"]["map"].spawn)
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn + Vector2i(0, 6))
	w._kill(p, p)
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.ghost and not w2.player.alive and w2.entity_at(w2.player.pos) != w2.player, "a ghost comes back a ghost after loading")
	check(not w2.nearest_priest().is_empty(), "and the way to a priest can be found")


## A stand-in second character for tests until adventurers exist (P2).
func stand_in(w, at: Vector2i, side: String = "concord"):
	var e = w.spawn_npc("bandit", at)
	e.kind = "adventurer"
	e.hostile = false
	e.side = side
	e.faction = ""
	e.max_hp = 100000
	e.hp = e.max_hp
	return e


## docs/PEOPLE.md 6 (P1): threat tables, attack tokens, claims, and fights
## that do not all land on the player.
func test_everyone_fights() -> void:
	# Tokens: four wolves round one character, only three bite at once.
	var w = open_world()
	var p = w.player
	p.max_hp = 1000000
	p.hp = p.max_hp
	p.skills["evasion"] = 0
	var wolves: Array = []
	for d in World.DIRS:
		wolves.append(w.spawn_npc("wolf", p.pos + d))
	var biters := {}
	for i in range(120):
		w.step()
		for id in p.tokens:
			biters[id] = true
		if p.tokens.size() > Data.MELEE_TOKENS:
			break
	check(p.tokens.size() <= Data.MELEE_TOKENS and biters.size() >= Data.MELEE_TOKENS, "four wolves round you: no more than three hold a token to bite (%d)" % p.tokens.size())
	# A boss needs no token.
	var b = w.spawn_npc("greymane", w._free_near(p.pos + Vector2i(3, 3)))
	check(w._take_token(b, p, "melee"), "a boss strikes whatever the tokens say")
	# Threat: a wolf on A stays on A when B barely touches it, turns to B when B hits hard.
	var t = open_world()
	var a_char = t.player
	a_char.max_hp = 1000000
	a_char.hp = a_char.max_hp
	var wolf = t.spawn_npc("wolf", a_char.pos + Vector2i(1, 0))
	var b_char = stand_in(t, a_char.pos + Vector2i(2, 0))
	wolf.threat = {a_char.id: 5000}
	wolf.target_id = a_char.id
	t._damage(wolf, 2, b_char)
	t.tick = (t.tick / Data.DECISION_TICKS + 1) * Data.DECISION_TICKS - wolf.id % Data.DECISION_TICKS
	check(t._choose_target(wolf) == a_char, "a light blow from someone else does not turn it (threats %s)" % str(wolf.threat))
	wolf.max_hp = 100000
	wolf.hp = wolf.max_hp
	t._damage(wolf, 80, b_char)
	t.tick += Data.DECISION_TICKS
	check(t._choose_target(wolf) == b_char, "a heavy one does")
	# Creatures fight characters, not soldiers; soldiers of two sides fight each other.
	var s1 = open_world()
	var cs = s1.spawn_npc("concord_soldier", Vector2i(12, 12))
	var es = s1.spawn_npc("ember_soldier", Vector2i(14, 12))
	var hound = s1.spawn_npc("war_hound", Vector2i(12, 14))
	check(s1.hostile_to(cs, es) and s1.hostile_to(es, cs) and not s1.hostile_to(hound, cs), "soldiers of two sides are enemies; creatures leave soldiers be")
	s1.occupancy.erase(s1.player.pos)
	s1.entities.erase(s1.player.id)
	var fallen := false
	for i in range(3000):
		s1.step()
		if not cs.alive or not es.alive:
			fallen = true
			break
	check(fallen, "a Concord and an Ember soldier fight it out on their own")
	check(cs.level == 30 and es.level == 30, "and no soldier levels up from it")
	# Claims: a creature you are fighting cannot be taken by your own side.
	var c = open_world()
	var me = c.player
	me.max_hp = 1000
	me.hp = me.max_hp
	var prey = c.spawn_npc("wolf", me.pos + Vector2i(1, 0))
	c._damage(prey, 1, me)
	check(prey.claimed_by == me.id, "striking a creature first claims it")
	var friend = stand_in(c, prey.pos + Vector2i(1, 0), "concord")
	var foe = stand_in(c, prey.pos + Vector2i(0, 1), "unsworn")
	check(not c._can_harm(friend, prey), "someone of your side cannot take it")
	check(c._can_harm(foe, prey), "an enemy of your side can")
	me.hp = me.max_hp / 2 - 1
	check(c._can_harm(friend, prey), "below half health, your side may help you with it")


## docs/PEOPLE.md P2: adventurers that hunt, drink, flee, help and die like
## you, by the same rules.
func adventurer_at(w, at: Vector2i, cls: String, level: int, side: String = "concord", extra: Dictionary = {}):
	var spec := {"class": cls, "race": "human", "name": "Testa", "level": level, "side": side,
		"bold": 0.5, "greedy": 0.5, "loyal": 1.0, "rich": false, "newcomer": false}
	for k in extra:
		spec[k] = extra[k]
	return w.spawn_adventurer(spec, at)


func test_adventurers() -> void:
	# Made like a character: level, skills, gear for the class.
	var w = open_world()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var levels_ok := true
	var low := 0
	for i in range(200):
		var spec: Dictionary = Adventurers.describe(rng, Vector2i(10, 30), "mainland")
		if int(spec["level"]) < 10 or int(spec["level"]) > 30:
			levels_ok = false
		if int(spec["level"]) <= 20:
			low += 1
	check(levels_ok and low > 120, "described adventurers stay in the band, more low than high (%d of 200 at 10-20)" % low)
	var hunter = adventurer_at(w, Vector2i(12, 12), "hunter", 12)
	check(hunter.kind == "adventurer" and hunter.level == 12 and Combat.is_ranged(hunter) and int(hunter.inventory.get("arrow", 0)) >= 200,
		"a level 12 hunter carries a bow and arrows")
	check(int(hunter.skills["archery"]) > 0 and int(hunter.skills["archery"]) <= Combat.skill_cap(hunter, "archery"), "with Archery practised up to its cap at most")
	var rich = adventurer_at(w, Vector2i(14, 14), "warrior", 20, "concord", {"rich": true})
	var poor = adventurer_at(w, Vector2i(16, 16), "warrior", 20)
	check(rich.gold >= 5000 and int(Data.ITEMS[rich.equipment["armor"]]["price"]) >= int(Data.ITEMS[poor.equipment["armor"]]["price"]),
		"a rich one carries gold and the best armour its level allows")
	# A kill's drop is the killer's for a while: nobody else takes it.
	var kw = open_world()
	var taker = adventurer_at(kw, Vector2i(10, 10), "warrior", 10, "concord", {"greedy": 1.0})
	var kill_prey = kw.spawn_npc("wolf", Vector2i(30, 30))
	kill_prey.gold_min = 50
	kill_prey.gold_max = 50
	kill_prey.hp = 1
	kw._kill(kill_prey, kw.player)
	var kspot: Vector2i = kill_prey.pos
	check(kw.ground.has(kspot) and int(kw.ground[kspot].get("owner", -1)) == kw.player.id, "a kill's drop is marked as the killer's")
	kw.occupancy.erase(taker.pos)
	taker.pos = kspot
	var gold_before: int = taker.gold
	check(not kw.try_pickup(taker) and taker.gold == gold_before, "nobody else can pick it up while it is fresh")
	check(Senses.pile_for(kw, taker).x < 0, "and adventurers do not go for it")
	kw.tick += kw.LOOT_OWNED_TICKS
	check(kw.try_pickup(taker) and taker.gold == gold_before + 50, "after a while it is anyone's")
	# Drinks at 40%.
	var d = open_world()
	var a = adventurer_at(d, Vector2i(10, 10), "warrior", 10)
	a.hp = int(a.max_hp * 0.3)
	var pots: int = int(a.inventory["red_potion"])
	a.item_cd = 0
	Brain.think(d, a)
	check(int(a.inventory["red_potion"]) == pots - 1 and a.hp > int(a.max_hp * 0.3), "below 40% health it drinks a red potion")
	# Flees when low with no potions and something on it.
	var f = open_world()
	var timid = adventurer_at(f, Vector2i(10, 10), "warrior", 10, "concord", {"bold": 0.0})
	timid.inventory.erase("red_potion")
	var wolf = f.spawn_npc("wolf", Vector2i(11, 10))
	wolf.target_id = timid.id
	timid.hp = int(timid.max_hp * 0.2)
	f.tick = (f.tick / Data.DECISION_TICKS + 1) * Data.DECISION_TICKS - timid.id % Data.DECISION_TICKS
	Brain.think(f, timid)
	check(timid.activity == "flee", "low on health with no potions and a wolf on it, a timid one flees")
	var bold_one = adventurer_at(f, Vector2i(14, 14), "warrior", 10, "concord", {"bold": 1.0})
	bold_one.inventory.erase("red_potion")
	var wolf2 = f.spawn_npc("wolf", Vector2i(15, 14))
	wolf2.target_id = bold_one.id
	bold_one.hp = int(bold_one.max_hp * 0.2)
	Reasoner.decide(f, bold_one)
	check(bold_one.activity == "fight", "a bold one at the same health fights on")
	# Hunts creatures of its level and keeps range as a hunter.
	var h = open_world()
	h.occupancy.erase(h.player.pos)
	h.entities.erase(h.player.id)
	var archer = adventurer_at(h, Vector2i(4, 12), "hunter", 5)
	var prey = h.spawn_npc("wolf", Vector2i(10, 12))
	var shots := 0
	for i in range(600):
		h.step()
		if not prey.alive:
			break
	check(not prey.alive, "a hunter kills a wolf of its level (%s, wolf hp %d, arrows %d, hunter %s %s)" % [archer.activity, prey.hp, int(archer.inventory.get("arrow", 0)), archer.pos, archer.alive])
	# Helps a friend of its side.
	var g = open_world()
	var helper = adventurer_at(g, Vector2i(5, 8), "warrior", 10)
	var friend = stand_in(g, Vector2i(9, 9), "concord")
	var biter = g.spawn_npc("wolf", Vector2i(10, 9))
	biter.target_id = friend.id
	Reasoner.decide(g, helper)
	check(helper.activity == "fight" and helper.target_id == biter.id, "a loyal one helps a friend under attack")
	# Never takes a creature you have claimed.
	var c = open_world()
	var me = c.player
	var mine = c.spawn_npc("wolf", me.pos + Vector2i(1, 0))
	c._damage(mine, 1, me)
	var neighbour = adventurer_at(c, me.pos + Vector2i(3, 0), "warrior", 5)
	check(Senses.look(c, neighbour)["prey"] != mine, "an adventurer of your side leaves your creature alone")
	# Dies like you: a bag where it fell, its small purse in it; back later, restocked.
	var k = open_world()
	var victim = adventurer_at(k, Vector2i(10, 10), "warrior", 10)
	victim.gold = 500
	var fell: Vector2i = victim.pos
	var kit_armor: String = victim.equipment["armor"]
	k._kill(victim, victim)
	check(not victim.alive and victim.equipment.is_empty() and victim.gold == 0, "a dead adventurer loses its gear and its purse under 10,000")
	check(k.ground.has(fell) and k.ground[fell]["bag"] and int(k.ground[fell]["gold"]) == 500, "into a bag where it fell")
	run(k, World.ADVENTURER_RESPAWN_TICKS + 2)
	check(victim.alive and victim.equipment.get("armor", "") == kit_armor and int(victim.inventory.get("red_potion", 0)) > 0, "it comes back later, restocked from its bank")
	var r2 = adventurer_at(k, Vector2i(14, 14), "warrior", 30, "concord", {"rich": true})
	r2.gold = 12000
	k._kill(r2, r2)
	check(r2.gold == 12000, "a purse of 10,000 or more is kept")
	# The shipped world has adventurers hunting; none stuck after two minutes.
	var sw = shipped_world()
	sw.player.max_hp = 100000000
	sw.player.hp = sw.player.max_hp
	var advs: Array = []
	var start := {}
	for zone_name in sw.zones:
		for id in sw.zones[zone_name]["entities"]:
			var e = sw.zones[zone_name]["entities"][id]
			if e.kind == "adventurer":
				advs.append(e)
				start[e.id] = [e.pos, total_xp(e)]
	check(advs.size() >= 40, "the world has adventurers (%d)" % advs.size())
	run(sw, 2400)
	var stuck := 0
	var levelled := 0
	for e in advs:
		if e.alive and e.pos == start[e.id][0] and total_xp(e) == start[e.id][1] and e.activity != "rest":
			stuck += 1
		if total_xp(e) > start[e.id][1]:
			levelled += 1
	check(stuck <= advs.size() / 10, "after two minutes nearly all have moved or fought (%d stuck of %d)" % [stuck, advs.size()])
	check(levelled >= advs.size() / 3, "and many earned experience (%d of %d)" % [levelled, advs.size()])
	# Adventurers are saved with the world and come back the same.
	var text: String = JSON.stringify(sw.save_state())
	var sw2 = shipped_world()
	sw2.load_state(JSON.parse_string(text))
	var same := true
	for e in advs:
		var back = null
		for zone_name in sw2.zones:
			if sw2.zones[zone_name]["entities"].has(e.id):
				back = sw2.zones[zone_name]["entities"][e.id]
		if back == null or back.kind != "adventurer" or back.display_name != e.display_name or back.level != e.level or back.gold != e.gold or back.pos != e.pos:
			same = false
	check(same, "adventurers are saved with the world and come back the same")


## The Isle of First Light (docs/WORLD.md 2.1): its own landmass, a level
## cap until you sail, free deaths, and a harbour master to the Mainland.
func test_isle() -> void:
	var w = shipped_world()
	var p = w.player
	check(p.zone == "wreck_beach" and w.map.landmass == "isle" and w.map.is_safe(p.pos), "a new character wakes in the castaways' camp on the Isle")
	check(p.newcomer, "as a newcomer")
	# Landmasses: edges join only areas of the same landmass; floors belong
	# to their entrance's; each landmass has a harbour.
	var harbour_on := {}
	for name in w.zones:
		var m = w.zones[name]["map"]
		check(m.landmass in WorldSpec.LANDMASSES, "%s is on a landmass (%s)" % [name, m.landmass])
		if m.harbour:
			harbour_on[m.landmass] = true
		for at in m.exits:
			var there = w.zones[m.exits[at]["to"]]["map"]
			# The road between a city and its training grounds is the one way
			# across landmasses on foot (PLAN 7.3a).
			if str(m.exits[at]["kind"]) == "path":
				check(there.landmass.begins_with("grounds_") or m.landmass.begins_with("grounds_"), "%s: its road leads to or from training grounds" % name)
				continue
			# Docks lead out to sea and back (PLAN 7.10 M3).
			if str(m.exits[at]["kind"]) == "dock":
				check(there.landmass == "the_sea" or m.landmass == "the_sea", "%s: its dock leads to or from the sea" % name)
				continue
			check(there.landmass == m.landmass, "%s: its %s stays on %s" % [name, m.exits[at]["kind"], m.landmass])
	for lm in WorldSpec.LANDMASSES:
		# Training grounds are reached by road from their city, not by ship.
		if not lm.begins_with("grounds_") and lm != "the_sea":
			check(harbour_on.has(lm), "%s has a harbour" % lm)
	# The level cap.
	for i in range(40):
		Combat.grant_xp(p, Combat.xp_for_level(p.level))
	check(p.level == Data.ISLE_LEVEL_CAP and p.xp == 0, "a newcomer stops at level %d (%d)" % [Data.ISLE_LEVEL_CAP, p.level])
	Combat.grant_xp(p, 100000)
	check(p.level == Data.ISLE_LEVEL_CAP and p.xp == 0, "and gains nothing more there")
	# Dying on the Isle costs nothing.
	w.travel("southfields", w.zones["southfields"]["map"].spawn)
	p.gold = 100
	p.hp = 1
	w._kill(p, p)
	check(p.gold == 100 and not w.ground.has(p.pos), "dying on the Isle loses no gold")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive and w.map.landmass == "isle" and w.map.is_safe(p.pos), "and wakes in a safe place on the Isle (%s)" % p.zone)
	# The harbour master sails to the Mainland.
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var master = null
	for id in w.entities:
		if w.entities[id].kind == "npc" and w.entities[id].template == "harbour_master":
			master = w.entities[id]
	check(master != null and w.map.is_safe(master.pos), "Valemoor has a harbour master in town")
	if master == null:
		return
	var spot: Vector2i = w._free_near(master.pos + Vector2i(0, 1))
	w.occupancy.erase(p.pos)
	p.pos = spot
	w.occupancy[spot] = p.id
	p.heading = master.pos - spot
	if absi(p.heading.x) + absi(p.heading.y) != 1:
		p.heading = Vector2i(0, -1)
	# The faction was chosen at creation (FACTIONS 11): only where to sail.
	check(w.talk(p) and w.harbour_question()["text"] == "Where do you sail?", "a newcomer is asked only where to sail")
	check(w.answer_harbour("later") and w.harbour_question().is_empty() and p.zone == "valemoor", "'Not yet' leaves things as they were")
	w.talk(p)
	var towns: Array = w.harbour_question()["options"].map(func(o): return o[0])
	check(towns == ["thornhold", "saltmere", "later"], "a follower of the Concord, for Thornhold or Saltmere (%s)" % str(towns))
	check(not w.answer_harbour("cinderfall"), "not to the other faction's town")
	# With a city of origin chosen at creation, that is where the ship goes.
	p.origin = "saltmere"
	w.answer_harbour("later")
	w.talk(p)
	towns = w.harbour_question()["options"].map(func(o): return o[0])
	check(towns == ["saltmere", "later"], "one from Saltmere sails home to Saltmere (%s)" % str(towns))
	p.origin = ""
	w.answer_harbour("later")
	w.talk(p)
	check(w.answer_harbour("thornhold"), "choosing a town")
	check(p.zone == "thornhold" and w.map.landmass == "mainland", "sails the character there (%s)" % p.zone)
	check(p.side == "concord", "as a follower of the Concord")
	check(not p.newcomer and p.home_zone == "thornhold", "no longer a newcomer, with Thornhold as home")
	Combat.grant_xp(p, Combat.xp_for_level(p.level))
	check(p.level == Data.ISLE_LEVEL_CAP + 1, "and now levels go on past %d" % Data.ISLE_LEVEL_CAP)
	# On the Mainland, in your own town, death costs nothing; out in the
	# open everything you carry goes into a bag.
	p.gold = 100
	var carried: int = p.inventory.size()
	w._kill(p, p)
	check(p.gold == 100 and p.inventory.size() == carried, "dying in your side's town costs nothing")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn)
	w._kill(p, p)
	check(p.gold == 0 and p.inventory.is_empty() and w.ground.has(p.pos) and w.ground[p.pos]["bag"] and int(w.ground[p.pos]["gold"]) == 100,
		"out in the open everything, small purse included, lies in a bag")
	var text_bag: String = JSON.stringify(w.save_state())
	var wb = shipped_world()
	wb.load_state(JSON.parse_string(text_bag))
	var found := false
	for at in wb.zones["barrow_hills"]["ground"]:
		if wb.zones["barrow_hills"]["ground"][at].get("bag", false):
			found = true
	check(found, "the bag is saved with the game")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(not w2.player.newcomer and w2.player.side == "concord", "having sailed, and the side, are saved")


## IAO-style: a dungeon floor too far above the character just refuses,
## with a message. No question, no waiting.
func test_dungeon_level() -> void:
	var w = shipped_world()
	var p = w.player
	var thorn = w.zones["barrow_hills"]["map"]
	var door := Vector2i(-1, -1)
	for at in thorn.exits:
		if thorn.exits[at]["kind"] == "entrance":
			door = at
	var crypt = w.zones[thorn.exits[door]["to"]]["map"]
	var need: int = World.entry_level(crypt)
	check(need == crypt.levels.x - World.ENTRY_GAP and need > 1, "the crypt (levels %d-%d) asks for level %d" % [crypt.levels.x, crypt.levels.y, need])
	var step := Vector2i.ZERO
	var stand := Vector2i(-1, -1)
	for d in World.DIRS:
		if not thorn.is_blocked(door - d) and not thorn.exits.has(door - d):
			stand = door - d
			step = d
			break
	w.travel("barrow_hills", stand)
	w.events.clear()
	run(w, p.move_delay)
	check(not w.try_move(p, step) and p.zone == "barrow_hills" and p.pos == stand, "a level 1 character cannot go down")
	var said: Array = w.events.filter(func(ev): return ev["type"] == "refused")
	check(said.size() == 1 and said[0]["text"] == "You must be level %d to enter the Sunken Crypt, floor 1." % need, said[0]["text"] if said.size() > 0 else "no message")
	check(said.size() == 1 and said[0]["zone"] == p.zone, "the message is marked as happening where the player stands, so it is shown")
	for i in range(8):
		run(w, p.move_delay)
		w.try_move(p, step)
	check(w.events.filter(func(ev): return ev["type"] == "refused").size() == 1, "pushing at the door does not repeat the message every step")
	var away := false
	for d in World.DIRS:
		if d != step and not away:
			away = w.try_move(p, d)
	check(away and p.zone == "barrow_hills", "and the character is free to walk away")
	p.level = need
	w.travel("barrow_hills", stand)
	run(w, p.move_delay)
	check(w.try_move(p, step) and p.zone == crypt.name, "at level %d it goes down" % need)
	# Open edges never refuse, whatever the level.
	p.level = 1
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var edge := Vector2i(-1, -1)
	for at in w.map.exits:
		if w.map.exits[at]["to"] == "greywood":
			edge = at
	w.travel("valemoor", edge + Vector2i(-1, 0))
	run(w, p.move_delay)
	check(w.try_move(p, Vector2i(1, 0)) and p.zone == "greywood", "open edges let anyone through")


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


## docs/AI.md A1: the senses' buckets find exactly who a walk over the whole
## zone finds, and an adventurer's look sees what the old scan saw, with
## ties to the nearer, then the lower id.
func test_senses() -> void:
	check(Senses.HUNT_RADIUS == Profiles.HUNT_RADIUS and Senses.ROAM_RADIUS == Profiles.ROAM_RADIUS, "the senses' radii are the brain's")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var w = senses_world(rng)
	Senses.rebuild(w)
	var all_ok := true
	var kinds_ok := true
	for i in range(100):
		var at := Vector2i(rng.randi_range(-2, 41), rng.randi_range(-2, 41))
		var radius: int = rng.randi_range(1, 14)
		var got: Array = []
		Senses.near(w, at, radius, Senses.ALL, got)
		if ids_of(got) != brute_near(w, at, radius, Senses.ALL):
			all_ok = false
		var kinds: int = rng.randi_range(1, 15)
		Senses.near(w, at, radius, kinds, got)
		if ids_of(got) != brute_near(w, at, radius, kinds):
			kinds_ok = false
	check(all_ok, "near finds exactly who a walk over the zone finds")
	check(kinds_ok, "and only the kinds asked for")
	# Moved a step or two after the rebuild, it is found where it stands now.
	var mover = null
	for id in w.entities:
		if w.entities[id].alive and w.entities[id].kind == "npc":
			mover = w.entities[id]
			break
	var from: Vector2i = mover.pos
	mover.pos = from + Vector2i(2, 1)
	var got: Array = []
	Senses.near(w, mover.pos, 0, Senses.ALL, got)
	check(got.has(mover), "a mover is found at its new tile without a rebuild")
	Senses.near(w, from, 1, Senses.ALL, got)
	check(not got.has(mover), "and not beyond the radius from where it was")
	# Dead after the rebuild: left out.
	mover.alive = false
	Senses.near(w, mover.pos, 3, Senses.ALL, got)
	check(not got.has(mover), "one killed after the rebuild is left out")
	mover.alive = true
	# Far moves and arrivals are told to the senses.
	mover.pos = Vector2i(38, 38)
	Senses.touch(w, mover, true)
	Senses.near(w, mover.pos, 0, Senses.ALL, got)
	check(got.has(mover), "one moved far and touched is found where it is")
	Senses.near(w, mover.pos, 0, Senses.ALL, got, false)
	check(not got.has(mover), "and one that arrived this tick can be left out")
	# Piles: a new one is seen at once.
	w.drop_on_ground(Vector2i(20, 21), "red_potion", 1, 0)
	var tiles: Array = []
	Senses.piles_near(w, Vector2i(20, 20), 1, tiles)
	check(tiles.has(Vector2i(20, 21)), "a new pile is found without a rebuild")
	# The look: every key against a reference written from the old scan's
	# rules and the tie rule, from several adventurers in several worlds.
	var look_ok := true
	var looked := 0
	for layout in range(6):
		var lw = senses_world(rng)
		for id in lw.entities:
			var e = lw.entities[id]
			if e.kind != "adventurer" or not e.alive:
				continue
			var seen: Dictionary = Senses.look(lw, e)
			var want: Dictionary = look_reference(lw, e)
			looked += 1
			for key in ["foes", "enemies"]:
				if ids_in_order(seen[key]) != ids_in_order(want[key]):
					look_ok = false
					print("  look %s: %s, want %s" % [key, ids_in_order(seen[key]), ids_in_order(want[key])])
			for key in ["ally_foe", "prey"]:
				if seen[key] != want[key]:
					look_ok = false
					print("  look %s differs for %d" % [key, e.id])
			for key in ["allies", "hostiles", "pile"]:
				if seen[key] != want[key]:
					look_ok = false
					print("  look %s: %s, want %s" % [key, seen[key], want[key]])
			if seen["hp_share"] != float(e.hp) / float(maxi(1, e.max_hp)) or not is_same(seen, e.percept):
				look_ok = false
			e.percept = {}
	check(look_ok and looked > 30, "an adventurer's look matches the reference (%d looks)" % looked)


## 40x40, 60 bodies of every kind on seeded tiles: wolves, Concord soldiers,
## townsfolk, adventurers of three sides; some dead, some fighting, some
## with a grudge; piles here and there.
func senses_world(rng: RandomNumberGenerator, size: int = 40):
	var m = GameMap.new(size, size)
	m.spawn = Vector2i(2, 2)
	var w = World.new(int(rng.randi()), m)
	w.spawn_player(Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1)))
	var bodies: Array = [w.player]
	for i in range(60):
		var at := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
		if w.occupancy.has(at):
			continue
		var roll: int = rng.randi_range(0, 9)
		var e = null
		if roll < 4:
			e = w.spawn_npc(["wolf", "wolf", "bandit"][rng.randi_range(0, 2)], at)
			e.level = rng.randi_range(1, 20)
		elif roll == 4:
			e = w.spawn_npc("concord_patrol", at)
		elif roll == 5:
			e = w.spawn_npc("citizen", at)
		else:
			e = adventurer_at(w, at, "warrior", rng.randi_range(5, 20), ["concord", "host", "unsworn"][rng.randi_range(0, 2)])
			e.home = Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
		bodies.append(e)
		if rng.randf() < 0.1:
			e.alive = false
		if rng.randf() < 0.05 and e.kind == "adventurer":
			e.hidden = true
	for e in bodies:
		if e.kind == "npc" and rng.randf() < 0.5:
			e.target_id = bodies[rng.randi_range(0, bodies.size() - 1)].id
		if e.kind == "adventurer":
			for j in range(3):
				if rng.randf() < 0.3:
					e.threat[bodies[rng.randi_range(0, bodies.size() - 1)].id] = 100
	for i in range(8):
		var at := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
		w.drop_on_ground(at, "red_potion", 1, 0)
		if rng.randf() < 0.3:
			w.ground[at]["bag"] = true
	return w


func ids_of(list: Array) -> Array:
	var ids: Array = []
	for c in list:
		ids.append(c.id)
	ids.sort()
	return ids


func ids_in_order(list: Array) -> Array:
	var ids: Array = []
	for c in list:
		ids.append(c.id)
	return ids


func brute_near(w, at: Vector2i, radius: int, kinds: int) -> Array:
	var ids: Array = []
	for id in w.entities:
		var c = w.entities[id]
		if c.alive and w.distance(c.pos, at) <= radius and (kinds & Senses.kind_of(w, c)) != 0:
			ids.append(c.id)
	ids.sort()
	return ids


## The old Brain._scan walked the whole zone; this is it, with the tie rule.
func look_reference(w, e) -> Dictionary:
	var foes: Array = []
	var enemies: Array = []
	var allies := 0
	var hostiles := 0
	var ally_foe = null
	var prey = null
	var closer := func(a, b): return b == null or w.distance(a.pos, e.pos) < w.distance(b.pos, e.pos) or (w.distance(a.pos, e.pos) == w.distance(b.pos, e.pos) and a.id < b.id)
	for id in w.entities:
		var c = w.entities[id]
		if not c.alive or c == e:
			continue
		var d: int = w.distance(c.pos, e.pos)
		if w.is_character(c):
			if c.ghost or c.hidden or d > 10:
				continue
			var harms: bool = w._can_harm(e, c) and not w.peaceful(e, c)
			if harms and int(e.threat.get(c.id, 0)) > 0 and d <= 8:
				foes.append(c)
			elif harms:
				enemies.append(c)
			if w._can_harm(c, e):
				hostiles += 1
			elif not w.enemies(c, e):
				allies += 1
			continue
		if d > Profiles.HUNT_RADIUS:
			continue
		if c.target_id == e.id:
			if d <= 8:
				foes.append(c)
			continue
		if c.target_id >= 0 and d <= 8:
			var victim = w.entities.get(c.target_id)
			if victim != null and victim != e and w.is_character(victim) and not w.enemies(victim, e) and w._can_harm(e, c) and closer.call(c, ally_foe):
				ally_foe = c
		if c.hostile and c.faction == "" and c.level <= e.level + 2 and c.level >= e.level - 8:
			if w.distance(c.pos, e.home) <= Profiles.ROAM_RADIUS and not w.map.is_safe(c.pos) and w._can_harm(e, c) and closer.call(c, prey):
				prey = c
	var order := func(a, b): return closer.call(a, b)
	foes.sort_custom(order)
	enemies.sort_custom(order)
	var pile := Vector2i(-1, -1)
	var pile_d := 999
	for at in w.ground:
		var bag: bool = w.ground[at].get("bag", false)
		if bag and e.greedy <= 0.5:
			continue
		if w.loot_owned_by_other(e, at):
			continue
		var pd: int = w.distance(at, e.pos)
		if pd > (8 if bag else 5):
			continue
		if pd < pile_d or (pd == pile_d and (at.y < pile.y or (at.y == pile.y and at.x < pile.x))):
			pile = at
			pile_d = pd
	return {"foes": foes, "enemies": enemies, "allies": allies, "hostiles": hostiles, "ally_foe": ally_foe, "prey": prey, "pile": pile}


## docs/AI.md A2: a search is kept and followed, failed searches wait
## longer each time, a zone searches at most 8 times a tick, and a kept
## path survives a save.
func test_steering() -> void:
	# Around a wall: one search, then the kept path, not one search a step.
	var w = open_world()
	for y in range(2, 9):
		w.map.set_tile(Vector2i(7, y), Tiles.WALL)
	var wolf = w.spawn_npc("wolf", Vector2i(9, 5))
	var goal := Vector2i(3, 5)
	w.profile = true
	w.prof = {}
	for i in range(200):
		if wolf.pos == goal:
			break
		w.tick += 1
		wolf.move_cd = 0
		w.searches_left = Steer.SEARCHES_PER_TICK
		Steer.toward(w, wolf, goal, 20, true)
	var searches: int = int(w.prof.get("n:path", 0))
	check(wolf.pos == goal and searches >= 1 and searches <= 2, "round a wall with %d searches, not one a step" % searches)
	# Walled in: each failed search waits longer (1, 2, then 4 seconds).
	var boxed = open_world()
	for q in [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)]:
		boxed.map.set_tile(q, Tiles.WALL)
	var far = boxed.spawn_npc("wolf", Vector2i(9, 5))
	boxed.profile = true
	boxed.prof = {}
	var failed_at: Array = []
	for i in range(400):
		boxed.tick += 1
		far.move_cd = 0
		boxed.searches_left = Steer.SEARCHES_PER_TICK
		var before: int = int(boxed.prof.get("n:path_failed", 0))
		Steer.toward(boxed, far, boxed.player.pos, 10)
		if int(boxed.prof.get("n:path_failed", 0)) > before:
			failed_at.append(boxed.tick)
	check(failed_at.size() >= 4, "a walled-in target: searches keep failing (%d)" % failed_at.size())
	if failed_at.size() >= 4:
		var gaps: Array = [failed_at[1] - failed_at[0], failed_at[2] - failed_at[1], failed_at[3] - failed_at[2]]
		check(gaps[0] >= 20 and gaps[1] >= 40 and gaps[2] >= 80, "and they come at least 20, 40 and 80 ticks apart (%s)" % str(gaps))
	# Budget: thirty walkers behind a wall with no way through; one tick of
	# searches is eight of them.
	var m = GameMap.new(40, 40)
	m.spawn = Vector2i(2, 2)
	var bw = World.new(3, m)
	bw.spawn_player(Vector2i(2, 2))
	for y in range(40):
		bw.map.set_tile(Vector2i(9, y), Tiles.WALL)
	var crowd: Array = []
	for i in range(30):
		crowd.append(bw.spawn_npc("wolf", Vector2i(10, 5 + i)))
	bw.profile = true
	bw.prof = {}
	bw.searches_left = Steer.SEARCHES_PER_TICK
	for c in crowd:
		Steer.toward(bw, c, Vector2i(2, c.pos.y), 20)
	check(int(bw.prof.get("n:path", 0)) == Steer.SEARCHES_PER_TICK, "thirty blocked walkers make 8 searches in a tick (%d)" % int(bw.prof.get("n:path", 0)))
	bw.profile = false
	bw.searches_left = 0
	bw.step()
	check(bw.searches_left >= 0 and bw.searches_left <= Steer.SEARCHES_PER_TICK, "each zone's tick starts with its searches")
	# A kept path survives a save: both worlds go on the same.
	var sw = open_world()
	var sp = sw.player
	sp.max_hp = 100000
	sp.hp = sp.max_hp
	for y in range(2, 9):
		sw.map.set_tile(Vector2i(7, y), Tiles.WALL)
	var chaser = sw.spawn_npc("wolf", Vector2i(9, 5))
	chaser.target_id = sp.id
	var kept := false
	for i in range(200):
		sw.step()
		if not chaser.path.is_empty():
			kept = true
			break
	check(kept, "a chasing creature keeps the path it found")
	var text: String = JSON.stringify(sw.save_state())
	var sw2 = open_world()
	for y in range(2, 9):
		sw2.map.set_tile(Vector2i(7, y), Tiles.WALL)
	sw2.load_state(JSON.parse_string(text))
	var loaded = sw2.entities.get(chaser.id)
	check(loaded != null and loaded.path == chaser.path and loaded.path_goal == chaser.path_goal, "the kept path is saved")
	for i in range(100):
		sw.step()
		sw2.step()
	check(snapshot(sw) == snapshot(sw2), "after loading, both worlds go on the same for 100 ticks")


## docs/AI.md A3: a creature with nobody near does not think; it still
## wanders, wakes when someone comes, and nothing under way is cut short.
func dormant_world():
	var m = GameMap.new(64, 64)
	m.spawn = Vector2i(2, 2)
	var w = World.new(5, m)
	w.spawn_player(Vector2i(2, 2))
	w.player.max_hp = 100000
	w.player.hp = w.player.max_hp
	return w


func test_dormant() -> void:
	var widest := 0
	for t in Data.NPCS:
		widest = maxi(widest, int(Data.NPCS[t].get("aggro", 0)))
	check(widest + Senses.PAD <= 2 * Senses.CELL, "no creature sees further than the senses' two rings cover (%d)" % widest)
	# Never "nobody near" while someone it could fight is in its range, even
	# after characters moved a step or two since the rebuild.
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var never_wrong := true
	var asleep := 0
	for layout in range(8):
		var lw = senses_world(rng, 96)
		for id in lw.entities:
			var c = lw.entities[id]
			if c.kind == "npc":
				c.aggro_range = rng.randi_range(0, 9)
				c.threat.clear()
				c.target_id = -1
		Senses.rebuild(lw)
		for id in lw.entities:
			var c = lw.entities[id]
			if c.kind != "npc" and rng.randf() < 0.5:
				c.pos += Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1)) * rng.randi_range(1, 2) / 2
		for id in lw.entities:
			var e = lw.entities[id]
			if e.kind != "npc" or not e.alive:
				continue
			var someone := false
			for jd in lw.entities:
				var c = lw.entities[jd]
				if c == e or not c.alive or lw.distance(c.pos, e.pos) > e.aggro_range:
					continue
				if c.kind != "npc" or (e.faction != "" and c.faction != ""):
					someone = true
			var near: bool = Senses.anyone_near(lw, e)
			if someone and not near:
				never_wrong = false
			if not near:
				asleep += 1
	check(never_wrong and asleep > 0, "the senses never sleep a creature with someone in its range (%d slept)" % asleep)
	# The far case: at the edge of its bucket, sight 9, someone 9 tiles off
	# in the bucket beyond the first ring; and someone who stepped in from
	# two buckets off after the rebuild.
	var ew = dormant_world()
	var watcher = ew.spawn_npc("wolf", Vector2i(15, 15))
	watcher.aggro_range = 9
	ew.occupancy.erase(ew.player.pos)
	ew.player.pos = Vector2i(24, 15)
	ew.occupancy[ew.player.pos] = ew.player.id
	Senses.rebuild(ew)
	check(Senses.anyone_near(ew, watcher), "sight 9 at a bucket's edge reaches the bucket beyond")
	ew.player.pos = Vector2i(33, 15)
	Senses.rebuild(ew)
	ew.player.pos = Vector2i(31, 15)
	watcher.pos = Vector2i(23, 15)
	check(Senses.anyone_near(ew, watcher), "and finds someone who moved toward it since the rebuild")
	# Thirty tiles from anyone: no thinking, but it wanders near home.
	var w = dormant_world()
	var wolf = w.spawn_npc("wolf", Vector2i(40, 40))
	var start: Vector2i = wolf.pos
	w.profile = true
	w.prof = {}
	var moved := false
	var kept_home := true
	for i in range(200):
		w.step()
		if wolf.pos != start:
			moved = true
		if w.distance(wolf.pos, wolf.home) > World.WANDER_RADIUS:
			kept_home = false
	check(int(w.prof.get("n:ai", 0)) == 0, "a wolf thirty tiles from anyone does not think (%d)" % int(w.prof.get("n:ai", 0)))
	check(moved and kept_home, "it still wanders, within its radius of home")
	# Someone walks up to six tiles: it wakes and attacks.
	var p = w.player
	w.occupancy.erase(p.pos)
	p.pos = wolf.pos + Vector2i(6, 0)
	w.occupancy[p.pos] = p.id
	var hp_before: int = p.hp
	for i in range(300):
		w.step()
		if p.hp < hp_before:
			break
	check(wolf.target_id == p.id and p.hp < hp_before, "a character six tiles away wakes it, and it attacks")
	# Two soldiers of opposing sides, no character near: they find each other.
	var sw = dormant_world()
	var knight = sw.spawn_npc("concord_patrol", Vector2i(40, 40))
	var raider = sw.spawn_npc("ember_raider", Vector2i(45, 40))
	var hurt := false
	for i in range(400):
		sw.step()
		if knight.hp < knight.max_hp or raider.hp < raider.max_hp:
			hurt = true
			break
	check(hurt and (knight.target_id == raider.id or raider.target_id == knight.id), "two opposing soldiers alone still find each other and fight")
	# A gaze under way is never cut short by sleep.
	var gw = dormant_world()
	var r = gw.player
	var looker = gw.spawn_npc("adder", r.pos + Vector2i(3, 0))
	looker.abilities = ["stone_gaze"]
	looker.target_id = r.id
	gw._use_abilities(looker, r)
	check(not looker.gaze.is_empty() and not gw._dormant(looker), "a creature gathering a gaze is awake")
	for i in range(int(Data.CREATURE_SPELLS["stone_gaze"]["warn"]) + 2):
		gw.step()
	check(looker.gaze.is_empty() and r.effects.has("stone"), "and its gaze lands")
	# Nobody near, nothing under way: asleep; a grudge wakes it.
	var lone = gw.spawn_npc("wolf", Vector2i(50, 50))
	Senses.rebuild(gw)
	check(gw._dormant(lone), "alone with nothing to do, it sleeps")
	lone.threat[r.id] = 100
	check(not gw._dormant(lone), "a grudge keeps it awake")


## Raises a character to `level` (past the beginners' cap), full of health,
## mana and stamina.
func raise_to(e, level: int) -> void:
	e.newcomer = false
	while e.level < level:
		Combat.grant_xp(e, Combat.xp_for_level(e.level))
	e.hp = e.max_hp
	e.mana = e.max_mana
	e.sta = e.max_sta


## docs/AI.md H1: friendly spells land on a friend of the same side in
## reach and sight, else on the caster; healing draws the fighters' threat.
func test_friendly_spells() -> void:
	var w = new_char("cleric")
	var p = w.player
	raise_to(p, 10)
	var friend = adventurer_at(w, Vector2i(9, 5), "warrior", 10, "concord")
	friend.hp = 10
	var mana0: int = p.mana
	check(w.try_cast(p, "mend", friend.pos) and friend.hp > 10 and p.mana == mana0 - 15, "a cleric mends a friend of its side four tiles away, and pays the mana")
	check(w.events.filter(func(ev): return ev["type"] == "heal" and ev.get("from", Vector2i(-1, -1)) == p.pos).size() == 1, "the heal is shown coming from the healer")
	# Another side, a ghost, a creature: the spell falls back on the caster.
	var other = adventurer_at(w, Vector2i(5, 9), "warrior", 10, "host")
	other.hp = 10
	p.hp = p.max_hp - 30
	p.cast_cd = 0
	check(w.try_cast(p, "mend", other.pos) and other.hp == 10 and p.hp > p.max_hp - 30, "one of another side is not healed: the caster is")
	var wolf = w.spawn_npc("wolf", Vector2i(2, 5))
	wolf.hp = 5
	p.cast_cd = 0
	w.try_cast(p, "mend", wolf.pos)
	check(wolf.hp == 5, "nor a creature")
	friend.ghost = true
	friend.hp = 10
	p.cast_cd = 0
	w.try_cast(p, "mend", friend.pos)
	check(friend.hp == 10, "nor a ghost")
	friend.ghost = false
	# Out of reach or out of sight: refused, nothing spent.
	w.occupancy.erase(friend.pos)
	friend.pos = Vector2i(12, 5)
	w.occupancy[friend.pos] = friend.id
	p.cast_cd = 0
	mana0 = p.mana
	check(not w.try_cast(p, "mend", friend.pos) and p.mana == mana0 and friend.hp == 10, "a friend seven tiles away is out of reach")
	w.occupancy.erase(friend.pos)
	friend.pos = Vector2i(9, 5)
	w.occupancy[friend.pos] = friend.id
	w.map.set_tile(Vector2i(7, 5), Tiles.WALL)
	check(not w.try_cast(p, "mend", friend.pos) and p.mana == mana0 and friend.hp == 10, "nor through a wall")
	w.map.set_tile(Vector2i(7, 5), Tiles.GRASS)
	# An empty tile: the caster.
	p.hp = p.max_hp - 30
	check(w.try_cast(p, "mend", Vector2i(3, 3)) and p.hp > p.max_hp - 30, "aimed at nobody, it heals the caster")
	# In town too.
	w.map.safe_rect = Rect2i(0, 0, 14, 14)
	check(w.map.is_safe(friend.pos), "(the ground is a town)")
	p.cast_cd = 0
	check(w.try_cast(p, "mend", friend.pos) and friend.hp > 10, "healing a friend works inside a town")
	w.map.safe_rect = Rect2i(0, 0, 0, 0)
	# A wolf fighting the friend turns some of its anger on the healer.
	var biter = w.spawn_npc("wolf", Vector2i(10, 6))
	biter.threat[friend.id] = 1000
	friend.hp = 10
	p.cast_cd = 0
	w.try_cast(p, "mend", friend.pos)
	check(int(biter.threat.get(p.id, 0)) > 0, "a wolf fighting the friend gains threat on the healer")
	# A level 1 cleric cannot cast Greater Mend on anyone.
	var young = new_char("cleric")
	var mate = adventurer_at(young, Vector2i(7, 5), "warrior", 3, "concord")
	mate.hp = 5
	check(not young.try_cast(young.player, "greater_mend", mate.pos) and mate.hp == 5, "a level 1 cleric cannot cast Greater Mend on anyone")
	# An adventurer cleric heals a hurt friend of its side nearby, and you
	# hear about it when it is you.
	var aw = open_world()
	var healer = adventurer_at(aw, Vector2i(5, 8), "cleric", 12, "concord", {"loyal": 1.0})
	var hurt = adventurer_at(aw, Vector2i(8, 8), "warrior", 12, "concord")
	hurt.hp = hurt.max_hp / 4
	var before: int = hurt.hp
	Brain.think(aw, healer)
	check(hurt.hp > before, "an adventurer cleric heals a hurt adventurer of its side")
	aw.player.hp = aw.player.max_hp / 4
	aw.player.side = "concord"
	healer.cast_cd = 0
	aw.events.clear()
	# A new tick: the senses see who is hurt as each tick begins.
	Senses.rebuild(aw)
	Brain.think(aw, healer)
	check(aw.events.filter(func(ev): return ev["type"] == "info" and str(ev["text"]).contains("mends you")).size() == 1, "and you are told when it mends you")
	# It heals itself when hurt (before H1 clerics never did).
	healer.hp = healer.max_hp / 2
	healer.cast_cd = 0
	before = healer.hp
	Brain.think(aw, healer)
	check(healer.hp > before, "a hurt adventurer cleric heals itself")


## docs/AI.md H2: cures, learned spells, scrolls, casting while held.
func test_cures() -> void:
	var w = new_char("cleric")
	var p = w.player
	raise_to(p, 12)
	p.inventory["scroll_cure_poison"] = 1
	check(w.use_item(p, "scroll_cure_poison") and p.learned.has("cure_poison") and int(p.inventory.get("scroll_cure_poison", 0)) == 0, "a cleric reads the scroll and learns Cure Poison")
	# 1. Poison cured.
	w.apply_effect(p, "poisoned", 200, 5)
	p.effect_source["poisoned"] = p.id
	var mana0: int = p.mana
	check(w.try_cast(p, "cure_poison", p.pos), "Cure Poison is cast")
	check(not p.effects.has("poisoned") and not p.effect_power.has("poisoned") and not p.effect_source.has("poisoned"), "the poison is gone from every table")
	check(p.mana == mana0 - 12 and p.cast_cd > 0, "the mana and the cooldown are spent")
	var hp0: int = p.hp
	for i in range(40):
		w.step()
	check(p.hp >= hp0, "no more poison damage arrives")
	# 2. Nothing to cure.
	p.cast_cd = 0
	mana0 = p.mana
	check(not w.try_cast(p, "cure_poison", p.pos) and p.mana == mana0, "with nothing to cure it is refused, nothing spent")
	# 3. Purify on a friend.
	var friend = adventurer_at(w, Vector2i(8, 5), "warrior", 10, "concord")
	w.apply_effect(friend, "bleeding", 200, 3)
	w.apply_effect(friend, "burning", 200, 6)
	friend.hp = friend.max_hp / 2
	var fh: int = friend.hp
	check(w.try_cast(p, "purify", friend.pos) and not friend.effects.has("bleeding") and not friend.effects.has("burning") and friend.hp > fh,
		"Purify ends bleeding and burning on a friend and heals it")
	friend.hp = friend.max_hp
	p.cast_cd = 0
	mana0 = p.mana
	check(not w.try_cast(p, "purify", friend.pos) and p.mana == mana0, "on a healthy friend with nothing to cure it is refused")
	friend.hp = friend.max_hp - 40
	check(w.try_cast(p, "purify", friend.pos) and friend.hp > friend.max_hp - 40, "on a hurt friend with nothing to cure it heals")
	# 4. Only a cleric has Purify; Release comes from a scroll.
	var mw = new_char("mage")
	var mage = mw.player
	raise_to(mage, 10)
	check(not mw.try_cast(mage, "purify", mage.pos), "a mage cannot cast Purify")
	mw.apply_effect(mage, "rooted", 100)
	check(not mw.try_cast(mage, "release", mage.pos), "nor Release before reading the scroll")
	mage.inventory["scroll_release"] = 2
	check(mw.use_item(mage, "scroll_release") and mage.learned.has("release"), "the mage reads the Scroll of Release")
	mage.item_cd = 0
	check(not mw.use_item(mage, "scroll_release") and int(mage.inventory["scroll_release"]) == 1, "reading it twice is refused, and the scroll kept")
	check(mw.try_cast(mage, "release", mage.pos) and not mage.effects.has("rooted"), "then Release frees it")
	var text: String = JSON.stringify(mw.save_state())
	var mw2 = new_char("mage")
	mw2.load_state(JSON.parse_string(text))
	check(mw2.player.learned.has("release"), "what it learned survives a save")
	check(mw2.set_hot(mw2.player, 3, "spell", "release") and not mw2.set_hot(mw2.player, 4, "spell", "cure_poison"), "a learned spell goes on a quick slot; an unlearned one does not")
	# 5. Who may read the scroll.
	var ww = new_char("warrior")
	raise_to(ww.player, 20)
	ww.player.inventory["scroll_release"] = 1
	check(not ww.use_item(ww.player, "scroll_release") and int(ww.player.inventory["scroll_release"]) == 1, "a warrior cannot read it, and keeps it")
	var low = new_char("mage")
	raise_to(low.player, 5)
	low.player.inventory["scroll_release"] = 1
	check(not low.use_item(low.player, "scroll_release") and not low.player.learned.has("release"), "a level 5 mage is refused")
	# 6. Released while paralysed, then steadied; nothing else through a hold.
	mage.cast_cd = 0
	mw.apply_effect(mage, "paralysed", 60)
	check(mw.try_cast(mage, "release", mage.pos) and not mage.effects.has("paralysed") and mw.has_effect(mage, "steadied"), "a paralysed mage that knows Release frees itself, and is steadied")
	mage.effects.erase("steadied")
	mage.cast_cd = 0
	mw.apply_effect(mage, "paralysed", 60)
	check(not mw.try_cast(mage, "spark", mage.pos + Vector2i(1, 0)), "but cannot cast Spark while paralysed")
	# 7. Dazed: nothing works.
	mage.effects.clear()
	mw.apply_effect(mage, "dazed", 20)
	mw.apply_effect(mage, "rooted", 60)
	check(not mw.try_cast(mage, "release", mage.pos), "a dazed mage cannot cast Release")
	mw.apply_effect(mage, "paralysed", 60)
	check(not mw.try_cast(mage, "release", mage.pos), "nor one both paralysed and dazed")
	# 8. A cleric frees a rooted friend; not another side; not through a wall.
	p.learned.append("release")
	p.cast_cd = 0
	w.occupancy.erase(friend.pos)
	friend.pos = Vector2i(9, 5)
	w.occupancy[friend.pos] = friend.id
	w.apply_effect(friend, "rooted", 100)
	check(w.try_cast(p, "release", friend.pos) and not friend.effects.has("rooted"), "a cleric frees a rooted friend four tiles away")
	var enemy = adventurer_at(w, Vector2i(5, 9), "warrior", 10, "host")
	w.apply_effect(enemy, "rooted", 100)
	p.cast_cd = 0
	check(not w.try_cast(p, "release", enemy.pos) and enemy.effects.has("rooted"), "not one of another side")
	w.apply_effect(friend, "rooted", 100)
	w.map.set_tile(Vector2i(7, 5), Tiles.WALL)
	p.cast_cd = 0
	check(not w.try_cast(p, "release", friend.pos) and friend.effects.has("rooted"), "not through a wall")
	w.map.set_tile(Vector2i(7, 5), Tiles.GRASS)
	# 9. Released from a gladiator's paralysis: steadied, cannot be paralysed again at once.
	friend.effects.clear()
	w.apply_effect(friend, "paralysed", 60)
	p.cast_cd = 0
	w.try_cast(p, "release", friend.pos)
	check(not friend.effects.has("paralysed") and not w.apply_effect(friend, "paralysed", 60), "released, a warrior cannot be paralysed again while steadied")
	# 11. Adventurer clerics cure themselves and their friends.
	var aw = open_world()
	var cleric = adventurer_at(aw, Vector2i(5, 8), "cleric", 12, "concord", {"loyal": 1.0})
	aw.apply_effect(cleric, "poisoned", 200, 5)
	# Between the heal's 60% and the cure's 70%: under 60% it heals first.
	cleric.hp = int(cleric.max_hp * 0.65)
	Reflexes.spells(aw, cleric)
	check(not cleric.effects.has("poisoned"), "an adventurer cleric cures its own poison under 70% health")
	var mate = adventurer_at(aw, Vector2i(8, 8), "warrior", 12, "concord")
	aw.apply_effect(mate, "bleeding", 200, 3)
	mate.hp = mate.max_hp / 2 + 5
	cleric.hp = cleric.max_hp
	cleric.cast_cd = 0
	Senses.rebuild(aw)
	Reflexes.spells(aw, cleric)
	check(not mate.effects.has("bleeding"), "and purifies a bleeding friend")
	# 12. The tables.
	for id in Data.SPELLS:
		if Data.SPELLS[id].get("learned", false):
			for c in Data.CLASSES:
				check(not Data.CLASSES[c]["spells"].has(id), "%s is learned, never a class's (%s)" % [id, c])
	for id in Data.ITEMS:
		if Data.ITEMS[id].has("teaches"):
			check(Data.SPELLS.has(Data.ITEMS[id]["teaches"]), "%s teaches a real spell" % id)


## docs/AI.md H3: warrior spells, paid in health and stamina.
func test_warrior_spells() -> void:
	var w = new_char("warrior")
	var p = w.player
	raise_to(p, 8)
	var magic0: int = int(p.skills.get("magic", 0))
	var practice0: String = str(p.practice)
	w.apply_effect(p, "paralysed", 60)
	var hp0: int = p.hp
	var price: int = maxi(1, p.max_hp * 10 / 100)
	check(w.try_cast(p, "break_free", p.pos), "a paralysed level 8 warrior breaks free")
	check(not p.effects.has("paralysed") and w.has_effect(p, "steadied"), "it is free, and steadied")
	check(p.hp == hp0 - price and p.sta == p.max_sta - 25, "for a tenth of its health and 25 stamina")
	check(p.cast_cd == 0 and int(p.skills.get("magic", 0)) == magic0 and str(p.practice) == practice0, "with no cast cooldown and no Magic practice")
	# Twice in a row: the second waits 200 ticks.
	w.apply_effect(p, "rooted", 60)
	check(not w.try_cast(p, "break_free", p.pos) and p.effects.has("rooted"), "a second Break Free at once is refused")
	w.tick += 200
	p.sta = p.max_sta
	check(w.try_cast(p, "break_free", p.pos) and not p.effects.has("rooted"), "after 200 ticks it works again")
	# Poison, bleeding, burning at once.
	w.tick += 200
	p.effects.clear()
	w.apply_effect(p, "poisoned", 100, 5)
	w.apply_effect(p, "bleeding", 100, 3)
	w.apply_effect(p, "burning", 100, 6)
	p.sta = p.max_sta
	check(w.try_cast(p, "break_free", p.pos) and not p.effects.has("poisoned") and not p.effects.has("bleeding") and not p.effects.has("burning"), "poison, bleeding and burning go at once")
	# The price is never paid with its life; tired, nothing.
	w.tick += 200
	w.apply_effect(p, "rooted", 60)
	p.hp = price
	p.sta = p.max_sta
	check(not w.try_cast(p, "break_free", p.pos) and p.hp == price and p.sta == p.max_sta, "with health at or under the price it is refused")
	p.hp = p.max_hp
	p.sta = 10
	check(not w.try_cast(p, "break_free", p.pos) and p.sta == 10, "too tired: refused")
	p.sta = p.max_sta
	p.effects.clear()
	check(not w.try_cast(p, "break_free", p.pos) and p.sta == p.max_sta, "nothing to shake off: refused, nothing spent")
	w.apply_effect(p, "paralysed", 60)
	w.apply_effect(p, "dazed", 20)
	check(not w.try_cast(p, "break_free", p.pos), "dazed: refused")
	p.effects.clear()
	# Aimed at a friend, it still acts on the caster only.
	var mate = adventurer_at(w, Vector2i(6, 5), "warrior", 10, "concord")
	w.apply_effect(mate, "rooted", 100)
	w.apply_effect(p, "rooted", 100)
	check(w.try_cast(p, "break_free", mate.pos) and not p.effects.has("rooted") and mate.effects.has("rooted"), "aimed at a friend, Break Free frees only the caster")
	# Frenzy: blows a quarter quicker for 200 ticks.
	raise_to(p, 12)
	p.effects.clear()
	var dummy = w.spawn_npc("wolf", p.pos + Vector2i(0, 1))
	dummy.max_hp = 100000
	dummy.hp = dummy.max_hp
	p.heading = Vector2i(0, 1)
	p.attack_cd = 0
	w.try_attack(p)
	var usual: int = p.attack_cd
	check(w.try_cast(p, "frenzy", p.pos) and w.has_effect(p, "frenzy"), "Frenzy starts")
	check(not w.try_cast(p, "frenzy", p.pos), "a second Frenzy while it runs is refused")
	p.attack_cd = 0
	w.try_attack(p)
	check(p.attack_cd == int(round(usual * 0.75)), "the next blow comes three quarters as soon (%d against %d)" % [p.attack_cd, usual])
	var text: String = JSON.stringify(w.save_state())
	var w2 = new_char("warrior")
	w2.load_state(JSON.parse_string(text))
	check(w2.has_effect(w2.player, "frenzy") and int(w2.player.spell_ready.get("frenzy", 0)) == int(p.spell_ready["frenzy"]), "a running Frenzy and the techniques' cooldowns survive a save")
	for i in range(201):
		w.step()
	p.attack_cd = 0
	p.sta = p.max_sta
	w.try_attack(p)
	check(not w.has_effect(p, "frenzy") and p.attack_cd == usual, "after 200 ticks the blows are back to their pace")
	# The same for a hunter's shots.
	var hw = new_char("hunter")
	var h = hw.player
	raise_to(h, 12)
	h.equipment["weapon"] = "short_bow"
	h.inventory["arrow"] = 50
	var mark = hw.spawn_npc("wolf", h.pos + Vector2i(3, 0))
	mark.max_hp = 100000
	mark.hp = mark.max_hp
	hw.try_shoot(h, mark.pos)
	var shot_cd: int = h.attack_cd
	hw.try_cast(h, "frenzy", h.pos)
	h.attack_cd = 0
	hw.try_shoot(h, mark.pos)
	check(h.attack_cd == int(round(shot_cd * 0.75)), "Frenzy quickens a hunter's shots too (%d against %d)" % [h.attack_cd, shot_cd])
	# Who has them.
	for c in ["warrior", "hunter", "gladiator"]:
		check(Data.CLASSES[c]["spells"].has("break_free") and Data.CLASSES[c]["spells"].has("frenzy"), "%s has Break Free and Frenzy" % c)
	for c in ["paladin", "mage", "cleric", "assassin", "wanderer"]:
		check(not Data.CLASSES[c]["spells"].has("break_free") and not Data.CLASSES[c]["spells"].has("frenzy"), "%s has neither" % c)
	var young = new_char("warrior")
	raise_to(young.player, 7)
	young.apply_effect(young.player, "rooted", 60)
	check(not young.try_cast(young.player, "break_free", young.player.pos), "a level 7 warrior cannot cast Break Free")
	young.player.inventory["scroll_release"] = 1
	check(not young.use_item(young.player, "scroll_release"), "nor read the Scroll of Release")
	# An adventurer gladiator paralysed in a fight breaks free.
	var aw = open_world()
	var g = adventurer_at(aw, Vector2i(10, 10), "gladiator", 12, "concord")
	var foe = aw.spawn_npc("wolf", Vector2i(11, 10))
	foe.target_id = g.id
	aw.apply_effect(g, "paralysed", 60)
	Senses.rebuild(aw)
	Reflexes.spells(aw, g)
	check(not g.effects.has("paralysed"), "an adventurer gladiator paralysed in a fight breaks free")


## docs/AI.md G1: a beast does not start on a character ten levels above it.
func test_level_gap() -> void:
	var w = open_world()
	var p = w.player
	raise_to(p, 20)
	var rat = w.spawn_npc("rat", p.pos + Vector2i(1, 0))
	for i in range(200):
		w.step()
	check(rat.target_id == -1 and rat.threat.is_empty(), "a level 1 rat beside a level 20 character leaves it alone")
	check(w.ignores(rat, p), "(and the view can tell)")
	# Struck, it fights back.
	p.heading = rat.pos - p.pos
	p.skills["melee"] = 0
	rat.max_hp = 100000
	rat.hp = rat.max_hp
	var struck := false
	for i in range(200):
		if p.attack_cd == 0:
			var before: int = rat.hp
			w.try_attack(p)
			if rat.hp < before:
				struck = true
		w.step()
		if struck and rat.target_id == p.id:
			break
	check(struck and rat.target_id == p.id, "struck, it turns on the character")
	# The same rat goes for a level 5 one at once.
	var lw = open_world()
	raise_to(lw.player, 5)
	var rat2 = lw.spawn_npc("rat", lw.player.pos + Vector2i(1, 0))
	for i in range(Data.DECISION_TICKS * 2 + 1):
		lw.step()
	check(rat2.target_id == lw.player.id, "a level 5 character is attacked")
	# The gap: 9 is attacked, 10 is not.
	var gw = open_world()
	var beast = gw.spawn_npc("wolf", Vector2i(10, 10))
	beast.level = 10
	var nine = adventurer_at(gw, Vector2i(12, 12), "warrior", 19, "concord")
	var ten = adventurer_at(gw, Vector2i(14, 14), "warrior", 20, "concord")
	check(not gw.ignores(beast, nine) and gw.ignores(beast, ten), "a level 10 beast starts on a level 19 character, not a level 20")
	beast.boss = true
	check(not gw.ignores(beast, ten), "a boss starts on anyone")
	beast.boss = false
	var soldier = gw.spawn_npc("concord_patrol", Vector2i(3, 3))
	var enemy = adventurer_at(gw, Vector2i(4, 3), "warrior", 50, "host")
	check(not gw.ignores(soldier, enemy), "a soldier starts on an enemy of any level")
	soldier.threat.clear()
	for i in range(Data.DECISION_TICKS * 2 + 1):
		gw.step()
	check(soldier.target_id == enemy.id, "and does")
	# Two in range: the rat goes for the weak one.
	var tw = open_world()
	raise_to(tw.player, 30)
	var weak = adventurer_at(tw, Vector2i(9, 5), "warrior", 5, "concord")
	var rat3 = tw.spawn_npc("rat", Vector2i(7, 5))
	# One decision, with nobody else moving (a level 5 warrior kills a rat fast).
	tw.tick = (tw.tick / tw.decision_ticks() + 1) * tw.decision_ticks() - rat3.id % tw.decision_ticks()
	Senses.rebuild(tw)
	check(tw._choose_target(rat3) == weak and not rat3.threat.has(tw.player.id), "with a level 5 and a level 30 character in range, the rat goes for the level 5")


func test_determinism() -> void:
	var a: String = scripted_run(7)
	check(a == scripted_run(7), "same seed and inputs give the same world")
	check(a != scripted_run(8), "a different seed gives a different world")


## P3 (docs/PEOPLE.md 5): townsfolk walk errands, queue at the counter, step
## aside for you; adventurers come to town to restock and go back out.
func test_living_towns() -> void:
	var m = MapLoader.load_file("res://maps/valemoor.json")
	var w = World.new(7, m)
	# The player waits in a corner of town, out of everyone's way (out in the
	# fields wolves would kill it and it would wake on the fountain).
	w.spawn_player(m.safe_rect.position + Vector2i(1, 1), "warrior")
	w.populate()
	var spots: Dictionary = w.town_spots()
	var merchant = w.entities[spots["merchant"]["folk"]]
	check(merchant.vendor and w.distance(spots["merchant"]["tile"], merchant.pos) == 1 and m.is_safe(spots["merchant"]["tile"]),
		"the merchant's counter is the tile in front of the merchant")
	var folk: Array = []
	for id in w.entities:
		if w.is_townsfolk(w.entities[id]):
			folk.append(w.entities[id])
	check(folk.size() >= 4 and folk.size() <= 10, "Valemoor has four to ten townsfolk (%d)" % folk.size())
	var at_counter_max := 0
	var queued_max := 0
	var still := {}
	var last := {}
	for t in range(12000):
		w.step()
		var at_counter := 0
		for f in folk:
			if f.pos == spots["merchant"]["tile"]:
				at_counter += 1
		at_counter_max = maxi(at_counter_max, at_counter)
		queued_max = maxi(queued_max, w.spot_queue("merchant").size())
		if t % 1200 == 0:
			for f in folk:
				if last.get(f.id, Vector2i(-9, -9)) == f.pos and f.wait_until <= w.tick:
					still[f.id] = int(still.get(f.id, 0)) + 1
				last[f.id] = f.pos
	var fewest := 999
	for f in folk:
		fewest = mini(fewest, f.errands_done)
	check(fewest >= 10, "in ten minutes every townsperson finishes at least ten errands (fewest %d)" % fewest)
	var stuck := 0
	for id in still:
		stuck = maxi(stuck, int(still[id]))
	check(stuck <= 2, "nobody stands stuck minute after minute (worst %d)" % stuck)
	check(at_counter_max == 1 and queued_max >= 2, "the merchant serves one at a time while others wait their turn (longest line %d)" % queued_max)
	# You are never blocked by a townsperson: walking into one swaps places.
	var p = w.player
	var someone = folk[0]
	w.occupancy.erase(p.pos)
	w.occupancy.erase(someone.pos)
	p.pos = spots["fountain"] + Vector2i(0, 2)
	someone.pos = p.pos + Vector2i(1, 0)
	w.occupancy[p.pos] = p.id
	w.occupancy[someone.pos] = someone.id
	p.move_cd = 0
	var was: Vector2i = p.pos
	check(w.try_move(p, Vector2i(1, 0)) and p.pos == was + Vector2i(1, 0) and someone.pos == was, "walking into a townsperson swaps places with them")
	# An adventurer out of potions goes to the merchant, restocks, and goes back.
	var gate: Vector2i = spots["gate"][0]
	var a = adventurer_at(w, gate + Vector2i(0, -6), "warrior", 8)
	a.home = gate + Vector2i(0, -25)
	a.inventory["red_potion"] = 0
	a.inventory["hide"] = 5
	a.gold = 600
	var went := false
	var restocked := false
	for t in range(6000):
		w.step()
		if a.activity == "town":
			went = true
		if int(a.inventory.get("red_potion", 0)) >= int(a.kit["red"]):
			restocked = true
		if restocked and a.activity != "town" and a.activity != "":
			break
	check(went, "an adventurer out of potions heads to town")
	check(restocked, "and buys its potions back at the counter (%d red, %d gold)" % [int(a.inventory.get("red_potion", 0)), a.gold])
	for t in range(3000):
		w.step()
		if w.distance(a.pos, a.home) <= 22:
			break
	check(w.distance(a.pos, a.home) <= 22, "then walks back to its hunting ground")


func session_world(peak: int, at_hour: float):
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(7, first)
	w.sessions = true
	w.online_peak = peak
	w.hour = at_hour
	w.spawn_player(first.spawn, "warrior")
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	w.start_sessions()
	return w


func online_bodies(w) -> Array:
	var found: Array = []
	for z in w.zones:
		for id in w.zones[z]["entities"]:
			if w.zones[z]["entities"][id].kind == "adventurer":
				found.append(w.zones[z]["entities"][id])
	return found


## P4 (docs/PEOPLE.md 7.6): a roster of players and characters; who is
## online follows the hour; nobody vanishes mid-fight; they come back where
## and as they left.
func test_sessions() -> void:
	check(absf(Sessions.share(5.0, false) - 0.35) < 0.01 and Sessions.share(21.0, false) >= 0.98, "fewest online at 5 am, most in the evening")
	var w = session_world(60, 21.0)
	check(w.roster["chars"].size() >= 3000 and w.roster["players"].size() >= 1800, "the roster holds 3,000 characters of 1,800 players")
	var low := 0
	for c in w.roster["chars"]:
		if int(c["spec"].get("level", 99)) < 15:
			low += 1
	check(low > 750 and low < 1050, "about 30%% of them are below level 15 (%d)" % low)
	var bodies: Array = online_bodies(w)
	check(bodies.size() == Sessions.target(w) and int(w.roster["online"]) == bodies.size(), "at 9 pm the online count is what the hour asks for (%d of %d)" % [bodies.size(), Sessions.target(w)])
	var per_player := {}
	var isle_ok := true
	for e in bodies:
		var c: Dictionary = w.roster["chars"][e.record]
		per_player[int(c["player"])] = int(per_player.get(int(c["player"]), 0)) + 1
		if e.level >= Data.ISLE_LEVEL_CAP and WorldSpec.AREAS[str(c["zone"])]["landmass"] == "isle":
			isle_ok = false
	var twice := 0
	for p in per_player:
		if int(per_player[p]) > 1:
			twice += 1
	check(twice == 0, "no player has two characters online")
	check(isle_ok, "nobody past the Isle's cap logs in on the Isle")
	# Logging out in the field: never mid-fight, then ten seconds standing still.
	var a = null
	for e in bodies:
		var z: String = w.roster["chars"][e.record]["zone"]
		if not w.zones[z]["map"].is_safe(e.pos) and w.zones[z]["map"].town == "":
			a = e
			break
	var zone: String = w.roster["chars"][a.record]["zone"]
	w._use_zone(zone)
	# Alone in its zone, so no other character's fight holds it (P5).
	for id in w.entities.keys():
		var other = w.entities.get(id)
		if other != null and other.kind == "adventurer" and other != a:
			w.log_out(other)
	if a.group >= 0:
		Group.leave(w, a, "dismissed")
	a.threat.clear()
	# And no creature nearby to keep it fighting.
	for id in w.entities.keys():
		var near = w.entities.get(id)
		if near != null and near.kind == "npc" and w.distance(near.pos, a.pos) <= 16:
			w.occupancy.erase(near.pos)
			w.entities.erase(id)
	a.target_id = -1
	a.activity = ""
	var spot: Vector2i = w._free_near(a.pos + Vector2i(1, 0))
	var wolf = w.spawn_npc("wolf", spot)
	wolf.max_hp = 100000
	wolf.hp = 100000
	wolf.min_hit = 0
	wolf.max_hit = 0
	wolf.target_id = a.id
	a.session_end = w.tick
	w._use_zone(w.player.zone)
	for t in range(300):
		w.step()
	check(w.zones[zone]["entities"].has(a.id), "a character whose session is over does not leave mid-fight")
	w.zones[zone]["entities"].erase(wolf.id)
	w.zones[zone]["occupancy"].erase(wolf.pos)
	a.hp = a.max_hp
	var left_at := -1
	var gone_at := -1
	for t in range(400):
		w.step()
		if a.logout_at >= 0 and left_at < 0:
			left_at = w.tick
		if not w.zones[zone]["entities"].has(a.id):
			gone_at = w.tick
			break
	check(gone_at > 0 and left_at > 0 and gone_at - left_at >= Sessions.LOGOUT_TICKS - 1, "with the fight over it stands ten seconds, then leaves (%d ticks)" % (gone_at - left_at))
	var rec: Dictionary = w.roster["chars"][a.record]
	check(not rec["online"] and int(w.roster["players"][int(rec["player"])]["online"]) == -1, "its record is offline again")
	# Logging back in: same place, same character.
	var was_pos: Vector2i = a.pos
	var was_gold: int = a.gold
	var was_xp: int = a.xp
	var idx: int = a.record
	var r := RandomNumberGenerator.new()
	check(w.log_in(idx, 1000, r), "it can log in again")
	var back = w.body_of(idx)
	check(back != null and back.id == a.id and back.gold == was_gold and back.xp == was_xp and w.distance(back.pos, was_pos) <= 1,
		"it comes back where it left, as it left")
	# Late at night fewer are online: some wrap up and leave.
	w.hour = 5.0
	var before: int = int(w.roster["online"])
	for t in range(3000):
		w.step()
	check(int(w.roster["online"]) < before and int(w.roster["online"]) <= Sessions.target(w) + 12,
		"at 5 am the crowd thins (%d -> %d, target %d)" % [before, int(w.roster["online"]), Sessions.target(w)])
	# Saved and loaded, the roster and the people online are the same.
	var data: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	var w2 = session_world(60, 5.0)
	check(w2.load_state(data), "a world with sessions loads")
	check(int(w2.roster["online"]) == int(w.roster["online"]) and online_bodies(w2).size() == online_bodies(w).size(), "with the same people online")
	for t in range(200):
		w.step()
		w2.step()
	check(world_snapshot(w) == world_snapshot(w2), "and goes on exactly as the saved one would have")


## P5 (docs/PEOPLE.md 6.6): characters at war, courage, points, parties.
func test_war() -> void:
	var w = open_world()
	var c1 = adventurer_at(w, Vector2i(10, 10), "warrior", 30, "concord")
	var c2 = adventurer_at(w, Vector2i(12, 10), "warrior", 30, "concord")
	var u1 = adventurer_at(w, Vector2i(10, 12), "warrior", 30, "unsworn")
	var u2 = adventurer_at(w, Vector2i(12, 12), "warrior", 30, "unsworn")
	check(not w._can_harm(c1, c2) and w._can_harm(c1, u1), "the Concord strikes only the other side")
	check(w._can_harm(u1, c1) and w._can_harm(u1, u2), "the Unsworn strike anyone")
	w.map.landmass = "isle"
	check(not w._can_harm(u1, c1), "nobody fights other characters on the Isle")
	w.map.landmass = ""
	# Struck by an Unsworn, a Concord adventurer turns on it.
	w._damage(c1, 5, u1)
	w.tick = (w.tick / Data.DECISION_TICKS + 1) * Data.DECISION_TICKS - c1.id % Data.DECISION_TICKS
	Brain.think(w, c1)
	check(c1.target_id == u1.id and c1.activity == "fight", "struck by an enemy, it fights back")
	# Courage: a lone weak Unsworn leaves three strong Concord knights alone;
	# a strong bold one goes for a lone weak Concord.
	var k = open_world()
	k.occupancy.erase(k.player.pos)
	k.player.pos = Vector2i(19, 0)
	k.occupancy[k.player.pos] = k.player.id
	var weak = adventurer_at(k, Vector2i(5, 15), "warrior", 15, "unsworn", {"bold": 0.0})
	for i in range(3):
		adventurer_at(k, Vector2i(9 + i, 15), "warrior", 40, "concord")
	check(Inputs.brave_enough(k, weak, Senses.look(k, weak), 1.0) == null, "a lone weak Unsworn does not charge three Concord knights")
	var b = open_world()
	b.occupancy.erase(b.player.pos)
	b.player.pos = Vector2i(1, 1)
	b.occupancy[b.player.pos] = b.player.id
	var brute = adventurer_at(b, Vector2i(5, 15), "warrior", 40, "unsworn", {"bold": 1.0})
	var lone = adventurer_at(b, Vector2i(9, 15), "warrior", 20, "concord")
	check(Inputs.brave_enough(b, brute, Senses.look(b, brute), 1.0) == lone, "a strong bold one goes for a lone weak Concord")
	# Points for kills between sides: once in a while per victim, none for the weak.
	var p = open_world()
	var killer = adventurer_at(p, Vector2i(5, 5), "warrior", 30, "host")
	var victim = adventurer_at(p, Vector2i(6, 5), "warrior", 30, "concord")
	var before: int = int(killer.points.get("host", 0))
	p._kill(victim, killer)
	var got: int = int(killer.points.get("host", 0)) - before
	check(got == World.war_points_for(killer, victim) and got > 0, "killing a Concord pays one of the Host points (%d)" % got)
	victim.alive = true
	victim.hp = victim.max_hp
	p._kill(victim, killer)
	check(int(killer.points.get("host", 0)) - before == got, "the same victim pays nothing again so soon")
	var small = adventurer_at(p, Vector2i(8, 5), "warrior", 10, "concord")
	check(World.war_points_for(killer, small) == 0, "nor does one far below")
	var kin = adventurer_at(p, Vector2i(9, 5), "warrior", 30, "host")
	check(World.war_points_for(killer, kin) == World.war_points_for(killer, victim) / 4, "one of its own side pays a quarter")
	# Parties: friends log in together and keep together.
	var s = session_world(300, 21.0)
	var leaders := {}
	var members: Array = []
	for e in online_bodies(s):
		if e.group >= 0 and int(s.groups[e.group]["leader"]) != e.id:
			members.append(e)
	check(members.size() >= 5, "friends log in together as parties (%d members)" % members.size())
	for t in range(400):
		s.step()
	var close := 0
	var counted := 0
	for e in members:
		var z: String = s.roster["chars"][e.record]["zone"]
		var l = s.body_by_id(int(s.groups[e.group]["leader"])) if s.groups.has(e.group) else null
		if l != null and l.alive and e.alive and s.zones[z]["entities"].has(e.id):
			counted += 1
			if World.distance(l.pos, e.pos) <= 8:
				close += 1
	check(counted > 0 and close * 10 >= counted * 7, "and keep close to their leader (%d of %d)" % [close, counted])
	var soldiers := 0
	for c in s.roster["chars"]:
		if str(c["spec"].get("army", "")) != "":
			soldiers += 1
	check(soldiers > 20, "some of them serve in the armies (%d)" % soldiers)
	# The Marches: two sides meet and fight on their own.
	var m = MapLoader.load_file("res://maps/the_marches.json")
	var mw = World.new(3, m)
	mw.spawn_player(m.spawn, "warrior")
	var field := Vector2i(-1, -1)
	for y in range(10, m.height - 10, 3):
		for x in range(10, m.width - 10, 3):
			var t := Vector2i(x, y)
			if field.x < 0 and not m.is_blocked(t) and not m.is_safe(t) and World.distance(t, m.spawn) > 20:
				field = t
	for i in range(3):
		adventurer_at(mw, mw._free_near(field + Vector2i(i, 0)), "warrior", 30, "concord", {"bold": 1.0})
		adventurer_at(mw, mw._free_near(field + Vector2i(i, 3)), "warrior", 30, "unsworn", {"bold": 1.0})
	for t in range(2400):
		mw.step()
		if int(mw.stats.get("pvp_kills", 0)) > 0:
			break
	check(int(mw.stats.get("pvp_kills", 0)) > 0, "in the Marches the two sides fight to the death on their own")


func marches_world():
	var m = MapLoader.load_file("res://maps/the_marches.json")
	var w = World.new(3, m)
	w.spawn_player(m.spawn, "warrior")
	w.player.side = "concord"
	w.events_on = true
	return w


func place(w, e, at: Vector2i) -> void:
	if w.occupancy.get(e.pos, -1) == e.id:
		w.occupancy.erase(e.pos)
	e.pos = at
	w.occupancy[at] = e.id


func clear_squad(w) -> void:
	for id in w.event["squad"]:
		var sq = w.entities.get(int(id))
		if sq != null:
			w.occupancy.erase(sq.pos)
			w.entities.erase(sq.id)


## Phase H1 (docs/FACTIONS.md 7-8): the event clock, the Border, reputation.
func test_events() -> void:
	var w = marches_world()
	Events.tick(w)
	check(w.event.is_empty() and w.next_event >= Events.EVERY_MIN and w.next_event <= Events.EVERY_MAX, "the clock sets the first event 20-30 minutes ahead")
	w.tick = w.next_event
	Events.tick(w)
	check(str(w.event.get("kind", "")) == "border", "and starts the Border when the time comes")
	var r: Rect2i = Events.rect_of(w)
	var open := true
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if m_blocked(w, Vector2i(x, y)):
				open = false
	check(r.size == Vector2i(6, 6) and open, "the crossing is a 6x6 patch of open ground")
	var squad_ok: bool = w.event["squad"].size() == Events.SQUAD
	for id in w.event["squad"]:
		var sq = w.entities.get(int(id))
		squad_ok = squad_ok and sq != null and sq.faction == "host" and sq.guard_post
	check(squad_ok, "an enemy squad of the Host is posted on it")
	clear_squad(w)
	# Holding it alone for 180 s wins it and pays.
	var p = w.player
	place(w, p, r.position + Vector2i(2, 2))
	var pts: int = int(p.points.get("concord", 0))
	for i in range(Events.BORDER_HOLD - 1):
		Events.tick(w)
	check(not w.event.is_empty() and int(w.event["progress"]["concord"]) == Events.BORDER_HOLD - 1, "each second alone inside counts for your side")
	Events.tick(w)
	check(w.event.is_empty() and int(p.points.get("concord", 0)) == pts + Events.BORDER_POINTS and int(p.reputation.get("concord", 0)) == Events.BORDER_REPUTATION,
		"held for three minutes: 150 points and 50 reputation")
	check(not w.entities.has(-1) and w.next_event > w.tick, "and the next event is set")
	# Both sides inside: it freezes.
	w.tick = w.next_event
	Events.tick(w)
	clear_squad(w)
	r = Events.rect_of(w)
	place(w, p, r.position)
	var foe = w.spawn_npc("ember_soldier", r.position + Vector2i(3, 3))
	for i in range(10):
		Events.tick(w)
	check(int(w.event["progress"]["concord"]) == 0 and int(w.event["progress"]["host"]) == 0, "with both sides inside, nobody gains")
	w.occupancy.erase(foe.pos)
	w.entities.erase(foe.id)
	# Run out of time: nothing paid.
	pts = int(p.points.get("concord", 0))
	place(w, p, r.position - Vector2i(3, 3))
	w.tick = int(w.event["ends"])
	Events.tick(w)
	check(w.event.is_empty() and int(p.points.get("concord", 0)) == pts, "if nobody holds it in time, it ends with nothing paid")
	# Reputation: better prices, lost by hurting your own side.
	var q = open_world()
	var buyer = q.player
	buyer.side = "concord"
	var base_buy: int = Combat.buy_price(buyer, "red_potion")
	var base_sell: int = Combat.sell_price(buyer, "iron_helm")
	buyer.reputation["concord"] = Data.REPUTATION_FULL
	check(Combat.buy_price(buyer, "red_potion") < base_buy and Combat.sell_price(buyer, "iron_helm") > base_sell,
		"a full reputation buys cheaper and sells dearer (%d->%d, %d->%d)" % [base_buy, Combat.buy_price(buyer, "red_potion"), base_sell, Combat.sell_price(buyer, "iron_helm")])
	buyer.side = "host"
	buyer.reputation = {"host": 100}
	var own = q.spawn_npc("ember_soldier", buyer.pos + Vector2i(1, 0))
	q._damage(own, 1, buyer)
	check(int(buyer.reputation["host"]) == 95 and buyer.side == "unsworn", "striking a soldier of your own side costs 5 reputation (and makes a renegade)")
	buyer.side = "host"
	Events.change_reputation(q, buyer, 5000)
	check(int(buyer.reputation["host"]) == 195, "an event gives at most 100 at once")
	# Adventurers answer the call.
	var a_w = marches_world()
	a_w.tick = a_w.next_event if a_w.next_event > 0 else 0
	Events.start(a_w, "border")
	clear_squad(a_w)
	r = Events.rect_of(a_w)
	var loyal = adventurer_at(a_w, a_w._free_near(r.position + Vector2i(-8, 0)), "warrior", 30, "concord", {"loyal": 1.0})
	for t in range(1200):
		a_w.step()
		if r.has_point(loyal.pos):
			break
	check(loyal.activity == "event" and r.has_point(loyal.pos), "a loyal adventurer in the Marches walks into the crossing")
	# The event is saved with the world.
	var data: Dictionary = JSON.parse_string(JSON.stringify(a_w.save_state()))
	var b_w = marches_world()
	b_w.load_state(data)
	check(str(b_w.event.get("kind", "")) == "border" and Events.rect_of(b_w) == r and int(b_w.event["ends"]) == int(a_w.event["ends"]), "an event under way is saved and loaded")


func m_blocked(w, t: Vector2i) -> bool:
	return w.map.is_blocked(t) or w.map.is_safe(t)


## A world of a few bare zones (no creatures), the player in the first.
func bare_world(names: Array):
	var first = MapLoader.load_file("res://maps/%s.json" % names[0])
	var w = World.new(5, first)
	w.spawn_player(first.spawn, "warrior")
	w.player.side = "concord"
	for i in range(1, names.size()):
		var m = MapLoader.load_file("res://maps/%s.json" % names[i])
		w.zones[m.name] = {"map": m, "entities": {}, "occupancy": {}, "ground": {}}
	return w


## Phase H2 (docs/FACTIONS.md 7): the Relic and the Caravan.
func test_events_h2() -> void:
	# The Relic: dug up, carried, hunted, dropped, delivered.
	var w = bare_world(["the_marches", "thornhold", "cinderfall"])
	check(Events.start(w, "relic") and str(w.event["zone"]) == "the_marches", "the Relic is buried in open country")
	var at := Vector2i(int(w.event["at"][0]), int(w.event["at"][1]))
	var p = w.player
	place(w, p, w._free_near(at + Vector2i(-1, 0)))
	p.heading = at - p.pos
	var digs := 0
	while p.carrying == "" and digs < 20:
		p.attack_cd = 0
		p.sta = p.max_sta
		w.try_gather(p)
		digs += 1
	check(p.carrying == "relic" and digs == Events.RELIC_DIG_HITS, "it takes eight digs to bring it up (%d)" % digs)
	var hunters := 0
	for id in w.event["squad"]:
		var s = w.entities.get(int(id))
		if s != null and s.faction == "host" and int(s.threat.get(p.id, 0)) > 0:
			hunters += 1
	check(hunters == Events.RELIC_SQUAD, "a Host squad comes after the carrier")
	check(not w.sail("saltmere"), "no ship takes the Relic aboard")
	# Into Thornhold's area: the squad follows; the town stays shut to it.
	var drop: Dictionary = Events.relic_drop(w, "concord")
	w.travel("thornhold", drop["at"] + Vector2i(0, 12))
	Events.tick(w)
	check(str(w.event["squad_zone"]) == "thornhold" and w.zones["thornhold"]["entities"].has(int(w.event["squad"][0])), "the squad follows the carrier into the next area")
	var town: Rect2i = w.map.safe_rect
	place(w, p, Vector2i(town.position.x + town.size.x / 2, town.end.y))
	p.move_cd = 0
	check(not w.try_move(p, Vector2i(0, -1)), "a carrier cannot walk into a town")
	# Falling drops it where it fell; one dig picks it up again.
	var fell: Vector2i = p.pos
	w._kill(p, w.zones["thornhold"]["entities"][int(w.event["squad"][0])])
	check(p.carrying == "" and int(w.event["carrier"]) == -1 and str(w.event["zone"]) == "thornhold" and Vector2i(int(w.event["at"][0]), int(w.event["at"][1])) == fell and int(w.event["hits"]) == 1,
		"its carrier falls and the Relic lies there, one dig from being taken")
	var b = adventurer_at(w, w._free_near(fell + Vector2i(1, 0)), "warrior", 30, "concord")
	b.heading = fell - b.pos
	w.try_gather(b)
	check(b.carrying == "relic", "and someone else picks it up")
	place(w, b, drop["at"])
	var pts: int = int(b.points.get("concord", 0))
	Events.tick(w)
	check(w.event.is_empty() and b.carrying == "" and int(b.points.get("concord", 0)) == pts + Events.RELIC_POINTS and int(b.reputation.get("concord", 0)) == Events.RELIC_REPUTATION,
		"brought just outside Thornhold: 200 points and 60 reputation")
	# The Caravan: rolls from Saltmere into Thornhold's area and to its gate.
	var c = bare_world(["saltmere", "thornhold"])
	check(Events.start(c, "caravan"), "the Caravan sets out from Saltmere")
	var cv = Events.caravan(c)
	check(cv != null and cv.faction == "concord" and c.event["escort"].size() == Events.ESCORT and c.event["ambush"].size() >= 3,
		"with an escort of three, and ambushers waiting on the road")
	for id in c.event["ambush"]:
		var a = c.zones["saltmere"]["entities"].get(int(id))
		if a != null:
			c.zones["saltmere"]["occupancy"].erase(a.pos)
			c.zones["saltmere"]["entities"].erase(a.id)
	var crossed := false
	var arrived := false
	for t in range(900):
		Events.tick(c)
		if not c.event.is_empty() and str(c.event["zone"]) == "thornhold":
			crossed = true
		if c.event.is_empty():
			arrived = true
			break
	check(crossed and arrived, "it crosses into Thornhold's area and reaches the town (%s, %s)" % [crossed, arrived])
	# The Host's road: Cinderfall to its fort, Ashgate, on the Cinder Coast.
	var hc = bare_world(["cinderfall", "cinder_coast"])
	hc.player.side = "host"
	check(Events.start_caravan(hc, "host") and Events.caravan(hc).faction == "host", "the Host has a caravan of its own")
	for id in hc.event["ambush"]:
		var a2 = hc.zones["cinderfall"]["entities"].get(int(id))
		check(a2 == null or a2.faction == "concord", "waylaid by Concord soldiers")
		if a2 != null:
			hc.zones["cinderfall"]["occupancy"].erase(a2.pos)
			hc.zones["cinderfall"]["entities"].erase(a2.id)
	var reached := false
	for t in range(1200):
		Events.tick(hc)
		if hc.event.is_empty():
			reached = true
			break
	check(reached and hc.zones["cinder_coast"]["map"].town == "Ashgate" and hc.zones["cinder_coast"]["map"].side == "host", "and it reaches the fort of Ashgate")
	# Ambushed: whoever of the Host side was there shares the spoils.
	var d = bare_world(["saltmere", "thornhold"])
	d.player.side = "host"
	Events.start(d, "caravan")
	var wagon = Events.caravan(d)
	d._use_zone("saltmere")
	var raider = adventurer_at(d, d._free_near(wagon.pos + Vector2i(0, -3)), "warrior", 30, "host")
	Events.tick(d)
	d._kill(wagon, raider)
	var before: int = int(raider.points.get("host", 0))
	Events.tick(d)
	check(d.event.is_empty() and int(raider.points.get("host", 0)) == before + Events.CARAVAN_POINTS and int(raider.reputation.get("host", 0)) == Events.CARAVAN_REPUTATION,
		"plundered: the Host side who were there get 150 points and 40 reputation")
	check(not d.zones["saltmere"]["entities"].has(wagon.id), "and the wreck is cleared away")


## Phase W step 3 (PLAN 7.3a): each starting city has its own training
## grounds, alike in strength, with the Isle's beginner rules.
func test_training_grounds() -> void:
	var w = shipped_world()
	var counts := {}
	for city in Data.ORIGIN_CITIES:
		var cm = w.zones[city]["map"]
		var road := Vector2i(-1, -1)
		for at in cm.exits:
			if str(cm.exits[at]["kind"]) == "path":
				road = at
		check(road.x >= 0 and cm.is_safe(road) and str(cm.exits[road]["to"]) == city + "_fields", "%s has a road inside its walls to its training grounds" % city)
		var fields = w.zones[city + "_fields"]["map"]
		var wilds = w.zones[city + "_wilds"]["map"]
		check(fields.beginner() and wilds.beginner() and fields.town != "", "%s's grounds are beginner ground, with a camp" % city)
		var back := false
		for at in fields.exits:
			if str(fields.exits[at]["kind"]) == "path" and str(fields.exits[at]["to"]) == city:
				back = true
		check(back, "and a road back to %s" % city)
		var crossing := false
		for at in fields.exits:
			if str(fields.exits[at]["to"]) == city + "_wilds":
				crossing = true
		check(crossing, "%s's fields open onto its wilds" % city)
		var mix := {}
		for zone in [city + "_fields", city + "_wilds"]:
			for s in w.zones[zone]["map"].spawns:
				if s["template"] != "adventurer" and not Data.NPCS[s["template"]].get("townsfolk", false):
					mix[s["template"]] = int(mix.get(s["template"], 0)) + 1
		counts[city] = mix
		var trainer := false
		for s in fields.spawns:
			if s["template"] == "trainer":
				trainer = true
		check(trainer, "%s's camp has a trainer" % city)
	check(counts["thornhold"] == counts["saltmere"] and counts["saltmere"] == counts["cinderfall"], "every city's grounds hold the same creatures, so no start is easier (%s)" % str(counts["thornhold"]))
	# Dressed for their region, equal in strength.
	var looks := {}
	for city in Data.ORIGIN_CITIES:
		for id in w.zones[city + "_fields"]["entities"]:
			var c = w.zones[city + "_fields"]["entities"][id]
			if c.template == "wolf":
				looks[city] = [c.display_name, c.tint, c.max_hp, c.min_hit, c.max_hit]
				break
	check(looks["thornhold"][0] == "Wolf" and looks["saltmere"][0] == "Marsh Wolf" and looks["cinderfall"][0] == "Ember Wolf" and looks["saltmere"][1] != "",
		"each city's wolves look their own (%s, %s, %s)" % [looks["thornhold"][0], looks["saltmere"][0], looks["cinderfall"][0]])
	check(looks["thornhold"].slice(2) == looks["saltmere"].slice(2) and looks["saltmere"].slice(2) == looks["cinderfall"].slice(2), "and are just as strong")
	# The road there and back.
	var p = w.player
	p.newcomer = true
	p.side = "host"
	w.travel("cinderfall", w.zones["cinderfall"]["map"].spawn)
	var road2 := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at]["kind"]) == "path":
			road2 = at
	w.occupancy.erase(p.pos)
	p.pos = road2 + Vector2i(1, 0)
	w.occupancy[p.pos] = p.id
	p.move_cd = 0
	w.try_move(p, Vector2i(-1, 0))
	check(p.zone == "cinderfall_fields" and p.newcomer, "walking onto the road takes you to the grounds' camp, still a beginner")
	# Beginner rules there: no fights between characters, free deaths.
	var other = adventurer_at(w, w._free_near(p.pos + Vector2i(3, 0)), "warrior", 5, "concord")
	check(not w._can_harm(p, other) and not w._can_harm(other, p), "nobody fights other characters in the grounds")
	p.gold = 50
	var bag: int = p.inventory.size()
	w._kill(p, p)
	check(not p.ghost and p.gold == 50 and p.inventory.size() == bag, "dying there costs nothing")
	# The trainer's first quest.
	var t = shipped_world()
	t.travel("thornhold_fields", t.zones["thornhold_fields"]["map"].spawn)
	check(face_npc(t, "trainer") and t.talk(t.player) and t.player.quests.has("g_wolves"), "the trainer hands out the first quest")
	# Out of the city's town into its open field: no longer a beginner.
	var c = shipped_world()
	var q = c.player
	q.newcomer = true
	c.travel("thornhold", c.zones["thornhold"]["map"].spawn)
	var r: Rect2i = c.map.safe_rect
	var gate := Vector2i(r.position.x + r.size.x / 2, r.end.y - 1)
	c.occupancy.erase(q.pos)
	q.pos = gate
	c.occupancy[gate] = q.id
	q.move_cd = 0
	c.try_move(q, Vector2i(0, 1))
	check(not q.newcomer, "walking out of town into the world beyond ends the beginner days")
	# Adventurers born in a city's grounds belong to its faction.
	var s = session_world(300, 21.0)
	var wrong := 0
	var born := 0
	for e in online_bodies(s):
		var zone: String = str(s.roster["chars"][e.record]["zone"])
		var city: String = str(WorldSpec.AREAS.get(zone, {}).get("grounds_of", ""))
		if city != "":
			born += 1
			if e.side != Data.ORIGIN_CITIES[city]["faction"]:
				wrong += 1
	check(born > 0 and wrong == 0, "adventurers in a city's grounds are of its faction (%d there)" % born)


## Dungeon mines (PLAN 7.3b): bronze, silver and gold, each its own rock,
## harder in turn, on the floors the plan names.
func test_mines() -> void:
	check(Tiles.blocks(Tiles.BRONZE_ORE) and Tiles.blocks(Tiles.GOLD_ORE) and Tiles.blocks_sight(Tiles.SILVER_ORE), "mine rocks block like rock")
	var expect := {"old_cellars_2": Tiles.BRONZE_ORE, "spider_hollow_1": Tiles.BRONZE_ORE, "thornhold_cellars_2": Tiles.BRONZE_ORE,
		"sunken_crypt_2": Tiles.SILVER_ORE, "old_catacombs_1": Tiles.SILVER_ORE, "rime_caverns_2": Tiles.GOLD_ORE, "ember_deep_3": Tiles.GOLD_ORE}
	var maps: Dictionary = all_maps()
	for floor_name in expect:
		var m = maps[floor_name]
		var n := 0
		for y in range(m.height):
			for x in range(m.width):
				if m.get_tile(Vector2i(x, y)) == expect[floor_name]:
					n += 1
		check(n >= 6, "%s has a mine chamber (%d faces)" % [floor_name, n])
	var surface := 0
	for name in maps:
		if maps[name].kind == "area":
			for y in range(maps[name].height):
				for x in range(maps[name].width):
					if maps[name].get_tile(Vector2i(x, y)) in [Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE]:
						surface += 1
	check(surface == 0, "the metals are found only underground")
	# The skill each rock needs.
	var w = open_world()
	var p = w.player
	p.inventory["pickaxe"] = 1
	var face: Vector2i = p.pos + Vector2i(1, 0)
	p.heading = Vector2i(1, 0)
	var swing := func(tile: int, skill: int) -> bool:
		w.map.set_tile(face, tile)
		w.zones[w.map.name]["worked"] = {}
		p.skills["mining"] = skill
		p.attack_cd = 0
		p.sta = p.max_sta
		return w.try_gather(p)
	check(swing.call(Tiles.BRONZE_ORE, 0), "bronze can be mined from the first swing")
	check(not swing.call(Tiles.SILVER_ORE, 29) and swing.call(Tiles.SILVER_ORE, 30), "silver needs Mining 30")
	check(not swing.call(Tiles.GOLD_ORE, 59) and swing.call(Tiles.GOLD_ORE, 60), "gold needs Mining 60")
	# At the same skill bronze yields most often, then silver, then gold.
	var got := {}
	for tile in [Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE]:
		var item: String = World.GATHER[tile]["item"]
		p.inventory.erase(item)
		for i in range(400):
			swing.call(tile, 60)
		got[tile] = int(p.inventory.get(item, 0))
	check(got[Tiles.BRONZE_ORE] > got[Tiles.SILVER_ORE] and got[Tiles.SILVER_ORE] > got[Tiles.GOLD_ORE] and got[Tiles.GOLD_ORE] > 0,
		"at the same skill, bronze yields more often than silver, silver than gold (%s)" % str(got.values()))
	# A face that gave ore rests a while.
	w.map.set_tile(face, Tiles.GOLD_ORE)
	w.zones[w.map.name]["worked"] = {face: w.tick + 100}
	p.attack_cd = 0
	check(not w.try_gather(p), "a face that just gave ore must rest before giving again")
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	w2.load_state(JSON.parse_string(text))
	check(int(w2.zones[w2.map.name].get("worked", {}).get(face, 0)) == w.tick + 100, "and the rest is saved")
	check(Data.RECIPES["knight_sword"]["needs"].has("bronze_ore") and Data.RECIPES["runed_sword"]["needs"].has("gold_ore"), "the smith works the metals into the higher gear")


## Meditation, Survival, Stabbing, Luck and Hiding (PLAN 7.9): each trained
## by use, each doing what it says in the real rules.
func test_new_skills() -> void:
	# Meditation.
	var w = open_world()
	var m = w.spawn_player(Vector2i(12, 12), "mage")
	w.player = m
	m.mana = m.max_mana
	check(not w.try_meditate(m), "nobody meditates with full mana")
	m.mana = 0
	check(w.try_meditate(m) and m.meditating, "F6 sits a caster down to meditate")
	var before: int = m.mana
	run(w, World.TICKS_PER_SECOND)
	check(m.mana >= before + Combat.meditation_gain(m), "each second brings back mana (%d -> %d)" % [before, m.mana])
	check(int(m.practice.get("meditation", 0)) > 0 or int(m.skills["meditation"]) > 0, "and trains Meditation")
	var low: int = Combat.meditation_gain(m)
	m.skills["meditation"] = 100
	check(Combat.meditation_gain(m) > low * 3, "more skill, much faster (%d vs %d a second)" % [Combat.meditation_gain(m), low])
	m.move_cd = 0
	w.try_move(m, Vector2i(1, 0))
	check(not m.meditating, "moving stands you up")
	w.try_meditate(m)
	var wolf = w.spawn_npc("wolf", m.pos + Vector2i(0, 1))
	w._damage(m, 1, wolf)
	check(not m.meditating, "being hit breaks it")
	check(not w.try_meditate(m), "and not in the middle of a fight")
	# Survival: out of a fight the body mends faster.
	var s = open_world()
	var sv = s.player
	sv.skills["survival"] = 80
	sv.hp = 10
	sv.last_fight = s.tick
	var t0: int = sv.hp
	run(s, World.REGEN_INTERVAL)
	var in_fight: int = sv.hp - t0
	sv.hp = 10
	sv.last_fight = s.tick - Data.CALM_TICKS
	run(s, World.REGEN_INTERVAL)
	check(sv.hp - 10 > in_fight, "out of a fight, Survival mends faster (%d vs %d)" % [sv.hp - 10, in_fight])
	# Stabbing.
	var k = open_world()
	var rogue = k.spawn_player(Vector2i(12, 12), "rogue")
	rogue.equipment["weapon"] = "dagger"
	var warrior = k.spawn_player(Vector2i(14, 14), "warrior")
	warrior.equipment["weapon"] = "dagger"
	var raw: float = Combat.stab_chance(rogue)
	rogue.skills["stabbing"] = 100
	check(Combat.stab_chance(rogue) > raw * 2.0, "Stabbing raises the chance of a deep wound (%.2f -> %.2f)" % [raw, Combat.stab_chance(rogue)])
	warrior.skills["stabbing"] = 100
	check(Combat.stab_chance(warrior) < Combat.stab_chance(rogue), "rogues have the knack for it")
	var target = k.spawn_npc("wolf", rogue.pos + Vector2i(1, 0))
	target.max_hp = 100000
	target.hp = 100000
	rogue.heading = Vector2i(1, 0)
	rogue.skills["stabbing"] = 0
	for i in range(30):
		rogue.attack_cd = 0
		rogue.sta = rogue.max_sta
		k.try_attack(rogue)
	check(int(rogue.practice.get("stabbing", 0)) > 0 or int(rogue.skills["stabbing"]) > 0, "blows with a stabbing weapon train it")
	# Luck: more drops for the lucky.
	var drops := {}
	for luck in [0, 100]:
		var l = open_world()
		l.player.skills["luck"] = luck
		var n := 0
		for i in range(300):
			var prey = l.spawn_npc("wolf", Vector2i(10, 10))
			l._kill(prey, l.player)
			if l.ground.has(Vector2i(10, 10)) and not l.ground[Vector2i(10, 10)]["items"].is_empty():
				n += 1
			l.ground.clear()
			l.occupancy.erase(prey.pos)
			l.entities.erase(prey.id)
		drops[luck] = n
	check(drops[100] > drops[0], "Luck brings more drops (%d vs %d in 300 kills)" % [drops[100], drops[0]])
	# Hiding: a chance per try, trained either way.
	var h = open_world()
	var hider = h.player
	var tries := 0
	var hid := 0
	for i in range(40):
		hider.hidden = false
		hider.hide_ready = 0
		hider.sta = hider.max_sta
		tries += 1
		if h.try_hide(hider):
			hid += 1
	check(hid > 0 and hid < tries, "hiding is a chance: %d of %d tries worked" % [hid, tries])
	check(int(hider.practice.get("hiding", 0)) > 0 or int(hider.skills["hiding"]) > 0, "and every try trains Hiding")
	var weak: float = Combat.hide_chance(hider)
	hider.skills["hiding"] = 100
	check(Combat.hide_chance(hider) > weak + 0.3, "more skill, better odds (%.2f -> %.2f)" % [weak, Combat.hide_chance(hider)])
	hider.hidden = false
	hider.hide_ready = h.tick + 5
	check(not h.try_hide(hider), "keep pressing: tries come a moment apart")
	var hunter = h.spawn_npc("wolf", hider.pos + Vector2i(0, 2))
	hunter.target_id = hider.id
	hider.hidden = true
	check(not h._valid_target(hunter, hider), "hidden, creatures lose track")
	hider.ambush = true
	var prey2 = h.spawn_npc("wolf", hider.pos + Vector2i(2, 0))
	prey2.max_hp = 1000
	prey2.hp = 1000
	h._damage(prey2, 10, hider)
	check(prey2.hp == 1000 - 15 and not hider.ambush, "the first blow from hiding hits harder (%d)" % (1000 - prey2.hp))
	hider.hidden = true
	hider.move_cd = 0
	h.try_move(hider, Vector2i(-1, 0))
	check(not hider.hidden, "moving gives you away")


## The Assassin (owner, 2026-11-30): daggers, the deepest wounds, frail.
func test_assassin() -> void:
	var w = open_world()
	var a = w.spawn_player(Vector2i(12, 12), "assassin")
	var r = w.spawn_player(Vector2i(14, 12), "rogue")
	var pal = w.spawn_player(Vector2i(16, 12), "paladin")
	check(a.equipment.get("weapon", "") == "dagger" and a.max_mana == 0, "an Assassin starts with a dagger and no magic")
	check(a.max_hp < r.max_hp and a.max_hp < pal.max_hp and a.hp_gain < pal.hp_gain, "and is frailer than a Rogue or a Paladin (%d hp)" % a.max_hp)
	for x in [a, r]:
		x.equipment["weapon"] = "dagger"
		x.skills["stabbing"] = 60
	check(Combat.stab_chance(a) > Combat.stab_chance(r), "it lands deep wounds more often than a Rogue (%.2f vs %.2f)" % [Combat.stab_chance(a), Combat.stab_chance(r)])
	check(float(Data.CLASSES["assassin"]["mods"]["stab_damage"]) > 1.0 and not Data.CLASSES["rogue"]["mods"].has("stab_damage"), "and they cut deeper")
	check(Combat.can_use(a, "twin_blades") and Combat.can_use(a, "assassin_blades") and not Combat.can_use(a, "steel_sword") and not Combat.can_use(a, "war_axe"),
		"stabbing blades only: no swords or axes")
	check(not Combat.can_use(a, "wooden_shield") and not Combat.can_use(a, "kite_shield"), "no shield at all")
	check(Combat.can_use(a, "studded_leather") and not Combat.can_use(a, "chain_mail") and not Combat.can_use(a, "plate_armor") and not Combat.can_use(a, "iron_helm"),
		"light armour only, where a Paladin wears plate")
	check(Combat.can_use(pal, "plate_armor") and Combat.can_use(pal, "iron_helm"), "(the Paladin does)")
	# A deep wound from an Assassin hits harder than one from a Rogue.
	var dealt := {}
	for x in [a, r]:
		var t = w.spawn_npc("wolf", x.pos + Vector2i(0, 1))
		t.max_hp = 100000
		t.hp = 100000
		x.heading = Vector2i(0, 1)
		x.skills["stabbing"] = 100
		x.skills["melee"] = 100
		var stabs := 0
		var total := 0
		for i in range(300):
			x.attack_cd = 0
			x.sta = x.max_sta
			var before: int = t.hp
			var events_before: int = w.events.size()
			w.try_attack(x)
			for ev in w.events.slice(events_before):
				if ev["type"] == "stab":
					stabs += 1
					total += before - t.hp
		dealt[x.class_id] = float(total) / float(maxi(1, stabs))
		w.events.clear()
	check(dealt["assassin"] > dealt["rogue"], "its deep wounds hurt more (%.1f vs %.1f a stab)" % [dealt["assassin"], dealt["rogue"]])


## Stands the character in front of a new artisan of `template`.
func artisan(w, template: String):
	var p = w.player
	var a = w.spawn_npc(template, p.pos + Vector2i(1, 0))
	p.heading = Vector2i(1, 0)
	return a


## The trades (PLAN 7.3): Herbalism and Alchemy, Carpentry, Tailoring,
## Cooking, and Throwing.
func test_trades() -> void:
	var maps: Dictionary = all_maps()
	var seen := {}
	for name in maps:
		for s2 in maps[name].spawns:
			seen[s2["template"]] = true
	check(seen.has("carpenter") and seen.has("tailor") and seen.has("alchemist") and seen.has("cook"), "every artisan works in some town")
	var vm = maps["valemoor"]
	var herbs := 0
	for y in range(vm.height):
		for x in range(vm.width):
			if vm.get_tile(Vector2i(x, y)) == Tiles.HERB:
				herbs += 1
	check(herbs >= 10 and not Tiles.blocks(Tiles.HERB), "herb patches grow in the fields and can be walked over (%d in Valemoor)" % herbs)
	# Herbalism: a sickle, a herb, then the patch rests.
	var w = open_world()
	var p = w.player
	var patch: Vector2i = p.pos + Vector2i(0, 1)
	w.map.set_tile(patch, Tiles.HERB)
	p.heading = Vector2i(0, 1)
	check(not w.try_gather(p), "herbs need a sickle")
	p.inventory["sickle"] = 1
	var got := {}
	for i in range(200):
		w.zones[w.map.name]["worked"] = {}
		p.attack_cd = 0
		p.sta = p.max_sta
		w.try_gather(p)
	for h in ["redleaf", "bluebell", "sunroot"]:
		got[h] = int(p.inventory.get(h, 0))
	check(got["redleaf"] > got["bluebell"] and got["bluebell"] > got["sunroot"] and got["sunroot"] > 0, "redleaf is common, bluebell less, sunroot rare (%s)" % str(got.values()))
	check(int(p.practice.get("herbalism", 0)) > 0 or int(p.skills["herbalism"]) > 0, "and gathering trains Herbalism")
	# Alchemy at the alchemist, not at the smith.
	var smith = artisan(w, "smith")
	var reds: int = int(p.inventory.get("red_potion", 0))
	check(not w.craft(p, "red_potion"), "the smith brews no potions")
	w.occupancy.erase(smith.pos)
	w.entities.erase(smith.id)
	artisan(w, "alchemist")
	p.inventory["redleaf"] = 4
	check(w.craft(p, "red_potion") and int(p.inventory.get("red_potion", 0)) == reds + 2 and int(p.inventory["redleaf"]) == 2,
		"two redleaf brew two red potions at the alchemist")
	check(int(p.practice.get("alchemy", 0)) > 0 or int(p.skills["alchemy"]) > 0, "brewing trains Alchemy")
	check(not w.craft(p, "greater_red_potion"), "the greater potions need more Alchemy")
	# Antidote cures poison.
	p.inventory["antidote"] = 1
	w.apply_effect(p, "poisoned", 200, 3)
	p.item_cd = 0
	check(w.use_item(p, "antidote") and not p.effects.has("poisoned"), "an antidote cures poison")
	# Carpentry and Tailoring each at their own bench.
	var c = open_world()
	var q = c.player
	artisan(c, "carpenter")
	q.inventory["wood"] = 3
	check(c.craft(q, "arrow") and int(q.inventory.get("arrow", 0)) >= 15, "the carpenter makes the arrows now")
	check(int(q.practice.get("carpentry", 0)) > 0 or int(q.skills["carpentry"]) > 0, "training Carpentry")
	var t = open_world()
	var r = t.player
	artisan(t, "tailor")
	r.inventory["hide"] = 4
	r.inventory.erase("leather_armor")
	check(t.craft(r, "leather_armor") and int(r.inventory.get("leather_armor", 0)) == 1, "the tailor sews leather armour from hides")
	# Cooking: food restores stamina; the stew leaves you well fed.
	var k = open_world()
	var cook = k.player
	artisan(k, "cook")
	cook.skills["cooking"] = 30
	cook.inventory["raw_fish"] = 2
	cook.inventory["raw_meat"] = 2
	cook.inventory["redleaf"] = 1
	check(k.craft(cook, "hunters_stew") and int(cook.inventory.get("hunters_stew", 0)) == 1, "the cook makes a hunter's stew")
	cook.sta = 0
	cook.item_cd = 0
	k.use_item(cook, "hunters_stew")
	check(cook.sta >= 60 and cook.effects.has("well_fed"), "eating it restores stamina and leaves you well fed")
	cook.hp = 10
	run(k, World.TICKS_PER_SECOND * 3)
	check(cook.hp >= 13, "well fed, health comes back each second")
	check(Data.NPCS["wolf"]["drops"].any(func(d): return d[0] == "raw_meat"), "beasts leave meat to cook")
	# Throwing: knives from the bag, no bow.
	var h = open_world()
	var thrower = h.player
	thrower.inventory["throwing_knife"] = 20
	var mark = h.spawn_npc("wolf", thrower.pos + Vector2i(3, 0))
	mark.max_hp = 100000
	mark.hp = 100000
	thrower.item_cd = 0
	check(not h.use_item(thrower, "throwing_knife") and int(thrower.inventory["throwing_knife"]) == 20, "a thrown weapon is not used up as an item")
	for i in range(15):
		thrower.attack_cd = 0
		thrower.sta = thrower.max_sta
		h.try_throw(thrower, "throwing_knife", mark.pos)
	check(int(thrower.inventory["throwing_knife"]) == 5 and mark.hp < 100000, "knives are thrown and some hit (%d hp lost)" % (100000 - mark.hp))
	check(int(thrower.practice.get("throwing", 0)) > 0 or int(thrower.skills["throwing"]) > 0, "throwing trains Throwing")
	var far = h.spawn_npc("wolf", thrower.pos + Vector2i(8, 0))
	thrower.attack_cd = 0
	check(not h.try_throw(thrower, "throwing_knife", far.pos), "out of throwing range")


## Quests of the new towns, and the factions' quartermasters (points and
## reputation, one faction only, repeatable).
func test_new_quests() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.level = 30
	w.travel("southwood", w.zones["southwood"]["map"].spawn)
	check(face_npc(w, "ranger") and w.talk(p) and p.quests.has("sw_weavers"), "Southwatch's ranger has work in Southwood")
	for i in range(8):
		w._count_kill(p, "cave_weaver")
	var gold: int = p.gold
	w.talk(p)
	check(p.quests["sw_weavers"]["state"] == "done" and p.gold == gold + 300, "eight weavers later, the ranger pays")
	w.travel("obsidian_coast", w.zones["obsidian_coast"]["map"].spawn)
	check(face_npc(w, "steward") and w.talk(p) and p.quests.has("br_drakes"), "Blackreach's steward has work on the Obsidian Coast")
	check(Data.QUESTS["br_matriarch"]["target"] == "obsidian_matriarch" and Data.QUESTS["sw_rootwarden"]["target"] == "rootwarden", "and the new bosses are quest targets")
	# The Concord's quartermaster in Saltmere.
	p.side = "concord"
	p.points = {"concord": 0}
	p.reputation = {}
	w.travel("saltmere", w.zones["saltmere"]["map"].spawn)
	check(face_npc(w, "concord_quartermaster") and w.talk(p) and p.quests.has("fq_concord_captain"), "the Concord's quartermaster gives its people a war quest")
	w._count_kill(p, "ember_captain")
	w.talk(p)
	check(int(p.points["concord"]) == 120 and int(p.reputation.get("concord", 0)) == 60, "paid in faction points and reputation (%s, %s)" % [str(p.points), str(p.reputation)])
	w.talk(p)
	check(p.quests.has("fq_concord_soldiers"), "then the standing order: five Ember soldiers")
	for i in range(5):
		w._count_kill(p, "ember_soldier")
	w.talk(p)
	check(p.quests["fq_concord_soldiers"]["state"] == "done" and int(p.points["concord"]) == 180, "done once")
	w.talk(p)
	check(p.quests.has("fq_concord_soldiers") and p.quests["fq_concord_soldiers"]["state"] == "active", "and it can be taken again")
	# One of the Host gets nothing from the Concord.
	var h = shipped_world()
	h.player.side = "host"
	h.travel("saltmere", h.zones["saltmere"]["map"].spawn)
	face_npc(h, "concord_quartermaster")
	h.talk(h.player)
	check(not h.player.quests.has("fq_concord_captain") and not h.player.quests.has("fq_concord_soldiers"), "the Concord's quartermaster has no work for the Host")
	h.travel("cinder_coast", h.zones["cinder_coast"]["map"].spawn)
	check(face_npc(h, "host_quartermaster") and h.talk(h.player) and h.player.quests.has("fq_host_captain"), "the Host's quartermaster is in Ashgate")


## Horses and ship tickets (PLAN 7.10).
func test_horses_and_tickets() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.level = 12
	p.gold = 6000
	w.travel("saltmere", w.zones["saltmere"]["map"].spawn)
	check(face_npc(w, "stable_master") and w.shop_list(p).has("riding_horse") and not w.shop_list(p).has("red_potion"), "the stable master sells horses, nothing else")
	check(w.try_buy(p, "riding_horse") and int(p.inventory.get("riding_horse", 0)) == 1 and p.gold == 6000 - Combat.buy_price(p, "riding_horse"), "a riding horse for its price")
	check(not w.try_ride(p) and p.mounted == "", "nobody mounts in town")
	# Out in the field.
	var f = open_world()
	var r = f.player
	r.level = 12
	r.inventory["riding_horse"] = 1
	r.inventory["war_horse"] = 1
	var dmg_foot: Vector2i = Combat.damage_range(r)
	var def_foot: Vector2i = Combat.body_defense(r)
	check(f.try_ride(r) and r.mounted == "riding_horse", "J mounts the best horse its level allows (not the war horse at 12)")
	check(Combat.damage_range(r).x > dmg_foot.x and Combat.body_defense(r).x > def_foot.x, "a horse adds damage and armour")
	var half: int = Combat.mount_bonus(r, "hit")
	r.skills["riding"] = 100
	check(Combat.mount_bonus(r, "def") >= half, "and more with Riding")
	r.move_cd = 0
	f.try_move(r, Vector2i(1, 0))
	var mounted_cd: int = r.move_cd
	check(mounted_cd < r.move_delay, "riding is faster (%d ticks a step against %d)" % [mounted_cd, r.move_delay])
	check(int(r.practice.get("riding", 0)) > 0 or int(r.skills["riding"]) > 0, "and trains Riding")
	check(not f.try_meditate(r) and not f.try_hide(r), "no meditating or hiding on horseback")
	check(f.try_ride(r) and r.mounted == "", "J again dismounts")
	# Into town, or down a dungeon: off the horse.
	var t = shipped_world()
	var q = t.player
	q.newcomer = false
	q.level = 12
	q.inventory["riding_horse"] = 1
	t.travel("southfields", t.zones["southfields"]["map"].spawn)
	t.try_ride(q)
	check(q.mounted == "riding_horse", "mounted in the fields")
	t.travel("old_cellars_1", t.zones["old_cellars_1"]["map"].spawn)
	check(q.mounted == "", "and off the horse going underground")
	# Dying keeps the horse.
	t.travel("southfields", t.zones["southfields"]["map"].spawn)
	t.try_ride(q)
	t._kill(q, q)
	check(q.mounted == "" and int(q.inventory.get("riding_horse", 0)) == 1, "dying keeps the horse (never dropped)")
	# Ship tickets.
	var s = shipped_world()
	var sp = s.player
	check(s.ticket_price("isle", "mainland", sp) == 300 and s.ticket_price("mainland", "isle", sp) == 300, "a passage between the Isle and the Mainland costs 300")
	sp.newcomer = false
	sp.gold = 100
	s.travel("thornhold", s.zones["thornhold"]["map"].spawn)
	check(not s.sail("valemoor") and sp.zone == "thornhold" and sp.gold == 100, "no ticket, no passage")
	sp.gold = 1000
	check(s.sail("valemoor") and sp.zone == "valemoor" and sp.gold == 700, "with the fare it sails (1000 -> %d)" % sp.gold)
	sp.reputation = {"concord": Data.REPUTATION_FULL}
	s.travel("thornhold", s.zones["thornhold"]["map"].spawn)
	check(s.ticket_price("mainland", "isle", sp) < 300, "reputation buys cheaper passage from your own towns")
	var n = shipped_world()
	n.player.gold = 0
	n.travel("valemoor", n.zones["valemoor"]["map"].spawn)
	check(n.sail("thornhold") and n.player.zone == "thornhold", "a newcomer's first passage off the Isle is free")


## Rowboats (PLAN 7.10 M2): water is a road for whoever carries one.
func test_boats() -> void:
	var s = shipped_world()
	s.travel("valemoor", s.zones["valemoor"]["map"].spawn)
	check(face_npc(s, "shipwright") and s.shop_list(s.player).has("rowboat"), "Valemoor's shipwright sells rowboats")
	var w = open_world()
	var p = w.player
	p.level = 6
	# A strip of water east of the player.
	for y in range(0, 20):
		for x in range(8, 14):
			w.map.set_tile(Vector2i(x, y), Tiles.WATER)
	w.occupancy.erase(p.pos)
	p.pos = Vector2i(7, 5)
	w.occupancy[p.pos] = p.id
	p.move_cd = 0
	check(not w.try_move(p, Vector2i(1, 0)) and p.pos == Vector2i(7, 5), "without a boat, water stops you")
	p.inventory["rowboat"] = 1
	p.inventory["riding_horse"] = 1
	p.level = 12
	w.try_ride(p)
	p.move_cd = 0
	check(w.try_move(p, Vector2i(1, 0)) and p.pos == Vector2i(8, 5) and p.sailing and p.mounted == "", "with one, you push off (leaving the horse ashore)")
	for i in range(4):
		p.move_cd = 0
		w.try_move(p, Vector2i(1, 0))
	check(p.pos == Vector2i(12, 5) and p.sailing, "and row across the water")
	check(int(p.practice.get("navigation", 0)) > 0 or int(p.skills["navigation"]) > 0, "training Navigation")
	var wolf = w.spawn_npc("wolf", Vector2i(7, 6))
	wolf.move_cd = 0
	check(not w.try_move(wolf, Vector2i(1, 0)), "creatures cannot follow you out")
	p.move_cd = 0
	w.try_move(p, Vector2i(1, 0))
	p.move_cd = 0
	w.try_move(p, Vector2i(1, 0))
	check(p.pos == Vector2i(14, 5) and not p.sailing, "land again leaves the boat at the shore")
	check(int(p.inventory.get("rowboat", 0)) == 1, "and you keep it")


## One step at sea toward `goal`, over water (a breadth-first search).
func sail_step(w, goal: Vector2i) -> void:
	var p = w.player
	var prev := {p.pos: p.pos}
	var queue: Array[Vector2i] = [p.pos]
	var head := 0
	var found := false
	while head < queue.size():
		var at: Vector2i = queue[head]
		head += 1
		if at == goal:
			found = true
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = at + d
			if not prev.has(n) and w.map.in_bounds(n) and w.map.get_tile(n) == Tiles.WATER:
				prev[n] = at
				queue.append(n)
	if not found:
		return
	var step: Vector2i = goal
	while prev[step] != p.pos:
		step = prev[step]
	p.move_cd = 0
	w.try_move(p, step - p.pos)


## The open sea (PLAN 7.10 M3): docks, ships, sailing between landmasses.
func test_sea() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.level = 20
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var dock := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at]["kind"]) == "dock":
			dock = at
	check(dock.x >= 0 and w.map.is_safe(dock) and str(w.map.exits[dock]["to"]) == "the_strait", "Valemoor has a dock out to the Strait")
	w.occupancy.erase(p.pos)
	p.pos = dock + Vector2i(-1, 0)
	w.occupancy[p.pos] = p.id
	p.move_cd = 0
	p.inventory["rowboat"] = 1
	check(not w.try_move(p, Vector2i(1, 0)) and p.zone == "valemoor", "a rowboat is not for the open sea")
	p.inventory["sloop"] = 1
	p.skills["navigation"] = 19
	p.move_cd = 0
	check(not w.try_move(p, Vector2i(1, 0)), "a sloop needs Navigation 20")
	p.skills["navigation"] = 20
	p.move_cd = 0
	w.try_move(p, Vector2i(1, 0))
	check(p.zone == "the_strait" and p.sailing and w.map.get_tile(p.pos) == Tiles.WATER, "with a sloop, the dock takes you out to sea, afloat")
	# Across the Strait to Thornhold's dock.
	var goal := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at]["to"]) == "thornhold":
			goal = at
	for i in range(400):
		if p.zone != "the_strait":
			break
		sail_step(w, goal)
	check(p.zone == "thornhold" and not p.sailing and w.map.is_safe(p.pos), "and across the Strait to Thornhold's dock, ashore in town (%s)" % p.zone)
	check(int(p.practice.get("navigation", 0)) > 0 or int(p.skills["navigation"]) > 20, "the voyage trains Navigation")
	var sea = w.zones["the_open_sea"]["map"]
	var crossing := false
	for at in w.zones["the_strait"]["map"].exits:
		if str(w.zones["the_strait"]["map"].exits[at]["to"]) == "the_open_sea":
			crossing = true
	check(crossing and sea.biome == "sea", "the Strait opens on the Open Sea, toward the Black Isles")


## docs/AI.md A4: the reasoner's table picks, row by row, what the old rules
## picked. One small scene per option; each asserts what won (e.mind["why"]).
func test_reasoner() -> void:
	# Hurt, attacked, no potions: it flees; with one potion it stands.
	var w = reasoner_world()
	var a = adventurer_at(w, Vector2i(10, 10), "warrior", 10, "concord", {"bold": 0.0})
	a.inventory.erase("red_potion")
	var wolf = w.spawn_npc("wolf", Vector2i(11, 10))
	wolf.target_id = a.id
	a.hp = int(a.max_hp * 0.2)
	check(why_of(w, a) == "flee" and a.activity == "flee", "hurt, attacked and out of potions: flee")
	a.inventory["red_potion"] = 1
	a.activity = ""
	check(why_of(w, a) == "defend" and a.activity == "fight" and a.target_id == wolf.id, "the same with one potion: defend, against the wolf on it")
	# Its target still in reach: it keeps fighting it.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	var far_wolf = w.spawn_npc("wolf", Vector2i(13, 10))
	a.target_id = far_wolf.id
	check(why_of(w, a) == "keep_fighting" and a.target_id == far_wolf.id, "a target alive and in reach: keep_fighting")
	# On its way to town: it keeps going.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.activity = "town"
	a.errand = "merchant"
	check(why_of(w, a) == "keep_errand" and a.activity == "town", "on a town errand: keep_errand, still in town")
	# A team (T1 replaced A4's leader_fight and follow): the team's focus,
	# then its place behind the leader.
	w = reasoner_world()
	var leader = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a = adventurer_at(w, Vector2i(10, 8), "warrior", 10)
	var gid: int = Group.form(w, leader, a)
	var its_wolf = w.spawn_npc("wolf", Vector2i(16, 16))
	leader.target_id = its_wolf.id
	Group.update(w, w.groups[gid])
	check(why_of(w, a) == "team_fight" and a.target_id == its_wolf.id, "the leader fights: team_fight, against the team's focus")
	leader.target_id = -1
	w.occupancy.erase(its_wolf.pos)
	w.entities.erase(its_wolf.id)
	Group.update(w, w.groups[gid])
	w.occupancy.erase(a.pos)
	a.pos = Vector2i(17, 10)
	w.occupancy[a.pos] = a.id
	a.target_id = -1
	a.activity = ""
	check(why_of(w, a) == "team_follow" and a.activity == "follow", "away from its place behind the leader: team_follow")
	# A friend of its side under attack: it helps.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(5, 8), "warrior", 10)
	var friend = stand_in(w, Vector2i(9, 9), "concord")
	var biter = w.spawn_npc("wolf", Vector2i(10, 9))
	biter.target_id = friend.id
	check(why_of(w, a) == "assist" and a.target_id == biter.id, "a friend bitten nearby: assist, against the biter")
	# Hurt and calm: it rests; still under 85% while resting, it keeps resting.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.hp = int(a.max_hp * 0.5)
	check(why_of(w, a) == "rest" and a.activity == "rest", "under 60% health and calm: rest")
	a.hp = int(a.max_hp * 0.7)
	check(why_of(w, a) == "keep_resting" and a.activity == "rest", "resting at 70%: keep_resting")
	a.hp = a.max_hp
	check(why_of(w, a) == "roam", "healed: back to roaming")
	# A caster low on mana meditates; one already meditating stays put.
	w = reasoner_world()
	var c = adventurer_at(w, Vector2i(10, 10), "cleric", 10)
	c.mana = 0
	c.last_fight = w.tick - Data.CALM_TICKS
	check(why_of(w, c) == "meditate" and c.activity == "rest" and c.meditating, "a caster under a third of its mana: meditate (it sits down)")
	a = adventurer_at(w, Vector2i(14, 14), "warrior", 10)
	a.activity = "loot"
	a.meditating = true
	check(why_of(w, a) == "keep_meditating" and a.activity == "loot", "meditating: keep_meditating, nothing changed")
	# A weak enemy alone nearby, and the odds look good: it picks a fight.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 30, "concord", {"bold": 1.0})
	var weakling = adventurer_at(w, Vector2i(13, 10), "warrior", 1, "host")
	check(why_of(w, a) == "pick_fight" and a.target_id == weakling.id, "a lone weak enemy near: pick_fight, against it")
	# Far from home: it goes back.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.home = Vector2i(40, 10)
	a.target_id = 999
	check(why_of(w, a) == "go_home" and a.activity == "return" and a.target_id == -1, "beyond its roaming radius: go_home, target forgotten")
	# Gold on the ground nearby: it loots it.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	w.drop_on_ground(Vector2i(12, 10), "", 0, 30)
	check(why_of(w, a) == "loot" and a.activity == "loot" and a.loot_at == Vector2i(12, 10), "a pile near: loot, at its tile")
	# A creature of its level near: it hunts it.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(5, 10), "warrior", 3)
	var prey = w.spawn_npc("wolf", Vector2i(12, 10))
	check(why_of(w, a) == "hunt" and a.target_id == prey.id, "prey of its level near: hunt, against it")
	# Nothing at all: it roams.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	check(why_of(w, a) == "roam" and a.activity == "roam" and a.target_id == -1, "nothing to do: roam")
	# In a town, out of potions with gold: off to the merchant, in its queue.
	var m = MapLoader.load_file("res://maps/valemoor.json")
	var tw = World.new(7, m)
	tw.spawn_player(m.safe_rect.position + Vector2i(1, 1), "warrior")
	tw.populate()
	var gate: Vector2i = tw.town_spots()["gate"][0]
	a = adventurer_at(tw, tw._free_near(gate + Vector2i(0, -3)), "warrior", 8)
	a.inventory["red_potion"] = 0
	a.gold = 600
	check(why_of(tw, a) == "town" and a.activity == "town" and tw.spot_queue("merchant").has(a.id), "short of potions in town: town, in the merchant's queue")
	# A faction event the loyal answer.
	var ew = marches_world()
	ew.tick = ew.next_event if ew.next_event > 0 else 0
	Events.start(ew, "border")
	clear_squad(ew)
	var r: Rect2i = Events.rect_of(ew)
	a = adventurer_at(ew, ew._free_near(r.position + Vector2i(-8, 0)), "warrior", 30, "concord", {"loyal": 1.0})
	check(why_of(ew, a) == "event" and a.activity == "event", "a faction event here: event")
	# The why is saved with the adventurer.
	var saved: Dictionary = a.to_adventurer_dict()
	var back = adventurer_at(ew, ew._free_near(r.position + Vector2i(-10, 2)), "warrior", 30)
	back.load_mind(JSON.parse_string(JSON.stringify(saved["mind"])))
	check(str(back.mind.get("why", "")) == "event", "e.mind comes back from a save")


## An open world with nobody in it but what the scene adds.
func reasoner_world():
	var w = open_world()
	w.occupancy.erase(w.player.pos)
	w.entities.erase(w.player.id)
	return w


## Decides once, on a fresh look, and says what won.
func why_of(w, e) -> String:
	Senses.rebuild(w)
	Reasoner.decide(w, e)
	return str(e.mind.get("why", ""))


## docs/AI.md A4: the tables name only things that exist, and the
## adventurer's ranks are all different (so it makes the old choices).
func test_ai_tables() -> void:
	for profile in Profiles.PROFILES:
		for package in Profiles.PROFILES[profile]:
			check(Profiles.PACKAGES.has(package), "%s's package %s exists" % [profile, package])
	var bad: Array = []
	for package in Profiles.PACKAGES:
		for o in Profiles.PACKAGES[package]:
			var where: String = "%s/%s" % [package, o["name"]]
			if o["do"] != "" and (not ResourceLoader.exists("res://sim/ai/actions/%s.gd" % o["do"]) or not Reasoner.ACTIONS.has(o["do"])):
				bad.append(where + " action " + o["do"])
			if o.has("target") and not Inputs.new().has_method(o["target"]):
				bad.append(where + " target " + o["target"])
			if o.has("then") and not Effects.new().has_method(o["then"]):
				bad.append(where + " then " + o["then"])
			for cons in o["why"]:
				if not Inputs.new().has_method(cons[0]):
					bad.append(where + " input " + str(cons[0]))
				if not Curves.new().has_method(Curves.func_name(cons[1])) or not Reasoner.CURVE_CODES.has(cons[1]):
					bad.append(where + " curve " + str(cons[1]))
				for i in range(2, cons.size()):
					if typeof(cons[i]) == TYPE_STRING and not Inputs.new().has_method(cons[i]):
						bad.append(where + " parameter " + cons[i])
	check(bad.is_empty(), "every action, input, curve, target and effect named exists", ", ".join(bad))
	var ranks := {}
	var dup: Array = []
	for package in Profiles.PROFILES["adventurer"]:
		for o in Profiles.PACKAGES[package]:
			if ranks.has(o["rank"]):
				dup.append("%s and %s" % [ranks[o["rank"]], o["name"]])
			ranks[o["rank"]] = o["name"]
	check(dup.is_empty(), "the adventurer's ranks are all different", ", ".join(dup))
	var opts: Array = Reasoner.options("adventurer")
	var sorted := true
	for i in range(1, opts.size()):
		if int(opts[i][Reasoner.O_RANK]) > int(opts[i - 1][Reasoner.O_RANK]):
			sorted = false
	check(sorted and opts.size() == ranks.size(), "compiled highest rank first, every option kept")
	for name in Reasoner.ACTIONS:
		check(str(Reasoner.ACTIONS[name].ACTIVITY) != "", "action %s writes an activity" % name)
	check(Curves.rising(0.5, 0.0, 1.0) == 0.5 and Curves.falling(0.25, 0.0, 1.0) == 0.75 and Curves.bell(1.0, 2.0, 2.0) == 0.5 \
			and Curves.below(0.2, 0.3, 0.0) == 1.0 and Curves.above(0.3, 0.3, 0.0) == 1.0 and Curves.not_(0.0, 0.0, 0.0) == 1.0,
		"the curves give the values of their formulas")


## docs/AI.md A4b: task lists. A failing step fails the list; "if" skips to
## after its "end"; the town trip is the old one, step for step.
func test_tasks() -> void:
	var w = reasoner_world()
	var a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.mind["task"] = {"name": "test", "at": 0}
	check(Tasks.run(w, a, a.mind["task"], ["end", "no_such_step"]) == Act.FAILED and not a.mind.has("task"), "a list with a failing step fails, and is forgotten")
	a.gold = 0
	a.mind["task"] = {"name": "test", "at": 0}
	var r: int = Tasks.run(w, a, a.mind["task"], ["if:gold_to_bank", "no_such_step", "end", "wait:5"])
	check(r == Act.RUNNING and a.wait_until == w.tick + 5 and int(a.mind["task"]["at"]) == 3, "if: with nothing to bank skips to the step after its end")
	# The town trip: merchant, two seconds there, banker, two seconds, home.
	var m = MapLoader.load_file("res://maps/valemoor.json")
	var tw = World.new(7, m)
	tw.spawn_player(m.safe_rect.position + Vector2i(1, 1), "warrior")
	tw.populate()
	var spots: Dictionary = tw.town_spots()
	a = adventurer_at(tw, tw._free_near(spots["merchant"]["tile"] + Vector2i(0, 2)), "warrior", 8)
	a.home = a.pos
	a.inventory["red_potion"] = 0
	a.gold = 5000
	var done_before: int = a.errands_done
	var traded_at := -1
	var banker_at := -1
	var banked_at := -1
	var home_at := -1
	for t in range(3000):
		tw.step()
		if traded_at < 0 and int(a.inventory.get("red_potion", 0)) > 0:
			traded_at = tw.tick
		if banker_at < 0 and a.errand == "banker":
			banker_at = tw.tick
		if banked_at < 0 and a.errand == "banker" and a.wait_until > 0:
			banked_at = tw.tick
		if a.activity == "return" or (traded_at >= 0 and a.activity != "town"):
			home_at = tw.tick
			break
	check(traded_at >= 0 and banker_at - traded_at == 40, "it buys at the counter and stays two seconds (%d to %d)" % [traded_at, banker_at])
	check(banked_at > banker_at and a.gold <= 800, "then queues at the banker and banks its surplus (gold %d)" % a.gold)
	check(home_at - banked_at == 40 and a.errands_done == done_before + 2 and a.errand == "" and not a.mind.has("task"),
		"two seconds there, two errands done, and it heads home (%d, %d)" % [home_at - banked_at, a.errands_done - done_before])


## docs/AI.md A4b: memory. Each hook by its amount, a full list, the save,
## searching where a target was last seen, and hunting after a death.
func test_memory() -> void:
	var w = reasoner_world()
	var a = adventurer_at(w, Vector2i(5, 5), "warrior", 10)
	var b = adventurer_at(w, Vector2i(7, 5), "cleric", 10)
	var c = adventurer_at(w, Vector2i(9, 5), "warrior", 10)
	# Struck by a character (you): -60.
	var you = w.player
	w._damage(a, 1, you)
	check(Memory.value(a, you.id) == -60, "struck by a character, it notes -60 (%d)" % Memory.value(a, you.id))
	# Healed by a friend: +15.
	w._mend(b, a, 5)
	check(Memory.value(a, b.id) == 15, "healed by a friend, +15 (%d)" % Memory.value(a, b.id))
	# Two friends both fought a creature that dies: +10 each way; standing
	# near (50) does not count.
	var wolf = w.spawn_npc("wolf", Vector2i(10, 10))
	wolf.claimed_by = c.id
	wolf.threat = {c.id: 100, b.id: 300, a.id: 50}
	w._damage(wolf, wolf.hp, c)
	check(Memory.value(b, c.id) == 10 and Memory.value(c, b.id) == 10, "fought side by side, +10 each way (%d, %d)" % [Memory.value(b, c.id), Memory.value(c, b.id)])
	check(Memory.value(a, c.id) == 0, "only standing near does not count")
	# Saved under 30% health: +25 for the killer.
	var wolf2 = w.spawn_npc("wolf", Vector2i(12, 12))
	wolf2.target_id = a.id
	a.hp = a.max_hp / 5
	w._damage(wolf2, wolf2.hp, b)
	check(Memory.value(a, b.id) == 15 + 25, "saved under 30%% health, +25 for the killer (%d)" % Memory.value(a, b.id))
	# Its claimed creature killed by someone else: -20.
	var wolf3 = w.spawn_npc("wolf", Vector2i(14, 14))
	wolf3.claimed_by = c.id
	w._damage(wolf3, wolf3.hp, b)
	check(Memory.value(c, b.id) == 10 - 20, "its claim killed by someone else, -20 (%d)" % Memory.value(c, b.id))
	# A ninth person pushes out the one nearest zero.
	var full = adventurer_at(w, Vector2i(15, 2), "warrior", 10)
	var amounts := [50, -40, 30, 5, -70, 60, 90, -20]
	for i in range(amounts.size()):
		Memory.note(full, 1000 + i, amounts[i])
	Memory.note(full, 2000, -10)
	check(full.mind["people"].size() == 8 and Memory.value(full, 1003) == 0 and Memory.value(full, 2000) == -10, "a ninth pushes out the entry nearest zero")
	Memory.note(full, 1006, 50)
	check(Memory.value(full, 1006) == 100, "values stop at 100")
	# The save keeps it.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(full.to_adventurer_dict()["mind"]))
	var back = adventurer_at(w, Vector2i(16, 2), "warrior", 10)
	back.load_mind(saved)
	check(Memory.value(back, 1004) == -70 and Memory.value(back, 2000) == -10 and typeof(back.mind["people"]["1004"]) == TYPE_INT, "a save round trip keeps it")
	# Out of sight, it searches where it last saw its target, then gives up.
	var sw = reasoner_world()
	for y in range(3, 18):
		sw.map.set_tile(Vector2i(10, y), Tiles.WALL)
	var hunter = adventurer_at(sw, Vector2i(5, 10), "warrior", 10)
	var quarry = sw.spawn_npc("wolf", Vector2i(8, 10))
	hunter.target_id = quarry.id
	hunter.activity = "fight"
	Fight.tick(sw, hunter, hunter.mind)
	check(hunter.mind.has("last_seen") and int(hunter.mind["last_seen"][0]) == 8, "in sight, it notes where its target is")
	sw.occupancy.erase(quarry.pos)
	quarry.pos = Vector2i(12, 10)
	sw.occupancy[quarry.pos] = quarry.id
	var result := Act.RUNNING
	var went_right := true
	for i in range(60):
		sw.tick += 1
		sw.searches_left = Steer.SEARCHES_PER_TICK
		hunter.move_cd = 0
		result = Fight.tick(sw, hunter, hunter.mind)
		if hunter.pos.y != 10:
			went_right = false
		if result != Act.RUNNING:
			break
	check(result == Act.FAILED and hunter.pos == Vector2i(8, 10) and hunter.target_id == -1 and went_right,
		"behind a wall, it walks to where it last saw it and gives up there (%s, %s)" % [hunter.pos, result])
	hunter.target_id = quarry.id
	hunter.mind["last_seen"] = [9, 9, sw.tick - Memory.SEARCH_TICKS - 1, quarry.id]
	check(Fight.tick(sw, hunter, hunter.mind) == Act.FAILED and hunter.target_id == -1, "and gives up after a while, wherever it is")
	# After dying here, it hunts only below its level for ten minutes.
	var dw = reasoner_world()
	var d = adventurer_at(dw, Vector2i(5, 10), "warrior", 5)
	var killer = dw.spawn_npc("wolf", Vector2i(6, 10))
	dw._kill(d, killer)
	check(d.mind.has("died_at") and int(d.mind["died_at"]["level"]) == 5 and str(d.mind["died_at"]["zone"]) == dw.map.name, "its death is remembered: zone, level, tick")
	check(Memory.too_soon(dw, d, 5) and not Memory.too_soon(dw, d, 4), "there, nothing at its level or above")
	d.alive = true
	d.hp = d.max_hp
	dw.occupancy[d.pos] = d.id
	dw.occupancy.erase(killer.pos)
	dw.entities.erase(killer.id)
	var prey = dw.spawn_npc("wolf", Vector2i(10, 10))
	prey.level = 5
	check(why_of(dw, d) != "hunt", "a wolf of its level is left alone (%s)" % why_of(dw, d))
	prey.level = 4
	check(why_of(dw, d) == "hunt", "one below its level is hunted")
	prey.level = 5
	d.target_id = -1
	d.activity = ""
	dw.tick += Memory.DIED_TICKS
	var later: String = why_of(dw, d)
	check(later == "hunt", "ten minutes later, its level again (%s)" % later)


## docs/AI.md T1: teams. Asking and the answers, who may team, a full team,
## no harm between teammates, following, the team's focus, crossing into
## another zone, saving, leaving when the session ends, logging out.
func test_teams() -> void:
	var w = team_world(30)
	var p = w.player
	# 1. A sociable one of your side and level says yes; you lead.
	var a = adventurer_at(w, p.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 0.9})
	p.heading = Vector2i(0, 1)
	check(w.talk(p) and str(w.question().get("speaker", "")) == a.display_name, "E on an adventurer asks it something")
	check(w.question()["options"][0][0] == "team", "the first choice is Team up")
	w.answer("team")
	check(p.group >= 0 and p.group == a.group and int(w.groups[p.group]["leader"]) == p.id, "a sociable one says yes, and you lead")
	check(last_talk(w).contains(a.display_name), "it says so (%s)" % last_talk(w))
	# 12. Never placed by sessions (session_end -1): not "about to leave".
	check(a.session_end == -1, "one never placed by sessions is not refused as leaving")
	# 2. A loner says no, the same way each time.
	var loner = adventurer_at(w, Vector2i(20, 20), "warrior", 10, "concord", {"sociable": 0.1})
	var no1: Dictionary = Group.willing(w, p, loner)
	check(not Group.ask(w, p, loner) and str(no1["reason"]) == "sociable" and last_talk(w).contains("alone") or last_talk(w).contains("own"), "a loner says no: it hunts alone (%s)" % last_talk(w))
	var said: String = last_talk(w)
	Group.ask(w, p, loner)
	check(last_talk(w) == said and loner.group == -1, "asking again gives the same answer")
	# 3. Levels and sides.
	var green = adventurer_at(w, Vector2i(22, 20), "warrior", 22, "concord", {"sociable": 1.0})
	check(str(Group.willing(w, p, green)["reason"]) == "level" and float(Group.willing(w, p, green)["score"]) < Data.TEAM_ACCEPT, "twelve levels apart: no, the level")
	var ash = adventurer_at(w, Vector2i(24, 20), "warrior", 10, "host", {"sociable": 1.0})
	check(str(Group.willing(w, p, ash)["reason"]) == "side", "another side: no")
	var rw = team_world(30)
	rw.player.side = "unsworn"
	var host = adventurer_at(rw, Vector2i(8, 8), "warrior", 10, "host", {"sociable": 1.0})
	check(Group.ask(rw, rw.player, host), "a renegade and the Host: yes")
	var cw = team_world(30)
	var rene = adventurer_at(cw, Vector2i(8, 8), "warrior", 10, "unsworn", {"sociable": 1.0})
	check(not Group.ask(cw, cw.player, rene) and str(Group.willing(cw, cw.player, rene)["reason"]) == "side", "the Concord and a renegade: no")
	# 4. A fifth is refused.
	for i in range(2):
		var more = adventurer_at(w, Vector2i(26 + i, 26), "warrior", 10, "concord", {"sociable": 1.0})
		Group.ask(w, p, more)
	check(w.groups[p.group]["members"].size() == Data.TEAM_MAX, "four in the team")
	var fifth = adventurer_at(w, Vector2i(28, 2), "warrior", 10, "concord", {"sociable": 1.0})
	check(str(Group.willing(w, p, fifth)["reason"]) == "full" and not Group.ask(w, p, fifth), "a fifth is refused: full")
	# 5. No harm between teammates; a teammate's claim is yours to strike.
	check(not w._can_harm(p, a) and not w._can_harm(a, p), "teammates cannot harm each other (safe mode on)")
	var claimed = w.spawn_npc("wolf", a.pos + Vector2i(1, 0))
	w._damage(claimed, 1, a)
	check(claimed.claimed_by == a.id and w._can_harm(p, claimed), "a creature a teammate claimed may be struck")
	# 6. You walk 20 tiles: the member keeps its place.
	var fw = team_world(40)
	var fp = fw.player
	var f = adventurer_at(fw, fp.pos + Vector2i(-1, 0), "warrior", 10, "concord", {"sociable": 1.0})
	Group.ask(fw, fp, f)
	for i in range(20):
		fp.move_cd = 0
		fw.try_move(fp, Vector2i(1, 0))
		for t in range(maxi(1, fp.move_delay)):
			fw.step()
	for t in range(100):
		fw.step()
	var place: Vector2i = Group.slot(fw, f)
	check(fw.distance(f.pos, place) <= 2, "you walk 20 tiles: it ends beside its place (%s, place %s, you %s)" % [f.pos, place, fp.pos])
	# 7. You strike a wolf: the member joins in.
	var wolf = fw.spawn_npc("wolf", fp.pos + Vector2i(0, 3))
	fp.max_hp = 100000
	fp.hp = fp.max_hp
	fw._damage(wolf, 1, fp)
	var joined := false
	for t in range(60):
		fw.step()
		if str(f.mind.get("why", "")) == "team_fight" and f.target_id == wolf.id:
			joined = true
			break
	check(joined, "you strike a wolf: it fights it with you (%s)" % f.mind.get("why", ""))
	# 8. You go into another zone: it follows.
	var lw = linked_world()
	var lp = lw.player
	raise_to(lp, 10)
	lp.side = "concord"
	lp.max_hp = 100000
	lp.hp = lp.max_hp
	var m = adventurer_at(lw, lp.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	m.max_hp = 100000
	m.hp = m.max_hp
	Group.ask(lw, lp, m)
	walk_to(lw, Vector2i(10, 10))
	var crossed := false
	for t in range(30 * 20):
		lw.step()
		if lw.zone_of(m.id) == "cave" and lw.distance(m.pos, lp.pos) <= 4:
			crossed = true
			break
	check(lp.zone == "cave" and crossed and m.group == lp.group, "you go into the cave: within 30 seconds it is there beside you, still in the team (%s %s)" % [lw.zone_of(m.id), m.pos])
	# 9. Save and load: the team, its leader and "wait here".
	w.groups[p.group]["hold"] = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	var w2 = team_world(30)
	w2.load_state(saved)
	var a2 = w2.body_by_id(a.id)
	check(w2.player.group >= 0 and a2 != null and a2.group == w2.player.group and int(w2.groups[w2.player.group]["leader"]) == w2.player.id
		and bool(w2.groups[w2.player.group]["hold"]) and w2.groups[w2.player.group]["members"].size() == Data.TEAM_MAX,
		"saved and loaded: the same team, you leading, still waiting (you %d in %d, it %s, teams %s, a %d, here %s, saved %s)" % [w2.player.group, w2.player.id, str(a2.group) if a2 != null else "missing", str(w2.groups), a.id, str(w2.entities.keys()), str(saved["zones"]["overworld"]["entities"].map(func(d): return [d.get("id"), d.get("template", ""), d.has("character")]))])
	# An old save's party becomes a team.
	var old: Dictionary = JSON.parse_string(JSON.stringify(saved))
	old.erase("groups")
	old["player"]["group"] = -1
	var lead_id := -1
	for d in old["zones"]["overworld"]["entities"]:
		if d.has("character"):
			d["character"]["group"] = -1
			if int(d["id"]) == a.id or int(d["id"]) == loner.id:
				if lead_id < 0:
					lead_id = int(d["id"])
				d["mind"]["party"] = lead_id
	var w3 = team_world(30)
	w3.load_state(old)
	var l3 = w3.body_by_id(a.id)
	var m3 = w3.body_by_id(loner.id)
	check(l3 != null and m3 != null and l3.group >= 0 and l3.group == m3.group and int(w3.groups[l3.group]["leader"]) == lead_id, "an old save's party loads as a team (%s %s, teams %s)" % [str(l3.group) if l3 != null else "missing", str(m3.group) if m3 != null else "missing", str(w3.groups)])
	# 10. The member's session ends: it says so and leaves; a team of one
	# is no team.
	var sw = team_world(30)
	var sp = sw.player
	var goer = adventurer_at(sw, sp.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.ask(sw, sp, goer)
	goer.session_end = sw.tick
	for t in range(3):
		sw.step()
	check(goer.group == -1 and sp.group == -1 and sw.groups.is_empty(), "its session ends: it leaves, and the team of one is gone")
	check(Data.SPEECH["team_leave_session"].any(func(line): return last_talk(sw).contains(line)), "saying why (%s)" % last_talk(sw))
	# 13. A member that logs out leaves first, and comes back remembering you.
	var ow = team_world(30)
	var op = ow.player
	var out = adventurer_at(ow, op.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.ask(ow, op, out)
	Memory.note(out, op.id, 30)
	ow.roster = {"chars": [{"online": true, "zone": ow.map.name, "pos": [out.pos.x, out.pos.y], "body": null, "id": out.id, "player": 0, "spec": {}}],
		"players": [{"online": 0, "group": -1, "quit": false}], "online": 1}
	out.record = 0
	ow.log_out(out)
	var body: Dictionary = ow.roster["chars"][0]["body"]
	check(int(body["character"]["group"]) == -1 and op.group == -1, "it is out of the team before its body is stored")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	check(ow.log_in(0, 1000, rng), "and logs in again")
	var back = ow.body_by_id(int(ow.roster["chars"][0]["id"]))
	check(back != null and back.group == -1 and Memory.value(back, op.id) == 30 and back.mind.has("from"), "alone, still remembering you")


## An open world `size` tiles a side with only the player, level 10, of
## the Concord.
func team_world(size: int):
	var m = GameMap.new(size, size)
	m.spawn = Vector2i(2, 2)
	var w = World.new(1, m)
	w.spawn_player(Vector2i(5, 5))
	raise_to(w.player, 10)
	w.player.side = "concord"
	return w


## The text of the last thing said aloud to the player.
func last_talk(w) -> String:
	for i in range(w.events.size() - 1, -1, -1):
		if str(w.events[i].get("type", "")) == "talk":
			return str(w.events[i].get("text", ""))
	return ""
