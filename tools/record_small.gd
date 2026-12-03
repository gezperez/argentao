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
	var races: Array = Data.RACES.keys()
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
	var f := FileAccess.open(OS.get_environment("RECORD_OUT"), FileAccess.WRITE)
	for line in Recorder.lines:
		f.store_line(line)
	f.close()
	print("recorded %d lines" % Recorder.lines.size())
	quit()
