extends RefCounted
## The whole game simulation. No nodes, no rendering: it advances in fixed
## ticks and reports what happened through `events`, so it runs headless.

const Entity = preload("res://sim/entity.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")

const TICKS_PER_SECOND := 20
const ATTACK_DELAY := 16
const REGEN_INTERVAL := 40
const NPC_RESPAWN_TICKS := 20 * TICKS_PER_SECOND
const PLAYER_RESPAWN_TICKS := 3 * TICKS_PER_SECOND
const WANDER_RADIUS := 6
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]

var map
var rng := RandomNumberGenerator.new()
var tick := 0
var entities := {}
var occupancy := {}
var player = null
## Drained by the view each frame. Each event is a Dictionary with a "type".
var events: Array = []
var _next_id := 1


func _init(seed_value: int, game_map) -> void:
	map = game_map
	rng.seed = seed_value


# --- setup -----------------------------------------------------------------

func spawn_player(at: Vector2i):
	var e = Entity.new()
	e.kind = "player"
	e.display_name = "Wanderer"
	e.color = "3f7fd9"
	e.max_hp = 100
	e.hp = 100
	e.max_mana = 60
	e.mana = 60
	e.min_hit = 3
	e.max_hit = 7
	e.armor = 1
	e.skills = {"melee": 30, "evasion": 25, "magic": 30}
	e.inventory = {"red_potion": 3, "blue_potion": 2}
	e.equipment = {"weapon": "rusty_sword"}
	e.gold = 30
	e.move_delay = 4
	e.home = at
	_place(e, at)
	player = e
	return e


func spawn_npc(template: String, at: Vector2i):
	var t: Dictionary = Data.NPCS[template]
	var e = Entity.new()
	e.kind = "npc"
	e.template = template
	e.display_name = t["name"]
	e.color = t["color"]
	e.max_hp = t["hp"]
	e.hp = t["hp"]
	e.min_hit = t["min_hit"]
	e.max_hit = t["max_hit"]
	e.armor = t["armor"]
	e.skills = {"melee": t["melee"], "evasion": t["evasion"], "magic": 0}
	e.move_delay = t["move_delay"]
	e.aggro_range = t["aggro"]
	e.xp_reward = t["xp"]
	e.gold_min = t["gold"][0]
	e.gold_max = t["gold"][1]
	e.hostile = t["hostile"]
	e.vendor = t.get("vendor", false)
	e.home = at
	_place(e, at)
	return e


func populate() -> void:
	for s in map.spawns:
		if is_walkable(s["pos"]):
			spawn_npc(s["template"], s["pos"])


func _place(e, at: Vector2i) -> void:
	e.id = _next_id
	_next_id += 1
	e.pos = at
	e.prev_pos = at
	entities[e.id] = e
	occupancy[at] = e.id


# --- queries ---------------------------------------------------------------

func entity_at(p: Vector2i):
	if occupancy.has(p):
		return entities[occupancy[p]]
	return null


func is_walkable(p: Vector2i) -> bool:
	return not map.is_blocked(p) and not occupancy.has(p)


static func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _emit(type: String, data: Dictionary = {}) -> void:
	data["type"] = type
	events.append(data)


# --- actions ---------------------------------------------------------------

## Turns the entity and, if the tile is free, steps onto it.
func try_move(e, dir: Vector2i) -> bool:
	if not e.alive or e.move_cd > 0 or e.move_delay <= 0:
		return false
	e.heading = dir
	var target: Vector2i = e.pos + dir
	if not is_walkable(target):
		return false
	if e.kind == "npc" and e.hostile and map.is_safe(target):
		return false
	occupancy.erase(e.pos)
	e.prev_pos = e.pos
	e.pos = target
	occupancy[target] = e.id
	e.move_cd = e.move_delay
	e.moved_tick = tick
	return true


