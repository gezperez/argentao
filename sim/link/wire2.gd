extends RefCounted
## Wire v2 for the bodies of a snapshot (docs/SCALE.md 15): the bodies leave
## the generic dictionary diff and travel as one byte section, built from
## blocks that are encoded once per zone per tick and shared by every viewer.
## This file is the reference: the encoder the server uses and the decoder the
## client uses, with the round trip tested in tests/test_net.gd.
##
## A body is a sparse dictionary (field name -> value, defaults left out, see
## Wire.to_sparse). Its fields are numbered by the list `fields` that the
## server sends once in the ZONE message ("bf"; the names of Body's fields in
## declaration order without the five relation fields below). Values are
## Wire's own Variant encoding. A "bitset" is 7 bits to a byte, low bits
## first, bit 7 set when more bytes follow; bits above the last one set are
## not sent, so a body with only low fields set has a short one.
##
## Section = removed, full, delta, relations (all counts and ids LEB128):
##   removed : n, then n ids
##   full    : n, then per body: id, block
##   delta   : n, then per body: id, delta
##   rel     : n, then per body: id, flags byte (0 clears all)
## block = bitset of the fields present, then their values in field order.
## delta = bitset of fields set, their values, bitset of fields cleared (back
##         to default: erased from the sparse dictionary).
## A full block replaces the body; a delta changes the body the client has.
## Relation flags are bit 0 friend, 1 enemy, 2 mate, 3 ghost_friend,
## 4 ignores_me; the client keeps them as the same boolean fields in the body
## dictionary, so everything after the decoder is unchanged.

const Wire = preload("res://sim/link/wire.gd")
const Body = preload("res://sim/link/body.gd")

const REL := ["friend", "enemy", "mate", "ghost_friend", "ignores_me"]

## The fields that change when a body only walks (cooldown counts down its steps): the send budget may hold a body back
## while only these changed.
const MOTION := {"pos": true, "prev_pos": true, "heading": true, "moved_tick": true, "activity": true, "cooldown": true}

## Whether `new` differs from `old` (sparse bodies) in motion fields only.
static func only_motion(old: Dictionary, new: Dictionary) -> bool:
	for k in new:
		if not MOTION.has(k) and (not old.has(k) or typeof(old[k]) != typeof(new[k]) or old[k] != new[k]):
			return false
	for k in old:
		if not MOTION.has(k) and not new.has(k):
			return false
	return true


## The fields only a viewer's OWN body carries (LocalLink._body with `mine`): no other body in what a viewer is
## sent may have one. Checked by `leaks`, in the order tool, the native section proof and the tests.
const PRIVATE := ["private", "mana", "max_mana", "sta", "max_sta", "xp", "gold", "min_hit", "max_hit", "armor", "hp_gain", "mana_gain", "attrs", "skills",
	"inventory", "bank", "bank_gold", "hotbar", "learned", "grandfathered", "skill_base", "worn_applied", "bestiary", "army_kills", "ember_kills",
	"quests", "home_zone", "origin", "pardon_left", "former_side", "safe_mode", "newcomer", "spell_ready"]

static var _fields: Array = []
static var _index := {}


## The ids in `bodies` (id -> sparse body) other than `me_id` that carry a private field: [] when nothing leaks.
static func leaks(bodies: Dictionary, me_id: int) -> Array:
	var out: Array = []
	for id in bodies:
		if id == me_id:
			continue
		for f in PRIVATE:
			if bodies[id].has(f):
				out.append(id)
				break
	return out


## The numbered fields: Body's, minus the relations. Same on both sides for
## one app version; the server also sends it so the client need not trust it.
static func fields() -> Array:
	if _fields.is_empty():
		Wire._learn(Body)
		for f in Wire._fields[Body]:
			if not REL.has(f):
				_fields.append(f)
		for i in _fields.size():
			_index[_fields[i]] = i
	return _fields


static func _bitset(out: PackedByteArray, idx: Array) -> void:
	# idx ascending.
	if idx.is_empty():
		out.append(0)
		return
	var top: int = idx[idx.size() - 1]
	var bytes := PackedByteArray()
	bytes.resize(top / 7 + 1)
	for i in idx:
		bytes[i / 7] |= 1 << (i % 7)
	for k in bytes.size() - 1:
		bytes[k] |= 0x80
	out.append_array(bytes)


