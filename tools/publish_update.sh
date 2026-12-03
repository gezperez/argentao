#!/bin/bash
# Publishes an update (docs/CLIENT.md CL3): the content pack, the app zip when
# the app number changed, and the signed manifest, all in one folder.
#
#   tools/publish_update.sh                  next pack number, same app
#   tools/publish_update.sh --pack 7         set the pack number
#   tools/publish_update.sh --app 2          a new app (engine or library
#                                            changed): rebuilds the app zip
#   tools/publish_update.sh --out DIR        default export/updates
#
# The folder is what the update address serves. For now that is localhost:
#   (cd export/updates && python3 -m http.server 8000)
# and the client's address is http://localhost:8000 (settings, CL6).
# Later the SV8 Caddyfile serves it under /updates/.
#
# Signs with ~/.argentao/update_key.pem (make it once: tools/update_key.sh).
# UPDATE_KEY_DIR=folder uses that folder's key instead (tests).
cd "$(dirname "$0")/.." || exit 1
set -e
out=export/updates
while [ $# -gt 0 ]; do
	case "$1" in
		--pack) pack=$2; shift 2 ;;
		--app) app=$2; shift 2 ;;
		--out) out=$2; shift 2 ;;
		*) echo "unknown option $1"; exit 2 ;;
	esac
done
key="${UPDATE_KEY_DIR:-$HOME/.argentao}/update_key.pem"
[ -f "$key" ] || { echo "publish_update: no key at $key; run tools/update_key.sh first"; exit 1; }
read -r cur_app cur_pack < <(python3 -c "import json;d=json.load(open('version.json'));print(d['app'],d['pack'])")
new_app=${app:-$cur_app}
new_pack=${pack:-$((cur_pack + 1))}
mkdir -p "$out"; out=$(cd "$out" && pwd)
if [ -n "$app" ] || [ ! -f "$out/app-$new_app.zip" ]; then
	tools/build_client.sh --app "$new_app" --pack "$new_pack" | tail -1
	cp "export/IridiumAO-$new_app.$new_pack.zip" "$out/app-$new_app.zip"
else
	wire=$(grep -E '^const VERSION' sim/link/wire.gd | grep -oE '[0-9]+')
	printf '{"app": %s, "pack": %s, "wire": %s}\n' "$new_app" "$new_pack" "$wire" > version.json
fi
godot --headless --path . --import > /dev/null 2>&1 || true
godot --headless --path . --export-pack "macOS Client" "$out/pack-$new_app.$new_pack.pck" > "$out/.pack.log" 2>&1 || true
[ -s "$out/pack-$new_app.$new_pack.pck" ] && ! grep -q "^ERROR" "$out/.pack.log" || { grep -A1 "^ERROR" "$out/.pack.log" | head; echo "publish_update: pack export failed"; exit 1; }
rm -f "$out/.pack.log"
python3 - "$out" "$new_app" "$new_pack" << 'PY'
import hashlib, json, os, sys
out, app, pack = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
v = json.load(open("version.json"))
def entry(name, **extra):
    b = open(os.path.join(out, name), "rb").read()
    return dict(url=name, size=len(b), sha256=hashlib.sha256(b).hexdigest(), **extra)
m = {"format": 1, "app": app, "pack": pack, "wire": v["wire"],
     "files": {"pack": entry("pack-%d.%d.pck" % (app, pack), min_app=app),
               "app": entry("app-%d.zip" % app)}}
open(os.path.join(out, "manifest.json"), "w").write(json.dumps(m, indent=1, sort_keys=True) + "\n")
PY
openssl dgst -sha256 -sign "$key" -out "$out/manifest.sig" "$out/manifest.json"
openssl rsa -in "$key" -pubout 2> /dev/null > "$out/.pub.pem"
openssl dgst -sha256 -verify "$out/.pub.pem" -signature "$out/manifest.sig" "$out/manifest.json" > /dev/null
rm -f "$out/.pub.pem"
echo "published app $new_app pack $new_pack to $out (version.json now says so; commit it)"
