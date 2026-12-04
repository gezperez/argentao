extends "res://tests/base.gd"
## Accounts, character files and play (docs/SERVER.md SV4).

const Accounts = preload("res://server/accounts.gd")
const Password = preload("res://server/password.gd")
const Store = preload("res://server/store.gd")
const Play = preload("res://server/play.gd")

const TESTS: Array[String] = [
	"test_password_hash",
	"test_account_rules",
	"test_character_files",
	"test_autosave_is_staggered",
	"test_atomic_write",
	"test_login_play_logout_login",
	"test_killed_server_loses_one_interval",
	"test_old_save_becomes_a_character",
	"test_versions",
	"test_two_characters_one_world",
]

const ROUNDS := 50
var _dirs: Array = []


func _root() -> String:
	var dir: String = "%s/test_accounts_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec()]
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


func after_each_cleanup() -> void:
	for dir in _dirs:
		_rm(dir)
	_dirs.clear()


func _accounts() -> Accounts:
	return Accounts.new(_root(), ROUNDS)


func _with_account(a, name: String = "alice") -> void:
	var made: Dictionary = a.create_account(name, "correct horse", name + "@example.com")
	check(made["ok"], "an account is made: %s" % made["error"])


func test_password_hash() -> void:
	var h1: String = Password.hash_password("correct horse", ROUNDS)
	var h2: String = Password.hash_password("correct horse", ROUNDS)
	check(h1 != h2, "the same password hashes differently (a salt)")
	check(not h1.contains("correct horse"), "and the password is not in it")
	check(Password.verify("correct horse", h1) and Password.verify("correct horse", h2), "the right password verifies")
	check(not Password.verify("correct horsf", h1) and not Password.verify("", h1), "a wrong one does not")
	check(not Password.verify("x", "plain text") and not Password.verify("x", "md5$1$a$b"), "an unknown scheme never verifies")
	check(not Password.needs_rehash(h1, ROUNDS) and Password.needs_rehash(h1, ROUNDS + 1), "fewer rounds than now: made again")
	# A known answer (RFC 7914 section 11 gives PBKDF2-HMAC-SHA-256 for
	# "passwd"/"salt", 1 round): 55ac046e56e3089fec1691c22544b605f9418...
	var key: PackedByteArray = Password._pbkdf2("passwd".to_utf8_buffer(), "salt".to_utf8_buffer(), 1)
	check(key.hex_encode().begins_with("55ac046e56e3089fec1691c22544b605"), "PBKDF2 matches the published test vector")
	var t0: int = Time.get_ticks_msec()
	var slow: String = Password.hash_password("correct horse")
	var ms: int = Time.get_ticks_msec() - t0
	print("    note: one hash at %d rounds takes %d ms" % [Password.ROUNDS, ms])
	check(Password.verify("correct horse", slow) and ms > 20, "the real rounds are slow on purpose (%d ms)" % ms)


func test_account_rules() -> void:
	var a = _accounts()
	_with_account(a)
	check(not a.create_account("Alice", "another pass", "x@example.com")["ok"], "a name is taken whatever its case")
	for bad in ["ab", "../etc", "a b c", "name/with/slash", "x".repeat(21), ""]:
		check(not a.create_account(bad, "correct horse", "x@example.com")["ok"], "'%s' is not a name" % bad)
	check(not a.create_account("bob", "short", "bob@example.com")["ok"], "a short password is refused")
	for bad in ["", "bob", "bob@", "@example.com", "bob@example", "b ob@example.com", "a@b@c.com"]:
		check(not a.create_account("bob", "correct horse", bad)["ok"], "'%s' is not an email" % bad)
	check(a.login("alice", "correct horse")["ok"] and a.login("ALICE", "correct horse")["ok"], "login with the right password")
	var wrong: Dictionary = a.login("alice", "wrong password")
	var unknown: Dictionary = a.login("nobody", "correct horse")
	check(not wrong["ok"] and wrong["error"] == unknown["error"], "a wrong password and an unknown name get the same answer")
	check(not a.account("alice").has("hash") and a.account("alice")["email"] == "alice@example.com", "the account shows its email, never its hash")
	var raw: String = FileAccess.get_file_as_string(a.root + "/accounts/alice.json")
	check(not raw.contains("correct horse") and raw.contains("pbkdf2-sha256$"), "the file holds a hash, not the password")
	check(a.change_password("alice", "correct horse", "a new password")["ok"] and a.login("alice", "a new password")["ok"] and not a.login("alice", "correct horse")["ok"], "a password can be changed with the old one")
	check(not a.change_password("alice", "wrong", "another one!")["ok"], "and not without it")
	check(a.set_email("alice", "al@example.org")["ok"] and a.account("alice")["email"] == "al@example.org" and not a.set_email("alice", "nope")["ok"], "the email can be changed")
	# A hash of fewer rounds is made again at the next login.
	var old = Accounts.new(a.root, 10)
	old.create_account("carol", "correct horse", "c@example.com")
	var before: String = FileAccess.get_file_as_string(a.root + "/accounts/carol.json")
	check(a.login("carol", "correct horse")["ok"], "an older hash still logs in")
	check(FileAccess.get_file_as_string(a.root + "/accounts/carol.json") != before and Password.verify("correct horse", Store.read_json(a.root + "/accounts/carol.json")["hash"]), "and is made again with the current rounds")
	after_each_cleanup()


