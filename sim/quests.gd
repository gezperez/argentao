extends RefCounted
## Quests, talk with townspeople, shops' lists, and the bestiary's kill records (docs/PLAN.md quests, docs/FACTIONS.md).
## Moved out of sim/world.gd (docs/SPLIT.md); no rule changed. Static and
## node-free; `w` is the world.

const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const Events = preload("res://sim/events.gd")
const Group = preload("res://sim/ai/group.gd")
const Tiles = preload("res://sim/tiles.gd")
const Armies = preload("res://sim/armies.gd")


## True when the character the entity faces still has a quest to give or collect.
static func has_quest_for(w, e) -> bool:
	var npc = w.entity_at(e.pos + e.heading)
	if npc == null or not npc.alive or npc.kind != "npc":
		return false
	for qid in Data.NPCS[npc.template].get("quests", []):
		if not e.quests.has(qid) or e.quests[qid]["state"] != "done":
			return true
	return false


static func quest_progress(w, e, qid: String) -> int:
	var q: Dictionary = Data.QUESTS[qid]
	if q["kind"] == "visit":
		return 1 if e.quests[qid]["state"] == "done" else 0
	if q["kind"] == "fetch":
		return mini(int(e.inventory.get(q["target"], 0)), int(q["count"]))
	return int(e.quests[qid]["progress"])


## Talks to the character the entity faces: takes, checks or hands in a quest.
static func talk(w, e) -> bool:
	var npc = w.entity_at(e.pos + e.heading)
	# Nobody in front: the adventurer beside you, if any (teammate first,
	# then the lower id). Nobody swaps places (TWEAKS R6), so you
	# face it by turning (docs/FIXES.md F2).
	if (npc == null or not npc.alive) and e.kind == "player":
		var beside = w._adventurer_beside(e)
		if beside != null:
			e.heading = beside.pos - e.pos
			npc = beside
	# An adventurer: team up, or a word to a teammate (docs/AI.md T1).
	if npc != null and npc.alive and npc.kind == "adventurer" and e.kind == "player":
		if e.ghost:
			w._emit("info", {"text": "The living cannot hear you. Stand beside a priest and right-click them."})
			return true
		e.ask = {"kind": "team", "who": npc.id}
		var q: Dictionary = question(w, e)
		w._emit("question", {"text": "%s: %s" % [q["speaker"], q["text"]]})
		return true
	if npc == null or not npc.alive or npc.kind != "npc":
		return false
	var info: Dictionary = Data.NPCS[npc.template]
	# A ghost is heard by nobody; a priest raises it with a right click
	# from beside it (IAO), not by talk (`touch_priest`).
	if e.ghost:
		w._emit("info", {"text": "The living cannot hear you. Stand beside a priest and right-click them."})
		return true
	# A "visit" quest is handed in to the person it sends you to.
	for qid in e.quests:
		var vq: Dictionary = Data.QUESTS[qid]
		if vq["kind"] == "visit" and vq["target"] == npc.template and e.quests[qid]["state"] == "active":
			_finish_quest(w, e, qid, npc)
			return true
	if info.get("harbour", false):
		return w._harbour(e, npc)
	if info.get("healer", false):
		return _heal_for_gold(w, e, npc)
	if info.has("recruiter") and info.get("quests", []).all(func(qid): return e.quests.has(qid) and e.quests[qid]["state"] == "done"):
		return w._recruiter(e, npc, str(info["recruiter"]))
	if info.get("renounce", false):
		return _offer_renounce(w, e, npc)
	if info.get("pardon", false):
		return _offer_pardon(w, e, npc)
	if not info.has("quests"):
		return false
	for qid in info["quests"]:
		var q: Dictionary = Data.QUESTS[qid]
		# A faction's quests are for its own people.
		if q.has("side") and str(q["side"]) != e.side:
			continue
		# A repeatable one is offered again once done.
		if e.quests.has(qid) and e.quests[qid]["state"] == "done" and q.get("repeat", false):
			e.quests.erase(qid)
		if not e.quests.has(qid):
			e.quests[qid] = {"state": "active", "progress": 0}
			if q.has("gives") and not w.add_item(e, q["gives"]):
				w.drop_on_ground(e.pos, q["gives"], 1, 0)
			w._emit("talk", {"text": "%s: %s" % [npc.display_name, q["offer"]]})
			return true
		if e.quests[qid]["state"] == "done":
			continue
		if quest_progress(w, e, qid) >= int(q["count"]):
			_finish_quest(w, e, qid, npc)
		else:
			w._emit("talk", {"text": "%s: %s (%d/%d)" % [
				npc.display_name, q["remind"], quest_progress(w, e, qid), int(q["count"]),
			]})
		return true
	var only_for_others: bool = info["quests"].all(func(qid): return Data.QUESTS[qid].has("side") and str(Data.QUESTS[qid]["side"]) != e.side)
	if only_for_others:
		w._emit("talk", {"text": "%s: I have no work for your kind." % npc.display_name})
		return true
	w._emit("talk", {"text": "%s: %s" % [npc.display_name, info.get("idle", "Safe travels.")]})
	return true


