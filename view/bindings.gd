extends RefCounted
## Every key the game reads, in one table (POLISH PO6): each action's name,
## label, default keys (up to two) and what it does. The player's own choices
## live in settings.cfg under [keys] (action = "W,Up"; an empty value is an
## action with no key). The README's Controls table is made from ROWS, so it
## cannot drift: tools/readme_keys.gd writes it, tests/test_client.gd checks
## it. Esc, and Enter and the arrows inside the keyboard menus, are fixed (they
## close and confirm), as are the number keys that answer a question.

const MAX_KEYS := 2
## Keys no action may take.
const RESERVED: Array[int] = [KEY_ESCAPE]

## [id, label, default keys, what it does]. A doc starting with "+" continues
## the row above in the README (the quick slots are one row).
const ACTIONS: Array = [
	["move_up", "Move up", [KEY_W, KEY_UP], "Move one tile, or turn to face a blocked tile (also down, left and right)"],
	["move_down", "Move down", [KEY_S, KEY_DOWN], "+"],
	["move_left", "Move left", [KEY_A, KEY_LEFT], "+"],
	["move_right", "Move right", [KEY_D, KEY_RIGHT], "+"],
	["attack", "Attack", [KEY_SPACE], "Melee attack the tile you face (hold)"],
	["gather", "Gather", [KEY_F], "Gather from the tile you face (hold): chop a tree, mine a rock, fish in water, cut herbs from a patch (needs the tool: hatchet, pickaxe, rod, sickle)"],
	["mend", "Mend", [KEY_H], "Cast Mend on your picked friend if they are within 6 tiles and in sight, otherwise on yourself"],
	["hot_1", "Quick slot 1", [KEY_1], "Use a quick slot (1 and 2 start with the red and blue potion)"],
	["hot_2", "Quick slot 2", [KEY_2], "+"],
	["hot_3", "Quick slot 3", [KEY_3], "+"],
	["hot_4", "Quick slot 4", [KEY_4], "+"],
	["hot_5", "Quick slot 5", [KEY_5], "+"],
	["hot_6", "Quick slot 6", [KEY_6], "+"],
	["hot_7", "Quick slot 7", [KEY_7], "+"],
	["hot_8", "Quick slot 8", [KEY_8], "+"],
	["hot_9", "Quick slot 9", [KEY_9], "+"],
	["hot_10", "Quick slot 10", [KEY_0], "+"],
	["inventory", "Inventory tab", [KEY_I], "Show the Inventory tab of the side panel"],
	["spells", "Spells tab", [KEY_U], "Show the Spells tab of the side panel"],
	["meditate", "Meditate", [KEY_F6], "Sit and recover mana faster (more with the Meditation skill); press again, move, or be hit to stand up. The aura changes every 10 levels"],
	["ride", "Ride", [KEY_J], "Mount or dismount your best horse (bought from a stable master; kept when you die): faster, a little more damage and armour, growing with Riding. Not in towns or dungeons"],
	["hide", "Hide", [KEY_O], "Try to hide (a chance that grows with the Hiding skill; keep pressing). Hidden, creatures lose track of you and your next blow hits harder; moving, acting or being hit gives you away"],
	["bag", "Bag menu", [KEY_TAB], "Open the bag as a keyboard menu: arrows move the highlight, Enter uses or equips, Esc closes"],
	["bestiary", "Bestiary", [KEY_B], "Open the bestiary: creatures you have killed, their rank, feats and drops"],
	["sheet", "Character", [KEY_K], "Show or hide your skills and attributes"],
	["target", "Target", [KEY_T], "Target the nearest creature; press again for the next one. With Shift: pick the nearest friend (a character of your side) for Mend, the cures and other friendly spells; press again for the next one. In safe mode a left click on a friend picks them too. Esc clears it"],
	["shoot", "Shoot or cast", [KEY_R], "Shoot, throw (knives or axes from the bag, when you have no bow) or cast at the target (picks the nearest creature if there is none)"],
	["talk", "Talk or trade", [KEY_E], "Talk to whoever you face: merchant (buy, sell), banker (vault), warden (quests), smith (forge), carpenter, tailor, alchemist, cook (each their own trade). Shops open as a keyboard menu: arrows move, Left/Right switch between their goods and your bag, Enter chooses, Esc closes. On an adventurer: ask them to team up (they answer by how sociable they are, your levels and what they remember of you); on a teammate: Wait here or Follow me, Part ways"],
	["chat", "Chat", [KEY_ENTER], "Open the chat line: Enter sends, Esc closes. Plain text is said to those near you; /z the whole zone, /t your team, /w Name (or /w \"Two Words\") a whisper, /r a reply to the last whisper"],
	["friends", "Friends window", [KEY_V], "Open or close the friends window (online): friends and where they are, requests, whisper, remove, mute"],
	["trade", "Trade", [KEY_X], "Open the trade window (online): ask a player within 3 tiles to trade, or leave a trade (that cancels it). /trade Name asks by name; both offer items and gold, both confirm, and the server swaps them only if both still have what was offered"],
	["accept", "Accept invitation", [KEY_Y], "Accept an adventurer's invitation to team up (it shows above the quick slots for 10 seconds)"],
	["team", "Team window", [KEY_L], "Open or close the team window (or the Team button): who is in your team with their health and mana, where they are; 1 Wait here / Follow me, 2 Leave the team, Esc or L closes"],
	["pickup", "Pick up", [KEY_G], "Pick up the loot on your tile"],
	["map", "Map", [KEY_N], "Open or close the map: Tab and Shift+Tab switch World / Area / Dungeon, arrows move the cursor or pick a floor, Enter opens the area under the cursor, Esc closes"],
	["sound", "Sound", [KEY_M], "Sound on or off (all music and effects; off by default, remembered between sessions)"],
	["safe", "Safe mode", [KEY_P], "Safe mode on or off: on (the default), you never strike your own faction; off, striking your own makes you Unsworn"],
	["save", "Save now", [KEY_F5], "Save the game now"],
	["debug", "AI debug", [KEY_F3], "Show or hide what each adventurer nearby is doing (debug)"],
	["old_art", "Older world art", [KEY_F7], "Switch between the new and the older world art"],
	["new_game", "New character", [KEY_F9], "Delete the save and create a new character (online: log out)"],
]

