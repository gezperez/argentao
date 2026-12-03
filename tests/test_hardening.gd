extends "res://tests/base.gd"
## Hardening (docs/SERVER.md section 13, SV8): rate limits, the name filter,
## the checks of every intent, the admin token, backups, password reset.
## Server and clients over real sockets on localhost, time driven by hand.

const Wire = preload("res://sim/link/wire.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const NetServer = preload("res://server/net_server.gd")
const Accounts = preload("res://server/accounts.gd")
const Limits = preload("res://server/limits.gd")
const NameFilter = preload("res://server/name_filter.gd")

const TESTS: Array[String] = [
	"test_limits_units",
	"test_login_lockout",
	"test_accounts_per_address",
	"test_intent_flood",
	"test_name_filter",
	"test_forged_over_the_wire",
]

var _dirs: Array = []


func _root() -> String:
	var dir: String = "%s/test_hard_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), _dirs.size()]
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


func _server():
	var w = linked_world()
	w.remove_player(w.player.id)
	var a = Accounts.new(_root(), 50)
	var s = NetServer.new(w, a, 1200)
	check(s.listen(0) > 0, "the server listens")
	return s


func _client(s):
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % s.port)
	return c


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


func _auth(s, c) -> bool:
	return _until(s, [c], func(): return c.phase == "auth")


func _ask(s, c, what: Callable) -> Dictionary:
	what.call()
	_until(s, [c], func(): return not c.result.is_empty())
	return c.result


func _steps(s, n: int) -> void:
	for i in range(n):
		s.poll()
		s.step()


func test_limits_units() -> void:
	var l = Limits.new()
	l.intent_rate = 10.0
	l.intent_burst = 20.0
	var got := 0
	for i in range(50):
		if l.take_intent("a"):
			got += 1
	check(got == 20, "a burst of 50 intents gets the burst of 20 through (%d)" % got)
	l.now = 1.0
	got = 0
	for i in range(50):
		if l.take_intent("a"):
			got += 1
	check(got == 10, "a second later 10 more (%d)" % got)
	check(l.take_intent("b"), "another connection has its own bucket")
	check(l.login_wait("Ann", "1.2.3.4") == 0.0, "no lockout at first")
	for i in range(3):
		l.login_failed("Ann", "1.2.3.4")
	check(is_equal_approx(l.login_wait("ann", "9.9.9.9"), 5.0), "the third failure locks the account for 5 s, whatever the case or address")
	l.now = 6.0
	check(l.login_wait("Ann", "9.9.9.9") == 0.0, "and it ends")
	l.login_failed("Ann", "1.2.3.4")
	check(is_equal_approx(l.login_wait("Ann", "9.9.9.9"), 10.0), "the next failure doubles it")
	l.login_ok("Ann")
	check(l.login_wait("Ann", "9.9.9.9") == 0.0, "a good login clears it")
	for i in range(12):
		l.login_failed("n%d" % i, "5.5.5.5")
	check(l.login_wait("fresh", "5.5.5.5") > 0.0, "an address with 12 failures is locked, for any account")
	for i in range(5):
		check(l.create_allowed("7.7.7.7"), "creation %d allowed" % (i + 1))
	check(not l.create_allowed("7.7.7.7") and l.create_allowed("8.8.8.8"), "the sixth from one address is not, another address is")
	l.now = 4000.0
	check(l.create_allowed("7.7.7.7"), "an hour later it is again")


func test_login_lockout() -> void:
	var s = _server()
	var c = _client(s)
	check(_auth(s, c), "connected")
	check(_ask(s, c, func(): c.register("Lock", "correct horse", "l@example.com"))["ok"], "an account is made")
	for i in range(3):
		var r: Dictionary = _ask(s, c, func(): c.login("Lock", "wrong " + str(i)))
		check(not r["ok"] and r["error"].contains("Wrong"), "wrong password %d is said so" % (i + 1))
	var locked: Dictionary = _ask(s, c, func(): c.login("Lock", "correct horse"))
	check(not locked["ok"] and locked["error"].contains("Too many tries"), "then even the right password waits: %s" % locked["error"])
	_steps(s, 120)
	var later: Dictionary = _ask(s, c, func(): c.login("Lock", "correct horse"))
	check(later["ok"], "after the wait the right password works")
	c.close()
	s.shutdown()
	_cleanup()


func test_accounts_per_address() -> void:
	var s = _server()
	s.limits.create_max = 2
	var c = _client(s)
	check(_auth(s, c), "connected")
	check(_ask(s, c, func(): c.register("One", "correct horse", "a@example.com"))["ok"], "the first account is made")
	check(_ask(s, c, func(): c.register("Two", "correct horse", "b@example.com"))["ok"], "the second too")
	var r: Dictionary = _ask(s, c, func(): c.register("Three", "correct horse", "c@example.com"))
	check(not r["ok"] and r["error"].contains("Too many accounts"), "the third from this address is refused in words: %s" % r["error"])
	check(s.accounts.account("Three").is_empty(), "and not made")
	c.close()
	s.shutdown()
	_cleanup()


