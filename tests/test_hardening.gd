extends "res://tests/base.gd"
## Hardening (docs/SERVER.md section 13, SV8): rate limits, the name filter,
## the checks of every intent, the admin token, backups, password reset.
## Server and clients over real sockets on localhost, time driven by hand.

const Wire = preload("res://sim/link/wire.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const NetServer = preload("res://server/net_server.gd")
const Accounts = preload("res://server/accounts.gd")
const Limits = preload("res://server/limits.gd")
const FakeMailer = preload("res://server/fake_mailer.gd")
const GameServer = preload("res://server/game_server.gd")
const NameFilter = preload("res://server/name_filter.gd")

const TESTS: Array[String] = [
	"test_limits_units",
	"test_login_lockout",
	"test_accounts_per_address",
	"test_intent_flood",
	"test_name_filter",
	"test_forged_over_the_wire",
	"test_server_address_typed",
	"test_backup_and_restore",
	"test_ops_scripts",
	"test_password_reset_accounts",
	"test_password_reset_over_the_wire",
	"test_email_confirmation",
]

var _dirs: Array = []


func _root() -> String:
	var dir: String = "%s/test_hard_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec()]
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


func test_server_address_typed() -> void:
	var O = load("res://view/online.gd")
	for pair in [["localhost", "ws://localhost:7777"], ["127.0.0.1:9000", "ws://127.0.0.1:9000"], ["192.168.1.5", "ws://192.168.1.5:7777"],
			["game.example.com", "wss://game.example.com"], ["wss://game.example.com/x", "wss://game.example.com/x"],
			["ws://a:1", "ws://a:1"], ["  game.example.com:8443 ", "ws://game.example.com:8443"], ["mybox", "ws://mybox:7777"]]:
		check(O._address(pair[0]) == pair[1], "%s becomes %s (%s)" % [pair[0], pair[1], O._address(pair[0])])


func _game(dir: String):
	var g = GameServer.new()
	var ok: bool = g.start({"data": dir, "world": linked_world(), "port": 0, "admin_port": 0, "hash_rounds": 50, "quiet": true})
	check(ok, "a server starts on %s" % dir.get_file())
	return g


func _run_game(g, clients: Array, done: Callable, max_ms: int = 5000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		g.process(0.05)
		for c in clients:
			c.advance(0.05)
		if done.call():
			return true
		OS.delay_msec(1)
	return false


func _sh(script: String, args: Array) -> Array:
	var out: Array = []
	var code: int = OS.execute("/bin/bash", [ProjectSettings.globalize_path("res://deploy/" + script)] + args, out, true)
	return [code, "".join(out)]


## The owner's local-server scripts: the off-machine copy (checked, pruned),
## start / status / stop of a real server process, and a restore rehearsal.
func test_ops_scripts() -> void:
	var data: String = _root()
	var backups: String = _root()
	var off: String = _root()
	DirAccess.make_dir_recursive_absolute(data + "/accounts_data")
	DirAccess.make_dir_recursive_absolute(backups)
	for n in ["20200101-000000", "20200102-000000", "20200103-000000"]:
		var f := FileAccess.open(backups + "/argentao-%s.tar.gz" % n, FileAccess.WRITE)
		f.store_string("backup " + n)
		f.close()
	# The newest backup goes off the machine and is checked.
	var r: Array = _sh("offsite.sh", [backups, off, "2"])
	check(r[0] == 0 and FileAccess.file_exists(off + "/argentao-20200103-000000.tar.gz"), "the newest backup is copied off (%s)" % str(r[1]).strip_edges())
	check(FileAccess.get_file_as_string(off + "/argentao-20200103-000000.tar.gz") == "backup 20200103-000000", "and arrives whole")
	_sh("offsite.sh", [backups, off, "2"])
	var f2 := FileAccess.open(backups + "/argentao-20200104-000000.tar.gz", FileAccess.WRITE)
	f2.store_string("backup 4")
	f2.close()
	_sh("offsite.sh", [backups, off, "2"])
	var f3 := FileAccess.open(backups + "/argentao-20200105-000000.tar.gz", FileAccess.WRITE)
	f3.store_string("backup 5")
	f3.close()
	_sh("offsite.sh", [backups, off, "2"])
	var kept: PackedStringArray = DirAccess.get_files_at(off)
	check(kept.size() == 2 and "argentao-20200105-000000.tar.gz" in kept and "argentao-20200104-000000.tar.gz" in kept, "a folder destination keeps the newest two: %s" % str(kept))
	check(_sh("offsite.sh", [off + "/nothing-here", off])[0] != 0, "no backup, no copy")
	# A real server through the controller, then a rehearsal on a backup of it.
	var ctl: String = ProjectSettings.globalize_path("res://tools/server_ctl.sh")
	var env_data: String = data
	var run := func(args: Array) -> Array:
		var out: Array = []
		var code: int = OS.execute("/bin/bash", ["-c", "ARGENTAO_DATA='%s' ARGENTAO_ADMIN_PORT=17982 '%s' %s 2>&1" % [env_data, ctl, " ".join(args)]], out, true)
		return [code, "".join(out)]
	check(run.call(["status"])[0] == 1, "status says not running before a start")
	r = run.call(["start", "--port", "17981", "--admin-port", "17982", "--hash-rounds", "1000"])
	check(r[0] == 0, "start brings the server up (%s)" % str(r[1]).strip_edges().right(120))
	r = run.call(["status"])
	check(r[0] == 0 and str(r[1]).contains("running") and str(r[1]).contains("tick"), "status shows it running with its ticks")
	check(run.call(["start", "--port", "17981", "--admin-port", "17982"])[1].contains("already running"), "a second start does nothing")
	var made: Array = _sh("backup.sh", [data, backups, "9"])
	check(made[0] == 0, "a backup of the live server (%s)" % str(made[1]).strip_edges().right(80))
	r = run.call(["stop"])
	check(r[0] == 0 and run.call(["status"])[0] == 1, "stop ends it and status agrees")
	var rh: Array = []
	var rcode: int = OS.execute("/bin/bash", [ProjectSettings.globalize_path("res://deploy/rehearse.sh"), str(made[1]).strip_edges(), "17983", "17984"], rh, true)
	check(rcode == 0 and "".join(rh).contains("REHEARSAL OK"), "the rehearsal restores the backup and starts a server on it (%s)" % "".join(rh).strip_edges().right(120))
	_cleanup()


func test_backup_and_restore() -> void:
	var a: String = _root()
	var b: String = _root()
	var backups: String = _root()
	var g = _game(a)
	var c = _client(g.net)
	check(_run_game(g, [c], func(): return c.phase == "auth"), "a client connects")
	c.register("Saver", "correct horse", "s@example.com")
	_run_game(g, [c], func(): return not c.result.is_empty())
	c.login("Saver", "correct horse")
	_run_game(g, [c], func(): return c.phase == "lobby")
	c.create_character({"name": "Kept", "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"})
	_run_game(g, [c], func(): return not c.result.is_empty())
	c.enter(str(c.result["id"]))
	check(_run_game(g, [c], func(): return c.phase == "playing" and c.snapshot() != null), "the character plays")
	for i in range(30):
		c.move(Vector2i(0, 1))
		_run_game(g, [c], func(): return false, 30)
	var tick: int = g.world.tick
	c.logout()
	_run_game(g, [c], func(): return c.phase == "lobby")
	c.close()
	g.shutdown()
	check(FileAccess.file_exists(a + "/world/meta.json"), "the server left its files")
	# The moderation files (bans, reports, penalties, the log, the owner's lists,
	# a friends file) and things that must stay out (token, logs, STOP).
	DirAccess.make_dir_recursive_absolute(a + "/accounts_data/social")
	DirAccess.make_dir_recursive_absolute(a + "/logs")
	for f in ["bans.json", "reports.json", "penalties.json", "moderation.log", "moderation.log.1", "trades.log", "trades.log.1", "trade_pending.json", "blocked_names.txt", "min_version.json", "accounts_data/social/saver.json", "admin_token", "STOP", "logs/server.log"]:
		var fh := FileAccess.open(a + "/" + f, FileAccess.WRITE)
		fh.store_string('{"k":"%s"}' % f if f.ends_with(".json") else "keep " + f)
		fh.close()
	# Old backups in the folder: the newest `keep` stay.
	DirAccess.make_dir_recursive_absolute(backups)
	for n in ["20200101-000000", "20200102-000000", "20200103-000000"]:
		FileAccess.open(backups + "/argentao-%s.tar.gz" % n, FileAccess.WRITE).close()
	var r: Array = _sh("backup.sh", [a, backups, "2"])
	check(r[0] == 0, "the backup script runs (%s)" % str(r[1]).strip_edges())
	var made: String = str(r[1]).strip_edges().get_file()
	check(made.begins_with("argentao-") and FileAccess.file_exists(backups + "/" + made), "and names its file with the date: %s" % made)
	var left: PackedStringArray = DirAccess.get_files_at(backups)
	check(left.size() == 2 and made in left and not "argentao-20200101-000000.tar.gz" in left, "only the newest two are kept: %s" % str(left))
	# Restore into an empty folder and load it.
	r = _sh("restore.sh", [backups + "/" + made, b])
	check(r[0] == 0, "the restore script runs (%s)" % str(r[1]).strip_edges())
	check(not FileAccess.file_exists(b + "/admin_token") and not FileAccess.file_exists(b + "/STOP") and not FileAccess.file_exists(b + "/logs/server.log"), "the admin token, STOP and the logs stay out")
	var wanted := true
	for f in ["bans.json", "reports.json", "penalties.json", "moderation.log", "moderation.log.1", "trades.log", "trades.log.1", "trade_pending.json", "blocked_names.txt", "min_version.json", "accounts_data/social/saver.json"]:
		wanted = wanted and FileAccess.file_exists(b + "/" + f) and FileAccess.get_file_as_string(b + "/" + f) == ('{"k":"%s"}' % f if f.ends_with(".json") else "keep " + f)
	check(wanted, "the bans, reports, penalties, moderation log, owner's lists and friends file come back whole")
	var g2 = _game(b)
	check(g2.world.tick >= tick, "the world comes back at its tick (%d, saved at %d)" % [g2.world.tick, tick])
	var chars: Array = g2.accounts.characters("Saver")
	check(chars.size() == 1 and chars[0]["name"] == "Kept", "the account and its character are there")
	var c2 = _client(g2.net)
	check(_run_game(g2, [c2], func(): return c2.phase == "auth"), "a client connects to the restored server")
	c2.login("Saver", "correct horse")
	check(_run_game(g2, [c2], func(): return c2.phase == "lobby"), "the same password logs in")
	c2.enter(str(c2.characters[0]["id"]))
	check(_run_game(g2, [c2], func(): return c2.phase == "playing" and c2.snapshot() != null) and c2.snapshot().me.display_name == "Kept", "and the character enters")
	c2.close()
	g2.shutdown()
	# A restore over existing files moves them aside; a bad file is refused.
	r = _sh("restore.sh", [backups + "/" + made, b])
	check(r[0] == 0 and Array(DirAccess.get_directories_at(b)).any(func(d): return d.begins_with("accounts_data.before-restore")), "restoring over a folder keeps the old files aside")
	var bad: String = backups + "/bad.tar.gz"
	var junk := FileAccess.open(bad, FileAccess.WRITE)
	junk.store_string("not a tar")
	junk.close()
	check(_sh("restore.sh", [bad, b])[0] != 0, "a file that is not a backup is refused")
	_cleanup()


func test_password_reset_accounts() -> void:
	var a = Accounts.new(_root(), 50)
	check(a.create_account("Forgot", "old password", "f@example.com")["ok"], "an account")
	check(not a.begin_reset("Nobody", 1000)["ok"], "no code for an unknown account")
	var made: Dictionary = a.begin_reset("Forgot", 1000)
	check(made["ok"] and made["code"].length() == 14 and made["email"] == "f@example.com", "a code like ABCD-EFGH-JKLM is made (%s)" % made.get("code", ""))
	var raw: String = FileAccess.get_file_as_string(a._account_path("Forgot"))
	check(not raw.contains(made["code"]) and not raw.contains(made["code"].replace("-", "")) and raw.contains("\"reset\""), "only a salted hash of it is stored")
	check(a.check_reset("Forgot", made["code"].to_lower().replace("-", " "), 1000) == "", "the code is read however it is typed")
	check(a.check_reset("Forgot", made["code"], 1000 + Accounts.RESET_SECONDS + 1) != "", "it runs out after 30 minutes")
	check(a.check_reset("Forgot", made["code"], 1000) != "", "and an old one is dropped")
	made = a.begin_reset("Forgot", 5000)
	for i in range(Accounts.RESET_TRIES):
		check(a.check_reset("Forgot", "AAAA-AAAA-AAAA", 5000) != "", "wrong code %d is refused" % (i + 1))
	check(a.check_reset("Forgot", made["code"], 5000) != "", "five wrong tries kill the code, the right one too")
	made = a.begin_reset("Forgot", 9000)
	var h: String = Accounts.hash_new("brand new password", 50)
	check(a.finish_reset("Forgot", h, 9000) and a.login("Forgot", "brand new password")["ok"], "finishing sets the new password")
	check(not a.finish_reset("Forgot", h, 9000) and a.check_reset("Forgot", made["code"], 9000) != "", "and spends the code: it works once")
	check(not a.login("Forgot", "old password")["ok"], "the old password no longer works")
	check(not a.account("Forgot").has("reset") and not a.account("Forgot").has("hash"), "the account's public view has neither")
	_cleanup()


## Email confirmation of a new account (SERVER 13.12): the code is mailed at
## registration, a login before it has the code "unconfirmed" and no session,
## CONFIRM confirms and logs in, RESEND is rate limited with no leak, the code
## works once and dies after 5 wrong tries, an older account loads as confirmed,
## and an account never confirmed is deleted after 7 days (name and address free).
func test_email_confirmation() -> void:
	var s = _server()
	s.confirm_required = true
	var mail = FakeMailer.new()
	s.mailer = mail
	var clock := [1000000]
	s.unix_now = func(): return clock[0]
	var c = _client(s)
	check(_auth(s, c), "connected")
	var r: Dictionary = _ask(s, c, func(): c.register("Newbie", "a password!!", "n@example.com"))
	check(r["ok"] and r.get("confirm", false) == true and mail.sent.size() == 1 and mail.sent[0]["to"] == "n@example.com", "registering mails a code")
	var code: String = mail.last_code()
	check(code.length() == 14 and not s.accounts.is_confirmed("Newbie"), "the code has the reset format; the account is not confirmed")
	_steps(s, 160)
	r = _ask(s, c, func(): c.login("Newbie", "a password!!"))
	check(not r["ok"] and r.get("code", "") == "unconfirmed" and c.phase == "auth", "a login with the right password is refused with the code unconfirmed and no session")
	_steps(s, 160)
	r = _ask(s, c, func(): c.login("Newbie", "wrong password"))
	check(not r["ok"] and r.get("code", "") == "" and r["error"].contains("Wrong name"), "a wrong password is still just wrong")
	r = _ask(s, c, func(): c.resend_code("Ghost"))
	check(r["ok"] and r["message"].contains("If that account") and mail.sent.size() == 1, "RESEND for an unknown account: the same answer, no mail")
	_steps(s, 6000)
	r = _ask(s, c, func(): c.resend_code("Newbie"))
	check(r["ok"] and mail.sent.size() == 2, "RESEND for a waiting account sends a new code")
	var second: String = mail.last_code()
	r = _ask(s, c, func(): c.resend_code("Newbie"))
	check(not r["ok"] and r["error"].contains("Too many"), "and asking again at once is limited")
	# The gap is the confirmation's own: a reset for the same account is not held by it.
	check(s.limits.reset_allowed("10.9.9.9", "Newbie") and not s.limits.reset_allowed("10.9.9.9", "Newbie"), "a password reset is not held up by the resend's gap, and has its own")
	r = _ask(s, c, func(): c.confirm_account("Newbie", code))
	check(not r["ok"] and r["error"].contains("wrong or has run out"), "the first code was replaced by the second")
	r = _ask(s, c, func(): c.confirm_account("Newbie", second))
	check(r["ok"] and c.phase == "lobby" and s.accounts.is_confirmed("Newbie"), "the right code confirms and logs in (%s)" % str(r.get("error", "")))
	var d = _client(s)
	check(_auth(s, d), "another client")
	r = _ask(s, d, func(): d.confirm_account("Newbie", second))
	check(not r["ok"], "the code works once")
	_steps(s, 160)
	r = _ask(s, d, func(): d.login("Newbie", "a password!!"))
	check(r["ok"], "afterwards the account logs in normally")
	c.close()
	d.close()
	# Five wrong tries kill a code; an old one is refused.
	var e = _client(s)
	check(_auth(s, e), "a third client")
	_ask(s, e, func(): e.register("Slowpoke", "a password!!", "s@example.com"))
	var slow: String = mail.last_code()
	for i in range(Accounts.RESET_TRIES):
		s.ticks += 20 * 400
		_ask(s, e, func(): e.confirm_account("Slowpoke", "AAAA-AAAA-AAAA"))
	s.ticks += 20 * 400
	r = _ask(s, e, func(): e.confirm_account("Slowpoke", slow))
	check(not r["ok"], "five wrong tries kill the code, the right one too")
	e.close()
	# An older account (no "confirmed" key) is confirmed; the unconfirmed one is purged after 7 days.
	check(s.accounts.is_confirmed("Newbie") and not s.accounts.is_confirmed("Slowpoke") and s.accounts.unconfirmed_count() == 1, "one account waits")
	check(s.accounts.purge_unconfirmed(int(Time.get_unix_time_from_system()) + 6 * 86400, 7 * 86400).is_empty(), "6 days: kept")
	var gone: Array = s.accounts.purge_unconfirmed(int(Time.get_unix_time_from_system()) + 8 * 86400, 7 * 86400)
	check(gone == ["Slowpoke"] and not s.accounts.has_account("Slowpoke") and s.accounts.has_account("Newbie"), "8 days: the unconfirmed one is deleted, the confirmed one stays")
	check(s.accounts.check_new("Slowpoke", "a password!!", "s@example.com") == "", "its name is free again")
	s.shutdown()
	_cleanup()


func test_password_reset_over_the_wire() -> void:
	var s = _server()
	var mail = FakeMailer.new()
	s.mailer = mail
	var clock := [1000000]
	s.unix_now = func(): return clock[0]
	var c = _client(s)
	check(_auth(s, c), "connected")
	check(_ask(s, c, func(): c.register("Resetty", "old password", "r@example.com"))["ok"], "an account")
	var r: Dictionary = _ask(s, c, func(): c.request_reset("Ghost"))
	check(r["ok"] and r["message"].contains("If that account") and mail.sent.is_empty(), "an unknown account gets the same answer and no mail")
	r = _ask(s, c, func(): c.request_reset("Resetty"))
	check(r["ok"] and r["message"].contains("If that account") and mail.sent.size() == 1 and mail.sent[0]["to"] == "r@example.com", "a known one gets it too, and the mail goes to its address")
	var code: String = mail.last_code()
	check(code.length() == 14, "the mail holds the code (%s)" % code)
	r = _ask(s, c, func(): c.request_reset("Resetty"))
	check(not r["ok"] and r["error"].contains("Too many"), "asking again at once is refused: %s" % r["error"])
	r = _ask(s, c, func(): c.reset_password("Resetty", "ZZZZ-ZZZZ-ZZZZ", "new password!"))
	check(not r["ok"] and r["error"].contains("wrong or has run out"), "a wrong code is refused: %s" % r["error"])
	r = _ask(s, c, func(): c.reset_password("Resetty", code, "short"))
	check(not r["ok"] and r["error"].contains("at least"), "a short password is refused")
	r = _ask(s, c, func(): c.reset_password("Resetty", code, "new password!"))
	check(r["ok"] and r["message"].contains("changed"), "the right code sets the password: %s" % str(r.get("error", "")))
	r = _ask(s, c, func(): c.reset_password("Resetty", code, "another one!!"))
	check(not r["ok"], "the code works once")
	_steps(s, 160)
	r = _ask(s, c, func(): c.login("Resetty", "old password"))
	check(not r["ok"], "the old password is gone")
	_steps(s, 400)
	r = _ask(s, c, func(): c.login("Resetty", "new password!"))
	check(r["ok"], "the new one logs in (%s)" % str(r.get("error", "")))
	c.close()
	# A mail that fails changes nothing the player sees; a code that is late is refused.
	var d = _client(s)
	check(_auth(s, d), "another client connects")
	mail.fail = true
	s.ticks += 20 * 400
	r = _ask(s, d, func(): d.request_reset("Resetty"))
	check(r["ok"] and r["message"].contains("If that account"), "a mail that could not be sent looks the same from outside")
	mail.fail = false
	s.ticks += 20 * 400
	r = _ask(s, d, func(): d.request_reset("Resetty"))
	var late: String = mail.last_code()
	clock[0] += Accounts.RESET_SECONDS + 5
	r = _ask(s, d, func(): d.reset_password("Resetty", late, "yet another!"))
	check(not r["ok"], "a code used after 30 minutes is refused")
	d.close()
	s.shutdown()
	_cleanup()
