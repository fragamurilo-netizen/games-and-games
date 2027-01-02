extends "res://scripts/ui/gym3d/drill.gd"
## Base dos treinos de trocação com placar: os botões da luta, o embalo que multiplica, o fôlego, os três desafios do dia
## e as marcas da casa para ir passando uma a uma. Cada aparelho diz só o que acontece quando o golpe chega.
const Moves := preload("res://scripts/ui/gym3d/walk_moves.gd")
const Hands := preload("res://scripts/ui/gym3d/strike_pad.gd")
const M := ArenaBowl.METER
## Golpes emendados para cada degrau do embalo: x1, x2, x3, x4, x5.
const STEPS := [0, 6, 14, 26, 42]
const SOUND := {"jab": "golpe_jab", "jab_corpo": "golpe_jab", "corpo": "golpe_corpo", "corpo_tras": "golpe_corpo", "direto_corpo": "golpe_corpo",
	"chute": "chute_corpo", "chute_frente": "chute_corpo", "chute_baixo": "chute_perna", "baixo_frente": "chute_perna", "chute_alto": "chute_cabeca", "alto_frente": "chute_cabeca",
	"frontal": "chute_corpo", "frontal_frente": "chute_corpo", "lateral": "chute_corpo", "joelho": "joelhada", "cotovelo": "cotovelada", "cotovelo_frente": "cotovelada"}
const BODY := ["jab_corpo", "direto_corpo", "corpo", "corpo_tras", "chute", "chute_frente", "frontal", "frontal_frente", "joelho"]
const KICKS := ["chute", "chute_frente", "chute_alto", "alto_frente", "chute_baixo", "baixo_frente", "frontal", "frontal_frente", "lateral"]
## Na fila do técnico, o golpe que ele está aprendendo.
const ARM := "arma"
## Frases de quem está em volta quando o embalo sobe.
const SHOUTS := ["Isso!", "Olha o barulho disso!", "Não para!", "Que pegada!", "Vai, vai, vai!"]

var hands: Hands
var points := 0.0
var chain := 0
var top_chain := 0
var idle := 0.0
## Segundos sem acertar que derrubam o embalo.
var pause := 1.55
var gas := 1.0
var tires := true ## treino de precisão não gasta fôlego
var landed := 0
var used := {}
var goals: Array = []
var chase: Array = [] ## marcas da casa, da menor para a maior: [[nome, pontos, é minha], ...]
var chase_i := 0
var combo: Array = []
var combo_i := 0
var combo_t := 0.0
var combo_len := 1.0
## O golpe em treino (`athlete_arsenal`): {"limb", "move", "name", "n", "leg"}, e quantos entraram limpos.
var study := {}
var clean := 0
var _mine := false
var _queue_mine := false
var _shown := 0.0
var _pump := 0.0
var _queue := ""
var _queue_t := 0.0
var _free_at := 0.0
var _clock := 0.0
var _hits: Array = []
var _last := ""
var _same := 0
var _sway := 0.0
var _way := Vector2.RIGHT
var _pops: Array = []
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO


## Luva de boxe nos aparelhos de mão; quem chuta aparador usa a luva aberta.
var padded := true


## Chamado no fim do `_setup` de cada aparelho.
func _arm(legs := true, slips := false, extras := true) -> void:
	buttons = []
	flash_at = 0.34
	flash_line = 334.0
	hands = Hands.new()
	hands.touch = touch
	hands.pad = pad
	hands.stance = 1 if southpaw() else 0
	hands.legs = legs
	hands.slips = slips
	hands.extras = extras
	add_child(hands)
	hands.struck.connect(_want)
	hands.dodged.connect(_slip)
	hero.gloves(true, padded)
	hero.perform("guarda")
	hero.gaze = Vector3.INF
	study = ctx.get("study", {})
	if not study.is_empty() and (not extras or bool(study.leg) and not legs):
		study = {}
	if not study.is_empty():
		hands.own_limb = String(study.limb)
		hands.own_move = String(study.move)
		hands.own_name = String(study.name)
		goals.append({"k": "estudo", "n": int(study.n), "t": I18n.t("%s, %d vezes") % [String(study.name), int(study.n)], "now": 0, "won": false})
	_draw_goals()
	chase = (ctx.get("marks", {}) as Dictionary).get("rows", [])


func _exit_tree() -> void:
	if hero != null:
		hero.gloves(false)


