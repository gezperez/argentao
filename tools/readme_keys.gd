extends SceneTree
## Writes the README's Controls table from view/bindings.gd (POLISH PO6):
##   godot --headless --path . --script res://tools/readme_keys.gd
## The table sits between the two <!-- keys --> markers; tests/test_client.gd
## fails when the README and the bindings disagree.
const Bindings = preload("res://view/bindings.gd")
const START := "<!-- keys:start (made by tools/readme_keys.gd from view/bindings.gd; do not edit by hand) -->"
const END := "<!-- keys:end -->"


func _init() -> void:
	var path := ProjectSettings.globalize_path("res://README.md")
	var text := FileAccess.get_file_as_string(path)
	var a := text.find(START)
	var b := text.find(END)
	if a < 0 or b < a:
		print("README.md has no keys markers")
		quit(1)
		return
	text = text.substr(0, a) + START + "\n" + Bindings.readme_table() + text.substr(b)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("README.md Controls table written")
	quit(0)