## Gold the healer asks to mend a character: one per two points of health
## missing (docs/WORLD.md 2.4).
static func heal_price(e) -> int:
	return ceili(float(e.max_hp - e.hp) / 2.0)


static func _heal_for_gold(w, e, npc) -> bool:
	if not w.serves(e):
		return true
	var price: int = heal_price(e)
	if price <= 0:
		w._emit("talk", {"text": "%s: %s" % [npc.display_name, Data.NPCS[npc.template]["idle"]]})
		return true
	if e.gold < price:
		w._emit("talk", {"text": "%s: Healing you would cost %d gold. Come back with it." % [npc.display_name, price]})
		return true
	e.gold -= price
	e.hp = e.max_hp
	# Every wound that bites over time goes (poison, bleeding, burning), its
	# strength and source with it; anything else is left as it is.
	for effect in e.effects.keys():
		if Data.EFFECTS[effect].get("dot", false):
			e.effects.erase(effect)
			e.effect_power.erase(effect)
			e.effect_source.erase(effect)
	if w._heard():
		w._emit("heal", {"pos": e.pos, "amount": price})
	w._emit("talk", {"text": "%s: There. That will be %d gold." % [npc.display_name, price]})
	return true


## What the vendor the character faces sells: its own list (a stable
## master's horses), or this town's merchant list.
static func shop_list(w, e = null) -> Array:
	var who = e if e != null else w.player
	if who != null:
		var v = w.entity_at(who.pos + who.heading)
		if v != null and v.kind == "npc" and Data.NPCS.get(v.template, {}).has("sells"):
			# The magician shows each class only the scrolls it may learn (ITEMS I7).
			if Data.NPCS[v.template].get("mage_shop", false):
				return Data.NPCS[v.template]["sells"].filter(func(id): return not Data.ITEMS[id].has("teaches") or Combat.spell_classes(Data.ITEMS[id]["teaches"]).has(who.class_id))
			return Data.NPCS[v.template]["sells"]
	return Data.SHOPS.get(w.map.name, Data.SHOP)


## Whatever question is open, from the harbour master or anyone else:
## {"speaker", "text", "options": [[id, label]]}, or empty.
static func question(w, e = null) -> Dictionary:
	var pl = e if e != null else w.player
	if not pl.harbour_ask.is_empty():
		var hq: Dictionary = w.harbour_question(pl)
		hq["speaker"] = "Harbour Master"
		return hq
	match pl.ask.get("kind", ""):
		"renounce":
			return {"speaker": "Free Speaker", "text": "Renounce the Concord for %d gold? You lose part of your Concord points." % Data.RENOUNCE_GOLD,
				"options": [["yes", "Renounce (%d gold)" % Data.RENOUNCE_GOLD], ["later", "Not now"]]}
		"pardon_wait":
			var hours: int = ceili(float(pl.pardon_left) / (3600.0 * w.TICKS_PER_SECOND))
			return {"speaker": "Keeper", "text": "Your pardon needs %s more of faith. Or pay to hasten it." % w._play_time(pl.pardon_left),
				"options": [["pay", "Pay %d gold" % (hours * Data.PARDON_GOLD_PER_HOUR)], ["later", "Wait"]]}
		"join":
			var a: Dictionary = Data.ARMIES[pl.ask["army"]]
			return {"speaker": w.npc_name_for(pl.ask["army"]), "text": "Will you join %s? You would start as %s." % [a["name"], w.rank_title(pl.ask["army"], w.rank_for_points(pl, pl.ask["army"]))],
				"options": [["yes", "Join %s" % a["name"]], ["later", "Not now"]]}
		"army":
			var options_a: Array = []
			if w.can_promote(pl):
				options_a.append(["promote", "Ask for promotion to %s" % w.rank_title(pl.army, pl.rank + 1)])
			var gear: Array = w.gear_due(pl)
			if not gear.is_empty():
				options_a.append(["gear", "Collect your gear"])
			var cost := ""
			options_a.append(["leave", "Leave %s%s" % [Data.ARMIES[pl.army]["name"], cost]])
			options_a.append(["later", "Nothing"])
			return {"speaker": w.npc_name_for(pl.army), "text": "%s, %d points. Next rank at %d." % [
				Armies.army_title(pl), int(pl.points.get(w.side_group(pl.side), 0)), Armies.points_for_rank(pl.army, pl.rank + 1)],
				"options": options_a}
		"sail":
			var options: Array = []
			for zone_name in w.harbours_abroad():
				options.append([zone_name, "%s (%d gold)" % [w.zones[zone_name]["map"].town, w.ticket_price(w.map.landmass, w.zones[zone_name]["map"].landmass, pl)]])
			options.append(["later", "Not now"])
			return {"speaker": "Harbour Master", "text": "Where to?", "options": options}
		"pardon":
			return {"speaker": w.pardon_keeper(pl.former_side), "text": "Ask %s's pardon? It takes %s of play." % [Data.SIDE_NAMES.get(pl.former_side, "the Concord"), w._play_time(w.pardon_wait(pl))],
				"options": [["yes", "Ask for pardon"], ["later", "Not now"]]}
		"team":
			var who = w.entities.get(int(pl.ask.get("who", -1)))
			if who == null:
				return {}
			var text: String = "%s, level %d." % [Data.CLASSES[who.class_id]["name"], who.level]
			if Group.mates(pl, who):
				var g: Dictionary = w.groups[pl.group]
				var stay: Array = ["follow", "Follow me"] if g["hold"] else ["hold", "Wait here"]
				return {"speaker": who.display_name, "text": text, "options": [stay, ["dismiss", "Part ways"], ["later", "Nothing"]]}
			return {"speaker": who.display_name, "text": text, "options": [["team", "Team up"], ["later", "Never mind"]]}
	return {}


