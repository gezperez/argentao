extends SceneTree
## Play-test robot. Opens the real game, then plays it through the same input
## a person uses: key presses, held keys and mouse clicks on real buttons.
##
##   godot --path . --script res://tools/playtest.gd
##
## It needs a window (no --headless) because it saves screenshots. It uses its
## own save file and never touches a player's save. Exit code 0 means every
## check passed. Set PLAYTEST_OUT to choose where screenshots go.
##
## One liberty: on long walks it tops the character's health up, so a stray
## wolf does not turn a test of doors and menus into a test of survival.

const MainScene = preload("res://scenes/main.tscn")
const Tiles = preload("res://sim/tiles.gd")
const Data = preload("res://sim/data.gd")

const SAVE := "user://playtest_save.json"
const KEYS := {Vector2i(0, -1): KEY_W, Vector2i(0, 1): KEY_S, Vector2i(-1, 0): KEY_A, Vector2i(1, 0): KEY_D}
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]

var main
var out_dir := ""
var passed := 0
var failed := 0
var shots := 0


func _initialize() -> void:
	out_dir = OS.get_environment("PLAYTEST_OUT")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://playtest")
	DirAccess.make_dir_recursive_absolute(out_dir)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	Engine.time_scale = 3.0
	_start_game()
	_run()


func _start_game() -> void:
	main = MainScene.instantiate()
	main.save_path = SAVE
	root.add_child(main)


# --- the session -------------------------------------------------------------

func _run() -> void:
	await frames(10)
	await part_creation()
	await part_panels()
	await part_town()
	await part_save_and_reload()
	await part_hunting()
	await part_mining()
	await part_travel()
	await part_quit()


func part_creation() -> void:
	section("Character creation")
	check("the creation screen is showing", main.world == null and main._creation != null)
	await shot("creation")
	check("clicked race Dwarf", await click_button(main._creation, "Dwarf"))
	check("clicked class Hunter", await click_button(main._creation, "Hunter"))
	var plus: Array = find_buttons(main._creation, "+")
	check("there is a + for each creation skill", plus.size() == Data.CREATION_SKILLS.size(), str(plus.size()))
	var archery_at: int = Data.CREATION_SKILLS.find("archery")
	for i in range(3):
		await click_control(plus[archery_at])
	check("skill points were spent", int(main._draft["points"].get("archery", 0)) == 3, str(main._draft["points"]))
	for i in range(12):
		await click_control(plus[0])
	var spent := 0
	for key in main._draft["points"]:
		spent += int(main._draft["points"][key])
	check("the screen refuses to overspend", spent == Data.CREATION_POINTS, str(spent))
	var edits: Array = find_nodes(main._creation, "LineEdit")
	await click_control(edits[0])
	await type_text("Tester")
	check("the name field took the typing", main._draft["name"] == "Tester", main._draft["name"])
	await shot("creation_filled")
	check("clicked Begin", await click_button(main._creation, "Begin"))
	for i in range(60):
		if main.world != null:
			break
		await process_frame
	check("the world started", main.world != null and main.world.player != null)
	if main.world == null:
		return
	var p = main.world.player
	check("the character is a dwarf hunter called Tester", p.race_id == "dwarf" and p.class_id == "hunter" and p.display_name == "Tester",
		"%s %s %s" % [p.race_id, p.class_id, p.display_name])
	check("creation points reached the character", int(p.skills["archery"]) == 43 and int(p.skills["melee"]) == 29,
		"archery %d melee %d" % [int(p.skills["archery"]), int(p.skills["melee"])])
	check("it stands in the safe town", main.world.map.is_safe(p.pos))
	await shot("in_town")


func part_panels() -> void:
	section("Bag panel")
	var p = main.world.player
	check("the bag is open at the start", main._panel.visible)
	await tap(KEY_I)
	check("I hides the bag", not main._panel.visible)
	await tap(KEY_I)
	check("I shows it again", main._panel.visible)
	var hp: int = p.hp
	p.hp = maxi(1, p.hp - 40)
	await tap(KEY_1)
	check("1 drinks a red potion", p.hp > hp - 40 and int(p.inventory.get("red_potion", 0)) == 2, "hp %d" % p.hp)
	p.hp = p.max_hp


