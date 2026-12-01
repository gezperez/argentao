extends RefCounted
## The reasoner's inputs (docs/AI.md 3.2, step A4): one function per input,
## (w, e, p) -> float, where p is what e saw this decision (Senses.look).
## The `who_` functions name an option's target and return an entity; they
## may read what an input left in p (keys starting with "_").
## Never preload sim/world.gd here.

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Events = preload("res://sim/events.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const Memory = preload("res://sim/ai/memory.gd")


static func foes_on_me(w, e, p: Dictionary) -> float:
	return float(p["foes"].size())


static func hp_share(w, e, p: Dictionary) -> float:
	return float(e.hp) / float(maxi(1, e.max_hp))


static func red_potions(w, e, p: Dictionary) -> float:
	return float(int(e.inventory.get("red_potion", 0)))


## The health share it flees below: the bold go lower.
static func flee_at(w, e, p: Dictionary) -> float:
	return Profiles.FLEE_AT * (1.2 - e.bold)


## Its current target: alive, harmable, not at peace with it, in reach.
static func target_valid(w, e, p: Dictionary) -> float:
	var current = w.entities.get(e.target_id) if e.target_id >= 0 else null
	return 1.0 if current != null and current.alive and w._can_harm(e, current) and not w.peaceful(e, current) \
			and w.distance(e.pos, current.pos) <= Profiles.HUNT_RADIUS + 4 else 0.0


## On its way to town with an errand, or on its way back and still far.
static func errand_under_way(w, e, p: Dictionary) -> float:
	if e.activity == "town" and e.errand != "":
		return 1.0
	return 1.0 if e.activity == "return" and w.distance(e.pos, e.home) > Profiles.ROAM_RADIUS / 2 else 0.0


## Its leader's target, when it may fight it too (kept in p for who_).
static func leader_target(w, e, p: Dictionary) -> float:
	var l = leader(w, e)
	if l == null:
		return 0.0
	var lt = w.entities.get(l.target_id) if l.target_id >= 0 else null
	if lt != null and lt.alive and w._can_harm(e, lt) and not w.peaceful(e, lt):
		p["_leader_target"] = lt
		return 1.0
	return 0.0


static func leader_far(w, e, p: Dictionary) -> float:
	var l = leader(w, e)
	return 1.0 if l != null and w.distance(e.pos, l.pos) > 4 else 0.0


static func ally_foe(w, e, p: Dictionary) -> float:
	return 1.0 if p["ally_foe"] != null else 0.0


## In a party (the leader too) it always helps; otherwise loyalty decides,
## with a roll.
static func party_or_loyal(w, e, p: Dictionary) -> float:
	return 1.0 if e.party >= 0 or w.rng.randf() < 0.4 + e.loyal * 0.6 else 0.0


## Literally `e.activity == "fight"`.
static func fighting(w, e, p: Dictionary) -> float:
	return 1.0 if e.activity == "fight" else 0.0


static func caster(w, e, p: Dictionary) -> float:
	return 1.0 if e.max_mana > 0 else 0.0


## Under a third of its mana.
static func mana_short(w, e, p: Dictionary) -> float:
	return 1.0 if e.mana < e.max_mana / 3 else 0.0


static func meditating(w, e, p: Dictionary) -> float:
	return 1.0 if e.meditating else 0.0


static func resting(w, e, p: Dictionary) -> float:
	return 1.0 if e.activity == "rest" else 0.0


## Someone it dares attack (the courage rule; kept in p for who_).
static func brave(w, e, p: Dictionary) -> float:
	var c = brave_enough(w, e, p, hp_share(w, e, p))
	if c == null:
		return 0.0
	p["_brave"] = c
	return 1.0


static func event_here(w, e, p: Dictionary) -> float:
	return 1.0 if Events.answers(w, e) else 0.0


static func needs_town(w, e, p: Dictionary) -> float:
	return 1.0 if _needs_town(w, e) else 0.0


## How many tiles beyond its roaming radius it stands.
static func beyond_roam(w, e, p: Dictionary) -> float:
	return float(w.distance(e.pos, e.home) - Profiles.ROAM_RADIUS)


static func pile(w, e, p: Dictionary) -> float:
	return 1.0 if p["pile"].x >= 0 else 0.0


static func prey(w, e, p: Dictionary) -> float:
	return 1.0 if p["prey"] != null else 0.0


## Its prey is not too strong for where it died lately (AI A4b).
static func prey_allowed(w, e, p: Dictionary) -> float:
	return 0.0 if Memory.too_soon(w, e, p["prey"].level) else 1.0


## With gold to bank and a banker in this town (the town trip's "if").
static func gold_to_bank(w, e, p: Dictionary) -> float:
	return 1.0 if e.gold > (9000 if e.rich else 800) and w.town_spots().has("banker") else 0.0


# --- targets -------------------------------------------------------------------

static func who_first_foe(w, e, p: Dictionary):
	return p["foes"][0]


static func who_leader_target(w, e, p: Dictionary):
	return p["_leader_target"]


static func who_ally_foe(w, e, p: Dictionary):
	return p["ally_foe"]


static func who_brave(w, e, p: Dictionary):
	return p["_brave"]


static func who_prey(w, e, p: Dictionary):
	return p["prey"]


# --- helpers (the old Brain's) ----------------------------------------------------

## The leader of its party when that is someone else, alive and here.
## Clears e.party when the leader is gone.
static func leader(w, e):
	if e.party < 0 or e.party == e.id:
		return null
	var l = w.entities.get(e.party)
	if l == null or not l.alive:
		e.party = -1
		return null
	return l


## Short of potions or carrying a full bag, with a town here that serves it.
static func _needs_town(w, e) -> bool:
	if w.map.town == "" or w.enemy_town(e) or not w.town_spots().has("merchant"):
		return false
	var low: bool = int(e.inventory.get("red_potion", 0)) < maxi(2, int(e.kit.get("red", 6)) / 3)
	var full: bool = e.inventory.size() >= Data.MAX_STACKS - 3
	var price: int = Combat.buy_price(e, "red_potion")
	return (low and e.gold >= price * 3) or full


## The courage rule (PEOPLE 6.6): its level and health, with its friends
## near, against the enemy's with theirs. Bold ones take worse odds; an
## Unsworn picks on another of its own side only when greedy and much the
## stronger. Returns the character to attack, or null.
static func brave_enough(w, e, seen: Dictionary, share: float):
	if share < Profiles.REST_BELOW:
		return null
	var need: float = 1.3 - 0.6 * e.bold
	var mine: float = float(e.level) * share * float(1 + int(seen["allies"]))
	for c in seen["enemies"]:
		var theirs: float = float(c.level) * (float(c.hp) / float(maxi(1, c.max_hp))) * float(maxi(1, int(seen["hostiles"])))
		var bar: float = need
		if not w.enemies(e, c):
			if e.greedy <= 0.5:
				continue
			bar += 0.4
		if mine / maxf(1.0, theirs) >= bar:
			return c
	return null
