extends RefCounted
## The headless game server (docs/SERVER.md section 11, SV6): the world on
## its own clock, the network, the accounts, the saves, the log and the
## admin commands, put together. `server/main.gd` runs it under
## `godot --headless`; tests drive `process(delta)` by hand.
##
## The clock lives here, not in the world: `process(delta)` runs the ticks the
## time since the last call makes (20 a second), at most MAX_CATCHUP in one
## call. After a pause longer than that the rest is dropped and logged, so a
## stall is never answered by a burst.

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Accounts = preload("res://server/accounts.gd")
const Social = preload("res://server/social.gd")
const Penalties = preload("res://server/penalties.gd")
const Reports = preload("res://server/reports.gd")
const NetServer = preload("res://server/net_server.gd")
const ServerLog = preload("res://server/server_log.gd")
const Bans = preload("res://server/bans.gd")
const HttpMailer = preload("res://server/http_mailer.gd")
const WorldStore = preload("res://server/world_store.gd")
const Metrics = preload("res://server/metrics.gd")
const Admin = preload("res://server/admin.gd")
const Password = preload("res://server/password.gd")
const Versions = preload("res://sim/link/versions.gd")
const Wire = preload("res://sim/link/wire.gd")

const WORLD_SEED := 20261130
const MAP_DIR := "res://maps/"
const MAX_CATCHUP := 5
## A tick longer than this is worth a warning line (the budget is 50 ms).
const WARN_TICK_MS := 40.0
## A line of timing every this many ticks (20 seconds).
const STATS_TICKS := 400
## The world is written every this many ticks (5 minutes), changed zones only.
const WORLD_SAVE_TICKS := 6000
## The world save's copy in pieces (SCALE 18.11): more than this many changed zones are copied `PIECE_ZONES` a tick instead of
## all in one (a zone is 0.3 to 0.4 ms), so no tick carries the whole copy. A body that moves between zones meanwhile makes the
## pieces disagree: the copy is dropped and made again, and after `PIECE_TRIES` such tries it is made at once, as before.
const PIECE_MIN := 12
const PIECE_ZONES := 8
const PIECE_TRIES := 3

var config := {}
var log
var accounts
var world
var net
var admin
var data_dir := ""
var stopping := false
var started := false
var ticks_run := 0
var skipped := 0
## The load line (SERVER 13.13): CPU and rates read at the end of each window, the window's tick times.
var metrics = Metrics.new()
var _window := PackedFloat32Array()
var slowest_ms := 0.0
## Ticks over WARN_TICK_MS (or `warn_tick_ms` in the config), and the last one.
var long_ticks := 0
var last_long_tick := -100000
var last_long_ms := 0.0
var warn_ms := WARN_TICK_MS
## `status` raises its alert when a long tick or a drop came this recently.
const ALERT_TICKS := 1200
var _last_drop_tick := -100000
var saves := 0

## Tick durations (ms) since the last `stats reset`, at most STATS_KEEP of them
## (about 33 minutes): what the `stats` command reads.
const STATS_KEEP := 40000
var _tick_ms := PackedFloat32Array()
var _stats_bytes := 0
var _stats_packets := 0

var _acc := 0.0
var _stop_check := 0.0
## Unconfirmed accounts older than this are deleted (SERVER 13.12); checked every hour of real time.
const UNCONFIRMED_DAYS := 7
var _purge_wait := 5.0
var _stat_n := 0
var _stat_sum := 0.0
var _stat_max := 0.0
var _last_world_save := 0
var _save_thread: Thread = null
var _saved_full := false
## The copy in pieces under way (World.save_zone_names / save_one_zone / save_head), or {}.
var _pieces := {}
var _piece_tries := 0
## Counters for stats: copies finished in pieces, dropped because a body moved, and the most zones a tick copied.
var piece_saves := 0
var piece_drops := 0


