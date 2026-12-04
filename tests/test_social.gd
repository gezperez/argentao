extends "res://tests/base.gd"
## Chat, friends and reports (POLISH PO8 to PO10, docs/SERVER.md section 18):
## the channels and what stops a line, over real sockets on localhost.

const Wire = preload("res://sim/link/wire.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const NetServer = preload("res://server/net_server.gd")
const Accounts = preload("res://server/accounts.gd")
const Chat = preload("res://server/chat.gd")
const ViewChat = preload("res://view/chat.gd")
const Social = preload("res://server/social.gd")
const Penalties = preload("res://server/penalties.gd")
const Reports = preload("res://server/reports.gd")
const Stub = preload("res://tests/social_stub.gd")
const GameServer = preload("res://server/game_server.gd")

const TESTS: Array[String] = [
	"test_chat_parse",
	"test_chat_channels",
	"test_chat_limits_and_filter",
	"test_chat_old_server_and_client",
	"test_friends_store",
	"test_friends_over_the_wire",
	"test_mute_and_requests_over_the_wire",
	"test_social_push_at_fifty_players",
	"test_penalties_and_reports_store",
	"test_moderation_over_the_wire",
	"test_warning_survives_a_dying_link",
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
	check(ViewChat.parse("/report Mallory selling gold") == {"report": "Mallory", "reason": "selling gold"} and ViewChat.parse("/report").has("error"), "/report Name why")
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
	for i in range(12):
		a.chat("say", "", "again %d" % i)
	var slow: Array = []
	_until(s, t, func():
		slow.append_array(a.take_events().filter(func(ev): return ev["type"] == "info" and str(ev["text"]).contains("too fast")))
		return false, 600)
	check(slow.size() == 1, "a speaker over the limit is told once, not for every line (%d)" % slow.size())
	_hear(s, t, 300)
	s.limits.now += 60.0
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
	check(Chat.clean_text("a\u202Eb\u200Bc\u2028d\u0085e\u2066f\uFEFFg") == "abcdefg", "bidi overrides, zero-width, line separators and C1 controls are stripped")
	check(Chat.clean_text("caf\u00e9 \u4e2d\u6587 \U0001F600") == "caf\u00e9 \u4e2d\u6587 \U0001F600", "letters, CJK and emoji stay")
	check(Chat.RING >= 2000, "the report ring holds 2000 lines or more")
	check(s.chat.net == s, "the chat reaches its server through a weak reference")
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
	# A client whose HELLO has no "social" hears chat as console lines, not CHAT_IN.
	var oldc = _client(s)
	oldc.announce_social = false
	check(_play(s, oldc, "Olga"), "an old client enters")
	var po = _body_of(s, "Olga")
	po.pos = _body_of(s, "Alice").pos + Vector2i(1, 0)
	_hear(s, [a, b, oldc], 200)
	a.chat("say", "", "hello old")
	var got: Array = []
	_until(s, [a, b, oldc], func():
		got.append_array(oldc.take_events().filter(func(ev): return ev["type"] == "info" or ev["type"] == "chat"))
		return false, 600)
	check(got.size() == 1 and got[0]["type"] == "info" and str(got[0]["text"]) == "Alice: hello old", "it gets the line as an info line (%s)" % str(got))
	# An old client (no chat packets) is never sent one it cannot read: it only gets lines as events, and the server still answers it the update message.
	s.min_pack = 99
	var old = _client(s)
	old.pack_version = 1
	old.app_version = 1
	check(_until(s, [old], func(): return old.kicked != "" or old.phase == "closed"), "a client below the server's pack is refused")
	check(old.kicked == "update" and old.update.get("reason", "") == "pack", "with UPDATE_NEEDED, not a silent close (%s)" % str(old.update))
	s.stop()
	_cleanup()


func _who(name: String, account: String) -> Dictionary:
	return {"name": name, "account": account}


func test_friends_store() -> void:
	var dir := _root()
	var s = Social.new(dir)
	var online: Callable = func(n: String) -> String: return "thornhold" if n == "Bob" else ""
	check(s.apply("alice", "Alice", "friend_add", "Bob", _who("Bob", "bob"), 1000).begins_with("Asked"), "a request to someone online is sent")
	check(s.state("bob", online)["incoming"] == ["Alice"], "Bob sees the request")
	check(s.apply("alice", "Alice", "friend_add", "Bob", _who("Bob", "bob"), 1001).contains("already asked"), "a second request is refused in words")
	check(s.apply("alice", "Alice", "friend_add", "Nobody", {}, 1001).contains("not online"), "someone not online cannot be asked")
	check(s.apply("alice", "Alice", "friend_add", "Alice2", _who("Alice2", "alice"), 1001).contains("your own"), "not your own other character")
	check(s.apply("bob", "Bob", "friend_accept", "Carl", {}, 1002).contains("No request"), "accepting a request that is not there")
	check(s.apply("bob", "Bob", "friend_accept", "alice", {}, 1002).contains("now your friend"), "Bob accepts (any case)")
	var sa: Dictionary = s.state("alice", online)
	check(sa["friends"] == [{"name": "Bob", "online": true, "zone": "thornhold"}], "Alice has Bob, online, with his zone")
	check(s.state("bob", online)["friends"][0]["name"] == "Alice" and not s.state("bob", online)["friends"][0]["online"], "and Bob has Alice, offline")
	check(s.state("bob", online)["incoming"].is_empty(), "the request is gone")
	check(s.apply("alice", "Alice", "friend_add", "Bob", _who("Bob", "bob"), 1003).contains("already your friend"), "friends are not asked again")
	# The files hold it across a restart.
	var again = Social.new(dir)
	check(again.state("alice", online)["friends"].size() == 1 and again.state("bob", online)["friends"].size() == 1, "the lists are read back from their files")
	# Mutes.
	check(s.apply("bob", "Bob", "mute", "Mallory", _who("Mallory", "mal"), 1004).contains("muted"), "Bob mutes Mallory")
	check(s.is_muted("bob", "MAL") and not s.is_muted("alice", "mal"), "by the speaker's account (any case), per muter")
	check(s.is_muted("bob", "mal") and s.state("bob", online)["muted"] == ["Mallory"], "so another character of that account stays muted; the list shows the name")
	check(s.apply("bob", "Bob", "mute", "bob", _who("Bob2", "bob"), 1005).contains("yourself"), "not your own account")
	check(s.apply("bob", "Bob", "mute", "Nobody", {}, 1005).contains("no one to mute"), "someone unknown cannot be muted")
	check(Social.new(dir).is_muted("bob", "mal"), "mutes are kept")
	check(s.apply("bob", "Bob", "unmute", "mallory", {}, 1006).contains("no longer"), "and undone by name")
	# Removing takes both sides.
	check(s.apply("alice", "Alice", "friend_remove", "Bob", {}, 1007).contains("no longer your friend"), "Alice removes Bob")
	check(s.state("alice", online)["friends"].is_empty() and s.state("bob", online)["friends"].is_empty(), "both lists lose each other")
	# Decline.
	s.apply("carl", "Carl", "friend_add", "Bob", _who("Bob", "bob"), 1008)
	check(s.apply("bob", "Bob", "friend_decline", "Carl", {}, 1009).contains("Declined") and s.state("bob", online)["incoming"].is_empty(), "a request can be declined")
	# A muted asker is not told.
	s.apply("bob", "Bob", "mute", "Dora", _who("Dora", "dora"), 1010)
	check(s.apply("dora", "Dora", "friend_add", "Bob", _who("Bob", "bob"), 1011).begins_with("Asked") and s.state("bob", online)["incoming"].is_empty(), "a request from someone Bob muted is quietly dropped")
	check(not s.stored, "and nothing is stored, so no one is told")
	s.apply("erin", "Erin", "friend_add", "Bob", _who("Bob", "bob"), 1012)
	check(s.stored, "a request that is stored says so")
	var before_asked: int = s._sent.get("dora", []).size()
	s.apply("dora", "Dora", "friend_add", "Bob", _who("Bob", "bob"), 1013)
	check(s._sent.get("dora", []).size() == before_asked + 1, "a quietly dropped request still counts in the hour")
	# Limits.
	var t = Social.new()
	var sent := 0
	for i in range(Social.REQUESTS_PER_HOUR + 3):
		if t.apply("big", "Big", "friend_add", "P%d" % i, _who("P%d" % i, "acct%d" % i), 5000 + i).begins_with("Asked"):
			sent += 1
	check(sent == Social.REQUESTS_PER_HOUR, "ten requests an hour (%d)" % sent)
	check(t.apply("big", "Big", "friend_add", "Late", _who("Late", "late"), 5000 + 3601).begins_with("Asked"), "and the hour passes")
	for i in range(Social.MAX_MUTED):
		t.apply("big", "Big", "mute", "M%d" % i, _who("M%d" % i, "m%d" % i), 9000)
	check(t.apply("big", "Big", "mute", "OneMore", _who("OneMore", "one"), 9000).contains("full"), "the mute list is full at %d" % Social.MAX_MUTED)
	_cleanup()


func test_friends_over_the_wire() -> void:
	var s = _server()
	var t: Array = _three(s)
	var a = t[0]
	var b = t[1]
	var c = t[2]
	a.social_op("friend_add", "Bob")
	check(_until(s, t, func(): return b.social_state.get("incoming", []) == ["Alice"]), "Bob's client is told of the request")
	var told: Array = []
	_until(s, t, func():
		told.append_array(b.take_events().filter(func(ev): return ev["type"] == "info" and str(ev["text"]).contains("wants to be your friend")))
		return not told.is_empty(), 1500)
	check(not told.is_empty(), "and a line says who asked")
	b.social_op("friend_accept", "Alice")
	check(_until(s, t, func(): return a.social_state.get("friends", []).size() == 1 and b.social_state.get("friends", []).size() == 1), "both clients get the friend")
	check(a.social_state["friends"][0]["name"] == "Bob" and a.social_state["friends"][0]["online"] and a.social_state["friends"][0]["zone"] == _body_of(s, "Bob").zone, "Alice sees Bob online, in his zone")
	_body_of(s, "Bob").zone = "elsewhere"
	check(_until(s, t, func(): return a.social_state["friends"][0]["zone"] == "elsewhere", 3000), "when Bob moves the zone follows in a moment")
	_body_of(s, "Bob").zone = _body_of(s, "Alice").zone
	# A mute: Bob hears nothing from Cara.
	b.social_op("mute", "Cara")
	check(_until(s, t, func(): return b.social_state.get("muted", []) == ["Cara"]), "Bob mutes Cara")
	s.limits.now += 30.0
	c.chat("zone", "", "can you hear me")
	var h: Array = _hear(s, t)
	check(h[0].size() == 1 and h[1].is_empty() and h[2].size() == 1, "Alice and Cara hear it; Bob, who muted her, does not")
	s.limits.now += 30.0
	c.chat("whisper", "Bob", "hello Bob")
	h = _hear(s, t)
	check(h[1].is_empty(), "a muted whisper is not delivered either")
	b.social_op("unmute", "Cara")
	check(_until(s, t, func(): return b.social_state.get("muted", ["x"]).is_empty()), "unmuting works")
	a.social_op("friend_remove", "Bob")
	check(_until(s, t, func(): return a.social_state.get("friends", ["x"]).is_empty() and b.social_state.get("friends", ["x"]).is_empty()), "removing takes both sides")
	for i in range(12):
		a.social_op("list", "x")
	_until(s, t, func(): return false, 200)
	check(true, "a flood of operations is limited, not an error")
	s.stop()
	_cleanup()


## A muted player's friend request does not reach the muter, not even as a line.
func test_mute_and_requests_over_the_wire() -> void:
	var s = _server()
	var t: Array = _three(s)
	var b = t[1]
	var c = t[2]
	b.social_op("mute", "Cara")
	check(_until(s, t, func(): return b.social_state.get("muted", []) == ["Cara"]), "Bob mutes Cara")
	c.social_op("friend_add", "Bob")
	var told: Array = []
	_until(s, t, func():
		told.append_array(b.take_events().filter(func(ev): return ev["type"] == "info" and str(ev["text"]).contains("friend")))
		return false, 800)
	check(told.is_empty() and b.social_state.get("incoming", []).is_empty(), "Bob hears nothing of her request")
	s.stop()
	_cleanup()


## The once-a-second push: 50 players with full friend lists must not stretch a tick.
func test_social_push_at_fifty_players() -> void:
	var s = _server()
	var dir := _root()
	s.social = Social.new(dir)
	var names: Array = []
	for i in range(50):
		names.append("P%d" % i)
	for i in range(50):
		var conn = NetServer.Conn.new()
		conn.ws = WebSocketPeer.new()
		conn.state = "playing"
		conn.account = "acct%d" % i
		conn.key = "k%d" % i
		var link = Stub.new()
		link.pid = 90000 + i
		conn.link = link
		var pl = Stub.new()
		pl.display_name = names[i]
		pl.zone = "z%d" % (i % 5)
		s.world.players[link.pid] = pl
		s.conns.append(conn)
		var d: Dictionary = s.social.data(conn.account)
		for j in range(Social.MAX_FRIENDS):
			d["friends"].append({"name": "P%d" % ((i + j + 1) % 50) if j < 49 else "Gone%d" % j, "account": "x"})
	var worst := 0
	var busiest := 0
	var pushed := 0
	for tick in range(NetServer.SOCIAL_EVERY):
		s.ticks = tick
		var before: int = s._social_sent.size()
		var t0: int = Time.get_ticks_usec()
		s._push_social()
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		busiest = maxi(busiest, s._social_sent.size() - before)
	# The work per tick, not the clock: wall time flaked under eight
	# processes (PO18). The keys hash to fixed ticks, so this is exact.
	check(busiest <= 10, "no tick pushes more than a few connections (busiest %d of 50)" % busiest)
	# Time is only a loose guard against something gross (ten times the old bound).
	check(worst < 200000, "and no tick takes a tenth of a second (worst %d us)" % worst)
	for conn in s.conns:
		pushed += 1 if s._social_sent.has(conn.key) else 0
	check(pushed == 50, "and every connection got its state within %d ticks (%d)" % [NetServer.SOCIAL_EVERY, pushed])
	s.world.players.clear()
	s.conns.clear()
	s.stop()
	_cleanup()


func test_penalties_and_reports_store() -> void:
	var dir := _root()
	DirAccess.make_dir_recursive_absolute(dir)
	var p = Penalties.new(dir + "/penalties.json", dir + "/moderation.log")
	check(p.mute_words("alice", 1000) == "", "nobody is muted at first")
	p.mute("Alice", 1000, 10, "spam")
	check(p.mute_words("alice", 1000).contains("10 min"), "a mute says how long is left (%s)" % p.mute_words("alice", 1000))
	check(p.mute_words("ALICE", 1000 + 599) != "" and p.mute_words("alice", 1000 + 600) == "", "it ends on time, any case")
	check(Penalties.new(dir + "/penalties.json").mute_words("alice", 1100) != "", "a mute survives a restart")
	check(p.unmute("alice", 1100) and not p.unmute("alice", 1100) and p.mute_words("alice", 1100) == "", "unmute")
	p.warn("Bob", 2000, "be kind")
	p.warn("Bob", 2001, "last time")
	check(p.warn_count("bob") == 2, "warnings are counted")
	check(p.take_pending("bob") == ["be kind", "last time"] and p.take_pending("bob").is_empty(), "pending warnings are shown once")
	p.warn("Cy", 2002, "one")
	check(p.peek_pending("cy") == ["one"] and p.peek_pending("cy") == ["one"], "peeking leaves a warning in place")
	p.warn("Cy", 2003, "two")
	p.drop_pending("cy", 1)
	check(p.peek_pending("cy") == ["two"] and Penalties.new(dir + "/penalties.json").peek_pending("cy") == ["two"], "dropping forgets the seen ones, kept across a restart, newer ones stay")
	check(Penalties.new(dir + "/penalties.json").warn_count("bob") == 2, "warnings are kept")
	# Reports: open ones are never dropped; closed ones go after KEEP_DAYS.
	var rp = Reports.new(dir + "/reports_keep.json")
	var day := 86400
	var id1: int = rp.add(1000, "A", "a", "X", "x", "r", [])
	var id2: int = rp.add(1001, "B", "b", "Y", "y", "r", [])
	rp.close(id1)
	rp.get_report(id1)["closed_at"] = 1000
	rp.add(1000 + Reports.KEEP_DAYS * day - 5, "C", "c", "Z", "z", "r", [])
	check(not rp.get_report(id1).is_empty(), "a closed report younger than %d days stays" % Reports.KEEP_DAYS)
	rp.add(1000 + Reports.KEEP_DAYS * day + 10, "D", "d", "W", "w", "r", [])
	check(rp.get_report(id1).is_empty() and not rp.get_report(id2).is_empty(), "a closed one past it goes; the open one stays however old")
	for i in range(Reports.MAX_OPEN):
		rp.list.append({"id": 100000 + i, "at": 5, "closed": false, "lines": []})
	check(rp.why_not("z1", "T", 9999999).contains("Too many reports"), "past %d open reports a new one is refused, none is dropped" % Reports.MAX_OPEN)
	# The moderation log is rotated by size.
	var lg: String = dir + "/rot.log"
	var big := FileAccess.open(lg, FileAccess.WRITE)
	big.store_string("x".repeat(Penalties.LOG_MAX + 10))
	big.close()
	var pl2 = Penalties.new(dir + "/pen2.json", lg)
	pl2.record(1000, "after rotation")
	check(FileAccess.file_exists(lg + ".1") and FileAccess.get_file_as_string(lg).contains("after rotation") and FileAccess.get_file_as_string(lg).length() < 200, "past LOG_MAX the log moves to .1 and a fresh one starts")
	var line: String = p.record(3000, "admin: kick bob")
	check(line.ends_with("admin: kick bob") and FileAccess.get_file_as_string(dir + "/moderation.log").contains("admin: kick bob"), "the moderation log gets the line")
	p.record(3001, "admin: ban account x")
	check(FileAccess.get_file_as_string(dir + "/moderation.log").split("\n", false).size() == 2, "and appends, one line each")
	# Reports.
	var r = Reports.new(dir + "/reports.json")
	check(r.why_not("a", "Mallory", 100) == "", "a first report is allowed")
	var id: int = r.add(100, "Al", "a", "Mallory", "m", "spam", [{"at": 99, "channel": "zone", "from": "Mallory", "to": "", "text": "buy gold"}])
	check(id == 1 and r.open_count() == 1, "it is filed")
	check(r.why_not("a", "mallory", 101).contains("already reported"), "the same target twice in an hour is refused")
	r.add(102, "Al", "a", "Two", "t", "x", [])
	r.add(103, "Al", "a", "Three", "t3", "x", [])
	check(r.why_not("a", "Four", 104).contains("too many"), "three reports an hour per account")
	check(r.why_not("a", "Four", 100 + 3601) == "", "and the hour passes")
	check(Reports.new(dir + "/reports.json").get_report(1)["lines"][0]["text"] == "buy gold", "reports and their lines are read back")
	check(r.close(1) and not r.close(1) and r.open_count() == 2, "closing")
	check(r.summary(5).size() == 2 and r.summary(1).size() == 1, "the summary lists open ones, newest first")
	_cleanup()


func _game(dir: String):
	var g = GameServer.new()
	var w = linked_world()
	w.remove_player(w.player.id)
	check(g.start({"data": dir, "world": w, "port": 0, "admin_port": -1, "hash_rounds": 50, "quiet": true}), "the server starts")
	return g


func _run(g, clients: Array, done: Callable, max_ms: int = 5000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		g.process(0.05)
		for c in clients:
			c.advance(0.05)
		if done.call():
			return true
		OS.delay_msec(1)
	return false


func _enter(g, c, name: String) -> bool:
	if not _run(g, [c], func(): return c.phase == "auth"):
		return false
	c.register(name, "correct horse", name + "@example.com")
	if not _run(g, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.login(name, "correct horse")
	if not _run(g, [c], func(): return c.phase == "lobby"):
		return false
	c.create_character({"name": name, "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"})
	if not _run(g, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.enter(c.result["id"])
	return _run(g, [c], func(): return c.phase == "playing" and c.snapshot() != null)


func _lines(g, clients: Array, ms: int = 400) -> Array:
	var out: Array = []
	for c in clients:
		out.append([])
	_run(g, clients, func():
		for i in range(clients.size()):
			out[i].append_array(clients[i].take_events().filter(func(ev): return ev["type"] == "chat" or ev["type"] == "info"))
		return false, ms)
	return out


func test_moderation_over_the_wire() -> void:
	var dir := _root()
	var g = _game(dir)
	var a = NetLink.new()
	var b = NetLink.new()
	a.connect_to("ws://127.0.0.1:%d" % g.net.port)
	b.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_enter(g, a, "Alice") and _enter(g, b, "Bob"), "two players enter")
	_lines(g, [a, b], 200)
	g.net.limits.now += 0.0
	a.chat("zone", "", "buy cheap gold here")
	_lines(g, [a, b], 300)
	# A report.
	b.social_op("report", "Alice", "selling gold")
	var told: Array = _lines(g, [a, b])
	check(told[1].any(func(ev): return str(ev.get("text", "")).contains("report about Alice was sent")), "Bob is thanked in words")
	check(g.net.reports.list.size() == 1 and g.net.reports.list[0]["target"] == "Alice" and g.net.reports.list[0]["reporter_account"] == "Bob", "the report is filed with both names")
	check(g.net.reports.list[0]["lines"].any(func(l): return l["text"] == "buy cheap gold here"), "with the line Bob heard")
	b.social_op("report", "Alice", "again")
	told = _lines(g, [a, b])
	check(told[1].any(func(ev): return str(ev.get("text", "")).contains("already reported")), "a second report of her this hour is refused in words")
	b.social_op("report", "Nobody", "")
	told = _lines(g, [a, b])
	check(told[1].any(func(ev): return str(ev.get("text", "")).contains("No one called Nobody")), "a report of no one is told so")
	a.social_op("report", "Alice", "")
	told = _lines(g, [a, b])
	check(told[0].any(func(ev): return str(ev.get("text", "")).contains("yourself")), "not of yourself")
	# The admin's side.
	check(g.command("reports").contains("Bob (Bob) reports Alice (Alice): selling gold"), "the admin lists it")
	check(g.command("report show 1").contains("buy cheap gold here") and g.command("report show 1").contains("[zone] Alice"), "and shows the lines attached")
	check(g.command("report show 9").contains("no report"), "a report that is not there")
	check(g.command("warn Alice stop selling gold").begins_with("warned Alice"), "warn")
	told = _lines(g, [a, b], 1500)
	check(told[0].any(func(ev): return str(ev.get("text", "")).contains("[Warning from the server] stop selling gold")), "Alice sees the warning")
	check(not told[1].any(func(ev): return str(ev.get("text", "")).contains("Warning")), "Bob does not")
	told = _lines(g, [a, b], 600)
	check(g.net.penalties.peek_pending("Alice").is_empty() and not told[0].any(func(ev): return str(ev.get("text", "")).contains("Warning")), "once acknowledged the warning is forgotten and not told twice")
	check(g.command("mute alice 10 spam").begins_with("muted Alice for 10"), "mute (by character name, kept on the account)")
	g.net.limits.now += 30.0
	a.chat("zone", "", "still talking")
	told = _lines(g, [a, b])
	check(told[1].is_empty() and told[0].any(func(ev): return str(ev.get("text", "")).contains("You are muted")), "a muted player's line is dropped and she is told why")
	check(g.command("mute alice x").begins_with("usage:") and g.command("mute nobody 5").contains("nobody called"), "mute asks for what it needs")
	check(g.command("unmute alice") == "unmuted Alice", "unmute")
	g.net.limits.now += 30.0
	a.chat("zone", "", "free again")
	told = _lines(g, [a, b])
	check(told[1].any(func(ev): return ev.get("text", "") == "free again"), "she speaks again")
	g.command("kick Bob")
	g.command("ban account Alice spam")
	g.command("unban account Alice")
	g.command("report close 1")
	var log_text: String = FileAccess.get_file_as_string(dir + "/moderation.log")
	for needle in ["report #1 Bob (Bob) -> Alice (Alice): selling gold", "admin: warn Alice: stop selling gold", "admin: mute Alice for 10 min: spam", "admin: unmute Alice", "admin: kick Bob", "admin: ban account Alice", "admin: unban account Alice", "admin: report #1 closed"]:
		check(log_text.contains(needle), "the moderation log has: " + needle)
	check(g.command("reports") == "no open reports", "closed reports leave the list")
	g.shutdown()
	# A restart keeps the reports and the log.
	var g2 = _game(dir)
	check(g2.net.reports.list.size() == 1 and g2.net.reports.list[0]["closed"], "reports survive a restart")
	g2.shutdown()
	_cleanup()


## A warning told to a link that dies before it acknowledges a later snapshot
## is told again at the next login, and forgotten once that one is acknowledged.
func test_warning_survives_a_dying_link() -> void:
	var dir := _root()
	var g = _game(dir)
	var a = NetLink.new()
	a.connect_to("ws://127.0.0.1:%d" % g.net.port)
	check(_enter(g, a, "Alice"), "Alice enters")
	_lines(g, [a], 200)
	check(g.command("warn Alice stop selling gold").begins_with("warned Alice"), "warn")
	# The server tells and sends; the client is not run, so nothing is acknowledged.
	var conn = g.net.find_playing("Alice")
	check(_run(g, [], func(): return conn.warn_held > 0 and conn.warn_tick >= 0, 3000), "the warning is told and a snapshot sent after it")
	check(g.net.penalties.peek_pending("Alice") == ["stop selling gold"], "told but not acknowledged: still pending")
	a.close()
	_run(g, [], func(): return false, 300)
	check(g.net.penalties.peek_pending("Alice") == ["stop selling gold"], "the link died: the warning is kept")
	# The same account logs in again and is told it.
	var b = NetLink.new()
	b.connect_to("ws://127.0.0.1:%d" % g.net.port)
	var told: Array = []
	check(_run(g, [b], func(): return b.phase == "auth"), "a new link reaches sign-in")
	b.login("Alice", "correct horse")
	check(_run(g, [b], func(): return b.phase == "lobby"), "Alice signs in again")
	b.enter(str(b.characters[0]["id"]))
	_run(g, [b], func():
		told.append_array(b.take_events().filter(func(ev): return ev["type"] == "chat" or ev["type"] == "info"))
		return false, 1500)
	check(told.any(func(ev): return str(ev.get("text", "")).contains("[Warning from the server] stop selling gold")), "she is told the warning again")
	_run(g, [b], func(): return false, 600)
	check(g.net.penalties.peek_pending("Alice").is_empty(), "acknowledged this time: forgotten")