## Answers the open question. "later" always closes it.
static func answer(w, option: String, e = null) -> bool:
	var pl = e if e != null else w.player
	if not pl.harbour_ask.is_empty():
		return w.answer_harbour(option, pl)
	var kind: String = pl.ask.get("kind", "")
	if kind == "":
		return false
	var ask_army: String = pl.ask.get("army", "")
	var ask_who: int = int(pl.ask.get("who", -1))
	pl.ask = {}
	if option == "later":
		return true
	match kind:
		"renounce":
			return option == "yes" and w.renounce(pl)
		"pardon":
			if option == "yes":
				pl.pardon_left = w.pardon_wait(pl)
				w._emit("talk", {"text": "%s: Then keep faith for %s, and come back." % [w.pardon_keeper(pl.former_side), w._play_time(pl.pardon_left)]})
				return true
		"pardon_wait":
			if option == "pay":
				return w.pay_pardon(pl)
		"join":
			return option == "yes" and w.join_army(pl, ask_army)
		"army":
			match option:
				"promote": return w.promote(pl)
				"gear": return w.hand_gear(pl)
				"leave": return w.leave_army(pl)
			return false
		"team":
			var them = w.entities.get(ask_who)
			if them == null or not them.alive:
				return false
			match option:
				"team":
					return Group.ask(w, pl, them)
				"hold", "follow":
					if not Group.mates(pl, them):
						return false
					w.groups[pl.group]["hold"] = option == "hold"
					w._mark_hold(w.groups[pl.group], option == "hold")
					Group.say(w, them, "team_" + option)
					return true
				"dismiss":
					if not Group.mates(pl, them):
						return false
					Group.leave(w, them, "dismissed")
					return true
			return false
		"sail":
			if w.harbours_abroad().has(option):
				w._emit("talk", {"text": "Harbour Master: All aboard for %s!" % w.zones[option]["map"].town})
				return w.sail(option, pl)
	return false


static func _offer_renounce(w, e, npc) -> bool:
	# Renegades are made by deeds now, not by paying (FACTIONS 11).
	w._emit("talk", {"text": "%s: Nobody buys their way out of a faction. Turn your blade on your own, and you will be one of us." % npc.display_name})
	return true


static func _offer_pardon(w, e, npc) -> bool:
	if e.side == "concord":
		w._emit("talk", {"text": "%s: %s" % [npc.display_name, Data.NPCS[npc.template]["idle"]]})
		return true
	var keeps: String = str(Data.NPCS[npc.template].get("pardons", "concord"))
	if e.side != "unsworn" or e.former_side != keeps:
		w._emit("talk", {"text": "%s: Only those who left %s may ask its pardon here." % [npc.display_name, Data.SIDE_NAMES[keeps]]})
		return true
	if e.pardon_left == 0:
		w.pardon(e)
		return true
	e.ask = {"kind": "pardon_wait" if e.pardon_left > 0 else "pardon"}
	w._emit("question", {"text": "%s: %s" % [npc.display_name, question(w, e)["text"]], "to": e.id})
	return true


