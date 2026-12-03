extends RefCounted
## The server's log file, rotated by size (docs/SERVER.md section 11):
## `<dir>/server.log`; when it passes `max_bytes` it becomes `server.log.1`,
## the older ones shift up, and the one past `keep` is deleted. Every line is
## also printed, so a container's own log sees it.

var dir := ""
var max_bytes := 1024 * 1024
var keep := 5
var echo := true
var _file: FileAccess = null
var _size := 0


func _init(log_dir: String, max_size: int = 1024 * 1024, files_kept: int = 5) -> void:
	dir = log_dir.trim_suffix("/")
	max_bytes = max_size
	keep = files_kept
	DirAccess.make_dir_recursive_absolute(dir)
	_open()


func path() -> String:
	return dir + "/server.log"


func _open() -> void:
	_file = FileAccess.open(path(), FileAccess.READ_WRITE) if FileAccess.file_exists(path()) else FileAccess.open(path(), FileAccess.WRITE)
	if _file != null:
		_file.seek_end()
		_size = _file.get_position()


func info(text: String) -> void:
	_line("INFO ", text)


func warn(text: String) -> void:
	_line("WARN ", text)


func error(text: String) -> void:
	_line("ERROR", text)


func _line(level: String, text: String) -> void:
	var line: String = "%s %s %s\n" % [Time.get_datetime_string_from_system(true), level, text]
	if echo:
		printraw(line)
	if _file == null:
		return
	if _size + line.length() > max_bytes and _size > 0:
		_rotate()
	_file.store_string(line)
	_file.flush()
	_size += line.length()


func _rotate() -> void:
	_file.close()
	_file = null
	DirAccess.remove_absolute("%s.%d" % [path(), keep])
	for i in range(keep - 1, 0, -1):
		if FileAccess.file_exists("%s.%d" % [path(), i]):
			DirAccess.rename_absolute("%s.%d" % [path(), i], "%s.%d" % [path(), i + 1])
	DirAccess.rename_absolute(path(), path() + ".1")
	_size = 0
	_open()


func close() -> void:
	if _file != null:
		_file.close()
		_file = null
