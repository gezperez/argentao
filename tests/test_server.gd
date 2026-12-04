extends "res://tests/base.gd"
## The headless server (docs/SERVER.md section 11, SV6): the log, the world's
## files, the clock and its catch-up, the admin channel, a restart, and a real
## server process stopped by a signal.

const GameServer = preload("res://server/game_server.gd")
const ServerLog = preload("res://server/server_log.gd")
const WorldStore = preload("res://server/world_store.gd")
const Bans = preload("res://server/bans.gd")
const NetLink = preload("res://sim/link/net_link.gd")

const TESTS: Array[String] = [
	"test_log_rotation",
	"test_world_store",
	"test_clock_and_catch_up",
	"test_admin_commands",
	"test_admin_token",
	"test_bans_file",
	"test_ban_account",
	"test_ban_address",
	"test_bans_survive_restart",
	"test_long_tick_alert",
	"test_restart_keeps_world_and_character",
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
	check(_admin(g, "status").begins_with("tick ") and _admin(g, "status").contains("1 playing"), "status says how it goes")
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
		var pid: int = OS.create_process("/bin/bash", [script, "--data", dir, "--port", str(port), "--admin-port", "0", "--autosave", "40", "--parent", str(OS.get_process_id())])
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
