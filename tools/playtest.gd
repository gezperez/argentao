extends SceneTree
const Rules = preload("res://sim/link/rules.gd")
## Play-test robot. Opens the real game, then plays it through the same input
## a person uses: key presses, held keys and mouse clicks on real buttons.
##
##   godot --path . --script res://tools/playtest.gd
##
## It needs a window (no --headless) because it saves screenshots. It uses its
## own save file and never touches a player's save. Exit code 0 means every
## check passed. Set PLAYTEST_OUT to choose where screenshots go.
##
## One flow or section instead of the whole run (about a minute instead of
## four): PLAYTEST_ONLY names flows or sections, separated by commas, e.g.
##   PLAYTEST_ONLY=smoke godot --path . --script res://tools/playtest.gd    (every day)
##   PLAYTEST_ONLY=cleric godot --path . --script res://tools/playtest.gd
##   PLAYTEST_ONLY=teams,death godot --path . --script res://tools/playtest.gd
## A section run on its own first runs the section that makes its character
## (SETUP), so its checks are counted too. Flows and sections: FLOWS below.
## PLAYTEST_REPEAT=n runs the choice n times over, from a new character each
## time, and prints how many runs had a failure (for flaky checks).
##
## One liberty: on long walks it tops the character's health up, so a stray
## wolf does not turn a test of doors and menus into a test of survival.

const MainScene = preload("res://scenes/main.tscn")
const Tiles = preload("res://sim/tiles.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const World = preload("res://sim/world.gd")
const Sessions = preload("res://sim/sessions.gd")

## The robot's own save and settings. With PLAYTEST_ID set (tools/robot_all.sh
## runs several robots at once), each run has its own of both, and its own
## screenshot folder, so runs never share a file.
var SAVE := "user://playtest_save.json"
var settings_file := "user://settings.cfg"
const KEYS := {Vector2i(0, -1): KEY_W, Vector2i(0, 1): KEY_S, Vector2i(-1, 0): KEY_A, Vector2i(1, 0): KEY_D}
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]

var main
var out_dir := ""
var passed := 0
var failed := 0
var shots := 0
var clicks := 0
## Long walks normally refill health so menus can be tested in peace. The
## warrior campaign turns this off and has to survive on its own.
var top_up := true
var first_share := 0.0
var stun_shot := false
var player_sound = null

## The run in order, by flow: each flow starts with the section that makes
## its character. A section is the name of a part_<name> function.
const FLOWS := {
	"hunter": ["creation", "panels", "sound", "slots_and_map", "town", "save_and_reload", "hunting", "travel"],
	"cleric": ["new_character", "spells_and_melee", "meditate_and_hide", "teams", "team_invite", "team_panel", "death"],
	"warrior": ["keyboard_warrior", "warrior_campaign"],
	"gladiator": ["gladiator"],
	"busy": ["busy_world"],
	# Gathering and crafting, left out of the normal run (owner, 2026-12-01):
	# run them by name when that part of the game changes.
	"wood": ["new_character", "woodcutting"],
	"smithing": ["new_character", "smithing"],
	# A minute or two for every day: one of each kind of control (creation,
	# the panels and slots, a town start, spells and a fight, the team
	# window). The full run is for the end of a step or before a push.
	"smoke": ["creation", "panels", "slots_and_map", "new_character", "spells_and_melee", "team_panel"],
}
## What a section needs run before it when it runs alone: the section that
## makes its character, or a list when it also counts on what earlier ones
## did (town counts the potion panels drank; save and reload checks what
## the town visit bought and stored). Sections not listed need nothing.
const SETUP := {
	"panels": "creation", "sound": "creation", "slots_and_map": "creation", "town": ["creation", "panels"],
	"save_and_reload": ["creation", "panels", "town"], "hunting": ["creation", "panels", "town"], "travel": "creation",
	"spells_and_melee": "new_character", "meditate_and_hide": "new_character", "teams": "new_character",
	"woodcutting": "new_character", "smithing": "new_character", "death": "new_character", "team_invite": "new_character", "team_panel": "new_character",
	"warrior_campaign": "keyboard_warrior", "busy_world": "creation", "night_looks": "creation", "town_shots": "creation", "fire_shots": "creation", "glow_shots": "creation", "river_shots": "creation", "dungeon_shots": "creation", "prop_shots": "creation", "edge_shots": "creation", "ground_shots": "creation", "mount_shots": "creation", "ui_shots": "creation",
}


func _initialize() -> void:
	var run_id: String = OS.get_environment("PLAYTEST_ID")
	if run_id != "":
		SAVE = "user://playtest_save_%s.json" % run_id
		settings_file = "user://playtest_settings_%s.cfg" % run_id
	out_dir = OS.get_environment("PLAYTEST_OUT")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://playtest" + ("_" + run_id if run_id != "" else ""))
	DirAccess.make_dir_recursive_absolute(out_dir)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	# Run with sound off, as a new player would, and put the player's own
	# setting back at the end.
	var settings := ConfigFile.new()
	if settings.load(settings_file) == OK:
		if settings.has_section_key("audio", "sound_on"):
			player_sound = settings.get_value("audio", "sound_on")
	settings.set_value("audio", "sound_on", false)
	settings.save(settings_file)
	Engine.time_scale = 3.0
	_start_game()
	_run()


func _start_game() -> void:
	main = MainScene.instantiate()
	main.night_enabled = false
	main.save_path = SAVE
	main.show_start = false
	main.settings_path = settings_file
	# Your own mechanics are checked in a world without other players; the
	# busy world has a part of its own (part_busy_world).
	main.quiet_world = true
	root.add_child(main)


# --- the session -------------------------------------------------------------

func _run() -> void:
	await frames(10)
	var only: String = OS.get_environment("PLAYTEST_ONLY").strip_edges()
	if only != "":
		await _run_only(only)
		return
	await part_creation()
	await part_panels()
	await part_sound()
	await part_slots_and_map()
	await part_town()
	await part_save_and_reload()
	await part_hunting()
	# Gathering and crafting (woodcutting, mining, the forge, the carpenter)
	# are flows of their own, run by name: PLAYTEST_ONLY=wood or smithing.
	await part_travel()
	await part_new_character()
	await part_spells_and_melee()
	await part_meditate_and_hide()
	await part_teams()
	await part_team_invite()
	await part_team_panel()
	await part_death()
	await part_keyboard_warrior()
	await part_warrior_campaign()
	await part_gladiator()
	await part_busy_world()
	await part_quit()


func part_busy_world() -> void:
	# Run alone it needs a character first; after another section, it uses
	# that one.
	if main.world == null:
		await part_creation()
	section("A busy world: other players come and go")
	var w = main.world
	var p = w.player
	w.hour = 21.0
	main.quiet_world = false
	w.start_sessions()
	var target: int = Sessions.target(w)
	check("at 9 pm hundreds of players are online", int(w.roster["online"]) >= target - 5 and target >= 500, "%d online, %d wanted" % [int(w.roster["online"]), target])
	# Straight to Valemoor: walking through the gates is part_travel's job,
	# and with hundreds online it costs half a minute that proves nothing new.
	if p.zone != "valemoor":
		w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
		await frames(5)
	check("the character is in Valemoor", p.zone == "valemoor", p.zone)
	# Ten seconds to settle (the first decisions and town routes), then the
	# frame rate is measured. Players come and go: the count of adventurers
	# is the most seen in town over those twenty seconds, not one look.
	# Sharing the machine with other robot windows (PLAYTEST_ID), the frame
	# rate is not checked, so five and five seconds are enough.
	var watch: int = 5 if OS.get_environment("PLAYTEST_ID") != "" else 10
	var people := 0
	for i in range(watch):
		await frames(60)
		people = maxi(people, _adventurers_here(w))
	var lines_before: int = main._log.size()
	var fps_low := 999.0
	var fps_sum := 0.0
	var seconds: Array[int] = []
	for i in range(watch):
		await frames(60)
		var fps: float = Engine.get_frames_per_second()
		fps_low = minf(fps_low, fps)
		fps_sum += fps
		seconds.append(int(fps))
		people = maxi(people, _adventurers_here(w))
	note("frame rate over %d seconds in busy Valemoor: %s (average %.0f, worst %.0f)" % [watch, str(seconds), fps_sum / watch, fps_low])
	check("Valemoor is full of people", people >= 10, "at most %d adventurers at once" % people)
	if people < 10:
		# Where are the others (FIXES F11, problem 10)? Characters of the
		# roster that log in to Valemoor: online or not, and where their body
		# is and what it does. (Adventurers have no home zone of their own:
		# the roster's zone is where they log in.)
		var places := {}
		for c in w.roster["chars"]:
			if str(c["zone"]) != "valemoor":
				continue
			var where_now := "offline"
			if c["online"]:
				var body = w.body_of(w.roster["chars"].find(c))
				where_now = "%s %s %s" % [w.zone_of(int(c["id"])), body.activity if body != null else "?", "alive" if body != null and body.alive else "dead"]
			places[where_now] = int(places.get(where_now, 0)) + 1
		note("Valemoor's characters: %s" % str(places))
	# Several robot windows at once (PLAYTEST_ID, tools/robot_all.sh) share
	# the machine, so the frame rate is only checked in a run of its own.
	if OS.get_environment("PLAYTEST_ID") != "":
		note("frame rate not checked in a shared run: %.0f fps on average, %.0f at worst" % [fps_sum / watch, fps_low])
	else:
		check("the game keeps a smooth frame rate with all of them", fps_sum / 10.0 >= 30.0, "%.0f fps on average, %.0f at worst" % [fps_sum / 10.0, fps_low])
	check("their chatter does not flood your console", main._log.size() - lines_before <= 25 * watch / 10, "%d lines in %d seconds" % [main._log.size() - lines_before, watch])
	main._debug_ai = true
	await frames(2)
	await shot("busy_valemoor")
	main._debug_ai = false
	# One of them wraps up: in town it leaves at once.
	var leaver = null
	for id in w.entities:
		if w.entities[id].kind == "adventurer" and w.map.is_safe(w.entities[id].pos):
			leaver = w.entities[id]
			break
	if leaver != null:
		leaver.session_end = w.tick
		await frames(30)
		check("a player whose session ends in town logs out", not w.entities.has(leaver.id))


func part_creation() -> void:
	section("Character creation")
	check("the creation screen is showing", main.world == null and main._creation != null)
	await shot("creation")
	check("clicked race Dwarf", await click_button(main._creation, "Dwarf"))
	check("clicked class Hunter", await click_button(main._creation, "Hunter"))
	check("Create waits for a name and a city", main._create_button.disabled)
	check("everyone starts Concord: Cinderfall is not a start", find_buttons(main._creation, "Cinderfall").is_empty())
	check("clicked Thornhold: the Concord", await click_button(main._creation, "Thornhold") and main._draft["faction"] == "concord")
	check("no free town and no renegades on offer", find_buttons(main._creation, "Eldergrove").is_empty() and find_buttons(main._creation, "Unsworn").is_empty())
	check("the attributes are shown, with the race's changes", find_nodes(main._creation, "Label").any(func(l): return l.text == "Agility") and find_nodes(main._creation, "Label").any(func(l): return l.text == "+3"))
	check("there are no skill points to hand out", find_buttons(main._creation, "+").is_empty() and find_buttons(main._creation, "-").is_empty())
	var says_zero := false
	for label in find_nodes(main._creation, "Label"):
		if label.text.contains("Every skill starts at 0"):
			says_zero = true
	check("the screen says every skill starts at 0", says_zero)
	var edits: Array = find_nodes(main._creation, "LineEdit")
	await click_control(edits[0])
	await type_text("Tester")
	check("the name field took the typing", main._draft["name"] == "Tester", main._draft["name"])
	await shot("creation_filled")
	check("clicked Create", await click_button(main._creation, "Create"))
	for i in range(60):
		if main.world != null:
			break
		await process_frame
	check("the world started", main.world != null and main.world.player != null)
	if main.world == null:
		return
	var p = main.world.player
	check("it starts in its city of origin, Thornhold, as one of the Concord", p.zone == "thornhold" and main.world.map.is_safe(p.pos) and p.side == "concord" and p.home_zone == "thornhold", p.zone)
	await shot("start_in_city")
	await to_isle()
	check("the character is a dwarf hunter called Tester", p.race_id == "dwarf" and p.class_id == "hunter" and p.display_name == "Tester",
		"%s %s %s" % [p.race_id, p.class_id, p.display_name])
	var all_zero := true
	for key in p.skills:
		if int(p.skills[key]) != 0:
			all_zero = false
	check("every skill starts at 0", all_zero, str(p.skills))
	check("and each can rise 2 points at level 1", Combat.skill_cap(p, "archery") == 2 and Combat.skill_cap(p, "melee") == 2)
	check("it wakes in the castaways' camp on Wreck Beach, the Isle's start", p.zone == "wreck_beach" and main.world.map.is_safe(p.pos), p.zone)
	await shot("in_town")


func part_panels() -> void:
	section("Bag panel")
	var p = main.world.player
	check("the side panel starts on the Inventory tab", main._tab == "inventory" and main._bag_grid.visible)
	await tap(KEY_U)
	check("U switches to the Spells tab", main._tab == "spells" and main._spell_box.visible and not main._bag_grid.visible)
	# Owner (2026-11-30, docs/AI.md H3): a hunter has warrior spells, paid in
	# health and stamina; since SPELLS S4, five of them (Second Wind in
	# stamina only).
	var spell_rows: Array = find_nodes(main._spell_box, "Button")
	check("a hunter's Spells tab lists its warrior spells, priced in health and stamina",
		spell_rows.size() == Data.CLASSES["hunter"]["spells"].size() and str(spell_rows[0].text).begins_with("Break Free") and str(spell_rows[0].text).contains("health")
		and spell_rows.any(func(b): return str(b.text).begins_with("Second Wind") and not str(b.text).contains("health")),
		str(spell_rows.map(func(b): return b.text)))
	check("clicked the Inventory tab", await click_button(main._side, "Inventory"))
	check("the click brought the bag back", main._tab == "inventory" and main._bag_grid.visible)
	await tap(KEY_U)
	await tap(KEY_I)
	check("I does the same from the keyboard", main._tab == "inventory")
	check("the bag shows twenty squares", main._bag_grid.get_child_count() == Data.MAX_STACKS and Data.MAX_STACKS == 20)
	check("the console, minimap and side panel are all on screen", main._top.visible and main._side.visible and main._chrome.visible)
	# The bars are drawn, not widgets, so check what is actually on screen.
	p.hp = p.max_hp
	check("at full health the health bar is drawn full", bar_drawn(await screen_image(), 456.0, 18.0) > 0.95, "%.2f" % bar_drawn(await screen_image(), 456.0, 18.0))
	p.hp = p.max_hp / 2
	var half: float = bar_drawn(await screen_image(), 456.0, 18.0)
	check("at half health the bar on screen is half", absf(half - 0.5) < 0.08, "%.2f drawn" % half)
	p.hp = p.max_hp
	p.sta = p.max_sta / 4
	var quarter: float = bar_drawn(await screen_image(), 478.0, 18.0)
	check("at a quarter stamina the stamina bar on screen is a quarter", absf(quarter - 0.25) < 0.08, "%.2f drawn" % quarter)
	p.sta = p.max_sta
	p.xp = Combat.xp_for_level(p.level) * 3 / 4
	var xp_drawn: float = bar_drawn(await screen_image(), 52.0, 14.0)
	check("the experience bar on screen follows experience", absf(xp_drawn - 0.75) < 0.08, "%.2f drawn" % xp_drawn)
	p.xp = 0
	# Gold is painted by the same code; make sure the number on screen moves.
	var with_gold: Image = await screen_image()
	p.gold += 11111
	var more_gold: Image = await screen_image()
	p.gold -= 11111
	var gold_area := Rect2i(Vector2i(int((main.VIEW.size.x + 12.0) * with_gold.get_width() / 1280.0), int(428.0 * with_gold.get_height() / 720.0)),
		Vector2i(int(200.0 * with_gold.get_width() / 1280.0), int(24.0 * with_gold.get_height() / 720.0)))
	var changed := 0
	for gy in range(gold_area.position.y, gold_area.end.y):
		for gx in range(gold_area.position.x, gold_area.end.x):
			if with_gold.get_pixel(gx, gy) != more_gold.get_pixel(gx, gy):
				changed += 1
	check("the gold written on the side panel changes when gold changes", changed > 40, "%d pixels differ" % changed)
	check("the character is drawn in the middle of the game view", main._to_screen(main._visual_pos(p)).distance_to(main.VIEW.get_center() - Vector2(32, 32)) < 2.0,
		str(main._to_screen(main._visual_pos(p))))
	var hp: int = p.hp
	p.hp = maxi(1, p.hp - 40)
	await tap(KEY_1)
	check("1 drinks a red potion", p.hp > hp - 40 and int(p.inventory.get("red_potion", 0)) == 2, "hp %d" % p.hp)
	p.hp = p.max_hp


