extends Node2D
## Renderer, camera, input and HUD. Owns no game rules: it feeds intents into
## the simulation and draws whatever state the simulation holds.

const SoundLayer = preload("res://view/sound.gd")
const Daylight = preload("res://view/daylight.gd")
const Fire = preload("res://view/fire.gd")
const Glow = preload("res://view/glow.gd")
const NpcMemory = preload("res://view/npc_memory.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const World = preload("res://sim/world.gd")
const Rules = preload("res://sim/link/rules.gd")
const LocalLink = preload("res://sim/link/local_link.gd")
const Online = preload("res://view/online.gd")
const SettingsScreen = preload("res://view/settings_screen.gd")
const Bindings = preload("res://view/bindings.gd")
const Chat = preload("res://view/chat.gd")
const Friends = preload("res://view/friends.gd")
const PlayerTrade = preload("res://view/trade.gd")
const Tiles = preload("res://sim/tiles.gd")
const Art = preload("res://view/art.gd")
const MapScreen = preload("res://view/map_screen.gd")
const Actors = preload("res://view/actors.gd")
const Ground = preload("res://view/ground.gd")
const Creation = preload("res://view/creation.gd")
const Interface = preload("res://view/interface.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const Quests = preload("res://sim/quests.gd")
const Armies = preload("res://sim/armies.gd")
const Group = preload("res://sim/ai/group.gd")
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
	Tiles.PAVING: ["paving", 4], Tiles.STREET: ["street", 4], Tiles.PLANKS: ["planks", 4],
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
	"miss": "miss", "block": "block", "effect": "spell", "shot": "miss", "heal": "heal", "level": "level", "death": "death",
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
## PO15 B: gold headings: bright gold with a darker gold edge, outlined dark; and the side colours of names in chat.
const GOLD_TOP := Color("ffee96")
const GOLD_BOTTOM := Color("d6962c")
const GOLD_OUTLINE := Color("0a0602")
const SIDE_NAME_COLOURS := {"concord": Color("96c6f5"), "host": Color("ec9870"), "unsworn": Color("ccc8c2")}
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
	Tiles.PAVING: "tile_floor", Tiles.STREET: "tile_road", Tiles.PLANKS: "tile_dirt",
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
	Tiles.PAVING: Color("b9a37a"), Tiles.STREET: Color("8d7a58"), Tiles.PLANKS: Color("7d5a36"),
}
const BAND_BELOW := Color("7fc46a")
const BAND_NEAR := Color("e0c050")
const BAND_ABOVE := Color("e05a4a")

var snap
## The link's world, for tools/playtest.gd only: the robot reaches into the
## game to set up and check. Nothing in view/ reads it.
var world:
	get: return link.world if link != null else null
## The seam to the game (sim/link): every action goes up through `link`,
## everything seen comes down in `snap`, this frame's snapshot of it.
var link
## The start menu comes first; the robot and the tools turn it off.
var show_start := true
## The online part's state (view/online.gd); empty when playing offline.
var _online := {}
## The settings screen while it is open (view/settings_screen.gd), its controls.
var _settings = null
## Every key the game reads (view/bindings.gd), from settings.cfg [keys].
var keys = Bindings.new()
var _settings_ui := {}
var _new_button: Button
## The side-panel buttons that name a key (relabelled when the keys change).
var _key_buttons: Array = []
## The chat line (view/chat.gd) and who whispered last, for /r.
var _chat_edit: LineEdit = null
var _last_whisper := ""
## The friends window (view/friends.gd): {"panel", "rows", "name", "sig"}.
var _friends: Dictionary = {}
## The player-to-player trade window (view/trade.gd).
var _ptrade: Dictionary = {}
var _art = Art.new()
var _acc := 0.0
## Seconds since the snapshot last changed tick: a body's step blends on this
## clock, not on the client's own beat, so it stays smooth when snapshots come
## every 100 ms instead of 50 (SCALE S3). Capped, so a late one does not
## carry bodies on past their tile.
var _view_acc := 0.0
var _view_tick := -1
const VIEW_ACC_MAX := 0.25
## Ticks between the last two snapshots: 1 at 20 Hz, 2 when the server sends
## every second tick (SCALE S3).
var _view_gap := 1
## Per body, when snapshots are sparse: where it was drawn when the snapshot
## came, and where it is now (tiles); it is drawn sliding between them over
## the gap, because a body can have moved two tiles in between and `prev_pos`
## remembers only the last.
var _blend := {}
var _blend_zone := ""
## Seconds of view time, never reset: a body's own blend starts at one point of it.
var _view_clock := 0.0
## Per body, where and when the view last saw it change place.
var _last_move := {}
## A body that changed after this many ticks still is one the server held back.
const HELD_GAP_MAX := 10
## Farther than this (tiles) it is a jump (a gate, a teleport), not a walk.
const BLEND_JUMP := 4.0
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
var _slot_box: StyleBox
## PO15 B: the quick slots' brass rim, and the glowing rim of a chosen slot.
var _hot_box: StyleBox
var _slot_lit: StyleBox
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
## Per console line: [start, length, colour] of a name to colour by side, or [].
var _log_marks: Array = []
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
## Soft edges between kinds of ground (view/ground.gd); the tiles' edge overlays are cached a few seconds.
var soft_edges := true
var _edge_cache := {}
var _edge_zone := ""
## Each tile kind's new pictures (WORLD_TILES), [] when one is missing.
var _world_tiles := {}
## Each tree kind's pictures (TREE_PROPS), [] when one is missing.
var _tree_pics := {}
## The layers drawn before this node (show_behind_parent): the ground, then
## the glows added onto it, so everyone stands in front of both.
var _ground_layer: Node2D
## The dungeons stay dimmed for now (owner, 2026-12-04: "dim for now on dungeons"); white here takes the dim away.
const FLOOR_AMBIENT := Color(0.66, 0.68, 0.78)
var _glow_layer: Node2D
## The lights in view this frame, for both glow passes.
var _lights: Array = []
var _light_top: Node2D
## Multiplies a flame's colours so the night's tint does not dim it.
var _fire_bright := Color.WHITE
var _daylight: CanvasModulate
## Off in the robots' pixel checks, which must not depend on the hour.
var night_enabled := true
## A fixed hour for the tint (screenshots); negative: the computer's clock.
var hour_override := -1.0
## The character sheet's skill groups.
const SKILL_GROUPS := [
	["Combat", ["melee", "brawling", "stabbing", "evasion", "defense", "archery", "throwing", "magic", "resistance"]],
	["Body and mind", ["meditation", "survival", "hiding", "luck"]],
	["Gathering", ["woodcutting", "mining", "fishing", "herbalism"]],
	["Trades", ["smithing", "carpentry", "tailoring", "alchemy", "cooking"]],
]
var _save_thread: Thread = null
## A save being copied a few zones a frame, and how many times it began again.
var _save_job := {}
var _save_tries := 0
## Zones copied a frame.
const SAVE_PIECE := 2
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
var _sound: Node2D
## Where each friendly NPC was last seen (the map screen; near-only updates).
var npc_memory = NpcMemory.new()
var _step_pos := Vector2i(-1, -1)
var _step_zone := ""
var _amb_check := 0.0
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
	# The halo over the props and bodies: after the world, added too.
	_light_top = Painter.new()
	_light_top.painter = _paint_light_top
	_light_top.material = add_light
	_light_top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_light_top)
	# Night (PO12): the world's tint by the clock; the HUD is on its own layer.
	_daylight = CanvasModulate.new()
	add_child(_daylight)
	_camera.zoom = Vector2(ZOOM, ZOOM)
	# The game view is not the whole window, so the camera is shifted to keep
	# the character in the middle of the view, not of the screen.
	_camera.offset = (SCREEN * 0.5 - VIEW.get_center()) / ZOOM
	_sound = SoundLayer.new()
	add_child(_sound)
	# Every button clicks, the ones made later too.
	get_tree().node_added.connect(func(n: Node):
		if n is BaseButton:
			n.pressed.connect(func(): _play("click", null, "interface")))
	var tune = _art.sound("music")
	if tune is AudioStreamWAV:
		tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tune.loop_end = int(tune.get_length() * tune.mix_rate)
		_sound.fallback = tune
		_sound.music("wilds")
	var settings := ConfigFile.new()
	if settings.load(settings_path) == OK:
		sound_on = bool(settings.get_value("audio", "sound_on", false))
	_apply_sound()
	SettingsScreen.apply(self, SettingsScreen.read(settings_path))
	keys = Bindings.new(settings_path)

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

	if show_start:
		Online.show_start(self)
	else:
		_start_offline()


## Called when a server says this game is too old to play on it (docs/SERVER.md
## 15). `info`: {"reason": "app" | "pack" | "wire", "app", "pack", "min_app",
## "min_pack", "wire"} (the server's numbers). The login screen already shows
## "A new version is needed"; the Client line's update screen (docs/CLIENT.md
## CL6) fills this in: back to the boot scene, which checks the manifest and
## applies an app or content update, then returns here.
func _on_update_needed(_info: Dictionary) -> void:
	get_tree().change_scene_to_file("res://scenes/boot.tscn")


## Relabels the buttons that show a key after the keys were changed.
func refresh_key_labels() -> void:
	for b in _key_buttons:
		if is_instance_valid(b) and b != _sound_button:
			b.text = "%s  %s" % [b.get_meta("name"), keys.text(b.get_meta("action"))]
	_apply_sound()


## Is a text field being typed in? Then the game's own keys wait.
func _chat_typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


func open_friends() -> void:
	if _friends.is_empty() or snap == null:
		return
	_friends["panel"].visible = true
	_friends["sig"] = ""
	Friends.refresh(self, _friends)


## The trade key or button: ask someone, or leave the trade (which cancels it).
func toggle_trade() -> void:
	if not _ptrade.is_empty():
		PlayerTrade.toggle(self, _ptrade)


func close_trade() -> void:
	if not _ptrade.is_empty() and _ptrade["panel"].visible:
		PlayerTrade.close(self, _ptrade)


func close_friends() -> void:
	if not _friends.is_empty():
		_friends["panel"].visible = false
		_friends["name"].release_focus()


## The chat line, ready to whisper to `name`.
func whisper_to(name: String) -> void:
	_chat_open()
	if _chat_edit != null and _chat_edit.visible:
		_chat_edit.text = "/w \"%s\" " % name
		_chat_edit.caret_column = _chat_edit.text.length()


func _chat_open() -> void:
	if _chat_edit == null or _chat_edit.visible or _creation != null or snap == null:
		return
	_chat_edit.text = ""
	_chat_edit.visible = true
	_chat_edit.grab_focus.call_deferred()


func _chat_close() -> void:
	if _chat_edit != null:
		_chat_edit.visible = false
		_chat_edit.release_focus()


func _chat_send(line: String) -> void:
	var m: Dictionary = Chat.parse(line, _last_whisper)
	if m.has("error"):
		if str(m["error"]) != "":
			_say(str(m["error"]))
			return
	elif m.has("report"):
		link.social_op("report", str(m["report"]), str(m["reason"]))
	elif m.has("trade"):
		if _online.is_empty():
			_say("Nobody to trade with: trading needs the online game.")
		else:
			link.trade_op("ask", {"name": str(m["trade"])})
	else:
		link.chat(str(m["channel"]), str(m["to"]), str(m["text"]))
	_chat_close()


