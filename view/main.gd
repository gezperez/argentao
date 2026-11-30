extends Node2D
## Renderer, camera, input and HUD. Owns no game rules: it feeds intents into
## the simulation and draws whatever state the simulation holds.

const MapGen = preload("res://sim/map_gen.gd")
const World = preload("res://sim/world.gd")
const Tiles = preload("res://sim/tiles.gd")
const Art = preload("res://view/art.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")

const TILE := 32
const SAVE_PATH := "user://save.json"
const WORLD_SEED := 20261130
const MAX_LOG := 7

const TILE_NAMES := {
	Tiles.GRASS: "tile_grass", Tiles.DIRT: "tile_dirt", Tiles.WATER: "tile_water",
	Tiles.TREE: "tile_tree", Tiles.WALL: "tile_wall", Tiles.FLOOR: "tile_floor",
}
const TILE_COLORS := {
	Tiles.GRASS: Color("4f8a3c"), Tiles.DIRT: Color("8a6f47"), Tiles.WATER: Color("2f6fb0"),
	Tiles.TREE: Color("4f8a3c"), Tiles.WALL: Color("6d6f78"), Tiles.FLOOR: Color("b9a37a"),
}

var world
var _art = Art.new()
var _acc := 0.0
var _camera: Camera2D
var _hud: Label
var _log_label: Label
var _log: Array[String] = []
var _floaters: Array = []
var _font: Font
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _panel_sig := ""
var _inv_open := true
var _shop_open := false


func _ready() -> void:
	var game_map = MapGen.generate(WORLD_SEED)
	world = World.new(WORLD_SEED, game_map)
	world.spawn_player(game_map.spawn)
	world.populate()
	_load_game()

	_font = ThemeDB.fallback_font
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()

	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = _make_label(Vector2(12, 8))
	layer.add_child(_hud)
	_log_label = _make_label(Vector2(12, 540))
	layer.add_child(_log_label)
	_panel = PanelContainer.new()
	_panel.position = Vector2(1016, 64)
	_panel.custom_minimum_size = Vector2(252, 0)
	layer.add_child(_panel)
	_panel_box = VBoxContainer.new()
	_panel.add_child(_panel_box)
	_say("WASD/arrows move - Space attack - click a creature to cast Spark - H Mend")
	_say("1/2 drink potions - I bag - E trade with the merchant you face - F5 save")


