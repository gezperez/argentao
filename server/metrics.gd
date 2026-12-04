extends RefCounted
## What the server says about its own load (docs/SERVER.md 13.13): one short text for the periodic log line and for admin
## `status`. Cheap by design: nothing here runs per tick except what the server already counts; the rest is read when a
## window ends (every STATS_TICKS ticks) or when `status` is asked.
##
## Per-core and process CPU come from /proc (Linux, where the server runs); elsewhere they read "n/a".

var cores: Array = []          # busy percent of each core over the last window
var process_pct := -1.0        # this process's CPU over the last window, 100 = one core (threads add)
var _stat_prev := {}           # core -> [busy, total]
var _proc_prev := -1
var _wall_prev := 0.0
var _out_prev := 0
var _in_prev := 0
var _skipped_prev := 0
var _long_prev := 0
var _over_prev := 0
var out_kbs := 0.0
var in_kbs := 0.0
var window_s := 0.0
var window_skipped := 0
var window_long := 0


## Reads the CPU counters and the byte counts; call once at the end of each window.
func sample(net, skipped: int, long_ticks: int) -> void:
	var now: float = Time.get_ticks_usec() / 1000000.0
	var dt: float = now - _wall_prev
	if _wall_prev > 0.0 and dt > 0.0:
		window_s = dt
		out_kbs = float(net.sent_bytes - _out_prev) / 1024.0 / dt
		in_kbs = float(net.recv_bytes - _in_prev) / 1024.0 / dt
	window_skipped = skipped - _skipped_prev
	window_long = long_ticks - _long_prev
	_skipped_prev = skipped
	_long_prev = long_ticks
	_out_prev = net.sent_bytes
	_in_prev = net.recv_bytes
	_cpu(dt)
	_wall_prev = now


func _cpu(dt: float) -> void:
	cores = []
	process_pct = -1.0
	if not FileAccess.file_exists("/proc/stat"):
		return
	var f := FileAccess.open("/proc/stat", FileAccess.READ)
	if f != null:
		while not f.eof_reached():
			var parts: PackedStringArray = f.get_line().split(" ", false)
			if parts.size() < 8 or not parts[0].begins_with("cpu") or parts[0] == "cpu":
				continue
			var total := 0
			for i in range(1, mini(parts.size(), 9)):
				total += int(parts[i])
			var busy: int = total - int(parts[4]) - int(parts[5])
			var prev = _stat_prev.get(parts[0])
			if prev != null and total > int(prev[1]):
				cores.append(100.0 * float(busy - int(prev[0])) / float(total - int(prev[1])))
			_stat_prev[parts[0]] = [busy, total]
	var ps := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if ps != null:
		var line: String = ps.get_line()
		var after: PackedStringArray = line.substr(line.rfind(")") + 2).split(" ", false)
		if after.size() > 13:
			var jiffies: int = int(after[11]) + int(after[12])
			if _proc_prev >= 0 and dt > 0.0:
				process_pct = float(jiffies - _proc_prev) / 100.0 / dt * 100.0
			_proc_prev = jiffies


## The percentile `q` (0..1) of a sorted array.
static func pct(sorted: PackedFloat32Array, q: float) -> float:
	if sorted.is_empty():
		return 0.0
	return sorted[mini(sorted.size() - 1, int(sorted.size() * q))]


## The text: `window` is the tick durations of the window (ms), `game` the GameServer.
func line(game, window: PackedFloat32Array) -> String:
	var net = game.net
	var world = game.world
	var parts: PackedStringArray = []
	# Tick time and missed ticks.
	var sorted: PackedFloat32Array = window.duplicate()
	sorted.sort()
	var sum := 0.0
	var over := 0
	for ms in window:
		sum += ms
		if ms > 50.0:
			over += 1
	parts.append("tick avg %.1f p99 %.1f max %.1f ms, over 50 ms: %d, dropped: %d, long: %d" % [sum / maxf(1.0, window.size()), pct(sorted, 0.99), pct(sorted, 1.0), over, window_skipped, window_long])
	# CPU.
	if cores.is_empty():
		parts.append("cpu n/a")
	else:
		var cs: PackedStringArray = []
		for c in cores:
			cs.append("%.0f" % c)
		parts.append("cpu process %.0f%%, cores %s%%" % [maxf(0.0, process_pct), " ".join(cs)])
	# Bandwidth, memory.
	parts.append("net out %.0f KB/s in %.0f KB/s" % [out_kbs, in_kbs])
	parts.append("mem %.0f MB (peak %.0f)" % [float(OS.get_static_memory_usage()) / 1048576.0, float(OS.get_static_memory_peak_usage()) / 1048576.0])
	# AI time (what the world's profile counts; on by default in the real server).
	if world.profile and int(world.prof.get("steps", 0)) > 0:
		var steps: float = float(world.prof["steps"])
		var ai: float = float(int(world.prof.get("creatures", 0)) + int(world.prof.get("adventurers", 0)) + int(world.prof.get("townsfolk", 0))) / steps
		parts.append("ai %.2f ms (world step %.2f ms)" % [ai / 1000.0, float(world.prof.get("step", 0)) / steps / 1000.0])
	# Zones: the three heaviest, with their players.
	var rows: Array = []
	for zname in world.zone_us:
		rows.append([float(world.zone_us[zname]) / 1000.0, zname])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var players := {}
	for pid in world.players:
		var zn: String = world.zone_of(int(pid))
		players[zn] = int(players.get(zn, 0)) + 1
	var zs: PackedStringArray = []
	for i in mini(3, rows.size()):
		zs.append("%s %.2f ms/step %dp" % [rows[i][1], rows[i][0], int(players.get(rows[i][1], 0))])
	if not zs.is_empty():
		parts.append("zones: " + ", ".join(zs))
	# Latency: snapshot to acknowledgement, per connection.
	var rtts := PackedFloat32Array()
	for c in net.conns:
		if c.state == "playing" and c.rtt_ms >= 0.0:
			rtts.append(c.rtt_ms)
	if rtts.is_empty():
		parts.append("latency n/a")
	else:
		rtts.sort()
		var rs := 0.0
		for r in rtts:
			rs += r
		parts.append("latency avg %.0f p95 %.0f max %.0f ms (%d players)" % [rs / rtts.size(), pct(rtts, 0.95), pct(rtts, 1.0), rtts.size()])
	return "; ".join(parts)