func test_character_files() -> void:
	var a = _accounts()
	_with_account(a)
	_with_account(a, "bob")
	var w = open_world()
	var content: Dictionary = w.player_save(w.player)
	var ids: Array = []
	for i in range(Accounts.MAX_CHARACTERS):
		content["player"]["display_name"] = "Hero%d" % i
		var made: Dictionary = a.create_character("alice", content)
		check(made["ok"], "character %d" % (i + 1))
		ids.append(made["id"])
	check(not a.create_character("alice", content)["ok"], "an eleventh is refused: up to %d" % Accounts.MAX_CHARACTERS)
	check(a.characters("alice").size() == 10 and a.characters("bob").is_empty(), "each account lists its own")
	check(not a.create_character("alice", {"player": {}})["ok"] and not a.create_character("alice", {})["ok"], "only a character is kept")
	check(a.load_character("bob", ids[0]).is_empty() and not a.save_character("bob", ids[0], content) and not a.delete_character("bob", ids[0]), "another account cannot read, write or delete it")
	check(a.load_character("alice", "../accounts/alice").is_empty(), "an id is never a path")
	check(a.delete_character("alice", ids[0]) and a.characters("alice").size() == 9 and not FileAccess.file_exists(a.root + "/characters/%s.json" % ids[0]), "deleting frees a place and removes the file")
	content["player"]["display_name"] = "Hero0"
	check(a.create_character("alice", content)["ok"], "which can be used (and Hero0 is free again)")
	after_each_cleanup()


func test_atomic_write() -> void:
	var dir: String = _root()
	Store.ensure_dir(dir)
	var path: String = dir + "/x.json"
	check(Store.write_json(path, {"a": 1}) and not FileAccess.file_exists(path + ".tmp"), "a write leaves no temporary file")
	# A crash while writing: half a file under the temporary name.
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string("{\"a\": 2, \"b\"")
	f.close()
	check(Store.read_json(path) == {"a": 1}.duplicate() or int(Store.read_json(path)["a"]) == 1, "the old file is whole after a crash mid-write")
	check(Store.write_json(path, {"a": 3}) and int(Store.read_json(path)["a"]) == 3 and not FileAccess.file_exists(path + ".tmp"), "and the next write goes through")
	check(Store.read_json(dir + "/none.json").is_empty(), "a missing file reads as empty")
	var g := FileAccess.open(dir + "/bad.json", FileAccess.WRITE)
	g.store_string("not json")
	g.close()
	check(Store.read_json(dir + "/bad.json").is_empty(), "so does one that is not JSON")
	after_each_cleanup()


## Same stand-in for a login: a fresh world whose clock is the server's.
func _world_at(tick: int):
	var w = linked_world()
	w.remove_player(w.player.id)
	w.tick = tick
	return w


