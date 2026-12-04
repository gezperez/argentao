extends RefCounted
## The player-to-player trade window (POLISH PO11, docs/SERVER.md section 19).
## It shows what the server last said (`link.trade_state`) and every button
## sends one operation (`link.trade_op`); the server decides everything, the
## window only asks. Four looks:
##   ask       no trade: a name, and the characters within reach to pick
##   asking    an invitation: Accept / Decline (yours: Waiting / Cancel)
##   open      two columns, what you offer and what they offer; click a bag item
##             to add one, "All" to add the lot, "-" to take one back; gold in a
##             field; Confirm (greyed for a moment after any change, as the
##             server wants) and Cancel
##   closed    the window goes away; the console has the words
## Offline there is nobody to trade with.

const Data = preload("res://sim/data.gd")
const Rules = preload("res://sim/link/rules.gd")

const WIDTH := 560
const REACH := 3
## Ticks per second of the game (the server's `settle` is in ticks).
const TICK_MS := 50


## What may be offered (the server's rule, restated: no_sell, permanent and
## army items stay with their owner).
static func tradable(item_id: String) -> bool:
	var item: Dictionary = Data.ITEMS.get(item_id, {})
	return not item.is_empty() and not (item.get("no_sell", false) or item.get("permanent", false) or item.has("army"))


static func make(main) -> Dictionary:
	var panel := PanelContainer.new()
	panel.theme = main._theme
	panel.position = main.VIEW.position + Vector2(48.0, 70.0)
	panel.visible = false
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title: Label = main._heading("Trade", 18)
	box.add_child(title)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_child(status)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	box.add_child(body)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	box.add_child(buttons)
	var win := {"panel": panel, "title": title, "status": status, "body": body, "buttons": buttons, "sig": "", "state_hash": 0,
		"settle_until": 0, "ask_mode": false, "name": null, "gold": null, "confirm": null, "mode": ""}
	return win


static func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(action)
	return b


