extends Node2D
## Renderer, camera, input and HUD. Owns no game rules: it feeds intents into
## the simulation and draws whatever state the simulation holds.

const MapLoader = preload("res://sim/map_loader.gd")
const World = preload("res://sim/world.gd")
const Tiles = preload("res://sim/tiles.gd")
const Art = preload("res://view/art.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const Props = preload("res://sim/props.gd")
const WorldSpec = preload("res://sim/world_spec.gd")


## A layer of the world drawn by a function of the main scene.
class Painter extends Node2D:
	var painter: Callable

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)


const TILE := 32
## The world is drawn in 32-unit tiles and shown at this zoom, so the 64 pixel
## art appears at its native size.
const ZOOM := 2.0
const Overlay = preload("res://view/overlay.gd")
const DIR_NAMES := {Vector2i(0, 1): "d", Vector2i(0, -1): "u", Vector2i(-1, 0): "l", Vector2i(1, 0): "r"}
const WALK_CYCLE: Array[int] = [1, 0, 2, 0]
## How many texture variants each tile has (water uses them as animation frames).
const TILE_VARIANTS := {Tiles.GRASS: 3, Tiles.FLOOR: 3, Tiles.DIRT: 2, Tiles.WATER: 2, Tiles.SNOW: 2, Tiles.SAND: 2, Tiles.ASH: 2, Tiles.LAVA: 2}
## The world art of docs/world-art/TILES.md (tools/world_art.py): each tile
## kind's picture in assets/world/ and its number of variations, picked by the
## position hash. Water and lava also have two frames, picked by the clock.
## A kind not listed here, or with a picture missing, keeps the older art.
const WORLD_TILES := {
	Tiles.GRASS: ["grass", 4], Tiles.DIRT: ["dirt", 4], Tiles.ROAD: ["road", 4],
	Tiles.SAND: ["sand", 4], Tiles.SNOW: ["snow", 4], Tiles.ASH: ["ash", 4],
	Tiles.FLOOR: ["floor", 4], Tiles.WALL: ["wall", 2], Tiles.HERB: ["herb", 2],
	Tiles.STAIRS: ["stairs", 1], Tiles.STAIRS_UP: ["stairs_up", 1],
	Tiles.ORE: ["ore", 1], Tiles.BRONZE_ORE: ["bronze_ore", 1],
	Tiles.SILVER_ORE: ["silver_ore", 1], Tiles.GOLD_ORE: ["gold_ore", 1],
	Tiles.WATER: ["water", 2], Tiles.LAVA: ["lava", 2],
	# Under a tree its ground; the tree itself is a prop (TREE_PROPS).
	Tiles.TREE: ["grass", 4], Tiles.PINE: ["snow", 4],
}
const WORLD_MOVING := [Tiles.WATER, Tiles.LAVA]
## Trees are whole pictures (clear round the tree, any size: Props.TREE_KINDS and
## Line B's trees.json) standing with their trunk's foot on their tile,
## picked by the position hash; drawn with everyone, row by row (_draw), so
## whoever is north of a tree is behind it. Every tree, the landmark too,
## stands on and blocks only its trunk's tile; crowns stay solid when
## someone is behind them (owner, docs/MAPS.md 2026-12-02).
const TREE_PROPS := {Tiles.TREE: "tree", Tiles.PINE: "pine"}
## Their shadows' half widths (a tree's crown is wider than a pine's).
const TREE_SHADOWS := {Tiles.TREE: 15.0, Tiles.PINE: 10.0}
const EVENT_SOUNDS := {
	"miss": "miss", "block": "gather", "effect": "spell", "shot": "miss", "heal": "heal", "level": "level", "death": "death",
	"gather": "gather", "spell": "spell", "travel": "travel", "cure": "heal", "technique": "level",
}
const SAVE_PATH := "user://save.json"
## Where this run saves. The play-test robot points it at its own file.
var save_path := SAVE_PATH
## Names a save kept as a folder (S7c): its head and its zone files carry
## it, so zone files of an earlier character are never read into this one.
var _save_id := ""
const WORLD_SEED := 20261130
const MAX_LOG := 40
## Screen layout: a console and minimap across the top, the game view under
## them, and a side panel down the right edge.
const SCREEN := Vector2(1280, 720)
const SIDE_W := 316.0
const TOP_H := 132.0
const VIEW := Rect2(0.0, 132.0, 964.0, 588.0)
const SLOT := 52.0
## The worn-gear row holds six slots (ITEMS I6: ring and amulet), a little
## smaller than the bag's to fit the side panel.
const GEAR_SLOT := 44.0
const PANEL_WIDTH := 264.0
## The look: near-black surfaces, parchment text and a single brass accent.
const INK := Color(0.075, 0.068, 0.062, 0.95)
const INK_SOFT := Color(0.14, 0.125, 0.11, 1.0)
const BRASS := Color("c9a24a")
const BRASS_DIM := Color("6e5421")
const PARCHMENT := Color("e9dfc7")
const BAR_HEALTH := Color("b3262b")
const BAR_MANA := Color("2f5fc4")
const BAR_STAMINA := Color("c9a24a")
const BAR_XP := Color("7d5fd0")
const PARALYSED_COLOUR := Color("8fe3ff")
const MAP_DIR := "res://maps/"
## The first map is where a new character starts and where the dead wake up.
## The world's index, written by tools/build_maps.gd: start, areas, dungeons.
const WORLD_INDEX := "res://maps/world.json"

const TILE_NAMES := {
	Tiles.GRASS: "tile_grass", Tiles.DIRT: "tile_dirt", Tiles.WATER: "tile_water",
	Tiles.TREE: "tile_tree", Tiles.WALL: "tile_wall", Tiles.FLOOR: "tile_floor",
	Tiles.STAIRS: "tile_stairs", Tiles.ORE: "tile_ore",
	Tiles.ROAD: "tile_road", Tiles.STAIRS_UP: "tile_stairs_up",
	Tiles.SNOW: "tile_snow", Tiles.PINE: "tile_pine",
	Tiles.SAND: "tile_sand", Tiles.ASH: "tile_ash", Tiles.LAVA: "tile_lava",
	Tiles.BRONZE_ORE: "tile_ore", Tiles.SILVER_ORE: "tile_ore", Tiles.GOLD_ORE: "tile_ore",
	Tiles.HERB: "tile_grass",
}
## The metal flecks drawn over a mine's rock faces (PLAN 7.3b).
const ORE_FLECKS := {Tiles.BRONZE_ORE: Color("c98a3e"), Tiles.SILVER_ORE: Color("d8dde6"), Tiles.GOLD_ORE: Color("f2c64a")}
const TILE_COLORS := {
	Tiles.GRASS: Color("4f8a3c"), Tiles.DIRT: Color("8a6f47"), Tiles.WATER: Color("2f6fb0"),
	Tiles.TREE: Color("4f8a3c"), Tiles.WALL: Color("6d6f78"), Tiles.FLOOR: Color("b9a37a"),
	Tiles.STAIRS: Color("2a2622"), Tiles.ORE: Color("4f8a3c"),
	Tiles.ROAD: Color("9a8058"), Tiles.STAIRS_UP: Color("4a443c"),
	Tiles.SNOW: Color("dfe6ee"), Tiles.PINE: Color("3a5a4a"),
	Tiles.SAND: Color("d8c08a"), Tiles.ASH: Color("4a4444"), Tiles.LAVA: Color("e0501a"),
	Tiles.BRONZE_ORE: Color("b9a37a"), Tiles.SILVER_ORE: Color("b9a37a"), Tiles.GOLD_ORE: Color("b9a37a"),
	Tiles.HERB: Color("4f8a3c"),
}
const BAND_BELOW := Color("7fc46a")
const BAND_NEAR := Color("e0c050")
const BAND_ABOVE := Color("e05a4a")

var world
var _art = Art.new()
var _acc := 0.0
var _camera: Camera2D
var _hud: Label
var _log: Array[String] = []
var _log_colours: Array[Color] = []
var _console: RichTextLabel
var _top: PanelContainer
var _side: PanelContainer
var _chrome: Control
var _trade_win: PanelContainer
var _gear_row: HBoxContainer
var _bag_grid: GridContainer
var _spell_box: VBoxContainer
var _tab_buttons := {}
var _lit_box: StyleBoxFlat
var _slot_box: StyleBoxFlat
var _mini := {}
var _mini_seen := {}
var _hot_row: HBoxContainer
## An adventurer's invitation, above the quick slots (docs/AI.md T3).
var _invite_line: Label
var _hot_buttons: Array = []
var _filter_buttons := {}
## Which kinds of message the console shows.
var _filters := {"combat": true, "talk": true, "system": true}
var _log_kinds: Array[String] = []
var _map_open := false
## Speech bubbles over adventurers: id -> {"text", "ttl"}; and the AI debug
## overlay (F3).
var _bubbles := {}
var _debug_ai := false
## No other players at all (the play-test robot's checks of your own mechanics).
var quiet_world := false
## Frame timers (docs/VIEW.md V0): microseconds spent in each part of the
## frame since the start, filled only when FRAME_PROF=1 (tools/frame_probe.gd).
var frame_prof := {}
var _prof_on: bool = OS.get_environment("FRAME_PROF") == "1"
## Glows to try on items that have none in sim/data.gd ({item id: {"shape",
## "colour"}}): tools/gear_preview.gd fills it from GEAR_AURAS so test glows
## never go into the data.
var test_auras := {}
## F7, while the new world art is judged (docs/world-art B3; removed in
## B3.5): draw the world in the older art again.
var old_world_art := false
## Each tile kind's new pictures (WORLD_TILES), [] when one is missing.
var _world_tiles := {}
## Each tree kind's pictures (TREE_PROPS), [] when one is missing.
var _tree_pics := {}
## The layers drawn before this node (show_behind_parent): the ground, then
## the glows added onto it, so everyone stands in front of both.
var _ground_layer: Node2D
var _glow_layer: Node2D
## The character sheet's skill groups.
const SKILL_GROUPS := [
	["Combat", ["melee", "brawling", "stabbing", "evasion", "defense", "archery", "throwing", "magic", "resistance"]],
	["Body and mind", ["meditation", "survival", "hiding", "luck"]],
	["Gathering", ["woodcutting", "mining", "fishing", "herbalism"]],
	["Trades", ["smithing", "carpentry", "tailoring", "alchemy", "cooking"]],
]
var _save_thread: Thread = null
## Time given each frame to the world's tick in progress (microseconds).
const FRAME_SLICE_US := 6000
const BUBBLE_SECONDS := 3.0
const MAX_BUBBLES := 3
const AUTOSAVE_SECONDS := 30.0
var _autosave_left := AUTOSAVE_SECONDS
## The map screen's tab ("world", "area", "dungeon"), the World tab's cursor
## (a grid cell), the area the Area tab shows, and the dungeon and floor the
## Dungeon tab shows.
var _map_tab := "area"
var _map_cursor := Vector2i.ZERO
## The landmass the World tab shows ("isle", "mainland").
var _map_land := ""
var _map_area := ""
var _map_dungeon := ""
var _map_floor := 0
const MAP_TABS: Array[String] = ["world", "area", "dungeon"]
var world_index := {}
## The "you enter" banner over the view: {"title", "sub", "colour", "ttl"}.
var _banner := {}
## The short district plate (owner's districts sheet, 1) and the dark fade
## of a city gate (2), in seconds left; the map the last travel left.
var _plate := {}
var _gate_fade := 0.0
var _last_zone := ""
const GATE_FADE := 0.3
const HOT_KEYS: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
## Which side-panel tab is showing: "inventory" or "spells".
var _tab := "inventory"
## The attack spell picked on the Spells tab; "" means the strongest known.
var _chosen_spell := ""
var _floaters: Array = []
## Arrows and bolts in flight: {"from": Vector2, "to": Vector2, "ttl": float, "color": Color}.
var _shots: Array = []
var _font: Font
var _panel: PanelContainer
var _layer: CanvasLayer
var _overlay: Control
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
## All sound, music and effects alike. Off unless the player turns it on; the
## choice is kept in SETTINGS_PATH between sessions.
var sound_on := false
var _sound_button: Button
const SETTINGS_PATH := "user://settings.cfg"
## Where the settings are kept: SETTINGS_PATH, or the robot's own file
## (a robot run sets it before the game starts, so parallel runs and your
## own settings never meet).
var settings_path := SETTINGS_PATH
var _portrait: TextureRect
var _next_player := 0
var _creation: PanelContainer
## The character being built on the creation screen.
var _draft := {"name": "", "race": "human", "class": "warrior"}
var _draft_summary: Label
var _attr_box: GridContainer
var _advice: Label
var _class_about: Label
var _city_line: Label
var _head_label: Label
var _create_button: Button
## The second column: what the merchant, vault or forge offers.
var _offer_box: VBoxContainer
var _offer_scroll: ScrollContainer
## Where _panel_title and _panel_button currently add their rows.
var _panel_target: VBoxContainer
var _serif: SystemFont
var _theme: Theme
var _book: PanelContainer
var _book_label: Label
var _book_rows: VBoxContainer
var _book_sig := ""
## The left-hand panel shows one thing at a time: "" (closed), "bestiary" or "sheet".
var _book_mode := ""
## The team window (docs/AI.md T5): open or not, its parts, and what it
## last showed (rebuilt only when that changes).
var _team_open := false
var _team_win: PanelContainer
var _team_info: Label
var _team_rows: VBoxContainer
var _team_hold_button: Button
var _team_leave_button: Button
var _team_sig := ""
var _book_title: Label
## Keyboard menu: when on, the direction keys move a highlight through the
## side panel instead of moving the character. Column 0 is what the merchant,
## vault or forge offers; column 1 is the character's gear and bag.
var _menu := false
var _menu_col := 1
var _menu_row := 0
var _col_buttons: Array = [[], []]
## The creature picked with T (or by clicking it); R shoots or casts at it.
var _target = null
## The friend picked with Shift+T (or a click in safe mode): Mend, the
## cures and the quick slots' friendly spells land on it (docs/AI.md H1).
var _friend = null
var _panel_sig := ""
## "" (just the bag), "shop" or "bank".
var _trade := ""


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	RenderingServer.set_default_clear_color(Color(0.035, 0.031, 0.028))
	_font = ThemeDB.fallback_font
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	_ground_layer = Painter.new()
	_ground_layer.painter = _paint_ground
	_ground_layer.show_behind_parent = true
	add_child(_ground_layer)
	_glow_layer = Painter.new()
	_glow_layer.painter = _paint_glows
	_glow_layer.show_behind_parent = true
	var add_light := CanvasItemMaterial.new()
	add_light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_layer.material = add_light
	# Soft light, also when the burst turns: filtered, not pixel-sharp.
	_glow_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_glow_layer)
	_camera.zoom = Vector2(ZOOM, ZOOM)
	# The game view is not the whole window, so the camera is shifted to keep
	# the character in the middle of the view, not of the screen.
	_camera.offset = (SCREEN * 0.5 - VIEW.get_center()) / ZOOM
	for i in range(6):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)
	var tune = _art.sound("music")
	if tune is AudioStreamWAV:
		tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tune.loop_end = int(tune.get_length() * tune.mix_rate)
		_music.stream = tune
		_music.play()
	var settings := ConfigFile.new()
	if settings.load(settings_path) == OK:
		sound_on = bool(settings.get_value("audio", "sound_on", false))
	_apply_sound()

	_layer = CanvasLayer.new()
	add_child(_layer)
	_overlay = Overlay.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.painter = func(ci: Control) -> void:
		var since: int = _prof_start()
		_paint_overlay(ci)
		_prof_add("_paint_overlay", since)
	_layer.add_child(_overlay)
	_build_theme()
	_build_interface()

	if FileAccess.file_exists(save_path):
		var data = _read_save(save_path)
		if typeof(data) == TYPE_DICTIONARY and typeof(data.get("player")) == TYPE_DICTIONARY:
			_start_world(str(data["player"].get("class_id", "wanderer")), str(data["player"].get("race_id", "human")))
			if world.load_state(data):
				_say("Welcome back.")
			return
	_show_creation()


## Loads every map from disk and starts a fresh world for the given character.
func _start_world(class_id: String, race_id: String = "human", char_name: String = "", faction: String = "concord") -> void:
	if not Data.CLASSES.has(class_id):
		class_id = "wanderer"
	if not Data.RACES.has(race_id):
		race_id = "human"
	if world_index.is_empty():
		world_index = JSON.parse_string(FileAccess.get_file_as_string(WORLD_INDEX))
	var start: String = world_index["start"]
	var first = MapLoader.load_file(MAP_DIR + start + ".json")
	world = World.new(WORLD_SEED, first)
	# A new world's save gets its own name (S7c); a loaded one keeps its.
	if _save_id == "":
		_save_id = "%d-%d" % [Time.get_unix_time_from_system(), randi()]
	# Other players come and go by the hour of this computer's clock (P4).
	world.sessions = not quiet_world
	world.events_on = not quiet_world
	# Only the player's zone is shown: the rest need not build events (S1).
	world.far_events = false
	world.no_adventurers = quiet_world
	_sync_clock()
	world.spawn_player(first.spawn, class_id, race_id, char_name, faction)
	world.populate()
	for zone_name in world_index["maps"]:
		if zone_name != start:
			world.add_zone(MapLoader.load_file(MAP_DIR + str(zone_name) + ".json"))
	_banner = {}
	_set_interface_visible(true)
	_log.clear()
	_log_colours.clear()
	_log_kinds.clear()
	_map_open = false
	_map_tab = "area"
	_chosen_spell = ""
	_tab = "inventory"
	_acc = 0.0
	_trade = ""
	_menu = false
	_target = null
	_friend = null
	_panel_sig = ""
	_floaters.clear()
	_say("WASD/arrows move - Space attack - T target, R shoot or cast (or click) - Shift+T friend - H Mend - F gather")
	_say("1-0 quick slots - Tab menu - G pick up - E talk or trade - I/U tabs - F6 meditate - O hide - J ride - B bestiary - K skills - N map - F5 save - F9 new")


