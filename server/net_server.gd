extends RefCounted
## The game server's network side (docs/SERVER.md section 10, SV5).
##
## One `World`, one `Accounts`, one `Play`, and any number of WebSocket
## clients on a `TCPServer`. A client says hello, logs in (the password is
## checked on another thread, so a hash never stalls a tick), picks or makes a
## character and plays: its intents go into the queue of a `LocalLink` bound
## to its body, and after every tick it is sent what changed in its snapshot
## since the last tick it acknowledged.
##
## Nothing here decides a result. Every packet is validated and a bad one
## ends the connection. `poll()` reads the sockets, `step()` runs one tick;
## `advance(delta)` does both by the clock.

const Wire = preload("res://sim/link/wire.gd")
const LocalLink = preload("res://sim/link/local_link.gd")
const SendBudget = preload("res://server/send_budget.gd")
const Chat = preload("res://server/chat.gd")
const Social = preload("res://server/social.gd")
const Trade = preload("res://server/trade.gd")
const Penalties = preload("res://server/penalties.gd")
const Reports = preload("res://server/reports.gd")
const Accounts = preload("res://server/accounts.gd")
const Play = preload("res://server/play.gd")
const World = preload("res://sim/world.gd")
const Limits = preload("res://server/limits.gd")
const NameFilter = preload("res://server/name_filter.gd")
const Mailer = preload("res://server/mailer.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const Bans = preload("res://server/bans.gd")
const Versions = preload("res://sim/link/versions.gd")
const Ladder = preload("res://server/ladder.gd")

## After a dropped link the body stays this many ticks (5 seconds) before the
## character is saved and taken out, and the same character may come back.
const GRACE_TICKS := 100
var max_connections := 64
## The login queue (SCALE 18.6): past `max_connections` a connection waits in `waiting_room` (first come, first served) and is
## told its place every QUEUE_EVERY ticks; what it sent waits in its socket until it has one. Past `max_queue` it is told "full".
var max_queue := 4096
var waiting_room: Array = []
## Whether a client may ask for the v2 body section (--wire2 0 turns it off).
var wire2_allowed := true
## The native snapshot builder (`--native-snap`; an ArgentaoSnapshot, or null): the section of bodies for a viewer in C++, from E9's rows.
## Not used yet: with the world still in GDScript there are no rows for it to read (SCALE 18.7e).
var native_snap = null
## Whether a new account must confirm its address before it can log in (SERVER 13.12). The server program turns it on
## (--no-confirm turns it off); tests and local servers without mail leave it off.
var confirm_required := false
## Hashes at once and waiting (--hash-jobs, --hash-waiting): see MAX_JOBS.
var hash_jobs := MAX_JOBS
var hash_waiting := MAX_WAITING
var _job_seq := 0
var _orphans: Array = []   # Threads of connections that went away mid-hash
const MAX_INTENTS_PER_PACKET := 32
const MAX_QUEUE := 64
## Intents dropped for rate in a row before the connection is ended.
const MAX_OVER := 300
## States kept per connection to diff against: 16 ticks is 0.8 s without an
## acknowledgement before the client is sent a full state.
const HISTORY := 16
## Password hashing (Argon2id: 64 MiB each) runs on worker threads, never in
## the tick: at most MAX_JOBS at once, the next ones wait in turn (first come,
## first served), and past MAX_WAITING waiting a new one is refused with
## "server busy". docs/SERVER.md section 16.
const MAX_JOBS := 2
const MAX_WAITING := 8
## A connection silent this long is dropped (seconds).
const IDLE_SECONDS := 30.0
## Ticks between the places a waiting connection is told (every 3 seconds).
const QUEUE_EVERY := 60

class Conn:
	var ws: WebSocketPeer
	var state := "hello"   # hello, auth, lobby, playing
	var account := ""
	var char_id := ""
	var link = null
	var acked := -1
	## Warnings told but not yet acknowledged: how many, and the tick of the
	## first snapshot sent after (-1 until one is). Dropped from the pending
	## list on that ack, so a dying connection does not lose them.
	var warn_held := 0
	var warn_tick := -1
	## usec at which each snapshot was sent (a few), and the round trip of the last acknowledged one in ms.
	var sent_us := {}
	var rtt_ms := -1.0
	var history := {}
	var zone_sent := ""
	var job: Thread = null
	var job_info := {}
	var waiting := {}
	var quiet := 0.0
	var dead := false
	## Polls left before a kicked connection is closed: its last packet needs
	## a few to leave.
	var kicking := 0
	## The client said (HELLO "social") that it reads CHAT_IN; an older one hears chat as console lines.
	var social := false
	## The client said (HELLO "wire2") that it reads the v2 body section (docs/SCALE.md 15).
	var wire2 := false
	var full := false
	## Tick at which this waiting connection was last told its place (-1: not yet).
	var queue_told := -1
	var banned := false
	var told_full := false
	var addr := ""
	var key := ""
	## Intents dropped for rate since the last packet that passed whole.
	var over := 0

var world
var accounts
var play
var tcp := TCPServer.new()
var port := 0
var conns: Array = []
var ticks := 0
var lingering := {}
var limits := Limits.new()
## This server's own `app` and `pack`, and the oldest it accepts (0: any): a
## client below either gets UPDATE_NEEDED (docs/SERVER.md 15).
var server_app := 0
var server_pack := 0
var min_app := 0
var min_pack := 0
var names := NameFilter.new()
## The owner's bans (accounts and addresses); the game server loads the file.
var bans := Bans.new()
## Chat (server/chat.gd). `social` (friends and mutes, PO9) and `penalties`
## (admin mutes and warnings, PO10) are set by the game server, or stay null.
var chat = Chat.new(self)
## Trading between two players (server/trade.gd, PO11).
var trade = Trade.new(self)
var social = Social.new()
var penalties = Penalties.new()
var reports = Reports.new()
## What sends mail (docs/SERVER.md 13.8); the base class sends nothing.
var mailer = Mailer.new()
## A Callable(level, text) the server log hangs here, or invalid.
var log_to := Callable()
## Unix time, replaceable by tests.
var unix_now := Callable()
var _conn_count := 0
const SOCIAL_EVERY := 20
var _social_sent := {}
var _acc := 0.0
## Counted for the tests and the log: packets and bytes sent down.
var sent_packets := 0
## Where the step's time goes, in microseconds since the last reset (`stats`):
## the clients' intents, the world's tick, and the snapshots sent.
var prof_intents_us := 0
var prof_world_us := 0
var prof_snap_us := 0
## Inside the snapshots: building the Snapshot, turning it into a state
## dictionary, the difference against the acknowledged one, sending and keeping
## the history, and how many bodies were in them.
var prof_build_us := 0
var prof_state_us := 0
var prof_diff_us := 0
var prof_send_us := 0
var prof_hist_us := 0
## EXPERIMENT (docs/SCALE.md): a snapshot only every n-th tick per connection
## (1 = every tick, the rule). Clients are not yet written for less.
var send_every := 1
## The overload controller (server/ladder.gd, SCALE 18.12) or null: off by default. Its A level goes into the world as an input, its R
## level thins the replication (R1 far bodies every 6th send, R2 events beyond the inner box dropped).
var ladder = null
var _ladder_budget_far := 0
var _ladder_reach := Vector2i.ZERO
## The interest box (docs/SCALE.md 13): half sizes in tiles where a body
## enters a player's snapshot, and where it leaves. (0, 0) is the whole zone.
var interest_in := Vector2i.ZERO
var interest_out := Vector2i.ZERO
var prof_bodies := 0
## Bodies the send budget held back this far (SCALE 18.3).
var prof_held := 0
## Bytes and packets received.
var recv_bytes := 0
var recv_packets := 0
## The per-viewer send budget (server/send_budget.gd): {} is off.
var budget: Dictionary = {}
var prof_snaps := 0
var sent_bytes := 0


func _init(w, a, autosave_ticks: int = Play.AUTOSAVE_TICKS) -> void:
	world = w
	accounts = a
	play = Play.new(w, a, autosave_ticks)


## Listens on localhost (a reverse proxy in front does TLS and the public
## address: SV8). Port 0 picks a free one. Returns the port, or -1.
func listen(at_port: int = 0, address: String = "127.0.0.1") -> int:
	if tcp.listen(at_port, address) != OK:
		return -1
	port = tcp.get_local_port()
	return port


func stop() -> void:
	# A server going down waits for its hashes (a few hundred ms at most).
	for t in _orphans:
		t.wait_to_finish()
	_orphans.clear()
	for c in conns:
		if c.job != null:
			c.job.wait_to_finish()
			c.job = null
		_close(c, "server stopping")
	conns.clear()
	for c in waiting_room:
		_close(c, "server stopping")
	waiting_room.clear()
	chat.net = null   # the chat holds this, and this holds the chat
	trade.net = null
	tcp.stop()


# --- the loop ---------------------------------------------------------------

## Reads every socket and handles what came in; accepts new clients.
func poll() -> void:
	_reap_orphans()
	mailer.poll()
	limits.now = float(ticks) / World.TICKS_PER_SECOND
	while tcp.is_connection_available():
		var stream: StreamPeerTCP = tcp.take_connection()
		var c := Conn.new()
		_conn_count += 1
		c.key = str(_conn_count)
		c.addr = stream.get_connected_host()
		c.ws = WebSocketPeer.new()
		c.ws.inbound_buffer_size = Wire.MAX_UP * 2
		c.ws.max_queued_packets = 128
		c.ws.accept_stream(stream)
		c.banned = bans.address_banned(c.addr)
		# Full: it waits in the queue; with the queue full too it is told so, in words the client shows, then closed.
		if not c.banned and conns.size() >= max_connections and waiting_room.size() < max_queue:
			waiting_room.append(c)
			continue
		c.full = conns.size() >= max_connections
		conns.append(c)
	_queue_step()
	for c in conns.duplicate():
		c.ws.poll()
		match c.ws.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				if (c.full or c.banned) and not c.told_full:
					c.told_full = true
					_kick(c, "banned" if c.banned else "full")
				if c.kicking > 0:
					c.kicking -= 1
					if c.kicking == 0:
						_close(c, "kicked")
					continue
				var n := 0
				while c.ws.get_available_packet_count() > 0 and not c.dead and n < 64:
					c.quiet = 0.0
					var pkt: PackedByteArray = c.ws.get_packet()
					recv_bytes += pkt.size()
					recv_packets += 1
					_handle(c, pkt)
					n += 1
			WebSocketPeer.STATE_CLOSED:
				c.dead = true
		_jobs(c)
		if c.dead:
			_dropped(c)
			conns.erase(c)


## The login queue: the ones whose turn has come go in, the rest are told their place now and then, the ones that gave
## up leave. A waiting connection costs its socket's poll and a small packet every QUEUE_EVERY ticks, no tick time.
func _queue_step() -> void:
	if waiting_room.is_empty():
		return
	var i := 0
	while i < waiting_room.size():
		var c: Conn = waiting_room[i]
		c.ws.poll()
		var st: int = c.ws.get_ready_state()
		if st == WebSocketPeer.STATE_CLOSED:
			waiting_room.remove_at(i)
			continue
		if conns.size() < max_connections:
			waiting_room.remove_at(i)
			conns.append(c)
			continue
		if st == WebSocketPeer.STATE_OPEN and (c.queue_told < 0 or ticks - c.queue_told >= QUEUE_EVERY):
			c.queue_told = ticks
			_send(c, Wire.QUEUE, {"ahead": i, "total": waiting_room.size()})
		i += 1


## One tick: queued intents are applied, the world steps, every player is
## sent their snapshot, links that dropped are given up when their time is
## out, and the autosave runs.
func step() -> void:
	var t0: int = Time.get_ticks_usec()
	trade.step()
	for c in conns:
		if c.state == "playing" and c.link != null:
			c.link.flush()
	var t1: int = Time.get_ticks_usec()
	world.step()
	var t2: int = Time.get_ticks_usec()
	ticks += 1
	# One block of body dictionaries per zone, shared by every player in it
	# (LocalLink.wire_snapshot); dropped with the tick.
	var shared := {}
	for c in conns:
		if c.state == "playing" and c.link != null and not c.dead:
			if send_every > 1 and (ticks + c.get_instance_id()) % send_every != 0:
				continue
			c.link.invalidate()
			_send_snapshot(c, shared)
	var t3: int = Time.get_ticks_usec()
	prof_intents_us += t1 - t0
	prof_world_us += t2 - t1
	prof_snap_us += t3 - t2
	if ladder != null and ladder.observe(t2 - t1, t3 - t2, t3 - t0):
		apply_ladder()
	for char_id in lingering.keys():
		if ticks >= int(lingering[char_id]["until"]):
			lingering.erase(char_id)
			play.logout(char_id)
	play.after_tick()
	_push_social()


## Puts the controller's levels to work: A is an input of the world, R changes only what is sent.
func apply_ladder() -> void:
	if ladder == null:
		return
	world.set_ladder(ladder.a_level)
	if not budget.is_empty():
		if _ladder_budget_far == 0:
			_ladder_budget_far = int(budget["far_period"])
		budget["far_period"] = 6 if ladder.r_level >= 1 else _ladder_budget_far
	if interest_in.x > 0:
		if _ladder_reach == Vector2i.ZERO:
			_ladder_reach = world.event_reach
		world.event_reach = interest_in if ladder.r_level >= 2 else _ladder_reach
	_log("warn", "%s at tick %d" % [ladder.describe(), world.tick])


## The clock: sockets, then as many ticks as `delta` seconds make.
func advance(delta: float) -> void:
	poll()
	_acc += delta
	var dt: float = 1.0 / World.TICKS_PER_SECOND
	var n := 0
	while _acc >= dt and n < 5:
		step()
		_acc -= dt
		n += 1
	if n == 5:
		_acc = 0.0
	for c in conns:
		c.quiet += delta
		if c.quiet > IDLE_SECONDS and not c.dead:
			_kick(c, "idle")


## Everyone out and saved: a clean shutdown.
func shutdown() -> void:
	for c in conns:
		if c.state == "playing":
			_send(c, Wire.KICK, {"reason": "The server is stopping."})
	for char_id in lingering.keys():
		play.logout(char_id)
	lingering.clear()
	play.shutdown()
	stop()


# --- for the admin -----------------------------------------------------------

## Who is in the world: [{"character", "name", "account", "zone", "level", "link"}].
## `link` is "up", or "lingering" for a body held after a dropped link.
func online() -> Array:
	var out: Array = []
	for char_id in play.online:
		var info: Dictionary = play.online[char_id]
		var p = world.players.get(int(info["player"]))
		if p == null:
			continue
		out.append({"character": char_id, "name": p.display_name, "account": info["account"], "zone": p.zone,
			"level": p.level, "link": "lingering" if lingering.has(char_id) else "up"})
	return out


## Everyone playing is told `text` (an `info` event in their console).
func broadcast(text: String) -> int:
	var n := 0
	for id in world.players:
		world._hear(world.players[id], {"type": "info", "text": text, "zone": world.players[id].zone})
		n += 1
	return n


const BANNED_WORDS := "This account has been banned from the server."

## Everyone the ban list now covers is told and removed, saved and out of the
## world (the same as `kick`), their link closed. Returns how many links.
func enforce_bans() -> int:
	var n := 0
	for c in conns:
		if c.dead or c.kicking > 0:
			continue
		if not (bans.address_banned(c.addr) or (c.account != "" and bans.account_banned(c.account))):
			continue
		_send(c, Wire.KICK, {"reason": "banned"})
		if c.char_id != "":
			lingering.erase(c.char_id)
			play.logout(c.char_id)
		c.link = null
		c.char_id = ""
		c.state = "lobby"
		c.account = ""
		c.kicking = 8
		n += 1
	for char_id in lingering.keys():
		if bans.account_banned(str(lingering[char_id]["account"])):
			lingering.erase(char_id)
			play.logout(char_id)
	return n


## Deletes one of an account's characters: refused while it is in the world
## (log it out first); its name leaves friend lists and requests. Returns ""
## or what to tell the player.
func delete_character(account: String, char_id: String) -> String:
	if play.online.has(char_id):
		return "That character is in the world. Log it out first."
	var cname: String = accounts.character_name(account, char_id)
	if cname == "" or not accounts.delete_character(account, char_id):
		return "No such character."
	# Another character of the account may carry the same name (names are not
	# unique): then the friends keep pointing at it.
	var still := false
	for ch in accounts.characters(account):
		if str(ch["name"]).to_lower() == cname.to_lower():
			still = true
	if not still and social != null:
		social.forget_character(account, cname)
	return ""


## Deletes an account and everything of it: its players removed from the world,
## its characters, its friends and mutes everywhere, the open reports about it.
## Bans stay. Returns a summary, or "" when there is no such account.
func delete_account(account: String) -> String:
	if not accounts.has_account(account):
		return ""
	for char_id in play.online.keys():
		if str(play.online[char_id]["account"]).to_lower() == account.to_lower():
			_remove_online(char_id)
	for c in conns:
		if c.account.to_lower() == account.to_lower() and not c.dead:
			_send(c, Wire.KICK, {"reason": "This account was deleted."})
			c.account = ""
			c.state = "auth"
			c.kicking = 8
	var r: Dictionary = accounts.delete_account(account)
	if not r["ok"]:
		return ""
	var entries: int = social.forget_account(account) if social != null else 0
	var closed: int = reports.close_about(account) if reports != null else 0
	return "%d characters, %d friend/request/mute entries, %d open reports closed" % [r["names"].size(), entries, closed]


## Takes a player out now (by character name or account name): saved, out of
## the world, the link told and closed. Returns whether anyone was found.
func kick(who: String) -> bool:
	var want: String = who.to_lower()
	for char_id in play.online.keys():
		var info: Dictionary = play.online[char_id]
		var p = world.players.get(int(info["player"]))
		if p == null or (p.display_name.to_lower() != want and str(info["account"]).to_lower() != want):
			continue
		_remove_online(char_id)
		return true
	return false


## One character out of the world: saved, its link told and closed.
func _remove_online(char_id: String) -> void:
	for c in conns:
		if c.char_id == char_id:
			_send(c, Wire.KICK, {"reason": "You were removed by the server."})
			c.link = null
			c.char_id = ""
			c.state = "lobby"
			c.kicking = 8
	lingering.erase(char_id)
	play.logout(char_id)


# --- packets ----------------------------------------------------------------

func _send(c: Conn, type: int, payload = null) -> void:
	var bytes: PackedByteArray = Wire.pack(type, payload)
	if c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		c.ws.send(bytes, WebSocketPeer.WRITE_MODE_BINARY)
		sent_packets += 1
		sent_bytes += bytes.size()


func _result(c: Conn, op: String, ok: bool, error: String = "", extra: Dictionary = {}) -> void:
	var d := {"op": op, "ok": ok, "error": error}
	d.merge(extra)
	_send(c, Wire.RESULT, d)


## "app" or "pack" when the client's numbers (a missing or odd one counts as
## 0) are below what this server accepts, else "".
func _behind(hello: Dictionary) -> String:
	var app = hello.get("app", 0)
	var pack = hello.get("pack", 0)
	if typeof(app) != TYPE_INT or app < min_app:
		return "app"
	if typeof(pack) != TYPE_INT or pack < min_pack:
		return "pack"
	return ""


## The refusal with the versions, not a silent close.
func _update_needed(c: Conn, reason: String) -> void:
	_send(c, Wire.UPDATE_NEEDED, {"reason": reason, "app": server_app, "pack": server_pack, "min_app": min_app, "min_pack": min_pack, "wire": Wire.VERSION})
	c.kicking = 8
	_log("info", "client refused: update needed (%s)" % reason)


func _kick(c: Conn, reason: String) -> void:
	_send(c, Wire.KICK, {"reason": reason})
	c.kicking = 8


func _close(c: Conn, _reason: String) -> void:
	c.ws.poll()
	c.ws.close(1000)
	c.dead = true


func _handle(c: Conn, bytes: PackedByteArray) -> void:
	var p: Dictionary = Wire.unpack(bytes, Wire.MAX_UP)
	if not p["ok"]:
		# Another wire version: it is told ours, in a packet any version reads.
		if p.get("error") == "version" and c.state == "hello":
			_update_needed(c, "wire")
		else:
			_kick(c, "bad packet")
		return
	var type: int = p["type"]
	var d = p["payload"]
	if c.state == "hello":
		if type != Wire.HELLO or typeof(d) != TYPE_DICTIONARY:
			_kick(c, "bad packet")
			return
		if typeof(d.get("v")) != TYPE_INT or int(d["v"]) != Wire.VERSION:
			_update_needed(c, "wire")
			return
		var behind: String = _behind(d)
		if behind != "":
			_update_needed(c, behind)
			return
		c.state = "auth"
		c.social = d.get("social", false) == true
		c.wire2 = wire2_allowed and d.get("wire2", false) == true
		_send(c, Wire.HELLO_OK, {"v": Wire.VERSION, "tick": world.tick, "max_characters": Accounts.MAX_CHARACTERS, "social": true, "trade": true, "wire2": c.wire2})
		return
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
	match type:
		Wire.REGISTER:
			if c.state == "auth":
				_register(c, d)
		Wire.LOGIN:
			if c.state == "auth":
				_login(c, d)
		Wire.RESET_REQ:
			if c.state == "auth":
				_reset_request(c, d)
		Wire.RESET_DO:
			if c.state == "auth":
				_reset_do(c, d)
		Wire.CONFIRM:
			if c.state == "auth":
				_confirm(c, d)
		Wire.RESEND:
			if c.state == "auth":
				_resend(c, d)
		Wire.LIST:
			if c.state == "lobby":
				_result(c, "list", true, "", {"characters": accounts.characters(c.account)})
		Wire.CREATE:
			if c.state == "lobby":
				_create(c, d)
		Wire.DELETE:
			if c.state == "lobby":
				var why: String = delete_character(c.account, str(d.get("id", "")))
				_result(c, "delete", why == "", why, {"characters": accounts.characters(c.account)})
		Wire.ENTER:
			if c.state == "lobby":
				_enter(c, str(d.get("id", "")))
		Wire.INTENTS:
			if c.state == "playing":
				_intents(c, d.get("list", []))
		Wire.CHAT:
			if c.state == "playing" and c.link != null:
				_chat(c, d)
		Wire.SOCIAL:
			if c.state == "playing" and c.link != null:
				_social(c, d)
		Wire.TRADE:
			if c.state == "playing" and c.link != null:
				trade.handle(c, d)
		Wire.ACK:
			if c.state == "playing":
				var t: int = int(d.get("tick", -1)) if typeof(d.get("tick", -1)) == TYPE_INT else -1
				c.acked = t if c.history.has(t) else -1
				if c.warn_held > 0 and c.warn_tick >= 0 and t >= c.warn_tick:
					penalties.drop_pending(c.account, c.warn_held)
					c.warn_held = 0
				if c.sent_us.has(t):
					var rtt: float = float(Time.get_ticks_usec() - int(c.sent_us[t])) / 1000.0
					c.rtt_ms = rtt if c.rtt_ms < 0.0 else c.rtt_ms * 0.8 + rtt * 0.2
					c.sent_us.erase(t)
		Wire.ZONE_REQ:
			if c.state == "playing" and typeof(d.get("name")) == TYPE_STRING and world.zones.has(d["name"]):
				_send(c, Wire.ZONE, Wire.zone_to_dict(c.link.zone_info(d["name"])))
		Wire.LOGOUT:
			if c.state == "playing":
				_leave(c)
				_result(c, "logout", true, "", {"characters": accounts.characters(c.account)})
		_:
			_kick(c, "unknown packet")


# --- login (the hash is slow: another thread) -------------------------------

func _register(c: Conn, d: Dictionary) -> void:
	var name = d.get("name", "")
	var password = d.get("password", "")
	var email = d.get("email", "")
	if typeof(name) != TYPE_STRING or typeof(password) != TYPE_STRING or typeof(email) != TYPE_STRING:
		_kick(c, "bad packet")
		return
	var bad: String = accounts.check_new(name, password, email)
	if bad != "":
		_result(c, "register", false, bad)
		return
	var blocked: String = names.check_name(name)
	if blocked != "":
		_result(c, "register", false, blocked)
		return
	if not limits.create_allowed(c.addr):
		_result(c, "register", false, "Too many accounts have been made from your address. Try again in an hour.")
		return
	_start_job(c, {"kind": "register", "name": name, "email": email}, Accounts.hash_new.bind(password, accounts.rounds))


func _login(c: Conn, d: Dictionary) -> void:
	var name = d.get("name", "")
	var password = d.get("password", "")
	if typeof(name) != TYPE_STRING or typeof(password) != TYPE_STRING:
		_kick(c, "bad packet")
		return
	if bans.account_banned(name):
		_result(c, "login", false, BANNED_WORDS)
		return
	var wait: float = limits.login_wait(name, c.addr)
	if wait > 0.0:
		_result(c, "login", false, "Too many tries. Wait %s and try again." % Limits.wait_words(wait))
		return
	var stored: String = accounts.stored_hash(name)
	_start_job(c, {"kind": "login", "name": name}, Accounts.check_password.bind(password, stored, accounts.rounds))


func _unix() -> int:
	return int(unix_now.call()) if unix_now.is_valid() else int(Time.get_unix_time_from_system())


func _log(level: String, text: String) -> void:
	if log_to.is_valid():
		log_to.call(level, text)


## "Send me a code": always the same answer, whether the account exists, has an
## address, or the mail could be sent; the limits count every ask.
const RESET_ANSWER := "If that account has an email address, a code was sent to it. It is good for 30 minutes."

func _reset_request(c: Conn, d: Dictionary) -> void:
	var name = d.get("name", "")
	if typeof(name) != TYPE_STRING:
		_kick(c, "bad packet")
		return
	if not limits.reset_allowed(c.addr, name):
		_result(c, "reset_request", false, "Too many requests. Try again later.")
		return
	var made: Dictionary = accounts.begin_reset(name, _unix())
	if made["ok"]:
		var body := "Someone asked to reset the password of your IridiumAO account %s.\n\nYour code: %s\n\nIt works once and for 30 minutes. If it was not you, ignore this mail: your password has not changed." % [name, made["code"]]
		if mailer.send(made["email"], "Your IridiumAO password reset code", body):
			_log("info", "reset code mailed for account %s" % name)
		else:
			_log("warn", "reset code for account %s could not be mailed (%s)" % [name, mailer.describe()])
	_result(c, "reset_request", true, "", {"message": RESET_ANSWER})


func _reset_do(c: Conn, d: Dictionary) -> void:
	var name = d.get("name", "")
	var code = d.get("code", "")
	var password = d.get("password", "")
	if typeof(name) != TYPE_STRING or typeof(code) != TYPE_STRING or typeof(password) != TYPE_STRING:
		_kick(c, "bad packet")
		return
	if password.length() < Accounts.MIN_PASSWORD:
		_result(c, "reset", false, "A password is at least %d characters." % Accounts.MIN_PASSWORD)
		return
	var wait: float = limits.login_wait(name, c.addr)
	if wait > 0.0:
		_result(c, "reset", false, "Too many tries. Wait %s and try again." % Limits.wait_words(wait))
		return
	var bad: String = accounts.check_reset(name, code, _unix())
	if bad != "":
		limits.login_failed(name, c.addr)
		_result(c, "reset", false, bad)
		return
	_start_job(c, {"kind": "reset", "name": name}, Accounts.hash_new.bind(password, accounts.rounds))


func _start_job(c: Conn, info: Dictionary, work: Callable) -> void:
	if c.job != null or not c.waiting.is_empty():
		_kick(c, "one thing at a time")
		return
	if _waiting() >= hash_waiting:
		_result(c, str(info["kind"]), false, "The server is busy. Try again in a moment.")
		return
	_job_seq += 1
	c.waiting = {"info": info, "work": work, "seq": _job_seq}


## Starts waiting jobs (at most MAX_JOBS at once) and finishes done ones.
func _jobs(c: Conn) -> void:
	_reap_orphans()
	if c.job != null and not c.job.is_alive():
		var result = c.job.wait_to_finish()
		var info: Dictionary = c.job_info
		c.job = null
		c.job_info = {}
		if not c.dead:
			_job_done(c, info, result)
	if c.dead:
		c.waiting = {}
	if not c.waiting.is_empty() and c.job == null and _running() < hash_jobs and _oldest_waiting() == int(c.waiting["seq"]):
		c.job = Thread.new()
		c.job_info = c.waiting["info"]
		c.job.start(c.waiting["work"])
		c.waiting = {}


func _waiting() -> int:
	var n := 0
	for c in conns:
		if not c.waiting.is_empty() and not c.dead:
			n += 1
	return n


func _oldest_waiting() -> int:
	var low: int = 1 << 60
	for c in conns:
		if not c.waiting.is_empty() and not c.dead:
			low = mini(low, int(c.waiting["seq"]))
	return low


## Joins the hashes of dropped connections that have finished.
func _reap_orphans() -> void:
	var keep: Array = []
	for t in _orphans:
		if t.is_alive():
			keep.append(t)
		else:
			t.wait_to_finish()
	_orphans = keep


func _running() -> int:
	var n: int = _orphans.size()
	for c in conns:
		if c.job != null:
			n += 1
	return n


func _job_done(c: Conn, info: Dictionary, result) -> void:
	if info["kind"] == "reset":
		if accounts.finish_reset(info["name"], str(result), _unix()):
			limits.login_ok(info["name"])
			_log("info", "password reset for account %s" % info["name"])
			_result(c, "reset", true, "", {"message": "Your password is changed. Log in with it."})
		else:
			_result(c, "reset", false, "That code is wrong or has run out. Ask for a new one.")
		return
	if info["kind"] == "register":
		var made: Dictionary = accounts.add_account(info["name"], str(result), info["email"], not confirm_required)
		if made["ok"] and confirm_required:
			_mail_confirm(info["name"])
			_result(c, "register", true, "", {"confirm": true, "message": CONFIRM_ANSWER})
			return
		_result(c, "register", made["ok"], made["error"])
		return
	if not result["ok"]:
		limits.login_failed(info["name"], c.addr)
		_result(c, "login", false, "Wrong name or password.")
		return
	limits.login_ok(info["name"])
	accounts.finish_login(info["name"], result)
	if not accounts.is_confirmed(info["name"]):
		# The right password, but the address is not confirmed: no session (the code "unconfirmed" tells the screen to ask for it).
		_result(c, "login", false, "Confirm your email address first: enter the code we mailed you.", {"code": "unconfirmed"})
		return
	_enter_lobby(c, info["name"], "login")


func _enter_lobby(c: Conn, name: String, op: String) -> void:
	c.account = str(accounts.account(name)["name"])
	c.state = "lobby"
	_result(c, op, true, "", {"characters": accounts.characters(c.account)})


## Email confirmation (SERVER 13.12). The same answers whether or not the account
## exists or is waiting; the limits are the reset ones.
const CONFIRM_ANSWER := "We sent a code to your email address. Enter it to confirm your account. It is good for 30 minutes."
const RESEND_ANSWER := "If that account is waiting for confirmation, a new code was sent. It is good for 30 minutes."


func _mail_confirm(name: String) -> void:
	var made: Dictionary = accounts.begin_confirm(name, _unix())
	if not made["ok"]:
		return
	var body := "Welcome to IridiumAO, %s!\n\nYour confirmation code: %s\n\nEnter it in the game to confirm your email address. It works once and for 30 minutes; you can ask for a new one on the same screen. If you did not make this account, ignore this mail: it is deleted after 7 days." % [name, made["code"]]
	if mailer.send(made["email"], "Confirm your IridiumAO account", body):
		_log("info", "confirmation code mailed for account %s" % name)
	else:
		_log("warn", "confirmation code for account %s could not be mailed (%s)" % [name, mailer.describe()])


func _confirm(c: Conn, d: Dictionary) -> void:
	var name = d.get("name", "")
	var code = d.get("code", "")
	if typeof(name) != TYPE_STRING or typeof(code) != TYPE_STRING:
		_kick(c, "bad packet")
		return
	if bans.account_banned(name):
		_result(c, "confirm", false, BANNED_WORDS)
		return
	var wait: float = limits.login_wait(name, c.addr)
	if wait > 0.0:
		_result(c, "confirm", false, "Too many tries. Wait %s and try again." % Limits.wait_words(wait))
		return
	var bad: String = accounts.check_confirm(name, code, _unix())
	if bad != "" or not accounts.finish_confirm(name, _unix()):
		limits.login_failed(name, c.addr)
		_result(c, "confirm", false, "That code is wrong or has run out. Ask for a new one.")
		return
	limits.login_ok(name)
	_log("info", "account %s confirmed its address" % name)
	_enter_lobby(c, name, "confirm")


func _resend(c: Conn, d: Dictionary) -> void:
	var name = d.get("name", "")
	if typeof(name) != TYPE_STRING:
		_kick(c, "bad packet")
		return
	if not limits.reset_allowed(c.addr, name, "confirm"):
		_result(c, "resend", false, "Too many requests. Try again later.")
		return
	if accounts.has_account(name) and not accounts.is_confirmed(name):
		_mail_confirm(name)
	_result(c, "resend", true, "", {"message": RESEND_ANSWER})


# --- characters -------------------------------------------------------------

func _create(c: Conn, d: Dictionary) -> void:
	var name = d.get("name", "")
	var class_id = d.get("class_id", "")
	var race_id = d.get("race_id", "")
	var gender = d.get("gender", "male")
	var head = d.get("head", 0)
	var side = d.get("side", "concord")
	var city = d.get("city", "")
	if typeof(name) != TYPE_STRING or typeof(class_id) != TYPE_STRING or typeof(race_id) != TYPE_STRING or typeof(gender) != TYPE_STRING \
			or typeof(head) != TYPE_INT or typeof(side) != TYPE_STRING or typeof(city) != TYPE_STRING:
		_result(c, "create", false, "That is not a character.")
		return
	if not _good_char_name(name):
		_result(c, "create", false, "A character's name is 2 to 16 letters, digits and spaces.")
		return
	if not gender in ["male", "female"] or head < 0 or head > 50:
		_result(c, "create", false, "That is not a character.")
		return
	var blocked: String = names.check_name(name)
	if blocked != "":
		_result(c, "create", false, blocked)
		return
	var content: Dictionary = world.character_new(world.start_zone, class_id, race_id, name.strip_edges(), side, gender, head, city)
	if content.is_empty():
		_result(c, "create", false, "That is not a character.")
		return
	var made: Dictionary = accounts.create_character(c.account, content)
	_result(c, "create", made["ok"], made["error"], {"id": made.get("id", ""), "code": made.get("code", ""), "characters": accounts.characters(c.account)})


static func _good_char_name(name: String) -> bool:
	var n: String = name.strip_edges()
	if n.length() < 2 or n.length() > 16:
		return false
	for ch in n:
		if not (ch == " " or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9")):
			return false
	return true


func _enter(c: Conn, char_id: String) -> void:
	_social_sent.erase(c.key)
	var body = null
	if lingering.has(char_id) and lingering[char_id]["account"] == c.account:
		# Back within the grace period: the same body.
		lingering.erase(char_id)
		body = world.players.get(int(play.online[char_id]["player"]))
	elif play.online.has(char_id):
		_result(c, "enter", false, "That character is already playing.")
		return
	else:
		var r: Dictionary = play.login(c.account, char_id)
		if not r["ok"]:
			_result(c, "enter", false, r["error"])
			return
		body = r["body"]
	if body == null:
		_result(c, "enter", false, "That character cannot be loaded.")
		return
	c.char_id = char_id
	c.link = LocalLink.new(world, body.id)
	c.link.interest_in = interest_in
	c.link.interest_out = interest_out
	c.link.take_events()
	c.acked = -1
	c.history = {}
	c.zone_sent = ""
	c.state = "playing"
	_result(c, "enter", true, "", {"id": body.id, "tick": world.tick})
	_send_snapshot(c, {})


## The player leaves by their own choice: saved and out of the world now.
func _leave(c: Conn) -> void:
	trade.drop(c)
	_social_sent.erase(c.key)
	play.logout(c.char_id)
	c.link = null
	c.char_id = ""
	c.state = "lobby"


## A link that is gone: in the lobby nothing is held; in the game the body
## stays for the grace period.
func _dropped(c: Conn) -> void:
	trade.drop(c)
	limits.forget(c.key)
	chat.forget(c.key)
	_social_sent.erase(c.key)
	if c.job != null:
		# Not waited for (that would hold the tick up for the whole hash):
		# joined by _reap_orphans once it is done, and counted meanwhile.
		_orphans.append(c.job)
		c.job = null
	if c.state == "playing" and c.char_id != "" and play.online.has(c.char_id):
		lingering[c.char_id] = {"until": ticks + GRACE_TICKS, "account": c.account}
	c.link = null


# --- intents and snapshots --------------------------------------------------

func _intents(c: Conn, list) -> void:
	if typeof(list) != TYPE_ARRAY or list.size() > MAX_INTENTS_PER_PACKET:
		_kick(c, "too many intents")
		return
	var dropped := false
	for it in list:
		if typeof(it) != TYPE_ARRAY or it.size() != 2 or not Wire.valid_intent(it[0], it[1]):
			continue
		if not limits.take_intent(c.key):
			dropped = true
			c.over += 1
			continue
		if it[0] == "say":
			_say(c, str(it[1][0]))
		elif c.link.queue.size() < MAX_QUEUE:
			c.link._intent(it[0], it[1])
	if dropped:
		# Far past the rate and not stopping: not a game client.
		if c.over > MAX_OVER:
			_kick(c, "too fast")
	else:
		c.over = 0


## The old `say` intent: speech to the whole zone.
func _say(c: Conn, text: String) -> void:
	_tell(c, chat.send(c, "zone", "", text))


## A CHAT packet: {channel, to, text}, each checked for its type.
func _chat(c: Conn, d: Dictionary) -> void:
	var channel = d.get("channel", "")
	var to = d.get("to", "")
	var text = d.get("text", "")
	if typeof(channel) != TYPE_STRING or typeof(to) != TYPE_STRING or typeof(text) != TYPE_STRING or to.length() > 40 or text.length() > 400:
		return
	_tell(c, chat.send(c, channel, to, text))


## What the sender is told when a line did not go out ("dropped": nothing).
func _tell(c: Conn, words: String) -> void:
	if words != "" and words != "dropped" and c.link != null:
		var p = world.players.get(c.link.pid)
		if p != null:
			world._hear(p, {"type": "info", "text": words, "zone": p.zone})


## A SOCIAL packet: {op, name}. The answer is a line in the player's console
## and a fresh SOCIAL_STATE for both sides.
func _social(c: Conn, d: Dictionary) -> void:
	var op = d.get("op", "")
	var name = d.get("name", "")
	if typeof(op) != TYPE_STRING or typeof(name) != TYPE_STRING:
		return
	if not limits.take_social(c.key):
		return
	var p = world.players.get(c.link.pid)
	if p == null:
		return
	var other: Dictionary = {}
	var oc = find_playing(name)
	if oc != null:
		other = {"name": world.players[oc.link.pid].display_name, "account": oc.account}
	elif op == "mute":
		# Someone who spoke lately may be muted when offline now.
		var acct: String = chat.account_of(name)
		if acct != "":
			other = {"name": chat.name_of(name), "account": acct}
	var words: String = ""
	if op == "report":
		_tell(c, _report(c, p, name, str(d.get("reason", ""))))
		return
	if op != "list":
		words = social.apply(c.account, p.display_name, op, name, other, _unix())
	if words != "":
		_tell(c, words)
		if op == "friend_add" and social.stored and oc != null:
			_tell(oc, "%s wants to be your friend. Open the friends window (V) to answer." % p.display_name)
	_push_social(c)
	if oc != null:
		_push_social(oc)


## A player reports another: the target is online, or spoke lately (its
## account is read off the chat ring). The last lines the reporter could see
## go with it. Returns the words for the reporter.
func _report(c: Conn, p, name: String, reason: String) -> String:
	var target: String = name.strip_edges()
	if target == "" or target.length() > 40:
		return "Report whom?"
	var oc = find_playing(target)
	var target_account := ""
	if oc != null:
		target = world.players[oc.link.pid].display_name
		target_account = oc.account
	else:
		target_account = chat.account_of(target)
	if target_account == "":
		return "No one called %s is online or spoke lately." % target
	if target_account.to_lower() == c.account.to_lower():
		return "You cannot report yourself."
	var now: int = _unix()
	var why: String = reports.why_not(c.account, target, now)
	if why != "":
		return why
	var text: String = Chat.clean_text(reason)
	var id: int = reports.add(now, p.display_name, c.account, target, target_account, text if text != "" else "(no reason given)", chat.lines_for(c.account, Reports.LINES))
	_log("info", "report #%d: %s (%s) reports %s (%s): %s" % [id, p.display_name, c.account, target, target_account, text])
	penalties.record(now, "report #%d %s (%s) -> %s (%s): %s" % [id, p.display_name, c.account, target, target_account, text])
	return "Thank you: your report about %s was sent to the server's owner." % target


## Sends the friends, requests and mutes to `only`, or to every playing
## connection whose state changed (who is online changes it).
func _push_social(only = null) -> void:
	var due: Array = []
	var zones := {}   # lower-case character name -> zone, built once per push
	for c in playing():
		zones[world.players[c.link.pid].display_name.to_lower()] = world.players[c.link.pid].zone
		# Every connection once in SOCIAL_EVERY ticks, spread over the ticks.
		if (only == null and (ticks + c.key.hash()) % SOCIAL_EVERY == 0) or c == only:
			due.append(c)
	for c in due:
		if c.warn_held == 0:
			var lines: Array = penalties.peek_pending(c.account)
			for line in lines:
				_tell(c, "[Warning from the server] " + str(line))
			c.warn_held = lines.size()
			c.warn_tick = -1
		var st: Dictionary = social.state(c.account, func(n: String) -> String:
			return zones.get(n.to_lower(), ""))
		var sig: String = JSON.stringify(st)
		if _social_sent.get(c.key, "") != sig:
			_social_sent[c.key] = sig
			_send(c, Wire.SOCIAL_STATE, st)


## Sends one packet to a connection (the chat and social code use this).
func deliver(c: Conn, type: int, payload) -> void:
	_send(c, type, payload)


## The connections with a character in the world.
func playing() -> Array:
	var out: Array = []
	for c in conns:
		if not c.dead and c.kicking == 0 and c.state == "playing" and c.link != null and world.players.has(c.link.pid):
			out.append(c)
	return out


## The playing connection whose character is called `name` (any case), or null.
func find_playing(name: String):
	var want: String = name.strip_edges().to_lower()
	for c in playing():
		if world.players[c.link.pid].display_name.to_lower() == want:
			return c
	return null


## Unix time (replaceable by tests, `unix_now`).
func wall_time() -> int:
	return _unix()


func _send_snapshot(c: Conn, shared: Dictionary) -> void:
	var t0: int = Time.get_ticks_usec()
	var snap = c.link.wire_snapshot(shared)
	var t1: int = Time.get_ticks_usec()
	var state: Dictionary = Wire.snapshot_to_state(snap)
	var t2: int = Time.get_ticks_usec()
	if str(state["zone"]) != c.zone_sent:
		var zd: Dictionary = Wire.zone_to_dict(snap.zone)
		if c.wire2:
			zd["bf"] = Wire2.fields()
		_send(c, Wire.ZONE, zd)
		c.zone_sent = str(state["zone"])
	var base_tick := -1
	var base: Dictionary = {}
	if c.history.has(c.acked):
		base_tick = c.acked
		base = c.history[c.acked]
	var tick: int = int(state["tick"])
	if c.warn_held > 0 and c.warn_tick < 0:
		c.warn_tick = tick
	if not budget.is_empty() and base_tick >= 0:
		prof_held += SendBudget.apply(state["bodies"], base.get("bodies", {}), int(state["me"]), tick / maxi(1, send_every), budget, snap.changes, base_tick)
	var d: Dictionary
	var bb := PackedByteArray()
	if c.wire2:
		# The bodies leave the generic diff and travel as one section (SCALE 15).
		var rest: Dictionary = state.duplicate()
		rest.erase("bodies")
		var base_rest: Dictionary = base.duplicate()
		base_rest.erase("bodies")
		d = Wire.diff(base_rest, rest, true)
		for k in rest:
			state[k] = rest[k]
		if not shared.has("w2"):
			shared["w2"] = {}
		bb = Wire2.section(base.get("bodies", {}), state["bodies"], shared["w2"], int(state["me"]))
	else:
		d = Wire.diff(base, state, true)
	var t3: int = Time.get_ticks_usec()
	var packet := {"t": tick, "base": base_tick, "d": d, "e": c.link.take_events_raw(shared)}
	if c.wire2:
		packet["bb"] = bb
	_send(c, Wire.SNAPSHOT, packet)
	var t3b: int = Time.get_ticks_usec()
	c.history[tick] = state
	c.sent_us[tick] = Time.get_ticks_usec()
	if c.sent_us.size() > HISTORY + 2:
		for k in c.sent_us.keys():
			if k < tick - HISTORY:
				c.sent_us.erase(k)
	for t in c.history.keys():
		if t < tick - HISTORY:
			c.history.erase(t)
	var t4: int = Time.get_ticks_usec()
	prof_build_us += t1 - t0
	prof_state_us += t2 - t1
	prof_diff_us += t3 - t2
	prof_send_us += t3b - t3
	prof_hist_us += t4 - t3b
	prof_bodies += snap.bodies.size() + snap.other_sparse.size()
	prof_snaps += 1