static func _label(text: String, colour: Color = Color(1, 1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = colour
	return l


static func _item_name(id: String) -> String:
	return str(Data.ITEMS.get(id, {}).get("name", id))


## Characters within reach (other than you), nearest first.
static func nearby(main) -> Array:
	var out: Array = []
	if main.snap == null or main.snap.me == null:
		return out
	var p = main.snap.me
	for id in main.snap.bodies:
		var e = main.snap.bodies[id]
		if e != p and Rules.is_character(e) and e.alive and not e.ghost and Rules.distance(e.pos, p.pos) <= REACH:
			out.append(e)
	out.sort_custom(func(a, b): return Rules.distance(a.pos, p.pos) < Rules.distance(b.pos, p.pos) or (Rules.distance(a.pos, p.pos) == Rules.distance(b.pos, p.pos) and a.id < b.id))
	return out


## The key, or the Trade button: ask mode when there is no trade, and the
## window closing (which cancels) when there is one.
static func toggle(main, win: Dictionary) -> void:
	if main.link == null or main.snap == null:
		return
	if win["panel"].visible:
		close(main, win)
		return
	if main._online.is_empty():
		main._say("Nobody to trade with: trading needs the online game.")
		return
	win["ask_mode"] = true
	win["sig"] = ""
	win["panel"].visible = true
	refresh(main, win)


## Closing: an open or asked trade is cancelled (declined if it was asked of you).
static func close(main, win: Dictionary) -> void:
	var st: Dictionary = main.link.trade_state if main.link != null else {}
	var state: String = str(st.get("state", ""))
	if state == "asking" and st.get("incoming", false):
		main.link.trade_op("decline")
	elif state == "asking" or state == "open":
		main.link.trade_op("cancel")
	win["ask_mode"] = false
	win["panel"].visible = false
	if win["name"] != null:
		win["name"].release_focus()
	if win["gold"] != null:
		win["gold"].release_focus()


## Called every frame: follows the server's state, redraws when it changed.
static func refresh(main, win: Dictionary) -> void:
	var st: Dictionary = main.link.trade_state if main.link != null else {}
	var state: String = str(st.get("state", ""))
	var h: int = st.hash()
	if h != win["state_hash"]:
		win["state_hash"] = h
		win["settle_until"] = Time.get_ticks_msec() + int(st.get("settle", 0)) * TICK_MS
		if state == "asking" or state == "open":
			win["panel"].visible = true
			win["ask_mode"] = false
		elif state == "closed":
			win["panel"].visible = false
			win["ask_mode"] = false
	if not win["panel"].visible:
		return
	var live: bool = state == "asking" or state == "open"
	var p = main.snap.me if main.snap != null else null
	var bag_sig := ""
	var near_sig := ""
	if p != null:
		bag_sig = JSON.stringify(p.inventory) + str(p.gold)
	if not live:
		for e in nearby(main):
			near_sig += "%s|" % e.display_name
	var sig: String = "%d|%s|%s|%s" % [h if live else 0, bag_sig, near_sig, "live" if live else "ask"]
	if sig != win["sig"]:
		win["sig"] = sig
		_rebuild(main, win, st, live)
	_tick_labels(win, st)


static func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func _rebuild(main, win: Dictionary, st: Dictionary, live: bool) -> void:
	_clear(win["body"])
	_clear(win["buttons"])
	win["name"] = null
	win["gold"] = null
	win["confirm"] = null
	var body: VBoxContainer = win["body"]
	var buttons: HBoxContainer = win["buttons"]
	var state: String = str(st.get("state", ""))
	var who: String = str(st.get("partner", ""))
	if not live:
		win["mode"] = "ask"
		win["title"].text = "Trade"
		win["status"].text = "Stand within %d tiles of another player, then ask them." % REACH
		var near: Array = nearby(main)
		if near.is_empty():
			body.add_child(_label("No one is close enough.", Color(1, 1, 1, 0.6)))
		for e in near:
			var row := HBoxContainer.new()
			var l := _label("%s  (level %d)" % [e.display_name, e.level])
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			var nm: String = e.display_name
			row.add_child(_button("Ask to trade", func(): main.link.trade_op("ask", {"name": nm})))
			body.add_child(row)
		var field := LineEdit.new()
		field.placeholder_text = "Or type a name"
		field.max_length = 40
		field.gui_input.connect(func(event: InputEvent):
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
				field.accept_event()
				close(main, win))
		field.text_submitted.connect(func(t: String):
			if t.strip_edges() != "":
				main.link.trade_op("ask", {"name": t.strip_edges()})
				field.text = "")
		body.add_child(field)
		win["name"] = field
		buttons.add_child(_button("Close", func(): close(main, win)))
		return
	if state == "asking":
		win["mode"] = "asking"
		win["title"].text = "Trade with %s" % who
		if st.get("incoming", false):
			win["status"].text = "%s wants to trade with you." % who
			buttons.add_child(_button("Accept", func(): main.link.trade_op("accept")))
			buttons.add_child(_button("Decline", func(): close(main, win)))
		else:
			win["status"].text = "Waiting for %s to answer..." % who
			buttons.add_child(_button("Cancel", func(): close(main, win)))
		return
	# open
	win["mode"] = "open"
	win["title"].text = "Trade with %s" % who
	var mine: Dictionary = st.get("mine", {"items": {}, "gold": 0})
	var theirs: Dictionary = st.get("theirs", {"items": {}, "gold": 0})
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	body.add_child(cols)
	cols.add_child(_column("You offer", mine, true, main, win, st))
	cols.add_child(_column("%s offers" % who, theirs, false, main, win, st))
	body.add_child(_label("Your bag (click to offer)", Color("d9c27a")))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDTH, 96)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	body.add_child(scroll)
	var p = main.snap.me
	var any := false
	for id in p.inventory:
		if not tradable(str(id)):
			continue
		var have: int = int(p.inventory[id]) - int(mine["items"].get(id, 0))
		if have <= 0:
			continue
		any = true
		var r := HBoxContainer.new()
		var l := _label("%s x%d" % [_item_name(str(id)), have])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		var key: String = str(id)
		r.add_child(_button("+1", func(): _offer_change(main, st, key, 1)))
		r.add_child(_button("All", func(): _offer_change(main, st, key, have)))
		rows.add_child(r)
	if not any:
		rows.add_child(_label("Nothing more in your bag can be offered.", Color(1, 1, 1, 0.6)))
	var grow := HBoxContainer.new()
	var gl := Label.new()   # one line: a wrapping label in a row folds to one letter a line
	gl.text = "Gold (you have %d)  " % p.gold
	grow.add_child(gl)
	var gold := LineEdit.new()
	gold.text = str(int(mine["gold"]))
	gold.max_length = 10
	gold.custom_minimum_size = Vector2(110, 0)
	gold.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			gold.accept_event()
			close(main, win))
	var send_gold := func(_t = "") -> void:
		var raw: String = gold.text.strip_edges()
		if raw == "" or not raw.is_valid_int():
			main._say("Gold must be a whole number.")
			return
		_send_offer(main, mine["items"], clampi(int(raw), 0, int(p.gold)))
	gold.text_submitted.connect(send_gold)
	grow.add_child(gold)
	grow.add_child(_button("Set", send_gold))
	body.add_child(grow)
	win["gold"] = gold
	var confirm := _button("Confirm", func(): main.link.trade_op("confirm", {"rev": int(st.get("rev", 0))}))
	buttons.add_child(confirm)
	win["confirm"] = confirm
	buttons.add_child(_button("Cancel trade", func(): close(main, win)))


