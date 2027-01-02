extends "res://scripts/ui/gym3d/drill_mitts.gd"
## Aparador de chute: o técnico junta os dois aparadores onde quer a canela. Os pedidos são de perna, com mão para abrir
## caminho, e os últimos segundos são a rajada: chuta sem parar, uma perna depois da outra, até o gongo.
const KICK_CALLS := [["chute"], ["chute", "chute"], ["jab", "direto", "chute"], ["frontal_frente", "chute"], ["jab", "chute_baixo"], ["direto", "joelho"], ["jab", "direto", "chute_frente"],
	["esquiva", "chute"], ["chute_baixo", "chute_alto"], ["frontal_frente", "direto", "chute"], ["jab", "gancho", "chute_baixo"], ["esquiva", "direto", "chute_alto"], ["direto", "joelho", "chute"]]
const KICK_LESSONS := [["arma"], ["jab", "arma"], ["jab", "direto", "arma"], ["arma", "direto"], ["esquiva", "arma"], ["arma", "chute"]]
## Onde ficam os dois aparadores para a perna de trás de um destro: [mão direita dele, mão esquerda], para onde olham.
const HOLDS := {
	"corpo": [Vector3(1.74, -1.16, -0.70), Vector3(1.12, -1.16, -1.10), Vector3(-0.5, 0, -0.85)],
	"alto": [Vector3(1.70, 0.16, -0.66), Vector3(1.10, 0.16, -1.04), Vector3(-0.5, 0, -0.85)],
	"baixo": [Vector3(1.35, -2.25, -0.80), Vector3(0.72, -2.25, -1.12), Vector3(-0.5, 0, -0.85)],
	"frente": [Vector3(1.12, -1.34, 0.40), Vector3(1.12, -1.34, -0.40), Vector3(-1, 0.1, 0)],
	"joelho": [Vector3(1.05, -1.42, 0.40), Vector3(1.05, -1.42, -0.40), Vector3(-0.7, -0.7, 0)],
}
const SPOT := {"chute": "corpo", "chute_frente": "corpo", "chute_alto": "alto", "alto_frente": "alto", "chute_baixo": "baixo", "baixo_frente": "baixo", "frontal": "frente", "frontal_frente": "frente", "lateral": "frente", "joelho": "joelho"}
const FRONT := ["chute_frente", "alto_frente", "baixo_frente", "frontal_frente", "lateral"]
## Segundos finais de rajada.
const BURST := 7.0

var burst := false
var burst_n := 0
var _was_front := false
var _bump := 0.0


func _setup() -> void:
	padded = false
	super._setup()
	title = I18n.t("Aparador de chute")


func _bank() -> Array:
	return [
		{"k": "chain", "n": 24, "t": I18n.t("24 sem errar")},
		{"k": "calls", "n": 6, "t": I18n.t("6 sequências inteiras")},
		{"k": "afiado", "n": 12, "t": I18n.t("12 respostas rápidas")},
		{"k": "rajada", "n": 12, "t": I18n.t("12 chutes na rajada")},
		{"k": "alto", "n": 3, "t": I18n.t("3 chutes altos limpos")},
	]


func _calls() -> Array:
	return KICK_CALLS


func _lessons() -> Array:
	return KICK_LESSONS


func _patience(key: String) -> float:
	return 1.22 if SPOT.has(_real(key)) else 1.0


func _real(key: String) -> String:
	return String(study.move) if key == ARM else key


## Aparador de couro: um bloco alto, mais fundo no meio, com a face clara em que a canela bate.
func _make_pad() -> MeshInstance3D:
	var pad_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 1.0, 0.7)
	pad_mesh.mesh = box
	pad_mesh.material_override = _leather(Color("#17181B"), 0.45)
	for row: Array in [[Vector3(0.88, 0.90, 0.30), 0.40, Color("#B01E26")], [Vector3(0.62, 0.66, 0.16), 0.56, Color("#E4DFD3")]]:
		var face := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = row[0]
		face.mesh = b
		face.position.z = float(row[1])
		face.material_override = _leather(row[2], 0.5)
		pad_mesh.add_child(face)
	return pad_mesh


func _pad_size() -> Vector3:
	return Vector3(0.19, 0.37, 0.10)


## Os dois aparadores para este golpe: [[direita, esquerda], para onde olham], ou [] quando é pedido de mão.
func _wall(key: String) -> Array:
	var move := _real(key)
	if not SPOT.has(move):
		return []
	var h: Array = HOLDS[SPOT[move]]
	var right: Vector3 = h[0]
	var left_hand: Vector3 = h[1]
	var out: Vector3 = h[2]
	# A perna da frente chega pelo outro lado, e o canhoto troca tudo.
	if (move in FRONT) != southpaw():
		var t := right
		right = Vector3(left_hand.x, left_hand.y, -left_hand.z)
		left_hand = Vector3(t.x, t.y, -t.z)
		out.z = -out.z
	return [[right, left_hand], out]


