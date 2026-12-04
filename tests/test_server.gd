extends "res://tests/base.gd"
## The headless server (docs/SERVER.md section 11, SV6): the log, the world's
## files, the clock and its catch-up, the admin channel, a restart, and a real
## server process stopped by a signal.

const GameServer = preload("res://server/game_server.gd")
const ServerLog = preload("res://server/server_log.gd")
const WorldStore = preload("res://server/world_store.gd")
const Bans = preload("res://server/bans.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const HttpMailer = preload("res://server/http_mailer.gd")
const Store = preload("res://server/store.gd")
const Accounts = preload("res://server/accounts.gd")

const TESTS: Array[String] = [
	"test_log_rotation",
	"test_account_lifecycle",
	"test_unique_character_names",
	"test_world_store",
	"test_clock_and_catch_up",
	"test_admin_commands",
	"test_load_line", "test_native_snap_flag",
	"test_admin_token",
	"test_bans_file",
	"test_ban_account",
	"test_ban_address",
	"test_bans_survive_restart",
	"test_http_mailer_requests",
	"test_http_mailer_failures",
	"test_http_mailer_in_the_server",
	"test_long_tick_alert",
	"test_restart_keeps_world_and_character",
	"test_world_save_in_pieces",
	"test_signal_stop_and_restart",
]

var _dirs: Array = []


func _root() -> String:
	# Never a folder anything else has used: a killed run leaves its folder
	# behind, and a new process may get the same pid (a stale account made
	# "Alice" a name already taken, so the test failed at once).
	var dir: String = ""
	while dir == "" or DirAccess.dir_exists_absolute(dir):
		dir = "%s/test_server_%d_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec(), randi() % 1000000]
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


func _small_world():
	var w = linked_world()
	w.remove_player(w.player.id)
	return w


func _game(dir: String, w = null, extra: Dictionary = {}):
	var g = GameServer.new()
	var cfg := {"data": dir, "world": w if w != null else _small_world(), "port": 0, "admin_port": -1, "hash_rounds": 50, "quiet": true}
	cfg.merge(extra)
	check(g.start(cfg), "the server starts")
	return g


func _run(g, clients: Array, done: Callable, max_ms: int = 6000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		g.process(0.05)
		for c in clients:
			c.advance(0.05)
		if done.call():
			return true
		OS.delay_msec(1)
	return false


func _enter(g, c, name: String, make: bool) -> bool:
	if not _run(g, [c], func(): return c.phase == "auth"):
		return false
	if make:
		c.register(name, "correct horse", name + "@example.com")
		if not _run(g, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
			return false
	c.login(name, "correct horse")
	if not _run(g, [c], func(): return c.phase == "lobby"):
		return false
	if make:
		c.create_character({"name": name, "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"})
		if not _run(g, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
			return false
		c.enter(c.result["id"])
	else:
		c.enter(c.characters[0]["id"])
	return _run(g, [c], func(): return c.phase == "playing" and c.snapshot() != null)


## Deleting a character or an account leaves no dead name or entry behind.
func test_account_lifecycle() -> void:
	var dir: String = _root()
	var g = _game(dir)
	var acc = g.accounts
	var net = g.net
	for n in ["alice", "bob", "carol"]:
		check(acc.add_account(n, "x", n + "@example.com")["ok"], "%s exists" % n)
	var mk := func(account: String, cname: String) -> String:
		return acc.create_character(account, {"player": {"class_id": "warrior", "display_name": cname}})["id"]
	var aria: String = mk.call("alice", "Aria")
	var aria2: String = mk.call("alice", "Aria2")
	var bo: String = mk.call("bob", "Bo")
	var cy: String = mk.call("carol", "Cy")
	var soc = net.social
	soc.data("bob")["friends"] = [{"name": "Aria", "account": "alice"}, {"name": "Cy", "account": "carol"}]
	soc.data("bob")["incoming"] = [{"name": "Aria", "account": "alice"}]
	soc._save("bob")
	soc.data("carol")["friends"] = [{"name": "Aria", "account": "alice"}, {"name": "Bo", "account": "bob"}]
	soc.data("carol")["muted"] = [{"name": "Bo", "account": "bob"}]
	soc._save("carol")
	soc.data("alice")["friends"] = [{"name": "Bo", "account": "bob"}]
	soc._save("alice")
	check(net.delete_character("alice", aria) == "", "a character is deleted")
	check(not soc.data("bob")["friends"].any(func(e): return e["name"] == "Aria"), "its name left bob's friends at once")
	# While a character is in the world, it cannot be deleted.
	net.play.online[aria2] = {"account": "alice", "player": 999}
	check(net.delete_character("alice", aria2) != "" and acc.has_character("alice", aria2), "a character in the world is refused")
	net.play.online.erase(aria2)
	check(net.delete_character("alice", aria2) == "", "and deleted once it is out")
	check(soc.data("bob")["incoming"].is_empty(), "and the request from Aria is gone")
	check(not soc.data("carol")["friends"].any(func(e): return e["name"] == "Aria") and soc.data("carol")["friends"].size() == 1, "and carol's; her other friend stays")
	check(Store.read_json(dir + "/accounts_data/social/bob.json")["friends"].size() == 1, "the files were written")
	check(net.delete_character("alice", "cnope") == "No such character.", "an unknown id says so")
	# Bob goes: an account.
	net.bans.add_account("bob", "test", 1)
	net.reports.add(1000, "Cy", "carol", "Bo", "bob", "rude", [])
	net.reports.add(1000, "Bo", "bob", "Cy", "carol", "rude", [])
	var r: String = net.delete_account("bob")
	check(r.contains("1 characters") and r.contains("1 open reports closed"), "the summary: %s" % r)
	check(not acc.has_account("bob") and not FileAccess.file_exists(dir + "/accounts_data/characters/%s.json" % bo), "the account and its character files are gone")
	check(soc.data("alice")["friends"].is_empty() and soc.data("carol")["friends"].is_empty() and soc.data("carol")["muted"].is_empty(), "bob is in nobody's friends, requests or mutes")
	check(not FileAccess.file_exists(dir + "/accounts_data/social/bob.json"), "his friends file is gone")
	check(net.bans.account_banned("bob"), "his ban stays")
	check(net.reports.open_count() == 1 and net.reports.list[0]["closed"] and net.reports.list[0].get("note", "") == "account deleted", "the report about him is closed, the one he filed stays open")
	check(net.delete_account("bob") == "", "a second time finds nothing")
	# The admin command.
	check(g.command("delete account carol").begins_with("usage"), "the command wants its confirmation")
	check(g.command("delete account carol yes").begins_with("deleted account carol") and not acc.has_account("carol"), "the command deletes")
	check(acc.has_account("alice") and cy != "", "other accounts are untouched")
	g.shutdown()
	_cleanup()


## Character names are unique without regard to case; a deleted character
## frees its name; twins from older files get a number at load.
func test_unique_character_names() -> void:
	var dir: String = _root()
	var g = _game(dir)
	var acc = g.accounts
	for n in ["alice", "bob"]:
		acc.add_account(n, "x", n + "@example.com")
	var mk := func(account: String, cname: String) -> Dictionary:
		return acc.create_character(account, {"player": {"class_id": "warrior", "display_name": cname}})
	var first: Dictionary = mk.call("alice", "Aria")
	check(first["ok"], "the first Aria is made")
	var again: Dictionary = mk.call("bob", "aria")
	check(not again["ok"] and again["code"] == "name_taken" and again["error"] == Accounts.NAME_TAKEN, "aria, any case, is refused with a clear message")
	check(not mk.call("alice", " ARIA ")["ok"], "even from the same account, with spaces about")
	check(mk.call("bob", "Ariadne")["ok"], "a different name is fine")
	check(acc.name_taken("aRiA") and not acc.name_taken("Nobody"), "name_taken sees it")
	# Deleting frees the name.
	check(g.net.delete_character("alice", first["id"]) == "", "Aria is deleted")
	check(mk.call("bob", "Aria")["ok"], "and the name is free again")
	# Twins from before: two files with one name, a new Accounts reads them.
	var other: Dictionary = mk.call("alice", "Zed")
	var twin: Dictionary = mk.call("bob", "Zeta")
	var f: String = dir + "/accounts_data/characters/%s.json" % twin["id"]
	var data: Dictionary = Store.read_json(f)
	data["player"]["display_name"] = "zed"
	Store.write_json(f, data)
	g.net.social.data("alice")["friends"] = [{"name": "zed", "account": "bob"}, {"name": "Zed", "account": "alice"}]
	var fresh = Accounts.new(dir + "/accounts_data", 50)
	var fixed: Array = fresh.fix_duplicate_names()
	check(fixed.size() == 1 and fixed[0]["account"] == "bob" and fixed[0]["new"] == "zed2", "the later twin gets a number: %s" % str(fixed))
	check(fresh.name_taken("zed2") and fresh.name_taken("Zed"), "both names are now taken once")
	check(fresh.characters("bob").any(func(c): return c["name"] == "zed2"), "and the character shows its new name")
	check(fresh.fix_duplicate_names().is_empty(), "a second pass changes nothing")
	# The old save brought in under a taken name gets a free one.
	acc.add_account("carol", "x", "c@example.com")
	var legacy: Dictionary = acc.import_legacy("carol", {"player": {"class_id": "warrior", "display_name": "Zed"}})
	check(legacy["ok"] and fresh.characters("carol").is_empty() or acc.characters("carol")[0]["name"] == "Zed2", "a legacy save with a taken name is numbered")
	g.shutdown()
	_cleanup()


func test_log_rotation() -> void:
	var dir: String = _root()
	var log = ServerLog.new(dir, 600, 3)
	log.echo = false
	for i in range(120):
		log.info("line %d of a log that grows and grows" % i)
	log.close()
	check(FileAccess.file_exists(dir + "/server.log") and FileAccess.file_exists(dir + "/server.log.1") and FileAccess.file_exists(dir + "/server.log.3"), "the log rotates by size")
	check(not FileAccess.file_exists(dir + "/server.log.4"), "and keeps only the number asked")
	check(FileAccess.get_file_as_string(dir + "/server.log").length() <= 600 + 80, "the live file stays near the limit")
	check(FileAccess.get_file_as_string(dir + "/server.log").contains("line 119"), "the newest line is in the live file")
	var again = ServerLog.new(dir, 600, 3)
	again.echo = false
	again.warn("after a restart")
	again.close()
	check(FileAccess.get_file_as_string(dir + "/server.log").contains("WARN  after a restart"), "a restart goes on writing the same file")
	_cleanup()


func test_world_store() -> void:
	var dir: String = _root()
	var w = _small_world()
	for i in range(50):
		w.step()
	var state: Dictionary = w.save_state(false)
	check(WorldStore.save(dir, state) and WorldStore.exists(dir), "a world is written as a folder of files")
	check(FileAccess.file_exists(dir + "/zones/overworld.json") and FileAccess.file_exists(dir + "/zones/cave.json"), "one file a zone")
	var back: Dictionary = WorldStore.load_all(dir)
	check(int(back["tick"]) == w.tick and back["zones"].size() == state["zones"].size(), "and read again whole")
	var w2 = _small_world()
	check(w2.load_world_state(back), "the world loads with no player in it")
	check(w2.tick == w.tick and w2.zones["overworld"]["entities"].size() == w.zones["overworld"]["entities"].size(), "the same tick and the same bodies")
	# Dice and ids carry on the same.
	for i in range(100):
		w.step()
		w2.step()
	check(w.rng.randi() == w2.rng.randi() and w.tick == w2.tick, "and the two worlds go on the same")
	# Only the changed zones are written the next time.
	w.save_state(false)
	var part: Dictionary = w.save_state(true)
	check(part["zones"].size() <= 1, "a second save keeps only what changed (%d zones)" % part["zones"].size())
	# A world that had players keeps none of them, and its teams lose them.
	var w3 = _small_world()
	var a = w3.add_player("overworld", Vector2i(5, 5), "warrior", "human", "A")
	var b = w3.add_player("overworld", Vector2i(6, 5), "warrior", "human", "B")
	preload("res://sim/ai/group.gd").form(w3, a, b)
	var st3: Dictionary = w3.save_state(false)
	var w4 = _small_world()
	check(w4.load_world_state(JSON.parse_string(JSON.stringify(st3))) and w4.groups.is_empty() and w4.players.is_empty(), "a team of players is not carried over")
	_cleanup()


func test_clock_and_catch_up() -> void:
	var g = _game(_root())
	var t0: int = g.world.tick
	check(g.process(0.05) == 1, "a tick's time makes a tick")
	check(g.process(0.2) == 4, "a longer wait catches up the ticks it made")
	check(g.process(0.01) == 0, "less than a tick makes none")
	var before: int = g.world.tick
	var ran: int = g.process(3.0)
	check(ran == GameServer.MAX_CATCHUP and g.world.tick == before + ran, "a three-second pause runs at most %d ticks" % GameServer.MAX_CATCHUP)
	check(g.skipped >= 50 and FileAccess.get_file_as_string(g.log.path()).contains("behind by"), "the rest is dropped and logged (%d ticks)" % g.skipped)
	check(g.process(0.05) <= 1, "and the next call is an ordinary one, not a burst")
	var total := 0
	for i in range(40):
		total += g.process(0.05)
	check(total >= 39 and total <= 41, "forty frames of a tick's time run forty ticks (%d)" % total)
	check(g.slowest_ms < GameServer.WARN_TICK_MS * 4, "ticks are timed (slowest %.1f ms)" % g.slowest_ms)
	g.shutdown()
	_cleanup()


func _admin(g, line: String, token: String = "") -> String:
	var peer := StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1", g.admin.port)
	var got := ""
	var sent := false
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		g.process(0.05)
		peer.poll()
		if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			if not sent:
				peer.put_data(("auth %s\n%s\n" % [token if token != "" else g.admin.token, line]).to_utf8_buffer() if token != "-" else (line + "\n").to_utf8_buffer())
				sent = true
			var n: int = peer.get_available_bytes()
			if n > 0:
				got += peer.get_utf8_string(n)
			if got.ends_with("ok\n"):
				break
		OS.delay_msec(1)
	peer.disconnect_from_host()
	return got.trim_suffix("ok\n").strip_edges()


func test_admin_token() -> void:
	var dir: String = _root()
	var g = _game(dir)
	var path: String = dir + "/admin_token"
	check(FileAccess.file_exists(path), "the server makes a token file on its first start")
	check(FileAccess.get_unix_permissions(path) & 63 == 0, "readable by its owner only (mode %o)" % FileAccess.get_unix_permissions(path))
	var token: String = FileAccess.get_file_as_string(path).strip_edges()
	check(token.length() >= 32 and g.admin.token == token, "a long random secret, the one the channel wants")
	check(_admin(g, "status").begins_with("tick "), "the right token is let in")
	check(_admin(g, "status", "wrong") == "denied", "a wrong token is denied")
	check(_admin(g, "stop", "-") == "denied" and not g.stopping, "a command with no token is denied and not run")
	g.shutdown()
	# A file others can read is tightened; the same secret is kept.
	FileAccess.set_unix_permissions(path, 420)
	var g2 = _game(dir)
	check(FileAccess.get_unix_permissions(path) & 63 == 0 and g2.admin != null and g2.admin.token == token, "a token file readable by others is set back to 0600 and kept")
	g2.shutdown()
	_cleanup()


## A web server of a few lines: answers each request with the next status of
## `codes` (200 when it is empty) and keeps what it was sent.
class FakeHttp:
	var tcp := TCPServer.new()
	var port := 0
	var codes: Array = []
	var requests: Array = []   # {"head", "body"}
	var _conn: StreamPeerTCP = null
	var _buf := PackedByteArray()

	func _init() -> void:
		tcp.listen(0, "127.0.0.1")
		port = tcp.get_local_port()

	func pump() -> void:
		if _conn == null and tcp.is_connection_available():
			_conn = tcp.take_connection()
			_buf = PackedByteArray()
		if _conn == null:
			return
		_conn.poll()
		var n: int = _conn.get_available_bytes()
		if n > 0:
			_buf.append_array(_conn.get_data(n)[1])
		var text: String = _buf.get_string_from_utf8()
		var split: int = text.find("\r\n\r\n")
		if split < 0:
			return
		var head: String = text.substr(0, split)
		var want := 0
		for line in head.split("\r\n"):
			if line.to_lower().begins_with("content-length:"):
				want = int(line.substr(15).strip_edges())
		var body_bytes: PackedByteArray = _buf.slice(head.to_utf8_buffer().size() + 4)
		if body_bytes.size() < want:
			return
		requests.append({"head": head, "body": body_bytes.get_string_from_utf8()})
		var code: int = int(codes.pop_front()) if not codes.is_empty() else 200
		_conn.put_data(("HTTP/1.1 %d X\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}" % code).to_utf8_buffer())
		_conn.disconnect_from_host()
		_conn = null

	func stop() -> void:
		tcp.stop()


## Runs the fake web server and the mailer's beat until `done` or the time is up.
func _mail_until(fake, m, done: Callable, max_ms: int = 8000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		fake.pump()
		m.poll()
		if done.call():
			return true
		OS.delay_msec(2)
	return false


func _http_mailer(provider: String, fake) -> Object:
	var m = HttpMailer.new()
	var why: String = m.configure({"provider": provider, "key": "secret-key-123", "from": "no-reply@example.org", "from_name": "IridiumAO", "base_url": "http://127.0.0.1:%d" % fake.port})
	check(why == "", "the settings are accepted (%s)" % why)
	m.retry_delay_ms = 0
	return m


func test_http_mailer_requests() -> void:
	var lines: Array = []
	var fake = FakeHttp.new()
	var m = _http_mailer("brevo", fake)
	m.log_to = func(level: String, text: String) -> void: lines.append(level + " " + text)
	check(m.send("alice@example.com", "Your code", "code: ABCD-1234") and m.pending() >= 1, "a mail is queued, not waited for")
	check(m.send("bob@example.com", "Second", "two"), "a second one waits its turn")
	check(_mail_until(fake, m, func(): return m.delivered == 2), "both are delivered")
	var r: Dictionary = fake.requests[0]
	check(r["head"].begins_with("POST /v3/smtp/email HTTP/1.1") and r["head"].to_lower().contains("api-key: secret-key-123"), "Brevo: POST to its path with the api-key header")
	var d = JSON.parse_string(r["body"])
	check(typeof(d) == TYPE_DICTIONARY and d["sender"]["email"] == "no-reply@example.org" and d["to"][0]["email"] == "alice@example.com" and d["subject"] == "Your code" and d["textContent"] == "code: ABCD-1234", "with sender, recipient, subject and text")
	check(JSON.parse_string(fake.requests[1]["body"])["to"][0]["email"] == "bob@example.com", "in the order they were sent")
	var joined: String = "\n".join(lines)
	check(not joined.contains("secret-key-123") and not joined.contains("alice@example.com") and joined.contains("a***@example.com"), "the log has neither the key nor the whole address")
	check(not m.describe().contains("secret-key-123") and m.describe().contains("2 sent"), "nor does describe()")
	m.shutdown()
	fake.stop()
	var fake2 = FakeHttp.new()
	var m2 = _http_mailer("resend", fake2)
	m2.send("carol@example.com", "Hi", "text body")
	check(_mail_until(fake2, m2, func(): return m2.delivered == 1), "Resend delivers")
	var r2: Dictionary = fake2.requests[0]
	var d2 = JSON.parse_string(r2["body"])
	check(r2["head"].begins_with("POST /emails HTTP/1.1") and r2["head"].to_lower().contains("authorization: bearer secret-key-123"), "Resend: its path and a bearer key")
	check(r2["head"].to_lower().contains("user-agent: iridiumao-server"), "with a User-Agent (Resend refuses requests without one)")
	check(d2["from"] == "IridiumAO <no-reply@example.org>" and d2["to"] == ["carol@example.com"] and d2["text"] == "text body", "with from, to and text")
	m2.shutdown()
	fake2.stop()
	var bad = HttpMailer.new()
	check(not bad.send("a@example.com", "s", "b"), "an unconfigured mailer sends nothing")
	check(bad.configure({"provider": "nope", "key": "k", "from": "a@b.c"}) != "" and bad.configure({"provider": "brevo", "key": "", "from": "a@b.c"}) != "" and bad.configure({"provider": "brevo", "key": "k", "from": "not an address"}) != "", "bad settings are named")
	check(not m.send("x@example.com\nBcc: y@example.com", "s", "b") and not m.send("", "s", "b") and not m.send("a b@example.com", "s", "b"), "an address with a line break or a space is refused")


func test_http_mailer_failures() -> void:
	var lines: Array = []
	var fake = FakeHttp.new()
	var m = _http_mailer("brevo", fake)
	m.log_to = func(level: String, text: String) -> void: lines.append(level + " " + text)
	# A wrong key (401) is not tried again; a server error (500) is, and works.
	fake.codes = [401]
	m.send("al@example.com", "s", "b")
	check(_mail_until(fake, m, func(): return m.failed == 1), "a refused mail is a failure")
	check(fake.requests.size() == 1 and "\n".join(lines).contains("warn mail to a***@example.com failed: HTTP 401"), "tried once, logged with the code, address masked")
	fake.codes = [500, 503, 200]
	m.send("b@example.com", "s", "b")
	check(_mail_until(fake, m, func(): return m.delivered == 1), "after two server errors the third try is delivered")
	check(fake.requests.size() == 4, "that was three tries (%d requests in all)" % fake.requests.size())
	fake.codes = [500, 500, 500]
	m.send("c@example.com", "s", "b")
	check(_mail_until(fake, m, func(): return m.failed == 2), "three server errors in a row give up")
	m.shutdown()
	fake.stop()
	# Nothing listening: a failure, not a hang.
	var dead = FakeHttp.new()
	var m2 = _http_mailer("resend", dead)
	dead.stop()
	m2.send("d@example.com", "s", "b")
	check(_mail_until(dead, m2, func(): return m2.failed == 1, 15000), "an unreachable service is a failure")
	m2.shutdown()


func test_http_mailer_in_the_server() -> void:
	var dir: String = _root()
	DirAccess.make_dir_recursive_absolute(dir)
	var fake = FakeHttp.new()
	var f := FileAccess.open(dir + "/mail.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"provider": "brevo", "key": "k-live", "from": "no-reply@example.org", "base_url": "http://127.0.0.1:%d" % fake.port}))
	f.close()
	var g = _game(dir)
	check(g.net.mailer.describe().begins_with("brevo as no-reply@example.org"), "the server uses mail.json")
	check(_admin(g, "mailtest nobody").begins_with("usage"), "mailtest wants an address")
	check(_admin(g, "mailtest me@example.com").begins_with("queued"), "mailtest queues a mail")
	check(_run(g, [], func():
		fake.pump()
		return g.net.mailer.delivered == 1), "and the server's own beat sends it")
	check(fake.requests.size() == 1, "one request reached the service")
	g.shutdown()
	fake.stop()
	# A damaged file is said, and the server goes on without mail.
	var dir2: String = _root()
	DirAccess.make_dir_recursive_absolute(dir2)
	var f2 := FileAccess.open(dir2 + "/mail.json", FileAccess.WRITE)
	f2.store_string("{\"provider\": \"nowhere\"}")
	f2.close()
	var g2 = _game(dir2)
	check(g2.net.mailer.describe() == "no mail service" and _admin(g2, "mailtest me@example.com").begins_with("no mail service"), "a bad mail.json leaves the server without mail")
	g2.shutdown()
	_cleanup()


func test_long_tick_alert() -> void:
	var g = _game(_root())
	for i in range(5):
		g.process(0.05)
	check(g.long_ticks > 0 or not _admin(g, "status").begins_with("ALERT"), "status is quiet while ticks are short")
	g.shutdown()
	var g2 = _game(_root(), null, {"warn_tick_ms": 0.0})
	for i in range(5):
		g2.process(0.05)
	check(g2.long_ticks >= 1, "ticks over the limit are counted (%d)" % g2.long_ticks)
	var status: String = _admin(g2, "status")
	check(status.begins_with("ALERT: a tick took") and status.contains("long ticks"), "and status raises an alert: %s" % status)
	g2.shutdown()
	# A pause past the catch-up cap is an alert too.
	var g3 = _game(_root())
	g3.process(0.05)
	g3.process(3.0)
	check(g3.skipped > 0 and _admin(g3, "status").contains("fell behind"), "a stall that dropped ticks is an alert")
	g3.shutdown()
	_cleanup()


func test_admin_commands() -> void:
	var g = _game(_root())
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_enter(g, c, "Alice", true), "a client plays")
	check(_admin(g, "who").begins_with("Alice (account Alice) level 1 in"), "who lists who is online")
	# Under load (other test processes) a tick can run long, and status then opens with an ALERT line: count the state, not the start.
	var status: String = _admin(g, "status")
	check(status.contains("tick ") and status.contains("1 playing"), "status says how it goes: %s" % status.substr(0, 120))
	check(_admin(g, "help").contains("kick"), "help lists the commands")
	check(_admin(g, "say hello everybody") == "told 1", "say tells everyone online")
	var heard: Array = []
	_run(g, [c], func():
		for ev in c.take_events():
			if ev.get("type") == "info" and str(ev.get("text", "")) == "[Server] hello everybody":
				heard.append(ev)
		return not heard.is_empty())
	check(not heard.is_empty(), "and the player reads it")
	check(_admin(g, "kick nobody_here").begins_with("nobody called"), "kicking no one is said")
	check(_admin(g, "kick alice") == "kicked alice", "kick takes a player out by name")
	check(_run(g, [c], func(): return c.phase == "closed") and g.world.players.is_empty() and g.net.play.online.is_empty(), "their link is closed and they are out of the world")
	check(g.accounts.characters("Alice").size() == 1, "saved, not deleted")
	check(_admin(g, "frobnicate").begins_with("unknown command"), "an unknown command is said so")
	check(not g.stopping and _admin(g, "stop") == "stopping" and g.stopping, "stop asks for a clean stop")
	g.shutdown()
	_cleanup()


func test_bans_file() -> void:
	var dir: String = _root()
	DirAccess.make_dir_recursive_absolute(dir)
	var b = Bans.new(dir + "/bans.json")
	check(b.count() == 0 and not b.account_banned("Mallory"), "a new list is empty")
	check(b.add_account("Mallory", "cheating", 1000) and b.add_address("10.0.0.9", "same", 1000), "bans are added")
	check(not b.add_account("MALLORY", "again", 2000), "the same account again is not new")
	check(b.account_banned("mallory") and b.address_banned("10.0.0.9") and not b.address_banned("10.0.0.8"), "an account by any case, an address exactly")
	var again = Bans.new(dir + "/bans.json")
	check(again.count() == 2 and again.account_banned("Mallory") and again.address_banned("10.0.0.9"), "the file brings them back")
	check(again.lines().size() == 2 and again.lines()[0].contains("again"), "listed with the latest reason")
	check(again.remove_account("mallory") and not again.remove_account("mallory") and again.remove_address("10.0.0.9"), "removed once each")
	check(Bans.new(dir + "/bans.json").count() == 0, "and the removal is kept")
	check(Bans.new().count() == 0, "with no file there is just memory")
	_cleanup()


func test_ban_account() -> void:
	var g = _game(_root())
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_enter(g, c, "Alice", true), "a client plays")
	check(_admin(g, "ban").begins_with("usage:") and _admin(g, "ban account").begins_with("usage:"), "a ban asks for what it needs")
	var said: String = _admin(g, "ban account alice cheating at dice")
	check(said.begins_with("banned account alice"), "the ban is made (%s)" % said)
	check(_run(g, [c], func(): return c.phase == "closed") and c.kicked == "banned", "the player is told they are banned")
	check(g.world.players.is_empty() and g.net.play.online.is_empty(), "and is out of the world, saved")
	check(g.accounts.characters("Alice").size() == 1, "the account is kept, not deleted")
	check(_admin(g, "bans").contains("account alice: cheating at dice"), "the list shows it with the reason")
	var d = NetLink.new()
	d.connect_to("ws://127.0.0.1:%d" % g.net.port)
	_run(g, [d], func(): return d.phase == "auth")
	d.login("Alice", "correct horse")
	check(_run(g, [d], func(): return not d.result.is_empty()) and not d.result["ok"] and str(d.result["error"]).contains("banned"), "a login to it is refused in words")
	check(g.net.limits.login_wait("Alice", "127.0.0.1") == 0.0, "and counts as no failed try")
	check(_admin(g, "unban account alice") == "unbanned account alice" and _admin(g, "unban account alice").contains("was not banned"), "unban works once")
	d.login("Alice", "correct horse")
	check(_run(g, [d], func(): return d.phase == "lobby"), "after it the account logs in again")
	d.close()
	g.shutdown()
	_cleanup()


func test_ban_address() -> void:
	var g = _game(_root())
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_enter(g, c, "Bob", true), "a client plays")
	check(_admin(g, "ban address not-an-ip").contains("not an internet address"), "a bad address is said so")
	check(_admin(g, "ban address 127.0.0.1 spam").contains("1 connection closed"), "the address is banned and its link closed")
	check(_run(g, [c], func(): return c.phase == "closed") and c.kicked == "banned" and g.world.players.is_empty(), "the player is out, told")
	var d = NetLink.new()
	d.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_run(g, [d], func(): return d.phase == "closed") and d.kicked == "banned", "a new connection from it is refused at once")
	check(_admin(g, "unban address 127.0.0.1") == "unbanned address 127.0.0.1", "unbanned")
	var e = NetLink.new()
	e.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_run(g, [e], func(): return e.phase == "auth"), "and it may connect again")
	e.close()
	g.shutdown()
	_cleanup()


func test_bans_survive_restart() -> void:
	var dir: String = _root()
	var g = _game(dir)
	_admin(g, "ban account Carol griefing")
	_admin(g, "ban address 10.1.2.3")
	g.shutdown()
	var g2 = _game(dir)
	check(_admin(g2, "bans").contains("account Carol: griefing") and _admin(g2, "bans").contains("address 10.1.2.3"), "the list is there after a restart")
	g2.accounts.create_account("Carol", "correct horse", "c@example.com")
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % g2.net.port)
	_run(g2, [c], func(): return c.phase == "auth")
	c.login("Carol", "correct horse")
	check(_run(g2, [c], func(): return not c.result.is_empty()) and not c.result["ok"], "and Carol is still refused")
	c.close()
	g2.shutdown()
	_cleanup()


