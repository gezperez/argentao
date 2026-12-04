extends Node2D
## The sound layer (POLISH PO1). Sounds come from link events only, never from
## the rules. Four buses under Master (Music, Effects, Ambience, Interface),
## each with the volume of settings.cfg (0 mutes it). Effects are positional:
## a voice is an AudioStreamPlayer2D placed where the event happened, relative
## to the player (who is the listener, at the origin), so it is quieter and
## panned with distance. At most MAX_COPIES of one sound play at once, and the
## same sound is not restarted within MIN_GAP_MS. No asset is needed: a sound
## with no file gets a short placeholder tone made in code (tone()).

const BUS_NAMES := {"music": "Music", "effects": "Effects", "ambience": "Ambience", "interface": "Interface"}
const VOICES := 12
const MAX_COPIES := 3
const MIN_GAP_MS := 40
## Past this many tiles from the player a sound is not heard at all.
const HEARD_TILES := 14.0
const MIX_RATE := 22050

## name: [first Hz, last Hz, seconds, noisy 0..1, gain 0..1]
const TONES := {
	"click": [1400.0, 900.0, 0.03, 0.0, 0.5], "coin": [1500.0, 2200.0, 0.14, 0.0, 0.5],
	"hit": [220.0, 90.0, 0.09, 0.6, 0.7], "hurt": [160.0, 70.0, 0.14, 0.5, 0.8],
	"miss": [600.0, 300.0, 0.08, 0.7, 0.35], "block": [800.0, 500.0, 0.07, 0.3, 0.6],
	"spell": [500.0, 900.0, 0.18, 0.1, 0.5], "heal": [600.0, 1000.0, 0.22, 0.0, 0.5],
	"level": [500.0, 1000.0, 0.4, 0.0, 0.6], "death": [300.0, 60.0, 0.5, 0.3, 0.7],
	"pickup": [700.0, 1100.0, 0.08, 0.0, 0.5], "gate": [150.0, 100.0, 0.3, 0.4, 0.6],
	"gather": [400.0, 300.0, 0.1, 0.5, 0.5], "travel": [300.0, 600.0, 0.25, 0.1, 0.5],
	"arrow": [900.0, 250.0, 0.12, 0.25, 0.4], "whoosh": [300.0, 150.0, 0.16, 0.9, 0.35],
	"step_grass": [110.0, 80.0, 0.05, 0.9, 0.16], "step_dirt": [140.0, 90.0, 0.045, 0.8, 0.2],
	"step_sand": [200.0, 160.0, 0.07, 1.0, 0.12], "step_snow": [260.0, 120.0, 0.06, 0.95, 0.2],
	"step_stone": [700.0, 400.0, 0.03, 0.4, 0.25], "step_water": [180.0, 320.0, 0.09, 0.8, 0.22],
}

## Ambience loops made in code: [seconds, whole swells per loop, noise lowpass 0..1, drips].
const AMBIENCE := {
	"wind": [4.0, 2, 0.04, 0], "sea": [6.0, 3, 0.1, 0], "cave": [6.0, 1, 0.01, 4],
	# A town's murmur: noise and a few low voices (whole cycles per loop) that rise and fall unevenly.
	"crowd": [8.0, 13, 0.07, 0],
}
## The ground a tile sounds like underfoot (Tiles ids); anything else is "stone".
const GROUND_STEPS := {0: "grass", 1: "dirt", 2: "water", 10: "snow", 12: "sand", 13: "dirt", 18: "grass"}