func _show_creation() -> void:
	world = null
	_hud.text = ""
	_set_interface_visible(false)
	_draft = {"name": "", "race": "human", "class": "warrior", "faction": "", "city": "", "gender": "male", "head": 0}
	_creation = PanelContainer.new()
	_creation.theme = _theme
	_creation.position = Vector2(120, 30)
	_creation.custom_minimum_size = Vector2(1040, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_creation.add_child(box)
	# IAO's creation window, in our words (PLAN 7.3a): name on top, then
	# characteristics and attributes, the portrait and city, and advice.
	var title := _heading("Character", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var name_row := HBoxContainer.new()
	name_row.add_child(_heading("Name", 16))
	var name_edit := LineEdit.new()
	name_edit.max_length = 16
	name_edit.placeholder_text = "your character's name"
	name_edit.custom_minimum_size = Vector2(420, 0)
	name_edit.text_changed.connect(func(text): _draft["name"] = text.strip_edges(); _update_draft())
	name_row.add_child(name_edit)
	box.add_child(name_row)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	box.add_child(columns)

	# Left: characteristics and attributes.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(360, 0)
	columns.add_child(left)
	left.add_child(_heading("Characteristics", 18))
	left.add_child(_heading("Class", 15))
	# Every class in the table: CLASS_ROWS rows show, more scroll; moving the
	# focus with the keyboard scrolls to it (docs/CLASSES.md C0).
	var class_grid := _choice_row(Data.CLASSES, "class", 4)
	var class_scroll := ScrollContainer.new()
	class_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	class_scroll.follow_focus = true
	class_scroll.add_child(class_grid)
	left.add_child(class_scroll)
	_fit_rows.call_deferred(class_scroll, class_grid, CLASS_ROWS)
	left.add_child(_heading("Gender", 15))
	left.add_child(_choice_row(Data.GENDERS, "gender", 2))
	left.add_child(_heading("Race", 15))
	left.add_child(_choice_row(Data.RACES, "race", 3))
	var head_row := HBoxContainer.new()
	head_row.add_child(_heading("Head", 15))
	head_row.add_child(_small_button("<", func(): _draft["head"] = posmod(int(_draft["head"]) - 1, Data.HEADS); _update_draft()))
	_head_label = Label.new()
	head_row.add_child(_head_label)
	head_row.add_child(_small_button(">", func(): _draft["head"] = posmod(int(_draft["head"]) + 1, Data.HEADS); _update_draft()))
	left.add_child(head_row)
	left.add_child(_heading("Attributes", 18))
	_attr_box = GridContainer.new()
	_attr_box.columns = 3
	left.add_child(_attr_box)
	_advice = Label.new()
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advice.custom_minimum_size = Vector2(340, 0)
	left.add_child(_advice)

	# Middle: the portrait, and the city of origin (which is the faction).
	var middle := VBoxContainer.new()
	middle.custom_minimum_size = Vector2(300, 0)
	columns.add_child(middle)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(140, 190)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	middle.add_child(_portrait)
	_class_about = Label.new()
	_class_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_about.custom_minimum_size = Vector2(290, 0)
	middle.add_child(_class_about)
	middle.add_child(_heading("City of origin", 18))
	middle.add_child(_choice_row(Data.ORIGIN_CITIES, "city", 3))
	_city_line = Label.new()
	_city_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city_line.custom_minimum_size = Vector2(290, 0)
	middle.add_child(_city_line)

	# Right: a word on names, and what the character starts with.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(320, 0)
	columns.add_child(right)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(310, 0)
	note.text = "Choose your name with care: this is a world of magic and adventure. Every skill starts at 0 and grows as you use it: fighting, being hit, casting, working."
	right.add_child(note)
	_draft_summary = Label.new()
	_draft_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_draft_summary.custom_minimum_size = Vector2(310, 0)
	right.add_child(_draft_summary)

	var bottom := HBoxContainer.new()
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = Control.FOCUS_ALL
	back.pressed.connect(func(): _creation.queue_free(); _creation = null; _show_creation())
	bottom.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_create_button = Button.new()
	_create_button.text = "Create"
	_create_button.focus_mode = Control.FOCUS_ALL
	_create_button.pressed.connect(_begin)
	bottom.add_child(_create_button)
	box.add_child(bottom)
	box.add_child(_heading("Keyboard: Tab and the arrow keys move, Enter or Space chooses. Create needs a name and a city.", 13))
	_layer.add_child(_creation)
	name_edit.grab_focus.call_deferred()
	_centre_creation.call_deferred()
	_update_draft()
	queue_redraw()


## Rows of classes the creation screen shows before it scrolls.
const CLASS_ROWS := 3


## Makes a scroll as tall as `rows` rows of its grid, or the whole grid when
## it has fewer; the rest is reached by scrolling.
func _fit_rows(scroll: ScrollContainer, grid: GridContainer, rows: int) -> void:
	if not is_instance_valid(scroll):
		return
	var count: int = ceili(grid.get_child_count() / float(grid.columns))
	var row_height := 0.0
	for child in grid.get_children():
		row_height = maxf(row_height, child.get_combined_minimum_size().y)
	var shown: int = mini(count, rows)
	scroll.custom_minimum_size.y = shown * row_height + maxi(0, shown - 1) * grid.get_theme_constant("v_separation")


func _centre_creation() -> void:
	if _creation != null:
		_creation.reset_size()
		_creation.position = Vector2((get_viewport_rect().size.x - _creation.size.x) * 0.5, maxf(8.0, (get_viewport_rect().size.y - _creation.size.y) * 0.5))


func _heading(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", BRASS)
	label.add_theme_font_override("font", _serif)
	label.add_theme_font_size_override("font_size", size + 2)
	return label


func _small_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(28, 0)
	button.pressed.connect(action)
	return button


## Mutually exclusive buttons, one per entry of a data table, in a grid.
func _choice_row(table: Dictionary, field: String, columns: int = 8) -> GridContainer:
	var row := GridContainer.new()
	row.columns = columns
	var group := ButtonGroup.new()
	for id in table:
		var button := Button.new()
		button.text = table[id]["name"]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_ALL
		button.button_pressed = str(_draft.get(field, "")) == id
		button.pressed.connect(_pick.bind(field, id))
		row.add_child(button)
	return row


func _pick(field: String, id: String) -> void:
	_draft[field] = id
	_update_draft()


## Builds the drafted character in a scratch world so the screen shows the
## real numbers the rules produce, not a copy of the formulas.
func _update_draft() -> void:
	if _creation == null or _portrait == null:
		return
	if _draft.get("city", "") != "":
		_draft["faction"] = Data.ORIGIN_CITIES[_draft["city"]]["faction"]
	var scratch = World.new(0, MapLoader.GameMap.new(3, 3))
	var p = scratch.spawn_player(Vector2i(1, 1), _draft["class"], _draft["race"], "")
	# The figure as it will walk out: its race, gender and face, and the
	# class's starting kit, from the gear frames; the older sprite only
	# when a piece has none.
	p.gender = _draft["gender"]
	p.head = int(_draft["head"])
	var figure = _figure_texture(p)
	_portrait.texture = figure if figure != null else _art.texture("actor_%s_%s_d_0" % [str(Data.CLASSES[_draft["class"]].get("art", _draft["class"])), _draft["race"]])
	var race: Dictionary = Data.RACES[_draft["race"]]
	var cls: Dictionary = Data.CLASSES[_draft["class"]]
	_head_label.text = "  %s %d of %d  " % [Data.GENDERS[_draft["gender"]]["name"], int(_draft["head"]) + 1, Data.HEADS]
	# Attributes: shown, not assigned (owner): the race's change and the value.
	for child in _attr_box.get_children():
		child.queue_free()
	var leans: Array = Data.CLASSES[_draft["class"]]["attributes"]
	for key in Data.ATTRIBUTES:
		var name_label := Label.new()
		name_label.text = key.capitalize()
		if leans.has(key):
			name_label.add_theme_color_override("font_color", BRASS)
		_attr_box.add_child(name_label)
		var mod: int = int(race.get("mods", {}).get(key, 0))
		var mod_label := Label.new()
		mod_label.text = ("%+d" % mod) if mod != 0 else "0"
		mod_label.add_theme_color_override("font_color", Color("8fd18f") if mod > 0 else (Color("e08a7a") if mod < 0 else Color("b0b0b0")))
		_attr_box.add_child(mod_label)
		var value := Label.new()
		value.text = str(int(p.attrs[key]))
		_attr_box.add_child(value)
	# Which races suit the class best: the most on what it leans on.
	var ranked: Array = Data.RACES.keys()
	ranked.sort_custom(func(a, b): return _lean_score(a, leans) > _lean_score(b, leans))
	_advice.text = "The %s leans on %s. Best races for it: %s, %s." % [cls["name"], " and ".join(leans.map(func(k): return str(k).capitalize())),
		Data.RACES[ranked[0]]["name"], Data.RACES[ranked[1]]["name"]]
	_class_about.text = "%s: %s\n%s: %s" % [cls["name"], cls["about"], race["name"], race["about"]]
	if _draft["city"] == "":
		_city_line.text = "Choose a city: it is also your faction. The Concord starts in Thornhold or Saltmere, the Ember Host in Cinderfall."
	else:
		var city: Dictionary = Data.ORIGIN_CITIES[_draft["city"]]
		_city_line.text = "%s %s" % [city["about"], Data.FACTIONS[city["faction"]]["about"]]
	var gear: Array[String] = []
	for slot in p.equipment:
		gear.append(Data.ITEMS[p.equipment[slot]]["name"])
	var spells: Array[String] = []
	for id in cls["spells"]:
		spells.append(Data.SPELLS[id]["name"])
	_draft_summary.text = "\n".join([
		"",
		"Health %d (+%d per level)   Mana %d (+%d per level)   Stamina %d" % [p.max_hp, p.hp_gain, p.max_mana, p.mana_gain, p.max_sta],
		"Damage %d-%d   Attack power %d   Evasion power %d" % [
			Combat.attack_min(p), Combat.attack_max(p), int(Combat.attack_power(p)), int(Combat.evasion_power(p)),
		],
		"Starts with: %s" % ", ".join(gear),
		"Spells: %s" % (", ".join(spells) if not spells.is_empty() else "none"),
	])
	_create_button.disabled = _draft["name"] == "" or _draft["city"] == ""


func _lean_score(race_id: String, leans: Array) -> int:
	var total := 0
	for key in leans:
		total += int(Data.RACES[race_id].get("mods", {}).get(key, 0))
	return total


func _begin() -> void:
	if _draft["name"] == "" or _draft["city"] == "":
		return
	_creation.queue_free()
	_creation = null
	_start_world(_draft["class"], _draft["race"], _draft["name"], _draft.get("faction", "concord"))
	world.player.gender = _draft["gender"]
	world.player.head = int(_draft["head"])
	world.player.origin = _draft["city"]
	# You start in your city (PLAN 7.3a), its training grounds a road away.
	if world.zones.has(_draft["city"]):
		world.travel(_draft["city"], world.zones[_draft["city"]]["map"].spawn)
		world.player.home_zone = _draft["city"]
		_say("Welcome to %s. A road inside the walls leads to its training grounds, where a trainer waits." % Data.ORIGIN_CITIES[_draft["city"]]["name"])
	if not quiet_world:
		world.start_sessions()


## Which tile a click in the world means. A walking creature already stands
## on its next tile in the rules while its sprite is still sliding there, so
## a click is matched against where creatures are drawn, not only the grid:
## clicking a creature's sprite targets that creature wherever it "is".
func _target_tile(world_pos: Vector2) -> Vector2i:
	var best = null
	var best_d := INF
	for id in world.entities:
		var e = world.entities[id]
		if not e.alive or e == world.player:
			continue
		var origin: Vector2 = _visual_pos(e)
		var body := Rect2(origin + Vector2(-3, -TILE * 0.5), Vector2(TILE + 6, TILE * 1.5 + 3))
		# A creature drawn from its own frame is clickable over the whole of
		# its picture too (a boss's is up to four tiles wide).
		if _creature_drawn.has(e.id):
			var info: Dictionary = _creature_info(e.template)
			if not info.is_empty():
				var at: Vector2 = _creature_rect(origin, info).position
				# Over all its frames when the index says (a drake side-on is wider).
				var bb: Array = info.get("bbox_any", info["bbox"])
				body = body.merge(Rect2(at + Vector2(float(bb[0]), float(bb[1])), Vector2(float(bb[2]) - float(bb[0]), float(bb[3]) - float(bb[1]))).grow(3.0))
		if body.has_point(world_pos):
			var d: float = world_pos.distance_squared_to(origin + Vector2(TILE * 0.5, TILE * 0.25))
			if d < best_d:
				best_d = d
				best = e
	if best != null:
		return best.pos
	return Vector2i(floori(world_pos.x / TILE), floori(world_pos.y / TILE))


## The strongest attack spell this character can cast right now, or "".
func _attack_spell(p) -> String:
	var known: Array = world.spells_of(p)
	if known.has(_chosen_spell) and Data.SPELLS[_chosen_spell].has("range") and Combat.meets_gate(p, _chosen_spell):
		return _chosen_spell
	var best := ""
	for id in known:
		var spell: Dictionary = Data.SPELLS[id]
		# Holds (SPELLS S1) are cast on purpose, never picked for you.
		if spell.get("kind", "") == "bolt" and Combat.meets_gate(p, id):
			best = id
	return best


## Closing the window: silence everything first and give the audio thread a
## moment to let go of what it was playing, then quit.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		autosave(true)
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Time stops while the game is closed; the world is kept just as it is.
		autosave(true)
		_music.stop()
		for player in _players:
			player.stop()
		# Real time, whatever the game speed: the audio thread needs it.
		await get_tree().create_timer(0.3, true, false, true).timeout
		get_tree().quit()


## One theme for every framed surface: dark panels edged in brass, parchment
## text, serif headings.
func _build_theme() -> void:
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Baskerville", "Cochin", "Georgia", "Times New Roman", "serif"])
	_serif.font_weight = 600
	_theme = Theme.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = INK
	frame.border_color = BRASS_DIM
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(3)
	frame.set_content_margin_all(8)
	_theme.set_stylebox("panel", "PanelContainer", frame)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = INK_SOFT if state == "normal" else (Color(0.22, 0.19, 0.15) if state != "disabled" else INK_SOFT)
		box.set_corner_radius_all(2)
		box.content_margin_left = 6
		box.content_margin_right = 6
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		if state == "pressed" or state == "focus":
			box.border_color = BRASS
			box.set_border_width_all(1)
		_theme.set_stylebox(state, "Button", box)
	for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_theme.set_color(colour_name, "Button", PARCHMENT)
	_theme.set_color("font_color", "Label", PARCHMENT)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.04, 0.036, 0.032)
	field.border_color = BRASS_DIM
	field.set_border_width_all(1)
	field.set_content_margin_all(5)
	_theme.set_stylebox("normal", "LineEdit", field)
	_theme.set_stylebox("focus", "LineEdit", field)
	_theme.set_color("font_color", "LineEdit", PARCHMENT)


## Lays out the screen. Framed panels hold the controls; everything that is
## simply drawn (minimap, bars, names, numbers) is painted on a layer on top.
func _build_interface() -> void:
	_hud = _make_label(VIEW.position + Vector2(12, 8))
	_layer.add_child(_hud)

	_book = PanelContainer.new()
	_book.theme = _theme
	_book.position = VIEW.position + Vector2(12, 70)
	_book.visible = false
	var book_box := VBoxContainer.new()
	_book.add_child(book_box)
	_book_title = _heading("Bestiary", 18)
	book_box.add_child(_book_title)
	# Narrow enough that it never covers the character in the middle of the view.
	var book_scroll := ScrollContainer.new()
	book_scroll.custom_minimum_size = Vector2(390, 300)
	book_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var book_list := VBoxContainer.new()
	book_scroll.add_child(book_list)
	# The bestiary's entries with each creature's picture (built in
	# _refresh_book); the label holds the text (the sheet's, and the
	# bestiary's too, which the robot reads).
	_book_rows = VBoxContainer.new()
	book_list.add_child(_book_rows)
	_book_label = Label.new()
	_book_label.custom_minimum_size = Vector2(376, 0)
	_book_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	book_list.add_child(_book_label)
	book_box.add_child(book_scroll)
	_layer.add_child(_book)

	# The team window (L): who is in your team, their health, and the orders.
	_team_win = PanelContainer.new()
	_team_win.theme = _theme
	_team_win.position = VIEW.position + Vector2(12, 70)
	_team_win.visible = false
	var team_box := VBoxContainer.new()
	team_box.custom_minimum_size = Vector2(360, 0)
	team_box.add_theme_constant_override("separation", 6)
	_team_win.add_child(team_box)
	team_box.add_child(_heading("Team", 18))
	_team_info = Label.new()
	_team_info.custom_minimum_size = Vector2(360, 0)
	_team_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	team_box.add_child(_team_info)
	_team_rows = VBoxContainer.new()
	_team_rows.add_theme_constant_override("separation", 8)
	team_box.add_child(_team_rows)
	var team_buttons := HBoxContainer.new()
	team_buttons.add_theme_constant_override("separation", 6)
	_team_hold_button = _team_button("Wait here  1", _team_toggle_hold)
	_team_leave_button = _team_button("Leave the team  2", _team_leave)
	team_buttons.add_child(_team_hold_button)
	team_buttons.add_child(_team_leave_button)
	team_buttons.add_child(_team_button("Close  L", _team_close))
	team_box.add_child(team_buttons)
	_layer.add_child(_team_win)

	# What a merchant, vault or forge offers: a window inside the game view.
	_trade_win = PanelContainer.new()
	_trade_win.theme = _theme
	_trade_win.visible = false
	_offer_scroll = _make_column()
	_trade_win.add_child(_offer_scroll)
	_offer_box = _offer_scroll.get_child(0)
	_layer.add_child(_trade_win)

	_top = PanelContainer.new()
	_top.theme = _theme
	_top.position = Vector2.ZERO
	_top.custom_minimum_size = Vector2(VIEW.size.x, TOP_H)
	_console = RichTextLabel.new()
	_console.bbcode_enabled = true
	_console.scroll_following = true
	_console.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_console.add_theme_font_size_override("normal_font_size", 13)
	_console.add_theme_constant_override("line_separation", 1)
	var console_pad := MarginContainer.new()
	console_pad.add_theme_constant_override("margin_right", 8)
	var console_box := VBoxContainer.new()
	_console.size_flags_vertical = Control.SIZE_EXPAND_FILL
	console_box.add_child(_console)
	var filters := HBoxContainer.new()
	for kind in ["combat", "talk", "system"]:
		var toggle := Button.new()
		toggle.text = kind.capitalize()
		toggle.toggle_mode = true
		toggle.button_pressed = true
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.add_theme_font_size_override("font_size", 12)
		toggle.custom_minimum_size = Vector2(72, 20)
		toggle.pressed.connect(_toggle_filter.bind(kind))
		filters.add_child(toggle)
		_filter_buttons[kind] = toggle
	console_box.add_child(filters)
	console_pad.add_child(console_box)
	_top.add_child(console_pad)
	_layer.add_child(_top)

	# Quick slots along the bottom of the game view.
	_hot_row = HBoxContainer.new()
	_hot_row.add_theme_constant_override("separation", 4)
	_hot_row.position = Vector2(VIEW.get_center().x - (Data.HOTBAR_SLOTS * (SLOT + 4.0) - 4.0) * 0.5, SCREEN.y - SLOT - 8.0)
	_layer.add_child(_hot_row)
	_invite_line = _make_label(Vector2(VIEW.get_center().x - 260.0, SCREEN.y - SLOT - 36.0))
	_invite_line.custom_minimum_size = Vector2(520, 0)
	_invite_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invite_line.add_theme_color_override("font_color", Color("9fd8ff"))
	_invite_line.visible = false
	_layer.add_child(_invite_line)

	_side = PanelContainer.new()
	_side.theme = _theme
	_side.position = Vector2(VIEW.size.x, 0)
	_side.custom_minimum_size = Vector2(SIDE_W, SCREEN.y)
	var side_root := Control.new()
	_side.add_child(side_root)
	_layer.add_child(_side)

	var tabs := HBoxContainer.new()
	tabs.position = Vector2(4, 70)
	for id in ["inventory", "spells"]:
		var tab := Button.new()
		tab.text = id.capitalize()
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(144, 28)
		tab.pressed.connect(_show_tab.bind(id))
		tabs.add_child(tab)
		_tab_buttons[id] = tab
	side_root.add_child(tabs)

	_slot_box = StyleBoxFlat.new()
	_slot_box.bg_color = Color(0.045, 0.04, 0.036)
	_slot_box.border_color = Color(0.2, 0.17, 0.12)
	_slot_box.set_border_width_all(1)
	_lit_box = StyleBoxFlat.new()
	_lit_box.bg_color = Color(0.24, 0.19, 0.09)
	_lit_box.border_color = Color(1.0, 0.82, 0.3)
	_lit_box.set_border_width_all(2)

	_gear_row = HBoxContainer.new()
	_gear_row.position = Vector2(4, 124)
	_gear_row.add_theme_constant_override("separation", 4)
	side_root.add_child(_gear_row)
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 5
	_bag_grid.position = Vector2(4, 204)
	_bag_grid.add_theme_constant_override("h_separation", 4)
	_bag_grid.add_theme_constant_override("v_separation", 4)
	side_root.add_child(_bag_grid)
	_spell_box = VBoxContainer.new()
	_spell_box.position = Vector2(4, 106)
	_spell_box.custom_minimum_size = Vector2(292, 0)
	_spell_box.visible = false
	side_root.add_child(_spell_box)
	_panel_target = _offer_box
	_panel = _side

	var menu := GridContainer.new()
	menu.columns = 3
	menu.position = Vector2(4, 524)
	menu.add_theme_constant_override("h_separation", 4)
	menu.add_theme_constant_override("v_separation", 4)
	for entry in [["Bestiary  B", KEY_B], ["Character  K", KEY_K], ["Map  N", KEY_N], ["Sound  M", KEY_M], ["New  F9", KEY_F9], ["Team  L", KEY_L]]:
		var item := Button.new()
		item.text = entry[0]
		item.focus_mode = Control.FOCUS_NONE
		item.custom_minimum_size = Vector2(94, 24)
		item.add_theme_font_size_override("font_size", 12)
		item.pressed.connect(_press_key.bind(entry[1]))
		menu.add_child(item)
		if entry[1] == KEY_M:
			_sound_button = item
	_apply_sound()
	side_root.add_child(menu)

	_chrome = Overlay.new()
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome.painter = func(ci: Control) -> void:
		var since: int = _prof_start()
		_paint_chrome(ci)
		_prof_add("_paint_chrome", since)
	_layer.add_child(_chrome)
	_set_interface_visible(false)


func _set_interface_visible(on: bool) -> void:
	for part in [_top, _side, _chrome, _hud, _hot_row]:
		part.visible = on
	if not on:
		_trade_win.visible = false
		_book.visible = false
		_team_open = false
		_team_win.visible = false


func _toggle_filter(kind: String) -> void:
	_filters[kind] = _filter_buttons[kind].button_pressed
	_show_console()


## Seconds until each of the player's techniques is ready, for redrawing
## the Spells tab as they count down.
func _technique_waits(p) -> String:
	var out: Array = []
	for id in p.spell_ready:
		out.append(maxi(0, ceili((int(p.spell_ready[id]) - world.tick) / 20.0)))
	return str(out)


## Fires a quick slot: uses or equips an item, casts a healing spell on
## yourself, or casts an attack spell at the target (the nearest creature if
## none is picked).
func _use_hot(index: int) -> void:
	var p = world.player
	if index < 0 or index >= p.hotbar.size() or p.hotbar[index].is_empty():
		return
	var entry: Dictionary = p.hotbar[index]
	if entry["kind"] == "item":
		if int(p.inventory.get(entry["id"], 0)) <= 0:
			_say("You have no %s left." % Data.ITEMS[entry["id"]]["name"].to_lower())
		else:
			world.activate_item(p, entry["id"])
		return
	var spell: Dictionary = Data.SPELLS[entry["id"]]
	if not spell.has("range"):
		world.try_cast(p, entry["id"], _friendly_tile(entry["id"]))
		return
	if not _target_valid():
		var near: Array = _hostiles_in_reach()
		_target = near[0] if not near.is_empty() else null
	if _target == null:
		_say("Nothing to target nearby.")
	else:
		world.try_cast(p, entry["id"], _target.pos)


## Puts what a bag square or spell row stands for on a quick slot.
func _assign_hot(index: int, what: Dictionary) -> void:
	if what.is_empty():
		return
	if world.set_hot(world.player, index, what["kind"], what["id"]):
		var label: String = Data.ITEMS[what["id"]]["name"] if what["kind"] == "item" else Data.SPELLS[what["id"]]["name"]
		_say("%s is on quick slot %d." % [label, (index + 1) % 10])
	_panel_sig = ""


## Right-click on a bag square or spell row: put it on the first free slot.
func _on_source_input(event: InputEvent, what: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var free: int = world.first_free_hot(world.player)
		if free < 0:
			_say("Every quick slot is taken. Right-click one to empty it.")
		else:
			_assign_hot(free, what)


## Right-click on a quick slot empties it.
func _on_hot_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if world.clear_hot(world.player, index):
			_panel_sig = ""


func _show_tab(id: String) -> void:
	_tab = id
	_panel_sig = ""


## Runs a keyboard command from a button, so both do exactly the same thing.
func _press_key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	_unhandled_input(ev)


func row_label(control) -> String:
	return str(control.get_meta("label", control.text))


## The place line under the minimap: the town when inside one, otherwise the
## area or the dungeon floor with its level band.
func zone_title() -> String:
	if world == null:
		return ""
	var m = world.map
	if m.town != "" and m.is_safe(world.player.pos):
		return "%s (%s)" % [m.town, "enemy town" if world.enemy_town(world.player) else "safe"]
	return "%s, levels %d-%d" % [_place(m), m.levels.x, m.levels.y]


## "Greywood", "The Old Cellars, floor 1 of 2".
func _place(m) -> String:
	var title: String = str(m.title)
	title = title.substr(0, 1).to_upper() + title.substr(1)
	if m.kind == "floor":
		return "%s, floor %d of %d" % [title, m.floor, floor_count(m.dungeon)]
	return title


## Capitals in districts (docs/MAPS.md 8; owner's sheet "Thornhold's four
## districts on the screen"): whether `m` is one of a city's districts.
func _is_district(m) -> bool:
	return m != null and str(m.landmass).begins_with("city_")


## A district's short name, "the Low Town"; any other place's full name.
func _short_place(m) -> String:
	if not _is_district(m):
		return _place(m)
	var title: String = str(m.title)
	var cut: int = title.find(": ")
	return title.substr(cut + 2) if cut >= 0 else title


## The city a district belongs to, "Thornhold".
func _city_name(m) -> String:
	if m.town != "":
		return str(m.town)
	return str(world_index.get("landmasses", {}).get(str(m.landmass), {}).get("title", ""))


## "Low Town" from "the Low Town", for the tight place line.
func _bare(name: String) -> String:
	return name.substr(4) if name.begins_with("the ") else name


## Whether the player's side is safe in district `m`'s city.
func _city_safe_for_you(m) -> bool:
	return m.side in ["", "free"] or World.side_group(world.player.side) == m.side


## How a place reads on a label: a district by its short name and "safe" (or
## "enemy town"), anywhere else by its name and level band.
func _label_of(there) -> String:
	if _is_district(there):
		return "%s (%s)" % [_short_place(there), "safe" if _city_safe_for_you(there) else "enemy town"]
	return "%s %d-%d" % [_place(there), there.levels.x, there.levels.y]


func _label_colour(there) -> Color:
	if _is_district(there):
		return BAND_BELOW if _city_safe_for_you(there) else BAND_ABOVE
	return band_colour(there.levels)


## The area whose map holds the gates of city landmass `land` (its moor).
func _city_moor(land: String) -> String:
	for id in WorldSpec.AREAS:
		var gates: Dictionary = WorldSpec.AREAS[id].get("city", {})
		for side in gates:
			if str(WorldSpec.AREAS.get(gates[side], {}).get("landmass", "")) == land:
				return id
	return ""


## The side of its city a district's gate is on, from the moor's spec.
func _gate_side(moor: String, district: String) -> String:
	var gates: Dictionary = WorldSpec.AREAS.get(moor, {}).get("city", {})
	for side in gates:
		if gates[side] == district:
			return side
	return ""


func floor_count(dungeon_id: String) -> int:
	for d in world_index.get("dungeons", []):
		if d["id"] == dungeon_id:
			return d["floors"].size()
	return 1


## Green when the band is below the character, red when above, yellow around it.
func band_colour(levels: Vector2i) -> Color:
	var lv: int = world.player.level
	if levels == Vector2i.ZERO:
		return PARCHMENT
	if lv < levels.x - 1:
		return BAND_ABOVE
	if lv > levels.y + 1:
		return BAND_BELOW
	return BAND_NEAR


## Which side of the map an edge tile is on, or "" when it is not on an edge.
func edge_side(m, at: Vector2i) -> String:
	if at.y == 0:
		return "north"
	if at.y == m.height - 1:
		return "south"
	if at.x == 0:
		return "west"
	if at.x == m.width - 1:
		return "east"
	return ""


## Signposts: what lies through each way out within two tiles of the character.
func signposts() -> Array[String]:
	var p = world.player
	var lines: Array[String] = []
	for at in world.map.exits:
		if world.distance(at, p.pos) > 2:
			continue
		var e: Dictionary = world.map.exits[at]
		var there = world.zones[e["to"]]["map"] if world.zones.has(e["to"]) else null
		if there == null:
			continue
		var line: String
		match e.get("kind", "gate"):
			"gate":
				line = "%s: %s" % [edge_side(world.map, at).capitalize(), _label_of(there)]
				if not _is_district(there):
					line = "%s: %s, levels %d-%d" % [edge_side(world.map, at).capitalize(), _place(there), there.levels.x, there.levels.y]
			"city":
				# A city gate (MAPS 8): into a district, or out to its moor.
				if _is_district(there):
					line = "Gate: into %s, %s (%s)" % [_city_name(there), _short_place(there), "safe" if _city_safe_for_you(there) else "enemy town"]
				else:
					line = "Gate: out to %s, levels %d-%d" % [_place(there), there.levels.x, there.levels.y]
			"path", "dock":
				line = ("Dock: %s, levels %d-%d" if e["kind"] == "dock" else "Way: %s, levels %d-%d") % [_place(there), there.levels.x, there.levels.y]
			"up":
				line = "Up: %s" % _place(there)
			_:
				line = "Down: %s, levels %d-%d" % [_place(there), there.levels.x, there.levels.y]
				if p.level < World.entry_level(there):
					line += " (needs level %d)" % World.entry_level(there)
		if not lines.has(line):
			lines.append(line)
	return lines


func _make_column() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return scroll


func _make_label(at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	return label


## The hour and day of this computer, for who is online (PEOPLE 7.6).
func _sync_clock() -> void:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	world.hour = float(now["hour"]) + float(now["minute"]) / 60.0
	world.weekend = int(now["weekday"]) == 0 or int(now["weekday"]) == 6


func _process(delta: float) -> void:
	if world == null:
		return
	if world.tick % World.TICKS_PER_SECOND == 0:
		_sync_clock()
	_acc += delta
	var dt: float = 1.0 / World.TICKS_PER_SECOND
	var steps := 0
	var since: int = _prof_start()
	# A tick's zones are spread over the frames until the next tick (a slice
	# of time each frame), so no single frame carries the whole world.
	if world.mid_tick():
		world.step_some(FRAME_SLICE_US)
	while _acc >= dt and steps < 5:
		if world.mid_tick():
			world.step_some(-1)
		_held_input()
		world.step_begin()
		world.step_some(FRAME_SLICE_US)
		_acc -= dt
		steps += 1
	if steps == 5:
		_acc = 0.0
	_prof_add("simulation", since)
	_drain_events()
	for bid in _bubbles.keys():
		_bubbles[bid]["ttl"] = float(_bubbles[bid]["ttl"]) - delta
		if float(_bubbles[bid]["ttl"]) <= 0.0:
			_bubbles.erase(bid)
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		autosave()
	if _save_thread != null and _save_thread.is_started() and not _save_thread.is_alive():
		_finish_save()
	for f in _floaters:
		f["ttl"] -= delta
		f["pos"] += Vector2(0, -28) * delta
	_floaters = _floaters.filter(func(f): return f["ttl"] > 0.0)
	for s in _shots:
		s["ttl"] -= delta
	_shots = _shots.filter(func(s): return s["ttl"] > 0.0)
	_camera.position = _visual_pos(world.player) + Vector2(TILE, TILE) * 0.5
	_gate_fade = maxf(0.0, _gate_fade - delta)
	if not _plate.is_empty():
		_plate["ttl"] = float(_plate["ttl"]) - delta
		if float(_plate["ttl"]) <= 0.0:
			_plate = {}
	if not _banner.is_empty():
		_banner["ttl"] = float(_banner["ttl"]) - delta
		if float(_banner["ttl"]) <= 0.0:
			_banner = {}
	since = _prof_start()
	_update_hud()
	_prof_add("_update_hud", since)
	since = _prof_start()
	_refresh_panel()
	_prof_add("_refresh_panel", since)
	_overlay.queue_redraw()
	# The side panel's bars, gold, minimap and map are painted, not widgets:
	# without this they would show their first values for ever.
	_chrome.queue_redraw()
	_ground_layer.queue_redraw()
	_glow_layer.queue_redraw()
	queue_redraw()


# --- input -----------------------------------------------------------------

func _held_input() -> void:
	var p = world.player
	if _menu or _map_open or not world.question().is_empty():
		return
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
	elif Input.is_physical_key_pressed(KEY_F):
		world.try_gather(p)


func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	var p = world.player
	if event is InputEventKey and event.pressed and not world.question().is_empty():
		# An open question (the harbour master, the Free Speaker, the shrine)
		# takes the keys until it is answered: number keys choose, Esc closes.
		var options: Array = world.question()["options"]
		var pick: int = HOT_KEYS.find(event.physical_keycode)
		if event.physical_keycode == KEY_ESCAPE:
			world.answer("later")
		elif pick >= 0 and pick < options.size():
			world.answer(str(options[pick][0]))
		get_viewport().set_input_as_handled()
		return
	# The team window takes 1, 2 and Esc while open (its orders and closing).
	if event is InputEventKey and event.pressed and _team_open and event.physical_keycode in [KEY_1, KEY_2, KEY_ESCAPE]:
		match event.physical_keycode:
			KEY_1: _team_toggle_hold()
			KEY_2: _team_leave()
			KEY_ESCAPE: _team_close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and _map_open:
		_map_key(event.physical_keycode, event.shift_pressed)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and _menu:
		_menu_key(event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var aimed: Vector2i = _target_tile(get_canvas_transform().affine_inverse() * event.position)
		# In safe mode a click on a friend picks it for your friendly spells,
		# and attacks nothing (docs/AI.md H1).
		var clicked = world.entity_at(aimed)
		if p.safe_mode and clicked != null and clicked != p and world.friend(p, clicked):
			_friend = clicked
			_say("Friend: %s." % clicked.display_name)
			return
		# A friend's ghost, for Revive (SPELLS S3): ghosts hold no tile, so it
		# is found by where it is drawn.
		var ghost = _ghost_at(get_canvas_transform().affine_inverse() * event.position)
		if p.safe_mode and ghost != null:
			_friend = ghost
			_say("Friend: %s (a ghost: Revive raises them)." % ghost.display_name)
			return
		_target = clicked if clicked != p else _target
		var spell: String = _attack_spell(p)
		if Combat.is_ranged(p):
			world.try_shoot(p, aimed)
		elif _throwable(p) != "" and spell == "":
			# No bow and no attack spell: a click throws, one knife or axe a
			# throw, like an arrow from a bow.
			world.try_throw(p, _throwable(p), aimed)
		elif spell == "":
			_say("You know no attack spell.")
		else:
			world.try_cast(p, spell, aimed)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and p.ghost:
		# A ghost right-clicks a priest beside it to live again (IAO).
		world.touch_priest(p, _target_tile(get_canvas_transform().affine_inverse() * event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# Right click always casts, so a bow user who knows spells can still use them.
		var chosen: String = _attack_spell(p)
		if chosen != "":
			world.try_cast(p, chosen, _target_tile(get_canvas_transform().affine_inverse() * event.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				_use_hot(HOT_KEYS.find(event.physical_keycode))
			KEY_N: open_map("area")
			KEY_H: world.try_cast(p, "mend", _friendly_tile("mend"))
			KEY_I: _show_tab("inventory")
			KEY_U: _show_tab("spells")
			KEY_O: world.try_hide(p)
			KEY_F6: world.try_meditate(p)
			KEY_J: world.try_ride(p)
			KEY_TAB:
				_open_menu(1)
			KEY_B:
				_book_mode = "" if _book_mode == "bestiary" else "bestiary"
				_book_sig = ""
				_team_open = false
			KEY_K:
				_book_mode = "" if _book_mode == "sheet" else "sheet"
				_book_sig = ""
				_team_open = false
			KEY_L:
				_team_open = not _team_open
				_team_sig = ""
				if _team_open:
					_book_mode = ""
			KEY_T:
				if event.shift_pressed:
					_cycle_friend()
				else:
					_cycle_target()
			KEY_ESCAPE:
				if _friend != null:
					_friend = null
					_say("Friend cleared.")
			KEY_R: _fire_at_target()
			KEY_E:
				var was: String = _trade
				# Nobody hears a ghost (a priest is right-clicked instead).
				if p.ghost:
					world.talk(p)
				elif world.facing_vendor(p):
					_trade = "" if _trade == "shop" else "shop"
				elif world.facing_banker(p):
					_trade = "" if _trade == "bank" else "bank"
				elif world.facing_crafter(p) and not world.has_quest_for(p):
					_trade = "" if _trade == "forge" else "forge"
				elif not world.talk(p):
					_say("There is nobody to talk to here.")
				# Opening a shop, vault or forge hands the keys to its list.
				if _trade != "" and was == "":
					_open_menu(0)
			KEY_G:
				if not world.try_pickup(p):
					_say("There is nothing here to pick up.")
			KEY_F5: autosave()
			KEY_F3: _debug_ai = not _debug_ai
			KEY_F7:
				old_world_art = not old_world_art
				_say("The older world art." if old_world_art else "The new world art.")
			KEY_P: world.toggle_safe_mode(p)
			KEY_Y: world.accept_invite()
			KEY_M:
				set_sound(not sound_on)
				_say("Sound on." if sound_on else "Sound off.")
			KEY_F9:
				if FileAccess.file_exists(save_path):
					_finish_save()
					DirAccess.remove_absolute(save_path)
					_remove_zone_files(save_path)
				_save_id = ""
				_show_creation()


# --- keyboard menu and targeting ---------------------------------------------

func _open_menu(column: int) -> void:
	_menu = true
	_menu_col = column
	_menu_row = 0
	_panel_sig = ""


func _close_menu() -> void:
	_menu = false
	_trade = ""
	_menu_highlight()


func _menu_key(code: int) -> void:
	match code:
		KEY_UP, KEY_W: _menu_row -= 1
		KEY_DOWN, KEY_S: _menu_row += 1
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
			if not _col_buttons[1 - _menu_col].is_empty():
				_menu_col = 1 - _menu_col
				_menu_row = 0
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			var list: Array = _col_buttons[_menu_col]
			if _menu_row >= 0 and _menu_row < list.size():
				list[_menu_row].pressed.emit()
		KEY_ESCAPE, KEY_TAB, KEY_E:
			_close_menu()
			return
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
			# A number in the menu puts the highlighted item or spell on that slot.
			var picked = menu_selection()
			if picked != null and picked.has_meta("hot"):
				_assign_hot(HOT_KEYS.find(code), picked.get_meta("hot"))
			else:
				_say("That cannot go on a quick slot.")
	_menu_highlight()


## Keeps the highlight on a real row and paints it as a bright frame.
func _menu_highlight() -> void:
	if _menu and _col_buttons[_menu_col].is_empty():
		_menu_col = 1 - _menu_col
	var count: int = _col_buttons[_menu_col].size()
	if count > 0:
		_menu_row = posmod(_menu_row, count)
	for column in range(2):
		for i in range(_col_buttons[column].size()):
			var button: Button = _col_buttons[column][i]
			var chosen: bool = _menu and column == _menu_col and i == _menu_row
			for state in ["normal", "hover"]:
				if chosen:
					button.add_theme_stylebox_override(state, _lit_box)
				elif button.has_meta("slot"):
					button.add_theme_stylebox_override(state, button.get_meta("box", _slot_box))
				else:
					button.remove_theme_stylebox_override(state)
			if chosen and column == 0:
				_offer_scroll.ensure_control_visible(button)


## The row the keyboard highlight is on, or null. Used by the play-test robot.
func menu_selection():
	if not _menu or _menu_row < 0 or _menu_row >= _col_buttons[_menu_col].size():
		return null
	return _col_buttons[_menu_col][_menu_row]


func _hostiles_in_reach() -> Array:
	var p = world.player
	var found: Array = []
	for id in world.entities:
		var e = world.entities[id]
		if e.alive and e.kind == "npc" and e.hostile and world.distance(e.pos, p.pos) <= 9:
			found.append(e)
	found.sort_custom(func(a, b): return world.distance(a.pos, p.pos) < world.distance(b.pos, p.pos))
	return found


func _target_valid() -> bool:
	return _target != null and _target.alive and world.entities.has(_target.id) and world.distance(_target.pos, world.player.pos) <= 9


## T picks the nearest creature, then the next nearest on each press.
func _cycle_target() -> void:
	var near: Array = _hostiles_in_reach()
	if near.is_empty():
		_target = null
		_say("Nothing to target nearby.")
		return
	var at: int = near.find(_target)
	_target = near[(at + 1) % near.size()] if _target_valid() else near[0]
	_say("Target: %s." % _target.display_name)


## Friends within 8 tiles, nearest first (teammates will come first, T1).
func _friends_in_reach() -> Array:
	var p = world.player
	var found: Array = []
	for id in world.entities:
		var e = world.entities[id]
		if e != p and world.friend(p, e) and world.distance(e.pos, p.pos) <= 8:
			found.append(e)
	found.sort_custom(func(a, b): return world.distance(a.pos, p.pos) < world.distance(b.pos, p.pos) or (world.distance(a.pos, p.pos) == world.distance(b.pos, p.pos) and a.id < b.id))
	return found


## The picked friend is still there: alive, here, a friend, within 12 tiles;
## or a friend's ghost (for Revive) that is still a ghost.
func _friend_valid() -> bool:
	var p = world.player
	if _friend == null or not world.entities.has(_friend.id) or world.distance(_friend.pos, p.pos) > 12:
		return false
	return world.friend(p, _friend) or _ghost_friend(_friend)


## A ghost Revive may raise for you: a character's, a teammate's or one
## not of the other side (World._ghost_near's rule).
func _ghost_friend(g) -> bool:
	var p = world.player
	return g != null and g != p and g.ghost and World.is_character(g) and (World.Group.mates(p, g) or not World.enemies(p, g))


## The friend's ghost drawn under `world_pos`, or null.
func _ghost_at(world_pos: Vector2):
	var best = null
	var best_d := INF
	for id in world.entities:
		var g = world.entities[id]
		if not _ghost_friend(g):
			continue
		var origin: Vector2 = _visual_pos(g)
		var body := Rect2(origin + Vector2(-3, -TILE * 1.6), Vector2(TILE + 6, TILE * 2.6))
		if body.has_point(world_pos):
			var d: float = world_pos.distance_squared_to(origin + Vector2(TILE * 0.5, 0))
			if d < best_d:
				best_d = d
				best = g
	return best


## Shift+T picks the nearest friend, then the next on each press.
func _cycle_friend() -> void:
	var near: Array = _friends_in_reach()
	if near.is_empty():
		_friend = null
		_say("No friend nearby.")
		return
	var at: int = near.find(_friend)
	_friend = near[(at + 1) % near.size()] if _friend_valid() else near[0]
	_say("Friend: %s." % _friend.display_name)


## Where a spell that is not an attack goes: the picked friend's tile when
## it is a friendly spell, the friend is in reach and sight, and (for a cure)
## has something it cures or (for a heal) is hurt; otherwise your own tile.
func _friendly_tile(id: String) -> Vector2i:
	var p = world.player
	var spell: Dictionary = Data.SPELLS[id]
	# Revive goes to the picked ghost when it is in reach; else, as the rules
	# do, to the ghost nearest you.
	if str(spell.get("kind", "")) == "revive":
		if _friend_valid() and _friend.ghost and world.distance(_friend.pos, p.pos) <= int(spell.get("reach", 6)):
			return _friend.pos
		return p.pos
	if not spell.get("friendly", false) or not _friend_valid() or _friend.ghost:
		return p.pos
	if world.distance(_friend.pos, p.pos) > int(spell.get("reach", 6)) or not world.has_los(p.pos, _friend.pos):
		return p.pos
	var needs: bool = spell.has("heal_min") and _friend.hp < _friend.max_hp
	for effect in spell.get("cures", []):
		if _friend.effects.has(effect):
			needs = true
	return _friend.pos if needs else p.pos


## R looses an arrow or the attack spell at the target, picking the nearest
## creature first if there is none.
## The best thrown weapon in the bag the character can use, or "".
func _throwable(p) -> String:
	for id in ["throwing_axe", "throwing_knife"]:
		if int(p.inventory.get(id, 0)) > 0 and p.level >= int(Data.ITEMS[id].get("level", 1)):
			return id
	return ""


func _fire_at_target() -> void:
	var p = world.player
	if not _target_valid():
		var near: Array = _hostiles_in_reach()
		_target = near[0] if not near.is_empty() else null
	if _target == null:
		_say("Nothing to target nearby.")
		return
	if Combat.is_ranged(p):
		world.try_shoot(p, _target.pos)
	elif _throwable(p) != "":
		# No bow: throw a knife or an axe from the bag (Throwing, PLAN 7.9).
		world.try_throw(p, _throwable(p), _target.pos)
	elif _attack_spell(p) == "":
		_say("You know no attack spell.")
	else:
		world.try_cast(p, _attack_spell(p), _target.pos)


# --- events, HUD, persistence ----------------------------------------------

## Turns all sound on or off and remembers the choice.
func set_sound(on: bool) -> void:
	sound_on = on
	_apply_sound()
	var settings := ConfigFile.new()
	settings.load(settings_path)
	settings.set_value("audio", "sound_on", on)
	settings.save(settings_path)


## Mutes the master bus when sound is off, and labels the button to match.
func _apply_sound() -> void:
	AudioServer.set_bus_mute(0, not sound_on)
	if _sound_button != null:
		_sound_button.text = "Sound %s  M" % ("on" if sound_on else "off")


func _play(sound_name: String) -> void:
	var stream = _art.sound(sound_name)
	if stream == null:
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.play()


func _drain_events() -> void:
	var saving := false
	for ev in world.events:
		# The rest of the world runs on; only the player's zone is shown.
		if str(ev.get("zone", world.map.name)) != world.map.name and not ev.get("global", false):
			continue
		if ev["type"] == "travel":
			saving = true
		if ev["type"] == "hit":
			_play("hurt" if ev["on_player"] else "hit")
		elif EVENT_SOUNDS.has(ev["type"]):
			_play(EVENT_SOUNDS[ev["type"]])
		elif ev["type"] == "info" and str(ev.get("text", "")).begins_with("You pick up"):
			_play("pickup")
		var at: Vector2 = Vector2(ev.get("pos", Vector2i.ZERO)) * TILE + Vector2(TILE * 0.5, 0)
		match ev["type"]:
			"spell", "shot":
				var start: Vector2 = Vector2(ev["from"]) * TILE + Vector2(TILE, TILE) * 0.5
				var end: Vector2 = Vector2(ev["pos"]) * TILE + Vector2(TILE, TILE) * 0.5
				var tint: Color = Color("e8dcc0") if ev["type"] == "shot" else Color("9fd8ff")
				_shots.append({"from": start, "to": end, "ttl": 0.16, "color": tint})
				if SPELL_FX.has(str(ev.get("spell", ""))):
					_fx.append({"spell": str(ev["spell"]), "at": end, "t0": _fx_now()})
			"hit":
				var col: Color = Color("ff5a4d") if ev["on_player"] else Color("ffe14d")
				_float(at, str(ev["amount"]), col)
			"miss":
				_float(at, "miss", Color("cfd3da"))
			"block":
				_float(at, "blocked", Color("9fc4ff"))
			"stab":
				_float(at + Vector2(0, -14), "STAB!", Color("ff9a3d"))
			"effect":
				var info: Dictionary = Data.EFFECTS.get(ev["effect"], {})
				if info.get("harmful", false) or ev["effect"] == "fury":
					var tint: Color = Color(str(info.get("icon", "e6d24a")))
					var word: String = str(info.get("name", ev["effect"])).to_lower()
					_float(at + Vector2(0, -24), word.to_upper(), tint)
					var line: String = ("You are %s." % word) if ev["on_player"] else ("The %s is %s." % [ev["target"], word])
					# Other people's fights stay off your console.
					if ev["on_player"] or ev.get("by_player", false):
						_say(line, tint, "combat")
			"shrug":
				_float(at + Vector2(0, -24), "resisted", Color("cfd3da"))
			"event":
				_say(str(ev["text"]), Color("ffd27a"), "system")
				_banner = {"title": "Faction event", "sub": str(ev["text"]), "colour": Color("ffd27a"), "ttl": 4.0}
			"login":
				_float(at + Vector2(0, -24), "* arrives *", Color("b8d8ff"))
			"logout":
				_float(at + Vector2(0, -24), "* leaves *", Color("b8b8c8"))
			"ability":
				_float(at + Vector2(0, -36), str(Data.CREATURE_SPELLS.get(ev["ability"], {}).get("name", "")).to_upper(), BAND_ABOVE)
				if ev.get("mine", true):
					_say(ev["text"], BAND_ABOVE, "combat")
			"heal":
				_float(at, "+%d" % int(ev["amount"]), Color("6be07a"))
			"cure":
				_float(at + Vector2(0, -24), str(Data.SPELLS.get(ev["spell"], {}).get("name", "")).to_upper(), Color("9be0c8"))
			"technique":
				_float(at + Vector2(0, -24), str(Data.SPELLS.get(ev["spell"], {}).get("name", "")).to_upper(), Color("ffb070"))
				if SPELL_FX.has(str(ev.get("spell", ""))):
					_fx.append({"spell": str(ev["spell"]), "at": Vector2(ev["pos"]) * TILE + Vector2(TILE, TILE) * 0.5, "t0": _fx_now()})
			"level":
				_float(at, "LEVEL UP", Color("ffd24d"))
				_say(ev["text"], Color("ffd24d"), "combat")
			"gather":
				_float(at, ev["text"], Color("9be07a"))
			"death":
				var dtext: String = str(ev["text"])
				var near_me: bool = typeof(ev.get("pos")) != TYPE_VECTOR2I or World.distance(ev["pos"], world.player.pos) <= 8
				if dtext.begins_with("You") or near_me:
					_say(dtext, Color("ff8a7a") if dtext.begins_with("You died") else BRASS, "combat")
			"talk":
				_say(ev["text"], Color("9fd8ff"), "talk")
			"travel":
				_say(ev["text"], Color("9be07a"))
				var there = world.zones[ev["zone"]]["map"] if world.zones.has(str(ev.get("zone", ""))) else world.map
				var sub_line: String = "levels %d-%d" % [there.levels.x, there.levels.y]
				if there.town != "":
					sub_line = "the town of %s is safe" % there.town if there.side in ["", "free"] or World.side_group(world.player.side) == there.side \
						else "the town of %s is your enemy's" % there.town
				var came_from = world.zones[_last_zone]["map"] if world.zones.has(_last_zone) else null
				if _is_district(there) and _is_district(came_from) and came_from.landmass == there.landmass:
					# A street between two districts (owner's sheet, 1): no
					# banner, the district's short name for a moment.
					_plate = {"title": _short_place(there), "sub": _city_name(there), "ttl": 1.4}
					_banner = {}
				elif _is_district(there):
					# Through a city gate (2): the city's banner, a short fade
					# through dark, the gate's sound.
					var safe: bool = _city_safe_for_you(there)
					_banner = {"title": _city_name(there), "sub": "%s  ·  %s" % [_short_place(there), "the city is safe" if safe else "the city is your enemy's"],
						"colour": BAND_BELOW if safe else BAND_ABOVE, "ttl": 2.5}
					_plate = {}
					if came_from != null:
						_gate_fade = GATE_FADE
						_play("gate")
				else:
					_plate = {}
					if _is_district(came_from):
						_gate_fade = GATE_FADE
						_play("gate")
					_banner = {"title": _place(there), "sub": sub_line, "colour": band_colour(there.levels), "ttl": 2.5}
				_last_zone = str(ev["zone"])
			"refused":
				_say(ev["text"], BAND_ABOVE)
			"speech":
				# Bubbles for everyone in sight; the console only for those near you.
				if typeof(ev.get("pos")) != TYPE_VECTOR2I or World.distance(ev["pos"], world.player.pos) <= 6:
					_say("%s: %s" % [ev["name"], ev["text"]], Color("d8d8e8"), "talk")
				# At most a few bubbles at once, the nearest first.
				if _bubbles.size() >= MAX_BUBBLES:
					var far_id := -1
					var far_d := -1
					for bid in _bubbles:
						var be = world.entities.get(bid)
						var bd: int = World.distance(be.pos, world.player.pos) if be != null else 999
						if bd > far_d:
							far_d = bd
							far_id = bid
					_bubbles.erase(far_id)
				_bubbles[int(ev["id"])] = {"text": ev["text"], "ttl": BUBBLE_SECONDS}
			"rain":
				_float(at, str(ev["ability"]).to_upper(), Color("bfe6ff"))
			"question":
				_say(ev["text"], Color("9fd8ff"), "talk")
			"info":
				_say(ev["text"])
	world.events.clear()
	if saving:
		autosave()


func _float(at: Vector2, text: String, col: Color) -> void:
	_floaters.append({"pos": at, "text": text, "color": col, "ttl": 0.9})


func _say(text: String, colour: Color = PARCHMENT, kind: String = "system") -> void:
	_log.append(text)
	_log_colours.append(colour)
	_log_kinds.append(kind)
	while _log.size() > MAX_LOG:
		_log.pop_front()
		_log_colours.pop_front()
		_log_kinds.pop_front()
	_show_console()


## Writes the messages whose kind is switched on into the console.
func _show_console() -> void:
	if _console == null:
		return
	var lines: Array[String] = []
	for i in range(_log.size()):
		if _filters.get(_log_kinds[i], true):
			lines.append("[color=#%s]%s[/color]" % [_log_colours[i].to_html(false), _log[i].replace("[", "[lb]")])
	_console.text = "\n".join(lines)


func _update_hud() -> void:
	var p = world.player
	var asker = world.entities.get(int(world.invite.get("from", -1))) if not world.invite.is_empty() else null
	_invite_line.visible = asker != null and _creation == null
	if asker != null:
		_invite_line.text = "%s asks to team up: Y" % asker.display_name
	var lines: Array[String] = []
	for qid in p.quests:
		if p.quests[qid]["state"] == "active":
			var q: Dictionary = Data.QUESTS[qid]
			lines.append("Quest: %s %d/%d" % [q["name"], world.quest_progress(p, qid), int(q["count"])])
	for effect in p.effects:
		var info: Dictionary = Data.EFFECTS[effect]
		if info.get("harmful", false):
			lines.append("You are %s (%ds)." % [str(info["name"]).to_lower(), ceili(float(world.effect_left(p, effect)) / World.TICKS_PER_SECOND)])
	if not p.alive:
		lines.append("You are a ghost. Stand beside a priest and right-click them." if p.ghost else "You are dead...")
	elif world.ground.has(p.pos):
		lines.append("There is loot here - press G to pick it up.")
	if not world.event.is_empty() and str(world.event["kind"]) == "border":
		var ev: Dictionary = world.event
		var left: int = maxi(0, (int(ev["ends"]) - world.tick) / World.TICKS_PER_SECOND)
		lines.append("The Border (the Marches): Concord %ds, Host %ds of %ds - %d:%02d left" % [
			int(ev["progress"]["concord"]), int(ev["progress"]["host"]), World.Events.BORDER_HOLD, left / 60, left % 60])
	if not world.event.is_empty() and str(world.event["kind"]) in ["relic", "caravan"]:
		var ev2: Dictionary = world.event
		var left2: int = maxi(0, (int(ev2["ends"]) - world.tick) / World.TICKS_PER_SECOND)
		var where: String = str(world.zones[World.Events.zone_of(world)]["map"].title) if world.zones.has(World.Events.zone_of(world)) else ""
		if str(ev2["kind"]) == "relic":
			var holder = World.Events.carrier(world)
			var state: String = ("carried by %s" % holder.display_name) if holder != null else "buried, dig it up with F"
			if p.carrying == "relic":
				var drop: Dictionary = World.Events.relic_drop(world, World.side_group(p.side))
				state = "you carry it: bring it outside %s" % (world.zones[drop["zone"]]["map"].town if not drop.is_empty() else "a town of your side")
			lines.append("The Relic (%s): %s - %d:%02d left" % [where, state, left2 / 60, left2 % 60])
		else:
			var cv = World.Events.caravan(world)
			var hp_txt: String = ("%d%%" % int(100.0 * cv.hp / cv.max_hp)) if cv != null else "lost"
			lines.append("The Caravan (%s): health %s - %d:%02d left" % [where, hp_txt, left2 / 60, left2 % 60])
	if p.meditating:
		lines.append("Meditating: +%d mana a second (F6 or moving stands you up)." % Combat.meditation_gain(p))
	if p.hidden:
		lines.append("Hidden: your next blow strikes from hiding.")
	if _menu:
		lines.append("Menu: arrows move, Enter chooses, Esc closes.")
	lines.append_array(signposts())
	_hud.text = "\n".join(lines)
	_refresh_book()
	_refresh_team()


## A button of the team window.
func _team_button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(action)
	return b


func _team_toggle_hold() -> void:
	var g = world.groups.get(world.player.group)
	if g != null:
		world.set_team_hold(not bool(g["hold"]))
		_team_sig = ""


func _team_leave() -> void:
	world.leave_team()
	_team_sig = ""


func _team_close() -> void:
	_team_open = false


## A small bar: `share` of it filled with `colour`.
func _team_bar(share: float, colour: Color) -> Control:
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.55)
	back.custom_minimum_size = Vector2(150, 7)
	# Its own width, not the window's: the fill is measured against it.
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var fill := ColorRect.new()
	fill.color = colour
	fill.size = Vector2(150.0 * clampf(share, 0.0, 1.0), 7)
	back.add_child(fill)
	return back


## The team window (docs/AI.md T5): one row per member, leader first and
## marked, with a health bar, a mana bar for casters and the zone when
## elsewhere; the orders below. Rebuilt only when something shown changed.
func _refresh_team() -> void:
	_team_win.visible = _team_open and world != null
	if not _team_win.visible:
		return
	var rows: Array = world.team_rows()
	var g = world.groups.get(world.player.group)
	var hold: bool = g != null and bool(g["hold"])
	var sig: String = "%s|%s" % [str(rows), hold]
	if sig == _team_sig:
		return
	_team_sig = sig
	for child in _team_rows.get_children():
		_team_rows.remove_child(child)
		child.queue_free()
	_team_hold_button.disabled = rows.is_empty()
	_team_leave_button.disabled = rows.is_empty()
	_team_hold_button.text = "Follow me  1" if hold else "Wait here  1"
	if rows.is_empty():
		_team_info.text = "You are not in a team.\nPress E beside an adventurer of your side to ask them, or Y when one asks you."
		return
	_team_info.text = "%d in your team%s." % [rows.size(), ", waiting where you left them" if hold else ", following you"]
	for r in rows:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		var name := Label.new()
		var mark: String = "* " if r["leader"] else "   "
		var who: String = "%s (you)" % r["name"] if r["you"] else str(r["name"])
		name.text = "%s%s, level %d %s%s%s" % [mark, who, int(r["level"]), str(r["class"]).to_lower(),
			"  - in %s" % r["zone"] if str(r["zone"]) != "" else "", "  - dead" if not r["alive"] else ""]
		name.add_theme_color_override("font_color", BRASS if not r["you"] else PARCHMENT)
		row.add_child(name)
		row.add_child(_team_bar(float(r["hp"]) / maxf(1.0, float(r["max_hp"])), BAR_HEALTH))
		if int(r["max_mana"]) > 0:
			row.add_child(_team_bar(float(r["mana"]) / float(r["max_mana"]), BAR_MANA))
		_team_rows.add_child(row)


## One bestiary entry: the creature's standing picture (new art), then its
## lines of text.
func _bestiary_row(id: String, lines: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(64, 64)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex = _art.texture("world/creatures/%s/d_0" % id)
	if tex == null:
		tex = _art.texture("actor_%s_d_0" % id)
	if tex != null:
		var img: Image = tex.get_image()
		var used: Rect2i = img.get_used_rect()
		pic.texture = ImageTexture.create_from_image(img.get_region(used)) if used.size.x > 0 else tex
	row.add_child(pic)
	var text := Label.new()
	text.custom_minimum_size = Vector2(300, 0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.text = "\n".join(lines).strip_edges()
	row.add_child(text)
	return row


## The left-hand panel. As the bestiary it lists every kind of creature the
## character has killed, with its rank, feats and what it drops (drops are
## learned by killing). As the character sheet it lists skills and attributes.
func _refresh_book() -> void:
	_book.visible = _book_mode != ""
	if _book_mode == "":
		return
	var p = world.player
	var sig: String = "%s|%s|%s|%s|%d" % [_book_mode, p.bestiary, p.skills, p.equipment, p.level]
	if sig == _book_sig:
		return
	_book_sig = sig
	_book_title.text = "Bestiary" if _book_mode == "bestiary" else "Character"
	for row in _book_rows.get_children():
		row.queue_free()
	_book_label.visible = _book_mode == "sheet"
	if _book_mode == "sheet":
		var sheet: Array[String] = []
		sheet.append("%s, a level %d %s %s" % [p.display_name, p.level, Data.RACES[p.race_id]["name"].to_lower(), Data.CLASSES[p.class_id]["name"].to_lower()])
		var follows: String = "Follows %s" % Data.SIDE_NAMES.get(p.side, "no one")
		if p.side == "unsworn" and p.former_side != "":
			follows = "A renegade of %s" % Data.SIDE_NAMES[p.former_side]
		follows += "   Safe mode %s (P)" % ("on" if p.safe_mode else "off")
		sheet.append("%s.   Faction points: Concord %d, Host side %d" % [follows, int(p.points.get("concord", 0)), int(p.points.get("host", 0))])
		var rep_side: String = World.side_group(p.side)
		if rep_side != "":
			var rep: int = int(p.reputation.get(rep_side, 0))
			var legend: String = ("   Legend of the %s" % ("Concord" if rep_side == "concord" else "Host")) if rep >= Data.LEGEND_REPUTATION else ""
			sheet.append("Reputation %d (better prices from %d, best at %d)%s" % [rep, Data.REPUTATION_FROM, Data.REPUTATION_FULL, legend])
		if p.pardon_left > 0:
			sheet.append("Pardon in %s of play" % World._play_time(p.pardon_left))
		if p.army != "":
			var next_rank: String = "the highest rank" if p.rank >= Data.MAX_RANK else "next rank at %d points" % World.points_for_rank(p.army, p.rank + 1)
			sheet.append("%s (rank %d of %d, %s)" % [World.army_title(p), p.rank, Data.MAX_RANK, next_rank])
		sheet.append("")
		for key in Data.ATTRIBUTES:
			# With what worn rings and amulets add (ITEMS I6).
			var worn: int = int(p.worn_applied.get(key, 0))
			sheet.append("%s  %d%s" % [key.capitalize(), Combat.attr(p, key), "  (%+d worn)" % worn if worn != 0 else ""])
		sheet.append("")
		# Skills in groups (23 of them now): combat, body and mind, gathering,
		# the trades.
		for group in SKILL_GROUPS:
			sheet.append("%s:" % group[0])
			var row: Array[String] = []
			for key in group[1]:
				row.append("%s %d/%d" % [Data.SKILL_LABELS[key], int(p.skills.get(key, 0)), Combat.skill_cap(p, key)])
			for i in range(0, row.size(), 3):
				sheet.append("   " + "    ".join(row.slice(i, i + 3)))
		sheet.append("")
		sheet.append("Damage per blow  %d to %d" % [Combat.attack_min(p), Combat.attack_max(p)])
		sheet.append("Armor on the body  %d to %d" % [Combat.body_defense(p).x, Combat.body_defense(p).y])
		sheet.append("Armor on the head  %d to %d" % [Combat.head_defense(p).x, Combat.head_defense(p).y])
		sheet.append("Attack power  %d      Evasion power  %d" % [int(Combat.attack_power(p)), int(Combat.evasion_power(p))])
		if Combat.is_unarmed(p):
			sheet.append("Fighting unarmed: Brawling sets your attack")
		if Combat.stab_chance(p) > 0.0:
			sheet.append("Chance to stab  %d%%" % int(round(Combat.stab_chance(p) * 100.0)))
		if Combat.paralyse_chance(p) > 0.0:
			sheet.append("Chance to paralyse  %d%%" % int(round(Combat.paralyse_chance(p) * 100.0)))
		if Combat.resist_share(p) > 0.0:
			sheet.append("Spell damage resisted by skill  %d%%" % int(round(Combat.resist_share(p) * 100.0)))
		if Combat.bonus(p, "magic_resist") > 0:
			sheet.append("Magic warded off by gear  %d%%" % Combat.bonus(p, "magic_resist"))
		_book_label.text = "\n".join(sheet)
		return
	var lines: Array[String] = []
	var kinds := 0
	for id in Data.NPCS:
		if Data.NPCS[id]["hostile"]:
			kinds += 1
	for id in p.bestiary:
		var entry: Dictionary = p.bestiary[id]
		var n: Dictionary = Data.NPCS[id]
		var rank: String = "unranked" if int(entry["rank"]) == 0 else str(Data.BESTIARY_TIERS[int(entry["rank"]) - 1][1])
		var next: String = ""
		if int(entry["rank"]) < Data.BESTIARY_TIERS.size():
			next = ", next rank at %d" % int(World.marks_for(id)[int(entry["rank"])])
		lines.append("%s  -  level %d %s%s" % [n["name"], int(n["level"]), n["family"], "  (boss)" if n.get("boss", false) else ""])
		lines.append("    %d killed, %s%s" % [int(entry["kills"]), rank, next])
		for feat in Data.FEATS:
			lines.append("    %s %s" % ["[x]" if entry[feat] else "[ ]", Data.FEATS[feat]])
		var drops: Array[String] = ["gold %d-%d" % [int(n["gold"][0]), int(n["gold"][1])]]
		for drop in n.get("drops", []):
			var chance: float = float(drop[1]) * 100.0
			drops.append("%s %s%%" % [World.drop_label(p, id, drop[0]), str(snappedf(chance, 0.1)) if chance < 1.0 else str(int(round(chance)))])
		lines.append("    drops: " + ", ".join(drops))
		lines.append("")
		_book_rows.add_child(_bestiary_row(id, lines.slice(lines.size() - 3 - Data.FEATS.size() - 1)))
	lines.append("%d of %d kinds of creature known." % [p.bestiary.size(), kinds])
	_book_label.text = "\n".join(lines)
	var count := Label.new()
	count.text = "%d of %d kinds of creature known." % [p.bestiary.size(), kinds]
	_book_rows.add_child(count)


## Rebuilds the side panel and the trade window, but only when what they
## show has changed.
func _refresh_panel() -> void:
	var p = world.player
	if _trade == "shop" and not world.facing_vendor(p):
		_trade = ""
	if _trade == "bank" and not world.facing_banker(p):
		_trade = ""
	if _trade == "forge" and not world.facing_crafter(p):
		_trade = ""
	if _target != null and not _target_valid():
		_target = null
	if _friend != null and not _friend_valid():
		_friend = null
	_trade_win.visible = _trade != ""
	var sig: String = "%s|%s|%s|%d|%s|%d|%d|%s|%s|%d|%s" % [
		p.inventory, p.equipment, _trade, p.gold, p.bank, p.bank_gold, int(p.skills.get(world.crafter_trade(p) if world.crafter_trade(p) != "" else "smithing", 0)),
		_tab, _chosen_spell, p.level, p.hotbar,
	] + ("|%s|%s" % [p.learned, _technique_waits(p)] if _tab == "spells" else "")
	if sig == _panel_sig:
		return
	_panel_sig = sig
	_col_buttons = [[], []]
	for box in [_offer_box, _gear_row, _bag_grid, _spell_box, _hot_row]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_hot_buttons = []
	for i in range(p.hotbar.size()):
		_add_hot_slot(i)
	for id in _tab_buttons:
		_tab_buttons[id].button_pressed = id == _tab

	var bag_action: Callable = world.activate_item
	_panel_target = _offer_box
	if _trade == "shop":
		_panel_title("Merchant")
		for id in world.shop_list():
			var item: Dictionary = Data.ITEMS[id]
			var bundle: int = int(item.get("bundle", 1))
			var label_text: String = item["name"] if bundle == 1 else "%s x%d" % [item["name"], bundle]
			_panel_button("%s   %dg" % [label_text, Combat.buy_price(p, id) * bundle], world.try_buy.bind(p, id), "item_" + id)
		bag_action = world.try_sell
	elif _trade == "bank":
		_panel_title("Vault - %d gold stored" % p.bank_gold)
		_panel_button("Deposit all gold (%d)" % p.gold, world.deposit_gold.bind(p, p.gold))
		_panel_button("Withdraw all gold", world.withdraw_gold.bind(p, p.bank_gold))
		_panel_title("Stored %d/%d" % [p.bank.size(), Data.BANK_STACKS])
		for id in p.bank:
			_panel_button("%s x%d" % [Data.ITEMS[id]["name"], int(p.bank[id])], world.withdraw.bind(p, id), "item_" + id)
		bag_action = world.deposit
	elif _trade == "forge":
		# Each artisan's own trade (PLAN 7.3): the smith's forge, the
		# carpenter's workbench, the tailor's loom, the alchemist's still, the
		# cook's kitchen.
		var trade: String = world.crafter_trade(p)
		if trade == "":
			trade = "smithing"
		var smithing: int = int(p.skills.get(trade, 0))
		_panel_title("%s - %s %d" % [Data.TRADES[trade]["name"], Data.SKILL_LABELS[trade], smithing])
		for id in Data.RECIPES:
			var recipe: Dictionary = Data.RECIPES[id]
			if str(recipe.get("trade", "smithing")) != trade:
				continue
			# Only what is within reach: up to 10 points above your Smithing
			# (the mines' recipes show up as you get better).
			if int(recipe["skill"]) > smithing + 10:
				continue
			var parts: Array[String] = []
			for need in recipe["needs"]:
				parts.append("%d %s" % [int(recipe["needs"][need]), Data.ITEMS[need]["name"].to_lower()])
			var made: int = int(recipe.get("makes", 1))
			var product: String = Data.ITEMS[id]["name"] if made == 1 else "%s x%d" % [Data.ITEMS[id]["name"], made]
			var line: String = "%s: %s" % [product, ", ".join(parts)]
			if int(recipe["skill"]) > 0:
				line += "  (skill %d)" % int(recipe["skill"])
			_panel_button(line, world.craft.bind(p, id), "item_" + id)
	if _trade != "":
		var wanted: Vector2 = _offer_box.get_combined_minimum_size()
		var width: float = maxf(PANEL_WIDTH, wanted.x) + 14.0
		_offer_scroll.custom_minimum_size = Vector2(width, minf(wanted.y, VIEW.size.y - 40.0))
		_trade_win.reset_size()
		_trade_win.position = Vector2(VIEW.end.x - width - 30.0, VIEW.position.y + 10.0)

	# The side panel: worn gear and the bag, or the list of spells.
	_gear_row.visible = _tab == "inventory"
	_bag_grid.visible = _tab == "inventory"
	_spell_box.visible = _tab == "spells"
	if _tab == "spells":
		var known: Array = world.spells_of(p)
		if known.is_empty():
			var none := Label.new()
			none.text = "A %s knows no spells." % Data.CLASSES[p.class_id]["name"].to_lower()
			_spell_box.add_child(none)
		for id in known:
			var spell: Dictionary = Data.SPELLS[id]
			var line: String = "%s   %d mana" % [spell["name"], Combat.spell_cost(p, spell)]
			if spell.has("sta"):
				# A warrior's technique: its price, and when it is ready (H3).
				# Some cost stamina only (Second Wind, SPELLS S4).
				var hp_pct: int = int(spell.get("hp_pct", 0))
				line = ("%s   %d%% health, %d stamina" % [spell["name"], hp_pct, int(spell["sta"])]) if hp_pct > 0 else ("%s   %d stamina" % [spell["name"], int(spell["sta"])])
				var wait: int = int(p.spell_ready.get(id, 0)) - world.tick
				if wait > 0 and Combat.meets_gate(p, id):
					line += "   (ready in %ds)" % ceili(wait / 20.0)
			# Its gate (SPELLS S0): Magic for mana spells, level for warrior spells.
			if not Combat.meets_gate(p, id):
				line += "   (%s)" % Combat.gate_text(spell)
			elif spell.has("range") and id == _attack_spell(p):
				line += "   - readied"
			var row := Button.new()
			row.text = line
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.focus_mode = Control.FOCUS_NONE
			row.custom_minimum_size = Vector2(292, 30)
			row.pressed.connect(_use_spell.bind(id))
			row.set_meta("hot", {"kind": "spell", "id": id})
			row.gui_input.connect(_on_source_input.bind({"kind": "spell", "id": id}))
			var spell_icon = _art.texture("spell_" + id)
			if spell_icon != null:
				row.icon = spell_icon
				row.add_theme_constant_override("icon_max_width", 22)
			_col_buttons[1].append(row)
			_spell_box.add_child(row)
	else:
		for slot in Data.SLOTS:
			var worn: String = p.equipment.get(slot, "")
			var name_text: String = Data.ITEMS[worn]["name"] if worn != "" else "-"
			_add_slot(_gear_row, "%s: %s" % [slot.capitalize(), name_text], worn, 0, world.unequip.bind(p, slot), true, slot)
		var shown := 0
		for id in p.inventory:
			var item: Dictionary = Data.ITEMS[id]
			var text: String = "%s x%d" % [item["name"], int(p.inventory[id])]
			if _trade == "shop":
				text += "   +%dg" % Combat.sell_price(p, id) if not item.get("no_sell", false) else "   (not bought)"
			_add_slot(_bag_grid, text, id, int(p.inventory[id]), bag_action.bind(p, id), true, "")
			shown += 1
		for i in range(shown, Data.MAX_STACKS):
			_add_slot(_bag_grid, "", "", 0, Callable(), false, "")
	_menu_highlight()


## An item's picture in the bag, a slot or a shop: the icon drawn from its
## gear look (tools/gear_art.py icons) when it has one, else its old icon.
func _item_icon(item_id: String):
	if item_id == "":
		return null
	var item: Dictionary = Data.ITEMS.get(item_id, {})
	var look: String = str(item.get("gear", ""))
	if look != "":
		var tex = _art.texture("gear/icon/%s_%s" % [str(item.get("slot", "")), look])
		if tex != null:
			return tex
	return _art.texture("item_" + item_id)


## The colour of an item's line (docs/GEAR_ART.md 7), shown as a thin frame
## round its slot; clear for none. Sold: none. Crafted: brass. Dropped: the
## colour of the first creature that drops it (a boss's, for boss gear).
## Army gear: its army's. Until items carry "source" (docs/ITEMS.md I2), only
## army gear, known by its "army" key, has a line.
const ARMY_LINE := {"dawn_guard": Color("9fc4ff"), "ember_host": Color("ff8a6a")}
var _lines := {}


func _item_line(item_id: String) -> Color:
	if _lines.has(item_id):
		return _lines[item_id]
	var item: Dictionary = Data.ITEMS.get(item_id, {})
	var source: String = str(item.get("source", "army" if item.has("army") else ""))
	var line := Color(0, 0, 0, 0)
	match source:
		"craft":
			line = BRASS
		"army":
			line = ARMY_LINE.get(str(item.get("army", "")), Color(0, 0, 0, 0))
		"drop":
			for npc in Data.NPCS.values():
				if npc.get("drops", []).any(func(d): return d[0] == item_id) and npc.has("color"):
					line = Color(str(npc["color"]))
					break
	_lines[item_id] = line
	return line


## A slot's box: the plain one, or one framed in the item's line.
var _line_boxes := {}


func _line_box(item_id: String) -> StyleBoxFlat:
	var line: Color = _item_line(item_id) if item_id != "" else Color(0, 0, 0, 0)
	if line.a == 0.0:
		return _slot_box
	if not _line_boxes.has(line):
		var box: StyleBoxFlat = _slot_box.duplicate()
		box.border_color = line
		_line_boxes[line] = box
	return _line_boxes[line]


## One square of the gear row or the bag. Filled squares can be clicked and
## reached with the keyboard menu; empty ones are just frames.
func _add_slot(into: Container, label: String, item_id: String, count: int, action: Callable, live: bool, slot_name: String) -> void:
	var button := Button.new()
	var size: float = GEAR_SLOT if into == _gear_row else SLOT
	button.custom_minimum_size = Vector2(size, size)
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("slot", true)
	button.set_meta("label", label)
	button.tooltip_text = label
	var box: StyleBoxFlat = _line_box(item_id)
	button.set_meta("box", box)
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, box)
	var icon = _item_icon(item_id)
	if icon != null:
		button.icon = icon
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if count > 1:
		var number := Label.new()
		number.text = str(count)
		number.add_theme_font_size_override("font_size", 12)
		number.add_theme_color_override("font_outline_color", Color.BLACK)
		number.add_theme_constant_override("outline_size", 4)
		number.position = Vector2(4, SLOT - 20.0)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(number)
	if slot_name != "":
		var tag := Label.new()
		# One letter each; the amulet takes two, the armour has the A.
		tag.text = "Am" if slot_name == "amulet" else slot_name.substr(0, 1).to_upper()
		tag.add_theme_font_size_override("font_size", 10)
		tag.add_theme_color_override("font_color", BRASS_DIM if item_id == "" else BRASS)
		tag.position = Vector2(4, 1)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(tag)
	if live and item_id != "" and into == _bag_grid:
		button.set_meta("hot", {"kind": "item", "id": item_id})
		button.gui_input.connect(_on_source_input.bind({"kind": "item", "id": item_id}))
	if live and action.is_valid() and (item_id != "" or slot_name != ""):
		button.pressed.connect(action)
		_col_buttons[1].append(button)
	else:
		button.disabled = true
	into.add_child(button)


## One square of the quick-slot bar: its key, and the item or spell on it.
func _add_hot_slot(index: int) -> void:
	var p = world.player
	var entry: Dictionary = p.hotbar[index]
	var button := Button.new()
	button.custom_minimum_size = Vector2(SLOT, SLOT)
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("slot", true)
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, _slot_box)
	var label: String = "Quick slot %d: empty" % ((index + 1) % 10)
	if not entry.is_empty():
		var is_item: bool = entry["kind"] == "item"
		var thing: String = Data.ITEMS[entry["id"]]["name"] if is_item else Data.SPELLS[entry["id"]]["name"]
		label = "Quick slot %d: %s" % [(index + 1) % 10, thing]
		var icon = _item_icon(entry["id"]) if is_item else _art.texture("spell_" + entry["id"])
		if icon != null:
			button.icon = icon
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if is_item:
			var have: int = int(p.inventory.get(entry["id"], 0))
			if have == 0:
				button.modulate = Color(1, 1, 1, 0.35)
			elif have > 1:
				var number := Label.new()
				number.text = str(have)
				number.add_theme_font_size_override("font_size", 12)
				number.add_theme_color_override("font_outline_color", Color.BLACK)
				number.add_theme_constant_override("outline_size", 4)
				number.position = Vector2(4, SLOT - 20.0)
				number.mouse_filter = Control.MOUSE_FILTER_IGNORE
				button.add_child(number)
	button.set_meta("label", label)
	button.tooltip_text = label
	var key := Label.new()
	key.text = str((index + 1) % 10)
	key.add_theme_font_size_override("font_size", 11)
	key.add_theme_color_override("font_color", BRASS)
	key.add_theme_color_override("font_outline_color", Color.BLACK)
	key.add_theme_constant_override("outline_size", 4)
	key.position = Vector2(SLOT - 13.0, 0)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(key)
	button.pressed.connect(_use_hot.bind(index))
	button.gui_input.connect(_on_hot_input.bind(index))
	_hot_buttons.append(button)
	_hot_row.add_child(button)


## Clicking a spell on the Spells tab: a healing spell is cast at once, an
## attack spell becomes the one that clicks and R will use.
func _use_spell(id: String) -> void:
	var p = world.player
	var spell: Dictionary = Data.SPELLS[id]
	if spell.has("range"):
		if not Combat.meets_gate(p, id):
			_say("You need %s to cast %s." % [Combat.gate_text(spell), spell["name"]])
			return
		_chosen_spell = id
		_say("%s readied." % spell["name"])
	else:
		world.try_cast(p, id, _friendly_tile(id))


func _panel_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", BRASS)
	label.add_theme_font_override("font", _serif)
	label.add_theme_font_size_override("font_size", 17)
	_panel_target.add_child(label)


func _panel_button(text: String, action: Callable, icon_name: String = "") -> void:
	var button := Button.new()
	button.text = text
	var icon = null
	if icon_name.begins_with("item_"):
		icon = _item_icon(icon_name.trim_prefix("item_"))
	elif icon_name != "":
		icon = _art.texture(icon_name)
	if icon != null:
		button.icon = icon
		button.add_theme_constant_override("icon_max_width", 24)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	_col_buttons[0].append(button)
	_panel_target.add_child(button)


## The game saves itself (owner, 2026-11-30: never having to save): every
## AUTOSAVE_SECONDS, on changing zone, when the window loses focus and when it
## closes. The whole world is written to a temporary file first and then put
## in place, so a crash mid-write never spoils the save.
func autosave(wait: bool = false) -> void:
	# Never while dead: a save is always of a living character.
	if world == null or (not world.player.alive and not world.player.ghost):
		return
	# The world is copied here, on the main thread (about 30 ms); turning it
	# into text and writing the file (the slow part, 100 ms and more for the
	# whole world) runs on a thread, so play does not stutter. Closing the
	# game or losing focus waits for it.
	# Only the zones changed since the last save (docs/SPEED.md S7c): the
	# rest are already on disk, one file each.
	var state: Dictionary = world.save_state(true)
	state["save_id"] = _save_id
	_finish_save()
	_autosave_left = AUTOSAVE_SECONDS
	if wait:
		if not _write_save(state, save_path):
			_say("Could not save.")
		return
	_save_thread = Thread.new()
	_save_thread.start(_write_save.bind(state, save_path))


## Writes a save through a temporary file put in place afterwards (a crash
## never spoils it). Runs on the save thread; touches nothing of the scene.
func _write_save(state: Dictionary, path: String) -> bool:
	# The zones first, each to its own file (docs/SPEED.md S7c), then the
	# rest of the world: the head names the save they belong to.
	var dir: String = _zones_dir(path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for zone_name in state["zones"]:
		var part: Dictionary = state["zones"][zone_name]
		part["save_id"] = state.get("save_id", "")
		if not _write_file(dir.path_join(str(zone_name) + ".json"), part):
			return false
	var head: Dictionary = state.duplicate()
	head["zones"] = {}
	head["zone_files"] = true
	return _write_file(path, head)


## Writes one file through a temporary one put in place afterwards.
func _write_file(path: String, data: Dictionary) -> bool:
	var tmp: String = path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK


## The folder of zone files beside a save (save.json: save_zones/).
static func _zones_dir(path: String) -> String:
	return path.get_basename() + "_zones"


## A save read back whole: the head, and each zone from its own file when
## the save is kept as a folder (S7c); an older single-file save as it is.
## Zone files of another save (an earlier character) are left out.
func _read_save(path: String):
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.get("zone_files", false):
		return data
	_save_id = str(data.get("save_id", ""))
	var dir: String = _zones_dir(path)
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".json"):
			continue
		var part = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(file)))
		if typeof(part) == TYPE_DICTIONARY and str(part.get("save_id", "")) == _save_id:
			data["zones"][file.get_basename()] = part
	return data


## Removes a save's zone files (F9: a new character).
func _remove_zone_files(path: String) -> void:
	var dir: String = _zones_dir(path)
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(file)))


func _exit_tree() -> void:
	_finish_save()


## Waits for a save in progress, if any, and reports a failure.
func _finish_save() -> void:
	if _save_thread != null and _save_thread.is_started():
		if not _save_thread.wait_to_finish():
			_say("Could not save.")
			# Every zone goes in the next save: nothing is lost (S7c).
			if world != null:
				world.mark_all_changed()
	_save_thread = null


# --- drawing ---------------------------------------------------------------

## Pixel position of an entity, interpolated between tiles while it walks.
func _visual_pos(e) -> Vector2:
	var t := 1.0
	if e.move_delay > 0:
		var elapsed: float = float(world.tick - e.moved_tick) + _acc * World.TICKS_PER_SECOND
		t = clampf(elapsed / float(e.move_delay), 0.0, 1.0)
	return Vector2(e.prev_pos).lerp(Vector2(e.pos), t) * TILE


## The tiles in view, one round them: [x0, y0, x1, y1].
func _view_tiles() -> Array[int]:
	var half: Vector2 = SCREEN * 0.5 / ZOOM
	var c: Vector2 = _camera.position + _camera.offset
	return [floori((c.x - half.x) / TILE) - 1, floori((c.y - half.y) / TILE) - 1,
		floori((c.x + half.x) / TILE) + 1, floori((c.y + half.y) / TILE) + 1]


## Who stands in view, alive or a ghost, back to front.
func _view_actors(x0: int, y0: int, x1: int, y1: int) -> Array:
	var actors: Array = []
	for id in world.entities:
		var e = world.entities[id]
		if (e.alive or e.ghost) and e.pos.x >= x0 and e.pos.x <= x1 and e.pos.y >= y0 and e.pos.y <= y1:
			actors.append(e)
	actors.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	return actors


## The ground layer: tiles and loot, under the glows and everyone.
func _paint_ground(ci: CanvasItem) -> void:
	if world == null:
		return
	var since: int = _prof_start()
	var v: Array[int] = _view_tiles()
	for y in range(v[1], v[3] + 1):
		for x in range(v[0], v[2] + 1):
			_draw_tile(ci, Vector2i(x, y))
	# Props lying flat on the ground (crop beds): under every shadow and body.
	var flat: Dictionary = _props_in_view(v[0], v[1], v[2], v[3], true)
	for r in flat:
		_draw_prop_row(ci, flat, r)
	# Standing props' shadows, with the trees'.
	for at in world.map.props_in(Rect2i(v[0] - _prop_reach().x, v[1], v[2] - v[0] + 1 + 2 * _prop_reach().x, v[3] - v[1] + 1 + _prop_reach().y)):
		var kind: String = world.map.props[at]
		var s = _prop_info(kind).get("shadow", null)
		if bool(Props.KINDS[kind].get("shadow", false)) and s is Array and s.size() == 3:
			_draw_shadow(ci, Vector2(at) * TILE + Vector2(TILE * 0.5, TILE - SHADOW_FEET) + Vector2(float(s[0]), float(s[1])), float(s[2]))
	# Trees' shadows, once all the ground is down (one spills into the next tile).
	for y in range(v[1], v[3] + 1):
		for x in range(v[0], v[2] + 1):
			var t: int = world.map.get_tile(Vector2i(x, y))
			if _tree_is_prop(t) and world.map.in_bounds(Vector2i(x, y)):
				var shade: Array = _tree_shadow(t, Vector2i(x, y))
				_draw_shadow(ci, Vector2(x, y) * TILE + Vector2(TILE * 0.5, TILE - SHADOW_FEET) + shade[0], shade[1])
	for at in world.ground:
		if at.x >= v[0] and at.x <= v[2] and at.y >= v[1] and at.y <= v[3]:
			if not old_world_art:
				_draw_shadow(ci, Vector2(at) * TILE + Vector2(TILE * 0.5, TILE - SHADOW_FEET - 2.0), 9.0)
			_draw_loot(ci, at, world.ground[at])
	if not old_world_art:
		for e in _view_actors(v[0], v[1], v[2], v[3]):
			if e.ghost or e.sailing or (e.hidden and e != world.player):
				continue
			_draw_shadow(ci, _visual_pos(e) + Vector2(TILE * 0.5, TILE - SHADOW_FEET), _shadow_half_width(e))
	_prof_add("_paint_ground", since)


## Shadows on the ground (docs/world-art, the owner's "B with shadows"): a
## soft dark oval under everyone standing in the world and every loot pile,
## centred on the feet line, darkest in the middle and fading to nothing,
## a little to the right of the feet since the light comes from the upper
## left. Ore and herb tiles carry their own in the picture. Only with the
## new world art (F7 shows the older art without them).
const SHADOW_FEET := 4.5
const SHADOW_HALF_HEIGHT := 3.0
const SHADOW_ALPHA := 0.5
const SHADOW_SIDES := 20
const SHADOW_CORE := 0.55
var _shadow_mesh: ArrayMesh


## How wide `e`'s shadow is, from the centre to one side: 0.42 of its drawn
## width (a creature's from line B's index), never under 8.
func _shadow_half_width(e) -> float:
	var width := 20.0
	if e.mounted != "":
		width = 30.0
	elif not World.is_character(e):
		var info: Dictionary = _creature_info(e.template)
		if not info.is_empty():
			var bb: Array = info["bbox"]
			width = float(bb[2]) - float(bb[0])
	return maxf(8.0, width * 0.42)


## One shadow: a unit disc made once (dark centre, clear rim, one mesh)
## stretched to the oval wanted.
func _draw_shadow(ci: CanvasItem, centre: Vector2, half_width: float) -> void:
	if _shadow_mesh == null:
		var verts := PackedVector2Array()
		var colours := PackedColorArray()
		# Dark to SHADOW_CORE of the way out, then fading to the rim.
		var dark := Color(0, 0, 0, SHADOW_ALPHA)
		var core := Color(0, 0, 0, SHADOW_ALPHA * 0.8)
		var clear := Color(0, 0, 0, 0)
		for i in range(SHADOW_SIDES):
			var d0 := Vector2(cos(TAU * i / SHADOW_SIDES), sin(TAU * i / SHADOW_SIDES))
			var d1 := Vector2(cos(TAU * (i + 1) / SHADOW_SIDES), sin(TAU * (i + 1) / SHADOW_SIDES))
			verts.append_array([Vector2.ZERO, d0 * SHADOW_CORE, d1 * SHADOW_CORE,
				d0 * SHADOW_CORE, d0, d1, d0 * SHADOW_CORE, d1, d1 * SHADOW_CORE])
			colours.append_array([dark, core, core, core, clear, clear, core, clear, core])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = colours
		_shadow_mesh = ArrayMesh.new()
		_shadow_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ci.draw_mesh(_shadow_mesh, null, Transform2D(0.0, Vector2(half_width, SHADOW_HALF_HEIGHT), 0.0, centre + Vector2(1.0, 0.0)))


func _draw() -> void:
	if world == null:
		return
	var since: int = _prof_start()
	var v: Array[int] = _view_tiles()
	var x0: int = v[0]
	var y0: int = v[1]
	var x1: int = v[2]
	var y1: int = v[3]

	# Back to front, row by row: a row's trees and standing props, then
	# whoever stands in it.
	var trees: Dictionary = _trees_in_view(x0, y0, x1, y1)
	var props: Dictionary = _props_in_view(x0, y0, x1, y1, false)
	var last_row: int = y1 + maxi(_tree_reach().y, _prop_reach().y)
	var row: int = y0
	for e in _view_actors(x0, y0, x1, y1):
		while row <= e.pos.y:
			_draw_tree_row(trees, row)
			_draw_prop_row(self, props, row)
			row += 1
		_draw_actor(e)
	while row <= last_row:
		_draw_tree_row(trees, row)
		_draw_prop_row(self, props, row)
		row += 1

	# Projectiles: a short streak travelling from the shooter to the target.
	for s in _shots:
		var t: float = 1.0 - s["ttl"] / 0.16
		var head: Vector2 = s["from"].lerp(s["to"], clampf(t + 0.25, 0.0, 1.0))
		draw_line(s["from"].lerp(s["to"], t), head, s["color"], 1.5)

	# Ground about to be struck (frost rain and the like): a pulsing blue
	# patch, brighter as the strike nears.
	for mark in world.marked_ground():
		var mc: Vector2i = mark["centre"]
		var rad: int = int(mark["radius"])
		var area := Rect2(Vector2(mc - Vector2i(rad, rad)) * TILE, Vector2(rad * 2 + 1, rad * 2 + 1) * TILE)
		var glow: float = 0.18 + 0.12 * sin(world.tick * 0.6) + 0.25 * (1.0 - clampf(float(mark["left"]) / 20.0, 0.0, 1.0))
		draw_rect(area, Color(0.55, 0.8, 1.0, glow))
		draw_rect(area, Color(0.75, 0.9, 1.0, 0.9), false, 2.0)
		draw_rect(Rect2(Vector2(mc) * TILE, Vector2(TILE, TILE)), Color(0.85, 0.95, 1.0, 0.5))

	# The Border's crossing, while the event runs here (FACTIONS 7): gold,
	# filled by how far each side has held it.
	if not world.event.is_empty() and str(world.event["kind"]) == "border" and str(world.event["zone"]) == world.map.name:
		var br: Rect2i = World.Events.rect_of(world)
		var zone_rect := Rect2(Vector2(br.position) * TILE, Vector2(br.size) * TILE)
		draw_rect(zone_rect, Color(1.0, 0.82, 0.3, 0.12 + 0.05 * sin(world.tick * 0.2)))
		draw_rect(zone_rect, Color(1.0, 0.82, 0.3, 0.9), false, 3.0)

	# The Relic's mark while it lies in this area: a gold cross.
	if not world.event.is_empty() and str(world.event["kind"]) == "relic" and int(world.event["carrier"]) < 0 and str(world.event["zone"]) == world.map.name:
		var mark := Vector2(int(world.event["at"][0]), int(world.event["at"][1])) * TILE
		var gold := Color(1.0, 0.82, 0.3, 0.75 + 0.25 * sin(world.tick * 0.3))
		draw_line(mark + Vector2(6, 6), mark + Vector2(TILE - 6, TILE - 6), gold, 4.0)
		draw_line(mark + Vector2(TILE - 6, 6), mark + Vector2(6, TILE - 6), gold, 4.0)

	# The older art's tree canopies are drawn last so actors walk behind them
	# (trees drawn as props above have none).
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var top: int = world.map.get_tile(Vector2i(x, y))
			if (top == Tiles.TREE or top == Tiles.PINE) and world.map.in_bounds(Vector2i(x, y)) and not _tree_is_prop(top):
				_draw_canopy(Vector2i(x, y), top == Tiles.PINE)
	_prof_add("_draw", since)



## The quest card (IAO puts it under the minimap; here it sits at the top
## right of the game view, under the console): the quest followed, its
## progress and where to go. The arrow in the view points the way.
func _paint_quest_card(ci: Control) -> void:
	var p = world.player
	if p.ghost:
		var gbox := Rect2(Vector2(VIEW.end.x - 318.0, VIEW.position.y + 10.0), Vector2(306.0, 50.0))
		ci.draw_rect(gbox, Color(0.08, 0.1, 0.16, 0.85))
		ci.draw_rect(gbox, Color("9fc4ff"), false, 1.5)
		ci.draw_string(_serif, gbox.position + Vector2(10, 19), "You are a ghost", HORIZONTAL_ALIGNMENT_LEFT, gbox.size.x - 20, 15, Color("bfe0ff"))
		ci.draw_string(_font, gbox.position + Vector2(10, 39), "Stand beside a priest (the arrow) and right-click them", HORIZONTAL_ALIGNMENT_LEFT, gbox.size.x - 20, 12, PARCHMENT)
		return
	var qid: String = world.tracked_quest(p)
	if qid == "":
		return
	var q: Dictionary = Data.QUESTS[qid]
	var done: bool = world.quest_progress(p, qid) >= int(q["count"]) and q["kind"] != "visit"
	var box := Rect2(Vector2(VIEW.end.x - 318.0, VIEW.position.y + 10.0), Vector2(306.0, 50.0))
	ci.draw_rect(box, Color(INK.r, INK.g, INK.b, 0.82))
	ci.draw_rect(box, BRASS_DIM, false, 1.5)
	var title: String = q["name"]
	if q["kind"] != "visit":
		title += "  %d/%d" % [world.quest_progress(p, qid), int(q["count"])]
	ci.draw_string(_serif, box.position + Vector2(10, 19), title, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20, 15, BRASS)
	var hint: String = "Done: go back to whoever gave it" if done else str(q["hint"])
	ci.draw_string(_font, box.position + Vector2(10, 39), hint, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20, 12, PARCHMENT)


## The harbour master's question, answered with the number keys or Esc.
func _paint_harbour(ci: Control) -> void:
	var ask: Dictionary = world.question()
	var options: Array = ask["options"]
	var box := Rect2(VIEW.get_center() - Vector2(240, 40 + options.size() * 12), Vector2(480, 64 + options.size() * 24))
	ci.draw_rect(box, Color(INK.r, INK.g, INK.b, 0.95))
	ci.draw_rect(box, BRASS, false, 2.0)
	ci.draw_string(_serif, box.position + Vector2(0, 30), "%s: %s" % [ask["speaker"], ask["text"]], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, BRASS)
	for i in range(options.size()):
		var label: String = "%d   %s" % [i + 1, options[i][1]] if options[i][0] != "later" else "Esc   %s" % options[i][1]
		ci.draw_string(_font, box.position + Vector2(40, 58 + i * 24), label, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 80, 15, PARCHMENT)


## Badges for the effects on the character, right-aligned ending at `right`
## (IAO shows them over the health bar): a coloured square with the effect's
## first letter and the seconds left.
func _paint_status_badges(ci: Control, right: Vector2) -> void:
	var p = world.player
	var x: float = right.x
	for effect in p.effects:
		var info: Dictionary = Data.EFFECTS[effect]
		if not info.has("icon"):
			continue
		var secs: int = ceili(float(world.effect_left(p, effect)) / World.TICKS_PER_SECOND)
		var box := Rect2(Vector2(x - 34.0, right.y), Vector2(32.0, 16.0))
		var tint := Color(str(info["icon"]))
		ci.draw_rect(box, tint.darkened(0.55))
		ci.draw_rect(box, tint, false, 1.0)
		ci.draw_string(_font, box.position + Vector2(0, 12), "%s %d" % [str(info["name"]).substr(0, 1), secs], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 11, tint.lightened(0.3))
		x -= 36.0


## A framed bar with its value written on it.
func _paint_bar(ci: Control, at: Vector2, size: Vector2, value: int, full: int, colour: Color, label: String) -> void:
	var slot := Rect2(at, size)
	ci.draw_rect(slot, Color(0.03, 0.028, 0.025))
	var share: float = clampf(float(value) / float(maxi(full, 1)), 0.0, 1.0)
	ci.draw_rect(Rect2(at, Vector2(size.x * share, size.y)), colour.darkened(0.15))
	ci.draw_rect(Rect2(at, Vector2(size.x * share, size.y * 0.42)), colour.lightened(0.12))
	ci.draw_rect(slot, BRASS_DIM, false, 1.0)
	if label != "":
		var text: String = "%s  %d / %d" % [label, value, full]
		var base: Vector2 = at + Vector2(0, size.y * 0.5 + 4.5)
		ci.draw_string_outline(_font, base, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, 4, Color.BLACK)
		ci.draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, PARCHMENT)


## A picture of the map, one pixel per tile, showing only what the character
## has seen. It is redrawn whenever more of the map becomes known.
func _minimap_texture():
	return _map_texture(world.map)


## The same picture for any map (the map screen shows other areas and floors).
## A tile's colour on the minimap and the map: the average of its new
## picture (trees and herbs: their ground's), a little brighter to read at
## one pixel a tile; the older flat colours with the older art (F7).
var _mini_colours := {}


func _mini_colour(tile: int) -> Color:
	if old_world_art or not WORLD_TILES.has(tile):
		var base: Color = TILE_COLORS.get(tile, Color("4f8a3c"))
		return base.darkened(0.2) if tile == Tiles.FLOOR else base.darkened(0.35)
	if not _mini_colours.has(tile):
		var source: int = Tiles.GRASS if tile in [Tiles.TREE, Tiles.HERB] else (Tiles.SNOW if tile == Tiles.PINE else tile)
		var pics: Array = _world_tile_set(source) if not _world_tiles.has(source) else _world_tiles[source]
		var colour: Color = TILE_COLORS.get(tile, Color("4f8a3c")).darkened(0.35)
		if not pics.is_empty():
			var img: Image = pics[0].get_image()
			img.convert(Image.FORMAT_RGBA8)
			var sum := Color(0, 0, 0, 0)
			var n := 0
			for py in range(0, img.get_height(), 2):
				for px in range(0, img.get_width(), 2):
					var c: Color = img.get_pixel(px, py)
					if c.a > 0.5:
						sum += c
						n += 1
			if n > 0:
				colour = Color(minf(1.0, sum.r / n * 1.25), minf(1.0, sum.g / n * 1.25), minf(1.0, sum.b / n * 1.25))
		_mini_colours[tile] = colour
	return _mini_colours[tile]


func _map_texture(m):
	var seen: PackedByteArray = world.explored.get(m.name, PackedByteArray())
	var known: int = seen.count(1)
	if _mini.has(m.name) and _mini_seen.get(m.name, -1) == known:
		return _mini[m.name]
	var image := Image.create(m.width, m.height, false, Image.FORMAT_RGB8)
	for y in range(m.height):
		for x in range(m.width):
			if seen.size() != m.width * m.height or seen[y * m.width + x] == 0:
				continue
			var tile: int = m.get_tile(Vector2i(x, y))
			image.set_pixel(x, y, _mini_colour(tile))
	if _mini.has(m.name):
		_mini[m.name].update(image)
	else:
		_mini[m.name] = ImageTexture.create_from_image(image)
	_mini_seen[m.name] = known
	return _mini[m.name]


## The map screen (key N): three tabs over the game view.
##   World: the grid of areas; visited ones in full, their unvisited
##     neighbours as "?", a cursor to look at any of them.
##   Area: one area (the current one, or the one picked on the World tab):
##     explored tiles, you, edges with where they lead, people, entrances.
##   Dungeon: the floors of a known dungeon, with the chosen floor drawn.
## Tab and Shift+Tab switch tabs; arrows move the cursor or pick the floor;
## Enter on the World tab opens that area; N or Esc closes.
func open_map(tab: String) -> void:
	if _map_open and _map_tab == tab:
		_map_open = false
		return
	_map_open = true
	_map_tab = tab
	_map_area = world.map.name if world.map.kind == "area" else _area_of(world.map)
	_map_land = str(index_area(_map_area).get("landmass", ""))
	_map_cursor = _area_grid(_map_area)
	if world.map.kind == "floor":
		_map_dungeon = world.map.dungeon
		_map_floor = world.map.floor - 1
	elif _map_dungeon == "" or not known_dungeons().has(_map_dungeon):
		var known: Array = known_dungeons()
		_map_dungeon = known[0] if known.size() > 0 else ""
		_map_floor = 0


func _map_key(code: int, shift: bool) -> void:
	match code:
		KEY_N, KEY_ESCAPE:
			_map_open = false
		KEY_TAB:
			var i: int = MAP_TABS.find(_map_tab)
			_map_tab = MAP_TABS[(i + (MAP_TABS.size() - 1 if shift else 1)) % MAP_TABS.size()]
		KEY_UP, KEY_W, KEY_DOWN, KEY_S, KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
			var d := Vector2i.ZERO
			match code:
				KEY_UP, KEY_W: d = Vector2i(0, -1)
				KEY_DOWN, KEY_S: d = Vector2i(0, 1)
				KEY_LEFT, KEY_A: d = Vector2i(-1, 0)
				_: d = Vector2i(1, 0)
			if _map_tab == "world":
				var grid: Array = land_grid()
				_map_cursor = Vector2i(clampi(_map_cursor.x + d.x, 0, int(grid[0]) - 1), clampi(_map_cursor.y + d.y, 0, int(grid[1]) - 1))
			elif _map_tab == "dungeon":
				var known: Array = known_dungeons()
				if d.x != 0 and known.size() > 0:
					_map_dungeon = known[(known.find(_map_dungeon) + d.x + known.size()) % known.size()]
					_map_floor = 0
				elif d.y != 0:
					_map_floor = clampi(_map_floor + d.y, 0, maxi(0, dungeon_floors(_map_dungeon).size() - 1))
		KEY_PAGEUP, KEY_PAGEDOWN:
			# Switch landmass on the World tab, among those set foot on.
			var lands: Array = known_lands()
			if _map_tab == "world" and lands.size() > 1:
				var i: int = lands.find(_map_land)
				_map_land = lands[(i + (1 if code == KEY_PAGEDOWN else lands.size() - 1)) % lands.size()]
				_map_cursor = Vector2i.ZERO
				for a in world_index.get("areas", []):
					if a["landmass"] == _map_land and world.visited.has(a["id"]):
						_map_cursor = _area_grid(str(a["id"]))
		KEY_ENTER, KEY_KP_ENTER:
			if _map_tab == "world":
				var id: String = area_at(_map_cursor)
				var land: String = _city_land_of(id)
				if land != "" and not shift and known_lands().has(land):
					# A city's moor: Enter opens the city (owner's sheet, 5).
					_map_land = land
					var here: String = world.map.name if world.map.kind == "area" else _area_of(world.map)
					_map_cursor = _area_grid(here) if str(index_area(here).get("landmass", "")) == land else _area_grid(str(WorldSpec.AREAS[id]["city"].values()[0]))
				elif id != "" and world.visited.has(id):
					_map_area = id
					_map_tab = "area"


## Any district of city landmass `land`, for its side and name.
func index_area_map(land: String):
	for id in WorldSpec.AREAS:
		if str(WorldSpec.AREAS[id].get("landmass", "")) == land and world.zones.has(id):
			return world.zones[id]["map"]
	return world.map


## Who you find in a district, for the city view: "Bank · Shop · Temple".
func _district_folk(id: String) -> String:
	var names: Array[String] = []
	for f in WorldSpec.AREAS.get(id, {}).get("folk", []):
		if Data.NPCS.get(f, {}).has("side"):
			continue
		var n: String = str(Data.NPCS.get(f, {}).get("name", f))
		if not names.has(n):
			names.append(n)
	if WorldSpec.AREAS.get(id, {}).has("docks"):
		names.append("dock")
	return " · ".join(names)


## `text` (words joined by " · ") cut into lines no wider than `width`.
func _wrap_words(text: String, width: float, size: int) -> Array[String]:
	var lines: Array[String] = []
	var line := ""
	for word in text.split(" · "):
		var tried: String = word if line == "" else line + " · " + word
		if line != "" and _font.get_string_size(tried, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			lines.append(line)
			line = word
		else:
			line = tried
	if line != "":
		lines.append(line)
	return lines


## The city landmass whose gates stand on area `id` (its moor), or "".
func _city_land_of(id: String) -> String:
	var gates: Dictionary = WorldSpec.AREAS.get(id, {}).get("city", {})
	for side in gates:
		return str(WorldSpec.AREAS.get(gates[side], {}).get("landmass", ""))
	return ""


## Areas listed in maps/world.json, by id.
func index_area(id: String) -> Dictionary:
	for a in world_index.get("areas", []):
		if a["id"] == id:
			return a
	return {}


## The grid of the landmass the World tab shows.
func land_grid() -> Array:
	return world_index.get("landmasses", {}).get(_map_land, {}).get("grid", [1, 1])


## Landmasses with at least one visited area, in the index's order.
func known_lands() -> Array:
	var lands: Array = []
	for land in world_index.get("landmasses", {}):
		for a in world_index.get("areas", []):
			if a["landmass"] == land and world.visited.has(a["id"]) and not lands.has(land):
				lands.append(land)
	return lands


## The area at a cell of the World tab's landmass.
func area_at(cell: Vector2i) -> String:
	for a in world_index.get("areas", []):
		if a["landmass"] == _map_land and int(a["grid"][0]) == cell.x and int(a["grid"][1]) == cell.y:
			return str(a["id"])
	return ""


func _area_grid(id: String) -> Vector2i:
	var a: Dictionary = index_area(id)
	return Vector2i(int(a["grid"][0]), int(a["grid"][1])) if not a.is_empty() else Vector2i.ZERO


## The area a dungeon floor is entered from.
func _area_of(m) -> String:
	for d in world_index.get("dungeons", []):
		if d["id"] == m.dungeon:
			return str(d["entrance"])
	return world.start_zone


func dungeon_floors(id: String) -> Array:
	for d in world_index.get("dungeons", []):
		if d["id"] == id:
			return d["floors"]
	return []


## Dungeons the character knows of: a floor visited, or the entrance seen.
func known_dungeons() -> Array:
	var known: Array = []
	for d in world_index.get("dungeons", []):
		var found := false
		for f in d["floors"]:
			if world.visited.has(f):
				found = true
		var area = world.zones[d["entrance"]]["map"] if world.zones.has(d["entrance"]) else null
		if area != null and not found:
			for at in area.exits:
				if area.exits[at]["kind"] == "entrance" and seen_on(area, at):
					found = true
		if found:
			known.append(str(d["id"]))
	return known


## Whether the character has seen tile `at` of map `m` (any map, not only the current one).
func seen_on(m, at: Vector2i) -> bool:
	var flags: PackedByteArray = world.explored.get(m.name, PackedByteArray())
	return flags.size() == m.width * m.height and m.in_bounds(at) and flags[at.y * m.width + at.x] == 1


func seen_share(m) -> float:
	var flags: PackedByteArray = world.explored.get(m.name, PackedByteArray())
	return float(flags.count(1)) / float(maxi(1, m.width * m.height))


## Which areas the World tab shows: visited ones, and "?" for the unvisited
## neighbours of visited ones. Returns id -> "visited" or "unknown".
func world_cells() -> Dictionary:
	var cells := {}
	for a in world_index.get("areas", []):
		if a["landmass"] == _map_land and world.visited.has(a["id"]):
			cells[str(a["id"])] = "visited"
	for id in cells.keys():
		var g: Vector2i = _area_grid(id)
		for d in World.DIRS:
			var other: String = area_at(g + d)
			if other != "" and not cells.has(other):
				cells[other] = "unknown"
	return cells


func _paint_map(ci: Control) -> void:
	var window := Rect2(VIEW.position + Vector2(70, 26), VIEW.size - Vector2(140, 110))
	ci.draw_rect(window, INK)
	ci.draw_rect(window, BRASS_DIM, false, 2.0)
	# Tab strip.
	var tab_w: float = 130.0
	var x0: float = window.position.x + (window.size.x - tab_w * MAP_TABS.size()) * 0.5
	for i in range(MAP_TABS.size()):
		var t: String = MAP_TABS[i]
		var r := Rect2(Vector2(x0 + i * tab_w, window.position.y + 8.0), Vector2(tab_w - 8.0, 24.0))
		var on: bool = t == _map_tab
		ci.draw_rect(r, BRASS_DIM.darkened(0.3) if on else Color(0.05, 0.045, 0.04))
		ci.draw_rect(r, BRASS if on else BRASS_DIM, false, 1.0)
		ci.draw_string(_serif, r.position + Vector2(0, 17), t.capitalize(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, BRASS if on else PARCHMENT)
	var inner := Rect2(window.position + Vector2(16, 44), window.size - Vector2(32, 92))
	var legend := ""
	match _map_tab:
		"world":
			legend = _paint_world_tab(ci, inner)
		"dungeon":
			legend = _paint_dungeon_tab(ci, inner)
		_:
			var m = world.zones[_map_area]["map"] if world.zones.has(_map_area) else world.map
			legend = _paint_area_tab(ci, inner, m)
	ci.draw_string(_font, Vector2(window.position.x, window.end.y - 30.0), legend, HORIZONTAL_ALIGNMENT_CENTER, window.size.x, 12, PARCHMENT)
	ci.draw_string(_font, Vector2(window.position.x, window.end.y - 12.0), "Tab: next tab   Arrows: move   Enter: open   N or Esc: close",
		HORIZONTAL_ALIGNMENT_CENTER, window.size.x, 11, BRASS_DIM.lightened(0.3))


func _paint_world_tab(ci: Control, inner: Rect2) -> String:
	var land_title: String = str(world_index.get("landmasses", {}).get(_map_land, {}).get("title", ""))
	var more: String = "   (PgUp/PgDn: other lands)" if known_lands().size() > 1 else ""
	var in_city: bool = _map_land.begins_with("city_")
	if in_city:
		land_title += ", the city   (safe)" if _city_safe_for_you(index_area_map(_map_land)) else ", the city   (enemy town)"
	ci.draw_string(_serif, Vector2(inner.position.x, inner.position.y + 14), land_title.substr(0, 1).to_upper() + land_title.substr(1) + more,
		HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 17, BRASS)
	inner = Rect2(inner.position + Vector2(0, 24), inner.size - Vector2(0, 24))
	var grid: Array = land_grid()
	var cols: int = int(grid[0])
	var rows: int = int(grid[1])
	var cell := Vector2(floorf(inner.size.x / cols), floorf(minf(inner.size.y / rows, inner.size.x / cols * 0.62)))
	var origin: Vector2 = inner.get_center() - Vector2(cols, rows) * cell * 0.5
	var cells: Dictionary = world_cells()
	var here: String = world.map.name if world.map.kind == "area" else _area_of(world.map)
	var home: String = world.player.home_zone if world.player.home_zone != "" else world.start_zone
	var boxes := {}
	for id in cells:
		var g: Vector2i = _area_grid(id)
		boxes[id] = Rect2(origin + Vector2(g) * cell + Vector2(10, 10), cell - Vector2(20, 20))
	if in_city:
		# The city wall round its districts, and its gates on the outer walls.
		var wall := Rect2(origin + Vector2(2, 2), Vector2(cols, rows) * cell - Vector2(4, 4))
		ci.draw_rect(wall, Color("5c5a62"), false, 5.0)
		var moor: String = _city_moor(_map_land)
		for id in WorldSpec.AREAS.get(moor, {}).get("city", {}).values():
			var gc: Rect2 = Rect2(origin + Vector2(_area_grid(str(id))) * cell, cell)
			var side: String = _gate_side(moor, str(id))
			var gate_at: Vector2 = {"north": Vector2(gc.get_center().x, wall.position.y), "south": Vector2(gc.get_center().x, wall.end.y),
				"west": Vector2(wall.position.x, gc.get_center().y), "east": Vector2(wall.end.x, gc.get_center().y)}.get(side, gc.get_center())
			_paint_gate_mark(ci, gate_at + Vector2(0, 4), 0.9)
	# Roads between neighbouring cells first, under the boxes.
	for id in cells:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: String = area_at(_area_grid(id) + d)
			if boxes.has(other):
				ci.draw_line(boxes[id].get_center(), boxes[other].get_center(), BRASS_DIM, 3.0)
	for id in cells:
		var a: Dictionary = index_area(id)
		var r: Rect2 = boxes[id]
		var known: bool = cells[id] == "visited"
		ci.draw_rect(r, Color(0.09, 0.08, 0.06) if known else Color(0.04, 0.036, 0.03))
		ci.draw_rect(r, BRASS_DIM, false, 1.5)
		if not known:
			ci.draw_string(_serif, r.position + Vector2(0, r.size.y * 0.5 + 8), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, BRASS_DIM)
			continue
		var lv := Vector2i(int(a["levels"][0]), int(a["levels"][1]))
		var title: String = str(a["title"]) + (" *" if str(a["town"]) != "" else "")
		var city_land: String = _city_land_of(id)
		if in_city:
			# A district: its short name, who you find there, safe.
			var there = world.zones[id]["map"]
			ci.draw_string(_serif, r.position + Vector2(0, 22), _short_place(there), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, BRASS)
			var folk_lines: Array[String] = _wrap_words(_district_folk(id), r.size.x - 12.0, 11)
			for k in range(mini(2, folk_lines.size())):
				ci.draw_string(_font, r.position + Vector2(0, 40 + k * 15), folk_lines[k], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, PARCHMENT)
		elif city_land != "":
			# A city's moor: the city's name, a small wall mark, the moor.
			var city_title: String = str(world_index.get("landmasses", {}).get(city_land, {}).get("title", ""))
			ci.draw_string(_serif, r.position + Vector2(0, 22), city_title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, BRASS)
			var tw: float = _serif.get_string_size(city_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var mark := Rect2(Vector2(r.get_center().x + tw * 0.5 + 5.0, r.position.y + 11.0), Vector2(18, 10))
			ci.draw_rect(mark, Color("5c5a62"))
			ci.draw_rect(mark, Color.BLACK, false, 1.0)
			ci.draw_line(mark.position + Vector2(9, 0), mark.position + Vector2(9, 10), Color("3c3a40"), 1.0)
			ci.draw_string(_font, r.position + Vector2(0, 40), "the moor %d-%d" % [lv.x, lv.y], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, band_colour(lv))
		else:
			ci.draw_string(_serif, r.position + Vector2(0, 22), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, BRASS)
			ci.draw_string(_font, r.position + Vector2(0, 40), "levels %d-%d" % [lv.x, lv.y], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, band_colour(lv))
		var marks: Array[String] = []
		if str(a["dungeon"]) != "" and known_dungeons().has(str(a["dungeon"])):
			marks.append("v dungeon")
		if a.get("harbour", false):
			marks.append("harbour")
		if id == home:
			marks.append("home")
		if id == here:
			marks.push_front("@ you")
		if marks.size() > 0:
			var marks_y: float = minf(57.0, r.size.y - 6.0)
			if in_city:
				marks_y = minf(74.0, r.size.y - 6.0)
			ci.draw_string(_font, r.position + Vector2(0, marks_y), "  ".join(marks), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11,
				Color.WHITE if id == here else PARCHMENT)
	# Cursor.
	var cur := Rect2(origin + Vector2(_map_cursor) * cell + Vector2(4, 4), cell - Vector2(8, 8))
	ci.draw_rect(cur, Color.WHITE, false, 2.0)
	var picked: String = area_at(_map_cursor)
	if picked == "" or not cells.has(picked):
		return "Cursor: unexplored land.    @ you   * town   v dungeon   ? not yet visited"
	if cells[picked] == "unknown":
		return "Cursor: a place you have not been to yet. A way leads there from next door."
	var info: Dictionary = index_area(picked)
	var m = world.zones[picked]["map"]
	if _city_land_of(picked) != "" and not in_city and known_lands().has(_city_land_of(picked)):
		return "Cursor: %s, around the city of %s, levels %d-%d    (Enter: the city   Shift+Enter: the moor)" % [info["title"],
			str(world_index.get("landmasses", {}).get(_city_land_of(picked), {}).get("title", "")), int(info["levels"][0]), int(info["levels"][1])]
	var parts: Array[String] = ["%s, levels %d-%d" % [info["title"], int(info["levels"][0]), int(info["levels"][1])], "%d%% explored" % int(round(seen_share(m) * 100.0))]
	if in_city:
		parts[0] = "%s, %s (%s)" % [_city_name(m), _short_place(m), "safe" if _city_safe_for_you(m) else "enemy town"]
	if str(info["town"]) != "":
		parts.append("town of %s" % info["town"])
	if str(info["dungeon"]) != "" and known_dungeons().has(str(info["dungeon"])):
		parts.append(_dungeon_title(str(info["dungeon"])))
	return "Cursor: " + "  ·  ".join(parts) + "    (Enter: open)"


func _dungeon_title(id: String) -> String:
	for d in world_index.get("dungeons", []):
		if d["id"] == id:
			var t: String = str(d["title"])
			return t.substr(0, 1).to_upper() + t.substr(1)
	return id


## One map drawn to fit `inner`: explored tiles, the edges with where they
## lead, entrances and stairs, people, and you when you are on it.
func _paint_area_tab(ci: Control, inner: Rect2, m) -> String:
	var title: String = _place(m)
	var head: String = "%s   levels %d-%d" % [title, m.levels.x, m.levels.y]
	if _is_district(m):
		head = "%s, %s   (%s)" % [_city_name(m), _short_place(m), "safe" if _city_safe_for_you(m) else "enemy town"]
	ci.draw_string(_serif, Vector2(inner.position.x, inner.position.y + 14), head,
		HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 17, BRASS)
	var area := Rect2(inner.position + Vector2(0, 24), inner.size - Vector2(0, 24))
	var scale: float = floorf(minf(area.size.x / m.width, area.size.y / m.height))
	var drawn := Rect2(area.get_center() - Vector2(m.width, m.height) * scale * 0.5, Vector2(m.width, m.height) * scale)
	ci.draw_rect(drawn, Color(0.02, 0.018, 0.016))
	ci.draw_texture_rect(_map_texture(m), drawn, false)
	ci.draw_rect(drawn, BRASS_DIM, false, 1.0)
	var sides := {}
	var city_gates: Array[Vector2] = []
	var city_title := ""
	for at in m.exits:
		var e: Dictionary = m.exits[at]
		var spot: Vector2 = drawn.position + (Vector2(at) + Vector2(0.5, 0.5)) * scale
		var to = world.zones[e["to"]]["map"] if world.zones.has(e["to"]) else null
		if e.get("kind", "gate") == "gate":
			ci.draw_rect(Rect2(drawn.position + Vector2(at) * scale, Vector2(scale, scale)), BRASS)
			sides[edge_side(m, at)] = e["to"]
		elif e["kind"] == "city":
			# A city gate (owner's districts sheet, 4): a gate mark, and its
			# name outside the wall on its own side.
			_paint_gate_mark(ci, spot, 1.0)
			if to == null:
				continue
			if _is_district(to):
				city_gates.append(spot)
				city_title = _city_name(to).to_upper()
				var side: String = _gate_side(m.name, to.name)
				var name_text: String = "%s gate" % _bare(_short_place(to))
				var off: Vector2 = {"north": Vector2(0, -12), "south": Vector2(0, 22), "west": Vector2(-6, 20), "east": Vector2(6, 20)}.get(side, Vector2(12, 5))
				var align := HORIZONTAL_ALIGNMENT_CENTER
				var box_x: float = spot.x + off.x - 100.0
				if side == "west":
					align = HORIZONTAL_ALIGNMENT_RIGHT
					box_x = spot.x + off.x - 200.0
				elif side == "east":
					align = HORIZONTAL_ALIGNMENT_LEFT
					box_x = spot.x + off.x
				ci.draw_string_outline(_font, Vector2(box_x, spot.y + off.y), name_text, align, 200, 12, 4, Color.BLACK)
				ci.draw_string(_font, Vector2(box_x, spot.y + off.y), name_text, align, 200, 12, _label_colour(to))
			else:
				var out_text: String = "gate to %s" % _place(to)
				ci.draw_string_outline(_font, spot + Vector2(11, 5), out_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
				ci.draw_string(_font, spot + Vector2(11, 5), out_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, BRASS)
		elif seen_on(m, at):
			ci.draw_rect(Rect2(spot - Vector2(5, 5), Vector2(10, 10)), BRASS)
			var verb: String = {"up": "up to ", "path": "path to ", "dock": "dock to "}.get(str(e["kind"]), "down to ")
			var leads: String = verb + (_place(to) if to != null else "?")
			ci.draw_string_outline(_font, spot + Vector2(9, 5), leads, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
			ci.draw_string(_font, spot + Vector2(9, 5), leads, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, BRASS)
	if city_gates.size() >= 2:
		# The walled city seen from its moor, named in its middle.
		var mid := Vector2.ZERO
		for g in city_gates:
			mid += g
		mid /= city_gates.size()
		ci.draw_string_outline(_serif, mid + Vector2(-100, -4), city_title, HORIZONTAL_ALIGNMENT_CENTER, 200, 11, 4, Color.BLACK)
		ci.draw_string(_serif, mid + Vector2(-100, -4), city_title, HORIZONTAL_ALIGNMENT_CENTER, 200, 11, BRASS)
	# One label per open edge, in the middle of that side (lower when a
	# walled city stands in the middle).
	var side_drop: float = drawn.size.y * 0.3 if city_gates.size() >= 2 else 0.0
	for side in sides:
		var there = world.zones[sides[side]]["map"] if world.zones.has(sides[side]) else null
		if there == null:
			continue
		var text: String = _label_of(there)
		var pos: Vector2
		var align := HORIZONTAL_ALIGNMENT_CENTER
		match side:
			"north": pos = Vector2(drawn.position.x, drawn.position.y + 16)
			"south": pos = Vector2(drawn.position.x, drawn.end.y - 8)
			"west":
				pos = Vector2(drawn.position.x + 6, drawn.get_center().y - 10 + side_drop)
				align = HORIZONTAL_ALIGNMENT_LEFT
			_:
				pos = Vector2(drawn.position.x, drawn.get_center().y - 10 + side_drop)
				align = HORIZONTAL_ALIGNMENT_RIGHT
		ci.draw_string_outline(_font, pos, text, align, drawn.size.x - 6, 13, 4, Color.BLACK)
		ci.draw_string(_font, pos, text, align, drawn.size.x - 6, 13, _label_colour(there))
	if m == world.map:
		for id in world.entities:
			var e = world.entities[id]
			if e.kind == "npc" and not e.hostile and e.alive and world.is_explored(e.pos):
				var spot: Vector2 = drawn.position + (Vector2(e.pos) + Vector2(0.5, 0.5)) * scale
				ci.draw_rect(Rect2(spot - Vector2(3, 3), Vector2(6, 6)), Color("7fc4ff"))
				ci.draw_string_outline(_font, spot + Vector2(6, -3), e.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
				ci.draw_string(_font, spot + Vector2(6, -3), e.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("bfe6ff"))
		var qid: String = world.tracked_quest(world.player)
		var goal: Dictionary = world.quest_goal(world.player, qid) if qid != "" else {}
		if not goal.is_empty() and goal["zone"] == m.name:
			# The tracked quest's goal on this map (owner's sheet, 6).
			var g: Vector2 = drawn.position + (Vector2(goal["pos"]) + Vector2(0.5, 0.5)) * scale
			ci.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -8), g + Vector2(7, 0), g + Vector2(0, 8), g + Vector2(-7, 0)]), Color.BLACK)
			ci.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -5), g + Vector2(4.5, 0), g + Vector2(0, 5), g + Vector2(-4.5, 0)]), Color("ffd24d"))
		var here: Vector2 = drawn.position + (Vector2(world.player.pos) + Vector2(0.5, 0.5)) * scale
		ci.draw_circle(here, 5.0, Color.BLACK)
		ci.draw_circle(here, 3.5, Color.WHITE)
	return "%d%% of this map seen.   White dot: you.   Brass edges: ways to the next area.   Blue: people." % int(round(seen_share(m) * 100.0))


## A city gate's mark on a map: a small grey gatehouse with a dark arch.
func _paint_gate_mark(ci: CanvasItem, at: Vector2, s: float) -> void:
	var w: float = 9.0 * s
	var h: float = 10.0 * s
	ci.draw_rect(Rect2(at - Vector2(w + 1, h + 1), Vector2(w * 2 + 2, h * 1.4 + 2)), Color.BLACK)
	ci.draw_rect(Rect2(at - Vector2(w, h), Vector2(w * 2, h * 1.4)), Color("5c5a62"))
	ci.draw_circle(at + Vector2(0, -h * 0.05), w * 0.55, Color("140f0c"))
	ci.draw_rect(Rect2(at + Vector2(-w * 0.55, -h * 0.05), Vector2(w * 1.1, h * 0.45)), Color("140f0c"))


func _paint_dungeon_tab(ci: Control, inner: Rect2) -> String:
	var known: Array = known_dungeons()
	if _map_dungeon == "" or not known.has(_map_dungeon):
		ci.draw_string(_serif, inner.get_center(), "You have not found a dungeon yet.", HORIZONTAL_ALIGNMENT_CENTER, -1, 16, PARCHMENT)
		return "Dungeons appear here once you have seen their entrance."
	var floors: Array = dungeon_floors(_map_dungeon)
	ci.draw_string(_serif, Vector2(inner.position.x, inner.position.y + 14), "%s   (%d of %d known; Left/Right: other dungeons)" % [_dungeon_title(_map_dungeon), known.find(_map_dungeon) + 1, known.size()],
		HORIZONTAL_ALIGNMENT_LEFT, inner.size.x, 17, BRASS)
	var list_x: float = inner.position.x
	for i in range(floors.size()):
		var f = world.zones[floors[i]]["map"]
		var reached: bool = world.visited.has(f.name)
		var y: float = inner.position.y + 50.0 + i * 26.0
		var line: String = "Floor %d   %d-%d   %s" % [i + 1, f.levels.x, f.levels.y, ("explored %d%%" % int(round(seen_share(f) * 100.0))) if reached else "not reached"]
		if world.map == f:
			line += "   <- you"
		if i == _map_floor:
			ci.draw_rect(Rect2(Vector2(list_x - 4, y - 16), Vector2(270, 22)), BRASS_DIM.darkened(0.3))
		ci.draw_string(_font, Vector2(list_x, y), line, HORIZONTAL_ALIGNMENT_LEFT, 270, 13, band_colour(f.levels) if reached else PARCHMENT.darkened(0.3))
	var chosen = world.zones[floors[_map_floor]]["map"]
	var box := Rect2(inner.position + Vector2(290, 30), inner.size - Vector2(290, 30))
	if world.visited.has(chosen.name):
		_paint_area_tab(ci, box, chosen)
	else:
		ci.draw_string(_font, box.get_center(), "Not reached yet.", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, PARCHMENT)
	return "Up/Down: choose a floor.   Floors you have not reached are listed but not drawn."


## Everything on the interface that is drawn rather than clicked: the minimap
## and place name, and on the side panel the name, level, gold, bars and stats.
func _paint_chrome(ci: Control) -> void:
	if world == null:
		return
	var p = world.player
	var m = world.map
	var x: float = VIEW.size.x + 12.0
	var w: float = SIDE_W - 24.0
	ci.draw_string(_serif, Vector2(x, 28.0), p.display_name, HORIZONTAL_ALIGNMENT_CENTER, w, 20, BRASS)
	ci.draw_string(_font, Vector2(x, 46.0), "Level %d %s %s" % [p.level, Data.RACES[p.race_id]["name"], Data.CLASSES[p.class_id]["name"]],
		HORIZONTAL_ALIGNMENT_CENTER, w, 12, PARCHMENT)
	_paint_bar(ci, Vector2(x, 52.0), Vector2(w, 14.0), p.xp, Combat.xp_for_level(p.level), BAR_XP, "Experience")
	if _tab == "inventory":
		ci.draw_string(_serif, Vector2(x, 124.0), "Worn", HORIZONTAL_ALIGNMENT_LEFT, w, 14, BRASS_DIM.lightened(0.3))
		ci.draw_string(_serif, Vector2(x, 204.0), "Bag  %d / %d" % [p.inventory.size(), Data.MAX_STACKS], HORIZONTAL_ALIGNMENT_LEFT, w, 14, BRASS_DIM.lightened(0.3))
	ci.draw_string(_serif, Vector2(x, 446.0), "Gold  %d" % p.gold, HORIZONTAL_ALIGNMENT_LEFT, w, 17, BRASS)
	_paint_status_badges(ci, Vector2(x + w, 432.0))
	_paint_bar(ci, Vector2(x, 456.0), Vector2(w, 18.0), p.hp, p.max_hp, BAR_HEALTH, "Health")
	if p.max_mana > 0:
		_paint_bar(ci, Vector2(x, 478.0), Vector2(w, 18.0), p.mana, p.max_mana, BAR_MANA, "Mana")
	_paint_bar(ci, Vector2(x, 500.0 if p.max_mana > 0 else 478.0), Vector2(w, 18.0), p.sta, p.max_sta, BAR_STAMINA, "Stamina")

	# Bottom block, left: where you are and the main fighting numbers.
	var body: Vector2i = Combat.body_defense(p)
	var left: Array[String] = [
		"x %d   y %d" % [p.pos.x, p.pos.y],
		"Hit  %d-%d" % [Combat.attack_min(p), Combat.attack_max(p)],
		"Armor  %d-%d" % [body.x, body.y],
		"Attack  %d" % int(Combat.attack_power(p)),
		"Evasion  %d" % int(Combat.evasion_power(p)),
	]
	var place_text: String = "%s · %s" % [_city_name(m), _bare(_short_place(m))] if _is_district(m) else _place(m)
	var place_size := 13
	while place_size > 9 and _serif.get_string_size(place_text, HORIZONTAL_ALIGNMENT_LEFT, -1, place_size).x > 112.0:
		place_size -= 1
	ci.draw_string(_serif, Vector2(x, 600.0), place_text, HORIZONTAL_ALIGNMENT_LEFT, 112, place_size, BRASS)
	for i in range(left.size()):
		ci.draw_string(_font, Vector2(x, 620.0 + i * 18.0), left[i], HORIZONTAL_ALIGNMENT_LEFT, 112, 12, PARCHMENT)

	# Bottom block, right: the place line and the minimap.
	var box := Rect2(VIEW.size.x + SIDE_W - 190.0, 604.0, 178.0, 108.0)
	var colour: Color = BAND_BELOW if (m.town != "" and m.is_safe(p.pos)) else band_colour(m.levels)
	ci.draw_string_outline(_font, Vector2(box.position.x, 597.0), zone_title(), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 11, 3, Color.BLACK)
	ci.draw_string(_font, Vector2(box.position.x, 597.0), zone_title(), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 11, colour)
	_paint_minimap(ci, box)
	if _gate_fade > 0.0:
		# Through dark and back over GATE_FADE seconds.
		var k: float = 1.0 - absf(_gate_fade / GATE_FADE * 2.0 - 1.0)
		ci.draw_rect(VIEW, Color(0, 0, 0, 0.85 * k))
	if _map_open:
		_paint_map(ci)
	if not _plate.is_empty() and not _map_open:
		_paint_plate(ci)
	if not _banner.is_empty() and not _map_open:
		_paint_banner(ci)
	if not _map_open:
		_paint_quest_card(ci)
	if not world.question().is_empty():
		_paint_harbour(ci)


## The minimap: explored tiles, the character, creatures in sight, ways out,
## and at each edge with a gate the name of the area it leads to.
func _paint_minimap(ci: Control, box: Rect2) -> void:
	var p = world.player
	var m = world.map
	ci.draw_rect(box, Color(0.02, 0.018, 0.016))
	var scale: float = minf((box.size.x - 4.0) / m.width, (box.size.y - 4.0) / m.height)
	var drawn := Rect2(box.get_center() - Vector2(m.width, m.height) * scale * 0.5, Vector2(m.width, m.height) * scale)
	ci.draw_texture_rect(_minimap_texture(), drawn, false)
	var labelled := {}
	for at in m.exits:
		var e: Dictionary = m.exits[at]
		var spot: Vector2 = drawn.position + (Vector2(at) + Vector2(0.5, 0.5)) * scale
		if e.get("kind", "gate") == "gate":
			# Open edges: a brass line along the edge, one label per side.
			ci.draw_rect(Rect2(drawn.position + Vector2(at) * scale, Vector2(maxf(scale, 1.5), maxf(scale, 1.5))), BRASS)
			var side: String = edge_side(m, at)
			if labelled.has(side) or not world.zones.has(e["to"]):
				continue
			labelled[side] = true
			var there = world.zones[e["to"]]["map"]
			var name_text: String = _bare(_short_place(there)) if _is_district(there) else _place(there)
			var pos: Vector2
			var align := HORIZONTAL_ALIGNMENT_CENTER
			match side:
				"north":
					pos = Vector2(drawn.position.x, drawn.position.y + 9.0)
				"south":
					pos = Vector2(drawn.position.x, drawn.end.y - 3.0)
				"west":
					pos = Vector2(drawn.position.x + 2.0, drawn.get_center().y + 3.0)
					align = HORIZONTAL_ALIGNMENT_LEFT
				_:
					pos = Vector2(drawn.position.x, drawn.get_center().y + 3.0)
					align = HORIZONTAL_ALIGNMENT_RIGHT
			ci.draw_string_outline(_font, pos, name_text, align, drawn.size.x - 4.0, 9, 3, Color.BLACK)
			ci.draw_string(_font, pos, name_text, align, drawn.size.x - 4.0, 9, _label_colour(there))
		elif e.get("kind", "") == "city":
			_paint_gate_mark(ci, spot, 0.45)
		elif world.is_explored(at):
			# Stairs and entrances: a small triangle pointing the way they go.
			var tip: float = 4.0 if e.get("kind", "") == "up" else -4.0
			ci.draw_colored_polygon(PackedVector2Array([spot + Vector2(-4, -tip * 0.5), spot + Vector2(4, -tip * 0.5), spot + Vector2(0, tip)]), BRASS)
	for id in world.entities:
		var e = world.entities[id]
		if e.alive and e != p and world.distance(e.pos, p.pos) <= 14:
			var dot: Color = Color("e0463c") if e.hostile else Color("7fc4ff")
			if e.kind == "adventurer":
				dot = Color("ff6a5a") if World.enemies(e, p) else Color("7fe0a0")
			ci.draw_rect(Rect2(drawn.position + Vector2(e.pos) * scale - Vector2(1, 1), Vector2(2.5, 2.5)), dot)
	ci.draw_rect(Rect2(drawn.position + Vector2(p.pos) * scale - Vector2(2, 2), Vector2(4.5, 4.5)), Color.WHITE)
	if _is_district(m):
		# A 2 by 2 key of the city, your district lit (owner's sheet, 3).
		var grid: Array = world_index.get("landmasses", {}).get(str(m.landmass), {}).get("grid", [1, 1])
		var mine: Vector2i = _area_grid(m.name)
		var key_at: Vector2 = Vector2(drawn.position.x + 3.0, drawn.end.y - 3.0 - int(grid[1]) * 8.0)
		for gx in range(int(grid[0])):
			for gy in range(int(grid[1])):
				var cell := Rect2(key_at + Vector2(gx * 9.0, gy * 8.0), Vector2(8.0, 7.0))
				ci.draw_rect(cell, BRASS if Vector2i(gx, gy) == mine else Color(0.16, 0.13, 0.1))
				ci.draw_rect(cell, Color.BLACK, false, 1.0)
	ci.draw_rect(box, BRASS_DIM, false, 2.0)


## The banner shown for a moment on entering a new place.
func _paint_banner(ci: Control) -> void:
	var fade: float = clampf(float(_banner["ttl"]) / 0.6, 0.0, 1.0)
	# Below the HUD lines (quests, signposts) so it never covers them.
	var top := Vector2(VIEW.position.x, VIEW.position.y + 200.0)
	var band := Rect2(top + Vector2(VIEW.size.x * 0.2, -30.0), Vector2(VIEW.size.x * 0.6, 58.0))
	ci.draw_rect(band, Color(INK.r, INK.g, INK.b, 0.85 * fade))
	ci.draw_rect(band, Color(BRASS_DIM.r, BRASS_DIM.g, BRASS_DIM.b, fade), false, 2.0)
	var gold := Color(BRASS.r, BRASS.g, BRASS.b, fade)
	ci.draw_string(_serif, top, str(_banner["title"]), HORIZONTAL_ALIGNMENT_CENTER, VIEW.size.x, 24, gold)
	var c: Color = _banner["colour"]
	ci.draw_string(_font, top + Vector2(0, 20), str(_banner["sub"]), HORIZONTAL_ALIGNMENT_CENTER, VIEW.size.x, 13, Color(c.r, c.g, c.b, fade))


## A district's short name at the top of the view, fading in and out.
func _paint_plate(ci: Control) -> void:
	var left: float = float(_plate["ttl"])
	var k: float = clampf(minf(left / 0.4, (1.4 - left) / 0.25), 0.0, 1.0)
	var top := Vector2(VIEW.position.x, VIEW.position.y + 84.0)
	ci.draw_string_outline(_serif, top, str(_plate["title"]), HORIZONTAL_ALIGNMENT_CENTER, VIEW.size.x, 24, 4, Color(0, 0, 0, k))
	ci.draw_string(_serif, top, str(_plate["title"]), HORIZONTAL_ALIGNMENT_CENTER, VIEW.size.x, 24, Color(BRASS.r, BRASS.g, BRASS.b, k))
	ci.draw_string_outline(_font, top + Vector2(0, 18), str(_plate["sub"]), HORIZONTAL_ALIGNMENT_CENTER, VIEW.size.x, 12, 3, Color(0, 0, 0, k))
	ci.draw_string(_font, top + Vector2(0, 18), str(_plate["sub"]), HORIZONTAL_ALIGNMENT_CENTER, VIEW.size.x, 12, Color(PARCHMENT.r, PARCHMENT.g, PARCHMENT.b, k))


## World position -> position on screen, for the text overlay.
func _to_screen(world_pos: Vector2) -> Vector2:
	return (world_pos - _camera.position) * ZOOM + VIEW.get_center()


## Names, health bars and floating numbers, drawn unscaled so text stays sharp.
## The tile the quest card's arrow points at: the quest's goal when it is on
## this map, otherwise the way out toward it (or the harbour master).
func quest_arrow_tile() -> Vector2i:
	# A ghost is shown the way to the nearest priest instead.
	if world.player.ghost:
		var holy: Dictionary = world.nearest_priest()
		if holy.is_empty():
			return Vector2i(-1, -1)
		return holy["pos"] if holy["zone"] == world.map.name else world.way_toward(holy["zone"])
	var qid: String = world.tracked_quest(world.player)
	if qid == "":
		return Vector2i(-1, -1)
	var goal: Dictionary = world.quest_goal(world.player, qid)
	if goal.is_empty():
		return Vector2i(-1, -1)
	if goal["zone"] == world.map.name:
		return goal["pos"]
	return world.way_toward(goal["zone"])


## IAO's quest arrow: over the goal when it is on screen, otherwise at the
## edge of the view pointing toward it.
func _paint_quest_arrow(ci: Control) -> void:
	var t: Vector2i = quest_arrow_tile()
	if t.x < 0 or not (world.player.alive or world.player.ghost):
		return
	var at: Vector2 = _to_screen(Vector2(t) * TILE + Vector2(TILE * 0.5, -TILE * 0.1))
	# Clear of the quick-slot bar along the bottom of the view.
	var inner := Rect2(VIEW.position + Vector2(36, 36), VIEW.size - Vector2(72, 36 + 96))
	var gold := Color("ffd24d")
	var leads: String = _quest_arrow_leads(t)
	if inner.has_point(at):
		var bob: float = sin(world.tick * 0.25) * 4.0
		var tip: Vector2 = at + Vector2(0, -26 + bob)
		var tri := PackedVector2Array([tip, tip + Vector2(-9, -14), tip + Vector2(9, -14)])
		ci.draw_colored_polygon(tri, Color.BLACK)
		ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -3), tip + Vector2(-6, -12), tip + Vector2(6, -12)]), gold)
		if leads != "":
			ci.draw_string_outline(_font, tip + Vector2(-100, -20), leads, HORIZONTAL_ALIGNMENT_CENTER, 200, 12, 4, Color.BLACK)
			ci.draw_string(_font, tip + Vector2(-100, -20), leads, HORIZONTAL_ALIGNMENT_CENTER, 200, 12, gold)
		return
	var centre: Vector2 = inner.get_center()
	var dir: Vector2 = (at - centre).normalized()
	var k: float = minf(absf(inner.size.x * 0.5 / maxf(absf(dir.x), 0.001)), absf(inner.size.y * 0.5 / maxf(absf(dir.y), 0.001)))
	var pin: Vector2 = centre + dir * k
	var side := Vector2(-dir.y, dir.x)
	var head := PackedVector2Array([pin + dir * 14.0, pin - dir * 8.0 + side * 10.0, pin - dir * 8.0 - side * 10.0])
	ci.draw_colored_polygon(head, Color.BLACK)
	ci.draw_colored_polygon(PackedVector2Array([pin + dir * 10.0, pin - dir * 5.0 + side * 7.0, pin - dir * 5.0 - side * 7.0]), gold)
	if leads != "":
		# Under the edge arrow, the place it leads (owner's sheet, 6), kept
		# inside the view.
		var w: float = _font.get_string_size(leads, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var lx: float = clampf(pin.x - w * 0.5, inner.position.x, inner.end.x - w)
		var ly: float = clampf(pin.y + 24.0, inner.position.y + 12.0, inner.end.y)
		ci.draw_string_outline(_font, Vector2(lx, ly), leads, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
		ci.draw_string(_font, Vector2(lx, ly), leads, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, gold)


## Where the quest arrow's tile leads when it is a way out: "to the High
## Square", "through the Keep gate"; "" when it is the goal itself.
func _quest_arrow_leads(t: Vector2i) -> String:
	if not world.map.exits.has(t):
		return ""
	var e: Dictionary = world.map.exits[t]
	var to = world.zones[e["to"]]["map"] if world.zones.has(e["to"]) else null
	if to == null:
		return ""
	match str(e.get("kind", "gate")):
		"city":
			return "through the %s gate" % _bare(_short_place(to)) if _is_district(to) else "out through the gate"
		"gate":
			return "to %s" % _short_place(to)
	return "to %s" % _place(to)


func _paint_overlay(ci: Control) -> void:
	if world == null:
		return
	_paint_badges(ci)
	_paint_boss_bar(ci)
	var screen: Rect2 = VIEW.grow(40.0)
	if _target_valid():
		var feet: Vector2 = _to_screen(_visual_pos(_target) + Vector2(TILE * 0.5, TILE * 0.9))
		ci.draw_arc(feet, 24.0, 0.0, TAU, 28, Color.BLACK, 5.0)
		ci.draw_arc(feet, 24.0, 0.0, TAU, 28, Color("ffd24d"), 2.5)
	if _friend_valid():
		# The friend for your friendly spells: a soft green ring.
		var friend_feet: Vector2 = _to_screen(_visual_pos(_friend) + Vector2(TILE * 0.5, TILE * 0.9))
		ci.draw_arc(friend_feet, 22.0, 0.0, TAU, 28, Color(0, 0, 0, 0.5), 4.0)
		ci.draw_arc(friend_feet, 22.0, 0.0, TAU, 28, Color(0.45, 0.9, 0.55, 0.75), 2.0)
	for id in world.entities:
		var e = world.entities[id]
		if not e.alive and not e.ghost:
			continue
		# A figure drawn from gear frames stands taller than the older sprites.
		var top: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, _actor_top(e)))
		if not screen.has_point(top):
			continue
		var name_col: Color = Color("ff9a8a") if e.hostile else (Color("ffffff") if e.kind == "player" else Color("bfe6ff"))
		# A beast that will not start a fight with you (G1): muted grey.
		if e.hostile and e.kind == "npc" and world.ignores(e, world.player):
			name_col = Color("9a9a9a")
		if e.kind == "adventurer":
			# Adventurers' names in their side's colour (FACTIONS 2); red for an enemy of yours.
			name_col = Color("ff6a5a") if World.enemies(e, world.player) else (Color("9fd0ff") if e.side == "concord" else Color("c8c8d0"))
			if e.rich:
				name_col = name_col.lerp(Color("ffd24d"), 0.35)
		# Your teammates (docs/AI.md T5): names in brass, a brass ring.
		if e != world.player and World.Group.mates(e, world.player):
			name_col = BRASS
			var mate_feet: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.9))
			ci.draw_arc(mate_feet, 21.0, 0.0, TAU, 28, Color(0, 0, 0, 0.5), 4.0)
			ci.draw_arc(mate_feet, 21.0, 0.0, TAU, 28, BRASS, 2.0)
		ci.draw_string_outline(_font, top + Vector2(-70, -6), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 140, 13, 4, Color.BLACK)
		ci.draw_string(_font, top + Vector2(-70, -6), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 140, 13, name_col)
		# What an adventurer says, in a bubble over its head (PEOPLE 4.3).
		if _bubbles.has(e.id):
			var said: String = str(_bubbles[e.id]["text"])
			var bw: float = minf(220.0, 14.0 + said.length() * 6.6)
			var bub := Rect2(top + Vector2(-bw * 0.5, -46), Vector2(bw, 20))
			ci.draw_rect(bub, Color(1, 1, 1, 0.9))
			ci.draw_rect(bub, Color(0, 0, 0, 0.6), false, 1.0)
			ci.draw_string(_font, bub.position + Vector2(0, 14), said, HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(0.1, 0.1, 0.12))
		# What it is thinking, for debugging (F3, PEOPLE 4.3).
		if _debug_ai and (e.kind == "adventurer" or world.is_townsfolk(e)):
			var tgt = world.entities.get(e.target_id)
			var line: String = "%s%s  L%d" % [e.activity, (": " + tgt.display_name) if tgt != null else "", e.level]
			if e.errand != "":
				line = "%s %s%s" % [e.activity, e.errand, (" #%d" % (world.spot_queue(e.errand).find(e.id) + 1)) if e.booked >= 0 else ""]
			ci.draw_string_outline(_font, top + Vector2(-90, 12), line, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, 3, Color.BLACK)
			ci.draw_string(_font, top + Vector2(-90, 12), line, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, Color("b0ffb0"))
			# A teammate's team: its intent and focus (docs/AI.md T5).
			var tg = world.groups.get(e.group)
			if tg != null:
				var focus = world.entities.get(int(tg["focus"]))
				var tline: String = "team %d %s, focus %s%s" % [int(tg["id"]), str(tg["intent"]), focus.display_name if focus != null else "none", ", waiting" if bool(tg["hold"]) else ""]
				ci.draw_string_outline(_font, top + Vector2(-90, 24), tline, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, 3, Color.BLACK)
				ci.draw_string(_font, top + Vector2(-90, 24), tline, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, BRASS)
		# An army's title over the name, in its colour (FACTIONS 5.3).
		if (e.kind == "player" or e.kind == "adventurer") and e.army != "":
			var title_col: Color = Color("9fc4ff") if e.army == "dawn_guard" else Color("ff8a6a")
			ci.draw_string_outline(_font, top + Vector2(-110, -21), World.army_title(e), HORIZONTAL_ALIGNMENT_CENTER, 220, 11, 4, Color.BLACK)
			ci.draw_string(_font, top + Vector2(-110, -21), World.army_title(e), HORIZONTAL_ALIGNMENT_CENTER, 220, 11, title_col)
		if e.hp < e.max_hp:
			ci.draw_rect(Rect2(top + Vector2(-23, -2), Vector2(46, 6)), Color.BLACK)
			ci.draw_rect(Rect2(top + Vector2(-22, -1), Vector2(44.0 * e.hp / e.max_hp, 4)), Color("e0463c"))
		# A Legend of its side shines gold (FACTIONS 8).
		if World.is_character(e) and int(e.reputation.get(World.side_group(e.side), 0)) >= Data.LEGEND_REPUTATION and e.alive:
			var aura: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.95))
			ci.draw_arc(aura, 22.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.3, 0.8), 3.0)
		# IAO's claim ring: the creature you are fighting is yours.
		if e.claimed_by == world.player.id and e.alive:
			var claim_feet: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.95))
			ci.draw_arc(claim_feet, 18.0, 0.0, TAU, 24, Color.BLACK, 4.0)
			ci.draw_arc(claim_feet, 18.0, 0.0, TAU, 24, Color("7fd07f"), 2.0)
		if e.effects.has("paralysed"):
			# A broken ring turning slowly at the creature's feet.
			var feet: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.9))
			for k in range(6):
				var from_angle: float = k * TAU / 6.0 + world.tick * 0.06
				ci.draw_arc(feet, 22.0, from_angle, from_angle + 0.6, 6, Color.BLACK, 5.0)
				ci.draw_arc(feet, 22.0, from_angle, from_angle + 0.6, 6, PARALYSED_COLOUR, 2.5)
		_paint_hold_marks(ci, e, top)
	_paint_quest_arrow(ci)
	for f in _floaters:
		var at: Vector2 = _to_screen(f["pos"])
		if not screen.has_point(at):
			continue
		ci.draw_string_outline(_font, at + Vector2(-60, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, 5, Color.BLACK)
		ci.draw_string(_font, at + Vector2(-60, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, f["color"])


## A herb patch: a tuft of leaves with a red and a blue flower.
func _draw_herb(ci: CanvasItem, origin: Vector2) -> void:
	for leaf in [Vector2(10, 22), Vector2(16, 18), Vector2(22, 22), Vector2(13, 26), Vector2(19, 26)]:
		ci.draw_circle(origin + leaf, 3.5, Color("2f6a2a"))
	ci.draw_circle(origin + Vector2(12, 17), 2.5, Color("d0463a"))
	ci.draw_circle(origin + Vector2(21, 16), 2.5, Color("5a7ad8"))


func _draw_flecks(ci: CanvasItem, origin: Vector2, colour: Color) -> void:
	for f in [Vector2(19, 21), Vector2(11, 20), Vector2(17, 13), Vector2(22, 16), Vector2(14, 25)]:
		ci.draw_circle(origin + f, 2.4, colour)


func _draw_tile(ci: CanvasItem, p: Vector2i) -> void:
	var origin := Vector2(p) * TILE
	var rect := Rect2(origin, Vector2(TILE, TILE))
	if not world.map.in_bounds(p):
		ci.draw_rect(rect, Color("16241a"))
		return
	var tile: int = world.map.get_tile(p)
	# The new world art holds the ore's rock and the herb's plant in the
	# picture, clear round it: the ground of the nearest walkable neighbour
	# goes under it first, in that neighbour's own picture (owner, B1 v2).
	var pic = _world_tile(tile, p)
	if pic != null:
		if _tree_is_prop(tile):
			# A tree is drawn standing, as a prop: under it, its neighbour's ground.
			# In a thick wood with no open neighbour, its own ground (WORLD_TILES:
			# snow under pines, grass under trees).
			# Its own ground (WORLD_TILES: grass under trees, snow under pines)
			# when any neighbour has it, so a wood by a path keeps its grass;
			# else the nearest open neighbour's (ash under a dead tree).
			var below: Array = _ground_under(p)
			var own: int = _tree_own_ground(tile)
			var ground_pic = null
			if below[1] != p and below[0] != own and not _ground_near(p, own):
				ground_pic = _world_tile(below[0], below[1])
			ci.draw_texture_rect(ground_pic if ground_pic != null else pic, rect, false)
			return
		if tile in GROUND_UNDER:
			var under: Array = _ground_under(p)
			var floor_pic = _world_tile(under[0], under[1])
			if floor_pic != null:
				ci.draw_texture_rect(floor_pic, rect, false)
		ci.draw_texture_rect(pic, rect, false)
		return
	var tex = _tile_texture(tile, p)
	if tex != null:
		ci.draw_texture_rect(tex, rect, false)
		if ORE_FLECKS.has(tile):
			_draw_flecks(ci, origin, ORE_FLECKS[tile])
		if tile == Tiles.HERB:
			_draw_herb(ci, origin)
		return
	var shade: float = 1.0 - float(((p.x * 73856093) ^ (p.y * 19349663)) & 7) * 0.012
	var base: Color = TILE_COLORS[tile]
	ci.draw_rect(rect, Color(base.r * shade, base.g * shade, base.b * shade))
	match tile:
		Tiles.WATER:
			ci.draw_line(origin + Vector2(6, 11), origin + Vector2(16, 11), Color("6fa8dc"), 2.0)
			ci.draw_line(origin + Vector2(15, 22), origin + Vector2(26, 22), Color("6fa8dc"), 2.0)
		Tiles.WALL:
			ci.draw_rect(Rect2(origin, Vector2(TILE, 6)), Color("8d8f99"))
			ci.draw_rect(Rect2(origin + Vector2(0, TILE - 4), Vector2(TILE, 4)), Color("4a4c54"))
			ci.draw_line(origin + Vector2(16, 6), origin + Vector2(16, TILE - 4), Color("55575f"), 1.0)
		Tiles.FLOOR:
			ci.draw_rect(rect, Color("9c8862"), false, 1.0)
		Tiles.TREE:
			ci.draw_rect(Rect2(origin + Vector2(13, 14), Vector2(6, 16)), Color("5b3d24"))
		Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE:
			ci.draw_circle(origin + Vector2(16, 19), 12.0, Color("6f7078"))
			ci.draw_circle(origin + Vector2(12, 15), 7.0, Color("8b8d96"))
			_draw_flecks(ci, origin, ORE_FLECKS[tile])
		Tiles.ORE:
			ci.draw_circle(origin + Vector2(16, 19), 12.0, Color("6f7078"))
			ci.draw_circle(origin + Vector2(12, 15), 7.0, Color("8b8d96"))
			ci.draw_circle(origin + Vector2(19, 21), 2.5, Color("c9772e"))
			ci.draw_circle(origin + Vector2(11, 20), 2.0, Color("c9772e"))
			ci.draw_circle(origin + Vector2(17, 13), 2.0, Color("c9772e"))
		Tiles.STAIRS_UP:
			for i in range(4):
				var step: float = 3.0 + i * 3.5
				ci.draw_rect(Rect2(origin + Vector2(step, step), Vector2(TILE - step * 2.0, TILE - step * 2.0)), Color("8a8074").lightened(i * 0.12))
		Tiles.STAIRS:
			for i in range(4):
				var inset: float = 3.0 + i * 3.5
				ci.draw_rect(Rect2(origin + Vector2(inset, inset), Vector2(TILE - inset * 2.0, TILE - inset * 2.0)), Color("6b6258").darkened(i * 0.22))


## The new world art for this tile (WORLD_TILES), or null for the older art.
func _world_tile(tile: int, p: Vector2i):
	if old_world_art:
		return null
	if TREE_PROPS.has(tile) and _tree_set(tile).is_empty():
		return null
	var pics: Array = _world_tiles.get(tile, [])
	if not _world_tiles.has(tile):
		pics = _world_tile_set(tile)
	if pics.is_empty():
		return null
	var count: int = WORLD_TILES[tile][1]
	var mix: int = absi((p.x * 73856093) ^ (p.y * 19349663)) % count
	if tile in WORLD_MOVING:
		return pics[((world.tick / 12) % 2) * count + mix]
	return pics[mix]


## The tiles whose new picture is clear round the rock or plant, and the
## ground a neighbour may lend them (walkable, drawn whole, not a prop).
const GROUND_UNDER := [Tiles.ORE, Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE, Tiles.HERB]
const GROUND_KINDS := [Tiles.GRASS, Tiles.DIRT, Tiles.ROAD, Tiles.SAND, Tiles.SNOW, Tiles.ASH, Tiles.FLOOR]
const NEIGHBOURS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
## [ground tile, its position] under each such tile, worked out once per zone.
var _under := {}
var _under_map = null


## The ground under an ore or herb tile: the nearest walkable neighbour's
## (the four sides, then the corners), else grass where it stands.
func _ground_under(p: Vector2i) -> Array:
	if _under_map != world.map:
		_under.clear()
		_under_map = world.map
	if _under.has(p):
		return _under[p]
	var found: Array = [Tiles.GRASS, p]
	for d in NEIGHBOURS:
		var q: Vector2i = p + d
		if world.map.in_bounds(q) and world.map.get_tile(q) in GROUND_KINDS:
			found = [world.map.get_tile(q), q]
			break
	_under[p] = found
	return found


## Loads a tile kind's new pictures once: frame by frame, variation by
## variation. [] when the kind has none or any one is missing.
func _world_tile_set(tile: int) -> Array:
	var pics: Array = []
	if WORLD_TILES.has(tile):
		var kind: String = WORLD_TILES[tile][0]
		var count: int = WORLD_TILES[tile][1]
		var names: Array[String] = []
		for frame in range(2 if tile in WORLD_MOVING else 1):
			for v in range(count):
				if tile in WORLD_MOVING:
					names.append("world/%s_%d_%d" % [kind, frame, v])
				elif count > 1:
					names.append("world/%s_%d" % [kind, v])
				else:
					names.append("world/" + kind)
		for n in names:
			var tex = _art.texture(n)
			if tex == null:
				pics.clear()
				break
			pics.append(tex)
	_world_tiles[tile] = pics
	return pics


## Tree kinds (docs/MAPS.md 4). Each tile id may hold several kinds; which
## one stands on a tile is picked by its position. Today one each, as drawn.
## Line B's assets/world/trees.json, when it exists, says per kind (the
## same keys as the props' index, docs/MAPS.md step 2; sizes in world units):
##   {"<kind>": {"size": [w, h], "base": [x, y], "looks": n, "ppu": 2,
##               "shadow": [dx, dy, half_width]}}
## "base" is where the trunk meets the ground: it stands on the middle of
## the tile's bottom edge. "ppu" is the picture's pixels per unit (the new
## trees are drawn at 2). "shadow" moves and sizes its ground shadow from
## the trunk (the study's: to the lower right). Without the file or a key:
## the picture's size at 1 px a unit, base at its bottom middle, 2 looks,
## a round TREE_SHADOWS blot under the trunk, as the trees drawn today.
## Which kind grows on which tile is the maps' (Props.tree_kind, by the
## zone's biome; the owner chose its table, 2026-12-02). The view only loads
## every kind that table can name, per tile id.
var _tree_kinds_cache := {}


func _tree_kinds_of(tile: int) -> Array:
	if not _tree_kinds_cache.has(tile):
		var kinds: Array = []
		for biome in Props.TREE_KINDS.get(tile, {}):
			for c in Props.TREE_KINDS[tile][biome]:
				if not kinds.has(c[0]):
					kinds.append(c[0])
		_tree_kinds_cache[tile] = kinds
	return _tree_kinds_cache[tile]
const TREE_INDEX := "res://assets/world/trees.json"
var _tree_index = null
var _tree_kind_pics := {}


## The index entry of a tree kind, {} when there is none.
func _tree_info(kind: String) -> Dictionary:
	if _tree_index == null:
		_tree_index = {}
		if FileAccess.file_exists(TREE_INDEX):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(TREE_INDEX))
			if parsed is Dictionary:
				_tree_index = parsed
	return _tree_index.get(kind, {})


## A tree kind's pictures, loaded once; [] when any is missing.
func _tree_kind_set(kind: String) -> Array:
	if not _tree_kind_pics.has(kind):
		var pics: Array = []
		for v in range(int(_tree_info(kind).get("looks", 2))):
			var tex = _art.texture("world/%s_%d" % [kind, v])
			if tex == null:
				pics.clear()
				break
			pics.append(tex)
		_tree_kind_pics[kind] = pics
	return _tree_kind_pics[kind]


## The kinds of a tile id that have pictures.
func _tree_kinds_drawn(tile: int) -> Array:
	if not _tree_pics.has(tile):
		var kinds: Array = []
		for kind in _tree_kinds_of(tile):
			if not _tree_kind_set(kind).is_empty():
				kinds.append(kind)
		_tree_pics[tile] = kinds
	return _tree_pics[tile]


## Kept for the callers that ask whether a tile id has tree pictures at all.
func _tree_set(tile: int) -> Array:
	return _tree_kinds_drawn(tile)


## Which kind stands at `p` (a hash of the position, apart from the one that
## picks the look, so kind and look do not go together).
func _tree_kind(tile: int, p: Vector2i) -> String:
	var kind: String = Props.tree_kind(tile, world.map.biome, p)
	if _tree_kind_set(kind).is_empty():
		var kinds: Array = _tree_kinds_drawn(tile)
		return kinds[0] if not kinds.is_empty() else kind
	return kind


## The ground a tree kind's tile is drawn with (WORLD_TILES).
func _tree_own_ground(tile: int) -> int:
	return Tiles.SNOW if tile == Tiles.PINE else Tiles.GRASS


## Whether any of `p`'s eight neighbours is `ground`.
func _ground_near(p: Vector2i, ground: int) -> bool:
	for d in NEIGHBOURS:
		if world.map.in_bounds(p + d) and world.map.get_tile(p + d) == ground:
			return true
	return false


## A kind's size and trunk base in world units, from the index or the picture.
func _tree_frame(kind: String, tex) -> Array:
	var info: Dictionary = _tree_info(kind)
	var size: Vector2 = Vector2(tex.get_size()) / maxf(1.0, float(info.get("ppu", 1)))
	if info.has("size"):
		size = Vector2(float(info["size"][0]), float(info["size"][1]))
	var foot := Vector2(size.x * 0.5, size.y)
	if info.has("base"):
		foot = Vector2(float(info["base"][0]), float(info["base"][1]))
	return [size, foot]


## Its ground shadow: [offset from the trunk's foot, half width].
func _tree_shadow(tile: int, p: Vector2i) -> Array:
	var s = _tree_info(_tree_kind(tile, p)).get("shadow", null)
	if s is Array and s.size() == 3:
		return [Vector2(float(s[0]), float(s[1])), float(s[2])]
	return [Vector2.ZERO, float(TREE_SHADOWS.get(tile, 12.0))]


## Whether trees of this kind stand as props now (new art, pictures there).
func _tree_is_prop(tile: int) -> bool:
	return TREE_PROPS.has(tile) and not old_world_art and not _tree_kinds_drawn(tile).is_empty()


## How far a tree reaches past its tile, in tiles: [sideways, rows below the
## view whose trees reach up into it], the
## largest of all kinds drawn. Trees that far outside the view are still
## drawn, since their crowns reach into it.
func _tree_reach() -> Vector2i:
	var reach := Vector2i(1, 1)
	for tile in Props.TREE_KINDS:
		for kind in _tree_kinds_drawn(tile):
			var pics: Array = _tree_kind_set(kind)
			var f: Array = _tree_frame(kind, pics[0])
			var size: Vector2 = f[0]
			var foot: Vector2 = f[1]
			reach.x = maxi(reach.x, ceili(maxf(foot.x, size.x - foot.x) / TILE))
			# A tree k rows below the view reaches into it when its top
			# (foot.y above its tile's bottom) clears those k rows.
			reach.y = maxi(reach.y, ceili(foot.y / TILE) - 1)
	return reach


## The trees in view by row, {row: [tile, ...]}, with a margin: a tree is
## wider than its tile and reaches up into the rows above.
func _trees_in_view(x0: int, y0: int, x1: int, y1: int) -> Dictionary:
	var rows := {}
	var reach: Vector2i = _tree_reach()
	for y in range(y0, y1 + reach.y + 1):
		for x in range(x0 - reach.x, x1 + reach.x + 1):
			var p := Vector2i(x, y)
			if world.map.in_bounds(p) and _tree_is_prop(world.map.get_tile(p)):
				if not rows.has(y):
					rows[y] = []
				rows[y].append(p)
	return rows


## Props on maps (docs/MAPS.md step 2): the map holds {anchor: kind}
## (sim/props.gd); line B's assets/world/props/index.json holds per kind the
## trees' keys ("size", "base", "box", "looks", "ppu", "shadow"), plus "flat"
## (drawn with the ground, under everyone) and "joins" (a fence: its look is
## the mask of fence neighbours, N 1, E 2, S 4, W 8). Pictures are
## world/props/<kind>_<look>, a fence's world/props/fence_m<mask>. A prop
## stands with its "base" point on its anchor tile's bottom middle and is
## drawn in its anchor's row, with the trees and the figures. Solid always.
const PROP_INDEX := "res://assets/world/props/index.json"
var _prop_index = null
var _prop_pics := {}


func _prop_info(kind: String) -> Dictionary:
	if _prop_index == null:
		_prop_index = {}
		if FileAccess.file_exists(PROP_INDEX):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(PROP_INDEX))
			if parsed is Dictionary:
				_prop_index = parsed
	return _prop_index.get(kind, {})


