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
const MAX_KEPT := 500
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
	while list.size() > MAX_KEPT:
		list.pop_front()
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
	_save()
	return true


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