## Recorded sounds in the game (assets/audio/CREDITS.md); a logical name -> file.
const FILES := {
	"click": "res://assets/audio/kenney_interface/click_001.ogg",
	"error": "res://assets/audio/kenney_interface/error_001.ogg",
	"coin": "res://assets/audio/kenney_rpg/handleCoins.ogg",
	"gate": "res://assets/audio/kenney_rpg/doorClose_1.ogg",
	"pickup": "res://assets/audio/kenney_rpg/handleSmallLeather.ogg",
	"hit": ["res://assets/audio/kenney_impact/impactPlate_medium_000.ogg", "res://assets/audio/kenney_impact/impactPlate_medium_001.ogg", "res://assets/audio/kenney_impact/impactPlate_medium_002.ogg"],
	"hit_blade": ["res://assets/audio/kenney_impact/impactMetal_medium_000.ogg", "res://assets/audio/kenney_impact/impactMetal_medium_001.ogg", "res://assets/audio/kenney_impact/impactMetal_medium_002.ogg"],
	"hit_blunt": ["res://assets/audio/kenney_impact/impactWood_heavy_000.ogg", "res://assets/audio/kenney_impact/impactWood_heavy_001.ogg"],
	"hit_staff": ["res://assets/audio/kenney_impact/impactWood_medium_000.ogg", "res://assets/audio/kenney_impact/impactWood_medium_001.ogg"],
	"hit_bow": ["res://assets/audio/kenney_impact/impactWood_light_000.ogg", "res://assets/audio/kenney_impact/impactWood_light_001.ogg"],
	"hit_creature": ["res://assets/audio/kenney_impact/impactSoft_heavy_000.ogg", "res://assets/audio/kenney_impact/impactSoft_heavy_001.ogg"],
	"hit_thrown": ["res://assets/audio/kenney_impact/impactTin_medium_000.ogg"],
	"hurt": ["res://assets/audio/kenney_impact/impactPunch_medium_000.ogg", "res://assets/audio/kenney_impact/impactPunch_medium_001.ogg", "res://assets/audio/kenney_impact/impactPunch_medium_002.ogg"],
	"block": ["res://assets/audio/kenney_impact/impactMetal_heavy_000.ogg", "res://assets/audio/kenney_impact/impactMetal_heavy_001.ogg"],
	"step_grass": ["res://assets/audio/kenney_impact/footstep_grass_000.ogg", "res://assets/audio/kenney_impact/footstep_grass_001.ogg", "res://assets/audio/kenney_impact/footstep_grass_002.ogg"],
	"step_snow": ["res://assets/audio/kenney_impact/footstep_snow_000.ogg", "res://assets/audio/kenney_impact/footstep_snow_001.ogg", "res://assets/audio/kenney_impact/footstep_snow_002.ogg"],
	"step_stone": ["res://assets/audio/kenney_impact/footstep_concrete_000.ogg", "res://assets/audio/kenney_impact/footstep_concrete_001.ogg", "res://assets/audio/kenney_impact/footstep_concrete_002.ogg"],
}

## Music by need ("town", "wilds", "dungeon", "boss", "isle"); a need with no file
## here plays `fallback` (the game's own tune). Credits: assets/audio/CREDITS.md.
const MUSIC := {
	"town": "res://assets/audio/music/town_celtic_loop.mp3",
	"dungeon": "res://assets/audio/music/dungeon_dark_cavern.ogg",
	"wilds": "res://assets/audio/music/wilds_evil_awaits.mp3",
	"boss": "res://assets/audio/music/boss_fire_dragon_loop.wav",
	"isle": "res://assets/audio/music/isle_mysterious_winds.mp3",
}
const MUSIC_DB := -14.0
const FADE := 1.5

var voices: Array[AudioStreamPlayer2D] = []
## Per voice: the sound name it plays and when it ends (ms), for the copy limit.
var _name: Array[String] = []
var _until: Array[int] = []
var _last_start := {}
var _tones := {}
## Sounds played and refused since the start (tests, and the console).
var fallback: AudioStream
var _mus: Array[AudioStreamPlayer] = []
var _mus_kind := ""
var _mus_stream: AudioStream
var _amb: AudioStreamPlayer
var _amb_kind := ""
var _loops := {}
var _turn := {}
var played := 0
var refused := 0


func _ready() -> void:
	setup()


## Builds the voices (a test with no scene tree calls it itself).
func setup() -> void:
	top_level = true
	make_buses()
	for i in range(VOICES):
		var v := AudioStreamPlayer2D.new()
		v.max_distance = HEARD_TILES
		v.attenuation = 1.0
		add_child(v)
		voices.append(v)
		_name.append("")
		_until.append(0)
	# The player is the listener, always at the origin; voices sit at the
	# offset of the event from the player.
	for i in range(2):
		var m := AudioStreamPlayer.new()
		m.bus = BUS_NAMES["music"]
		m.volume_db = -60.0
		add_child(m)
		_mus.append(m)
	_amb = AudioStreamPlayer.new()
	_amb.bus = BUS_NAMES["ambience"]
	_amb.volume_db = -40.0
	add_child(_amb)
	var ear := AudioListener2D.new()
	add_child(ear)
	if is_inside_tree():
		ear.make_current()


## Makes the four buses under Master when they are not there yet.
static func make_buses() -> void:
	for key in BUS_NAMES:
		if AudioServer.get_bus_index(BUS_NAMES[key]) == -1:
			AudioServer.add_bus()
			var i: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, BUS_NAMES[key])
			AudioServer.set_bus_send(i, "Master")


