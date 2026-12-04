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
}

var voices: Array[AudioStreamPlayer2D] = []
## Per voice: the sound name it plays and when it ends (ms), for the copy limit.
var _name: Array[String] = []
var _until: Array[int] = []
var _last_start := {}
var _tones := {}
## Sounds played and refused since the start (tests, and the console).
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


func stop_all() -> void:
	for i in range(voices.size()):
		if voices[i].is_inside_tree():
			voices[i].stop()
		_until[i] = 0
