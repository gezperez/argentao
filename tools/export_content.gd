extends SceneTree
## One-time migration of docs/ENGINE.md E1: writes the tables of sim/data.gd
## (as it was before the move: every Dictionary and Array constant), the
## outline's duel table and world_spec.gd's AREAS to content/*.json. Kept as
## the record of how the files were made; afterwards the files are the
## source and data.gd only loads them. Run on the old scripts:
##   DATA=/path/to/old/data.gd OUTLINE=/path/to/old/outline_table.gd SPEC=/path/to/old/world_spec.gd \
##     godot --headless --path . --script res://tools/export_content.gd

const Content = preload("res://sim/content.gd")


func _write(name: String, v, depth := 2, all_float := false) -> void:
	var text: String = Content.encode(v, depth, all_float)
	var back = Content._decode(JSON.parse_string(text), all_float)
	if not Content.same(v, back):
		push_error("export: %s does not survive the round trip" % name)
	var f := FileAccess.open("res://content/%s.json" % name, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("content/%s.json  %d bytes" % [name, text.length()])


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://content"))
	var data = (load(OS.get_environment("DATA")) as GDScript).get_script_constant_map()
	var n := 0
	for k in data:
		if typeof(data[k]) in [TYPE_DICTIONARY, TYPE_ARRAY]:
			_write(str(k).to_lower(), data[k], 3 if k in ["NPCS", "ITEMS", "CLASSES", "SPELLS", "RECIPES", "QUESTS"] else 2)
			n += 1
	var outline = (load(OS.get_environment("OUTLINE")) as GDScript).get_script_constant_map()
	_write("outline", outline["T"], 1, true)
	_write("outline_meta", {"hash": outline["HASH"], "band": outline["BAND"], "duels": outline["DUELS"]}, 1)
	var spec = (load(OS.get_environment("SPEC")) as GDScript).get_script_constant_map()
	_write("areas", spec["AREAS"], 2)
	print("%d data tables" % n)
	quit()
