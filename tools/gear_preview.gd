extends SceneTree
## Shows gear in the real game and saves a picture of it (docs/GEAR_ART.md).
##
##   GEAR_ITEMS=plate_armor,iron_helm,kite_shield,steel_sword godot --path . --script res://tools/gear_preview.gd
##
## It needs a window (no --headless). It starts the real game on a throwaway
## save in a world without other players, puts the items on the character,
## turns it to each of the four sides, walks it a few steps, and writes
## docs/gear/client_<GEAR_NAME>.png: the character in the game, enlarged, in
## each direction standing and walking. Optional: GEAR_RACE (human, elf,
## dwarf, halfling, orc), GEAR_CLASS, GEAR_NAME (default: the first item).
## GEAR_AURAS tries glows on items that have none in the data, without
## touching it: GEAR_AURAS=steel_sword:burst:ffa040,kite_shield:bubble:3c6eff
## (shapes light, burst, bubble, sparks, embers, ring; docs/GEAR_ART.md 6). With a glow worn the
## pictures are cut wider and taller, so the whole glow shows.
## GEAR_OUT=<file.png> writes the picture there instead of docs/gear/.
## Exit code 1 when an item does not exist, cannot be worn, or the game drew
## the old sprite because a worn piece has no gear frames.

const MainScene = preload("res://scenes/main.tscn")
const Data = preload("res://sim/data.gd")

const SAVE := "user://gear_preview_save.json"
const DIRS := {"down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0), "up": Vector2i(0, -1)}

var main
var failed := false
## The part of the view each picture shows, in the world's pixels.
var cut_size := Vector2(128, 176)


func _initialize() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	main = MainScene.instantiate()
	main.save_path = SAVE
	main.show_start = false
	main.quiet_world = true
	root.add_child(main)
	_run()


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func fail(text: String) -> void:
	print("FAIL  " + text)
	failed = true


func _env(name: String, fallback: String) -> String:
	return OS.get_environment(name) if OS.get_environment(name) != "" else fallback


## The part of the screen round the character, enlarged four times.
func snap() -> Image:
	main._banner = {}          # the arrival banner would cover the head
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_viewport().get_texture().get_image()
	var scale: Vector2 = Vector2(image.get_size()) / root.get_visible_rect().size
	var centre: Vector2 = main.VIEW.get_center() * scale
	var size := cut_size * scale
	var cut: Image = image.get_region(Rect2i(Vector2i(centre - size * Vector2(0.5, 0.62)), Vector2i(size)))
	cut.resize(int(cut_size.x) * 3, int(cut_size.y) * 3, Image.INTERPOLATE_NEAREST)
	return cut


func _run() -> void:
	await frames(10)
	var items: PackedStringArray = _env("GEAR_ITEMS", "").split(",", false)
	main._draft["name"] = "Preview"
	main._draft["city"] = "thornhold"
	main._draft["faction"] = "concord"
	main._draft["class"] = _env("GEAR_CLASS", "warrior")
	main._draft["race"] = _env("GEAR_RACE", "human")
	main._begin()
	await frames(5)
	var w = main.world
	var p = w.player
	p.max_hp = 1000000
	p.hp = p.max_hp
	p.level = 60
	# Out of the town's crowd of buildings, onto open ground near the arrival tile.
	for slot in ["weapon", "shield", "helmet", "armor"]:
		p.equipment.erase(slot)
	for raw in items:
		var id: String = raw.strip_edges()
		if not Data.ITEMS.has(id):
			fail("no item called '%s' in sim/data.gd" % id)
			continue
		var item: Dictionary = Data.ITEMS[id]
		if not item.has("slot"):
			fail("'%s' is not something worn" % id)
			continue
		if str(item.get("gear", "")) == "":
			fail("'%s' has no \"gear\" look in sim/data.gd yet" % id)
		p.equipment[item["slot"]] = id
	for raw in _env("GEAR_AURAS", "").split(",", false):
		var bits: PackedStringArray = raw.strip_edges().split(":")
		if bits.size() != 3 or not main.AURA_CENTRE.has(bits[1]):
			fail("GEAR_AURAS wants item:shape:rrggbb, not '%s'" % raw)
			continue
		main.test_auras[bits[0]] = {"shape": bits[1], "colour": bits[2]}
	for id in p.equipment.values():
		if not main._item_aura(str(id)).is_empty():
			cut_size = Vector2(176, 224)
	await frames(10)
	if not main._draw_gear_check(p):
		fail("the game drew the old sprite: a worn piece has no frames under assets/gear/ (render it, and check its \"gear\" name)")
	var shots: Array = []
	for name in DIRS:
		p.heading = DIRS[name]
		p.moved_tick = -1000
		await frames(6)
		shots.append(await snap())
		# Two moments of the walk: the steps are held still by setting the clock of the last move.
		for k in range(2):
			p.move_delay = maxi(p.move_delay, 6)
			p.moved_tick = w.tick
			await frames(3 + k * 6)
			shots.append(await snap())
	var cw: int = shots[0].get_width()
	var ch: int = shots[0].get_height()
	var sheet := Image.create(cw * 3, ch * 4, false, shots[0].get_format())
	for i in range(shots.size()):
		sheet.blit_rect(shots[i], Rect2i(0, 0, cw, ch), Vector2i((i % 3) * cw, (i / 3) * ch))
	var name: String = _env("GEAR_NAME", items[0].strip_edges() if items.size() > 0 else "bare")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/gear"))
	var out: String = _env("GEAR_OUT", "res://docs/gear/client_%s.png" % name)
	sheet.save_png(out)
	print("wrote %s  (rows: facing down, left, right, up; columns: standing, walking, walking)" % out)
	print("gear preview: %s" % ("FAILED" if failed else "PASS"))
	quit(1 if failed else 0)
