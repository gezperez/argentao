extends RefCounted
## Trading between two players (docs/SERVER.md section 19, POLISH PO11).
##
## One trade at a time per player. States: "asking" (an invitation, 30 s) then
## "open" (both edit their offers), and when both have confirmed the SAME `rev`
## of the two offers the swap runs, in the server's own step and not before
## both bags are read again from the real bodies. Nothing is held back
## (no escrow): an offer is a promise that is checked again at the swap, all or
## nothing.
##
## What makes it safe:
##  - every offer change clears both confirmations and bumps `rev`; a confirm
##    names the rev it saw, so a stale confirm does nothing;
##  - a confirm is taken only SETTLE_TICKS after the last change;
##  - the swap checks, on the bodies as they are now: both here, alive, not
##    ghosts, same zone, in range, calm, not enemies, not lingering; every
##    offered item still there in that count; room for the new stacks on both
##    sides; the gold. Any failure: nothing moves;
##  - the swap is one step; both bodies are changed together, then a journal
##    holds both complete characters until both files are written (see
##    `_finish`, `recover`), so a crash rolls forward, never half;
##  - a connection that drops, leaves, changes zone or dies cancels the trade.
## Everything here is the server's own; the log (`trades.log`) is never sent to
## a client.

const Wire = preload("res://sim/link/wire.gd")
const Data = preload("res://sim/data.gd")
const World = preload("res://sim/world.gd")
const Store = preload("res://server/store.gd")
const Penalties = preload("res://server/penalties.gd")

## Tiles within which a trade may be asked, and kept (a little more).
const ASK_RANGE := 3
const KEEP_RANGE := 4
## An invitation lasts this many ticks (30 s).
const ASK_TICKS := 600
## A confirm counts only this many ticks after the last change (2 s).
const SETTLE_TICKS := 40
const MAX_STACKS_OFFER := 10
## No body may hold more gold than this after a trade.
const GOLD_MAX := 1000000000
const ASKS_PER_MINUTE := 5
## A journal whose file writes failed is tried again this many steps later.
const RETRY_TICKS := 20

## The server holds this and this must not hold the server (a cycle): weak.
var net:
	get:
		return _net_ref.get_ref() if _net_ref != null else null
	set(v):
		_net_ref = weakref(v) if v != null else null
var _net_ref: WeakRef = null
## Where the journal and the log live ("" keeps them in memory only: tests).
var journal_path := ""
var log_path := ""
var trades: Array = []        # open trades (Dictionaries)
var next_id := 1
## A swap whose files are not both written yet: {id, a, b} or empty.
var journal: Dictionary = {}
var _asks := {}               # account (lower) -> [unix-ish tick times]
var lines: Array = []         # the last lines written to the log (memory, tests)
var _retry_at := 0
var _warned_at := -1
var swaps := 0                # completed swaps (tests and the status line)


func _init(n) -> void:
	net = n


# --- the packet -----------------------------------------------------------

## One TRADE packet from connection `c`: {op, name, items, gold, rev}.
func handle(c, d: Dictionary) -> void:
	var op = d.get("op", "")
	if typeof(op) != TYPE_STRING:
		return
	if not net.limits.take_trade(c.key):
		return
	var p = _body(c)
	if p == null:
		return
	var t = trade_of(c)
	match op:
		"ask":
			var name = d.get("name", "")
			if typeof(name) == TYPE_STRING and name.length() <= 40:
				_ask(c, p, name)
		"accept":
			if t != null and t["state"] == "asking" and t["b"] == c:
				t["state"] = "open"
				t["changed"] = net.ticks
				_push(t)
		"decline", "cancel":
			if t != null:
				_close(t, "%s ended the trade." % p.display_name if op == "cancel" else "%s declined." % p.display_name, c)
		"offer":
			if t != null and t["state"] == "open":
				_offer(t, c, d)
		"confirm":
			if t != null and t["state"] == "open":
				_confirm(t, c, d)


func trade_of(c) -> Variant:
	for t in trades:
		if t["a"] == c or t["b"] == c:
			return t
	return null


func _body(c) -> Variant:
	if c == null or c.dead or c.kicking != 0 or c.state != "playing" or c.link == null:
		return null
	return net.world.players.get(c.link.pid)


