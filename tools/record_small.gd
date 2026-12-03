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