## A kind's pictures, loaded once; [] when any is missing (it is then not drawn).
func _prop_set(kind: String) -> Array:
	if not _prop_pics.has(kind):
		var info: Dictionary = _prop_info(kind)
		var pics: Array = []
		# A joining kind's 16 pictures may be named <kind>_m<mask> (the fence)
		# or <kind>_<mask> (the rails).
		var masked: bool = info.get("joins", false) and _art.texture("world/props/%s_m0" % kind) != null
		for v in range(int(info.get("frames", info.get("looks", 1)))):
			var name: String = "world/props/%s_m%d" % [kind, v] if masked else "world/props/%s_%d" % [kind, v]
			var tex = _art.texture(name)
			if tex == null:
				pics.clear()
				break
			pics.append(tex)
		_prop_pics[kind] = pics
	return _prop_pics[kind]


## How far props reach past their anchor, in tiles: [sideways, rows below
## the view whose props reach up into it], the largest of all kinds drawn.
var _prop_reach_cache = null


func _prop_reach() -> Vector2i:
	if _prop_reach_cache == null:
		var reach := Vector2i(0, 0)
		for kind in Props.KINDS:
			var info: Dictionary = _prop_info(kind)
			if info.has("size") and info.has("base"):
				var size := Vector2(float(info["size"][0]), float(info["size"][1]))
				var base := Vector2(float(info["base"][0]), float(info["base"][1]))
				reach.x = maxi(reach.x, ceili(maxf(base.x, size.x - base.x) / TILE))
				reach.y = maxi(reach.y, ceili(base.y / TILE) - 1)
		_prop_reach_cache = reach
	return _prop_reach_cache


