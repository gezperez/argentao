extends RefCounted
## Player reports (docs/SERVER.md 18.6, POLISH PO10), in `<data>/reports.json`
## (written whole through `Store`):
##   {"next": id, "list": [{id, at, reporter, reporter_account, target,
##    target_account, reason, lines: [{at, channel, from, to, text}], closed}]}
## `lines` are the last chat lines the reporter could see, copied from the
## server's ring when the report is made. A report holds other players' words
## and stays in the data folder: it is read through the admin channel only.

const Store = preload("res://server/store.gd")

const PER_ACCOUNT_HOUR := 3
const PER_TARGET_HOUR := 1
## Closed reports are kept this long (days), then dropped; open ones never are.
const KEEP_DAYS := 90
## Past this many open reports a new one is refused in words (nothing is dropped).
const MAX_OPEN := 1000
const LINES := 20

var path := ""
var next_id := 1
var list: Array = []
var _recent := {}   # "r:account" and "t:account:target" -> [times]


func _init(file: String = "") -> void:
	path = file
	if path == "":
		return
	var d: Dictionary = Store.read_json(path)
	if typeof(d.get("list")) == TYPE_ARRAY:
		list = d["list"]
	next_id = int(d.get("next", list.size() + 1))
	for r in list:
		if typeof(r) == TYPE_DICTIONARY:
			next_id = maxi(next_id, int(r.get("id", 0)) + 1)


func _save() -> void:
	if path != "":
		Store.write_json(path, {"next": next_id, "list": list})


## "" when this account may report this target now, else the words.
func why_not(reporter_account: String, target: String, now: int) -> String:
	if open_count() >= MAX_OPEN:
		return "Too many reports are waiting for the owner; try again later."
	var a: Array = _within(["r:" + reporter_account.to_lower()], now)
	if a.size() >= PER_ACCOUNT_HOUR:
		return "You have made too many reports this hour."
	var t: Array = _within(["t:%s:%s" % [reporter_account.to_lower(), target.to_lower()]], now)
	if t.size() >= PER_TARGET_HOUR:
		return "You already reported %s this hour." % target
	return ""


func _within(keys: Array, now: int) -> Array:
	var out: Array = []
	for k in keys:
		var kept: Array = []
		for t in _recent.get(k, []):
			if now - int(t) < 3600:
				kept.append(t)
		_recent[k] = kept
		out.append_array(kept)
	return out


## Files a report; returns its id.
func add(now: int, reporter: String, reporter_account: String, target: String, target_account: String, reason: String, lines: Array) -> int:
	var id: int = next_id
	next_id += 1
	list.append({"id": id, "at": now, "reporter": reporter, "reporter_account": reporter_account, "target": target,
		"target_account": target_account, "reason": reason, "lines": lines, "closed": false})
	purge(now)
	for k in ["r:" + reporter_account.to_lower(), "t:%s:%s" % [reporter_account.to_lower(), target.to_lower()]]:
		_recent[k] = _recent.get(k, []) + [now]
	_save()
	return id


func get_report(id: int) -> Dictionary:
	for r in list:
		if int(r["id"]) == id:
			return r
	return {}


## True when it was open.
func close(id: int) -> bool:
	var r: Dictionary = get_report(id)
	if r.is_empty() or r["closed"]:
		return false
	r["closed"] = true
	r["closed_at"] = Time.get_unix_time_from_system()
	_save()
	return true


## Closes the open reports about an account that was deleted (the record stays
## for KEEP_DAYS like any closed one). Returns how many.
func close_about(target_account: String) -> int:
	var n := 0
	for r in list:
		if not r["closed"] and str(r["target_account"]).to_lower() == target_account.to_lower():
			r["closed"] = true
			r["closed_at"] = Time.get_unix_time_from_system()
			r["note"] = "account deleted"
			n += 1
	if n > 0:
		_save()
	return n


## Drops closed reports older than KEEP_DAYS (open ones stay). Returns how many.
func purge(now: int) -> int:
	var kept: Array = []
	for r in list:
		if r["closed"] and now - int(r.get("closed_at", r["at"])) > KEEP_DAYS * 86400:
			continue
		kept.append(r)
	var gone: int = list.size() - kept.size()
	list = kept
	return gone


func open_count() -> int:
	var n := 0
	for r in list:
		if not r["closed"]:
			n += 1
	return n


## The newest `n` open reports, one line each.
func summary(n: int) -> Array:
	var out: Array = []
	for i in range(list.size() - 1, -1, -1):
		var r: Dictionary = list[i]
		if r["closed"]:
			continue
		out.append("#%d %s: %s (%s) reports %s (%s): %s [%d lines]" % [r["id"], Time.get_datetime_string_from_unix_time(int(r["at"])).replace("T", " "),
			r["reporter"], r["reporter_account"], r["target"], r["target_account"], r["reason"], r["lines"].size()])
		if out.size() >= n:
			break
	return out
