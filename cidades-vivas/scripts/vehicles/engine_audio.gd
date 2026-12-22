class_name EngineAudio
extends Node
## Som dos veículos: motor de quem o jogador dirige (pelo giro, pela carga e pelos cilindros),
## pneu cantando, vento, tique da seta e o motor dos três carros mais próximos que passam. Tudo é
## gerado na hora, sem arquivo, numa tarefa em segundo plano por tipo de motor; o tom acompanha o
## giro pelo pitch_scale, por isso cada tipo precisa só de dois laços: solto e puxando.

const RATE := 22050
const REF := 100.0               ## explosões por segundo do laço gerado
const NEAR := 3                  ## carros do trânsito com som
const HEAR := 38.0               ## metros até sumir

class Voice:
	var soft := AudioStreamPlayer.new()
	var full := AudioStreamPlayer.new()
	var key := ""
	var car: Vehicle
	var level := 0.0

class Job:
	var task := -1
	var soft := PackedByteArray()
	var full := PackedByteArray()
	var key := ""

	func run(kind: String, cylinders: int) -> void:
		soft = EngineAudio.engine_loop(kind, cylinders, false)
		full = EngineAudio.engine_loop(kind, cylinders, true)

static var _loops: Dictionary = {}       ## tipo de motor -> [laço solto, laço puxando]
var game: Node
var _own := Voice.new()
var _others: Array[Voice] = []
var _jobs: Array[Job] = []
var _screech := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _tick := AudioStreamPlayer.new()
var _tick_on := false
var _pick_t := 0.0


func setup(g: Node) -> void:
	game = g
	name = "SomDosMotores"


func _ready() -> void:
	for i in NEAR:
		_others.append(Voice.new())
	for vc: Voice in _others + [_own]:
		for p: AudioStreamPlayer in [vc.soft, vc.full]:
			p.volume_db = -80.0
			add_child(p)
	for p: AudioStreamPlayer in [_screech, _wind, _tick]:
		p.volume_db = -80.0
		add_child(p)
	_screech.stream = _wav(noise_loop(true), true)
	_wind.stream = _wav(noise_loop(false), true)
	_tick.stream = _wav(tick_clip(), false)


func _exit_tree() -> void:
	for j in _jobs:
		WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs.clear()


func _process(delta: float) -> void:
	for i in range(_jobs.size() - 1, -1, -1):
		var j := _jobs[i]
		if WorkerThreadPool.is_task_completed(j.task):
			WorkerThreadPool.wait_for_task_completion(j.task)
			_loops[j.key] = [_wav(j.soft, true), _wav(j.full, true)]
			_jobs.remove_at(i)
	if game == null or game.get("player") == null:
		return
	var mine: Vehicle = game.player.vehicle if is_instance_valid(game.player.vehicle) else null
	if mine and (mine.is_light() or mine.health <= 0.0):
		mine = null
	_own.car = mine
	_voice(_own, 0.55, delta)
	var burn := mine.chassis.burning() if mine and not mine.is_boat() else 0.0
	_loop(_screech, burn * 0.5, 0.85 + 0.3 * burn)
	var fast := smoothstep(14.0, 50.0, absf(mine.speed)) if mine else 0.0
	_loop(_wind, fast * 0.3, 0.7 + 0.5 * fast)
	var lit := mine != null and mine.signal_side != 0 and fposmod(Time.get_ticks_msec() * 0.001 * Vehicle.BLINK_HZ, 1.0) < 0.5
	if lit != _tick_on:
		_tick_on = lit
		if mine and mine.signal_side != 0:
			_tick.volume_db = -20.0
			_tick.pitch_scale = 1.0 if lit else 0.82
			_tick.play()
	_pick_t -= delta
	if _pick_t <= 0.0:
		_pick_t = 0.4
		_pick(mine)
	var ear: Vector3 = game.player.global_position
	for vc in _others:
		var amp := 0.0
		if is_instance_valid(vc.car) and (vc.car.mode == Vehicle.AI or vc.car.mode == Vehicle.RACE):
			var pt := vc.car.power
			pt.follow(vc.car.speed, 0.25 if vc.car.braking else 0.6, delta)
			amp = 0.24 * pow(clampf(1.0 - vc.car.global_position.distance_to(ear) / HEAR, 0.0, 1.0), 1.6)
		_voice(vc, amp, delta)


