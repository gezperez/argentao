extends RefCounted
## Armies and faction points: joining, ranks, leaving, changing side, pardons (docs/FACTIONS.md 5, 6).
## Moved out of sim/world.gd (docs/SPLIT.md); no rule changed. Static and
## node-free; `w` is the world.

const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")


static func npc_name_for(army_id: String) -> String:
	return "Marshal" if army_id == "dawn_guard" else "Warlord"


static func rank_title(army_id: String, r: int) -> String:
	return Data.RANKS[army_id][clampi(r, 1, Data.MAX_RANK) - 1]


## "Knight of the Dawn Guard", or "" outside an army.
static func army_title(e) -> String:
	if e.army == "":
		return ""
	return "%s of %s" % [rank_title(e.army, e.rank), Data.ARMIES[e.army]["name"]]


static func points_for_rank(army_id: String, r: int) -> int:
	return int(Data.ARMIES[army_id]["points"]) + (r - 1) * Data.RANK_STEP


static func can_promote(w, e) -> bool:
	return e.army != "" and e.rank < Data.MAX_RANK and w.rank_for_points(e, e.army) > e.rank


## Talking to an army's recruiter: join, ask for promotion, collect gear or leave.
static func _recruiter(w, e, npc, army_id: String) -> bool:
	var a: Dictionary = Data.ARMIES[army_id]
	if e.army == army_id:
		e.ask = {"kind": "army"}
		w._emit("question", {"text": "%s: %s" % [npc.display_name, w.question(e)["text"]], "to": e.id})
		return true
	if e.army != "":
		w._emit("talk", {"text": "%s: You already serve %s." % [npc.display_name, Data.ARMIES[e.army]["name"]]})
		return true
	var needs: Array[String] = []
	if e.side != a["side"]:
		needs.append("to follow %s" % Data.SIDE_NAMES.get(a["side"], a["side"]))
	if e.level < int(a["level"]):
		needs.append("level %d" % int(a["level"]))
	if w.rank_for_points(e, army_id) == 0:
		needs.append("%d faction points" % int(a["points"]))
	if not needs.is_empty():
		w._emit("talk", {"text": "%s: %s takes only those with %s." % [npc.display_name, str(a["name"]).capitalize(), ", ".join(needs)]})
		return true
	e.ask = {"kind": "join", "army": army_id}
	w._emit("question", {"text": "%s: %s" % [npc.display_name, w.question(e)["text"]], "to": e.id})
	return true


## The faction gear a member is owed and does not hold: the armour and the
## weapon of the highest tier its rank allows.
static func gear_due(e) -> Array:
	if e.army == "":
		return []
	var prefix: String = Data.ARMIES[e.army]["prefix"]
	var due: Array = []
	var tier := 0
	for i in range(Data.WEAPON_TIER_RANKS.size()):
		if e.rank >= Data.WEAPON_TIER_RANKS[i]:
			tier = i + 1
	var weapon: String = "%s_%s_%d" % [prefix, Data.CLASSES[e.class_id]["army_weapon"], tier]
	var atier := 2 if e.rank >= Data.ARMOUR_TIER_RANKS[1] else 1
	var body: String = "%s_%s_%d" % [prefix, Data.CLASSES[e.class_id]["army_body"], atier]
	for item_id in [weapon, body]:
		if tier > 0 and not _holds(e, item_id):
			due.append(item_id)
	return due


static func _holds(e, item_id: String) -> bool:
	return int(e.inventory.get(item_id, 0)) > 0 or e.equipment.values().has(item_id) or int(e.bank.get(item_id, 0)) > 0


## Hands over owed gear; a new tier replaces the old one. Needs bag room.
static func hand_gear(w, e) -> bool:
	var due: Array = gear_due(e)
	if due.is_empty():
		return false
	var free: int = Data.MAX_STACKS - e.inventory.size()
	if free < due.size():
		w._emit("talk", {"text": "%s: Make room in your bag first (%d free slots needed)." % [npc_name_for(e.army), due.size()]})
		return false
	for item_id in due:
		var item: Dictionary = Data.ITEMS[item_id]
		# Take back the older tiers of the same piece.
		var stem: String = item_id.substr(0, item_id.rfind("_"))
		for old in e.inventory.keys():
			if old.begins_with(stem + "_") and old != item_id:
				e.inventory.erase(old)
		for slot in e.equipment.keys():
			if e.equipment[slot].begins_with(stem + "_") and e.equipment[slot] != item_id:
				e.equipment.erase(slot)
		w.add_item(e, item_id)
		w._emit("info", {"text": "You receive the %s." % item["name"]})
	return true


static func join_army(w, e, army_id: String) -> bool:
	if e.army != "" or w.rank_for_points(e, army_id) == 0:
		return false
	var a: Dictionary = Data.ARMIES[army_id]
	if e.side != a["side"] or e.level < int(a["level"]):
		return false
	e.army = army_id
	e.rank = w.rank_for_points(e, army_id)
	if not gear_due(e).is_empty() and not hand_gear(w, e):
		# No room: no joining yet, nothing lost.
		e.army = ""
		e.rank = 0
		return false
	w._emit("talk", {"text": "%s: Welcome, %s." % [npc_name_for(army_id), army_title(e)]})
	if not e.armies_joined.has(army_id):
		e.armies_joined[army_id] = true
		if Combat.grant_xp(e, Data.JOIN_XP) > 0:
			w._emit("level", {"pos": e.pos, "text": "You reached level %d!" % e.level})
	return true


