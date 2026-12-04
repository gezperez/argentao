extends SceneTree
## How long the periodic saves hold the tick (docs/SCALE.md 18.11): N players in the shipped world,
##   - the character autosave (Play.save_all): player_save + one JSON file each, on the tick's thread;
##   - the world save's state (World.save_state): made on the tick's thread, written by another.
##   godot --headless --path . --script res://tools/save_bench.gd      BENCH_N=25,200 BENCH_TICKS=40
const Base = preload("res://tests/base.gd")
const Accounts = preload("res://server/accounts.gd")
const Play = preload("res://server/play.gd")


func _init() -> void:
	var sizes: Array = []
	for t in (OS.get_environment("BENCH_N") if OS.get_environment("BENCH_N") != "" else "25,200").split(",", false):
		sizes.append(int(t))
	var ticks: int = int(OS.get_environment("BENCH_TICKS")) if OS.get_environment("BENCH_TICKS") != "" else 40
	for n in sizes:
		_run(n, ticks)
	quit(0)


func _run(n: int, ticks: int) -> void:
	var w = Base.new().shipped_world()
	var dir := "user://save_bench_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	var accounts = Accounts.new(dir, 1000)
	var play = Play.new(w, accounts, 1200)
	var here: String = w.map.name
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in n:
		var an := "bench%d" % i
		var a: Dictionary = accounts.add_account(an, "x", "b%d@example.com" % i)
		var seed_body = w.add_player(here, w.player.pos + Vector2i(rng.randi_range(-20, 20), rng.randi_range(-20, 20)), "warrior", "human", "Seed%d" % i, "concord")
		for k in 12:
			seed_body.inventory["item%d" % k] = 1 + k
		var ch: Dictionary = accounts.create_character(an, w.player_save(seed_body))
		w.remove_player(seed_body.id)
		var lg: Dictionary = play.login(an, str(ch.get("id", "")))
		if not lg["ok"]:
			print("login failed: ", lg["error"])
	for i in 10:
		w.step()
	# The character autosave.
	var t_chars := 0
	var rounds := 3
	var files := 0
	for r in rounds:
		var t0 := Time.get_ticks_usec()
		files = play.save_all()
		t_chars += Time.get_ticks_usec() - t0
	# The same saves as the server now makes them: each character at its own tick of the interval.
	var base_tick: int = w.tick
	var worst := 0
	var total := 0
	var saved_chars := 0
	for t in range(1200):
		w.tick = base_tick + t
		var a0 := Time.get_ticks_usec()
		play.after_tick()
		var dt := Time.get_ticks_usec() - a0
		total += dt
		worst = maxi(worst, dt)
	w.tick = base_tick
	# Just the copy (no file), to split the cost.
	var t_copy := 0
	for r in rounds:
		var t0 := Time.get_ticks_usec()
		for char_id in play.online:
			w.player_save(w.players[int(play.online[char_id]["player"])])
		t_copy += Time.get_ticks_usec() - t0
	# The world save's state: the first (everything), then as the server makes them (changed zones only).
	var t0 := Time.get_ticks_usec()
	var st: Dictionary = w.save_state(false)
	var t_full := Time.get_ticks_usec() - t0
	var zones_full: int = st["zones"].size()
	var t_inc := 0
	var zones_inc := 0
	var made := 0
	for t in ticks:
		w.step()
		if t % 10 == 9:
			var a := Time.get_ticks_usec()
			var s2: Dictionary = w.save_state(true)
			t_inc += Time.get_ticks_usec() - a
			zones_inc += s2["zones"].size()
			made += 1
	var json_bytes: int = JSON.stringify(st).length()
	# By work, not wall time (a loaded machine moves the times): characters and bytes in a tick, bodies in a world copy.
	var per_slot := 0
	for sl in play._slots:
		per_slot = maxi(per_slot, play._slots[sl].size())
	var char_bytes := 0
	for char_id in play.online:
		char_bytes += JSON.stringify(w.player_save(w.players[int(play.online[char_id]["player"])])).length()
	var bodies := 0
	for zn in st["zones"]:
		bodies += (st["zones"][zn].get("entities", []) as Array).size() if st["zones"][zn].get("entities") is Array else 0
	print("%4d players, by work: autosave at most %d characters a tick, %.1f KB a character file, %.1f KB a tick on average (%.0f KB a minute); world copy %d zones, %d bodies, %.1f MB json, in pieces of at most 8 zones: %d ticks, about %.0f KB a tick" % [n, per_slot, float(char_bytes) / maxi(1, play.online.size()) / 1024.0, float(char_bytes) / 1200.0 / 1024.0, float(char_bytes) / 1024.0, zones_full, bodies, json_bytes / 1048576.0, ceili(zones_full / 8.0), float(json_bytes) / ceili(zones_full / 8.0) / 1024.0])
	print("%4d players: autosave staggered: worst tick %.2f ms, %.2f ms a minute in all | all at once (old) %.1f ms (%d files; copy alone %.1f ms) | world state: full %.1f ms (%d zones, %.1f MB json), changed-only %.1f ms (%.1f zones)" % [n, worst / 1000.0, total / 1000.0, float(t_chars) / rounds / 1000.0, files, float(t_copy) / rounds / 1000.0, t_full / 1000.0, zones_full, json_bytes / 1048576.0, float(t_inc) / maxi(1, made) / 1000.0, float(zones_inc) / maxi(1, made)])
