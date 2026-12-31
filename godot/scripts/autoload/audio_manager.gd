extends Node

var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer
var master_volume := 1.0
var music_volume := 0.7
var sfx_volume := 0.8
var ambient_volume := 0.5

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	sfx_player = AudioStreamPlayer.new()
	ambient_player = AudioStreamPlayer.new()
	add_child(music_player)
	add_child(sfx_player)
	add_child(ambient_player)
	apply_volumes()

func apply_volumes() -> void:
	music_player.volume_db = linear_to_db(max(music_volume * master_volume, 0.001))
	sfx_player.volume_db = linear_to_db(max(sfx_volume * master_volume, 0.001))
	ambient_player.volume_db = linear_to_db(max(ambient_volume * master_volume, 0.001))

func play_sfx(name: String) -> void:
	var stream := _tone(440.0, 0.08, 0.2)
	sfx_player.stream = stream
	sfx_player.play()

func play_ui() -> void:
	var stream := _tone(660.0, 0.05, 0.15)
	sfx_player.stream = stream
	sfx_player.play()

func play_loop_reset() -> void:
	var stream := _tone(220.0, 0.6, 0.4)
	sfx_player.stream = stream
	sfx_player.play()

func play_music(track: String) -> void:
	pass

func play_ambient(name: String) -> void:
	pass

func _tone(freq: float, duration: float, amp: float) -> AudioStreamWAV:
	var mix_rate := 22050
	var frames := int(duration * mix_rate)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / float(mix_rate)
		var v := sin(TAU * freq * t) * amp * (1.0 - t / duration)
		var s := int(clamp(v, -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xff
		data[i * 2 + 1] = (s >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = data
	return stream