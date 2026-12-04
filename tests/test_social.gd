extends "res://tests/base.gd"
## Chat, friends and reports (POLISH PO8 to PO10, docs/SERVER.md section 18):
## the channels and what stops a line, over real sockets on localhost.

const Wire = preload("res://sim/link/wire.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const NetServer = preload("res://server/net_server.gd")
const Accounts = preload("res://server/accounts.gd")
const Chat = preload("res://server/chat.gd")
const ViewChat = preload("res://view/chat.gd")

const TESTS: Array[String] = [
	"test_chat_parse",
	"test_chat_channels",
	"test_chat_limits_and_filter",
	"test_chat_old_server_and_client",
]

var _dirs: Array = []


func _root() -> String:
	var dir: String = "%s/test_social_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec()]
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
	check(s.listen(0) > 0, "the server listens on a free port")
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


func _play(s, c, name: String) -> bool:
	if not _until(s, [c], func(): return c.phase == "auth"):
		return false
	c.register(name, "correct horse", name + "@example.com")
	if not _until(s, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.login(name, "correct horse")
	if not _until(s, [c], func(): return c.phase == "lobby"):
		return false
	c.create_character({"name": name, "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"})
	if not _until(s, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.enter(c.result["id"])
	return _until(s, [c], func(): return c.phase == "playing" and c.snapshot() != null)


func _body_of(s, name: String):
	for id in s.world.players:
		if s.world.players[id].display_name == name:
			return s.world.players[id]
	return null


## Runs the world a moment and returns each client's chat events, by index.
func _hear(s, clients: Array, ms: int = 500) -> Array:
	var heard: Array = []
	for c in clients:
		heard.append([])
	_until(s, clients, func():
		for i in range(clients.size()):
			heard[i].append_array(clients[i].take_events().filter(func(ev): return ev["type"] == "chat"))
		return false, ms)
	return heard


## Three players in one zone: Alice and Bob side by side, Cara far away.
func _three(s) -> Array:
	var a = _client(s)
	var b = _client(s)
	var c = _client(s)
	check(_play(s, a, "Alice") and _play(s, b, "Bob") and _play(s, c, "Cara"), "three players enter")
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	var pc = _body_of(s, "Cara")
	pb.pos = pa.pos + Vector2i(2, 0)
	pc.pos = pa.pos + Vector2i(Chat.SAY_RADIUS + 20, 0)
	check(pa.zone == pb.zone and pb.zone == pc.zone, "in one zone")
	_hear(s, [a, b, c], 200)
	return [a, b, c]


func test_chat_parse() -> void:
	check(ViewChat.parse("hello") == {"channel": "say", "to": "", "text": "hello"}, "plain text is said nearby")
	check(ViewChat.parse("/z hi all")["channel"] == "zone" and ViewChat.parse("/t go")["channel"] == "team", "/z and /t")
	var w: Dictionary = ViewChat.parse("/w Bob  meet at the gate")
	check(w["channel"] == "whisper" and w["to"] == "Bob" and w["text"] == "meet at the gate", "/w name text")
	var q: Dictionary = ViewChat.parse("/w \"Two Words\" hi")
	check(q["to"] == "Two Words" and q["text"] == "hi", "a name with spaces in quotes")
	check(ViewChat.parse("/r back", "Bob")["to"] == "Bob" and ViewChat.parse("/r back").has("error"), "/r needs someone who whispered")
	check(ViewChat.parse("/w Bob").has("error") and ViewChat.parse("/w").has("error") and ViewChat.parse("/dance").has("error"), "missing text, name, or an unknown command is an error in words")
	check(ViewChat.parse("   ")["error"] == "" and ViewChat.parse("a".repeat(500))["text"].length() == ViewChat.MAX_LEN, "an empty line says nothing; a long one is cut")
	var shown: Dictionary = ViewChat.show_line({"channel": "whisper", "from": "Bob", "to": "Alice", "text": "hi"}, "Alice")
	check(shown["text"] == "Bob whispers: hi", "a whisper to me")
	check(ViewChat.show_line({"channel": "whisper", "from": "Alice", "to": "Bob", "text": "hi"}, "Alice")["text"] == "To Bob: hi", "and my own whisper")
	check(ViewChat.show_line({"channel": "team", "from": "Bob", "text": "go"}, "Alice")["text"] == "[Team] Bob: go", "team lines are tagged")


func test_chat_channels() -> void:
	var s = _server()
	var t: Array = _three(s)
	var a = t[0]
	var b = t[1]
	var c = t[2]
	check(a.social and b.social, "the server said it takes the chat packets")
	a.chat("say", "", "hello near")
	var h: Array = _hear(s, t)
	check(h[0].size() == 1 and h[1].size() == 1 and h[2].is_empty(), "say reaches those within %d tiles, and the speaker" % Chat.SAY_RADIUS)
	check(h[1][0]["text"] == "hello near" and h[1][0]["from"] == "Alice" and h[1][0]["channel"] == "say", "with the speaker's name and the channel")
	a.chat("zone", "", "hello zone")
	h = _hear(s, t)
	check(h[0].size() == 1 and h[1].size() == 1 and h[2].size() == 1, "zone reaches everyone in the zone")
	a.chat("whisper", "bob", "psst")
	h = _hear(s, t)
	check(h[1].size() == 1 and h[0].size() == 1 and h[2].is_empty(), "a whisper reaches the target and the sender only, the name in any case")
	check(h[1][0]["channel"] == "whisper" and h[1][0]["to"] == "Bob" and h[1][0]["from"] == "Alice", "marked as a whisper to Bob")
	a.chat("whisper", "Nobody", "psst")
	var notice: Array = []
	_until(s, t, func():
		notice.append_array(a.take_events().filter(func(ev): return ev["type"] == "info" and str(ev["text"]).contains("No one called Nobody")))
		return not notice.is_empty())
	check(not notice.is_empty(), "a whisper to nobody is told so, in words")
	a.chat("team", "", "no team yet")
	var no_team: Array = []
	_until(s, t, func():
		no_team.append_array(a.take_events().filter(func(ev): return ev["type"] == "info" and str(ev["text"]).contains("not in a team")))
		return not no_team.is_empty())
	check(not no_team.is_empty(), "team chat without a team says so")
	_body_of(s, "Alice").group = 7
	_body_of(s, "Cara").group = 7
	s.limits.now += 30.0
	a.chat("team", "", "team talk")
	h = _hear(s, t)
	check(h[0].size() == 1 and h[2].size() == 1 and h[1].is_empty(), "team chat reaches the team wherever they are, and not others")
	_body_of(s, "Cara").zone = "elsewhere"
	s.limits.now += 30.0
	a.chat("zone", "", "zone again")
	h = _hear(s, t)
	check(h[2].is_empty() and h[1].size() == 1, "another zone does not hear zone chat")
	s.stop()
	_cleanup()


func test_chat_limits_and_filter() -> void:
	var s = _server()
	var t: Array = _three(s)
	var a = t[0]
	var b = t[1]
	for i in range(9):
		a.chat("say", "", "line %d" % i)
	var h: Array = _hear(s, t)
	check(h[1].size() >= 4 and h[1].size() <= 6, "a burst of nine lines gets about five through (%d)" % h[1].size())
	s.limits.now += 60.0
	a.chat("say", "", "after a wait")
	h = _hear(s, t)
	check(h[1].size() == 1, "and speech works again after a wait")
	s.limits.now += 60.0
	s.names.load_file("res://server/blocked_names.txt")
	var word: String = s.names.words[0]
	a.chat("say", "", "you " + word + " there")
	h = _hear(s, t)
	check(h[1].size() == 1 and not h[1][0]["text"].contains(word) and h[1][0]["text"].contains("***"), "a blocked word is masked")
	s.limits.now += 60.0
	a.chat("say", "", "a\u0001b\u007fc" + "x".repeat(400))
	h = _hear(s, t)
	check(h[1].is_empty() or h[1][0]["text"].length() <= Chat.MAX_LEN, "a line is cut to %d" % Chat.MAX_LEN)
	check(Chat.clean_text("a\u0001b\u007fc\n d") == "abc d", "control characters are stripped")
	check(s.chat._whisper_allowed("fresh", "x") and s.chat._whisper_allowed("fresh", "y") and s.chat._whisper_allowed("fresh", "z") and not s.chat._whisper_allowed("fresh", "w"), "but not a fourth person inside ten seconds (one connection)")
	check(s.chat._whisper_allowed("fresh", "x"), "while a person already whispered to is still allowed")
	s.stop()
	_cleanup()


func test_chat_old_server_and_client() -> void:
	var s = _server()
	var a = _client(s)
	var b = _client(s)
	check(_play(s, a, "Alice") and _play(s, b, "Bob"), "two players enter")
	_hear(s, [a, b], 200)
	# A server that never said "social" (an old one): chat falls back to the zone-wide say intent.
	a.social = false
	a.chat("whisper", "Bob", "old way")
	var h: Array = _hear(s, [a, b])
	check(h[1].size() == 1 and h[1][0]["channel"] == "zone" and h[1][0]["text"] == "old way", "a client of an older server speaks to the zone with the say intent")
	# An old client (no chat packets) is never sent one it cannot read: it only gets lines as events, and the server still answers it the update message.
	s.min_pack = 99
	var old = _client(s)
	old.pack_version = 1
	old.app_version = 1
	check(_until(s, [old], func(): return old.kicked != "" or old.phase == "closed"), "a client below the server's pack is refused")
	check(old.kicked == "update" and old.update.get("reason", "") == "pack", "with UPDATE_NEEDED, not a silent close (%s)" % str(old.update))
	s.stop()
	_cleanup()