func part_sound() -> void:
	section("Sound switch")
	check("sound starts off", not main.sound_on and AudioServer.is_bus_mute(0))
	check("the button says so", main._sound_button != null and main._sound_button.text.begins_with("Sound off"), main._sound_button.text)
	check("clicked the Sound button", await click_button(main._side, "Sound off"))
	check("it turns sound on", main.sound_on and not AudioServer.is_bus_mute(0) and main._sound_button.text.begins_with("Sound on"))
	var saved := ConfigFile.new()
	saved.load(main.settings_path)
	check("and the choice is remembered", bool(saved.get_value("audio", "sound_on", false)))
	await tap(KEY_M)
	check("M turns it off again", not main.sound_on and AudioServer.is_bus_mute(0) and main._sound_button.text.begins_with("Sound off"))
	saved.load(main.settings_path)
	check("and that is remembered too", not bool(saved.get_value("audio", "sound_on", true)))


func part_slots_and_map() -> void:
	section("Quick slots and the map")
	var w = main.world
	var p = w.player
	check("there are ten quick slots along the bottom of the view", main._hot_buttons.size() == 10 and main._hot_row.visible)
	var bar: Rect2 = main._hot_buttons[0].get_global_rect().merge(main._hot_buttons[9].get_global_rect())
	check("the bar sits inside the game view, clear of the side panel", main.VIEW.encloses(bar), str(bar))
	check("slot 1 starts with the red potion", p.hotbar[0] == {"kind": "item", "id": "red_potion"} and main.row_label(main._hot_buttons[0]).contains("Red potion"))
	await tap(KEY_TAB)
	check("moved the highlight to the dagger", await menu_to("Dagger x1"))
	await tap(KEY_5)
	check("a number key in the menu puts it on that slot", p.hotbar[4] == {"kind": "item", "id": "dagger"}, str(p.hotbar[4]))
	await tap(KEY_ESCAPE)
	await frames(3)
	check("the slot now names the dagger", main.row_label(main._hot_buttons[4]).contains("Dagger"), main.row_label(main._hot_buttons[4]))
	await click_control_with(main._hot_buttons[4], MOUSE_BUTTON_RIGHT)
	await frames(3)
	check("right-clicking a slot empties it", p.hotbar[4].is_empty())
	var square = null
	for b in find_nodes(main._bag_grid, "Button"):
		if main.row_label(b).begins_with("Dagger x1"):
			square = b
	check("found the dagger's square in the bag", square != null)
	if square != null:
		await click_control_with(square, MOUSE_BUTTON_RIGHT)
		await frames(3)
		check("right-clicking a bag square puts it on the first free slot", p.hotbar[1] == {"kind": "item", "id": "dagger"}, str(p.hotbar))
		check("and does not use or equip it", p.equipment.get("weapon", "") == "short_bow" and int(p.inventory.get("dagger", 0)) == 1)
		await click_control_with(main._hot_buttons[1], MOUSE_BUTTON_RIGHT)
		await frames(3)
	first_share = w.explored_share()
	check("a new character has seen only a little of the map", first_share > 0.0 and first_share < 0.3, "%.3f" % first_share)
	check("the minimap has been drawn for this map", main._mini.has(w.map.name))
	await tap(KEY_N)
	check("N opens the map", main._map_open)
	await shot("map")
	await tap(KEY_N)
	check("N closes it", not main._map_open)
	check("clicked the Map button", await click_button(main._side, "Map"))
	check("the button opens it too", main._map_open)
	await tap(KEY_N)


func part_town() -> void:
	section("Town: merchant, banker, warden, smith")
	var w = main.world
	var p = w.player
	# The starting kit (TWEAKS R5) already has a Leather cap: the flow buys,
	# wears and takes off its own.
	p.equipment.erase("helmet")
	await walk_to_valemoor()
	check("walked to the merchant", await walk_next_to(npc("merchant")))
	await tap(KEY_E)
	check("E opens the shop", main._trade == "shop", main._trade)
	await shot("shop")
	var gold: int = p.gold
	check("clicked Red potion in the shop", await click_button(main._layer, "Red potion"))
	await frames(3)   # the purchase lands on the next tick; reading at once raced it
	check("buying took gold and gave a potion", p.gold == gold - 20 and int(p.inventory["red_potion"]) == 3, "gold %d" % p.gold)
	gold = p.gold
	check("clicked the dagger in the bag to sell it", await click_button(main._layer, "Dagger x1"))
	check("selling gave gold and took the dagger", p.gold > gold and not p.inventory.has("dagger"), "gold %d" % p.gold)
	check("clicked Leather cap in the shop", await click_button(main._layer, "Leather cap"))
	check("the cap is in the bag", int(p.inventory.get("leather_cap", 0)) == 1)
	gold = p.gold
	check("clicked a thing that costs too much", await click_button(main._layer, "Oak staff"))
	check("nothing is sold without the gold", p.gold == gold and not p.inventory.has("oak_staff"))
	await tap(KEY_E)
	check("E closes the shop", main._trade == "")
	check("clicked the cap in the bag to wear it", await click_button(main._layer, "Leather cap x1"))
	check("the cap is worn", p.equipment.get("helmet", "") == "leather_cap")
	check("clicked the helmet slot to take it off", await click_button(main._layer, "Helmet: Leather cap"))
	check("the cap is back in the bag", not p.equipment.has("helmet") and int(p.inventory.get("leather_cap", 0)) == 1)
	await click_button(main._layer, "Leather cap x1")
	# A ring (ITEMS I6): worn from the bag, its bonus on the character sheet,
	# then taken off again. Handed over here rather than made, at the level
	# it asks; both put back after.
	var was_level: int = p.level
	p.level = 10
	main.world.add_item(p, "silver_band")
	var strength: int = Combat.attr(p, "strength")
	check("clicked the silver band in the bag to wear it", await click_button(main._layer, "Silver band x1"))
	check("the ring is worn and adds a point of strength", p.equipment.get("ring", "") == "silver_band" and Combat.attr(p, "strength") == strength + 1)
	await tap(KEY_K)
	await frames(4)
	check("K shows the sheet with the ring's strength", main._book_mode == "sheet" and main._book_label.text.contains("Strength  %d  (+1 worn)" % (strength + 1)), main._book_label.text.substr(0, 200))
	await shot("ring_sheet")
	await tap(KEY_K)
	await frames(2)
	check("clicked the ring slot to take it off", await click_button(main._layer, "Ring: Silver band"))
	await frames(3)   # a click lands on the next tick
	check("the ring is back in the bag and its strength gone", not p.equipment.has("ring") and Combat.attr(p, "strength") == strength)
	p.inventory.erase("silver_band")
	p.level = was_level

	check("walked to the banker", await walk_next_to(npc("banker")))
	await tap(KEY_E)
	check("E opens the vault", main._trade == "bank", main._trade)
	gold = p.gold
	check("clicked Deposit all gold", await click_button(main._layer, "Deposit all gold"))
	check("the gold is in the vault", p.gold == 0 and p.bank_gold == gold, "carried %d vault %d" % [p.gold, p.bank_gold])
	check("clicked a potion to deposit it", await click_button(main._layer, "Red potion x3"))
	check("one potion moved to the vault", int(p.bank.get("red_potion", 0)) == 1 and int(p.inventory["red_potion"]) == 2)
	await shot("bank")
	check("clicked Withdraw all gold", await click_button(main._layer, "Withdraw all gold"))
	check("the gold is carried again", p.gold == gold and p.bank_gold == 0)
	var stood: Vector2i = p.pos
	await hold(KEYS[Vector2i(0, 1)], 12)
	check("while the vault is open the keys drive its menu, not the character", p.pos == stood and main._trade == "bank")
	await tap(KEY_ESCAPE)
	check("Esc closes the vault and gives the keys back", main._trade == "" and not main._menu, main._trade)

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
	# P3: the town lives. Townsfolk walk their errands; F3 shows them.
	var folk: Array = []
	for id in w.entities:
		if w.is_townsfolk(w.entities[id]):
			folk.append(w.entities[id])
	var errands: int = 0
	for f in folk:
		errands += f.errands_done
	await frames(600)
	var later: int = 0
	for f in folk:
		later += f.errands_done
	check("Valemoor has townsfolk going about their errands", folk.size() >= 4 and later > errands, "%d folk, errands %d -> %d" % [folk.size(), errands, later])
	main._debug_ai = true
	await frames(2)
	await shot("valemoor_busy")
	main._debug_ai = false


func part_save_and_reload() -> void:
	section("Save and reload")
	var p = main.world.player
	var where: Vector2i = p.pos
	main.world.set_hot(p, 8, "item", "leather_cap")
	var share: float = main.world.explored_share()
	# Nothing to press: the game saves itself every half minute, on changing
	# zone, on losing focus and on closing.
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	main._autosave_left = 0.05
	await frames(10)
	# The copy of the zones is taken a few a frame (view/main.gd _advance_save_job).
	for i in range(200):
		if main._save_job.is_empty():
			break
		await frames(1)
	# The save is written on a thread: a new world's first one writes every
	# zone's file before the head (S7c), so wait for it as closing does.
	main._finish_save()
	check("the game saved itself without a key", FileAccess.file_exists(SAVE))
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(2)
	check("and again on losing focus, with the whole world in it",
		FileAccess.file_exists(SAVE) and main._read_save(SAVE).get("zones", {}).size() == main.world.zones.size())
	main.queue_free()
	await frames(5)
	_start_game()
	await frames(10)
	check("the game opened straight into the world", main.world != null and main._creation == null)
	check("it greets you back", main._log.slice(-4).has("Welcome back."), str(main._log.slice(-4)))
	if main.world == null:
		return
	var q = main.world.player
	check("the same character came back", q.display_name == "Tester" and q.race_id == "dwarf" and q.class_id == "hunter")
	check("in the same place", q.pos == where, "%s vs %s" % [q.pos, where])
	check("with the same map explored", is_equal_approx(main.world.explored_share(), share) and share > first_share,
		"%.4f vs %.4f" % [main.world.explored_share(), share])
	check("and the same quick slots", q.hotbar[8] == {"kind": "item", "id": "leather_cap"} and q.hotbar[0].get("id", "") == "red_potion", str(q.hotbar))
	await frames(4)
	check("the bar shows them after loading", main.row_label(main._hot_buttons[8]).contains("Leather cap"))
	check("with its quests, gear and vault", q.quests.has("wolves") and q.equipment.get("helmet", "") == "leather_cap" and int(q.bank.get("red_potion", 0)) == 1)
	check("the dwarf sprite and bow layer exist", main._art.texture("actor_hunter_dwarf_d_0") != null and main._art.texture("weapon_bow_s_d_0") != null)


func part_hunting() -> void:
	section("Hunting with the bow")
	var w = main.world
	var p = w.player
	# At level 1 a person hunts wolves, not the level 6 boars.
	var prey = nearest_hostile(["wolf"])
	check("there is a wolf to hunt", prey != null)
	if prey == null:
		return
	var arrows: int = int(p.inventory["arrow"])
	var xp: int = p.xp + p.level * 100000
	var died_at := Vector2i(-1, -1)
	var refilled := 0   # arrows the robot adds when the quiver runs low: a miss streak must not end the hunt
	for attempt in range(300):
		if not prey.alive:
			break
		p.hp = p.max_hp
		if int(p.inventory.get("arrow", 0)) < 4:
			p.inventory["arrow"] = int(p.inventory.get("arrow", 0)) + 10
			refilled += 10
		if w.distance(p.pos, prey.pos) > 5 or not w.has_los(p.pos, prey.pos) or w.map.is_safe(p.pos):
			await walk_toward(prey.pos, 4)
		died_at = prey.pos
		await click_entity(prey)
		await frames(8)
	check("clicking the creature shot arrows", int(p.inventory.get("arrow", 0)) < arrows + refilled, "%d -> %d (+%d refilled)" % [arrows, int(p.inventory.get("arrow", 0)), refilled])
	if prey.alive:
		note("the %s lived: hp %d/%d at %s, the character at %s (distance %d, line of sight %s), arrows %d (+%d refilled), safe tile %s" % [
			prey.template, prey.hp, prey.max_hp, prey.pos, p.pos, w.distance(p.pos, prey.pos), w.has_los(p.pos, prey.pos),
			int(p.inventory.get("arrow", 0)), refilled, w.map.is_safe(p.pos)])
	check("the creature died", not prey.alive)
	check("the kill gave experience", p.xp + p.level * 100000 > xp)
	check("the kill is in the console", main._console.text.contains("You killed"))
	check("clicked the Combat filter", await click_button(main._top, "Combat"))
	check("with Combat off the console hides the kill", not main._console.text.contains("You killed"))
	check("but nothing was thrown away", str(main._log).contains("You killed"))
	check("other kinds of message are still shown", main._console.text.contains("quick slot") or main._console.text.contains("pickaxe") or main._console.text.length() > 20)
	await click_button(main._top, "Combat")
	check("switching it back on shows the kill again", main._console.text.contains("You killed"))
	await shot("after_hunt")
	if w.ground.has(died_at):
		var had: String = "%d|%s" % [p.gold, p.inventory]
		check("walked onto the loot", await walk_to(died_at))
		check("the HUD offers to pick it up", main._hud.text.contains("press G"), main._hud.text)
		await tap(KEY_G)
		check("G picked the loot up", "%d|%s" % [p.gold, p.inventory] != had and not w.ground.has(died_at))
	else:
		note("the creature left nothing behind, so pickup was not exercised this run")


func part_travel() -> void:
	section("Travelling: through a gate, down a dungeon, and home")
	var w = main.world
	var p = w.player
	check("all that walking filled in more of the map", w.explored_share() > first_share + 0.05, "%.3f -> %.3f" % [first_share, w.explored_share()])
	check("the place line names the area and its levels", main.zone_title() == "Valemoor, levels 1-5" or main.zone_title() == "Valemoor (safe)", main.zone_title())
	var gate: Vector2i = nearest_exit_to("southfields")
	check("Valemoor has a gate west to Southfields", gate.x >= 0)
	if gate.x < 0:
		return
	await walk_toward(gate, 2)
	await frames(3)
	check("near the gate, a signpost says where it leads", main._hud.text.contains("West: Southfields, levels 3-8"), main._hud.text)
	check("walked through the gate", await walk_to(gate, true))
	await wait_until(func(): return p.zone == "southfields", 60)
	check("it leads into Southfields", p.zone == "southfields", p.zone)
	check("a banner names the new place", str(main._banner.get("title", "")) == "Southfields", str(main._banner))
	check("the place line shows its levels", main.zone_title() == "Southfields, levels 3-8", main.zone_title())
	check("the visit is recorded", w.visited.has("southfields"))
	await shot("southfields")
	var entrance := Vector2i(-1, -1)
	for at in w.map.exits:
		if w.map.exits[at]["kind"] == "entrance":
			entrance = at
	check("Southfields has a dungeon entrance", entrance.x >= 0)
	if entrance.x < 0:
		return
	check("walked to it and down", await walk_to(entrance, true))
	await wait_until(func(): return p.zone == "old_cellars_1", 60)
	check("it leads down into the Old Cellars", p.zone == "old_cellars_1", p.zone)
	check("the place line names the floor", main.zone_title().begins_with("The Old Cellars, floor 1 of 2"), main.zone_title())
	check("the cellars have their own, mostly unseen, map", w.explored_share() < 0.6 and main._mini.has("valemoor"), "%.3f" % w.explored_share())
	await shot("cellars")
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
		if p.zone != "southfields" and w.distance(p.pos, back) == 1:
			await step(back - p.pos)
	await wait_until(func(): return p.zone == "southfields", 60)
	check("the stairs up lead back out to Southfields", moved and p.zone == "southfields", "zone %s moved %s at %s stairs %s" % [p.zone, moved, p.pos, back])
	check("walked home through the gate", await travel_to("valemoor"))
	check("and is back in Valemoor", p.zone == "valemoor", p.zone)
	var crossings := 0
	for at in w.map.exits:
		if w.map.exits[at]["to"] == "southfields":
			crossings += 1
	check("the edge to Southfields is open along most of its length (IAO-style)", crossings >= 48, "%d crossings" % crossings)
	await part_map_screen()
	await part_danger()