## Swings at the tile the entity is facing.
func try_attack(e) -> bool:
	if not e.alive or e.attack_cd > 0:
		return false
	e.attack_cd = ATTACK_DELAY
	var target = entity_at(e.pos + e.heading)
	if target == null or not target.alive or not _can_harm(e, target):
		return true
	if map.is_safe(e.pos) or map.is_safe(target.pos):
		if e.kind == "player":
			_emit("info", {"text": "You cannot fight inside the town."})
		return true
	var dmg: int = Combat.roll_melee(rng, e, target)
	if e.kind == "player":
		Combat.try_raise(rng, e, "melee")
	if dmg < 0:
		if target.kind == "player":
			Combat.try_raise(rng, target, "evasion")
		_emit("miss", {"pos": target.pos, "attacker": e.display_name, "target": target.display_name})
		return true
	_damage(target, dmg, e)
	return true


func try_cast(e, spell_id: String, target_pos: Vector2i) -> bool:
	if not e.alive or e.cast_cd > 0 or not Data.SPELLS.has(spell_id):
		return false
	var spell: Dictionary = Data.SPELLS[spell_id]
	if e.mana < int(spell["mana"]):
		if e.kind == "player":
			_emit("info", {"text": "Not enough mana."})
		return false
	var bonus: int = Combat.magic_bonus(e)
	if spell.has("heal_min"):
		var amount: int = rng.randi_range(spell["heal_min"], spell["heal_max"]) + bonus
		e.mana -= int(spell["mana"])
		e.cast_cd = int(spell["cooldown"])
		e.hp = mini(e.max_hp, e.hp + amount)
		Combat.try_raise(rng, e, "magic")
		_emit("heal", {"pos": e.pos, "amount": amount})
		return true
	var target = entity_at(target_pos)
	if target == null or not target.alive or not _can_harm(e, target):
		return false
	if distance(e.pos, target.pos) > int(spell["range"]):
		if e.kind == "player":
			_emit("info", {"text": "Too far away."})
		return false
	if map.is_safe(e.pos) or map.is_safe(target.pos):
		if e.kind == "player":
			_emit("info", {"text": "You cannot fight inside the town."})
		return false
	e.mana -= int(spell["mana"])
	e.cast_cd = int(spell["cooldown"])
	var dmg: int = rng.randi_range(spell["min"], spell["max"]) + bonus
	Combat.try_raise(rng, e, "magic")
	_emit("spell", {"from": e.pos, "pos": target.pos, "spell": spell_id})
	_damage(target, dmg, e)
	return true


func use_item(e, item_id: String) -> bool:
	if not e.alive or int(e.inventory.get(item_id, 0)) <= 0 or not Data.ITEMS.has(item_id):
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	if item.has("slot"):
		return false
	_take(e, item_id)
	if item.has("heal"):
		e.hp = mini(e.max_hp, e.hp + int(item["heal"]))
		_emit("heal", {"pos": e.pos, "amount": item["heal"]})
	if item.has("mana"):
		e.mana = mini(e.max_mana, e.mana + int(item["mana"]))
		_emit("info", {"text": "You recover %d mana." % int(item["mana"])})
	return true


## Buys one item from the vendor the entity is facing.
func try_buy(e, item_id: String) -> bool:
	var target = entity_at(e.pos + e.heading)
	if target == null or not target.vendor or not Data.ITEMS.has(item_id):
		_emit("info", {"text": "There is nobody to trade with here."})
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	if e.gold < int(item["price"]):
		_emit("info", {"text": "You need %d gold for a %s." % [int(item["price"]), item["name"]]})
		return false
	if not add_item(e, item_id):
		_emit("info", {"text": "Your bag is full."})
		return false
	e.gold -= int(item["price"])
	_emit("info", {"text": "You buy a %s for %d gold." % [item["name"], int(item["price"])]})
	return true


## Sells one item to the vendor the entity is facing, for half its price.
func try_sell(e, item_id: String) -> bool:
	if not facing_vendor(e) or int(e.inventory.get(item_id, 0)) <= 0:
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	var value: int = int(item["price"]) / 2
	_take(e, item_id)
	e.gold += value
	_emit("info", {"text": "You sell a %s for %d gold." % [item["name"], value]})
	return true