func test_login_play_logout_login() -> void:
	var a = _accounts()
	_with_account(a)
	var w0 = linked_world()
	var made: Dictionary = a.create_character("alice", w0.player_save(w0.player))
	var id: String = made["id"]
	# First session.
	var w1 = _world_at(1000)
	var play1 = Play.new(w1, a)
	var r1: Dictionary = play1.login("alice", id)
	check(r1["ok"], "log in: %s" % r1["error"])
	var p = r1["body"]
	check(w1.players.has(p.id) and p.alive, "the character is in the world")
	p.gold += 77
	p.inventory["red_potion"] = int(p.inventory.get("red_potion", 0)) + 3
	p.xp += 40
	w1.travel("cave", Vector2i(4, 4), p)
	for i in range(120):
		w1.step()
	var seen: Dictionary = w1.player_save(p)
	var before: Dictionary = p.to_dict(w1.tick)
	check(play1.logout(id) and not w1.players.has(p.id) and play1.online.is_empty(), "log out: the body leaves the world")
	# Second session, on another world with the same clock.
	var w2 = _world_at(w1.tick)
	var play2 = Play.new(w2, a)
	var r2: Dictionary = play2.login("alice", id)
	check(r2["ok"], "log in again: %s" % r2["error"])
	var q = r2["body"]
	check(JSON.stringify(q.to_dict(w2.tick), "", true) == JSON.stringify(before, "", true), "the same character, field for field")
	check(q.zone == "cave" and q.gold == before["gold"] and q.xp == before["xp"], "in the same zone, with the same gold and xp")
	check(q.visited.has("cave") and q.visited.has("overworld"), "and the zones they had seen")
	check(JSON.stringify(w2.player_save(q)["visited"]) == JSON.stringify(seen["visited"]), "the same visited list")
	check(q.explored.has("cave") and q.explored["cave"] == p.explored["cave"], "and the same tiles seen")
	# Logging in twice is refused; a wrong id is refused.
	check(not play2.login("alice", id)["ok"], "the same character cannot be in twice")
	check(not play2.login("alice", "cffffffffffffffff")["ok"], "an unknown character is refused")
	after_each_cleanup()


func test_killed_server_loses_one_interval() -> void:
	var a = _accounts()
	_with_account(a)
	var w0 = linked_world()
	var id: String = a.create_character("alice", w0.player_save(w0.player))["id"]
	var w1 = _world_at(0)
	var play1 = Play.new(w1, a, 100)
	var p = play1.login("alice", id)["body"]
	var gold0: int = p.gold
	for i in range(50):
		w1.step()
		play1.after_tick()
	p.gold = gold0 + 10
	for i in range(70):
		w1.step()
		play1.after_tick()
	check(w1.tick == 120, "the world is at tick 120")
	p.gold = gold0 + 99
	for i in range(70):
		w1.step()
		play1.after_tick()
	check(w1.tick == 190, "tick 190: no autosave since 100")
	# The server is killed here: nothing is saved, nothing is logged out.
	var w2 = _world_at(190)
	var q = Play.new(w2, a, 100).login("alice", id)["body"]
	check(q.gold == gold0 + 10, "the character comes back as of the last autosave: the 89 gold won after it are lost, the 10 before it kept")
	# Had it lived on, the next autosave would have kept it.
	for i in range(20):
		w1.step()
		play1.after_tick()
	check(a.load_character("alice", id)["player"]["gold"] == gold0 + 99, "the next autosave keeps the later gold")
	# A clean shutdown loses nothing.
	p.gold = gold0 + 500
	play1.shutdown()
	check(a.load_character("alice", id)["player"]["gold"] == gold0 + 500 and w1.players.is_empty(), "a clean shutdown saves everyone and empties the world")
	after_each_cleanup()


func test_old_save_becomes_a_character() -> void:
	var a = _accounts()
	_with_account(a)
	var w = linked_world()
	w.player.gold = 321
	w.player.level = 4
	w.travel("cave", Vector2i(4, 4))
	var path: String = _root() + "/save.json"
	Store.ensure_dir(path.get_base_dir())
	var state: Dictionary = JSON.parse_string(JSON.stringify(w.save_state(true)))
	Store.write_json(path, state)
	var id: String = a.import_legacy_file("alice", path)
	check(id != "" and a.characters("alice").size() == 1, "the old save is a character on first login")
	var w2 = _world_at(w.tick)
	var r: Dictionary = Play.new(w2, a).login("alice", id)
	check(r["ok"] and r["body"].gold == 321 and r["body"].level == 4 and r["body"].zone == "cave", "with what it held (gold, level, place)")
	check(r["body"].visited.has("cave"), "and its zones seen")
	check(a.import_legacy_file("alice", path) == "" and not a.import_legacy("alice", state)["ok"], "and only once")
	_with_account(a, "bob")
	check(a.import_legacy("bob", {"version": 2})["ok"] == false, "something that is not a save is refused")
	after_each_cleanup()


