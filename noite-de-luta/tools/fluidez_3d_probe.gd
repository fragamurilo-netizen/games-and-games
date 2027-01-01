extends SceneTree
## godot --headless --path . --script res://tools/fluidez_3d_probe.gd
## -- --medir compara uma versão anterior sem os novos critérios.
## -- --picos identifica o lado, o golpe e a fase dos maiores solavancos.
## A mesma troca a 30 e 60 Hz. Mede os pontos da malha no plano da lona.
## Aceleração nos braços é relativa ao tronco para descontar o avanço do corpo.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
## P90 máximo de aceleração das mãos (g) na guarda e na volta. Evitar
## melhorar a métrica freando os ataques, mantendo também um piso de
## velocidade do punho em toda a troca e o instante de cada ataque.
const GUARD_LIMIT := {30: 1.30, 60: 1.06}
const RETURN_LIMIT := {30: 8.60, 60: 10.60}
const SEQUENCE := [
	{"type":"move", "move":"cortar", "mover":0, "lane":0.36, "angle":-0.24},
	{"k":"jab"}, {"k":"direto", "hit":false, "def":"slip"},
	{"k":"gancho", "side":1, "z":"body"}, {"k":"direto", "hit":false, "def":"block"},
	{"type":"move", "move":"cortar", "mover":1, "lane":-0.32, "angle":0.26},
	{"k":"chute_baixo", "z":"leg", "side":1}, {"k":"uppercut"},
	{"k":"chute_corpo", "z":"body", "side":1}, {"k":"jab", "side":1},
	{"k":"direto_corpo", "z":"body"}, {"k":"chute_frontal", "z":"body", "side":1},
]
var errors := 0
var data := {}
var previous := [[], []]
var dt := 0.0
var touches := 0
var verbose := false
var measure_only := false


func _initialize() -> void:
	verbose = "--picos" in OS.get_cmdline_user_args()
	measure_only = "--medir" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 1
	for hz in [30, 60]:
		await _trial(hz)
	quit(int(errors > 0))


func _trial(hz: int) -> void:
	dt = 1.0 / hz
	data = {}
	previous = [[], []]
	touches = 0
	var w := GameWorld.new()
	w.rng.seed = 41
	var a := FighterGenerator.make(w, "M77", 74.0, 27, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 74.0, 28, false, "USA")
	a.base = "boxe"
	b.base = "muay_thai"
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.size = Vector2(640, 360)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	var view := FightView3D.new()
	view.setup(stage)
	view.size = stage.size
	root.add_child(view)
	stage.set_process(false)
	view.set_process(false)
	await process_frame
	for tick in hz:
		stage._process(dt)
		view._process(dt)
	if not measure_only:
		_controls(stage.rigs[0])
	for n in SEQUENCE.size():
		var beat := {"r":1, "t":2.0 + n, "type":"golpe", "side":0, "pos":"solto", "top":-1, "g":"", "dist":1,
			"cage":false, "hit":true, "def":"", "z":"head", "dmg":0.36, "quality":0.8, "impulse":0.6, "cadence":100}
		beat.merge(SEQUENCE[n], true)
		stage.add_beat(beat)
		var landed := false
		var rest := 0
		for tick in 3 * hz:
			stage._process(dt)
			view._process(dt)
			var cue := stage.motion_cue()
			var strike: bool = cue.get("type", "") == "golpe"
			if strike and is_zero_approx(float(cue.p) - float(cue.at)) and not landed:
				landed = true
				touches += 1
			for i in 2:
				_sample(view, i, cue, strike)
			if stage.idle():
				rest += 1
				if rest >= roundi(0.4 * hz):
					break
	_report(hz)
	view.queue_free()
	stage.free()
	await process_frame


func _controls(r: Rig2D) -> void:
	# Em cada sentido a cabeça sai aos poucos. A mão de trás continua
	# mais alta que a da frente quando o jogador protege o corpo.
	for side: float in [-1.0, 1.0]:
		var motion := Motion.new()
		var cue := {"type":"move", "p":0.0, "side":0, "player":0, "pos":"solto", "k":"",
			"slip_side":side, "protect":Vector2(0.0, 0.5), "low_guard":0.75}
		motion.sample(r, r.joints(0, 0, 1.0), 0, cue)
		if motion.slip * side < 0.12 or motion.slip * side > 0.23 or motion.ribs_arm != r.lead() or motion.catch_front.y <= motion.catch_rear.y:
			errors += 1
			push_error("Perda de direção, de controle da esquiva ou de proteção nas costelas")


