extends RefCounted
## Accounts and their characters on the server's disk (docs/SERVER.md SV4).
##
##   <root>/accounts/<name, lower case>.json   name, email, password hash,
##                                             the ids of its characters
##   <root>/characters/<id>.json               one character, as a file
##
## A character file is `World.player_save` plus a version, its id and its
## account. Files are written to a temporary name and moved into place
## (`Store`), so a crash leaves the old file or the new one. The world is
## saved elsewhere (`World.save_state`).

const Password = preload("res://server/password.gd")
const Store = preload("res://server/store.gd")
const Data = preload("res://sim/data.gd")

## The version of a character file. Saves live for months: a file of an
## older version is brought up one step at a time (`migrate`), a newer one is
## refused rather than guessed at.
const CHARACTER_VERSION := 1
const AccountRules = preload("res://sim/link/account_rules.gd")
const MAX_CHARACTERS := AccountRules.MAX_CHARACTERS
const MIN_PASSWORD := AccountRules.MIN_PASSWORD

var root: String
var rounds: int
## Character names are unique, compared without case: lower-case name -> id.
## Built from the files at the first need, kept up to date by create/delete.
var _names := {}
var _names_ready := false


func _init(dir: String, hash_rounds: int = Password.ROUNDS) -> void:
	root = dir.trim_suffix("/")
	rounds = hash_rounds
	Store.ensure_dir(root + "/accounts")
	Store.ensure_dir(root + "/characters")


# --- accounts ---------------------------------------------------------------

## Letters, digits and underscore, 3 to 20 long (so a name is always a safe
## file name).
static func valid_name(name: String) -> bool:
	return AccountRules.valid_name(name)


static func valid_email(email: String) -> bool:
	return AccountRules.valid_email(email)


func _account_path(name: String) -> String:
	return "%s/accounts/%s.json" % [root, name.to_lower()]


func _character_path(id: String) -> String:
	return "%s/characters/%s.json" % [root, id]


func has_account(name: String) -> bool:
	return valid_name(name) and FileAccess.file_exists(_account_path(name))


## {"ok": bool, "error": text}.
func create_account(name: String, password: String, email: String) -> Dictionary:
	var bad: String = check_new(name, password, email)
	if bad != "":
		return _no(bad)
	return add_account(name, Password.hash_password(password, rounds), email)


## Why a new account cannot be made, or "" (cheap: no hashing).
func check_new(name: String, password: String, email: String) -> String:
	if not valid_name(name):
		return "A name is 3 to 20 letters, digits or underscores."
	if password.length() < MIN_PASSWORD:
		return "A password is at least %d characters." % MIN_PASSWORD
	if not valid_email(email):
		return "That is not an email address."
	if has_account(name):
		return "That name is taken."
	return ""


## Stores an account whose password is already hashed (the server hashes on
## another thread, then stores here on the tick's).
func add_account(name: String, hashed: String, email: String, confirmed: bool = true) -> Dictionary:
	if has_account(name):
		return _no("That name is taken.")
	var data := {"version": 1, "name": name, "email": email, "hash": hashed,
		"characters": [], "created": Time.get_unix_time_from_system(), "legacy_imported": false}
	if not confirmed:
		data["confirmed"] = false
	if not Store.write_json(_account_path(name), data):
		return _no("The account could not be saved.")
	return {"ok": true, "error": ""}


## Checks a password. The same answer for an unknown name and a wrong
## password. A hash of an older scheme or fewer rounds is made again.
func login(name: String, password: String) -> Dictionary:
	var stored: String = stored_hash(name)
	var job: Dictionary = check_password(password, stored, rounds)
	if not job["ok"]:
		return _no("Wrong name or password.")
	finish_login(name, job)
	return {"ok": true, "error": ""}


## A new hash, for a thread to make (touches no file).
static func hash_new(password: String, hash_rounds: int) -> String:
	return Password.hash_password(password, hash_rounds)


## The stored hash (read on the tick's thread), "" for an unknown name.
func stored_hash(name: String) -> String:
	return str(_read_account(name).get("hash", ""))


## The slow part of a login, on its own so it can run on another thread:
## touches no file. {"ok", "rehash": a new hash when the stored one is old}.
static func check_password(password: String, stored: String, hash_rounds: int) -> Dictionary:
	if stored == "" or not Password.verify(password, stored):
		return {"ok": false, "rehash": ""}
	var again := ""
	if Password.needs_rehash(stored, hash_rounds):
		again = Password.hash_password(password, hash_rounds)
	return {"ok": true, "rehash": again}


