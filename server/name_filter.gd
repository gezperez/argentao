extends RefCounted
## The name and chat filter (docs/SERVER.md section 13, SV8): a small list the
## owner edits (`server/blocked_names.txt`, and a copy of that name in the
## data folder). Names are compared after folding: lower case, 0 1 3 4 5 7 @ $
## read as letters, spaces and punctuation dropped.

## Words refused anywhere in a name, and masked in chat.
var words: Array = []
## Names refused when they are exactly this.
var reserved: Array = []


static func fold(text: String) -> String:
	var map := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"}
	var out := ""
	for ch in text.to_lower():
		if map.has(ch):
			out += map[ch]
		elif (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif ch.unicode_at(0) > 127:
			out += ch
	return out


## Adds a list file (missing is fine). Returns how many entries it gave.
func load_file(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var n := 0
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var t: String = line.strip_edges()
		if t == "" or t.begins_with("#"):
			continue
		if t.begins_with("="):
			var r: String = fold(t.substr(1))
			if r != "":
				reserved.append(r)
				n += 1
		else:
			var w: String = fold(t)
			if w != "":
				words.append(w)
				n += 1
	return n


## "" when the name is fine, else why not, in words for the player.
func check_name(name: String) -> String:
	var f: String = fold(name)
	if f in reserved:
		return "That name is reserved."
	for w in words:
		if f.contains(w):
			return "That name is not allowed."
	return ""


## The text with every word that holds a blocked word masked.
func mask(text: String) -> String:
	var out: PackedStringArray = []
	for token in text.split(" "):
		var f: String = fold(token)
		var bad := false
		for w in words:
			if f.contains(w):
				bad = true
				break
		out.append("*".repeat(token.length()) if bad else token)
	return " ".join(out)
