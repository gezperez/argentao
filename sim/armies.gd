extends RefCounted
## Armies: joining, ranks from kills, leaving, changing side, pardons (docs/FACTIONS.md 6, 12).
## Moved out of sim/world.gd (docs/SPLIT.md); no rule changed. Static and
## node-free; `w` is the world.

const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const Rules = preload("res://sim/link/rules.gd")


static func npc_name_for(army_id: String) -> String:
	return "Marshal" if army_id == "dawn_guard" else "Warlord"


static func rank_title(army_id: String, r: int) -> String:
	return Data.RANKS[army_id][clampi(r, 1, Data.MAX_RANK) - 1]


## "Knight of the Dawn Guard", or "" outside an army.
static func army_title(e) -> String:
	if e.army == "":
		return ""
	return "%s of %s" % [rank_title(e.army, e.rank), Data.ARMIES[e.army]["name"]]


## The kills that count for an army's rank (FACTIONS 12.3): its counter.
static func kills(e, army_id: String) -> int:
	return int(e.get(str(Data.ARMIES[army_id]["counter"])))


## The rank the kills give in an army (0: not enough yet); it follows the
## counter by itself, no visit to the recruiter (owner, 2026-12-03).
static func rank_for_kills(e, army_id: String) -> int:
	return Rules.rank_from_kills(army_id, kills(e, army_id))


## The kills rank `r` of an army asks.
static func kills_for_rank(army_id: String, r: int) -> int:
	return int(Rules.ARMY_START[army_id]) + (clampi(r, 1, Data.MAX_RANK) - 1) * Rules.RANK_EVERY


## A member's rank catches up with its kills; the experience of each rank is
## paid to a player. The gear of a new rank is collected at the recruiter.
static func sync_rank(w, e) -> void:
	if e.army == "":
		return
	var r: int = rank_for_kills(e, e.army)
	if r <= e.rank:
		return
	var gained: int = r - e.rank
	e.rank = r
	if e.kind == "player":
		w._tell(e, "You rise to %s." % army_title(e))
		if Combat.grant_xp(e, Data.RANK_XP * gained) > 0:
			w._emit("level", {"pos": e.pos, "text": "You reached level %d!" % e.level})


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
	if e.side != a["from"] and e.side != a["side"]:
		needs.append("to be %s" % ("of the Concord" if a["from"] == "concord" else "Unsworn"))
	if e.level < int(a["level"]):
		needs.append("level %d" % int(a["level"]))
	if rank_for_kills(e, army_id) == 0:
		needs.append("%d kills (you have %d)" % [int(a["kills"]), kills(e, army_id)])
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
	var a: Dictionary = Data.ARMIES[army_id]
	if e.army != "" or rank_for_kills(e, army_id) == 0:
		return false
	if (e.side != a["from"] and e.side != a["side"]) or e.level < int(a["level"]):
		return false
	var was_side: String = e.side
	e.army = army_id
	e.rank = rank_for_kills(e, army_id)
	e.side = a["side"]
	if not gear_due(e).is_empty() and not hand_gear(w, e):
		# No room: no joining yet, nothing lost.
		e.army = ""
		e.rank = 0
		e.side = was_side
		return false
	w._emit("talk", {"text": "%s: Welcome, %s." % [npc_name_for(army_id), army_title(e)]})
	if not e.armies_joined.has(army_id):
		e.armies_joined[army_id] = true
		if Combat.grant_xp(e, Data.JOIN_XP) > 0:
			w._emit("level", {"pos": e.pos, "text": "You reached level %d!" % e.level})
	return true


## Leaving the Dawn Guard is free: you stay Concord. Leaving the Ember Host
## costs the renounce price and makes you Unsworn (FACTIONS 12.6); the way
## back to the Concord is then the Dawn Shrine's pardon. Kills stay.
static func leave_army(w, e) -> bool:
	if e.army == "":
		return false
	var was: String = Data.ARMIES[e.army]["name"]
	if e.army == "ember_host":
		if e.gold < Data.RENOUNCE_GOLD:
			w._emit("talk", {"text": "%s: Leaving costs %d gold. You have %d." % [npc_name_for(e.army), Data.RENOUNCE_GOLD, e.gold]})
			return false
		e.gold -= Data.RENOUNCE_GOLD
		_drop_army(w, e)
		e.side = "unsworn"
		if e.former_side == "":
			e.former_side = "concord"
		e.pardon_left = -1
		e.safe_mode = false
	else:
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


## A soldier's death pays nothing since FACTIONS 12 (no faction points); the
## engine's kill still reports the reaction, so the call stays.
static func _faction_points(_w, _killer, _victim) -> void:
	pass


## A character killed by a character (PEOPLE 6.6, FACTIONS 12.3): counts in the
## killer's two counters by `Rules.kill_counts`; the same victim again within
## WAR_REPEAT_TICKS does not count; a renegade killing the faction it left
## lengthens its pardon.
static func _war_points(w, killer, victim) -> void:
	w.stats["pvp_kills"] = int(w.stats.get("pvp_kills", 0)) + 1
	var last: int = int(killer.war_kills.get(victim.id, -999999))
	killer.war_kills[victim.id] = w.tick
	if w.tick - last < w.WAR_REPEAT_TICKS:
		return
	if killer.side == "unsworn" and killer.former_side != "" and w.side_group(victim.side) == w.side_group(killer.former_side):
		killer.concord_kills += 1
		if killer.pardon_left > 0:
			killer.pardon_left = mini(Data.PARDON_MAX_TICKS, killer.pardon_left + Data.PARDON_PER_KILL)
	var counts: Dictionary = Rules.kill_counts(killer, victim)
	if counts["army"]:
		killer.army_kills += 1
	if counts["ember"]:
		killer.ember_kills += 1
	if killer.kind == "player" and (counts["army"] or counts["ember"]):
		w._tell(killer, "Kills: %d of the Unsworn and the Host, %d in all." % [killer.army_kills, killer.ember_kills])
	sync_rank(w, killer)
