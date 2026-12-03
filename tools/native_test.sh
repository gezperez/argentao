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
SAVE_OUT="$tmp/save.json" DUMP_OUT="$tmp/gd_dump.txt" godot --headless --path . --script res://tools/save_dump.gd > /dev/null 2>&1
if engine/build/load_dump . "$tmp/save.json" > "$tmp/cpp_dump.txt" && [ -s "$tmp/gd_dump.txt" ] && cmp -s "$tmp/cpp_dump.txt" "$tmp/gd_dump.txt"; then
	echo "native: the C++ loader's dump of a save equals GDScript's ($(wc -l < "$tmp/gd_dump.txt" | tr -d ' ') lines)"
else
	echo "native: the C++ loader's dump of a save differs from GDScript's:"
	diff "$tmp/cpp_dump.txt" "$tmp/gd_dump.txt" | head -5
	status=1
fi
rm -rf "$tmp"
exit $status
