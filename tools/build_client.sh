#!/bin/bash
# Builds the Mac client (docs/CLIENT.md CL1): the C++ library if this Mac can
# build it, then export/IridiumAO.app (arm64, ad-hoc signed, the game in a
# separate .pck inside the app) and export/IridiumAO-<app>.<pack>.zip.
#
#   tools/build_client.sh              build with the numbers in version.json
#   tools/build_client.sh --pack 5     set "pack" first (content/script number)
#   tools/build_client.sh --app 2      set "app" first (engine/library changed)
#
# version.json is packed with the game: app (engine and library), pack
# (content and scripts), wire (read from sim/link/wire.gd, never typed).
# Needs the Godot 4.7.2 export templates (Godot > Manage Export Templates).
cd "$(dirname "$0")/.." || exit 1
set -e
while [ $# -gt 0 ]; do
	case "$1" in
		--pack) pack=$2; shift 2 ;;
		--app) app=$2; shift 2 ;;
		*) echo "unknown option $1"; exit 2 ;;
	esac
done
tpl="$HOME/Library/Application Support/Godot/export_templates/$(godot --version | sed -E 's/^([0-9.]+)\.([a-z]+)\..*/\1.\2/')"
if [ ! -d "$tpl" ]; then
	echo "build_client: no export templates at $tpl (Godot 4.7.2 .tpz, see docs/CLIENT.md CL1)"
	exit 1
fi
wire=$(grep -E '^const VERSION' sim/link/wire.gd | grep -oE '[0-9]+')
read -r cur_app cur_pack < <(python3 -c "import json;d=json.load(open('version.json'));print(d['app'],d['pack'])")
app=${app:-$cur_app}
pack=${pack:-$cur_pack}
printf '{"app": %s, "pack": %s, "wire": %s}\n' "$app" "$pack" "$wire" > version.json
tools/build_native.sh release || true
godot --headless --path . --import > /dev/null 2>&1 || true
rm -rf export/IridiumAO.app
mkdir -p export
godot --headless --path . --export-release "macOS Client" "$PWD/export/IridiumAO.app" > export/build.log 2>&1 || true
if grep -q "^ERROR" export/build.log || [ ! -x export/IridiumAO.app/Contents/MacOS/IridiumAO ]; then
	grep -A1 "^ERROR" export/build.log | head; echo "build_client: export failed"; exit 1
fi
# Godot's template is universal; this client is Apple Silicon only: thin it, sign again (ad-hoc)
exe=export/IridiumAO.app/Contents/MacOS/IridiumAO
if lipo -archs "$exe" | grep -q x86_64; then
	lipo -thin arm64 "$exe" -output "$exe.arm64" && mv "$exe.arm64" "$exe" && chmod +x "$exe"
fi
codesign --force --deep -s - export/IridiumAO.app 2>&1 | tail -1
codesign --verify --deep --strict export/IridiumAO.app
echo "signed: $(codesign -dv export/IridiumAO.app 2>&1 | grep -E 'Signature|Identifier' | tr '\n' ' ') arch: $(lipo -archs "$exe")"
zip="export/IridiumAO-$app.$pack.zip"
rm -f "$zip"
ditto -c -k --keepParent export/IridiumAO.app "$zip"
echo "built export/IridiumAO.app ($(du -sh export/IridiumAO.app | cut -f1)), $zip ($(du -h "$zip" | cut -f1)), app $app pack $pack wire $wire"
