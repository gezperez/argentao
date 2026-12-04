extends SceneTree
## The small recording of docs/ENGINE.md 4.4 (committed, tests/data/e4_small.rec.gz):
## fixed scenes that use every kind of line the recorder writes so far: every
## class and race at two levels, as attacker and as defender, against
## creatures and each other, melee and bow shots and the shield.
##
##   RECORD_OUT=tests/data/e4_small.rec.gz godot --headless --path . --script res://tools/record_small.gd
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
	if OS.get_environment("RECORD_SET") == "creatures":
		# tests/data/e5_small.rec.gz: the creatures' scenes alone (the E4 ones are in e4_small.rec).
		_targets(w)
		_turns(w)
		_abilities(w)
		_steers(w)
		_idles(w)
		_write()
		return
	if OS.get_environment("RECORD_SET") == "adventurers":
		# tests/data/e6_small.rec.gz: the adventurers' scenes (E6).
		_decisions(w)
		_decisions_extra()
		_reflexes()
		_tasks_and_logouts()
		_teams()
		_teams_player()
		_write()
		return
	if OS.get_environment("RECORD_SET") == "upkeep":
		# tests/data/e7a_small.rec.gz: the body upkeep of the zone's step (E7a).
		_upkeep()
		_write()
		return
	if OS.get_environment("RECORD_SET") == "intents":
		# tests/data/e8_intents.rec.gz: players' intents through the inbox (SCALE 18.13), accepted and refused (E8).
		_intents()
		_write()
		return
	if OS.get_environment("RECORD_SET") == "ladder":
		# tests/data/e7a_ladder.rec.gz: the zone clock with the overload ladder stepping through 1 to 3 and back (SCALE 18.12).
		_zones(true)
		_write()
		return
	if OS.get_environment("RECORD_SET") == "zones":
		# tests/data/e7a_zones.rec.gz: the zone clock and who runs (E7a).
		_zones()
		_write()
		return
	if OS.get_environment("RECORD_SET") == "thinks":
		# tests/data/e6g_small.rec.gz: the actions' scenes and the logouts, as whole ticks of an adventurer (E6g).
		think_mode = true
		Recorder.think_every = 1
		_actions()
		_thinks_logouts()
		Recorder.think_every = 0
		_write()
		return
	if OS.get_environment("RECORD_SET") == "actions":
		# tests/data/e6f_small.rec.gz: the actions' scenes (E6f).
		_actions()
		_write()
		return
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
	_casts(w)
	_casts_more(w)
	_casts_last(w)
	_write()


## The actions' scenes run whole ticks (E6g): reflexes, logout, decision and action as one line `think`.
var think_mode := false


func _run(Reasoner, w, a, whole := true) -> void:
	# The common activities as whole ticks a quarter of the time (the file would be too big); the rare ones always.
	if a.activity in ["fight", "roam", "stay", "rest", "follow"] and (w.tick / 3 + a.id) % 4 != 0:
		whole = false
	if think_mode and whole:
		Reasoner.think(w, a)
	else:
		Reasoner.act(w, a)


func _write() -> void:
	# RECORD_OUT may end in .gz: written plain, then compressed (tests/data keeps the small recordings gzipped).
	var out_path: String = OS.get_environment("RECORD_OUT")
	var gz: bool = out_path.ends_with(".gz")
	if gz:
		out_path = out_path.trim_suffix(".gz")
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	for line in Recorder.lines:
		f.store_line(line)
	if OS.get_environment("RECORD_SET") in ["adventurers", "actions", "thinks", "upkeep", "zones", "ladder"]:
		f.store_line("act|k|%s" % Recorder.act_k())
		f.store_line("upkeep|k|%s" % Recorder.upkeep_k())
		f.store_line("zclock|k|%s" % Recorder.zclock_k())
	f.close()
	if gz:
		OS.execute("gzip", ["-9", "-n", "-f", out_path])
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


## Casts of bolts, heals and cures: every class at two levels and two Magic skills, on a creature, an enemy
## character, a friend and itself, hidden, meditating, held, blind, dry of mana, twice in a row (cooldowns),
## and creatures' own bolts on characters (resisted, warded, blessed).
func _casts(w) -> void:
	var spells: Array = ["spark", "mend", "firebolt", "frost_shard", "immolate", "cataclysm", "font_of_life", "cure_poison", "release"]
	var k := 0
	for cls in ["mage", "cleric", "paladin", "warrior"]:
		for level in [3, 40]:
			var at := Vector2i(4 + (k % 8) * 4, 4 + (k / 8) * 6)
			var e = _adv_at(w, cls, "concord", level, at, 1200 + k)
			var foe = w.spawn_npc("wolf", w._free_near(at + Vector2i(2, 0)))
			var host = _adv_at(w, "warrior", "host", level, at + Vector2i(0, 2), 1300 + k)
			var mate = _adv_at(w, "cleric", "concord", level, at + Vector2i(-2, 0), 1400 + k)
			k += 1
			for b in [foe, host, mate]:
				b.max_hp = 100000
				b.hp = 100000
			for id in spells:
				if not e.learned.has(id):
					e.learned.append(id)
			for magic in [0, 100]:
				for variant in (["plain"] if magic == 0 else ["plain", "dry"]):
					e.skills["magic"] = magic
					e.mana = e.max_mana
					e.hidden = false
					e.meditating = false
					e.effects.erase("paralysed")
					e.effects.erase("blinded")
					e.cast_at = 0
					e.spell_ready.clear()
					match variant:
						"hidden":
							e.hidden = true
							e.effects["hidden"] = w.tick + 500
						"meditating":
							e.meditating = true
						"paralysed":
							e.effects["paralysed"] = w.tick + 500
						"blind":
							e.effects["blinded"] = w.tick + 500
						"dry":
							e.mana = 5
						"weak":
							e.level = 1
					for id in spells:
						w.tick += 90
						mate.hp = mate.max_hp / 2
						mate.effects["poisoned"] = w.tick + 400
						mate.effects["slowed"] = w.tick + 400
						host.effect_power["blessed"] = 15
						host.effects["blessed"] = w.tick + 500
						host.skills["resistance"] = 50
						e.hp = e.max_hp / 2
						e.effects["poisoned"] = w.tick + 400
						for target in ([foe, host] if Data.SPELLS[id]["kind"] == "bolt" else [mate, e]):
							w.tick += 60
							w._zone_step = 1 if magic == 0 else 3
							w.try_cast(e, id, target.pos)
							if target == foe and not foe.alive:
								foe = w.spawn_npc("wolf", w._free_near(at + Vector2i(2, 0)))
								foe.max_hp = 100000
								foe.hp = 100000
							e.mana = maxi(e.mana, 40) if variant != "dry" else e.mana
						w.try_cast(e, id, e.pos)  # again at once: a cooldown
					e.level = level
	# Creatures' bolts on characters: resisted, absorbed by their gear, warded, blessed.
	var caster = w.spawn_npc("wolf", w._free_near(Vector2i(30, 30)))
	var victim = _adv_at(w, "warrior", "concord", 20, caster.pos + Vector2i(2, 0), 1500)
	victim.max_hp = 100000
	victim.hp = 100000
	var tough = _adv_at(w, "mage", "concord", 40, caster.pos + Vector2i(0, 2), 1501)
	tough.max_hp = 100000
	tough.hp = 100000
	tough.skills["resistance"] = 80
	tough.effect_power["blessed"] = 30
	tough.effects["blessed"] = w.tick + 5000
	var guard = w.spawn_npc("wolf", w._free_near(Vector2i(28, 34)))
	guard.max_hp = 100000
	guard.hp = 100000
	guard.ward = 3
	for round in range(6):
		for id in ["hex", "chill", "arrow_shot", "wisp_bolt", "frost_bolt", "thrown_rock", "fire_bolt", "powder_shot"]:
			for t in [victim, tough]:
				w.tick += 100
				caster.cast_at = 0
				caster.mana = 100
				w.try_cast(caster, id, t.pos)
			if id == "hex":
				victim.effects["warded"] = w.tick + 500
				victim.effect_power["warded"] = 4
	caster.alive = false
	w.try_cast(caster, "hex", victim.pos)
	caster.alive = true
	w.try_cast(caster, "no_such_spell", victim.pos)


