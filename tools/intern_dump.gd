extends SceneTree
## "<table> <number> <name>" for the skills, effects and slots, numbered by
## their order in GDScript's tables, as the C++ intern_dump numbers them by the
## order of the content files (docs/ENGINE.md E4). tools/native_test.sh compares.
##
##   godot --headless --path . --script res://tools/intern_dump.gd

const Data = preload("res://sim/data.gd")


func _init() -> void:
	var tables := {"skill_labels": Data.SKILL_LABELS.keys(), "effects": Data.EFFECTS.keys(), "slots": Data.SLOTS}
	for table in ["skill_labels", "effects", "slots"]:
		var i := 0
		for name in tables[table]:
			print("%s %d %s" % [table, i, name])
			i += 1
	quit()
