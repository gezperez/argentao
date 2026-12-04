extends RefCounted
## The wire format of the network link (docs/SERVER.md section 10), version 1.
##
## Three layers, each small and written to be replaced by the C++ engine:
##
##   1. A tagged value encoding (`encode` / `decode`): null, bool, int, float,
##      string, bytes, Vector2i, Rect2i, arrays, dictionaries and packed int
##      arrays. Nothing is ever decoded to an object, and a decode of bad
##      bytes returns an error, never a crash.
##   2. Packets (`pack` / `unpack`): one WebSocket binary message each, a
##      version byte, a type byte, then one encoded value.
##   3. Snapshots as states (`snapshot_to_state`, `state_to_snapshot`) and
##      the difference between two states (`diff` / `apply_diff`).

const Body = preload("res://sim/link/body.gd")
const ZoneInfo = preload("res://sim/link/zone_info.gd")
const Snapshot = preload("res://sim/link/snapshot.gd")

const VERSION := 1
const MAX_UP := 64 * 1024
const MAX_DOWN := 8 * 1024 * 1024
const MAX_DEPTH := 24
const MAX_ITEMS := 200000

# Up (client to server).
const HELLO := 1
const REGISTER := 2
const LOGIN := 3
const LIST := 4
const CREATE := 5
const ENTER := 6
const DELETE := 7
const INTENTS := 8
const ACK := 9
const ZONE_REQ := 10
const LOGOUT := 11
const RESET_REQ := 12
const RESET_DO := 13
## Chat (docs/SERVER.md 18): {channel, to, text}; and the social operations
## (friends, mutes, reports): {op, ...}. Only sent to a server that said
## "social" in its HELLO_OK.
const CHAT := 14
const SOCIAL := 15
## A trade operation (docs/SERVER.md 19): {op, name | items, gold | rev}.
const TRADE := 16
## Email confirmation of a new account (docs/SERVER.md 13.12): CONFIRM {name, code} confirms and logs in; RESEND {name} asks for a new code.
const CONFIRM := 17
const RESEND := 18
# Down (server to client).
const HELLO_OK := 32
const RESULT := 33
const CHARACTERS := 34
const ENTERED := 35
const ZONE := 36
const SNAPSHOT := 37
const KICK := 38
## The server will not take this client: its versions are in the payload.
const UPDATE_NEEDED := 39
## A chat line for this player: {channel, from, text, to}; and the player's
## friends, requests and mutes: {friends, incoming, muted}.
const CHAT_IN := 40
const SOCIAL_STATE := 41
## The trade as this player sees it: {state, partner, incoming, mine, theirs,
## my_ok, their_ok, rev, settle}, or {state: "closed", reason, done?}.
const TRADE_STATE := 42
## The server is full and this client waits for a place (SCALE 18.6): {ahead, total}, sent when it joins the line
## and every few seconds. Its HELLO is held until it has a place; HELLO_OK then ends the wait.
const QUEUE := 43

# Value tags.
const T_NULL := 0
const T_FALSE := 1
const T_TRUE := 2
const T_INT := 3
const T_FLOAT := 4
const T_STRING := 5
const T_ARRAY := 6
const T_DICT := 7
const T_VEC2I := 8
const T_BYTES := 9
const T_RECT2I := 10
const T_INTS := 11


# --- values -----------------------------------------------------------------

static func encode(value) -> PackedByteArray:
	var out := PackedByteArray()
	_write(out, value, 0)
	return out


## {"ok": true, "value": v} or {"ok": false}.
static func decode(bytes: PackedByteArray) -> Dictionary:
	var r := _Reader.new()
	r.bytes = bytes
	var v = _read(r, 0)
	if r.bad or r.pos != bytes.size():
		return {"ok": false}
	return {"ok": true, "value": v}


static func _varint(out: PackedByteArray, n: int) -> void:
	# Unsigned, 7 bits at a time, low first.
	while true:
		var low: int = n & 0x7F
		n = (n >> 7) & 0x01FFFFFFFFFFFFFF
		if n == 0:
			out.append(low)
			return
		out.append(low | 0x80)


static func _zig(n: int) -> int:
	return (n << 1) ^ (n >> 63)


