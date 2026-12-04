extends SceneTree
## The headless server's entry: `godot --headless --path . --script res://server/main.gd -- [options]`
## (`tools/server_run.sh` does it). Options:
##   --data <folder>      where everything lives (default user://server)
##   --port <n>           the game port (default 7777), on 127.0.0.1
##   --address <ip>       the address to listen on (default 127.0.0.1; a
##                        reverse proxy does TLS in front: SV8)
##   --admin-port <n>     the admin channel on 127.0.0.1 (default 7778; 0: none)
##   --autosave <ticks>   between character saves (default 1200, a minute)
##   --hash-rounds <n>    PBKDF2 rounds when the C++ library is not loaded (default
##                        200000; the load test lowers it so bots can sign up)
##   --profile <0|1>      the world's own profiler: AI time in the load line and admin `stats prof`
##                        (default 1: two clock reads a body, a fraction of a ms a tick)
##   --interest <0|1>    the interest box (default 1: a player gets only the bodies,
##                        loot and sounds near them; docs/SCALE.md 13)
##   --send-every <n>     a snapshot every n-th tick (default 2: 10 Hz; 1 is 20 Hz)
##   --max-connections <n>  the cap on connections (default 64)
##   --no-confirm         new accounts need no email confirmation (local and test servers
##                        with no mail service; a real server must confirm: SERVER 13.12)
##   --budget <0|1>       the per-viewer send budget: far bodies that only walk are sent every
##                        2nd to 4th send in a crowd (default 1; 0 sends them all every time; SCALE 18.3)
##   --wire2 <0|1>        whether a client may ask for the v2 body section (default 1)
##   --native-snap        the native snapshot builder (needs the native library, else the server refuses to start; it reads
##                        the C++ world's rows, live from E9: until then the GDScript builder sends; off by default; SCALE 18.7e)
##   --ladder             the overload controller: under load it thins ambient AI far from players and far replication, one step at a time (off by default; SCALE 18.12)
##   --hash-jobs <n>      password hashes at once (default 2: set it to the free cores)
##   --hash-waiting <n>   sign-ins waiting for a hash before "server busy" (default 8;
##                        a restart wave wants about 64: a wait of seconds beats a refusal)
##   --create-max <n>     accounts one address may make an hour (default 5; the
##                        load test makes dozens from localhost)
## The admin command `stop`, or a file named STOP in the data folder, ends it
## cleanly: everyone is saved and the world written. GDScript cannot trap a
## signal, so `tools/server_run.sh` (the entry point of the container too)
## turns SIGTERM and SIGINT into that file.

const GameServer = preload("res://server/game_server.gd")

var _game
var _last := 0
var _ending := false


func _initialize() -> void:
	set_auto_accept_quit(false)
	Engine.max_fps = 200
	# A real server makes new accounts confirm their address (SERVER 13.12); --no-confirm for local ones.
	var cfg := {"port": 7777, "admin_port": 7778, "confirm": true, "profile": true}
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var key: String = args[i]
		if key == "--no-confirm":
			cfg["confirm"] = false
			i += 1
			continue
		if key == "--ladder":
			cfg["ladder"] = true
			i += 1
			continue
		if key == "--native-snap":
			cfg["native_snap"] = true
			i += 1
			continue
		var value: String = args[i + 1] if i + 1 < args.size() else ""
		match key:
			"--data": cfg["data"] = value
			"--port": cfg["port"] = int(value)
			"--address": cfg["address"] = value
			"--admin-port": cfg["admin_port"] = int(value)
			"--autosave": cfg["autosave_ticks"] = int(value)
			"--create-max": cfg["create_max"] = int(value)
			"--hash-rounds": cfg["hash_rounds"] = int(value)
			"--profile": cfg["profile"] = value != "0"
			"--send-every": cfg["send_every"] = int(value)
			"--max-connections": cfg["max_connections"] = int(value)
			"--wire2": cfg["wire2"] = value in ["1", "true", "on"]
			"--hash-jobs": cfg["hash_jobs"] = int(value)
			"--hash-waiting": cfg["hash_waiting"] = int(value)
			"--interest": cfg["interest"] = value in ["1", "true", "on"]
			_:
				printerr("unknown option %s" % key)
				quit(2)
				return
		i += 2
	_game = GameServer.new()
	if not _game.start(cfg):
		quit(1)
		return
	_last = Time.get_ticks_usec()


func _process(_delta: float) -> bool:
	if _game == null or _ending:
		return false
	var now: int = Time.get_ticks_usec()
	var elapsed: float = float(now - _last) / 1000000.0
	_last = now
	_game.process(elapsed)
	if _game.stopping:
		_finish("stop")
	return false


func _notification(what: int) -> void:
	# A window's close request (not a signal: see above).
	if what == Node.NOTIFICATION_WM_CLOSE_REQUEST and _game != null:
		_finish("close request")


func _finish(_why: String) -> void:
	if _ending:
		return
	_ending = true
	_game.shutdown()
	quit(0)
