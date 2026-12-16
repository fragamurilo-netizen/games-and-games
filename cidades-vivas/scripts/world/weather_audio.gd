class_name WeatherAudio
extends Node
## Som do clima, gerado na hora (sem arquivo de áudio): chiado da chuva que cresce com ela, vento
## em rajadas e trovão que chega depois do clarão, mais grave e comprido quanto mais longe.
## Quem decide quando é o `Atmosphere` (fila `thunders`: [segundos até o som, distância]).

const RATE := 22050.0

var rain_player: AudioStreamPlayer
var gen: AudioStreamGeneratorPlayback
var thunder_players: Array[AudioStreamPlayer] = []
var _rain := 0.0
var _wind := 0.0
var _b1 := 0.0
var _b2 := 0.0
var _w := 0.0
var _gust := 0.0
var _gust_t := 0.0
var _played: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 4242
	rain_player = AudioStreamPlayer.new()
	var g := AudioStreamGenerator.new()
	g.mix_rate = RATE
	g.buffer_length = 0.25
	rain_player.stream = g
	rain_player.volume_db = -8.0
	add_child(rain_player)
	rain_player.play()
	gen = rain_player.get_stream_playback() as AudioStreamGeneratorPlayback
	for i in 3:
		var p := AudioStreamPlayer.new()
		add_child(p)
		thunder_players.append(p)


func step(dt: float, rain: float, wind: float, thunders: Array) -> void:
	_rain = rain
	_wind = clampf((wind - 4.0) / 14.0, 0.0, 1.0)
	_fill()
	for t: Array in thunders:
		if t[0] <= 0.0 and not _played.has(t):
			_played[t] = true
			_thunder(float(t[1]))
	if _played.size() > 32:
		_played.clear()


func _fill() -> void:
	if gen == null:
		return
	var n := gen.get_frames_available()
	var amp_r := _rain * 0.32
	var amp_w := _wind * 0.25
	for i in n:
		var white := rng.randf() * 2.0 - 1.0
		# chuva: chiado com respingos (branco filtrado + estalos)
		_b1 = _b1 * 0.55 + white * 0.45
		var drop := 0.0
		if rng.randf() < _rain * 0.004:
			drop = (rng.randf() - 0.5) * 0.9
		var r := (_b1 + drop) * amp_r
		# vento: ruído marrom com rajadas lentas
		_gust_t -= 1.0 / RATE
		if _gust_t <= 0.0:
			_gust_t = rng.randf_range(1.5, 5.0)
			_gust = rng.randf_range(0.4, 1.0)
		_w = clampf(_w + white * 0.02, -1.0, 1.0) * 0.998
		_b2 = lerpf(_b2, _gust, 0.00002)
		var w := _w * amp_w * _b2 * 3.0
		var s := r + w
		gen.push_frame(Vector2(s, s * 0.96 + white * amp_r * 0.04))


func _thunder(dist: float) -> void:
	## Trovão: estalo seco (só perto) e ronco grave que rola por segundos.
	var p: AudioStreamPlayer = null
	for tp in thunder_players:
		if not tp.playing:
			p = tp
			break
	if p == null:
		p = thunder_players[0]
	var dur := clampf(2.5 + dist / 1500.0, 2.5, 9.0)
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var lp2 := 0.0
	var crack := clampf(1.0 - dist / 2500.0, 0.0, 1.0)
	var cut := clampf(0.08 - dist / 150000.0, 0.012, 0.08)   # longe: só o grave chega
	var rolls: Array = []
	for i in rng.randi_range(3, 6):
		rolls.append([rng.randf_range(0.0, dur * 0.6), rng.randf_range(0.4, 1.0)])
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf() * 2.0 - 1.0
		lp += (white - lp) * cut
		lp2 += (lp - lp2) * cut * 1.5
		var env := 0.0
		for r: Array in rolls:
			var dt := t - float(r[0])
			if dt > 0.0:
				env += float(r[1]) * dt * 6.0 * exp(-dt * 2.2)
		var s := lp2 * 9.0 * env * exp(-t / dur * 1.5)
		if t < 0.12:
			s += white * crack * (1.0 - t / 0.12) * 0.8
		var v := int(clampf(s, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	p.stream = wav
	p.volume_db = lerpf(0.0, -16.0, clampf(dist / 9000.0, 0.0, 1.0))
	p.play()
