extends SceneTree
## Bot clients for the load test (docs/SERVER.md 6.6; tools/load_test.sh runs it
## against a server in another process). Each bot is a real `NetLink` over a
## WebSocket on localhost: it registers, logs in, makes a character, enters the
## world, then walks out of the city, fights what it meets, chats now and then
## and asks the next bot to be its friend.
##
##   godot --headless --path . --script res://tools/load_bots.gd -- \
##     --port 7777 --n 25 --seconds 90 [--cities thornhold,...] [--burst 5]
##     [--stay] [--prefix Lb] [--spacing 0.2] [--go-file path] [--wire2 1]
##
## --stay: the bots mill about where they spawned (a crowd in one place) instead of walking out of the city.
## --prefix: the first letters of the names, so several bot processes (tools/load_test.sh LOAD_PROCS) do not clash.
## --spacing: seconds between one connection and the next while setting up.
## --go-file: after READY, wait until this file exists (the runner makes it when every process is READY) so the
## processes warm up and measure together. --wire2 1: ask for the v2 body section (default 0, as the client).
##
## It prints lines the script reads: READY (all in the world), MEASURE_START,
## BURST (five logins at once), MEASURE_END, RESULT.

const NetLink = preload("res://sim/link/net_link.gd")

const CLASSES := ["warrior", "hunter", "mage", "cleric", "paladin", "assassin", "gladiator"]
const RACES := ["human", "dwarf", "elf"]
var burst_n := 5

var port := 7777
var n := 10
var seconds := 90.0
var cities: Array = ["thornhold"]
var prefix := "Lb"
var stay := false
var spacing := 0.2
var go_file := ""
var want_wire2 := false
var bots: Array = []
var burst_bots: Array = []
var phase := "setup"
var t_phase := 0.0
var t_measure := 0.0
var burst_done := false
var start_bytes := {}
var chats := 0
var deaths := 0
var rng := RandomNumberGenerator.new()
var _setup_started := 0


class Bot:
	var idx := 0
	var name := ""
	var city := ""
	var link: NetLink = null
	var state := "connect"       # connecting, register, registered, login, create, enter, play, away, done
	var t := 0.0
	var char_id := ""
	var heading := Vector2i(0, 1)
	var dir_left := 0
	var last_pos := Vector2i(-1, -1)
	var stuck := 0
	var next_chat := 0.0
	var next_friend := 0.0
	var sent_login_msec := 0
	var lobby_ms := -1.0
	var enter_ms := -1.0
	var attack_turn := false
	var dead_counted := false


func _initialize() -> void:
	Engine.max_fps = 60
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var key: String = args[i]
		var value: String = args[i + 1] if i + 1 < args.size() else ""
		match key:
			"--port": port = int(value)
			"--n": n = int(value)
			"--seconds": seconds = float(value)
			"--burst": burst_n = int(value)
			"--cities": cities = Array(value.split(",", false))
			"--stay":
				stay = true
				i += 1
				continue
			"--prefix": prefix = value
			"--spacing": spacing = float(value)
			"--go-file": go_file = value
			"--wire2": want_wire2 = value in ["1", "true", "on"]
			_:
				printerr("unknown option %s" % key)
				quit(2)
				return
		i += 2
	rng.seed = 4242
	for k in range(n + burst_n):
		var b := Bot.new()
		b.idx = k
		b.name = _name(k)
		b.city = cities[k % cities.size()]
		if k < n:
			bots.append(b)
		else:
			burst_bots.append(b)
	print("bots: %d on port %d, %.0f s, cities %s" % [n, port, seconds, str(cities)])


## A name of letters only ("Lbaa", "Lbab", ...): the character and the account.
func _name(k: int) -> String:
	return prefix + char(97 + (k / 676) % 26) + char(97 + (k / 26) % 26) + char(97 + k % 26)


func _process(delta: float) -> bool:
	t_phase += delta
	match phase:
		"setup":
			_setup(delta)
		"warm":
			_drive(bots, delta)
			if go_file != "" and not FileAccess.file_exists(go_file):
				t_phase = 0.0
				return false
			if t_phase >= 8.0:
				_start_measure()
		"measure":
			_drive(bots, delta)
			_drive(burst_bots, delta)
			t_measure += delta
			if not burst_done and t_measure >= seconds * 0.5:
				_burst()
			if t_measure >= seconds:
				print("MEASURE_END")
				phase = "ending"
				t_phase = 0.0
		"ending":
			# Hold on for the runner to read the server's stats.
			_drive(bots, delta)
			if t_phase >= 2.5:
				_finish()
	return false


# --- setting up: accounts and characters, one connection every 0.2 s ----------