func open_keys() -> void:
	SettingsScreen.open_keys(self)


func open_settings() -> void:
	SettingsScreen.open(self)


func close_settings() -> void:
	SettingsScreen.close(self)


## The game as it was: the saved character, or the creation screen.
func _start_offline() -> void:
	if FileAccess.file_exists(save_path):
		var data = _read_save(save_path)
		if typeof(data) == TYPE_DICTIONARY and typeof(data.get("player")) == TYPE_DICTIONARY:
			_start_world(str(data["player"].get("class_id", "wanderer")), str(data["player"].get("race_id", "human")))
			if link.load_state(data):
				snap = link.snapshot()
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
	var others: Array = []
	for zone_name in world_index["maps"]:
		if zone_name != start:
			others.append(MapLoader.load_file(MAP_DIR + str(zone_name) + ".json"))
	# A new world's save gets its own name (S7c); a loaded one keeps its.
	if _save_id == "":
		_save_id = "%d-%d" % [Time.get_unix_time_from_system(), randi()]
	var now: Dictionary = Time.get_datetime_dict_from_system()
	link = LocalLink.create(WORLD_SEED, first, others, class_id, race_id, char_name, faction, quiet_world,
		float(now["hour"]) + float(now["minute"]) / 60.0, int(now["weekday"]) == 0 or int(now["weekday"]) == 6)
	link.slice_us = FRAME_SLICE_US
	_reset_view()


## A new link is the picture's: the screen starts afresh on its snapshot.
func _reset_view() -> void:
	link.before_tick = _held_input
	snap = link.snapshot()
	_banner = {}
	_set_interface_visible(true)
	_log.clear()
	_log_colours.clear()
	_log_kinds.clear()
	_log_marks.clear()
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
	_say("%s move - %s attack - %s target, %s shoot or cast (or click) - Shift+%s friend - %s Mend - %s gather" % [keys.text("move_up").get_slice(" / ", 0) + keys.text("move_left").get_slice(" / ", 0) + keys.text("move_down").get_slice(" / ", 0) + keys.text("move_right").get_slice(" / ", 0), keys.text("attack"), keys.text("target"), keys.text("shoot"), keys.text("target"), keys.text("mend"), keys.text("gather")])
	_say("%s-%s quick slots - %s menu - %s pick up - %s talk or trade - %s/%s tabs - %s meditate - %s hide - %s ride - %s bestiary - %s skills - %s map - %s save - %s new" % [keys.text("hot_1"), keys.text("hot_10"), keys.text("bag"), keys.text("pickup"), keys.text("talk"), keys.text("inventory"), keys.text("spells"), keys.text("meditate"), keys.text("hide"), keys.text("ride"), keys.text("bestiary"), keys.text("sheet"), keys.text("map"), keys.text("save"), keys.text("new_game")])


func _show_creation(notice: String = "", name: String = "") -> void:
	Creation._show_creation(self, notice, name)


## The creation screen's Back: online the character list, offline a fresh draft.
func _creation_back() -> void:
	_creation.queue_free()
	_creation = null
	if _online.is_empty():
		_show_creation()
	else:
		Online.creation_back(self)


## Rows of classes the creation screen shows before it scrolls.
const CLASS_ROWS := 3


## Makes a scroll as tall as `rows` rows of its grid, or the whole grid when
## it has fewer; the rest is reached by scrolling.
func _fit_rows(scroll: ScrollContainer, grid: GridContainer, rows: int) -> void:
	Creation._fit_rows(self, scroll, grid, rows)


func _centre_creation() -> void:
	Creation._centre_creation(self)


