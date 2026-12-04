#!/bin/bash
# What tools/test_all.sh runs of the C++ side (docs/ENGINE.md E0, E1): the
# engine's own tests, Godot's load of the extension, and the two engines'
# hashes of every content table and map (tools/content_hash.gd against the
# C++ content_hash). Skips, saying so, when the library is not built
# (tools/build_native.sh).
cd "$(dirname "$0")/.." || exit 1
if [ ! -x engine/build/engine_tests ] || ! ls native/bin/libargentao.* > /dev/null 2>&1; then
	echo "native: not built, skipped (tools/build_native.sh)"
	exit 0
fi
status=0
# A binary older than the sources makes every shadow below fail in confusing ways ("cannot do yet ... characters"): say it first.
if [ -n "$(find engine/src engine/include -newer engine/build/zone_shadow \( -name '*.cpp' -o -name '*.h' \) 2>/dev/null | head -1)" ]; then
	echo "native: engine/build is older than engine/src: rebuild first (tools/build_native.sh, or make in engine/build)"
	exit 1
fi
engine/build/engine_tests || status=1
godot --headless --path . --script res://tests/native_check.gd 2>&1 | grep -E "^native|ERROR"
[ "${PIPESTATUS[0]}" = 0 ] || status=1
tmp=$(mktemp -d)
engine/build/content_hash . > "$tmp/cpp.txt"
godot --headless --path . --script res://tools/content_hash.gd 2>&1 | grep -E "^(content|maps)/" > "$tmp/gd.txt"
if [ -s "$tmp/cpp.txt" ] && cmp -s "$tmp/cpp.txt" "$tmp/gd.txt"; then
	echo "native: $(wc -l < "$tmp/cpp.txt" | tr -d ' ') tables and maps hash the same in both engines"
else
	echo "native: the two engines hash content differently:"
	diff "$tmp/cpp.txt" "$tmp/gd.txt" | head -5
	status=1
fi
# E2: the C++ loader reads a save of the bench world (300 ticks) and writes the
# dump of docs/ENGINE.md 4.3; it must equal the dump GDScript wrote of the
# world at the moment of the save.
SAVE_OUT="$tmp/save.json" DUMP_OUT="$tmp/gd_dump.txt" EXTRA_OUT="$tmp/gd_extra.txt" godot --headless --path . --script res://tools/save_dump.gd > /dev/null 2>&1
if engine/build/load_dump . "$tmp/save.json" > "$tmp/cpp_dump.txt" && [ -s "$tmp/gd_dump.txt" ] && cmp -s "$tmp/cpp_dump.txt" "$tmp/gd_dump.txt"; then
	echo "native: the C++ loader's dump of a save equals GDScript's ($(wc -l < "$tmp/gd_dump.txt" | tr -d ' ') lines)"
else
	echo "native: the C++ loader's dump of a save differs from GDScript's:"
	diff "$tmp/cpp_dump.txt" "$tmp/gd_dump.txt" | head -5
	status=1
fi
# The rest of the save (delays, piles on the ground, worked tiles) the same way.
if engine/build/load_dump . "$tmp/save.json" extra > "$tmp/cpp_extra.txt" && [ -s "$tmp/gd_extra.txt" ] && cmp -s "$tmp/cpp_extra.txt" "$tmp/gd_extra.txt"; then
	echo "native: delays, piles and worked tiles of a save equal GDScript's ($(wc -l < "$tmp/gd_extra.txt" | tr -d ' ') lines)"
else
	echo "native: delays, piles or worked tiles of a save differ from GDScript's:"
	diff "$tmp/cpp_extra.txt" "$tmp/gd_extra.txt" | head -5
	status=1