## The block of a sparse body (relation fields are not part of it).
static func block(sparse: Dictionary) -> PackedByteArray:
	var fs: Array = fields()
	var idx: Array = []
	var vals := PackedByteArray()
	for i in fs.size():
		var f = fs[i]
		if sparse.has(f):
			idx.append(i)
			Wire._write(vals, sparse[f], 1)
	var out := PackedByteArray()
	_bitset(out, idx)
	out.append_array(vals)
	return out


## What turns sparse body `old` into `new` (neither holds relations).
static func delta(old: Dictionary, new: Dictionary) -> PackedByteArray:
	var fs: Array = fields()
	var set_idx: Array = []
	var clear_idx: Array = []
	var vals := PackedByteArray()
	for i in fs.size():
		var f = fs[i]
		if new.has(f):
			if not old.has(f) or typeof(old[f]) != typeof(new[f]) or old[f] != new[f]:
				set_idx.append(i)
				Wire._write(vals, new[f], 1)
		elif old.has(f):
			clear_idx.append(i)
	var out := PackedByteArray()
	_bitset(out, set_idx)
	out.append_array(vals)
	_bitset(out, clear_idx)
	return out


static func flags_of(sparse: Dictionary) -> int:
	var n := 0
	for i in REL.size():
		if sparse.has(REL[i]):
			n |= 1 << i
	return n


## The sparse body without its relation fields (a copy only when it has some).
static func plain(sparse: Dictionary) -> Dictionary:
	if flags_of(sparse) == 0:
		return sparse
	var d: Dictionary = sparse.duplicate()
	for r in REL:
		d.erase(r)
	return d


## The section for a viewer. `old` and `new` map id -> sparse body (with
## relation fields, as `Wire.snapshot_to_state` makes them); `old` is {} for a
## full state. `cache` (optional, shared between viewers of one zone and one
## tick) holds id -> {"block"} and -id-1 -> {"delta", "from", "to"} so each is
## made once; a delta is reused only for the same pair of bodies (equal contents).
## `me_id` is the viewer's own body: it carries the private part (bag, bank, quests ...) that nobody else
## may be sent, so its block and delta never enter the cache nor come from it.
static func section(old: Dictionary, new: Dictionary, cache: Dictionary = {}, me_id: int = -1) -> PackedByteArray:
	var removed := PackedByteArray()
	var nrem := 0
	var full := PackedByteArray()
	var nfull := 0
	var dl := PackedByteArray()
	var ndl := 0
	var rel := PackedByteArray()
	var nrel := 0
	for id in old:
		if not new.has(id):
			Wire._varint(removed, id)
			nrem += 1
	var memo: Dictionary = cache.get("m", {})
	cache["m"] = memo
	for id in new:
		var b: Dictionary = new[id]
		var o = old.get(id)
		if o == null:
			var fl: int = flags_of(b)
			var blk: PackedByteArray
			if id == me_id:
				blk = block(plain(b))
			else:
				var c = cache.get(id)
				if c == null or not c.has("block"):
					c = {"block": block(plain(b))}
					cache[id] = c
				blk = c["block"]
			Wire._varint(full, id)
			full.append_array(blk)
			nfull += 1
			if fl != 0:
				Wire._varint(rel, id)
				rel.append(fl)
				nrel += 1
			continue
		if o is Dictionary and is_same(o, b):
			continue
		# What turning `o` into `b` takes (its relation change and its delta) is the same for every viewer that holds the
		# same two objects (shared copies: viewers of one base and one flag combination): worked out once per pair.
		var mine: bool = id == me_id
		var entries = null if mine else memo.get(id)
		var hit = null
		if entries != null:
			for e in entries:
				if is_same(e[0], o) and is_same(e[1], b):
					hit = e
					break
		if hit == null:
			var fl: int = flags_of(b)
			var rel_new: int = fl if flags_of(o) != fl else -1
			var po: Dictionary = plain(o)
			var pb: Dictionary = plain(b)
			var d = null
			if not (is_same(po, pb) or po == pb):
				# Cached by the pair of plain bodies too (up to 4 pairs a body: viewers whose last sent state is of different
				# ages): viewers with equal contents but other objects share it.
				var pairs = cache.get(-id - 1) if not mine else null
				if pairs != null:
					for pr in pairs:
						if (is_same(pr[0], po) or pr[0] == po) and (is_same(pr[1], pb) or pr[1] == pb):
							d = pr[2]
							break
				if d == null:
					d = delta(po, pb)
					if not mine:
						if pairs == null:
							cache[-id - 1] = [[po, pb, d]]
						elif pairs.size() < 4:
							pairs.append([po, pb, d])
			hit = [o, b, rel_new, d]
			if not mine:
				if entries == null:
					memo[id] = [hit]
				elif entries.size() < 4:
					entries.append(hit)
		if hit[2] >= 0:
			Wire._varint(rel, id)
			rel.append(hit[2])
			nrel += 1
		if hit[3] != null:
			Wire._varint(dl, id)
			dl.append_array(hit[3])
			ndl += 1
	var out := PackedByteArray()
	Wire._varint(out, nrem)
	out.append_array(removed)
	Wire._varint(out, nfull)
	out.append_array(full)
	Wire._varint(out, ndl)
	out.append_array(dl)
	Wire._varint(out, nrel)
	out.append_array(rel)
	return out