func facing_vendor(e) -> bool:
	var target = entity_at(e.pos + e.heading)
	return target != null and target.alive and target.vendor


## Adds to the bag. Fails when a new stack is needed and the bag is full.
func add_item(e, item_id: String, count: int = 1) -> bool:
	if not e.inventory.has(item_id) and e.inventory.size() >= Data.MAX_STACKS:
		return false
	e.inventory[item_id] = int(e.inventory.get(item_id, 0)) + count
	return true


func _take(e, item_id: String) -> void:
	var left: int = int(e.inventory.get(item_id, 0)) - 1
	if left > 0:
		e.inventory[item_id] = left
	else:
		e.inventory.erase(item_id)


## Uses a consumable or equips a piece of gear, whichever the item is.
func activate_item(e, item_id: String) -> bool:
	if not Data.ITEMS.has(item_id):
		return false
	if Data.ITEMS[item_id].has("slot"):
		return equip(e, item_id)
	return use_item(e, item_id)


func equip(e, item_id: String) -> bool:
	if not e.alive or int(e.inventory.get(item_id, 0)) <= 0:
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	if not item.has("slot"):
		return false
	var slot: String = item["slot"]
	var old: String = e.equipment.get(slot, "")
	_take(e, item_id)
	if old != "" and not add_item(e, old):
		add_item(e, item_id)
		_emit("info", {"text": "Your bag is full."})
		return false
	e.equipment[slot] = item_id
	_emit("info", {"text": "You equip the %s." % item["name"]})
	return true


func unequip(e, slot: String) -> bool:
	if not e.alive or not e.equipment.has(slot):
		return false
	var item_id: String = e.equipment[slot]
	if not add_item(e, item_id):
		_emit("info", {"text": "Your bag is full."})
		return false
	e.equipment.erase(slot)
	_emit("info", {"text": "You remove the %s." % Data.ITEMS[item_id]["name"]})
	return true


func _can_harm(a, b) -> bool:
	if a.id == b.id or a.kind == b.kind:
		return false
	var npc = a if a.kind == "npc" else b
	return npc.hostile


func _damage(target, dmg: int, source) -> void:
	target.hp -= dmg
	_emit("hit", {
		"pos": target.pos, "amount": dmg,
		"attacker": source.display_name, "target": target.display_name,
		"on_player": target.kind == "player",
	})
	if target.hp <= 0:
		_kill(target, source)


func _kill(target, killer) -> void:
	target.hp = 0
	target.alive = false
	occupancy.erase(target.pos)
	if target.kind == "player":
		var lost: int = target.gold / 10
		target.gold -= lost
		target.respawn_in = PLAYER_RESPAWN_TICKS
		_emit("death", {"pos": target.pos, "text": "You died and lost %d gold." % lost})
		return
	target.respawn_in = NPC_RESPAWN_TICKS
	var gold: int = rng.randi_range(target.gold_min, target.gold_max)
	killer.gold += gold
	var text: String = "You killed the %s (+%d xp, +%d gold)." % [target.display_name, target.xp_reward, gold]
	for drop in Data.NPCS[target.template].get("drops", []):
		if rng.randf() < float(drop[1]) and add_item(killer, drop[0]):
			text += " It dropped a %s." % Data.ITEMS[drop[0]]["name"]
	_emit("death", {"pos": target.pos, "text": text})
	var levels: int = Combat.grant_xp(killer, target.xp_reward)
	if levels > 0:
		_emit("level", {"pos": killer.pos, "text": "You reached level %d!" % killer.level})


# --- tick ------------------------------------------------------------------

func step() -> void:
	tick += 1
	for id in entities.keys():
		var e = entities[id]
		if not e.alive:
			_tick_respawn(e)
			continue
		if e.move_cd > 0:
			e.move_cd -= 1
		if e.attack_cd > 0:
			e.attack_cd -= 1
		if e.cast_cd > 0:
			e.cast_cd -= 1
		if tick % REGEN_INTERVAL == 0:
			e.hp = mini(e.max_hp, e.hp + 1)
			e.mana = mini(e.max_mana, e.mana + 2)
		if e.kind == "npc":
			_ai(e)


