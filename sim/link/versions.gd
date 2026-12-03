extends RefCounted
## The numbers that say which game this is (docs/SERVER.md 15, docs/CLIENT.md
## CL1/CL2): `app` (the program), `pack` (the data and art), `wire` (the
## network format). Read from `version.json` beside the game (the Client line
## makes the file); a missing or broken file gives 0 for `app` and `pack`, and
## `wire` is always the code's own (`Wire.VERSION`).

const Wire = preload("res://sim/link/wire.gd")

const PATH := "res://version.json"


static func read(path: String = PATH) -> Dictionary:
	var out := {"app": 0, "pack": 0, "wire": Wire.VERSION}
	if not FileAccess.file_exists(path):
		return out
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) == TYPE_DICTIONARY:
		for key in ["app", "pack"]:
			if d.has(key) and (typeof(d[key]) == TYPE_INT or typeof(d[key]) == TYPE_FLOAT):
				out[key] = int(d[key])
		# A server's file may also say the oldest it accepts.
		for key in ["min_app", "min_pack"]:
			if d.has(key) and (typeof(d[key]) == TYPE_INT or typeof(d[key]) == TYPE_FLOAT):
				out[key] = int(d[key])
	return out