func test_restart_keeps_world_and_character() -> void:
	var dir: String = _root()
	var g = _game(dir)
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_enter(g, c, "Alice", true), "log in and enter")
	var p = g.world.players[c.my_id]
	var from: Vector2i = p.pos
	var dir_v := Vector2i(1, 0) if g.world.is_walkable(from + Vector2i(1, 0)) else Vector2i(-1, 0)
	c.move(dir_v)
	check(_run(g, [c], func(): return p.pos == from + dir_v), "walk a step")
	p.gold = 777
	var tick_then: int = g.world.tick
	var pos_then: Vector2i = p.pos
	var rolled: int = g.world.rng.state
	g.shutdown()
	check(WorldStore.exists(dir + "/world") and g.accounts.characters("Alice").size() == 1, "a clean shutdown wrote the world and the character")
	# A new process's worth: a fresh world, the same folder.
	var g2 = _game(dir)
	check(g2.world.tick >= tick_then and g2.world.tick <= tick_then + 2, "the world comes back at its tick (%d, was %d)" % [g2.world.tick, tick_then])
	var c2 = NetLink.new()
	c2.connect_to("ws://127.0.0.1:%d" % g2.net.port)
	check(_enter(g2, c2, "Alice", false), "log in again")
	var me = c2.snapshot().me
	check(me.pos == pos_then and me.gold == 777 and me.display_name == "Alice", "the character is where it was, with what it had")
	c2.close()
	g2.shutdown()
	_cleanup()


