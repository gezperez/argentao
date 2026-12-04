extends RefCounted
## Playing online (docs/SERVER.md section 12, SV7): the start menu, the login
## and account screens, the character list, entering the world through a
## `NetLink`, and the way back when the link drops. Static functions: `main`
## is the main scene, whose `link` is a `NetLink` while a character is in the
## world and whose `_online` dictionary holds this module's state.
##
## `_online` keys: net (the NetLink), step (what the screens wait for), mode
## ("login" or "create"), url, name, password (kept in memory only, for a
## reconnect), char_id, panel (the screen showing), ui (its controls, by name,
## for the robot), message, playing, tries, wait.

const NetLink = preload("res://sim/link/net_link.gd")
const AccountRules = preload("res://sim/link/account_rules.gd")
const Data = preload("res://sim/data.gd")
const Wire = preload("res://sim/link/wire.gd")
const Title = preload("res://view/title.gd")

const DEFAULT_SERVER := "localhost:7777"
## The seconds each wait may take before it is called a failure.
const CONNECT_SECONDS := 8.0
const ENTER_SECONDS := 15.0
const RETRIES := 5
const RETRY_GAP := 2.0


# --- the way in -------------------------------------------------------------

## The first screen: play online or offline. Offline is the game as it was.
static func show_start(main) -> void:
	_clear(main)
	main._online = {"step": "start", "ui": {}}
	var box: VBoxContainer = _frame(main, "IridiumAO", 420)
	main._online["ui"] = Title.fill(main, box, func(): show_login(main, ""), func(): start_offline(main))
	var online: Button = main._online["ui"]["online"]
	online.grab_focus.call_deferred()
	_place(main)


static func start_offline(main) -> void:
	_clear(main)
	main._online = {}
	main._start_offline()


