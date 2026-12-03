extends "res://tests/base.gd"
## "Update needed" (docs/SERVER.md 15, CLIENT CL2): the first packet carries the
## client's app and pack numbers and its wire version; a server that needs a
## newer one says so, with its own numbers, instead of closing in silence.

const Wire = preload("res://sim/link/wire.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const NetServer = preload("res://server/net_server.gd")
const Accounts = preload("res://server/accounts.gd")
const Versions = preload("res://sim/link/versions.gd")
const GameServer = preload("res://server/game_server.gd")

const TESTS: Array[String] = [
	"test_versions_file",
	"test_old_app_and_old_pack",
	"test_current_client_logs_in",
	"test_other_wire_version",
	"test_newer_client_older_server",
	"test_server_minimum_from_the_data_folder",
]

var _dirs: Array = []


func _root() -> String:
	var dir: String = "%s/test_upd_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec()]
	_dirs.append(dir)
	return dir


func _cleanup() -> void:
	for dir in _dirs:
		_rm(dir)
	_dirs.clear()


func _rm(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(path + "/" + f)
	for sub in d.get_directories():
		_rm(path + "/" + sub)
	DirAccess.remove_absolute(path)


func _server(min_app: int, min_pack: int):
	var w = linked_world()
	w.remove_player(w.player.id)
	var s = NetServer.new(w, Accounts.new(_root(), 50), 1200)
	s.server_app = 9
	s.server_pack = 7
	s.min_app = min_app
	s.min_pack = min_pack
	check(s.listen(0) > 0, "the server listens")
	return s


func _client(s, app: int, pack: int):
	var c = NetLink.new()
	c.app_version = app
	c.pack_version = pack
	c.connect_to("ws://127.0.0.1:%d" % s.port)
	return c


func _until(s, clients: Array, done: Callable, max_ms: int = 4000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		s.poll()
		for c in clients:
			c.pump()
		if done.call():
			return true
		OS.delay_msec(1)
	return false


func test_versions_file() -> void:
	var dir: String = _root()
	DirAccess.make_dir_recursive_absolute(dir)
	check(Versions.read(dir + "/none.json") == {"app": 0, "pack": 0, "wire": Wire.VERSION}, "no file: 0 and 0")
	var f := FileAccess.open(dir + "/v.json", FileAccess.WRITE)
	f.store_string('{"app": 12, "pack": 34, "wire": 99, "min_app": 5}')
	f.close()
	var v: Dictionary = Versions.read(dir + "/v.json")
	check(v["app"] == 12 and v["pack"] == 34 and v["min_app"] == 5 and v["wire"] == Wire.VERSION, "app, pack and the minimums are read; the wire is the code's own")
	f = FileAccess.open(dir + "/bad.json", FileAccess.WRITE)
	f.store_string("not json")
	f.close()
	check(Versions.read(dir + "/bad.json")["app"] == 0, "a broken file gives 0")
	_cleanup()


func test_old_app_and_old_pack() -> void:
	var s = _server(5, 7)
	var old_app = _client(s, 3, 7)
	check(_until(s, [old_app], func(): return old_app.kicked != ""), "an old app is answered")
	check(old_app.kicked == "update" and old_app.update.get("reason") == "app" and old_app.update.get("app") == 9 and old_app.update.get("pack") == 7 and old_app.update.get("min_app") == 5 and old_app.update.get("wire") == Wire.VERSION, "with the reason and the server's numbers: %s" % str(old_app.update))
	check(old_app.phase == "closed", "and the link is closed after it")
	var old_pack = _client(s, 9, 6)
	check(_until(s, [old_pack], func(): return old_pack.kicked != ""), "an old pack is answered")
	check(old_pack.update.get("reason") == "pack", "as a pack: %s" % str(old_pack.update.get("reason")))
	s.shutdown()
	_cleanup()


func test_current_client_logs_in() -> void:
	var s = _server(5, 7)
	var c = _client(s, 5, 7)
	check(_until(s, [c], func(): return c.phase == "auth"), "a client at the minimum gets in")
	c.register("Upto", "correct horse", "u@example.com")
	check(_until(s, [c], func(): return not c.result.is_empty()) and c.result["ok"], "and can make an account")
	check(c.update.is_empty() and c.kicked == "", "with no refusal")
	var newer = _client(s, 20, 30)
	check(_until(s, [newer], func(): return newer.phase == "auth"), "a client newer than the server is let in too")
	var plain = _client(_server(0, 0), 0, 0)
	c.close()
	newer.close()
	plain.close()
	s.shutdown()
	_cleanup()


func test_other_wire_version() -> void:
	var s = _server(0, 0)
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % s.port)
	c._hello_sent = true
	check(_until(s, [c], func(): return c.is_open()), "a socket is open")
	# A client of wire version 2 says hello in its own format.
	var raw := PackedByteArray([Wire.VERSION + 1, Wire.HELLO])
	raw.append_array(Wire.encode({"v": Wire.VERSION + 1, "app": 1, "pack": 1}))
	c._ws.send(raw, WebSocketPeer.WRITE_MODE_BINARY)
	check(_until(s, [c], func(): return c.kicked != ""), "it is answered, not dropped silently")
	check(c.update.get("reason") == "wire" and c.update.get("wire") == Wire.VERSION, "with the wire version of the server (%s)" % str(c.update))
	s.shutdown()
	_cleanup()


func test_newer_client_older_server() -> void:
	var O = load("res://view/online.gd")
	# A server of wire version 0 answers (its packets carry that byte).
	var c = NetLink.new()
	var raw := PackedByteArray([Wire.VERSION - 1, Wire.UPDATE_NEEDED])
	raw.append_array(Wire.encode({"reason": "wire", "wire": Wire.VERSION - 1}))
	c._receive(raw)
	check(c.kicked == "update" and c.update.get("wire") == Wire.VERSION - 1 and c.phase == "closed", "the refusal of an older server is read across versions")
	var words: String = O._update_words(c.update)
	check(words.contains("older than your game") and not words.contains("new version is needed"), "and said as the server being behind: %s" % words)
	# A server of a newer wire version: this game is the old one.
	var d = NetLink.new()
	var raw2 := PackedByteArray([Wire.VERSION + 1, Wire.UPDATE_NEEDED])
	raw2.append_array(Wire.encode({"reason": "wire"}))
	d._receive(raw2)
	check(d.update.get("wire") == Wire.VERSION + 1, "a newer server's refusal is read too")
	check(O._update_words(d.update).contains("A new version is needed"), "and says a new version is needed")
	var e = NetLink.new()
	e._receive(PackedByteArray([Wire.VERSION + 1, 77, 0]))
	check(e.phase == "closed" and not e.update.is_empty(), "even a packet of another version that is not a refusal ends the link with a clear reason")
	var hooked := []
	var fake := RefCounted.new()
	var cls := GDScript.new()
	cls.source_code = "extends RefCounted\nvar got = []\nfunc _on_update_needed(i):\n\tgot.append(i)\n"
	cls.reload()
	var main = cls.new()
	var o := {}
	var net = NetLink.new()
	net.update = {"reason": "app", "app": 9, "pack": 7, "min_app": 5, "min_pack": 7, "wire": Wire.VERSION}
	O._tell_update(main, o, net)
	O._tell_update(main, o, net)
	check(main.got.size() == 1 and main.got[0]["reason"] == "app", "the update hook is called once with the details")
	var behind = NetLink.new()
	behind.update = {"reason": "wire", "wire": Wire.VERSION - 1}
	O._tell_update(main, {}, behind)
	check(main.got.size() == 1, "and not for a server that is itself behind")


func test_server_minimum_from_the_data_folder() -> void:
	var dir: String = _root()
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/min_version.json", FileAccess.WRITE)
	f.store_string('{"app": 4, "pack": 2}')
	f.close()
	var g = GameServer.new()
	var ok: bool = g.start({"data": dir, "world": linked_world(), "port": 0, "admin_port": 0, "hash_rounds": 50, "quiet": true})
	check(ok and g.net.min_app == 4 and g.net.min_pack == 2, "the minimum is read from the data folder")
	var c = _client(g.net, 3, 2)
	var t0: int = Time.get_ticks_msec()
	while c.kicked == "" and Time.get_ticks_msec() - t0 < 4000:
		g.process(0.05)
		c.pump()
		OS.delay_msec(1)
	check(c.update.get("reason") == "app" and c.update.get("min_app") == 4, "and a client below it is refused")
	g.shutdown()
	var h = GameServer.new()
	ok = h.start({"data": _root(), "world": linked_world(), "port": 0, "admin_port": 0, "hash_rounds": 50, "quiet": true, "min_app": 8, "min_pack": 1})
	check(ok and h.net.min_app == 8, "or from the configuration")
	h.shutdown()
	_cleanup()
