extends SceneTree
## Listening samples of the town's sound (POLISH PO3): the crowd loop alone, and
## the crowd with the town's other layers as they play in Valemoor (the town
## music, and footsteps on the road). The real SoundLayer plays on the real
## buses; the Master output is captured for OUT_SECONDS (real time) and written
## as WAV files.
##
##   godot --headless --path . --script res://tools/crowd_sample.gd
## SAMPLE_DIR=<folder> (default docs/sound), SAMPLE_SECONDS=30.

const SoundLayer = preload("res://view/sound.gd")
var seconds := 30.0


func _initialize() -> void:
	var s := OS.get_environment("SAMPLE_SECONDS")
	if s != "":
		seconds = float(s)
	var dir := OS.get_environment("SAMPLE_DIR")
	if dir == "":
		dir = ProjectSettings.globalize_path("res://docs/sound")
	DirAccess.make_dir_recursive_absolute(dir)
	# The first take after start-up is silent (the audio thread is not mixing yet): a short throwaway one.
	var keep := seconds
	seconds = 1.5
	await _take(false, "")
	seconds = keep
	await _take(false, dir + "/crowd_sample.wav")
	await _take(true, dir + "/crowd_in_town.wav")
	quit()


func _take(town: bool, path: String) -> void:
	SoundLayer.make_buses()
	var layer = SoundLayer.new()
	root.add_child(layer)
	layer.setup() if layer.voices.is_empty() else null
	var cap := AudioEffectCapture.new()
	cap.buffer_length = 1.0
	AudioServer.add_bus_effect(0, cap)
	layer.ambience("crowd")
	if town:
		layer.music("town")
	var frames := PackedVector2Array()
	var t0 := Time.get_ticks_msec()
	var next_step := 1.0
	while float(Time.get_ticks_msec() - t0) / 1000.0 < seconds:
		await process_frame
		var el := float(Time.get_ticks_msec() - t0) / 1000.0
		if town and el >= next_step:
			layer.play("step_stone", "effects")
			next_step += 0.45
		var n := cap.get_frames_available()
		if n > 0:
			frames.append_array(cap.get_buffer(n))
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	layer.stop_all()
	layer.queue_free()
	if path == "":
		return
	_write(path, frames)
	print("wrote ", path, " (", frames.size(), " frames, ", "%.1f" % (float(frames.size()) / AudioServer.get_mix_rate()), " s)")


func _write(path: String, frames: PackedVector2Array) -> void:
	var rate := int(AudioServer.get_mix_rate())
	var data := PackedByteArray()
	data.resize(frames.size() * 4)
	var peak := 0.0
	for f in frames:
		peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
	# Quiet takes are raised to a comfortable listening level (and said so).
	var gain := 1.0 if peak <= 0.0 else minf(0.9 / peak, 8.0)
	print("  peak ", peak, " gain x", gain)
	for i in range(frames.size()):
		data.encode_s16(i * 4, int(clampf(frames[i].x * gain, -1.0, 1.0) * 32767.0))
		data.encode_s16(i * 4 + 2, int(clampf(frames[i].y * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.stereo = true
	w.mix_rate = rate
	w.data = data
	w.save_to_wav(path)
