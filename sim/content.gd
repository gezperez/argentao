extends RefCounted
## Game data as files (docs/ENGINE.md E1): the tables live in content/*.json,
## one source for GDScript and for the C++ engine. data.gd, outline_table.gd
## and world_spec.gd only load them.
##
## JSON has one number type and Godot's parser returns every number as a
## float, so the files say which is which: an integer is written plainly
## (45), a fraction as itself (0.45), and a whole float as {"$f": 3}. A
## file holding only floats (the outline's duel table) is loaded with
## `all_float`: its numbers are floats as written.

const DIR := "res://content/"


## The table `name` (content/<name>.json) as GDScript values.
static func table(name: String, all_float := false):
	var path: String = DIR + name + ".json"
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("content: cannot read %s" % path)
		return {}
	return _decode(parsed, all_float)


## An Array[String] / Array[int] table (the few typed lists of data.gd).
static func strings(name: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(table(name))
	return out


static func ints(name: String) -> Array[int]:
	var out: Array[int] = []
	out.assign(table(name))
	return out


static func _decode(v, all_float: bool):
	match typeof(v):
		TYPE_DICTIONARY:
			if v.size() == 1 and v.has("$f"):
				return float(v["$f"])
			var d := {}
			for k in v:
				d[k] = _decode(v[k], all_float)
			return d
		TYPE_ARRAY:
			var a := []
			a.resize(v.size())
			for i in range(v.size()):
				a[i] = _decode(v[i], all_float)
			return a
		TYPE_FLOAT:
			if not all_float and v == floorf(v) and absf(v) < 9.0e15:
				return int(v)
	return v


## `v` as the text of a content file: tables and their entries one per line
## down to `depth` levels, the rest inline. Keys keep their order.
static func encode(v, depth := 2, all_float := false) -> String:
	return _encode(v, depth, 0, all_float) + "\n"


static func _encode(v, depth: int, level: int, all_float: bool) -> String:
	var pad := "\t".repeat(level + 1)
	var end := "\t".repeat(level)
	match typeof(v):
		TYPE_DICTIONARY:
			if v.is_empty():
				return "{}"
			var parts: PackedStringArray = []
			for k in v:
				assert(typeof(k) == TYPE_STRING, "content: a key that is not a string")
				parts.append("%s: %s" % [JSON.stringify(k), _encode(v[k], depth, level + 1, all_float)])
			if level < depth:
				return "{\n" + pad + (",\n" + pad).join(parts) + "\n" + end + "}"
			return "{" + ", ".join(parts) + "}"
		TYPE_ARRAY:
			if v.is_empty():
				return "[]"
			var parts: PackedStringArray = []
			for x in v:
				parts.append(_encode(x, depth, level + 1, all_float))
			if level < depth:
				return "[\n" + pad + (",\n" + pad).join(parts) + "\n" + end + "]"
			return "[" + ", ".join(parts) + "]"
		TYPE_FLOAT:
			if not all_float and v == floorf(v) and absf(v) < 9.0e15:
				return "{\"$f\": %d}" % int(v)
			return JSON.stringify(v)
		TYPE_INT, TYPE_STRING, TYPE_BOOL, TYPE_NIL:
			return JSON.stringify(v)
	assert(false, "content: a value JSON cannot hold (type %d)" % typeof(v))
	return "null"


## Whether two values are the same in type and content (== alone says
## 1 == 1.0): what a round trip through a file must keep.
static func same(a, b) -> bool:
	if typeof(a) != typeof(b):
		return false
	match typeof(a):
		TYPE_DICTIONARY:
			if a.size() != b.size():
				return false
			var ka: Array = a.keys()
			var kb: Array = b.keys()
			for i in range(ka.size()):
				if ka[i] != kb[i] or not same(a[ka[i]], b[kb[i]]):
					return false
			return true
		TYPE_ARRAY:
			if a.size() != b.size():
				return false
			for i in range(a.size()):
				if not same(a[i], b[i]):
					return false
			return true
	return a == b
