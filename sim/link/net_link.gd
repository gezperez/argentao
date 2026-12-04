extends "res://sim/link/game_link.gd"
## The network GameLink (docs/SERVER.md section 10, SV5): the same intents up
## and the same snapshot down as `LocalLink`, over a WebSocket to a server.
##
## Intents are queued as always; `flush()` sends them as one packet.
## `advance(delta)` reads the socket, applies what came (a snapshot is a
## difference against the last tick this link acknowledged), and runs the
## client's own 20-a-second beat for `before_tick` and the send. The link
## never decides a result: what the screen sees is what the server sent.
##
## Before a game the same object logs in: `connect_to`, then `register` or
## `login`, then `create_character` / `enter`; `phase` and `result` say where
## it is, and `pump()` reads the socket when no game is running.

const Wire = preload("res://sim/link/wire.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const Versions = preload("res://sim/link/versions.gd")
const ZoneInfo = preload("res://sim/link/zone_info.gd")
const MapLoader = preload("res://sim/map_loader.gd")

const MAP_DIR := "res://maps/"

## idle, connecting, hello, auth, lobby, entering, playing, closed.
var phase := "idle"
## The last answer of the server to a request: {"op", "ok", "error", ...}.
var result := {}
var characters: Array = []
var error := ""
## Why the server ended the connection, when it said.
var kicked := ""
## How many are ahead of this client in the login queue (the server was full), or -1 when it is not waiting.
var queue_ahead := -1
var queue_total := 0
## The server's refusal on grounds of version, when it said so (docs/SERVER.md
## 15): {"reason": "app" | "pack" | "wire", "app", "pack", "min_app",
## "min_pack", "wire"}; empty otherwise. `kicked` is "update" then.
var update := {}
## Whether the server takes the chat and social packets (HELLO_OK said so).
var social := false
## Whether the server takes TRADE packets (HELLO_OK said so); `trade_state` (game_link.gd) is what it last said.
var trade := false
## Whether HELLO tells the server this client reads chat packets (tests turn it off to play an old client).
var announce_social := true
## Whether HELLO asks for the v2 body section (docs/SCALE.md 15); `wire2` is what the server answered.
var want_wire2 := false
var wire2 := false
## What this client says it is; read from version.json at connect, replaceable.
var app_version := -1
var pack_version := -1
## The body id of the player, and the server's tick when the game began.
var my_id := -1

var _ws: WebSocketPeer = null
var _acc := 0.0
var _states := {}
var _state: Dictionary = {}
var _last_tick := -1
var _zones := {}
var _local := {}
var _names := {}
var _bodies := {}
var _snap = null
var _events: Array = []
var _hello_sent := false
## Bytes and packets received, for the tests and a debug line.
var recv_packets := 0
var recv_bytes := 0
var resyncs := 0
## Held back from acknowledging (tests: to see a delta against an older tick).
var hold_acks := false


func connect_to(url: String) -> bool:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = Wire.MAX_DOWN
	_ws.max_queued_packets = 4096
	phase = "connecting"
	_hello_sent = false
	error = ""
	update = {}
	if app_version < 0 or pack_version < 0:
		var v: Dictionary = Versions.read()
		app_version = int(v["app"]) if app_version < 0 else app_version
		pack_version = int(v["pack"]) if pack_version < 0 else pack_version
	if _ws.connect_to_url(url) != OK:
		phase = "closed"
		error = "cannot connect"
		return false
	return true


func close() -> void:
	if _ws != null:
		_ws.close(1000)
	phase = "closed"


func is_open() -> bool:
	return _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


# --- before a game ----------------------------------------------------------

func register(name: String, password: String, email: String) -> void:
	result = {}
	_send(Wire.REGISTER, {"name": name, "password": password, "email": email})


func login(name: String, password: String) -> void:
	result = {}
	_send(Wire.LOGIN, {"name": name, "password": password})


## Asks for a password-reset code to be mailed to the account's address.
func request_reset(name: String) -> void:
	result = {}
	_send(Wire.RESET_REQ, {"name": name})


## Sets a new password with the code from the mail.
func reset_password(name: String, code: String, password: String) -> void:
	result = {}
	_send(Wire.RESET_DO, {"name": name, "code": code, "password": password})


## Confirms a new account's email address with the code from the mail; the server answers like a login (op "confirm", characters) and
## the connection is in the lobby (docs/SERVER.md 13.12).
func confirm_account(name: String, code: String) -> void:
	result = {}
	_send(Wire.CONFIRM, {"name": name, "code": code})


## Asks for a new confirmation code (the same answer whether or not the account waits for one).
func resend_code(name: String) -> void:
	result = {}
	_send(Wire.RESEND, {"name": name})


func list_characters() -> void:
	result = {}
	_send(Wire.LIST, {})


func create_character(opts: Dictionary) -> void:
	result = {}
	_send(Wire.CREATE, opts)


func delete_character(id: String) -> void:
	result = {}
	_send(Wire.DELETE, {"id": id})


func enter(id: String) -> void:
	result = {}
	phase = "entering"
	_send(Wire.ENTER, {"id": id})


func logout() -> void:
	result = {}
	_send(Wire.LOGOUT, {})


## Reads the socket (also what `advance` does first).
func pump() -> void:
	if _ws == null:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _hello_sent:
				_hello_sent = true
				phase = "hello"
				_send(Wire.HELLO, {"v": Wire.VERSION, "app": app_version, "pack": pack_version, "social": announce_social, "wire2": want_wire2})
			while _ws.get_available_packet_count() > 0:
				_receive(_ws.get_packet())
		WebSocketPeer.STATE_CLOSED:
			if phase != "closed":
				phase = "closed"
				if error == "":
					error = "the connection closed"


func _send(type: int, payload) -> bool:
	if not is_open():
		return false
	_ws.send(Wire.pack(type, payload), WebSocketPeer.WRITE_MODE_BINARY)
	return true


func _receive(bytes: PackedByteArray) -> void:
	recv_packets += 1
	recv_bytes += bytes.size()
	var p: Dictionary = Wire.unpack(bytes)
	if not p["ok"]:
		# A server of another wire version: its refusal can still be read.
		if p.get("error") == "version":
			var q: Dictionary = Wire.peek(bytes)
			if q["ok"] and (int(q["type"]) == Wire.UPDATE_NEEDED or int(q["type"]) == Wire.KICK):
				update = {"reason": "wire", "app": 0, "pack": 0, "min_app": 0, "min_pack": 0, "wire": int(q["version"])}
				kicked = "update"
				phase = "closed"
				return
			update = {"reason": "wire", "app": 0, "pack": 0, "min_app": 0, "min_pack": 0, "wire": int(bytes[0]) if bytes.size() > 0 else 0}
			kicked = "update"
			close()
			return
		error = "bad packet from the server"
		close()
		return
	var d = p["payload"]
	match p["type"]:
		Wire.QUEUE:
			if typeof(d) == TYPE_DICTIONARY and typeof(d.get("ahead")) == TYPE_INT:
				queue_ahead = int(d["ahead"])
				queue_total = int(d.get("total", 0))
		Wire.HELLO_OK:
			queue_ahead = -1
			phase = "auth"
			social = typeof(d) == TYPE_DICTIONARY and d.get("social", false) == true
			trade = typeof(d) == TYPE_DICTIONARY and d.get("trade", false) == true
			wire2 = want_wire2 and typeof(d) == TYPE_DICTIONARY and d.get("wire2", false) == true
		Wire.RESULT:
			if typeof(d) != TYPE_DICTIONARY:
				return
			result = d
			if d.has("characters"):
				characters = d["characters"]
			match str(d.get("op", "")):
				"login", "confirm":
					if d.get("ok", false):
						phase = "lobby"
				"enter":
					if d.get("ok", false):
						my_id = int(d.get("id", -1))
						_reset_game()
						phase = "playing"
					else:
						phase = "lobby"
				"logout":
					phase = "lobby"
					_reset_game()
		Wire.ZONE:
			if typeof(d) == TYPE_DICTIONARY and typeof(d.get("name")) == TYPE_STRING:
				_zones[d["name"]] = Wire.zone_from_dict(d)
		Wire.SNAPSHOT:
			_snapshot_in(d)
		Wire.UPDATE_NEEDED:
			if typeof(d) == TYPE_DICTIONARY:
				update = d
				kicked = "update"
				phase = "closed"
		Wire.CHAT_IN:
			if typeof(d) == TYPE_DICTIONARY and typeof(d.get("text")) == TYPE_STRING and typeof(d.get("from")) == TYPE_STRING:
				_events.append({"type": "chat", "channel": str(d.get("channel", "zone")), "from": d["from"], "to": str(d.get("to", "")), "text": d["text"]})
		Wire.SOCIAL_STATE:
			if typeof(d) == TYPE_DICTIONARY and typeof(d.get("friends")) == TYPE_ARRAY and typeof(d.get("incoming")) == TYPE_ARRAY and typeof(d.get("muted")) == TYPE_ARRAY:
				social_state = d
		Wire.TRADE_STATE:
			if typeof(d) == TYPE_DICTIONARY and typeof(d.get("state")) == TYPE_STRING:
				trade_state = d
		Wire.KICK:
			kicked = str(d.get("reason", "")) if typeof(d) == TYPE_DICTIONARY else ""
			phase = "closed"


func _reset_game() -> void:
	social_state = {}
	trade_state = {}
	_states = {}
	_state = {}
	_last_tick = -1
	_bodies = {}
	_snap = null
	_events = []
	queue.clear()


func _snapshot_in(d) -> void:
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("t")) != TYPE_INT or typeof(d.get("d")) != TYPE_DICTIONARY:
		return
	var base_tick: int = int(d.get("base", -1))
	var next: Dictionary = {}
	if base_tick >= 0:
		if not _states.has(base_tick):
			# A delta against a tick this link no longer has: ask for a full one.
			resyncs += 1
			_send(Wire.ACK, {"tick": -1})
			return
		next = _states[base_tick].duplicate(true)
	if not Wire.apply_diff(next, d["d"]):
		resyncs += 1
		_send(Wire.ACK, {"tick": -1})
		return
	if wire2:
		# The bodies come as a section applied to the ones this state has (Wire2.apply).
		var bodies: Dictionary = next.get("bodies", {}) if base_tick >= 0 else {}
		if typeof(d.get("bb")) != TYPE_PACKED_BYTE_ARRAY or not Wire2.apply(d["bb"], bodies):
			resyncs += 1
			_send(Wire.ACK, {"tick": -1})
			return
		next["bodies"] = bodies
	var tick: int = int(d["t"])
	_state = next
	_states[tick] = next
	for t in _states.keys():
		if t < tick - 2 * 64:
			_states.erase(t)
	_last_tick = tick
	_snap = null
	if typeof(d.get("e")) == TYPE_ARRAY:
		_events.append_array(d["e"])
	if not hold_acks:
		_send(Wire.ACK, {"tick": tick})