## The nearest priest or healer: in this zone if there is one, otherwise
## the first zone on this landmass that has one. {"zone", "pos"} or empty.
static func nearest_priest(w, e = null) -> Dictionary:
	var pl = e if e != null else w.player
	var best := {}
	for template in ["priest", "healer"]:
		var found: Dictionary = locate(w, template, pl.pos)
		if found.is_empty():
			continue
		if found["zone"] == w.map.name and (best.is_empty() or best["zone"] != w.map.name or w.distance(found["pos"], pl.pos) < w.distance(best["pos"], pl.pos)):
			best = found
		elif best.is_empty():
			best = found
	return best


## The quest the card follows: the last one taken that is still open.
static func tracked_quest(w, e) -> String:
	var last := ""
	for qid in e.quests:
		if e.quests[qid]["state"] == "active":
			last = qid
	return last


## Where to find someone or something: in the current zone the nearest
## living one, otherwise the first zone (this landmass first) whose map
## places it. Returns {"zone", "pos"} or empty.
static func locate(w, template: String, from: Vector2i = Vector2i(-99999, -99999)) -> Dictionary:
	if from.x == -99999:
		from = w.player.pos
	var best = null
	for id in w.entities:
		var n = w.entities[id]
		if n.kind == "npc" and n.alive and n.template == template:
			if best == null or w.distance(n.pos, from) < w.distance(best.pos, from):
				best = n
	if best != null:
		return {"zone": w.map.name, "pos": best.pos}
	for pass_ in [true, false]:
		for zone_name in w.zones:
			var m = w.zones[zone_name]["map"]
			if (w.sea_land(m.landmass) == w.sea_land(w.map.landmass)) != pass_:
				continue
			for s in m.spawns:
				if s["template"] == template:
					return {"zone": zone_name, "pos": s["pos"]}
	return {}


## Where a quest sends the character next: the creature or person it
## names, the ore for a fetch, or back to whoever gave it once done.
static func quest_goal(w, e, qid: String) -> Dictionary:
	var q: Dictionary = Data.QUESTS[qid]
	if q["kind"] == "visit":
		return locate(w, q["target"], e.pos)
	if quest_progress(w, e, qid) < int(q["count"]):
		if q["kind"] == "kill":
			return locate(w, q["target"], e.pos)
		var best := Vector2i(-1, -1)
		for y in range(w.map.height):
			for x in range(w.map.width):
				var t := Vector2i(x, y)
				if w.map.get_tile(t) == Tiles.ORE and (best.x < 0 or w.distance(t, e.pos) < w.distance(best, e.pos)):
					best = t
		if best.x >= 0:
			return {"zone": w.map.name, "pos": best}
	for template in Data.NPCS:
		if Data.NPCS[template].get("quests", []).has(qid):
			return locate(w, template, e.pos)
	return {}


## The tile in the current map to head for to reach zone `goal`: the nearest
## way out on the shortest route there, or the harbour master when only a
## ship gets there. (-1, -1) when there is no way.
## `from`: where to measure from (the player's tile unless given).
static func way_toward(w, goal: String, from: Vector2i = Vector2i(-99999, -99999)) -> Vector2i:
	if from.x == -99999:
		from = w.player.pos
	if goal == w.map.name or not w.zones.has(goal):
		return Vector2i(-1, -1)
	var prev := {w.map.name: ""}
	var queue: Array = [w.map.name]
	while not queue.is_empty():
		var here: String = queue.pop_front()
		if here == goal:
			break
		for at in w.zones[here]["map"].exits:
			var to: String = w.zones[here]["map"].exits[at]["to"]
			if not prev.has(to) and w.zones.has(to):
				prev[to] = here
				queue.append(to)
	if not prev.has(goal):
		var master: Dictionary = locate(w, "harbour_master", from)
		return master["pos"] if not master.is_empty() and master["zone"] == w.map.name else Vector2i(-1, -1)
	var hop: String = goal
	while prev[hop] != w.map.name:
		hop = prev[hop]
	# Along an open edge, the road crossing; otherwise the closest by
	# straight-line distance (tile steps would tie along a whole edge).
	var best := Vector2i(-1, -1)
	var best_road := false
	for at in w.map.exits:
		if w.map.exits[at]["to"] != hop:
			continue
		var road: bool = w.map.get_tile(at) == Tiles.ROAD
		var closer: bool = best.x < 0 or Vector2(at - from).length_squared() < Vector2(best - from).length_squared()
		if (road and not best_road) or (road == best_road and closer):
			best = at
			best_road = road
	return best


