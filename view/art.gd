extends RefCounted
## Resource loading for the view.
##
## Every visual is requested by a logical name ("tile_grass", "actor_wolf").
## If a PNG with that name exists under res://assets/ it is used; otherwise the
## view falls back to the built-in art it draws in code. Swapping the art set
## therefore never touches the simulation or the renderer.

const ASSET_DIR := "res://assets/"

var _cache := {}


## Returns a Texture2D, or null when no file overrides the built-in art.
func texture(logical_name: String):
	if _cache.has(logical_name):
		return _cache[logical_name]
	var tex = null
	var path: String = ASSET_DIR + logical_name + ".png"
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK:
			tex = ImageTexture.create_from_image(img)
	_cache[logical_name] = tex
	return tex


## Returns an AudioStream from assets/sfx/, or null when there is none.
func sound(logical_name: String):
	var key: String = "sfx/" + logical_name
	if _cache.has(key):
		return _cache[key]
	var stream = null
	var path: String = ASSET_DIR + key + ".wav"
	if ResourceLoader.exists(path):
		stream = load(path)
	_cache[key] = stream
	return stream