func _offer(key: String) -> Array:
	var w := _wall(key)
	return super._offer(key) if w.is_empty() else w[0]


func _holds(key: String, s: int) -> bool:
	return not _wall(key).is_empty() or super._holds(key, s)


func _palm(key: String) -> Vector3:
	var w := _wall(key)
	return super._palm(key) if w.is_empty() else w[1]


func _hand(key: String) -> int:
	var w := _wall(key)
	if w.is_empty():
		return super._hand(key)
	return 0 if float((w[1] as Vector3).z) > 0.0 else 1


func _contact(move: String) -> void:
	super._contact(move)
	if move in ["chute_alto", "alto_frente"]:
		_score_goal("alto", 1)
	if not burst:
		return
	var front := move in FRONT
	burst_n += 1
	_bump = 1.0
	_grow(1)
	_gain((52.0 + (38.0 if burst_n > 1 and front != _was_front else 0.0)) * mult())
	_score_goal("rajada", 1)
	_was_front = front


func _run(delta: float) -> void:
	if not burst:
		super._run(delta)
		if left <= BURST and (cue == "" or left <= BURST - 1.3):
			_open_burst()
		return
	_clock += delta
	idle += delta
	_land(delta)
	if _queue != "":
		_queue_t -= delta
		if _clock >= _free_at:
			var next := _queue
			_queue = ""
			_kick(next, _queue_mine)
		elif _queue_t <= 0.0:
			_queue = ""
	if idle > 1.2 and chain > 0:
		chain = 0
	hero.tired = lerpf(0.75, 1.0, 1.0 - left / BURST)
	_bump = maxf(0.0, _bump - delta * 5.0)
	_follow_hands(delta)
	_tick_view(delta)


func _open_burst() -> void:
	burst = true
	cue = ""
	combo = []
	_swing = -1.0
	_queue = ""
	idle = 0.0
	hands.ask = "chute"
	coach.act_data.marks = _offer("chute")
	cue = "chute"
	flash(I18n.t("Rajada!"), true)
	AudioManager.play("batida_10s", -7.0)


func _want(move: String) -> void:
	if not burst:
		super._want(move)
		return
	if not on or over:
		return
	touch = hands.touch
	pad = hands.pad
	var mine := _own(move)
	if move == ARM:
		move = String(study.move)
	if _clock < _free_at:
		_queue = move
		_queue_mine = mine
		_queue_t = 0.30
		return
	_kick(move, mine)


func _kick(move: String, mine: bool) -> void:
	if not SPOT.has(move):
		flash(I18n.t("Perna!"), false)
		chain = 0
		return
	idle = 0.0
	# Ele acompanha: os aparadores viram para a perna que vem.
	cue = move
	coach.act_data.marks = _offer(move)
	hands.ask = "chute" if move in FRONT else "chute_frente"
	hero.perform("golpe", {"k": move, "pick": rng.randi() % 4, "target": coach.hands[_hand(move)]})
	hero._blend = maxf(hero._blend, 0.55)
	_hits.append([Moves.seconds_to_hit(move), move, mine])
	_free_at = _clock + Moves.seconds_to_hit(move) + 0.13


func _slip(side: float) -> void:
	if not burst:
		super._slip(side)


func _parts() -> Array:
	var out := super._parts()
	return [out[0], out[1], [I18n.t("Rajada"), clampf(burst_n / 13.0, 0.0, 1.0), 0.28]]


func bot(at: float) -> void:
	if not burst:
		super.bot(at)
	elif _clock >= _free_at and _queue == "":
		_want("chute" if _was_front else "chute_frente")


func _paint(s: float) -> void:
	super._paint(s)
	if not burst or over:
		return
	# A conta da rajada cresce no meio da tela, onde o olho já está.
	var tall := size.y > size.x
	var text := str(burst_n)
	var px := roundi((118 if tall else 104) * s * (1.0 + 0.16 * _bump))
	var w := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(size.x * 0.5 - w * 0.5, (462.0 if tall else 168.0) * s)
	_print(text, at, px, Color.WHITE)
	var word := I18n.t("Sem parar").to_upper()
	var fs := roundi(26 * s)
	_print(word, Vector2(size.x * 0.5 - _bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, at.y + 30 * s), fs, RED.lightened(0.35))