static func _column(title: String, offer: Dictionary, mine_side: bool, main, win: Dictionary, st: Dictionary) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(WIDTH / 2.0 - 10.0, 0)
	col.add_child(_label(title, Color("d9c27a")))
	var empty := true
	for id in offer["items"]:
		empty = false
		var r := HBoxContainer.new()
		var l := _label("%s x%d" % [_item_name(str(id)), int(offer["items"][id])])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		if mine_side:
			var key: String = str(id)
			r.add_child(_button("-", func(): _offer_change(main, st, key, -1)))
		col.add_child(r)
	if int(offer["gold"]) > 0:
		empty = false
		col.add_child(_label("%d gold" % int(offer["gold"]), Color("ffd98a")))
	if empty:
		col.add_child(_label("nothing yet", Color(1, 1, 1, 0.5)))
	var ok_key := "my_ok" if mine_side else "their_ok"
	if st.get(ok_key, false):
		col.add_child(_label("Confirmed", Color("8fe3a8")))
	return col


## Adds `delta` of an item to the offer (negative takes some back).
static func _offer_change(main, st: Dictionary, id: String, delta: int) -> void:
	var items: Dictionary = st.get("mine", {"items": {}})["items"].duplicate()
	var n: int = int(items.get(id, 0)) + delta
	if n <= 0:
		items.erase(id)
	else:
		items[id] = n
	_send_offer(main, items, int(st.get("mine", {"gold": 0})["gold"]))


static func _send_offer(main, items: Dictionary, gold: int) -> void:
	main.link.trade_op("offer", {"items": items, "gold": gold})


## The parts that change every frame without a rebuild: the confirm button's
## text and whether it can be pressed.
static func _tick_labels(win: Dictionary, st: Dictionary) -> void:
	var state: String = str(st.get("state", ""))
	if win["mode"] == "open" and win["confirm"] != null and state == "open":
		# The server says when a confirm is taken (settle 0); the local clock only
		# counts the seconds down for the button's text.
		var left: int = int(win["settle_until"]) - Time.get_ticks_msec()
		if int(st.get("settle", 0)) > 0:
			left = maxi(left, 1)
		else:
			left = 0
		var mine: Dictionary = st.get("mine", {"items": {}, "gold": 0})
		var theirs: Dictionary = st.get("theirs", {"items": {}, "gold": 0})
		var nothing: bool = mine["items"].is_empty() and int(mine["gold"]) == 0 and theirs["items"].is_empty() and int(theirs["gold"]) == 0
		var b: Button = win["confirm"]
		if st.get("my_ok", false):
			b.text = "Waiting for %s..." % str(st.get("partner", ""))
			b.disabled = true
			win["status"].text = "You confirmed. Waiting for %s." % str(st.get("partner", ""))
		elif left > 0:
			b.text = "Confirm (%d)" % int(ceil(left / 1000.0))
			b.disabled = true
			win["status"].text = "Look over both offers. Any change clears the confirmations."
		elif nothing:
			b.text = "Confirm"
			b.disabled = true
			win["status"].text = "Nothing is offered yet."
		else:
			b.text = "Confirm"
			b.disabled = false
			win["status"].text = "%s has confirmed. Confirm to trade." % str(st.get("partner", "")) if st.get("their_ok", false) else "Check both offers, then confirm."