func _heading(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	_gold_label(label)
	label.add_theme_font_override("font", _serif)
	label.add_theme_font_size_override("font_size", size + 2)
	return label


## A gold heading: bright gold, a dark outline (PO15 B).
func _gold_label(label: Label) -> void:
	label.add_theme_color_override("font_color", GOLD_TOP)
	label.add_theme_color_override("font_outline_color", GOLD_OUTLINE)
	label.add_theme_constant_override("outline_size", 3)


## Heading text painted on a layer: a dark outline, the darker gold, the bright gold a pixel higher (a gradient's
## look at this size).
func _gold_string(ci: CanvasItem, font: Font, at: Vector2, text: String, align: int, width: float, size: int) -> void:
	ci.draw_string_outline(font, at, text, align, width, size, 4, GOLD_OUTLINE)
	ci.draw_string(font, at, text, align, width, size, GOLD_BOTTOM)
	ci.draw_string(font, at + Vector2(0, -1), text, align, width, size, GOLD_TOP)


func _small_button(text: String, action: Callable) -> Button:
	return Creation._small_button(self, text, action)


## Mutually exclusive buttons, one per entry of a data table, in a grid.
func _choice_row(table: Dictionary, field: String, columns: int = 8) -> GridContainer:
	return Creation._choice_row(self, table, field, columns)


func _pick(field: String, id: String) -> void:
	Creation._pick(self, field, id)


## Builds the drafted character in a scratch world so the screen shows the
## real numbers the rules produce, not a copy of the formulas.
func _update_draft() -> void:
	Creation._update_draft(self)


func _lean_score(race_id: String, leans: Array) -> int:
	return Creation._lean_score(self, race_id, leans)


func _begin() -> void:
	if _draft["name"] == "" or _draft["city"] == "":
		return
	if not _online.is_empty():
		Online.create_character(self)
		return
	_creation.queue_free()
	_creation = null
	_start_world(_draft["class"], _draft["race"], _draft["name"], _draft.get("faction", "concord"))
	# You start in your city (PLAN 7.3a), its training grounds a road away.
	if link.set_origin(_draft["gender"], int(_draft["head"]), _draft["city"]):
		_say("Welcome to %s. A road inside the walls leads to its training grounds, where a trainer waits." % Data.ORIGIN_CITIES[_draft["city"]]["name"])
	if not quiet_world:
		link.start_sessions()
	snap = link.snapshot()


## Which tile a click in the world means. A walking creature already stands
## on its next tile in the rules while its sprite is still sliding there, so
## a click is matched against where creatures are drawn, not only the grid:
## clicking a creature's sprite targets that creature wherever it "is".
func _target_tile(world_pos: Vector2) -> Vector2i:
	var best = null
	var best_d := INF
	for id in snap.bodies:
		var e = snap.bodies[id]
		if not e.alive or e == snap.me:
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


## The first empty quick slot, or -1.
func _first_free_hot() -> int:
	for i in range(snap.me.hotbar.size()):
		if snap.me.hotbar[i].is_empty():
			return i
	return -1


## The picked target and friend are bodies of the snapshot they were picked
## in: found again by id in this frame's, so they stay current.
func _refresh_picks() -> void:
	if _target != null:
		_target = snap.bodies.get(_target.id)
	if _friend != null:
		_friend = snap.bodies.get(_friend.id)


## The strongest attack spell this character can cast right now, or "".
func _attack_spell(p) -> String:
	var known: Array = snap.spells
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
		_sound.stop_all()
		# Real time, whatever the game speed: the audio thread needs it.
		await get_tree().create_timer(0.3, true, false, true).timeout
		get_tree().quit()


## One theme for every framed surface: dark panels edged in brass, parchment
## text, serif headings.
func _build_theme() -> void:
	Interface._build_theme(self)


## Lays out the screen. Framed panels hold the controls; everything that is
## simply drawn (minimap, bars, names, numbers) is painted on a layer on top.
func _build_interface() -> void:
	Interface._build_interface(self)


func _set_interface_visible(on: bool) -> void:
	for part in [_top, _side, _chrome, _hud, _hot_row]:
		part.visible = on
	if not on:
		_trade_win.visible = false
		_book.visible = false
		_team_open = false
		_team_win.visible = false
		if not _friends.is_empty():
			_friends["panel"].visible = false
		if not _ptrade.is_empty():
			_ptrade["panel"].visible = false


func _toggle_filter(kind: String) -> void:
	_filters[kind] = _filter_buttons[kind].button_pressed
	_show_console()


## Seconds until each of the player's techniques is ready, for redrawing
## the Spells tab as they count down.
func _technique_waits(p) -> String:
	var out: Array = []
	for id in p.spell_ready:
		out.append(maxi(0, ceili((int(p.spell_ready[id]) - snap.tick) / 20.0)))
	return str(out)


## Fires a quick slot: uses or equips an item, casts a healing spell on
## yourself, or casts an attack spell at the target (the nearest creature if
## none is picked).
func _use_hot(index: int) -> void:
	var p = snap.me
	if index < 0 or index >= p.hotbar.size() or p.hotbar[index].is_empty():
		return
	var entry: Dictionary = p.hotbar[index]
	if entry["kind"] == "item":
		if int(p.inventory.get(entry["id"], 0)) <= 0:
			_say("You have no %s left." % Data.ITEMS[entry["id"]]["name"].to_lower())
		else:
			link.use_item(entry["id"])
		return
	var spell: Dictionary = Data.SPELLS[entry["id"]]
	if not spell.has("range"):
		link.cast(entry["id"], _friendly_tile(entry["id"]))
		return
	if not _target_valid():
		var near: Array = _hostiles_in_reach()
		_target = near[0] if not near.is_empty() else null
	if _target == null:
		_say("Nothing to target nearby.")
	else:
		link.cast(entry["id"], _target.pos)


## Puts what a bag square or spell row stands for on a quick slot.
func _assign_hot(index: int, what: Dictionary) -> void:
	if what.is_empty():
		return
	link.set_hot(index, what["kind"], what["id"])
	_panel_sig = ""


## Right-click on a bag square or spell row: put it on the first free slot.
func _on_source_input(event: InputEvent, what: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var free: int = _first_free_hot()
		if free < 0:
			_say("Every quick slot is taken. Right-click one to empty it.")
		else:
			_assign_hot(free, what)


## Right-click on a quick slot empties it.
func _on_hot_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		link.clear_hot(index)
		_panel_sig = ""


func _show_tab(id: String) -> void:
	_tab = id
	_panel_sig = ""


## Runs a keyboard command from a button, so both do exactly the same thing.
## A side-panel button standing for an action's key: the key itself when it
## has one (so an open map or menu sees it as it would see the key), else
## the action.
func _press_action(act: String) -> void:
	var codes: Array = keys.keys_of(act)
	if codes.is_empty():
		if snap != null:
			_do_action(act, false)
		return
	var ev := InputEventKey.new()
	ev.physical_keycode = codes[0]
	ev.keycode = codes[0]
	ev.pressed = true
	_unhandled_input(ev)


func row_label(control) -> String:
	return str(control.get_meta("label", control.text))


## The place line under the minimap: the town when inside one, otherwise the
## area or the dungeon floor with its level band.
func zone_title() -> String:
	if snap == null:
		return ""
	var m = snap.zone
	if m.town != "" and m.is_safe(snap.me.pos):
		return "%s (%s)" % [m.town, "enemy town" if m.side in ["concord", "host"] and Rules.side_group(snap.me.side) != m.side else "safe"]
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
	return m.side in ["", "free"] or Rules.side_group(snap.me.side) == m.side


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
	var lv: int = snap.me.level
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
	var p = snap.me
	var lines: Array[String] = []
	for at in snap.zone.exits:
		if Rules.distance(at, p.pos) > 2:
			continue
		var e: Dictionary = snap.zone.exits[at]
		var there = link.zone_info(e["to"]) if link.has_zone(e["to"]) else null
		if there == null:
			continue
		var line: String
		match e.get("kind", "gate"):
			"gate":
				line = "%s: %s" % [edge_side(snap.zone, at).capitalize(), _label_of(there)]
				if not _is_district(there):
					line = "%s: %s, levels %d-%d" % [edge_side(snap.zone, at).capitalize(), _place(there), there.levels.x, there.levels.y]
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
				if p.level < Rules.entry_level(there):
					line += " (needs level %d)" % Rules.entry_level(there)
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
	var hour: float = float(now["hour"]) + float(now["minute"]) / 60.0
	link.set_clock(hour, int(now["weekday"]) == 0 or int(now["weekday"]) == 6)
	_set_daylight(hour)


## The world's tint for the hour; lights keep their own strength. In the
## dungeons, which have no sky, a mild dim that the lights lift (PO22b).
func _set_daylight(hour: float) -> void:
	if _daylight == null:
		return
	var h: float = (hour if hour_override < 0.0 else hour_override) if night_enabled else 12.0
	var tint: Color = Daylight.tint(h)
	if str(snap.zone.kind) == "floor" and night_enabled:
		tint = FLOOR_AMBIENT
	elif str(snap.zone.kind) == "floor":
		tint = Color.WHITE
	_daylight.color = tint
	var undo := Color(1.0 / tint.r, 1.0 / tint.g, 1.0 / tint.b)
	_glow_layer.self_modulate = undo
	_light_top.self_modulate = undo
	_fire_bright = undo


## A snapshot has come with gaps between snapshots, or a body that the
## server sends less often (the send budget, SCALE 18.3): each such body
## starts sliding from where it is drawn now to where the server says it is,
## over the gap between its own changes, not the snapshots', so a far walker
## that arrives every 400 ms glides for 400 ms instead of jumping and standing.
func _start_blends() -> void:
	var zone: String = str(snap.zone.name)
	if zone != _blend_zone:
		_blend_zone = zone
		_blend.clear()
		_last_move.clear()
	var span: float = float(_view_gap) / Rules.TICKS_PER_SECOND
	for id in snap.bodies:
		var e = snap.bodies[id]
		var to := Vector2(e.pos)
		var rec = _blend.get(id)
		var last: Dictionary = _last_move.get(id, {})
		var moved: bool = (rec != null and rec["to"] != to) or (rec == null and not last.is_empty() and last["pos"] != to)
		# How long this body sat still before this change: a body held back is
		# many ticks between changes; a walker sent every time is about a step.
		var gap_ticks: int = snap.tick - int(last.get("tick", snap.tick)) if not last.is_empty() else 0
		var held_gap: bool = moved and gap_ticks > 2 * _view_gap and gap_ticks <= HELD_GAP_MAX
		# A move that arrives late (its step began two ticks ago or more): the
		# server held the body back, and its walk would be over before it showed.
		var late: bool = moved and snap.tick - e.moved_tick >= 2
		var held: bool = held_gap or late
		if moved:
			_last_move[id] = {"pos": to, "tick": snap.tick}
		elif last.is_empty():
			_last_move[id] = {"pos": to, "tick": snap.tick}
		if _view_gap <= 1 and not held:
			if moved:
				_blend.erase(id)
			continue
		var this_span: float = span
		if held:
			var drawn_now: Vector2 = _blend_at(rec) if rec != null else (Vector2(last["pos"]) if not last.is_empty() else to)
			var tiles: int = maxi(1, int(round(drawn_now.distance_to(to))))
			var ticks: int = gap_ticks if held_gap else maxi(1, e.move_delay) * tiles
			this_span = float(clampi(ticks, 1, HELD_GAP_MAX)) / Rules.TICKS_PER_SECOND
		if rec == null:
			if moved and held:
				_blend[id] = {"from": Vector2(last["pos"]) if not last.is_empty() else to, "to": to, "span": this_span, "t0": _view_clock}
			else:
				_blend[id] = {"from": to, "to": to, "span": this_span, "t0": _view_clock}
			continue
		if rec["to"] == to:
			continue
		var drawn: Vector2 = _blend_at(rec)
		if drawn.distance_to(to) > BLEND_JUMP:
			drawn = to
		_blend[id] = {"from": drawn, "to": to, "span": this_span, "t0": _view_clock}
	for id in _blend.keys():
		if not snap.bodies.has(id):
			_blend.erase(id)
	for id in _last_move.keys():
		if not snap.bodies.has(id):
			_last_move.erase(id)


func _blend_at(rec: Dictionary) -> Vector2:
	return rec["from"].lerp(rec["to"], clampf((_view_clock - float(rec["t0"])) / float(rec["span"]), 0.0, 1.0))


## Moves the step-blending clock on: back to zero when a newer snapshot
## arrives, otherwise running on in real time.
func _tick_view_clock(delta: float) -> void:
	if snap.tick != _view_tick:
		var gap: int = snap.tick - _view_tick if _view_tick >= 0 else 1
		_view_tick = snap.tick
		_view_acc = 0.0
		_view_gap = gap if gap > 0 and gap <= 6 else 1
		_start_blends()
	_view_acc = minf(_view_acc + delta, VIEW_ACC_MAX)
	_view_clock += delta


func _process(delta: float) -> void:
	if not _online.is_empty():
		Online.process(self, delta)
	if link == null:
		return
	if snap.tick % Rules.TICKS_PER_SECOND == 0:
		_sync_clock()
	var dt: float = 1.0 / Rules.TICKS_PER_SECOND
	var since: int = _prof_start()
	# The link owns the clock: held keys, then the queued intents, then the
	# tick, its zones spread over the frames (docs/SERVER.md 8.1).
	_acc = link.advance(delta)
	snap = link.snapshot()
	_tick_view_clock(delta)
	_refresh_picks()
	npc_memory.update(str(snap.zone.name), snap.bodies, snap.me.pos)
	_prof_add("simulation", since)
	_drain_events()
	_sound_scene(delta)
	for bid in _bubbles.keys():
		_bubbles[bid]["ttl"] = float(_bubbles[bid]["ttl"]) - delta
		if float(_bubbles[bid]["ttl"]) <= 0.0:
			_bubbles.erase(bid)
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		autosave()
	_advance_save_job()
	if _save_thread != null and _save_thread.is_started() and not _save_thread.is_alive():
		_finish_save()
	for f in _floaters:
		f["ttl"] -= delta
		f["pos"] += Vector2(0, -28) * delta
	_floaters = _floaters.filter(func(f): return f["ttl"] > 0.0)
	for s in _shots:
		s["ttl"] -= delta
	_shots = _shots.filter(func(s): return s["ttl"] > 0.0)
	_camera.position = _visual_pos(snap.me) + Vector2(TILE, TILE) * 0.5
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
	if not _friends.is_empty() and _friends["panel"].visible:
		Friends.refresh(self, _friends)
	if not _ptrade.is_empty() and snap != null:
		PlayerTrade.refresh(self, _ptrade)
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
	_light_top.queue_redraw()
	queue_redraw()


# --- input -----------------------------------------------------------------

func _held_input() -> void:
	var p = snap.me
	if _menu or _map_open or _settings != null or _chat_typing() or not snap.question.is_empty():
		return
	var dir := Vector2i.ZERO
	if keys.held("move_up"):
		dir = Vector2i(0, -1)
	elif keys.held("move_down"):
		dir = Vector2i(0, 1)
	elif keys.held("move_left"):
		dir = Vector2i(-1, 0)
	elif keys.held("move_right"):
		dir = Vector2i(1, 0)
	if dir != Vector2i.ZERO:
		link.move(dir)
	if keys.held("attack"):
		link.attack()
	elif keys.held("gather"):
		link.gather()


func _unhandled_input(event: InputEvent) -> void:
	if _settings != null:
		# The settings screen takes every key and click it does not use itself.
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			close_settings()
		get_viewport().set_input_as_handled()
		return
	if _chat_typing():
		return
	if snap == null:
		return
	var p = snap.me
	if event is InputEventKey and event.pressed and not snap.question.is_empty():
		# An open question (the harbour master, the Free Speaker, the shrine)
		# takes the keys until it is answered: number keys choose, Esc closes.
		var options: Array = snap.question["options"]
		var pick: int = HOT_KEYS.find(event.physical_keycode)
		if event.physical_keycode == KEY_ESCAPE:
			link.answer("later")
		elif pick >= 0 and pick < options.size():
			link.answer(str(options[pick][0]))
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
		var clicked = snap.body_at(aimed)
		if p.safe_mode and clicked != null and clicked != p and clicked.friend:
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
			link.shoot(aimed)
		elif _throwable(p) != "" and spell == "":
			# No bow and no attack spell: a click throws, one knife or axe a
			# throw, like an arrow from a bow.
			link.throw_item(_throwable(p), aimed)
		elif spell == "":
			_say("You know no attack spell.")
		else:
			link.cast(spell, aimed)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and p.ghost:
		# A ghost right-clicks a priest beside it to live again (IAO).
		link.touch_priest(_target_tile(get_canvas_transform().affine_inverse() * event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# Right click always casts, so a bow user who knows spells can still use them.
		var chosen: String = _attack_spell(p)
		if chosen != "":
			link.cast(chosen, _target_tile(get_canvas_transform().affine_inverse() * event.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		var act: String = keys.action_for(event.physical_keycode)
		if act == "" and event.physical_keycode == KEY_ESCAPE:
			act = "escape"
		if act != "":
			_do_action(act, event.shift_pressed)


## What a key (or a button standing for one) does. `act` is a name from
## view/bindings.gd, or "escape".
func _do_action(act: String, shift: bool) -> void:
	var p = snap.me
	if act.begins_with("hot_"):
		_use_hot(int(act.trim_prefix("hot_")) - 1)
		return
	match act:
		"map": open_map("area")
		"mend": link.cast("mend", _friendly_tile("mend"))
		"inventory": _show_tab("inventory")
		"spells": _show_tab("spells")
		"hide": link.hide()
		"meditate": link.meditate()
		"ride": link.ride()
		"bag":
			_open_menu(1)
		"bestiary":
			_book_mode = "" if _book_mode == "bestiary" else "bestiary"
			_book_sig = ""
			_team_open = false
		"sheet":
			_book_mode = "" if _book_mode == "sheet" else "sheet"
			_book_sig = ""
			_team_open = false
		"team":
			_team_open = not _team_open
			_team_sig = ""
			if _team_open:
				_book_mode = ""
		"target":
			if shift:
				_cycle_friend()
			else:
				_cycle_target()
		"chat":
			_chat_open()
		"friends":
			if not _friends.is_empty() and _friends["panel"].visible:
				close_friends()
			else:
				open_friends()
		"trade":
			toggle_trade()
		"escape":
			if not _ptrade.is_empty() and _ptrade["panel"].visible:
				close_trade()
			elif not _friends.is_empty() and _friends["panel"].visible:
				close_friends()
			elif _friend != null:
				_friend = null
				_say("Friend cleared.")
			else:
				open_settings()
		"shoot": _fire_at_target()
		"talk":
			var was: String = _trade
			# Nobody hears a ghost (a priest is right-clicked instead).
			if p.ghost:
				link.talk()
			elif snap.facing["vendor"]:
				_trade = "" if _trade == "shop" else "shop"
			elif snap.facing["banker"]:
				_trade = "" if _trade == "bank" else "bank"
			elif snap.facing["crafter_free"]:
				_trade = "" if _trade == "forge" else "forge"
			else:
				link.talk()
			# Opening a shop, vault or forge hands the keys to its list.
			if _trade != "" and was == "":
				_open_menu(0)
		"pickup":
			link.pickup()
		"save": autosave()
		"debug":
			_debug_ai = not _debug_ai
			link.debug = _debug_ai
			link.invalidate()
		"old_art":
			old_world_art = not old_world_art
			_say("The older world art." if old_world_art else "The new world art.")
		"safe": link.toggle_safe_mode()
		"accept": link.accept_invite()
		"sound":
			set_sound(not sound_on)
			_say("Sound on." if sound_on else "Sound off.")
		"new_game":
			if not _online.is_empty():
				Online.logout(self)
				return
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
	# The bag and talk keys close the menu they opened (whatever they are bound to).
	if code in keys.keys_of("bag") or code in keys.keys_of("talk"):
		_close_menu()
		_menu_highlight()
		return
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
		KEY_ESCAPE:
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
					button.add_theme_stylebox_override(state, _slot_lit if button.has_meta("slot") and _slot_lit != null else _lit_box)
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
	var p = snap.me
	var found: Array = []
	for id in snap.bodies:
		var e = snap.bodies[id]
		if e.alive and e.kind == "npc" and e.hostile and Rules.distance(e.pos, p.pos) <= 9:
			found.append(e)
	found.sort_custom(func(a, b): return Rules.distance(a.pos, p.pos) < Rules.distance(b.pos, p.pos))
	return found


func _target_valid() -> bool:
	return _target != null and _target.alive and snap.bodies.has(_target.id) and Rules.distance(_target.pos, snap.me.pos) <= 9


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
	var p = snap.me
	var found: Array = []
	for id in snap.bodies:
		var e = snap.bodies[id]
		if e != p and e.friend and Rules.distance(e.pos, p.pos) <= 8:
			found.append(e)
	found.sort_custom(func(a, b): return Rules.distance(a.pos, p.pos) < Rules.distance(b.pos, p.pos) or (Rules.distance(a.pos, p.pos) == Rules.distance(b.pos, p.pos) and a.id < b.id))
	return found


## The picked friend is still there: alive, here, a friend, within 12 tiles;
## or a friend's ghost (for Revive) that is still a ghost.
func _friend_valid() -> bool:
	var p = snap.me
	if _friend == null or not snap.bodies.has(_friend.id) or Rules.distance(_friend.pos, p.pos) > 12:
		return false
	return _friend.friend or _ghost_friend(_friend)


## A ghost Revive may raise for you: a character's, a teammate's or one
## not of the other side (World._ghost_near's rule).
func _ghost_friend(g) -> bool:
	var p = snap.me
	return g != null and g != p and g.ghost and Rules.is_character(g) and (Group.mates(p, g) or not Rules.enemies(p, g))


## The friend's ghost drawn under `world_pos`, or null.
func _ghost_at(world_pos: Vector2):
	var best = null
	var best_d := INF
	for id in snap.bodies:
		var g = snap.bodies[id]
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
	var p = snap.me
	var spell: Dictionary = Data.SPELLS[id]
	# Revive goes to the picked ghost when it is in reach; else, as the rules
	# do, to the ghost nearest you.
	if str(spell.get("kind", "")) == "revive":
		if _friend_valid() and _friend.ghost and Rules.distance(_friend.pos, p.pos) <= int(spell.get("reach", 6)):
			return _friend.pos
		return p.pos
	if not spell.get("friendly", false) or not _friend_valid() or _friend.ghost:
		return p.pos
	if Rules.distance(_friend.pos, p.pos) > int(spell.get("reach", 6)) or not snap.zone.has_los(p.pos, _friend.pos):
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
	var p = snap.me
	if not _target_valid():
		var near: Array = _hostiles_in_reach()
		_target = near[0] if not near.is_empty() else null
	if _target == null:
		_say("Nothing to target nearby.")
		return
	if Combat.is_ranged(p):
		link.shoot(_target.pos)
	elif _throwable(p) != "":
		# No bow: throw a knife or an axe from the bag (Throwing, PLAN 7.9).
		link.throw_item(_throwable(p), _target.pos)
	elif _attack_spell(p) == "":
		_say("You know no attack spell.")
	else:
		link.cast(_attack_spell(p), _target.pos)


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
		_sound_button.text = "Sound %s  %s" % ["on" if sound_on else "off", keys.text("sound")]


## Plays a sound from a link event: `pos` is where it happened (a tile), or
## null for right at the player. The sound layer does the rest (bus, distance,
## limit on copies); a file in assets/sfx/ wins over the placeholder tone.
func _play(sound_name: String, pos = null, bus := "effects") -> void:
	var offset := Vector2.ZERO
	if typeof(pos) == TYPE_VECTOR2I and snap != null:
		offset = Vector2(pos - snap.me.pos)
	_sound.play(sound_name, bus, offset, _art.sound(sound_name))


## Footsteps (the player's own tile changed, by the ground) and the ambience
## of the place, from the snapshot the view already has.
func _sound_scene(delta: float) -> void:
	var here: Vector2i = snap.me.pos
	var zone_name: String = str(snap.zone.name)
	if zone_name == _step_zone and here != _step_pos and snap.me.alive:
		_play(SoundLayer.step_for(snap.zone.get_tile(here)), null)
	_step_pos = here
	_step_zone = zone_name
	_amb_check -= delta
	if _amb_check <= 0.0:
		_amb_check = 1.0
		var near_water := false
		for dy in range(-5, 6):
			for dx in range(-5, 6):
				var q := here + Vector2i(dx, dy)
				if snap.zone.in_bounds(q) and snap.zone.get_tile(q) == Tiles.WATER:
					near_water = true
		var in_town: bool = _is_district(snap.zone) or (snap.zone.town != "" and snap.zone.is_safe(here))
		_sound.ambience(SoundLayer.ambience_for(str(snap.zone.kind), near_water, in_town))
		_sound.music(SoundLayer.music_kind(str(snap.zone.kind), in_town, _boss_fighting_you() != null, str(snap.zone.landmass) == "isle"))


## Events waiting for their moment: {"ev", "due"} in the order told.
var _event_queue: Array = []
## The longest an event is held back to keep the spacing of its tick (s).
const EVENT_SPACE_MAX := 0.2


## The events that are due now. A snapshot every second tick (10 Hz) brings
## the events of two ticks together; each is held back by the ticks between
## it and the first of its batch, so a blow and its answer still sound and
## show a twentieth of a second apart (SCALE S3). At 20 Hz there is one tick
## in a batch and nothing waits.
func _due_events() -> Array:
	var now: float = Time.get_ticks_msec() / 1000.0
	var fresh: Array = link.take_events()
	if not fresh.is_empty():
		var first: int = 1 << 30
		for ev in fresh:
			first = mini(first, int(ev.get("tick", first)))
		for ev in fresh:
			var gap: float = float(int(ev.get("tick", first)) - first) / Rules.TICKS_PER_SECOND
			_event_queue.append({"ev": ev, "due": now + minf(maxf(gap, 0.0), EVENT_SPACE_MAX)})
	var out: Array = []
	var rest: Array = []
	for item in _event_queue:
		if float(item["due"]) <= now:
			out.append(item["ev"])
		else:
			rest.append(item)
	_event_queue = rest
	return out


func _drain_events() -> void:
	var saving := false
	# The link hands over the events of the player's zone (and the global
	# ones): the rest of the world runs on unseen.
	for ev in _due_events():
		if ev["type"] == "travel":
			saving = true
		var where = ev.get("pos")
		if ev["type"] == "hit":
			_play(SoundLayer.hit_sound(str(ev.get("weapon", "")), ev["on_player"]), where)
		elif ev["type"] == "shot":
			_play("whoosh" if ev.has("spell") else "arrow", where)
		elif EVENT_SOUNDS.has(ev["type"]):
			_play(EVENT_SOUNDS[ev["type"]], where)
		elif ev["type"] == "info" and str(ev.get("text", "")).begins_with("You pick up"):
			_play("coin" if " gold" in str(ev["text"]) else "pickup")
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
			"chat":
				var shown: Dictionary = Chat.show_line(ev, snap.me.display_name)
				if str(ev.get("channel", "")) == "whisper" and str(ev.get("from", "")) != snap.me.display_name:
					_last_whisper = str(ev["from"])
				_say(shown["text"], shown["colour"], "talk", _name_mark(shown))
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
				var near_me: bool = typeof(ev.get("pos")) != TYPE_VECTOR2I or Rules.distance(ev["pos"], snap.me.pos) <= 8
				if dtext.begins_with("You") or near_me:
					_say(dtext, Color("ff8a7a") if dtext.begins_with("You died") else BRASS, "combat")
			"talk":
				_say(ev["text"], Color("9fd8ff"), "talk")
			"travel":
				_say(ev["text"], Color("9be07a"))
				var there = link.zone_info(ev["zone"]) if link.has_zone(str(ev.get("zone", ""))) else snap.zone
				var sub_line: String = "levels %d-%d" % [there.levels.x, there.levels.y]
				if there.town != "":
					sub_line = "the town of %s is safe" % there.town if there.side in ["", "free"] or Rules.side_group(snap.me.side) == there.side \
						else "the town of %s is your enemy's" % there.town
				var came_from = link.zone_info(_last_zone) if link.has_zone(_last_zone) else null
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
				_play("error", null, "interface")
				_say(ev["text"], BAND_ABOVE)
			"speech":
				# Bubbles for everyone in sight; the console only for those near you.
				if typeof(ev.get("pos")) != TYPE_VECTOR2I or Rules.distance(ev["pos"], snap.me.pos) <= 6:
					_say("%s: %s" % [ev["name"], ev["text"]], Color("d8d8e8"), "talk")
				# At most a few bubbles at once, the nearest first.
				if _bubbles.size() >= MAX_BUBBLES:
					var far_id := -1
					var far_d := -1
					for bid in _bubbles:
						var be = snap.bodies.get(bid)
						var bd: int = Rules.distance(be.pos, snap.me.pos) if be != null else 999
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
	if saving:
		autosave()


func _float(at: Vector2, text: String, col: Color) -> void:
	# Events that arrive together (10 snapshots a second hold two ticks of
	# them) must not print on top of each other: a younger one above.
	var lift := 0.0
	for f in _floaters:
		if float(f["ttl"]) > 0.7 and absf(f["pos"].x - at.x) < 24.0 and absf(f["pos"].y - at.y) < 14.0 + lift:
			lift += 13.0
	_floaters.append({"pos": at + Vector2(0, -lift), "text": text, "color": col, "ttl": 0.9})


## Where the sender's name is in a chat line and what colour its side gives it (the sides of people in view are
## known; others keep the line's colour): [start, length, colour], or [].
func _name_mark(shown: Dictionary) -> Array:
	var from: String = str(shown.get("from", ""))
	if from == "" or snap == null:
		return []
	var side := ""
	if from == snap.me.display_name:
		side = snap.me.side
	else:
		for id in snap.bodies:
			var b = snap.bodies[id]
			if b.kind == "player" and b.display_name == from:
				side = b.side
				break
	if not SIDE_NAME_COLOURS.has(side):
		return []
	var at: int = str(shown["text"]).find(from)
	return [] if at < 0 else [at, from.length(), SIDE_NAME_COLOURS[side]]


func _say(text: String, colour: Color = PARCHMENT, kind: String = "system", mark: Array = []) -> void:
	_log.append(text)
	_log_colours.append(colour)
	_log_kinds.append(kind)
	_log_marks.append(mark)
	while _log.size() > MAX_LOG:
		_log.pop_front()
		_log_colours.pop_front()
		_log_kinds.pop_front()
		_log_marks.pop_front()
	_show_console()


## Writes the messages whose kind is switched on into the console.
func _show_console() -> void:
	if _console == null:
		return
	var lines: Array[String] = []
	for i in range(_log.size()):
		if _filters.get(_log_kinds[i], true):
			var base: String = _log_colours[i].to_html(false)
			var mark: Array = _log_marks[i] if i < _log_marks.size() else []
			if mark.is_empty():
				lines.append("[color=#%s]%s[/color]" % [base, _log[i].replace("[", "[lb]")])
			else:
				# A name in its side's colour with a 1 px dark outline (PO15 B).
				var text: String = _log[i]
				var at: int = int(mark[0])
				var length: int = int(mark[1])
				lines.append("[color=#%s]%s[/color][outline_size=1][outline_color=#%s][color=#%s]%s[/color][/outline_color][/outline_size][color=#%s]%s[/color]" % [
					base, text.substr(0, at).replace("[", "[lb]"), GOLD_OUTLINE.to_html(false), (mark[2] as Color).to_html(false),
					text.substr(at, length).replace("[", "[lb]"), base, text.substr(at + length).replace("[", "[lb]")])
	_console.text = "\n".join(lines)


func _update_hud() -> void:
	var p = snap.me
	var asker: Dictionary = snap.invite
	_invite_line.visible = not asker.is_empty() and _creation == null
	if not asker.is_empty():
		_invite_line.text = "%s asks to team up: Y" % asker["name"]
	var lines: Array[String] = []
	for qid in p.quests:
		if p.quests[qid]["state"] == "active":
			var q: Dictionary = Data.QUESTS[qid]
			lines.append("Quest: %s %d/%d" % [q["name"], int(snap.quest_progress.get(qid, 0)), int(q["count"])])
	for effect in p.effects:
		var info: Dictionary = Data.EFFECTS[effect]
		if info.get("harmful", false):
			lines.append("You are %s (%ds)." % [str(info["name"]).to_lower(), ceili(float(int(p.effects.get(effect, 0))) / Rules.TICKS_PER_SECOND)])
	if not p.alive:
		lines.append("You are a ghost. Stand beside a priest and right-click them." if p.ghost else "You are dead...")
	elif snap.ground.has(p.pos):
		lines.append("There is loot here - press G to pick it up.")
	var ev: Dictionary = snap.world_event
	if not ev.is_empty() and str(ev["kind"]) == "border":
		var left: int = maxi(0, (int(ev["ends"]) - snap.tick) / Rules.TICKS_PER_SECOND)
		lines.append("The Border (the Marches): Concord %ds, Host %ds of %ds - %d:%02d left" % [
			int(ev["progress"]["concord"]), int(ev["progress"]["host"]), World.Events.BORDER_HOLD, left / 60, left % 60])
	if not ev.is_empty() and str(ev["kind"]) in ["relic", "caravan"]:
		var left2: int = maxi(0, (int(ev["ends"]) - snap.tick) / Rules.TICKS_PER_SECOND)
		var where: String = str(ev["where"])
		if str(ev["kind"]) == "relic":
			var state: String = ("carried by %s" % ev["holder"]) if str(ev["holder"]) != "" else "buried, dig it up with F"
			if p.carrying == "relic":
				state = "you carry it: bring it outside %s" % (str(ev["drop_town"]) if str(ev["drop_town"]) != "" else "a town of your side")
			lines.append("The Relic (%s): %s - %d:%02d left" % [where, state, left2 / 60, left2 % 60])
		else:
			var hp_txt: String = ("%d%%" % int(ev["caravan_hp"])) if int(ev["caravan_hp"]) >= 0 else "lost"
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
	if not snap.team["rows"].is_empty():
		link.set_team_hold(not bool(snap.team["hold"]))
		_team_sig = ""


func _team_leave() -> void:
	link.leave_team()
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
	_team_win.visible = _team_open and snap != null
	if not _team_win.visible:
		return
	var rows: Array = snap.team["rows"]
	var hold: bool = bool(snap.team["hold"])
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
	var p = snap.me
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
		var standing: String = {"concord": "Concord", "unsworn": "Unsworn", "host": "Ember Host"}.get(p.side, "none")
		var follows: String = "Standing: %s" % standing
		follows += "   Safe mode %s (P)" % ("on" if p.safe_mode else "off")
		sheet.append("%s.   Kills: %d of the Unsworn and the Host, %d in all" % [follows, p.army_kills, p.ember_kills])
		var rep_side: String = Rules.side_group(p.side)
		if rep_side != "":
			var rep: int = int(p.reputation.get(rep_side, 0))
			var legend: String = ("   Legend of the %s" % ("Concord" if rep_side == "concord" else "Host")) if rep >= Data.LEGEND_REPUTATION else ""
			sheet.append("Reputation %d (better prices from %d, best at %d)%s" % [rep, Data.REPUTATION_FROM, Data.REPUTATION_FULL, legend])
		if p.pardon_left > 0:
			sheet.append("Pardon in %s of play" % Rules.play_time(p.pardon_left))
		if p.army != "":
			var next_rank: String = "the highest rank" if p.rank >= Data.MAX_RANK else "next rank at %d kills" % Armies.kills_for_rank(p.army, p.rank + 1)
			sheet.append("%s (rank %d of %d, %s)" % [Armies.army_title(p), p.rank, Data.MAX_RANK, next_rank])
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
			next = ", next rank at %d" % int(Quests.marks_for(id)[int(entry["rank"])])
		lines.append("%s  -  level %d %s%s" % [n["name"], int(n["level"]), n["family"], "  (boss)" if n.get("boss", false) else ""])
		lines.append("    %d killed, %s%s" % [int(entry["kills"]), rank, next])
		for feat in Data.FEATS:
			lines.append("    %s %s" % ["[x]" if entry[feat] else "[ ]", Data.FEATS[feat]])
		var drops: Array[String] = ["gold %d-%d" % [int(n["gold"][0]), int(n["gold"][1])]]
		for drop in n.get("drops", []):
			var chance: float = float(drop[1]) * 100.0
			drops.append("%s %s%%" % [Rules.drop_label(p, id, drop[0]), str(snappedf(chance, 0.1)) if chance < 1.0 else str(int(round(chance)))])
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
	var p = snap.me
	if _trade == "shop" and not snap.facing["vendor"]:
		_trade = ""
	if _trade == "bank" and not snap.facing["banker"]:
		_trade = ""
	if _trade == "forge" and not snap.facing["crafter_here"]:
		_trade = ""
	if _target != null and not _target_valid():
		_target = null
	if _friend != null and not _friend_valid():
		_friend = null
	_trade_win.visible = _trade != ""
	var sig: String = "%s|%s|%s|%d|%s|%d|%d|%s|%s|%d|%s" % [
		p.inventory, p.equipment, _trade, p.gold, p.bank, p.bank_gold, int(p.skills.get(snap.facing["crafter"] if snap.facing["crafter"] != "" else "smithing", 0)),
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

	var bag_action: Callable = link.use_item
	_panel_target = _offer_box
	if _trade == "shop":
		_panel_title("Merchant")
		for id in snap.shop:
			var item: Dictionary = Data.ITEMS[id]
			var bundle: int = int(item.get("bundle", 1))
			var label_text: String = item["name"] if bundle == 1 else "%s x%d" % [item["name"], bundle]
			_panel_button("%s   %dg" % [label_text, Combat.buy_price(p, id) * bundle], link.buy.bind(id), "item_" + id)
		bag_action = link.sell
	elif _trade == "bank":
		_panel_title("Vault - %d gold stored" % p.bank_gold)
		_panel_button("Deposit all gold (%d)" % p.gold, link.deposit_gold.bind(p.gold))
		_panel_button("Withdraw all gold", link.withdraw_gold.bind(p.bank_gold))
		_panel_title("Stored %d/%d" % [p.bank.size(), Data.BANK_STACKS])
		for id in p.bank:
			_panel_button("%s x%d" % [Data.ITEMS[id]["name"], int(p.bank[id])], link.withdraw.bind(id), "item_" + id)
		bag_action = link.deposit
	elif _trade == "forge":
		# Each artisan's own trade (PLAN 7.3): the smith's forge, the
		# carpenter's workbench, the tailor's loom, the alchemist's still, the
		# cook's kitchen.
		var trade: String = snap.facing["crafter"]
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
			_panel_button(line, link.craft.bind(id), "item_" + id)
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
		var known: Array = snap.spells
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
				var wait: int = int(p.spell_ready.get(id, 0)) - snap.tick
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
			_add_slot(_gear_row, "%s: %s" % [slot.capitalize(), name_text], worn, 0, link.unequip.bind(slot), true, slot)
		var shown := 0
		for id in p.inventory:
			var item: Dictionary = Data.ITEMS[id]
			var text: String = "%s x%d" % [item["name"], int(p.inventory[id])]
			if _trade == "shop":
				text += "   +%dg" % Combat.sell_price(p, id) if not item.get("no_sell", false) else "   (not bought)"
			_add_slot(_bag_grid, text, id, int(p.inventory[id]), bag_action.bind(id), true, "")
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


func _line_box(item_id: String) -> StyleBox:
	var line: Color = _item_line(item_id) if item_id != "" else Color(0, 0, 0, 0)
	if line.a == 0.0:
		return _slot_box
	if not _line_boxes.has(line):
		var box: StyleBox = _slot_box.duplicate()
		if box is StyleBoxFlat:
			box.border_color = line
		else:
			# The textured slot: its white ring tinted by the line's colour.
			box.texture = _art.texture("ui/slot_line")
			box.modulate_color = line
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
	var box: StyleBox = _line_box(item_id)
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
	var p = snap.me
	var entry: Dictionary = p.hotbar[index]
	var button := Button.new()
	button.custom_minimum_size = Vector2(SLOT, SLOT)
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("slot", true)
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, _hot_box)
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
	var p = snap.me
	var spell: Dictionary = Data.SPELLS[id]
	if spell.has("range"):
		if not Combat.meets_gate(p, id):
			_say("You need %s to cast %s." % [Combat.gate_text(spell), spell["name"]])
			return
		_chosen_spell = id
		_say("%s readied." % spell["name"])
	else:
		link.cast(id, _friendly_tile(id))


func _panel_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	_gold_label(label)
	label.add_theme_font_override("font", _serif)
	label.add_theme_font_size_override("font_size", 17)
	_panel_target.add_child(label)
	# The jewelled rule under the title (PO15 B).
	var rule = _art.texture("ui/rule")
	if rule != null:
		var line := TextureRect.new()
		line.texture = rule
		line.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		line.custom_minimum_size = Vector2(0, 13)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel_target.add_child(line)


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
	var since: int = _prof_start()
	_autosave(wait)
	_prof_add("autosave", since)


func _autosave(wait: bool) -> void:
	# Online the server keeps the character.
	if not _online.is_empty():
		return
	# Never while dead: a save is always of a living character.
	if snap == null or (not snap.me.alive and not snap.me.ghost):
		return
	# The world is copied on the main thread; turning it into text and
	# writing the file (the slow part) runs on a thread, so play does not
	# stutter. The copy of the zones (about 14 ms in all) is taken a few
	# zones a frame (`_advance_save_job`), so no frame holds it whole; a save
	# that must be whole at once (closing, losing focus, a change of zone)
	# copies it here. Closing the game or losing focus waits for the thread.
	# Only the zones changed since the last save (docs/SPEED.md S7c): the
	# rest are already on disk, one file each.
	if not wait and link.has_method("save_begin"):
		if _save_job.is_empty():
			_save_job = link.save_begin()
			_save_tries = 0
		_autosave_left = AUTOSAVE_SECONDS
		return
	_drop_save_job()
	_start_save(link.save_state(true), wait)


## A save in pieces that is not going to finish: its zones were marked clean
## and are not in any file, so every zone goes in the next save.
func _drop_save_job() -> void:
	if not _save_job.is_empty():
		_save_job = {}
		link.mark_all_changed()


## One slice of the save in pieces: a few zones copied; the last slice makes
## the state and hands it to the thread. If a body changed zone meanwhile the
## zones would not agree: it starts again, and after three tries copies it whole.
func _advance_save_job() -> void:
	if _save_job.is_empty():
		return
	if snap == null or (not snap.me.alive and not snap.me.ghost):
		_drop_save_job()
		return
	var since: int = _prof_start()
	if link.save_step(_save_job, SAVE_PIECE):
		var state: Dictionary = link.save_end(_save_job)
		_save_job = {}
		if state.is_empty():
			link.mark_all_changed()
			_save_tries += 1
			if _save_tries >= 3:
				_start_save(link.save_state(true), false)
			else:
				_save_job = link.save_begin()
		else:
			_start_save(state, false)
	_prof_add("autosave", since)


func _start_save(state: Dictionary, wait: bool) -> void:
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
		var since: int = _prof_start()
		if not _save_thread.wait_to_finish():
			_say("Could not save.")
			# Every zone goes in the next save: nothing is lost (S7c).
			if link != null:
				link.mark_all_changed()
		_prof_add("save_wait", since)
	_save_thread = null


# --- drawing ---------------------------------------------------------------

## Pixel position of an entity, interpolated between tiles while it walks.
func _visual_pos(e) -> Vector2:
	if _blend.has(e.id):
		return _blend_at(_blend[e.id]) * TILE
	var t := 1.0
	if e.move_delay > 0:
		var elapsed: float = float(snap.tick - e.moved_tick) + _view_acc * Rules.TICKS_PER_SECOND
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
	for id in snap.bodies:
		var e = snap.bodies[id]
		if (e.alive or e.ghost) and e.pos.x >= x0 and e.pos.x <= x1 and e.pos.y >= y0 and e.pos.y <= y1:
			actors.append(e)
	actors.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	return actors


## The ground layer: tiles and loot, under the glows and everyone.
func _paint_ground(ci: CanvasItem) -> void:
	Ground._paint_ground(self, ci)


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
		var info: Dictionary = _mount_info(e.mounted)
		width = 30.0 if info.is_empty() else minf(float(info["size"][0]) * 0.5, 64.0)
	elif not Rules.is_character(e):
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
	if snap == null:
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
	for mark in snap.marked_ground:
		var mc: Vector2i = mark["centre"]
		var rad: int = int(mark["radius"])
		var area := Rect2(Vector2(mc - Vector2i(rad, rad)) * TILE, Vector2(rad * 2 + 1, rad * 2 + 1) * TILE)
		var glow: float = 0.18 + 0.12 * sin(snap.tick * 0.6) + 0.25 * (1.0 - clampf(float(mark["left"]) / 20.0, 0.0, 1.0))
		draw_rect(area, Color(0.55, 0.8, 1.0, glow))
		draw_rect(area, Color(0.75, 0.9, 1.0, 0.9), false, 2.0)
		draw_rect(Rect2(Vector2(mc) * TILE, Vector2(TILE, TILE)), Color(0.85, 0.95, 1.0, 0.5))

	# The Border's crossing, while the event runs here (FACTIONS 7): gold,
	# filled by how far each side has held it.
	var wev: Dictionary = snap.world_event
	if not wev.is_empty() and str(wev["kind"]) == "border" and str(wev["zone"]) == snap.zone.name:
		var br: Rect2i = wev["rect"]
		var zone_rect := Rect2(Vector2(br.position) * TILE, Vector2(br.size) * TILE)
		draw_rect(zone_rect, Color(1.0, 0.82, 0.3, 0.12 + 0.05 * sin(snap.tick * 0.2)))
		draw_rect(zone_rect, Color(1.0, 0.82, 0.3, 0.9), false, 3.0)

	# The Relic's mark while it lies in this area: a gold cross.
	if not wev.is_empty() and str(wev["kind"]) == "relic" and int(wev["carrier"]) < 0 and str(wev["zone"]) == snap.zone.name:
		var mark := Vector2(wev["at"]) * TILE
		var gold := Color(1.0, 0.82, 0.3, 0.75 + 0.25 * sin(snap.tick * 0.3))
		draw_line(mark + Vector2(6, 6), mark + Vector2(TILE - 6, TILE - 6), gold, 4.0)
		draw_line(mark + Vector2(TILE - 6, 6), mark + Vector2(6, TILE - 6), gold, 4.0)

	# The older art's tree canopies are drawn last so actors walk behind them
	# (trees drawn as props above have none).
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var top: int = snap.zone.get_tile(Vector2i(x, y))
			if (top == Tiles.TREE or top == Tiles.PINE) and snap.zone.in_bounds(Vector2i(x, y)) and not _tree_is_prop(top):
				_draw_canopy(Vector2i(x, y), top == Tiles.PINE)
	_prof_add("_draw", since)


## The quest card (IAO puts it under the minimap; here it sits at the top
## right of the game view, under the console): the quest followed, its
## progress and where to go. The arrow in the view points the way.
func _paint_quest_card(ci: Control) -> void:
	var p = snap.me
	if p.ghost:
		var gbox := Rect2(Vector2(VIEW.end.x - 318.0, VIEW.position.y + 10.0), Vector2(306.0, 50.0))
		ci.draw_rect(gbox, Color(0.08, 0.1, 0.16, 0.85))
		ci.draw_rect(gbox, Color("9fc4ff"), false, 1.5)
		ci.draw_string(_serif, gbox.position + Vector2(10, 19), "You are a ghost", HORIZONTAL_ALIGNMENT_LEFT, gbox.size.x - 20, 15, Color("bfe0ff"))
		ci.draw_string(_font, gbox.position + Vector2(10, 39), "Stand beside a priest (the arrow) and right-click them", HORIZONTAL_ALIGNMENT_LEFT, gbox.size.x - 20, 12, PARCHMENT)
		return
	var qid: String = str(snap.tracked.get("id", ""))
	if qid == "":
		return
	var q: Dictionary = Data.QUESTS[qid]
	var progress: int = int(snap.tracked["progress"])
	var done: bool = progress >= int(q["count"]) and q["kind"] != "visit"
	var box := Rect2(Vector2(VIEW.end.x - 318.0, VIEW.position.y + 10.0), Vector2(306.0, 50.0))
	ci.draw_rect(box, Color(INK.r, INK.g, INK.b, 0.82))
	ci.draw_rect(box, BRASS_DIM, false, 1.5)
	var title: String = q["name"]
	if q["kind"] != "visit":
		title += "  %d/%d" % [progress, int(q["count"])]
	ci.draw_string(_serif, box.position + Vector2(10, 19), title, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20, 15, BRASS)
	var hint: String = "Done: go back to whoever gave it" if done else str(q["hint"])
	ci.draw_string(_font, box.position + Vector2(10, 39), hint, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20, 12, PARCHMENT)


## The harbour master's question, answered with the number keys or Esc.
func _paint_harbour(ci: Control) -> void:
	var ask: Dictionary = snap.question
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
	Actors._paint_status_badges(self, ci, right)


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
	return _map_texture(snap.zone)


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
	var seen: PackedByteArray = snap.explored.get(m.name, PackedByteArray())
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
	_map_area = snap.zone.name if snap.zone.kind == "area" else _area_of(snap.zone)
	_map_land = str(index_area(_map_area).get("landmass", ""))
	_map_cursor = _area_grid(_map_area)
	if snap.zone.kind == "floor":
		_map_dungeon = snap.zone.dungeon
		_map_floor = snap.zone.floor - 1
	elif _map_dungeon == "" or not known_dungeons().has(_map_dungeon):
		var known: Array = known_dungeons()
		_map_dungeon = known[0] if known.size() > 0 else ""
		_map_floor = 0


func _map_key(code: int, shift: bool) -> void:
	if code in keys.keys_of("map"):
		_map_open = false
		return
	match code:
		KEY_ESCAPE:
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
					if a["landmass"] == _map_land and snap.visited.has(a["id"]):
						_map_cursor = _area_grid(str(a["id"]))
		KEY_ENTER, KEY_KP_ENTER:
			if _map_tab == "world":
				var id: String = area_at(_map_cursor)
				var land: String = _city_land_of(id)
				if land != "" and not shift and known_lands().has(land):
					# A city's moor: Enter opens the city (owner's sheet, 5).
					_map_land = land
					var here: String = snap.zone.name if snap.zone.kind == "area" else _area_of(snap.zone)
					_map_cursor = _area_grid(here) if str(index_area(here).get("landmass", "")) == land else _area_grid(str(WorldSpec.AREAS[id]["city"].values()[0]))
				elif id != "" and snap.visited.has(id):
					_map_area = id
					_map_tab = "area"


## Any district of city landmass `land`, for its side and name.
func index_area_map(land: String):
	for id in WorldSpec.AREAS:
		if str(WorldSpec.AREAS[id].get("landmass", "")) == land and link.has_zone(id):
			return link.zone_info(id)
	return snap.zone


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
			if a["landmass"] == land and snap.visited.has(a["id"]) and not lands.has(land):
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
	return snap.start_zone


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
			if snap.visited.has(f):
				found = true
		var area = link.zone_info(d["entrance"]) if link.has_zone(d["entrance"]) else null
		if area != null and not found:
			for at in area.exits:
				if area.exits[at]["kind"] == "entrance" and seen_on(area, at):
					found = true
		if found:
			known.append(str(d["id"]))
	return known


## Whether the character has seen tile `at` of map `m` (any map, not only the current one).
func seen_on(m, at: Vector2i) -> bool:
	var flags: PackedByteArray = snap.explored.get(m.name, PackedByteArray())
	return flags.size() == m.width * m.height and m.in_bounds(at) and flags[at.y * m.width + at.x] == 1


func seen_share(m) -> float:
	var flags: PackedByteArray = snap.explored.get(m.name, PackedByteArray())
	return float(flags.count(1)) / float(maxi(1, m.width * m.height))


## Which areas the World tab shows: visited ones, and "?" for the unvisited
## neighbours of visited ones. Returns id -> "visited" or "unknown".
func world_cells() -> Dictionary:
	var cells := {}
	for a in world_index.get("areas", []):
		if a["landmass"] == _map_land and snap.visited.has(a["id"]):
			cells[str(a["id"])] = "visited"
	for id in cells.keys():
		var g: Vector2i = _area_grid(id)
		for d in World.DIRS:
			var other: String = area_at(g + d)
			if other != "" and not cells.has(other):
				cells[other] = "unknown"
	return cells


func _paint_map(ci: Control) -> void:
	MapScreen._paint_map(self, ci)


func _dungeon_title(id: String) -> String:
	for d in world_index.get("dungeons", []):
		if d["id"] == id:
			var t: String = str(d["title"])
			return t.substr(0, 1).to_upper() + t.substr(1)
	return id


## A city gate's mark on a map: a small grey gatehouse with a dark arch.
func _paint_gate_mark(ci: CanvasItem, at: Vector2, s: float) -> void:
	var w: float = 9.0 * s
	var h: float = 10.0 * s
	ci.draw_rect(Rect2(at - Vector2(w + 1, h + 1), Vector2(w * 2 + 2, h * 1.4 + 2)), Color.BLACK)
	ci.draw_rect(Rect2(at - Vector2(w, h), Vector2(w * 2, h * 1.4)), Color("5c5a62"))
	ci.draw_circle(at + Vector2(0, -h * 0.05), w * 0.55, Color("140f0c"))
	ci.draw_rect(Rect2(at + Vector2(-w * 0.55, -h * 0.05), Vector2(w * 1.1, h * 0.45)), Color("140f0c"))


## Everything on the interface that is drawn rather than clicked: the minimap
## and place name, and on the side panel the name, level, gold, bars and stats.
func _paint_chrome(ci: Control) -> void:
	if snap == null:
		return
	var p = snap.me
	var m = snap.zone
	var x: float = VIEW.size.x + 12.0
	var w: float = SIDE_W - 24.0
	_gold_string(ci, _serif, Vector2(x, 26.0), p.display_name, HORIZONTAL_ALIGNMENT_CENTER, w, 20)
	var rule_small = _art.texture("ui/rule_small")
	if rule_small != null:
		ci.draw_texture(rule_small, Vector2(x + w * 0.5 - rule_small.get_width() * 0.5, 30.0))
	ci.draw_string(_font, Vector2(x, 46.0), "Level %d %s %s" % [p.level, Data.RACES[p.race_id]["name"], Data.CLASSES[p.class_id]["name"]],
		HORIZONTAL_ALIGNMENT_CENTER, w, 12, PARCHMENT)
	_paint_bar(ci, Vector2(x, 52.0), Vector2(w, 14.0), p.xp, Combat.xp_for_level(p.level), BAR_XP, "Experience")
	if _tab == "inventory":
		_gold_string(ci, _serif, Vector2(x, 124.0), "Worn", HORIZONTAL_ALIGNMENT_LEFT, w, 14)
		_gold_string(ci, _serif, Vector2(x, 204.0), "Bag  %d / %d" % [p.inventory.size(), Data.MAX_STACKS], HORIZONTAL_ALIGNMENT_LEFT, w, 14)
	_gold_string(ci, _serif, Vector2(x, 446.0), "Gold  %d" % p.gold, HORIZONTAL_ALIGNMENT_LEFT, w, 17)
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
	if not _banner.is_empty() and not _map_open and not _window_open():
		_paint_banner(ci)
	if not _map_open:
		_paint_quest_card(ci)
	if not snap.question.is_empty():
		_paint_harbour(ci)


## The minimap: explored tiles, the character, creatures in sight, ways out,
## and at each edge with a gate the name of the area it leads to.
func _paint_minimap(ci: Control, box: Rect2) -> void:
	MapScreen._paint_minimap(self, ci, box)


## Is a window (friends, team, bestiary and character, a merchant) open in the
## view? The banner stays out of its way.
func _window_open() -> bool:
	for w in [_friends.get("panel") if _friends is Dictionary else null, _ptrade.get("panel") if _ptrade is Dictionary else null, _team_win, _book, _trade_win]:
		if w != null and w.visible:
			return true
	return false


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
	# A ghost is shown the way to the nearest priest instead (the link
	# works that out).
	return snap.guide_tile


## IAO's quest arrow: over the goal when it is on screen, otherwise at the
## edge of the view pointing toward it.
func _paint_quest_arrow(ci: Control) -> void:
	var t: Vector2i = quest_arrow_tile()
	if t.x < 0 or not (snap.me.alive or snap.me.ghost):
		return
	var at: Vector2 = _to_screen(Vector2(t) * TILE + Vector2(TILE * 0.5, -TILE * 0.1))
	# Clear of the quick-slot bar along the bottom of the view.
	var inner := Rect2(VIEW.position + Vector2(36, 36), VIEW.size - Vector2(72, 36 + 96))
	var gold := Color("ffd24d")
	var leads: String = _quest_arrow_leads(t)
	if inner.has_point(at):
		var bob: float = sin(snap.tick * 0.25) * 4.0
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
	if not snap.zone.exits.has(t):
		return ""
	var e: Dictionary = snap.zone.exits[t]
	var to = link.zone_info(e["to"]) if link.has_zone(e["to"]) else null
	if to == null:
		return ""
	match str(e.get("kind", "gate")):
		"city":
			return "through the %s gate" % _bare(_short_place(to)) if _is_district(to) else "out through the gate"
		"gate":
			return "to %s" % _short_place(to)
	return "to %s" % _place(to)


func _paint_overlay(ci: Control) -> void:
	if snap == null:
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
	for id in snap.bodies:
		var e = snap.bodies[id]
		if not e.alive and not e.ghost:
			continue
		# A figure drawn from gear frames stands taller than the older sprites.
		var top: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, _actor_top(e)))
		if not screen.has_point(top):
			continue
		var name_col: Color = Color("ff9a8a") if e.hostile else (Color("ffffff") if e.kind == "player" else Color("bfe6ff"))
		# A beast that will not start a fight with you (G1): muted grey.
		if e.hostile and e.kind == "npc" and e.ignores_me:
			name_col = Color("9a9a9a")
		if e.kind == "adventurer":
			# Adventurers' names in their side's colour (FACTIONS 2); red for an enemy of yours.
			name_col = Color("ff6a5a") if Rules.enemies(e, snap.me) else (Color("9fd0ff") if e.side == "concord" else Color("c8c8d0"))
			if e.rich:
				name_col = name_col.lerp(Color("ffd24d"), 0.35)
		# Your teammates (docs/AI.md T5): names in brass, a brass ring.
		if e != snap.me and Group.mates(e, snap.me):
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
		if _debug_ai and e.debug_line != "":
			ci.draw_string_outline(_font, top + Vector2(-90, 12), e.debug_line, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, 3, Color.BLACK)
			ci.draw_string(_font, top + Vector2(-90, 12), e.debug_line, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, Color("b0ffb0"))
			# A teammate's team: its intent and focus (docs/AI.md T5).
			if e.debug_team_line != "":
				ci.draw_string_outline(_font, top + Vector2(-90, 24), e.debug_team_line, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, 3, Color.BLACK)
				ci.draw_string(_font, top + Vector2(-90, 24), e.debug_team_line, HORIZONTAL_ALIGNMENT_CENTER, 180, 10, BRASS)
		# An army's title over the name, in its colour (FACTIONS 5.3).
		if (e.kind == "player" or e.kind == "adventurer") and e.army != "":
			var title_col: Color = Color("9fc4ff") if e.army == "dawn_guard" else Color("ff8a6a")
			ci.draw_string_outline(_font, top + Vector2(-110, -21), Armies.army_title(e), HORIZONTAL_ALIGNMENT_CENTER, 220, 11, 4, Color.BLACK)
			ci.draw_string(_font, top + Vector2(-110, -21), Armies.army_title(e), HORIZONTAL_ALIGNMENT_CENTER, 220, 11, title_col)
		if e.hp < e.max_hp:
			ci.draw_rect(Rect2(top + Vector2(-23, -2), Vector2(46, 6)), Color.BLACK)
			ci.draw_rect(Rect2(top + Vector2(-22, -1), Vector2(44.0 * e.hp / e.max_hp, 4)), Color("e0463c"))
		# A Legend of its side shines gold (FACTIONS 8).
		if Rules.is_character(e) and int(e.reputation.get(Rules.side_group(e.side), 0)) >= Data.LEGEND_REPUTATION and e.alive:
			var aura: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.95))
			ci.draw_arc(aura, 22.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.3, 0.8), 3.0)
		# IAO's claim ring: the creature you are fighting is yours.
		if e.claimed_by == snap.me.id and e.alive:
			var claim_feet: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.95))
			ci.draw_arc(claim_feet, 18.0, 0.0, TAU, 24, Color.BLACK, 4.0)
			ci.draw_arc(claim_feet, 18.0, 0.0, TAU, 24, Color("7fd07f"), 2.0)
		if e.effects.has("paralysed"):
			# A broken ring turning slowly at the creature's feet.
			var feet: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.9))
			for k in range(6):
				var from_angle: float = k * TAU / 6.0 + snap.tick * 0.06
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
		return pics[((snap.tick / 12) % 2) * count + mix]
	return pics[mix]