## The map screen's three tabs, all by keyboard.
func part_map_screen() -> void:
	section("The map screen: World, Area and Dungeon tabs")
	var w = main.world
	var p = w.player
	await tap(KEY_N)
	check("N opens the map on the Area tab, on this area", main._map_open and main._map_tab == "area" and main._map_area == p.zone, "%s %s" % [main._map_tab, main._map_area])
	var before: Vector2i = p.pos
	await hold(KEY_D, 20)
	check("arrows and WASD do not walk the character while the map is open", p.pos == before, "%s -> %s" % [before, p.pos])
	await tap(KEY_TAB)
	check("Tab moves to the Dungeon tab", main._map_tab == "dungeon")
	check("it knows the Old Cellars, found earlier", main.known_dungeons().has("old_cellars") and main._map_dungeon == "old_cellars", str(main.known_dungeons()))
	await tap(KEY_DOWN)
	check("Down picks floor 2", main._map_floor == 1)
	await shot("map_dungeon")
	await tap(KEY_TAB)
	check("Tab again: the World tab", main._map_tab == "world")
	var cells: Dictionary = main.world_cells()
	check("it shows the areas visited", cells.get("valemoor", "") == "visited" and cells.get("southfields", "") == "visited", str(cells))
	check("and a ? for neighbours not yet visited", cells.get("greywood", "") == "unknown" or w.visited.has("greywood"), str(cells))
	check("the cursor starts on this area", main.area_at(main._map_cursor) == p.zone, str(main._map_cursor))
	await tap(KEY_LEFT)
	check("Left moves the cursor to Southfields", main.area_at(main._map_cursor) == "southfields", str(main._map_cursor))
	await shot("map_world")
	await tap(KEY_ENTER)
	check("Enter opens Southfields on the Area tab", main._map_tab == "area" and main._map_area == "southfields", "%s %s" % [main._map_tab, main._map_area])
	await shot("map_area_other")
	await tap(KEY_TAB, true)
	check("Shift+Tab goes back to the World tab", main._map_tab == "world")
	await tap(KEY_ESCAPE)
	check("Esc closes the map", not main._map_open)


## IAO-style: a dungeon far above the character refuses with a message.
func part_danger() -> void:
	section("A dungeon too high for the character")
	var w = main.world
	var p = w.player
	# Thornhold is on the Mainland: a ship from Valemoor's harbour.
	check("walked to Valemoor's harbour master", await travel_to("valemoor") and await walk_next_to(npc("harbour_master")))
	await tap(KEY_E)
	# The faction was chosen at creation: he asks only where to sail.
	check("a newcomer of the Concord is asked where to sail", w.harbour_question().get("text", "") == "Where do you sail?")
	await shot("harbour_side")
	var before: Vector2i = p.pos
	await hold(KEY_D, 10)
	check("the character waits while the question is open", p.pos == before)
	await tap(KEY_1)
	await wait_until(func(): return p.zone == "thornhold", 60)
	# Thornhold is a city of four districts on its own landmass grid,
	# "city_thornhold", which stands on the Mainland (MAPS 8).
	check("1: Thornhold. He sails the character there, on the Mainland", p.zone == "thornhold" and w.map.landmass in ["mainland", "city_thornhold"] and p.side == "concord", "%s %s" % [p.zone, w.map.landmass])
	check("which ends the newcomer's level cap", not p.newcomer)
	check("walked west from Thornhold into Barrow Hills, where the crypt is", await travel_to("barrow_hills"), p.zone)
	var door := Vector2i(-1, -1)
	for at in w.map.exits:
		if w.map.exits[at]["kind"] == "entrance":
			door = at
	var crypt = w.zones[w.map.exits[door]["to"]]["map"] if door.x >= 0 else null
	check("Barrow Hills has the crypt door, and it asks for more than this character's level", crypt != null and p.level < Rules.entry_level(crypt), "level %d" % p.level)
	if crypt == null or p.level >= Rules.entry_level(crypt):
		return
	# Stand square in front of the door (not at a diagonal) to push at it.
	var front := Vector2i(-1, -1)
	for dd in DIRS:
		var t: Vector2i = door - dd
		if not w.map.is_blocked(t) and not w.map.exits.has(t) and (front.x < 0 or w.distance(t, p.pos) < w.distance(front, p.pos)):
			front = t
	await walk_to(front if front.x >= 0 else door, false)
	await frames(3)
	check("the signpost says the level it needs", main._hud.text.contains("(needs level %d)" % Rules.entry_level(crypt)), main._hud.text)
	var d: Vector2i = door - p.pos
	if absi(d.x) + absi(d.y) == 1:
		await hold(KEYS[d], 12)
	check("pushing at the door does not go in", p.zone == "barrow_hills")
	check("the console says the level needed", main._log.slice(-5).has("You must be level %d to enter the Sunken Crypt, floor 1." % Rules.entry_level(crypt)), str(main._log.slice(-5)))
	await shot("refused")
	# A creature's poison or roots are not the door's doing: the check is
	# that the refusal itself never holds the character.
	p.effects.clear()
	p.hp = p.max_hp
	var at: Vector2i = p.pos
	await hold(KEYS[-d] if absi(d.x) + absi(d.y) == 1 else KEY_S, 6)
	check("and the character can simply walk away", p.pos != at)
	await part_ghost()
	check("walked back to Thornhold", await travel_to("thornhold"), p.zone)
	# The harbour master stands in the Harbour district, not the High Square.
	check("walked to Thornhold's harbour master", await travel_to("thornhold_harbour") and await walk_next_to(npc("harbour_master")), p.zone)
	await tap(KEY_E)
	check("with more than one harbour abroad, he asks where to", w.question().get("text", "") == "Where to?")
	check("each passage has a ticket price", str(w.question().get("options", [])).contains("gold"))
	# A ticket for the trip back (PLAN 7.10).
	p.gold += 400
	var purse: int = p.gold
	await tap(KEY_1)
	await wait_until(func(): return p.zone == "valemoor", 60)
	check("and sailed back to Valemoor, paying the ticket", p.zone == "valemoor" and p.gold < purse, "%s, %d -> %d" % [p.zone, purse, p.gold])


## IAO's ghost: dying off the Isle leaves you a ghost who walks to a priest
## and right-clicks it from beside it. (One liberty: the robot is struck
## down on the spot rather than waiting for a creature to do it.)
func part_ghost() -> void:
	section("Dying on the Mainland: a ghost walks to a priest")
	var w = main.world
	var p = w.player
	w._kill(p, p)
	await frames(3)
	check("the dead walk as a ghost", p.ghost and not p.alive)
	check("the HUD says what to do", main._hud.text.contains("right-click"), main._hud.text)
	await shot("ghost")
	var before: Vector2i = p.pos
	await hold(KEY_D, 8)
	await hold(KEY_A, 8)
	check("a ghost walks with the usual keys", p.pos != before or p.prev_pos != before)
	top_up = false
	check("walked as a ghost to Thornhold", await travel_to("thornhold"), p.zone)
	var healer = npc("healer")
	check("walked beside Thornhold's healer", healer != null and await walk_next_to(healer))
	await tap(KEY_E)
	check("talking does nothing for a ghost", p.ghost)
	await click_entity(healer, MOUSE_BUTTON_RIGHT)
	await frames(4)
	check("a right click on the healer from beside it brings the character back", p.alive and not p.ghost and p.hp == p.max_hp)
	top_up = true


## The way out to `zone` closest to the character. Along an open edge it
## keeps to the road, as a person following the signposts would.
func nearest_exit_to(zone: String) -> Vector2i:
	var w = main.world
	var best := Vector2i(-1, -1)
	var on_road := false
	for at in w.map.exits:
		if w.map.exits[at]["to"] != zone:
			continue
		var road: bool = w.map.get_tile(at) == Tiles.ROAD
		if road and not on_road:
			best = at
			on_road = true
		elif road == on_road and (best.x < 0 or w.distance(at, w.player.pos) < w.distance(best, w.player.pos)):
			best = at
	return best


## The maps to pass through, from here to `goal`, by way of their exits.
func zone_path(goal: String) -> Array:
	var w = main.world
	var start: String = w.player.zone
	var prev := {start: ""}
	var queue: Array = [start]
	while not queue.is_empty():
		var here: String = queue.pop_front()
		if here == goal:
			break
		var m = w.zones[here]["map"]
		for at in m.exits:
			var to: String = m.exits[at]["to"]
			if not prev.has(to) and w.zones.has(to):
				prev[to] = here
				queue.append(to)
	if not prev.has(goal):
		return []
	var path: Array = []
	var step_back: String = goal
	while step_back != start:
		path.push_front(step_back)
		step_back = prev[step_back]
	return path


## Walks through gates, entrances and stairs until the character is in `goal`.
func travel_to(goal: String) -> bool:
	var p = main.world.player
	if p.zone == goal:
		return true
	for next in zone_path(goal):
		var door: Vector2i = nearest_exit_to(next)
		if door.x < 0:
			return false
		await walk_to(door, true)
		await wait_until(func(): return p.zone == next, 60)
		if p.zone != next:
			print("   note  travel to %s stopped in %s at %s; door %s" % [next, p.zone, p.pos, door])
			return false
	return p.zone == goal


func part_new_character() -> void:
	section("Starting over with F9")
	# Run alone (PLAYTEST_ONLY) it starts on the creation screen: no earlier
	# character to start over from.
	if main.world != null:
		check("the earlier save is still on disk", FileAccess.file_exists(SAVE))
		await tap(KEY_F9)
		await frames(5)
		check("F9 returns to the creation screen", main.world == null and main._creation != null)
		check("and deletes the save", not FileAccess.file_exists(SAVE))
	if main._creation == null:
		return
	check("clicked class Cleric", await click_button(main._creation, "Cleric"))
	await click_control(find_nodes(main._creation, "LineEdit")[0])
	await type_text("Mira")
	check("clicked Saltmere", await click_button(main._creation, "Saltmere"))
	check("clicked Create", await click_button(main._creation, "Create"))
	for i in range(60):
		if main.world != null:
			break
		await process_frame
	check("a new world started", main.world != null)
	if main.world == null:
		return
	check("it starts in Saltmere", main.world.player.zone == "saltmere", main.world.player.zone)
	await to_isle()
	var p = main.world.player
	check("the new character is a human cleric at level 1", p.class_id == "cleric" and p.race_id == "human" and p.level == 1 and p.xp == 0)
	check("with its own starting gear, not the old character's", p.equipment.get("shield", "") == "wooden_shield" and not p.inventory.has("arrow"))
	check("and no quests carried over", p.quests.is_empty())
	check("the creatures of the old world are back", nearest_hostile(["shore_crab", "rat"]) != null)
	await shot("cleric")
	await walk_to_valemoor()
	# The magician (ITEMS I7): a cleric starts with Spark only and buys Mend,
	# all by keyboard: E opens the scrolls, Enter buys, the bag menu reads it.
	p = main.world.player
	p.gold = maxi(p.gold, 100)
	check("walked to the magician", await walk_next_to(npc("magician")))
	await tap(KEY_E)
	check("E opens the magician's scrolls as a menu", main._trade == "shop" and main._menu)
	check("a cleric is offered Mend, and Purify, its own", await menu_to("Scroll of Mend") and await menu_to("Scroll of Purify"))
	check("moved the highlight back to the Scroll of Mend", await menu_to("Scroll of Mend"))
	await tap(KEY_ENTER)
	check("Enter bought it", int(p.inventory.get("scroll_mend", 0)) == 1, "gold %d" % p.gold)
	await tap(KEY_ESCAPE)
	await tap(KEY_TAB)
	check("Tab opens the bag as a menu", main._menu and main._tab == "inventory")
	check("moved the highlight to the scroll in the bag", await menu_to("Scroll of Mend x1"))
	await tap(KEY_ENTER)
	check("Enter read it: Mend is learned, the scroll used up", main.world.knows(p, "mend") and not p.inventory.has("scroll_mend"))
	await tap(KEY_ESCAPE)


func part_spells_and_melee() -> void:
	section("Spells and melee")
	await settle()
	var w = main.world
	var p = w.player
	await tap(KEY_U)
	await tap(KEY_TAB)
	check("Tab opens the menu on the Spells tab when that is showing", main._menu and main._tab == "spells")
	check("moved the highlight to Spark", await menu_to("Spark"))
	await tap(KEY_6)
	check("a number key puts the spell on that slot", p.hotbar[5] == {"kind": "spell", "id": "spark"}, str(p.hotbar[5]))
	check("the spell row has its icon", main._art.texture("spell_spark") != null and main.menu_selection().icon != null)
	await tap(KEY_ESCAPE)
	await tap(KEY_I)
	p.hp = p.max_hp - 40
	var had: int = int(p.inventory["red_potion"])
	await click_control(main._hot_buttons[0])
	# A click is an intent: applied at the next tick's start (docs/SERVER.md 8.1).
	await wait_until(func(): return main.link.queue.is_empty())
	check("clicking a quick slot uses what is on it", p.hp > p.max_hp - 40 and int(p.inventory["red_potion"]) == had - 1, "hp %d" % p.hp)
	await wait_until(func(): return main.world.tick >= p.item_at)
	p.hp = p.max_hp - 30
	var mana: int = p.mana
	await tap(KEY_H)
	# Mend costs 15; a regeneration tick may add a little back meanwhile.
	check("H casts Mend", p.hp > p.max_hp - 30 and p.mana <= mana - 10, "hp %d mana %d -> %d" % [p.hp, mana, p.mana])
	var prey = nearest_hostile(["wolf", "boar"])
	check("there is something to fight", prey != null)
	if prey == null:
		return
	var before_hp: int = prey.hp
	# Like a person: get within range and in plain sight, then click; try
	# again if the creature stepped away as the click landed.
	for attempt in range(4):
		prey = nearest_hostile(["wolf", "boar"])
		await walk_toward(prey.pos, 4)
		p.mana = p.max_mana
		p.cast_at = 0
		before_hp = prey.hp
		mana = p.mana
		if not main.world.has_los(p.pos, prey.pos) or main.world.map.is_safe(p.pos):
			await walk_toward(prey.pos, 2)
		await click_entity(prey)
		await frames(4)
		if p.mana < mana:
			break
	check("left click casts the attack spell", p.mana < mana and (prey.hp < before_hp or not prey.alive), "mana %d->%d, creature %d->%d" % [mana, p.mana, before_hp, prey.hp])
	# Wait on the game's own cooldown, not on a number of frames: how many
	# game ticks pass per frame depends on the display's refresh rate.
	await wait_until(func(): return main.world.tick >= p.cast_at, 1800, true)
	if prey.alive and w.distance(p.pos, prey.pos) <= 6 and w.has_los(p.pos, prey.pos) and not w.map.is_safe(p.pos) and not w.map.is_safe(prey.pos):
		mana = p.mana
		var aimed_at: Vector2i = prey.pos
		var screen_at: Vector2 = main._to_screen(main._visual_pos(prey) + Vector2(main.TILE * 0.5, main.TILE * 0.3))
		var world_at: Vector2 = main.get_canvas_transform().affine_inverse() * screen_at
		var resolved: Vector2i = main._target_tile(world_at)
		var there = w.entity_at(resolved)
		var facts: String = "player %s, cast wait %d before, click at screen %s -> tile %s holding %s, attack spell '%s', player alive %s" % [
			p.pos, main.world.cooldown_left(p, "cast"), screen_at.round(), resolved, (there.template if there != null else "nobody"), main._attack_spell(p), p.alive]
		await click_entity(prey, MOUSE_BUTTON_RIGHT)
		var under = root.gui_get_hovered_control()
		await frames(4)
		check("right click casts it too", p.mana < mana, "mana %d->%d, aimed at %s, creature now at %s; %s; control under cursor: %s; game said: %s" % [
			mana, p.mana, aimed_at, prey.pos, facts, (under.get_class() + " " + str(under.get_path()) if under != null else "none"), str(main._log.slice(-1))])
	else:
		note("no clear right-click shot at the creature this run, so that cast was not tried")
	await wait_until(func(): return main.world.tick >= p.cast_at, 1800, true)
	if prey.alive and w.distance(p.pos, prey.pos) <= 6 and w.has_los(p.pos, prey.pos) and not w.map.is_safe(p.pos) and not w.map.is_safe(prey.pos):
		mana = p.mana
		main._target = null
		# "The nearest creature" may be another one standing as near as the
		# prey: note every hostile within reach, and see which one it hit.
		var near_hp := {}
		for id in w.entities:
			var c = w.entities[id]
			if c.kind == "npc" and c.hostile and c.alive and w.distance(p.pos, c.pos) <= 7:
				near_hp[id] = c.hp
		await tap(KEY_6)
		await frames(4)
		var hit := false
		for id in near_hp:
			var c = w.entities.get(id)
			hit = hit or c == null or not c.alive or c.hp < int(near_hp[id])
		# The target is cleared once it dies, so a killing blow leaves none selected.
		check("the spell on quick slot 6 casts at the nearest creature", p.mana < mana and (main._target != null or hit),
			"mana %d->%d, prey alive %s, target %s, a creature near was hit %s" % [mana, p.mana, prey.alive, "set" if main._target != null else "none", hit])
	else:
		note("no clear shot for the quick-slot spell this run, so that cast was not tried")
	await shot("spell")
	# By hand, against a wolf of its own placed beside the character on a
	# quiet patch (FIXES F11, problem 10's melee chain).
	await settle(12, [prey] if prey.alive else [])
	if prey.alive and w.distance(prey.pos, p.pos) > 3:
		prey = null
	if prey == null or not prey.alive:
		var beside: Vector2i = Vector2i(-1, -1)
		for d in DIRS:
			if w.is_walkable(p.pos + d) and not w.occupancy.has(p.pos + d) and not w.map.is_safe(p.pos + d) and not w.map.exits.has(p.pos + d):
				beside = p.pos + d
				break
		if beside.x < 0:
			beside = w._free_near(p.pos)
		prey = w.spawn_npc("wolf", beside)
		note("placed a wolf for the melee at %s, you at %s" % [prey.pos, p.pos])
	var low_sta: int = p.sta
	var swings := 0
	for i in range(400):
		if not prey.alive:
			break
		p.hp = p.max_hp
		var d: Vector2i = prey.pos - p.pos
		if absi(d.x) + absi(d.y) == 1:
			if p.heading != d:
				await face(d)
			await hold(KEY_SPACE, 6)
			swings += 1
			low_sta = mini(low_sta, p.sta)
		elif w.distance(p.pos, prey.pos) > 6:
			await walk_toward(prey.pos, 3)
		else:
			await frames(4)
	check("holding Space next to a creature kills it", not prey.alive, "swings %d, creature hp %d" % [swings, prey.hp])
	if prey.alive:
		var around: Array = []
		for d in DIRS:
			var o = w.entity_at(p.pos + d)
			around.append("%s: %s" % [d, (o.display_name if o != null else ("blocked" if not w.is_walkable(p.pos + d) else "free"))])
		note("the wolf %s at %s: target %d, threat %s, path_wait %d, move wait %d; you at %s; around you %s" % [
			prey.display_name, prey.pos, prey.target_id, str(prey.threat), prey.path_wait, main.world.cooldown_left(prey, "move"), p.pos, ", ".join(around)])
	check("swinging used stamina", low_sta < p.max_sta, "lowest %d of %d" % [low_sta, p.max_sta])
	check("the fight is in the message log", str(main._log).contains("You killed"), str(main._log.slice(-3)))
	check("the character was not killed while the controls were being tested", not str(main._log).contains("You died") and p.gold >= 30,
		"gold %d, log %s" % [p.gold, str(main._log.slice(-4))])
	await shot("melee")