## Rows that are not keyboard actions, for the README: [keys, what it does].
const FIXED: Array = [
	["Left click", "Shoot a creature with a bow in hand; otherwise cast your attack spell at it"],
	["Right click", "Cast your attack spell, even with a bow in hand"],
	["Right click (as a ghost)", "Stand beside a priest or healer and right-click them to live again"],
	["(walk into water)", "With a rowboat in the bag (from a shipwright), walking into water boards it and you row; stepping onto land leaves it at the shore. Rowing trains Navigation"],
	["1-9 / Esc", "When someone asks you something (the harbour master, the Free Speaker, the Dawn Shrine): pick an answer, or close"],
	["Esc", "Clear the picked friend; otherwise open the settings (Settings: volumes, window, scale, and Keys, where each action's keys can be changed)"],
	["(none)", "The game saves itself: every 30 seconds, on changing zone, on losing focus and on closing. Time stops while it is closed"],
]

var map := {}
var path := ""


## The bindings in `settings_path`'s [keys], defaults for everything else.
func _init(settings_path: String = "") -> void:
	path = settings_path
	reset_all(false)
	if settings_path == "":
		return
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK or not cfg.has_section("keys"):
		return
	var used := {}
	for row in ACTIONS:
		var id: String = row[0]
		if not cfg.has_section_key("keys", id):
			continue
		var codes: Array = []
		for name in str(cfg.get_value("keys", id, "")).split(",", false):
			var code: int = OS.find_keycode_from_string(name.strip_edges())
			if code != KEY_NONE and not code in RESERVED and codes.size() < MAX_KEYS and not codes.has(code):
				codes.append(code)
		map[id] = codes
	# A hand-edited file with one key on two actions: the first keeps it.
	for row in ACTIONS:
		var keep: Array = []
		for code in map[row[0]]:
			if not used.has(code):
				used[code] = row[0]
				keep.append(code)
		map[row[0]] = keep