## The tiles whose new picture is clear round the rock or plant, and the
## ground a neighbour may lend them (walkable, drawn whole, not a prop).
const GROUND_UNDER := [Tiles.ORE, Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE, Tiles.HERB]
const GROUND_KINDS := [Tiles.GRASS, Tiles.DIRT, Tiles.ROAD, Tiles.SAND, Tiles.SNOW, Tiles.ASH, Tiles.FLOOR, Tiles.PAVING, Tiles.STREET, Tiles.PLANKS]
const NEIGHBOURS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
## [ground tile, its position] under each such tile, worked out once per zone.
var _under := {}
var _under_map = null


## The ground under an ore or herb tile: the nearest walkable neighbour's
## (the four sides, then the corners), else grass where it stands.
func _ground_under(p: Vector2i) -> Array:
	if _under_map != snap.zone:
		_under.clear()
		_under_map = snap.zone
	if _under.has(p):
		return _under[p]
	var found: Array = [Tiles.GRASS, p]
	for d in NEIGHBOURS:
		var q: Vector2i = p + d
		if snap.zone.in_bounds(q) and snap.zone.get_tile(q) in GROUND_KINDS:
			found = [snap.zone.get_tile(q), q]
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
	var kind: String = Props.tree_kind(tile, snap.zone.biome, p)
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
		if snap.zone.in_bounds(p + d) and snap.zone.get_tile(p + d) == ground:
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
			if snap.zone.in_bounds(p) and _tree_is_prop(snap.zone.get_tile(p)):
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
	for at in snap.zone.props_in(Rect2i(x0 - r.x, y0, x1 - x0 + 1 + 2 * r.x, y1 - y0 + 1 + r.y + 1)):
		if bool(_prop_info(snap.zone.props[at]).get("flat", false)) != flat:
			continue
		if not rows.has(at.y):
			rows[at.y] = []
		rows[at.y].append(at)
	return rows