# --- GameLink ---------------------------------------------------------------

## Sends the queued intents as one packet. Returns how many.
func flush() -> int:
	var n: int = queue.size()
	if n == 0:
		return 0
	var list: Array = []
	for it in queue:
		list.append([it["name"], it["args"]])
	queue.clear()
	_send(Wire.INTENTS, {"list": list})
	return n


## Reads the socket and runs the client's beat: at each 1/20 s `before_tick`
## (held keys become intents) and the send. Returns the part of a beat left.
func advance(delta: float) -> float:
	pump()
	if phase != "playing":
		return 0.0
	_acc += delta
	var dt: float = 1.0 / 20.0
	var n := 0
	while _acc >= dt and n < 5:
		if before_tick.is_valid():
			before_tick.call()
		flush()
		_acc -= dt
		n += 1
	if n == 5:
		_acc = 0.0
	return _acc


## The server's last snapshot as the screen reads it; null before the first.
func snapshot():
	if _snap != null:
		return _snap
	if _state.is_empty():
		return null
	var name: String = str(_state["zone"])
	if not _zones.has(name):
		return null
	_snap = Wire.state_to_snapshot(_state, _zones[name], _bodies)
	return _snap


## Chat on a channel ("say", "zone", "team", "whisper" to `to`). A server
## that does not know the chat packets gets the old zone-wide `say`.
func chat(channel: String, to: String, text: String) -> void:
	if social:
		_send(Wire.CHAT, {"channel": channel, "to": to, "text": text})
	else:
		say(text)