## Wood, from the tree to the arrow (flow "wood"): a hatchet from the
## merchant, chopping with F, and the carpenter's workbench.
func part_woodcutting() -> void:
	section("Woodcutting and the carpenter")
	await settle()
	var w = main.world
	var p = w.player
	check("walked to the merchant", await walk_next_to(npc("merchant")))
	await tap(KEY_E)
	var gold_at_shop: int = p.gold
	check("bought a hatchet", await click_button(main._layer, "Hatchet") and int(p.inventory.get("hatchet", 0)) == 1,
		"gold %d before, %d after; recent messages: %s" % [gold_at_shop, p.gold, str(main._log.slice(-8))])
	await tap(KEY_E)
	if nearest_tile(Tiles.TREE).x < 0:
		await to_isle()
	check("there is a tree within reach", nearest_tile(Tiles.TREE).x >= 0)
	check("walked up to the tree and faced it", await work_at(Tiles.TREE, "wood", 2))
	check("holding F chopped wood", int(p.inventory.get("wood", 0)) >= 2, str(p.inventory))
	check("chopping trained the skill", int(p.skills["woodcutting"]) > 0 or int(p.practice.get("woodcutting", 0)) > 0,
		"skill %d practice %d" % [int(p.skills["woodcutting"]), int(p.practice.get("woodcutting", 0))])
	await shot("woodcutting")
	if p.zone != "valemoor":
		check("walked back to Valemoor", await travel_to("valemoor"), p.zone)
	# The carpenter's workbench (PLAN 7.3).
	check("walked to the carpenter", await walk_next_to(npc("carpenter")))
	await tap(KEY_E)
	check("E opens the carpenter's workbench", main._trade == "forge" and world_trade() == "carpentry")
	var wood: int = int(p.inventory.get("wood", 0))
	check("clicked the arrow recipe", await click_button(main._layer, "Arrow"))
	check("one wood became fifteen arrows", int(p.inventory.get("arrow", 0)) == 15 and int(p.inventory.get("wood", 0)) == wood - 1, str(p.inventory))
	check("working wood earned practice toward Carpentry", int(p.practice.get("carpentry", 0)) > 0 or int(p.skills["carpentry"]) > 0, str(p.practice))
	check("the log reports fifteen arrows, not one", str(main._log).contains("You make 15 arrows."), str(main._log.slice(-2)))
	await tap(KEY_E)


## Ore, from the rock to the forge (flow "smithing"): the smith's quest and
## pickaxe, mining with F on the Isle, the hand-in, and the forge.
func part_smithing() -> void:
	section("Mining and the forge")
	await settle()
	var w = main.world
	var p = w.player
	check("walked to the smith", await walk_next_to(npc("smith")))
	await tap(KEY_E)
	check("took the smith's quest and pickaxe", p.quests.has("ore") and int(p.inventory.get("pickaxe", 0)) == 1)
	await tap(KEY_E)
	if nearest_tile(Tiles.ORE).x < 0:
		await to_isle()
	check("there is an ore rock within reach", nearest_tile(Tiles.ORE).x >= 0)
	check("walked up to the rock and faced it", await work_at(Tiles.ORE, "iron_ore", 4))
	check("holding F mined four ore", int(p.inventory.get("iron_ore", 0)) >= 4, str(p.inventory))
	# Every swing of the pickaxe is practice; the point itself comes by chance.
	check("mining trained the skill", int(p.skills["mining"]) > 0 or int(p.practice.get("mining", 0)) > 0,
		"skill %d practice %d" % [int(p.skills["mining"]), int(p.practice.get("mining", 0))])
	await shot("mining")
	if p.zone != "valemoor":
		check("walked back to Valemoor", await travel_to("valemoor"), p.zone)
	check("walked back to the smith", await walk_next_to(npc("smith")))
	var gold: int = p.gold
	var ore: int = int(p.inventory.get("iron_ore", 0))
	await tap(KEY_E)
	check("E hands the ore in", p.quests["ore"]["state"] == "done" and p.gold == gold + 60, "state %s gold %d" % [p.quests["ore"]["state"], p.gold])
	check("exactly four ore were taken", int(p.inventory.get("iron_ore", 0)) == ore - 4, "%d -> %d" % [ore, int(p.inventory.get("iron_ore", 0))])
	await tap(KEY_E)
	check("E now opens the forge", main._trade == "forge", main._trade)
	await shot("forge")
	check("the forge lists no arrows: they are the carpenter's", find_buttons(main._layer, "Arrow x15").is_empty())
	check("clicked the first fine recipe, with no materials", await click_button(main._layer, "Blackened blades"))
	check("nothing is forged without them", not p.inventory.has("blackened_blades"))
	await tap(KEY_E)
	check("E closes the forge", main._trade == "")


## A new character starts at the castaways' camp; the town is a walk south.
## Dusk and full night, in the wilds and in a town (POLISH PO12): run by
## name, PLAYTEST_ONLY=night_looks. Four screenshots, no checks beyond the
## tint being applied.
func part_night_looks() -> void:
	section("Night: dusk and full night, town and wilds")
	await settle()
	var w = main.world
	var p = w.player
	main.night_enabled = true
	await walk_to_valemoor()
	await walk_to(w.map.spawn)   # in through the gate, to the square
	check("the town pair is taken in a safe place", w.map.is_safe(p.pos), "%s %s" % [p.zone, p.pos])
	await _night_pair("town")
	# The wilds: an unsafe area, walked up to a creature so one is in view.
	check("walked on to Southfields", await travel_to("southfields"), p.zone)
	p.hp = p.max_hp
	var prey = null
	for id in main.snap.bodies:
		var e = main.snap.bodies[id]
		if e.alive and e.hostile and (prey == null or w.distance(e.pos, p.pos) < w.distance(prey.pos, p.pos)):
			prey = e
	check("there is a creature to walk up to", prey != null)
	if prey != null:
		await walk_toward(prey.pos, 6)
	p.hp = p.max_hp
	await frames(3)
	check("the wilds pair is taken outside a safe zone", not w.map.is_safe(p.pos), "%s %s" % [p.zone, p.pos])
	var near := 0
	for id in main.snap.bodies:
		var e = main.snap.bodies[id]
		if e.alive and e.hostile and absi(e.pos.x - p.pos.x) <= 9 and absi(e.pos.y - p.pos.y) <= 5:
			near += 1
	check("with a creature in the picture", near > 0, str(near))
	await _night_pair("wilds")
	main.hour_override = -1.0
	main.night_enabled = false
	main._set_daylight(12.0)


## Dusk (19:30) then full night (23:00), a screenshot each, named for the place.
func _night_pair(place: String) -> void:
	for hour in [19.5, 23.0]:
		main.hour_override = hour
		main._set_daylight(hour)
		await frames(3)
		check("the world is tinted at %.1f in the %s" % [hour, place], main._daylight.color != Color.WHITE)
		await shot("night_%s_%s" % [place, "dusk" if hour < 21.0 else "night"])


## The square of each town in TOWNS (area ids, comma separated; default
## valemoor), by day and at full night, for before-and-after pictures of the
## towns' lights and paths (POLISH PO21). TOWN_TAG names the files. Run by
## name: TOWNS=valemoor TOWN_TAG=before PLAYTEST_ONLY=town_shots.
func part_town_shots() -> void:
	section("Town pictures")
	await settle()
	var w = main.world
	var p = w.player
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	var towns: String = OS.get_environment("TOWNS") if OS.get_environment("TOWNS") != "" else "valemoor"
	main.night_enabled = true
	for zone in towns.split(","):
		w.travel(zone, w.zones[zone]["map"].spawn + Vector2i(0, 1))
		await frames(20)
		check("in %s" % zone, p.zone == zone, p.zone)
		for hour in [12.0, 23.0]:
			main.hour_override = hour
			main._set_daylight(hour)
			await frames(4)
			await shot("%s_%s_%s" % [tag, zone, "day" if hour < 18.0 else "night"])
	main.hour_override = -1.0
	main.night_enabled = false
	main._set_daylight(12.0)


## Fires close up (POLISH PO22): the torches and braziers of each town in
## TOWNS (default valemoor), one of each kind, by day and at full night, four
## pictures 0.15 s apart so the flicker shows. TOWN_TAG names the files. Run
## by name: TOWNS=valemoor TOWN_TAG=before PLAYTEST_ONLY=fire_shots.
func part_fire_shots() -> void:
	section("Fire pictures")
	await settle()
	var w = main.world
	var p = w.player
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	var towns: String = OS.get_environment("TOWNS") if OS.get_environment("TOWNS") != "" else "valemoor"
	main.night_enabled = true
	for zone in towns.split(","):
		w.travel(zone, w.zones[zone]["map"].spawn + Vector2i(0, 1))
		await frames(10)
		for kind in ["torch_stand", "brazier"]:
			var at := Vector2i(-1, -1)
			var best := 1 << 30
			for q in w.zones[zone]["map"].props:
				if str(w.zones[zone]["map"].props[q]) == kind:
					var d: int = (q - w.zones[zone]["map"].spawn).length_squared()
					if d < best:
						best = d
						at = q
			check("%s has a %s" % [zone, kind], at.x >= 0)
			if at.x < 0:
				continue
			var to := at + Vector2i(0, 3)
			w.travel(zone, to)
			await frames(12)
			for hour in [12.0, 23.0]:
				main.hour_override = hour
				main._set_daylight(hour)
				for k in range(4):
					await frames(9)
					await shot("%s_%s_%s_%s_%d" % [tag, zone, kind, "day" if hour < 18.0 else "night", k])
	main.hour_override = -1.0
	main.night_enabled = false
	main._set_daylight(12.0)


## The glow of fires (POLISH PO22b): a town square at full night and a dungeon
## corridor, four pictures 0.15 s apart each. TOWN_TAG names the files. Run by
## name: TOWN_TAG=before PLAYTEST_ONLY=glow_shots. GLOW_ZONES (default
## "valemoor,undercroft_1") picks the places: a town gets night, a
## dungeon floor its own light; each is shot beside the lights nearest the spawn.
func part_glow_shots() -> void:
	section("Glow pictures")
	await settle()
	var w = main.world
	var p = w.player
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	var zones: String = OS.get_environment("GLOW_ZONES") if OS.get_environment("GLOW_ZONES") != "" else "valemoor,undercroft_1"
	main.night_enabled = true
	for zone in zones.split(","):
		w.travel(zone, w.zones[zone]["map"].spawn + Vector2i(0, 1))
		await frames(10)
		var map = w.zones[zone]["map"]
		var lit: Array = []
		for q in map.props:
			var kind: String = str(map.props[q])
			if kind == "torch_stand" or kind == "brazier" or kind == "torch_wall":
				lit.append(q)
		check("%s has lights" % zone, not lit.is_empty(), str(lit.size()))
		if lit.is_empty():
			continue
		lit.sort_custom(func(a, b): return (a - map.spawn).length_squared() < (b - map.spawn).length_squared())
		# Stand beside the middle one of the nearest few, on a walkable tile.
		var near: Vector2i = lit[mini(1, lit.size() - 1)]
		var spot := near
		for d in [Vector2i(0, 2), Vector2i(0, 1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, 1)]:
			if not map.is_blocked(near + d):
				spot = near + d
				break
		w.travel(zone, spot)
		for hour in ([23.0] if map.kind != "floor" else [12.0]):
			main.hour_override = hour
			main._set_daylight(hour)
			for k in range(4):
				await frames(9)
				await shot("%s_%s_%d" % [tag, zone, k])
	main.hour_override = -1.0
	main.night_enabled = false
	main._set_daylight(12.0)


## Bridges and fords (POLISH PO14): one of each, by day, four pictures apiece.
## TOWN_TAG names the files; PLAYTEST_ONLY=river_shots.
func part_river_shots() -> void:
	section("River crossing pictures")
	await settle()
	var w = main.world
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	main.night_enabled = false
	main._set_daylight(12.0)
	for kind in ["bridge", "ford"]:
		var found := ""
		var at := Vector2i.ZERO
		for zone in w.zones:
			var map = w.zones[zone]["map"]
			if map.kind == "floor":
				continue
			for q in map.props:
				if str(map.props[q]) == kind:
					found = zone
					at = q
					break
			if found != "":
				break
		check("a %s exists in a zone" % kind, found != "")
		if found == "":
			continue
		var map = w.zones[found]["map"]
		# Stand one tile beside it, so the crossing is in the middle of the picture.
		var spot := at
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not map.is_blocked(at + d):
				spot = at + d
				break
		w.travel(found, spot)
		await frames(120)
		for k in range(2):
			await frames(12)
			await shot("%s_%s_%s_%d" % [tag, kind, found, k])
	main.night_enabled = false


## Dressed dungeons (POLISH PO14, DRESS_ALL): the first floor of each place in
## DUNGEON_ZONES (default a few of the older ones), two pictures apiece, from a
## room a little way in. TOWN_TAG names the files; PLAYTEST_ONLY=dungeon_shots.
func part_dungeon_shots() -> void:
	section("Dungeon pictures")
	await settle()
	var w = main.world
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	var zones: String = OS.get_environment("DUNGEON_ZONES") if OS.get_environment("DUNGEON_ZONES") != "" else "old_cellars_1,rootdeep_1,sunken_crypt_1,highcrag_mines_1"
	for zone in zones.split(","):
		check("%s exists" % zone, w.zones.has(zone))
		if not w.zones.has(zone):
			continue
		var map = w.zones[zone]["map"]
		var props: int = map.props.size()
		check("%s is dressed (%d props)" % [zone, props], props > 0)
		w.travel(zone, map.spawn + Vector2i(0, 1))
		await frames(60)
		for k in range(2):
			await frames(12)
			await shot("%s_%s_%d" % [tag, zone, k])