func _ask(c, p, name: String) -> void:
	if trade_of(c) != null:
		net._tell(c, "You are already trading.")
		return
	var oc = net.find_playing(name)
	if oc == null:
		net._tell(c, "No one called %s is online." % name.strip_edges())
		return
	var q = net.world.players[oc.link.pid]
	if oc == c:
		net._tell(c, "You cannot trade with yourself.")
		return
	if oc.account.to_lower() == c.account.to_lower():
		net._tell(c, "That is your own other character.")
		return
	var why: String = _why_not_together(p, q)
	if why != "":
		net._tell(c, why)
		return
	if trade_of(oc) != null:
		net._tell(c, "%s is busy trading." % q.display_name)
		return
	if not _take_ask(c.account):
		net._tell(c, "You have asked too many people to trade; wait a minute.")
		return
	# Someone who muted the asker is told "asked" and nothing starts.
	if net.social != null and net.social.is_muted(oc.account, c.account):
		net._tell(c, "Asked %s to trade." % q.display_name)
		return
	var t := {"id": next_id, "state": "asking", "a": c, "b": oc, "a_name": p.display_name, "b_name": q.display_name,
		"a_acct": c.account, "b_acct": oc.account, "mine_a": {"items": {}, "gold": 0}, "mine_b": {"items": {}, "gold": 0},
		"ok_a": false, "ok_b": false, "rev": 1, "changed": net.ticks, "since": net.ticks}
	next_id += 1
	trades.append(t)
	net._tell(c, "Asked %s to trade." % q.display_name)
	net._tell(oc, "%s wants to trade. Open the trade window to answer." % p.display_name)
	_push(t)


func _take_ask(account: String) -> bool:
	var key: String = account.to_lower()
	var now: int = net.ticks
	var list: Array = []
	for at in _asks.get(key, []):
		if now - int(at) < 60 * World.TICKS_PER_SECOND:
			list.append(at)
	if list.size() >= ASKS_PER_MINUTE:
		_asks[key] = list
		return false
	list.append(now)
	_asks[key] = list
	return true


## "" when two bodies may start trading, else the words for the asker.
func _why_not_together(p, q) -> String:
	if not p.alive or p.ghost:
		return "You cannot trade as a ghost."
	if not q.alive or q.ghost:
		return "%s cannot trade now." % q.display_name
	if p.zone != q.zone:
		return "%s is not here." % q.display_name
	if net.world.distance(p.pos, q.pos) > ASK_RANGE:
		return "%s is too far away: stand within %d tiles." % [q.display_name, ASK_RANGE]
	if World.enemies(p, q):
		return "Your sides do not trade."
	if net.world.tick - p.last_fight < Data.CALM_TICKS or net.world.tick - q.last_fight < Data.CALM_TICKS:
		return "No trading in the middle of a fight."
	return ""


# --- offers ---------------------------------------------------------------

## What may change hands: a known item that is not unsellable, permanent
## (mounts, boats) or army gear (it never leaves its owner).
static func tradable(item_id: String) -> bool:
	var item: Dictionary = Data.ITEMS.get(item_id, {})
	if item.is_empty():
		return false
	return not (item.get("no_sell", false) or item.get("permanent", false) or item.has("army"))


## A checked offer from a packet: {"items": {id: n}, "gold": g} or {} when it
## is malformed (wrong types, unknown or untradable items, counts below 1).
## Whether the player really has it is checked against the bag, separately.
static func parse_offer(d: Dictionary) -> Dictionary:
	var items = d.get("items", {})
	var gold = d.get("gold", 0)
	if typeof(items) != TYPE_DICTIONARY or typeof(gold) != TYPE_INT or gold < 0 or gold > GOLD_MAX:
		return {}
	if items.size() > MAX_STACKS_OFFER:
		return {}
	var out := {}
	for k in items:
		var n = items[k]
		if typeof(k) != TYPE_STRING or typeof(n) != TYPE_INT or n < 1 or n > 100000 or not tradable(k):
			return {}
		out[k] = n
	return {"items": out, "gold": gold}