## A value already encoded: written as it is. `Wire.raw(v)` makes one; a packet holding it is byte for byte the packet holding `v`.
class Raw:
	var bytes := PackedByteArray()


static func raw(v) -> Raw:
	var r := Raw.new()
	_write(r.bytes, v, 0)
	return r


static func _write(out: PackedByteArray, v, depth: int) -> void:
	if depth > MAX_DEPTH:
		push_error("Wire.encode: too deep")
		out.append(T_NULL)
		return
	match typeof(v):
		TYPE_NIL:
			out.append(T_NULL)
		TYPE_BOOL:
			out.append(T_TRUE if v else T_FALSE)
		TYPE_INT:
			out.append(T_INT)
			_varint(out, _zig(v))
		TYPE_FLOAT:
			out.append(T_FLOAT)
			var b := PackedByteArray()
			b.resize(8)
			b.encode_double(0, v)
			out.append_array(b)
		TYPE_STRING, TYPE_STRING_NAME:
			var s: PackedByteArray = String(v).to_utf8_buffer()
			out.append(T_STRING)
			_varint(out, s.size())
			out.append_array(s)
		TYPE_ARRAY:
			out.append(T_ARRAY)
			_varint(out, v.size())
			for x in v:
				_write(out, x, depth + 1)
		TYPE_DICTIONARY:
			out.append(T_DICT)
			_varint(out, v.size())
			for k in v:
				_write(out, k, depth + 1)
				_write(out, v[k], depth + 1)
		TYPE_VECTOR2I:
			out.append(T_VEC2I)
			_varint(out, _zig(v.x))
			_varint(out, _zig(v.y))
		TYPE_VECTOR2:
			out.append(T_VEC2I)
			_varint(out, _zig(roundi(v.x)))
			_varint(out, _zig(roundi(v.y)))
		TYPE_RECT2I:
			out.append(T_RECT2I)
			for n in [v.position.x, v.position.y, v.size.x, v.size.y]:
				_varint(out, _zig(n))
		TYPE_PACKED_BYTE_ARRAY:
			out.append(T_BYTES)
			_varint(out, v.size())
			out.append_array(v)
		TYPE_PACKED_INT32_ARRAY:
			out.append(T_INTS)
			_varint(out, v.size())
			for n in v:
				_varint(out, _zig(n))
		TYPE_OBJECT:
			if v is Raw:
				# Encoded once for every viewer that is sent it (SCALE 18.7): the same bytes `_write` would make.
				out.append_array(v.bytes)
			else:
				push_error("Wire.encode: cannot send an object")
				out.append(T_NULL)
		_:
			push_error("Wire.encode: cannot send type %d" % typeof(v))
			out.append(T_NULL)


class _Reader:
	var bytes := PackedByteArray()
	var pos := 0
	var bad := false
	var items := 0


static func _byte(r: _Reader) -> int:
	if r.pos >= r.bytes.size():
		r.bad = true
		return 0
	r.pos += 1
	return r.bytes[r.pos - 1]


static func _uvar(r: _Reader) -> int:
	var n := 0
	for i in 10:
		var b: int = _byte(r)
		if r.bad:
			return 0
		n |= (b & 0x7F) << (7 * i)
		if b & 0x80 == 0:
			return n
	r.bad = true
	return 0


static func _unzig(n: int) -> int:
	return ((n >> 1) & 0x7FFFFFFFFFFFFFFF) ^ -(n & 1)


static func _count(r: _Reader) -> int:
	var n: int = _uvar(r)
	r.items += 1 + n
	if n < 0 or n > MAX_ITEMS or r.items > MAX_ITEMS * 4 or n > r.bytes.size() - r.pos + 1:
		r.bad = true
		return 0
	return n