func test_versions() -> void:
	var a = _accounts()
	_with_account(a)
	var w = open_world()
	var id: String = a.create_character("alice", w.player_save(w.player))["id"]
	check(int(Store.read_json(a.root + "/characters/%s.json" % id)["version"]) == Accounts.CHARACTER_VERSION, "a file carries its version")
	# An old file: no version, no tiles, no visited list.
	var file: Dictionary = Store.read_json(a.root + "/characters/%s.json" % id)
	for k in ["version", "explored", "visited", "saved_at"]:
		file.erase(k)
	Store.write_json(a.root + "/characters/%s.json" % id, file)
	var up: Dictionary = a.load_character("alice", id)
	check(int(up["version"]) == Accounts.CHARACTER_VERSION and up.has("explored") and up.has("visited"), "an older file is brought up to date when read")
	var r: Dictionary = Play.new(open_world(), a).login("alice", id)
	check(r["ok"], "and can be played")
	# A file from a newer server is not guessed at.
	file["version"] = Accounts.CHARACTER_VERSION + 1
	Store.write_json(a.root + "/characters/%s.json" % id, file)
	check(a.load_character("alice", id).is_empty(), "a newer file is refused")
	after_each_cleanup()


func test_two_characters_one_world() -> void:
	var a = _accounts()
	_with_account(a)
	_with_account(a, "bob")
	var w0 = linked_world()
	var sa: Dictionary = w0.player_save(w0.player)
	sa["player"]["display_name"] = "Alicia"
	var sb: Dictionary = w0.player_save(w0.player)
	sb["player"]["display_name"] = "Roberto"
	var ra: Dictionary = a.create_character("alice", sa)
	var rb: Dictionary = a.create_character("bob", sb)
	check(ra.get("ok", false) and rb.get("ok", false), "both characters are made (names differ)")
	var ia: String = ra["id"]
	var ib: String = rb["id"]
	var w = _world_at(0)
	var play = Play.new(w, a)
	var pa = play.login("alice", ia)["body"]
	var pb = play.login("bob", ib)["body"]
	check(w.players.size() == 2 and pa.id != pb.id, "two accounts play in one world")
	check(not play.login("bob", ia)["ok"], "an account cannot play another's character")
	pa.gold = 5
	pb.gold = 6
	check(play.save_all() == 2, "save_all writes both")
	check(play.logout(ia) and w.players.size() == 1 and w.players.has(pb.id), "one logs out, the other stays")
	for i in range(100):
		w.step()
	check(pb.alive, "the world carries on")
	check(a.load_character("alice", ia)["player"]["gold"] == 5 and a.load_character("bob", ib)["player"]["gold"] == 6, "each file has its own character")
	after_each_cleanup()


## The autosave writes each character at its own tick of the interval (SCALE 18.11): never more than a
## few in one tick, and each one once an interval.
func test_autosave_is_staggered() -> void:
	var a = _accounts()
	var w0 = linked_world()
	var w = _world_at(0)
	var interval := 60
	var play = Play.new(w, a, interval)
	var ids: Array = []
	for i in range(12):
		var an := "user%d" % i
		_with_account(a, an)
		var content: Dictionary = w0.player_save(w0.player)
		content["player"]["display_name"] = "Hero%d" % i
		var r: Dictionary = a.create_character(an, content)
		check(r.get("ok", false), "character %d is made" % i)
		w.tick = (i * 7) % 20
		check(play.login(an, r["id"])["ok"], "character %d logs in at tick %d" % [i, w.tick])
		ids.append(r["id"])
	# Mark each character's body so a save shows (gold = tick-stamped), then run an interval and count what each tick wrote.
	var per_tick := {}
	var seen := {}
	w.tick = 100
	for t in range(interval * 2):
		w.tick = 100 + t
		for i in range(12):
			var body = w.players[int(play.online[ids[i]]["player"])]
			body.gold = 1000 + t
		play.after_tick()
		for i in range(12):
			var g: int = int(a.load_character("user%d" % i, ids[i])["player"]["gold"])
			if g == 1000 + t:
				per_tick[t] = int(per_tick.get(t, 0)) + 1
				seen[ids[i]] = int(seen.get(ids[i], 0)) + 1
	var worst := 0
	for t in per_tick:
		worst = maxi(worst, per_tick[t])
	check(worst <= 2, "at most 2 characters are written in one tick (%d)" % worst)
	check(seen.size() == 12, "every character was saved (%d of 12)" % seen.size())
	var once_each := true
	for id in seen:
		if seen[id] != 2:
			once_each = false
	check(once_each, "each was saved once an interval (twice in two)")
	play.shutdown()
	after_each_cleanup()
