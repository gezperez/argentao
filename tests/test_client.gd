extends "res://tests/base.gd"
## The client's files (docs/CLIENT.md CL0, CL1): the icon sizes and the
## version numbers packed with the game.

const Wire = preload("res://sim/link/wire.gd")

const TESTS: Array[String] = [
	"test_icon_files",
	"test_version_json",
]


func test_icon_files() -> void:
	for size in [16, 32, 64, 128, 256, 512, 1024]:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/icon/icon_%d.png" % size))
		check(img != null and img.get_width() == size and img.get_height() == size, "icon_%d.png is %d px" % [size, size])
	check(FileAccess.file_exists("res://assets/icon/icon.svg"), "the master icon.svg exists")
	check(FileAccess.file_exists("res://assets/icon/IridiumAO.icns"), "IridiumAO.icns exists")
	check(ProjectSettings.get_setting("application/config/icon") == "res://assets/icon/icon.png", "project icon is set")


func test_version_json() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	check(d is Dictionary, "version.json is a dictionary")
	if not d is Dictionary:
		return
	for k in ["app", "pack", "wire"]:
		check(d.has(k) and int(d[k]) >= 1, "version.json has %s" % k)
	check(int(d.get("wire", 0)) == Wire.VERSION, "version.json wire matches sim/link/wire.gd", "%s vs %d" % [str(d.get("wire")), Wire.VERSION])