func _make_label(at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	return label


func _process(delta: float) -> void:
	_acc += delta
	var dt: float = 1.0 / World.TICKS_PER_SECOND
	var steps := 0
	while _acc >= dt and steps < 5:
		_held_input()
		world.step()
		_acc -= dt
		steps += 1
	if steps == 5:
		_acc = 0.0
	_drain_events()
	for f in _floaters:
		f["ttl"] -= delta
		f["pos"] += Vector2(0, -28) * delta
	_floaters = _floaters.filter(func(f): return f["ttl"] > 0.0)
	_camera.position = _visual_pos(world.player) + Vector2(TILE, TILE) * 0.5
	_update_hud()
	_refresh_panel()
	queue_redraw()


# --- input -----------------------------------------------------------------

func _held_input() -> void:
	var p = world.player
	var dir := Vector2i.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir = Vector2i(0, -1)
	elif Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir = Vector2i(0, 1)
	elif Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir = Vector2i(-1, 0)
	elif Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir = Vector2i(1, 0)
	if dir != Vector2i.ZERO:
		world.try_move(p, dir)
	if Input.is_physical_key_pressed(KEY_SPACE):
		world.try_attack(p)


func _unhandled_input(event: InputEvent) -> void:
	var p = world.player
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var m: Vector2 = get_global_mouse_position()
		world.try_cast(p, "spark", Vector2i(floori(m.x / TILE), floori(m.y / TILE)))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: world.use_item(p, "red_potion")
			KEY_2: world.use_item(p, "blue_potion")
			KEY_H: world.try_cast(p, "mend", p.pos)
			KEY_I: _inv_open = not _inv_open
			KEY_E:
				if world.facing_vendor(p):
					_shop_open = not _shop_open
				else:
					_say("Face the merchant to trade.")
			KEY_F5: _save_game()


# --- events, HUD, persistence ----------------------------------------------

func _drain_events() -> void:
	for ev in world.events:
		var at: Vector2 = Vector2(ev.get("pos", Vector2i.ZERO)) * TILE + Vector2(TILE * 0.5, 0)
		match ev["type"]:
			"hit":
				var col: Color = Color("ff5a4d") if ev["on_player"] else Color("ffe14d")
				_float(at, str(ev["amount"]), col)
			"miss":
				_float(at, "miss", Color("cfd3da"))
			"heal":
				_float(at, "+%d" % int(ev["amount"]), Color("6be07a"))
			"level":
				_float(at, "LEVEL UP", Color("ffd24d"))
				_say(ev["text"])
			"death", "info":
				_say(ev["text"])
	world.events.clear()


func _float(at: Vector2, text: String, col: Color) -> void:
	_floaters.append({"pos": at, "text": text, "color": col, "ttl": 0.9})


func _say(text: String) -> void:
	_log.append(text)
	while _log.size() > MAX_LOG:
		_log.pop_front()
	if _log_label != null:
		_log_label.text = "\n".join(_log)


func _update_hud() -> void:
	var p = world.player
	var zone: String = "Town (safe)" if world.map.is_safe(p.pos) else "Wilderness"
	_hud.text = "%s  Lv %d   HP %d/%d   Mana %d/%d   XP %d/%d   Gold %d\n" % [
		p.display_name, p.level, p.hp, p.max_hp, p.mana, p.max_mana,
		p.xp, Combat.xp_for_level(p.level), p.gold,
	] + "Melee %d  Evasion %d  Magic %d   Hit %d-%d  Armor %d   %s" % [
		p.skills["melee"], p.skills["evasion"], p.skills["magic"],
		Combat.attack_min(p), Combat.attack_max(p), Combat.defense(p), zone,
	]
	if not p.alive:
		_hud.text += "\nYou are dead..."


## Rebuilds the bag / shop panel, but only when what it shows has changed.
func _refresh_panel() -> void:
	var p = world.player
	if _shop_open and not world.facing_vendor(p):
		_shop_open = false
	_panel.visible = _inv_open or _shop_open
	var sig: String = "%s|%s|%s|%s|%d" % [p.inventory, p.equipment, _inv_open, _shop_open, p.gold]
	if sig == _panel_sig:
		return
	_panel_sig = sig
	for child in _panel_box.get_children():
		_panel_box.remove_child(child)
		child.queue_free()
	if _shop_open:
		_panel_title("Merchant - click to buy")
		for id in Data.SHOP:
			var item: Dictionary = Data.ITEMS[id]
			_panel_button("%s   %dg" % [item["name"], int(item["price"])], world.try_buy.bind(p, id))
		_panel_title("Your bag - click to sell")
	else:
		_panel_title("Equipment - click to remove")
		for slot in Data.SLOTS:
			var worn: String = p.equipment.get(slot, "")
			var label: String = Data.ITEMS[worn]["name"] if worn != "" else "-"
			_panel_button("%s: %s" % [slot.capitalize(), label], world.unequip.bind(p, slot))
		_panel_title("Bag %d/%d - click to use" % [p.inventory.size(), Data.MAX_STACKS])
	for id in p.inventory:
		var item: Dictionary = Data.ITEMS[id]
		var text: String = "%s x%d" % [item["name"], int(p.inventory[id])]
		if _shop_open:
			_panel_button("%s   +%dg" % [text, int(item["price"]) / 2], world.try_sell.bind(p, id))
		else:
			_panel_button(text, world.activate_item.bind(p, id))
	_panel.reset_size()


func _panel_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("ffd98a"))
	_panel_box.add_child(label)


func _panel_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	_panel_box.add_child(button)


func _save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		_say("Could not save.")
		return
	f.store_string(JSON.stringify(world.save_state()))
	f.close()
	_say("Game saved.")


func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) == TYPE_DICTIONARY and world.load_state(data):
		_say("Save loaded.")


# --- drawing ---------------------------------------------------------------

## Pixel position of an entity, interpolated between tiles while it walks.
func _visual_pos(e) -> Vector2:
	var t := 1.0
	if e.move_delay > 0:
		var elapsed: float = float(world.tick - e.moved_tick) + _acc * World.TICKS_PER_SECOND
		t = clampf(elapsed / float(e.move_delay), 0.0, 1.0)
	return Vector2(e.prev_pos).lerp(Vector2(e.pos), t) * TILE