func _free_port() -> int:
	var t := TCPServer.new()
	t.listen(0, "127.0.0.1")
	var p: int = t.get_local_port()
	t.stop()
	return p


func _until_real(done: Callable, max_ms: int) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		if done.call():
			return true
		OS.delay_msec(20)
	return false


## A real server process, a client over a socket, SIGTERM to the launcher,
## and again: the character is where it was.
func test_signal_stop_and_restart() -> void:
	var script: String = ProjectSettings.globalize_path("res://tools/server_run.sh")
	var dir: String = _root()
	var port: int = _free_port()
	var pos_then := Vector2i.ZERO
	var zone_then := ""
	var pids: Array = []
	for round in range(2):
		var pid: int = OS.create_process("/bin/bash", [script, "--data", dir, "--port", str(port), "--admin-port", "0", "--autosave", "40", "--no-confirm", "--parent", str(OS.get_process_id())])
		check(pid > 0, "the server process starts (%d)" % round)
		pids.append(pid)
		var c = NetLink.new()
		var up := false
		var t0: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 60000 and not up:
			c.connect_to("ws://127.0.0.1:%d" % port)
			var t1: int = Time.get_ticks_msec()
			while Time.get_ticks_msec() - t1 < 2000:
				c.pump()
				if c.phase == "auth":
					up = true
					break
				if c.phase == "closed":
					break
				OS.delay_msec(10)
			if not up:
				c.close()
				OS.delay_msec(300)
		check(up, "a client connects to the process")
		if not up:
			OS.execute("/bin/kill", ["-TERM", str(pid)])
			break
		if round == 0:
			c.register("Alice", "correct horse", "a@example.com")
			_until_real(func(): c.pump(); return not c.result.is_empty(), 20000)
			check(c.result.get("ok", false), "an account is made over the socket")
			c.login("Alice", "correct horse")
			_until_real(func(): c.pump(); return c.phase == "lobby", 20000)
			c.create_character({"name": "Alice", "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"})
			_until_real(func(): c.pump(); return not c.result.is_empty(), 20000)
			c.enter(c.result["id"])
			_until_real(func(): c.advance(0.02); return c.phase == "playing" and c.snapshot() != null, 20000)
			var me = c.snapshot().me
			var step := Vector2i(1, 0)
			for tries in range(4):
				c.move(step)
				c.flush()
				_until_real(func(): c.advance(0.02); return c.snapshot().me.pos != me.pos, 1500)
				if c.snapshot().me.pos != me.pos:
					break
				step = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)][tries % 3]
			_until_real(func(): c.advance(0.02); return false, 600)
			pos_then = c.snapshot().me.pos
			zone_then = c.snapshot().zone.name
			check(pos_then != me.pos, "the character walks on the real server")
		else:
			c.login("Alice", "correct horse")
			_until_real(func(): c.pump(); return c.phase == "lobby", 20000)
			c.enter(c.characters[0]["id"])
			_until_real(func(): c.advance(0.02); return c.phase == "playing" and c.snapshot() != null, 20000)
			var me2 = c.snapshot().me
			check(me2.pos == pos_then and c.snapshot().zone.name == zone_then, "after the restart the character is where it was")
		# SIGTERM to the launcher, which asks the server to stop cleanly.
		OS.execute("/bin/kill", ["-TERM", str(pid)])
		var gone: bool = _until_real(func(): return not OS.is_process_running(pid), 40000)
		check(gone, "the process stops on SIGTERM")
		c.close()
	var log: String = FileAccess.get_file_as_string(dir + "/logs/server.log")
	check(log.contains("stop file found") and log.contains("world saved") and log.contains("stopped"), "the log says it stopped cleanly")
	check(FileAccess.file_exists(dir + "/world/meta.json"), "and the world was written")
	for pid in pids:
		if OS.is_process_running(pid):
			OS.execute("/bin/kill", ["-TERM", str(pid)])
	_cleanup()

