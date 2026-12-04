extends SceneTree
## "<folder>/<name> <hash>" for every file of content/ and maps/, in name
## order, as the C++ engine's content_hash prints them (docs/ENGINE.md E1):
## the MD5 of the canonical text of the normalised value (Content.encode at
## depth 0). tools/native_test.sh compares the two.
##
##   godot --headless --path . --script res://tools/content_hash.gd

const Content = preload("res://sim/content.gd")


func _init() -> void:
	for folder in ["content", "maps"]:
		var names: Array = []
		for f in DirAccess.get_files_at("res://" + folder):
			if f.ends_with(".json"):
				names.append(f.get_basename())
		names.sort()
		for name in names:
			var all_float: bool = folder == "content" and name == "outline"
			var v = JSON.parse_string(FileAccess.get_file_as_string("res://%s/%s.json" % [folder, name]))
			v = Content._decode(v, all_float)
			print("%s/%s %s" % [folder, name, Content.encode(v, 0, all_float).md5_text()])
	quit()
