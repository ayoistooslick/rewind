extends Node

const RATE := 11025
const SETTINGS_PATH := "user://settings.json"

var music_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var voice_player: AudioStreamPlayer
var master_volume := 0.85
var music_volume := 0.55
var sfx_volume := 0.8
var ambient_volume := 0.6
var sensitivity := 1.0
var invert_y := false
var show_touch := false
var current_music := ""
var current_ambient := ""
var _cache: Dictionary = {}
var _sfx_index := 0

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	ambient_player = AudioStreamPlayer.new()
	voice_player = AudioStreamPlayer.new()
	add_child(music_player)
	add_child(ambient_player)
	add_child(voice_player)
	for i in range(4):
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	load_settings()
	apply_volumes()

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	master_volume = float(parsed.get("master", master_volume))
	music_volume = float(parsed.get("music", music_volume))
	sfx_volume = float(parsed.get("sfx", sfx_volume))
	ambient_volume = float(parsed.get("ambient", ambient_volume))
	sensitivity = float(parsed.get("sensitivity", sensitivity))
	invert_y = bool(parsed.get("invert_y", invert_y))
	show_touch = bool(parsed.get("show_touch", show_touch))

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"master": master_volume, "music": music_volume, "sfx": sfx_volume, "ambient": ambient_volume,
		"sensitivity": sensitivity, "invert_y": invert_y, "show_touch": show_touch,
	}))
	f.close()

func apply_volumes() -> void:
	_update_player_volume(music_player, music_volume * master_volume)
	_update_player_volume(ambient_player, ambient_volume * master_volume)
	_update_player_volume(voice_player, sfx_volume * master_volume * 0.6)
	for p in sfx_players:
		_update_player_volume(p, sfx_volume * master_volume)

func _update_player_volume(p: AudioStreamPlayer, lin: float) -> void:
	p.volume_db = linear_to_db(max(lin, 0.0001))

func play_music(track: String) -> void:
	if track == current_music:
		return
	current_music = track
	if track == "" or track == "none":
		music_player.stop()
		return
	var stream := _get_stream("music_" + track)
	if stream == null:
		return
	music_player.stream = stream
	music_player.play()

func play_ambient(amb: String) -> void:
	if amb == current_ambient:
		return
	current_ambient = amb
	if amb == "" or amb == "none":
		ambient_player.stop()
		return
	var stream := _get_stream("amb_" + amb)
	if stream == null:
		return
	ambient_player.stream = stream
	ambient_player.play()

func play_sfx(name: String) -> void:
	var stream := _get_stream("sfx_" + name)
	if stream == null:
		return
	if sfx_players.size() > 0:
		var p := sfx_players[_sfx_index % sfx_players.size()]
		_sfx_index += 1
		p.stream = stream
		p.play()

func play_ui() -> void:
	play_sfx("ui")

func play_blip(pitch: float = 1.0) -> void:
	var stream := _get_stream("sfx_blip")
	if stream == null:
		return
	voice_player.stream = stream
	voice_player.pitch_scale = clamp(pitch, 0.6, 1.6)
	voice_player.play()

func play_loop_reset() -> void:
	play_sfx("rewind")

func stop_all() -> void:
	music_player.stop()
	ambient_player.stop()
	current_music = ""
	current_ambient = ""

func _get_stream(key: String) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStreamWAV = null
	match key:
		"music_menu":
			stream = _make_pad([130.81, 196.0, 246.94, 329.63], 8.0, 0.16, 0.055)
		"music_explore":
			stream = _make_pad([110.0, 164.81, 220.0, 261.63], 10.0, 0.13, 0.045)
		"music_tension":
			stream = _make_pad([82.41, 123.47, 146.83, 174.61], 8.0, 0.16, 0.085)
		"music_ending":
			stream = _make_pad([130.81, 164.81, 196.0, 261.63, 329.63], 10.0, 0.15, 0.05)
		"amb_rain":
			stream = _make_noise(6.0, 0.2, 0.35, 1001)
		"amb_interior":
			stream = _make_noise(5.0, 0.06, 0.03, 2002)
		"amb_harbour":
			stream = _make_noise(6.5, 0.22, 0.16, 3003)
		"sfx_ui":
			stream = _make_tone(740.0, 0.07, 0.16, 0.0)
		"sfx_blip":
			stream = _make_tone(520.0, 0.035, 0.09, 0.0)
		"sfx_jump":
			stream = _make_tone(240.0, 0.14, 0.2, 0.08)
		"sfx_step":
			stream = _make_noise(0.09, 0.14, 0.9, 4004)
		"sfx_door":
			stream = _make_tone(96.0, 0.32, 0.28, 0.1)
		"sfx_pickup":
			stream = _make_chime([880.0, 1318.51], 0.3, 0.22)
		"sfx_link":
			stream = _make_chime([659.25, 987.77, 1318.51], 0.45, 0.24)
		"sfx_alert":
			stream = _make_chime([392.0, 311.13, 392.0], 0.4, 0.26)
		"sfx_error":
			stream = _make_tone(146.83, 0.28, 0.26, 0.04)
		"sfx_memory":
			stream = _make_chime([523.25, 783.99], 0.5, 0.2)
		"sfx_rewind":
			stream = _make_rewind(1.6)
		"sfx_ending":
			stream = _make_chime([261.63, 329.63, 392.0, 523.25], 1.2, 0.26)
	_cache[key] = stream
	return stream

