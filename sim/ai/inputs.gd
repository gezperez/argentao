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
const Group = preload("res://sim/ai/group.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Towns = preload("res://sim/towns.gd")
const Dice = preload("res://sim/dice.gd")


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


# --- teams (docs/AI.md T1) ------------------------------------------------------

static func in_team(w, e, p: Dictionary) -> float:
	return 1.0 if e.group >= 0 else 0.0


## In a team it does not lead.
static func follower(w, e, p: Dictionary) -> float:
	var g = w.groups.get(e.group)
	return 1.0 if g != null and int(g["leader"]) != e.id else 0.0


## Told to wait here.
static func holding(w, e, p: Dictionary) -> float:
	var g = w.groups.get(e.group)
	return 1.0 if g != null and bool(g["hold"]) else 0.0


## Its leader is in another zone.
static func leader_elsewhere(w, e, p: Dictionary) -> float:
	var l = Group.leader_of(w, e)
	return 1.0 if l != null and w.zone_of(l.id) != w.map.name else 0.0


## How many tiles further than TEAM_LEASH from its leader it stands (0 or
## less: within; nothing when the leader is in another zone).
static func beyond_leash(w, e, p: Dictionary) -> float:
	return float(_leader_gap(w, e) - Data.TEAM_LEASH)


## Three tiles or more from its leader (docs/FIXES.md F2: no places, so
## nothing to circle round to).
static func off_leader(w, e, p: Dictionary) -> float:
	return 1.0 if _leader_gap(w, e) >= 3 else 0.0


## How far its leader is, read live (the team's anchor is half a second
## old); 0 with no leader or one in another zone.
static func _leader_gap(w, e) -> int:
	var l = Group.leader_of(w, e)
	if l == null or w.zone_of(l.id) != w.map.name:
		return 0
	return w.distance(e.pos, l.pos)


# --- invitations (docs/AI.md T3) --------------------------------------------------

static func sociable(w, e, p: Dictionary) -> float:
	return e.sociable


## Free to ask: roaming or hunting, nothing on it, and three minutes since
## it last asked anyone.
static func may_invite(w, e, p: Dictionary) -> float:
	if not str(e.mind.get("why", "")) in ["roam", "hunt"] or not p["foes"].is_empty():
		return 0.0
	return 1.0 if w.tick - int(e.mind.get("asked_at", -Group.ASK_EVERY_TICKS)) >= Group.ASK_EVERY_TICKS else 0.0


## Someone to ask (kept in p for the invite): Group.invitee.
static func invite_candidate(w, e, p: Dictionary) -> float:
	var near: Array = []
	Senses.near(w, e.pos, Group.ASK_RANGE, Senses.CHARS, near)
	var c = Group.invitee(w, e, near)
	if c == null:
		return 0.0
	p["_invitee"] = c
	return 1.0


## Its team role is front (T4).
static func is_front(w, e, p: Dictionary) -> float:
	return 1.0 if Group.role(e) == "front" else 0.0


## Time to sit (T4): the team rests (its AI leader says so), or it is hurt
## and its leader has stood still a moment.
static func team_rest_due(w, e, p: Dictionary) -> float:
	var g = w.groups.get(e.group)
	if g == null:
		return 0.0
	if str(g.get("intent", "hunt")) == "rest":
		return 1.0
	var leader = Group.leader_of(w, e)
	if leader == null or leader == e:
		return 0.0
	return 1.0 if e.hp < e.max_hp * Profiles.REST_BELOW and w.tick - leader.moved_tick >= Group.STILL_TICKS else 0.0


## May it go to town (T4)? Alone, always; in a team, when its leader stands
## in a town here, when it has been short of potions in the field for two
## minutes, or, leading, when the team is to resupply.
static func town_allowed(w, e, p: Dictionary) -> float:
	var g = w.groups.get(e.group)
	if g == null:
		return 1.0
	var leader = Group.leader_of(w, e)
	if leader == e:
		return 1.0 if str(g.get("intent", "hunt")) == "resupply" else 0.0
	if leader != null and w.zone_of(leader.id) == w.map.name and w.map.is_safe(leader.pos):
		return 1.0
	if e.mind.has("short_since") and w.tick - int(e.mind["short_since"]) >= Group.POTIONS_ALONE_TICKS:
		return 1.0
	return 0.0


## Guarding the bag of a fallen player here (T4).
static func guarding(w, e, p: Dictionary) -> float:
	var g = w.groups.get(e.group)
	return 1.0 if g != null and g.has("guard") and str(g["guard"]["zone"]) == w.map.name and int(g["leader"]) != e.id else 0.0


## The team's focus, when it may fight it here (kept in p for who_).
static func focus_valid(w, e, p: Dictionary) -> float:
	var g = w.groups.get(e.group)
	if g == null:
		return 0.0
	var focus: int = Group.focus_now(w, g)
	if focus < 0:
		return 0.0
	var f = w.entities.get(focus)
	if f != null and f.alive and w._can_harm(e, f) and not w.peaceful(e, f):
		p["_focus"] = f
		return 1.0
	return 0.0


static func ally_foe(w, e, p: Dictionary) -> float:
	return 1.0 if p["ally_foe"] != null else 0.0


## In a team (the leader too) it always helps; otherwise loyalty decides,
## with a roll.
static func party_or_loyal(w, e, p: Dictionary) -> float:
	return 1.0 if e.group >= 0 or Dice.unit(w.rng) < 0.4 + e.loyal * 0.6 else 0.0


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


## With gold to bank and a banker in this town (the town trip's "if").
static func gold_to_bank(w, e, p: Dictionary) -> float:
	return 1.0 if e.gold > (9000 if e.rich else 800) and Towns.town_spots(w).has("banker") else 0.0


# --- targets -------------------------------------------------------------------

static func who_first_foe(w, e, p: Dictionary):
	return p["foes"][0]


static func who_focus(w, e, p: Dictionary):
	return p["_focus"]


static func who_ally_foe(w, e, p: Dictionary):
	return p["ally_foe"]


static func who_brave(w, e, p: Dictionary):
	return p["_brave"]


static func who_prey(w, e, p: Dictionary):
	return p["prey"]


# --- helpers (the old Brain's) ----------------------------------------------------

## Short of potions or carrying a full bag, with a town here that serves it.
static func _needs_town(w, e) -> bool:
	return Group.needs_town(w, e)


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
			# Its own side: only a greedy one picks on it, and the Ember
			# Host's members need no greed (their rank is kills of anyone).
			if e.greedy <= 0.5 and e.side != "host":
				continue
			bar += 0.4
		if mine / maxf(1.0, theirs) >= bar:
			return c
	return null