func _offer(t: Dictionary, c, d: Dictionary) -> void:
	var o: Dictionary = parse_offer(d)
	var side: String = "a" if t["a"] == c else "b"
	if o.is_empty():
		net._tell(c, "That cannot be offered.")
		_push(t, c)
		return
	var p = _body(c)
	for k in o["items"]:
		if int(p.inventory.get(k, 0)) < int(o["items"][k]):
			net._tell(c, "You do not have that.")
			_push(t, c)
			return
	if int(o["gold"]) > p.gold:
		net._tell(c, "You do not have that much gold.")
		_push(t, c)
		return
	t["mine_" + side] = o
	t["ok_a"] = false
	t["ok_b"] = false
	t["rev"] = int(t["rev"]) + 1
	t["changed"] = net.ticks
	_push(t)


func _confirm(t: Dictionary, c, d: Dictionary) -> void:
	var side: String = "a" if t["a"] == c else "b"
	var rev = d.get("rev", -1)
	if typeof(rev) != TYPE_INT or rev != int(t["rev"]):
		_push(t, c)   # it saw an older offer: it is told the current one
		return
	if net.ticks - int(t["changed"]) < SETTLE_TICKS:
		net._tell(c, "The offer just changed: look at it, then confirm.")
		_push(t, c)
		return
	if _empty(t["mine_a"]) and _empty(t["mine_b"]):
		net._tell(c, "Nothing is offered.")
		return
	t["ok_" + side] = true
	_push(t)


static func _empty(o: Dictionary) -> bool:
	return o["items"].is_empty() and int(o["gold"]) == 0


# --- each step: keep, expire, swap -----------------------------------------

## Called once a step, before the intents are applied.
func step() -> void:
	if not journal.is_empty():
		_finish()   # a file write failed last time: try again, nothing else swaps
	for t in trades.duplicate():
		if not trades.has(t):
			continue
		var pa = _body(t["a"])
		var pb = _body(t["b"])
		if pa == null or pb == null:
			_close(t, "The other player is gone.")
			continue
		if t["state"] == "asking":
			if net.ticks - int(t["since"]) > ASK_TICKS:
				_close(t, "The invitation ran out.")
			continue
		if pa.zone != pb.zone or not pa.alive or not pb.alive or pa.ghost or pb.ghost \
				or net.world.distance(pa.pos, pb.pos) > KEEP_RANGE or _lingering(t["a"]) or _lingering(t["b"]):
			_close(t, "The trade ended: you are no longer together.")
			continue
		if net.world.tick - pa.last_fight < Data.CALM_TICKS or net.world.tick - pb.last_fight < Data.CALM_TICKS:
			_close(t, "The trade ended: a fight started.")
			continue
		if net.ticks - int(t["changed"]) == SETTLE_TICKS:
			_push(t)   # the settle time is over: the windows may enable Confirm
		if t["ok_a"] and t["ok_b"] and journal.is_empty():
			_swap(t, pa, pb)


func _lingering(c) -> bool:
	return c.link == null or net.lingering.has(c.char_id)


## A connection went away, left or logged out: its trade is cancelled.
func drop(c) -> void:
	var t = trade_of(c)
	if t != null:
		_close(t, "%s left." % (t["a_name"] if t["a"] == c else t["b_name"]), c)


## Ends a trade, telling the other side (and the one that ended it, unless it
## is gone).
func _close(t: Dictionary, words: String, by = null) -> void:
	trades.erase(t)
	for c in [t["a"], t["b"]]:
		if c == null or c.dead or c.state != "playing" or c.link == null:
			continue
		if c != by:
			net._tell(c, words)
		net.deliver(c, Wire.TRADE_STATE, {"state": "closed", "reason": words})


## `only`: just that connection (a refused change), else both.
func _push(t: Dictionary, only = null) -> void:
	for side in ["a", "b"]:
		var c = t[side]
		if only != null and c != only:
			continue
		if c == null or c.dead or c.state != "playing" or c.link == null:
			continue
		net.deliver(c, Wire.TRADE_STATE, view_for(t, side))


## The trade as `side` sees it.
func view_for(t: Dictionary, side: String) -> Dictionary:
	var other: String = "b" if side == "a" else "a"
	return {"state": t["state"], "partner": t[other + "_name"], "incoming": t["state"] == "asking" and side == "b",
		"mine": t["mine_" + side], "theirs": t["mine_" + other], "my_ok": t["ok_" + side], "their_ok": t["ok_" + other],
		"rev": t["rev"], "settle": maxi(0, SETTLE_TICKS - (net.ticks - int(t["changed"])))}


# --- the swap ---------------------------------------------------------------