func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := int(clamp(samples[i], -1.0, 1.0) * 32000.0)
		data[i * 2] = s & 0xff
		data[i * 2 + 1] = (s >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream

func _make_tone(freq: float, duration: float, amp: float, decay: float) -> AudioStreamWAV:
	var frames := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	for i in range(frames):
		var t := float(i) / float(RATE)
		var env: float = clamp(1.0 - t / duration, 0.0, 1.0)
		if decay > 0.0:
			env *= exp(-t / decay)
		samples[i] = sin(TAU * freq * t) * amp * env
	return _to_wav(samples, false)

func _make_chime(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var frames := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	for i in range(frames):
		var t := float(i) / float(RATE)
		var v := 0.0
		for fi in range(freqs.size()):
			var delay := 0.07 * float(fi)
			var lt := t - delay
			if lt > 0.0:
				v += sin(TAU * float(freqs[fi]) * lt) * exp(-lt * 4.0) / float(freqs.size())
		samples[i] = v * amp * clamp(1.0 - t / duration, 0.0, 1.0)
	return _to_wav(samples, false)

func _make_noise(duration: float, amp: float, brightness: float, seed_val: int) -> AudioStreamWAV:
	var frames := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var prev := 0.0
	for i in range(frames):
		var white := rng.randf_range(-1.0, 1.0)
		prev = prev * (1.0 - brightness) + white * brightness
		var t := float(i) / float(RATE)
		var fade := 1.0
		var edge := 0.25
		if t < edge:
			fade = t / edge
		elif t > duration - edge:
			fade = (duration - t) / edge
		var lfo := 0.82 + 0.18 * sin(TAU * t * 0.25)
		samples[i] = prev * amp * fade * lfo
	return _to_wav(samples, true)

func _make_pad(freqs: Array, duration: float, amp: float, pulse: float) -> AudioStreamWAV:
	var frames := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	var steps := 32
	var step_len := duration / float(steps)
	var note_cycle: Array = []
	for fi in range(freqs.size()):
		note_cycle.append(float(freqs[fi]))
		note_cycle.append(float(freqs[fi]) * 1.5 if fi % 2 == 0 else float(freqs[fi]) * 0.75)
	for i in range(frames):
		var t := float(i) / float(RATE)
		var v := 0.0
		for fi in range(freqs.size()):
			var ph := fmod(t * float(freqs[fi]), 1.0)
			v += (2.0 * ph - 1.0) * (amp * 0.32 / float(freqs.size()))
		var step := int(t / pulse)
		var nf: float = float(note_cycle[step % note_cycle.size()])
		var local := fmod(t, pulse) / pulse
		var pluck := sin(TAU * nf * fmod(t, pulse)) * exp(-local * 5.0) * amp * 0.55
		var swell := 0.75 + 0.25 * sin(TAU * t / duration * 2.0)
		samples[i] = (v + pluck) * swell
	# Crossfade the loop seam.
	var fade := int(0.08 * RATE)
	for i in range(fade):
		var k := float(i) / float(fade)
		samples[i] = samples[i] * k + samples[frames - fade + i] * (1.0 - k)
	return _to_wav(samples, true)

func _make_rewind(duration: float) -> AudioStreamWAV:
	var frames := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	var phase := 0.0
	for i in range(frames):
		var t := float(i) / float(RATE)
		var k := t / duration
		var freq := 660.0 - 560.0 * k + 60.0 * sin(TAU * t * 11.0)
		phase += TAU * freq / float(RATE)
		var env := sin(PI * k)
		samples[i] = (sin(phase) * 0.22 + sin(phase * 0.5) * 0.1) * env
	return _to_wav(samples, false)