func _setup(delta: float) -> void:
	var all: Array = bots + burst_bots
	if _setup_started < all.size() and t_phase >= spacing * _setup_started:
		_connect(all[_setup_started])
		_setup_started += 1
	var ready := 0
	for b in all:
		_step_setup(b, delta)
		if b.state == "play" or b.state == "registered":
			ready += 1
	if ready >= all.size():
		print("READY %d" % bots.size())
		# The burst bots have only made accounts: they leave until the burst.
		for b in burst_bots:
			b.link.close()
			b.state = "away"
		phase = "warm"
		t_phase = 0.0
	elif t_phase > maxf(240.0, spacing * all.size() * 3.0 + 120.0):
		print("FAIL setup took too long: %d of %d ready" % [ready, all.size()])
		quit(1)


func _connect(b: Bot) -> void:
	b.link = NetLink.new()
	b.link.want_wire2 = want_wire2
	b.link.connect_to("ws://127.0.0.1:%d" % port)
	b.state = "connecting"
	b.t = 0.0


func _pw(b: Bot) -> String:
	return "load-test-pw-%s" % b.name


func _step_setup(b: Bot, delta: float) -> void:
	if b.link == null:
		return
	if phase == "setup":
		b.link.advance(delta)
		b.t += delta
	var l: NetLink = b.link
	match b.state:
		"connecting":
			if l.phase == "auth":
				l.register(b.name, _pw(b), "%s@example.com" % b.name.to_lower())
				b.state = "register"
		"register":
			if not l.result.is_empty():
				if not l.result.get("ok", false):
					print("FAIL register %s: %s" % [b.name, str(l.result)])
					quit(1)
					return
				if b.idx >= n:
					b.state = "registered"   # burst bots stop here
					return
				l.login(b.name, _pw(b))
				b.state = "login"
		"login":
			if l.phase == "lobby":
				if b.sent_login_msec > 0:
					b.lobby_ms = float(Time.get_ticks_msec() - b.sent_login_msec)
				_make_or_enter(b)
			elif l.phase == "closed":
				print("FAIL %s closed at login: %s" % [b.name, l.kicked])
				quit(1)
		"create":
			if not l.result.is_empty():
				if not l.result.get("ok", false) or str(l.result.get("id", "")) == "":
					print("FAIL create %s: %s" % [b.name, str(l.result)])
					quit(1)
					return
				b.char_id = str(l.result["id"])
				l.enter(b.char_id)
				b.state = "enter"
				b.t = 0.0
		"enter":
			if l.phase == "playing" and l.snapshot() != null:
				b.enter_ms = b.t * 1000.0
				b.state = "play"
				b.next_chat = 10.0 + rng.randf() * 40.0
				b.next_friend = 20.0 + rng.randf() * 40.0
			elif l.phase == "closed":
				print("FAIL %s closed while entering: %s" % [b.name, l.kicked])
				quit(1)


func _make_or_enter(b: Bot) -> void:
	if b.char_id != "":
		b.link.enter(b.char_id)
		b.state = "enter"
		b.t = 0.0
		return
	b.link.create_character({"name": b.name, "class_id": CLASSES[b.idx % CLASSES.size()], "race_id": RACES[b.idx % RACES.size()],
		"gender": "male" if b.idx % 2 == 0 else "female", "head": 0, "side": "concord", "city": b.city})
	b.state = "create"


# --- the measured part --------------------------------------------------------

func _start_measure() -> void:
	for b in bots:
		start_bytes[b.idx] = b.link.recv_bytes
	phase = "measure"
	t_measure = 0.0
	print("MEASURE_START")


func _drive(list: Array, delta: float) -> void:
	for b in list:
		if b.link == null or b.state == "away" or b.state == "done":
			continue
		b.link.advance(delta)
		b.t += delta
		if b.state == "play":
			_play(b, delta)
			if b.link.phase == "closed":
				print("KICKED %s: %s" % [b.name, b.link.kicked])
				b.state = "done"
		else:
			_step_setup(b, delta)


func _burst() -> void:
	burst_done = true
	# Reconnect the five, one at a time, then log them all in in the same frame.
	var t0: int = Time.get_ticks_msec()
	for b in burst_bots:
		b.link = NetLink.new()
		b.link.connect_to("ws://127.0.0.1:%d" % port)
		var waited := 0
		while waited < 3000 and b.link.phase != "auth":
			b.link.advance(0.01)
			OS.delay_msec(10)
			waited += 10
		if b.link.phase != "auth":
			print("BURST connect failed for %s" % b.name)
	var sent: int = Time.get_ticks_msec()
	for b in burst_bots:
		if b.link.phase == "auth":
			b.link.login(b.name, _pw(b))
			b.state = "login"
			b.sent_login_msec = sent
	print("BURST %d logins sent together (connecting them took %d ms)" % [burst_bots.size(), sent - t0])