func southpaw() -> bool:
	return hero.rig.lead() != "f"


## Perfil como na luta: o alvo fica à direita de quem é destro e à esquerda do canhoto.
func _profile(target: Vector2, keep: Array = [], cut := false, near := 1.0) -> void:
	var tall := size.y > size.x
	var side := _way.orthogonal() * (1.0 if southpaw() else -1.0)
	hands.ahead = -1.0 if southpaw() else 1.0
	# Em pé, a tela é estreita: a câmera vai mais para trás do ombro e os dois cabem na largura.
	var mid: Vector2 = (hero.at as Vector2).lerp(target, 0.62 if tall else 0.52)
	var back := (3.30 if tall else 2.75) * M * near
	var turn := 0.66 if tall else 0.37
	var from := Vector3(mid.x, (1.66 if tall else 1.50) * M, mid.y) + Vector3(side.x, 0, side.y) * back * cos(turn) - Vector3(_way.x, 0, _way.y) * back * sin(turn)
	_aim = Vector3(mid.x, (0.92 if tall else 1.10) * M, mid.y)
	_eye = view.frame_shot(from, _aim, 58.0 if tall else 34.0, keep, cut)
	# A câmera pode ter ido para o outro lado: a seta do direcional vai junto.
	var right := Vector2(_aim.x - _eye.x, _aim.z - _eye.z).orthogonal() * -1.0
	hands.ahead = 1.0 if right.dot(_way) > 0.0 else -1.0


# --- Placar ----------------------------------------------------------------------------------

func mult() -> int:
	var m := 1
	for i in STEPS.size():
		if chain >= int(STEPS[i]):
			m = i + 1
	return m


## O embalo cresce. Quem treina em volta nota.
func _grow(n: int) -> void:
	var before := mult()
	chain += n
	top_chain = maxi(top_chain, chain)
	_score_goal("chain", chain, false)
	if mult() > before:
		_pump = 1.0
		AudioManager.play("notify_good", -13.0 + before, 0.0)
		if before >= 2:
			flash(I18n.t(SHOUTS[rng.randi() % SHOUTS.size()]), true)
			AudioManager.play("aplauso", -18.0, 0.08)


func _drop(text: String) -> void:
	if chain >= int(STEPS[1]):
		flash(text, false)
		AudioManager.play("resvala", -14.0)
	chain = 0


func _gain(value: float) -> void:
	points += value
	while chase_i < chase.size() and points > float(chase[chase_i][1]):
		var row: Array = chase[chase_i]
		chase_i += 1
		# Só a última da fila merece o aviso quando passa várias de uma vez.
		if chase_i < chase.size() and points > float(chase[chase_i][1]):
			continue
		flash(I18n.t("Sua melhor marca!") if bool(row[2]) else I18n.t("Passou %s") % String(row[0]), true)
		AudioManager.play("notify_good", -5.0)


## Desafios possíveis deste aparelho.
func _bank() -> Array:
	return []


func _draw_goals() -> void:
	var bank := _bank()
	while goals.size() < 3 and not bank.is_empty():
		var g: Dictionary = bank.pop_at(rng.randi() % bank.size())
		g["now"] = 0
		g["won"] = false
		goals.append(g)


func _score_goal(k: String, value: int, add := true) -> void:
	for g: Dictionary in goals:
		if String(g.k) != k or bool(g.won):
			continue
		g.now = int(g.now) + value if add else maxi(int(g.now), value)
		if int(g.now) >= int(g.n):
			g.won = true
			flash(I18n.t("Desafio cumprido"), true)
			AudioManager.play("notify_good", -7.0)
			_gain(600.0)


func total() -> int:
	return roundi(points)


## Cada mão ou perna conta como o pedido: o que importa é o golpe, não o lado de onde saiu.
static func _kin(a: String, b: String) -> bool:
	if a == b:
		return true
	for pair: Array in [["chute", "chute_frente"], ["chute_alto", "alto_frente"], ["chute_baixo", "baixo_frente"], ["frontal", "frontal_frente"], ["upper", "upper_frente"], ["cotovelo", "cotovelo_frente"]]:
		if a in pair and b in pair:
			return true
	return false


func _name(move: String) -> String:
	return String(study.name) if move == ARM else I18n.t(String(Hands.NAMES[move]))