static func _read(r: _Reader, depth: int):
	if r.bad or depth > MAX_DEPTH:
		r.bad = true
		return null
	var tag: int = _byte(r)
	if r.bad:
		return null
	match tag:
		T_NULL:
			return null
		T_FALSE:
			return false
		T_TRUE:
			return true
		T_INT:
			return _unzig(_uvar(r))
		T_FLOAT:
			if r.pos + 8 > r.bytes.size():
				r.bad = true
				return null
			var f: float = r.bytes.decode_double(r.pos)
			r.pos += 8
			return f
		T_STRING:
			var n: int = _count(r)
			if r.bad or r.pos + n > r.bytes.size():
				r.bad = true
				return null
			var s: String = r.bytes.slice(r.pos, r.pos + n).get_string_from_utf8()
			r.pos += n
			return s
		T_ARRAY:
			var n: int = _count(r)
			var a: Array = []
			for i in n:
				a.append(_read(r, depth + 1))
				if r.bad:
					return null
			return a
		T_DICT:
			var n: int = _count(r)
			var d := {}
			for i in n:
				var k = _read(r, depth + 1)
				var x = _read(r, depth + 1)
				if r.bad or typeof(k) in [TYPE_ARRAY, TYPE_DICTIONARY, TYPE_NIL]:
					r.bad = true
					return null
				d[k] = x
			return d
		T_VEC2I:
			var x: int = _unzig(_uvar(r))
			var y: int = _unzig(_uvar(r))
			return Vector2i(x, y)
		T_RECT2I:
			var x: int = _unzig(_uvar(r))
			var y: int = _unzig(_uvar(r))
			var w: int = _unzig(_uvar(r))
			var h: int = _unzig(_uvar(r))
			return Rect2i(x, y, w, h)
		T_BYTES:
			var n: int = _count(r)
			if r.bad or r.pos + n > r.bytes.size():
				r.bad = true
				return null
			var b: PackedByteArray = r.bytes.slice(r.pos, r.pos + n)
			r.pos += n
			return b
		T_INTS:
			var n: int = _count(r)
			var a := PackedInt32Array()
			a.resize(n)
			for i in n:
				a[i] = _unzig(_uvar(r))
				if r.bad:
					return null
			return a
	r.bad = true
	return null


# --- packets ----------------------------------------------------------------

static func pack(type: int, payload = null) -> PackedByteArray:
	var out := PackedByteArray([VERSION, type])
	out.append_array(encode(payload))
	return out


## {"ok": true, "type": int, "payload": value}, or {"ok": false, "error": text}.
static func unpack(bytes: PackedByteArray, limit: int = MAX_DOWN) -> Dictionary:
	if bytes.size() < 3 or bytes.size() > limit:
		return {"ok": false, "error": "bad size"}
	if bytes[0] != VERSION:
		return {"ok": false, "error": "version"}
	var d: Dictionary = decode(bytes.slice(2))
	if not d["ok"]:
		return {"ok": false, "error": "bad value"}
	return {"ok": true, "type": bytes[1], "payload": d["value"]}


## The version byte, the type and the value of a packet of any wire version
## (the layout `[version][type][tagged value]` is the one thing that never
## changes), so a refusal can be read across versions. {"ok", "version",
## "type", "payload"}.
static func peek(bytes: PackedByteArray, limit: int = MAX_DOWN) -> Dictionary:
	if bytes.size() < 3 or bytes.size() > limit:
		return {"ok": false}
	var d: Dictionary = decode(bytes.slice(2))
	if not d["ok"]:
		return {"ok": false}
	return {"ok": true, "version": bytes[0], "type": bytes[1], "payload": d["value"]}


# --- intents ----------------------------------------------------------------

const V := "v"
const S := "s"
const I := "i"
const B := "b"
## Each intent and the kinds of its arguments.
const INTENTS_ARGS := {
	"move": [V], "attack": [], "shoot": [V], "throw_item": [S, V], "cast": [S, V], "use_item": [S],
	"gather": [], "pickup": [], "talk": [], "hide": [], "meditate": [], "ride": [],
	"buy": [S], "sell": [S], "craft": [S], "deposit": [S], "withdraw": [S],
	"deposit_gold": [I], "withdraw_gold": [I], "equip": [S], "unequip": [S],
	"set_hot": [I, S, S], "clear_hot": [I], "answer": [S], "toggle_safe_mode": [],
	"accept_invite": [], "leave_team": [], "set_team_hold": [B], "touch_priest": [V], "say": [S],
}