## Account name and server are remembered (never the password).
static func _remembered(main, key: String, fallback: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(main.settings_path) == OK:
		return str(cfg.get_value("online", key, fallback))
	return fallback


static func _remember(main, key: String, value: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(main.settings_path)
	cfg.set_value("online", key, value)
	cfg.save(main.settings_path)


# --- login and account creation ---------------------------------------------

static func show_login(main, message: String, mode: String = "login") -> void:
	_close_net(main)
	_clear(main)
	var keep: Dictionary = main._online if typeof(main._online) == TYPE_DICTIONARY else {}
	main._online = {"step": "form", "mode": mode, "ui": {}, "message": message, "url": str(keep.get("url", _remembered(main, "server", DEFAULT_SERVER))), "name": str(keep.get("name", _remembered(main, "account", "")))}
	var ui: Dictionary = main._online["ui"]
	var creating: bool = mode == "create"
	var box: VBoxContainer = _frame(main, "Create an account" if creating else "Play online", 520)
	var tabs := HBoxContainer.new()
	var t_login: Button = _button(main, "Log in", func(): _switch_mode(main, "login"))
	var t_create: Button = _button(main, "Create account", func(): _switch_mode(main, "create"))
	t_login.toggle_mode = true
	t_create.toggle_mode = true
	t_login.button_pressed = not creating
	t_create.button_pressed = creating
	tabs.add_child(t_login)
	tabs.add_child(t_create)
	box.add_child(tabs)
	ui["tab_login"] = t_login
	ui["tab_create"] = t_create
	var server: LineEdit = _field(main, box, "Server", str(main._online["url"]), false, "address or address:port")
	var account: LineEdit = _field(main, box, "Account", str(main._online["name"]), false, "your account name")
	var email: LineEdit = null
	if creating:
		email = _field(main, box, "Email", "", false, "for help with a lost password")
	var password: LineEdit = _field(main, box, "Password", "", true, "")
	var again: LineEdit = null
	if creating:
		again = _field(main, box, "Again", "", true, "the same password")
		var rules := Label.new()
		rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules.custom_minimum_size = Vector2(480, 0)
		rules.text = "A name is 3 to 20 letters, digits or underscores. A password is at least %d characters. The email address is kept with the account." % AccountRules.MIN_PASSWORD
		box.add_child(rules)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(480, 0)
	status.add_theme_color_override("font_color", main.BRASS)
	status.text = message
	box.add_child(status)
	if not creating:
		var forgot: Button = _button(main, "Forgot your password?", func(): _open_reset(main))
		forgot.flat = true
		box.add_child(forgot)
		ui["forgot"] = forgot
	var bottom := HBoxContainer.new()
	var back: Button = _button(main, "Back", func(): show_start(main))
	var go: Button = _button(main, "Create account" if creating else "Log in", func(): _submit(main))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(back)
	bottom.add_child(gap)
	bottom.add_child(go)
	box.add_child(bottom)
	ui.merge({"server": server, "account": account, "email": email, "password": password, "again": again, "status": status, "go": go, "back": back})
	for f in [server, account, email, password, again]:
		if f != null:
			f.text_submitted.connect(func(_t): _submit(main))
	(password if account.text != "" else account).grab_focus.call_deferred()
	_place(main)


static func _switch_mode(main, mode: String) -> void:
	var ui: Dictionary = main._online["ui"]
	main._online["url"] = ui["server"].text
	main._online["name"] = ui["account"].text
	show_login(main, "", mode)


static func _say(main, text: String) -> void:
	var status = main._online.get("ui", {}).get("status")
	if status != null and is_instance_valid(status):
		status.text = text


static func _submit(main) -> void:
	var o: Dictionary = main._online
	if o.get("step") != "form":
		return
	var ui: Dictionary = o["ui"]
	var url: String = _address(ui["server"].text)
	var name: String = ui["account"].text.strip_edges()
	var password: String = ui["password"].text
	var creating: bool = o["mode"] == "create"
	if ui["server"].text.strip_edges() == "":
		_say(main, "Type the server's address.")
		return
	if name == "" or password == "":
		_say(main, "Type your account name and password.")
		return
	if creating:
		if not AccountRules.valid_name(name):
			_say(main, "A name is 3 to 20 letters, digits or underscores.")
			return
		if not AccountRules.valid_email(ui["email"].text.strip_edges()):
			_say(main, "That does not look like an email address.")
			return
		if password.length() < AccountRules.MIN_PASSWORD:
			_say(main, "A password is at least %d characters." % AccountRules.MIN_PASSWORD)
			return
		if password != ui["again"].text:
			_say(main, "The two passwords are different.")
			return
		o["email"] = ui["email"].text.strip_edges()
	o["url"] = ui["server"].text.strip_edges()
	o["name"] = name
	o["password"] = password
	_remember(main, "server", o["url"])
	_remember(main, "account", name)
	_connect(main, url, "register" if creating else "login")


## What the player typed as a URL: a full ws:// or wss:// address as it is;
## "localhost" or a numeric address, with or without a port, as ws:// (port
## 7777 when none: a server on the same machine or network); a domain name
## with no port as wss:// (a server behind TLS, port 443).
static func _address(text: String) -> String:
	var t: String = text.strip_edges()
	if t.begins_with("ws://") or t.begins_with("wss://"):
		return t
	var host: String = t.split(":")[0]
	var numeric := true
	for ch in host:
		if not (ch >= "0" and ch <= "9") and ch != ".":
			numeric = false
	if t.contains(":"):
		return "ws://" + t
	if host == "localhost" or numeric or not host.contains("."):
		return "ws://" + t + ":7777"
	return "wss://" + t


static func _connect(main, url: String, then: String) -> void:
	var o: Dictionary = main._online
	_close_net(main)
	o["net"] = NetLink.new()
	# Wire v2 body sections (SCALE 15): off until chosen; WIRE2=1 asks for them.
	o["net"].want_wire2 = OS.get_environment("WIRE2") in ["1", "true", "on"]
	o["step"] = "connecting"
	o["then"] = then
	o["wait"] = 0.0
	_say(main, "Connecting to %s..." % str(o["url"]))
	o["ui"]["go"].disabled = true
	if not o["net"].connect_to(url):
		_fail_form(main, "Could not reach the server at %s." % str(o["url"]))


## Back to the form with a message, ready to try again.
static func _fail_form(main, message: String) -> void:
	if str(main._online.get("then", "")) in ["reset_request", "reset"]:
		show_reset(main, message)
	elif str(main._online.get("then", "")) in ["confirm", "resend"]:
		show_confirm(main, message)
	else:
		show_login(main, message, str(main._online.get("mode", "login")))


static func _close_net(main) -> void:
	var o = main._online
	if typeof(o) == TYPE_DICTIONARY and o.get("net") != null:
		o["net"].close()
		o["net"] = null


# --- every frame ------------------------------------------------------------

## Called from `_process` while the online part has something to do.
static func process(main, delta: float) -> void:
	var o: Dictionary = main._online
	var net = o.get("net")
	if net == null:
		return
	if o.get("step") != "playing":
		net.pump()
	_tell_update(main, o, net)
	o["wait"] = float(o.get("wait", 0.0)) + delta
	match str(o.get("step")):
		"connecting": _connecting(main, o, net)
		"waiting": _waiting(main, o, net)
		"lobby": _lobby_wait(main, o, net)
		"deleting": _deleting(main, o, net)
		"making": _making(main, o, net)
		"leaving": _leaving(main, o, net)
		"entering": _entering(main, o, net)
		"playing": _playing(main, o, net)
		"reconnecting": _reconnecting(main, o, net)


## The line shown while waiting for a place on a full server.
static func queue_words(ahead: int) -> String:
	return "Waiting for a place: %d ahead" % ahead


static func _refused(net) -> String:
	if not net.update.is_empty():
		return _update_words(net.update)
	match net.kicked:
		"full": return "The server is full. Try again in a little while."
		"version": return "This game and the server are not the same version. Update the game, or ask for a matching server."
		"banned": return "You are banned from this server."
		"idle": return "The server closed the connection because nothing was heard from you."
		"": return ""
	return "The server ended the connection: %s." % net.kicked


## What the server's UPDATE_NEEDED means for the player (docs/SERVER.md 15).
static func _update_words(info: Dictionary) -> String:
	# A server that speaks an older network version than this game is the one
	# that is behind, not the player.
	if str(info.get("reason", "")) == "wire" and int(info.get("wire", 0)) < Wire.VERSION:
		return "This server is older than your game (it speaks version %d, your game %d). Try again later, or ask the server's owner to update it." % [int(info.get("wire", 0)), Wire.VERSION]
	return "A new version is needed. Update the game to play on this server."


## Once per refusal: the message is shown by the screen, and the update screen
## (the Client line's, docs/CLIENT.md CL6) is offered the details through
## `main._on_update_needed(info)`.
static func _tell_update(main, o: Dictionary, net) -> void:
	if net.update.is_empty() or o.get("update_told", false):
		return
	o["update_told"] = true
	if str(net.update.get("reason", "")) == "wire" and int(net.update.get("wire", 0)) < Wire.VERSION:
		return   # the server is behind: nothing to update here
	main._on_update_needed(net.update)


static func _connecting(main, o: Dictionary, net) -> void:
	# Past the server's connection limit the client waits in line (docs/SCALE
	# 18.6): the place is shown as it moves, the wait is not a timeout, and
	# the sign-in goes on by itself when HELLO_OK arrives.
	if net.phase != "auth" and net.phase != "closed" and net.queue_ahead >= 0:
		o["wait"] = 0.0
		if int(o.get("queue_shown", -2)) != net.queue_ahead:
			o["queue_shown"] = net.queue_ahead
			_say(main, queue_words(net.queue_ahead))
		return
	o.erase("queue_shown")
	if net.phase == "auth":
		o["step"] = "waiting"
		o["wait"] = 0.0
		match str(o["then"]):
			"login":
				_say(main, "Logging in...")
				net.login(o["name"], o["password"])
			"register":
				_say(main, "Making the account...")
				net.register(o["name"], o["password"], o["email"])
			"reset_request":
				_say(main, "Asking for a code...")
				net.request_reset(o["name"])
			"reset":
				_say(main, "Changing the password...")
				net.reset_password(o["name"], o["code"], o["password"])
			"confirm":
				_say(main, "Checking the code...")
				net.confirm_account(o["name"], o["code"])
			"resend":
				_say(main, "Asking for a new code...")
				net.resend_code(o["name"])
	elif net.phase == "closed":
		var why: String = _refused(net)
		_fail_form(main, why if why != "" else "Could not reach the server at %s. Is it running, and is the address right?" % str(o["url"]))
	elif float(o["wait"]) > CONNECT_SECONDS:
		_fail_form(main, "The server at %s did not answer." % str(o["url"]))


static func _waiting(main, o: Dictionary, net) -> void:
	var r: Dictionary = net.result
	if net.phase == "closed":
		var why: String = _refused(net)
		_fail_form(main, why if why != "" else "The connection closed.")
		return
	if r.is_empty():
		if float(o["wait"]) > ENTER_SECONDS:
			_fail_form(main, "The server did not answer.")
		return
	if r.get("op") == "register":
		if r["ok"] and r.get("confirm", false):
			show_confirm(main, str(r.get("message", "")))
		elif r["ok"]:
			o["then"] = "login"
			o["wait"] = 0.0
			_say(main, "Account made. Logging in...")
			net.login(o["name"], o["password"])
		else:
			_fail_form(main, _words(str(r["error"])))
	elif r.get("op") == "login":
		if r["ok"]:
			show_characters(main, "")
		elif str(r.get("code", "")) == "unconfirmed":
			show_confirm(main, "This account has not been confirmed yet. Type the code from the mail, or ask for a new one.")
		else:
			_fail_form(main, _words(str(r["error"])))
	elif r.get("op") == "confirm":
		if r["ok"]:
			show_characters(main, "")
		else:
			show_confirm(main, str(r.get("error", "That code is wrong or has run out.")))
	elif r.get("op") == "resend":
		show_confirm(main, str(r.get("message", "A new code is on its way.")))
	elif r.get("op") == "reset_request":
		show_reset(main, str(r["message"]) if r["ok"] else str(r["error"]))
	elif r.get("op") == "reset":
		if r["ok"]:
			main._online["then"] = "login"
			show_login(main, str(r["message"]))
		else:
			show_reset(main, str(r["error"]))


## The server's messages are already plain; a few are made kinder.
static func _words(text: String) -> String:
	if text == "Wrong name or password.":
		return "Wrong account name or password."
	return text


# --- confirming an email address ---------------------------------------------

## "abcdef@gmail.com" as "ab***@gmail.com": enough to know which address.
static func masked(email: String) -> String:
	var at: int = email.find("@")
	if at <= 0:
		return ""
	return email.substr(0, mini(2, at)) + "***" + email.substr(at)


## A new account waits for its code (SERVER 13.12): shown after signing up, and
## when a login finds the account unconfirmed. A good code logs in.
static func show_confirm(main, message: String) -> void:
	_close_net(main)
	_clear(main)
	var keep: Dictionary = main._online if typeof(main._online) == TYPE_DICTIONARY else {}
	main._online = {"step": "confirm", "mode": "login", "ui": {}, "message": message, "then": "confirm_form", "url": str(keep.get("url", DEFAULT_SERVER)),
		"name": str(keep.get("name", "")), "email": str(keep.get("email", "")), "password": str(keep.get("password", ""))}
	var o: Dictionary = main._online
	var ui: Dictionary = o["ui"]
	var box: VBoxContainer = _frame(main, "Confirm your email", 520)
	var shown: String = masked(str(o["email"]))
	var explain := Label.new()
	explain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explain.custom_minimum_size = Vector2(480, 0)
	explain.text = ("We sent a code to %s." % shown) if shown != "" else "We sent a code to the address you gave when you made the account."
	explain.text += " It works for 30 minutes."
	box.add_child(explain)
	var account: LineEdit = _field(main, box, "Account", str(o["name"]), false, "your account name")
	var code: LineEdit = _field(main, box, "Code", "", false, "ABCD-EFGH-JKLM")
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(480, 0)
	status.add_theme_color_override("font_color", main.BRASS)
	status.text = message
	box.add_child(status)
	var bottom := HBoxContainer.new()
	var back: Button = _button(main, "Back", func(): show_login(main, ""))
	var again: Button = _button(main, "Send it again", func(): _submit_confirm(main, "resend"))
	var go: Button = _button(main, "Confirm", func(): _submit_confirm(main, "confirm"))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(back)
	bottom.add_child(again)
	bottom.add_child(gap)
	bottom.add_child(go)
	box.add_child(bottom)
	ui.merge({"account": account, "code": code, "status": status, "go": go, "back": back, "again": again})
	code.text_submitted.connect(func(_t): _submit_confirm(main, "confirm"))
	code.grab_focus.call_deferred()
	_place(main)


static func _submit_confirm(main, which: String) -> void:
	var o: Dictionary = main._online
	if o.get("step") != "confirm":
		return
	var ui: Dictionary = o["ui"]
	var name: String = ui["account"].text.strip_edges()
	if name == "":
		_say(main, "Type your account name.")
		return
	if which == "confirm" and ui["code"].text.strip_edges() == "":
		_say(main, "Type the code from the mail.")
		return
	o["name"] = name
	o["code"] = ui["code"].text.strip_edges()
	_connect(main, _address(o["url"]), which)


# --- a lost password --------------------------------------------------------

static func _open_reset(main) -> void:
	var ui: Dictionary = main._online["ui"]
	main._online["url"] = ui["server"].text
	main._online["name"] = ui["account"].text
	show_reset(main, "")


## Two steps on one screen: ask for a code to be mailed to the account's
## address, then type it with a new password.
static func show_reset(main, message: String) -> void:
	_close_net(main)
	_clear(main)
	var keep: Dictionary = main._online if typeof(main._online) == TYPE_DICTIONARY else {}
	main._online = {"step": "reset", "mode": "login", "ui": {}, "message": message, "then": "reset_form", "url": str(keep.get("url", DEFAULT_SERVER)), "name": str(keep.get("name", ""))}
	var ui: Dictionary = main._online["ui"]
	var box: VBoxContainer = _frame(main, "A lost password", 520)
	var server: LineEdit = _field(main, box, "Server", str(main._online["url"]), false, "address or address:port")
	var account: LineEdit = _field(main, box, "Account", str(main._online["name"]), false, "your account name")
	var send: Button = _button(main, "Send me a code", func(): _submit_reset(main, "reset_request"))
	box.add_child(send)
	var explain := Label.new()
	explain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explain.custom_minimum_size = Vector2(480, 0)
	explain.text = "A code is mailed to the address you gave when you made the account. It works once, for 30 minutes."
	box.add_child(explain)
	var code: LineEdit = _field(main, box, "Code", "", false, "ABCD-EFGH-JKLM")
	var password: LineEdit = _field(main, box, "New password", "", true, "")
	var again: LineEdit = _field(main, box, "Again", "", true, "the same password")
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(480, 0)
	status.add_theme_color_override("font_color", main.BRASS)
	status.text = message
	box.add_child(status)
	var bottom := HBoxContainer.new()
	var back: Button = _button(main, "Back", func(): show_login(main, ""))
	var go: Button = _button(main, "Change password", func(): _submit_reset(main, "reset"))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(back)
	bottom.add_child(gap)
	bottom.add_child(go)
	box.add_child(bottom)
	ui.merge({"server": server, "account": account, "send": send, "code": code, "password": password, "again": again, "status": status, "go": go, "back": back})
	account.grab_focus.call_deferred()
	_place(main)


static func _submit_reset(main, which: String) -> void:
	var o: Dictionary = main._online
	if o.get("step") != "reset":
		return
	var ui: Dictionary = o["ui"]
	var name: String = ui["account"].text.strip_edges()
	if ui["server"].text.strip_edges() == "" or name == "":
		_say(main, "Type the server's address and your account name.")
		return
	if which == "reset":
		if ui["code"].text.strip_edges() == "":
			_say(main, "Type the code from the mail.")
			return
		if ui["password"].text.length() < AccountRules.MIN_PASSWORD:
			_say(main, "A password is at least %d characters." % AccountRules.MIN_PASSWORD)
			return
		if ui["password"].text != ui["again"].text:
			_say(main, "The two passwords are different.")
			return
		o["code"] = ui["code"].text.strip_edges()
		o["password"] = ui["password"].text
	o["url"] = ui["server"].text.strip_edges()
	o["name"] = name
	_remember(main, "server", o["url"])
	_remember(main, "account", name)
	_connect(main, _address(o["url"]), which)


# --- the character list -----------------------------------------------------

static func show_characters(main, message: String) -> void:
	var o: Dictionary = main._online
	var net = o["net"]
	_clear(main)
	o["step"] = "lobby"
	o["ui"] = {}
	o["message"] = message
	var chars: Array = net.characters
	var ui: Dictionary = o["ui"]
	var box: VBoxContainer = _frame(main, "Your characters", 560)
	var count := Label.new()
	count.text = "%d of %d places used" % [chars.size(), AccountRules.MAX_CHARACTERS]
	box.add_child(count)
	ui["rows"] = []
	if chars.is_empty():
		var none := Label.new()
		none.text = "You have no characters yet. Make one to begin."
		box.add_child(none)
	for c in chars:
		var row := HBoxContainer.new()
		var line := Label.new()
		line.custom_minimum_size = Vector2(330, 0)
		line.text = "%s: level %d %s, in %s" % [c["name"], int(c["level"]), Data.CLASSES.get(str(c["class_id"]), {}).get("name", str(c["class_id"])), _zone_title(main, str(c["zone"]))]
		row.add_child(line)
		var enter: Button = _button(main, "Enter", func(): enter_character(main, str(c["id"])))
		var del: Button = _button(main, "Delete", func(): _ask_delete(main, c))
		row.add_child(enter)
		row.add_child(del)
		box.add_child(row)
		ui["rows"].append({"id": c["id"], "name": c["name"], "enter": enter, "delete": del})
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(520, 0)
	status.add_theme_color_override("font_color", main.BRASS)
	status.text = message
	box.add_child(status)
	ui["status"] = status
	var bottom := HBoxContainer.new()
	var make: Button = _button(main, "New character", func(): new_character(main))
	if chars.size() >= AccountRules.MAX_CHARACTERS:
		make.disabled = true
		status.text = "An account has at most %d characters. Delete one to make another." % AccountRules.MAX_CHARACTERS
	var out: Button = _button(main, "Log out", func(): show_login(main, ""))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(out)
	bottom.add_child(gap)
	bottom.add_child(make)
	box.add_child(bottom)
	ui.merge({"new": make, "logout": out})
	(ui["rows"][0]["enter"] if not chars.is_empty() else make).grab_focus.call_deferred()
	_place(main)


## The confirmation: the row asks again before anything is deleted.
static func _ask_delete(main, c: Dictionary) -> void:
	var ui: Dictionary = main._online["ui"]
	for r in ui["rows"]:
		r["enter"].disabled = true
		r["delete"].disabled = true
	ui["new"].disabled = true
	_say(main, "Delete %s for ever? This cannot be undone." % c["name"])
	var box: Node = ui["status"].get_parent()
	var ask := HBoxContainer.new()
	var yes: Button = _button(main, "Yes, delete %s" % c["name"], func(): _delete(main, c))
	var no: Button = _button(main, "No, keep", func(): show_characters(main, ""))
	ask.add_child(yes)
	ask.add_child(no)
	box.add_child(ask)
	box.move_child(ask, ui["status"].get_index() + 1)
	ui["confirm_yes"] = yes
	ui["confirm_no"] = no
	no.grab_focus.call_deferred()
	_place(main)


static func _delete(main, c: Dictionary) -> void:
	var o: Dictionary = main._online
	o["net"].delete_character(str(c["id"]))
	o["step"] = "deleting"
	o["wait"] = 0.0
	_say(main, "Deleting...")


static func _lobby_wait(main, o: Dictionary, net) -> void:
	if net.phase == "closed":
		show_login(main, _refused(net) if _refused(net) != "" else "The connection to the server was lost.")


## Making a character: today's creation screen; Create sends it to the server.
static func new_character(main, notice: String = "", name: String = "") -> void:
	var o: Dictionary = main._online
	_clear(main)
	o["step"] = "creating"
	main._show_creation(notice, name)


## The creation screen's Create button, online.
static func create_character(main) -> void:
	var d: Dictionary = main._draft
	if d["name"] == "" or d["city"] == "":
		return
	var o: Dictionary = main._online
	o["making_name"] = d["name"]
	main._creation.queue_free()
	main._creation = null
	o["step"] = "making"
	o["wait"] = 0.0
	o["net"].create_character({"name": d["name"], "class_id": d["class"], "race_id": d["race"], "gender": d["gender"],
		"head": int(d["head"]), "side": d.get("faction", "concord"), "city": d["city"]})
	_frame_message(main, "Making %s..." % d["name"])


static func creation_back(main) -> void:
	show_characters(main, "")


static func _frame_message(main, text: String) -> void:
	_clear(main)
	var box: VBoxContainer = _frame(main, text, 420)
	main._online["ui"] = {}
	_place(main)


static func _deleting(main, o: Dictionary, net) -> void:
	if net.phase == "closed":
		show_login(main, _refused(net) if _refused(net) != "" else "The connection to the server was lost.")
	elif not net.result.is_empty():
		show_characters(main, "" if net.result.get("ok", false) else str(net.result.get("error", "Could not delete.")))
	elif float(o["wait"]) > ENTER_SECONDS:
		show_characters(main, "The server did not answer.")


static func _making(main, o: Dictionary, net) -> void:
	if net.phase == "closed":
		show_login(main, _refused(net) if _refused(net) != "" else "The connection to the server was lost.")
	elif not net.result.is_empty():
		if net.result.get("ok", false):
			show_characters(main, "Character made.")
		elif str(net.result.get("code", "")) == "name_taken":
			# Back to the form, the name still in its field, with the reason.
			new_character(main, str(net.result.get("error", "That name is taken. Choose another.")), str(o.get("making_name", "")))
		else:
			show_characters(main, str(net.result.get("error", "Could not make the character.")))
	elif float(o["wait"]) > ENTER_SECONDS:
		show_characters(main, "The server did not answer.")


static func enter_character(main, char_id: String) -> void:
	var o: Dictionary = main._online
	o["char_id"] = char_id
	o["step"] = "entering"
	o["wait"] = 0.0
	o["net"].enter(char_id)
	_frame_message(main, "Entering the world...")


static func _entering(main, o: Dictionary, net) -> void:
	if net.phase == "closed":
		show_login(main, _refused(net) if _refused(net) != "" else "The connection to the server was lost.")
		return
	if not net.result.is_empty() and not net.result.get("ok", true) and net.result.get("op") == "enter":
		show_characters(main, str(net.result.get("error", "That character cannot enter.")))
		return
	if net.phase == "playing" and net.snapshot() != null:
		_into_world(main, net)
		return
	if float(o["wait"]) > ENTER_SECONDS:
		show_characters(main, "The server did not let the character in.")


## The game takes over: its link is the network one.
static func _into_world(main, net) -> void:
	var o: Dictionary = main._online
	_clear(main)
	if main.world_index.is_empty():
		main.world_index = JSON.parse_string(FileAccess.get_file_as_string(main.WORLD_INDEX))
	main.link = net
	main._reset_view()
	main._new_button.text = "Log out  F9"
	o["step"] = "playing"
	o["playing"] = true
	o["ui"] = {}
	o["tries"] = 0
	main._say("Welcome to the world, %s." % main.snap.me.display_name)


# --- in the world -----------------------------------------------------------

static func _playing(main, o: Dictionary, net) -> void:
	if net.phase == "closed" or net.kicked != "":
		_lost(main, o)


## The link is gone: hold the picture, try again a few times, then give up.
static func _lost(main, o: Dictionary) -> void:
	o["step"] = "reconnecting"
	o["tries"] = 0
	o["wait"] = RETRY_GAP   # the first try at once
	o["net"].close()
	o["old_net"] = o["net"]
	main.link = null
	o["sub"] = "idle"
	_overlay_message(main, "Reconnecting...")


static func _reconnecting(main, o: Dictionary, net) -> void:
	match str(o.get("sub", "idle")):
		"idle":
			if float(o["wait"]) >= RETRY_GAP:
				if int(o["tries"]) >= RETRIES:
					_give_up(main, o)
					return
				o["tries"] = int(o["tries"]) + 1
				_overlay_message(main, "Reconnecting... (try %d of %d)" % [o["tries"], RETRIES])
				var fresh = NetLink.new()
				fresh.connect_to(_address(str(o["url"])))
				o["net"] = fresh
				o["sub"] = "connecting"
				o["wait"] = 0.0
		"connecting":
			if net.phase == "auth":
				net.login(o["name"], o["password"])
				o["sub"] = "login"
				o["wait"] = 0.0
			elif net.phase == "closed" or float(o["wait"]) > CONNECT_SECONDS:
				_retry_later(o, net)
		"login":
			if net.phase == "lobby":
				net.enter(str(o["char_id"]))
				o["sub"] = "enter"
				o["wait"] = 0.0
			elif net.phase == "closed" or (not net.result.is_empty() and not net.result.get("ok", false)) or float(o["wait"]) > ENTER_SECONDS:
				_retry_later(o, net)
		"enter":
			if net.phase == "playing" and net.snapshot() != null:
				_clear_overlay(main)
				main.link = net
				main.snap = net.snapshot()
				net.before_tick = main._held_input
				o["step"] = "playing"
				o["tries"] = 0
				main._say("Back in the world.")
			elif net.phase == "closed" or (not net.result.is_empty() and not net.result.get("ok", true) and net.result.get("op") == "enter") or float(o["wait"]) > ENTER_SECONDS:
				_retry_later(o, net)


## "Thornhold" for the zone id "thornhold": the area's own title (before a colon), or the id read
## as words when the zone is not an area (a dungeon floor).
static func _zone_title(main, id: String) -> String:
	var title: String = str(main.index_area(id).get("title", "")).split(":")[0]
	if title != "":
		return title
	var words := id.replace("_", " ")
	return words.substr(0, 1).to_upper() + words.substr(1)


static func _retry_later(o: Dictionary, net) -> void:
	net.close()
	o["net"] = o.get("old_net")
	o["sub"] = "idle"
	o["wait"] = 0.0


static func _give_up(main, o: Dictionary) -> void:
	_clear_overlay(main)
	main.link = null
	main.snap = null
	main._set_interface_visible(false)
	main._new_button.text = "New  F9"
	o["playing"] = false
	show_login(main, "Lost the connection to the server. Log in to try again.")


## F9 and the Log out button.
static func logout(main) -> void:
	var o: Dictionary = main._online
	var net = o.get("net")
	if net == null or not o.get("playing", false) or o.get("step") != "playing":
		return
	net.logout()
	o["step"] = "leaving"
	o["wait"] = 0.0
	# The picture goes: the character list takes the screen when the server answers.
	main.link = null
	main.snap = null
	main._set_interface_visible(false)
	main._new_button.text = "New  F9"
	_frame_message(main, "Leaving the world...")


static func _leaving(main, o: Dictionary, net) -> void:
	if net.phase == "closed":
		show_login(main, _refused(net) if _refused(net) != "" else "The connection to the server was lost.")
	elif net.phase == "lobby" or (net.result.get("op") == "logout"):
		o["playing"] = false
		show_characters(main, "")
	elif float(o["wait"]) > ENTER_SECONDS:
		show_login(main, "The server did not answer.")


# --- building screens -------------------------------------------------------

static func _clear(main) -> void:
	var o = main._online
	if typeof(o) == TYPE_DICTIONARY and o.get("panel") != null and is_instance_valid(o["panel"]):
		o["panel"].queue_free()
		o["panel"] = null
	if main._creation != null and is_instance_valid(main._creation):
		main._creation.queue_free()
		main._creation = null


static func _frame(main, title: String, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme = main._theme
	panel.custom_minimum_size = Vector2(width, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var heading: Label = main._heading(title, 24)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	main._layer.add_child(panel)
	Title.backdrop(main, panel)
	main._online["panel"] = panel
	return box


static func _place(main) -> void:
	_centre.call_deferred(main)


static func _centre(main) -> void:
	var p = main._online.get("panel") if typeof(main._online) == TYPE_DICTIONARY else null
	if p != null and is_instance_valid(p):
		p.reset_size()
		p.position = Vector2((main.get_viewport_rect().size.x - p.size.x) * 0.5, maxf(8.0, (main.get_viewport_rect().size.y - p.size.y) * 0.5))


static func _button(main, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	return b


static func _field(main, box: VBoxContainer, label: String, text: String, secret: bool, hint: String) -> LineEdit:
	var row := HBoxContainer.new()
	var l: Label = main._heading(label, 14)
	l.custom_minimum_size = Vector2(110, 0)
	row.add_child(l)
	var e := LineEdit.new()
	e.text = text
	e.secret = secret
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(360, 0)
	e.max_length = 120
	row.add_child(e)
	box.add_child(row)
	return e


## A message laid over the game while it waits (the picture stays behind it).
static func _overlay_message(main, text: String) -> void:
	_clear_overlay(main)
	var o: Dictionary = main._online
	var panel := PanelContainer.new()
	panel.theme = main._theme
	var l: Label = main._heading(text, 20)
	panel.add_child(l)
	main._layer.add_child(panel)
	o["wait_panel"] = panel
	panel.position = Vector2((main.get_viewport_rect().size.x - 360) * 0.5, 40)
	o["ui"] = {"reconnecting": l}


static func _clear_overlay(main) -> void:
	var o: Dictionary = main._online
	if o.get("wait_panel") != null and is_instance_valid(o["wait_panel"]):
		o["wait_panel"].queue_free()
	o["wait_panel"] = null