func part_town() -> void:
	section("Town: merchant, banker, warden, smith")
	var w = main.world
	var p = w.player
	check("walked to the merchant", await walk_next_to(npc("merchant")))
	await tap(KEY_E)
	check("E opens the shop", main._trade == "shop", main._trade)
	await shot("shop")
	var gold: int = p.gold
	check("clicked Red potion in the shop", await click_button(main._panel, "Red potion"))
	check("buying took gold and gave a potion", p.gold == gold - 20 and int(p.inventory["red_potion"]) == 3, "gold %d" % p.gold)
	gold = p.gold
	check("clicked the dagger in the bag to sell it", await click_button(main._panel, "Dagger x1"))
	check("selling gave gold and took the dagger", p.gold > gold and not p.inventory.has("dagger"), "gold %d" % p.gold)
	check("clicked Leather cap in the shop", await click_button(main._panel, "Leather cap"))
	check("the cap is in the bag", int(p.inventory.get("leather_cap", 0)) == 1)
	gold = p.gold
	check("clicked a thing that costs too much", await click_button(main._panel, "Oak staff"))
	check("nothing is sold without the gold", p.gold == gold and not p.inventory.has("oak_staff"))
	await tap(KEY_E)
	check("E closes the shop", main._trade == "")
	check("clicked the cap in the bag to wear it", await click_button(main._panel, "Leather cap x1"))
	check("the cap is worn", p.equipment.get("helmet", "") == "leather_cap")
	check("clicked the helmet slot to take it off", await click_button(main._panel, "Helmet: Leather cap"))
	check("the cap is back in the bag", not p.equipment.has("helmet") and int(p.inventory.get("leather_cap", 0)) == 1)
	await click_button(main._panel, "Leather cap x1")

	check("walked to the banker", await walk_next_to(npc("banker")))
	await tap(KEY_E)
	check("E opens the vault", main._trade == "bank", main._trade)
	gold = p.gold
	check("clicked Deposit all gold", await click_button(main._panel, "Deposit all gold"))
	check("the gold is in the vault", p.gold == 0 and p.bank_gold == gold, "carried %d vault %d" % [p.gold, p.bank_gold])
	check("clicked a potion to deposit it", await click_button(main._panel, "Red potion x3"))
	check("one potion moved to the vault", int(p.bank.get("red_potion", 0)) == 1 and int(p.inventory["red_potion"]) == 2)
	await shot("bank")
	check("clicked Withdraw all gold", await click_button(main._panel, "Withdraw all gold"))
	check("the gold is carried again", p.gold == gold and p.bank_gold == 0)
	await hold(KEYS[Vector2i(0, 1)], 20)
	await frames(3)
	check("walking away closes the vault", main._trade == "", main._trade)

	check("walked to the warden", await walk_next_to(npc("warden")))
	await tap(KEY_E)
	check("E takes the warden's quest", p.quests.has("wolves") and p.quests["wolves"]["state"] == "active")
	check("the quest shows in the HUD", main._hud.text.contains("Thin the pack"), main._hud.text)

	check("walked to the smith", await walk_next_to(npc("smith")))
	await tap(KEY_E)
	check("E takes the smith's quest and pickaxe", p.quests.has("ore") and int(p.inventory.get("pickaxe", 0)) == 1)
	await tap(KEY_E)
	check("the forge stays shut until the quest is done", main._trade == "", main._trade)
	await shot("town_done")


