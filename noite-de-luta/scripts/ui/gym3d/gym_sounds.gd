extends AudioStreamPlayer
## Sons secos de academia que a biblioteca da luta não tem: a pera na prancha, a corrente do saco e o elástico do
## teto-solo. São sintetizados uma vez e guardados; nenhum arquivo novo no pacote.
const RATE := 22050
static var _made := {}


func _init() -> void:
	bus = &"SFX"
	max_polyphony = 8


func hit(sound: String, db := -8.0, tone := 1.0) -> void:
	if not AppSettings.sound or not is_inside_tree():
		return
	stream = _stream(sound)
	volume_db = db
	pitch_scale = tone * randf_range(0.97, 1.03)
	play()


static func _stream(sound: String) -> AudioStreamWAV:
	if _made.has(sound):
		return _made[sound]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	var span: float = {"pera": 0.11, "corrente": 0.34, "elastico": 0.22}.get(sound, 0.1)
	var n := int(span * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	# Estalos da corrente: instante, tom e força de cada elo.
	var links: Array = []
	for i in 9:
		links.append([rng.randf() * 0.2, rng.randf_range(2300.0, 5200.0), rng.randf_range(0.3, 1.0)])
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match sound:
			"pera":
				# Madeira curta e o tapa do couro em cima.
				low = lerpf(low, noise, 0.35)
				v = 0.62 * sin(TAU * 196.0 * t) * exp(-t * 46.0) + 0.36 * sin(TAU * 412.0 * t + 0.4) * exp(-t * 64.0) + 0.16 * sin(TAU * 905.0 * t) * exp(-t * 110.0) + 0.55 * low * exp(-t * 260.0)
			"corrente":
				for link: Array in links:
					var d := t - float(link[0])
					if d > 0.0:
						v += 0.11 * float(link[2]) * sin(TAU * float(link[1]) * d) * exp(-d * 120.0)
				v += 0.03 * noise * exp(-t * 14.0)
			_:
				var f := 92.0 + 74.0 * exp(-t * 18.0)
				v = 0.5 * sin(TAU * f * t) * exp(-t * 17.0) + 0.16 * sin(TAU * f * 2.02 * t) * exp(-t * 26.0) + 0.10 * noise * exp(-t * 150.0)
		v *= minf(1.0, t * 900.0) * minf(1.0, (span - t) * 60.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	_made[sound] = s
	return s
