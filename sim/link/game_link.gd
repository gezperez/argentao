extends RefCounted
## The seam between a player's screen and the game (docs/SERVER.md section 8).
##
## Up: intents, one function each, queued, no return value (the answer is an
## event or the next snapshot). Down: `snapshot()`, plain data only. The
## in-process implementation is LocalLink; SV5 adds the network one.
## Intents are applied at the start of the player's zone step (ENGINE T1):
## `flush()` applies what is queued, `advance(delta)` runs the clock.

## Called before each tick's intents are applied: where a screen puts its
## held keys (they become intents for that tick).
var before_tick: Callable = Callable()

## Intents waiting for the next tick: {"name": String, "args": Array}.
var queue: Array = []


func _intent(name: String, args: Array = []) -> void:
	queue.append({"name": name, "args": args})


# --- intents ---------------------------------------------------------------

func move(dir: Vector2i) -> void: _intent("move", [dir])
func attack() -> void: _intent("attack")
func shoot(at: Vector2i) -> void: _intent("shoot", [at])
func throw_item(item_id: String, at: Vector2i) -> void: _intent("throw_item", [item_id, at])
func cast(spell_id: String, at: Vector2i) -> void: _intent("cast", [spell_id, at])
func use_item(item_id: String) -> void: _intent("use_item", [item_id])
func gather() -> void: _intent("gather")
func pickup() -> void: _intent("pickup")
func talk() -> void: _intent("talk")
func hide() -> void: _intent("hide")
func meditate() -> void: _intent("meditate")
func ride() -> void: _intent("ride")
func buy(item_id: String) -> void: _intent("buy", [item_id])
func sell(item_id: String) -> void: _intent("sell", [item_id])
func craft(item_id: String) -> void: _intent("craft", [item_id])
func deposit(item_id: String) -> void: _intent("deposit", [item_id])
func withdraw(item_id: String) -> void: _intent("withdraw", [item_id])
func deposit_gold(amount: int) -> void: _intent("deposit_gold", [amount])
func withdraw_gold(amount: int) -> void: _intent("withdraw_gold", [amount])
func equip(item_id: String) -> void: _intent("equip", [item_id])
func unequip(slot: String) -> void: _intent("unequip", [slot])
func set_hot(index: int, kind: String, id: String) -> void: _intent("set_hot", [index, kind, id])
func clear_hot(index: int) -> void: _intent("clear_hot", [index])
func answer(option: String) -> void: _intent("answer", [option])
func toggle_safe_mode() -> void: _intent("toggle_safe_mode")
func accept_invite() -> void: _intent("accept_invite")
func leave_team() -> void: _intent("leave_team")
func set_team_hold(on: bool) -> void: _intent("set_team_hold", [on])
func touch_priest(at: Vector2i) -> void: _intent("touch_priest", [at])
## Chat (SV5); the offline game has nobody to hear it.
func say(_text: String) -> void: _intent("say", [_text])
## Friends, requests and mutes as the server last said (SOCIAL_STATE):
## {"friends": [{name, online, zone}], "incoming": [names], "muted": [names]}.
var social_state := {}
## A friends or mute operation: "friend_add", "friend_accept", "friend_decline",
## "friend_remove", "mute", "unmute", "report" (with the reason in `_extra`)
## or "list", on a character `name`.
func social_op(_op: String, _name: String, _extra: String = "") -> void: pass
## The trade as the server last said (TRADE_STATE): {state: "asking" | "open"
## | "closed", partner, incoming, mine: {items, gold}, theirs, my_ok, their_ok,
## rev, settle}; "closed" has a `reason`.
var trade_state := {}
## A trade operation: "ask" (extra: name), "accept", "decline", "cancel",
## "offer" (items, gold), "confirm" (rev). The offline game has nobody to trade with.
func trade_op(_op: String, _extra: Dictionary = {}) -> void: pass
## On a channel: "say" (nearby), "zone", "team" or "whisper" to `to`.
func chat(_channel: String, _to: String, _text: String) -> void: pass


# --- clock and snapshot ----------------------------------------------------

## Applies every queued intent, in order. Returns how many were applied.
func flush() -> int:
	push_error("GameLink.flush: not implemented")
	return 0


## Runs the game for `delta` seconds of the player's time (offline: the
## fixed 20-a-second tick, with intents applied at each tick's start).
## Returns the part of a tick not yet run, in seconds (the screen's
## animation fraction).
func advance(_delta: float) -> float:
	push_error("GameLink.advance: not implemented")
	return 0.0


## What this player may see now. See sim/link/snapshot.gd.
func snapshot():
	push_error("GameLink.snapshot: not implemented")
	return null


## The events since the last call that this player may see (their zone's
## and the global ones), oldest first; the link forgets them.
func take_events() -> Array:
	push_error("GameLink.take_events: not implemented")
	return []