## The props round the view, by their anchor's row: {row: [anchor, ...]};
## only the flat ones, or only the standing ones.
func _props_in_view(x0: int, y0: int, x1: int, y1: int, flat: bool) -> Dictionary:
	var rows := {}
	var r: Vector2i = _prop_reach()
	for at in world.map.props_in(Rect2i(x0 - r.x, y0, x1 - x0 + 1 + 2 * r.x, y1 - y0 + 1 + r.y + 1)):
		if bool(_prop_info(world.map.props[at]).get("flat", false)) != flat:
			continue
		if not rows.has(at.y):
			rows[at.y] = []
		rows[at.y].append(at)
	return rows


func _draw_prop_row(ci: CanvasItem, rows: Dictionary, row: int) -> void:
	for at in rows.get(row, []):
		var kind: String = world.map.props[at]
		var pics: Array = _prop_set(kind)
		if pics.is_empty():
			continue
		var info: Dictionary = _prop_info(kind)
		var tex = pics[_prop_look(kind, at, pics.size())]
		var size: Vector2 = Vector2(tex.get_size()) / maxf(1.0, float(info.get("ppu", 1)))
		if info.has("size"):
			size = Vector2(float(info["size"][0]), float(info["size"][1]))
		var base := Vector2(size.x * 0.5, size.y)
		if info.has("base"):
			base = Vector2(float(info["base"][0]), float(info["base"][1]))
		ci.draw_texture_rect(tex, Rect2(Vector2(at) * TILE + Vector2(TILE * 0.5, TILE) - base, size), false)