func part_save_and_reload() -> void:
	section("Save and reload")
	var p = main.world.player
	var where: Vector2i = p.pos
	await tap(KEY_F5)
	check("F5 wrote the save file", FileAccess.file_exists(SAVE))
	main.queue_free()
	await frames(5)
	_start_game()
	await frames(10)
	check("the game opened straight into the world", main.world != null and main._creation == null)
	if main.world == null:
		return
	var q = main.world.player
	check("the same character came back", q.display_name == "Tester" and q.race_id == "dwarf" and q.class_id == "hunter")
	check("in the same place", q.pos == where, "%s vs %s" % [q.pos, where])
	check("with its quests, gear and vault", q.quests.has("wolves") and q.equipment.get("helmet", "") == "leather_cap" and int(q.bank.get("red_potion", 0)) == 1)
	check("the dwarf sprite and bow layer exist", main._art.texture("actor_hunter_dwarf_d_0") != null and main._art.texture("weapon_bow_s_d_0") != null)


func part_hunting() -> void:
	section("Hunting with the bow")
	var w = main.world
	var p = w.player
	var prey = nearest_hostile(["wolf", "boar"])
	check("there is a wolf or boar to hunt", prey != null)
	if prey == null:
		return
	var arrows: int = int(p.inventory["arrow"])
	var xp: int = p.xp + p.level * 100000
	var died_at := Vector2i(-1, -1)
	for attempt in range(60):
		if not prey.alive:
			break
		p.hp = p.max_hp
		if w.distance(p.pos, prey.pos) > 5 or not w.has_los(p.pos, prey.pos) or w.map.is_safe(p.pos):
			await walk_toward(prey.pos, 4)
		died_at = prey.pos
		await click_tile(prey.pos)
		await frames(8)
	check("clicking the creature shot arrows", int(p.inventory.get("arrow", 0)) < arrows, "%d -> %d" % [arrows, int(p.inventory.get("arrow", 0))])
	check("the creature died", not prey.alive)
	check("the kill gave experience", p.xp + p.level * 100000 > xp)
	await shot("after_hunt")
	if w.ground.has(died_at):
		var had: String = "%d|%s" % [p.gold, p.inventory]
		check("walked onto the loot", await walk_to(died_at))
		check("the HUD offers to pick it up", main._hud.text.contains("press G"), main._hud.text)
		await tap(KEY_G)
		check("G picked the loot up", "%d|%s" % [p.gold, p.inventory] != had and not w.ground.has(died_at))
	else:
		note("the creature left nothing behind, so pickup was not exercised this run")


func part_mining() -> void:
	section("Mining")
	var w = main.world
	var p = w.player
	var rock: Vector2i = nearest_tile(Tiles.ORE)
	check("there is an ore rock on the map", rock.x >= 0)
	if rock.x < 0:
		return
	check("walked up to the rock", await walk_next_to_tile(rock))
	await face(rock - p.pos)
	for i in range(40):
		p.hp = p.max_hp
		await hold(KEY_F, 20)
		if int(p.inventory.get("iron_ore", 0)) >= 2:
			break
	check("holding F mined ore", int(p.inventory.get("iron_ore", 0)) >= 1, str(p.inventory))
	check("mining trained the skill or used stamina", int(p.skills["mining"]) > 0 or p.sta < p.max_sta)
	await shot("mining")


func part_travel() -> void:
	section("Travelling to the crypt and back")
	var w = main.world
	var p = w.player
	var door := Vector2i(-1, -1)
	for at in w.map.exits:
		door = at
	check("the overworld has an exit", door.x >= 0)
	if door.x < 0:
		return
	check("walked to the crypt stairs", await walk_to(door, true))
	await frames(5)
	check("stepping on them entered the crypt", p.zone == "crypt" and w.map.name == "crypt", p.zone)
	check("the HUD names the new place", main._hud.text.contains("Sunken Crypt") or main._hud.text.contains("Crypt"), main._hud.text)
	await shot("crypt")
	var back: Vector2i = p.pos
	var moved := false
	for d in DIRS:
		if not w.map.is_blocked(p.pos + d) and not w.occupancy.has(p.pos + d):
			p.hp = p.max_hp
			await step(d)
			moved = p.pos != back
			break
	# A held key can carry the character more than one tile before the release
	# registers, so walk back to the stairs rather than assume one step undoes it.
	if moved:
		await walk_to(back, true)
	await frames(5)
	check("stepping off and back on returned to the overworld", moved and p.zone == "overworld",
		"moved %s, zone %s, at %s, stairs %s, alive %s, heading %s, on stairs: %s, walkable %s, keys W%s S%s A%s D%s" % [
			moved, p.zone, p.pos, back, p.alive, p.heading,
			(w.entities[w.occupancy[back]].template if w.occupancy.has(back) else "nobody"), w.is_walkable(back),
			Input.is_physical_key_pressed(KEY_W), Input.is_physical_key_pressed(KEY_S),
			Input.is_physical_key_pressed(KEY_A), Input.is_physical_key_pressed(KEY_D),
		] + ", log: %s" % str(main._log.slice(-4)))