func _draw_prop_row(ci: CanvasItem, rows: Dictionary, row: int) -> void:
	for at in rows.get(row, []):
		var kind: String = snap.zone.props[at]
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
		if info.has("fire"):
			_draw_fire(ci, at, info["fire"])


## The flames of the prop at `at` (index "fire": base offsets from the prop's
## base point, and sizes), drawn in code: view/fire.gd.
func _draw_fire(ci: CanvasItem, at: Vector2i, fires: Array) -> void:
	var t: float = snap.tick / float(Rules.TICKS_PER_SECOND) + _acc
	var h: float = float(absi(at.x * 31 + at.y * 17) % 97)
	var foot := Vector2(at) * TILE + Vector2(TILE * 0.5, TILE)
	for i in range(fires.size()):
		var f: Dictionary = fires[i]
		Fire.draw(ci, foot + Vector2(float(f["x"]), float(f["y"])), float(f["s"]), t, h + 1.7 * i, _fire_bright)


## Which look of `kind` stands at `at`: an animated kind's frame by the
## clock ("frames" at "fps", out of step with its neighbours), a joining
## kind's by its neighbours of the same kind, anything else by the hash.
func _prop_look(kind: String, at: Vector2i, count: int) -> int:
	var info: Dictionary = _prop_info(kind)
	if info.has("frames"):
		var t: float = snap.tick / float(Rules.TICKS_PER_SECOND) + _acc
		return (int(t * float(info.get("fps", 6))) + absi(at.x * 7 + at.y * 13)) % count
	if bool(info.get("joins", false)):
		# Neighbours of the same kind join; so do tiles the index names in
		# "joins_with" (a bridge joins the road at its ends: the WORLD_TILES
		# kind names, "road", "dirt"...), so no railing crosses the road.
		var with: Array = info.get("joins_with", [])
		var mask := 0
		for d in [[Vector2i(0, -1), 1], [Vector2i(1, 0), 2], [Vector2i(0, 1), 4], [Vector2i(-1, 0), 8]]:
			var q: Vector2i = at + d[0]
			if str(snap.zone.props.get(q, "")) == kind:
				mask += int(d[1])
			elif not with.is_empty() and snap.zone.in_bounds(q) and with.has(str(WORLD_TILES.get(snap.zone.get_tile(q), [""])[0])):
				mask += int(d[1])
		return mini(mask, count - 1)
	return absi((at.x * 73856093) ^ (at.y * 19349663)) % count