## O golpe em treino entrou limpo: conta para aprender.
func _studied(at: Vector3) -> void:
	if not _mine:
		return
	clean += 1
	_gain(90.0 * mult())
	_score_goal("estudo", 1)
	_pop(String(study.name), true, at)


# --- Golpes ----------------------------------------------------------------------------------

## Ponto do mundo em que o golpe entra.
func _target(_name: String) -> Vector3:
	return hero.head + Vector3(_way.x, 0, _way.y) * 0.6 * M


func _contact(_move: String) -> void:
	pass


func _slip(_side: float) -> void:
	pass


func _want(move: String) -> void:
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
		_queue_t = 0.28
		return
	_throw(move, mine)


## Este pedido é o golpe em treino? Vale o comando da luta, não um golpe parecido.
func _own(move: String) -> bool:
	var mine := move == ARM or hands.fresh
	hands.fresh = false
	return mine


func _throw(move: String, mine := false) -> void:
	_queue = ""
	var st: Dictionary = Moves.STRIKES[move]
	hero.perform("golpe", {"k": move, "pick": rng.randi() % 4, "target": _target(move)})
	hero._blend = maxf(hero._blend, 0.42)
	var wait := Moves.seconds_to_hit(move)
	_hits.append([wait, move, mine])
	_free_at = _clock + wait + (0.24 if int(st.hand) < 0 else 0.035)
	if tires:
		gas = maxf(0.0, gas - float(st.power) * _toll() * lerpf(1.15, 0.8, _lungs()))
	if rng.randf() < 0.4:
		AudioManager.play("sopro_f" if hero.rig.face.get("fem", 0) else "sopro_m", -18.0, 0.08)


## Quanto fôlego custa cada golpe.
func _toll() -> float:
	return 0.026


func _lungs() -> float:
	var f: Fighter = ctx.get("f")
	return clampf((f.a("cardio") - 40.0) / 50.0, 0.0, 1.0) if f != null else 0.5


## Relógio, fila de golpes e contato. Chamar no começo do `_run`.
func _strikes(delta: float) -> void:
	_clock += delta
	idle += delta
	gas = minf(1.0, gas + delta * (0.05 + 0.12 * smoothstep(0.25, 0.9, idle)))
	_land(delta)
	if _queue != "":
		_queue_t -= delta
		if _clock >= _free_at:
			_throw(_queue, _queue_mine)
		elif _queue_t <= 0.0:
			_queue = ""
	hero.tired = clampf(1.15 - gas, 0.1, 1.0)


func _land(delta: float) -> void:
	for h: Array in _hits.duplicate():
		h[0] = float(h[0]) - delta
		if float(h[0]) <= 0.0:
			_hits.erase(h)
			_mine = h.size() > 2 and bool(h[2])
			_contact(String(h[1]))


func _run_out(delta: float) -> void:
	_clock += delta
	hands.live = false
	_land(delta)
	_tick_view(delta)


func stop() -> void:
	super.stop()
	combo = []


func _tick_view(delta: float) -> void:
	hands.step(delta)
	_shown = lerpf(_shown, points, 1.0 - exp(-delta * 12.0))
	_pump = maxf(0.0, _pump - delta * 3.2)
	for p: Dictionary in _pops.duplicate():
		p.t = float(p.t) - delta
		if float(p.t) <= 0.0:
			_pops.erase(p)
	if hero.act == "golpe" and hero.act_t > Moves.seconds_to_hit(String(hero.act_data.k)) + (0.44 if int((Moves.STRIKES[String(hero.act_data.k)] as Dictionary).hand) < 0 else 0.34) or hero.act == "esquiva" and hero.act_t > 0.5:
		hero.perform("guarda")


## A lente respira e, com `near`, chega perto.
func _breathe(delta: float, near := 0.0) -> void:
	if AppSettings.reduce_motion:
		return
	_sway += delta
	view.shot(_eye.lerp(_aim, near) + Vector3(0, sin(_sway * 0.7) * 0.05, 0), _aim, (view._shot as Dictionary).fov)


func _smack(move: String, loud: float, sharp := false) -> void:
	AudioManager.play(String(SOUND.get(move, "golpe_forte")), lerpf(-14.0, -2.5, clampf(loud / 1.4, 0.0, 1.0)), 0.07)
	AudioManager.play("contato_couro", lerpf(-18.0, -8.0, clampf(loud / 1.4, 0.0, 1.0)), 0.1)
	if sharp:
		AudioManager.play("contato_couro", -5.0, 0.04)
	AudioManager.vibrate(10 + int(loud * 20.0))
	view.kick_camera(0.10 * loud + (0.16 if sharp else 0.0))