## Os carros andando mais perto do jogador; quem já tem voz fica com ela para o som não pular.
func _pick(mine: Vehicle) -> void:
	var ear: Vector3 = game.player.global_position
	var near: Array = []
	var flows: Array = [game.traffic.cars if game.get("traffic") else []]
	if game.get("region_traffic"):
		flows.append(game.region_traffic.cars)
	if game.get("race"):
		flows.append(game.race.cars)
	for list: Array in flows:
		for c: Variant in list:
			if not is_instance_valid(c.v) or c.v == mine:
				continue
			var d := (c.v as Vehicle).global_position.distance_squared_to(ear)
			if d < HEAR * HEAR:
				near.append([d, c.v])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), NEAR))
	var wanted: Array = near.map(func(e: Array) -> Vehicle: return e[1])
	for vc in _others:
		if is_instance_valid(vc.car) and vc.car in wanted:
			wanted.erase(vc.car)
		else:
			vc.car = null
	for vc in _others:
		if vc.car == null and not wanted.is_empty():
			vc.car = wanted.pop_front()


func _voice(vc: Voice, amp: float, delta: float) -> void:
	if not is_instance_valid(vc.car):
		amp = 0.0
	else:
		var pt := vc.car.power
		var key := "%s%d" % [pt.kind, pt.cylinders]
		if key != vc.key:
			if vc.level > 0.02:
				amp = 0.0                         # abaixa o anterior antes de trocar de motor
			elif not _loops.has(key):
				_generate(key, pt)
				amp = 0.0
			else:
				vc.key = key
				vc.soft.stream = _loops[key][0]
				vc.full.stream = _loops[key][1]
	vc.level = move_toward(vc.level, amp, delta * 1.6)
	var pull := 0.0
	var pitch := 1.0
	if is_instance_valid(vc.car):
		var pt := vc.car.power
		var x := pt.rpm
		if vc.car.is_boat():
			x = 0.16 + 0.75 * clampf(absf(vc.car.speed) / maxf(vc.car.max_speed(), 1.0), 0.0, 1.0)
		pull = pt.load
		pitch = clampf(fire_rate(pt, x) / REF, 0.12, 4.0)
		if pt.kind == "eletrico":
			vc.level *= clampf(absf(vc.car.speed) * 0.2, 0.0, 1.0)
	_loop(vc.soft, vc.level * (1.0 - 0.6 * pull), pitch)
	_loop(vc.full, vc.level * pull, pitch)


## Explosões por segundo nesse giro (motor de quatro tempos). O elétrico usa o giro direto.
static func fire_rate(pt: Powertrain, x: float) -> float:
	if pt.kind == "eletrico":
		return 60.0 + 340.0 * x
	return pt.redline * x / 60.0 * pt.cylinders * 0.5


static func _loop(p: AudioStreamPlayer, amp: float, pitch: float) -> void:
	if amp < 0.004 or p.stream == null:
		if p.playing:
			p.stop()
		return
	p.pitch_scale = maxf(pitch, 0.05)
	p.volume_db = linear_to_db(amp)
	if not p.playing:
		p.play()


func _generate(key: String, pt: Powertrain) -> void:
	for j in _jobs:
		if j.key == key:
			return
	var job := Job.new()
	job.key = key
	job.task = WorkerThreadPool.add_task(job.run.bind(pt.kind, pt.cylinders), false, "Motor")
	_jobs.append(job)


