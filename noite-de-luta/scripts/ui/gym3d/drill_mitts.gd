extends "res://scripts/ui/gym3d/drill_strike.gd"
## Manopla: o técnico mostra a mão e cobra resposta. Golpe certo na hora, e a cabeça fora da linha quando ele devolve.
## São os comandos da luta: a sequência que ele pede aparece em cima, com o botão de cada golpe.
const REF := 15000.0
const SERIES := [["jab", "direto"], ["jab", "jab", "direto"], ["jab", "direto", "gancho"], ["jab", "direto", "esquiva", "direto"], ["esquiva", "gancho", "direto"],
	["jab", "upper", "gancho"], ["direto", "corpo", "gancho"], ["direto", "gancho", "esquiva", "chute"], ["jab", "direto", "chute"], ["jab", "esquiva", "esquiva", "direto", "gancho"],
	["jab", "direto", "joelho"], ["jab", "corpo", "gancho", "chute"], ["esquiva", "direto", "gancho", "chute_alto"]]
## Onde a manopla espera cada golpe, a partir do pescoço do técnico: [mão dele, ponto, para onde a palma olha].
const MARKS := {
	"jab": [0, Vector3(1.60, 0.00, 0.50), Vector3(-1, 0, 0)],
	"direto": [1, Vector3(1.62, -0.05, -0.42), Vector3(-1, 0, 0)],
	"gancho": [0, Vector3(1.42, -0.02, 0.80), Vector3(-0.35, 0, -0.9)],
	"upper": [1, Vector3(1.32, -0.62, -0.30), Vector3(-0.3, 0.95, 0)],
	"corpo": [0, Vector3(1.18, -1.20, 0.72), Vector3(-0.35, 0, -0.9)],
	"chute": [1, Vector3(1.15, -1.25, -0.95), Vector3(-0.5, 0, 0.85)],
	"chute_alto": [1, Vector3(1.15, 0.05, -0.95), Vector3(-0.5, 0, 0.85)],
	"joelho": [1, Vector3(1.05, -1.45, -0.15), Vector3(-0.75, -0.6, 0)],
	"gancho_tras": [1, Vector3(1.42, -0.02, -0.80), Vector3(-0.35, 0, 0.9)],
	"overhand": [1, Vector3(1.46, 0.12, -0.62), Vector3(-0.7, 0.35, 0.6)],
	"upper_frente": [0, Vector3(1.32, -0.62, 0.30), Vector3(-0.3, 0.95, 0)],
	"corpo_tras": [1, Vector3(1.18, -1.20, -0.72), Vector3(-0.35, 0, 0.9)],
	"jab_corpo": [0, Vector3(1.42, -1.10, 0.36), Vector3(-1, 0, 0)],
	"direto_corpo": [1, Vector3(1.42, -1.10, -0.32), Vector3(-1, 0, 0)],
	"cotovelo": [1, Vector3(1.12, 0.00, -0.56), Vector3(-0.45, 0, 0.85)],
	"cotovelo_frente": [0, Vector3(1.12, 0.00, 0.56), Vector3(-0.45, 0, -0.85)],
}
## Com um golpe em treino, ele entra no meio dos pedidos.
const LESSONS := [["arma"], ["jab", "arma"], ["jab", "direto", "arma"], ["esquiva", "arma"], ["arma", "direto"], ["jab", "arma", "esquiva", "direto"]]

var coach: RefCounted
var cue := ""
var cue_t := 0.0
var cue_len := 1.0
var wait := 0.7
var cues := 0
var hit := 0
var ducked := 0
var swings := 0
var quick := 0.0
var _turn := false
var _again := false
var _pads: Array[MeshInstance3D] = []
var _late := 0
var _swing := -1.0
var _slipped := false


func _setup() -> void:
	title = I18n.t("Manopla")
	length = 36.0
	left = length
	pause = 9.0
	tires = false
	coach = ctx.coach
	var spot: Vector2 = ctx.get("spot", hero.at)
	var face: float = ctx.get("face", hero.yaw)
	var way := Vector2.from_angle(face)
	hero.place(spot - way * 0.58 * M, face)
	coach.place(spot + way * 0.58 * M, face + PI)
	_way = way
	coach.perform("manopla", {"marks": [null, null], "give": 0.0, "blind": true})
	_arm(true, true, true)
	coach.gaze = Vector3.INF
	_profile(coach.at, [coach], true, 0.96)
	for s in 2:
		var pad_mesh := _make_pad()
		view.room.add_child(pad_mesh)
		_pads.append(pad_mesh)
	_hold()