## `--native-snap` (SCALE 18.7e) is off by default; asked for with the native library missing the server refuses to start (and says
## why); with the library it holds an ArgentaoSnapshot and still sends with the GDScript builder until E9's rows.
func test_native_snap_flag() -> void:
	var dir: String = _root()
	var off = _game(dir, null, {})
	check(off.net.native_snap == null, "off by default")
	off.shutdown()
	var saved: String = OS.get_environment("ARGENTAO_NATIVE")
	OS.set_environment("ARGENTAO_NATIVE", "0")
	var g = GameServer.new()
	var refused: bool = not g.start({"data": _root(), "world": _small_world(), "port": 0, "admin_port": -1, "hash_rounds": 50, "quiet": true, "native_snap": true})
	OS.set_environment("ARGENTAO_NATIVE", saved)
	check(refused, "asked for without the native library it refuses to start")
	if ClassDB.class_exists("ArgentaoSnapshot"):
		var on = _game(_root(), null, {"native_snap": true})
		check(on.net.native_snap != null and on.net.native_snap.has_method("section"), "with the library it holds the native builder")
		on.shutdown()



## The load line (SERVER 13.13): tick time, missed ticks, CPU, bandwidth, memory, AI time, the heaviest zones and
## the latency, in admin `status` and in the log; the numbers are real ones (bytes counted both ways, a round trip
## measured from a snapshot to its acknowledgement).
func test_load_line() -> void:
	var g = _game(_root(), null, {"profile": true})
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_enter(g, c, "Alice", true), "a client plays")
	_run(g, [c], func(): return false, 1500)
	g.metrics.sample(g.net, g.skipped, g.long_ticks)
	_run(g, [c], func(): return false, 1500)
	g.metrics.sample(g.net, g.skipped, g.long_ticks)
	var status: String = _admin(g, "status")
	check(status.contains("\nload: tick avg") and status.contains("over 50 ms:") and status.contains("dropped:"), "status carries the load line with tick time and missed ticks: %s" % status)
	check(status.contains("net out") and status.contains("KB/s in") and g.net.recv_bytes > 0 and g.net.sent_bytes > 0, "bandwidth is counted both ways")
	check(status.contains("mem ") and status.contains("zones: ") and status.contains(" ms/step "), "memory and the heaviest zones are there")
	check(status.contains("ai ") and status.contains("world step"), "AI time is there when the profile is on")
	check(status.contains("latency avg") and not status.contains("latency n/a"), "the latency of the player is measured")
	if FileAccess.file_exists("/proc/stat"):
		check(status.contains("cores "), "per-core CPU on Linux")
	else:
		check(status.contains("cpu n/a"), "per-core CPU says n/a off Linux")
	var heaviest: Array = []
	for zn in g.world.zone_us:
		heaviest.append(int(g.world.zone_us[zn]))
	check(heaviest.size() >= 1 and heaviest.max() > 0, "every zone that stepped has a step time (%d zones)" % heaviest.size())
	c.close()
	g.shutdown()
	_cleanup()


