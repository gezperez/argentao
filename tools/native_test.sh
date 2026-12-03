#!/bin/bash
# What tools/test_all.sh runs of the C++ side (docs/ENGINE.md E0): the
# engine's own tests and Godot's load of the extension. Skips, saying so,
# when the library is not built (tools/build_native.sh).
cd "$(dirname "$0")/.." || exit 1
if [ ! -x engine/build/engine_tests ] || ! ls native/bin/libargentao.* > /dev/null 2>&1; then
	echo "native: not built, skipped (tools/build_native.sh)"
	exit 0
fi
engine/build/engine_tests || exit 1
godot --headless --path . --script res://tests/native_check.gd 2>&1 | grep -E "^native|ERROR" 
exit "${PIPESTATUS[0]}"