fi
# The dice (E2): sim/dice.gd's four draws against the C++ ones, 1,000 rounds
# of each from five seeds, results bit for bit and the state after each.
for seed in 1 7 -5 9223372036854775807 -9223372036854775807; do
	engine/build/dice_dump "$seed" 1000 > "$tmp/cpp_dice.txt"
	SEED=$seed DRAWS=1000 godot --headless --path . --script res://tools/dice_dump.gd 2>&1 | grep -E "^(seed|between|unit|normal)" > "$tmp/gd_dice.txt"
	if ! { [ -s "$tmp/gd_dice.txt" ] && cmp -s "$tmp/cpp_dice.txt" "$tmp/gd_dice.txt"; }; then
		echo "native: the C++ dice differ from GDScript's (seed $seed):"
		diff "$tmp/cpp_dice.txt" "$tmp/gd_dice.txt" | head -3
		status=1
		dice_bad=1
	fi
done
[ -n "$dice_bad" ] || echo "native: the C++ dice draw like GDScript's (5 seeds, 1,000 rounds of 5 draws each)"
# E4a: the interned numbers of skills, effects and slots (the order of their
# content files) are the same in both engines.
engine/build/intern_dump . > "$tmp/cpp_intern.txt"
godot --headless --path . --script res://tools/intern_dump.gd 2>&1 | grep -E "^(skill_labels|effects|slots) " > "$tmp/gd_intern.txt"
if [ -s "$tmp/cpp_intern.txt" ] && cmp -s "$tmp/cpp_intern.txt" "$tmp/gd_intern.txt"; then
	echo "native: skills, effects and slots are numbered alike in both engines ($(wc -l < "$tmp/gd_intern.txt" | tr -d ' ') names)"
else
	echo "native: the two engines number skills, effects or slots differently:"
	diff "$tmp/cpp_intern.txt" "$tmp/gd_intern.txt" | head -5
	status=1
fi
# E4a: the combat formulas of sim/combat.gd in C++ replay the small recording
# (tests/data/e4_small.rec.gz: melee, shots and shield tries of every class and
# race): same chances, same results, same dice. tools/record_e4.sh replays the
# big one.
for rec in tests/data/e4_small.rec.gz tests/data/e5_small.rec.gz tests/data/e6_small.rec.gz tests/data/e6f_small.rec.gz tests/data/e6g_small.rec.gz tests/data/e7a_small.rec.gz tests/data/e7a_zones.rec.gz tests/data/e7a_ladder.rec.gz; do
	if [ -x engine/build/replay ] && engine/build/replay . "$rec" > "$tmp/replay.txt"; then
		echo "native: $rec: $(tail -1 "$tmp/replay.txt")"
	else
		echo "native: the replay of $rec differs:"
		head -6 "$tmp/replay.txt"
		status=1
	fi
done
# E6g: the decision shadow. The bench world runs in GDScript for 300 ticks; every 8th adventurer's whole tick (reflexes, logout,
# decision, action) goes through the extension into the C++ assembly, which must come out the same. tools/decision_shadow.gd has
# the long runs (WARM, TICKS, EVERY).
TICKS=300 EVERY=8 godot --headless --path . --script res://tools/decision_shadow.gd 2>&1 < /dev/null | grep -E "^shadow: [0-9]+ ticks|^shadow: tick" | head -4 > "$tmp/shadow.txt"
if grep -q " 0 differ" "$tmp/shadow.txt"; then
	echo "native: $(cat "$tmp/shadow.txt")"
else
	echo "native: the decision shadow differs:"
	cat "$tmp/shadow.txt"
	status=1
