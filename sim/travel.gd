extends RefCounted
## Harbours, ships, horses and ticket prices (docs/PLAN.md 7.10, docs/MOUNTS.md).
## Moved out of sim/world.gd (docs/SPLIT.md); no rule changed. Static and
## node-free; `w` is the world.

const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")


## Harbours on the other landmass, in the order of the world spec.
static func harbours_abroad(w) -> Array:
	var found: Array = []
	for zone_name in w.zones:
		var m = w.zones[zone_name]["map"]
		if m.harbour and w.sea_land(m.landmass) != w.sea_land(w.map.landmass):
			found.append(zone_name)
	return found


## Sails to `zone_name` (a harbour town on another landmass), landing at its
## town centre. The first voyage from the Isle ends the newcomer's cap.
static func sail(w, zone_name: String, who = null) -> bool:
	var p = who if who != null else w.player
	if p == null or not w.zones.has(zone_name):
		return false
	if p.carrying != "":
		w._emit("info", {"text": "No ship will take the Relic aboard."})
		return false
	var there = w.zones[zone_name]["map"]
	# Ships put in at harbours; leaving the Isle, the captain lands you at the
	# town you chose, harbour or not (as IAO's ship does). Checked before the
	# fare is taken (a refused trip costs nothing).
	if there.town == "" or w.sea_land(there.landmass) == w.sea_land(w.map.landmass):
		return false
	# A ticket (PLAN 7.10); a newcomer's first passage off the Isle is free.
	var fare: int = ticket_price(w, w.sea_land(w.map.landmass), w.sea_land(there.landmass), p)
	if not (w.map.landmass == "isle" and p.newcomer):
		if p.gold < fare:
			w._emit("talk", {"text": "Harbour Master: A ticket is %d gold. Come back when you have it." % fare, "to": p.id})
			return false
		p.gold -= fare
		if fare > 0:
			w._emit("info", {"text": "You pay %d gold for the passage." % fare})
	var from_isle: bool = w.map.landmass == "isle"
	w.travel(zone_name, there.spawn, p)
	if from_isle and p.newcomer:
		p.newcomer = false
		w._emit("info", {"text": "You leave the Isle of First Light behind. From here on, dying costs you."})
	p.home_zone = zone_name
	return true


## The harbour master: takes the character to the other landmass. (The
## Isle's harbour master asks for a side and a home town first: Phase C,
## docs/FACTIONS.md 4.)
static func _harbour(w, e, npc) -> bool:
	# A town that will not serve you will not sell you passage either, like
	# its merchant, banker and healer (owner, 2026-12-01).
	if not w.serves(e):
		return true
	var abroad: Array = harbours_abroad(w)
	if abroad.is_empty():
		w._emit("talk", {"text": "%s: No ship sails from here today." % npc.display_name})
		return true
	# A newcomer leaving the Isle answers two questions first (FACTIONS 4).
	if w.map.landmass == "isle" and e.newcomer:
		e.harbour_ask = {"step": "town", "side": e.side}
		w._emit("question", {"text": "%s: %s" % [npc.display_name, harbour_question(w, e)["text"]]})
		return true
	if abroad.size() > 1:
		e.ask = {"kind": "sail"}
		w._emit("question", {"text": "%s: %s" % [npc.display_name, w.question(e)["text"]]})
		return true
	var to: String = abroad[0]
	w._emit("talk", {"text": "%s: All aboard for %s!" % [npc.display_name, w.zones[to]["map"].town]})
	sail(w, to, e)
	return true


## The harbour master's open question: {"text", "options": [[id, label]]},
## or empty when none is open.
static func harbour_question(w, e = null) -> Dictionary:
	var pl = e if e != null else w.player
	if pl.harbour_ask.is_empty():
		return {}
	if pl.harbour_ask["step"] == "side":
		return {"text": "Whom do you follow?", "options": [
			["concord", "The Concord"], ["unsworn", "No one: Unsworn"], ["later", "Not yet"]]}
	var options: Array = []
	for zone_name in sail_options(w, str(pl.harbour_ask["side"]), pl):
		options.append([zone_name, w.zones[zone_name]["map"].town])
	options.append(["later", "Not yet"])
	return {"text": "Where do you sail?", "options": options}


