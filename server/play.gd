extends RefCounted
## Accounts meeting a world (docs/SERVER.md SV4): a character is let into the
## world on login, saved on logout, on a timer and on a clean shutdown. The
## world's own save is separate (`World.save_state`).

const Accounts = preload("res://server/accounts.gd")

## Between two autosaves, in ticks (a minute): a server killed at any moment
## loses at most this much play.
const AUTOSAVE_TICKS := 1200

var world
var accounts
var interval: int = AUTOSAVE_TICKS
## character id → {"account": name, "player": body id, "slot": tick of the interval it is saved at}
var online := {}
var _last_save := 0
## slot → character ids saved at that tick of every interval. A minute's saves all at once held the
## tick for 20 ms at 25 players and 130 ms at 200 (tools/save_bench.gd, SCALE 18.11); one each at its own
## tick costs about 0.7 ms a player-minute, spread. A player's slot is the tick they logged in at (so one
## player's saves are a whole interval apart, as before), moved on while that slot already holds its share (online / interval + 1), so a restart
## wave's logins do not pile up on a few ticks.
var _slots := {}


func _init(w, a, autosave_ticks: int = AUTOSAVE_TICKS) -> void:
	world = w
	accounts = a
	interval = autosave_ticks
	_last_save = w.tick


## A character enters the world. {"ok", "error", "body"}.
func login(account_name: String, char_id: String) -> Dictionary:
	if online.has(char_id):
		return {"ok": false, "error": "That character is already playing.", "body": null}
	var content: Dictionary = accounts.load_character(account_name, char_id)
	if content.is_empty():
		return {"ok": false, "error": "No such character.", "body": null}
	var body = world.player_restore(content)
	if body == null:
		return {"ok": false, "error": "That character cannot be loaded.", "body": null}
	var span: int = maxi(1, interval)
	var cap: int = online.size() / span + 1
	var slot: int = world.tick % span
	for i in span:
		if _slots.get(slot, []).size() < cap:
			break
		slot = (slot + 1) % span
	if not _slots.has(slot):
		_slots[slot] = []
	_slots[slot].append(char_id)
	online[char_id] = {"account": account_name, "player": body.id, "slot": slot}
	return {"ok": true, "error": "", "body": body}


## Saves the character and takes them out of the world. The file is written
## first: a failed write leaves them in the world, not lost.
func logout(char_id: String) -> bool:
	if not online.has(char_id):
		return false
	var p = world.players.get(int(online[char_id]["player"]))
	if p != null:
		if not accounts.save_character(str(online[char_id]["account"]), char_id, world.player_save(p)):
			return false
		world.remove_player(p.id)
	var slot: int = int(online[char_id].get("slot", -1))
	if _slots.has(slot):
		_slots[slot].erase(char_id)
		if _slots[slot].is_empty():
			_slots.erase(slot)
	online.erase(char_id)
	return true


## Every character in the world, written again. Returns how many were.
func save_all() -> int:
	var n := 0
	for char_id in online:
		var p = world.players.get(int(online[char_id]["player"]))
		if p != null and accounts.save_character(str(online[char_id]["account"]), char_id, world.player_save(p)):
			n += 1
	_last_save = world.tick
	return n


## Called after each tick: saves the characters whose slot this tick is (a few at most).
func after_tick() -> void:
	var due = _slots.get(world.tick % maxi(1, interval))
	if due == null:
		return
	for char_id in due:
		var info = online.get(char_id)
		if info == null:
			continue
		var p = world.players.get(int(info["player"]))
		if p != null:
			accounts.save_character(str(info["account"]), char_id, world.player_save(p))


## A clean shutdown: everyone out, saved.
func shutdown() -> void:
	for char_id in online.keys():
		logout(char_id)
