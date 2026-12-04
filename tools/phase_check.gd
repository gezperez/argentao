extends SceneTree
## The order check for the snapshot phase (docs/SCALE.md 18.10, the 1-versus-N proof of S7, so far
## without threads): N players walk about in one plaza; every tick each viewer's packet is built twice,
## in the natural order with one shared cache and in a shuffled order with the viewers split into chunks
## that each have a cache of their own (what workers would have), and every packet must be byte-for-byte
## the same. A packet that depends on who was built first, or on what a cache held, shows here.
##
##   godot --headless --path . --script res://tools/phase_check.gd
##   CHECK_N=60 CHECK_TICKS=40 CHECK_CHUNK=7 CHECK_BUDGET=1 CHECK_LOOT=20 godot ...
## Exit code 1 when any packet differs.

const Wire = preload("res://sim/link/wire.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const LocalLink = preload("res://sim/link/local_link.gd")
const SendBudget = preload("res://server/send_budget.gd")
const Base = preload("res://tests/base.gd")


var leaks := 0


func _env(name: String, fallback: int) -> int:
	return int(OS.get_environment(name)) if OS.get_environment(name) != "" else fallback


class Viewer:
	extends RefCounted
	var pid := 0
	var link
	var last := {}
	var last_bodies := {}
	var parts: Array = []
	var client := {}


func _init() -> void:
	var n: int = _env("CHECK_N", 60)
	var ticks: int = _env("CHECK_TICKS", 40)
	var chunk: int = maxi(1, _env("CHECK_CHUNK", 7))
	var budget_on: bool = _env("CHECK_BUDGET", 1) == 1
	var loot: int = _env("CHECK_LOOT", 20)
	var w = Base.new().shipped_world()
	var here: String = w.map.name
	var centre: Vector2i = w.player.pos
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pids: Array = [w.player.id]
	while pids.size() < n:
		var at := centre + Vector2i(rng.randi_range(-30, 30), rng.randi_range(-30, 30))
		pids.append(w.add_player(here, at, "warrior", "human", "P%d" % pids.size(), "concord").id)
	for i in loot:
		w.drop_on_ground(centre + Vector2i(rng.randi_range(-30, 30), rng.randi_range(-30, 30)), "red_potion", 1 + i % 3, 5 + i)
	var sets: Array = [[], []]
	for s in 2:
		for pid in pids:
			var v := Viewer.new()
			v.pid = pid
			v.link = LocalLink.new(w, pid)
			v.link.interest_in = Vector2i(20, 15)
			v.link.interest_out = Vector2i(24, 18)
			sets[s].append(v)
	for i in range(5):
		w.step()
	var budget := SendBudget.settings({"min_bodies": 20}) if budget_on else {}
	var differ := 0
	var packets := 0
	var bytes := 0
	var held := 0
	for t in range(ticks):
		for pid in pids:
			w.try_move(w.entities[pid], [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 4])
		w.step()
		# Order A: natural, one cache.
		var a: Array = []
		var cache := {}
		var wcache := {}
		for v in sets[0]:
			a.append(_packet(w, v, cache, wcache, budget, t))
		# Order B: shuffled, chunks with a cache each.
		var order: Array = range(n)
		for i in range(n - 1, 0, -1):
			var j: int = rng.randi() % (i + 1)
			var tmp = order[i]
			order[i] = order[j]
			order[j] = tmp
		var b: Array = []
		b.resize(n)
		var k := 0
		while k < n:
			var cc := {}
			var wc := {}
			for m in range(k, mini(k + chunk, n)):
				b[order[m]] = _packet(w, sets[1][order[m]], cc, wc, budget, t)
			k += chunk
		for i in n:
			packets += 1
			bytes += a[i].size()
			if a[i] != b[i]:
				differ += 1
				if differ <= 3:
					var pa: Array = sets[0][i].parts
					var pb: Array = sets[1][i].parts
					print("DIFFER tick %d viewer %d: %d vs %d bytes; diff part %s, section %s (%d vs %d)" % [t, i, a[i].size(), b[i].size(), "same" if pa[0] == pb[0] else "differs", "same" if pa[1] == pb[1] else "differs", pa[1].size(), pb[1].size()])
					if pa[1] != pb[1]:
						var ba := {}
						var bb := {}
						Wire2.apply(pa[1], ba)
						Wire2.apply(pb[1], bb)
						print("   bodies %d vs %d" % [ba.size(), bb.size()])
						for id in ba:
							if not bb.has(id):
								print("   only in A: ", id)
							elif ba[id] != bb[id]:
								for key in ba[id]:
									if ba[id][key] != bb[id].get(key):
										print("   body %d %s: %s vs %s" % [id, key, str(ba[id][key]).substr(0, 120), str(bb[id].get(key)).substr(0, 120)])
						for id in bb:
							if not ba.has(id):
								print("   only in B: ", id)
					if pa[0] != pb[0]:
						for key in pa[0]:
							if pa[0][key] != pb[0].get(key):
								print("   d[%s]: %s ... vs %s" % [key, str(pa[0][key]).substr(0, 200), str(pb[0].get(key)).substr(0, 200)])
	print("phase check: %d viewers, %d ticks, chunks of %d, budget %s, %d loot: %d packets (%d bytes), %d differ" % [n, ticks, chunk, "on" if budget_on else "off", loot, packets, bytes, differ])
	print("privacy: %d bodies with a private part seen by someone else" % leaks)
	quit(1 if differ > 0 or leaks > 0 else 0)


## One viewer's wire-v2 snapshot packet for this tick, as the bytes the server would send.
func _packet(w, v: Viewer, cache: Dictionary, wcache: Dictionary, budget: Dictionary, t: int) -> PackedByteArray:
	v.link.invalidate()
	var snap = v.link.wire_snapshot(cache)
	var state: Dictionary = Wire.snapshot_to_state(snap)
	var nb: Dictionary = state["bodies"]
	state.erase("bodies")
	if not budget.is_empty() and t > 0:
		SendBudget.apply(nb, v.last_bodies, int(state["me"]), t, budget, snap.changes, w.tick - 1)
	var d: Dictionary = Wire.diff(v.last, state, true)
	var sec: PackedByteArray = Wire2.section(v.last_bodies, nb, wcache, int(state["me"]))
	v.parts = [d, sec]
	# What this viewer's client holds after the section: nobody but the viewer may have a private part in it.
	if Wire2.apply(sec, v.client):
		var bad: Array = Wire2.leaks(v.client, int(state["me"]))
		if not bad.is_empty():
			leaks += bad.size()
			if leaks <= 3:
				print("LEAK tick %d viewer %d sees a private part on bodies %s" % [t, int(state["me"]), bad])
	v.last = state
	v.last_bodies = nb
	return Wire.pack(Wire.SNAPSHOT, {"t": w.tick, "base": 0, "d": d, "e": [], "bb": sec})