## "" when `p` (called `name`) really has what it offered, and the gold fits
## in `q`'s purse.
func _check_side(p, name: String, offer: Dictionary, q, q_offer: Dictionary) -> String:
	for k in offer["items"]:
		if not tradable(k) or int(p.inventory.get(k, 0)) < int(offer["items"][k]):
			return "%s no longer has what was offered." % name
	if int(offer["gold"]) > p.gold:
		return "%s no longer has the gold offered." % name
	if int(q.gold) - int(q_offer["gold"]) + int(offer["gold"]) > GOLD_MAX:
		return "The gold would be too much to carry."
	return ""


## The bag `p` would have after giving `gives` and getting `gets`, or null when
## it would need more than MAX_STACKS stacks.
static func bag_after(p, gives: Dictionary, gets: Dictionary):
	var inv: Dictionary = p.inventory.duplicate()
	for k in gives["items"]:
		var left: int = int(inv.get(k, 0)) - int(gives["items"][k])
		if left > 0:
			inv[k] = left
		else:
			inv.erase(k)
	for k in gets["items"]:
		inv[k] = int(inv.get(k, 0)) + int(gets["items"][k])
	if inv.size() > Data.MAX_STACKS:
		return null
	return inv


func _swap(t: Dictionary, pa, pb) -> void:
	var oa: Dictionary = t["mine_a"]
	var ob: Dictionary = t["mine_b"]
	var why: String = _check_side(pa, t["a_name"], oa, pb, ob)
	if why == "":
		why = _check_side(pb, t["b_name"], ob, pa, oa)
	var bag_a = null
	var bag_b = null
	if why == "":
		bag_a = bag_after(pa, oa, ob)
		bag_b = bag_after(pb, ob, oa)
		if bag_a == null:
			why = "%s has no room in the bag." % t["a_name"]
		elif bag_b == null:
			why = "%s has no room in the bag." % t["b_name"]
	if why != "":
		t["ok_a"] = false
		t["ok_b"] = false
		t["rev"] = int(t["rev"]) + 1
		t["changed"] = net.ticks
		net._tell(t["a"], "The trade did not go through: " + why)
		net._tell(t["b"], "The trade did not go through: " + why)
		_log("trade #%d FAILED at the swap: %s (%s) / %s (%s): %s" % [t["id"], t["a_name"], t["a_acct"], t["b_name"], t["b_acct"], why])
		_push(t)
		return
	# Both bodies change together, in this one step.
	var old_a: Dictionary = pa.inventory
	var old_b: Dictionary = pb.inventory
	var gold_a: int = int(pa.gold)
	var gold_b: int = int(pb.gold)
	pa.inventory = bag_a
	pb.inventory = bag_b
	pa.gold = gold_a - int(oa["gold"]) + int(ob["gold"])
	pb.gold = gold_b - int(ob["gold"]) + int(oa["gold"])
	# The journal first: both complete characters. No swap without a journal
	# that is on disk (when there is a place for it): if it cannot be written,
	# the bodies go back as they were and the trade does not go through.
	journal = {"id": t["id"], "at": Time.get_unix_time_from_system(),
		"a": {"account": t["a_acct"], "char_id": t["a"].char_id, "content": net.world.player_save(pa), "done": false},
		"b": {"account": t["b_acct"], "char_id": t["b"].char_id, "content": net.world.player_save(pb), "done": false}}
	if journal_path != "" and not Store.write_json(journal_path, journal):
		pa.inventory = old_a
		pb.inventory = old_b
		pa.gold = gold_a
		pb.gold = gold_b
		journal = {}
		t["ok_a"] = false
		t["ok_b"] = false
		t["rev"] = int(t["rev"]) + 1
		t["changed"] = net.ticks
		net._tell(t["a"], "The trade did not go through: the server could not save it. Try again later.")
		net._tell(t["b"], "The trade did not go through: the server could not save it. Try again later.")
		_log("trade #%d FAILED: the journal could not be written (disk?): %s / %s" % [t["id"], t["a_name"], t["b_name"]])
		_push(t)
		return
	swaps += 1
	_log("trade #%d: %s (%s) gave %s; %s (%s) gave %s" % [t["id"], t["a_name"], t["a_acct"], describe(oa), t["b_name"], t["b_acct"], describe(ob)])
	var done := "Trade complete."
	trades.erase(t)
	for c in [t["a"], t["b"]]:
		net._tell(c, done)
		net.deliver(c, Wire.TRADE_STATE, {"state": "closed", "reason": done, "done": true})
	_retry_at = 0
	_finish()