func _tick_respawn(e) -> void:
	e.respawn_in -= 1
	if e.respawn_in > 0:
		return
	var at: Vector2i = _free_near(map.spawn if e.kind == "player" else e.home)
	if at.x < 0:
		e.respawn_in = TICKS_PER_SECOND
		return
	e.alive = true
	e.hp = e.max_hp
	e.mana = e.max_mana
	e.pos = at
	e.prev_pos = at
	e.move_cd = 0
	e.attack_cd = 0
	e.cast_cd = 0
	occupancy[at] = e.id
	if e.kind == "player":
		_emit("info", {"text": "You wake up in the town."})


## Nearest walkable tile to `origin`, or (-1, -1) if none within 5 tiles.
func _free_near(origin: Vector2i) -> Vector2i:
	for r in range(0, 6):
		for y in range(origin.y - r, origin.y + r + 1):
			for x in range(origin.x - r, origin.x + r + 1):
				var p := Vector2i(x, y)
				if distance(p, origin) == r and is_walkable(p):
					return p
	return Vector2i(-1, -1)


func _ai(e) -> void:
	if e.vendor:
		return
	var p = player
	var engaged: bool = (
		e.hostile and p != null and p.alive and not map.is_safe(p.pos)
		and distance(e.pos, p.pos) <= e.aggro_range
	)
	if engaged:
		var d: Vector2i = p.pos - e.pos
		if absi(d.x) + absi(d.y) == 1:
			e.heading = d
			try_attack(e)
			return
		if e.move_cd > 0:
			return
		var dir_to: Vector2i = path_step(e, p.pos, e.aggro_range + 4)
		if dir_to != Vector2i.ZERO and try_move(e, dir_to):
			return
		var step_x := Vector2i(signi(d.x), 0)
		var step_y := Vector2i(0, signi(d.y))
		var first: Vector2i = step_x if absi(d.x) >= absi(d.y) else step_y
		var second: Vector2i = step_y if first == step_x else step_x
		if first != Vector2i.ZERO and try_move(e, first):
			return
		if second != Vector2i.ZERO:
			try_move(e, second)
		return
	if e.move_cd == 0 and rng.randf() < 0.03:
		var dir: Vector2i = DIRS[rng.randi_range(0, 3)]
		if distance(e.pos + dir, e.home) <= WANDER_RADIUS:
			try_move(e, dir)


## First step of the shortest walkable route from `e` to `goal`, searching at
## most `radius` tiles out. Returns Vector2i.ZERO when there is no route.
func path_step(e, goal: Vector2i, radius: int) -> Vector2i:
	var start: Vector2i = e.pos
	var first := {start: Vector2i.ZERO}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var avoid_safe: bool = e.kind == "npc" and e.hostile
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = p + d
			if first.has(n) or distance(n, start) > radius:
				continue
			var step_dir: Vector2i = d if p == start else first[p]
			if n == goal:
				return step_dir
			if map.is_blocked(n) or occupancy.has(n) or (avoid_safe and map.is_safe(n)):
				continue
			first[n] = step_dir
			queue.append(n)
	return Vector2i.ZERO


# --- persistence -----------------------------------------------------------

func save_state() -> Dictionary:
	return {"version": 1, "player": player.to_dict()}


func load_state(state: Dictionary) -> bool:
	if not state.has("player") or typeof(state["player"]) != TYPE_DICTIONARY:
		return false
	occupancy.erase(player.pos)
	player.from_dict(state["player"])
	if not is_walkable(player.pos):
		var at: Vector2i = _free_near(map.spawn)
		player.pos = at
		player.prev_pos = at
	player.alive = player.hp > 0
	if not player.alive:
		player.hp = player.max_hp
		player.alive = true
	occupancy[player.pos] = player.id
	return true