## `cfg`: data (folder for everything), port, admin_port (-1: any free port,
## 0 or missing: none), autosave_ticks, hash_rounds, world (a ready World, for
## tests), quiet (no log lines on stdout), log_bytes.
func start(cfg: Dictionary) -> bool:
	config = cfg
	warn_ms = float(cfg.get("warn_tick_ms", WARN_TICK_MS))
	data_dir = str(cfg.get("data", "user://server")).trim_suffix("/")
	log = ServerLog.new(data_dir + "/logs", int(cfg.get("log_bytes", 1024 * 1024)))
	log.echo = not bool(cfg.get("quiet", false))
	log.info("starting: data %s" % data_dir)
	# The native snapshot builder (SCALE 18.7e): off unless asked for; asked for without the native library it is refused, not ignored.
	if bool(cfg.get("native_snap", false)):
		if OS.get_environment("ARGENTAO_NATIVE") == "0" or not ClassDB.class_exists("ArgentaoSnapshot"):
			log.error("--native-snap: the native library is not loaded (tools/build_native.sh), so the native snapshot builder cannot be used; not starting")
			return false
		log.info("native snapshot builder: loaded (ArgentaoSnapshot). It builds from the C++ world's rows, which are live from E9; until then the GDScript builder sends")
	accounts = Accounts.new(data_dir + "/accounts_data", int(cfg.get("hash_rounds", 200000)))
	world = cfg.get("world")
	if world == null:
		world = _boot_world()
	if world == null:
		log.error("the world could not be made")
		return false
	world.profile = bool(cfg.get("profile", false))
	if WorldStore.exists(data_dir + "/world"):
		var state: Dictionary = WorldStore.load_all(data_dir + "/world")
		if world.load_world_state(state):
			log.info("world loaded: tick %d, %d zones" % [world.tick, world.zones.size()])
			_saved_full = true
		else:
			log.error("the saved world could not be read; starting a new one")
	net = NetServer.new(world, accounts, int(cfg.get("autosave_ticks", 1200)))
	if cfg.get("mailer") != null:
		net.mailer = cfg["mailer"]
	net.log_to = func(level: String, text: String) -> void:
		if level == "warn":
			log.warn(text)
		else:
			log.info(text)
	if cfg.get("mailer") == null:
		# The owner's mail settings, if there are any (server/http_mailer.gd).
		var why: Array = []
		var real = HttpMailer.from_file(data_dir + "/mail.json", why)
		if real != null:
			net.mailer = real
		elif not why.is_empty():
			log.error("mail settings not used: %s" % why[0])
	net.mailer.log_to = net.log_to
	net.send_every = maxi(1, int(cfg.get("send_every", 2)))
	net.confirm_required = cfg.get("confirm", false) == true
	if net.confirm_required and net.mailer.describe() == "no mail service":
		log.warn("new accounts must confirm their email address but there is no mail service: nobody can confirm. Set up mail.json (docs/DEPLOY.md) or start with --no-confirm")
	if bool(cfg.get("native_snap", false)):
		net.native_snap = ClassDB.instantiate("ArgentaoSnapshot")
	if cfg.has("wire2"):
		net.wire2_allowed = cfg["wire2"] == true
	if int(cfg.get("hash_jobs", 0)) > 0:
		net.hash_jobs = int(cfg["hash_jobs"])
	if int(cfg.get("hash_waiting", 0)) > 0:
		net.hash_waiting = int(cfg["hash_waiting"])
	if int(cfg.get("max_connections", 0)) > 0:
		net.max_connections = int(cfg["max_connections"])
	# The per-viewer send budget (SCALE 18.3): on (the Client line judged far walkers: jitter 0.52 against 0.23 without it); `budget: false` restores the old behaviour.
	if bool(cfg.get("budget", true)):
		net.budget = net.SendBudget.settings(cfg.get("budget_settings", {}))
	if bool(cfg.get("interest", true)):
		net.interest_in = Vector2i(20, 15)
		net.interest_out = Vector2i(24, 18)
		world.event_reach = net.interest_out
	# The overload controller (SCALE 18.12): off unless asked for (--ladder).
	if bool(cfg.get("ladder", false)):
		net.ladder = net.Ladder.new()
	if int(cfg.get("create_max", 0)) > 0:
		net.limits.create_max = int(cfg["create_max"])
	net.bans = Bans.new(data_dir + "/bans.json")
	net.social = Social.new(data_dir + "/accounts_data/social")
	# Names are unique now; older files may hold twins: the later one gets a number.
	for fix in accounts.fix_duplicate_names():
		net.social.forget_character(fix["account"], fix["old"])
		log.warn("character name %s was taken twice: %s's is now %s" % [fix["old"], fix["account"], fix["new"]])
	net.penalties = Penalties.new(data_dir + "/penalties.json", data_dir + "/moderation.log")
	net.reports = Reports.new(data_dir + "/reports.json")
	net.trade.journal_path = data_dir + "/trade_pending.json"
	net.trade.log_path = data_dir + "/trades.log"
	if net.trade.recover():
		log.warn("a trade was in flight when the server stopped: both characters were written from the journal (see trades.log)")
	log.info("bans: %d on the list" % net.bans.count())
	log.info("mail: %s" % net.mailer.describe())
	log.info("email confirmation: %s (%d accounts waiting)" % ["required for new accounts" if net.confirm_required else "off", accounts.unconfirmed_count()])
	_set_versions(cfg)
	var listed: int = net.names.load_file("res://server/blocked_names.txt") + net.names.load_file(data_dir + "/blocked_names.txt")
	log.info("name filter: %d entries" % listed)
	var port: int = net.listen(int(cfg.get("port", 0)), str(cfg.get("address", "127.0.0.1")))
	if port < 0:
		log.error("cannot listen on port %s" % str(cfg.get("port", 0)))
		return false
	log.info("listening on %s:%d" % [str(cfg.get("address", "127.0.0.1")), port])
	if int(cfg.get("admin_port", 0)) != 0:
		admin = Admin.new(self)
		admin.token = str(cfg.get("admin_token", ""))
		if admin.token == "":
			admin.token = _admin_token(data_dir + "/admin_token")
		if admin.token == "":
			log.error("the admin token file could not be made or is readable by others: no admin channel")
			admin = null
	if admin != null:
		var ap: int = admin.listen(maxi(0, int(cfg["admin_port"])))
		if ap < 0:
			log.error("cannot listen for the admin on port %s" % str(cfg["admin_port"]))
			return false
		log.info("admin on 127.0.0.1:%d (this machine only)" % ap)
	_last_world_save = world.tick
	# A stop asked for before we were up is not for this run.
	DirAccess.remove_absolute(data_dir + "/STOP")
	started = true
	metrics.sample(net, skipped, long_ticks)
	return true


