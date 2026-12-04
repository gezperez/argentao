extends SceneTree
## The snapshot bench (docs/SCALE.md 14): N players standing in ONE zone, the
## server's whole per-player pipeline timed with no sockets: the snapshot
## (shared block or plain, with or without the interest box), the state, the
## diff against the last sent state, and the encode. The crowd case the
## load test cannot reach (bots cannot sign in 120 at once).
##
##   godot --headless --path . --script res://tools/snapshot_bench.gd
##   BENCH_N=25,55,200,500 BENCH_TICKS=20 BENCH_SPREAD=30 BENCH_MODES=shared+box godot ...
##
## BENCH_MOVE=1 makes every player walk a random step each tick (the default stands still, so nothing
## changes); mode "v2+budget" is "v2" with the send budget (server/send_budget.gd, SCALE 18.3) on.
## BENCH_LOOT=n drops n loot piles in the plaza (a fight's leavings: the ground every viewer is sent).
## BENCH_EVENTS=n gives every viewer n sound/effect events a tick (what a fight sends them); mode suffix "+raw" encodes
## each once for all viewers (SCALE 18.7) instead of once per viewer.
## BENCH_SPREAD is the half-width in tiles of the square the players stand in
## (30 = a plaza: most players see most others; 200 = a spread zone).
## Prints, per size and per mode, ms per tick for all N players, bodies a
## snapshot and bytes a snapshot.

