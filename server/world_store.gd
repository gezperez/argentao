extends RefCounted
## The server's world on disk (docs/SERVER.md section 11): a folder with one
## file per zone (`zones/<name>.json`, only the zones that changed since the
## last save are written) and `meta.json` (the clock, the dice, the teams,
## the roster) written last, so a crash between the two leaves the old meta
## over zones that are at least as new. Each file is written to a temporary
## name and moved into place (`Store`). Players are not here: they are in
## their character files.

const Store = preload("res://server/store.gd")


static func _zone_path(dir: String, zone_name: String) -> String:
	return "%s/zones/%s.json" % [dir, zone_name.validate_filename()]


static func exists(dir: String) -> bool:
	return FileAccess.file_exists(dir + "/meta.json")


## Writes a `World.save_state` dictionary. Safe on another thread: it only
## reads `state` and writes files. Returns whether every file was written.
static func save(dir: String, state: Dictionary) -> bool:
	Store.ensure_dir(dir + "/zones")
	var ok := true
	var meta: Dictionary = state.duplicate()
	var zones: Dictionary = meta["zones"]
	meta.erase("zones")
	meta.erase("player")
	meta.erase("explored")
	meta.erase("visited")
	for zone_name in zones:
		if not Store.write_json(_zone_path(dir, str(zone_name)), zones[zone_name]):
			ok = false
	if ok:
		meta["zone_names"] = zones.keys()
		ok = Store.write_json(dir + "/meta.json", meta)
	return ok


## The saved world as a `World.load_world_state` dictionary, or empty.
static func load_all(dir: String) -> Dictionary:
	var meta: Dictionary = Store.read_json(dir + "/meta.json")
	if meta.is_empty():
		return {}
	var zones := {}
	var d := DirAccess.open(dir + "/zones")
	if d != null:
		for f in d.get_files():
			if f.ends_with(".json"):
				var part: Dictionary = Store.read_json(dir + "/zones/" + f)
				if not part.is_empty():
					zones[f.trim_suffix(".json")] = part
	meta["zones"] = zones
	meta["player"] = {}
	return meta