## The server's own numbers (res://version.json), and the oldest client it
## accepts: `<data>/min_version.json` ({"app": n, "pack": n}) first, else
## `min_app` and `min_pack` in its own version.json, else any; the config's
## `min_app`, `min_pack`, `app` and `pack` override (tests).
func _set_versions(cfg: Dictionary) -> void:
	var own: Dictionary = Versions.read()
	net.server_app = int(cfg.get("app", own["app"]))
	net.server_pack = int(cfg.get("pack", own["pack"]))
	var floor_app: int = int(own.get("min_app", 0))
	var floor_pack: int = int(own.get("min_pack", 0))
	var local: String = data_dir + "/min_version.json"
	if FileAccess.file_exists(local):
		var m: Dictionary = Versions.read(local)
		floor_app = int(m["app"])
		floor_pack = int(m["pack"])
	net.min_app = int(cfg.get("min_app", floor_app))
	net.min_pack = int(cfg.get("min_pack", floor_pack))
	log.info(Password.describe())
	log.info("versions: app %d, pack %d, wire %d; accepts app >= %d, pack >= %d" % [net.server_app, net.server_pack, Wire.VERSION, net.min_app, net.min_pack])


## The admin secret: read from `path`, made with a random one when missing.
## The file must be readable by its owner only (mode 0600); when it is not,
## the mode is set, and if that fails there is no admin channel ("" back).
func _admin_token(path: String) -> String:
	if not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			return ""
		f.close()
		FileAccess.set_unix_permissions(path, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		var g := FileAccess.open(path, FileAccess.WRITE)
		if g == null:
			return ""
		g.store_string(Crypto.new().generate_random_bytes(24).hex_encode() + "\n")
		g.close()
		log.info("admin token made in %s" % path)
	var mode: int = FileAccess.get_unix_permissions(path)
	if mode & 63 != 0:
		FileAccess.set_unix_permissions(path, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		if FileAccess.get_unix_permissions(path) & 63 != 0:
			return ""
		log.warn("admin token file had mode %o: set to 0600" % mode)
	return FileAccess.get_file_as_string(path).strip_edges()


## The world as a new game starts it, with no player (they come by their
## characters): every map, the people in them, the hour of this machine.
func _boot_world():
	var index = JSON.parse_string(FileAccess.get_file_as_string(MAP_DIR + "world.json"))
	if typeof(index) != TYPE_DICTIONARY:
		return null
	var first = MapLoader.load_file(MAP_DIR + str(index["start"]) + ".json")
	var w := World.new(int(config.get("seed", WORLD_SEED)), first)
	w.events_on = true
	w.far_events = false
	w.populate()
	for zone_name in index["maps"]:
		if zone_name != index["start"]:
			w.add_zone(MapLoader.load_file(MAP_DIR + str(zone_name) + ".json"))
	_set_clock(w)
	return w


func _set_clock(w) -> void:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	w.hour = float(now["hour"]) + float(now["minute"]) / 60.0
	w.weekend = int(now["weekday"]) == 0 or int(now["weekday"]) == 6


# --- the loop ---------------------------------------------------------------

## Runs the ticks `delta` seconds make (and reads the sockets once either way).
## Returns how many ticks ran.
func process(delta: float) -> int:
	if not started or stopping:
		return 0
	# The stop file: how a signal reaches the server (GDScript cannot trap
	# one). `tools/server_run.sh` makes it on SIGTERM and SIGINT; an operator
	# may `touch <data>/STOP`.
	_stop_check += delta
	if _stop_check >= 0.25:
		_stop_check = 0.0
		if FileAccess.file_exists(data_dir + "/STOP"):
			DirAccess.remove_absolute(data_dir + "/STOP")
			log.info("stop file found")
			stopping = true
			return 0
	_purge_wait -= delta
	if _purge_wait <= 0.0:
		_purge_wait = 3600.0
		purge_unconfirmed()
	_acc += delta
	var dt: float = 1.0 / World.TICKS_PER_SECOND
	var n := 0
	while _acc >= dt and n < MAX_CATCHUP:
		var t0: int = Time.get_ticks_usec()
		net.poll()
		net.step()
		var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		_time_tick(ms)
		_pieces_step()
		_acc -= dt
		n += 1
	if _acc >= dt:
		var lost: int = int(_acc / dt)
		skipped += lost
		log.warn("behind by %.2f s: ran %d ticks and dropped %d" % [_acc, n, lost])
		_last_drop_tick = world.tick
		_acc = fmod(_acc, dt)
	if n == 0:
		net.poll()
	if admin != null:
		admin.poll()
	_finish_save()
	if world.tick - _last_world_save >= WORLD_SAVE_TICKS and _pieces.is_empty():
		save_world(true)
	if world.tick % 1200 == 0 and n > 0:
		_set_clock(world)
	return n


## Deletes the accounts that never confirmed (SERVER 13.12), logging how many in
## the server log and the moderation log. Returns their names.
func purge_unconfirmed() -> Array:
	var now: int = int(Time.get_unix_time_from_system())
	var gone: Array = accounts.purge_unconfirmed(now, UNCONFIRMED_DAYS * 86400)
	if not gone.is_empty():
		log.info("%d unconfirmed accounts older than %d days deleted" % [gone.size(), UNCONFIRMED_DAYS])
		net.penalties.record(now, "purge: %d unconfirmed accounts older than %d days deleted (%s)" % [gone.size(), UNCONFIRMED_DAYS, ", ".join(gone)])
	return gone


## One line: the tick times since `stats reset` (p50, p99, max, in ms), what the
## server sent down since then, and its own memory. `tools/load_test.sh` reads it.
func stats_text() -> String:
	var n: int = _tick_ms.size()
	if n == 0:
		return "ticks 0"
	var sorted: PackedFloat32Array = _tick_ms.duplicate()
	sorted.sort()
	var over: int = 0
	for ms in _tick_ms:
		if ms > 50.0:
			over += 1
	return "ticks %d p50 %.2f p99 %.2f max %.2f over50 %d sent_bytes %d sent_packets %d playing %d connected %d mem_mb %.0f world_ms %.2f snap_ms %.2f intents_ms %.2f" % [n,
		sorted[n / 2], sorted[mini(n - 1, int(n * 0.99))], sorted[n - 1], over, net.sent_bytes - _stats_bytes, net.sent_packets - _stats_packets,
		world.players.size(), net.conns.size(), float(OS.get_static_memory_usage()) / 1048576.0,
		float(net.prof_world_us) / 1000.0 / n, float(net.prof_snap_us) / 1000.0 / n, float(net.prof_intents_us) / 1000.0 / n]


## Where a tick goes since `stats reset`, per tick in ms: the snapshot's parts
## (per tick, all players), and, when the server was started with --profile, the
## world's (creatures, adventurers, townsfolk, the rest of the step).
func prof_text() -> String:
	var n: int = maxi(1, _tick_ms.size())
	var snaps: int = maxi(1, net.prof_snaps)
	var out := "snapshots per tick: build %.2f state %.2f diff %.2f send %.2f history %.2f ms; %.1f players a tick, %.1f bodies in each, %.1f held back by the budget a tick" % [
		float(net.prof_build_us) / 1000.0 / n, float(net.prof_state_us) / 1000.0 / n, float(net.prof_diff_us) / 1000.0 / n,
		float(net.prof_send_us) / 1000.0 / n, float(net.prof_hist_us) / 1000.0 / n, float(net.prof_snaps) / n, float(net.prof_bodies) / snaps, float(net.prof_held) / n]
	if not world.profile:
		return out + "; world profile off (start with --profile)"
	var steps: int = maxi(1, int(world.prof.get("steps", 0)))
	var step_us: float = float(world.prof.get("step", 0)) / steps
	var named: float = 0.0
	out += "; world per tick (us, profiled): step %.0f" % step_us
	for k in ["creatures", "adventurers", "townsfolk"]:
		var v: float = float(world.prof.get(k, 0)) / steps
		named += v
		out += ", %s %.0f" % [k, v]
	out += ", rest %.0f (senses %.0f outline %.0f teams %.0f)" % [step_us - named, float(world.prof.get("senses", 0)) / steps,
		float(world.prof.get("outline", 0)) / steps, float(world.prof.get("teams", 0)) / steps]
	return out


func _time_tick(ms: float) -> void:
	ticks_run += 1
	if _tick_ms.size() < STATS_KEEP:
		_tick_ms.append(ms)
	_window.append(ms)
	_stat_n += 1
	_stat_sum += ms
	_stat_max = maxf(_stat_max, ms)
	slowest_ms = maxf(slowest_ms, ms)
	if ms > warn_ms:
		long_ticks += 1
		last_long_tick = world.tick
		last_long_ms = ms
		log.warn("tick %d took %.1f ms (the budget is 50)" % [world.tick, ms])
	if _stat_n >= STATS_TICKS:
		log.info("ticks %d: avg %.2f ms, max %.2f ms; %d playing, %d connected%s" % [_stat_n, _stat_sum / _stat_n, _stat_max, world.players.size(), net.conns.size(), (", %d waiting for a place" % net.waiting_room.size()) if not net.waiting_room.is_empty() else ""])
		metrics.sample(net, skipped, long_ticks)
		log.info("load: " + metrics.line(self, _window))
		_window = PackedFloat32Array()
		_stat_n = 0
		_stat_sum = 0.0
		_stat_max = 0.0


# --- saving -----------------------------------------------------------------

## Writes the world: the state is made now (on the tick's thread, a fraction
## of a second), the files are written by another thread. Zones that did not
## change are not written again. Returns false when a write is still going.
func save_world(spread: bool = false) -> bool:
	if _save_thread != null:
		if _save_thread.is_alive():
			return false
		_finish_save()
	if spread and _pieces.is_empty() and _piece_tries < PIECE_TRIES:
		var names: Array = world.save_zone_names(_saved_full)
		if names.size() > PIECE_MIN:
			_piece_tries += 1
			_pieces = {"names": names, "next": 0, "parts": {}, "moves": world.zone_moves, "t0": Time.get_ticks_usec(), "us": 0}
			return true
	_cancel_pieces()
	_piece_tries = 0
	var t0: int = Time.get_ticks_usec()
	var state: Dictionary = world.save_state(_saved_full)
	log.info("world save: %d zones made in %.0f ms" % [state["zones"].size(), float(Time.get_ticks_usec() - t0) / 1000.0])
	_save_thread = Thread.new()
	_save_thread.start(WorldStore.save.bind(data_dir + "/world", state))
	_last_world_save = world.tick
	return true


## Drops a copy in pieces: its zones were marked clean as they were copied, so they are marked changed again.
func _cancel_pieces() -> void:
	for zone_name in _pieces.get("parts", {}):
		if world.zones.has(zone_name):
			world.zones[zone_name]["dirty"] = true
	_pieces = {}


## One tick's share of a copy in pieces: a few zones; at the end the state, and the file thread.
func _pieces_step() -> void:
	if _pieces.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	var names: Array = _pieces["names"]
	var n: int = mini(PIECE_ZONES, names.size() - int(_pieces["next"]))
	for i in range(n):
		var zone_name: String = names[int(_pieces["next"])]
		_pieces["next"] = int(_pieces["next"]) + 1
		if world.zones.has(zone_name):
			_pieces["parts"][zone_name] = world.save_one_zone(zone_name)
	if int(_pieces["next"]) < names.size():
		_pieces["us"] = int(_pieces["us"]) + Time.get_ticks_usec() - t0
		return
	if world.zone_moves != int(_pieces["moves"]):
		piece_drops += 1
		log.info("world save: a body moved between zones during the copy; made again")
		_cancel_pieces()
		save_world(true)
		return
	var state: Dictionary = world.save_head(_pieces["parts"])
	var us: int = int(_pieces["us"]) + Time.get_ticks_usec() - t0
	log.info("world save: %d zones made in %.0f ms over %d ticks" % [state["zones"].size(), float(us) / 1000.0, ceili(float(names.size()) / PIECE_ZONES)])
	_pieces = {}
	_piece_tries = 0
	piece_saves += 1
	_save_thread = Thread.new()
	_save_thread.start(WorldStore.save.bind(data_dir + "/world", state))
	_last_world_save = world.tick


## Joins a finished write; a failed one marks every zone changed so the next
## save writes them all.
func _finish_save() -> void:
	if _save_thread != null and not _save_thread.is_alive():
		var ok = _save_thread.wait_to_finish()
		_save_thread = null
		if ok:
			saves += 1
			_saved_full = true
		else:
			log.error("the world could not be written; it will be again")
			world.mark_all_changed()


## Waits for the write in progress.
func wait_for_save() -> void:
	if _save_thread != null:
		var ok = _save_thread.wait_to_finish()
		_save_thread = null
		if ok:
			saves += 1
			_saved_full = true
		else:
			world.mark_all_changed()


# --- admin ------------------------------------------------------------------

## One admin command; the answer is text, a line per row.
func command(line: String) -> String:
	var parts: PackedStringArray = line.strip_edges().split(" ", false, 1)
	if parts.is_empty():
		return ""
	var arg: String = parts[1].strip_edges() if parts.size() > 1 else ""
	match parts[0].to_lower():
		"help":
			return "who | status | stats [reset|prof] | mailtest <address> | save | say <text> | kick <name> | ban account <name> [reason] | ban address <ip> [reason] | delete account <name> yes | unban account <name> | unban address <ip> | bans | warn <name> <text> | mute <name> <minutes> [reason] | unmute <name> | reports [n] | report show <id> | report close <id> | trades [name] [n] | stop | quit"
		"who":
			var rows: Array = net.online()
			if rows.is_empty():
				return "nobody is online"
			var out: PackedStringArray = []
			for r in rows:
				out.append("%s (account %s) level %d in %s, link %s" % [r["name"], r["account"], r["level"], r["zone"], r["link"]])
			return "\n".join(out)
		"status":
			var text: String = "tick %d, %d playing, %d connected, %d ticks run, %d dropped, slowest tick %.1f ms, %d world saves" % [world.tick, world.players.size(), net.conns.size(), ticks_run, skipped, slowest_ms, saves]
			text += ", %d long ticks (over %.0f ms)" % [long_ticks, warn_ms]
			if not net.waiting_room.is_empty():
				text += ", %d waiting for a place" % net.waiting_room.size()
			var recent: bool = world.tick - last_long_tick < ALERT_TICKS
			var dropped: bool = world.tick - _last_drop_tick < ALERT_TICKS
			if recent or dropped:
				var why: PackedStringArray = []
				if recent:
					why.append("a tick took %.1f ms" % last_long_ms)
				if dropped:
					why.append("the clock fell behind and dropped ticks")
				text = "ALERT: %s in the last minute. %s" % [" and ".join(why), text]
			# The load of the last window (the same line as the log's); the window so far when none has ended.
			return text + "\nload: " + metrics.line(self, _window if not _window.is_empty() else _tick_ms.slice(maxi(0, _tick_ms.size() - STATS_TICKS)))
		"mailtest":
			if not arg.contains("@") or arg.contains(" "):
				return "usage: mailtest <address>"
			log.info("admin: mailtest %s" % arg)
			return "queued (%s); see the log for the outcome" % net.mailer.describe() if net.mailer.send(arg, "IridiumAO mail test", "This is a test mail from your IridiumAO server.") else "no mail service is set up (%s): put mail.json in the data folder" % net.mailer.describe()
		"stats":
			if arg == "reset":
				_tick_ms.clear()
				_stats_bytes = net.sent_bytes
				_stats_packets = net.sent_packets
				net.prof_intents_us = 0
				net.prof_world_us = 0
				net.prof_snap_us = 0
				net.prof_build_us = 0
				net.prof_state_us = 0
				net.prof_diff_us = 0
				net.prof_send_us = 0
				net.prof_hist_us = 0
				net.prof_bodies = 0
				net.prof_held = 0
				net.prof_snaps = 0
				world.prof = {}
				return "stats reset"
			if arg == "prof":
				return prof_text()
			return stats_text()
		"save":
			net.play.save_all()
			var started_save: bool = save_world()
			log.info("admin: save")
			return "characters saved; world save %s" % ("started" if started_save else "already running")
		"say":
			if arg == "":
				return "say what?"
			log.info("admin: say %s" % arg)
			return "told %d" % net.broadcast("[Server] " + arg)
		"kick":
			if arg == "":
				return "kick whom?"
			log.info("admin: kick %s" % arg)
			_record("kick %s" % arg)
			return "kicked %s" % arg if net.kick(arg) else "nobody called %s" % arg
		"delete":
			var dparts: PackedStringArray = arg.split(" ", false)
			if dparts.size() != 3 or dparts[0].to_lower() != "account" or dparts[2].to_lower() != "yes":
				return "usage: delete account <name> yes   (removes the account, its characters, its friends and mutes; cannot be undone; bans stay)"
			var done: String = net.delete_account(dparts[1])
			if done == "":
				return "no account called %s" % dparts[1]
			log.info("admin: delete account %s (%s)" % [dparts[1], done])
			_record("delete account %s" % dparts[1])
			return "deleted account %s: %s" % [dparts[1], done]
		"warn", "mute", "unmute", "reports", "report":
			return _moderation_command(parts[0].to_lower(), arg)
		"ban", "unban":
			return _ban_command(parts[0].to_lower() == "ban", arg)
		"trades":
			var tparts: PackedStringArray = arg.split(" ", false)
			var who4: String = ""
			var tn := 20
			for w4 in tparts:
				if w4.is_valid_int():
					tn = clampi(int(w4), 1, 200)
				else:
					who4 = w4
			var trows: Array = net.trade.recent(who4, tn)
			return "no trades" if trows.is_empty() else "\n".join(trows)
		"bans":
			var rows: Array = net.bans.lines()
			return "no bans" if rows.is_empty() else "\n".join(rows)
		"stop":
			log.info("admin: stop")
			stopping = true
			return "stopping"
	return "unknown command (help)"


## `ban account <name> [reason]`, `ban address <ip> [reason]` and the
## `unban` of each. A ban takes effect at once: whoever it covers is removed.
func _ban_command(adding: bool, arg: String) -> String:
	var parts: PackedStringArray = arg.split(" ", false, 2)
	var verb: String = "ban" if adding else "unban"
	if parts.size() < 2 or not parts[0].to_lower() in ["account", "address"]:
		return "usage: %s account <name> | %s address <ip>%s" % [verb, verb, " [reason]" if adding else ""]
	var kind: String = parts[0].to_lower()
	var target: String = parts[1]
	var reason: String = parts[2].strip_edges() if parts.size() > 2 else "no reason given"
	var now: int = int(Time.get_unix_time_from_system())
	if kind == "address" and not target.is_valid_ip_address():
		return "%s is not an internet address" % target
	if not adding:
		var had: bool = net.bans.remove_account(target) if kind == "account" else net.bans.remove_address(target)
		log.info("admin: unban %s %s" % [kind, target])
		_record("unban %s %s" % [kind, target])
		return "unbanned %s %s" % [kind, target] if had else "%s %s was not banned" % [kind, target]
	var fresh: bool = net.bans.add_account(target, reason, now) if kind == "account" else net.bans.add_address(target, reason, now)
	var seen := ""
	if kind == "account":
		var addrs: Array = []
		for c in net.conns:
			if c.account.to_lower() == target.to_lower() and not addrs.has(c.addr):
				addrs.append(c.addr)
		if not addrs.is_empty():
			seen = "; it is connected from %s (ban address <ip> to cover that too)" % ", ".join(addrs)
	var out: int = net.enforce_bans()
	log.info("admin: ban %s %s (%s), %d removed" % [kind, target, reason, out])
	_record("ban %s %s (%s)" % [kind, target, reason])
	return "%s %s %s, %d connection%s closed%s" % ["banned" if fresh else "already banned:", kind, target, out, "" if out == 1 else "s", seen]


## One line in the moderation log (`<data>/moderation.log`) for an admin action.
func _record(text: String) -> void:
	net.penalties.record(int(Time.get_unix_time_from_system()), "admin: " + text)


## The account a name means: a character playing now, else an account name.
func _account_named(name: String) -> String:
	var c = net.find_playing(name)
	if c != null:
		return c.account
	return name if accounts.has_account(name) else ""


## `warn`, `mute`, `unmute`, `reports` and `report show|close` (docs/SERVER.md
## 18.6). Every change goes to the moderation log.
func _moderation_command(verb: String, arg: String) -> String:
	var now: int = int(Time.get_unix_time_from_system())
	var parts: PackedStringArray = arg.split(" ", false, 2)
	match verb:
		"warn":
			if parts.size() < 2:
				return "usage: warn <character or account> <text>"
			var who: String = _account_named(parts[0])
			if who == "":
				return "nobody called %s (a character that is playing, or an account)" % parts[0]
			var text: String = arg.substr(parts[0].length()).strip_edges()
			net.penalties.warn(who, now, text)
			_record("warn %s: %s" % [who, text])
			return "warned %s (%d warning%s so far); the player sees it within a second, or when next playing" % [who, net.penalties.warn_count(who), "" if net.penalties.warn_count(who) == 1 else "s"]
		"mute":
			if parts.size() < 2 or not parts[1].is_valid_int() or int(parts[1]) < 1 or int(parts[1]) > 43200:
				return "usage: mute <character or account> <minutes 1 to 43200> [reason]"
			var who2: String = _account_named(parts[0])
			if who2 == "":
				return "nobody called %s (a character that is playing, or an account)" % parts[0]
			var reason: String = parts[2].strip_edges() if parts.size() > 2 else "no reason given"
			net.penalties.mute(who2, now, int(parts[1]), reason)
			_record("mute %s for %s min: %s" % [who2, parts[1], reason])
			return "muted %s for %s minutes" % [who2, parts[1]]
		"unmute":
			if parts.is_empty():
				return "usage: unmute <character or account>"
			var who3: String = _account_named(parts[0])
			if who3 == "":
				return "nobody called %s (a character that is playing, or an account)" % parts[0]
			var was: bool = net.penalties.unmute(who3, now)
			_record("unmute %s" % who3)
			return "unmuted %s" % who3 if was else "%s was not muted" % who3
		"reports":
			var n: int = int(parts[0]) if not parts.is_empty() and parts[0].is_valid_int() else 10
			var rows: Array = net.reports.summary(clampi(n, 1, 50))
			return "no open reports" if rows.is_empty() else "%d open; newest first\n%s" % [net.reports.open_count(), "\n".join(rows)]
		"report":
			if parts.size() < 2 or not parts[0].to_lower() in ["show", "close"] or not parts[1].is_valid_int():
				return "usage: report show <id> | report close <id>"
			var id: int = int(parts[1])
			var r: Dictionary = net.reports.get_report(id)
			if r.is_empty():
				return "no report #%d" % id
			if parts[0].to_lower() == "close":
				var was_open: bool = net.reports.close(id)
				_record("report #%d closed" % id)
				return "closed report #%d" % id if was_open else "report #%d was already closed" % id
			var out: PackedStringArray = ["#%d%s %s (%s) reports %s (%s): %s" % [id, " (closed)" if r["closed"] else "", r["reporter"], r["reporter_account"], r["target"], r["target_account"], r["reason"]]]
			for l in r["lines"]:
				out.append("  %s [%s] %s%s: %s" % [Time.get_datetime_string_from_unix_time(int(l["at"])).replace("T", " ").substr(11), l["channel"], l["from"], (" -> " + str(l["to"])) if str(l["to"]) != "" else "", l["text"]])
			return "\n".join(out)
	return "unknown command (help)"


# --- the end ----------------------------------------------------------------

## A clean shutdown: everyone out and saved, the world written, the log closed.
func shutdown() -> void:
	if not started:
		return
	log.info("shutting down")
	stopping = true
	if admin != null:
		admin.stop()
	net.shutdown()
	net.mailer.shutdown()
	net.mailer.log_to = Callable()
	net.log_to = Callable()   # it holds this server, which holds the net
	_cancel_pieces()
	wait_for_save()
	var state: Dictionary = world.save_state(_saved_full)
	if WorldStore.save(data_dir + "/world", state):
		log.info("world saved: tick %d" % world.tick)
	else:
		log.error("the world could not be saved")
	log.info("stopped")
	log.close()
	started = false