func part_quit() -> void:
	section("Closing the window")
	await shot("final")
	print("\n%d checks passed, %d failed. Screenshots: %s" % [passed, failed, out_dir])
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	if failed > 0:
		quit(1)
		return
	# With everything passing, leave the way a player does: close the window.
	# The game then quits by itself with exit code 0.
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await frames(240)
	print("   FAIL  the game did not quit on a close request")
	quit(1)


# --- reporting ---------------------------------------------------------------

func section(title: String) -> void:
	print("\n-- %s" % title)


func note(text: String) -> void:
	print("   note  %s" % text)


func check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("   ok    %s" % what)
	else:
		failed += 1
		print("   FAIL  %s%s" % [what, ("  [" + detail + "]") if detail != "" else ""])


func shot(label: String) -> void:
	await frames(2)
	shots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out_dir, shots, label])


# --- input -------------------------------------------------------------------

func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _key(code: int, pressed: bool, unicode: int = 0) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.unicode = unicode
	ev.pressed = pressed
	Input.parse_input_event(ev)


func tap(code: int) -> void:
	_key(code, true)
	await frames(3)
	_key(code, false)
	await frames(3)


func hold(code: int, n: int) -> void:
	_key(code, true)
	await frames(n)
	_key(code, false)
	await frames(2)


func type_text(text: String) -> void:
	for ch in text:
		var code: int = OS.find_keycode_from_string(ch.to_upper())
		_key(code, true, ch.unicode_at(0))
		await frames(2)
		_key(code, false)
		await frames(1)


## One click: move, press and release, handed to the game in a single step so
## that the real mouse cursor, if it happens to be over the window, cannot
## slip a movement in between and cancel it.
func click_at(pos: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev, true)
	await frames(2)


func click_control(c: Control) -> void:
	await click_at(c.get_global_rect().get_center())


func click_tile(tile: Vector2i) -> void:
	await click_at(main._to_screen(Vector2(tile) * main.TILE + Vector2(main.TILE, main.TILE) * 0.5))


func find_nodes(from: Node, type_name: String) -> Array:
	var found: Array = []
	for child in from.get_children():
		if child.is_class(type_name):
			found.append(child)
		found.append_array(find_nodes(child, type_name))
	return found


func find_buttons(from: Node, exact: String) -> Array:
	return find_nodes(from, "Button").filter(func(b): return b.text == exact)


## Clicks the first visible button whose text starts with `prefix`. A button
## inside a scrolling column is wheeled into view first, as a player would;
## one that is outside the window altogether cannot be clicked and fails.
func click_button(from: Node, prefix: String) -> bool:
	await frames(2)
	for b in find_nodes(from, "Button"):
		if b.text.begins_with(prefix) and b.is_visible_in_tree():
			var up: Node = b.get_parent()
			while up != null and not (up is ScrollContainer):
				up = up.get_parent()
			if up != null:
				up.ensure_control_visible(b)
				await frames(2)
			if not Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(b.get_global_rect()):
				print("   note  the button \"%s\" is outside the window" % b.text)
				return false
			await click_control(b)
			await frames(2)
			return true
	return false


# --- moving around -----------------------------------------------------------

func npc(template: String):
	for id in main.world.entities:
		if main.world.entities[id].template == template:
			return main.world.entities[id]
	return null