# --- Combinação pedida -----------------------------------------------------------------------

func _order(list: Array, seconds: float) -> void:
	combo = list
	combo_i = 0
	combo_t = seconds
	combo_len = seconds
	AudioManager.play("bate", -16.0, 0.1)


## Devolve verdadeiro quando o golpe fecha a combinação.
func _follow(move: String) -> bool:
	if combo.is_empty():
		return false
	if _is(move, String(combo[combo_i])):
		combo_i += 1
	elif _is(move, String(combo[0])):
		combo_i = 1
	else:
		combo_i = 0
	return combo_i >= combo.size()


func _is(move: String, asked: String) -> bool:
	return _mine if asked == ARM else _kin(move, asked)


# --- Desenho ---------------------------------------------------------------------------------

func _pop(text: String, good: bool, at := Vector3.INF) -> void:
	_pops.append({"text": text, "good": good, "t": 0.6, "at": at})
	if _pops.size() > 2:
		_pops.pop_front()


func _print(text: String, at: Vector2, px: int, tint: Color, font: Font = null) -> void:
	var f := font if font != null else _bold
	draw_string(f, at + Vector2(0, maxf(1.0, px * 0.05)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.6 * tint.a))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


## Placa do canto: pontos, embalo, fôlego, a próxima marca da casa e os desafios.
func _board(s: float) -> float:
	var tall := size.y > size.x
	var pad_x := 13.0 * s
	var x0 := 14.0 * s if tall else 18.0 * s
	var y0 := (84.0 if tall else 22.0) * s
	var wide := minf(276.0 * s, size.x * (0.62 if tall else 0.30))
	var rows := goals.size()
	var next := chase_i < chase.size()
	var high := (100.0 + (28.0 if next else 0.0) + 24.0 * rows + 12.0) * s
	draw_rect(Rect2(x0, y0, wide, high), Color(INK, 0.84))
	var x := x0 + pad_x
	var room := wide - pad_x * 2.0
	var px := roundi(50 * s)
	draw_string(_bold, Vector2(x, y0 + 47 * s), Fmt.thousands(roundi(_shown)), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
	var m := mult()
	var grow := 1.0 + 0.16 * _pump
	var tag := Rect2(x, y0 + 57 * s, 66 * s * grow, 35 * s * grow)
	TapeBox.paint(get_canvas_item(), tag, RED if m > 1 else Color("#3A3A3E"), 4.0 * s)
	PosterLabel.print_line(self, tag.grow(-5.0 * s), "x%d" % m, roundi(29 * s), Color.WHITE, 100.0, HORIZONTAL_ALIGNMENT_CENTER)
	# Quanto falta para o próximo degrau e, embaixo, o fôlego.
	var bar := Rect2(tag.end.x + 9 * s, y0 + (61 if tires else 69) * s, x + room - tag.end.x - 9 * s, 9 * s)
	var low := int(STEPS[m - 1])
	var top := int(STEPS[m]) if m < STEPS.size() else low
	draw_rect(bar, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * (clampf(float(chain - low) / maxf(1.0, top - low), 0.0, 1.0) if top > low else 1.0), bar.size.y)), RED)
	if tires:
		var air := Rect2(bar.position + Vector2(0, 17 * s), bar.size)
		draw_rect(air, Color(1, 1, 1, 0.16))
		draw_rect(Rect2(air.position, Vector2(air.size.x * gas, air.size.y)), Color.WHITE if gas > 0.28 else Color("#FFB02E"))
	var y := y0 + 112 * s
	var fs := roundi(17 * s)
	if next:
		var row: Array = chase[chase_i]
		var name := I18n.t("Sua marca") if bool(row[2]) else String(row[0])
		var mark := Fmt.thousands(int(row[1]))
		draw_string(_mid, Vector2(x, y), name, HORIZONTAL_ALIGNMENT_LEFT, room * 0.66, fs, Color(1, 1, 1, 0.78))
		draw_string(_mid, Vector2(x, y), mark, HORIZONTAL_ALIGNMENT_RIGHT, room, fs, Color.WHITE)
		var before := float(chase[chase_i - 1][1]) if chase_i > 0 else 0.0
		draw_rect(Rect2(x, y + 6 * s, room, 2.5 * s), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(x, y + 6 * s, room * clampf((points - before) / maxf(1.0, float(row[1]) - before), 0.0, 1.0), 2.5 * s), Color.WHITE)
		y += 28 * s
	for g: Dictionary in goals:
		var won := bool(g.won)
		var box := Rect2(x, y - 13 * s, 14 * s, 14 * s)
		if won:
			draw_rect(box, RED)
			draw_polyline(PackedVector2Array([box.position + Vector2(3, 7.5) * s, box.position + Vector2(6, 10.5) * s, box.position + Vector2(11, 4) * s]), Color.WHITE, 2.2 * s, true)
		else:
			draw_rect(box, Color(1, 1, 1, 0.75), false, 1.5 * s)
		var count := "%d/%d" % [mini(int(g.now), int(g.n)), int(g.n)] if not won and int(g.now) > 0 else ""
		draw_string(_text, Vector2(x + 21 * s, y), String(g.t), HORIZONTAL_ALIGNMENT_LEFT, room - 21 * s - (44 * s if count != "" else 0.0), UfcTv.fit(_text, String(g.t), fs, room - 21 * s - (44 * s if count != "" else 0.0)), Color(1, 1, 1, 0.55 if won else 0.95))
		if count != "":
			draw_string(_mid, Vector2(x, y), count, HORIZONTAL_ALIGNMENT_RIGHT, room, roundi(15 * s), Color(1, 1, 1, 0.75))
		y += 24 * s
	return y0 + high


