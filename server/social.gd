extends RefCounted
## Friends and mutes (docs/SERVER.md section 18, POLISH PO9). Per account, in
## `<data>/accounts_data/social/<account>.json` (written whole through `Store`):
##   friends   [{name, account}]   characters that are friends (by name)
##   incoming  [{name, account}]   requests waiting for an answer
##   muted     [{name, account}]   accounts whose chat this account never sees
##             (by account, so a muted player cannot slip back as another of
##             his characters; the name is for display)
## Friendship is mutual: an accepted request puts each in the other's list.
## A request goes to a character that is online now (its account is known
## from the connection); the list shows who of the friends is online and where.

const Store = preload("res://server/store.gd")

const MAX_FRIENDS := 100
const MAX_MUTED := 100
const MAX_INCOMING := 30
## Requests one account may send an hour.
const REQUESTS_PER_HOUR := 10

var root := ""
## True when the last `apply` stored a friend request for someone (so the
## server tells them); a request to someone who muted the asker is not.
var stored := false
var _cache := {}      # lower-case account -> data
var _sent := {}       # account -> [unix times of requests]


## With no folder the lists live in memory only (tests).
func _init(dir: String = "") -> void:
	root = dir.trim_suffix("/")
	if root != "":
		Store.ensure_dir(root)


func _path(account: String) -> String:
	return "%s/%s.json" % [root, account.to_lower()]


func data(account: String) -> Dictionary:
	var key: String = account.to_lower()
	if _cache.has(key):
		return _cache[key]
	var d: Dictionary = Store.read_json(_path(account)) if root != "" else {}
	var out := {"friends": _list(d.get("friends")), "incoming": _list(d.get("incoming")), "muted": _list(d.get("muted"))}
	_cache[key] = out
	return out


static func _list(v) -> Array:
	var out: Array = []
	if typeof(v) != TYPE_ARRAY:
		return out
	for e in v:
		if typeof(e) == TYPE_DICTIONARY and typeof(e.get("name")) == TYPE_STRING and typeof(e.get("account")) == TYPE_STRING:
			out.append({"name": e["name"], "account": e["account"]})
	return out


static func _names(v) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for e in v:
			if typeof(e) == TYPE_STRING:
				out.append(e)
	return out


func _save(account: String) -> void:
	if root != "":
		Store.write_json(_path(account), data(account))


static func _has(list: Array, name: String) -> int:
	var want: String = name.to_lower()
	for i in range(list.size()):
		var e = list[i]
		if (e["name"] if typeof(e) == TYPE_DICTIONARY else e).to_lower() == want:
			return i
	return -1


## Every account that has a social file (on disk, or in memory for tests).
func _accounts() -> Array:
	var out: Array = []
	if root != "":
		for f in DirAccess.get_files_at(root):
			if f.ends_with(".json"):
				out.append(f.trim_suffix(".json"))
	for k in _cache:
		if not out.has(k):
			out.append(k)
	return out


## A character is gone: its name leaves every friend list and request list
## (the entries are by name and account), so the name is not left standing for
## whoever takes it next. Returns how many entries went.
func forget_character(account: String, char_name: String) -> int:
	var gone := 0
	var acc: String = account.to_lower()
	var want: String = char_name.to_lower()
	for other in _accounts():
		var d: Dictionary = data(other)
		var changed := false
		for key in ["friends", "incoming"]:
			var kept: Array = []
			for e in d[key]:
				if str(e["account"]).to_lower() == acc and str(e["name"]).to_lower() == want:
					gone += 1
					changed = true
				else:
					kept.append(e)
			d[key] = kept
		if changed:
			_save(other)
	return gone


## An account is gone: its file, and every entry of it in other accounts'
## friends, requests and mutes. Returns how many entries went.
func forget_account(account: String) -> int:
	var gone := 0
	var acc: String = account.to_lower()
	for other in _accounts():
		if other == acc:
			continue
		var d: Dictionary = data(other)
		var changed := false
		for key in ["friends", "incoming", "muted"]:
			var kept: Array = []
			for e in d[key]:
				if str(e["account"]).to_lower() == acc:
					gone += 1
					changed = true
				else:
					kept.append(e)
			d[key] = kept
		if changed:
			_save(other)
	_cache.erase(acc)
	_sent.erase(account)
	if root != "":
		Store.remove(_path(account))
	return gone


## Has `account` muted the account `speaker`?
func is_muted(account: String, speaker: String) -> bool:
	for e in data(account)["muted"]:
		if str(e["account"]).to_lower() == speaker.to_lower():
			return true
	return false