## Whether a received intent is one the server knows, with the right kinds
## of arguments in a sane range. What fails is dropped, not an error.
static func valid_intent(name, args) -> bool:
	if typeof(name) != TYPE_STRING or not INTENTS_ARGS.has(name) or typeof(args) != TYPE_ARRAY:
		return false
	var kinds: Array = INTENTS_ARGS[name]
	if args.size() != kinds.size():
		return false
	for i in kinds.size():
		var a = args[i]
		match kinds[i]:
			V:
				if typeof(a) != TYPE_VECTOR2I or absi(a.x) > 10000 or absi(a.y) > 10000:
					return false
				# One step along one axis: no diagonals, no standing still.
				if name == "move" and absi(a.x) + absi(a.y) != 1:
					return false
			S:
				if typeof(a) != TYPE_STRING or a.length() > (200 if name == "say" else 64):
					return false
			I:
				if typeof(a) != TYPE_INT or a < 0 or a > 1000000000:
					return false
				if name in ["set_hot", "clear_hot"] and a > 20:
					return false
			B:
				if typeof(a) != TYPE_BOOL:
					return false
	return true


# --- objects as sparse dictionaries ------------------------------------------

static var _fields := {}
static var _defaults := {}


static func _learn(script: Script) -> void:
	if _fields.has(script):
		return
	var names: Array = []
	var proto = script.new()
	var defaults := {}
	for p in script.get_script_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not str(p["name"]).begins_with("_"):
			names.append(p["name"])
			defaults[p["name"]] = proto.get(p["name"])
	_fields[script] = names
	_defaults[script] = defaults


## The fields of `obj` that differ from a new one of the same script.
static func to_sparse(obj, script: Script) -> Dictionary:
	_learn(script)
	var d := {}
	var defaults: Dictionary = _defaults[script]
	for f in _fields[script]:
		var v = obj.get(f)
		if typeof(v) == TYPE_OBJECT:
			continue
		if v != defaults[f]:
			d[f] = v.duplicate(true) if typeof(v) in [TYPE_DICTIONARY, TYPE_ARRAY] else v
	return d


## A new object of `script` with the fields in `sparse` set; unknown
## names are ignored and a field of the wrong type is left as it was.
static func from_sparse(sparse: Dictionary, script: Script):
	_learn(script)
	var obj = script.new()
	var defaults: Dictionary = _defaults[script]
	for f in sparse:
		if defaults.has(f) and typeof(sparse[f]) == typeof(defaults[f]):
			obj.set(f, sparse[f])
		elif defaults.has(f) and typeof(defaults[f]) == TYPE_FLOAT and typeof(sparse[f]) == TYPE_INT:
			obj.set(f, float(sparse[f]))
	return obj


# --- snapshots as states ----------------------------------------------------

## A snapshot as a dictionary of plain values: what is sent, and what a
## delta is worked out against. Bodies are sparse. Copies: a snapshot's
## containers are live in process.
static func snapshot_to_state(s) -> Dictionary:
	var bodies := {}
	for id in s.bodies:
		bodies[id] = to_sparse(s.bodies[id], Body)
	for id in s.other_sparse:
		bodies[id] = s.other_sparse[id]
	return {
		"tick": s.tick, "zone": s.zone.name, "me": s.me.id, "bodies": bodies,
		"ground": s.ground if s.frozen else s.ground.duplicate(true), "question": s.question.duplicate(true), "facing": s.facing.duplicate(true),
		"spells": s.spells.duplicate(), "shop": s.shop.duplicate(true), "quest_progress": s.quest_progress.duplicate(),
		"tracked": s.tracked.duplicate(true), "guide_tile": s.guide_tile, "invite": s.invite.duplicate(),
		"team": s.team.duplicate(true), "world_event": s.world_event.duplicate(true),
		"marked_ground": s.marked_ground if s.frozen else s.marked_ground.duplicate(true), "visited": s.visited.duplicate(),
		"explored": s.explored.duplicate(), "start_zone": s.start_zone,
	}