## Every file under `dir` (relative path -> bytes), for comparing two world folders.
func _tree(dir: String, rel: String = "") -> Dictionary:
	var out := {}
	var d := DirAccess.open(dir + rel)
	if d == null:
		return out
	for f in d.get_files():
		out[rel + "/" + f] = FileAccess.get_file_as_bytes(dir + rel + "/" + f)
	for sub in d.get_directories():
		out.merge(_tree(dir, rel + "/" + sub))
	return out


## The world save's copy in pieces (SCALE 18.11): no tick copies more than its share of zones, the files equal those of the copy made
## at once, a body moving between zones drops the copy and it is made again, and after the tries it is made at once.
func test_world_save_in_pieces() -> void:
	var dir_a: String = _root()
	var dir_b: String = _root()
	var a = _game(dir_a, shipped_world())
	var b = _game(dir_b, shipped_world())
	var total: int = a.world.zones.size()
	check(total > GameServer.PIECE_MIN, "the shipped world has more zones than the piece threshold (%d)" % total)
	# At once (b) and in pieces (a), the world standing still between.
	b.world.mark_all_changed()
	check(b.save_world(false), "the copy at once starts")
	b.wait_for_save()
	a.world.mark_all_changed()
	check(a.save_world(true) and not a._pieces.is_empty() and a._save_thread == null, "in pieces: nothing copied yet, a job is under way")
	var ticks := 0
	var worst := 0
	while not a._pieces.is_empty() and ticks < 100:
		var before: int = a._pieces["parts"].size()
		a._pieces_step()
		var after: int = a._pieces["parts"].size() if not a._pieces.is_empty() else total
		worst = maxi(worst, after - before)
		ticks += 1
	check(worst <= GameServer.PIECE_ZONES and ticks >= total / GameServer.PIECE_ZONES, "no tick copied more than %d zones (worst %d over %d ticks)" % [GameServer.PIECE_ZONES, worst, ticks])
	a.wait_for_save()
	var ta: Dictionary = _tree(dir_a + "/world")
	var tb: Dictionary = _tree(dir_b + "/world")
	var same: bool = not ta.is_empty() and ta.keys().size() == tb.keys().size()
	for k in ta:
		if not tb.has(k) or ta[k] != tb[k]:
			same = false
	check(same, "the files of the copy in pieces are byte for byte those of the copy at once (%d files)" % ta.size())
	# A body moves between zones during the copy: dropped, zones changed again, made again.
	a.world.mark_all_changed()
	a._piece_tries = 0
	check(a.save_world(true), "a second copy starts")
	a._pieces_step()
	a._pieces_step()
	a.world.zone_moves += 1
	var guard := 0
	while a.piece_drops == 0 and guard < 100:
		a._pieces_step()
		guard += 1
	check(a.piece_drops == 1 and not a._pieces.is_empty() and a._pieces["names"].size() == total, "a body moved: the copy was dropped and every zone is to be copied again (%d)" % a._pieces.get("names", []).size())
	# After the tries it is made at once.
	a._cancel_pieces()
	a.world.mark_all_changed()
	a._piece_tries = GameServer.PIECE_TRIES
	check(a.save_world(true) and a._pieces.is_empty() and a._save_thread != null, "after the tries the copy is made at once")
	a.wait_for_save()
	# A shutdown during a copy loses no zone: the zones taken so far are marked changed again.
	a.world.mark_all_changed()
	a._piece_tries = 0
	a.save_world(true)
	a._pieces_step()
	a._pieces_step()
	a._cancel_pieces()
	var dirty := 0
	for z in a.world.zones:
		if a.world.zones[z].get("dirty", true):
			dirty += 1
	check(dirty == total, "a copy given up leaves every zone changed (%d of %d)" % [dirty, total])
	a.shutdown()
	b.shutdown()
	_cleanup()