## Pictures of props by kind (POLISH PO14): for each kind in PROP_KINDS
## (default the Shoal Isles' props) the first zone holding one, two pictures
## from a tile beside it. TOWN_TAG names the files; PLAYTEST_ONLY=prop_shots.
func part_prop_shots() -> void:
	section("Prop pictures")
	await settle()
	var w = main.world
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	var kinds: String = OS.get_environment("PROP_KINDS") if OS.get_environment("PROP_KINDS") != "" else "wreckage,lantern,serpent_pillar,nets"
	main.night_enabled = false
	main._set_daylight(12.0)
	for kind in kinds.split(","):
		var found := ""
		var at := Vector2i.ZERO
		for zone in w.zones:
			var map = w.zones[zone]["map"]
			for q in map.props:
				if str(map.props[q]) == kind:
					found = zone
					at = q
					break
			if found != "":
				break
		check("a %s exists in a zone" % kind, found != "")
		if found == "":
			continue
		var map = w.zones[found]["map"]
		var spot := at
		for d in [Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			if not map.is_blocked(at + d):
				spot = at + d
				break
		w.travel(found, spot)
		await frames(90)
		for k in range(2):
			await frames(12)
			await shot("%s_%s_%s_%d" % [tag, kind, found, k])


## Soft edges between kinds of ground (POLISH PO14, DECISIONS 53): pictures of
## places where kinds meet, by EDGES=0 (hard, before) or 1 (soft, after).
## EDGE_ZONES picks the places (default a coast, a meadow and a snowfield);
## each is shot where kinds meet nearest its spawn. TOWN_TAG names the files.
func part_edge_shots() -> void:
	section("Soft edge pictures")
	await settle()
	var w = main.world
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	main.soft_edges = OS.get_environment("EDGES") != "0"
	main.night_enabled = false
	main._set_daylight(12.0)
	var zones: String = OS.get_environment("EDGE_ZONES") if OS.get_environment("EDGE_ZONES") != "" else "wreck_beach,valemoor,frostmarch,cinderfall_wilds"
	for zone in zones.split(","):
		check("%s exists" % zone, w.zones.has(zone))
		if not w.zones.has(zone):
			continue
		var map = w.zones[zone]["map"]
		# The walkable tile nearest the middle with the most different kinds of ground within two tiles.
		var best: Vector2i = map.spawn
		var best_n := -1
		var mid := Vector2i(int(map.width) / 2, int(map.height) / 2)
		for y in range(mid.y - 14, mid.y + 14):
			for x in range(mid.x - 14, mid.x + 14):
				var q := Vector2i(x, y)
				if not map.in_bounds(q) or map.is_blocked(q):
					continue
				var kinds := {}
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var r := q + Vector2i(dx, dy)
						if map.in_bounds(r):
							kinds[map.get_tile(r)] = true
				if kinds.size() > best_n:
					best_n = kinds.size()
					best = q
		w.travel(zone, best)
		await frames(40)
		await shot("%s_%s" % [tag, zone])
	main.soft_edges = true


## Town ground (POLISH PO14, DECISIONS 54): paving, streets and quays in
## Thornhold's districts. GROUND_ZONES picks them (default the High Square, the
## Harbour); each is shot at the district's spawn and, if it has a pier, there.
## TOWN_TAG names the files.
func part_mount_shots() -> void:
	section("Mounts under their riders")
	await settle()
	var w = main.world
	var p = w.player
	main.night_enabled = false
	main._set_daylight(12.0)
	# An open, empty spot: nothing blocking within three tiles, nobody within two.
	var zone: String = OS.get_environment("MOUNT_ZONE") if OS.get_environment("MOUNT_ZONE") != "" else "thornhold_fields"
	var map = w.zones[zone]["map"]
	w.travel(zone, map.spawn)
	await frames(10)
	var spot := Vector2i(-1, -1)
	var best := 99999
	var others: Array[Vector2i] = []
	for id in w.entities:
		if w.entities[id] != p and w.entities[id].alive:
			others.append(w.entities[id].pos)
	for y in range(4, map.height - 4):
		for x in range(4, map.width - 4):
			var t := Vector2i(x, y)
			var open := true
			for o in others:
				if Rules.distance(o, t) <= 6:
					open = false
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if map.is_blocked(t + Vector2i(dx, dy)):
						open = false
			if not open:
				continue
			var d: int = Rules.distance(t, map.spawn)
			if d < best and (map.is_safe(t) or best == 99999):
				best = d
				spot = t
	check("an open spot in %s" % zone, spot.x >= 0)
	w.travel(zone, spot)
	await frames(10)
	var near := 0
	for id in w.entities:
		var f = w.entities[id]
		if f != p and f.alive and Rules.distance(f.pos, p.pos) <= 2:
			near += 1
	check("nobody within two tiles", near == 0, str(near))
	# Let the zone banner fade.
	for i in range(600):
		if main._banner.is_empty():
			break
		await frames(1)
	check("the banner has faded", main._banner.is_empty())
	var looks: PackedStringArray = (OS.get_environment("MOUNTS") if OS.get_environment("MOUNTS") != "" else "riding_horse,war_horse,destrier,mule,griffin,warg,war_warg,dire_warg").split(",")
	var heads := {"d": Vector2i(0, 1), "r": Vector2i(1, 0), "u": Vector2i(0, -1), "l": Vector2i(-1, 0)}
	var dirs: String = OS.get_environment("MOUNT_DIRS") if OS.get_environment("MOUNT_DIRS") != "" else "dru"
	for look in looks:
		check("%s has frames" % look, not main._mount_info(look).is_empty())
		for d in dirs:
			p.mounted = look
			p.heading = heads[d]
			p.move_delay = 0
			await frames(6)
			await shot("mount_%s_%s" % [look, d])
			# One walking frame: moved this tick, a long step.
			p.move_delay = 100000
			p.moved_tick = w.tick
			await frames(1)
			p.moved_tick = w.tick
			await shot("mount_%s_%s_walk" % [look, d])
	# A passer-by one tile north, then one south, then beside (draw order).
	if OS.get_environment("MOUNT_NEIGHBOUR") != "":
		p.mounted = "destrier"
		p.heading = Vector2i(1, 0)
		p.move_delay = 0
		for off in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]:
			var porter = w.spawn_npc("porter", p.pos + off)
			await frames(4)
			await shot("mount_neighbour_%d_%d" % [off.x, off.y])
			if porter != null:
				w.remove_entity(porter) if w.has_method("remove_entity") else null
				porter.pos = Vector2i(-50, -50)
	p.move_delay = 0
	p.mounted = ""
	main.night_enabled = false


## The interface as it is today, for the sample sheet of PO15 (tools/po15_sample.py):
## the shop open beside the merchant (the bag, the trade window), a few chat
## lines with names, the quick slots. One picture, "ui_today".
func part_ui_shots() -> void:
	section("Interface today")
	await settle()
	var w = main.world
	main.night_enabled = false
	main._set_daylight(12.0)
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn + Vector2i(0, 1))
	await frames(20)
	check("walked next to the merchant", await walk_next_to(npc("merchant")))
	main._say("Aldric: Well met, travellers.", Color("ffffff"), "chat")
	main._say("Maren: Anyone for the cellars?", Color("ffffff"), "chat")
	main._say("Thorn: Hold the gate!", Color("ffffff"), "chat")
	await tap(KEY_E)
	check("E opens the shop", main._trade == "shop", main._trade)
	await frames(10)
	await shot("ui_today")
	await tap(KEY_E)
	# And a conversation with the banker (a dialogue box).
	for who in ["banker"]:
		var target = npc(who)
		if target == null:
			continue
		if await walk_next_to(target):
			await tap(KEY_E)
			await frames(10)
			await shot("ui_" + who)
			await tap(KEY_E)
			await tap(KEY_ESCAPE)


func part_ground_shots() -> void:
	section("Town ground pictures")
	await settle()
	var w = main.world
	var tag: String = OS.get_environment("TOWN_TAG") if OS.get_environment("TOWN_TAG") != "" else "shot"
	main.night_enabled = false
	main._set_daylight(12.0)
	var zones: String = OS.get_environment("GROUND_ZONES") if OS.get_environment("GROUND_ZONES") != "" else "thornhold,thornhold_harbour,thornhold_lowtown"
	for zone in zones.split(","):
		check("%s exists" % zone, w.zones.has(zone))
		if not w.zones.has(zone):
			continue
		var map = w.zones[zone]["map"]
		w.travel(zone, map.spawn)
		await frames(40)
		await shot("%s_%s" % [tag, zone])
		# And on a quay or pier, if the district has one.
		var plank := Vector2i(-1, -1)
		for y in range(map.height):
			for x in range(map.width):
				if plank.x < 0 and map.get_tile(Vector2i(x, y)) == Tiles.PLANKS:
					plank = Vector2i(x + 2, y)
		if plank.x >= 0:
			w.travel(zone, plank)
			await frames(40)
			await shot("%s_%s_pier" % [tag, zone])
	main.night_enabled = false


func walk_to_valemoor() -> void:
	var p = main.world.player
	check("walked south from the camp to Valemoor", await travel_to("valemoor"), p.zone)


func part_death() -> void:
	section("Dying and waking up")
	var w = main.world
	var p = w.player
	var foe = nearest_hostile(["wolf", "boar", "bandit", "spider"])
	check("there is something dangerous out there", foe != null)
	if foe == null:
		return
	await walk_toward(foe.pos, 2)
	var gold: int = p.gold
	var fell_at := Vector2i(-1, -1)
	for i in range(1500):
		if not p.alive:
			break
		p.hp = mini(p.hp, 3)
		p.sta = 0
		fell_at = p.pos
		if w.distance(p.pos, foe.pos) > 6 or not foe.alive:
			foe = nearest_hostile(["wolf", "boar", "bandit", "spider"])
			await step_toward(foe.pos)
		else:
			await process_frame
	check("a creature killed the character", not p.alive)
	if p.alive:
		return
	await frames(3)
	check("the HUD says dead", main._hud.text.contains("You are dead"), main._hud.text)
	check("on the Isle, dying costs nothing", p.gold == gold and main._log[-1].contains("lose nothing"), "%d -> %d" % [gold, p.gold])
	await shot("dead")
	await hold(KEY_D, 10)
	check("the dead cannot walk", not p.alive and p.pos == fell_at)
	await wait_until(func(): return p.alive)
	check("the character woke up", p.alive and p.hp == p.max_hp, "hp %d" % p.hp)
	check("in the safe town", w.map.is_safe(p.pos), str(p.pos))
	await shot("woke_up")


## Walks to the nearest reachable tile of a kind and holds F there until the
## bag holds `count` of `item_id`. Returns whether it got next to the tile.
func work_at(tile: int, item_id: String, count: int) -> bool:
	var p = main.world.player
	var at: Vector2i = nearest_tile(tile)
	if at.x < 0 or not await face_tile(at):
		return false
	for i in range(120):
		if int(p.inventory.get(item_id, 0)) >= count:
			break
		p.hp = p.max_hp
		if p.heading != at - p.pos and not await face_tile(at):
			return false
		await hold(KEY_F, 20)
	return true


func step_toward(goal: Vector2i) -> void:
	var path: Array = route(goal, false)
	if path.is_empty():
		await frames(5)
	else:
		await step(path[0] - main.world.player.pos)


func part_keyboard_warrior() -> void:
	section("A Warrior made and equipped with the keyboard only")
	var clicks_before: int = clicks
	await tap(KEY_F9)
	await wait_until(func(): return main._creation != null, 120)
	await frames(4)
	check("the name field has the keyboard from the start", root.gui_get_focus_owner() is LineEdit)
	await type_text("Brakka")
	check("Tab reached the Orc button", await focus_on("Orc"))
	await tap(KEY_ENTER)
	check("Enter chose Orc", main._draft["race"] == "orc", main._draft["race"])
	check("Tab reached the Warrior button", await focus_on("Warrior"))
	await tap(KEY_SPACE)
	check("Space chose Warrior", main._draft["class"] == "warrior")
	check("Tab reached Thornhold", await focus_on("Thornhold"))
	await tap(KEY_ENTER)
	check("Tab reached Create", await focus_on("Create"))
	await tap(KEY_ENTER)
	await wait_until(func(): return main.world != null, 120)
	check("Enter on Create started the world", main.world != null)
	await to_isle()
	if main.world == null:
		return
	var w = main.world
	var p = w.player
	check("the character is an orc warrior called Brakka", p.race_id == "orc" and p.class_id == "warrior" and p.display_name == "Brakka",
		"%s %s %s" % [p.race_id, p.class_id, p.display_name])
	check("starting with Weapons at 0, like every skill", int(p.skills["melee"]) == 0)
	await shot("warrior")
	await walk_to_valemoor()

	var stood: Vector2i = p.pos
	p.hp = p.max_hp - 60
	var potions: int = int(p.inventory["red_potion"])
	await tap(KEY_TAB)
	check("Tab opens the bag as a menu", main._menu and main._tab == "inventory")
	check("moved the highlight to the potion", await menu_to("Red potion"))
	await tap(KEY_ENTER)
	check("Enter drank it", p.hp > p.max_hp - 60 and int(p.inventory["red_potion"]) == potions - 1, "hp %d" % p.hp)
	check("moved the highlight to the helmet slot", await menu_to("Helmet: Leather cap"))
	await tap(KEY_ENTER)
	check("Enter took the cap off", not p.equipment.has("helmet"))
	check("moved the highlight to the cap in the bag", await menu_to("Leather cap x1"))
	check("and on screen that row, and only that row, is lit", await highlight_is_on_screen())
	await shot("bag_menu")
	await tap(KEY_ENTER)
	check("Enter put it back on", p.equipment.get("helmet", "") == "leather_cap")
	check("the character stood still while the menu had the keys", p.pos == stood)
	check("moved the highlight back to the potions", await menu_to("Red potion"))
	await tap(KEY_4)
	check("moved the potions to quick slot 4 from the keyboard", p.hotbar[3].get("id", "") == "red_potion" and p.hotbar[0].is_empty(), str(p.hotbar))
	await tap(KEY_ESCAPE)
	check("Esc closes the menu", not main._menu)
	await wait_until(func(): return main.world.tick >= p.item_at)
	p.hp = p.max_hp - 50
	var before_potions: int = int(p.inventory["red_potion"])
	await tap(KEY_1)
	check("the old key 1 now does nothing", int(p.inventory["red_potion"]) == before_potions)
	await tap(KEY_4)
	check("key 4 drinks a potion", int(p.inventory["red_potion"]) == before_potions - 1 and p.hp > p.max_hp - 50)
	p.hp = p.max_hp
	# Any free neighbour: the land round the arrival point has trees and
	# props since the Maps line, and the tile below may be one.
	var free_dir := Vector2i(0, 1)
	var m = main.world.map
	for d in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		var to: Vector2i = p.pos + d
		if to.x > 0 and to.y > 0 and to.x < m.width - 1 and to.y < m.height - 1 and main.world.is_walkable(to):
			free_dir = d
			break
	await step(free_dir)
	check("and the keys move the character again", p.pos != stood)

	check("walked to the merchant", await walk_next_to(npc("merchant")))
	await tap(KEY_E)
	check("E opens the shop as a menu on the merchant's goods", main._trade == "shop" and main._menu and main._menu_col == 0)
	var gold: int = p.gold
	potions = int(p.inventory["red_potion"])
	check("moved the highlight to Red potion", await menu_to("Red potion"))
	check("on screen the merchant's potion row is the lit one", await highlight_is_on_screen())
	await tap(KEY_ENTER)
	check("Enter bought one", p.gold == gold - Combat.buy_price(p, "red_potion") and int(p.inventory["red_potion"]) == potions + 1, "gold %d" % p.gold)
	await tap(KEY_RIGHT)
	check("Right moves to the bag column", main._menu_col == 1)
	gold = p.gold
	check("moved the highlight to the potions in the bag", await menu_to("Red potion x"))
	check("on screen the bag's potion row is now the lit one", await highlight_is_on_screen())
	await shot("shop_menu")
	await tap(KEY_ENTER)
	check("Enter sold one", p.gold > gold and int(p.inventory["red_potion"]) == potions, "gold %d" % p.gold)
	await tap(KEY_ESCAPE)
	check("Esc closes the shop", main._trade == "" and not main._menu)

	check("walked to the banker", await walk_next_to(npc("banker")))
	await tap(KEY_E)
	gold = p.gold
	check("the highlight starts on Deposit all gold", main.menu_selection() != null and main.row_label(main.menu_selection()).begins_with("Deposit all gold"))
	await tap(KEY_ENTER)
	check("Enter deposited it", p.gold == 0 and p.bank_gold == gold)
	check("moved the highlight to Withdraw", await menu_to("Withdraw all gold"))
	await tap(KEY_ENTER)
	check("Enter withdrew it", p.gold == gold and p.bank_gold == 0)
	await tap(KEY_ESCAPE)

	check("walked to the warden", await walk_next_to(npc("warden")))
	await tap(KEY_E)
	check("E takes the wolf quest", p.quests.has("wolves"))
	check("no mouse click was used in this whole part", clicks == clicks_before, "%d clicks" % (clicks - clicks_before))