## The index of a bus by its settings key ("master", "music", ...).
static func bus_index(key: String) -> int:
	return 0 if key == "master" else AudioServer.get_bus_index(BUS_NAMES[key])


## Puts the volumes of the settings to work; 0 mutes a bus.
static func apply_volumes(v: Dictionary) -> void:
	make_buses()
	for key in ["master", "music", "effects", "ambience", "interface"]:
		var i := bus_index(key)
		var x: float = clampf(float(v.get(key, 1.0)), 0.0, 1.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(x, 0.0001)))
		# Master's mute also belongs to the sound switch (main), so it is only
		# raised here for the other buses.
		if key != "master":
			AudioServer.set_bus_mute(i, x <= 0.0)


## The recorded file of a sound, or null (then the placeholder tone is used).
## Several files for one name are taken in turn, so a sound does not repeat exactly.
func recorded(sound_name: String):
	if not FILES.has(sound_name):
		return null
	var path = FILES[sound_name]
	if path is Array:
		_turn[sound_name] = (int(_turn.get(sound_name, -1)) + 1) % path.size()
		path = path[_turn[sound_name]]
	return load(path) if ResourceLoader.exists(path) else null


## A short placeholder tone, made once and kept.
func tone(sound_name: String) -> AudioStreamWAV:
	if _tones.has(sound_name):
		return _tones[sound_name]
	var spec: Array = TONES.get(sound_name, [440.0, 440.0, 0.08, 0.0, 0.4])
	var n := int(float(spec[2]) * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound_name)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		phase += TAU * lerpf(float(spec[0]), float(spec[1]), t) / MIX_RATE
		var env := minf(1.0, t * 20.0) * (1.0 - t)
		var s := sin(phase) * (1.0 - float(spec[3])) + rng.randf_range(-1.0, 1.0) * float(spec[3])
		data.encode_s16(i * 2, int(clampf(s * env * float(spec[4]), -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.data = data
	_tones[sound_name] = w
	return w


## Plays a sound on a bus ("effects" or "interface"). `offset` is the event's
## place minus the player's, in tiles (zero: right at the player). `stream` is
## the file's stream, or null for the placeholder tone. Returns false when the
## copy limit, the repeat gap, the distance or a full pool refused it.
## `now` (ms) is for tests.
func play(sound_name: String, bus: String = "effects", offset: Vector2 = Vector2.ZERO, stream = null, now: int = -1) -> bool:
	if now < 0:
		now = Time.get_ticks_msec()
	if offset.length() >= HEARD_TILES:
		refused += 1
		return false
	if _last_start.has(sound_name) and now - int(_last_start[sound_name]) < MIN_GAP_MS:
		refused += 1
		return false
	var copies := 0
	var free := -1
	for i in range(voices.size()):
		if _until[i] > now:
			if _name[i] == sound_name:
				copies += 1
		elif free == -1:
			free = i
	if copies >= MAX_COPIES or free == -1:
		refused += 1
		return false
	# A recorded sound of the credits list wins over a file of assets/sfx and the tone.
	var rec = recorded(sound_name)
	if rec != null:
		stream = rec
	if stream == null:
		stream = tone(sound_name)
	var v := voices[free]
	v.stream = stream
	v.bus = BUS_NAMES.get(bus, "Effects")
	v.position = offset
	if v.is_inside_tree():
		v.play()
	_name[free] = sound_name
	_until[free] = now + int(stream.get_length() * 1000.0) + 1
	_last_start[sound_name] = now
	played += 1
	return true


## The sound of a blow by what the attacker struck with (the event's "weapon",
## docs/SERVER.md 8.7): blades ring, blunt weapons and staves knock on wood,
## arrows thud, fists punch, a creature's own blow (any bestiary family) is
## soft and heavy; "" (a spell or poison) keeps the plain hit.
static func hit_sound(weapon: String, on_player: bool) -> String:
	if on_player:
		return "hurt"
	match weapon:
		"blade": return "hit_blade"
		"blunt": return "hit_blunt"
		"staff": return "hit_staff"
		"bow": return "hit_bow"
		"fists": return "hurt"
		"thrown": return "hit_thrown"
		"": return "hit"
	return "hit_creature"


## Which music a place wants: the boss track while a boss fights you, caves and
## dungeon floors, towns, and otherwise the wilds.
static func music_kind(zone_kind: String, in_town: bool, boss: bool, isle: bool = false) -> String:
	if boss:
		return "boss"
	if zone_kind == "floor":
		return "dungeon"
	if in_town:
		return "town"
	return "isle" if isle else "wilds"


## The stream for a need: its file, or the fallback tune.
func music_stream(kind: String) -> AudioStream:
	var path: String = MUSIC.get(kind, "")
	if path != "" and ResourceLoader.exists(path):
		var st = load(path)
		if st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_end = int(st.get_length() * st.mix_rate)
		elif "loop" in st:
			st.loop = true
		return st
	return fallback


## Cross-fades to the music of a need; the same stream already playing goes on.
func music(kind: String) -> void:
	var st := music_stream(kind)
	_mus_kind = kind
	if st == null or st == _mus_stream:
		return
	_mus_stream = st
	if not is_inside_tree():
		return
	var incoming := _mus[0] if not _mus[0].playing else _mus[1]
	var outgoing := _mus[1] if incoming == _mus[0] else _mus[0]
	incoming.stream = st
	incoming.volume_db = -60.0
	incoming.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(incoming, "volume_db", MUSIC_DB, FADE)
	if outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -60.0, FADE)
		tw.chain().tween_callback(outgoing.stop)


func music_kind_now() -> String:
	return _mus_kind


func stop_all() -> void:
	for m in _mus:
		if m.is_inside_tree():
			m.stop()
	_mus_stream = null
	for i in range(voices.size()):
		if voices[i].is_inside_tree():
			voices[i].stop()
		_until[i] = 0


## The footstep sound for a tile id.
static func step_for(tile: int) -> String:
	return "step_" + str(GROUND_STEPS.get(tile, "stone"))


## Which ambience belongs to a place: caves and dungeon floors drip, a town
## murmurs, a shore (water close by) has the sea, the rest has wind.
static func ambience_for(zone_kind: String, water_near: bool, in_town: bool = false) -> String:
	if zone_kind == "floor":
		return "cave"
	if in_town:
		return "crowd"
	return "sea" if water_near else "wind"


## A seamless loop of filtered noise that swells, with optional drips.
func loop(kind: String) -> AudioStreamWAV:
	if _loops.has(kind):
		return _loops[kind]
	var spec: Array = AMBIENCE[kind]
	var n := int(float(spec[0]) * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var drips: Array = []
	for d in range(int(spec[3])):
		drips.append(int(rng.randf_range(0.05, 0.95) * n))
	var y := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		# A whole number of swells per loop, so the end meets the start.
		var swell := 0.55 + 0.45 * sin(TAU * t * float(spec[1]))
		y += float(spec[2]) * (rng.randf_range(-1.0, 1.0) - y)
		var s := y * swell * 1.6 * (0.0 if kind == "cave" else 1.0)
		if kind == "crowd":
			# Three uneven rises and falls, each carrying a low voice.
			var a := 0.5 + 0.5 * sin(TAU * t * 5.0 + 0.4)
			var b := 0.5 + 0.5 * sin(TAU * t * 7.0 + 2.1)
			var c := 0.5 + 0.5 * sin(TAU * t * 11.0 + 4.0)
			var ts: float = float(i) / MIX_RATE
			s = y * (0.7 + 0.3 * swell) * 1.2 \
				+ 0.05 * a * a * sin(TAU * 176.0 * ts + 2.0 * sin(TAU * 5.0 * ts)) \
				+ 0.045 * b * b * sin(TAU * 232.0 * ts + 2.0 * sin(TAU * 4.0 * ts)) \
				+ 0.04 * c * c * sin(TAU * 296.0 * ts + 2.0 * sin(TAU * 6.0 * ts))
		for at in drips:
			var k: int = i - int(at)
			if k >= 0 and k < 2200:
				s += sin(TAU * 1400.0 * float(k) / MIX_RATE) * exp(-float(k) / 400.0) * 0.4
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 24000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	_loops[kind] = w
	return w


## Sets the ambience ("wind", "sea", "cave" or "" for none): the old one fades
## out and the new one in. Asking for the one already playing does nothing.
func ambience(kind: String) -> void:
	if kind == _amb_kind:
		return
	_amb_kind = kind
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(_amb, "volume_db", -40.0, 0.6)
	tw.tween_callback(func():
		if kind == "":
			_amb.stop()
		else:
			_amb.stream = loop(kind)
			_amb.play())
	if kind != "":
		tw.tween_property(_amb, "volume_db", -18.0, 0.8)


func ambience_kind() -> String:
	return _amb_kind