func _enter(s, c, name: String) -> bool:
	if not _auth(s, c):
		return false
	if not _ask(s, c, func(): c.register(name, "correct horse", name + "@example.com"))["ok"]:
		return false
	if not _ask(s, c, func(): c.login(name, "correct horse"))["ok"]:
		return false
	if not _ask(s, c, func(): c.create_character({"name": name, "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"}))["ok"]:
		return false
	var id: String = str(c.result["id"])
	c.enter(id)
	return _until(s, [c], func(): return c.phase == "playing" and c.snapshot() != null)


func test_intent_flood() -> void:
	var s = _server()
	var c = _client(s)
	check(_enter(s, c, "Flood"), "a player is in")
	# 20 packets of 32 moves at once: far past the rate.
	var list: Array = []
	for i in range(32):
		list.append(["move", [Vector2i(1, 0)]])
	for i in range(20):
		c._send(Wire.INTENTS, {"list": list})
	check(_until(s, [c], func(): return c.kicked != "" or c.phase == "closed"), "a flood is ended")
	check(c.kicked == "too fast", "and told it was too fast (%s)" % c.kicked)
	var d = _client(s)
	check(_enter(s, d, "Calm"), "another player enters")
	for i in range(40):
		d.move(Vector2i(0, 1))
		_until(s, [d], func(): return false, 5)
	check(d.phase == "playing", "an ordinary stream of moves is never limited")
	d.close()
	s.shutdown()
	_cleanup()


func test_name_filter() -> void:
	var f = NameFilter.new()
	check(f.load_file("res://server/blocked_names.txt") > 20, "the shipped list loads")
	check(f.check_name("Admin") != "" and f.check_name("a d m i n") != "" and f.check_name("4dm1n") != "", "a reserved name is refused, however it is dressed")
	check(f.check_name("Administrator Bob") == "", "a reserved name inside a longer one is fine")
	check(f.check_name("xxFuckxx") != "" and f.check_name("sh1t") != "", "an insult inside a name is refused")
	check(f.check_name("Thorin") == "" and f.check_name("Anna María") == "", "ordinary names pass")
	check(f.mask("you are a Sh1t ok") == "you are a **** ok", "chat masks the word: " + f.mask("you are a Sh1t ok"))
	check(f.mask("hello there") == "hello there", "and leaves clean text alone")
	var path: String = _root()
	DirAccess.make_dir_recursive_absolute(path)
	var file := FileAccess.open(path + "/extra.txt", FileAccess.WRITE)
	file.store_string("# mine\n=Zorro\nbadword\n")
	file.close()
	check(f.load_file(path + "/extra.txt") == 2 and f.check_name("Zorro") != "" and f.check_name("my badword") != "", "a list in the data folder adds to it")
	var s = _server()
	s.names.load_file("res://server/blocked_names.txt")
	var c = _client(s)
	check(_auth(s, c), "connected")
	var r: Dictionary = _ask(s, c, func(): c.register("Admin", "correct horse", "a@example.com"))
	check(not r["ok"] and r["error"].contains("reserved"), "an account called Admin is refused: %s" % r["error"])
	check(_ask(s, c, func(): c.register("Roberto", "correct horse", "r@example.com"))["ok"], "Roberto is made")
	check(_ask(s, c, func(): c.login("Roberto", "correct horse"))["ok"], "and logs in")
	r = _ask(s, c, func(): c.create_character({"name": "Hitler", "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"}))
	check(not r["ok"] and r["error"].contains("not allowed"), "a character with a blocked name is refused: %s" % r["error"])
	c.close()
	s.shutdown()
	_cleanup()


func test_forged_over_the_wire() -> void:
	var s = _server()
	var c = _client(s)
	check(_enter(s, c, "Forger"), "a player is in")
	var body = s.world.players[c.my_id]
	var gold: int = body.gold
	var inv: Dictionary = body.inventory.duplicate()
	var pos: Vector2i = body.pos
	var list: Array = [["move", Vector2i(1, 1)], ["teleport", Vector2i(3, 3)], ["equip", "iron_sword"], ["buy", "no_such_item"],
		["deposit_gold", 999999], ["move", [Vector2i(1, 1)]], ["cast", ["no_such_spell", Vector2i(1, 1)]], ["use_item", ["no_such_item"]],
		["withdraw_gold", [1000000]], ["set_hot", [99, "item", "x"]], "garbage", [1, 2, 3], ["say", ["x".repeat(500)]], ["attack", [5]]]
	c._send(Wire.INTENTS, {"list": list})
	_until(s, [c], func(): return false, 100)
	check(c.phase == "playing" and body.gold == gold and body.inventory == inv, "forged intents on the wire change nothing and the link stays up")
	check(s.world.players.has(c.my_id) and body.pos == pos, "and the body has not moved")
	var d = _client(s)
	check(_enter(s, d, "Other"), "another player enters")
	c._send(Wire.INTENTS, {"list": [["move", [Vector2i(0, 1)]]]})
	_until(s, [c, d], func(): return body.pos != pos, 1500)
	check(body.pos == pos + Vector2i(0, 1), "and a right intent still works")
	c.close()
	d.close()
	s.shutdown()
	_cleanup()