static func _wav(data: PackedByteArray, looped: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size() / 2
	return w


## Um laço que emenda sem estalo: número inteiro de voltas do motor. Cada explosão é um pulso
## que decai em dois tons do escapamento; os cilindros têm força um pouco diferente, o que dá o
## ronco grave de cada configuração (o de um cilindro bate, o V8 embola, o seis alisa).
static func engine_loop(kind: String, cylinders: int, pulling: bool) -> PackedByteArray:
	var period := int(RATE / REF)
	var fires := cylinders * maxi(int(roundf(60.0 / cylinders)), 1)
	var n := period * fires
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s%d" % [kind, cylinders])
	if kind == "eletrico":
		for i in n:
			var t := TAU * REF * i / float(period * REF)
			out[i] = sin(t * 2.0) * 0.4 + sin(t * 6.0) * (0.3 if pulling else 0.14) + sin(t * 14.0) * 0.1
	else:
		var power := PackedFloat32Array()
		var late := PackedInt32Array()
		var uneven := 0.3 if cylinders == 8 or cylinders <= 2 else (0.1 if cylinders == 6 else 0.18)
		for c in cylinders:
			power.append(1.0 - uneven * rng.randf())
			late.append(int(period * uneven * 0.3 * rng.randf()))
		var low := {"diesel": 62.0, "moto": 150.0}.get(kind, 88.0) as float
		var high := {"diesel": 640.0, "moto": 980.0}.get(kind, 430.0) as float
		var bite := (0.75 if kind == "diesel" else 0.5) if pulling else (0.4 if kind == "diesel" else 0.16)
		var tail := period * 3
		for f in fires:
			var c := f % cylinders
			var at := f * period + late[c]
			var hiss := 0.0
			for k in tail:
				var t := float(k) / RATE
				hiss = hiss * 0.6 + (rng.randf() * 2.0 - 1.0) * 0.4
				var s := sin(TAU * low * t) * exp(-t * 90.0)
				s += sin(TAU * high * t) * exp(-t * 330.0) * bite
				s += hiss * exp(-t * 260.0) * bite * 0.8
				out[(at + k) % n] += s * power[c]
	return _pack(out, 0.8)


## Laço de ruído: pneu cantando (agudo, com tom) ou vento na carroceria (grave).
static func noise_loop(tire: bool) -> PackedByteArray:
	var n := RATE
	var fade := RATE / 8
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var y1 := 0.0
	var y2 := 0.0
	var low := 0.0
	# ressonador em torno de 1150 Hz para a borracha; filtro simples para o vento
	var w := TAU * 1150.0 / RATE
	var r := 0.985
	for i in n + fade:
		var white := rng.randf() * 2.0 - 1.0
		if tire:
			var y := white + 2.0 * r * cos(w) * y1 - r * r * y2
			y2 = y1
			y1 = y
			raw[i] = y * (0.8 + 0.2 * sin(TAU * 31.0 * i / RATE))
		else:
			low = low * 0.94 + white * 0.06
			raw[i] = low
	var out := raw.slice(0, n)
	for i in fade:                      # cruza o fim com o começo para o laço não estalar
		var k := float(i) / fade
		out[i] = raw[i] * sqrt(k) + raw[n + i] * sqrt(1.0 - k)
	return _pack(out, 0.7)


static func tick_clip() -> PackedByteArray:
	var out := PackedFloat32Array()
	out.resize(int(RATE * 0.03))
	for i in out.size():
		var t := float(i) / RATE
		out[i] = (sin(TAU * 2300.0 * t) + sin(TAU * 3700.0 * t) * 0.5) * exp(-t * 260.0)
	return _pack(out, 0.8)


static func _pack(s: PackedFloat32Array, peak: float) -> PackedByteArray:
	var mean := 0.0
	for x in s:
		mean += x
	mean /= s.size()
	var top := 0.0001
	for x in s:
		top = maxf(top, absf(x - mean))
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int((s[i] - mean) / top * peak * 32000.0))
	return data