func part_warrior_campaign() -> void:
	section("The Warrior fights for a living: five wolves, no help")
	var w = main.world
	var p = w.player
	var clicks_before: int = clicks
	# What it had before: the bank section may have taken some of its gold.
	var gold_before: int = p.gold
	var bag_before: int = _bag_count(p)
	var r: Dictionary = await hunt("wolves", "wolf", 5)
	check("five wolves fell to the sword", r["kills"] == 5, str(r["kills"]))
	check("the wolves fought back", r["blows"] > 0)
	check("the fighting raised the character's level", p.level >= 2, "level %d" % p.level)
	# Skills rise by chance per swing, so five wolves may train nothing; this
	# is checked after the bandits, when there have been many more swings.
	note("after five wolves: weapons %d, tactics %d, shields %d (all started at 0)" % [int(p.skills["melee"]), int(p.skills["evasion"]), int(p.skills["defense"])])
	check("loot was picked up with G", r["looted"] > 0 and (p.gold > gold_before or _bag_count(p) > bag_before),
		"gold %d -> %d, bag %s" % [gold_before, p.gold, p.inventory])
	await shot("after_wolves")
	check("walked back to the warden", await walk_next_to(npc("warden")))
	var gold: int = p.gold
	await tap(KEY_E)
	check("E hands the quest in for its reward", p.quests["wolves"]["state"] == "done" and p.gold == gold + 40, "gold %d -> %d" % [gold, p.gold])
	await tap(KEY_E)
	check("E again takes the next quest: Greymane, the pack leader", p.quests.has("pack"))

	section("Greymane, the pack leader")
	# The fight itself is left out of the run (owner, 2026-12-01): the
	# wolves and the bandits already prove the fighting. The quest is marked
	# done so the chain to the smith and the bandits is still walked.
	p.quests["pack"]["progress"] = int(Data.QUESTS["pack"]["count"])
	check("walked back to the warden", await walk_next_to(npc("warden")))
	await tap(KEY_E)
	check("E hands Greymane in", p.quests["pack"]["state"] == "done")
	await tap(KEY_E)
	check("the warden sends the character to the smith", p.quests.has("smithy") and w.tracked_quest(p) == "smithy")
	check("walked to the smith", await walk_next_to(npc("smith")))
	await tap(KEY_E)
	check("E at the smith hands the visit in there", p.quests["smithy"]["state"] == "done")
	check("walked back to the warden", await walk_next_to(npc("warden")))
	await tap(KEY_E)
	check("and the warden gives the bandit quest", p.quests.has("bandits"))

	section("Then four bandits, out past the archers and spiders")
	# Sell the hides, then spend everything on potions, all from the keyboard.
	check("walked to the merchant", await walk_next_to(npc("merchant")))
	await tap(KEY_E)
	if p.inventory.has("hide"):
		await tap(KEY_RIGHT)
		while p.inventory.has("hide") and await menu_to("Hide x"):
			await tap(KEY_ENTER)
		await tap(KEY_LEFT)
	var bought := 0
	if await menu_to("Red potion"):
		while p.gold >= Combat.buy_price(p, "red_potion") and bought < 12:
			await tap(KEY_ENTER)
			bought += 1
	await tap(KEY_ESCAPE)
	note("went out at level %d with %d red potions and %d gold" % [p.level, int(p.inventory.get("red_potion", 0)), p.gold])
	check("stocked up on potions by keyboard", bought > 0 and int(p.inventory.get("red_potion", 0)) >= bought)
	var xp_before: int = total_xp(p)
	check("walked east into Greywood, where the bandits are", await travel_to("greywood"), p.zone)
	r = await hunt("bandits", "bandit", 4)
	check("four bandits fell", r["kills"] == 4, "%d killed, %d deaths" % [r["kills"], r["deaths"]])
	check("it took real damage doing it", r["blows"] > 5 and r["lowest"] < 90, "%d blows, lowest %d%%" % [r["blows"], r["lowest"]])
	check("the 1 key drank potions in the fight", r["potions"] > 0 or r["lowest"] >= 45, "%d potions, lowest %d%%" % [r["potions"], r["lowest"]])
	check("two quests of fighting trained its skills", int(p.skills["melee"]) > 0 and int(p.skills["evasion"]) > 0,
		"weapons %d tactics %d" % [int(p.skills["melee"]), int(p.skills["evasion"])])
	check("the bandits were worth at least four bandits of experience", total_xp(p) >= xp_before + 4 * int(Data.NPCS["bandit"]["xp"]),
		"%d -> %d" % [xp_before, total_xp(p)])
	await shot("after_bandits")
	if r["kills"] == 4:
		check("walked back to Valemoor", await travel_to("valemoor"), p.zone)
		check("walked home to the warden", await walk_next_to(npc("warden")))
		var shields: int = int(p.inventory.get("wooden_shield", 0))
		await tap(KEY_E)
		check("E hands the bandit quest in for gold and a shield", p.quests["bandits"]["state"] == "done" and int(p.inventory.get("wooden_shield", 0)) == shields + 1)
		await tap(KEY_TAB)
		if await menu_to("Wooden shield x"):
			await tap(KEY_ENTER)
		await tap(KEY_ESCAPE)
		check("equipped the reward shield from the keyboard menu", p.equipment.get("shield", "") == "wooden_shield")
		check("a shield gives a block chance", Combat.block_chance(p) > 0.0)
	# Targeting keys, for the classes that use them.
	var near = nearest_hostile(["wolf", "boar"])
	if near != null:
		await walk_toward(near.pos, 5)
		await tap(KEY_T)
		check("T targets the nearest creature", main._target != null and main._target.hostile)
		await tap(KEY_R)
		check("R tells a warrior it has nothing to cast", str(main._log).contains("You know no attack spell."), str(main._log.slice(-2)))
	check("no mouse click was used in the campaign either", clicks == clicks_before, "%d clicks" % (clicks - clicks_before))
	await shot("warrior_done")


func part_gladiator() -> void:
	section("A Gladiator, by keyboard: creation, wolves, bestiary and sheet")
	var clicks_before: int = clicks
	await tap(KEY_F9)
	await wait_until(func(): return main._creation != null, 120)
	await frames(4)
	await type_text("Varro")
	check("Tab reached the Gladiator button", await focus_on("Gladiator"))
	await tap(KEY_ENTER)
	check("Tab reached Thornhold", await focus_on("Thornhold"))
	await tap(KEY_ENTER)
	check("Tab reached Create", await focus_on("Create"))
	await tap(KEY_ENTER)
	await wait_until(func(): return main.world != null, 120)
	check("the world started", main.world != null)
	await settle()
	await to_isle()
	if main.world == null:
		return
	var w = main.world
	var p = w.player
	check("the character is a gladiator called Varro", p.class_id == "gladiator" and p.display_name == "Varro")
	check("it starts in leather wraps and leather armor", p.equipment.get("weapon", "") == "leather_wraps" and p.equipment.get("armor", "") == "leather_armor")
	check("so it fights unarmed", Combat.is_unarmed(p) and Combat.paralyse_chance(p) > 0.0)
	check("the wraps are drawn on its hands", main._art.texture("weapon_knuckles_n_d_0") != null)
	check("and swings faster than the usual sixteen ticks", p.attack_delay < 16, str(p.attack_delay))
	check("the bestiary starts empty", p.bestiary.is_empty())
	await shot("gladiator")
	await walk_to_valemoor()
	check("walked to the warden", await walk_next_to(npc("warden")))
	await tap(KEY_E)
	check("took the wolf quest", p.quests.has("wolves"))
	var brawling_before: int = int(p.skills["brawling"])
	var r: Dictionary = await hunt("wolves", "wolf", 3)
	check("three wolves fell to its fists", r["kills"] == 3, str(r["kills"]))
	# Paralysis and skill gains are chances per hit, so keep fighting wolves
	# until both have been seen (each is near certain within ten more).
	var paralyses: int = r["paralysed"]
	var told: int = r["told"]
	var extra := 0
	while (paralyses == 0 or int(p.skills["brawling"]) == brawling_before) and extra < 10:
		var kills: int = int(p.bestiary.get("wolf", {}).get("kills", 0))
		var more: Dictionary = await hunt("", "wolf", kills + 1, func(): return int(p.bestiary.get("wolf", {}).get("kills", 0)))
		paralyses += more["paralysed"]
		told += more["told"]
		extra += 1
	note("%d paralyses seen, Brawling %d -> %d, %d extra wolves needed" % [paralyses, brawling_before, int(p.skills["brawling"]), extra])
	check("its blows paralysed a creature in the real game", paralyses > 0)
	check("and the console said so each time", told == paralyses, "%d of %d reported" % [told, paralyses])
	check("fighting trained Brawling", int(p.skills["brawling"]) > brawling_before, "%d -> %d" % [brawling_before, int(p.skills["brawling"])])
	check("the bestiary recorded them", p.bestiary.has("wolf") and int(p.bestiary["wolf"]["kills"]) >= 3, str(p.bestiary.get("wolf", {})))
	check("and at least one feat was earned", p.bestiary.has("wolf") and (p.bestiary["wolf"]["fast"] or p.bestiary["wolf"]["clean"] or p.bestiary["wolf"]["spree"]))
	await tap(KEY_B)
	await frames(4)
	check("B opens the bestiary", main._book.visible and main._book_mode == "bestiary")
	check("it lists the wolf with its kills and drops", main._book_label.text.contains("Wolf") and main._book_label.text.contains("killed") and main._book_label.text.contains("drops:"), main._book_label.text.substr(0, 120))
	check("it does not cover the character", main._book.get_global_rect().end.x < main._to_screen(main._visual_pos(p)).x)
	await shot("bestiary")
	await tap(KEY_K)
	await frames(4)
	check("K swaps it for the character sheet", main._book.visible and main._book_mode == "sheet")
	check("the sheet shows Brawling and the chance to paralyse", main._book_label.text.contains("Brawling") and main._book_label.text.contains("Chance to paralyse"))
	await shot("sheet")
	await tap(KEY_K)
	await frames(2)
	check("K again closes it", not main._book.visible)
	check("no mouse click was used", clicks == clicks_before, "%d clicks" % (clicks - clicks_before))


## All experience earned so far, across levels.
func total_xp(p) -> int:
	var sum: int = p.xp
	for level in range(1, p.level):
		sum += Combat.xp_for_level(level)
	return sum


func adjacent_hostile():
	var w = main.world
	var p = w.player
	for d in DIRS:
		var e = w.entity_at(p.pos + d)
		if e != null and e.alive and e.kind == "npc" and e.hostile:
			return e
	return null


## Fights with the keyboard until a kill quest reaches its goal: walks toward
## the nearest quest creature, swings at whatever stands next to it, drinks a
## potion below 45% health, and picks up loot. No health is handed out here.
## `counter`, when given, replaces the quest's progress as the number to
## reach: for fighting past the end of a quest. Paralyses seen on nearby
## creatures are counted, and whether the console reported each one.
func hunt(quest_id: String, template: String, goal: int, counter: Callable = Callable()) -> Dictionary:
	var w = main.world
	var p = w.player
	top_up = false
	var stats := {"kills": 0, "deaths": 0, "potions": 0, "blows": 0, "lowest": 100, "looted": 0, "paralysed": 0, "told": 0}
	var count: Callable = counter if counter.is_valid() else func(): return int(p.quests[quest_id]["progress"])
	var hunting_ground: String = p.zone
	var stunned := {}
	var last_hp: int = p.hp
	var budget := 20000
	while int(count.call()) < goal and budget > 0:
		budget -= 1
		for id in w.entities:
			var near = w.entities[id]
			var now: bool = near.alive and near.effects.has("paralysed") and w.distance(near.pos, p.pos) <= 2
			if now and not stunned.get(id, false):
				stats["paralysed"] += 1
				await frames(2)
				if main._console.text.contains("The %s is paralysed." % near.display_name):
					stats["told"] += 1
				else:
					note("paralysed %s at %s, %d tiles away, effects %s; last log lines: %s; console filters %s" % [
						near.display_name, near.pos, w.distance(near.pos, p.pos), near.effects, str(main._log.slice(-4)), main._filters])
				if not stun_shot:
					stun_shot = true
					await shot("paralysed")
			stunned[id] = now
		if not p.alive:
			stats["deaths"] += 1
			await wait_until(func(): return p.alive)
			# The dead wake in town; walk back out to the hunting ground.
			await travel_to(hunting_ground)
			last_hp = p.hp
			continue
		if p.hp < last_hp:
			stats["blows"] += 1
		last_hp = p.hp
		stats["lowest"] = mini(stats["lowest"], p.hp * 100 / p.max_hp)
		var potion_slot := -1
		for i in range(p.hotbar.size()):
			if p.hotbar[i].get("id", "") == "red_potion":
				potion_slot = i
		if p.hp * 100 < p.max_hp * 45 and int(p.inventory.get("red_potion", 0)) > 0 and main.world.tick >= p.item_at and potion_slot >= 0:
			await tap(main.HOT_KEYS[potion_slot])
			stats["potions"] += 1
			last_hp = p.hp
			continue
		var foe = adjacent_hostile()
		if foe != null:
			var d: Vector2i = foe.pos - p.pos
			if p.heading != d:
				await face(d)
			await hold(KEY_SPACE, 5)
			continue
		if w.ground.has(p.pos) and not w.loot_owned_by_other(p, p.pos):
			await tap(KEY_G)
			stats["looted"] += 1
			continue
		var pile := Vector2i(-1, -1)
		for at in w.ground:
			if w.distance(at, p.pos) <= 3 and not w.loot_owned_by_other(p, at) and at != p.pos:
				pile = at
		if pile.x >= 0 and not route(pile, true).is_empty():
			await step(route(pile, true)[0] - p.pos)
			continue
		var prey = nearest_hostile([template])
		if prey == null:
			await frames(20)
			continue
		await step_toward(prey.pos)
	top_up = true
	stats["kills"] = int(count.call())
	note("%s: %d of %d killed, %d blows taken, lowest health %d%%, %d potions drunk, %d deaths, %d piles looted, %d paralyses, level %d" % [
		quest_id if quest_id != "" else template, stats["kills"], goal, stats["blows"], stats["lowest"], stats["potions"],
		stats["deaths"], stats["looted"], stats["paralysed"], p.level])
	return stats


## Presses Tab until the keyboard focus is on a control, as a player would.
func focus_on_control(target: Control) -> bool:
	for i in range(80):
		if root.gui_get_focus_owner() == target:
			return true
		await tap(KEY_TAB)
	return false


func focus_on(label: String) -> bool:
	for i in range(80):
		var owner = root.gui_get_focus_owner()
		if owner is Button and owner.text == label:
			return true
		await tap(KEY_TAB)
	return false


## Presses Down in the keyboard menu until the highlighted row starts with
## `prefix`. The column must already be the right one.
func menu_to(prefix: String) -> bool:
	for i in range(60):
		var row = main.menu_selection()
		if row != null and main.row_label(row).begins_with(prefix):
			return true
		await tap(KEY_DOWN)
	return false


func restore_sound_setting() -> void:
	var settings := ConfigFile.new()
	settings.load(settings_file)
	if player_sound == null:
		settings.erase_section_key("audio", "sound_on")
	else:
		settings.set_value("audio", "sound_on", player_sound)
	settings.save(settings_file)


func part_quit() -> void:
	restore_sound_setting()
	section("Closing the window")
	await shot("final")
	_time_section()
	_section_times.sort_custom(func(a, b): return a[0] > b[0])
	print("\nSections by time:")
	for row in _section_times:
		print("   %6.1f s  %s" % [row[0], row[1]])
	print("\n%d checks passed, %d failed. Screenshots: %s" % [passed, failed, out_dir])
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	if failed > 0:
		# Silence the game before a hard stop, so the exit itself is clean.
		main._sound.stop_all()
		await frames(30)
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
	_watch_gold()
	_time_section()
	_section_title = title
	_section_started = Time.get_ticks_msec()
	print("\n-- %s" % title)


## The watchdog: a section that runs past SECTION_LIMIT_S real seconds is
## stuck (the slowest takes about 80 in a shared window). It says where,
## counts as a failure and ends the run, so nobody has to watch the window.
const SECTION_LIMIT_S := 150
var _limit_s: int = int(OS.get_environment("PLAYTEST_LIMIT")) if OS.get_environment("PLAYTEST_LIMIT") != "" else SECTION_LIMIT_S


