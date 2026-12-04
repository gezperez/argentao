extends RefCounted
## What every test file shares (tests/run_tests.gd runs them): the sim's
## scripts, check(), and the helpers that build worlds and scenes.

const GameMap = preload("res://sim/game_map.gd")
const Adventurers = preload("res://sim/adventurers.gd")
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
const Outline = preload("res://sim/outline.gd")
const OutlineTable = preload("res://sim/outline_table.gd")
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
const CreatureInputs = preload("res://sim/ai/creature_inputs.gd")
const Abilities = preload("res://sim/ai/actions/abilities.gd")

var _failures := 0
var _checks := 0

func check(cond: bool, what: String, detail: String = "") -> void:
	_checks += 1
	if not cond:
		_failures += 1
		print("    assertion failed: " + what + (("  [" + detail + "]") if detail != "" else ""))


func open_world(seed_value: int = 1, class_id: String = ""):
	var m = GameMap.new(20, 20)
	m.spawn = Vector2i(2, 2)
	var w = World.new(seed_value, m)
	w.spawn_player(Vector2i(5, 5), class_id) if class_id != "" else w.spawn_player(Vector2i(5, 5))
	return w


func run(w, ticks: int) -> void:
	for i in range(ticks):
		w.step()


func new_char(class_id: String, race_id: String = "human"):
	var w = World.new(11, GameMap.new(14, 14))
	w.spawn_player(Vector2i(5, 5), class_id, race_id, "")
	return w


## All the experience a character has earned, across level-ups.
func total_xp(e) -> int:
	var total: int = e.xp
	for level in range(1, e.level):
		total += Combat.xp_for_level(level)
	return total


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
		g.attack_at = 0
		dummy.effects.clear()
		w.events.clear()
		w.try_attack(g)
		for ev in w.events:
			if ev["type"] == "hit":
				hits += 1
			elif ev["type"] == "effect" and ev["effect"] == "paralysed":
				paralyses += 1
	return {"hits": hits, "paralyses": paralyses}


func kill_in_front(w, template: String) -> void:
	var p = w.player
	p.heading = Vector2i(1, 0)
	# Nobody swaps places (TWEAKS R6): whoever stands there is moved off first.
	var front: Vector2i = p.pos + p.heading
	var in_the_way = null
	if w.occupancy.has(front):
		in_the_way = w.entities.get(w.occupancy[front])
		w.occupancy.erase(front)
	if in_the_way != null:
		var aside: Vector2i = w._free_near(front + Vector2i(1, 0))
		in_the_way.pos = aside
		in_the_way.prev_pos = aside
		w.occupancy[aside] = in_the_way.id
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


## docs/PEOPLE.md P2: adventurers that hunt, drink, flee, help and die like
## you, by the same rules.
func adventurer_at(w, at: Vector2i, cls: String, level: int, side: String = "concord", extra: Dictionary = {}):
	var spec := {"class": cls, "race": "human", "name": "Testa", "level": level, "side": side,
		"bold": 0.5, "greedy": 0.5, "loyal": 1.0, "rich": false, "newcomer": false}
	for k in extra:
		spec[k] = extra[k]
	return w.spawn_adventurer(spec, at)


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


## Raises a character to `level` (past the beginners' cap), full of health,
## mana and stamina.
func raise_to(e, level: int) -> void:
	e.newcomer = false
	while e.level < level:
		Combat.grant_xp(e, Combat.xp_for_level(e.level))
	e.hp = e.max_hp
	e.mana = e.max_mana
	e.sta = e.max_sta


## (tools/ai_bench.gd builds its world with this too, on BENCH_SEED.)
func session_world(peak: int, at_hour: float, seed_value: int = 7):
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(seed_value, first)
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


func marches_world():
	var m = MapLoader.load_file("res://maps/the_marches.json")
	var w = World.new(3, m)
	w.spawn_player(m.spawn, "warrior")
	w.player.side = "concord"
	w.events_on = true
	return w


func place(w, e, at: Vector2i) -> void:
	# A helper that drops a body onto another's tile makes a test that checks
	# nothing real (two bodies on one tile): say so (docs/POLISH.md PO17).
	var other: int = int(w.occupancy.get(at, -1))
	check(other == -1 or other == e.id, "place: the tile %s is free (body %d stands on it)" % [str(at), other])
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


## Stands the character in front of a new artisan of `template`.
func artisan(w, template: String):
	var p = w.player
	var a = w.spawn_npc(template, p.pos + Vector2i(1, 0))
	p.heading = Vector2i(1, 0)
	return a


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
	p.move_at = 0
	w.try_move(p, step - p.pos)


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


## A wolf worth exactly 100 experience at `at`.
func sharing_wolf(w, at: Vector2i):
	var wolf = w.spawn_npc("wolf", w._free_near(at))
	wolf.xp_reward = 100
	return wolf


## The last kill line ("You killed the ...").
func kill_line(w) -> String:
	for i in range(w.events.size() - 1, -1, -1):
		if str(w.events[i].get("type", "")) == "death":
			return str(w.events[i].get("text", ""))
	return ""


## The text of the last info line.
func last_info(w) -> String:
	for i in range(w.events.size() - 1, -1, -1):
		var t: String = str(w.events[i].get("type", ""))
		if t == "info" or t == "death":
			return str(w.events[i].get("text", ""))
	return ""


## Moves the world on to the next tick (at least `at_least` ahead) on which
## `e` looks for a friend to heal (every 4 ticks, docs/FIXES.md P5).
func friend_look_tick(w, e, at_least: int = 0) -> void:
	# The reflex goes by the zone's own clock (docs/SPEED.md S5): both move.
	w.ztick = int(w.zones[w.map.name].get("steps", w.tick))
	w.tick += at_least
	w.ztick += at_least
	while (w.ztick + e.id) % 4 != 0:
		w.tick += 1
		w.ztick += 1
	w.zones[w.map.name]["steps"] = w.ztick


## A body's timers as numbers of ticks left, whatever the world keeps
## (docs/SPEED.md S2): move, attack, cast, item, each effect, respawn.
func timers_of(w, e) -> Dictionary:
	var left := {"move": w.cooldown_left(e, "move"), "attack": w.cooldown_left(e, "attack"),
		"cast": w.cooldown_left(e, "cast"), "item": w.cooldown_left(e, "item"),
		"respawn": maxi(0, e.respawn_at - w.tick) if not e.alive else 0, "alive": e.alive}
	for effect in e.effects:
		left["effect:" + effect] = w.effect_left(e, effect)
	return left


## Sets one of a body's timers to `n` ticks from now, as its own action
## would (docs/SPEED.md S2).
func set_timer(w, e, which: String, n: int) -> void:
	match which:
		"move": e.move_at = w.tick + n
		"attack": e.attack_at = w.tick + n
		"cast": e.cast_at = w.tick + n
		"item": e.item_at = w.tick + n
		"respawn":
			e.respawn_at = w.tick + n
			# Waiting in its zone's list of the dead (S3): rescheduled there too.
			if not e.alive:
				w._rest_dead(e)
