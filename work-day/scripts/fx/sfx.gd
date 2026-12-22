class_name Sfx
extends RefCounted
## Efeitos sonoros sintetizados na hora (nenhum arquivo de áudio): ruído filtrado, senoides com
## queda de altura e uma "voz" de dente de serra com dois formantes. Cada som fica em cache.

const RATE := 22050
static var _cache: Dictionary = {}
static var _rng := RandomNumberGenerator.new()


const ALL := ["boing", "pum", "grito", "grito2", "ai", "susto", "risada", "riso", "tapa", "palma", "palmas", "toque", "baque", "vento",
	"papel", "creme", "cafe", "metal", "xixi", "sirene", "meta", "combo", "clique", "batida", "soco", "bronca", "foto", "cabo", "virus"]
static var _lock := Mutex.new()


## Prepara todos fora da linha principal, para o primeiro grito não travar um quadro.
static func warm() -> void:
	if DisplayServer.get_name() != "headless":
		WorkerThreadPool.add_task(func() -> void:
			for id: String in ALL:
				stream(id), false, "sons do escritório")


static func stream(id: String) -> AudioStreamWAV:
	_lock.lock()
	var wav := _make(id)
	_lock.unlock()
	return wav


static func _make(id: String) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	_rng.seed = hash("sfx" + id)
	var s := PackedFloat32Array()
	match id:
		"boing": s = _tone(0.42, 170.0, 520.0, 5.0, 0.55, 11.0)
		"batida": s = _beat()
		"pum": s = _fart()
		"xixi": s = _noise(2.4, 2600.0, 5200.0, 0.25, 0.35)
		"grito": s = _voice(1.15, 300.0, 265.0, 850.0, 1400.0, 0.9, 23.0)
		"grito2": s = _voice(0.9, 400.0, 330.0, 900.0, 1700.0, 0.7, 27.0)
		"ai": s = _voice(0.26, 420.0, 250.0, 800.0, 1500.0, 0.55)
		"susto": s = _voice(0.42, 190.0, 150.0, 420.0, 900.0, 0.9)
		"risada": s = _laugh(5, 215.0, 0.85)
		"riso": s = _laugh(4, 330.0, 0.5)
		"tapa": s = _mix(_noise(0.16, 900.0, 5000.0, 30.0, 1.0), _tone(0.1, 420.0, 160.0, 34.0, 0.5))
		"soco": s = _mix(_tone(0.2, 165.0, 52.0, 21.0, 1.1), _noise(0.07, 400.0, 2600.0, 46.0, 1.0))
		"bronca": s = _mutter()
		"palma": s = _noise(0.13, 700.0, 3600.0, 34.0, 0.9)
		"palmas": s = _applause()
		"toque": s = _tone(0.13, 180.0, 90.0, 27.0, 0.7)
		"baque": s = _mix(_tone(0.3, 130.0, 48.0, 13.0, 1.0), _noise(0.1, 150.0, 900.0, 35.0, 0.6))
		"vento": s = _noise(0.24, 500.0, 2400.0, 9.0, 0.35, true)
		"papel": s = _noise(0.11, 1800.0, 6500.0, 38.0, 0.6)
		"creme": s = _mix(_noise(0.34, 160.0, 1100.0, 11.0, 1.0), _tone(0.2, 240.0, 70.0, 17.0, 0.5))
		"cafe": s = _noise(0.5, 900.0, 4200.0, 8.0, 0.6)
		"metal": s = _mix(_tone(0.5, 1870.0, 1850.0, 12.0, 0.4), _mix(_tone(0.5, 2930.0, 2910.0, 15.0, 0.3), _noise(0.06, 1000.0, 7000.0, 50.0, 0.7)))
		"sirene": s = _tone(1.1, 520.0, 1040.0, 1.4, 0.4, 2.2)
		"meta": s = _notes([523.25, 659.25, 783.99, 1046.5], 0.085, 0.30)
		"combo": s = _notes([659.25, 987.77], 0.06, 0.22)
		"foto": s = _mix(_noise(0.05, 1500.0, 7000.0, 60.0, 0.9), _join(_buf(0.09), _noise(0.07, 900.0, 5200.0, 46.0, 0.8)))
		"cabo": s = _mix(_tone(0.62, 640.0, 46.0, 5.0, 0.5), _noise(0.05, 900.0, 7000.0, 60.0, 0.9))
		"virus": s = _notes([987.77, 739.99, 987.77, 739.99], 0.13, 0.26)
		"clique": s = _tone(0.05, 900.0, 600.0, 70.0, 0.3)
		_: s = _tone(0.05, 300.0, 200.0, 60.0, 0.1)
	var pcm := PackedByteArray()
	pcm.resize(s.size() * 2)
	for i in s.size():
		var tail := minf(1.0, (s.size() - i) / 180.0)
		pcm.encode_s16(i * 2, roundi(tanh(s[i]) * tail * 29000.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	_cache[id] = wav
	return wav


static func _join(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	a.append_array(b)
	return a


static func _buf(seconds: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(seconds * RATE))
	return s


static func _tone(seconds: float, from: float, to: float, decay: float, gain: float, wobble := 0.0) -> PackedFloat32Array:
	var s := _buf(seconds)
	var phase := 0.0
	for i in s.size():
		var t := i / float(RATE)
		var hz := lerpf(from, to, t / seconds) * (1.0 + (0.16 * sin(TAU * wobble * t) if wobble > 0.0 else 0.0))
		phase += TAU * hz / RATE
		s[i] = (sin(phase) + 0.25 * sin(2.0 * phase)) * exp(-decay * t) * gain * minf(1.0, t * 400.0)
	return s


## Ruído entre duas frequências (dois filtros de um polo).
static func _noise(seconds: float, low: float, high: float, decay: float, gain: float, swell := false) -> PackedFloat32Array:
	var s := _buf(seconds)
	var a := 0.0
	var b := 0.0
	var ka := 1.0 - exp(-TAU * high / RATE)
	var kb := 1.0 - exp(-TAU * low / RATE)
	for i in s.size():
		var t := i / float(RATE)
		a += ka * (_rng.randf_range(-1.0, 1.0) - a)
		b += kb * (a - b)
		var env := sin(PI * t / seconds) if swell else exp(-decay * t) * minf(1.0, t * 900.0)
		s[i] = (a - b) * gain * env * 1.7
	return s


## Dente de serra passando por dois ressonadores: soa como vogal gritada.
static func _voice(seconds: float, from: float, to: float, f1: float, f2: float, gain: float, rough := 0.0) -> PackedFloat32Array:
	var s := _buf(seconds)
	var phase := 0.0
	var y1 := Vector2.ZERO
	var y2 := Vector2.ZERO
	var r := exp(-PI * 130.0 / RATE)
	for i in s.size():
		var t := i / float(RATE)
		var u := t / seconds
		phase = fposmod(phase + lerpf(from, to, u) * (1.0 + 0.022 * sin(TAU * 6.1 * t)) / RATE, 1.0)
		var x := (2.0 * phase - 1.0) * 0.06 + _rng.randf_range(-0.012, 0.012)
		x *= 1.0 + (0.45 * sin(TAU * rough * t) if rough > 0.0 else 0.0)
		var a := x + 2.0 * r * cos(TAU * f1 / RATE) * y1.x - r * r * y1.y
		y1 = Vector2(a, y1.x)
		var b := x + 2.0 * r * cos(TAU * f2 / RATE) * y2.x - r * r * y2.y
		y2 = Vector2(b, y2.x)
		s[i] = clampf((a + 0.6 * b) * gain, -1.0, 1.0) * minf(1.0, t * 40.0) * smoothstep(0.0, 0.25, 1.0 - u)
	return s


## Bate-boca ao longe: sílabas curtas e ásperas, com altura e vogal mudando.
static func _mutter() -> PackedFloat32Array:
	var s := _buf(1.25)
	var at := 0
	for k in 6:
		var len := _rng.randf_range(0.10, 0.19)
		var hz := _rng.randf_range(165.0, 235.0) * (1.12 if k % 3 == 0 else 1.0)
		var one := _voice(len, hz * 1.1, hz * 0.9, _rng.randf_range(420.0, 820.0), _rng.randf_range(1050.0, 1900.0), 0.75, 19.0)
		for i in one.size():
			if at + i < s.size():
				s[at + i] += one[i]
		at += int((len + _rng.randf_range(0.02, 0.05)) * RATE)
	return s


static func _laugh(count: int, hz: float, gain: float) -> PackedFloat32Array:
	var s := _buf(0.17 * count + 0.15)
	for k in count:
		var one := _voice(0.13, hz * (1.18 - 0.07 * k), hz * (0.92 - 0.06 * k), 760.0, 1250.0, gain * (1.0 - 0.09 * k))
		var at := int(k * 0.165 * RATE)
		for i in one.size():
			s[at + i] += one[i]
	return s


static func _fart() -> PackedFloat32Array:
	var s := _buf(0.85)
	var phase := 0.0
	for i in s.size():
		var t := i / float(RATE)
		var u := t / 0.85
		phase = fposmod(phase + (92.0 - 34.0 * u + 17.0 * sin(TAU * 7.0 * t) + 9.0 * sin(TAU * 23.0 * t)) / RATE, 1.0)
		var flap := 1.0 if phase < 0.32 else -0.35
		s[i] = (flap * 0.42 + _rng.randf_range(-0.16, 0.16)) * minf(1.0, t * 60.0) * smoothstep(0.0, 0.3, 1.0 - u)
	# Tira o agudo duro da onda quadrada.
	var last := 0.0
	for i in s.size():
		last += 0.24 * (s[i] - last)
		s[i] = last * 1.8
	return s


static func _applause() -> PackedFloat32Array:
	var s := _buf(1.7)
	for k in 26:
		var one := _noise(0.05, 900.0, 4200.0, 60.0, 0.42)
		var at := int(_rng.randf() * 1.6 * RATE)
		for i in one.size():
			if at + i < s.size():
				s[at + i] += one[i]
	return s


## Bumbo, chimbal e um baixo curto: quatro tempos para a dança.
static func _beat() -> PackedFloat32Array:
	var s := _buf(4.6)
	var bass := [55.0, 55.0, 65.4, 73.4, 55.0, 55.0, 82.4, 73.4]
	for k in 8:
		var at := k * 0.575
		_add(s, _tone(0.24, 128.0, 44.0, 15.0, 0.9), at)
		_add(s, _noise(0.05, 5200.0, 9000.0, 60.0, 0.45), at + 0.2875)
		_add(s, _tone(0.25, bass[k] * 2.0, bass[k] * 2.0, 7.0, 0.42), at + 0.144)
		if k % 2 == 1:
			_add(s, _noise(0.14, 900.0, 4600.0, 24.0, 0.55), at)
	return s


static func _notes(hz: Array, step: float, gain: float) -> PackedFloat32Array:
	var s := _buf(step * hz.size() + 0.5)
	for k in hz.size():
		_add(s, _tone(0.5, hz[k], hz[k], 7.5, gain), k * step)
	return s


static func _add(into: PackedFloat32Array, one: PackedFloat32Array, at: float) -> void:
	var o := int(at * RATE)
	for i in one.size():
		if o + i < into.size():
			into[o + i] += one[i]


static func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var s := a.duplicate() if a.size() >= b.size() else b.duplicate()
	var other := b if a.size() >= b.size() else a
	for i in other.size():
		s[i] += other[i]
	return s


## Onda simples para a interface (sem posição no espaço).
static func ui(parent: Node, id: String, db := -13.0) -> void:
	if DisplayServer.get_name() == "headless" or not GameOptions.som():
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream(id)
	p.volume_db = db
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