## A friends or mute operation (SOCIAL, docs/SERVER.md 18).
func social_op(op: String, name: String, extra: String = "") -> void:
	if social:
		_send(Wire.SOCIAL, {"op": op, "name": name, "reason": extra})


## A trade operation (TRADE, docs/SERVER.md 19): "ask" (`name`), "accept",
## "decline", "cancel", "offer" (`items`, `gold`), "confirm" (`rev`).
func trade_op(op: String, extra: Dictionary = {}) -> void:
	if trade:
		var d := {"op": op}
		d.merge(extra)
		_send(Wire.TRADE, d)


func take_events() -> Array:
	var out: Array = _events
	_events = []
	return out


## Every zone of the game is known: the client ships the same map files.
func has_zone(name: String) -> bool:
	return _zones.has(name) or _local_names().has(name)


## A zone's static information: what the server sent, else the map file the
## client has (the screens ask for zones the player is not in: the map).
func zone_info(name: String):
	if _zones.has(name):
		return _zones[name]
	if _local.has(name):
		return _local[name]
	if not _local_names().has(name):
		return null
	var m = MapLoader.load_file(MAP_DIR + name + ".json")
	if m == null:
		return null
	_local[name] = ZoneInfo.from_map(m)
	return _local[name]


func _local_names() -> Dictionary:
	if _names.is_empty():
		var index = JSON.parse_string(FileAccess.get_file_as_string(MAP_DIR + "world.json"))
		if typeof(index) == TYPE_DICTIONARY:
			for n in index.get("maps", []):
				_names[str(n)] = true
	return _names


# --- what a LocalLink has that a network one does not need -------------------

## The screen's frame budget and debug switch: nothing to do over a socket.
var slice_us := 0
var debug := false


func invalidate() -> void:
	_snap = null


## The world is the server's: nothing is saved or clocked from here.
func save_state(_full: bool) -> Dictionary:
	return {}


func mark_all_changed() -> void:
	pass


func set_clock(_hour: float, _weekend: bool) -> void:
	pass