## Which look of `kind` stands at `at`: an animated kind's frame by the
## clock ("frames" at "fps", out of step with its neighbours), a joining
## kind's by its neighbours of the same kind, anything else by the hash.
func _prop_look(kind: String, at: Vector2i, count: int) -> int:
	var info: Dictionary = _prop_info(kind)
	if info.has("frames"):
		var t: float = world.tick / float(World.TICKS_PER_SECOND) + _acc
		return (int(t * float(info.get("fps", 6))) + absi(at.x * 7 + at.y * 13)) % count
	if bool(info.get("joins", false)):
		# Neighbours of the same kind join; so do tiles the index names in
		# "joins_with" (a bridge joins the road at its ends: the WORLD_TILES
		# kind names, "road", "dirt"...), so no railing crosses the road.
		var with: Array = info.get("joins_with", [])
		var mask := 0
		for d in [[Vector2i(0, -1), 1], [Vector2i(1, 0), 2], [Vector2i(0, 1), 4], [Vector2i(-1, 0), 8]]:
			var q: Vector2i = at + d[0]
			if str(world.map.props.get(q, "")) == kind:
				mask += int(d[1])
			elif not with.is_empty() and world.map.in_bounds(q) and with.has(str(WORLD_TILES.get(world.map.get_tile(q), [""])[0])):
				mask += int(d[1])
		return mini(mask, count - 1)
	return absi((at.x * 73856093) ^ (at.y * 19349663)) % count


