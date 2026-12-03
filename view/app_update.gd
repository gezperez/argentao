extends RefCounted
## Whole-app updates (docs/CLIENT.md CL5): unzip the new IridiumAO.app, then a
## small shell helper waits for the game to quit, puts the old app aside as a
## backup, copies the new one in its place and starts it. If the new app does
## not get as far as the main scene twice, the next start puts the backup back.
##
## State: user://updates/swap.json {"pending": bool, "tries": n, "backup": path,
## "app": path, "target": app number, "attempts": n}. Everything here works on
## paths it is given, so tests use fake .app folders and a fake launcher.

const MAX_TRIES := 2
const MAX_ATTEMPTS := 2

## Tests turn this off: their fake apps are not signed.
static var verify_signature := true

## Arguments: game pid, the app to replace, the replacement, where the replaced
## app is kept, the command that starts the app (open). The replacement is
## copied, never moved, so a rollback can use the backup again.
const SCRIPT := """#!/bin/bash
pid="$1"; cur="$2"; new="$3"; keep="$4"; start="${5:-open}"
for i in $(seq 1 200); do kill -0 "$pid" 2> /dev/null || break; sleep 0.3; done
rm -rf "$keep"
mv "$cur" "$keep" || exit 1
if ! ditto "$new" "$cur"; then rm -rf "$cur"; mv "$keep" "$cur"; "$start" "$cur"; exit 1; fi
xattr -dr com.apple.quarantine "$cur" 2> /dev/null
"$start" "$cur"
"""


## The .app this game runs from, or "" when it runs from the editor or a script.
static func running_app() -> String:
	var exe := OS.get_executable_path()
	var i := exe.find(".app/Contents/MacOS/")
	return exe.substr(0, i + 4) if i > 0 else ""


static func state_path(dir: String) -> String:
	return dir + "/swap.json"


static func read_state(dir: String) -> Dictionary:
	var f := FileAccess.open(state_path(dir), FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


static func write_state(dir: String, st: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(state_path(dir), FileAccess.WRITE)
	f.store_string(JSON.stringify(st))
	f.close()


## Unzips a verified app zip into dir/stage and returns the path of the .app
## inside, or "" if it is not a usable app (no executable, bad signature).
static func unzip(zip: String, dir: String) -> String:
	var stage := ProjectSettings.globalize_path(dir) + "/stage"
	OS.execute("/bin/rm", ["-rf", stage])
	DirAccess.make_dir_recursive_absolute(stage)
	var out := []
	if OS.execute("/usr/bin/ditto", ["-x", "-k", ProjectSettings.globalize_path(zip), stage], out) != 0:
		return ""
	var d := DirAccess.open(stage)
	if d == null:
		return ""
	for name in d.get_directories():
		if name.ends_with(".app") and FileAccess.file_exists("%s/%s/Contents/MacOS/IridiumAO" % [stage, name]):
			if not verify_signature or OS.execute("/usr/bin/codesign", ["--verify", "--deep", "%s/%s" % [stage, name]], out) == 0:
				return "%s/%s" % [stage, name]
	return ""


## Starts the helper detached. `replacement` is copied over `current`; the old
## one is kept at `keep`. Returns the helper's pid (or -1).
static func start_swap(dir: String, current: String, replacement: String, keep: String, launcher: String = "open", pid: int = -1) -> int:
	var path := ProjectSettings.globalize_path(dir) + "/swap.sh"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(SCRIPT)
	f.close()
	return OS.create_process("/bin/bash", [path, str(pid if pid > 0 else OS.get_process_id()), current, replacement, keep, launcher])


## After downloading and checking the zip: stage it and start the swap.
## Returns "" when the game should now quit, or why it could not.
static func install(dir: String, zip: String, target: int, app: String = "", launcher: String = "open", pid: int = -1) -> String:
	app = app if app != "" else running_app()
	if app == "":
		return "not running from an app"
	var st := read_state(dir)
	if int(st.get("target", 0)) == target and int(st.get("attempts", 0)) >= MAX_ATTEMPTS:
		return "this update was tried twice and did not work"
	var staged := unzip(zip, dir)
	if staged == "":
		return "the new app is not usable"
	var keep := app.get_basename() + ".previous.app"
	write_state(dir, {"pending": true, "tries": 0, "backup": keep, "app": app, "target": target,
			"attempts": int(st.get("attempts", 0)) + 1 if int(st.get("target", 0)) == target else 1})
	if start_swap(dir, app, staged, keep, launcher, pid) < 0:
		return "could not start the helper"
	return ""


## At every start. "none": no update pending; "rollback": the new app failed
## to reach the main scene twice (the swap back was started, quit now);
## "pending": first starts of a new app, counted.
static func check_start(dir: String, launcher: String = "open", pid: int = -1) -> String:
	var st := read_state(dir)
	if not st.get("pending", false):
		return "none"
	if int(st.get("tries", 0)) >= MAX_TRIES:
		var app: String = st["app"]
		var backup: String = st["backup"]
		if not DirAccess.dir_exists_absolute(backup):
			write_state(dir, {})
			return "none"
		write_state(dir, {"pending": false, "tries": 0, "rolled_back": true, "target": st.get("target", 0), "attempts": st.get("attempts", 0)})
		if start_swap(dir, app, backup, app.get_basename() + ".failed.app", launcher, pid) < 0:
			return "none"
		return "rollback"
	st["tries"] = int(st.get("tries", 0)) + 1
	write_state(dir, st)
	return "pending"


## The new app reached the main scene and stayed up: it is the app now.
static func confirm(dir: String) -> void:
	var st := read_state(dir)
	if st.get("pending", false):
		st["pending"] = false
		st["tries"] = 0
		st["attempts"] = 0
		write_state(dir, st)