# --- the client's side --------------------------------------------------------

static func _read_bitset(r) -> Array:
	var idx: Array = []
	var k := 0
	while true:
		var b: int = Wire._byte(r)
		if r.bad:
			return idx
		for j in 7:
			if b & (1 << j):
				idx.append(k * 7 + j)
		k += 1
		if b & 0x80 == 0 or k > 32:
			break
	return idx


static func _read_fields(r, idx: Array, into: Dictionary) -> bool:
	var fs: Array = fields()
	for i in idx:
		if i >= fs.size():
			r.bad = true
			return false
		var v = Wire._read(r, 1)
		if r.bad:
			return false
		into[fs[i]] = v
	return true


## One block read back into a sparse dictionary ({} when it is cut or does not fit): for tools and tests.
static func read_block(bytes: PackedByteArray) -> Dictionary:
	var r = Wire._Reader.new()
	r.bytes = bytes
	var d := {}
	if not _read_fields(r, _read_bitset(r), d) or r.bad or r.pos != bytes.size():
		return {}
	return d


## Apply a section to `bodies` (id -> sparse body, relation fields included),
## in place; changed bodies are new dictionaries (the old ones may be shared
## with history). False when it does not fit: ask for a full state.
static func apply(bytes: PackedByteArray, bodies: Dictionary) -> bool:
	var r = Wire._Reader.new()
	r.bytes = bytes
	var n: int = Wire._count(r)
	for i in n:
		bodies.erase(Wire._uvar(r))
	n = Wire._count(r)
	for i in n:
		var id: int = Wire._uvar(r)
		var d := {}
		if not _read_fields(r, _read_bitset(r), d):
			return false
		# A full block keeps no relations: they follow in the rel part.
		bodies[id] = d
	n = Wire._count(r)
	for i in n:
		var id: int = Wire._uvar(r)
		var old = bodies.get(id)
		if old == null:
			return false
		var d: Dictionary = old.duplicate()
		if not _read_fields(r, _read_bitset(r), d):
			return false
		var fs: Array = fields()
		for j in _read_bitset(r):
			if j >= fs.size():
				return false
			d.erase(fs[j])
		bodies[id] = d
	n = Wire._count(r)
	for i in n:
		var id: int = Wire._uvar(r)
		var fl: int = Wire._byte(r)
		var old = bodies.get(id)
		if old == null or r.bad:
			return false
		var d: Dictionary = old.duplicate()
		for j in REL.size():
			if fl & (1 << j):
				d[REL[j]] = true
			else:
				d.erase(REL[j])
		bodies[id] = d
	return not r.bad and r.pos == bytes.size()