fi
# E7a: the zone shadow. A creature-only zone runs in GDScript; its save goes to the C++ zone step, which runs the same ticks over its
# own rows; the dumps of the zone must be equal (tools/zone_shadow.gd: SCENE, SLEEP, WARM, TICKS).
if [ -x engine/build/zone_shadow ]; then
	for variant in "SLEEP=1" "SLEEP=0" "SLEEP=0 SCENE=far" "SLEEP=1 SCENE=far WARM=40" "KILLS=11 SLEEP=1 SCENE=far WARM=40 TICKS=1500" "KILLS=9 RANDOM=0 SLEEP=0 TICKS=1500" "KILLS=40 SLEEP=1 TICKS=7000" "SCENE=watched SLEEP=1 TICKS=600" "SCENE=watched SLEEP=0 KILLS=13 RANDOM=0 TICKS=1500" "SCENE=soldiers SLEEP=0 WARM=0 GAP=7 TICKS=19" "SCENE=soldiers SLEEP=0 WARM=0 GAP=6 SOLDIERS=10 TICKS=16 SEED=4" "SCENE=soldiers SLEEP=0 WARM=10 GAP=6 SOLDIERS=10 TICKS=3000 SOLDIER_HP=200 SEED=4" "SCENE=soldiers SLEEP=0 WARM=0 GAP=7 SOLDIERS=8 TICKS=3000 SOLDIER_HP=40 SEED=9 KILLS=50" "SCENE=soldiers SLEEP=0 WARM=0 GAP=6 SOLDIERS=10 TICKS=3000 SOLDIER_HP=120 SEED=4 CAMP_A=concord_soldier CAMP_B=ember_soldier" "SCENE=soldiers SLEEP=0 WARM=5 GAP=7 SOLDIERS=8 TICKS=4000 SOLDIER_HP=200 SEED=9 CAMP_A=ember_raider CAMP_B=concord_soldier" "SCENE=hunted SLEEP=0 WARM=0 TICKS=400" "SCENE=hunted SLEEP=0 WARM=0 TICKS=3000 PLAYER_HP=3000 SEED=2 KILLS=30" "SCENE=hunted SLEEP=0 WARM=10 TICKS=2000 PLAYER_HP=3000 SEED=9 PX=10 PY=10" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=0 ADV=1 SEED=5" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=0 ADV=1 SEED=8" "SCENE=adventurers SLEEP=0 WARM=300 TICKS=3000 CREATURES=0 ADV=1 SEED=11" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=229 CLASSES=warrior ADV=1 SEED=5" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=69 CLASSES=warrior ADV=1 SEED=7" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2000 CLASSES=warrior ADV=1 ADV_HP=3000 SEED=5" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2000 CLASSES=warrior ADV=1 ADV_HP=3000 SEED=9" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=10 ADV=3 ADV_SIDES=concord,host CLASSES=warrior ADV_HP=3000 PX=20 PY=14 SEED=5" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=10 ADV=3 ADV_SIDES=concord,host CLASSES=warrior ADV_HP=3000 PX=20 PY=14 SEED=8" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=30 ADV=1 CLASSES=warrior ADV_HP=40 SEED=5" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=30 ADV=1 CLASSES=warrior ADV_HP=40 SEED=7" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=30 ADV=1 CLASSES=warrior ADV_HP=3000 SEED=3" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=30 ADV=1 CLASSES=warrior ADV_HP=3000 SEED=9" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=40 ADV=1 CLASSES=warrior ADV_HP=120 SEED=13" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=30 ADV=1 CLASSES=hunter ADV_HP=60 SEED=3" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=10 ADV=3 ADV_SIDES=concord,host CLASSES=hunter,warrior ADV_HP=3000 PX=20 PY=14 SEED=8" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=0 ADV=2 ADV_SIDES=concord,host CLASSES=hunter ADV_HP=3000 PX=20 PY=14 SEED=6" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=30 ADV=1 CLASSES=mage ADV_HP=3000 SEED=9" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=30 ADV=1 CLASSES=paladin ADV_HP=3000 SEED=6" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=30 ADV=1 CLASSES=wanderer ADV_HP=3000 SEED=7" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=30 ADV=1 CLASSES=mage ADV_HP=60 SEED=3" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=10 ADV=3 ADV_SIDES=concord,host ADV_HP=3000 PX=20 PY=14 CLASSES=mage,cleric,hunter SEED=8" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=12 ADV=3 ADV_SIDES=concord,host ADV_HP=3000 PX=20 PY=14 CLASSES=mage SEED=6" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=30 ADV=1 CLASSES=cleric ADV_HP=50 SEED=42" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=14 ADV=3 ADV_SIDES=concord,concord ADV_HP=120 PX=20 PY=14 SEED=54 CLASSES=cleric,paladin,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=14 ADV=3 ADV_SIDES=concord,concord ADV_HP=120 PX=20 PY=14 SEED=57 CLASSES=cleric,paladin,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=30 ADV=3 ADV_SIDES=concord,concord ADV_HP=2000 KINDS=thornback,rock_golem,vault_guard,tide_crab,rootwarden,spider,bandit SEED=14 CLASSES=warrior,paladin,mage PX=20 PY=14" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=1500 CREATURES=30 ADV=3 ADV_SIDES=concord,concord ADV_HP=2000 KINDS=thornback,rock_golem,vault_guard,tide_crab,rootwarden,spider,bandit SEED=13 CLASSES=warrior,paladin,mage PX=20 PY=14" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=0 ADV=3 ADV_SIDES=concord,concord ADV_HP=120 PX=20 PY=14 SEED=54 SOCIABLE=0.95 CLASSES=cleric,paladin,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=14 ADV=3 ADV_SIDES=concord,concord ADV_HP=400 PX=20 PY=14 SEED=2 SOCIABLE=0.95 CLASSES=cleric,paladin,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=24 ADV=4 ADV_SIDES=concord,concord ADV_HP=100 PX=20 PY=14 SEED=8 SOCIABLE=0.95 CLASSES=warrior,paladin,cleric,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=7500 CREATURES=24 ADV=4 ADV_SIDES=concord,concord ADV_HP=60 PX=20 PY=14 SEED=12 SOCIABLE=0.95 CLASSES=warrior,paladin,cleric,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=8 ADV=6 ADV_SIDES=concord,concord,host,host,concord,host ADV_HP=300 PX=20 PY=14 SEED=22 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=8 ADV=6 ADV_SIDES=concord,concord,host,host,concord,host ADV_HP=300 PX=20 PY=14 SEED=23 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric,mage" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=2500 CREATURES=6 ADV=4 ADV_SIDES=concord,concord,host,host ADV_HP=250 PX=20 PY=14 SEED=5 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=cleric,cleric,mage,cleric LEVEL=100 ADV_HP=1500 PX=20 PY=14 SEED=56 SOCIABLE=0.95" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=cleric,cleric,mage,cleric LEVEL=100 MAGIC=100 LEARN=hallowed_ground,second_skin,hailfall ADV_HP=1500 PX=20 PY=14 SOCIABLE=0.95 SEED=70" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=cleric,cleric,mage,cleric LEVEL=100 MAGIC=100 LEARN=hallowed_ground,second_skin,hailfall ADV_HP=1500 PX=20 PY=14 SOCIABLE=0.95 SEED=75" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=cleric,cleric,mage,cleric LEVEL=100 MAGIC=100 LEARN=hallowed_ground,second_skin,hailfall ADV_HP=1500 PX=20 PY=14 SOCIABLE=0.95 SEED=77" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=20 ADV=4 ADV_SIDES=concord,host,concord,host CLASSES=mage,mage,cleric,cleric LEVEL=100 MAGIC=100 LEARN=hallowed_ground,hailfall,envenom,blind ADV_HP=1200 PX=20 PY=14 SOCIABLE=0.95 SEED=101" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=20 ADV=4 ADV_SIDES=concord,host,concord,host CLASSES=mage,mage,cleric,cleric LEVEL=100 MAGIC=100 LEARN=hallowed_ground,hailfall,envenom,blind ADV_HP=1200 PX=20 PY=14 SOCIABLE=0.95 SEED=105" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=5 ADV_SIDES=concord,concord,host,host,concord CLASSES=paladin,paladin,cleric,mage,paladin LEVEL=40 ADV_HP=900 PX=20 PY=14 SOCIABLE=0.95 SEED=24" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=5 ADV_SIDES=concord,concord,host,host,concord CLASSES=paladin,paladin,cleric,mage,paladin LEVEL=40 ADV_HP=900 PX=20 PY=14 SOCIABLE=0.95 SEED=31" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=warrior,hunter,gladiator,warrior LEVEL=40 ADV_HP=250 PX=20 PY=14 SOCIABLE=0.95 SEED=10" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=warrior,hunter,gladiator,warrior LEVEL=40 ADV_HP=250 PX=20 PY=14 SOCIABLE=0.95 SEED=14" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=warrior,hunter,gladiator,warrior LEVEL=40 ADV_HP=250 PX=20 PY=14 SOCIABLE=0.95 SEED=22" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=warrior,hunter,gladiator,warrior LEVEL=40 ADV_HP=250 PX=20 PY=14 SOCIABLE=0.95 SEED=23" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=warrior,hunter,gladiator,warrior LEVEL=40 ADV_HP=250 PX=20 PY=14 SOCIABLE=0.95 SEED=17" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3500 CREATURES=40 ADV=4 ADV_SIDES=concord,concord CLASSES=warrior,hunter,gladiator,warrior LEVEL=40 ADV_HP=250 PX=20 PY=14 SOCIABLE=0.95 SEED=15" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,host,concord,host ADV_HP=400 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric LEVEL=40 ARMY=dawn_guard ARMY_KILLS=299 SEED=8" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,host,concord,host ADV_HP=400 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric LEVEL=40 ARMY=ember_host ARMY_KILLS=499 SEED=17" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,host,concord,host ADV_HP=400 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric LEVEL=40 ARMY=dawn_guard ARMY_KILLS=399 SEED=5" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,host,concord,host ADV_HP=400 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric LEVEL=40 ARMY=dawn_guard ARMY_KILLS=399 SEED=12" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,unsworn,host,unsworn ADV_HP=400 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric LEVEL=40 SEED=8" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,unsworn,host,unsworn ADV_HP=400 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,cleric LEVEL=40 SEED=11" "SLEEP=0 KILLS=9 RANDOM=0 TICKS=1500 LADDER=3" "SLEEP=1 SCENE=far WARM=40 TICKS=1500 KILLS=11 LADDER=3" "SLEEP=0 TICKS=2500 KILLS=7 LADDER=2" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=30 ADV=3 ADV_SIDES=concord,concord ADV_HP=2000 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,mage LEVEL=20 LADDER=1 AWAY=1 SEED=14" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=30 ADV=3 ADV_SIDES=concord,concord ADV_HP=2000 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,mage LEVEL=20 LADDER=2 AWAY=1 SEED=14" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=30 ADV=3 ADV_SIDES=concord,concord ADV_HP=2000 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,mage LEVEL=20 LADDER=3 AWAY=1 SEED=14" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,concord ADV_HP=2000 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,mage LEVEL=40 ADV_SOLDIERS=6 ADV_CAMP=host_guard AWAY=1 SEED=8" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,concord ADV_HP=2000 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,mage LEVEL=40 ADV_SOLDIERS=6 ADV_CAMP=host_guard AWAY=1 SEED=3" "SCENE=adventurers SLEEP=0 WARM=0 TICKS=3000 CREATURES=6 ADV=4 ADV_SIDES=concord,concord ADV_HP=2000 PX=20 PY=14 SOCIABLE=0.95 CLASSES=warrior,paladin,hunter,mage LEVEL=40 ADV_SOLDIERS=6 ADV_CAMP=host_guard AWAY=1 SEED=21"; do
		zs="$tmp/zs"; rm -rf "$zs"; mkdir -p "$zs"
		env $variant OUT="$zs" godot --headless --path . --script res://tools/zone_shadow.gd > "$zs/gd.log" 2>&1 < /dev/null
		if engine/build/zone_shadow . "$zs" > "$zs/cpp.txt" 2> "$zs/err.txt" && [ -s "$zs/gd_dump.txt" ] && cmp -s "$zs/cpp.txt" "$zs/gd_dump.txt"; then
			echo "native: zone shadow ($variant): $(grep '^zone shadow' "$zs/gd.log" | cut -c14-)"
			# A creature with no side has faction -1 on its row ("-" in the dump); a soldier has its side's name (the loader once made it 0).
			case "$variant" in
			*ADV_SOLDIERS*) grep -q "^row [0-9]* .* faction host " "$zs/cpp.txt" && grep -q "^row [0-9]* .* faction - " "$zs/cpp.txt" || { echo "native: the rows' factions are wrong with soldiers among the adventurers"; status=1; } ;;
			*soldiers*) grep -q "^row [0-9]* .* faction concord " "$zs/cpp.txt" && grep -q "^row [0-9]* .* faction host " "$zs/cpp.txt" && grep -q "^row [0-9]* .* faction - " "$zs/cpp.txt" || { echo "native: the rows' factions are wrong in the soldiers scene"; status=1; } ;;
			*) grep -q "^row [0-9]* .* faction - " "$zs/cpp.txt" && ! grep -q "^row [0-9]* .* faction [a-z]" "$zs/cpp.txt" || { echo "native: creatures with no side do not have faction -1 on their rows ($variant)"; status=1; } ;;
			esac
		else
			echo "native: the zone shadow ($variant) differs:"
			cat "$zs/err.txt"; diff "$zs/cpp.txt" "$zs/gd_dump.txt" | head -6
			status=1
		fi
	done
