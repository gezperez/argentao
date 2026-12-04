extends SceneTree
## The online play-test (docs/SERVER.md section 12): the real game window and a
## real server in this process. It makes an account on the start menu, makes a
## character, walks, logs out and back in, drops the link and watches the game
## come back, then stops the server and watches it fall back to the login
## screen. Everything is done through the screens' own buttons.
##
##   godot --path . --script res://tools/online_robot.gd
##
## Needs a window (no --headless), like tools/playtest.gd. Exit code 0: all
## checks passed. Its server data and settings are in user:// and removed.

const MainScene = preload("res://scenes/main.tscn")
const GameServer = preload("res://server/game_server.gd")
const Online = preload("res://view/online.gd")
const FakeMailer = preload("res://server/fake_mailer.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const Adventurers = preload("res://sim/adventurers.gd")

var main
var game
## ONLINE_SEND_EVERY=2: a snapshot every second tick (10 Hz).
## ONLINE_INTEREST=1: the server sends only bodies near you (SCALE 13).
var send_every: int = maxi(1, int(OS.get_environment("ONLINE_SEND_EVERY")))
var interest: bool = OS.get_environment("ONLINE_INTEREST") in ["1", "true", "on"]
## WIRE2=1: the clients ask for the v2 body section (SCALE 15).
var wire2: bool = OS.get_environment("WIRE2") in ["1", "true", "on"]
## ONLINE_BUDGET=1: the server's per-viewer send budget is on (SCALE 18.3); ONLINE_CROWD=1 runs the crowd section.
var budget: bool = OS.get_environment("ONLINE_BUDGET") in ["1", "true", "on"]
var crowd: bool = OS.get_environment("ONLINE_CROWD") in ["1", "true", "on"]
var passed := 0
var failed := 0
## One folder per run: every worktree shares Godot's user:// folder, and two
## robots (or a robot and a test run) must not delete each other's files.
var dir := "user://online_robot_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
## A robot that is stuck fails within this many seconds instead of hanging
## (a normal run takes well under a third of it).
var TIME_LIMIT: float = float(OS.get_environment("ROBOT_TIME_LIMIT")) if OS.get_environment("ROBOT_TIME_LIMIT") != "" else 300.0
var _started := 0
var _last_check := ""
var account := "robo%d" % (randi() % 100000)
var mail = FakeMailer.new()
## A second player, for the chat section.
var bot = null


func _initialize() -> void:
	_started = Time.get_ticks_msec()
	_remove_dir(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	game = GameServer.new()
	var ok: bool = game.start({"data": ProjectSettings.globalize_path(dir) + "/server", "port": 0, "admin_port": -1,
		"hash_rounds": 50, "quiet": true, "mailer": mail, "interest": interest, "send_every": send_every, "budget": budget})
	check("the server starts", ok)
	if not ok:
		quit(1)
		return
	main = MainScene.instantiate()
	main.night_enabled = false
	main.save_path = dir + "/save.json"
	main.settings_path = dir + "/settings.cfg"
	main.quiet_world = true
	root.add_child(main)
	_run()


func _run() -> void:
	await frames(10)
	print("\n-- Start menu")
	check("the start menu is showing", main._online.get("step") == "start" and main.link == null)
	check("it offers online and offline", main._online["ui"].has("online") and main._online["ui"].has("offline"))

	print("\n-- Account")
	await click(main._online["ui"]["online"])
	var ui: Dictionary = main._online["ui"]
	check("the login form shows the server, the account and the password", ui["server"] != null and ui["account"] != null and ui["password"] != null and ui["email"] == null)
	await click(ui["tab_create"])
	ui = main._online["ui"]
	check("account creation also asks for an email and the password again", ui["email"] != null and ui["again"] != null)
	check("the rules are shown", find_labels("A name is 3 to 20").size() == 1)
	var url := "127.0.0.1:%d" % game.net.port
	await fill(url, account, "robot@example.com", "secret-one", "secret-two")
	await click(ui["go"])
	check("two different passwords are refused in plain words", status().contains("different"), status())
	ui = main._online["ui"]
	await fill(url, "x y", "robot@example.com", "secret-one", "secret-one")
	await click(ui["go"])
	check("a bad account name is refused", status().contains("3 to 20"), status())
	ui = main._online["ui"]
	await fill(url, account, "robot@example.com", "secret-one", "secret-one")
	# This account must confirm its email (SERVER 13.12): the screen, a new code, a wrong code, the right one.
	game.net.confirm_required = true
	var mails: int = mail.sent.size()
	await click(ui["go"])
	check("a new account is sent to the confirm screen", await wait_for(func(): return main._online.get("step") == "confirm"), str(main._online.get("step")) + " " + status())
	game.net.confirm_required = false
	ui = main._online["ui"]
	check("the screen says where the code went, masked", find_labels("We sent a code to ro***@example.com").size() == 1)
	check("it has a code field, send it again and back", ui["code"] != null and ui["again"] != null and ui["back"] != null)
	check("a code was mailed to the address", mail.sent.size() == mails + 1 and mail.sent[-1]["to"] == "robot@example.com")
	var first_code: String = mail.last_code()
	await click(ui["again"])
	check("send it again mails a new code", await wait_for(func(): return mail.sent.size() == mails + 2) and mail.last_code() != "", str(mail.sent.size()))
	await frames(10)
	ui = main._online["ui"]
	ui["code"].text = "AAAA-AAAA-AAAA"
	await click(ui["go"])
	check("a wrong code is refused in plain words", await wait_for(func(): return status().contains("wrong or has run out")), status())
	ui = main._online["ui"]
	ui["code"].text = mail.last_code()
	await click(ui["go"])
	check("the right code logs in and the character list shows", await wait_for(func(): return main._online.get("step") == "lobby"), str(main._online.get("step")) + " " + status())
	check("the list is empty", main._online["ui"]["rows"].is_empty())

	print("\n-- Character")
	await click(main._online["ui"]["new"])
	check("the creation screen is the game's own", main._creation != null)
	await click_text(main._creation, "Dwarf")
	await click_text(main._creation, "Hunter")
	await click_text(main._creation, "Thornhold")
	var edit: LineEdit = find_nodes(main._creation, "LineEdit")[0]
	edit.text = "Roby"
	edit.text_changed.emit("Roby")
	await frames(2)
	await click_text(main._creation, "Back")
	check("Back returns to the character list", await wait_for(func(): return main._online.get("step") == "lobby") and main._creation == null)
	await click(main._online["ui"]["new"])
	await click_text(main._creation, "Hunter")
	await click_text(main._creation, "Thornhold")
	edit = find_nodes(main._creation, "LineEdit")[0]
	edit.text = "Roby"
	edit.text_changed.emit("Roby")
	await frames(2)
	await click_text(main._creation, "Create")
	check("the character is made", await wait_for(func(): return main._online.get("step") == "lobby" and main._online["ui"]["rows"].size() == 1), status())
	check("the list names it", main._online["ui"]["rows"][0]["name"] == "Roby")
	# A name is taken whatever its case: the form returns with the reason and the name.
	await click(main._online["ui"]["new"])
	await click_text(main._creation, "Hunter")
	await click_text(main._creation, "Thornhold")
	edit = find_nodes(main._creation, "LineEdit")[0]
	edit.text = "ROBY"
	edit.text_changed.emit("ROBY")
	await frames(2)
	await click_text(main._creation, "Create")
	check("a taken name brings the form back", await wait_for(func(): return main._online.get("step") == "creating" and main._creation != null and not main._creation.is_queued_for_deletion(), 300))
	var said: bool = false
	for l in find_nodes(main._creation, "Label"):
		said = said or str(l.text).contains("That name is taken")
	check("it says the name is taken", said)
	check("and keeps the name in the field", find_nodes(main._creation, "LineEdit")[0].text == "ROBY")
	await click_text(main._creation, "Back")
	check("Back returns to the list, still one character", await wait_for(func(): return main._online.get("step") == "lobby") and main._online["ui"]["rows"].size() == 1)

	print("\n-- In the world")
	await click(main._online["ui"]["rows"][0]["enter"])
	check("the character enters the world", await wait_for(func(): return main.link != null and main.snap != null, 600))
	check("it is Roby, a hunter, in Thornhold", main.snap.me.display_name == "Roby" and main.snap.me.class_id == "hunter" and main.snap.me.zone == "thornhold", main.snap.me.zone if main.snap != null else "")
	await frames(30)
	var start: Vector2i = main.snap.me.pos
	var moved := Vector2i(-1, -1)
	for dir_try in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		for i in range(8):
			main.link.move(dir_try)
			await frames(4)
		if main.snap.me.pos != start:
			break
	check("a walk is seen back from the server", main.snap.me.pos != start, str(start))
	check("the v2 body section is %s" % ("on" if wire2 else "off"), main.link != null and main.link.get("wire2") == wire2, str(main.link.get("wire2")))
	await frames(40)
	await confirm_section(url)
	await chat_section(url)
	await frames(40)
	await interest_section()
	if crowd:
		await crowd_section()
	await frames(10)
	var there: Vector2i = main.snap.me.pos
	var zone: String = main.snap.me.zone

	print("\n-- Log out and in")
	await tap(KEY_F9)
	check("F9 logs out to the character list", await wait_for(func(): return main._online.get("step") == "lobby" and main.link == null), str(main._online.get("step")))
	check("the character is saved in the list", main._online["ui"]["rows"].size() == 1)
	await frames(4)
	var listed: Array = main._online["panel"].find_children("*", "Label", true, false).filter(func(l): return "level 1 Hunter" in l.text)
	check("the list says the area's name (Thornhold), not its id", listed.size() == 1 and listed[0].text.ends_with("in Thornhold"), listed[0].text if listed.size() > 0 else "no row")
	var backs: Array = main._layer.get_children().filter(func(c): return c.name == "Backdrop" and not c.is_queued_for_deletion())
	check("logged out: a backdrop, not the live map, is behind the character list", backs.size() == 1)
	check("and the side panel, the hud and the quick slots are hidden", not main._side.visible and not main._hud.visible and not main._hot_row.visible and not main._top.visible)
	var painted: bool = false
	for at in [Vector2i(20, 640), Vector2i(60, 640), Vector2i(545, 270)]:
		var px: Color = (root.get_texture().get_image()).get_pixelv(at)
		painted = painted or px.v > 0.3
	check("no chip or name of the live map is drawn over the backdrop", not painted)
	var seen: Image = root.get_texture().get_image()
	var corner: Color = seen.get_pixel(12, seen.get_height() / 2)
	check("the screen edge is the dark backdrop colour", corner.is_equal_approx(Color(0.055, 0.05, 0.08)) or corner.v < 0.2, str(corner))
	if OS.get_environment("CHAT_SHOT") != "":
		seen.save_png(OS.get_environment("CHAT_SHOT").replace("chat.png", "logged_out.png"))
	await click(main._online["ui"]["logout"])
	check("Log out returns to the login form", main._online.get("step") == "form")
	# The server is full (SCALE 18.6): a bot is first in line, the game second.
	var was_max: int = game.net.max_connections
	game.net.max_connections = 0
	var waiter = NetLink.new()
	waiter.connect_to("ws://" + url)
	check("a first client waits in line", await wait_for(func(): waiter.pump(); return waiter.queue_ahead == 0))
	await fill(url, account, "", "wrong-one", "")
	await click(main._online["ui"]["go"])
	check("the login screen says the game is waiting, with its place", await wait_for(func(): waiter.pump(); return status() == "Waiting for a place: 1 ahead"), status())
	check("it is still connecting, not failed", main._online.get("step") == "connecting")
	game.net.max_connections = game.net.conns.size() + 1
	check("the number falls on the screen as the line moves", await wait_for(func(): waiter.pump(); return status() == "Waiting for a place: 0 ahead"), status())
	waiter.close()
	check("when a place opens the sign-in goes on by itself (a wrong password is said plainly)", await wait_for(func(): return main._online.get("step") == "form" and status().contains("Wrong")), status())
	game.net.max_connections = was_max
	await fill(url, account, "", "wrong-one", "")
	await click(main._online["ui"]["go"])
	check("a wrong password is said plainly", await wait_for(func(): return main._online.get("step") == "form" and status().contains("Wrong")), status())
	await click(main._online["ui"]["forgot"])
	check("\"Forgot your password?\" opens the reset screen", main._online.get("step") == "reset")
	ui = main._online["ui"]
	ui["server"].text = url
	ui["account"].text = account
	await click(ui["send"])
	check("a code is asked for and the answer does not give the account away", await wait_for(func(): return status().contains("If that account")), status())
	check("the mail went to the account's address", mail.sent.size() == 1 and mail.sent[0]["to"] == "robot@example.com")
	ui = main._online["ui"]
	ui["server"].text = url
	ui["account"].text = account
	ui["code"].text = mail.last_code()
	ui["password"].text = "secret-three"
	ui["again"].text = "secret-different"
	await click(ui["go"])
	check("two different new passwords are refused", status().contains("different"), status())
	ui["password"].text = "secret-three"
	ui["again"].text = "secret-three"
	await click(ui["go"])
	check("the code and the new password change it and the login form returns", await wait_for(func(): return main._online.get("step") == "form" and status().contains("changed")), status())
	await fill(url, account, "", "secret-one", "")
	await click(main._online["ui"]["go"])
	check("the old password no longer works", await wait_for(func(): return main._online.get("step") == "form" and status().contains("Wrong")), status())
	await fill(url, account, "", "secret-three", "")
	await click(main._online["ui"]["go"])
	check("the new password logs in", await wait_for(func(): return main._online.get("step") == "lobby"), status())
	await click(main._online["ui"]["rows"][0]["enter"])
	check("the character enters again", await wait_for(func(): return main.link != null and main.snap != null, 600))
	await frames(20)
	check("it is where it was", main.snap.me.pos == there and main.snap.me.zone == zone, "%s %s, was %s %s" % [main.snap.me.zone, main.snap.me.pos, zone, there])

	print("\n-- A dropped link")
	main.link.close()
	check("the game says it is reconnecting", await wait_for(func(): return main._online.get("step") == "reconnecting", 60) and main._online["ui"].has("reconnecting"))
	check("and is back in the world", await wait_real(func(): return main._online.get("step") == "playing" and main.link != null, 60.0), str(main._online.get("step")))
	await frames(20)
	check("at the same place", main.snap.me.pos == there and main.snap.me.zone == zone and main.snap.me.display_name == "Roby")

	print("\n-- The server goes away")
	game.shutdown()
	check("the game gives up after a few tries and shows the login form", await wait_real(func(): return main._online.get("step") == "form", 90.0), str(main._online.get("step")))
	check("with a message", status().contains("Lost the connection"), status())

	await finish()


## A body far away leaves the view and comes back cleanly (SCALE 13): with
## the interest box on the server stops sending it and the client neither
## crashes nor keeps a stale copy;
## coming back, it is there once, with the same id. With the box off it is
## in view all the time.
func interest_section() -> void:
	print("\n-- A far body leaves and comes back (interest %s)" % ("on" if interest else "off"))
	var w = game.world
	var zone: String = main.snap.me.zone
	var me: Vector2i = main.snap.me.pos
	var z: Dictionary = w.zones[zone]
	# A free tile well outside the box (24 x 18 half-size) in the same zone.
	var far := Vector2i(-1, -1)
	for y in range(0, 300):
		for x in range(0, 300):
			var p := Vector2i(x, y)
			if (absi(p.x - me.x) > 30 or absi(p.y - me.y) > 24) and not z["map"].is_blocked(p) and not z["occupancy"].has(p):
				far = p
				break
		if far.x >= 0:
			break
	check("the zone has room far from the player", far.x >= 0, str(me))
	if far.x < 0:
		return
	w._use_zone(zone)
	var near: Vector2i = w._free_near(me + Vector2i(3, 0))
	var npc = w.spawn_npc("merchant", near)
	var id: int = npc.id
	check("a body beside the player is in view", await wait_for(func(): return main.snap.bodies.has(id), 240))
	await frames(10)
	check("the map screen remembers it", main.npc_memory.of(zone).has(id))
	w._use_zone(zone)
	w.move_to_zone(npc, zone, far)
	var gone: bool = await wait_for(func(): return not main.snap.bodies.has(id), 240)
	check("far away it leaves the view" if interest else "far away it is still sent (the box is off)", gone == interest)
	await frames(20)
	# It vanished from inside the box (a jump, not a walk), so the map
	# forgets it rather than keeping a place it no longer is at.
	check("the game runs on and the map keeps no stale place for it", main.snap != null and (not interest or not main.npc_memory.of(zone).has(id)))
	w._use_zone(zone)
	var back: Vector2i = w._free_near(main.snap.me.pos + Vector2i(2, 0))
	w.move_to_zone(npc, zone, back)
	check("coming back it is in view again", await wait_for(func(): return main.snap.bodies.has(id), 240))
	await frames(10)
	var same: int = 0
	for bid in main.snap.bodies:
		if main.snap.bodies[bid].template == "merchant" and main.snap.bodies[bid].pos == main.snap.bodies[id].pos:
			same += 1
	check("once, with the same id", main.snap.bodies.has(id) and same == 1, "%d merchants" % same)
	check("and the map has it at its new place", main.npc_memory.of(zone).has(id) and main.npc_memory.of(zone)[id]["pos"] == main.snap.bodies[id].pos)


## A crowd of walkers round the character, and how smoothly the far ones are
## drawn (SCALE 18.3: with the send budget on, far bodies that only walk are
## sent every 2nd or 4th send). Run with ONLINE_CROWD=1 (and ONLINE_BUDGET=1).
## The measure: for each far walker, how evenly the drawn position moves from
## frame to frame while it walks (the spread of its per-frame step over its
## mean: 0 is a glide, 1 and up is stop and go).
func crowd_section() -> void:
	print("\n-- A crowd (budget %s)" % ("on" if budget else "off"))
	var w = game.world
	var zone: String = main.snap.me.zone
	var me: Vector2i = main.snap.me.pos
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var put := 0
	for tries in range(4000):
		if put >= 60:
			break
		var at := me + Vector2i(rng.randi_range(-22, 22), rng.randi_range(-16, 16))
		var d: int = maxi(absi(at.x - me.x), absi(at.y - me.y))
		if d < 8 or not w.zones[zone]["map"].in_bounds(at) or w.zones[zone]["map"].is_blocked(at) or w.occupancy.has(at):
			continue
		var spec: Dictionary = Adventurers.describe(rng, Vector2i(1, 5), w.zones[zone]["map"].landmass)
		w.spawn_adventurer(spec, at)
		put += 1
	check("a crowd is put round the character", put >= 40, str(put))
	await frames(120)
	var series := {}
	var frames_n := 0
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 8000:
		await process_frame
		frames_n += 1
		var m: Vector2i = main.snap.me.pos
		for id in main.snap.bodies:
			var e = main.snap.bodies[id]
			if id == main.snap.me.id or maxi(absi(e.pos.x - m.x), absi(e.pos.y - m.y)) <= 12:
				continue
			if not series.has(id):
				series[id] = []
			# A body that came in from within 12 tiles (or whose frames were skipped) starts a new run.
			if not series[id].is_empty() and series[id][-1][1] != frames_n - 1:
				series[id].clear()
			series[id].append([main._visual_pos(e), frames_n, Time.get_ticks_msec()])
	if OS.get_environment("CROWD_TRACE") != "":
		# The far walker that went farthest: its drawn position every frame (a distance along its path
		# in pixels), for tools/crowd_chart.py. Frames are 1/140 s here: the time column is in ms.
		var best_id := -1
		var best := 0.0
		for id in series:
			var pts: Array = series[id]
			var path := 0.0
			for i in range(1, pts.size()):
				path += pts[i][0].distance_to(pts[i - 1][0])
			if pts.size() >= 200 and path > best:
				best = path
				best_id = id
		if best_id >= 0:
			var pts: Array = series[best_id]
			var dist := 0.0
			var out := PackedStringArray()
			var t0: int = pts[0][2]
			for i in range(pts.size()):
				if i > 0:
					dist += pts[i][0].distance_to(pts[i - 1][0])
				out.append("%d:%.1f" % [int(pts[i][2]) - t0, dist])
			print("TRACE ", " ".join(out))
	var walkers := 0
	var cv_sum := 0.0
	var stall_sum := 0.0
	for id in series:
		var pts: Array = series[id]
		if pts.size() < 200:
			continue
		var steps: Array = []
		for i in range(1, pts.size()):
			steps.append(pts[i][0].distance_to(pts[i - 1][0]))
		var total := 0.0
		for st in steps:
			total += st
		if total < 3.0 * main.TILE:
			continue
		# Only the frames in which it moved: a glide has about the same step in each.
		var run: Array = steps.filter(func(st): return st > 0.01)
		if run.size() < 20:
			continue
		var mean := 0.0
		for st in run:
			mean += st
		mean /= run.size()
		var var_sum := 0.0
		var big := 0
		for st in run:
			var_sum += (st - mean) * (st - mean)
			if st > 2.5 * mean:
				big += 1
		walkers += 1
		cv_sum += sqrt(var_sum / run.size()) / maxf(mean, 0.001)
		stall_sum += float(big) / run.size()
	check("far walkers were seen", walkers >= 5, str(walkers))
	if walkers > 0:
		print("   far walkers %d: step spread %.2f over the frames it moves (0 a glide, 1+ stop and go), frames with a jump over 2.5 times the mean step %.1f%%, held back by the budget: %d" % [walkers, cv_sum / walkers, 100.0 * stall_sum / walkers, game.net.prof_held])


## Chat between two players: a second client, "Botty", in the same city.
## The email confirmation path (SERVER 13.12), with a bot of its own: the server asks for it for this one account only.
func confirm_section(url: String) -> void:
	print("\n-- Email confirmation")
	var conf = NetLink.new()
	conf.want_wire2 = wire2
	conf.connect_to("ws://" + url)
	check("a bot connects", await wait_for(func(): conf.pump(); return conf.phase == "auth"))
	game.net.confirm_required = true
	var before: int = mail.sent.size()
	var acct := "confy%d" % (randi() % 100000)
	conf.register(acct, "secret-conf-1", "confy@example.com")
	check("registering says a code was mailed", await wait_for(func(): conf.pump(); return not conf.result.is_empty()) and conf.result.get("confirm", false) == true)
	game.net.confirm_required = false
	check("the code is in the mail to the address", mail.sent.size() == before + 1 and mail.sent[-1]["to"] == "confy@example.com" and mail.last_code().length() == 14)
	var first: String = mail.last_code()
	conf.login(acct, "secret-conf-1")
	await wait_for(func(): conf.pump(); return not conf.result.is_empty())
	check("a login before confirming is told so, with no session", conf.result.get("code", "") == "unconfirmed" and conf.phase == "auth", str(conf.result))
	conf.confirm_account(acct, "AAAA-AAAA-AAAA")
	await wait_for(func(): conf.pump(); return not conf.result.is_empty())
	check("a wrong code is refused in plain words", not conf.result.get("ok", true) and str(conf.result.get("error", "")).contains("wrong or has run out"), str(conf.result))
	conf.confirm_account(acct, first)
	check("the right code confirms and logs in", await wait_for(func(): conf.pump(); return conf.phase == "lobby"), str(conf.result))
	conf.close()
	mail.sent.clear()


func chat_section(url: String) -> void:
	print("\n-- Chat")
	bot = NetLink.new()
	bot.want_wire2 = wire2
	var acct := "botacct%d" % (randi() % 100000)
	bot.connect_to("ws://" + url)
	check("a second player connects", await wait_for(func(): return bot.phase == "auth"))
	bot.register(acct, "secret-bot-1", "bot2@example.com")
	await wait_for(func(): return not bot.result.is_empty())
	bot.login(acct, "secret-bot-1")
	check("it logs in", await wait_for(func(): return bot.phase == "lobby"))
	bot.create_character({"name": "Botty", "class_id": "hunter", "race_id": "dwarf", "gender": "male", "head": 0, "side": "concord", "city": "thornhold"})
	await wait_for(func(): return not bot.result.is_empty())
	bot.enter(bot.result.get("id", ""))
	check("Botty enters the world", await wait_for(func(): return bot.phase == "playing" and bot.snapshot() != null, 900))
	check("in the same zone as Roby", bot.snapshot().me.zone == main.snap.me.zone, bot.snapshot().me.zone)
	var heard: Array = []
	var drain := func() -> void:
		heard.append_array(bot.take_events().filter(func(ev): return ev["type"] == "chat"))
	bot.chat("zone", "", "hello Roby")
	check("Roby's console shows Botty's line", await wait_for(func(): return main._log.any(func(l): return str(l).contains("Botty") and str(l).contains("hello Roby"))), str(main._log.slice(-3)))
	await tap(KEY_ENTER)
	check("the chat key opens the chat line", main._chat_edit.visible)
	main._chat_edit.text = "/z hello Botty"
	main._chat_edit.text_submitted.emit("/z hello Botty")
	check("sending closes it", not main._chat_edit.visible)
	check("Botty hears Roby by name", await wait_for(func():
		drain.call()
		return heard.any(func(ev): return ev["from"] == "Roby" and ev["text"] == "hello Botty" and ev["channel"] == "zone")))
	bot.chat("whisper", "roby", "psst")
	check("a whisper reaches Roby, marked as one", await wait_for(func(): return main._log.any(func(l): return str(l) == "Botty whispers: psst")))
	await tap(KEY_ENTER)
	main._chat_edit.text_submitted.emit("/r on my way")
	heard.clear()
	check("/r answers the whisper, to Botty only", await wait_for(func():
		drain.call()
		return heard.any(func(ev): return ev["channel"] == "whisper" and ev["from"] == "Roby" and ev["text"] == "on my way")))
	# Friends: the window, a request, the answer.
	await tap(KEY_V)
	check("V opens the friends window", main._friends["panel"].visible)
	main._friends["name"].text = "Botty"
	main.link.social_op("friend_add", "Botty")
	check("Botty is told of the request", await wait_for(func(): return bot.social_state.get("incoming", []) == ["Roby"]))
	bot.social_op("friend_accept", "Roby")
	check("Roby's window lists Botty as a friend, online", await wait_for(func(): return main.link.social_state.get("friends", []).size() == 1 and main.link.social_state["friends"][0]["online"]))
	check("with a Whisper button", find_nodes(main._friends["rows"], "Button").any(func(b): return b.text == "Whisper"))
	if OS.get_environment("CHAT_SHOT") != "":
		await frames(8)
		root.get_texture().get_image().save_png(OS.get_environment("CHAT_SHOT").replace("chat.png", "friends.png"))
	await tap(KEY_ESCAPE)
	check("Esc closes the friends window", not main._friends["panel"].visible)
	await tap(KEY_ENTER)
	main._chat_edit.text_submitted.emit("/report Botty being rude")
	check("/report files a report with the server", await wait_for(func(): return game.net.reports.list.size() == 1 and game.net.reports.list[0]["target"] == "Botty" and game.net.reports.list[0]["reason"] == "being rude"))
	check("and the player is thanked", await wait_for(func(): return main._log.any(func(l): return str(l).contains("report about Botty was sent"))))
	if OS.get_environment("CHAT_SHOT") != "":
		main._chat_edit.text = "/w Botty one more thing"
		main._chat_edit.visible = true
		await frames(6)
		root.get_texture().get_image().save_png(OS.get_environment("CHAT_SHOT"))
		main._chat_close()
	await trade_section()
	bot.close()
	bot = null


## Roby and Botty trade: the key, the invitation, an offer from each side by
## the window's own buttons, the settle wait, both confirm, the swap.
func trade_section() -> void:
	print("\n-- Trading")
	var net = game.net
	var roby = main.snap.me
	var roby_body = net.world.players[roby.id]
	var botty_body = null
	for id in net.world.players:
		if net.world.players[id].display_name == "Botty":
			botty_body = net.world.players[id]
	check("Botty is in the world", botty_body != null)
	if botty_body == null:
		return
	botty_body.pos = roby_body.pos + Vector2i(1, 0)
	botty_body.last_fight = -100000
	roby_body.last_fight = -100000
	roby_body.inventory = {"red_potion": 3}
	roby_body.gold = 10
	botty_body.inventory = {"scroll_mend": 1}
	botty_body.gold = 50
	await frames(10)
	check("the server says trading is there", main.link.trade)
	await tap(KEY_X)
	check("X opens the trade window", main._ptrade["panel"].visible)
	check("it lists Botty as someone close", await wait_for(func(): return find_nodes(main._ptrade["body"], "Button").any(func(b): return b.text == "Ask to trade")))
	await click_text(main._ptrade["body"], "Ask to trade")
	check("Botty is asked", await wait_for(func(): return bot.trade_state.get("state", "") == "asking" and bot.trade_state.get("incoming", false)))
	check("Roby's window waits for the answer", await wait_for(func(): return main._ptrade["mode"] == "asking"))
	bot.trade_op("accept")
	check("the window opens for both", await wait_for(func(): return main._ptrade["mode"] == "open" and bot.trade_state.get("state", "") == "open"))
	await click_text(main._ptrade["body"], "+1")
	check("a click on +1 offers one potion", await wait_for(func(): return bot.trade_state.get("theirs", {}).get("items", {}) == {"red_potion": 1}))
	bot.trade_op("offer", {"items": {"scroll_mend": 1}, "gold": 20})
	check("Roby's window shows Botty's offer", await wait_for(func(): return main.link.trade_state.get("theirs", {}).get("gold", 0) == 20))
	await frames(8)
	if OS.get_environment("CHAT_SHOT") != "":
		root.get_texture().get_image().save_png(OS.get_environment("CHAT_SHOT").replace("chat.png", "trade.png"))
	check("Confirm is greyed while the offer settles", main._ptrade["confirm"] != null and main._ptrade["confirm"].disabled)
	check("and works after about two seconds", await wait_real(func(): return main._ptrade["confirm"] != null and not main._ptrade["confirm"].disabled, 4.0))
	await click_text(main._ptrade["buttons"], "Confirm")
	check("Roby's confirm is seen by Botty", await wait_for(func(): return bot.trade_state.get("their_ok", false)))
	bot.trade_op("confirm", {"rev": bot.trade_state["rev"]})
	check("the trade goes through", await wait_for(func(): return roby_body.inventory == {"red_potion": 2, "scroll_mend": 1} and botty_body.inventory == {"red_potion": 1}))
	check("gold moved too", roby_body.gold == 30 and botty_body.gold == 30, "%d, %d" % [roby_body.gold, botty_body.gold])
	check("the window closed and the console says so", await wait_for(func(): return not main._ptrade["panel"].visible and main._log.any(func(l): return str(l).contains("Trade complete"))))
	check("the trade is in the server's log", net.trade.lines.size() == 1 and net.trade.lines[0].contains("Roby") and net.trade.lines[0].contains("Botty"), str(net.trade.lines))


func finish() -> void:
	print("\n%d checks passed, %d failed." % [passed, failed])
	_remove_dir(dir)
	await frames(5)
	main._sound.stop_all()
	await frames(20)
	quit(1 if failed > 0 else 0)


# --- helpers ------------------------------------------------------------------

func _process(delta: float) -> bool:
	if _started > 0 and Time.get_ticks_msec() - _started > int(TIME_LIMIT * 1000.0):
		failed += 1
		print("   FAIL  the robot timed out after %d s; the last check was: %s" % [int(TIME_LIMIT), _last_check])
		print("\n%d checks passed, %d failed." % [passed, failed])
		_remove_dir(dir)
		quit(1)
		return true
	if game != null and game.started:
		game.process(delta)
	if bot != null:
		bot.advance(delta)
	return false


func check(what: String, ok: bool, detail: String = "") -> void:
	_last_check = what
	if ok:
		passed += 1
		print("   ok    %s" % what)
	else:
		failed += 1
		print("   FAIL  %s%s" % [what, ("  [" + detail + "]") if detail != "" else ""])


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func wait_for(cond: Callable, max_frames: int = 600) -> bool:
	for i in range(max_frames):
		if cond.call():
			return true
		await process_frame
	return cond.call()


## Like wait_for, but for the game's own timers (retries, timeouts), which
## run in seconds: frames come at 60 or 2000 a second, so a frame count would
## make the check depend on the machine.
func wait_real(cond: Callable, seconds: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0):
		if cond.call():
			return true
		await process_frame
	return cond.call()


func status() -> String:
	var s = main._online.get("ui", {}).get("status")
	return s.text if s != null and is_instance_valid(s) else ""


func fill(url: String, name: String, email: String, password: String, again: String) -> void:
	var ui: Dictionary = main._online["ui"]
	ui["server"].text = url
	ui["account"].text = name
	ui["password"].text = password
	if ui["email"] != null:
		ui["email"].text = email
		ui["again"].text = again
	await frames(2)


func click(c: Control) -> void:
	await frames(2)
	var pos: Vector2 = c.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev, true)
	await frames(3)


func click_text(from: Node, prefix: String) -> void:
	for b in find_nodes(from, "Button"):
		if b.text.begins_with(prefix) and b.is_visible_in_tree() and not b.disabled:
			await click(b)
			return
	print("   note  no button \"%s\"" % prefix)


func tap(code: int) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		root.push_input(ev, true)
		await frames(3)


func find_nodes(from: Node, type_name: String) -> Array:
	var found: Array = []
	for child in from.get_children():
		if child.is_class(type_name):
			found.append(child)
		found.append_array(find_nodes(child, type_name))
	return found


func find_labels(prefix: String) -> Array:
	var panel = main._online.get("panel")
	if panel == null:
		return []
	return find_nodes(panel, "Label").filter(func(l): return l.text.begins_with(prefix))


func _remove_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_remove_dir(path + "/" + sub)
		d.remove(sub)
	DirAccess.remove_absolute(path)
