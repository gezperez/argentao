extends RefCounted
## Combat and progression formulas. Pure functions over entities.

const SKILL_CAP := 100


static func hit_chance(attacker, defender) -> float:
	var diff: int = int(attacker.skills["melee"]) - int(defender.skills["evasion"])
	return clampf(0.6 + diff * 0.01, 0.1, 0.95)


## Returns the damage dealt, or -1 on a miss.
static func roll_melee(rng: RandomNumberGenerator, attacker, defender) -> int:
	if rng.randf() > hit_chance(attacker, defender):
		return -1
	var raw: int = rng.randi_range(attacker.min_hit, attacker.max_hit)
	return maxi(1, raw - int(defender.armor))


## Skills rise by use; the higher the skill, the rarer the gain.
static func try_raise(rng: RandomNumberGenerator, e, skill: String) -> bool:
	var v: int = int(e.skills[skill])
	if v >= SKILL_CAP:
		return false
	var chance: float = 0.25 / (1.0 + float(v) / 20.0)
	if rng.randf() < chance:
		e.skills[skill] = v + 1
		return true
	return false


static func xp_for_level(level: int) -> int:
	return int(round(60.0 * pow(float(level), 1.5)))


## Adds experience and applies level-ups. Returns the number of levels gained.
static func grant_xp(e, amount: int) -> int:
	e.xp += amount
	var gained := 0
	while e.xp >= xp_for_level(e.level):
		e.xp -= xp_for_level(e.level)
		e.level += 1
		e.max_hp += 10
		e.max_mana += 5
		e.min_hit += 1
		e.max_hit += 1
		e.hp = e.max_hp
		e.mana = e.max_mana
		gained += 1
	return gained