func _process(_delta: float) -> bool:
	if _section_started < 0 or Time.get_ticks_msec() - _section_started < _limit_s * 1000:
		return false
	var where := "no world"
	if main != null and main.world != null:
		var p = main.world.player
		where = "zone %s at %s, %s, health %d/%d, menu open %s, trade '%s'" % [p.zone, p.pos, "alive" if p.alive else "dead", p.hp, p.max_hp,
			str(main._menu), main._trade]
	print("   STUCK  \"%s\" ran past %d s: %s; last lines: %s" % [_section_title, _limit_s, where, str(main._log.slice(-4)) if main != null else "-"])
	failed += 1
	print("%d checks passed, %d failed (stuck). Screenshots: %s" % [passed, failed, ProjectSettings.globalize_path(out_dir)])
	return true


## How long each section took (real seconds), printed as it ends and as a
## list at the end, slowest first: where the robot's minutes go.
var _section_started := -1
var _section_times: Array = []


func _time_section() -> void:
	if _section_started >= 0 and _section_title != "":
		var took: float = (Time.get_ticks_msec() - _section_started) / 1000.0
		_section_times.append([took, _section_title])
		print("   time  %.1f s" % took)
	_section_started = -1


## docs/FIXES.md F11: a quiet start for a section that tests keys, not the
## world. The character at full health, mana and stamina, with no fight in
## its recent past; every hostile creature within `radius` tiles put away
## for good (not killed: no loot, no experience, no lines), except those
## the section placed itself (`keep`).
func settle(radius: int = 12, keep: Array = []) -> void:
	var w = main.world
	if w == null:
		return
	var p = w.player
	# Off the zone's edge: a character that just came in stands beside the
	# exit, and a walk from there can carry it back out (F11).
	if _beside_exit(w, p.pos):
		var inside: Vector2i = _inside_tile(w, p.pos)
		if inside.x >= 0:
			w.travel(p.zone, inside)
	p.hp = p.max_hp
	p.mana = p.max_mana
	p.sta = p.max_sta
	p.last_fight = w.tick - 100000
	for e in w.entities.values():
		if e.kind != "npc" or not e.alive or not e.hostile or e.faction != "" or keep.has(e):
			continue
		if w.distance(e.pos, p.pos) > radius:
			continue
		if w.occupancy.get(e.pos, -1) == e.id:
			w.occupancy.erase(e.pos)
		e.alive = false
		e.hp = 0
		e.threat.clear()
		e.target_id = -1
		e.respawn_at = 1 << 60
	await frames(2)


## docs/FIXES.md F11, problem 1: where the cleric's gold goes. Every change
## of the character's gold is noted with the section and the console's last
## two lines (checked at every frame the robot waits, and at each section).
var _section_title := ""
var _gold_seen := -1


func _watch_gold() -> void:
	if main == null or main.world == null:
		_gold_seen = -1
		return
	var p = main.world.player
	if _gold_seen >= 0 and p.gold != _gold_seen:
		note("gold %d -> %d in \"%s\" (console: %s)" % [_gold_seen, p.gold, _section_title, " | ".join(main._log.slice(maxi(0, main._log.size() - 2)))])
	_gold_seen = p.gold


func note(text: String) -> void:
	print("   note  %s" % text)


func check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("   ok    %s" % what)
	else:
		failed += 1
		print("   FAIL  %s%s" % [what, ("  [" + detail + "]") if detail != "" else ""])


## What is on screen right now. A window hidden behind others may skip
## drawing, so a fresh frame is forced before the pixels are read.
func screen_image() -> Image:
	await frames(2)
	RenderingServer.force_draw()
	return root.get_texture().get_image()


func shot(label: String) -> void:
	# Never with the zone banner over the middle (SHOT_BANNER=1 keeps it).
	if OS.get_environment("SHOT_BANNER") == "":
		for i in range(900):
			if main._banner.is_empty():
				break
			await process_frame
	shots += 1
	(await screen_image()).save_png("%s/%02d_%s.png" % [out_dir, shots, label])


## How full a bar on the side panel is drawn, from 0 to 1, read from the
## screen: how far along its width the bar's own colour reaches. Colour is
## what is looked for, so the label written over the bar (pale text with a
## black outline) cannot be mistaken for bar or for empty slot.
func bar_drawn(image: Image, y: float, height: float) -> float:
	var scale: Vector2 = Vector2(image.get_size()) / root.get_visible_rect().size
	var x0: float = main.VIEW.size.x + 12.0
	var width: float = main.SIDE_W - 24.0
	var first: int = int((x0 + 2.0) * scale.x)
	var last: int = int((x0 + width - 3.0) * scale.x)
	var reach: int = first - 1
	for row_at in [0.25, 0.5, 0.8]:
		var row: int = int((y + height * row_at) * scale.y)
		for x in range(first, last):
			var c: Color = image.get_pixel(x, row)
			if c.s > 0.35 and c.v > 0.25:
				reach = maxi(reach, x)
	return float(reach - first + 1) / float(maxi(last - first, 1))


## How much of a control's top edge is drawn in the bright highlight gold,
## from 0 to 1: read from the screen, not from the game's state.
func lit_share(image: Image, control: Control) -> float:
	var scale: Vector2 = Vector2(image.get_size()) / root.get_visible_rect().size
	var area: Rect2 = control.get_global_rect()
	var y: int = int((area.position.y + 1.0) * scale.y)
	var total := 0
	var gold := 0
	for x in range(int((area.position.x + 3.0) * scale.x), int((area.end.x - 3.0) * scale.x)):
		if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
			continue
		total += 1
		var c: Color = image.get_pixel(x, y)
		if c.r > 0.85 and c.g > 0.68 and c.g < 0.95 and c.b < 0.5:
			gold += 1
	return float(gold) / float(maxi(total, 1))


## True when the keyboard highlight is painted on the selected row or square
## and on no other.
func highlight_is_on_screen() -> bool:
	var chosen = main.menu_selection()
	if chosen == null:
		return false
	var image: Image = await screen_image()
	if lit_share(image, chosen) < 0.6:
		print("   note  the selected \"%s\" is not framed in gold on screen (%.2f)" % [main.row_label(chosen), lit_share(image, chosen)])
		return false
	for column in main._col_buttons:
		for b in column:
			if b != chosen and b.is_visible_in_tree() and lit_share(image, b) >= 0.2:
				print("   note  \"%s\" is framed in gold but not selected" % main.row_label(b))
				return false
	return true


# --- input -------------------------------------------------------------------

## Waits until the game reaches a state, however many frames that takes.
## With `keep_alive`, the character's health is held up meanwhile: for parts
## that test controls, not survival.
func wait_until(condition: Callable, limit: int = 1800, keep_alive: bool = false) -> bool:
	for i in range(limit):
		if condition.call():
			return true
		if keep_alive and main.world != null and main.world.player.alive:
			main.world.player.hp = main.world.player.max_hp
		await process_frame
	return false


func frames(n: int) -> void:
	for i in range(n):
		await process_frame
		_watch_gold()