## What the client is told: friends with `online_zone(name)` (a zone name, or
## "" when offline), requests, mutes.
func state(account: String, online_zone: Callable) -> Dictionary:
	var d: Dictionary = data(account)
	var friends: Array = []
	for f in d["friends"]:
		var zone: String = str(online_zone.call(f["name"]))
		friends.append({"name": f["name"], "online": zone != "", "zone": zone})
	var incoming: Array = []
	for r in d["incoming"]:
		incoming.append(r["name"])
	return {"friends": friends, "incoming": incoming, "muted": d["muted"].map(func(e): return e["name"])}


## Does one operation of `account` (playing `me`). `other` is {"name",
## "account"} of the named character when it is online, else {}. Returns the
## words for the player ("" when nothing is to be said).
func apply(account: String, me: String, op: String, name: String, other: Dictionary, now: int) -> String:
	stored = false
	var d: Dictionary = data(account)
	name = name.strip_edges()
	if name == "" or name.length() > 40:
		return "Name whom?"
	match op:
		"friend_add":
			if other.is_empty():
				return "%s is not online. You can ask someone who is online." % name
			if str(other["account"]).to_lower() == account.to_lower():
				return "That is you, or your own other character."
			var shown: String = other["name"]
			if _has(d["friends"], shown) >= 0:
				return "%s is already your friend." % shown
			var theirs: Dictionary = data(other["account"])
			if _has(theirs["friends"], me) >= 0:
				return "%s is already your friend." % shown
			if _has(d["incoming"], shown) >= 0:
				return accept(account, me, shown)
			if _has(theirs["incoming"], me) >= 0:
				return "You already asked %s." % shown
			if d["friends"].size() >= MAX_FRIENDS:
				return "Your friend list is full (%d)." % MAX_FRIENDS
			if theirs["incoming"].size() >= MAX_INCOMING:
				return "%s has too many requests waiting." % shown
			if not _take_request(account, now):
				return "You have asked too many people this hour."
			if is_muted(other["account"], account):
				return "Asked %s." % shown   # no word that they muted you; counted, nothing stored
			theirs["incoming"].append({"name": me, "account": account})
			stored = true
			_save(other["account"])
			return "Asked %s to be your friend." % shown
		"friend_accept":
			return accept(account, me, name)
		"friend_decline":
			var i: int = _has(d["incoming"], name)
			if i < 0:
				return "No request from %s." % name
			d["incoming"].remove_at(i)
			_save(account)
			return "Declined %s." % name
		"friend_remove":
			var j: int = _has(d["friends"], name)
			if j < 0:
				return "%s is not your friend." % name
			var gone: Dictionary = d["friends"][j]
			d["friends"].remove_at(j)
			_save(account)
			var theirs2: Dictionary = data(gone["account"])
			for k in range(theirs2["friends"].size() - 1, -1, -1):
				if str(theirs2["friends"][k]["account"]).to_lower() == account.to_lower():
					theirs2["friends"].remove_at(k)
			_save(gone["account"])
			return "%s is no longer your friend." % gone["name"]
		"mute":
			if other.is_empty():
				return "%s is not online and spoke nowhere lately, so there is no one to mute." % name
			var shown2: String = other["name"]
			if str(other["account"]).to_lower() == account.to_lower():
				return "You cannot mute yourself."
			if is_muted(account, other["account"]):
				return "%s is already muted." % shown2
			if d["muted"].size() >= MAX_MUTED:
				return "Your mute list is full (%d)." % MAX_MUTED
			d["muted"].append({"name": shown2, "account": other["account"]})
			_save(account)
			return "%s is muted: you will not see their chat." % shown2
		"unmute":
			var m: int = _has(d["muted"], name)
			if m < 0:
				return "%s is not muted." % name
			d["muted"].remove_at(m)
			_save(account)
			return "%s is no longer muted." % name
	return ""


## Accepts the request of `name`: each goes in the other's friend list.
func accept(account: String, me: String, name: String) -> String:
	var d: Dictionary = data(account)
	var i: int = _has(d["incoming"], name)
	if i < 0:
		return "No request from %s." % name
	var req: Dictionary = d["incoming"][i]
	d["incoming"].remove_at(i)
	if d["friends"].size() >= MAX_FRIENDS:
		_save(account)
		return "Your friend list is full (%d)." % MAX_FRIENDS
	if _has(d["friends"], req["name"]) < 0:
		d["friends"].append(req)
	_save(account)
	var theirs: Dictionary = data(req["account"])
	if _has(theirs["friends"], me) < 0 and theirs["friends"].size() < MAX_FRIENDS:
		theirs["friends"].append({"name": me, "account": account})
	_save(req["account"])
	return "%s is now your friend." % req["name"]


func _take_request(account: String, now: int) -> bool:
	var key: String = account.to_lower()
	var list: Array = []
	for t in _sent.get(key, []):
		if now - int(t) < 3600:
			list.append(t)
	if list.size() >= REQUESTS_PER_HOUR:
		_sent[key] = list
		return false
	list.append(now)
	_sent[key] = list
	return true
