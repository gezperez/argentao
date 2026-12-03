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
## character id → {"account": name, "player": body id}
var online := {}
var _last_save := 0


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
	online[char_id] = {"account": account_name, "player": body.id}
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


## Called after each tick: saves when the interval has passed.
func after_tick() -> void:
	if world.tick - _last_save >= interval:
		save_all()


## A clean shutdown: everyone out, saved.
func shutdown() -> void:
	for char_id in online.keys():
		logout(char_id)