## After a good `check_password`: writes the new hash, if there is one.
func finish_login(name: String, job: Dictionary) -> void:
	if str(job.get("rehash", "")) != "":
		var data: Dictionary = _read_account(name)
		if not data.is_empty():
			data["hash"] = job["rehash"]
			Store.write_json(_account_path(name), data)


func change_password(name: String, old: String, new_password: String) -> Dictionary:
	if new_password.length() < MIN_PASSWORD:
		return _no("A password is at least %d characters." % MIN_PASSWORD)
	if not login(name, old)["ok"]:
		return _no("Wrong name or password.")
	var data: Dictionary = _read_account(name)
	data["hash"] = Password.hash_password(new_password, rounds)
	return {"ok": Store.write_json(_account_path(name), data), "error": ""}


func set_email(name: String, email: String) -> Dictionary:
	var data: Dictionary = _read_account(name)
	if data.is_empty() or not valid_email(email):
		return _no("That is not an email address.")
	data["email"] = email
	return {"ok": Store.write_json(_account_path(name), data), "error": ""}


# --- password reset (docs/SERVER.md 13.8) -------------------------------------

const RESET_SECONDS := 1800
const RESET_TRIES := 5
## No 0/O/1/I: a code is read from a mail and typed.
const RESET_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


static func _code_text(raw: String) -> String:
	var out := ""
	for ch in raw.to_upper():
		if RESET_ALPHABET.contains(ch):
			out += ch
	return out