func _leather(tint: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic_specular = 0.5
	return mat


## A peça que ele segura em cada mão, com a face de bater em +Z.
func _make_pad() -> MeshInstance3D:
	var pad_mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 20
	ball.rings = 10
	pad_mesh.mesh = ball
	pad_mesh.material_override = _leather(Color("#16171A"), 0.42)
	var dot := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.26
	disc.bottom_radius = 0.26
	disc.height = 0.08
	disc.radial_segments = 24
	disc.rings = 0
	dot.mesh = disc
	dot.material_override = _leather(Color("#C8202A"), 0.5)
	dot.rotation.x = PI * 0.5
	dot.position.z = 0.47
	pad_mesh.add_child(dot)
	return pad_mesh


## Largura, altura e grossura da peça, em metros, e quanto ela fica à frente da mão.
func _pad_size() -> Vector3:
	return Vector3(0.20, 0.25, 0.075)


func _calls() -> Array:
	return SERIES


func _lessons() -> Array:
	return LESSONS


func _exit_tree() -> void:
	super._exit_tree()
	for p in _pads:
		if is_instance_valid(p):
			p.queue_free()


func _bank() -> Array:
	return [
		{"k": "chain", "n": 26, "t": I18n.t("26 sem errar")},
		{"k": "calls", "n": 7, "t": I18n.t("7 sequências inteiras")},
		{"k": "afiado", "n": 16, "t": I18n.t("16 respostas rápidas")},
		{"k": "esquiva", "n": 5, "t": I18n.t("5 esquivas")},
	]


## A mão do técnico que recebe este golpe. Contra canhoto o espelho troca os lados.
func _hand(key: String) -> int:
	var s := int((_at(key))[0])
	return 1 - s if southpaw() else s


func _at(key: String) -> Array:
	return MARKS.get(String(study.move) if key == ARM else key, MARKS.direto)


func _mark(key: String) -> Vector3:
	var v: Vector3 = _at(key)[1]
	return Vector3(v.x, v.y, -v.z) if southpaw() else v


func _palm(key: String) -> Vector3:
	var v: Vector3 = _at(key)[2]
	return Vector3(v.x, v.y, -v.z) if southpaw() else v


## As manoplas acompanham as mãos dele a cada quadro.
func _hold() -> void:
	var face: Basis = coach.root.global_transform.basis.orthonormalized()
	for s in 2:
		var palm := Vector3(1, 0, 0)
		if cue != "" and cue != "esquiva" and _holds(cue, s):
			var v := _palm(cue)
			palm = Vector3(-v.x, v.y, v.z)
		var out := (face * palm).normalized()
		var up := Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT
		var b := Basis.looking_at(-out, up)
		_pads[s].global_transform = Transform3D(b.scaled_local(_pad_size() * M), (coach.hands[s] as Vector3) + out * 0.10 * M)


## Esta mão dele recebe o golpe pedido?
func _holds(key: String, s: int) -> bool:
	return _hand(key) == s


## Onde ele põe cada mão para este pedido.
func _offer(key: String) -> Array:
	var marks: Array = [null, null]
	marks[_hand(key)] = _mark(key)
	return marks


## Quanto tempo ele espera por este golpe: um chute demora mais do que um jab.
func _patience(_key: String) -> float:
	return 1.0


func _next() -> void:
	if combo.is_empty() or combo_i >= combo.size():
		var calls := _calls()
		var lessons := _lessons()
		var top := clampi(3 + int((1.0 - left / length) * 9.0) + roundi(2.0 * skill_k()), 3, calls.size())
		_turn = not _turn
		if _turn and not study.is_empty():
			_order(lessons[rng.randi() % clampi(2 + int((1.0 - left / length) * 6.0), 2, lessons.size())], 1.0)
		else:
			_order(calls[rng.randi() % top], 1.0)
	cue = String(combo[combo_i])
	# O golpe em treino pede três dedos ao mesmo tempo: o técnico segura a mão ali um pouco mais.
	cue_len = lerpf(1.30, 0.72, 1.0 - left / length) * lerpf(0.94, 1.12, skill_k()) * (1.45 if cue == ARM else 1.0) * _patience(cue)
	cue_t = 0.0
	cues += 1
	hands.ask = cue if cues < 14 or cue == ARM else ""
	if cue == "esquiva":
		swings += 1
		_swing = 0.0
		coach.act_data.marks = [null, null]
	else:
		coach.act_data.marks = _offer(cue)


func _want(move: String) -> void:
	if not on or over:
		return
	touch = hands.touch
	pad = hands.pad
	var mine := _own(move) or _again and _queue_mine
	_again = false
	if move == ARM:
		move = String(study.move)
	if cue == "" or _clock < _free_at:
		# Entre um pedido e outro o dedo pode se adiantar um pouco: o golpe fica guardado.
		_queue = move
		_queue_mine = mine
		_queue_t = 0.22
		return
	_queue = ""
	if not (mine if cue == ARM else _kin(move, cue)):
		_wrong()
		return
	_answer()
	var at: Vector3 = coach.hands[_hand(cue)]
	hero.perform("golpe", {"k": move, "pick": rng.randi() % 4, "target": at})
	hero._blend = maxf(hero._blend, 0.5)
	_hits.append([Moves.seconds_to_hit(move), move, mine])
	_free_at = _clock + Moves.seconds_to_hit(move) * 0.7
	hit += 1
	_step()


func _slip(side: float) -> void:
	if not on or over or cue == "":
		return
	touch = hands.touch
	pad = hands.pad
	hero.perform("esquiva", {"side": side * hands.ahead if side != 0.0 else (-1.0 if southpaw() else 1.0)})
	if cue != "esquiva":
		_wrong()
		return
	_answer()
	ducked += 1
	_score_goal("esquiva", 1)
	_step()


## Resposta certa: quanto mais cedo, mais vale.
func _answer() -> void:
	var early := clampf(1.15 - cue_t / cue_len, 0.0, 1.0)
	quick += early
	var sharp := cue_t < cue_len * 0.36
	_gain((34.0 + 46.0 * early) * mult())
	_grow(2 if sharp else 1)
	if sharp:
		_score_goal("afiado", 1)
		_pop(I18n.t("Afiado"), true, coach.hands[0])


func _step() -> void:
	combo_i += 1
	cue = ""
	if combo_i >= combo.size():
		_gain(38.0 * combo.size() * mult())
		_score_goal("calls", 1)
		flash([I18n.t("Limpo"), I18n.t("Boa"), I18n.t("Isso!")][rng.randi() % 3], true)
		AudioManager.play("notify_good", -11.0)
		combo = []
		wait = 0.55
	else:
		wait = 0.16


func _wrong() -> void:
	flash(_name(cue) + "!", false)
	AudioManager.play("resvala", -10.0, 0.1)
	chain = 0
	_late += 1
	cue_t += cue_len * 0.25


func _contact(move: String) -> void:
	coach.act_data.give = 1.0
	_studied((coach.hands[0] as Vector3).lerp(coach.hands[1], 0.5) + Vector3(0, 0.25 * M, 0))
	_smack(move, 0.45 + 0.35 * float((Moves.STRIKES[move] as Dictionary).power), false)


func _run(delta: float) -> void:
	_strikes(delta)
	hero.tired = lerpf(0.1, 0.85, 1.0 - left / length)
	if cue == "":
		wait -= delta
		if wait <= 0.0 and left > 0.8:
			_next()
	else:
		cue_t += delta
		combo_t = combo_len * clampf(1.0 - cue_t / cue_len, 0.0, 1.0)
		if cue_t >= cue_len:
			if cue == "esquiva":
				flash(I18n.t("Tomou"), false)
				AudioManager.play("contato_couro", -6.0, 0.06)
				view.kick_camera(0.35)
				AudioManager.vibrate(40)
			else:
				flash(I18n.t("Tarde"), false)
			chain = 0
			cue = ""
			combo = []
			wait = 0.6
	_follow_hands(delta)
	_tick_view(delta)


## A fila guardada passa pelo pedido, não direto para o soco.
func _strikes(delta: float) -> void:
	_clock += delta
	idle = 0.0
	_land(delta)
	if _queue != "":
		_queue_t -= delta
		if _queue_t <= 0.0:
			_queue = ""
		elif cue != "" and _clock >= _free_at:
			_again = true
			_want(_queue)


func _run_out(delta: float) -> void:
	cue = ""
	hands.ask = ""
	super._run_out(delta)
	_follow_hands(delta)


func _tick_view(delta: float) -> void:
	super._tick_view(delta)
	_breathe(delta)


func _follow_hands(delta: float) -> void:
	coach.act_data.give = lerpf(float(coach.act_data.get("give", 0.0)), 0.0, 1.0 - exp(-delta * 11.0))
	# A volta do técnico: a manopla sai de fora e passa na altura da cabeça.
	if _swing >= 0.0:
		_swing += delta / maxf(0.3, cue_len)
		var s := 1 if southpaw() else 0
		var flank := 1.0 if s == 0 else -1.0
		var w := smoothstep(0.45, 1.05, _swing)
		var out := smoothstep(0.0, 0.4, _swing)
		var marks: Array = [null, null]
		marks[s] = Vector3(lerpf(1.55, 0.75, out), 0.10, 0.62 * flank).lerp(Vector3(0.75, 0.15, 1.45 * flank), out).lerp(Vector3(2.05, 0.10, -0.75 * flank), w)
		coach.act_data.marks = marks
		if _swing > 1.25:
			_swing = -1.0
			coach.act_data.marks = [null, null]
	_hold()


func step(delta: float) -> void:
	super.step(delta)
	if not on and not over:
		_hold()


func _parts() -> Array:
	return [[I18n.t("Precisão"), clampf(float(hit + ducked) / maxf(1.0, cues) - _late * 0.02, 0.0, 1.0), 0.42], [I18n.t("Reflexo"), quick / maxf(1.0, hit + ducked) * minf(1.0, (hit + ducked) / 16.0), 0.30], [I18n.t("Defesa"), float(ducked) / maxf(1.0, swings) if swings > 0 else 0.6, 0.28]]


## Joga sozinho, para os testes.
func bot(_at: float) -> void:
	if cue == "" or _clock < _free_at:
		return
	if cue == "esquiva":
		_slip(0.0)
	else:
		_want(cue)


func _paint(s: float) -> void:
	_board(s)
	_call_row(s, size.y > size.x)
	_floaters(s)