## Holds, wards, auras and veils: the same casters, on a creature, an enemy character, a friend and themselves,
## alone and in a team (the aura reaches the teammates in reach).
func _casts_more(w) -> void:
	var spells: Array = ["snare", "bind", "second_skin", "envenom", "blind", "veil", "hallowed_ground", "blessed_edge", "oathguard"]
	var k := 0
	for cls in ["mage", "cleric", "paladin", "warrior"]:
		for level in [3, 40]:
			var at := Vector2i(4 + (k % 8) * 4, 4 + (k / 8) * 6)
			var e = _adv_at(w, cls, "concord", level, at, 1600 + k)
			var foe = w.spawn_npc("wolf", w._free_near(at + Vector2i(2, 0)))
			var host = _adv_at(w, "warrior", "host", level, at + Vector2i(0, 2), 1700 + k)
			var mate = _adv_at(w, "cleric", "concord", level, at + Vector2i(-2, 0), 1800 + k)
			k += 1
			for b in [foe, host, mate]:
				b.max_hp = 100000
				b.hp = 100000
			for id in spells:
				if not e.learned.has(id):
					e.learned.append(id)
			var team := false
			for magic in [0, 100]:
				for variant in (["plain"] if magic == 0 else ["plain", "hidden", "team"]):
					e.skills["magic"] = magic
					e.mana = e.max_mana
					e.hidden = false
					e.effects.erase("hidden")
					e.effects.erase("veiled")
					e.spell_ready.clear()
					if variant == "hidden":
						e.hidden = true
						e.effects["hidden"] = w.tick + 500
					if variant == "dry":
						e.mana = 5
					if variant == "team" and not team:
						Group.form(w, e, mate)
						team = true
					for id in spells:
						var kind: String = Data.SPELLS[id]["kind"]
						var targets: Array = [foe, host] if kind == "hold" else ([mate, e] if kind == "ward" else [e])
						for target in targets:
							w.tick += 700
							w._zone_step = 1 if magic == 0 else 3
							e.cast_at = 0
							e.mana = e.max_mana if variant != "dry" else 5
							foe.effects.erase("paralysed")
							foe.effects.erase("steadied")
							w.try_cast(e, id, target.pos)
						w.tick += 5
						w.try_cast(e, id, e.pos)  # at once again: a cooldown


## Area spells (who stands in reach), revive (a ghost near), the gate (a player, in a fight or calm, carrying the
## Relic or not) and the warrior techniques (health, stamina, effects already on, creatures only).
func _casts_last(w) -> void:
	var k := 0
	for cls in ["mage", "cleric", "paladin"]:
		for level in [3, 40]:
			var at := Vector2i(6 + (k % 6) * 5, 24 + (k / 6) * 6)
			var e = _adv_at(w, cls, "concord", level, at, 2000 + k)
			var wolves: Array = []
			for i in range(3):
				var wolf = w.spawn_npc("wolf", w._free_near(at + Vector2i(3 + i, 0)))
				wolf.max_hp = 100000
				wolf.hp = 100000
				wolves.append(wolf)
			var host = _adv_at(w, "warrior", "host", level, at + Vector2i(3, 1), 2100 + k)
			host.max_hp = 100000
			host.hp = 100000
			host.skills["resistance"] = 40
			var mate = _adv_at(w, "cleric", "concord", level, at + Vector2i(3, 2), 2200 + k)
			var ghost = _adv_at(w, "cleric", "concord", level, at + Vector2i(-2, 0), 2300 + k)
			k += 1
			for id in ["hailfall", "revive"]:
				e.learned.append(id)
			for magic in [0, 100]:
				e.skills["magic"] = magic
				for variant in ["near", "far"] if magic == 100 else ["near"]:
					w._zone_step = 1 if magic == 0 else 3
					for id in ["hailfall", "revive"]:
						w.tick += 300
						e.cast_at = 0
						e.mana = e.max_mana
						ghost.ghost = true
						ghost.alive = false
						ghost.hp = 0
						var aim: Vector2i = wolves[0].pos if variant == "near" else wolves[0].pos + Vector2i(12, 0)
						if id == "revive":
							aim = ghost.pos
						w.try_cast(e, id, aim)
						for wolf in wolves:
							if not wolf.alive:
								wolf.alive = true
								wolf.hp = 100000
	# The gate: players.
	for cls in ["mage", "warrior"]:
		for variant in ["calm", "fight", "relic", "ghost", "dry"]:
			var p = w.spawn_player(w._free_near(Vector2i(34, 6 + k)), cls)
			k += 1
			p.skills["magic"] = 100
			p.level = 40
			p.learned.append("homeward_gate")
			p.mana = p.max_mana
			w.tick += 400
			p.last_fight = w.tick - (50 if variant == "fight" else 5000)
			p.carrying = "relic" if variant == "relic" else ""
			p.ghost = variant == "ghost"
			p.mana = 3 if variant == "dry" else p.mana
			w.try_cast(p, "homeward_gate", p.pos)
			w.try_cast(p, "homeward_gate", p.pos)
	# Techniques.
	for cls in ["warrior", "hunter", "gladiator"]:
		for level in [5, 40]:
			var e = _adv_at(w, cls, "concord", level, Vector2i(30 + k % 5, 10 + k / 5), 2400 + k)
			k += 1
			var wolf = w.spawn_npc("wolf", w._free_near(e.pos + Vector2i(2, 0)))
			wolf.max_hp = 100000
			wolf.hp = 100000
			var host = _adv_at(w, "warrior", "host", level, e.pos + Vector2i(0, 2), 2500 + k)
			host.max_hp = 100000
			host.hp = 100000
			for id in ["break_free", "frenzy", "second_wind", "pin", "war_cry", "eclipse_fist", "piercing_shot"]:
				e.learned.append(id)
			for variant in ["plain", "hurt", "tired", "afflicted", "on"]:
				for id in ["break_free", "frenzy", "second_wind", "pin", "war_cry", "eclipse_fist", "piercing_shot"]:
					w.tick += 1300
					e.spell_ready.clear()
					e.sta = 3 if variant == "tired" else e.max_sta
					e.hp = maxi(1, e.max_hp / 2) if variant == "hurt" else e.max_hp
					e.effects.clear()
					if variant == "afflicted":
						e.effects["poisoned"] = w.tick + 500
						e.effects["paralysed"] = w.tick + 500
					if variant == "on":
						e.effects["frenzy"] = w.tick + 500
						e.effects["war_cry"] = w.tick + 500
					w._zone_step = 1 if variant != "on" else 3
					w.try_cast(e, id, wolf.pos)
					if id == "pin":
						w.try_cast(e, id, host.pos)


## The choice of a target: a creature with a threat table, characters beside it, at range and far, of its own level
## and ten above (ignored), hidden or dead (dropped), with threat that passes the target by a little or a lot, a boss,
## a soldier, at every phase of the decision.
func _targets(w) -> void:
	var k := 0
	for template in ["wolf", "concord_soldier", "drake"]:
		for gap in [0, 12]:
			var at := Vector2i(6 + (k % 7) * 5, 8 + (k / 7) * 5)
			var c = w.spawn_npc(template, w._free_near(at))
			c.max_hp = 100000
			c.hp = 100000
			var level: int = c.level + gap
			var a = _adv_at(w, "warrior", "concord", level, c.pos + Vector2i(1, 0), 2600 + k)
			var b = _adv_at(w, "mage", "host", level, c.pos + Vector2i(4, 0), 2700 + k)
			var d = _adv_at(w, "cleric", "concord", level, c.pos + Vector2i(0, 12), 2800 + k)
			k += 1
			for scene in range(12):
				w._zone_step = 1 if scene % 2 == 0 else 4
				c.threat = {}
				if scene % 3 == 0:
					c.threat[a.id] = 100
					c.threat[b.id] = 105 + scene * 5
				elif scene % 3 == 1:
					c.threat[b.id] = 120
					c.threat[a.id] = 100
					c.threat[d.id] = 40
				c.target_id = a.id if scene % 4 != 3 else b.id
				b.hidden = scene == 5
				d.alive = scene != 7
				c.boss = scene == 9
				for ztick in range(0, 10):
					w.ztick = ztick
					w._choose_target(c)
				b.hidden = false
				d.alive = true
				c.boss = false