## The other way. `zone` is the ZoneInfo of the state's zone.
static func state_to_snapshot(state: Dictionary, zone, body_cache: Dictionary = {}):
	var s := Snapshot.new()
	s.tick = int(state["tick"])
	s.zone = zone
	for id in state["bodies"]:
		var sparse: Dictionary = state["bodies"][id]
		var b = body_cache.get(id)
		if b == null or body_cache.get(-id - 1) != sparse:
			b = from_sparse(sparse, Body)
			body_cache[id] = b
			body_cache[-id - 1] = sparse
		s.bodies[id] = b
	s.me = s.bodies.get(int(state["me"]))
	s.ground = state["ground"]
	s.question = state["question"]
	s.facing = state["facing"]
	s.spells = state["spells"]
	s.shop = state["shop"]
	s.quest_progress = state["quest_progress"]
	s.tracked = state["tracked"]
	s.guide_tile = state["guide_tile"]
	s.invite = state["invite"]
	s.team = state["team"]
	s.world_event = state["world_event"]
	s.marked_ground = state["marked_ground"]
	s.visited = state["visited"]
	s.explored = state["explored"]
	s.start_zone = str(state["start_zone"])
	return s


static func zone_to_dict(z) -> Dictionary:
	var d: Dictionary = to_sparse(z, ZoneInfo)
	d["name"] = z.name
	return d


static func zone_from_dict(d: Dictionary):
	return from_sparse(d, ZoneInfo)


# --- differences ------------------------------------------------------------

## What changes `old` into `new`: {"s": set, "p": patches of dictionaries,
## "r": removed keys, "b": changed bytes of byte arrays}. Empty when equal.
##
## With `share`, a dictionary or array in `new` that equals the one in `old`
## is replaced by `old`'s own object, so a history of states keeps one copy
## of everything that did not change (nobody mutates a state once made).
static func diff(old: Dictionary, new: Dictionary, share: bool = false) -> Dictionary:
	var set_ := {}
	var patch := {}
	var bytes := {}
	var removed: Array = []
	for k in new:
		if not old.has(k):
			set_[k] = new[k]
			continue
		var a = old[k]
		var b = new[k]
		if typeof(a) == typeof(b) and a == b:
			if share and (typeof(a) == TYPE_DICTIONARY or typeof(a) == TYPE_ARRAY):
				new[k] = a
			continue
		if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
			patch[k] = diff(a, b, share)
		elif typeof(a) == TYPE_PACKED_BYTE_ARRAY and typeof(b) == TYPE_PACKED_BYTE_ARRAY and a.size() == b.size():
			var changes: Array = []
			for i in a.size():
				if a[i] != b[i]:
					changes.append(i)
					changes.append(b[i])
			if changes.size() * 4 < a.size():
				bytes[k] = changes
			else:
				set_[k] = b
		else:
			set_[k] = b
	for k in old:
		if not new.has(k):
			removed.append(k)
	var out := {}
	if not set_.is_empty():
		out["s"] = set_
	if not patch.is_empty():
		out["p"] = patch
	if not bytes.is_empty():
		out["b"] = bytes
	if not removed.is_empty():
		out["r"] = removed
	return out


## `state` changed in place by `d`, which must have been made against the
## same base. False when it does not fit (a key to patch is missing): the
## caller asks for a full state.
static func apply_diff(state: Dictionary, d: Dictionary) -> bool:
	for k in d.get("r", []):
		state.erase(k)
	for k in d.get("s", {}):
		state[k] = d["s"][k]
	for k in d.get("p", {}):
		if typeof(state.get(k)) != TYPE_DICTIONARY or typeof(d["p"][k]) != TYPE_DICTIONARY:
			return false
		var sub: Dictionary = state[k].duplicate()
		if not apply_diff(sub, d["p"][k]):
			return false
		state[k] = sub
	for k in d.get("b", {}):
		if typeof(state.get(k)) != TYPE_PACKED_BYTE_ARRAY:
			return false
		var arr: PackedByteArray = state[k]
		var ch: Array = d["b"][k]
		if ch.size() % 2 != 0:
			return false
		for i in range(0, ch.size(), 2):
			if typeof(ch[i]) != TYPE_INT or ch[i] < 0 or ch[i] >= arr.size():
				return false
			arr[ch[i]] = int(ch[i + 1])
		state[k] = arr
	return true
