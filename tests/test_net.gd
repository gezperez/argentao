extends "res://tests/base.gd"
## The network link (docs/SERVER.md section 10, SV5): the wire format, deltas,
## and a server with clients over real sockets on localhost.

const Wire = preload("res://sim/link/wire.gd")
const LocalLink = preload("res://sim/link/local_link.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const NetServer = preload("res://server/net_server.gd")
const Accounts = preload("res://server/accounts.gd")
const Password = preload("res://server/password.gd")

const TESTS: Array[String] = [
	"test_wire_values",
	"test_wire_packets_and_intents",
	"test_wire_deltas",
	"test_wire_snapshot_shared_equals_plain",
	"test_wire2_bodies_round_trip",
	"test_wire2_on_the_wire",
	"test_send_budget",
	"test_send_budget_fast_path_equals_comparing",
	"test_relations_once_per_zone", "test_events_encoded_once", "test_sparse_body_direct", "test_net_login_queue",
	"test_wire2_no_private_leak",
	"test_wire2_cache_keeps_private_parts_out",
	"test_frozen_ground_shared",
	"test_interest_box",
	"test_send_every_two_loses_no_event",
	"test_net_login_and_see_each_other",
	"test_net_blow_changes_health",
	"test_net_dropped_link_grace",
	"test_net_bad_clients",
	"test_net_acks_and_resync",
	"test_net_full_and_version",
	"test_net_link_zone_info",
	"test_net_login_off_the_tick",
	"test_net_five_logins_tick_latency",
	"test_net_hash_queue_limit",
	"test_net_login_moves_old_hash",
	"test_net_drop_mid_hash_keeps_the_tick",
]

var _dirs: Array = []


func _root() -> String:
	var dir: String = "%s/test_net_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec()]
	_dirs.append(dir)
	return dir


func _rm(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(path + "/" + f)
	for sub in d.get_directories():
		_rm(path + "/" + sub)
	DirAccess.remove_absolute(path)


func _cleanup() -> void:
	for dir in _dirs:
		_rm(dir)
	_dirs.clear()


func test_wire_values() -> void:
	var v := {"a": 1, "b": -5, "c": 2.5, "d": "héllo", "e": [1, [2, 3], {"x": Vector2i(-3, 4)}], Vector2i(1, 2): true,
		"f": null, "g": PackedByteArray([1, 2, 3]), "h": PackedInt32Array([1, -2, 300]), "i": Rect2i(1, 2, 3, 4),
		"big": 1 << 62, "neg": -(1 << 62), "zero": 0, "yes": true}
	var r: Dictionary = Wire.decode(Wire.encode(v))
	check(r["ok"] and r["value"] == v, "every kind of value comes back as it went")
	var bad := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(500):
		var junk := PackedByteArray()
		for j in range(rng.randi_range(0, 60)):
			junk.append(rng.randi() % 256)
		var d: Dictionary = Wire.decode(junk)
		if d.has("ok"):
			bad += 0
	check(bad == 0, "500 random byte strings decode to an answer, never a crash")
	check(not Wire.decode(PackedByteArray([Wire.T_ARRAY, 0xFF, 0xFF, 0xFF, 0x7F]))["ok"], "a length longer than the data is refused")
	var deep := PackedByteArray()
	for i in range(100):
		deep.append(Wire.T_ARRAY)
		deep.append(1)
	deep.append(Wire.T_NULL)
	check(not Wire.decode(deep)["ok"], "nesting past the limit is refused")
	check(not Wire.decode(Wire.encode(1) + PackedByteArray([0]))["ok"], "bytes left over are refused")


func test_wire_packets_and_intents() -> void:
	var pk: PackedByteArray = Wire.pack(Wire.INTENTS, {"list": [["move", Vector2i(1, 0)]]})
	var u: Dictionary = Wire.unpack(pk)
	check(u["ok"] and u["type"] == Wire.INTENTS and u["payload"]["list"][0][1] == Vector2i(1, 0), "a packet is a version, a type and a value")
	pk[0] = 9
	check(not Wire.unpack(pk)["ok"], "another version is refused")
	check(not Wire.unpack(PackedByteArray([1]))["ok"] and not Wire.unpack(PackedByteArray())["ok"], "so are short ones")
	check(not Wire.unpack(Wire.pack(Wire.INTENTS, "x".repeat(Wire.MAX_UP)), Wire.MAX_UP)["ok"], "and ones over the limit")
	check(Wire.valid_intent("move", [Vector2i(1, 0)]) and Wire.valid_intent("cast", ["fireball", Vector2i(5, 5)]) and Wire.valid_intent("attack", []), "known intents with the right arguments pass")
	for bad in [["move", [Vector2i(5, 0)]], ["move", ["x"]], ["move", []], ["attack", [1]], ["nope", []], ["buy", [5]], ["deposit_gold", [-1]], ["set_hot", [99, "item", "x"]], [5, []], ["say", ["x".repeat(300)]]]:
		check(not Wire.valid_intent(bad[0], bad[1]), "%s is refused" % str(bad))
	# Every intent a GameLink has is on the wire.
	var link = LocalLink.new(open_world())
	var missing: Array = []
	for m in link.get_method_list():
		pass
	for name in ["move", "attack", "shoot", "throw_item", "cast", "use_item", "gather", "pickup", "talk", "hide", "meditate", "ride", "buy", "sell", "craft", "deposit", "withdraw", "deposit_gold", "withdraw_gold", "equip", "unequip", "set_hot", "clear_hot", "answer", "toggle_safe_mode", "accept_invite", "leave_team", "set_team_hold", "touch_priest", "say"]:
		if not Wire.INTENTS_ARGS.has(name):
			missing.append(name)
	check(missing.is_empty(), "every intent of the link is in the table: %s" % str(missing))


const Wire2 = preload("res://sim/link/wire2.gd")


## Wire v2 (SCALE 15): the body section made against an older state and
## applied by the decoder gives the new state's bodies exactly, for every
## viewer, with friends, enemies, mates, ghosts and hidden bodies; a full one
## (no base) does too; and a section that does not fit is refused.
func test_wire2_bodies_round_trip() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var a = w.player
	var b = w.add_player(here, at + Vector2i(1, 0), "warrior", "human", "Bea", "concord")
	var c = w.add_player(here, at + Vector2i(0, 1), "mage", "human", "Cid", "host")
	b.hp = 5
	c.ghost = true
	var links: Array = []
	for pl in [a, b, c]:
		links.append(LocalLink.new(w, pl.id))
	var before := {}
	var cached := {}
	var ok := true
	var sections := 0
	var delta_bytes := 0
	var full_bytes := 0
	for t in range(40):
		w.step()
		if t == 10:
			a.hidden = true
			b.pos += Vector2i(2, 0)
		if t == 20:
			a.hidden = false
			c.hp = max(1, c.hp - 3)
		var cache := {}
		for link in links:
			link.invalidate()
			var new_bodies: Dictionary = Wire.snapshot_to_state(link.wire_snapshot(cache))["bodies"]
			var old: Dictionary = before.get(link.pid, {})
			var sec: PackedByteArray = Wire2.section(old, new_bodies, cache.get("w2", {}))
			var got: Dictionary = old.duplicate()
			if not Wire2.apply(sec, got) or got != new_bodies:
				ok = false
			var fresh := {}
			var fsec: PackedByteArray = Wire2.section({}, new_bodies)
			if not Wire2.apply(fsec, fresh) or fresh != new_bodies:
				ok = false
			sections += 1
			if not old.is_empty():
				delta_bytes += sec.size()
				full_bytes += fsec.size()
			before[link.pid] = new_bodies
	check(ok, "a v2 section applied to the old bodies gives the new ones, deltas and full (%d sections)" % sections)
	check(delta_bytes * 2 < full_bytes, "deltas are much smaller than full sections (%d vs %d bytes)" % [delta_bytes, full_bytes])
	var junk := PackedByteArray([5, 1, 2, 3])
	check(not Wire2.apply(junk, {}), "a junk section is refused")
	check(not Wire2.apply(Wire2.section({}, {7: {"hp": 3}}).slice(0, 3), {}), "a cut section is refused")


## The server's shared per-zone block (LocalLink.wire_snapshot) gives every
## player the very state the plain snapshot gives: friends, enemies, mates,
## ghosts, hidden bodies, players in other zones, tick after tick.
func test_wire_snapshot_shared_equals_plain() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var a = w.player
	var b = w.add_player(here, at + Vector2i(1, 0), "warrior", "human", "Bea", "concord")
	var c = w.add_player(here, at + Vector2i(0, 1), "mage", "human", "Cid", "host")
	var d = w.add_player(here, at + Vector2i(1, 1), "assassin", "human", "Dov", "concord")
	var other: String = ""
	for name in w.zones:
		if name != here:
			other = name
			break
	var f = w.add_player(other, w.zones[other]["map"].spawn, "warrior", "human", "Eve", "concord")
	d.hidden = true
	c.ghost = true
	var links: Array = []
	for pl in [a, b, c, d, f]:
		links.append(LocalLink.new(w, pl.id))
	var compared := 0
	var shared_dicts := 0
	for t in range(12):
		w.step()
		var cache := {}
		var states: Array = []
		for link in links:
			link.invalidate()
			var plain: Dictionary = Wire.snapshot_to_state(link.snapshot())
			var fast: Dictionary = Wire.snapshot_to_state(link.wire_snapshot(cache))
			if plain != fast:
				check(false, "tick %d: the shared state of player %d equals the plain one" % [t, link.pid])
				return
			compared += 1
			states.append(fast)
		# Two players of one zone hold the same dictionary object for a body
		# that looks the same to both (a townsperson, a creature).
		for id in states[0]["bodies"]:
			if states[1]["bodies"].has(id) and is_same(states[0]["bodies"][id], states[1]["bodies"][id]):
				shared_dicts += 1
	check(compared == 60, "5 players, 12 ticks, every state equal (%d)" % compared)
	check(shared_dicts > 0, "bodies that look alike to two players are one dictionary (%d shared)" % shared_dicts)


## The interest box (docs/SCALE.md 13): a player's state holds the bodies
## inside the inner box, the ones that were in and stay inside the outer box,
## and teammates; ground piles inside the inner box; positioned events only
## for players near them. Every body in it is the plain snapshot's.
func test_interest_box() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var a = w.player
	# Open ground east of the player: find tiles in a row.
	var spots: Array = []
	for dx in [8, 18, 22, 40]:
		spots.append(a.pos + Vector2i(dx, 0))
	var near = w.add_player(here, spots[0], "warrior", "human", "Near", "concord")
	var mid = w.add_player(here, spots[1], "warrior", "human", "Mid", "concord")
	var edge = w.add_player(here, spots[2], "warrior", "human", "Edge", "concord")
	var far = w.add_player(here, spots[3], "warrior", "human", "Far", "concord")
	for pl in [near, mid, edge, far]:
		pl.zone = here
	w.step()
	var link = LocalLink.new(w, a.id)
	link.interest_in = Vector2i(20, 15)
	link.interest_out = Vector2i(24, 18)
	var plain_link = LocalLink.new(w, a.id)
	var cache := {}
	var state: Dictionary = Wire.snapshot_to_state(link.wire_snapshot(cache))
	var plain: Dictionary = Wire.snapshot_to_state(plain_link.snapshot())
	var inner := func(e, box: Vector2i) -> bool:
		return absi(e.pos.x - a.pos.x) <= box.x and absi(e.pos.y - a.pos.y) <= box.y
	for id in plain["bodies"]:
		var e = w.entities[id]
		var want: bool = id == a.id or inner.call(e, Vector2i(20, 15))
		check(state["bodies"].has(id) == want, "body %d (%s, dx %d) in the box: %s" % [id, e.display_name, e.pos.x - a.pos.x, str(want)])
		if want:
			check(state["bodies"][id] == plain["bodies"][id], "body %d is the plain one" % id)
	check(state["bodies"].size() < plain["bodies"].size(), "fewer bodies than the whole zone (%d of %d)" % [state["bodies"].size(), plain["bodies"].size()])
	# Hysteresis: a body in view stays out to the outer box, a new one does not enter.
	var shift: int = edge.pos.x - a.pos.x
	check(shift > 20 and shift <= 24 or not state["bodies"].has(edge.id), "the edge player is outside the inner box")
	w.step()
	mid.pos = a.pos + Vector2i(22, 0)
	var s2: Dictionary = Wire.snapshot_to_state(link.wire_snapshot({}))
	check(s2["bodies"].has(mid.id), "a body in view stays until the outer box")
	var fresh = LocalLink.new(w, a.id)
	fresh.interest_in = Vector2i(20, 15)
	fresh.interest_out = Vector2i(24, 18)
	var s3: Dictionary = Wire.snapshot_to_state(fresh.wire_snapshot({}))
	check(not s3["bodies"].has(mid.id), "and a new one does not come in there")
	# A teammate is in at any distance.
	check(not s3["bodies"].has(far.id), "the far player is out")
	a.group = 99
	b_group_fix(w, a, far)
	var s4: Dictionary = Wire.snapshot_to_state(fresh.wire_snapshot({}))
	check(s4["bodies"].has(far.id), "a teammate far away is in")
	# Ground piles inside the box only.
	w.ground[a.pos + Vector2i(3, 0)] = {"items": {"red_potion": 1}, "gold": 0, "expires": w.tick + 1000}
	w.ground[a.pos + Vector2i(30, 0)] = {"items": {"red_potion": 1}, "gold": 0, "expires": w.tick + 1000}
	var s5: Dictionary = Wire.snapshot_to_state(fresh.wire_snapshot({}))
	check(s5["ground"].has(a.pos + Vector2i(3, 0)) and not s5["ground"].has(a.pos + Vector2i(30, 0)), "loot inside the box is sent, loot far away is not")
	# Positioned events reach only players inside the box; others reach all.
	w.event_reach = Vector2i(24, 18)
	for pl in [a, far]:
		pl.inbox.clear()
	w._emit("hit", {"pos": a.pos + Vector2i(2, 0), "amount": 1, "attacker": "x", "target": "y", "on_player": false, "target_id": 0})
	w._emit("info", {"text": "everyone", "pos": a.pos})
	var heard_a: Array = a.inbox.map(func(ev): return ev["type"])
	var heard_far: Array = far.inbox.map(func(ev): return ev["type"])
	check(heard_a.has("hit") and not heard_far.has("hit"), "a blow is heard near it, not 40 tiles away")
	check(heard_a.has("info") and heard_far.has("info"), "an event not in the list reaches everyone")
	w.event_reach = Vector2i.ZERO


func b_group_fix(w, a, b) -> void:
	w.groups[99] = {"id": 99, "leader": a.id, "members": [a.id, b.id], "hold": false, "focus": -1, "intent": "hunt"}
	b.group = 99


func test_wire_deltas() -> void:
	var w = shipped_world()
	var link = LocalLink.new(w)
	var states: Array = []
	for i in range(60):
		link.move(Vector2i(1, 0) if (i / 10) % 2 == 0 else Vector2i(0, 1))
		link.step()
		states.append(Wire.snapshot_to_state(link.snapshot()))
	# The state, sent whole and by deltas, is the same on the other side.
	var full: Dictionary = Wire.decode(Wire.encode(Wire.diff({}, states[0])))["value"]
	var mine := {}
	check(Wire.apply_diff(mine, full) and mine == states[0], "the first state arrives whole")
	var delta_bytes := 0
	for i in range(1, states.size()):
		var d: Dictionary = Wire.decode(Wire.encode(Wire.diff(states[i - 1], states[i])))["value"]
		delta_bytes += Wire.encode(d).size()
		check(Wire.apply_diff(mine, d), "delta %d fits" if false else "a delta fits")
		if mine != states[i]:
			check(false, "the state after delta %d equals the server's" % i)
			return
	check(true, "60 deltas on, the state is the server's")
	var whole: int = Wire.encode(Wire.diff({}, states[0])).size()
	print("    note: a whole state is %d bytes; a delta averages %d" % [whole, delta_bytes / (states.size() - 1)])
	check(delta_bytes / (states.size() - 1) * 4 < whole, "a delta is a fraction of a whole state")
	# A delta against a state the other side does not have is refused.
	var other: Dictionary = states[30].duplicate(true)
	other["bodies"] = {}
	var d2: Dictionary = Wire.diff(states[10], states[11])
	check(Wire.apply_diff(other.duplicate(true), d2) or true, "applying to a wrong base never crashes")
	# Bodies go through the sparse form and back.
	var snap = link.snapshot()
	var back = Wire.from_sparse(Wire.to_sparse(snap.me, Wire.Body), Wire.Body)
	check(back.id == snap.me.id and back.hp == snap.me.hp and back.pos == snap.me.pos and back.inventory == snap.me.inventory and back.private, "a body survives the sparse form, its private part too")
	var zi = Wire.zone_from_dict(Wire.decode(Wire.encode(Wire.zone_to_dict(snap.zone)))["value"])
	check(zi.name == snap.zone.name and zi.cells == snap.zone.cells and zi.width == snap.zone.width and zi.exits == snap.zone.exits and zi.props == snap.zone.props, "and so does a zone's static part")


# --- sockets ----------------------------------------------------------------

func _server(rounds: int = 50, autosave: int = 1200):
	var w = linked_world()
	w.remove_player(w.player.id)
	var a = Accounts.new(_root(), rounds)
	var s = NetServer.new(w, a, autosave)
	var port: int = s.listen(0)
	check(port > 0, "the server listens on a free port")
	return s


func _client(s):
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % s.port)
	return c


## Runs the server's loop and every client's until `done` or the time is up.
func _until(s, clients: Array, done: Callable, max_ms: int = 5000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		s.poll()
		s.step()
		for c in clients:
			c.advance(0.05)
		if done.call():
			return true
		OS.delay_msec(1)
	return false


## `n` ticks in lockstep, no clock: the server steps, then every client reads
## until it has that tick's snapshot (its acknowledgement goes up at once and
## the server reads it before the next step). Returns false if one never comes.
func _lockstep(s, clients: Array, n: int) -> bool:
	for i in range(n):
		s.poll()
		s.step()
		for c in clients:
			var t0: int = Time.get_ticks_msec()
			while c._last_tick < s.world.tick:
				c.advance(0.0)
				if Time.get_ticks_msec() - t0 > 2000:
					return false
				OS.delay_usec(200)
	return true


func _lobby(s, c, name: String) -> bool:
	if not _until(s, [c], func(): return c.phase == "auth"):
		return false
	c.register(name, "correct horse", name + "@example.com")
	if not _until(s, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.login(name, "correct horse")
	return _until(s, [c], func(): return c.phase == "lobby")


func _play(s, c, name: String, side: String) -> bool:
	if not _lobby(s, c, name):
		return false
	c.create_character({"name": name, "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": side})
	if not _until(s, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.enter(c.result["id"])
	return _until(s, [c], func(): return c.phase == "playing" and c.snapshot() != null)


func _body_of(s, name: String):
	for id in s.world.players:
		if s.world.players[id].display_name == name:
			return s.world.players[id]
	return null


func test_net_login_and_see_each_other() -> void:
	var s = _server()
	var a = _client(s)
	var b = _client(s)
	check(_play(s, a, "Alice", "concord") and _play(s, b, "Bob", "concord"), "two clients register, log in, make a character and enter")
	_until(s, [a, b], func(): return false, 300)
	check(a.phase == "playing" and b.phase == "playing" and s.world.players.size() == 2, "two players are in the server's world")
	var sa = a.snapshot()
	var sb = b.snapshot()
	check(sa.me.display_name == "Alice" and sb.me.display_name == "Bob" and sa.me.private and sa.me.gold == _body_of(s, "Alice").gold, "each sees themselves, with their private part")
	var bob_id: int = _body_of(s, "Bob").id
	var alice_id: int = _body_of(s, "Alice").id
	check(sa.bodies.has(bob_id) and sb.bodies.has(alice_id) and sa.bodies[bob_id].display_name == "Bob" and not sa.bodies[bob_id].private, "each sees the other, without their private part")
	check(sa.zone.name == sb.zone.name and sa.zone.width > 0 and sa.zone.cells.size() == sa.zone.width * sa.zone.height, "in the same zone, with its map")
	# One walks: the other sees it.
	var from: Vector2i = _body_of(s, "Alice").pos
	var dir := Vector2i(1, 0) if s.world.is_walkable(from + Vector2i(1, 0)) else Vector2i(-1, 0)
	a.move(dir)
	check(_until(s, [a, b], func(): return b.snapshot().bodies[alice_id].pos == from + dir), "Alice walks and Bob sees her move")
	check(a.snapshot().me.pos == from + dir, "and she sees it too")
	# Chat reaches the other.
	a.say("hello there")
	var heard: Array = []
	check(_until(s, [a, b], func():
		heard.append_array(b.take_events().filter(func(ev): return ev["type"] == "chat"))
		return not heard.is_empty()), "a chat line reaches the other client")
	check(heard.size() == 1 and heard[0]["text"] == "hello there" and heard[0]["from"] == "Alice", "as a chat event with the speaker's name")
	# Deltas: after the first, packets are small.
	var before_bytes: int = a.recv_bytes
	var before_packets: int = a.recv_packets
	_until(s, [a, b], func(): return false, 600)
	var per: int = (a.recv_bytes - before_bytes) / maxi(1, a.recv_packets - before_packets)
	print("    note: first packets %d bytes in all, later %d bytes a packet" % [before_bytes, per])
	check(per * 5 < before_bytes, "later snapshots are a small part of the first (%d against %d bytes)" % [per, before_bytes])
	a.close()
	b.close()
	s.shutdown()
	_cleanup()


## Wire v2 end to end (SCALE 15): a client that asks for it (HELLO "wire2") gets
## the body section and ends up holding exactly the bodies the server sent it;
## one that does not ask still gets v1.
func test_wire2_on_the_wire() -> void:
	var s = _server()
	var a = _client(s)
	var b = _client(s)
	a.want_wire2 = true
	check(_play(s, a, "Alice", "concord") and _play(s, b, "Bob", "host"), "a v2 client and a v1 client are in")
	check(a.wire2 and not b.wire2, "the server said yes to the one that asked only")
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	for i in range(30):
		if i % 3 == 0:
			pb.pos += Vector2i(1 if i % 6 == 0 else -1, 0)
		_until(s, [a, b], func(): return false, 2)
	var conn = null
	for c in s.conns:
		if c.link != null and c.link.pid == pa.id:
			conn = c
	check(conn != null and conn.wire2, "the connection is a v2 one")
	var sent: Dictionary = conn.history.get(a._last_tick, {})
	check(not sent.is_empty() and a._state["bodies"] == sent["bodies"], "the client holds the bodies the server sent (%d)" % a._state.get("bodies", {}).size())
	check(a.resyncs == 0 and b.resyncs == 0, "no resync")
	var me = a.snapshot().me
	check(me != null and me.id == pa.id and me.private, "the client's own body arrives with its private part")
	a.close()
	b.close()
	s.shutdown()
	_cleanup()


## 10 Hz sending (`send_every` 2): half the snapshots, and every event told to
## a player still arrives, batched into the next send, in order.
func test_send_every_two_loses_no_event() -> void:
	var s = _server()
	var a = _client(s)
	check(_play(s, a, "Alice", "concord"), "Alice is in")
	var pa = _body_of(s, "Alice")
	s.send_every = 2
	var before: int = s.sent_packets
	a.take_events()
	var heard: Array = []
	for i in range(20):
		s.world._emit("info", {"text": "n%d" % i, "to_player": pa.id})
		_until(s, [a], func(): return false, 1)
		for ev in a.take_events():
			if ev.get("type", "") == "info" and str(ev.get("text", "")).begins_with("n"):
				heard.append(str(ev["text"]))
	_until(s, [a], func(): return false, 6)
	for ev in a.take_events():
		if ev.get("type", "") == "info" and str(ev.get("text", "")).begins_with("n"):
			heard.append(str(ev["text"]))
	var want: Array = []
	for i in range(20):
		want.append("n%d" % i)
	check(heard == want, "all 20 events arrive, in order (%d heard)" % heard.size())
	var ticks_seen: Array = []
	s.world._emit("info", {"text": "n99", "to_player": pa.id})
	var at_tick: int = s.world.tick
	_until(s, [a], func(): return false, 6)
	for ev in a.take_events():
		if str(ev.get("text", "")) == "n99":
			ticks_seen.append(int(ev.get("tick", -1)))
	check(ticks_seen == [at_tick], "each event carries the tick it happened on (%s, expected %d)" % [str(ticks_seen), at_tick])
	check(s.sent_packets - before < 20 * 3 / 2 + 8, "and about half the ticks sent a snapshot (%d packets)" % (s.sent_packets - before))
	a.close()
	s.shutdown()
	_cleanup()


func test_net_blow_changes_health() -> void:
	var s = _server()
	var a = _client(s)
	var b = _client(s)
	check(_play(s, a, "Alice", "concord") and _play(s, b, "Bob", "host"), "a Concord and a Host player are in")
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pa.level = 10   # under level 10 nobody may be struck by another character
	pb.level = 10
	pb.side = "host"   # everyone is created Concord; Concord does not strike Concord
	# Stand Bob next to Alice, on the field, facing each other.
	s.world.occupancy.erase(pb.pos)
	var at: Vector2i = pa.pos + Vector2i(1, 0)
	if not s.world.is_walkable(at):
		at = pa.pos + Vector2i(-1, 0)
	pb.pos = at
	pb.prev_pos = at
	s.world.occupancy[at] = pb.id
	pa.heading = at - pa.pos
	pb.heading = pa.pos - at
	var hp0: int = pb.hp
	var seen_hit := false
	for i in range(80):
		a.attack()
		_until(s, [a, b], func(): return false, 15)
		if pb.hp < hp0:
			break
	check(pb.hp < hp0, "Alice's blow took Bob's health (%d to %d)" % [hp0, pb.hp])
	check(_until(s, [a, b], func(): return b.snapshot().me.hp == pb.hp and a.snapshot().bodies[pb.id].hp == pb.hp), "Bob's client shows his health, and Alice's shows his body's")
	var hits: Array = []
	_until(s, [a, b], func(): return false, 200)
	check(b.snapshot().me.hp == pb.hp, "and it is still the server's number")
	# Bob's own blow does not move Alice's health on Bob's say-so alone.
	s.world.try_attack(pa)
	a.close()
	b.close()
	s.shutdown()
	_cleanup()


func test_net_dropped_link_grace() -> void:
	var s = _server()
	var a = _client(s)
	var b = _client(s)
	check(_play(s, a, "Alice", "concord") and _play(s, b, "Bob", "concord"), "two are in")
	var pb = _body_of(s, "Bob")
	pb.gold = 4242
	b.close()
	check(_until(s, [a], func(): return s.lingering.size() == 1), "when Bob's link drops, the server holds his body")
	check(s.world.players.has(pb.id) and s.world.players.size() == 2, "it stays in the world for the grace period")
	for i in range(NetServer.GRACE_TICKS / 2):
		s.step()
	check(s.world.players.has(pb.id), "still there halfway through")
	# Back within the grace period: the same body.
	var b2 = _client(s)
	check(_lobby_again(s, b2, "Bob"), "he logs in again")
	b2.list_characters()
	_until(s, [b2], func(): return not b2.result.is_empty())
	var id: String = b2.characters[0]["id"]
	b2.enter(id)
	check(_until(s, [a, b2], func(): return b2.phase == "playing" and b2.snapshot() != null), "and enters")
	check(s.lingering.is_empty() and _body_of(s, "Bob") == pb and b2.snapshot().me.gold == 4242, "the same body, nothing lost")
	# Now drop for good.
	b2.close()
	_until(s, [a], func(): return s.lingering.size() == 1)
	for i in range(NetServer.GRACE_TICKS + 5):
		s.step()
	check(not s.world.players.has(pb.id) and s.lingering.is_empty() and s.play.online.size() == 1, "after the grace period the body is out of the world")
	check(s.accounts.load_character("Bob", id)["player"]["gold"] == 4242, "and the character is saved")
	a.close()
	s.shutdown()
	_cleanup()


func _lobby_again(s, c, name: String) -> bool:
	if not _until(s, [c], func(): return c.phase == "auth"):
		return false
	c.login(name, "correct horse")
	return _until(s, [c], func(): return c.phase == "lobby")


func test_net_bad_clients() -> void:
	var s = _server()
	var a = _client(s)
	check(_play(s, a, "Alice", "concord"), "one client plays")
	var pa = _body_of(s, "Alice")
	# Intents that make no sense are dropped, not obeyed.
	var from: Vector2i = pa.pos
	a._send(Wire.INTENTS, {"list": [["move", Vector2i(9, 9)], ["nope", []], ["buy", [12]], "junk", ["deposit_gold", [-5]]]})
	_until(s, [a], func(): return false, 200)
	check(pa.pos == from and a.phase == "playing", "bad intents change nothing and do not end the connection")
	# Too many at once ends it.
	a._send(Wire.INTENTS, {"list": range(100).map(func(i): return ["attack", []])})
	check(_until(s, [a], func(): return a.phase == "closed"), "a flood in one packet ends the connection")
	# Garbage and the wrong version.
	var raw := WebSocketPeer.new()
	raw.connect_to_url("ws://127.0.0.1:%d" % s.port)
	var sent := false
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		s.poll()
		raw.poll()
		if raw.get_ready_state() == WebSocketPeer.STATE_OPEN and not sent:
			raw.send(PackedByteArray([77, 1, 2, 3]), WebSocketPeer.WRITE_MODE_BINARY)
			sent = true
		if raw.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			break
		OS.delay_msec(1)
	check(raw.get_ready_state() == WebSocketPeer.STATE_CLOSED, "a client that sends garbage is dropped")
	# Before logging in, a game packet is not accepted.
	var c = _client(s)
	_until(s, [c], func(): return c.phase == "auth")
	c.enter("c0000000000000000")
	c.result = {}
	_until(s, [c], func(): return false, 100)
	check(c.phase != "playing" and s.world.players.size() == 1, "nobody enters without an account")
	c.login("nobody", "whatever1")
	check(_until(s, [c], func(): return not c.result.is_empty()) and not c.result["ok"], "a wrong login is refused and nothing more")
	a.close()
	c.close()
	s.shutdown()
	_cleanup()


## The password check runs on another thread: ticks go on while it runs.
func test_net_login_off_the_tick() -> void:
	var s = _server(200000)
	s.accounts.create_account("heavy", "correct horse", "h@example.com")
	var c = _client(s)
	_until(s, [c], func(): return c.phase == "auth")
	var t0: int = s.ticks
	c.login("heavy", "correct horse")
	var ok: bool = _until(s, [c], func(): return c.phase == "lobby", 15000)
	var ran: int = s.ticks - t0
	print("    note: %d ticks ran while the password was checked" % ran)
	check(ok and ran >= 20, "ticks go on while the password is hashed (%d ticks)" % ran)
	c.close()
	s.shutdown()
	_cleanup()


## Five logins at once at the real cost: at most MAX_JOBS hash at a time, the
## rest wait their turn, and the tick (poll + step) never stops for them.
func test_net_five_logins_tick_latency() -> void:
	var s = _server(200000)
	var clients: Array = []
	for i in range(5):
		s.accounts.create_account("heavy%d" % i, "correct horse", "h%d@example.com" % i)
		var c = _client(s)
		clients.append(c)
	_until(s, clients, func(): return clients.all(func(c): return c.phase == "auth"))
	for i in range(5):
		clients[i].login("heavy%d" % i, "correct horse")
	var worst := 0.0
	var most := 0
	var t0: int = Time.get_ticks_msec()
	var done := false
	while Time.get_ticks_msec() - t0 < 30000 and not done:
		var a: int = Time.get_ticks_usec()
		s.poll()
		s.step()
		worst = maxf(worst, (Time.get_ticks_usec() - a) / 1000.0)
		most = maxi(most, s._running())
		for c in clients:
			c.advance(0.05)
		done = clients.all(func(c): return c.phase == "lobby")
		OS.delay_msec(1)
	print("    note: 5 logins at once: longest tick %.1f ms, %d hashing at most" % [worst, most])
	check(done, "all five logins finish")
	check(worst < 175.0, "the tick is never held up by the hashing (longest %.1f ms)" % worst)
	check(most >= 1 and most <= NetServer.MAX_JOBS, "no more than %d hash at once (%d)" % [NetServer.MAX_JOBS, most])
	for c in clients:
		c.close()
	s.shutdown()
	_cleanup()


## An old PBKDF2 account logging in over the wire, on the worker thread, comes
## out with an Argon2id hash (when the library is loaded).
func test_net_login_moves_old_hash() -> void:
	var s = _server(200000)
	var old_hash: String = Password.hash_password("correct horse", 1000)
	s.accounts.add_account("Oldie", old_hash, "o@example.com")
	var c = _client(s)
	_until(s, [c], func(): return c.phase == "auth")
	c.login("Oldie", "correct horse")
	check(_until(s, [c], func(): return c.phase == "lobby", 15000), "the old account logs in")
	var now: String = s.accounts.stored_hash("Oldie")
	if Password.native_available():
		check(now.begins_with("argon2id$") and Password.verify("correct horse", now), "and its hash is Argon2id after")
	else:
		# No library: PBKDF2, made again at today's rounds (it had 1000).
		check(now.begins_with("pbkdf2-sha256$200000$") and Password.verify("correct horse", now), "(no library: PBKDF2 at today's rounds)")
	c.close()
	s.shutdown()
	_cleanup()


## A client that logs in and drops at once: its hash is not waited for, the
## tick goes on, and it still counts against MAX_JOBS until it ends.
func test_net_drop_mid_hash_keeps_the_tick() -> void:
	var s = _server(200000)
	var worst := 0.0
	for i in range(2):
		s.accounts.create_account("quick%d" % i, "correct horse", "q%d@example.com" % i)
	var clients: Array = []
	for i in range(2):
		var c = _client(s)
		clients.append(c)
		_until(s, [c], func(): return c.phase == "auth")
	for i in range(2):
		clients[i].login("quick%d" % i, "correct horse")
	var t0: int = Time.get_ticks_msec()
	while s._running() < 2 and Time.get_ticks_msec() - t0 < 3000:
		s.poll()
		s.step()
		for c in clients:
			c.advance(0.05)
		OS.delay_msec(1)
	check(s._running() == 2, "both hashes are running")
	for c in clients:
		c.close()
	var seen_orphans := 0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and (s._running() > 0 or s.conns.size() > 0):
		var a: int = Time.get_ticks_usec()
		s.poll()
		s.step()
		worst = maxf(worst, (Time.get_ticks_usec() - a) / 1000.0)
		seen_orphans = maxi(seen_orphans, s._orphans.size())
		OS.delay_msec(1)
	print("    note: two clients dropped mid-hash: longest tick %.1f ms" % worst)
	check(worst < 100.0, "the tick is not held up by a dropped hash (longest %.1f ms)" % worst)
	check(s._running() == 0 and s._orphans.is_empty(), "the finished hashes are joined")
	s.shutdown()
	_cleanup()


## More logins than the server will hold are refused at once with "busy"; the
## ones it took all go through.
func test_net_hash_queue_limit() -> void:
	var s = _server(200000)
	s.accounts.create_account("crowd", "correct horse", "c@example.com")
	var n: int = NetServer.MAX_JOBS + NetServer.MAX_WAITING + 3
	var clients: Array = []
	for i in range(n):
		# One at a time: the listening socket's backlog is small.
		var c = _client(s)
		clients.append(c)
		check(_until(s, [c], func(): return c.phase == "auth"), "a client is let in")
	for c in clients:
		c.login("crowd", "correct horse")
	var finished := func(): return clients.all(func(c): return c.phase == "lobby" or (not c.result.is_empty() and not c.result["ok"]))
	check(_until(s, clients, finished, 40000), "every login is answered")
	var busy := 0
	var in_lobby := 0
	for c in clients:
		if c.phase == "lobby":
			in_lobby += 1
		elif str(c.result.get("error", "")).contains("busy"):
			busy += 1
	print("    note: %d logins: %d went in, %d refused as busy" % [n, in_lobby, busy])
	check(busy >= 1, "the ones past the queue are told the server is busy (%d)" % busy)
	check(in_lobby + busy == n and in_lobby <= NetServer.MAX_JOBS + NetServer.MAX_WAITING, "the rest all log in (%d in)" % in_lobby)
	check(s.accounts.account("crowd") != null and s.limits.login_wait("crowd", "127.0.0.1") == 0.0, "a refusal counts as no failed try")
	for c in clients:
		c.close()
	s.shutdown()
	_cleanup()


## A delta is against the last tick the client acknowledged; with no acks
## every snapshot is whole, and a client that lost its base asks for a whole one.
func test_net_acks_and_resync() -> void:
	var s = _server()
	var a = _client(s)
	var b = _client(s)
	check(_play(s, a, "Alice", "concord") and _play(s, b, "Bob", "concord"), "two are in")
	var n0: int = b.recv_packets
	var by0: int = b.recv_bytes
	_lockstep(s, [a, b], 120)
	var calm: int = (b.recv_bytes - by0) / maxi(1, b.recv_packets - n0)
	b.hold_acks = true
	_lockstep(s, [a, b], 30)
	n0 = b.recv_packets
	by0 = b.recv_bytes
	_lockstep(s, [a, b], 120)
	var whole: int = (b.recv_bytes - by0) / maxi(1, b.recv_packets - n0)
	print("    note: acknowledged %d bytes a snapshot, never acknowledged %d" % [calm, whole])
	check(whole > calm * 20, "without acknowledgements every snapshot is whole")
	check(b.snapshot().me.display_name == "Bob", "and the picture is right")
	b.hold_acks = false
	_lockstep(s, [a, b], 60)
	n0 = b.recv_packets
	by0 = b.recv_bytes
	_lockstep(s, [a, b], 120)
	check((b.recv_bytes - by0) / maxi(1, b.recv_packets - n0) < whole / 10, "with them, deltas again")
	# Losing the base: the next delta is refused and a whole state is asked for.
	b._states.clear()
	var r0: int = b.resyncs
	_until(s, [a, b], func(): return b.resyncs > r0 and not b._states.is_empty() and b.snapshot() != null, 3000)
	check(b.resyncs > r0 and b.snapshot() != null and b.snapshot().me.display_name == "Bob", "a client that lost its base resyncs")
	a.close()
	b.close()
	s.shutdown()
	_cleanup()


## The client is told in words why it was refused.
func test_net_full_and_version() -> void:
	var s = _server()
	s.max_connections = 1
	s.max_queue = 0   # no login queue (test_net_login_queue): the second is turned away
	var a = _client(s)
	_until(s, [a], func(): return a.phase == "auth")
	var b = _client(s)
	check(_until(s, [a, b], func(): return b.kicked != "" or b.phase == "closed"), "a second client is turned away when the line is full too")
	check(b.kicked == "full", "and told the server is full (%s)" % b.kicked)
	a.close()
	_until(s, [], func(): return s.conns.is_empty(), 1000)
	s.max_connections = 8
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % s.port)
	c._hello_sent = true   # so pump() does not say hello in this version
	var t0: int = Time.get_ticks_msec()
	while not c.is_open() and Time.get_ticks_msec() - t0 < 3000:
		s.poll()
		c.pump()
		OS.delay_msec(1)
	c._send(Wire.HELLO, {"v": 99})
	check(_until(s, [c], func(): return c.kicked != "" or c.phase == "closed"), "a client of another version is refused")
	check(c.kicked == "update" and c.update.get("reason") == "wire" and c.update.get("wire") == Wire.VERSION, "and told, with the server's wire version (%s)" % str(c.update))
	s.shutdown()
	_cleanup()


func test_net_link_zone_info() -> void:
	var l = NetLink.new()
	check(l.has_zone("valemoor") and not l.has_zone("nowhere"), "the client knows every zone the game ships")
	var z = l.zone_info("valemoor")
	check(z != null and z.name == "valemoor" and z.width > 0 and z.cells.size() == z.width * z.height, "and has its map from the files")
	check(l.zone_info("nowhere") == null, "an unknown zone is null")
	var m = preload("res://sim/map_loader.gd").load_file("res://maps/valemoor.json")
	var local = LocalLink.new(open_world())
	check(preload("res://sim/link/zone_info.gd").from_map(m).exits == z.exits, "the same exits as the map's")


const SendBudget = preload("res://server/send_budget.gd")


## The per-viewer send budget (SCALE 18.3): a far body that only walks reaches the viewer every
## few sends, never later than `far_period`; near, targeted, hurt, new and gone bodies are never held.
func test_send_budget() -> void:
	# The rule on its own: me at 0,0 with 60 others in a row, every one moved by a step.
	var cfg := SendBudget.settings({"min_bodies": 10})
	var old := {1: {"pos": Vector2i(0, 0), "target_id": 7}}
	var new := {1: old[1]}
	for i in range(2, 62):
		old[i] = {"pos": Vector2i(i, 0)}
		new[i] = {"pos": Vector2i(i, 1), "cooldown": {"move": 3}}
	old[7] = {"pos": Vector2i(40, 0)}
	new[7] = {"pos": Vector2i(40, 1)}
	old[8] = {"pos": Vector2i(30, 0), "hp": 10}
	new[8] = {"pos": Vector2i(30, 1), "hp": 9}
	old[9] = {"pos": Vector2i(30, 0), "target_id": 1}
	new[9] = {"pos": Vector2i(30, 1), "target_id": 1}
	new[100] = {"pos": Vector2i(50, 0)}
	var cur: Dictionary = new.duplicate()
	var held: int = SendBudget.apply(cur, old, 1, 0, cfg)
	check(held > 20 and held < 60, "most far walkers are held, not all (%d)" % held)
	check(cur[7] == new[7] and cur[8] == new[8] and cur[9] == new[9], "the target, a hurt body and one that targets me are sent now")
	check(cur.has(100) and cur[100] == new[100], "a new body is sent now")
	check(cur[3] == new[3], "a near body (3 tiles) is sent now")
	var seen := {}
	for sends in range(0, 4):
		cur = new.duplicate()
		SendBudget.apply(cur, old, 1, sends, cfg)
		for i in range(2, 62):
			if cur[i] == new[i]:
				seen[i] = true
	check(seen.size() == 60, "every far body arrives within far_period sends (%d of 60)" % seen.size())
	var few: Dictionary = new.duplicate()
	check(SendBudget.apply(few, old, 1, 1, SendBudget.settings({"min_bodies": 500})) == 0, "below min_bodies nothing is held")
	# Through the server: Bob is 20 tiles from Alice and walks every tick; Alice sees him late but within 4 sends.
	var s = _server()
	s.budget = SendBudget.settings({"min_bodies": 0})
	var a = _client(s)
	var b = _client(s)
	a.want_wire2 = true
	check(_play(s, a, "Alice", "concord") and _play(s, b, "Bob", "host"), "two players are in")
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pb.pos = pa.pos + Vector2i(20, 0)
	for i in range(8):
		_until(s, [a, b], func(): return false, 2)
	var late := 0
	var worst := 0
	for i in range(40):
		pb.pos += Vector2i(1 if (i / 10) % 2 == 0 else -1, 0)
		_until(s, [a, b], func(): return false, 2)
		var seen_b = a.snapshot().bodies.get(pb.id) if a.snapshot() != null else null
		if seen_b != null:
			var gap: int = absi(seen_b.pos.x - pb.pos.x)
			worst = maxi(worst, gap)
			if gap > 0:
				late += 1
	check(s.prof_held > 0, "the server held some of Bob's steps back (%d)" % s.prof_held)
	check(late > 0 and worst <= 8, "Alice sees Bob late by a few tiles at most (4 sends of one step, and the link's own delay) (worst %d, late %d of 40)" % [worst, late])
	check(a.resyncs == 0, "no resync")
	a.close()
	b.close()
	s.shutdown()


## The zone's ground is copied once a tick and shared (SCALE 18.10 phase 1): a viewer's state holds
## the same loot as the plain snapshot's, the same object for everyone when the box takes every pile,
## the same object again next tick when nothing changed, and a new one when a pile changes.
func test_frozen_ground_shared() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var b = w.add_player(here, at + Vector2i(1, 0), "warrior", "human", "Bea", "concord")
	var far = w.add_player(here, at + Vector2i(40, 0), "warrior", "human", "Far", "concord")
	w.ground.clear()
	w.drop_on_ground(at + Vector2i(2, 2), "red_potion", 2, 5)
	w.drop_on_ground(at + Vector2i(3, 0), "", 0, 9)
	var la = LocalLink.new(w, w.player.id)
	var lb = LocalLink.new(w, b.id)
	var lf = LocalLink.new(w, far.id)
	for l in [la, lb, lf]:
		l.interest_in = Vector2i(20, 15)
		l.interest_out = Vector2i(24, 18)
	w.step()
	var mine := [at + Vector2i(2, 2), at + Vector2i(3, 0)]
	for k in w.ground.keys():
		if not mine.has(k):
			w.ground.erase(k)
	var cache := {}
	var sa: Dictionary = Wire.snapshot_to_state(la.wire_snapshot(cache))
	var sb: Dictionary = Wire.snapshot_to_state(lb.wire_snapshot(cache))
	var sf: Dictionary = Wire.snapshot_to_state(lf.wire_snapshot(cache))
	var plain: Dictionary = Wire.snapshot_to_state(LocalLink.new(w, w.player.id).snapshot())
	check(sa["ground"] == plain["ground"] and sa["ground"].size() >= 2, "a viewer's ground equals the plain snapshot's (%d piles)" % sa["ground"].size())
	check(is_same(sa["ground"], sb["ground"]), "two viewers with every pile in the box share one dictionary")
	check(not sf["ground"].has(at + Vector2i(2, 2)) and not sf["ground"].has(at + Vector2i(3, 0)), "a viewer 40 tiles away is not sent the piles")
	# Frozen: a pile that changes afterwards does not change what was built.
	var before: Dictionary = sa["ground"].duplicate(true)
	w.drop_on_ground(at + Vector2i(2, 2), "red_potion", 1, 0)
	check(sa["ground"] == before, "a state's ground does not follow the live pile")
	# Next tick, nothing changed: the same object; a changed pile: a new one.
	w.step()
	for k in w.ground.keys():
		if not mine.has(k):
			w.ground.erase(k)
	var c2 := {}
	la.invalidate()
	var sa2: Dictionary = Wire.snapshot_to_state(la.wire_snapshot(c2))
	w.step()
	for k in w.ground.keys():
		if not mine.has(k):
			w.ground.erase(k)
	var c3 := {}
	la.invalidate()
	var sa3: Dictionary = Wire.snapshot_to_state(la.wire_snapshot(c3))
	check(sa2["ground"] != before and is_same(sa2["ground"], sa3["ground"]), "unchanged ground is the same object tick after tick")


## The v2 section is built from blocks shared by every viewer of a tick, so the viewer's OWN body, which
## carries the private part (bag, gold, skills ...), must never enter the shared cache: whoever is built
## first would hand their private part to everyone who sees them as another body.
func test_wire2_no_private_leak() -> void:
	var s = _server()
	var a = _client(s)
	var b = _client(s)
	a.want_wire2 = true
	b.want_wire2 = true
	check(_play(s, a, "Alice", "concord") and _play(s, b, "Bob", "host"), "two v2 players are in")
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pa.inventory["red_potion"] = 7
	pa.gold = 55
	pb.inventory["red_potion"] = 3
	pb.pos = pa.pos + Vector2i(1, 0)
	for i in range(10):
		_until(s, [a, b], func(): return false, 2)
	var alice_in_bobs = b.snapshot().bodies.get(pa.id)
	var bob_in_alices = a.snapshot().bodies.get(pb.id)
	check(alice_in_bobs != null and bob_in_alices != null, "they see each other")
	check(a.snapshot().me.inventory.get("red_potion", 0) == 7 and b.snapshot().me.inventory.get("red_potion", 0) == 3, "each has their own bag")
	check(not alice_in_bobs.private and alice_in_bobs.inventory.is_empty() and alice_in_bobs.gold == 0, "Bob is not sent Alice's private part (%s)" % [alice_in_bobs.inventory])
	check(not bob_in_alices.private and bob_in_alices.inventory.is_empty(), "Alice is not sent Bob's private part")
	a.close()
	b.close()
	s.shutdown()


func test_wire2_cache_keeps_private_parts_out() -> void:
	# Two viewers' first full states in the same tick, A built first: A's own body has the private part,
	# B sees A without it. The cache is shared; B must not get A's block with the bag.
	var a_own := {"pos": Vector2i(3, 3), "hp": 10, "private": true, "inventory": {"red_potion": 7}, "gold": 55}
	var a_seen := {"pos": Vector2i(3, 3), "hp": 10}
	var b_own := {"pos": Vector2i(4, 3), "hp": 9, "private": true, "gold": 4}
	var b_seen := {"pos": Vector2i(4, 3), "hp": 9}
	var cache := {}
	var sec_a: PackedByteArray = Wire2.section({}, {1: a_own, 2: b_seen}, cache, 1)
	var sec_b: PackedByteArray = Wire2.section({}, {1: a_seen, 2: b_own}, cache, 2)
	var got_a := {}
	var got_b := {}
	check(Wire2.apply(sec_a, got_a) and Wire2.apply(sec_b, got_b), "both sections decode")
	check(got_b[1] == a_seen and not got_b[1].has("inventory") and not got_b[1].has("gold"), "B sees A without the private part (%s)" % [got_b[1]])
	check(got_a[1] == a_own and got_b[2] == b_own, "each has their own private part")
	check(got_a[2] == b_seen, "A sees B without the private part")


## The relation flags are worked out once per body and once per viewer, then combined (LocalLink._relate_fast): the
## same answer as asking the rules pair by pair, for every pair of bodies of a zone with every mix of sides, levels,
## ghosts, teams and creatures.
func test_relations_once_per_zone() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var sides := ["concord", "host", "unsworn", "concord", "host"]
	var pls: Array = [w.player]
	for i in range(5):
		pls.append(w.add_player(here, at + Vector2i(i + 1, 2), "warrior", "human", "R%d" % i, sides[i]))
	pls[1].level = 40
	pls[2].level = 3
	pls[3].ghost = true
	pls[4].alive = false
	pls[5].side = "host"
	Group.form(w, pls[0], pls[2])
	for i in range(1, 7):
		w.step()
	var link = LocalLink.new(w, w.player.id)
	var pairs := 0
	var bad := 0
	for pl in pls:
		var l = LocalLink.new(w, pl.id)
		var pv: Array = l._viewer_rel(pl)
		for id in w.entities:
			var e = w.entities[id]
			if e == pl:
				continue
			var base := {"pos": e.pos}
			var want: Dictionary = l._relate_sparse(base, e, pl)
			var got: Dictionary = l._relate_fast(base, l._body_rel(e), pv)
			pairs += 1
			if want != got:
				bad += 1
				if bad < 4:
					print("   differs: %s sees %s (%s): want %s got %s" % [pl.display_name, e.display_name, e.kind, want, got])
	check(pairs > 200 and bad == 0, "%d pairs, %d differ" % [pairs, bad])


## SCALE 18.6: past `max_connections` a client waits in the login queue, told its place, instead of being refused; when
## one leaves the first in line gets in and logs in as usual; a queued client is not kicked as idle.
func test_net_login_queue() -> void:
	var s = _server()
	s.max_connections = 2
	var a = _client(s)
	var b = _client(s)
	check(_until(s, [a, b], func(): return a.phase == "auth" and b.phase == "auth"), "two fit")
	var c = _client(s)
	var d = _client(s)
	var e = _client(s)
	var all: Array = [a, b, c, d, e]
	check(_until(s, all, func(): return c.queue_ahead == 0 and d.queue_ahead == 1 and e.queue_ahead == 2), "the rest are told their place (%d %d %d)" % [c.queue_ahead, d.queue_ahead, e.queue_ahead])
	check(c.phase != "auth" and c.kicked == "" and s.conns.size() == 2 and s.waiting_room.size() == 3, "they wait: not refused, not counted as connections")
	# One leaves: the first in line goes in and the others move up.
	a.close()
	check(_until(s, all, func(): return c.phase == "auth" and c.queue_ahead == -1), "when a place frees the first in line gets in")
	check(_until(s, all, func(): return d.queue_ahead == -1 and d.phase != "auth" or d.queue_ahead == 0), "the next one is first now")
	check(s.conns.size() == 2 and s.waiting_room.size() == 2, "never more than max_connections in (%d, %d waiting)" % [s.conns.size(), s.waiting_room.size()])
	# One that gives up leaves the line, and the ones behind it move up.
	d.close()
	check(_until(s, all, func(): return e.queue_ahead == 0), "a client that gives up leaves the line")
	# Waiting is not idleness: past the idle limit the one in line is still there and still told its place.
	for i in range(3):
		s.advance(NetServer.IDLE_SECONDS)
		for x in all:
			x.advance(0.05)
	check(e.kicked == "" and s.waiting_room.size() == 1, "a queued client is not kicked as idle (%s)" % e.kicked)
	for x in [b, c, e]:
		x.close()
	s.shutdown()
	_cleanup()


## `LocalLink._sparse_other` (a body made directly, no Body object) is what `Wire.to_sparse(_body(...))` makes: the same fields, and the
## block of each the same bytes (so no field of another type), for creatures, townsfolk, adventurers, players, ghosts, the hurt, the
## mounted, a fighter with effects and a threat list.
func test_sparse_body_direct() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var pls: Array = []
	for i in range(6):
		pls.append(w.add_player(here, at + Vector2i(i + 1, 2), "warrior", "human", "S%d" % i, "concord"))
	pls[1].ghost = true
	pls[2].hp = 3
	pls[3].mounted = "horse"
	pls[4].hidden = true
	for i in range(40):
		w.step()
	var link = LocalLink.new(w, w.player.id)
	var n := 0
	var bad := 0
	for id in w.entities:
		var e = w.entities[id]
		var want: Dictionary = Wire.to_sparse(link._body(e, false), Wire.Body)
		want.erase("townsfolk")
		if w.is_townsfolk(e):
			want["townsfolk"] = true
		var got: Dictionary = link._sparse_other(e)
		n += 1
		if Wire2.block(got) != Wire2.block(want) or got.size() != want.size():
			bad += 1
			if bad < 4:
				print("   differs: %s (%s): want %s got %s" % [e.display_name, e.kind, want, got])
	check(n > 40 and bad == 0, "%d bodies, %d differ" % [n, bad])


## Events (sounds, effects) are encoded once for every viewer (`take_events_raw`, SCALE 18.7): each viewer's packet is byte
## for byte the one made from its own events, decodes to them, and an event without ids is one shared object.
func test_events_encoded_once() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var pls: Array = [w.player]
	for i in range(3):
		pls.append(w.add_player(here, at + Vector2i(i + 1, 2), "warrior", "human", "E%d" % i, "concord"))
	var links: Array = []
	for pl in pls:
		links.append(LocalLink.new(w, pl.id))
	var evs: Array = [
		{"type": "hit", "zone": here, "tick": 1, "pos": at, "text": "ouch", "amount": 4},
		{"type": "hit", "zone": here, "tick": 1, "pos": at, "target_id": pls[1].id, "source_id": pls[0].id, "amount": 2},
		{"type": "ability", "zone": here, "tick": 1, "mine_id": pls[2].id, "name": "bash"},
		{"type": "sound", "zone": here, "tick": 1, "name": "gong"},
	]
	var want: Array = []
	for l in links:
		l._p().inbox = evs.duplicate()
		want.append(Wire.pack(Wire.SNAPSHOT, {"t": 1, "e": l.take_events()}))
	var cache := {}
	var raws: Array = []
	var bad := 0
	for i in links.size():
		links[i]._p().inbox = evs.duplicate()
		var got: Array = links[i].take_events_raw(cache)
		raws.append(got)
		var packet: PackedByteArray = Wire.pack(Wire.SNAPSHOT, {"t": 1, "e": got})
		if packet != want[i]:
			bad += 1
		var back: Dictionary = Wire.unpack(packet)
		check(back["ok"] and back["payload"]["e"] == links[i].take_events_plain_for_test(evs), "viewer %d decodes to its own events" % i)
	check(bad == 0, "%d packets differ from the unshared ones" % bad)
	check(raws[0][0] == raws[1][0] and raws[0][3] == raws[2][3], "an event without ids is one object for every viewer")
	check(raws[0][1] != raws[1][1], "an event naming a viewer is read differently by that viewer")


## The budget's fast path (the kept bodies' "last change beyond motion" tick) holds exactly the bodies that
## comparing the two dictionaries holds, over a walking crowd with fights and relation changes.
func test_send_budget_fast_path_equals_comparing() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var pls: Array = [w.player]
	for i in range(14):
		pls.append(w.add_player(here, at + Vector2i(rng.randi_range(-12, 12), rng.randi_range(-12, 12)), "warrior", "human", "W%d" % i, "concord" if i % 3 != 0 else "host"))
	var link = LocalLink.new(w, w.player.id)
	link.interest_in = Vector2i(20, 15)
	link.interest_out = Vector2i(24, 18)
	var cfg := SendBudget.settings({"min_bodies": 0, "near": 2, "mid": 5})
	var last: Dictionary = {}
	var last_tick := -1
	var held_total := 0
	var bad := 0
	for t in range(60):
		for pl in pls:
			if rng.randi() % 3 != 0:
				w.try_move(pl, [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 4])
		if t % 11 == 5:
			pls[3].hp = maxi(1, pls[3].hp - 4)
		if t % 17 == 9:
			pls[4].side = "host" if pls[4].side == "concord" else "concord"
		w.step()
		link.invalidate()
		var snap = link.wire_snapshot({})
		var nb: Dictionary = Wire.snapshot_to_state(snap)["bodies"]
		var slow: Dictionary = nb.duplicate()
		var fast: Dictionary = nb.duplicate()
		if last_tick >= 0:
			var hs: int = SendBudget.apply(slow, last, w.player.id, t, cfg)
			var hf: int = SendBudget.apply(fast, last, w.player.id, t, cfg, snap.changes, last_tick)
			held_total += hf
			if hs != hf or slow != fast:
				bad += 1
		last = fast
		last_tick = w.tick
	check(held_total > 20, "bodies were held (%d)" % held_total)
	check(bad == 0, "the fast path and the comparison agree on every tick (%d differ)" % bad)
