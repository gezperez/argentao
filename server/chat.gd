extends RefCounted
## Chat on the server (docs/SERVER.md section 18, POLISH PO8): who hears a
## line, and what stops it. Four channels:
##   say      players in the speaker's zone within SAY_RADIUS tiles
##   zone     everyone in the speaker's zone
##   team     the speaker's team, wherever its members are
##   whisper  one online character, by name
## Every line is cleaned (control characters out, the length cut, the word
## filter's mask) and goes through the one chat rate bucket of the connection
## (`Limits.take_chat`). Lines a recipient has muted (PO9, `net.social`) are
## not delivered, and a muted account (PO10, `net.penalties`) cannot speak.
## The last RING lines are kept in memory for reports (PO10): the server's
## own, never sent to a client.

const Wire = preload("res://sim/link/wire.gd")

const SAY_RADIUS := 12
const MAX_LEN := 200
const CHANNELS := ["say", "zone", "team", "whisper"]
## Lines kept for reports.
const RING := 2000
## Whispers: at most this many different people in the window (seconds).
const WHISPER_TARGETS := 3
const WHISPER_WINDOW := 10.0

## The server holds this chat and the chat must not hold the server back (a
## reference cycle would never be freed): a weak reference.
var net:
	get:
		return _net_ref.get_ref() if _net_ref != null else null
	set(v):
		_net_ref = weakref(v) if v != null else null
var _net_ref: WeakRef = null
## When a connection was last told it talks too fast (limits clock).
const SLOW_TELL := 5.0
var _slow_told := {}
## {"at", "channel", "zone", "from", "account", "to", "text", "heard": [accounts]}
var ring: Array = []
var _whispers := {}   # connection key -> [[time, lower-case target]]


func _init(n) -> void:
	net = n


## One line from connection `c`. Returns "" when it went out, else the words
## the sender is told (or "dropped": nothing is said, as with a rate limit).
func send(c, channel: String, to: String, text: String) -> String:
	if c.link == null or not channel in CHANNELS:
		return "dropped"
	var p = net.world.players.get(c.link.pid)
	if p == null:
		return "dropped"
	if not net.limits.take_chat(c.key):
		# Told now and then, not for every dropped line.
		var now: float = net.limits.now
		if now - float(_slow_told.get(c.key, -100.0)) >= SLOW_TELL:
			_slow_told[c.key] = now
			return "You are talking too fast."
		return "dropped"
	if net.penalties != null:
		var blocked: String = net.penalties.mute_words(c.account, net.wall_time())
		if blocked != "":
			return blocked
	var clean := clean_text(text)
	clean = net.names.mask(clean)
	if clean == "":
		return "dropped"
	var who: Array = []
	var target_name := ""
	match channel:
		"say", "zone":
			for r in net.playing():
				var q = net.world.players.get(r.link.pid)
				if q != null and q.zone == p.zone and (channel == "zone" or distance(q.pos, p.pos) <= SAY_RADIUS):
					who.append(r)
		"team":
			if p.group < 0:
				return "You are not in a team."
			for r in net.playing():
				var q = net.world.players.get(r.link.pid)
				if q != null and q.group == p.group:
					who.append(r)
		"whisper":
			var target = net.find_playing(to)
			if target == null:
				return "No one called %s is online." % to.strip_edges()
			if target == c:
				return "You cannot whisper yourself."
			if not _whisper_allowed(c.key, to.to_lower()):
				return "You are whispering to too many people at once."
			who = [target, c]
			target_name = net.world.players[target.link.pid].display_name
	var heard: Array = []
	for r in who:
		if r != c and net.social != null and net.social.is_muted(r.account, c.account):
			continue
		if r.social:
			net.deliver(r, Wire.CHAT_IN, {"channel": channel, "from": p.display_name, "text": clean, "to": target_name})
		else:
			_legacy(r, channel, p.display_name, target_name, clean)
		heard.append(r.account)
	ring.append({"at": net.wall_time(), "channel": channel, "zone": p.zone, "from": p.display_name, "account": c.account, "to": target_name, "text": clean, "heard": heard})
	while ring.size() > RING:
		ring.pop_front()
	return ""


## The last `n` lines `account` could see (it heard them, or spoke them),
## copied for a report.
func lines_for(account: String, n: int) -> Array:
	var out: Array = []
	for i in range(ring.size() - 1, -1, -1):
		var e: Dictionary = ring[i]
		if str(e["account"]).to_lower() == account.to_lower() or account in e["heard"]:
			out.push_front({"at": e["at"], "channel": e["channel"], "from": e["from"], "to": e["to"], "text": e["text"]})
			if out.size() >= n:
				break
	return out


## The account that spoke as `name` lately, "" if no line in the ring.
func account_of(name: String) -> String:
	for i in range(ring.size() - 1, -1, -1):
		if str(ring[i]["from"]).to_lower() == name.to_lower():
			return str(ring[i]["account"])
	return ""


## An older client (its HELLO had no "social") does not know CHAT_IN: it hears
## the line as a console line, which it shows.
func _legacy(r, channel: String, from: String, to: String, text: String) -> void:
	var q = net.world.players.get(r.link.pid)
	if q == null:
		return
	var shown := "%s: %s" % [from, text]
	if channel == "whisper":
		shown = "%s whispers: %s" % [from, text] if to.to_lower() == q.display_name.to_lower() else "To %s: %s" % [to, text]
	elif channel == "team":
		shown = "[Team] " + shown
	net.world._hear(q, {"type": "info", "text": shown, "zone": q.zone})


## Characters that cannot be seen or that reorder text (a speaker could hide
## words or flip a line): the Unicode format, line and paragraph separators,
## and the C0 and C1 controls.
static func _bad(code: int) -> bool:
	return code < 32 or (code >= 127 and code <= 159) or code == 0xAD or code == 0x061C or code == 0x180E \
		or (code >= 0x200B and code <= 0x200F) or (code >= 0x2028 and code <= 0x202E) \
		or (code >= 0x2060 and code <= 0x206F) or code == 0xFEFF or (code >= 0xFFF9 and code <= 0xFFFB) \
		or (code >= 0xE0000 and code <= 0xE007F)


## The speaker's name as spoken (capitalisation), "" if none in the ring.
func name_of(name: String) -> String:
	for i in range(ring.size() - 1, -1, -1):
		if str(ring[i]["from"]).to_lower() == name.to_lower():
			return str(ring[i]["from"])
	return ""


static func clean_text(text: String) -> String:
	var out := ""
	for ch in text:
		if not _bad(ch.unicode_at(0)):
			out += ch
	return out.strip_edges().substr(0, MAX_LEN)


static func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _whisper_allowed(key: String, target: String) -> bool:
	var now: float = net.limits.now
	var list: Array = []
	for w in _whispers.get(key, []):
		if now - float(w[0]) < WHISPER_WINDOW:
			list.append(w)
	var names := {}
	for w in list:
		names[w[1]] = true
	if not names.has(target) and names.size() >= WHISPER_TARGETS:
		_whispers[key] = list
		return false
	list.append([now, target])
	_whispers[key] = list
	return true


func forget(key: String) -> void:
	_whispers.erase(key)
	_slow_told.erase(key)