static func _finish_quest(w, e, qid: String, npc) -> void:
	var q: Dictionary = Data.QUESTS[qid]
	if q["kind"] == "fetch":
		for i in range(int(q["count"])):
			w._take(e, q["target"])
	if q["kind"] == "visit":
		e.quests[qid]["progress"] = 1
	e.quests[qid]["state"] = "done"
	e.gold += int(q.get("gold", 0))
	var reward: String = "+%d xp, +%d gold" % [int(q.get("xp", 0)), int(q.get("gold", 0))]
	if q.has("item"):
		if not w.add_item(e, q["item"]):
			w.drop_on_ground(e.pos, q["item"], 1, 0)
		reward += ", %s" % Data.ITEMS[q["item"]]["name"]
	# The factions' quests pay in their coin too: points and reputation.
	if int(q.get("points", 0)) > 0 or int(q.get("reputation", 0)) > 0:
		var wallet: String = w.side_group(e.side)
		e.points[wallet] = int(e.points.get(wallet, 0)) + int(q.get("points", 0))
		Events.change_reputation(w, e, int(q.get("reputation", 0)))
		reward += ", +%d points, +%d reputation" % [int(q.get("points", 0)), int(q.get("reputation", 0))]
	w._emit("talk", {"text": "%s: %s (%s)" % [npc.display_name, q["done"], reward]})
	if Combat.grant_xp(e, int(q.get("xp", 0))) > 0:
		w._emit("level", {"pos": e.pos, "text": "You reached level %d!" % e.level})


static func _count_kill(w, e, template: String) -> void:
	for qid in e.quests:
		var q: Dictionary = Data.QUESTS[qid]
		var st: Dictionary = e.quests[qid]
		if st["state"] == "active" and q["kind"] == "kill" and q["target"] == template and int(st["progress"]) < int(q["count"]):
			st["progress"] = int(st["progress"]) + 1
			w._emit("info", {"text": "%s: %d/%d" % [q["name"], int(st["progress"]), int(q["count"])]})


## Notes a kill in the player's bestiary, pays out ranks and feats reached,
## and returns any bonus experience earned.
## The kills needed for each bestiary mark of a kind of creature.
static func marks_for(template: String) -> Array:
	var n: Dictionary = Data.NPCS.get(template, {})
	if n.has("marks"):
		return n["marks"]
	if n.get("boss", false):
		return Data.BOSS_MARKS
	return Data.BESTIARY_TIERS.map(func(t): return int(t[0]))


static func _record_kill(w, killer, creature) -> int:
	var id: String = creature.template
	if not killer.bestiary.has(id):
		killer.bestiary[id] = {"kills": 0, "rank": 0, "fast": false, "clean": false, "spree": false, "recent": []}
	var entry: Dictionary = killer.bestiary[id]
	entry["kills"] = int(entry["kills"]) + 1
	var bonus := 0
	var marks: Array = marks_for(id)
	while int(entry["rank"]) < Data.BESTIARY_TIERS.size() and int(entry["kills"]) >= int(marks[int(entry["rank"])]):
		var tier: Array = Data.BESTIARY_TIERS[int(entry["rank"])]
		var gold: int = int(tier[2]) * maxi(1, int(creature.level))
		entry["rank"] = int(entry["rank"]) + 1
		killer.gold += gold
		w._emit("info", {"text": "Bestiary: %s rank for the %s (+%d gold)." % [tier[1], creature.display_name, gold]})
	var feats: Array[String] = []
	if creature.first_blow_tick >= 0 and w.tick - creature.first_blow_tick <= Data.FEAT_FAST_TICKS:
		feats.append("fast")
	if not creature.hurt_player:
		feats.append("clean")
	entry["recent"].append(w.tick)
	while entry["recent"].size() > Data.FEAT_SPREE_KILLS:
		entry["recent"].pop_front()
	if entry["recent"].size() == Data.FEAT_SPREE_KILLS and w.tick - int(entry["recent"][0]) <= Data.FEAT_SPREE_TICKS and not creature.boss:
		feats.append("spree")
	for feat in feats:
		if not entry[feat]:
			entry[feat] = true
			bonus += int(creature.xp_reward)
			w._emit("info", {"text": "Feat: %s, %s (+%d xp)." % [creature.display_name, Data.FEATS[feat], int(creature.xp_reward)]})
	return bonus
