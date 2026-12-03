extends "res://tests/base.gd"
## tools/test_changed.sh (docs/TESTING.md TS1): every group is reachable from
## some changed path, and the table's rows choose what they say.

const RunTests = preload("res://tests/run_tests.gd")

const TESTS: Array[String] = [
	"test_every_group_is_reachable",
	"test_the_table",
]


func _choose(files: String) -> String:
	var out: Array = []
	OS.execute("bash", ["-c", "cd '%s' && TEST_DRY=1 TEST_FILES='%s' tools/test_changed.sh" % [ProjectSettings.globalize_path("res://"), files]], out, true)
	return str(out[0])


func test_every_group_is_reachable() -> void:
	for group in RunTests.GROUPS:
		var file: String = str(RunTests.GROUPS[group]).trim_prefix("res://")
		var said: String = _choose(file)
		check(said.contains("groups %s" % group) or said.contains("full suite"), "a change to %s reaches group %s: %s" % [file, group, said.get_slice("\n", 1)])


func test_the_table() -> void:
	check(_choose("sim/world.gd").contains("the full suite"), "sim/ means the full suite")
	check(_choose("content/classes.json").contains("the full suite"), "content/ means the full suite")
	check(_choose("something/unknown.bin").contains("the full suite"), "an unknown file means the full suite")
	var s: String = _choose("server/net_server.gd")
	check(s.contains("zones") and s.contains("online robot") and not s.contains("full suite"), "server/ means the link groups and the online robot: " + s)
	check(_choose("sim/link/wire.gd").contains("online robot"), "sim/link means the same")
	check(_choose("view/main.gd").contains("groups link client update"), "view/ means the view's groups")
	check(_choose("docs/TESTING.md").contains("nothing"), "docs mean nothing")
	check(_choose("tools/robot_all.sh").contains("nothing"), "tools mean nothing")
	check(_choose("native/foo.cpp").contains("native"), "native/ means the native group")