func _draw_tree_row(rows: Dictionary, row: int) -> void:
	for p in rows.get(row, []):
		var tile: int = world.map.get_tile(p)
		var kind: String = _tree_kind(tile, p)
		var pics: Array = _tree_kind_set(kind)
		var tex = pics[absi((p.x * 73856093) ^ (p.y * 19349663)) % pics.size()]
		var f: Array = _tree_frame(kind, tex)
		var size: Vector2 = f[0]
		var foot: Vector2 = f[1]
		var at: Vector2 = Vector2(p) * TILE + Vector2(TILE * 0.5, TILE) - foot
		draw_texture_rect(tex, Rect2(at, size), false)


func _tile_texture(tile: int, p: Vector2i):
	var base: String = TILE_NAMES[tile]
	var count: int = TILE_VARIANTS.get(tile, 1)
	if count <= 1:
		return _art.texture(base)
	if tile == Tiles.WATER or tile == Tiles.LAVA:
		return _art.texture("%s_%d" % [base, (world.tick / 12) % count])
	return _art.texture("%s_%d" % [base, absi((p.x * 73856093) ^ (p.y * 19349663)) % count])


func _draw_loot(ci: CanvasItem, at: Vector2i, pile: Dictionary) -> void:
	var origin := Vector2(at) * TILE
	# Line B's pile in the world-art style (ef59a92b): 64 by 64 at two pixels
	# a unit, one tile, its shadow in the picture. The older one otherwise.
	var tex = null if old_world_art else _art.texture("world/loot")
	if tex == null:
		tex = _art.texture("loot")
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(origin, Vector2(TILE, TILE)), false)
		return
	if not pile["items"].is_empty():
		ci.draw_circle(origin + Vector2(16, 20), 7.0, Color("7a5230"))
		ci.draw_rect(Rect2(origin + Vector2(13, 10), Vector2(6, 5)), Color("5e3d22"))
	if int(pile["gold"]) > 0:
		ci.draw_circle(origin + Vector2(10, 24), 3.5, Color("f2c230"))
		ci.draw_circle(origin + Vector2(16, 26), 3.5, Color("ffd84d"))
		ci.draw_circle(origin + Vector2(22, 24), 3.5, Color("f2c230"))


