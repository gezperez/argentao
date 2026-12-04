extends RefCounted
## Rate limits (docs/SERVER.md section 13, SV8). Time is the server's own, in
## seconds (`now`, set from its tick count), so tests drive it by hand.
##
## - intents: a token bucket per connection;
## - logins: failures counted per account and per address, a lockout that
##   doubles with each further failure;
## - account creations: a count per address in a sliding window.

## Intents: refilled this many a second, up to the burst.
var intent_rate := 40.0
var intent_burst := 80.0
var chat_rate := 0.5
var chat_burst := 5.0
## Failed logins before the first lockout, the first lockout (seconds), the
## longest one.
var login_free := 3
var lockout_first := 5.0
var lockout_max := 900.0
## An address is allowed more failures (a household, a school): its own count.
var address_free := 12
## Account creations per address in the window.
var create_max := 5
var create_window := 3600.0

## Reset mails: per address, and per account name (whether or not it exists).
var reset_address_max := 3
var reset_window := 3600.0
var reset_account_gap := 300.0

var now := 0.0
var _resets := {}        # address -> [times]
var _reset_last := {}    # account -> time
var _buckets := {}       # key -> [tokens, last]
var _fails := {}         # "a:name" or "i:address" -> {"n", "until"}
var _creates := {}       # address -> [times]


## True when this connection may send one more intent now.
func take_intent(key: String) -> bool:
	return _take(key, intent_rate, intent_burst)


## Chat: a few lines at once, then one every two seconds.
func take_chat(key: String) -> bool:
	return _take("chat" + key, chat_rate, chat_burst)


## Friends, mutes and reports: a few operations at once, then one every 2 s.
func take_social(key: String) -> bool:
	return _take("social" + key, 0.5, 8.0)


## Trade packets: ten at once, then one every half second.
func take_trade(key: String) -> bool:
	return _take("trade" + key, 2.0, 10.0)


func _take(key: String, rate: float, burst: float) -> bool:
	var b: Array = _buckets.get(key, [burst, now])
	b[0] = minf(burst, float(b[0]) + (now - float(b[1])) * rate)
	b[1] = now
	var ok: bool = b[0] >= 1.0
	if ok:
		b[0] -= 1.0
	_buckets[key] = b
	return ok


func forget(key: String) -> void:
	_buckets.erase(key)
	_buckets.erase("chat" + key)
	_buckets.erase("social" + key)
	_buckets.erase("trade" + key)


## Seconds left of a lockout for this login (0: none).
func login_wait(account: String, address: String) -> float:
	var left := 0.0
	for k in ["a:" + account.to_lower(), "i:" + address]:
		var f: Dictionary = _fails.get(k, {})
		if not f.is_empty():
			left = maxf(left, float(f["until"]) - now)
	return maxf(0.0, left)


func login_failed(account: String, address: String) -> void:
	_fail("a:" + account.to_lower(), login_free)
	_fail("i:" + address, address_free)


func login_ok(account: String) -> void:
	_fails.erase("a:" + account.to_lower())


func _fail(key: String, free: int) -> void:
	var f: Dictionary = _fails.get(key, {"n": 0, "until": 0.0})
	f["n"] = int(f["n"]) + 1
	var over: int = int(f["n"]) - free
	if over >= 0:
		f["until"] = now + minf(lockout_max, lockout_first * pow(2.0, over))
	_fails[key] = f
	if _fails.size() > 5000:
		_prune()


func _prune() -> void:
	for k in _fails.keys():
		if float(_fails[k]["until"]) < now - 3600.0:
			_fails.erase(k)


## Whether this address may make another account; counts it when it may.
func create_allowed(address: String) -> bool:
	var times: Array = _creates.get(address, [])
	times = times.filter(func(t): return now - float(t) < create_window)
	var ok: bool = times.size() < create_max
	if ok:
		times.append(now)
	_creates[address] = times
	return ok


## "Wait 12 seconds" or "Wait 3 minutes", for the message.
static func wait_words(seconds: float) -> String:
	var s: int = int(ceil(seconds))
	if s < 90:
		return "%d seconds" % s
	return "%d minutes" % int(ceil(s / 60.0))


## Whether a reset (or confirmation) mail may be asked for now by this address for this account
## name; counts it when it may. The same answer for a name that does not exist.
## `kind` keeps the per-account gap of one sort of mail apart from another's ("reset" for a lost
## password, "confirm" for a new code of the confirmation): a player who has just confirmed can
## ask for a reset at once. The per-address hourly count is shared by both.
func reset_allowed(address: String, account: String, kind: String = "reset") -> bool:
	var key: String = kind + ":" + account.to_lower()
	if _reset_last.has(key) and now - float(_reset_last[key]) < reset_account_gap:
		return false
	var times: Array = _resets.get(address, [])
	times = times.filter(func(t): return now - float(t) < reset_window)
	if times.size() >= reset_address_max:
		_resets[address] = times
		return false
	times.append(now)
	_resets[address] = times
	_reset_last[key] = now
	return true