## The Mainland harbours a side may sail to from the Isle (a newcomer with
## a city of origin: that city).
static func sail_options(w, side_id: String, e = null) -> Array:
	var pl = e if e != null else w.player
	var found: Array = []
	if pl != null and pl.newcomer and pl.origin != "" and w.zones.has(pl.origin) and Data.ORIGIN_CITIES.get(pl.origin, {}).get("faction", "") == side_id:
		return [pl.origin]
	for zone_name in Data.SIDE_HOMES.get(side_id, []):
		if w.zones.has(zone_name) and w.zones[zone_name]["map"].town != "":
			found.append(zone_name)
	if found.is_empty():
		for zone_name in w.zones:
			var m = w.zones[zone_name]["map"]
			if m.harbour and w.sea_land(m.landmass) == "mainland":
				found.append(zone_name)
	return found


## Answers the open harbour question with an option id. Choosing a side
## leads to the town question; choosing a town sets the side and sails.
## "later" closes it; the question is asked again next time.
static func answer_harbour(w, option: String, e = null) -> bool:
	var pl = e if e != null else w.player
	if pl.harbour_ask.is_empty():
		return false
	if option == "later":
		pl.harbour_ask = {}
		w._emit("talk", {"text": "Harbour Master: Come back when you are ready."})
		return true
	if pl.harbour_ask["step"] == "side":
		if not Data.SIDE_HOMES.has(option):
			return false
		pl.harbour_ask = {"step": "town", "side": option}
		w._emit("question", {"text": "Harbour Master: %s" % harbour_question(w, pl)["text"]})
		return true
	if not sail_options(w, str(pl.harbour_ask["side"]), pl).has(option):
		return false
	pl.side = str(pl.harbour_ask["side"])
	pl.harbour_ask = {}
	w._emit("talk", {"text": "Harbour Master: %s it is. You sail as one who follows %s." % [w.zones[option]["map"].town, Data.SIDE_NAMES[pl.side]]})
	sail(w, option, pl)
	return true


## J: mount the best horse in the bag your level allows, or dismount. Not in
## a town, a dungeon, as a ghost, mid-fight, or while meditating or hidden.
static func try_ride(w, e) -> bool:
	if e.mounted != "":
		dismount(w, e, "You dismount.")
		return true
	if e.sailing:
		w._tell(e, "Not in a boat.")
		return false
	if not e.alive or e.ghost:
		return false
	var best := ""
	for id in e.inventory:
		var item: Dictionary = Data.ITEMS.get(id, {})
		if item.get("mount", false) and e.level >= int(item.get("level", 1)):
			if best == "" or int(item["price"]) > int(Data.ITEMS[best]["price"]):
				best = id
	if best == "":
		w._tell(e, "You have no horse you can ride.")
		return false
	if w.map.is_safe(e.pos):
		w._tell(e, "Not in town: lead your horse out first.")
		return false
	if w.map.kind == "floor":
		w._tell(e, "No horse goes down there.")
		return false
	if w.tick - e.last_fight < Data.CALM_TICKS / 2:
		w._tell(e, "Not in the middle of a fight.")
		return false
	e.meditating = false
	e.hidden = false
	e.mounted = best
	w._tell(e, "You mount your %s." % str(Data.ITEMS[best]["name"]).to_lower())
	w._emit("mount", {"pos": e.pos, "id": e.id, "on": true})
	return true


static func dismount(w, e, why: String) -> void:
	if e.mounted == "":
		return
	e.mounted = ""
	w._tell(e, why)
	w._emit("mount", {"pos": e.pos, "id": e.id, "on": false})


## A passage's price between two landmasses, less your faction's reputation
## discount in its own towns.
static func ticket_price(w, from_land: String, to_land: String, e) -> int:
	var key_pair: Array = [w.sea_land(from_land), w.sea_land(to_land)]
	key_pair.sort()
	var price: int = int(Data.TICKET_PRICES.get("%s|%s" % key_pair, 500))
	if e != null and w.map.side in ["concord", "host"] and w.side_group(e.side) == w.map.side:
		price = int(round(price * (1.0 - Data.TICKET_REPUTATION * Combat.reputation_share(e))))
	return price


## The best boat a character carries and can handle (its level and
## Navigation), or ""; `ship_only` for the open sea (PLAN 7.10).
static func _boat_of(w, e, ship_only: bool = false) -> String:
	var best := ""
	for id in e.inventory:
		var item: Dictionary = Data.ITEMS.get(id, {})
		if not item.get("boat", false) or (ship_only and not item.get("ship", false)):
			continue
		if e.level < int(item.get("level", 1)) or int(e.skills.get("navigation", 0)) < int(item.get("nav", 0)):
			continue
		if best == "" or float(item.get("speed", 1.0)) < float(Data.ITEMS[best].get("speed", 1.0)):
			best = id
	return best