func _draw_canopy(p: Vector2i, pine: bool = false) -> void:
	var leaves = _art.texture("canopy_pine" if pine else "canopy")
	if leaves != null:
		draw_texture_rect(leaves, Rect2(Vector2(p) * TILE + Vector2(-8, -34), Vector2(48, 48)), false)
		return
	if _art.texture("tile_tree") != null:
		return
	var centre := Vector2(p) * TILE + Vector2(16, 8)
	draw_circle(centre, 15.0, Color("2c5e2a"))
	draw_circle(centre + Vector2(-4, -4), 9.0, Color("3d7a38"))


func _draw_actor(e) -> void:
	var origin: Vector2 = _visual_pos(e)
	if e.meditating:
		_draw_meditation(e, origin)
	# On horseback: the horse under the rider (a drawn horse until the art
	# pass), the rider a little higher.
	if e.mounted != "":
		_draw_horse(e, origin)
		origin += Vector2(0, -8)
	if e.sailing:
		_draw_boat(origin)
	# Hidden: you see yourself faintly; others do not see you at all.
	if e.hidden and e != world.player:
		return
	# Gear art (docs/GEAR_ART.md): when everything it wears has frames of its
	# own, the character is built from them; otherwise the older sprite.
	if World.is_character(e) and not e.ghost and _draw_gear(e, origin):
		_gear_tall[e.id] = true
		_draw_swing(e, origin)
		return
	_gear_tall.erase(e.id)
	# World art (docs/world-art/CREATURES.md): creatures and townsfolk from
	# their own frames; otherwise the older sprite.
	_creature_drawn.erase(e.id)
	if not World.is_character(e) and _draw_creature(e, origin):
		_creature_drawn[e.id] = true
		_draw_swing(e, origin)
		return
	var look: String = e.template
	var dir_name: String = DIR_NAMES.get(e.heading, "d")
	var frame := 0
	if e.move_delay > 0 and world.tick - e.moved_tick < e.move_delay:
		frame = WALK_CYCLE[(world.tick / 3) % WALK_CYCLE.size()]
	var rect := Rect2(origin + Vector2(0, -TILE * 0.5), Vector2(TILE, TILE * 1.5))
	var tex = null
	# What the player holds is drawn as separate layers over a bare body, so
	# the sprite always shows the weapon and shield actually equipped.
	var layers: Array = []
	if World.is_character(e):
		# A class without art of its own borrows another's (the Assassin, the Rogue's).
		var art_class: String = str(Data.CLASSES.get(e.class_id, {}).get("art", e.class_id))
		look = "%s_%s" % [art_class, e.race_id]
		var size_tag: String = "s" if e.race_id in ["dwarf", "halfling"] else "n"
		if e.equipment.has("weapon"):
			var kind: String = Data.ITEMS[e.equipment["weapon"]].get("look", "sword")
			layers.append(_art.texture("weapon_%s_%s_%s_%d" % [kind, size_tag, dir_name, frame]))
		if e.equipment.has("shield"):
			layers.append(_art.texture("shield_%s_%s_%d" % [size_tag, dir_name, frame]))
	tex = _art.texture("actor_%s_%s_%d" % [look, dir_name, frame])
	if tex == null and World.is_character(e):
		tex = _art.texture("actor_%s_%s_%d" % [str(Data.CLASSES.get(e.class_id, {}).get("art", e.class_id)), dir_name, frame])
		layers.clear()
	# A ghost is drawn pale and see-through, bobbing a little, without its gear.
	if e.ghost and tex != null:
		var bob: float = sin(world.tick * 0.15) * 2.0
		draw_texture_rect(tex, Rect2(rect.position + Vector2(0, -3 + bob), rect.size), false, Color(0.75, 0.88, 1.0, 0.45))
		return
	if tex != null:
		if dir_name == "u":
			for layer in layers:
				if layer != null:
					draw_texture_rect(layer, rect, false)
		var shade: Color = Color(e.tint) if e.tint != "" else Color.WHITE
		if e.hidden:
			shade.a = 0.35
		if e.meditating:
			# Seated: a little lower.
			rect.position.y += 5.0
		draw_texture_rect(tex, rect, false, shade)
		if dir_name != "u":
			for layer in layers:
				if layer != null:
					draw_texture_rect(layer, rect, false)
	else:
		var body := Color(e.color)
		draw_rect(Rect2(origin + Vector2(8, 28), Vector2(16, 3)), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body)
		draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body.darkened(0.45), false, 1.0)
		draw_circle(origin + Vector2(16, 5), 6.0, Color("e9c9a0") if e.template != "wolf" else body.lightened(0.2))
		var hand: Vector2 = origin + Vector2(16, 18)
		draw_line(hand, hand + Vector2(e.heading) * 13.0, Color("e8e8ee"), 2.0)
	_draw_swing(e, origin)


## A short arc in front of anyone who has just swung.
func _draw_swing(e, origin: Vector2) -> void:
	var swing: int = world.cooldown_left(e, "attack")
	if swing > World.ATTACK_DELAY - 4 and swing <= World.ATTACK_DELAY:
		var centre: Vector2 = origin + Vector2(16, 12) + Vector2(e.heading) * 14.0
		var angle: float = Vector2(e.heading).angle()
		draw_arc(centre, 9.0, angle - 1.1, angle + 1.1, 10, Color(1, 1, 1, 0.85), 1.5)


## Back to front, the parts of a character for each facing (docs/GEAR_ART.md
## 2.1). tools/gear_art.py has the same table for its sheets: keep them in step.
const GEAR_ORDER := {
	"d": ["armor", "head", "helmet", "shield", "weapon"],
	"u": ["weapon", "shield", "armor", "head", "helmet"],
	"r": ["shield", "armor", "head", "helmet", "weapon"],
	"l": ["weapon", "armor", "head", "helmet", "shield"],
}
## Who was last drawn from gear frames: their names sit higher.
var _gear_tall := {}
## The creature frames of docs/world-art/CREATURES.md (line B's
## assets/world/creatures/): per Data.NPCS id {"frame": [w, h], "top_any",
## "bbox", ...}, read once. A frame is drawn as is, centred on its tile, its
## bottom 3 pixels below the tile's, like a gear frame.
const CREATURE_INDEX := "res://assets/world/creatures/index.json"
var _creatures = null
## Who was last drawn from a creature frame: their names and click boxes
## follow the frame.
var _creature_drawn := {}


## A creature's entry in the index, {} when it has no frames.
func _creature_info(template: String) -> Dictionary:
	if _creatures == null:
		_creatures = {}
		if FileAccess.file_exists(CREATURE_INDEX):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(CREATURE_INDEX))
			if parsed is Dictionary:
				_creatures = parsed
	return _creatures.get(template, {})


## Where a creature's frame goes, `origin` being where its tile is drawn.
func _creature_rect(origin: Vector2, info: Dictionary) -> Rect2:
	var size := Vector2(float(info["frame"][0]), float(info["frame"][1]))
	return Rect2(origin + Vector2(TILE * 0.5 - size.x * 0.5, TILE + 3.0 - size.y), size)


## Draws a creature or townsman from its world-art frame. False, drawing
## nothing, when it has none (or F7 asks for the older art).
func _draw_creature(e, origin: Vector2) -> bool:
	if old_world_art:
		return false
	var frame := 0
	if e.move_delay > 0 and world.tick - e.moved_tick < e.move_delay:
		frame = WALK_CYCLE[(world.tick / 3) % WALK_CYCLE.size()]
	var tail: String = "%s_%d" % [DIR_NAMES.get(e.heading, "d"), frame]
	# A region's kind (an Ember Wolf, say) has frames of its own colours
	# (Line B, ce4b98f2): no tint over them. Without them, the plain frames
	# with the region's tint, as before.
	var key: String = _creature_key(e)
	var tex = _art.texture("world/creatures/%s/%s" % [key, tail]) if key != e.template else null
	if tex == null:
		key = e.template
		tex = _art.texture("world/creatures/%s/%s" % [key, tail])
	var info: Dictionary = _creature_info(key)
	if info.is_empty() or tex == null:
		return false
	var shade: Color = Color(e.tint) if e.tint != "" and key == e.template else Color.WHITE
	if world.effect_left(e, "slowed") > 0:
		shade = shade * SLOWED_TINT
	if e.hidden:
		shade.a = 0.35
	draw_texture_rect(tex, _creature_rect(origin, info), false, shade)
	return true


## The index key of `e`'s frames: "<template>@<landmass>" where its zone
## has a skin for it (Data.REGION_SKINS, as World sets its tint) and Line B
## drew that skin; else its template.
func _creature_key(e) -> String:
	if not Data.REGION_SKINS.get(world.map.landmass, {}).has(e.template):
		return e.template
	var key: String = "%s@%s" % [e.template, world.map.landmass]
	return key if not _creature_info(key).is_empty() else e.template


## How far below its tile's top (negative: above) `e`'s name, health bar and
## speech sit: just over the creature frame's highest drawn row, over a gear
## figure's head, or over the older sprite.
func _actor_top(e) -> float:
	if _creature_drawn.has(e.id):
		var info: Dictionary = _creature_info(_creature_key(e))
		if info.is_empty():
			info = _creature_info(e.template)
		if not info.is_empty():
			return TILE + 3.0 - float(info["frame"][1]) + float(info["top_any"]) - 2.0
	return -TILE * (0.8 if _gear_tall.has(e.id) else 0.5)
## A gear frame is 56 by 80 and stands on the bottom middle of its tile.
const GEAR_FRAME := Vector2(56, 80)
const GEAR_SHORT: Array[String] = ["dwarf", "halfling", "gnome"]


## For tools/gear_preview.gd: whether `e` would be drawn from gear frames now.
func _draw_gear_check(e) -> bool:
	return _gear_textures(e).size() > 0


## Draws a character from the frames of what it wears (assets/gear/, made by
## tools/gear_art.py). False, drawing nothing, when any worn piece has no
## frames yet, so a half-drawn outfit never shows.
func _draw_gear(e, origin: Vector2) -> bool:
	var textures: Dictionary = _gear_textures(e)
	if textures.is_empty():
		return false
	var dir_name: String = DIR_NAMES.get(e.heading, "d")
	var rect: Rect2 = _gear_rect(e, origin)
	var shade := Color.WHITE
	if world.effect_left(e, "slowed") > 0:
		shade = SLOWED_TINT
	if e.hidden:
		shade.a = 0.35
	# A "light" glow also brightens the figure a little (GEAR_ART 6.1): the
	# parts drawn overbright in the glow's colour, pulsing with it.
	for aura in _auras_of(e):
		if aura["shape"] == "light" and not old_world_art:
			var c := Color(str(aura["colour"]))
			var t: float = world.tick / float(World.TICKS_PER_SECOND) + _acc + e.id * 1.618
			var k: float = LIGHT_ON_FIGURE * (0.72 + 0.28 * sin(t * 2.4))
			shade = Color(shade.r + k * c.r, shade.g + k * c.g, shade.b + k * c.b, shade.a)
			break
	var disarmed: bool = world.effect_left(e, "disarmed") > 0
	for slot in GEAR_ORDER[dir_name]:
		if textures.has(slot):
			var tone: Color = shade * DISARMED_SHADE if disarmed and slot == "weapon" else shade
			draw_texture_rect(textures[slot], rect, false, tone)
	return true


## A slowed body's cool tint (owner's sheet, 7).
const SLOWED_TINT := Color(0.78, 0.86, 1.0)
## How much a "light" glow brightens the figure at its pulse's peak.
const LIGHT_ON_FIGURE := 0.22


## Where `e`'s gear frames go, `origin` being where its tile is drawn.
func _gear_rect(e, origin: Vector2) -> Rect2:
	var rect := Rect2(origin + Vector2(TILE * 0.5 - GEAR_FRAME.x * 0.5, TILE - 2.0 - 75.0), GEAR_FRAME)
	if e.meditating:
		rect.position.y += 5.0
	return rect


## Glows (docs/GEAR_ART.md 6). The pictures (tools/gear_art.py auras) are 72
## by 96, white on clear, with the gear frame at AURA_FRAME_AT inside; the
## view tints them with the item's colour and adds them to the ground.
const AURA_SIZE := Vector2(72, 96)
const AURA_FRAME_AT := Vector2(8, 12)
## Each shape's centre in its picture (tall body), and how much lower it sits
## on a short body, whose head and waist are lower.
const AURA_CENTRE := {"light": Vector2(36, 47.5), "burst": Vector2(36, 59), "bubble": Vector2(36, 61),
	"sparks": Vector2(36, 48), "embers": Vector2(36, 48), "ring": Vector2(36, 84.5)}
const AURA_SHORT_DROP := {"light": 6.5, "burst": 5.0, "bubble": 5.0, "sparks": 0.0, "embers": 0.0, "ring": 0.0}
## Sparks fall and embers rise (pixels a second), scrolling a picture that
## repeats from bottom to top; each fades in and out by height, in bands of
## AURA_BAND rows (tools/gear_art.py glow_at draws the same).
const SPARKS_SPEED := 24.0
const EMBERS_SPEED := 12.0
const AURA_BAND := 8.0
const AURA_FADES := {"sparks": [[4.0, 0.0], [20.0, 1.0], [74.0, 1.0], [86.0, 0.0]],
	"embers": [[6.0, 0.0], [30.0, 1.0], [72.0, 1.0], [85.0, 0.0]]}
## Larger first, so the larger is behind (GEAR_ART 6.2: two at most).
const AURA_ORDER := ["ring", "burst", "bubble", "embers", "sparks", "light"]


## An item's glow, {} for none.
func _item_aura(item_id: String) -> Dictionary:
	if test_auras.has(item_id):
		return test_auras[item_id]
	return Data.ITEMS.get(item_id, {}).get("aura", {})


## The glows of what `e` holds, larger first: only a weapon and a shield glow.
func _auras_of(e) -> Array:
	var out: Array = []
	for slot in ["weapon", "shield"]:
		var aura: Dictionary = _item_aura(str(e.equipment.get(slot, "")))
		if AURA_CENTRE.has(str(aura.get("shape", ""))):
			out.append(aura)
	if out.size() == 2 and AURA_ORDER.find(out[1]["shape"]) < AURA_ORDER.find(out[0]["shape"]):
		out.reverse()
	return out


## The glow layer, drawn with additive blending onto the ground and under
## everyone: each glowing character's glows, behind where it stands. Only
## characters drawn from gear frames glow.
func _paint_glows(ci: CanvasItem) -> void:
	if world == null:
		return
	var since: int = _prof_start()
	var v: Array[int] = _view_tiles()
	for e in _view_actors(v[0], v[1], v[2], v[3]):
		if not World.is_character(e) and not e.ghost and not e.hidden:
			_draw_boss_glow(ci, e)
		if not World.is_character(e) or e.ghost or (e.hidden and e != world.player):
			continue
		var auras: Array = _auras_of(e)
		if auras.is_empty() or not _draw_gear_check(e):
			continue
		var origin: Vector2 = _visual_pos(e)
		if e.mounted != "":
			origin += Vector2(0, -8)
		var at: Vector2 = _gear_rect(e, origin).position - AURA_FRAME_AT
		var short: bool = e.race_id in GEAR_SHORT
		# Smooth between ticks, and out of step with everyone else's.
		var t: float = world.tick / float(World.TICKS_PER_SECOND) + _acc + e.id * 1.618
		for aura in auras:
			var shape: String = aura["shape"]
			var spot: Vector2 = at + Vector2(0, AURA_SHORT_DROP[shape] if short else 0.0)
			_draw_aura(ci, shape, Color(str(aura["colour"])), spot, t, 0.35 if e.hidden else 1.0)
	_paint_body_fx(ci, v)
	_paint_spell_fx(ci)
	_paint_prop_lights(ci, v)
	_prof_add("_paint_glows", since)


## Holds and the gate on a body, on the overlay (screen space): rooted, a
## green ring with roots; steadied, a thin pale ring; blinded, a grey swirl
## over the head; Homeward Gate's channel, a ring at the feet filling over
## its wait (a blow ends the channel, and the ring with it).
func _paint_hold_marks(ci: Control, e, top: Vector2) -> void:
	if not e.alive:
		return
	var feet: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.9))
	if world.effect_left(e, "rooted") > 0:
		_squashed_arc(ci, feet, 21.0, 0.0, TAU, Color("78a046"), 2.5)
		for k in range(6):
			var a: float = k * TAU / 6.0 + 0.3
			var at: Vector2 = feet + Vector2(cos(a) * 19.0, sin(a) * 8.0)
			ci.draw_line(at, at + Vector2(cos(a) * 4.0, -9.0), Color.BLACK, 4.0)
			ci.draw_line(at, at + Vector2(cos(a) * 4.0, -9.0), Color("5a8232"), 2.0)
	if world.effect_left(e, "steadied") > 0:
		_squashed_arc(ci, feet, 20.0, 0.0, TAU, Color("c8c8d2"), 1.5)
	if world.effect_left(e, "disarmed") > 0:
		# A small cross at the weapon hand (a creature: over its middle).
		var hand: Vector2 = _to_screen(_gear_hand(e)) if _draw_gear_check(e) else feet + Vector2(0, -TILE * 0.6)
		for d in [Vector2(5, 5), Vector2(5, -5)]:
			ci.draw_line(hand - d, hand + d, Color.BLACK, 4.0)
		for d in [Vector2(5, 5), Vector2(5, -5)]:
			ci.draw_line(hand - d, hand + d, Color("dc6e50"), 2.0)
	if world.effect_left(e, "blinded") > 0:
		var head: Vector2 = top + Vector2(0, 14)
		for k in range(3):
			var a0: float = k * 1.05 + world.tick * 0.08
			ci.draw_arc(head, 9.0 + k * 3.0, a0, a0 + 3.8, 12, Color("3c3c46"), 2.0)
	if e.gate_at > 0:
		var wait: float = float(Data.SPELLS["homeward_gate"].get("wait", 100))
		var done: float = clampf(1.0 - float(e.gate_at - world.tick) / wait, 0.0, 1.0)
		_squashed_arc(ci, feet, 26.0, 0.0, TAU, Color(0.25, 0.25, 0.25, 0.9), 2.5)
		_squashed_arc(ci, feet, 26.0, -PI * 0.5, -PI * 0.5 + TAU * done, Color("ffdc78"), 2.5)