func _draw_tree_row(rows: Dictionary, row: int) -> void:
	for p in rows.get(row, []):
		var tile: int = snap.zone.get_tile(p)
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
		return _art.texture("%s_%d" % [base, (snap.tick / 12) % count])
	return _art.texture("%s_%d" % [base, absi((p.x * 73856093) ^ (p.y * 19349663)) % count])


func _draw_canopy(p: Vector2i, pine: bool = false) -> void:
	Ground._draw_canopy(self, p, pine)


func _draw_actor(e) -> void:
	Actors._draw_actor(self, e)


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
	if e.move_delay > 0 and snap.tick - e.moved_tick < e.move_delay:
		frame = WALK_CYCLE[(snap.tick / 3) % WALK_CYCLE.size()]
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
	if int(e.effects.get("slowed", 0)) > 0:
		shade = shade * SLOWED_TINT
	if e.hidden:
		shade.a = 0.35
	draw_texture_rect(tex, _creature_rect(origin, info), false, shade)
	return true


## The index key of `e`'s frames: "<template>@<landmass>" where its zone
## has a skin for it (Data.REGION_SKINS, as World sets its tint) and Line B
## drew that skin; else its template.
func _creature_key(e) -> String:
	if not Data.REGION_SKINS.get(snap.zone.landmass, {}).has(e.template):
		return e.template
	var key: String = "%s@%s" % [e.template, snap.zone.landmass]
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
	return -TILE * (0.8 if _gear_tall.has(e.id) else 0.5) + _mount_lift(e)
