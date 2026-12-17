class_name CityAudio
extends Node
## Buzina, freada e batida, geradas na hora (sem arquivo). O volume cai com a distância
## até a câmera. Quem avisa é o `Bus.noise` ("buzina", "freada", "batida").

const RATE := 22050
const MAX_VOICES := 4

var _voices := 0


func _ready() -> void:
	Bus.noise.connect(_on_noise)


func ui_blip() -> void:
	## Clique curto de interface. Não depende da câmera: é o aparelho na mão.
	if _voices >= MAX_VOICES:
		return
	var player := AudioStreamPlayer.new()
	player.bus = &"Master"
	player.volume_db = -8.0
	player.pitch_scale = randf_range(0.96, 1.04)
	add_child(player)
	_voices += 1
	player.finished.connect(_voice_done.bind(player))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = _clip("ui")
	player.stream = wav
	player.play()


func _on_noise(pos: Vector3, _radius: float, kind: String, _source: Node) -> void:
	if kind != "buzina" and kind != "freada" and kind != "batida":
		return
	if _voices >= MAX_VOICES:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position.distance_to(pos)
	if d > 90.0:
		return
	var hear := clampf(1.0 - d / 90.0, 0.08, 1.0)
	var player := AudioStreamPlayer.new()
	player.volume_db = linear_to_db(hear * (0.85 if kind == "batida" else 0.55))
	add_child(player)
	_voices += 1
	player.finished.connect(_voice_done.bind(player))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = _clip(kind)
	player.stream = wav
	player.play()


func _voice_done(player: AudioStreamPlayer) -> void:
	_voices = maxi(_voices - 1, 0)
	player.queue_free()


func _clip(kind: String) -> PackedByteArray:
	var dur := 0.32 if kind == "buzina" else (0.28 if kind == "batida" else 0.45)
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Time.get_ticks_usec())
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := 1.0
		var s := 0.0
		if kind == "ui":
			env = exp(-t * 18.0)
			s = sin(TAU * 880.0 * t) * 0.4
		elif kind == "buzina":
			env = smoothstep(0.0, 0.02, t) * (1.0 - smoothstep(dur - 0.04, dur, t))
			var f := 392.0 if sin(t * 28.0) > 0.0 else 466.0
			s = sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.0 * t) * 0.15
		elif kind == "batida":
			env = exp(-t * 14.0)
			var white := rng.randf() * 2.0 - 1.0
			lp = lp * 0.82 + white * 0.18
			s = white * 0.55 + sin(TAU * 70.0 * t) * 0.45 * exp(-t * 8.0) + lp * 0.4
		else:
			env = smoothstep(0.0, 0.015, t) * exp(-t * 3.2)
			var white := rng.randf() * 2.0 - 1.0
			lp = lp * 0.6 + white * 0.4
			var f := lerpf(2400.0, 700.0, t / dur)
			s = sin(TAU * f * t) * 0.25 + lp * 0.75
		var v := int(clampf(s * env, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	return data