## The beast's turn: creatures around a character (beside, at a diagonal, in bow range, out of reach, none in
## sight), taking melee and ranged tokens until they run out, walking, wandering, and soldiers off their post.
func _turns(w) -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var k := 0
	for template in ["wolf", "bandit_archer", "concord_soldier"]:
		for scene in range(10):
			var at := Vector2i(4 + (k % 7) * 5, 4 + (k / 7) * 6)
			k += 1
			var target = _adv_at(w, "warrior", "concord", 5, at, 3000 + k)
			target.max_hp = 100000
			target.hp = 100000
			var crowd: Array = []
			var offsets: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1)]
			var far: bool = scene % 5 == 4
			for i in range(5):
				var off: Vector2i = offsets[i] if scene % 5 == 0 else (Vector2i(1, 1) * (1 + i % 2) if scene % 5 == 1 else (Vector2i(4, i) if scene % 5 == 2 else (Vector2i(9, i) if scene % 5 == 3 else Vector2i(39 - 2 * at.x + i, 39 - 2 * at.y))))
				var c = w.spawn_npc(template, w._free_near(at + off))
				c.max_hp = 100000
				c.hp = 100000
				if template == "concord_soldier":
					c.guard_post = scene % 2 == 0
					c.home = c.pos + Vector2i(0, 5)
				if not far:
					c.threat[target.id] = 100 + i
				crowd.append(c)
			for step in range(10):
				w._zone_step = 1 if scene < 5 else 4
				w.tick += 7
				w.ztick += 1
				for c in crowd:
					c.move_at = 0 if step % 3 == 0 else c.move_at
					c.cast_at = 0 if step % 2 == 0 else c.cast_at
					Reasoner.think_creature(w, c)


## Walking round a wall, with the search budget short or not, a goal that moves, one walled in, and fleeing in a corner.
func _steers(w) -> void:
	var Steer = load("res://sim/ai/steer.gd")
	for x in range(5, 31):
		if x != 20:
			w.map.set_tile(Vector2i(x, 34), 4)
	# A walled-in goal.
	for p in [Vector2i(34, 30), Vector2i(36, 30), Vector2i(35, 29), Vector2i(35, 31)]:
		w.map.set_tile(p, 4)
	var walkers: Array = []
	for i in range(12):
		var e = w.spawn_npc("wolf", w._free_near(Vector2i(6 + i * 2, 36)))
		e.max_hp = 100000
		e.hp = 100000
		walkers.append(e)
	for step in range(70):
		w.tick += 3
		for i in range(walkers.size()):
			var e = walkers[i]
			e.move_at = 0 if step % 4 == 0 else e.move_at
			w.searches_left = 1 if (step + i) % 5 == 0 else 8
			var goal := Vector2i(8 + i * 2, 30) if step < 35 else Vector2i(10 + i * 2, 31)
			if i == 11:
				goal = Vector2i(35, 30)
			if i == 10 and step > 50:
				goal = e.pos + Vector2i(1, 0)
			Steer.toward(w, e, goal, 20, i % 3 == 0)
	var runner = w.spawn_npc("wolf", Vector2i(1, 1))
	for step in range(12):
		w.tick += 4
		runner.move_at = 0
		Steer.away(w, runner, runner.pos + Vector2i(1, 1) if step % 2 == 0 else Vector2i(0, 0))


## The abilities: fury (hurt and not), gaze, charge, pounce, rain, rally and pull, at distances that fit and that do not.
func _abilities(w) -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var k := 0
	for template in ["grey_wolf", "boar", "lynx", "stone_foreman", "drake", "lamplighter", "siren", "obsidian_matriarch", "gutter_king", "leviathan"]:
		for scene in range(8):
			var at := Vector2i(3 + (k % 7) * 5, 12 + (k / 7) % 4 * 4)
			k += 1
			var target = _adv_at(w, "warrior", "concord", 5, at, 4000 + k)
			target.max_hp = 100000
			target.hp = 100000
			var offs: Array = [Vector2i(3, 0), Vector2i(0, -4), Vector2i(-2, 0), Vector2i(5, 0), Vector2i(2, 2), Vector2i(0, 3), Vector2i(-6, 0), Vector2i(1, 0)]
			var c = w.spawn_npc(template, w._free_near(at + offs[scene]))
			c.max_hp = 100000
			c.hp = 100000 if scene % 2 == 0 else 30000
			c.threat[target.id] = 200
			if template in ["lamplighter", "gutter_king"]:
				for i in range(3):
					w.spawn_npc("bandit", w._free_near(c.pos + Vector2i(i - 1, 1)))
			for step in range(14):
				w._zone_step = 1
				w.tick += 25
				w.ztick += 1
				c.move_at = 0
				c.cast_at = 0
				if step % 5 == 4:
					target.alive = true
				Reasoner.think_creature(w, c)


## Asleep, idling or thinking: quiet and busy zones, decision ticks and not, a creature hurt, on loot, with a grudge, a guard, a soldier.
func _idles(w) -> void:
	Recorder.idle_all = true
	var z: Dictionary = w.zones[w.map.name]
	var asleep: Dictionary = w._asleep_of(z)
	var k := 0
	for template in ["wolf", "concord_soldier", "bandit", "rat"]:
		for scene in range(12):
			var c = w.spawn_npc(template, w._free_near(Vector2i(4 + (k % 17) * 2, 36 + (k / 17) % 3)))
			k += 1
			c.home = c.pos
			match scene % 6:
				1:
					c.hp = c.max_hp - 1
				2:
					c.threat[1] = 5
				3:
					c.guard_post = true
				4:
					w.ground[c.pos] = {"items": {}, "gold": 1, "expires": w.tick + 1000, "bag": false}
				5:
					c.target_id = 1
			for step in range(8):
				w.tick += 3 + step
				w.ztick += 1
				w._zone_quiet = scene % 2 == 0
				w._zone_decision_steps = 1 + (scene % 3)
				w.sleeping = scene % 5 != 4
				w._zone_step = 1 if scene < 9 else 4
				c.move_at = 0 if step % 2 == 0 else c.move_at
				w._creature_dispatch(c, asleep)
				asleep.erase(c.id)
	Recorder.idle_all = false


