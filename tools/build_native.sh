#!/bin/bash
# Builds the C++ engine and its GDExtension (docs/ENGINE.md E0): engine/ with
# CMake (static library and the test program, run once), native/ with scons
# (godot-cpp's bindings generated from this machine's own Godot, then the
# extension), and the .gdextension file Godot reads. macOS arm64 here;
# Linux x86_64 and arm64 take the same script (not run here).
#
#   tools/build_native.sh              (debug, what the tests load)
#   tools/build_native.sh release      (the server's)
#
# Needs, all kept out of git: .venv with scons and cmake (pip install
# scons==4.11.1 cmake==4.5.1) and native/godot-cpp (the godot-cpp sources).
# Without them it says so and exits 0: nothing in the game needs the library.
cd "$(dirname "$0")/.." || exit 1
root=$(pwd)
target=template_${1:-debug}
case "$(uname -s)-$(uname -m)" in
	Darwin-arm64) platform=macos; arch=arm64 ;;
	Linux-x86_64) platform=linux; arch=x86_64 ;;
	Linux-aarch64 | Linux-arm64) platform=linux; arch=arm64 ;;
	*) echo "native: not built (no recipe for $(uname -s) $(uname -m))"; exit 0 ;;
esac
if [ ! -x .venv/bin/scons ] || [ ! -x .venv/bin/cmake ] || [ ! -d native/godot-cpp ]; then
	echo "native: not built (needs .venv with scons and cmake, and native/godot-cpp: see docs/ENGINE.md E0)"
	exit 0
fi
set -e
echo "== engine (cmake)"
.venv/bin/cmake -S engine -B engine/build -DCMAKE_BUILD_TYPE=Release > /dev/null
.venv/bin/cmake --build engine/build 2>&1 | tail -2
engine/build/engine_tests
echo "== bindings from $(godot --version | cut -c1-12)'s own extension_api.json"
mkdir -p native/api
if [ ! -f native/api/extension_api.json ] || [ "$(cat native/api/godot_version 2> /dev/null)" != "$(godot --version)" ]; then
	(cd native/api && godot --headless --dump-extension-api > /dev/null 2>&1)
	godot --version > native/api/godot_version
fi
echo "== extension (scons)"
(cd native && "$root/.venv/bin/scons" platform=$platform arch=$arch target=$target custom_api_file="$root/native/api/extension_api.json" disable_exceptions=no -j8 2>&1 | tail -3)
lib=$(ls native/bin/libargentao.$platform.$target.$arch.* | head -1)
ext=${lib##*.}
cat > native/bin/argentao.gdextension << EOF
[configuration]
entry_symbol = "argentao_init"
compatibility_minimum = "4.4"

[libraries]
$platform.debug.$arch = "res://native/bin/libargentao.$platform.template_debug.$arch.$ext"
$platform.release.$arch = "res://native/bin/libargentao.$platform.template_release.$arch.$ext"
EOF
godot --headless --path . --import > /dev/null 2>&1
echo "native: built $lib"
