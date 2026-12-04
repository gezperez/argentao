extends RefCounted
## The friends window (POLISH PO9): friends with where they are, requests to
## answer, and the people you have muted; a field to ask someone or mute them
## by name. What it shows is the server's last SOCIAL_STATE (`link.social_state`);
## every button sends one operation (`link.social_op`). Offline there is
## nothing to show but a sentence.

const WIDTH := 400


## Builds the window; the caller adds it to a layer and keeps the result:
## {"panel", "rows" (VBox), "name" (LineEdit), "sig" (what is drawn now)}.
static func make(main) -> Dictionary:
	var panel := PanelContainer.new()
	panel.theme = main._theme
	panel.position = main.VIEW.position + Vector2(main.VIEW.size.x - WIDTH - 24.0, 70.0)
	panel.visible = false
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(main._heading("Friends", 18))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	box.add_child(rows)
	var name := LineEdit.new()
	name.placeholder_text = "A character's name"
	name.max_length = 40
	var close := func() -> void: main.close_friends()
	name.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			name.accept_event()
			close.call())
	box.add_child(name)
	var reason := LineEdit.new()
	reason.placeholder_text = "To report them: why (optional)"
	reason.max_length = 200
	reason.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			reason.accept_event()
			close.call())
	box.add_child(reason)
	var row := HBoxContainer.new()
	row.add_child(_button("Add friend", func(): _send(main, "friend_add", name)))
	row.add_child(_button("Trade", func():
		var who: String = name.text.strip_edges()
		if who == "":
			main._say("Type a character's name first.")
		elif main._online.is_empty():
			main._say("Nobody to trade with: trading needs the online game.")
		else:
			main.link.trade_op("ask", {"name": who})
			name.text = ""))
	row.add_child(_button("Mute", func(): _send(main, "mute", name)))
	row.add_child(_button("Report", func(): _send(main, "report", name, reason)))
	row.add_child(_button("Close", close))
	box.add_child(row)
	return {"panel": panel, "rows": rows, "name": name, "reason": reason, "sig": ""}


static func _send(main, op: String, name: LineEdit, reason: LineEdit = null) -> void:
	var who: String = name.text.strip_edges()
	if who == "":
		main._say("Type a character's name first.")
		return
	main.link.social_op(op, who, reason.text.strip_edges() if reason != null else "")
	name.text = ""
	if reason != null:
		reason.text = ""


static func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(action)
	return b


## Redraws the rows when the server's state changed.
static func refresh(main, win: Dictionary) -> void:
	var st: Dictionary = main.link.social_state
	var sig: String = JSON.stringify(st)
	if sig == win["sig"]:
		return
	win["sig"] = sig
	var rows: VBoxContainer = win["rows"]
	for child in rows.get_children():
		child.queue_free()
	if st.is_empty():
		var none := Label.new()
		none.text = "Friends need the online game." if main._online.is_empty() else "Asking the server..."
		rows.add_child(none)
		return
	for f in st["incoming"]:
		var r := HBoxContainer.new()
		var l := Label.new()
		l.text = "%s asks to be your friend" % f
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.modulate = Color("ffd98a")
		r.add_child(l)
		r.add_child(_button("Accept", func(): main.link.social_op("friend_accept", f)))
		r.add_child(_button("Decline", func(): main.link.social_op("friend_decline", f)))
		rows.add_child(r)
	for f in st["friends"]:
		var r := HBoxContainer.new()
		var l := Label.new()
		l.text = "%s  %s" % [f["name"], ("in " + _zone_words(str(f["zone"]))) if f["online"] else "offline"]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.modulate = Color("c8f0c0") if f["online"] else Color(1, 1, 1, 0.5)
		r.add_child(l)
		if f["online"]:
			r.add_child(_button("Whisper", func(): main.whisper_to(str(f["name"]))))
		r.add_child(_button("Remove", func(): main.link.social_op("friend_remove", str(f["name"]))))
		rows.add_child(r)
	if st["friends"].is_empty() and st["incoming"].is_empty():
		var empty := Label.new()
		empty.text = "No friends yet. Type a name below, or press V when someone is near."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(empty)
	for m in st["muted"]:
		var r := HBoxContainer.new()
		var l := Label.new()
		l.text = "%s (muted)" % m
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.modulate = Color(1, 1, 1, 0.55)
		r.add_child(l)
		r.add_child(_button("Unmute", func(): main.link.social_op("unmute", str(m))))
		rows.add_child(r)


static func _zone_words(zone: String) -> String:
	return zone.replace("_", " ").capitalize()