## Adventurers deciding: lone and in teams, hurt, with foes near, creatures to hunt, a pile; and what they remember.
func _decisions(w) -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var Group = load("res://sim/ai/group.gd")
	var Memory = load("res://sim/ai/memory.gd")
	Recorder.all_decisions = true
	var classes: Array = Data.CLASSES.keys()
	var crowd: Array = []
	for i in range(30):
		var side: String = ["concord", "host", "concord"][i % 3]
		var a = _adv_at(w, classes[i % classes.size()], side, 3 + (i * 7) % 40, Vector2i(3 + (i % 10) * 3, 3 + (i / 10) * 3), 6000 + i)
		a.home = a.pos
		crowd.append(a)
	for i in range(0, 30, 6):
		Group.form(w, crowd[i], crowd[i + 1])
		Group.join(w, crowd[i].group, crowd[i + 2])
	for i in range(14):
		var c = w.spawn_npc(["wolf", "bandit", "rat", "skeleton"][i % 4], w._free_near(Vector2i(5 + (i % 7) * 4, 5 + (i / 7) * 9)))
		c.threat[crowd[i].id] = 400
	for step in range(60):
		w.tick += 5
		w.ztick += 1
		for i in range(crowd.size()):
			var a = crowd[i]
			if step % 40 == 0 and i % 4 == 0:
				a.hp = maxi(1, a.max_hp * (1 + (step / 40) % 3) / 6)
			if step % 25 == 0 and i % 2 == 0:
				a.target_id = -1
				a.mind.erase("why")
			if a.alive:
				a.move_at = 0
				a.last_turn = w.tick
				Reasoner.decide(w, a)
	for i in range(40):
		Memory.note(crowd[0], 9000 + i % 12, (i * 37) % 90 - 40)
		Memory.note(crowd[1], crowd[1].id, 5)
	crowd[2].mind["died_at"] = {"zone": w.map.name, "level": 9, "tick": w.tick - 100}
	Memory.level_cap(w, crowd[2])
	crowd[2].mind["died_at"] = {"zone": w.map.name, "level": 9, "tick": w.tick - 20000}
	Memory.level_cap(w, crowd[2])
	crowd[2].mind["died_at"] = {"zone": "elsewhere", "level": 9, "tick": w.tick}
	Memory.level_cap(w, crowd[2])
	Recorder.all_decisions = false