fi
# E7a e1a: the percept shadow. The bench world runs 600 ticks in GDScript; for every adventurer what Senses.look and foes_on see
# (foes, an ally's foe, prey, enemies, allies, hostiles, the pile to loot) must equal what the C++ rows give (tools/percept_dump.gd: WARM, SEED).
if [ -x engine/build/percept_shadow ]; then
	ps="$tmp/ps"; rm -rf "$ps"; mkdir -p "$ps"
	OUT="$ps" WARM=600 godot --headless --path . --script res://tools/percept_dump.gd > "$ps/gd.log" 2>&1 < /dev/null
	if engine/build/percept_shadow . "$ps" > "$ps/cpp.txt" 2> "$ps/err.txt" && [ -s "$ps/percepts.txt" ] && cmp -s "$ps/cpp.txt" "$ps/percepts.txt"; then
		echo "native: percept shadow: $(grep '^percept shadow' "$ps/gd.log" | cut -c17-), $(grep -c 'foes [0-9]' "$ps/percepts.txt") with foes, $(grep -c 'prey [0-9]' "$ps/percepts.txt") with prey: 0 differ"
	else
		echo "native: the percept shadow differs:"
		cat "$ps/err.txt"; diff "$ps/cpp.txt" "$ps/percepts.txt" | head -6
		status=1
	fi
