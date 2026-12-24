class_name CarSounds
extends RefCounted
## Sons curtos do carro parado: maçaneta, porta batendo, vidro estourando, arranque, ferramenta na
## fechadura, faísca e alarme. Gerados na hora, sem arquivo, uma vez por tipo, numa tarefa em
## segundo plano; se o som ainda não ficou pronto ele só não toca naquela vez.

const RATE := 22050
const KINDS := ["macaneta", "porta_fecha", "vidro", "arranque", "arranque_moto", "eletrico", "fechadura", "faisca", "alarme", "tranco"]
const HEAR := 45.0

static var _clips: Dictionary = {}
static var _task := -1


## Prepara tudo antes do primeiro uso (o jogo chama ao montar).
static func warm() -> void:
	if _task < 0:
		_task = WorkerThreadPool.add_task(_build_all, false, "Sons do carro")


static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -2


static func play(at: Node3D, kind: String, db := 0.0, pitch := 1.0) -> void:
	if not at.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if _task == -1:
		warm()
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		finish()
	var p := AudioStreamPlayer3D.new()
	p.stream = _clips[kind]
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.max_distance = HEAR
	p.unit_size = 7.0
	at.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func _build_all() -> void:
	for k: String in KINDS:
		_clips[k] = EngineAudio._wav(clip(k), false)


static func clip(kind: String) -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var len_s: float = {"macaneta": 0.16, "porta_fecha": 0.34, "vidro": 0.9, "arranque": 0.95, "arranque_moto": 0.8,
		"eletrico": 0.7, "fechadura": 0.22, "faisca": 0.16, "alarme": 1.0, "tranco": 0.22}[kind]
	var n := int(RATE * len_s)
	var out := PackedFloat32Array()
	out.resize(n)
	match kind:
		"macaneta":
			_click(out, rng, 0.0, 1500.0, 160.0, 0.6)
			_click(out, rng, 0.06, 780.0, 90.0, 1.0)
		"tranco":
			_click(out, rng, 0.0, 420.0, 60.0, 1.0)
			_click(out, rng, 0.045, 980.0, 110.0, 0.5)
		"porta_fecha":
			_click(out, rng, 0.0, 74.0, 17.0, 1.0)      # caixa da porta
			_click(out, rng, 0.004, 190.0, 38.0, 0.6)
			_click(out, rng, 0.016, 1150.0, 120.0, 0.35)  # trinco
			_click(out, rng, 0.05, 330.0, 60.0, 0.2)
		"vidro":
			var low := 0.0
			for i in n:
				var t := float(i) / RATE
				var white := rng.randf() * 2.0 - 1.0
				low = low * 0.55 + white * 0.45
				out[i] = (white - low) * exp(-t * 16.0) * 0.9
			for k in 46:                              # estilhaços caindo
				_click(out, rng, 0.01 + 0.62 * pow(rng.randf(), 1.7), rng.randf_range(2600.0, 7200.0), rng.randf_range(45.0, 120.0), rng.randf_range(0.08, 0.4))
		"arranque", "arranque_moto":
			# o motor de arranque gira em solavancos (compressão de cada cilindro) e o motor pega
			var moto := kind == "arranque_moto"
			var pegou := len_s * 0.66
			var fase := 0.0
			var ronco := 0.0
			for i in n:
				var t := float(i) / RATE
				var beat := 0.5 + 0.5 * sin(TAU * (13.0 if moto else 9.5) * t)
				fase += TAU * (310.0 if moto else 225.0) * (0.9 + 0.16 * beat) / RATE
				var on := 1.0 - smoothstep(pegou, pegou + 0.07, t)
				var s := (sin(fase) * 0.4 + sin(fase * 2.0) * 0.25 + sin(fase * 5.0) * 0.14 + (rng.randf() - 0.5) * 0.3) * (0.45 + 0.55 * beat) * on
				var rise := smoothstep(pegou - 0.02, pegou + 0.08, t)
				ronco += TAU * (70.0 if moto else 42.0) * (1.0 + 0.7 * exp(-pow((t - pegou - 0.12) * 9.0, 2.0))) / RATE
				s += (sin(ronco) + 0.6 * sin(ronco * 2.0) + 0.35 * sin(ronco * 3.0)) * rise * 0.55 * (1.0 - smoothstep(len_s - 0.16, len_s, t))
				out[i] = s * smoothstep(0.0, 0.02, t)
		"eletrico":
			for i in n:
				var t := float(i) / RATE
				var a := smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.35, len_s, t))
				out[i] = (sin(TAU * 523.0 * t) + (sin(TAU * 784.0 * t) if t > 0.16 else 0.0)) * a * 0.5
		"fechadura":
			for k in 4:
				_click(out, rng, 0.05 * k + rng.randf() * 0.015, rng.randf_range(1900.0, 3400.0), 190.0, rng.randf_range(0.3, 0.8))
		"faisca":
			for i in n:
				var t := float(i) / RATE
				var gate := 1.0 if fposmod(t * 61.0 + sin(t * 190.0) * 0.3, 1.0) < 0.4 else 0.1
				out[i] = (rng.randf() * 2.0 - 1.0) * gate * exp(-t * 14.0)
		"alarme":
			for i in n:
				var t := float(i) / RATE
				var on := smoothstep(0.0, 0.01, fposmod(t, 0.5)) * (1.0 - smoothstep(0.24, 0.26, fposmod(t, 0.5)))
				out[i] = (signf(sin(TAU * 420.0 * t)) * 0.5 + signf(sin(TAU * 530.0 * t)) * 0.5) * on
	return EngineAudio._pack(out, 0.8)


static func _click(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, hz: float, decay: float, amp: float) -> void:
	var i0 := int(at * RATE)
	var last := mini(out.size(), i0 + int(RATE * 7.0 / decay))
	for i in range(i0, last):
		var t := float(i - i0) / RATE
		out[i] += (sin(TAU * hz * t) + (rng.randf() * 2.0 - 1.0) * 0.45) * exp(-t * decay) * amp