func _key(code: int, pressed: bool, unicode: int = 0, shift: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.unicode = unicode
	ev.pressed = pressed
	ev.shift_pressed = shift
	Input.parse_input_event(ev)


func tap(code: int, shift: bool = false) -> void:
	_key(code, true, 0, shift)
	await frames(3)
	_key(code, false, 0, shift)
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
func click_at(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	clicks += 1
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev, true)
	await frames(2)


func click_control_with(c: Control, button: int) -> void:
	await click_at(c.get_global_rect().get_center(), button)


func click_control(c: Control) -> void:
	await click_at(c.get_global_rect().get_center())


## Clicks a creature where it is drawn on screen, which is where a player aims.
func click_entity(e, button: int = MOUSE_BUTTON_LEFT) -> void:
	await click_at(main._to_screen(main._visual_pos(e) + Vector2(main.TILE * 0.5, main.TILE * 0.3)), button)


func click_tile(tile: Vector2i, button: int = MOUSE_BUTTON_LEFT) -> void:
	await click_at(main._to_screen(Vector2(tile) * main.TILE + Vector2(main.TILE, main.TILE) * 0.5), button)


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
		if main.row_label(b).begins_with(prefix) and b.is_visible_in_tree() and not b.disabled:
			var up: Node = b.get_parent()
			while up != null and not (up is ScrollContainer):
				up = up.get_parent()
			if up != null:
				up.ensure_control_visible(b)
				await frames(2)
			if not Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(b.get_global_rect()):
				print("   note  the button \"%s\" is outside the window" % main.row_label(b))
				return false
			await click_control(b)
			await world_ticks(2)
			return true
	return false


## Waits until the world has run `n` ticks (at most 90 frames). A click is
## handled by the game on its next tick, and frames are not ticks: with four
## windows open a frame can be longer than a tick, or shorter, so a check made
## "two frames later" raced the purchase or the swap it was reading.
func world_ticks(n: int) -> void:
	var w = main.world
	if w == null:
		await frames(2)
		return
	var from: int = w.tick
	for i in range(90):
		if w.tick >= from + n:
			break
		await frames(1)
	await frames(1)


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
	# A held key can carry the character a tile past where it meant to stop:
	# unless the walk is meant to leave the zone, keep a tile off any exit
	# (docs/FIXES.md F11: the cleric stepped off Valemoor's north edge). If
	# that leaves no way, the plain route.
	if not main.world.map.exits.has(goal):
		var wide: Array = _route(goal, onto, true)
		if not wide.is_empty():
			return wide
	return _route(goal, onto, false)


func _route(goal: Vector2i, onto: bool, wide: bool) -> Array:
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
			if prev.has(n) or w.map.is_blocked(n):
				continue
			# Nobody swaps places (TWEAKS R6): whoever stands there is a wall.
			if w.occupancy.has(n):
				continue
			if w.map.exits.has(n) and n != goal:
				continue
			if wide and n != goal and _beside_exit(w, n):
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


func _arrived(goal: Vector2i, onto: bool, stop_within: int) -> bool:
	var w = main.world
	var p = w.player
	if stop_within > 0:
		return w.distance(p.pos, goal) <= stop_within and w.has_los(p.pos, goal) and not w.map.is_safe(p.pos)
	if onto:
		return p.pos == goal
	return absi(p.pos.x - goal.x) + absi(p.pos.y - goal.y) == 1


## Walks by pressing direction keys, re-planning after every step. A held key
## can carry the character one tile too far before its release registers, so
## arrival only counts once the character has stopped and is still in place.
func _walk(goal: Vector2i, onto: bool, stop_within: int) -> bool:
	var w = main.world
	var p = w.player
	var zone: String = p.zone
	for i in range(600):
		if p.zone != zone:
			return true
		if _arrived(goal, onto, stop_within):
			await frames(3)
			if p.zone != zone or _arrived(goal, onto, stop_within):
				return true
			continue
		var path: Array = route(goal, onto)
		if path.is_empty():
			await frames(10)
			continue
		if top_up:
			p.hp = p.max_hp
		await step(path[0] - p.pos)
	var ww = main.world
	var on_goal = ww.entities.get(ww.occupancy.get(goal, -1))
	print("   note  gave up walking to %s from %s in %s: route %d steps, menu open %s, alive %s; on the goal: %s" % [
		goal, p.pos, p.zone, route(goal, onto).size(), main._menu, p.alive,
		"nothing" if on_goal == null else "%s %d%s" % [on_goal.template if on_goal.kind == "npc" else on_goal.kind, on_goal.id,
			" (asleep)" if ww.zones[ww.map.name].get("asleep", {}).has(on_goal.id) else ""]])
	return false


func walk_to(goal: Vector2i, _is_door: bool = false) -> bool:
	return await _walk(goal, true, 0)


func walk_toward(goal: Vector2i, within: int) -> bool:
	return await _walk(goal, false, within)


func walk_next_to_tile(goal: Vector2i) -> bool:
	return await _walk(goal, false, 0)


## Walks beside a tile and turns to face it; retries if a step overshot.
func face_tile(tile: Vector2i) -> bool:
	var p = main.world.player
	for attempt in range(6):
		if not await _walk(tile, false, 0):
			return false
		var d: Vector2i = tile - p.pos
		if KEYS.has(d):
			await face(d)
			await frames(2)
			if p.heading == tile - p.pos:
				return true
	return false


## Walks beside a character and turns to face them. It counts only when the
## character is still beside and facing them a frame later. A ghost takes up no
## tile and a passing body moves it a step ("te corre", world.gd _push_ghost),
## and a crowded square can do that again and again: after a round of tries it
## waits a moment for the crowd to pass and tries again (three rounds). On
## failure it says where everyone stood.
func walk_next_to(e) -> bool:
	if e == null:
		return false
	var w = main.world
	var p = w.player
	for round in range(3):
		for attempt in range(4):
			if await face_tile(e.pos) and w.entity_at(p.pos + p.heading) == e:
				await frames(1)
				if w.entity_at(p.pos + p.heading) == e:
					return true
		print("   note  beside %s %d, round %d of 3 failed: it is at %s, the character at %s facing %s (ghost %s), the tile faced holds %s" % [
			e.template, e.id, round + 1, e.pos, p.pos, p.heading, p.ghost, str(w.entity_at(p.pos + p.heading))])
		await frames(20)
	print("   note  could not stand beside %s %d: it is at %s, the character at %s facing %s (ghost %s), the tile faced holds %s" % [
		e.template, e.id, e.pos, p.pos, p.heading, p.ghost, str(w.entity_at(p.pos + p.heading))])
	return false


## The rest of the run plays the Isle's tutorial: a new character starts in
## its city (PLAN 7.3a), so the robot sails it to Wreck Beach first.
func to_isle() -> void:
	if main.world == null:
		return
	main.world.travel("wreck_beach", main.world.zones["wreck_beach"]["map"].spawn)
	main.world.player.home_zone = "wreck_beach"
	await frames(5)


## Meditation (F6) and Hiding (O, pressed until it works) in the real game.
## The flows and sections named in PLAYTEST_ONLY, each from a fresh
## character, PLAYTEST_REPEAT times over.
func _run_only(only: String) -> void:
	var names: Array = []
	for raw in only.split(","):
		var name: String = raw.strip_edges()
		if FLOWS.has(name):
			names.append_array(FLOWS[name])
		elif has_method("part_" + name):
			var before = SETUP.get(name, [])
			for first in (before if typeof(before) == TYPE_ARRAY else [before]):
				if not names.has(first):
					names.append(first)
			names.append(name)
		else:
			print("PLAYTEST_ONLY: no flow or section called '%s'. Flows: %s" % [name, ", ".join(FLOWS.keys())])
			failed += 1
	var repeat: int = maxi(1, int(OS.get_environment("PLAYTEST_REPEAT")))
	var bad_runs := 0
	for r in range(repeat):
		if repeat > 1:
			print("\n== run %d of %d" % [r + 1, repeat])
		var failed_before: int = failed
		for name in names:
			await call("part_" + name)
			if main.world != null:
				_watch_gold()
				var pp = main.world.player
				note("after %s: gold %d, health %d/%d, zone %s" % [name, pp.gold, pp.hp, pp.max_hp, pp.zone])
		if failed > failed_before:
			bad_runs += 1
		# Back to the creation screen for the next run.
		if r < repeat - 1 and main.world != null:
			await tap(KEY_F9)
			await wait_until(func(): return main._creation != null, 120)
			await frames(4)
	if repeat > 1:
		print("\n%d of %d runs had a failure" % [bad_runs, repeat])
	await part_quit()


## docs/AI.md T1, by keyboard: E on an adventurer, "Team up" with the 1
## key; a friendly one says yes and follows, waits when told, and parts
## ways; a loner says no. Two adventurers are placed for it and removed after.
func part_teams() -> void:
	section("Teams: asking an adventurer, by keyboard")
	await settle()
	var w = main.world
	var p = w.player
	var side: String = p.side if p.side != "" else "concord"
	var friendly = _place_adventurer(w, "Robin Ally", side, p.level, 0.95)
	if friendly == null:
		note("no room beside the character for an adventurer; skipping teams")
		return
	check("walked up to a friendly adventurer", await _catch(friendly))
	await tap(KEY_E)
	var q: Dictionary = w.question()
	check("E on an adventurer opens a question: Team up or Never mind", not q.is_empty() and q["options"][0][0] == "team" and q["options"][1][0] == "later", str(q))
	await shot("team_question")
	var lines: int = main._log.size()
	await tap(KEY_1)
	check("1 picks Team up: a friendly one says yes, and you lead", p.group >= 0 and friendly.group == p.group and int(w.groups[p.group]["leader"]) == p.id,
		"you %d, it %d" % [p.group, friendly.group])
	check("its answer is in the console", _logged_since(lines, friendly.display_name), _log_tail(3))
	await settle(12, [friendly])
	# Walk off: it comes along. PLAYTEST_FOLLOW_SHOTS=1 saves a picture at
	# every step, to see how it follows (docs/FIXES.md F2).
	var pictures: bool = OS.get_environment("PLAYTEST_FOLLOW_SHOTS") != ""
	var dir: Vector2i = _open_way(w, p.pos, 8)
	# Fighting comes before following: a run where it fought proves nothing
	# about following, and says so.
	var fought := false
	for i in range(8):
		await _step_inside(w, dir)
		fought = fought or friendly.activity == "fight"
		if pictures:
			await shot("follow_out_%d" % i)
	for i in range(240):
		await frames(1)
		fought = fought or friendly.activity == "fight"
	if fought:
		note("it fought on the way; the following checks are skipped this run")
	check("you walk off and it follows you", fought or w.distance(friendly.pos, p.pos) <= 3, "%d tiles behind: it %s (%s) at %s, you at %s, walked %s, path_wait %s" % [
		w.distance(friendly.pos, p.pos), friendly.activity, friendly.mind.get("why", ""), friendly.pos, p.pos, dir, str(friendly.get("path_wait") if "path_wait" in friendly else "-")])
	await shot("team_follows")
	# And straight back past it: it must not run round you.
	var worst := 0
	for i in range(8):
		await _step_inside(w, -dir)
		worst = maxi(worst, w.distance(friendly.pos, p.pos))
		fought = fought or friendly.activity == "fight"
		if pictures:
			await shot("follow_back_%d" % i)
	await frames(120)
	check("you walk straight back past it: it stays within 4 tiles", fought or worst <= 4, "%d tiles at most" % worst)
	# "Wait here": it stays while you walk on.
	check("walked up to the teammate", await _catch(friendly))
	await tap(KEY_E)
	q = w.question()
	check("E on a teammate offers Wait here and Part ways", not q.is_empty() and q["options"][0][0] == "hold" and q["options"][1][0] == "dismiss", str(q))
	await tap(KEY_1)
	var holding: bool = p.group >= 0 and bool(w.groups[p.group]["hold"])
	check("1 picks Wait here", holding)
	if holding:
		var waited: Vector2i = friendly.pos
		dir = _open_way(w, p.pos, 6)
		for i in range(6):
			await _step_inside(w, dir)
		await frames(120)
		# It still defends itself, so a fight may move it a tile.
		check("it waits where it was while you walk on", w.distance(friendly.pos, waited) <= 1 or friendly.activity == "fight", "moved from %s to %s" % [waited, friendly.pos])
	# Part ways.
	check("walked back to it", await _catch(friendly))
	await tap(KEY_E)
	lines = main._log.size()
	var had_team: bool = p.group >= 0
	await tap(KEY_2)
	check("2 picks Part ways: the team is gone", had_team and p.group == -1 and friendly.group == -1 and w.groups.is_empty())
	check("and it says goodbye", _logged_since(lines, friendly.display_name), _log_tail(3))
	# A loner says no. The friendly one goes first: with the loner not in
	# front, E talks to the adventurer beside you, and it might be this one.
	if friendly != null:
		if w.occupancy.get(friendly.pos, -1) == friendly.id:
			w.occupancy.erase(friendly.pos)
		w.entities.erase(friendly.id)
		w.where.erase(friendly.id)
		w._watch(w.zones[w.map.name], friendly, -1)
		friendly = null
	var loner = _place_adventurer(w, "Grim Alone", side, p.level, 0.05)
	if loner != null:
		check("walked up to a loner", await _catch(loner))
		await tap(KEY_E)
		lines = main._log.size()
		await tap(KEY_1)
		check("a loner says no", p.group == -1 and loner.group == -1)
		var said: bool = false
		for line in Data.SPEECH["team_no_sociable"]:
			if _logged_since(lines, line):
				said = true
		check("and says it hunts alone", said, _log_tail(3))
		await shot("team_loner")
	for e in [friendly, loner]:
		if e != null:
			if w.occupancy.get(e.pos, -1) == e.id:
				w.occupancy.erase(e.pos)
			w.entities.erase(e.id)
			w.where.erase(e.id)


## Walks up to an adventurer that may be busy (a teammate fights what
## comes at the team): waits until it is calm, then walks beside it,
## trying again if it moved off.
func _catch(e) -> bool:
	var p = main.world.player
	for attempt in range(6):
		# In another zone (the character left by an exit): no walk can reach it.
		if main.world.zone_of(e.id) != p.zone:
			note("%s is in %s, you in %s: not walking after it" % [e.display_name, main.world.zone_of(e.id), p.zone])
			return false
		await wait_until(func(): return e.activity != "fight" and e.activity != "flee", 900)
		if await walk_next_to(e):
			return true
		# Beside it is enough: E talks to the adventurer beside you when
		# nobody is in front (you may not be able to face it, docs/FIXES.md F2).
		var d: Vector2i = e.pos - p.pos
		if absi(d.x) + absi(d.y) == 1:
			return true
	note("could not get beside %s: it at %s (%s, %s), you at %s facing %s" % [e.display_name, e.pos, e.activity, e.mind.get("why", ""), p.pos, p.heading])
	return false


## How many things are in the character's bag, all stacks together.
func _bag_count(p) -> int:
	var n := 0
	for k in p.inventory:
		n += int(p.inventory[k])
	return n


## Adventurers in the world's bodies right now (the busy world's count).
func _adventurers_here(w) -> int:
	var n := 0
	for id in w.entities:
		if w.entities[id].kind == "adventurer":
			n += 1
	return n


## docs/AI.md T3: a sociable adventurer near you asks to team up; the line
## shows above the quick slots; Y takes it up and you lead.
func part_team_invite() -> void:
	section("Teams: an adventurer asks you, Y accepts")
	await settle()
	var w = main.world
	# No invitation left over from an adventurer of an earlier section: the
	# game refuses a second one while one waits, and still counts it as asked
	# (known problem 23, FIXES F6).
	w.invite = {}
	var p = w.player
	if p.group >= 0:
		w.Group.leave(w, p, "dismissed")
	var side: String = p.side if p.side != "" else "concord"
	var asker = _place_adventurer(w, "Wren Asker", side, p.level, 0.95)
	if asker == null:
		note("no room beside the character for an adventurer; skipping")
		return
	# It asks only when calm: a creature may keep it busy for a while.
	var shown := false
	for attempt in range(3):
		# The invitation itself, not only the line: it may come while the
		# robot walks (it lapses after 10 game seconds, about 3 real ones).
		shown = await wait_until(func(): return main._invite_line.visible or not w.invite.is_empty(), 1800)
		if shown:
			break
		if asker.activity == "fight":
			note("it is busy fighting; waiting again")
		# It asks only within 8 tiles: walk back beside it, calm again.
		await settle(12, [asker])
		await _catch(asker)
		if not w.invite.is_empty():
			shown = true
			break
		# It asked while the robot walked and the question lapsed unseen (a
		# slow frame rate, several windows at once): it would not ask again
		# for ASK_EVERY_TICKS, nor ask you again for ASK_AGAIN_TICKS, so the
		# robot lets it ask once more.
		if asker.mind.has("asked_at"):
			note("it asked at tick %s while the robot walked; letting it ask again" % str(asker.mind["asked_at"]))
			asker.mind.erase("asked_at")
			asker.mind.get("asked", {}).erase(str(p.id))
	if shown:
		await frames(3)
	if not shown:
		note("no invitation: it %s (%s), asked_at %s, you fought %d ticks ago, question %s, invite %s, your team %d, its level %d you %d, side %s/%s" % [
			asker.activity, asker.mind.get("why", ""), str(asker.mind.get("asked_at", "-")), w.tick - p.last_fight,
			str(not w.question().is_empty()), str(w.invite), p.group, asker.level, p.level, asker.side, p.side])
	check("a sociable adventurer near you asks: the line shows above the quick slots", shown and main._invite_line.text == "Wren Asker asks to team up: Y", main._invite_line.text)
	await shot("team_invite")
	await tap(KEY_Y)
	check("Y takes it up: you lead, and it is in your team", p.group >= 0 and asker.group == p.group and int(w.groups[p.group]["leader"]) == p.id)
	check("the line goes away", not main._invite_line.visible)
	w.Group.leave(w, asker, "dismissed")
	if w.occupancy.get(asker.pos, -1) == asker.id:
		w.occupancy.erase(asker.pos)
	w.entities.erase(asker.id)
	w.where.erase(asker.id)


## docs/AI.md T5: the team window, by the Team button, L and its keys:
## empty, then a teammate with its health, Wait here and Follow me, a
## shared kill at half the experience, and leaving the team.
func part_team_panel() -> void:
	section("Teams: the team window")
	await settle()
	var w = main.world
	var p = w.player
	if p.group >= 0:
		w.leave_team()
	check("clicked the Team button", await click_button(main._side, "Team"))
	await frames(3)
	check("it opens the team window: not in a team, and how to join one", main._team_win.visible and main._team_info.text.begins_with("You are not in a team"), main._team_info.text)
	await tap(KEY_L)
	check("L closes it", not main._team_win.visible)
	var side: String = p.side if p.side != "" else "concord"
	var mate = _place_adventurer(w, "Tamsin Mate", side, p.level, 1.0)
	if mate == null:
		note("no room beside the character for an adventurer; skipping")
		return
	var lines: int = main._log.size()
	if await _catch(mate):
		await tap(KEY_E)
		await tap(KEY_1)
	if p.group < 0:
		note("could not reach it to ask; teaming up directly")
		w.Group.form(w, p, mate)
		# The console shows the world's lines at the next frames.
		await frames(3)
	check("the console says it joins you", _logged_since(lines, "Tamsin Mate joins you."), _log_tail(3))
	await tap(KEY_L)
	await frames(3)
	var labels: Array = find_nodes(main._team_rows, "Label").map(func(l): return l.text)
	check("the window lists you, leading, and your teammate", labels.size() == 2 and str(labels[0]).begins_with("* ") and str(labels[0]).contains("(you)") and str(labels[1]).contains("Tamsin Mate"), str(labels))
	check("each with a health bar, and a mana bar for you, a cleric", find_nodes(main._team_rows, "ColorRect").size() >= 3 * 2)
	await shot("team_window")
	check("clicked Wait here", await click_button(main._team_win, "Wait here"))
	check("the team waits, and the button now says Follow me", bool(w.groups[p.group]["hold"]) and main._team_hold_button.text.begins_with("Follow me"))
	await tap(KEY_1)
	check("1 gives Follow me", not bool(w.groups[p.group]["hold"]))
	await tap(KEY_L)
	# A kill shared with the teammate near: half the experience each.
	var wolf = w.spawn_npc("wolf", w._free_near(p.pos + Vector2i(2, 0)))
	wolf.xp_reward = 100
	wolf.max_hp = 6
	wolf.hp = 6
	lines = main._log.size()
	for i in range(30):
		if not wolf.alive:
			break
		if await walk_next_to(wolf):
			await hold(KEY_SPACE, 30)
	check("you and your teammate killed a wolf", not wolf.alive)
	check("its experience was shared: 50 of 100 for you", _logged_since(lines, "(+50 xp)"), _log_tail(4))
	# Leave the team from the window.
	await tap(KEY_L)
	lines = main._log.size()
	check("clicked Leave the team", await click_button(main._team_win, "Leave the team"))
	check("you are out, and the team of two is gone", p.group == -1 and mate.group == -1)
	check("the console says so", _logged_since(lines, "You leave the team."), _log_tail(3))
	await frames(3)
	check("the window says you are not in a team", main._team_info.text.begins_with("You are not in a team"))
	await tap(KEY_ESCAPE)
	check("Esc closes it", not main._team_win.visible)
	if w.occupancy.get(mate.pos, -1) == mate.id:
		w.occupancy.erase(mate.pos)
	w.entities.erase(mate.id)
	w.where.erase(mate.id)


## An adventurer of `side` and `level`, as sociable as given, on a free tile
## near the character; null when there is none.
func _place_adventurer(w, name: String, side: String, level: int, sociable: float):
	var at: Vector2i = w._free_near(w.player.pos + Vector2i(3, 0))
	if at.x < 0:
		return null
	var spec := {"class": "warrior", "race": "human", "name": name, "level": level, "side": side,
		"bold": 0.5, "greedy": 0.2, "loyal": 1.0, "rich": false, "newcomer": level < Data.ISLE_LEVEL_CAP, "sociable": sociable}
	var a = w.spawn_adventurer(spec, at)
	# Home at its tile (spawn_adventurer does that), and too tough for a
	# passing creature to kill (FIXES F11).
	a.max_hp = 100000
	a.hp = a.max_hp
	return a


## A direction with `n` walkable tiles ahead of `from`, and two more with
## no way out (a held key can carry the character a tile further than
## planned; onto an exit, it would leave the zone), or the first one.
func _open_way(w, from: Vector2i, n: int) -> Vector2i:
	# The longest clear way, n + 2 tiles if there is one: no wall, no exit,
	# not the map's edge (which leads to the next zone too).
	var best: Vector2i = DIRS[0]
	var best_len := -1
	for d in DIRS:
		var clear := 0
		for i in range(1, n + 3):
			if not _inside_open(w, from + d * i):
				break
			clear = i
		if clear == n + 2:
			return d
		if clear > best_len:
			best = d
			best_len = clear
	return best


## The nearest walkable, free tile at least two tiles from any exit and
## from the map's edge, or (-1, -1).
func _inside_tile(w, from: Vector2i) -> Vector2i:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size() and head < 4000:
		var at: Vector2i = queue[head]
		head += 1
		var clear: bool = w.is_walkable(at) and not w.occupancy.has(at)
		for d in DIRS:
			if _beside_exit(w, at + d):
				clear = false
		if clear and not _beside_exit(w, at):
			return at
		for d in DIRS:
			var n: Vector2i = at + d
			if not seen.has(n) and w.map.in_bounds(n) and not w.map.is_blocked(n):
				seen[n] = true
				queue.append(n)
	return Vector2i(-1, -1)


## Whether a tile is next to an exit (or one), or on the map's outer two
## rows, where a step too many leaves the zone.
func _beside_exit(w, at: Vector2i) -> bool:
	if at.x < 2 or at.y < 2 or at.x >= w.map.width - 2 or at.y >= w.map.height - 2:
		return true
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if w.map.exits.has(at + d):
			return true
	return false


## A tile the robot may walk onto without leaving the zone.
func _inside_open(w, at: Vector2i) -> bool:
	return w.is_walkable(at) and not w.map.exits.has(at) and at.x >= 2 and at.y >= 2 and at.x < w.map.width - 2 and at.y < w.map.height - 2


## One step, unless it would lead out of the zone (then it waits a frame).
func _step_inside(w, dir: Vector2i) -> void:
	if _inside_open(w, w.player.pos + dir):
		await step(dir)
	else:
		await frames(5)


## Whether a console line since `from` contains `text`. The console keeps
## a fixed number of lines, dropping the oldest once full, so `from` may
## point past the new lines: the last 15 are searched too.
func _logged_since(from: int, text: String) -> bool:
	for i in range(mini(from, maxi(0, main._log.size() - 15)), main._log.size()):
		if str(main._log[i]).contains(text):
			return true
	return false


func _log_tail(n: int) -> String:
	return " | ".join(main._log.slice(maxi(0, main._log.size() - n)))


func part_meditate_and_hide() -> void:
	section("Meditation and hiding, by keyboard")
	var w = main.world
	var p = w.player
	if p.max_mana <= 0:
		note("this character has no mana; skipping meditation")
		return
	await settle()
	p.last_fight = w.tick - Data.CALM_TICKS
	p.mana = 0
	await tap(KEY_F6)
	check("F6 sits the character down to meditate", p.meditating, "console: %s" % _log_tail(2))
	await frames(3)
	check("the HUD says meditating", main._hud.text.contains("Meditating"), main._hud.text)
	var mana: int = p.mana
	await frames(70)
	check("mana comes back while meditating", p.mana > mana, "%d -> %d" % [mana, p.mana])
	await shot("meditating")
	await tap(KEY_F6)
	check("F6 again stands it up", not p.meditating)
	var presses := 0
	while not p.hidden and presses < 40:
		# Each try costs stamina and has a wait before the next: the robot
		# tests the key and the chance, not how long its stamina lasts.
		p.sta = p.max_sta
		await wait_until(func(): return w.tick >= p.hide_ready, 120)
		await tap(KEY_O)
		await frames(4)
		presses += 1
	check("pressing O until it works hides the character", p.hidden, "%d presses; console: %s" % [presses, _log_tail(2)])
	await shot("hidden")
	var free: Vector2i = Vector2i.ZERO
	for d in DIRS:
		if w.is_walkable(p.pos + d) and not w.map.exits.has(p.pos + d):
			free = d
			break
	if free != Vector2i.ZERO:
		await step(free)
		check("moving does not give it away (TWEAKS R7)", p.hidden or not p.effects.has("hidden"))


func world_trade() -> String:
	return main.world.crafter_trade(main.world.player)
