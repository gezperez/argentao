extends SceneTree
## The small recording of docs/ENGINE.md 4.4 (committed, tests/data/e4_small.rec):
## fixed scenes that use every kind of line the recorder writes so far: every
## class and race at two levels, as attacker and as defender, against
## creatures and each other, melee and bow shots and the shield.
##
##   RECORD_OUT=tests/data/e4_small.rec godot --headless --path . --script res://tools/record_small.gd
const World = preload("res://sim/world.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Recorder = preload("res://sim/recorder.gd")
const Group = preload("res://sim/ai/group.gd")
const GMap = preload("res://sim/game_map.gd")


func _init() -> void:
	var w = World.new(5, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	Recorder.on = true
	Recorder.clear()
	var races: Array = ["human", "dwarf", "halfling"]
	var classes: Array = Data.CLASSES.keys()
	var creatures: Array = ["wolf", "bandit", "bandit_archer"]
	var n := 0
	for ci in range(classes.size()):
		for ri in range(races.size()):
			for level in [1, 40]:
				var spec := {"class": classes[ci], "race": races[ri], "name": "R%d" % n, "level": level, "side": "concord",
					"bold": 0.5, "greedy": 0.5, "loyal": 1.0, "rich": false, "newcomer": false}
				var a = w.spawn_adventurer(spec, Vector2i(10 + n % 20, 10 + (n / 20) % 20))
				n += 1
				var other_spec := spec.duplicate()
				other_spec["class"] = classes[(ci + 3) % classes.size()]
				other_spec["race"] = races[(ri + 1) % races.size()]
				var b = w.spawn_adventurer(other_spec, Vector2i(10 + n % 20, 10 + (n / 20) % 20))
				n += 1
				var foes: Array = [a, b]
				for t in creatures:
					foes.append(w.spawn_npc(t, w._free_near(Vector2i(20, 20))))
				for d in foes:
					for k in range(2):
						if d != a:
							Combat.roll_melee(w.rng, a, d)
							Combat.roll_melee(w.rng, d, a)
					if d != a:
						Combat.roll_shot(w.rng, a, d, "arrow")
						Combat.roll_shot(w.rng, a, d, "arrow", true)
						w._shield_stops(d)
						w._shield_stops(a)
	_effects(w)
	_hits(w)
	_kills(w)
	_uses(w)
	var f := FileAccess.open(OS.get_environment("RECORD_OUT"), FileAccess.WRITE)
	for line in Recorder.lines:
		f.store_line(line)
	f.close()
	print("recorded %d lines" % Recorder.lines.size())
	quit()


## Every effect applied to bodies with and without a shrug, a control factor,
## an effect already on, a turn open or not; then their time running out.
func _effects(w) -> void:
	var names: Array = Data.EFFECTS.keys()
	var k := 0
	for name in names:
		for variant in range(5):
			var e = w.spawn_npc("wolf", w._free_near(Vector2i(30, 30))) if variant % 2 == 0 else w.spawn_adventurer({"class": "warrior", "race": "human", "name": "E%d" % k, "level": 5, "side": "concord", "bold": 0.5, "greedy": 0.5, "loyal": 1.0, "rich": false, "newcomer": false}, w._free_near(Vector2i(30, 30)))
			k += 1
			w.tick = 100 + k
			w._turns_open = variant % 3 == 0
			e.last_turn = w.tick - (1 if variant % 4 == 0 else 0)
			e.shrug = 0.5 if variant >= 4 else 0.0
			e.control = 0.5 if variant % 3 == 1 else 1.0
			if name == "paralysed" and variant == 3:
				w.apply_effect(e, "steadied", 40)
			if variant == 2:
				w.apply_effect(e, name, 30, 2, null)
			w.apply_effect(e, name, 60 + variant * 10, 3 if variant % 2 == 0 else 0, e, 2 if variant % 5 == 0 else 1)
			if name in ["poisoned", "bleeding", "burning"]:
				continue
			for t in [30, 300]:
				w.tick = 100 + k + t
				w._tick_effects(e, 1)
			if name == "hidden" or name == "veiled":
				e.hidden = true
				w.apply_effect(e, name, 10, 0, null)
				w.tick += 20
				w._tick_effects(e, 0)
	w._turns_open = false


func _adv(w, cls: String, side: String, level: int, k: int):
	return w.spawn_adventurer({"class": cls, "race": "human", "name": "H%d" % k, "level": level, "side": side, "bold": 0.5, "greedy": 0.5,
		"loyal": 1.0, "rich": false, "newcomer": false}, w._free_near(Vector2i(8 + k % 5, 8 + k / 5)))


## Blows between every kind of body: a character hitting a creature (claim,
## first blow, ambush), a creature hitting the player, soldiers of a side,
## friends of one side, a team betrayed, an adventurer remembering, a hidden or
## meditating or gating target found out, and the poison, bleed and burn bites.
func _hits(w) -> void:
	var k := 0
	var player = w.player
	for variant in range(6):
		var hero = _adv(w, "warrior", "concord", 10, k)
		k += 1
		var wolf = w.spawn_npc("wolf", w._free_near(Vector2i(30, 8)))
		var guard = w.spawn_npc("concord_soldier", w._free_near(Vector2i(30, 10)))
		var other = _adv(w, "cleric", "concord" if variant % 2 == 0 else "host", 10, k)
		k += 1
		w.tick = 500 + variant
		hero.ambush = variant % 3 == 0
		w._damage(wolf, 7, hero)
		w._damage(wolf, 4, hero)
		w._damage(guard, 5, hero)
		w._damage(other, 6, hero)
		w._damage(hero, 3, wolf)
		w._damage(hero, 2, hero)
		w._damage(player, 3, wolf)
		if variant == 1:
			Group.form(w, hero, other)
			w._damage(other, 2, hero)
		if variant >= 2:
			other.hidden = true
			other.effects["hidden"] = w.tick + 100
			w._damage(other, 1, wolf)
			other.meditating = true
			other.gate_at = w.tick + 50
			w._damage(other, 1, wolf)
		if variant >= 4:
			wolf.claimed_by = other.id
			w._damage(wolf, 1, hero)
			other.alive = false
			w._damage(wolf, 1, hero)
			other.alive = true
		for effect in ["poisoned", "bleeding", "burning"]:
			var victim = w.spawn_npc("bandit", w._free_near(Vector2i(31, 12)))
			victim.hp = victim.max_hp
			victim.claimed_by = hero.id if variant % 2 == 0 else -1
			w.apply_effect(victim, effect, 90, 3 + variant, hero if variant % 3 != 2 else victim, 2)
			w.tick += 30
			w._tick_effects(victim, 1 + variant % 2)
			w.tick += 70
			w._tick_effects(victim, 1)


func _adv_at(w, cls: String, side: String, level: int, at: Vector2i, k: int):
	return w.spawn_adventurer({"class": cls, "race": "human", "name": "K%d" % k, "level": level, "side": side, "bold": 0.5,
		"greedy": 0.5, "loyal": 1.0, "rich": false, "newcomer": k % 7 == 0}, w._free_near(at))


## Deaths of creatures, by an adventurer alone or with a team (an adventurer
## and the player near), by the player (a faction's soldier too), by a renegade,
## by another creature and by itself; killers one xp short of a level, with luck,
## with and without the right to speak; creatures with and without gold and drops.
func _kills(w) -> void:
	var templates: Array = ["wolf", "bandit_archer", "rootwarden", "concord_soldier", "drake", "highwayman"]
	var classes: Array = ["warrior", "cleric", "mage", "hunter"]
	var k := 0
	for variant in range(11):
		for t in templates:
			var at := Vector2i(10 + (k * 3) % 20, 10 + (k * 7) % 20)
			var hero = _adv_at(w, classes[k % classes.size()], "concord", 5 + (k % 5) * 8, at, k)
			k += 1
			w.tick = 1000 + k * 50
			hero.speak_ready = 0 if variant % 3 != 1 else w.tick + 100
			hero.skills["luck"] = (variant % 4) * 12
			hero.practice["luck"] = 0 if variant % 2 == 0 else 5000
			if variant % 2 == 1:
				hero.xp = Combat.xp_for_level(hero.level) - 1
			var killer = hero
			if variant == 4 or variant == 5:
				killer = w.player
				w.player.pos = w._free_near(at)
				w.player.xp = 0
				w.player.side = "concord" if variant == 4 else "unsworn"
				w.player.former_side = "" if variant == 4 else "concord"
				w.player.pardon_left = -1 if variant == 4 else 500
			if variant == 6:
				hero.side = "unsworn"
				hero.former_side = "concord"
			if variant == 7 or variant == 8:
				var mate = _adv_at(w, "cleric", "concord", 10, at + Vector2i(1, 1), k)
				mate.xp = Combat.xp_for_level(mate.level) - 1 if variant == 8 else 0
				mate.speak_ready = 0
				var gid: int = Group.form(w, hero, mate)
				if variant == 8:
					w.groups[gid]["members"].append(w.player.id)
					w.player.group = gid
					w.player.pos = w._free_near(at + Vector2i(2, 0))
			var c = w.spawn_npc(t, w._free_near(at + Vector2i(2, 1)))
			c.hp = 1
			if variant == 9:
				var other = w.spawn_npc("wolf", w._free_near(at + Vector2i(3, 0)))
				w._damage(c, 5, other)
			elif variant == 10:
				w._damage(c, 5, c)
			else:
				w._damage(c, 5, killer)
			w.loot_owned_by_other(hero, c.pos)
			w.loot_owned_by_other(w.player, c.pos)
			w.tick += 3
		w.player.group = -1
	# The dead come back (a random spot, or home when the zone has no spawn tiles), then the piles fade.
	w.tick += 2000
	w._respawn_due(w.zones[w.map.name])
	w.tick += 7000
	w._sweep_ground()
	# Back at home when random spawns are off; and the home tile taken (the next free tile).
	w.random_spawns = false
	for t in templates:
		var c = w.spawn_npc(t, w._free_near(Vector2i(12, 12)))
		c.hp = 1
		w._damage(c, 5, w.player)
		if t == "wolf":
			w.occupancy[c.home] = -5
	w.tick += 2000
	w._respawn_due(w.zones[w.map.name])
	w.random_spawns = true


## Potions, food (with an effect), and scrolls (taught, refused for class, for no mana, for the gate,
## known already), a body that may not use items yet, a dead one, an item it does not hold; zone step 1 and 3.
func _uses(w) -> void:
	var foods: Array = ["red_potion", "blue_potion", "cooked_fish", "hunters_stew"]
	var scrolls: Array = ["scroll_mend", "scroll_ember_lash", "scroll_glacial_maw", "scroll_immolate", "scroll_blessed_edge", "scroll_cure_poison"]
	var k := 0
	for cls in ["warrior", "mage", "paladin", "hunter"]:
		for level in [3, 40]:
			var e = _adv_at(w, cls, "concord", level, Vector2i(14 + k % 12, 30 + k / 12), 900 + k)
			k += 1
			e.hp = maxi(1, e.max_hp / 3)
			e.mana = 0
			e.sta = 0
			e.skills["magic"] = 0 if level == 3 else 100
			for id in foods + scrolls:
				e.inventory[id] = 2
			e.effects["poisoned"] = w.tick + 500
			w._zone_step = 1 if level == 3 else 3
			for id in foods + scrolls + ["bandage_none", "iron_sword"]:
				w.tick += 5
				w.use_item(e, id)
				if id == "scroll_mend":
					w.use_item(e, id)  # known now, or refused the first time
				e.item_at = 0 if id != "red_potion" else e.item_at
			w._zone_step = 1
	var dead = _adv_at(w, "warrior", "concord", 5, Vector2i(30, 30), 990)
	dead.inventory["red_potion"] = 1
	dead.alive = false
	w.use_item(dead, "red_potion")
