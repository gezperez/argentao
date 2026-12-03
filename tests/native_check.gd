extends SceneTree
## The extension loads in Godot and answers (docs/ENGINE.md E0). Run by
## tools/native_test.sh; exit 1 when the class is missing.

func _init() -> void:
	if not ClassDB.class_exists("ArgentaoEngine"):
		print("native: ArgentaoEngine is not loaded")
		quit(1)
		return
	var e = ClassDB.instantiate("ArgentaoEngine")
	var v: String = e.version()
	print("native: loaded, %s" % v)
	quit(0 if v.begins_with("argentao-engine rules ") else 1)
