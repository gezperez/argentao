extends RefCounted
## Chat in the game's window (POLISH PO8): the line you type in, what the
## prefixes mean, and how a line from the server is shown. The server decides
## who hears it (docs/SERVER.md 18); this file only asks and displays.
##
## Typing: the chat key opens the line, Enter sends, Esc closes it.
##   hello          nearby (the default)   /s hello   nearby
##   /z hello       everyone in the zone   /t hello   your team
##   /w Name hello  a whisper (a name with spaces in quotes: /w "Two Words" hi)
##   /r hello       a reply to whoever whispered you last
##   /trade Name    asks a player within 3 tiles to trade (the trade window)
##   /report Name why   tells the server's owner about a player (with the last chat lines)

const CHANNELS := ["say", "zone", "team", "whisper"]
const MAX_LEN := 200
const COLOURS := {"say": "f2ead3", "zone": "ffd98a", "team": "8fe3a8", "whisper": "e6a8ff", "server": "ffb347"}


## What a typed line means: {"channel", "to", "text"}, or {"error": words}.
## `last_whisper` is who whispered last, for /r.
static func parse(line: String, last_whisper: String = "") -> Dictionary:
	var text := line.strip_edges()
	if text == "":
		return {"error": ""}
	if not text.begins_with("/"):
		return _line("say", "", text)
	var head: String = text.get_slice(" ", 0).to_lower()
	var rest: String = text.substr(head.length()).strip_edges()
	match head:
		"/s", "/say":
			return _line("say", "", rest)
		"/z", "/zone":
			return _line("zone", "", rest)
		"/t", "/team", "/p", "/party":
			return _line("team", "", rest)
		"/trade":
			if rest == "":
				return {"error": "Trade with whom? /trade Name."}
			return {"trade": rest.trim_prefix("\"").trim_suffix("\"")}
		"/report":
			var who: String = rest.get_slice(" ", 0)
			if who == "":
				return {"error": "Report whom? /report Name reason."}
			return {"report": who, "reason": rest.substr(who.length()).strip_edges()}
		"/r", "/reply":
			if last_whisper == "":
				return {"error": "Nobody has whispered you yet."}
			return _line("whisper", last_whisper, rest)
		"/w", "/whisper", "/tell":
			var name := ""
			if rest.begins_with("\""):
				var end: int = rest.find("\"", 1)
				if end < 0:
					return {"error": "Whisper to whom? /w Name message (quote names with spaces)."}
				name = rest.substr(1, end - 1)
				rest = rest.substr(end + 1).strip_edges()
			else:
				name = rest.get_slice(" ", 0)
				rest = rest.substr(name.length()).strip_edges()
			if name == "":
				return {"error": "Whisper to whom? /w Name message."}
			return _line("whisper", name, rest)
	return {"error": "Unknown command %s. Chat commands: /s /z /t /w /r /report /trade." % head}


static func _line(channel: String, to: String, text: String) -> Dictionary:
	if text == "":
		return {"error": "Say what?"}
	return {"channel": channel, "to": to, "text": text.substr(0, MAX_LEN)}


## How an incoming chat event reads in the console: {"text", "colour", "from"} (the sender, "" when there is none).
static func show_line(ev: Dictionary, my_name: String) -> Dictionary:
	var channel: String = str(ev.get("channel", "zone"))
	var from: String = str(ev.get("from", ""))
	var text: String = str(ev.get("text", ""))
	var line: String
	match channel:
		"whisper":
			line = ("To %s: %s" % [ev.get("to", ""), text]) if from == my_name else ("%s whispers: %s" % [from, text])
		"team":
			line = "[Team] %s: %s" % [from, text]
		"zone":
			line = "[Zone] %s: %s" % [from, text]
		"server":
			line = "[Server] %s" % text
		_:
			line = "%s: %s" % [from, text]
	return {"text": line, "colour": Color(COLOURS.get(channel, "f2ead3")), "from": from if channel != "server" and not (channel == "whisper" and from == my_name) else ""}


## The line to type in, over the bottom of the game view. `send` takes the
## text typed. Returns the LineEdit.
static func make_input(on_send: Callable, on_close: Callable) -> LineEdit:
	var edit := LineEdit.new()
	edit.max_length = MAX_LEN + 40
	edit.placeholder_text = "Say something (/z zone, /t team, /w name, Esc to close)"
	edit.custom_minimum_size = Vector2(520, 0)
	edit.visible = false
	edit.text_submitted.connect(on_send)
	edit.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			edit.accept_event()
			on_close.call())
	return edit