func _play(b: Bot, delta: float) -> void:
	var snap = b.link.snapshot()
	if snap == null or snap.me == null:
		return
	var me = snap.me
	if not me.alive or me.ghost:
		if not b.dead_counted:
			b.dead_counted = true
			deaths += 1
		return
	b.dead_counted = false
	b.next_chat -= delta
	b.next_friend -= delta
	if b.next_chat <= 0.0:
		b.next_chat = 20.0 + rng.randf() * 40.0
		b.link.chat("zone" if rng.randf() < 0.6 else "say", "", "hello from %s, %d" % [b.name, rng.randi() % 1000])
		chats += 1
	if b.next_friend <= 0.0:
		b.next_friend = 60.0
		b.link.social_op("friend_add", _name((b.idx + 1) % n))
	var inc: Array = b.link.social_state.get("incoming", []) if "social_state" in b.link else []
	if not inc.is_empty():
		b.link.social_op("friend_accept", str(inc[0]))
	# What to do this beat: fight what is near, else walk.
	var foe = null
	var best := 9
	for id in snap.bodies:
		var o = snap.bodies[id]
		if o.kind == "npc" and o.hostile and o.alive:
			var d: int = maxi(absi(o.pos.x - me.pos.x), absi(o.pos.y - me.pos.y))
			if d < best:
				best = d
				foe = o
	if foe != null:
		var step := Vector2i(signi(foe.pos.x - me.pos.x), signi(foe.pos.y - me.pos.y))
		if best <= 1:
			b.attack_turn = not b.attack_turn
			if b.attack_turn:
				b.link.move(step)    # turns toward the creature (it blocks the step)
			else:
				b.link.attack()
		else:
			b.link.move(step)
		return
	_walk(b, snap, me)


func _walk(b: Bot, snap, me) -> void:
	if me.pos == b.last_pos:
		b.stuck += 1
	else:
		b.stuck = 0
		b.last_pos = me.pos
	if b.stuck > 12 or b.dir_left <= 0:
		b.dir_left = 20 + rng.randi() % 40
		var heading: Vector2i = Vector2i.ZERO if stay else _toward_exit(snap, me)
		if b.stuck > 12 or heading == Vector2i.ZERO:
			heading = Vector2i(rng.randi() % 3 - 1, rng.randi() % 3 - 1)
		b.heading = heading
		b.stuck = 0
	b.dir_left -= 1
	if b.heading != Vector2i.ZERO:
		b.link.move(b.heading)


## A step toward the nearest gate of the zone, when this is a city.
func _toward_exit(snap, me) -> Vector2i:
	var z = snap.zone
	if z == null or z.town == "":
		return Vector2i.ZERO
	var best := 1 << 30
	var at := Vector2i.ZERO
	for p in z.exits:
		if str(z.exits[p].get("kind", "")) != "gate":
			continue
		var d: int = absi(p.x - me.pos.x) + absi(p.y - me.pos.y)
		if d < best:
			best = d
			at = p
	if best == 1 << 30:
		return Vector2i.ZERO
	return Vector2i(signi(at.x - me.pos.x), signi(at.y - me.pos.y))


func _finish() -> void:
	var rates: Array = []
	var playing := 0
	var resyncs := 0
	var enter_ms := 0.0
	for b in bots:
		enter_ms += maxf(0.0, b.enter_ms)
		if b.state == "play":
			playing += 1
			rates.append(float(b.link.recv_bytes - int(start_bytes.get(b.idx, 0))) / t_measure)
			resyncs += b.link.resyncs
	rates.sort()
	var lobby: Array = []
	for b in burst_bots:
		lobby.append(int(b.lobby_ms))
	print("RESULT bots=%d playing=%d window_s=%.0f down_bytes_per_s_avg=%.0f median=%.0f max=%.0f chats=%d deaths=%d resyncs=%d enter_ms_avg=%.0f burst_login_ms=%s" % [
		bots.size(), playing, t_measure, _avg(rates), rates[rates.size() / 2] if not rates.is_empty() else 0.0,
		rates[rates.size() - 1] if not rates.is_empty() else 0.0, chats, deaths, resyncs, enter_ms / maxf(1.0, float(bots.size())), str(lobby)])
	for b in bots + burst_bots:
		if b.link != null:
			b.link.close()
	quit(0)


func _avg(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for x in a:
		s += float(x)
	return s / float(a.size())