## An arc flattened to lie on the ground, with a dark edge.
func _squashed_arc(ci: CanvasItem, centre: Vector2, r: float, a0: float, a1: float, colour: Color, width: float) -> void:
	ci.draw_set_transform(centre, 0.0, Vector2(1.0, 0.42))
	ci.draw_arc(Vector2.ZERO, r, a0, a1, 32, Color.BLACK, width + 2.5)
	ci.draw_arc(Vector2.ZERO, r, a0, a1, 32, colour, width)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Spell visuals (owner, 2026-12-02, sheet "Proposed spell visuals"):
## impacts are short, timed effects; lasting ones are read from each body's
## effects every frame. All added on the glow layer, under the figures, or
## drawn as rings on the overlay next to the paralysed ring.
const SPELL_FX := {
	"hailfall": {"dur": 0.5, "colour": Color("aadcff")},
	"sunwrath": {"dur": 0.3, "colour": Color("ffc850")},
	"glacial_maw": {"dur": 0.3, "colour": Color("78beff")},
	"thunderclap": {"dur": 0.2, "colour": Color("e6ecff")},
	# SPELLS S4-S5 (owner, sheet 2): War Cry's shout, Hallowed Ground's
	# spreading circle, Immolate's fire burst.
	"war_cry": {"dur": 0.6, "colour": Color("e65a32")},
	"hallowed_ground": {"dur": 1.0, "colour": Color("ffdc78")},
	"immolate": {"dur": 0.4, "colour": Color("ff7828")},
}
## Lasting effects drawn as rising motes on the glow layer: [colour, strength].
const BODY_MOTES := {
	"slowed": [Color("5a8ac8"), 1.0],
	"war_cry": [Color("dc5028"), 0.5],
	"blessed": [Color("f0dc96"), 0.7],
	"burning": [Color("ff7828"), 0.8],
}
## A readied blow's glow at the hand (Entity.next_blow "what"): [shape, colour].
const READIED_BLOW := {
	"eclipse": ["light", Color("9650e6")],
	"pierce": ["sparks", Color("96ffaa")],
	"disarm": ["light", Color("ffd76e")],
}
## The weapon hand in a gear frame, by facing (the sheet's figure, facing down).
const GEAR_HAND := {"d": Vector2(14, 37), "u": Vector2(42, 37), "l": Vector2(20, 37), "r": Vector2(36, 37)}
## A disarmed body's weapon, darkened.
const DISARMED_SHADE := Color(0.42, 0.42, 0.46)
var _fx: Array = []


func _fx_now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _paint_spell_fx(ci: CanvasItem) -> void:
	if _fx.is_empty():
		return
	var now: float = _fx_now()
	var keep: Array = []
	for fx in _fx:
		var info: Dictionary = SPELL_FX[fx["spell"]]
		var age: float = (now - float(fx["t0"])) / float(info["dur"])
		if age >= 1.0:
			continue
		keep.append(fx)
		var c: Color = info["colour"]
		var fade: float = 1.0 - age
		var at: Vector2 = fx["at"]
		# A figure-sized glow picture's corner, centred on the struck body.
		var corner: Vector2 = at + Vector2(-AURA_SIZE.x * 0.5, -AURA_SIZE.y + TILE * 0.5 + 6.0)
		match fx["spell"]:
			"hailfall":
				var r: float = (float(Data.SPELLS["hailfall"].get("radius", 2)) + 0.5) * TILE
				var feet: Vector2 = at + Vector2(0, TILE * 0.4)
				for k in range(2):
					var rr: float = r * (0.7 + 0.3 * age) - k * 12.0
					ci.draw_set_transform(feet, 0.0, Vector2(1.0, 0.45))
					ci.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 40, Color(c.r * fade, c.g * fade, c.b * fade, 1.0), 2.0)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				for off in [Vector2(-r * 0.5, 0), Vector2(0, -8), Vector2(r * 0.5, 4)]:
					_draw_aura(ci, "sparks", Color(c.r * fade, c.g * fade, c.b * fade), corner + off, now * 3.0, 1.0)
			"sunwrath", "glacial_maw", "immolate":
				_draw_aura(ci, "burst", Color(c.r * fade, c.g * fade, c.b * fade), corner, now, 1.0)
			"war_cry":
				# Two red rings leaving the feet.
				var feet: Vector2 = at + Vector2(0, TILE * 0.4)
				for k in range(2):
					var rr: float = (20.0 + 40.0 * age) - k * 12.0
					if rr > 0.0:
						ci.draw_set_transform(feet, 0.0, Vector2(1.0, 0.42))
						ci.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 40, Color(c.r * fade, c.g * fade, c.b * fade, 1.0), 2.5)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"hallowed_ground":
				# A gold circle spreading over the spell's reach, and a glow
				# at the caster's feet.
				var reach: float = (float(Data.SPELLS["hallowed_ground"].get("reach", 5)) + 0.5) * TILE
				var feet: Vector2 = at + Vector2(0, TILE * 0.4)
				var rr: float = reach * minf(1.0, 0.25 + age * 1.5)
				ci.draw_set_transform(feet, 0.0, Vector2(1.0, 0.42))
				ci.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 64, Color(c.r * fade, c.g * fade, c.b * fade, 1.0), 2.5)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				_draw_aura(ci, "ring", Color(c.r * fade * 0.6, c.g * fade * 0.6, c.b * fade * 0.6), corner, now, 1.0)
			"thunderclap":
				_draw_aura(ci, "light", Color(c.r * fade * 1.4, c.g * fade * 1.4, c.b * fade * 1.4), corner, now, 1.0)
				var top: Vector2 = at + Vector2(0, -TILE * 2.6)
				var pts := PackedVector2Array([top + Vector2(6, 0), top + Vector2(-4, 18), top + Vector2(8, 26), at + Vector2(-2, -TILE * 0.6)])
				ci.draw_polyline(pts, Color(fade, fade, fade, 1.0), 2.0)
	_fx = keep


## Lasting effects on bodies in view, on the glow layer: a ward's faint
## bubble, slow blue motes on the slowed, a cool shimmer round your own
## veiled figure (others veiled are not seen at all).
func _paint_body_fx(ci: CanvasItem, v: Array[int]) -> void:
	var t: float = world.tick / float(World.TICKS_PER_SECOND) + _acc
	for e in _view_actors(v[0], v[1], v[2], v[3]):
		if not e.alive or e.effects.is_empty() or (e.hidden and e != world.player):
			continue
		var origin: Vector2 = _visual_pos(e)
		var corner: Vector2 = _gear_rect(e, origin).position - AURA_FRAME_AT
		if world.effect_left(e, "warded") > 0:
			_draw_aura(ci, "bubble", Color("78c8ff"), corner, t + e.id, 0.6)
		for effect in BODY_MOTES:
			if world.effect_left(e, effect) > 0:
				_draw_aura(ci, "embers", BODY_MOTES[effect][0], corner, t + e.id + effect.length(), BODY_MOTES[effect][1])
		if e == world.player and world.effect_left(e, "veiled") > 0:
			_draw_aura(ci, "light", Color("4a5a80"), corner, t, 1.0)
	# A readied blow (SPELLS S4-S5): a small glow at the weapon hand while
	# it waits, on anyone drawn from gear frames.
	for e in _view_actors(v[0], v[1], v[2], v[3]):
		if not e.alive or e.next_blow.is_empty() or (e.hidden and e != world.player):
			continue
		var blow: Dictionary = e.next_blow
		if world.tick > int(blow.get("until", 0)) or int(blow.get("left", 0)) <= 0:
			continue
		var look: Array = READIED_BLOW.get(str(blow.get("what", "")), [])
		if look.is_empty() or not _draw_gear_check(e):
			continue
		var hand: Vector2 = _gear_hand(e)
		var shape: String = look[0]
		var s := 0.55
		ci.draw_set_transform(hand - AURA_CENTRE[shape] * s, 0.0, Vector2(s, s))
		_draw_aura(ci, shape, look[1], Vector2.ZERO, t + e.id, 1.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Where `e`'s weapon hand is, in world units (a gear figure).
func _gear_hand(e) -> Vector2:
	var origin: Vector2 = _visual_pos(e)
	if e.mounted != "":
		origin += Vector2(0, -8)
	return _gear_rect(e, origin).position + GEAR_HAND.get(DIR_NAMES.get(e.heading, "d"), GEAR_HAND["d"])


## Props that give light (index "light": {"radius", "colour"}, a colour per
## look allowed): the light glow picture, grown to the radius, added round
## the flame or the stone; fire (torches, braziers, or "flicker": true)
## flickers, the rest holds steady. At most PROP_LIGHTS_MAX, nearest you
## first, so a crowded dungeon stays cheap.
const PROP_LIGHTS_MAX := 24
## How far the light picture's glow reaches from its centre, in its pixels.
const LIGHT_PIC_REACH := 19.0


func _paint_prop_lights(ci: CanvasItem, v: Array[int]) -> void:
	var tex = _art.texture("gear/aura/light")
	if tex == null:
		return
	var r: Vector2i = _prop_reach()
	var found: Array = []
	for at in world.map.props_in(Rect2i(v[0] - r.x - 2, v[1] - 2, v[2] - v[0] + 5 + 2 * r.x, v[3] - v[1] + 5 + r.y)):
		if _prop_info(world.map.props[at]).has("light"):
			found.append(at)
	if found.is_empty():
		return
	var me: Vector2i = world.player.pos
	found.sort_custom(func(a, b): return (a - me).length_squared() < (b - me).length_squared())
	var t: float = world.tick / float(World.TICKS_PER_SECOND) + _acc
	for i in range(mini(found.size(), PROP_LIGHTS_MAX)):
		var at: Vector2i = found[i]
		var kind: String = world.map.props[at]
		var info: Dictionary = _prop_info(kind)
		var light: Dictionary = info["light"]
		var pics: Array = _prop_set(kind)
		var look: int = _prop_look(kind, at, maxi(1, pics.size())) if not info.has("frames") else 0
		var c = light.get("colour", "ffffff")
		var colour := Color(str(c[look % c.size()]) if c is Array else str(c))
		var k := 0.62
		if bool(info.get("flicker", kind.contains("torch") or kind.contains("brazier"))):
			var h: float = float(absi(at.x * 31 + at.y * 17) % 97)
			k *= 0.82 + 0.12 * sin(t * 11.0 + h) + 0.06 * sin(t * 17.3 + h * 2.0)
		# Its centre: the upper part of the drawn box (the flame, the stone).
		var size := Vector2(float(info["size"][0]), float(info["size"][1]))
		var base := Vector2(float(info["base"][0]), float(info["base"][1]))
		var box: Array = info.get("box", [0, 0, size.x, size.y])
		var spot := Vector2((float(box[0]) + float(box[2])) * 0.5, float(box[1]) + (float(box[3]) - float(box[1])) * 0.25)
		var centre: Vector2 = Vector2(at) * TILE + Vector2(TILE * 0.5, TILE) - base + spot
		var grow: float = float(light.get("radius", 40)) / LIGHT_PIC_REACH
		ci.draw_set_transform(centre, 0.0, Vector2(grow, grow))
		ci.draw_texture_rect(tex, Rect2(-AURA_CENTRE["light"], AURA_SIZE), false, Color(colour.r * k, colour.g * k, colour.b * k, 1.0))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Bosses (docs/world-art B3.4): the light glow behind each, in a bright
## version of the boss's own colour, grown to its frame and centred on its
## body. Only with the creature frames (the older sprites have none).
func _draw_boss_glow(ci: CanvasItem, e) -> void:
	if old_world_art or not bool(Data.NPCS.get(e.template, {}).get("boss", false)):
		return
	var info: Dictionary = _creature_info(e.template)
	var tex = _art.texture("gear/aura/light")
	if info.is_empty() or tex == null:
		return
	var rect: Rect2 = _creature_rect(_visual_pos(e), info)
	var bb: Array = info["bbox"]
	var body: Vector2 = rect.position + Vector2(float(bb[0]) + float(bb[2]), float(bb[1]) + float(bb[3])) * 0.5
	var grow: float = maxf(rect.size.x / GEAR_FRAME.x, rect.size.y / GEAR_FRAME.y) * 1.15
	var own := Color(str(Data.NPCS[e.template]["color"]))
	var colour: Color = Color.from_hsv(own.h, clampf(own.s, 0.35, 0.85), 1.0)
	var t: float = world.tick / float(World.TICKS_PER_SECOND) + _acc + e.id * 1.618
	var k: float = 0.72 + 0.28 * sin(t * 2.4)
	var centre: Vector2 = AURA_CENTRE["light"]
	ci.draw_set_transform(body, 0.0, Vector2(grow, grow))
	ci.draw_texture_rect(tex, Rect2(-centre, AURA_SIZE), false, Color(colour.r * k, colour.g * k, colour.b * k, 1.0))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The boss fighting you, or null: a living boss in view whose target you
## are, who holds a grudge against you, or whom you have targeted.
func _boss_fighting_you():
	var p = world.player
	var v: Array[int] = _view_tiles()
	for e in _view_actors(v[0], v[1], v[2], v[3]):
		if e.alive and not World.is_character(e) and bool(Data.NPCS.get(e.template, {}).get("boss", false)):
			if e.target_id == p.id or e.threat.has(p.id) or _target == e:
				return e
	return null


## Its health across the top of the view, framed, with its name (docs/world-art
## B3.4): clear of the quest card at the top right.
func _paint_boss_bar(ci: Control) -> void:
	var boss = _boss_fighting_you()
	if boss == null:
		return
	var size := Vector2(300, 18)
	var at := Vector2(VIEW.position.x + VIEW.size.x * 0.5 - size.x * 0.5 - 60.0, VIEW.position.y + 14.0)
	ci.draw_rect(Rect2(at - Vector2(4, 4), size + Vector2(8, 8)), Color(INK.r, INK.g, INK.b, 0.85))
	ci.draw_rect(Rect2(at - Vector2(4, 4), size + Vector2(8, 8)), BRASS, false, 1.5)
	_paint_bar(ci, at, size, boss.hp, boss.max_hp, BAR_HEALTH, boss.display_name)


## One glow, its picture's corner at `at`: the light pulses, the burst
## turns, the bubble drifts, the sparks fall, the embers rise, the ring
## breathes.
func _draw_aura(ci: CanvasItem, shape: String, colour: Color, at: Vector2, t: float, strength: float) -> void:
	var tex = _art.texture("gear/aura/" + shape)
	if tex == null:
		return
	var tint := Color(colour.r, colour.g, colour.b, strength)
	match shape:
		"light":
			var k: float = 0.72 + 0.28 * sin(t * 2.4)
			tint = Color(colour.r * k, colour.g * k, colour.b * k, strength)
			ci.draw_texture_rect(tex, Rect2(at, AURA_SIZE), false, tint)
		"burst":
			var centre: Vector2 = AURA_CENTRE["burst"]
			ci.draw_set_transform(at + centre, t * 0.3, Vector2.ONE)
			ci.draw_texture_rect(tex, Rect2(-centre, AURA_SIZE), false, tint)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"bubble":
			# Its picture is lit nearly all over: at full strength it turns a
			# light floor white, so it is added at a little over half.
			var drift := Vector2(sin(t * 0.9) * 1.5, sin(t * 0.63 + 1.0) * 1.2)
			tint = Color(colour.r * 0.55, colour.g * 0.55, colour.b * 0.55, strength)
			ci.draw_texture_rect(tex, Rect2(at + drift, AURA_SIZE), false, tint)
		"sparks", "embers":
			# The picture scrolled by `shift` rows, wrapping, band by band so
			# each band can fade by its height.
			var shift: float = fposmod(t * (SPARKS_SPEED if shape == "sparks" else -EMBERS_SPEED), AURA_SIZE.y)
			var y0 := 0.0
			while y0 < AURA_SIZE.y:
				var k: float = _aura_fade(shape, y0 + AURA_BAND * 0.5)
				if k > 0.0:
					var band_tint := Color(colour.r, colour.g, colour.b, strength * k)
					var src: float = fposmod(y0 - shift, AURA_SIZE.y)
					var first: float = minf(AURA_BAND, AURA_SIZE.y - src)
					ci.draw_texture_rect_region(tex, Rect2(at + Vector2(0, y0), Vector2(AURA_SIZE.x, first)), Rect2(0, src, AURA_SIZE.x, first), band_tint)
					if first < AURA_BAND:
						ci.draw_texture_rect_region(tex, Rect2(at + Vector2(0, y0 + first), Vector2(AURA_SIZE.x, AURA_BAND - first)), Rect2(0, 0, AURA_SIZE.x, AURA_BAND - first), band_tint)
				y0 += AURA_BAND
		"ring":
			# Round the feet, breathing a little in size and strength.
			var z: float = 1.0 + 0.06 * sin(t * 1.8)
			var k: float = 0.75 + 0.25 * sin(t * 1.8 + 1.0)
			var feet: Vector2 = AURA_CENTRE["ring"]
			ci.draw_set_transform(at + feet, 0.0, Vector2(z, z))
			ci.draw_texture_rect(tex, Rect2(-feet, AURA_SIZE), false, Color(colour.r * k, colour.g * k, colour.b * k, strength))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## How strongly the sparks or embers show at row `y` of their picture, 0 to 1.
func _aura_fade(shape: String, y: float) -> float:
	var stops: Array = AURA_FADES[shape]
	if y <= stops[0][0]:
		return stops[0][1]
	for i in range(stops.size() - 1):
		if y <= stops[i + 1][0]:
			var a: Array = stops[i]
			var b: Array = stops[i + 1]
			return lerpf(a[1], b[1], (y - a[0]) / (b[0] - a[0]))
	return stops[-1][1]


## The frame timers (docs/VIEW.md V0): nothing is read or kept when off.
func _prof_start() -> int:
	return Time.get_ticks_usec() if _prof_on else 0


func _prof_add(part: String, since: int) -> void:
	if _prof_on:
		frame_prof[part] = int(frame_prof.get(part, 0)) + Time.get_ticks_usec() - since


## The frame of each part `e` wears, by slot, for its facing and step; empty
## when any worn piece has none.
func _gear_textures(e) -> Dictionary:
	var looks := {}
	for slot in ["armor", "helmet", "shield", "weapon"]:
		var id: String = str(e.equipment.get(slot, ""))
		if id == "":
			continue
		var look: String = str(Data.ITEMS.get(id, {}).get("gear", ""))
		if look == "":
			return {}
		looks[slot] = look
	if not looks.has("armor"):
		looks["armor"] = "bare"
	var body: String = "short" if e.race_id in GEAR_SHORT else "tall"
	var dir_name: String = DIR_NAMES.get(e.heading, "d")
	var frame := 0
	if e.move_delay > 0 and world.tick - e.moved_tick < e.move_delay:
		frame = 1 + (world.tick / 3) % 4
	# A strike or a cast shows over standing and walking (GEAR_ART 8.3, A4);
	# if any part lacks that frame, the plain one, so nobody flickers to
	# the older sprite.
	var act: int = _action_frame(e)
	if act > 0:
		var acting: Dictionary = _gear_textures_at(looks.duplicate(), e, "%s_%s_%d" % [body, dir_name, act])
		if not acting.is_empty():
			return acting
	return _gear_textures_at(looks, e, "%s_%s_%d" % [body, dir_name, frame])


## `e` standing, facing down, from its gear frames, cut to its outline, as
## one texture (the creation screen's portrait); null when a piece has none.
func _figure_texture(e):
	var looks := {}
	for slot in ["armor", "helmet", "shield", "weapon"]:
		var id: String = str(e.equipment.get(slot, ""))
		if id == "":
			continue
		var look: String = str(Data.ITEMS.get(id, {}).get("gear", ""))
		if look == "":
			return null
		looks[slot] = look
	if not looks.has("armor"):
		looks["armor"] = "bare"
	var body: String = "short" if e.race_id in GEAR_SHORT else "tall"
	var parts: Dictionary = _gear_textures_at(looks, e, "%s_d_0" % body)
	if parts.is_empty():
		return null
	var image := Image.create(int(GEAR_FRAME.x), int(GEAR_FRAME.y), false, Image.FORMAT_RGBA8)
	for slot in GEAR_ORDER["d"]:
		if parts.has(slot):
			var part: Image = parts[slot].get_image()
			part.convert(Image.FORMAT_RGBA8)
			image.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i.ZERO)
	var used: Rect2i = image.get_used_rect()
	return ImageTexture.create_from_image(image.get_region(used) if used.size.x > 0 else image)


## The frames of `looks` (by slot) and the head ending in `tail`; {} when
## any is missing.
func _gear_textures_at(looks: Dictionary, e, tail: String) -> Dictionary:
	# The head: its own race, gender and face when drawn, else the nearest.
	var gender: String = "f" if e.gender == "female" else "m"
	for head in ["%s_%s_%d" % [e.race_id, gender, e.head], "%s_m_0" % e.race_id, "human_m_0"]:
		if _art.texture("gear/head/%s/%s" % [head, tail]) != null:
			looks["head"] = head
			break
	var textures := {}
	for slot in looks:
		var tex = _art.texture("gear/%s/%s/%s" % [slot, looks[slot], tail])
		if tex == null:
			return {}
		textures[slot] = tex
	if not textures.has("head"):
		return {}
	return textures


## Strike and cast frames (GEAR_ART 8.3): a blow shows the wind-up (5) then
## the blow (6) over the same few ticks as the swing's arc; a spell shows the
## cast (7) for CAST_SHOW ticks. 0 when neither. A cast is seen as the
## caster's cast_at moving forward (World.cooldown_left "cast"), so the rules
## need no new field.
const STRIKE_TICKS := 4
const CAST_SHOW := 6
var _cast_seen := {}


func _action_frame(e) -> int:
	if old_world_art:
		return 0
	var swing: int = world.cooldown_left(e, "attack")
	var since: int = World.ATTACK_DELAY - swing
	if swing > 0 and since >= 0 and since < STRIKE_TICKS:
		return 5 if since < STRIKE_TICKS / 2 else 6
	var seen: Array = _cast_seen.get(e.id, [e.cast_at, -1000])
	if e.cast_at > int(seen[0]) and _cast_seen.has(e.id):
		seen = [e.cast_at, world.tick]
	elif e.cast_at != int(seen[0]):
		seen = [e.cast_at, int(seen[1])]
	_cast_seen[e.id] = seen
	return 7 if world.tick - int(seen[1]) < CAST_SHOW else 0


## The meditation aura (owner, 2026-11-30): it changes every 10 levels,
## from a faint ring to a crown of light, and pulses as mana comes back.
func _draw_meditation(e, origin: Vector2) -> void:
	var tier: int = clampi(int(e.level) / 10, 0, 5)
	var feet: Vector2 = origin + Vector2(TILE * 0.5, TILE * 0.85)
	var t: float = world.tick / 20.0 + _acc
	var pulse: float = 0.5 + 0.5 * sin(t * 3.0)
	match tier:
		0:
			# Levels 1-9: a soft blue ring that breathes.
			draw_arc(feet, 12.0 + pulse * 3.0, 0.0, TAU, 24, Color(0.5, 0.7, 1.0, 0.5 + 0.3 * pulse), 2.0)
		1:
			# 10-19: the ring and two motes circling.
			draw_arc(feet, 14.0, 0.0, TAU, 24, Color(0.5, 0.75, 1.0, 0.6), 2.0)
			for k in range(2):
				var a: float = t * 2.0 + k * PI
				draw_circle(feet + Vector2(cos(a) * 16.0, sin(a) * 6.0 - 10.0), 2.5, Color(0.75, 0.9, 1.0, 0.9))
		2:
			# 20-29: green motes rising.
			draw_arc(feet, 15.0, 0.0, TAU, 28, Color(0.45, 0.9, 0.55, 0.55), 2.0)
			for k in range(5):
				var rise: float = fposmod(t * 18.0 + k * 9.0, 36.0)
				draw_circle(feet + Vector2(-12.0 + k * 6.0, -rise), 2.0, Color(0.6, 1.0, 0.6, 1.0 - rise / 36.0))
		3:
			# 30-39: a turning violet circle of runes.
			var pts := PackedVector2Array()
			for k in range(7):
				var a: float = t * 0.8 + k * TAU / 6.0
				pts.append(feet + Vector2(cos(a) * 18.0, sin(a) * 7.0))
			draw_polyline(pts, Color(0.75, 0.5, 1.0, 0.8), 2.0)
			draw_arc(feet, 20.0, 0.0, TAU, 32, Color(0.6, 0.4, 1.0, 0.35 + 0.3 * pulse), 1.5)
		4:
			# 40-49: golden rays.
			for k in range(8):
				var a: float = t * 0.6 + k * TAU / 8.0
				draw_line(feet + Vector2(cos(a), sin(a) * 0.4) * 10.0, feet + Vector2(cos(a), sin(a) * 0.4) * (20.0 + pulse * 6.0), Color(1.0, 0.85, 0.35, 0.7), 2.0)
			draw_arc(feet, 12.0, 0.0, TAU, 24, Color(1.0, 0.9, 0.5, 0.7), 2.0)
		_:
			# 50: a double crown of light with orbs.
			draw_arc(feet, 14.0, 0.0, TAU, 28, Color(1.0, 0.95, 0.8, 0.8), 2.0)
			draw_arc(feet, 22.0 + pulse * 2.0, 0.0, TAU, 36, Color(1.0, 0.85, 0.4, 0.6), 2.0)
			for k in range(4):
				var a: float = t * 1.5 + k * TAU / 4.0
				draw_circle(feet + Vector2(cos(a) * 22.0, sin(a) * 9.0 - 14.0), 3.0, Color(1.0, 0.95, 0.7, 0.95))


## The character's states as small badges at the bottom left of the view:
## safe mode, meditating, hidden, well fed, carrying the Relic, renegade,
## beginner, warded by a Knot.
func _paint_badges(ci: Control) -> void:
	var p = world.player
	var badges: Array = []
	badges.append(["SAFE", Color("5fae5f")] if p.safe_mode else ["UNSAFE", Color("d0503a")])
	if p.mounted != "":
		badges.append(["MOUNTED", Color("c89a5a")])
	if p.sailing:
		badges.append(["SAILING", Color("6aa8d8")])
	if p.meditating:
		badges.append(["MEDITATING", Color("6a8fe0")])
	if p.hidden:
		badges.append(["HIDDEN", Color("8a8a96")])
	if p.effects.has("well_fed"):
		badges.append(["WELL FED", Color("d0a040")])
	if p.carrying == "relic":
		badges.append(["RELIC", Color("e8c050")])
	if p.side == "unsworn":
		badges.append(["RENEGADE", Color("b03030")])
	if p.newcomer:
		badges.append(["BEGINNER", Color("a0c8a0")])
	# Carrying a Warding Knot (docs/ITEMS.md I8): a death will not cost the bag.
	var knots: int = int(p.inventory.get("warding_knot", 0))
	if knots > 0:
		badges.append(["WARDED" if knots == 1 else "WARDED x%d" % knots, Color("b89cff")])
	var at := Vector2(VIEW.position.x + 10.0, VIEW.end.y - 88.0)
	for b in badges:
		var text: String = b[0]
		var width: float = 12.0 + text.length() * 7.5
		var box := Rect2(at, Vector2(width, 18.0))
		ci.draw_rect(box, Color(0, 0, 0, 0.6))
		ci.draw_rect(box, b[1], false, 1.5)
		ci.draw_string(_font, at + Vector2(6, 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, b[1])
		at.x += width + 6.0


## A horse under its rider, by its tier's colour, facing the rider's way.
func _draw_horse(e, origin: Vector2) -> void:
	var coat: Color = {"riding_horse": Color("8a5a32"), "war_horse": Color("4a3a30"), "destrier": Color("d8d0c0")}.get(e.mounted, Color("8a5a32"))
	var side: float = -1.0 if e.heading == Vector2i(-1, 0) else 1.0
	var body := Rect2(origin + Vector2(4, 16), Vector2(24, 11))
	draw_rect(Rect2(origin + Vector2(6, 30), Vector2(20, 3)), Color(0, 0, 0, 0.3))
	for leg in [7.0, 11.0, 21.0, 25.0]:
		draw_rect(Rect2(origin + Vector2(leg - 1.5, 25), Vector2(3, 7)), coat.darkened(0.3))
	draw_rect(body, coat)
	var head_x: float = 26.0 if side > 0 else 0.0
	draw_rect(Rect2(origin + Vector2(head_x, 10), Vector2(7, 9)), coat)
	draw_rect(Rect2(origin + Vector2(head_x + (1.0 if side > 0 else 2.0), 10), Vector2(4, 3)), coat.darkened(0.45))


## A rowboat under its rower (a drawn boat until the art pass).
func _draw_boat(origin: Vector2) -> void:
	var hull := PackedVector2Array([origin + Vector2(2, 22), origin + Vector2(30, 22), origin + Vector2(26, 31), origin + Vector2(6, 31)])
	draw_colored_polygon(hull, Color("7a5230"))
	draw_line(origin + Vector2(2, 22), origin + Vector2(30, 22), Color("a87a4a"), 2.0)
	draw_line(origin + Vector2(0, 26), origin + Vector2(8, 34), Color("c8a878"), 2.0)
