extends RefCounted
## What the owner does about a player (docs/SERVER.md 18.6, POLISH PO10):
## warnings and mutes for a time, kept per account in `<data>/penalties.json`
## (written whole through `Store`), and the moderation log, one line for every
## admin action (`<data>/moderation.log`, appended). Bans are `bans.gd`.
##   accounts: {lower-case account: {"mute_until": unix, "reason": text,
##              "warns": [{"at", "text"}], "pending": [text]}}
## A muted account's chat is dropped by `Chat.send`; `pending` warnings wait
## for the next time the account is playing. Everything here is the server's:
## nothing is ever sent to another player.

const Store = preload("res://server/store.gd")

const MAX_WARNS := 50

var path := ""
## The moderation log is moved to `moderation.log.1` past this many bytes (one
## older file is kept, so the two hold about 2 MB at most).
const LOG_MAX := 1000000
var log_path := ""
var _accounts := {}


## With no files it lives in memory only (tests of the network).
func _init(file: String = "", log_file: String = "") -> void:
	path = file
	log_path = log_file
	if path == "":
		return
	var a = Store.read_json(path).get("accounts", {})
	if typeof(a) == TYPE_DICTIONARY:
		_accounts = a


func _entry(account: String) -> Dictionary:
	var key: String = account.to_lower()
	if not _accounts.has(key):
		_accounts[key] = {"mute_until": 0, "reason": "", "warns": [], "pending": []}
	return _accounts[key]


func _save() -> void:
	if path != "":
		Store.write_json(path, {"accounts": _accounts})


## "" when `account` may speak, else the words it is told.
func mute_words(account: String, now: int) -> String:
	var e = _accounts.get(account.to_lower())
	if e == null:
		return ""
	var left: int = int(e["mute_until"]) - now
	if left <= 0:
		return ""
	return "You are muted for %s more." % duration(left)


static func duration(seconds: int) -> String:
	if seconds >= 3600:
		return "%d h %d min" % [seconds / 3600, (seconds % 3600) / 60]
	if seconds >= 60:
		return "%d min" % ceili(seconds / 60.0)
	return "%d s" % seconds


func mute(account: String, now: int, minutes: int, reason: String) -> void:
	var e: Dictionary = _entry(account)
	e["mute_until"] = now + minutes * 60
	e["reason"] = reason
	_save()


## True when it was muted.
func unmute(account: String, now: int) -> bool:
	var e = _accounts.get(account.to_lower())
	if e == null or int(e["mute_until"]) <= now:
		return false
	e["mute_until"] = 0
	_save()
	return true


func warn(account: String, now: int, text: String) -> void:
	var e: Dictionary = _entry(account)
	e["warns"].append({"at": now, "text": text})
	while e["warns"].size() > MAX_WARNS:
		e["warns"].pop_front()
	e["pending"].append(text)
	_save()


## The warnings not yet shown to the player; cleared by the call.
func take_pending(account: String) -> Array:
	var e = _accounts.get(account.to_lower())
	if e == null or e["pending"].is_empty():
		return []
	var out: Array = e["pending"]
	e["pending"] = []
	_save()
	return out


## The warnings not yet shown, left in place: they go once the client has
## acknowledged a snapshot that carried them (`drop_pending`), so a connection
## that dies in between does not lose them.
func peek_pending(account: String) -> Array:
	var e = _accounts.get(account.to_lower())
	return [] if e == null else e["pending"].duplicate()


## Forgets the first `count` pending warnings (the ones the client has seen).
func drop_pending(account: String, count: int) -> void:
	var e = _accounts.get(account.to_lower())
	if e == null or count <= 0 or e["pending"].is_empty():
		return
	e["pending"] = e["pending"].slice(mini(count, e["pending"].size()))
	_save()


func warn_count(account: String) -> int:
	var e = _accounts.get(account.to_lower())
	return e["warns"].size() if e != null else 0


## One line in the moderation log (and returned, for the server's own log).
func record(unix: int, text: String) -> String:
	var line: String = "%s %s" % [Time.get_datetime_string_from_unix_time(unix).replace("T", " "), text]
	if log_path != "":
		append_line(log_path, line)
	return line


## Appends one line to a log file, moving it to `<path>.1` first once it is
## past LOG_MAX bytes (one older file is kept). Used by the moderation log and
## the trade log.
static func append_line(path: String, line: String) -> void:
	if FileAccess.file_exists(path):
		var big := FileAccess.open(path, FileAccess.READ)
		var size: int = big.get_length() if big != null else 0
		if big != null:
			big.close()
		if size > LOG_MAX:
			DirAccess.remove_absolute(path + ".1")
			DirAccess.rename_absolute(path, path + ".1")
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
		f.close()