static func label(id: String) -> String:
	for row in ACTIONS:
		if row[0] == id:
			return row[1]
	return id


static func defaults_of(id: String) -> Array:
	for row in ACTIONS:
		if row[0] == id:
			return row[2].duplicate()
	return []


static func key_name(code: int) -> String:
	return OS.get_keycode_string(code)


func keys_of(id: String) -> Array:
	return map.get(id, [])


## "W / Up", or "unbound".
func text(id: String) -> String:
	var names: Array = []
	for code in keys_of(id):
		names.append(key_name(code))
	return " / ".join(names) if not names.is_empty() else "unbound"


## The action a key press means, "" for none.
func action_for(code: int) -> String:
	for id in map:
		if code in map[id]:
			return id
	return ""


## Is any key of the action down now?
func held(id: String) -> bool:
	for code in keys_of(id):
		if Input.is_physical_key_pressed(code):
			return true
	return false


## Puts `code` on the action's slot (0 or 1). Returns "" or why not: a
## reserved key, or one another action already has.
func try_set(id: String, slot: int, code: int) -> String:
	if code in RESERVED:
		return "%s is kept for closing." % key_name(code)
	var other: String = action_for(code)
	if other != "" and other != id:
		return "%s is already %s." % [key_name(code), label(other)]
	var codes: Array = keys_of(id).duplicate()
	codes.erase(code)
	if slot < codes.size():
		codes[slot] = code
	else:
		codes.append(code)
	map[id] = codes.slice(0, MAX_KEYS)
	save()
	return ""


func clear_slot(id: String, slot: int) -> void:
	var codes: Array = keys_of(id).duplicate()
	if slot < codes.size():
		codes.remove_at(slot)
	map[id] = codes
	save()


func reset_all(write: bool = true) -> void:
	for row in ACTIONS:
		map[row[0]] = row[2].duplicate()
	if write:
		save()


func is_default() -> bool:
	for row in ACTIONS:
		if map[row[0]] != row[2]:
			return false
	return true


## Writes [keys]: only what differs from the defaults (so a new default
## reaches everyone who never changed that action).
func save() -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(path)
	if cfg.has_section("keys"):
		cfg.erase_section("keys")
	for row in ACTIONS:
		if map[row[0]] != row[2]:
			var names: Array = []
			for code in map[row[0]]:
				names.append(key_name(code))
			cfg.set_value("keys", row[0], ",".join(names))
	cfg.save(path)


## The README's Controls table: the default keys, and what each does.
static func readme_table() -> String:
	var lines: Array = ["| Key | Action |", "|---|---|"]
	var i := 0
	while i < ACTIONS.size():
		var row: Array = ACTIONS[i]
		var first: Array = row[2]
		var last: Array = row[2]
		var j := i + 1
		while j < ACTIONS.size() and ACTIONS[j][3] == "+":
			last = ACTIONS[j][2]
			j += 1
		var names: Array = []
		if j - i == 1:
			for code in first:
				names.append(key_name(code))
			lines.append("| %s | %s |" % [" / ".join(names), row[3]])
		elif row[0] == "move_up":
			lines.append("| %s | %s |" % ["WASD / arrows", row[3]])
		else:
			lines.append("| %s-%s | %s |" % [key_name(first[0]), key_name(last[0]), row[3]])
		i = j
	for f in FIXED:
		lines.append("| %s | %s |" % [f[0], f[1]])
	return "\n".join(lines) + "\n"