## Writes each character of the journal that is not written yet, then removes
## it. A side is skipped when its file was saved after the journal was made
## (an autosave, a logout): the swap-time copy must never overwrite newer
## progress. A failed write keeps the journal (the swap stands); the next try is
## 20 steps later, and the warning is logged once a minute.
func _finish() -> void:
	if journal.is_empty() or net.ticks < _retry_at:
		return
	var ok := true
	for side in ["a", "b"]:
		var e: Dictionary = journal[side]
		if e.get("done", false):
			continue
		if net.accounts == null:
			continue
		if not net.accounts.has_character(str(e["account"]), str(e["char_id"])):
			# Deleted while the journal waited: nothing to write, never block trades for it.
			e["done"] = true
			_log("trade #%d: %s's character was deleted before its file was written; skipped" % [int(journal.get("id", 0)), str(e["account"])])
			continue
		var cur: Dictionary = net.accounts.load_character(str(e["account"]), str(e["char_id"]))
		if not cur.is_empty() and float(cur.get("saved_at", 0.0)) > float(journal.get("at", 0.0)):
			e["done"] = true   # newer than the swap: leave it
			continue
		if net.accounts.save_character(str(e["account"]), str(e["char_id"]), e["content"]):
			e["done"] = true
		else:
			ok = false
	if not ok:
		_retry_at = net.ticks + RETRY_TICKS
		if net.ticks - _warned_at >= 60 * World.TICKS_PER_SECOND or _warned_at < 0:
			_warned_at = net.ticks
			net._log("warn", "trade #%d: a character file could not be written; the journal stays and it is tried again" % int(journal["id"]))
		return
	journal = {}
	if journal_path != "" and FileAccess.file_exists(journal_path):
		DirAccess.remove_absolute(journal_path)


## At start, before anyone logs in: a journal left by a crash is written out
## (rolling forward: it holds the complete characters after the trade), side
## by side and only where the character's file is older than the journal.
## Returns true when there was one and it was written. A damaged journal is
## logged and removed.
func recover() -> bool:
	if journal_path == "" or not FileAccess.file_exists(journal_path):
		return false
	var j: Dictionary = Store.read_json(journal_path)
	var good: bool = (typeof(j.get("at")) in [TYPE_INT, TYPE_FLOAT])
	for side in ["a", "b"]:
		var e = j.get(side)
		if typeof(e) != TYPE_DICTIONARY or typeof(e.get("account")) != TYPE_STRING or typeof(e.get("char_id")) != TYPE_STRING or typeof(e.get("content")) != TYPE_DICTIONARY:
			good = false
	if not good:
		net._log("warn", "the trade journal is damaged and was removed: %s" % journal_path)
		DirAccess.remove_absolute(journal_path)
		return false
	for side in ["a", "b"]:
		j[side]["done"] = false
	journal = j
	_retry_at = 0
	_finish()
	if journal.is_empty():
		_log("trade #%s finished after a crash: both characters were written from the journal" % str(j.get("id", "?")))
		return true
	return false


# --- the log ---------------------------------------------------------------

static func describe(o: Dictionary) -> String:
	var parts: Array = []
	for k in o["items"]:
		parts.append("%s x%d" % [k, int(o["items"][k])])
	if int(o["gold"]) > 0:
		parts.append("%d gold" % int(o["gold"]))
	return ", ".join(parts) if not parts.is_empty() else "nothing"


func _log(text: String) -> void:
	var line: String = "%s %s" % [Time.get_datetime_string_from_unix_time(net.wall_time()).replace("T", " "), text]
	lines.append(line)
	if lines.size() > 200:
		lines.pop_front()
	if log_path != "":
		Penalties.append_line(log_path, line)
	net._log("info", text)


## The last `n` log lines that mention `who` (any case, or everything for "").
func recent(who: String, n: int) -> Array:
	var out: Array = []
	var src: Array = lines
	if log_path != "" and FileAccess.file_exists(log_path):
		src = FileAccess.get_file_as_string(log_path).split("\n", false)
	for i in range(src.size() - 1, -1, -1):
		if who == "" or str(src[i]).to_lower().contains(who.to_lower()):
			out.push_front(src[i])
			if out.size() >= n:
				break
	return out