## A gear frame is 56 by 80 and stands on the bottom middle of its tile.
const GEAR_FRAME := Vector2(56, 80)
const GEAR_SHORT: Array[String] = ["dwarf", "halfling", "gnome"]


## For tools/gear_preview.gd: whether `e` would be drawn from gear frames now.
func _draw_gear_check(e) -> bool:
	return Actors._draw_gear_check(self, e)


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


## Mount frames (docs/MOUNTS.md; assets/gear/mount/, made by tools/gear_recipes.py):
## per look {"size", "ground", "seat": {"short"|"tall": [x, y]}, "frames", ...}.
## A frame is drawn as is, centred on its tile with its ground row on the
## tile's bottom - 2 (as a gear frame); the rider is lifted by the seat. A
## second picture, "_over", is drawn over the rider (what hides its legs).
const MOUNT_INDEX := "res://assets/gear/mount/index.json"
var _mounts = null


## A mount's entry in the index, {} when it has no frames (or F7 asks for the older art).
func _mount_info(look: String) -> Dictionary:
	if old_world_art or look == "":
		return {}
	if _mounts == null:
		_mounts = {}
		if FileAccess.file_exists(MOUNT_INDEX):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(MOUNT_INDEX))
			if parsed is Dictionary:
				_mounts = parsed
	return _mounts.get(look, {})