func _add(key: String, v: float) -> void:
	if not is_finite(v):
		errors += 1
		return
	if not data.has(key):
		data[key] = []
	data[key].append(v)


func _sample(view: FightView3D, i: int, cue: Dictionary, strike: bool) -> void:
	var fig: Dictionary = view._figs[i]
	var p := Steady.points(fig)
	var u := float(fig.joints.U)
	var history: Array = previous[i]
	if p.size() != J.COUNT:
		errors += 1
		return
	for j in p.size():
		p[j] = view.on_canvas(p[j])
	var busy := strike and int(cue.side) == i
	var rest := not strike
	if history.size() == 2:
		var a: PackedVector3Array = history[0]
		var b: PackedVector3Array = history[1]
		var acc := 0.215 / (9.81 * dt * dt)
		var hip := p[J.HIP] - b[J.HIP] * 2.0 + a[J.HIP]
		var neck := p[J.NECK] - b[J.NECK] * 2.0 + a[J.NECK]
		var axis := Vector3.UP
		var line := (b[J.HP + 1] - b[J.HP]).slide(axis)
		var turn := (a[J.HP + 1] - a[J.HP]).slide(axis).signed_angle_to(line, axis)
		var now := line.signed_angle_to((p[J.HP + 1] - p[J.HP]).slide(axis), axis)
		_add("bacia_g", hip.length() * acc)
		_add("giro_graus_s2", absf(rad_to_deg(now - turn)) / (dt * dt))
		if verbose and (absf(rad_to_deg(now - turn)) / (dt * dt) > 22000.0 or hip.length() * acc > 10.0):
			print("pico lado %d %s p%.2f giro %.1f → %.1f° peso %.1fg" %
				[i, cue.get("k", ""), float(cue.get("p", 0.0)), rad_to_deg(turn), rad_to_deg(now), hip.length() * acc])
		for s in 2:
			var hand := p[J.WR + s] - b[J.WR + s] * 2.0 + a[J.WR + s] - neck
			var elbow := p[J.EL + s] - b[J.EL + s] * 2.0 + a[J.EL + s] - neck
			if rest:
				_add("guarda_g", hand.length() * acc)
			elif busy and float(cue.p) > float(cue.at) + 0.10:
				_add("recolhe_g", hand.length() * acc)
			_add("cotovelo_g", elbow.length() * acc)
			var toe := p[J.TO + s]
			if toe.y < 0.06 * u and b[J.TO + s].y < 0.06 * u:
				var speed := (toe - b[J.TO + s]).slide(axis).length() * 0.215 / dt
				_add("desliza_pct", 100.0 if speed > 0.25 else 0.0)
			if busy:
				_add("velocidade_mao_ms", p[J.WR + s].distance_to(b[J.WR + s]) * 0.215 / dt)
		history.pop_front()
	history.append(p)


func _report(hz: int) -> void:
	print("Fluidez %d Hz, %d golpes no instante de contato" % [hz, touches])
	if touches != 10:
		errors += 1
	for k in ["guarda_g", "recolhe_g", "cotovelo_g", "bacia_g", "giro_graus_s2", "desliza_pct", "velocidade_mao_ms"]:
		var samples: Array = data.get(k, [])
		if samples.size() < 80:
			errors += 1
			continue
		samples.sort()
		var mean := float(samples.reduce(func(x: float, y: float) -> float: return x + y, 0.0)) / samples.size()
		var p90 := float(samples[floori(samples.size() * 0.90)])
		print("  %-20s n %4d média %7.3f p90 %7.3f pico %7.3f" % [k, samples.size(), mean, p90, samples.back()])
		if measure_only:
			continue
		var bad := false
		match k:
			"guarda_g":
				bad = p90 > float(GUARD_LIMIT[hz])
			"recolhe_g":
				bad = p90 > float(RETURN_LIMIT[hz])
			"desliza_pct":
				bad = mean > 3.0
			"velocidade_mao_ms":
				bad = p90 < 3.3
		if bad:
			errors += 1
			push_error("Movimento fora da faixa em %s a %d Hz" % [k, hz])
	print("Falhas acumuladas %d" % errors)