const World = preload("res://sim/world.gd")
const Wire = preload("res://sim/link/wire.gd")
const LocalLink = preload("res://sim/link/local_link.gd")
const Base = preload("res://tests/base.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const SendBudget = preload("res://server/send_budget.gd")

func _init() -> void:
	var sizes: Array = []
	for t in OS.get_environment("BENCH_N").split(",", false) if OS.get_environment("BENCH_N") != "" else PackedStringArray(["25", "55", "200"]):
		sizes.append(int(t))
	var ticks: int = int(OS.get_environment("BENCH_TICKS")) if OS.get_environment("BENCH_TICKS") != "" else 20
	var spread: int = int(OS.get_environment("BENCH_SPREAD")) if OS.get_environment("BENCH_SPREAD") != "" else 30
	print("%-6s %-26s %9s %9s %9s %9s %9s %8s %8s" % ["N", "mode", "ms/tick", "snap", "state", "diff", "encode", "bodies", "bytes"])
	for n in sizes:
		var modes: Array = Array(OS.get_environment("BENCH_MODES").split(",", false)) if OS.get_environment("BENCH_MODES") != "" else ["plain", "shared", "shared+box"]
		for mode in modes:
			_run(n, mode, ticks, spread)
	quit(0)


func _run(n: int, mode: String, ticks: int, spread: int) -> void:
	var base = Base.new()
	var w = base.shipped_world()
	var here: String = w.map.name
	var centre: Vector2i = w.player.pos
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var links: Array = []
	var pids: Array = [w.player.id]
	while pids.size() < n:
		var at := centre + Vector2i(rng.randi_range(-spread, spread), rng.randi_range(-spread, spread))
		var pl = w.add_player(here, at, "warrior", "human", "P%d" % pids.size(), "concord")
		pids.append(pl.id)
	for pid in pids:
		var l = LocalLink.new(w, pid)
		if mode == "shared+box" or mode.begins_with("v2"):
			l.interest_in = Vector2i(20, 15)
			l.interest_out = Vector2i(24, 18)
		links.append(l)
	var loot: int = int(OS.get_environment("BENCH_LOOT")) if OS.get_environment("BENCH_LOOT") != "" else 0
	for i in loot:
		w.drop_on_ground(centre + Vector2i(rng.randi_range(-spread, spread), rng.randi_range(-spread, spread)), "red_potion" if i % 2 == 0 else "", 1 + i % 3, 5 + i)
	var last: Array = []
	var last_bodies: Array = []
	for i in links.size():
		last.append({})
		last_bodies.append({})
	for i in range(5):
		w.step()
	var t_snap := 0
	var t_state := 0
	var t_diff := 0
	var t_enc := 0
	var t_sec := 0
	var t_bud := 0
	var t_rest := 0
	var bodies := 0
	var bytes := 0
	var sends := 0
	var wall := 0
	var held := 0
	var move: bool = OS.get_environment("BENCH_MOVE") == "1"
	var budget := SendBudget.settings()
	var nev: int = int(OS.get_environment("BENCH_EVENTS")) if OS.get_environment("BENCH_EVENTS") != "" else 0
	var raw: bool = mode.ends_with("+raw")
	for t in range(ticks):
		if move:
			for pid in pids:
				w.try_move(w.entities[pid], [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 4])
		w.step()
		var cache := {}
		var wcache := {}
		var evs: Array = []
		for k in nev:
			evs.append({"type": "hit", "zone": here, "tick": w.tick, "pos": centre + Vector2i(k, k % 7), "target": "wolf", "amount": 3 + k, "text": "You hit the wolf for %d." % k})
		var evcache := {}
		var t0 := Time.get_ticks_usec()
		for i in links.size():
			var l = links[i]
			l.invalidate()
			var a := Time.get_ticks_usec()
			var snap = l.snapshot() if mode == "plain" else l.wire_snapshot(cache)
			var b := Time.get_ticks_usec()
			var state: Dictionary = Wire.snapshot_to_state(snap)
			var c := Time.get_ticks_usec()
			var d: Dictionary
			var sec := PackedByteArray()
			if mode.begins_with("v2"):
				var nb: Dictionary = state["bodies"]
				state.erase("bodies")
				var q0 := Time.get_ticks_usec()
				if mode.begins_with("v2+budget") and t > 0:
					held += SendBudget.apply(nb, last_bodies[i], int(state["me"]), t, budget, snap.changes, w.tick - 1)
				var q1 := Time.get_ticks_usec()
				d = Wire.diff(last[i], state, true)
				t_bud += q1 - q0
				t_rest += Time.get_ticks_usec() - q1
				var s0 := Time.get_ticks_usec()
				sec = Wire2.section(last_bodies[i], nb, wcache, int(state["me"]))
				t_sec += Time.get_ticks_usec() - s0
				last_bodies[i] = nb
			else:
				d = Wire.diff(last[i], state, true)
			var e := Time.get_ticks_usec()
			var elist: Array = evs
			if raw:
				elist = []
				for ev in evs:
					var r = evcache.get(ev)
					if r == null:
						r = Wire.raw(ev)
						evcache[ev] = r
					elist.append(r)
			var packed: PackedByteArray = Wire.pack(Wire.SNAPSHOT, {"t": w.tick, "base": 0, "d": d, "e": elist, "bb": sec} if mode.begins_with("v2") else {"t": w.tick, "base": 0, "d": d, "e": elist})
			var f := Time.get_ticks_usec()
			last[i] = state
			t_snap += b - a
			t_state += c - b
			t_diff += e - c
			t_enc += f - e
			bodies += snap.bodies.size() + snap.other_sparse.size()
			bytes += packed.size()
			sends += 1
		wall += Time.get_ticks_usec() - t0
	print("%-6d %-26s %9.2f %9.2f %9.2f %9.2f %9.2f %8.1f %8d" % [n, mode, wall / 1000.0 / ticks, t_snap / 1000.0 / ticks, t_state / 1000.0 / ticks, t_diff / 1000.0 / ticks, t_enc / 1000.0 / ticks, float(bodies) / sends, bytes / sends])
	if mode.begins_with("v2"):
		print("       budget pass %.2f, diff of the rest %.2f ms/tick" % [t_bud / 1000.0 / ticks, t_rest / 1000.0 / ticks])
		print("       v2 section alone: %.2f ms/tick%s" % [t_sec / 1000.0 / ticks, ("; %.1f bodies held back a send" % (float(held) / sends)) if mode.begins_with("v2+budget") else ""])