## The choices the first scene does not reach: flee (foes on it, low health, no
## red potions), the event (an event is on, level 20 and up, not in a team) and
## the town trip (a town with a merchant, short of potions with gold to buy).
func _decisions_extra() -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var Group = load("res://sim/ai/group.gd")
	var w = World.new(11, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	w.map.town = "Hollow"
	w.map.side = "concord"
	w.map.safe_rect = Rect2i(31, 31, 8, 8)
	w.map.spawn = Vector2i(34, 34)
	w.spawn_npc("merchant", Vector2i(34, 34))
	w.event = {"kind": "border", "zone": w.map.name, "rect": [20, 20, 6, 6], "ends": w.tick + 100000,
		"progress": {"concord": 0, "host": 0}, "contrib": {}, "squad": []}
	Recorder.all_decisions = true
	var classes: Array = Data.CLASSES.keys()
	var crowd: Array = []
	for i in range(24):
		var side := "concord"
		var level: int = 8 + i % 5 if i % 4 == 1 or i % 4 == 2 else 22 + i % 5
		var a = _adv_at(w, classes[i % classes.size()], side, level, Vector2i(3 + (i % 8) * 3, (6 + (i / 8) * 4) if i % 4 == 0 else 26 + (i / 8) * 3), 7000 + i)
		a.home = a.pos
		crowd.append(a)
	for i in range(0, 24, 6):
		Group.form(w, crowd[i], crowd[i + 1])
	for step in range(30):
		w.tick += 5
		w.ztick += 1
		for i in range(crowd.size()):
			var a = crowd[i]
			if not a.alive:
				continue
			match i % 4:
				0:  # pressed: a creature on it, hurt, out of potions
					a.inventory.erase("red_potion")
					a.hp = maxi(1, a.max_hp / 8)
					if step % 15 == 0:
						var c = w.spawn_npc("wolf", w._free_near(a.pos + Vector2i(1, 0)))
						c.target_id = a.id
				1:  # short of potions, with gold
					a.inventory.erase("red_potion")
					a.gold = 5000
				2:  # a full pack
					a.gold = 5000
					for k in range(Data.MAX_STACKS):
						a.inventory["junk%d" % k] = 1
			if step % 10 == 0:
				a.target_id = -1
				a.mind.erase("why")
			a.move_at = 0
			a.last_turn = w.tick
			Reasoner.decide(w, a)
	Recorder.all_decisions = false


## The reflexes (E6c): potions (red and blue, the last one, a cooldown), a caster's
## heal and cures of itself, a friend's heal or cure (the loyalty roll), a mender's ward,
## a revive, and a warrior's techniques, over steps that move the clock.
func _reflexes() -> void:
	var Reflexes = load("res://sim/ai/reflexes.gd")
	var Group = load("res://sim/ai/group.gd")
	var w = World.new(13, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	Recorder.all_reflex = true
	var casters: Array = []
	var fighters: Array = []
	var k := 0
	for cls in ["cleric", "mage", "paladin", "cleric", "wanderer"]:
		for j in range(3):
			var a = _adv_at(w, cls, "concord", 30 + j * 10, Vector2i(4 + k * 2, 10 + j * 2), 8000 + k)
			a.skills["magic"] = 90
			for sp in ["release", "purify", "cure_poison", "revive"]:
				if not a.learned.has(sp):
					a.learned.append(sp)
			casters.append(a)
			k += 1
	for cls in ["warrior", "hunter", "gladiator"]:
		for j in range(4):
			var a = _adv_at(w, cls, "concord", 12 + j * 10, Vector2i(4 + k * 2, 20 + j), 8000 + k)
			fighters.append(a)
			k += 1
	Group.form(w, casters[0], casters[1])
	Group.join(w, casters[0].group, casters[2])
	Group.form(w, casters[3], casters[4])
	Group.join(w, casters[3].group, casters[5])
	for i in range(casters.size()):
		casters[i].loyal = [1.0, 0.2, 0.6][i % 3]
	var wolf = w.spawn_npc("wolf", w._free_near(Vector2i(30, 30)))
	for step in range(30):
		w.tick += 7
		w.ztick += 1
		for i in [2, 5]:
			casters[i].ghost = step % 10 in [3, 4]
		for i in range(casters.size()):
			var a = casters[i]
			a.cast_at = 0
			a.item_at = 0 if step % 5 != 4 else w.tick + 50
			a.mana = a.max_mana if (step + i) % 6 != 0 else a.max_mana / 5
			a.hp = maxi(1, a.max_hp * [10, 6, 3, 9, 4, 8, 2][(step * 3 + i) % 7] / 10)
			a.effects.clear()
			match (step + i) % 8:
				1: a.effects["poisoned"] = w.tick + 200
				2: a.effects["bleeding"] = w.tick + 200
				3: a.effects["paralysed"] = w.tick + 200
				5: a.effects["burning"] = w.tick + 200
			a.inventory["red_potion"] = 0 if (step + i) % 9 == 0 else 1 + (step + i) % 3
			a.inventory["blue_potion"] = 1
			wolf.target_id = casters[(step / 6) % casters.size()].id
			Reflexes.drink(w, a)
			Reflexes.spells(w, a)
		for i in [2, 5]:
			casters[i].ghost = false
		for i in range(fighters.size()):
			var a = fighters[i]
			a.effects.clear()
			a.activity = "fight" if (step + i) % 3 != 0 else "roam"
			a.target_id = wolf.id if a.activity == "fight" else -1
			wolf.activity = "flee" if (step + i) % 4 == 0 else "fight"
			wolf.hp = wolf.max_hp if (step + i) % 5 != 0 else wolf.max_hp / 3
			a.hp = a.max_hp * (1 + (step + i) % 9) / 9
			a.sta = a.max_sta if (step + i) % 4 != 1 else a.max_sta / 4
			a.spell_ready.clear()
			a.next_blow = {} if (step + i) % 6 != 2 else {"kind": "pierce"}
			match (step + i) % 7:
				1: a.effects["poisoned"] = w.tick + 200
				2: a.effects["paralysed"] = w.tick + 200
				4: a.effects["bleeding"] = w.tick + 200
			a.inventory["red_potion"] = 1 + i % 2
			wolf.target_id = a.id if (step + i) % 2 == 0 else -1
			Reflexes.drink(w, a)
			Reflexes.spells(w, a)
	Recorder.all_reflex = false


## Town trips (E6d: queue at the merchant, trade, wait, the banker with gold to spare, home) and
## logging out (in town, near it, in the field for ten seconds, with foes on it, fighting, in a team).
func _tasks_and_logouts() -> void:
	var Tasks = load("res://sim/ai/tasks.gd")
	var Logout = load("res://sim/ai/actions/logout.gd")
	var Towns = load("res://sim/towns.gd")
	var Group = load("res://sim/ai/group.gd")
	var w = World.new(17, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	w.map.town = "Hollow"
	w.map.side = "concord"
	w.map.safe_rect = Rect2i(28, 28, 10, 10)
	w.map.spawn = Vector2i(33, 33)
	w.spawn_npc("merchant", Vector2i(31, 31))
	w.spawn_npc("banker", Vector2i(35, 31))
	Recorder.all_reflex = true
	var folk: Array = []
	for i in range(8):
		var a = _adv_at(w, ["warrior", "cleric", "mage", "hunter"][i % 4], "concord", 20 + i, Vector2i(29 + i % 4, 29 + i / 4), 9000 + i)
		a.home = a.pos
		a.gold = 5000 if i % 2 == 0 else 100
		a.rich = false
		a.inventory["junk"] = 2
		folk.append(a)
	Group.form(w, folk[6], folk[7])
	for a in folk:
		a.errand = "merchant"
		Towns.book(w, a, "merchant")
		Tasks.start(a, "town_trip")
		a.activity = "town"
	for step in range(260):
		w.tick += 5
		w.ztick += 1
		for a in folk:
			a.move_at = 0
			if a.mind.has("task"):
				# the walk is slow and the room small: the first in line is put at the counter
				var spot: Dictionary = Towns.town_spots(w).get(a.errand, {})
				var q: Array = Towns.spot_queue(w, a.errand) if not spot.is_empty() else []
				if not q.is_empty() and q[0] == a.id and a.pos != spot["tile"] and not w.occupancy.has(spot["tile"]):
					w.occupancy.erase(a.pos)
					a.pos = spot["tile"]
					w.occupancy[a.pos] = a.id
				Tasks.tick(w, a)
			else:
				w.try_move(a, Vector2i(-1, -1))  # done: out of the way of the next in line
	# logging out
	var field: Array = []
	for i in range(10):
		var a = _adv_at(w, ["warrior", "cleric"][i % 2], "concord", 15, Vector2i(5 + i * 2, 5), 9100 + i)
		a.session_end = 0
		field.append(a)
	var wolf = w.spawn_npc("wolf", Vector2i(5, 8))
	field[3].target_id = wolf.id
	field[3].activity = "fight"
	wolf.target_id = field[4].id
	field[5].activity = "town"
	field[5].errand = "merchant"
	Group.form(w, field[6], field[7])
	field[8].pos = Vector2i(30, 30)
	field[9].pos = Vector2i(33, 22)
	for step in range(70):
		w.tick += 5
		w.ztick += 1
		for a in field:
			if a.alive and a.session_end >= 0:
				a.move_at = 0
				Logout.run(w, a)
	Recorder.all_reflex = false


## The team rules (E6e): who would join, whom to ask, the intent, the blackboard, leaving
## (a leader, the player's team, far from where it logged in), the reasons to leave
## (the leader gone, on the wrong side, disliked, on the wrong ground), the mender's ward.
func _teams() -> void:
	var Group = load("res://sim/ai/group.gd")
	var Memory = load("res://sim/ai/memory.gd")
	var w = World.new(19, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	var pool: Array = []
	for i in range(14):
		var side: String = "host" if i % 5 == 4 else "concord"
		var a = _adv_at(w, ["cleric", "warrior", "mage", "hunter"][i % 4], side, 4 + (i * 5) % 17, Vector2i(6 + (i % 7) * 2, 8 + (i / 7) * 3), 9300 + i)
		a.sociable = [0.9, 0.5, 0.2, 0.7][i % 4]
		a.activity = ["roam", "fight", "town", "flee", "hunt"][i % 5]
		a.last_fight = -100000 if i % 3 != 0 else w.tick - 20
		if i % 6 == 0:
			a.session_end = w.tick + 100
		if i % 4 == 1:
			a.mind["people"] = {str(pool[0].id if not pool.is_empty() else 3): -80 + i * 10}
		pool.append(a)
	for a in pool:
		for b in pool:
			if a != b:
				Group.willing(w, a, b)
		var near: Array = []
		for b in pool:
			if w.distance(a.pos, b.pos) <= Group.ASK_RANGE:
				near.append(b)
		Group.invitee(w, a, near)
		a.mind["asked"] = {str(pool[(pool.find(a) + 1) % pool.size()].id): w.tick - 50}
		Group.invitee(w, a, near)
	# teams: two led by adventurers, one by the player
	var t1: int = Group.form(w, pool[0], pool[1])
	Group.join(w, t1, pool[2])
	Group.join(w, t1, pool[3])
	var t2: int = Group.form(w, pool[5], pool[6])
	Group.join(w, t2, pool[7])
	var t3: int = Group.form(w, w.player, pool[8])
	Group.join(w, t3, pool[9])
	var wolf = w.spawn_npc("wolf", Vector2i(12, 9))
	var wolf2 = w.spawn_npc("wolf", Vector2i(30, 30))
	for step in range(30):
		w.tick += 40
		wolf.target_id = pool[(step % 4)].id if step % 3 != 0 else -1
		wolf2.target_id = pool[5 + step % 3].id
		pool[0].target_id = wolf.id if step % 4 == 1 else -1
		pool[0].last_hit = wolf2.id if step % 4 == 2 else -1
		pool[0].last_hit_tick = w.tick - 30
		pool[5].hp = pool[5].max_hp / 5 if step % 5 == 0 else pool[5].max_hp
		pool[6].activity = "fight" if step % 3 == 0 else "roam"
		for gid in [t1, t2, t3]:
			if w.groups.has(gid):
				Group.update(w, w.groups[gid])
				Group.focus_now(w, w.groups[gid])
		for m in [pool[1], pool[2], pool[6]]:
			m.hp = m.max_hp * (1 + step % 6) / 6
			Group.ward_of(w, m, 6)
			Group.ward_of(w, pool[0], 6)
	# reasons to leave
	pool[2].mind["people"] = {str(pool[0].id): -70}
	Group.check_leave(w, pool[2])
	pool[7].side = "host"
	Group.check_leave(w, pool[7])
	pool[6].mind.erase("people")
	pool[5].alive = false
	for step in range(10):
		w.tick += 600
		Group.check_leave(w, pool[6])
	pool[5].alive = true
	w.map.levels = Vector2i(1, 5)
	pool[3].level = 40
	for step in range(5):
		w.tick += 400
		Group.check_leave(w, pool[3])
	pool[3].level = 4
	Group.check_leave(w, pool[3])
	Group.check_leave(w, pool[0])
	# leaving: a member, one far from where it logged in, the player's team's member, a leader, the last two
	pool[1].mind["from"] = {"zone": "elsewhere"}
	Group.leave(w, pool[1], "dismissed")
	Group.leave(w, pool[9], "left")
	Group.leave(w, pool[8], "betrayal")
	Group.leave(w, pool[5], "session")
	Group.leave(w, pool[0], "session")
	Group.leave(w, pool[4], "session")
	Group.leave(w, w.player, "dismissed")
	# a team's notes
	for i in range(6):
		var m = pool[10 + i % 4]
		m.mind["team_resting"] = i % 2 == 0
		m.hp = m.max_hp if i % 3 != 0 else 1
		m.inventory["red_potion"] = i % 3
		w.tick += 7000
		Group.member_notes(w, m, 0.85)


## The actions (E6f): a field with a wall and a gap (fights near, far, behind the wall, at range, by casters and in teams; fleeing; loot;
## roaming; following, staying, guarding and holding; returning home; invitations to adventurers and the player), a relic and a border
## event, crossing zones after a leader, a town (the trip's start, and the townsfolk's errands).
func _actions() -> void:
	Recorder.all_acts = not think_mode
	_actions_field()
	_actions_zones()
	_actions_town()
	Recorder.all_acts = false


func _actions_field() -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var Group = load("res://sim/ai/group.gd")
	var Senses = load("res://sim/ai/senses.gd")
	var w = World.new(31, GMap.new(50, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	for x in range(5, 45):
		if x != 20:
			w.map.set_tile(Vector2i(x, 20), 4)
	for p in [Vector2i(44, 30), Vector2i(46, 30), Vector2i(45, 29), Vector2i(45, 31)]:
		w.map.set_tile(p, 4)
	var classes: Array = Data.CLASSES.keys()
	var crowd: Array = []
	var assigned: Array = []
	for i in range(64):
		var a = _adv_at(w, classes[i % classes.size()], "concord", 10 + (i * 3) % 40, Vector2i(3 + (i % 16) * 2, 3 + (i / 16) * 3), 8000 + i)
		a.home = a.pos
		a.mana = a.max_mana
		crowd.append(a)
		assigned.append(["fight", "fight", "fight", "fight", "flee", "loot", "rest", "", "follow", "stay", "guard", "hold", "return", "invite", "", "fight"][i % 16])
	# teams: fighters with fronts and backs, a leader that walks with followers, stayers and a guard
	for base in [0, 16, 32, 48]:
		Group.form(w, crowd[base], crowd[base + 1])
		Group.join(w, crowd[base].group, crowd[base + 2])
		Group.join(w, crowd[base].group, crowd[base + 3])
	for base in [8, 24, 40, 56]:
		Group.form(w, crowd[base + 2], crowd[base])
		Group.join(w, crowd[base].group, crowd[base + 1])
		Group.join(w, crowd[base].group, crowd[base + 3])
	var loners: Array = []
	for i in range(6):
		loners.append(_adv_at(w, classes[i % classes.size()], "concord", 12 + i, Vector2i(30 + i, 14), 8200 + i))
	Group.form(w, loners[4], loners[5])
	var foes: Array = []
	for i in range(40):
		var spot := Vector2i(3 + (i % 20) * 2, 6 + (i / 20) * 2) if i % 4 != 3 else Vector2i(4 + (i % 20) * 2, 24 + (i / 20))
		var c = w.spawn_npc(["wolf", "bandit", "skeleton", "rat"][i % 4], w._free_near(spot))
		c.max_hp = 100000
		c.hp = 100000
		foes.append(c)
	Senses.rebuild(w)
	for step in range(70):
		w.tick += 3
		w.ztick += 1
		w.searches_left = 8 if step % 7 != 0 else 1
		for i in range(crowd.size()):
			var a = crowd[i]
			if not a.alive or (i == 62 and step % 9 == 0):
				continue
			a.move_at = 0 if (step + i) % 3 != 0 else a.move_at
			a.mana = a.max_mana if step % 11 != 0 else 0
			if a.activity == "" and assigned[i] != "":
				a.activity = assigned[i]
			match assigned[i]:
				"fight":
					var f = foes[(i * 3 + step / 20) % foes.size()]
					if a.target_id < 0 or step % 25 == 0:
						a.target_id = f.id
					if step % 17 == 0:
						f.pos = f.pos + Vector2i(1, 0) if w.is_walkable(f.pos + Vector2i(1, 0)) else f.pos
				"flee":
					var f = foes[(i + step / 15) % foes.size()]
					if step % 30 == 0:
						f.pos = w._free_near(a.pos + Vector2i(1, 0))
					f.target_id = a.id
					Senses.rebuild(w)
				"loot":
					if not w.ground.has(a.loot_at) and step % 6 == 0:
						var spot: Vector2i = a.pos + Vector2i(3 - step % 5, step % 4)
						if w.is_walkable(spot):
							w.drop_on_ground(spot, "", 0, 10 + step)
							if step % 12 == 0:
								w.ground[spot]["bag"] = true
							a.loot_at = spot
				"invite":
					a.group = -1
					if not a.mind.has("invitee"):
						var them = [loners[(step + i) % 6], w.player, loners[(step / 2 + i) % 6], crowd[(i + 17) % 64]][(step + i) % 4]
						if step % 10 == 3:
							them = loners[step % 4] if step % 20 != 3 else crowd[(i + 5) % 64]
						a.mind["invitee"] = them.id
						them.last_fight = w.tick - 20 if step % 3 == 0 else -100000
				"hold":
					if not a.mind.has("hold_at") or step % 40 == 0:
						a.mind["hold_at"] = [a.pos.x + 4 - step % 9, a.pos.y + 2 + step % 3]
				"return":
					if a.activity == "return" and w.distance(a.pos, a.home) < 12:
						a.home = a.pos + Vector2i(step % 25 - 5, 26 - (step % 4) * 8)
						if step % 5 == 0:
							a.path_fails = 3
				"guard":
					var g = w.groups.get(a.group)
					if g != null and step % 30 == 0:
						g["guard"] = {"at": [a.pos.x + 2, a.pos.y + 1], "safe": [a.pos.x + 5, a.pos.y], "until": w.tick + 60, "zone": w.map.name}
					elif g != null and step % 30 == 15:
						g.erase("guard")
				"follow":
					var g = w.groups.get(a.group)
					if g != null:
						var l = w.body_by_id(int(g["leader"]))
						if l != null and step % 4 == 0:
							w.try_move(l, [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)][(step / 8) % 4])
							l.moved_tick = w.tick
			_run(Reasoner, w, a, assigned[i] != "fight" or i % 3 == 0)


## Zones: a leader in another zone (one gate away, two gates away, a dock that is no way, none), and a relic and a border event.
func _actions_zones() -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var Group = load("res://sim/ai/group.gd")
	var home = GMap.new(40, 40)
	home.name = "act_home"
	home.spawn = Vector2i(2, 2)
	var w = World.new(33, home)
	w.spawn_player(Vector2i(2, 2), "warrior")
	var near = GMap.new(20, 20)
	near.name = "act_near"
	near.spawn = Vector2i(3, 3)
	var far = GMap.new(20, 20)
	far.name = "act_far"
	far.spawn = Vector2i(4, 4)
	var isle = GMap.new(20, 20)
	isle.name = "act_isle"
	isle.spawn = Vector2i(5, 5)
	home.exits[Vector2i(30, 8)] = {"to": "act_near", "at": near.spawn, "kind": "gate"}
	home.exits[Vector2i(30, 20)] = {"to": "act_near", "at": near.spawn, "kind": "gate"}
	home.exits[Vector2i(8, 30)] = {"to": "act_isle", "at": isle.spawn, "kind": "dock"}
	near.exits[Vector2i(10, 10)] = {"to": "act_far", "at": far.spawn, "kind": "gate"}
	near.exits[Vector2i(2, 3)] = {"to": "act_home", "at": Vector2i(29, 8), "kind": "gate"}
	w.add_zone(near)
	w.add_zone(far)
	w.add_zone(isle)
	var Senses = load("res://sim/ai/senses.gd")
	Recorder.all_acts = true
	var crowd: Array = []
	for i in range(12):
		var a = _adv_at(w, "warrior", "concord", 20, Vector2i(24 + i % 4, 6 + i / 4 * 12), 8500 + i)
		a.home = a.pos
		crowd.append(a)
	var leaders: Array = []
	for i in range(4):
		var l = _adv_at(w, "cleric", "concord", 20, Vector2i(5 + i, 5), 8600 + i)
		Group.form(w, l, crowd[i * 3])
		Group.join(w, l.group, crowd[i * 3 + 1])
		Group.join(w, l.group, crowd[i * 3 + 2])
		leaders.append(l)
	w.move_to_zone(leaders[0], "act_near", Vector2i(5, 5))
	w.move_to_zone(leaders[1], "act_far", Vector2i(6, 6))
	w.move_to_zone(leaders[2], "act_isle", Vector2i(6, 6))
	for step in range(60):
		w.tick += 4
		w.ztick += 1
		w.searches_left = 8
		for a in crowd:
			if a.alive:
				a.move_at = 0
				if a.activity == "" and w.entities.has(a.id):
					a.activity = "cross" if step % 5 != 4 else "follow"
				if w.entities.has(a.id):
					_run(Reasoner, w, a)
		if step == 30:
			w.move_to_zone(leaders[3], "act_near", Vector2i(7, 7))
	# an event: a relic carried by the other side, and a border
	var ev = GMap.new(40, 40)
	ev.name = "act_event"
	ev.spawn = Vector2i(2, 2)
	var w2 = World.new(35, ev)
	w2.spawn_player(Vector2i(2, 2), "warrior")
	var runners: Array = []
	for i in range(16):
		var a = _adv_at(w2, ["warrior", "mage", "hunter", "cleric"][i % 4], "concord", 24, Vector2i(4 + i * 2, 6 + (i % 3) * 3), 8700 + i)
		a.home = a.pos
		runners.append(a)
	var carrier = _adv_at(w2, "warrior", "host", 24, Vector2i(30, 30), 8750)
	w2.event = {"kind": "relic", "zone": w2.map.name, "carrier": carrier.id, "carrier_zone": w2.map.name, "at": [30, 30], "ends": w2.tick + 100000}
	for step in range(40):
		w2.tick += 4
		w2.ztick += 1
		w2.searches_left = 8
		if step == 14:
			w2.event = {"kind": "border", "zone": w2.map.name, "rect": [20, 20, 6, 6], "ends": w2.tick + 100000, "progress": {"concord": 0, "host": 0}, "contrib": {}, "squad": []}
		if step == 28:
			w2.event = {"kind": "relic", "zone": w2.map.name, "carrier": -1, "carrier_zone": w2.map.name, "at": [10, 30], "ends": w2.tick + 100000}
		if step % 10 == 0:
			carrier.pos = w2._free_near(Vector2i(8 + step / 3, 14 + step / 5))
		for a in runners:
			a.move_at = 0
			if a.activity == "":
				a.activity = "event"
			_run(Reasoner, w2, a)


## A town: the start of the town trip (and its end when the errand is gone), and the townsfolk's errands.
func _actions_town() -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var Towns = load("res://sim/towns.gd")
	var Errand = load("res://sim/ai/actions/errand.gd")
	var w = World.new(37, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	w.map.town = "Hollow"
	w.map.side = "concord"
	w.map.safe_rect = Rect2i(10, 10, 20, 20)
	w.map.spawn = Vector2i(20, 20)
	w.spawn_npc("merchant", Vector2i(14, 14))
	w.spawn_npc("banker", Vector2i(26, 14))
	w.spawn_npc("healer", Vector2i(20, 12))
	var folk: Array = []
	for i in range(8):
		folk.append(w.spawn_npc(["citizen", "porter", "fisher", "child"][i % 4], w._free_near(Vector2i(12 + i, 22 + i % 3))))
	var advs: Array = []
	for i in range(6):
		var a = _adv_at(w, ["warrior", "cleric", "mage"][i % 3], "concord", 20 + i, Vector2i(15 + i, 17), 8800 + i)
		a.home = a.pos
		advs.append(a)
	for step in range(150):
		w.tick += 4
		w.ztick += 1
		w.searches_left = 8
		for f in folk:
			f.move_at = 0
			Errand.tick(w, f, null)
		for i in range(advs.size()):
			var a = advs[i]
			a.move_at = 0
			if step % 40 == i * 5:
				a.errand = "" if i % 2 == 0 else "merchant"
				a.activity = "town"
			if a.activity == "town":
				_run(Reasoner, w, a)


## The upkeep of bodies as the zone's step runs it (E7a): hurt, tired and drained characters and creatures, with and without survival and
## meditation trained, resting and fighting, fed and regenerating; stepped over a few hundred ticks, the zone running every tick and
## every few (the far zones' steps cover several ticks).
func _upkeep() -> void:
	var w = World.new(41, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	Recorder.all_upkeep = true
	var classes: Array = Data.CLASSES.keys()
	var folk: Array = []
	for i in range(36):
		var a = _adv_at(w, classes[i % classes.size()], "concord", 1 + (i * 7) % 50, Vector2i(3 + (i % 12) * 3, 3 + (i / 12) * 5), 7000 + i)
		a.skills["survival"] = (i * 13) % 90
		a.skills["meditation"] = (i * 17) % 95
		a.practice["survival"] = maxi(0, int(round(200.0 * pow(1.05, a.skills["survival"]))) - 5 - (i * 37) % 60)
		a.practice["meditation"] = maxi(0, int(round(200.0 * pow(1.05, a.skills["meditation"]))) - 40 + (i * 53) % 90)
		folk.append(a)
	for i in range(8):
		folk.append(w.spawn_npc(["wolf", "rat", "bandit", "skeleton"][i % 4], w._free_near(Vector2i(5 + i * 4, 30))))
	for step in range(160):
		if step % 15 == 0:
			for i in range(folk.size()):
				var a = folk[i]
				a.hp = a.max_hp * (1 + i % 5) / 6
				a.mana = a.max_mana * (i % 4) / 5 if i % 6 != 0 else maxi(0, a.max_mana - 1 - i % 3)
				a.sta = a.max_sta * (1 + i % 3) / 4
				a.meditating = i % 3 == 0 and a.max_mana > 0
				a.last_fight = w.tick - (i * 11) % 160
				a.regen = 1 if i % 7 == 0 else 0
				if i % 5 == 0:
					a.effects["well_fed"] = w.tick + 100000
		for i in range(folk.size()):
			folk[i].activity = "stay"
			folk[i].move_at = w.tick + 1000
		w.events.clear()
		w.step()
	var kept := PackedStringArray()
	for line in Recorder.lines:
		if line.begins_with("upkeep|"):
			kept.append(line)
	Recorder.lines = kept
	Recorder.all_upkeep = false


## The zone clock and who runs (E7a): a chain of zones, the player moving along it, zones added, the far and outline switches turned.
func _zones(ladder: bool = false) -> void:
	var home = GMap.new(12, 12)
	home.name = "z0"
	home.spawn = Vector2i(2, 2)
	var w = World.new(43, home)
	w.spawn_player(Vector2i(2, 2), "warrior")
	Recorder.all_zclock = true
	var prev = home
	for i in range(1, 9):
		var m = GMap.new(10, 10)
		m.name = "z%d" % i
		m.spawn = Vector2i(2, 2)
		prev.exits[Vector2i(8, 8)] = {"to": m.name, "at": m.spawn, "kind": "gate"}
		m.exits[Vector2i(1, 1)] = {"to": prev.name, "at": prev.spawn, "kind": "gate"}
		w.add_zone(m)
		prev = m
	for z in w.zones:
		for k in range(3):
			w._use_zone(z)
			w.spawn_npc("rat", w._free_near(Vector2i(4 + k, 4)))
	w._use_zone("z0")
	for step in range(1400):
		if ladder:
			# The player travels (150, 300, 1000, 1200), so zones with and without one use the levels; at 600 to 700 the far zones are off.
			var levels := {100: 1, 250: 2, 400: 3, 550: 2, 650: 1, 750: 0, 850: 2, 950: 3, 1100: 1, 1300: 0}
			if levels.has(step):
				w.set_ladder(int(levels[step]))
		match step:
			150: w.travel("z1", w.zones["z1"]["map"].spawn)
			300: w.travel("z4", w.zones["z4"]["map"].spawn)
			450:
				var extra = GMap.new(10, 10)
				extra.name = "z_extra"
				extra.spawn = Vector2i(2, 2)
				w.add_zone(extra)
			600: w.far_zones = false
			700: w.far_zones = true
			800: w.outline_on = false
			900: w.outline_on = true
			1000: w.travel("z8", w.zones["z8"]["map"].spawn)
			1200: w.travel("z0", w.zones["z0"]["map"].spawn)
		w.events.clear()
		w.step()
	var kept := PackedStringArray()
	for line in Recorder.lines:
		if line.begins_with("zclock|") or line.begins_with("zorder|") or line.begins_with("ladder|"):
			kept.append(line)
	Recorder.lines = kept
	Recorder.all_zclock = false


## Logging out as part of the tick (E6g): in the field, in a fight, in a team, on a town trip, near a town and in it.
func _thinks_logouts() -> void:
	var Reasoner = load("res://sim/ai/reasoner.gd")
	var Group = load("res://sim/ai/group.gd")
	var w = World.new(17, GMap.new(40, 40))
	w.spawn_player(Vector2i(2, 2), "warrior")
	w.map.town = "Hollow"
	w.map.side = "concord"
	w.map.safe_rect = Rect2i(28, 28, 10, 10)
	w.map.spawn = Vector2i(33, 33)
	w.spawn_npc("merchant", Vector2i(31, 31))
	w.spawn_npc("banker", Vector2i(35, 31))
	var field: Array = []
	for i in range(10):
		var a = _adv_at(w, ["warrior", "cleric"][i % 2], "concord", 15, Vector2i(5 + i * 2, 5), 9100 + i)
		a.session_end = 0
		field.append(a)
	var wolf = w.spawn_npc("wolf", Vector2i(5, 8))
	field[3].target_id = wolf.id
	field[3].activity = "fight"
	wolf.target_id = field[4].id
	field[5].activity = "town"
	field[5].errand = "merchant"
	Group.form(w, field[6], field[7])
	field[8].pos = Vector2i(30, 30)
	field[9].pos = Vector2i(33, 22)
	for step in range(70):
		w.tick += 5
		w.ztick += 1
		for a in field:
			if a.alive and a.session_end >= 0:
				a.move_at = 0
				Reasoner.think(w, a)


## The player's side of the teams (E6e2): asking (no, yes forming, yes joining, full), invitations taken up (lapsed, gone, taken, other side,
## joining the player's team, forming one), Wait here and Follow me, leaving, the team window's rows, the leader dying, a spoken line.
func _teams_player() -> void:
	var Group = load("res://sim/ai/group.gd")
	var w = World.new(21, GMap.new(40, 40))
	w.spawn_player(Vector2i(10, 10), "warrior")
	w.map.safe_rect = Rect2i(30, 30, 8, 8)
	var pool: Array = []
	for i in range(16):
		var a = _adv_at(w, ["cleric", "warrior", "mage", "hunter"][i % 4], "host" if i == 13 else "concord", 12 + i % 3, Vector2i(8 + i % 8, 12 + i / 8 * 2), 9600 + i)
		a.sociable = 1.0 if i % 5 != 4 else 0.0
		a.activity = "roam"
		a.last_fight = -100000
		pool.append(a)
	# asking: a team grows from yes to yes until it is full, then "full", a wrong side, a no
	for i in range(1, 16):
		Group.ask(w, pool[0], pool[i])
	Group.ask(w, pool[5], pool[6])
	Group.ask(w, pool[12], pool[11])
	Group.ask(w, pool[12], pool[8])
	Group.ask(w, pool[12], pool[9])
	# the player's invitations
	var p = w.player
	var gone = pool[10]
	for case in range(9):
		w.tick += 30
		var from = pool[[12, 9, 13, 14, 15, 8, 12, 14, 9][case]]
		p.invite = {"from": from.id, "until": w.tick + (50 if case != 3 else -5)}
		if case == 4:
			from.alive = false
		if case == 5:
			from.group = pool[0].group
		if case == 6:
			Group.leave(w, p, "dismissed")
		Group.accept_invite(w, p)
		from.alive = true
	Group.accept_invite(w, p)
	# the player's team
	for step in range(6):
		w.tick += 50
		if p.group < 0:
			var t: int = Group.form(w, p, pool[14])
			Group.join(w, t, pool[15])
			Group.join(w, t, pool[11])
		Group.set_team_hold(w, step % 2 == 0, p)
		Group.team_rows(w, p)
		Group.say(w, pool[14], ["team_yes", "team_hold", "nothing_here"][step % 3])
		Group.say(w, pool[3], "team_follow")
		if step == 2:
			Group.leader_died(w, p)
			w.map.safe_rect = Rect2i(0, 0, 0, 0)
			Group.leader_died(w, p)
			w.map.safe_rect = Rect2i(30, 30, 8, 8)
		if step == 4:
			Group.leave_team(w, p)
			Group.leave_team(w, p)
	Group.set_team_hold(w, true, p)
	Group.team_rows(w, p)


## Players' intents (docs/SCALE.md 18.13): four players in one zone drive move, attack, shoot, cast, use_item and pickup through the
## world's inbox, tick by tick, with refusals (a wall, nothing to pick up, no target, an item they lack), one who has left (`gone`) and one
## that is not an intent (`unknown`). Everything the rules record for those calls stays in the recording, after the intent line.
func _intents() -> void:
	var w = World.new(5, GMap.new(40, 40))
	w.spawn_player(Vector2i(5, 5), "warrior")
	var warrior = w.player
	var mage = w.add_player(w.map.name, Vector2i(6, 12), "mage", "human", "Mia", "concord")
	var hunter = w.add_player(w.map.name, Vector2i(12, 12), "hunter", "human", "Hal", "concord")
	var cleric = w.add_player(w.map.name, Vector2i(0, 0), "cleric", "human", "Cy", "concord")
	for e in [warrior, mage, hunter, cleric]:
		e.level = 10
		e.inventory["red_potion"] = 3
		e.inventory["arrow"] = 30
	var rat = w.spawn_npc("rat", Vector2i(6, 5))
	var wolf = w.spawn_npc("wolf", Vector2i(16, 12))
	var wolf2 = w.spawn_npc("wolf", Vector2i(6, 16))
	w.drop_on_ground(Vector2i(5, 6), "red_potion", 2, 7)
	Recorder.on = true
	Recorder.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for t in range(160):
		w.events.clear()
		if t % 5 == 0:
			for e in [warrior, mage, hunter, cleric]:
				e.mana = e.max_mana
				e.sta = e.max_sta
		# The warrior: walks to the pile, picks up (and once with nothing there), fights the rat.
		match t % 16:
			0: w.queue_intent(warrior.id, "move", [Vector2i(0, 1)])
			1: w.queue_intent(warrior.id, "pickup", [])
			2: w.queue_intent(warrior.id, "pickup", [])
			3: w.queue_intent(warrior.id, "move", [Vector2i(0, -1)])
			4, 5, 6, 7, 8: w.queue_intent(warrior.id, "attack", [])
			9: w.queue_intent(warrior.id, "use_item", ["red_potion"])
			10: w.queue_intent(warrior.id, "use_item", ["iron_sword_of_nothing"])
			_: w.queue_intent(warrior.id, "move", [dirs[r.randi_range(0, 3)]])
		# The mage: casts at the wolf in range, and a spell it does not have.
		if t % 5 == 0:
			w.queue_intent(mage.id, "cast", ["spark", wolf2.pos])
		elif t % 5 == 2:
			w.queue_intent(mage.id, "cast", ["cataclysm", wolf2.pos])
		elif t % 5 == 3:
			w.queue_intent(mage.id, "move", [dirs[r.randi_range(0, 3)]])
		# The hunter: shoots the wolf, shoots at nothing.
		if t % 4 == 1:
			w.queue_intent(hunter.id, "shoot", [wolf.pos])
		elif t % 4 == 3:
			w.queue_intent(hunter.id, "shoot", [Vector2i(30, 30)])
		# The cleric stands in a corner: a wall, a heal on itself, a potion.
		if t % 8 == 0:
			w.queue_intent(cleric.id, "move", [Vector2i(-1, 0)])
		elif t % 8 == 4:
			w.queue_intent(cleric.id, "cast", ["mend", cleric.pos])
		elif t % 8 == 6:
			w.queue_intent(cleric.id, "use_item", ["red_potion"])
		if t == 100:
			w.queue_intent(cleric.id, "pickup", [])
			w.remove_player(cleric.id)
			w.queue_intent(cleric.id, "move", [Vector2i(1, 0)])
		if t == 120:
			w.queue_intent(warrior.id, "frobnicate", [])
		w.drain_intents()
		w.step()