## How far up (negative) `e`'s rider is drawn: the seat of its mount's art,
## else a little (the drawn horse of before the art), 0 on foot.
func _mount_lift(e) -> float:
	if e.mounted == "":
		return 0.0
	var info: Dictionary = _mount_info(e.mounted)
	if info.is_empty():
		return -8.0
	return float(info["seat"]["short" if e.race_id in GEAR_SHORT else "tall"][1])


## Where a mount's frame goes, `origin` being where its tile is drawn.
func _mount_rect(origin: Vector2, info: Dictionary) -> Rect2:
	var size := Vector2(float(info["size"][0]), float(info["size"][1]))
	return Rect2(origin + Vector2(TILE * 0.5 - size.x * 0.5, TILE - 2.0 - float(info["ground"])), size)


## The mount frame of `e` for its facing and step: [whole, over], null for a
## picture it lacks.
func _mount_textures(e, info: Dictionary) -> Array:
	var frame := 0
	if e.move_delay > 0 and snap.tick - e.moved_tick < e.move_delay:
		frame = 1 + (snap.tick / 3) % 4
	var name := "gear/mount/%s_%s_%d" % [e.mounted, DIR_NAMES.get(e.heading, "d"), frame]
	var whole = _art.texture(name)
	if whole == null:
		return []
	return [whole, _art.texture(name + "_over") if info.get("over", false) else null]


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
	Actors._paint_glows(self, ci)


## Holds and the gate on a body, on the overlay (screen space): rooted, a
## green ring with roots; steadied, a thin pale ring; blinded, a grey swirl
## over the head; Homeward Gate's channel, a ring at the feet filling over
## its wait (a blow ends the channel, and the ring with it).
func _paint_hold_marks(ci: Control, e, top: Vector2) -> void:
	if not e.alive:
		return
	var feet: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, TILE * 0.9))
	if int(e.effects.get("rooted", 0)) > 0:
		_squashed_arc(ci, feet, 21.0, 0.0, TAU, Color("78a046"), 2.5)
		for k in range(6):
			var a: float = k * TAU / 6.0 + 0.3
			var at: Vector2 = feet + Vector2(cos(a) * 19.0, sin(a) * 8.0)
			ci.draw_line(at, at + Vector2(cos(a) * 4.0, -9.0), Color.BLACK, 4.0)
			ci.draw_line(at, at + Vector2(cos(a) * 4.0, -9.0), Color("5a8232"), 2.0)
	if int(e.effects.get("steadied", 0)) > 0:
		_squashed_arc(ci, feet, 20.0, 0.0, TAU, Color("c8c8d2"), 1.5)
	if int(e.effects.get("disarmed", 0)) > 0:
		# A small cross at the weapon hand (a creature: over its middle).
		var hand: Vector2 = _to_screen(_gear_hand(e)) if _draw_gear_check(e) else feet + Vector2(0, -TILE * 0.6)
		for d in [Vector2(5, 5), Vector2(5, -5)]:
			ci.draw_line(hand - d, hand + d, Color.BLACK, 4.0)
		for d in [Vector2(5, 5), Vector2(5, -5)]:
			ci.draw_line(hand - d, hand + d, Color("dc6e50"), 2.0)
	if int(e.effects.get("blinded", 0)) > 0:
		var head: Vector2 = top + Vector2(0, 14)
		for k in range(3):
			var a0: float = k * 1.05 + snap.tick * 0.08
			ci.draw_arc(head, 9.0 + k * 3.0, a0, a0 + 3.8, 12, Color("3c3c46"), 2.0)
	if e.gate_at > 0:
		var wait: float = float(Data.SPELLS["homeward_gate"].get("wait", 100))
		var done: float = clampf(1.0 - float(e.gate_at - snap.tick) / wait, 0.0, 1.0)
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
	var t: float = snap.tick / float(Rules.TICKS_PER_SECOND) + _acc
	for e in _view_actors(v[0], v[1], v[2], v[3]):
		if not e.alive or e.effects.is_empty() or (e.hidden and e != snap.me):
			continue
		var origin: Vector2 = _visual_pos(e)
		var corner: Vector2 = _gear_rect(e, origin).position - AURA_FRAME_AT
		if int(e.effects.get("warded", 0)) > 0:
			_draw_aura(ci, "bubble", Color("78c8ff"), corner, t + e.id, 0.6)
		for effect in BODY_MOTES:
			if int(e.effects.get(effect, 0)) > 0:
				_draw_aura(ci, "embers", BODY_MOTES[effect][0], corner, t + e.id + effect.length(), BODY_MOTES[effect][1])
		if e == snap.me and int(e.effects.get("veiled", 0)) > 0:
			_draw_aura(ci, "light", Color("4a5a80"), corner, t, 1.0)
	# A readied blow (SPELLS S4-S5): a small glow at the weapon hand while
	# it waits, on anyone drawn from gear frames.
	for e in _view_actors(v[0], v[1], v[2], v[3]):
		if not e.alive or e.next_blow.is_empty() or (e.hidden and e != snap.me):
			continue
		var blow: Dictionary = e.next_blow
		if snap.tick > int(blow.get("until", 0)) or int(blow.get("left", 0)) <= 0:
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
	origin += Vector2(0, _mount_lift(e))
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
	_lights = Glow.collect(self, v)
	Glow.paint_ground(ci, _lights)


## The halo of the same lights over the props and bodies (view/glow.gd).
func _paint_light_top(ci: CanvasItem) -> void:
	var since: int = _prof_start()
	Glow.paint_top(ci, _lights)
	_prof_add("_paint_light_top", since)


## The boss fighting you, or null: a living boss in view whose target you
## are, who holds a grudge against you, or whom you have targeted.
func _boss_fighting_you():
	var p = snap.me
	var v: Array[int] = _view_tiles()
	for e in _view_actors(v[0], v[1], v[2], v[3]):
		if e.alive and not Rules.is_character(e) and bool(Data.NPCS.get(e.template, {}).get("boss", false)):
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
	Actors._draw_aura(self, ci, shape, colour, at, t, strength)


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
	var swing: int = int(e.cooldown["attack"])
	var since: int = World.ATTACK_DELAY - swing
	if swing > 0 and since >= 0 and since < STRIKE_TICKS:
		return 5 if since < STRIKE_TICKS / 2 else 6
	var seen: Array = _cast_seen.get(e.id, [e.cast_at, -1000])
	if e.cast_at > int(seen[0]) and _cast_seen.has(e.id):
		seen = [e.cast_at, snap.tick]
	elif e.cast_at != int(seen[0]):
		seen = [e.cast_at, int(seen[1])]
	_cast_seen[e.id] = seen
	return 7 if snap.tick - int(seen[1]) < CAST_SHOW else 0


## The character's states as small badges at the bottom left of the view:
## safe mode, meditating, hidden, well fed, carrying the Relic, renegade,
## beginner, warded by a Knot.
func _paint_badges(ci: Control) -> void:
	Actors._paint_badges(self, ci)