## One rank per talk, when the points are there; new gear needs bag room.
static func promote(w, e) -> bool:
	if not can_promote(w, e):
		w._emit("talk", {"text": "%s: You need %d points for %s." % [npc_name_for(e.army), points_for_rank(e.army, e.rank + 1), rank_title(e.army, e.rank + 1)]})
		return false
	e.rank += 1
	if not gear_due(e).is_empty() and not hand_gear(w, e):
		e.rank -= 1
		return false
	w._emit("talk", {"text": "%s: Rise, %s." % [npc_name_for(e.army), army_title(e)]})
	if Combat.grant_xp(e, Data.RANK_XP) > 0:
		w._emit("level", {"pos": e.pos, "text": "You reached level %d!" % e.level})
	return true


## Leaving an army is free (FACTIONS 11: each army sits inside its
## faction); you stay in the faction. The gear is kept but cannot be worn.
static func leave_army(w, e) -> bool:
	if e.army == "":
		return false
	var was: String = Data.ARMIES[e.army]["name"]
	_drop_army(w, e)
	w._emit("talk", {"text": "You leave %s." % was})
	return true


## Out of an army: its gear comes off (into the bag, or the vault if full).
static func _drop_army(w, e) -> void:
	for slot in e.equipment.keys():
		var worn: String = e.equipment[slot]
		if Data.ITEMS[worn].has("army"):
			e.equipment.erase(slot)
			if not w.add_item(e, worn):
				e.bank[worn] = int(e.bank.get(worn, 0)) + 1
	e.army = ""
	e.rank = 0


## The wait for a pardon: PARDON_TICKS, plus PARDON_PER_KILL for each Concord
## soldier killed since renouncing, capped.
static func pardon_wait(e) -> int:
	return mini(Data.PARDON_MAX_TICKS, Data.PARDON_TICKS + Data.PARDON_PER_KILL * int(e.concord_kills))


## Concord to Unsworn, at the Free Speaker in Eldergrove.
static func renounce(w, e) -> bool:
	if e.side != "concord" or e.level < Data.RENOUNCE_LEVEL:
		return false
	if e.gold < Data.RENOUNCE_GOLD:
		w._emit("talk", {"text": "Free Speaker: Freedom costs %d gold. You have %d." % [Data.RENOUNCE_GOLD, e.gold]})
		return false
	e.gold -= Data.RENOUNCE_GOLD
	if e.army == "dawn_guard":
		_drop_army(w, e)
	w._change_side(e, "unsworn")
	e.concord_kills = 0
	e.pardon_left = -1
	e.home_zone = "elderwood"
	w._emit("talk", {"text": "Free Speaker: Then you follow no one. Eldergrove is your home now."})
	return true


static func pay_pardon(w, e) -> bool:
	var hours: int = ceili(float(e.pardon_left) / (3600.0 * w.TICKS_PER_SECOND))
	var price: int = hours * Data.PARDON_GOLD_PER_HOUR
	if e.pardon_left <= 0 or e.gold < price:
		w._emit("talk", {"text": "Keeper: That would be %d gold." % price})
		return false
	e.gold -= price
	e.pardon_left = 0
	return pardon(w, e)


## A renegade back to the faction it left, once the wait is over (FACTIONS
## 11): its old wallet is still there; its army rank is not.
static func pardon(w, e) -> bool:
	if e.side != "unsworn" or e.pardon_left != 0 or e.former_side == "":
		return false
	e.side = e.former_side
	e.former_side = ""
	e.pardon_left = -1
	e.home_zone = Data.SIDE_HOMES[e.side][0]
	w._emit("talk", {"text": "Keeper: %s takes you back. %s is your home again." % [str(Data.SIDE_NAMES[e.side]).capitalize(), w.zones[e.home_zone]["map"].town if w.zones.has(e.home_zone) else "Your town"]})
	return true


## Striking your own faction turns you renegade (FACTIONS 11): out of the
## faction and its army, its wallet left behind; its guards turn on you and
## its towns will not serve you. The way back is a pardon.
static func _turn_renegade(w, e) -> void:
	if not (e.side in ["concord", "host"]):
		return
	if e.army != "":
		_drop_army(w, e)
	e.former_side = e.side
	e.side = "unsworn"
	e.concord_kills = 0
	e.pardon_left = -1
	e.safe_mode = false
	if e.kind == "player":
		w._emit("info", {"text": "You struck your own: you are a renegade now. %s will hunt you." % str(Data.SIDE_NAMES[e.former_side]).capitalize()})
		w._emit("renegade", {"text": "Renegade", "global": true})


static func _faction_points(w, killer, victim) -> void:
	var pts: int = w.points_for(killer, victim)
	if pts <= 0:
		return
	var wallet: String = w.side_group(killer.side)
	killer.points[wallet] = int(killer.points.get(wallet, 0)) + pts
	w._emit("info", {"text": "+%d faction points (%d)." % [pts, killer.points[wallet]]})


static func _war_points(w, killer, victim) -> void:
	w.stats["pvp_kills"] = int(w.stats.get("pvp_kills", 0)) + 1
	var last: int = int(killer.war_kills.get(victim.id, -999999))
	killer.war_kills[victim.id] = w.tick
	if w.tick - last < w.WAR_REPEAT_TICKS:
		return
	var pts: int = w.war_points_for(killer, victim)
	if killer.side == "unsworn" and killer.former_side != "" and w.side_group(victim.side) == w.side_group(killer.former_side):
		killer.concord_kills += 1
		if killer.pardon_left > 0:
			killer.pardon_left = mini(Data.PARDON_MAX_TICKS, killer.pardon_left + Data.PARDON_PER_KILL)
	if pts <= 0:
		return
	var wallet: String = w.side_group(killer.side)
	killer.points[wallet] = int(killer.points.get(wallet, 0)) + pts
	w._tell(killer, "+%d faction points (%d)." % [pts, killer.points[wallet]])
