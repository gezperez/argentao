extends RefCounted
## Players log in and out like on a server (docs/PEOPLE.md 7.6): a roster of
## characters owned by players with habits; how many are online follows the
## hour of your computer's clock. Static and node-free; `w` is the world.

const Outline = preload("res://sim/outline.gd")
const Data = preload("res://sim/data.gd")
const Adventurers = preload("res://sim/adventurers.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
const Group = preload("res://sim/ai/group.gd")
const Dice = preload("res://sim/dice.gd")

const PLAYERS := 1800
const CHARACTERS := 3000
## Online at the busiest hour (grows to 1,000 with the world, phase W).
const PEAK := 600
## Ticks between two looks at who should be online.
const CHECK_TICKS := 5 * 20
## At most this many log in per look (the rest come over the next minutes).
const LOGINS_PER_CHECK := 8
## Standing still this long in the field before vanishing (as Argentum does).
const LOGOUT_TICKS := 10 * 20
## Bodies in one zone at most: towns, and anywhere else.
const CAP_TOWN := 40
const CAP_FIELD := 25
## Share of the peak online by the hour of the day (0-24), straight lines
## between: quietest at 5 in the morning, fullest from 8 pm to midnight.
const CURVE := [[0, 0.85], [2, 0.6], [5, 0.35], [9, 0.5], [13, 0.65], [17, 0.75], [20, 1.0], [24, 0.95]]
## Level brackets of the roster and their shares (PEOPLE 7.4).
const BRACKETS := [[1, 14, 30], [15, 24, 25], [25, 34, 20], [35, 44, 15], [45, 50, 10]]
## Session lengths in minutes: a short visit, a usual evening, a long grind.
const LENGTHS := [[20, 40, 30], [60, 120, 50], [180, 300, 20]]
## How often a player plays: most days, a few times a week, rarely.
const FREQUENCIES := [[0.9, 35], [0.5, 40], [0.15, 25]]


## Share of the peak that should be online at this hour.
static func share(hour: float, weekend: bool) -> float:
	var h: float = fposmod(hour, 24.0)
	var v: float = 1.0
	for i in range(CURVE.size() - 1):
		var a: Array = CURVE[i]
		var b: Array = CURVE[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			v = lerpf(float(a[1]), float(b[1]), (h - float(a[0])) / (float(b[0]) - float(a[0])))
			break
	if weekend:
		v *= 1.1
	return minf(v, 1.0)


static func target(w) -> int:
	return int(round(w.online_peak * share(w.hour, w.weekend)))


static func _pick(rng: RandomNumberGenerator, table: Array) -> Array:
	var total := 0
	for row in table:
		total += int(row[-1])
	var roll: int = Dice.between(rng, 1, total)
	for row in table:
		roll -= int(row[-1])
		if roll <= 0:
			return row
	return table[0]


## Areas whose creatures suit this level, by landmass rule: the Isle up to its
## cap, the rest by band.
static func _zones_for(w, level: int) -> Array:
	var fits: Array = []
	var best := ""
	var best_gap := 999
	for id in WorldSpec.AREAS:
		if not w.zones.has(id):
			continue
		var area: Dictionary = WorldSpec.AREAS[id]
		# Nobody logs in out at sea.
		if area["biome"] == "sea":
			continue
		var band: Array = area["levels"]
		var isle: bool = area["landmass"] == "isle" or str(area["landmass"]).begins_with("grounds_")
		if isle != (level < Data.ISLE_LEVEL_CAP):
			continue
		if level >= int(band[0]) - 2 and level <= int(band[1]) + 4:
			fits.append(id)
		var gap: int = absi(level - int(band[1]))
		if gap < best_gap:
			best_gap = gap
			best = id
	if fits.is_empty() and best != "":
		fits.append(best)
	return fits


static func _new_player(w, rng: RandomNumberGenerator) -> int:
	var length: Array = _pick(rng, LENGTHS)
	# Preferred hour: drawn from the same curve, so most like the evening.
	var hour := 20.0
	for tries in range(20):
		var h: float = Dice.unit_between(rng, 0.0, 24.0)
		if Dice.unit(rng) < share(h, false):
			hour = h
			break
	w.roster["players"].append({
		"hour": snappedf(hour, 0.01), "spread": Dice.between(rng, 2, 5), "freq": float(_pick(rng, FREQUENCIES)[0]),
		"min": int(length[0]), "max": int(length[1]), "online": -1, "quit": false,
	})
	return w.roster["players"].size() - 1


static func _new_character(w, rng: RandomNumberGenerator, player: int, level: int = -1) -> void:
	if level < 0:
		var bracket: Array = _pick(rng, BRACKETS)
		level = int(bracket[0]) + int(floor(pow(Dice.unit(rng), 1.4) * float(int(bracket[1]) - int(bracket[0]) + 1)))
	var zones: Array = _zones_for(w, level)
	# Nobody is born in the grounds of a city that is not a start (Cinderfall,
	# FACTIONS 12.2): everyone starts Concord.
	zones = zones.filter(func(z): var g: String = str(WorldSpec.AREAS[z].get("grounds_of", "")); return g == "" or Data.start_cities().has(g))
	if zones.is_empty():
		return
	var zone: String = zones[Dice.between(rng, 0, zones.size() - 1)]
	var spec: Dictionary = Adventurers.describe(rng, Vector2i(level, level), WorldSpec.AREAS[zone]["landmass"])
	# Born in a city's grounds: of that city's faction.
	var city: String = str(WorldSpec.AREAS[zone].get("grounds_of", ""))
	if city != "" and Data.start_cities().has(city):
		spec["side"] = "concord"
		spec["former_side"] = ""
		spec["army"] = ""
		spec["rank"] = 0

	w.roster["chars"].append({"id": -1, "player": player, "spec": spec, "zone": zone, "pos": [-1, -1],
		"body": null, "online": false})


## Makes the roster: players with habits, their characters, and adopts any
## adventurer already in the world (from a save made before sessions).
static func build(w) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("roster|%d" % w.seed_value)
	w.roster = {"players": [], "chars": [], "rng": "", "online": 0}
	for i in range(PLAYERS):
		_new_player(w, rng)
	# Friends (P5): about a third of the players belong to a small group
	# of 2-4 who like the same hours and come online together.
	var i := 0
	while i < PLAYERS:
		if Dice.unit(rng) < 0.15:
			var size: int = Dice.between(rng, 2, 4)
			var gid: int = i
			for k in range(size):
				if i + k < PLAYERS:
					w.roster["players"][i + k]["group"] = gid
					w.roster["players"][i + k]["hour"] = w.roster["players"][gid]["hour"]
			i += size
		else:
			i += 1
	for i2 in range(PLAYERS):
		_new_character(w, rng, i2)
	while w.roster["chars"].size() < CHARACTERS:
		_new_character(w, rng, Dice.between(rng, 0, PLAYERS - 1))
	# Bodies already walking about get a record and a player of their own.
	for zone_name in w.zones:
		for id in w.zones[zone_name]["entities"]:
			var e = w.zones[zone_name]["entities"][id]
			if e.kind == "adventurer" and e.record < 0:
				var p: int = _new_player(w, rng)
				w.roster["chars"].append({"id": e.id, "player": p, "spec": {}, "zone": zone_name,
					"pos": [e.pos.x, e.pos.y], "body": null, "online": true})
				e.record = w.roster["chars"].size() - 1
				w.roster["players"][p]["online"] = e.record
				e.session_end = w.tick + Dice.between(rng, 20, 120) * 60 * 20
				w.roster["online"] += 1
	w.roster["rng"] = str(rng.state)


static func _rng(w) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.state = int(str(w.roster["rng"]))
	return rng


## How well this hour suits the player (1 inside their usual hours).
static func _fits(player: Dictionary, hour: float) -> float:
	var d: float = absf(fposmod(hour - float(player["hour"]) + 12.0, 24.0) - 12.0)
	if d <= float(player["spread"]):
		return 1.0
	return maxf(0.08, 1.0 - (d - float(player["spread"])) / 4.0)


## Every CHECK_TICKS: logins when fewer are online than the hour calls for,
## goodbyes when more; now and then a new player, now and then one quits.
static func check(w, fill: bool = false) -> void:
	if w.roster.is_empty():
		build(w)
		fill = true
	var rng := _rng(w)
	var want: int = target(w)
	var chars: Array = w.roster["chars"]
	var players: Array = w.roster["players"]
	var logins: int = 0
	var limit: int = want if fill else LOGINS_PER_CHECK
	var tries: int = 0
	while int(w.roster["online"]) < want and logins < limit and tries < limit * 40:
		tries += 1
		var idx: int = Dice.between(rng, 0, chars.size() - 1)
		var c: Dictionary = chars[idx]
		var p: Dictionary = players[int(c["player"])]
		if c["online"] or int(p["online"]) >= 0 or p["quit"]:
			continue
		if Dice.unit(rng) > float(p["freq"]) * _fits(p, w.hour):
			continue
		var length: int = Dice.between(rng, int(p["min"]), int(p["max"])) * 60 * 20
		# A world just opened has people part-way through their sessions.
		if fill:
			length = Dice.between(rng, length / 6, length)
		if w.log_in(idx, length, rng):
			logins += 1
			logins += _bring_friends(w, idx, length, rng)
	# Too many for the hour: a few wrap up their session.
	var over: int = int(w.roster["online"]) - want
	if over > 10:
		var online: Array = []
		for idx in range(chars.size()):
			if chars[idx]["online"]:
				online.append(idx)
		var ends: int = 0
		var wanted: int = maxi(3, over / 10)
		for t in range(wanted * 4):
			if ends >= wanted or online.is_empty():
				break
			var e = w.body_of(online[Dice.between(rng, 0, online.size() - 1)])
			if e != null and (e.session_end < 0 or e.session_end > w.tick):
				e.session_end = w.tick
				ends += 1
				# In a far zone, the zone is due now (docs/SPEED.md S7b).
				var ez: String = w.zone_of(e.id)
				if w.zones.has(ez):
					Outline.session_ends(w, w.zones[ez], e)
	# New players start on the Isle; some old ones stop for good.
	if Dice.unit(rng) < 0.02:
		var p: int = _new_player(w, rng)
		_new_character(w, rng, p, Dice.between(rng, 1, 3))
	if Dice.unit(rng) < 0.004:
		var q: Dictionary = players[Dice.between(rng, 0, players.size() - 1)]
		q["quit"] = true
	w.roster["rng"] = str(rng.state)


## Characters of a player, by player index (built once, kept up to date).
static func _chars_of(w, player: int) -> Array:
	if w.roster_index.get("n", -1) != w.roster["chars"].size():
		var by := {}
		for idx in range(w.roster["chars"].size()):
			var pl: int = int(w.roster["chars"][idx]["player"])
			if not by.has(pl):
				by[pl] = []
			by[pl].append(idx)
		w.roster_index = {"n": w.roster["chars"].size(), "by_player": by}
	return w.roster_index["by_player"].get(player, [])


## When someone of a group logs in, friends often follow, next to them, and
## hunt as a team led by the first (P5, docs/AI.md T1). Returns how many came.
static func _bring_friends(w, idx: int, length: int, rng: RandomNumberGenerator) -> int:
	var c: Dictionary = w.roster["chars"][idx]
	var p: Dictionary = w.roster["players"][int(c["player"])]
	var gid: int = int(p.get("group", -1))
	var leader = w.body_of(idx)
	if gid < 0 or leader == null:
		return 0
	var came := 0
	var lm: String = str(WorldSpec.AREAS.get(str(c["zone"]), {}).get("landmass", ""))
	var isle: bool = lm == "isle" or lm.begins_with("grounds_")
	for pidx in range(gid, mini(gid + 4, w.roster["players"].size())):
		var q: Dictionary = w.roster["players"][pidx]
		if pidx == int(c["player"]) or int(q.get("group", -1)) != gid or int(q["online"]) >= 0 or q["quit"]:
			continue
		if Dice.unit(rng) > 0.6 or int(w.roster["online"]) >= target(w):
			continue
		# Their character nearest the leader's level that may stand here.
		var best := -1
		var grounds_side: String = str(Data.ORIGIN_CITIES.get(str(WorldSpec.AREAS.get(str(c["zone"]), {}).get("grounds_of", "")), {}).get("faction", ""))
		for fidx in _chars_of(w, pidx):
			# Into a city's grounds only a character of that city's faction.
			if grounds_side != "" and str(w.roster["chars"][fidx]["spec"].get("side", "")) != grounds_side:
				continue
			var lv: int = int(w.roster["chars"][fidx]["spec"].get("level", 1))
			var fside: String = str(w.roster["chars"][fidx]["spec"].get("side", ""))
			var body = w.roster["chars"][fidx]["body"]
			if typeof(body) == TYPE_DICTIONARY:
				lv = int(body["character"].get("level", lv))
				fside = str(body["character"].get("side", fside))
			# Only one who may team with the leader (docs/AI.md T1).
			if Group.team_side(fside) != Group.team_side(leader.side):
				continue
			if isle != (lv < Data.ISLE_LEVEL_CAP):
				continue
			if best < 0 or absi(lv - leader.level) < absi(int(w.roster["chars"][best]["spec"].get("level", 1)) - leader.level):
				best = fidx
		if best < 0:
			continue
		var f: Dictionary = w.roster["chars"][best]
		f["zone"] = c["zone"]
		f["pos"] = [leader.pos.x, leader.pos.y]
		if w.log_in(best, length, rng):
			var body = w.body_of(best)
			if leader.group < 0:
				Group.form(w, leader, body)
			else:
				Group.join(w, leader.group, body)
			body.home = leader.home
			came += 1
	return came