func nearest_hostile(templates: Array):
	var best = null
	for id in main.world.entities:
		var e = main.world.entities[id]
		if e.alive and templates.has(e.template):
			if best == null or main.world.distance(e.pos, main.world.player.pos) < main.world.distance(best.pos, main.world.player.pos):
				best = e
	return best


## The nearest tile of a kind that the character can actually walk up to.
func nearest_tile(tile: int) -> Vector2i:
	var m = main.world.map
	var from: Vector2i = main.world.player.pos
	var reach := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var here: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			if not reach.has(here + d) and not m.is_blocked(here + d):
				reach[here + d] = true
				queue.append(here + d)
	var best := Vector2i(-1, -1)
	for y in range(m.height):
		for x in range(m.width):
			var at := Vector2i(x, y)
			var side: Vector2i = Vector2i(-1, -1)
			for d in DIRS:
				if reach.has(at + d):
					side = at + d
			if m.get_tile(at) == tile and side.x >= 0:
				if best.x < 0 or main.world.distance(at, from) < main.world.distance(best, from):
					best = at
	return best


func _open_side(at: Vector2i) -> Vector2i:
	for d in DIRS:
		if not main.world.map.is_blocked(at + d):
			return at + d
	return Vector2i(-1, -1)


## Shortest walkable route as a list of tiles; stops next to `goal` unless
## `onto` is set. Other maps' doors are avoided unless they are the goal.
func route(goal: Vector2i, onto: bool) -> Array:
	var w = main.world
	var start: Vector2i = w.player.pos
	var prev := {start: start}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var end := Vector2i(-1, -1)
	while head < queue.size():
		var at: Vector2i = queue[head]
		head += 1
		if (onto and at == goal) or (not onto and absi(at.x - goal.x) + absi(at.y - goal.y) == 1):
			end = at
			break
		for d in DIRS:
			var n: Vector2i = at + d
			if prev.has(n) or w.map.is_blocked(n) or w.occupancy.has(n):
				continue
			if w.map.exits.has(n) and n != goal:
				continue
			prev[n] = at
			queue.append(n)
	var path: Array = []
	while end.x >= 0 and end != start:
		path.push_front(end)
		end = prev[end]
	return path


func step(d: Vector2i) -> void:
	var p = main.world.player
	var before: Vector2i = p.pos
	var zone: String = p.zone
	_key(KEYS[d], true)
	for i in range(40):
		await process_frame
		if p.pos != before or p.zone != zone:
			break
	_key(KEYS[d], false)
	await frames(1)


func face(d: Vector2i) -> void:
	await hold(KEYS[d], 4)


func _walk(goal: Vector2i, onto: bool, stop_within: int) -> bool:
	var w = main.world
	var p = w.player
	var zone: String = p.zone
	for i in range(600):
		if p.zone != zone:
			return true
		if stop_within > 0 and w.distance(p.pos, goal) <= stop_within and w.has_los(p.pos, goal) and not w.map.is_safe(p.pos):
			return true
		var path: Array = route(goal, onto)
		if path.is_empty():
			var there: bool = p.pos == goal if onto else absi(p.pos.x - goal.x) + absi(p.pos.y - goal.y) == 1
			if there:
				return true
			await frames(10)
			continue
		p.hp = p.max_hp
		await step(path[0] - p.pos)
	return false


func walk_to(goal: Vector2i, _is_door: bool = false) -> bool:
	return await _walk(goal, true, 0)


func walk_toward(goal: Vector2i, within: int) -> bool:
	return await _walk(goal, false, within)


func walk_next_to_tile(goal: Vector2i) -> bool:
	return await _walk(goal, false, 0)


## Walks beside a character and turns to face them.
func walk_next_to(e) -> bool:
	if e == null:
		return false
	if not await _walk(e.pos, false, 0):
		return false
	await face(e.pos - main.world.player.pos)
	return main.world.entity_at(main.world.player.pos + main.world.player.heading) == e
