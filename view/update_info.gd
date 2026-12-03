extends RefCounted
## What the settings and the update screen say about versions (CLIENT CL6).

const Updater = preload("res://view/updater.gd")
const UpdateClient = preload("res://view/update_client.gd")


## Lines for the settings screen: the installed numbers and the update address.
static func lines() -> PackedStringArray:
	var v: Dictionary = Updater.installed()
	return PackedStringArray([
		"IridiumAO app %d, content %d, network %d" % [v["app"], v["pack"], v["wire"]],
		"Updates from %s" % UpdateClient.configured_address(),
	])


static func megabytes(bytes: int) -> String:
	return "%.1f" % (bytes / 1048576.0)


## "Downloading 3.2 of 8.0 MB".
static func downloading(got: int, total: int) -> String:
	return "Downloading %s of %s MB" % [megabytes(got), megabytes(total)]