static func _code_hash(salt: String, code: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((salt + ":" + code).to_utf8_buffer())
	return ctx.finish().hex_encode()


## Makes a reset code for the account (12 characters from a 32-letter alphabet:
## 60 bits, shown as ABCD-EFGH-JKLM), stores only its salted hash, its expiry
## and the tries left; a code made before is replaced. {"ok", "code", "email"};
## not ok for an unknown account or one with no address.
func begin_reset(name: String, now: int) -> Dictionary:
	return _begin_code(name, "reset", now)


## The same for the confirmation of a new account (SERVER 13.12): its own code in
## the account file (`confirm`), the same format, expiry and tries.
func begin_confirm(name: String, now: int) -> Dictionary:
	if is_confirmed(name):
		return _no("not waiting for confirmation")
	return _begin_code(name, "confirm", now)


func _begin_code(name: String, key: String, now: int) -> Dictionary:
	var data: Dictionary = _read_account(name)
	if data.is_empty() or not valid_email(str(data.get("email", ""))):
		return _no("no such account or no address")
	var crypto := Crypto.new()
	var bytes: PackedByteArray = crypto.generate_random_bytes(12)
	var code := ""
	for b in bytes:
		code += RESET_ALPHABET[int(b) % RESET_ALPHABET.length()]
	var salt: String = crypto.generate_random_bytes(8).hex_encode()
	data[key] = {"hash": _code_hash(salt, code), "salt": salt, "expires": now + RESET_SECONDS, "tries": 0}
	if not Store.write_json(_account_path(name), data):
		return _no("could not save")
	return {"ok": true, "error": "", "code": "%s-%s-%s" % [code.substr(0, 4), code.substr(4, 4), code.substr(8, 4)], "email": str(data["email"])}


## "" when `code` is the account's current reset code and not past its time;
## else why not, in words. A wrong code costs one of the tries (the code dies
## with the last); an old one is dropped.
func check_reset(name: String, code: String, now: int) -> String:
	return _check_code(name, "reset", code, now)


## "" when `code` is the account's current confirmation code (same rules).
func check_confirm(name: String, code: String, now: int) -> String:
	return _check_code(name, "confirm", code, now)


func _check_code(name: String, key: String, code: String, now: int) -> String:
	var data: Dictionary = _read_account(name)
	var r = data.get(key)
	var bad := "That code is wrong or has run out. Ask for a new one."
	if typeof(r) != TYPE_DICTIONARY:
		return bad
	if now > int(r.get("expires", 0)) or int(r.get("tries", 0)) >= RESET_TRIES:
		data.erase(key)
		Store.write_json(_account_path(name), data)
		return bad
	var given: String = _code_text(code)
	var want_hash: String = str(r.get("hash", ""))
	var got_hash: String = _code_hash(str(r.get("salt", "")), given)
	var diff: int = want_hash.length() ^ got_hash.length()
	for i in range(mini(want_hash.length(), got_hash.length())):
		diff |= want_hash.unicode_at(i) ^ got_hash.unicode_at(i)
	if given.length() == 12 and diff == 0:
		return ""
	r["tries"] = int(r.get("tries", 0)) + 1
	if int(r["tries"]) >= RESET_TRIES:
		data.erase(key)
	Store.write_json(_account_path(name), data)
	return bad


## Sets the new (already hashed) password and spends the code, if there still
## is one that has not run out: so a code works once even when two requests
## race. Returns whether it was set.
func finish_reset(name: String, new_hash: String, now: int) -> bool:
	var data: Dictionary = _read_account(name)
	var r = data.get("reset")
	if typeof(r) != TYPE_DICTIONARY or now > int(r.get("expires", 0)):
		return false
	data.erase("reset")
	data["hash"] = new_hash
	return Store.write_json(_account_path(name), data)


## Whether the account has confirmed its address. An account made before
## confirmation existed has no `confirmed` key and counts as confirmed.
func is_confirmed(name: String) -> bool:
	var data: Dictionary = _read_account(name)
	return not data.is_empty() and data.get("confirmed", true) == true


## Marks the account confirmed and spends its code; false when there is none
## left that has not run out (so a code works once).
func finish_confirm(name: String, now: int) -> bool:
	var data: Dictionary = _read_account(name)
	var r = data.get("confirm")
	if data.is_empty() or typeof(r) != TYPE_DICTIONARY or now > int(r.get("expires", 0)):
		return false
	data.erase("confirm")
	data["confirmed"] = true
	return Store.write_json(_account_path(name), data)


## Deletes the accounts still unconfirmed `max_age` seconds after they were made
## (name and address are free again); returns their names.
func purge_unconfirmed(now: int, max_age: int) -> Array:
	var gone: Array = []
	var accounts_dir: String = root + "/accounts"
	for f in DirAccess.get_files_at(accounts_dir):
		if not f.ends_with(".json"):
			continue
		var a: Dictionary = Store.read_json(accounts_dir + "/" + f)
		if a.get("confirmed", true) == true:
			continue
		if now - int(a.get("created", now)) >= max_age and a.get("characters", []).is_empty():
			gone.append(str(a.get("name", "")))
	for n in gone:
		delete_account(n)
	return gone


## How many accounts wait for confirmation.
func unconfirmed_count() -> int:
	var n := 0
	var accounts_dir: String = root + "/accounts"
	for f in DirAccess.get_files_at(accounts_dir):
		if f.ends_with(".json") and Store.read_json(accounts_dir + "/" + f).get("confirmed", true) != true:
			n += 1
	return n


## The account without its hash.
func account(name: String) -> Dictionary:
	var data: Dictionary = _read_account(name)
	data.erase("hash")
	data.erase("reset")
	data.erase("confirm")
	return data


func _read_account(name: String) -> Dictionary:
	if not valid_name(name):
		return {}
	return Store.read_json(_account_path(name))


static func _no(text: String) -> Dictionary:
	return {"ok": false, "error": text}


# --- character names (unique, owner decision 2026-12-04) --------------------

const NAME_TAKEN := "That name is taken. Choose another."


static func _name_key(name: String) -> String:
	return name.strip_edges().to_lower()


func _ensure_names() -> void:
	if _names_ready:
		return
	_names_ready = true
	_names = {}
	for r in _all_characters():
		_names[_name_key(r["name"])] = r["id"]


## Every character of every account, oldest account first, then by id:
## [{"account", "id", "name"}].
func _all_characters() -> Array:
	var rows: Array = []
	var accounts_dir: String = root + "/accounts"
	for f in DirAccess.get_files_at(accounts_dir):
		if not f.ends_with(".json"):
			continue
		var a: Dictionary = Store.read_json(accounts_dir + "/" + f)
		for id in a.get("characters", []):
			var c: Dictionary = Store.read_json(_character_path(str(id)))
			if c.is_empty():
				continue
			rows.append({"account": str(a.get("name", f.trim_suffix(".json"))), "id": str(id), "name": str(c.get("player", {}).get("display_name", "")),
				"created": float(a.get("created", 0))})
	rows.sort_custom(func(x, y): return x["created"] < y["created"] or (x["created"] == y["created"] and x["id"] < y["id"]))
	return rows


## True when a character already has this name (any case).
func name_taken(char_name: String) -> bool:
	_ensure_names()
	return _names.has(_name_key(char_name))


## `char_name`, or the name with the first number that makes it free
## ("Aria2", "Aria3"...); at most 16 letters, as a name may be.
func free_name(char_name: String) -> String:
	var n: String = char_name.strip_edges()
	if not name_taken(n):
		return n
	var i := 2
	while true:
		var cand: String = n.substr(0, 16 - str(i).length()) + str(i)
		if not name_taken(cand):
			return cand
		i += 1
	return n


## Once at load: characters that share a name (from before names were
## unique) keep the name for the oldest and get a number added for the rest.
## Returns [{"account", "id", "old", "new"}] for what changed, so the caller
## can clean friend lists that pointed at the old name.
func fix_duplicate_names() -> Array:
	_names_ready = true
	_names = {}
	var changed: Array = []
	for r in _all_characters():
		var key: String = _name_key(r["name"])
		if not _names.has(key):
			_names[key] = r["id"]
			continue
		var fresh: String = free_name(r["name"])
		var file: Dictionary = Store.read_json(_character_path(r["id"]))
		if file.has("player"):
			file["player"]["display_name"] = fresh
			if Store.write_json(_character_path(r["id"]), file):
				_names[_name_key(fresh)] = r["id"]
				changed.append({"account": r["account"], "id": r["id"], "old": r["name"], "new": fresh})
	return changed


# --- characters -------------------------------------------------------------

## The account's characters, for the list a player picks from.
func characters(name: String) -> Array:
	var out: Array = []
	for id in _read_account(name).get("characters", []):
		var c: Dictionary = Store.read_json(_character_path(str(id)))
		if c.is_empty():
			continue
		var d: Dictionary = c.get("player", {})
		out.append({"id": str(id), "name": str(d.get("display_name", "")), "class_id": Data.class_now(str(d.get("class_id", ""))),
			"level": int(d.get("level", 1)), "zone": str(d.get("zone", "")), "saved_at": c.get("saved_at", 0)})
	return out


## Adds a new character from `World.player_save` data. {"ok", "error", "id"}.
func create_character(name: String, content: Dictionary) -> Dictionary:
	var data: Dictionary = _read_account(name)
	if data.is_empty():
		return _no("No such account.")
	if typeof(content.get("player")) != TYPE_DICTIONARY or not content["player"].has("class_id"):
		return _no("That is not a character.")
	var ids: Array = data["characters"]
	if ids.size() >= MAX_CHARACTERS:
		return _no("An account has at most %d characters." % MAX_CHARACTERS)
	var wanted: String = str(content["player"].get("display_name", ""))
	if wanted != "" and name_taken(wanted):
		var taken := _no(NAME_TAKEN)
		taken["code"] = "name_taken"
		return taken
	var id: String = "c" + Crypto.new().generate_random_bytes(8).hex_encode()
	var file: Dictionary = content.duplicate()
	file["id"] = id
	file["account"] = str(data["name"])
	file["version"] = CHARACTER_VERSION
	file["saved_at"] = Time.get_unix_time_from_system()
	# The character first: a crash between the two leaves a file nobody lists.
	if not Store.write_json(_character_path(id), file):
		return _no("The character could not be saved.")
	ids.append(id)
	if not Store.write_json(_account_path(name), data):
		return _no("The account could not be saved.")
	if wanted != "":
		_names[_name_key(wanted)] = id
	var out := {"ok": true, "error": "", "id": id}
	return out


## Writes a character's file again (logout, the timer, shutdown). False when
## the character is not this account's.
func save_character(name: String, id: String, content: Dictionary) -> bool:
	if not _owns(name, id):
		return false
	var file: Dictionary = content.duplicate()
	file["id"] = id
	file["account"] = str(_read_account(name)["name"])
	file["version"] = CHARACTER_VERSION
	file["saved_at"] = Time.get_unix_time_from_system()
	return Store.write_json(_character_path(id), file)


## A character as `World.player_restore` takes it, brought to the current
## version; empty when it is not this account's, is missing or is newer than
## this server knows.
func load_character(name: String, id: String) -> Dictionary:
	if not _owns(name, id):
		return {}
	return migrate(Store.read_json(_character_path(id)))


## True while the account still has this character (it is not deleted).
func has_character(name: String, id: String) -> bool:
	return _owns(name, id)


## The name of one of the account's characters ("" when it is not there).
func character_name(name: String, id: String) -> String:
	if not _owns(name, id):
		return ""
	return str(Store.read_json(_character_path(id)).get("player", {}).get("display_name", ""))


## Removes the account: its characters' files, then the account's own (its
## password hash, email and reset code go with it). The names of the characters
## it had are returned so the caller can clean friend lists. False when there
## is no such account. Bans stay (they are by name, kept in bans.json).
func delete_account(name: String) -> Dictionary:
	var data: Dictionary = _read_account(name)
	if data.is_empty():
		return {"ok": false, "names": []}
	var names: Array = []
	for id in data.get("characters", []):
		var cname: String = str(Store.read_json(_character_path(str(id))).get("player", {}).get("display_name", ""))
		if cname != "":
			names.append(cname)
			_ensure_names()
			if _names.get(_name_key(cname), "") == str(id):
				_names.erase(_name_key(cname))
		if str(id).is_valid_identifier():
			Store.remove(_character_path(str(id)))
	Store.remove(_account_path(name))
	return {"ok": true, "names": names}


func delete_character(name: String, id: String) -> bool:
	if not _owns(name, id):
		return false
	var data: Dictionary = _read_account(name)
	data["characters"].erase(id)
	if not Store.write_json(_account_path(name), data):
		return false
	var gone: String = str(Store.read_json(_character_path(id)).get("player", {}).get("display_name", ""))
	Store.remove(_character_path(id))
	_ensure_names()
	if _names.get(_name_key(gone), "") == id:
		_names.erase(_name_key(gone))
	return true


func _owns(name: String, id: String) -> bool:
	if id.is_empty() or not id.is_valid_identifier():
		return false
	return _read_account(name).get("characters", []).has(id)


# --- versions ---------------------------------------------------------------

## One step per version. A file without a version is 0: the body alone, as
## `Entity.to_dict` writes it, kept under "player" with nothing else.
## Add a step here when the file changes, and raise CHARACTER_VERSION.
func migrate(file: Dictionary) -> Dictionary:
	if file.is_empty():
		return {}
	var v: int = int(file.get("version", 0))
	if v > CHARACTER_VERSION:
		return {}
	var out: Dictionary = file.duplicate(true)
	while v < CHARACTER_VERSION:
		match v:
			0:
				# 0 to 1: the file gains its tiles seen and zones visited.
				if not out.has("explored"):
					out["explored"] = {}
				if not out.has("visited"):
					out["visited"] = []
				if not out.has("saved_at"):
					out["saved_at"] = 0
			_:
				return {}
		v += 1
		out["version"] = v
	return out


# --- the old single-player save ---------------------------------------------

## The one-player save (`World.save_state`, "player" and its records) as a
## new character of the account, once: `legacy_imported` stops a second
## time. {"ok", "error", "id"}.
func import_legacy(name: String, state: Dictionary) -> Dictionary:
	var data: Dictionary = _read_account(name)
	if data.is_empty():
		return _no("No such account.")
	if bool(data.get("legacy_imported", false)):
		return _no("The old save was already brought in.")
	if typeof(state.get("player")) != TYPE_DICTIONARY:
		return _no("That is not a save.")
	var player: Dictionary = state["player"].duplicate()
	if str(player.get("display_name", "")) != "":
		player["display_name"] = free_name(str(player["display_name"]))
	var content := {"player": player, "explored": state.get("explored", {}), "visited": state.get("visited", [])}
	var made: Dictionary = create_character(name, content)
	if made["ok"]:
		data = _read_account(name)
		data["legacy_imported"] = true
		Store.write_json(_account_path(name), data)
	return made


## On a first login: when the account has no characters and the old save
## file exists, it becomes one. Returns the new id or "".
func import_legacy_file(name: String, path: String) -> String:
	if not _read_account(name).get("characters", []).is_empty():
		return ""
	var made: Dictionary = import_legacy(name, Store.read_json(path))
	return str(made.get("id", ""))