fi
# S5: the native snapshot builder's body blocks (wire v2, engine/src/body_block.cpp) read back equal to what GDScript shows of the
# same bodies (tools/body_blocks.gd).
if [ -x engine/build/body_blocks ]; then
	bb=$(godot --headless --path . --script res://tools/body_blocks.gd 2>&1 | grep -E "^body blocks|differs:")
	if echo "$bb" | grep -qE "^body blocks: ([0-9]+) bodies, \\1 equal" && ! echo "$bb" | grep -q "differs:"; then
		echo "native: $(echo "$bb" | head -1 | sed 's/ (prev_pos.*//')"
	else
		echo "native: the native body blocks differ from GDScript's:"
		echo "$bb" | head -8
		status=1
	fi
fi
# S5: the native section builder (removed, full, delta, relation flags: engine/src/snapshot.cpp) applied by GDScript's Wire2 gives the
# bodies GDScript showed, over six saves of a walking viewer (tools/section_check.gd).
if [ -x engine/build/snapshot_check ]; then
	sc=$(godot --headless --path . --script res://tools/section_check.gd 2>&1 | grep -E "^section check|differs")
	if echo "$sc" | grep -q "all equal" && ! echo "$sc" | grep -q "differs"; then
		echo "native: $(echo "$sc" | grep '^section check')"
	else
		echo "native: the native sections differ from GDScript's:"
		echo "$sc" | head -8
		status=1
	fi
fi
rm -rf "$tmp"
exit $status