func _draw() -> void:
	var half: Vector2 = get_viewport_rect().size * 0.5
	var c: Vector2 = _camera.position
	var x0: int = floori((c.x - half.x) / TILE) - 1
	var x1: int = floori((c.x + half.x) / TILE) + 1
	var y0: int = floori((c.y - half.y) / TILE) - 1
	var y1: int = floori((c.y + half.y) / TILE) + 1

	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_draw_tile(Vector2i(x, y))

	var actors: Array = []
	for id in world.entities:
		var e = world.entities[id]
		if e.alive and e.pos.x >= x0 and e.pos.x <= x1 and e.pos.y >= y0 and e.pos.y <= y1:
			actors.append(e)
	actors.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for e in actors:
		_draw_actor(e)

	# Tree canopies are drawn last so actors walk behind them.
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if world.map.get_tile(Vector2i(x, y)) == Tiles.TREE and world.map.in_bounds(Vector2i(x, y)):
				_draw_canopy(Vector2i(x, y))

	for f in _floaters:
		draw_string_outline(_font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
		draw_string(_font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, f["color"])


func _draw_tile(p: Vector2i) -> void:
	var origin := Vector2(p) * TILE
	var rect := Rect2(origin, Vector2(TILE, TILE))
	if not world.map.in_bounds(p):
		draw_rect(rect, Color("16241a"))
		return
	var tile: int = world.map.get_tile(p)
	var tex = _art.texture(TILE_NAMES[tile])
	if tex != null:
		draw_texture_rect(tex, rect, false)
		return
	var shade: float = 1.0 - float(((p.x * 73856093) ^ (p.y * 19349663)) & 7) * 0.012
	var base: Color = TILE_COLORS[tile]
	draw_rect(rect, Color(base.r * shade, base.g * shade, base.b * shade))
	match tile:
		Tiles.WATER:
			draw_line(origin + Vector2(6, 11), origin + Vector2(16, 11), Color("6fa8dc"), 2.0)
			draw_line(origin + Vector2(15, 22), origin + Vector2(26, 22), Color("6fa8dc"), 2.0)
		Tiles.WALL:
			draw_rect(Rect2(origin, Vector2(TILE, 6)), Color("8d8f99"))
			draw_rect(Rect2(origin + Vector2(0, TILE - 4), Vector2(TILE, 4)), Color("4a4c54"))
			draw_line(origin + Vector2(16, 6), origin + Vector2(16, TILE - 4), Color("55575f"), 1.0)
		Tiles.FLOOR:
			draw_rect(rect, Color("9c8862"), false, 1.0)
		Tiles.TREE:
			draw_rect(Rect2(origin + Vector2(13, 14), Vector2(6, 16)), Color("5b3d24"))


func _draw_canopy(p: Vector2i) -> void:
	if _art.texture("tile_tree") != null:
		return
	var centre := Vector2(p) * TILE + Vector2(16, 8)
	draw_circle(centre, 15.0, Color("2c5e2a"))
	draw_circle(centre + Vector2(-4, -4), 9.0, Color("3d7a38"))


func _draw_actor(e) -> void:
	var origin: Vector2 = _visual_pos(e)
	var tex = _art.texture("actor_" + (e.template if e.kind == "npc" else "player"))
	if tex != null:
		draw_texture_rect(tex, Rect2(origin + Vector2(0, -TILE * 0.5), Vector2(TILE, TILE * 1.5)), false)
	else:
		var body := Color(e.color)
		draw_rect(Rect2(origin + Vector2(8, 28), Vector2(16, 3)), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body)
		draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body.darkened(0.45), false, 1.0)
		draw_circle(origin + Vector2(16, 5), 6.0, Color("e9c9a0") if e.template != "wolf" else body.lightened(0.2))
		var hand: Vector2 = origin + Vector2(16, 18)
		draw_line(hand, hand + Vector2(e.heading) * 13.0, Color("e8e8ee"), 2.0)
	draw_string_outline(_font, origin + Vector2(-34, -10), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 100, 12, 3, Color.BLACK)
	var name_col: Color = Color("ff8a7a") if e.hostile else Color("d8f0ff")
	draw_string(_font, origin + Vector2(-34, -10), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 100, 12, name_col)
	if e.hp < e.max_hp:
		draw_rect(Rect2(origin + Vector2(2, -7), Vector2(28, 4)), Color("30161a"))
		draw_rect(Rect2(origin + Vector2(2, -7), Vector2(28.0 * e.hp / e.max_hp, 4)), Color("d8433a"))