func _floaters(s: float) -> void:
	for i in _pops.size():
		var p: Dictionary = _pops[i]
		var a := minf(1.0, float(p.t) * 4.0)
		var at: Vector2 = view.on_screen(p.at) if p.at != Vector3.INF else Vector2.INF
		if at == Vector2.INF:
			at = size * 0.5
		var text := String(p.text).to_upper()
		var fs := roundi(27 * s)
		var w := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		at.x = clampf(at.x, w * 0.5 + 16 * s, size.x - w * 0.5 - 16 * s)
		at.y = clampf(at.y - (0.6 - float(p.t)) * 60 * s - i * 28 * s, (120.0 if combo.is_empty() else (450.0 if size.y > size.x else 192.0)) * s, size.y * 0.72)
		_print(text, at - Vector2(w * 0.5, 0), fs, Color(1, 1, 1, a) if p.good else Color(1.0, 0.55, 0.5, a))


## A combinação pedida, com o comando de cada golpe embaixo.
func _call_row(s: float, tall: bool) -> void:
	if combo.is_empty():
		return
	var px := roundi((21 if tall else 24) * s)
	var gap := 7.0 * s
	var widths: Array[float] = []
	var sum := 0.0
	for move: String in combo:
		var w := maxf(66 * s, _bold.get_string_size(_name(move).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 20 * s)
		widths.append(w)
		sum += w + gap
	sum -= gap
	var left_edge := 12 * s if tall else maxf(size.x * 0.31 + 24 * s, 0.0)
	var room := size.x - left_edge * 2.0 if tall else size.x - left_edge - 18 * s
	var squeeze := minf(1.0, room / sum)
	var x := (size.x - sum * squeeze) * 0.5
	if not tall:
		x = maxf(x, left_edge)
	var start := x
	var y := (346.0 if tall else 86.0) * s
	for i in combo.size():
		var w := widths[i] * squeeze
		var was := i < combo_i
		var now := i == combo_i
		var r := Rect2(x, y, w, 38 * s)
		draw_rect(r, RED if now else (Color(1, 1, 1, 0.95) if was else INK))
		var label := _name(String(combo[i])).to_upper()
		var fs := UfcTv.fit(_bold, label, px, w - 10 * s)
		draw_string(_bold, Vector2(x, y + 19 * s + fs * 0.35), label, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color("#111111") if was else Color.WHITE)
		if not was:
			# O comando fica numa faixa própria: no claro da parede a tecla branca sumia.
			draw_rect(Rect2(x, y + 38 * s, w, 36 * s), Color(INK, 0.72))
			hands.cue(self, String(combo[i]), Vector2(x + w * 0.5, y + 56 * s), 25 * s, Color.WHITE)
		x += w + gap * squeeze
	draw_rect(Rect2(start, y - 7 * s, sum * squeeze * clampf(combo_t / combo_len, 0.0, 1.0), 3.5 * s), Color(1, 1, 1, 0.85))
