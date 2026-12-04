extends RefCounted
## Files of JSON, written so a crash never leaves half of one (SV4): the
## text goes to a temporary name, is flushed and closed, and is then moved
## over the old file in one step.


static func ensure_dir(path: String) -> bool:
	return DirAccess.make_dir_recursive_absolute(path) == OK


static func write_json(path: String, data: Dictionary) -> bool:
	var tmp: String = path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "", true))
	f.flush()
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		# Where a move cannot replace a file: remove the old, then move.
		DirAccess.remove_absolute(path)
		if DirAccess.rename_absolute(tmp, path) != OK:
			return false
	return true


## The file's data, or an empty dictionary when it is missing or not JSON.
static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	return json.data if typeof(json.data) == TYPE_DICTIONARY else {}


static func remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
