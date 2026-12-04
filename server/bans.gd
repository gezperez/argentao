extends RefCounted
## The owner's ban list (docs/SERVER.md section 17): accounts and internet
## addresses, each with a reason and the day it was made. Kept in
## `<data>/bans.json`, written whole (and safely, like the accounts) at every
## change, read again at start. With no path it lives in memory only (tests
## of the network). The admin channel edits it; `NetServer` enforces it.

const Store = preload("res://server/store.gd")

var path := ""
var _accounts := {}    # lower-case account name -> {"name", "reason", "at"}
var _addresses := {}   # address text -> {"reason", "at"}


func _init(file: String = "") -> void:
	path = file
	if path == "":
		return
	var d: Dictionary = Store.read_json(path)
	var a = d.get("accounts", {})
	var b = d.get("addresses", {})
	if typeof(a) == TYPE_DICTIONARY:
		_accounts = a
	if typeof(b) == TYPE_DICTIONARY:
		_addresses = b


func account_banned(name: String) -> bool:
	return _accounts.has(name.to_lower())


func address_banned(addr: String) -> bool:
	return _addresses.has(addr)


## True when it is a new ban (an old one keeps its date, gets the new reason).
func add_account(name: String, reason: String, unix: int) -> bool:
	var key: String = name.to_lower()
	var fresh: bool = not _accounts.has(key)
	_accounts[key] = {"name": name, "reason": reason, "at": _accounts[key]["at"] if not fresh else unix}
	_save()
	return fresh


func add_address(addr: String, reason: String, unix: int) -> bool:
	var fresh: bool = not _addresses.has(addr)
	_addresses[addr] = {"reason": reason, "at": _addresses[addr]["at"] if not fresh else unix}
	_save()
	return fresh


func remove_account(name: String) -> bool:
	var had: bool = _accounts.erase(name.to_lower())
	if had:
		_save()
	return had


func remove_address(addr: String) -> bool:
	var had: bool = _addresses.erase(addr)
	if had:
		_save()
	return had


func count() -> int:
	return _accounts.size() + _addresses.size()


## One line each, accounts then addresses.
func lines() -> Array:
	var out: Array = []
	for k in _accounts:
		var e: Dictionary = _accounts[k]
		out.append("account %s: %s (%s)" % [e.get("name", k), e.get("reason", ""), _day(int(e.get("at", 0)))])
	for k in _addresses:
		var e: Dictionary = _addresses[k]
		out.append("address %s: %s (%s)" % [k, e.get("reason", ""), _day(int(e.get("at", 0)))])
	return out


static func _day(unix: int) -> String:
	return Time.get_date_string_from_unix_time(unix)


func _save() -> void:
	if path != "":
		if not Store.write_json(path, {"accounts": _accounts, "addresses": _addresses}):
			push_error("bans: %s could not be written" % path)
