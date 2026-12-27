extends RefCounted
## Cobertura da pausa entre tempos ou quartos. As estatísticas são as da
## partida atual. A escolha tática é a mesma da apresentação e do menu de pausa.

const OUT := 0.28
const HALF := 11.0
const QUARTER := 8.0
const BALANCED := {
	"team": "Alterne os apoios pelo centro e pelas alas.",
	"basket": "Dois no rebote ofensivo, os demais cobrem a volta.",
	"rugby": "Combine passes curtos com avanços pelas pontas.",
}

var period := 0
var length := HALF
var title := ""
var next := ""
var _rows: Array = []
var _second: Array = []
var _teams: Array = []
var _focus: Array[Mover] = []
var _side := -1
var _until := 0.0
var _locked := false
var _visible := true
var _foco := -1.0
var _period_name := ""


func begin(s: Node, k: int, rules: Dictionary) -> void:
	period = k
	_period_name = rules.nome
	var mid := 2 * k == int(rules.n)
	length = HALF if mid else QUARTER
	_until = length
	title = "INTERVALO" if mid else "FIM DO %dº QUARTO" % k
	_teams = [s.P(), s.foe_p()]
	var starter := (int(s.first_ko) + k) % 2
	next = "%dº %s   ·   Saída de %s" % [k + 1, rules.nome, _teams[starter]["pais"]]
	_rows = _metrics(s.stats, s.kind)
	_second = _detail(s.stats, s.kind)
	_locked = s.cam.locked
	_foco = s.cam.foco
	_visible = s.ball.visible
	s.cam.locked = true
	s.ball.visible = false
	s.trail.clear()
	s.hud.clear_msgs()
	s.st = "intervalo"
	s.st_t = 0.0
	s.own = null
	s.rcv = null
	s.bv = Vector3.ZERO
	_group(s, 0)
	_group(s, 1)
	_side = -1
	_camera(s)
	Hud.speak("%s. %s %d, %s %d. Setas para mudar o plano. Confirmar para seguir." % [
		title, s.name_of(_teams[0]), s.pts[0], s.name_of(_teams[1]), s.pts[1]])


func _metrics(stats: Dictionary, kind: String) -> Array:
	var pos: Array = stats.posse
	var part := roundi(100.0 * float(pos[0]) / maxf(0.01, float(pos[0]) + float(pos[1])))
	var rows := [["Posse de bola", part, 100 - part, "%"]]
	var fields := {"chutes": "Finalizações", "defesas": "Defesas", "passes": "Passes tentados"}
	if kind == "basquete":
		fields = {"cestas": "Cestas de quadra", "rebotes": "Rebotes", "faltas": "Faltas"}
	elif kind == "rugby":
		fields = {"roubos": "Roubadas", "passes": "Passes tentados"}
	for name: String in fields:
		var v: Array = stats.get(name, [0, 0])
		rows.append([fields[name], v[0], v[1], ""])
	return rows


## O contraplano traz os fundamentos que tiveram peso na disputa.
## Não exibir uma segunda tabela vazia em um período sem essas jogadas.
static func _detail(stats: Dictionary, kind: String) -> Array:
	var fields := {}
	if kind == "futebol":
		fields = {"completos":"Passes certos","pressao_alta":"Retomadas no ataque",
			"carrinhos_limpos":"Carrinhos certos","encaixes":"Defesas sem rebote","dribles":"Dribles",
			"espalmadas":"Espalmadas","cruzamentos":"Cruzamentos","roubos":"Roubadas de bola"}
	elif kind == "basquete":
		fields = {"ofensivos":"Rebotes ofensivos","tri_ok":"Cestas de três","tocos":"Tocos",
			"roubos":"Roubadas de bola","ll_ok":"Lances livres certos","completos":"Passes certos","dribles":"Dribles"}
	var rows := []
	for key: String in fields:
		var v: Array = stats.get(key,[0,0])
		if v[0] + v[1] > 0:
			rows.append([fields[key],v[0],v[1],""])
		if rows.size() == 4:
			break
	return rows if rows.size() >= 2 else []


## A câmera pega a roda pela abertura entre os atletas. A saída seguinte
## já reposiciona as equipes. Nenhum avanço de bola ou disputa nesta cena.
func _group(s: Node, side: int) -> void:
	var star: Mover = s._star(side)
	_focus.append(star)
	var order: Array[Mover] = [star]
	for m: Mover in s.M[side]:
		if m != star and not m.data.has("fora"):
			order.append(m)
	var radius := maxf(1.16, order.size() * (0.185 if s.kind == "polo" else 0.155))
	var c := Vector3((-1 if side == 0 else 1) * float(s.HW) * 0.71, 0, radius)
	var steps := maxi(1, ceili((order.size() - 1) * 0.5))
	for j in order.size():
		var m := order[j]
		var a := m.a
		var angle := (1.0 if j % 2 == 1 else -1.0) * ceilf(j * 0.5) * 2.23 / steps
		m.release()
		m.p = c + Vector3(sin(angle), 0, -cos(angle)) * radius
		m.v = Vector3.ZERO
		m.go(m.p)
		m.yaw = -angle + (0.24 if j == 0 else 0.0)
		m.face = c
		m.data["sw"] = -1.0
		m.data.erase("salto")
		a.rotation = Vector3(0, m.yaw, 0)
		a.position = m.p
		a.ik.clear()
		if s.kind == "polo":
			s._swimmer(m, 0.0)
		else:
			a.play("parado", {"blend": 0.0})
			if m.data.has("stick"):
				s._stick(m, 0.0)
			elif j == 0:
				a.emote_seq([["quadril", 2.9, 0.88], ["foco", 2.2, 0.6], ["quadril", 2.9, 0.8], ["soltar", 1.45, 0.42]], true)
			else:
				a.emote(["quadril", "foco", "soltar", "joelhos"][j % 4], 0.58)
		a.look = c + Vector3(0.58 if j == 0 else 0.0, 0.08 if s.kind == "polo" else a.height() * 0.88, 0)


func _camera(s: Node) -> void:
	var side := 0 if Hud.calm or s.st_t < length * 0.52 else 1
	var m := _focus[side]
	var water: bool = s.kind == "polo"
	var face := m.p + Vector3.UP * (0.09 if water else m.a.height() * 0.765)
	var motion := 0.0 if Hud.calm else sin(float(s.st_t) * 0.55)
	var pos := face + Vector3(0.25 + motion * 0.4, 0.17, 6.6)
	var aspect := s.get_viewport().get_visible_rect().size.aspect() as float
	var aim := face + Vector3.RIGHT * (0.3 * aspect)
	s.cam.foco = pos.distance_to(face)
	if _side != side:
		_side = side
		s.cam.cut(pos, aim, 15.7)
	else:
		s.cam.to(pos, aim, 15.7 - motion * 0.6, 4.0)


func step(s: Node, dt: float) -> bool:
	s.st_t += dt
	var t: float = s.st_t
	# O clique esquerdo também aciona o passe. Aqui só vale confirmar
	# depois do corte, sem aproveitar o botão que o jogador vinha segurando.
	if t > 0.35 and t < _until - OUT:
		var diff := int(Ctl.hit("right")) - int(Ctl.hit("left"))
		if diff != 0:
			s.game_plan = wrapi(int(s.game_plan) + diff, -1, 2)
			Sfx.play("ui_move")
			Hud.speak("Plano de jogo. %s. %s" % TelasProvas.choice(s.ev, s.game_plan))
		if Ctl.hit("ok"):
			_until = t + OUT
			Sfx.play("ui_ok")
	if t >= _until or Ctl.bot_on:
		s.cam.locked = _locked
		s.cam.foco = _foco
		s.ball.visible = _visible
		for m: Mover in s.all:
			m.a.emote_stop()
			m.a.look = null
		return true
	if s.kind == "polo" and Sport.draw_anim:
		for m: Mover in s.all:
			s._swimmer(m, dt)
		s.water.avancar(dt)
	_camera(s)
	return false


func _headline(s: Node) -> String:
	var d := int(s.pts[0]) - int(s.pts[1])
	if d == 0:
		return "Tudo igual no placar"
	var who: String = s.name_of(_teams[0 if d > 0 else 1])
	var points: bool = s.kind in ["basquete", "rugby"]
	var unit := ("ponto" if points else "gol") if absi(d) == 1 else ("pontos" if points else "gols")
	return "%s na frente por %d %s" % [who, absi(d), unit]


func draw(s: Node, h: Hud) -> void:
	if h.W < 1.0 or h.H < 1.0:
		return
	var t: float = s.st_t
	var left := maxf(0.0, _until - t)
	var u := 1.0 if Hud.calm else smoothstep(0.0, 0.34, t) * smoothstep(0.0, OUT, left)
	var scale := minf(h.W / 1600.0, h.H / 900.0)
	var w := h.W / scale
	var height := h.H / scale
	var x := w - 720.0 + (1.0 - u) * 110.0
	var y := height * 0.5 - 366.0
	h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale)
	h.al = u
	h.grad(Rect2(w * 0.43, 0, w * 0.57, height), Color(Hud.NAVY, 0), Color(Hud.NAVY, 0.52))
	h.grad(Rect2(0, height - 330, w, 330), Color(Hud.NAVY, 0), Color(Hud.NAVY, 0.72), true)
	_panel(s, h, Vector2(x, y), t, left)
	_lower_third(s, h, Vector2(62 - (1.0-u)*48.0, y + 507))
	h.al = 1.0
	h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _panel(s: Node, h: Hud, p: Vector2, t: float, left: float) -> void:
	var a := Hud.GOLD
	var b := Hud.TEAL
	h.slab(Rect2(p, Vector2(658, 613)), Color(Hud.NAVY, 0.965), 26)
	h.slab(Rect2(p, Vector2(658, 63)), Hud.NAVY2, 26)
	h.draw_rect(Rect2(p, Vector2(6, 63)), Color(a, h.al))
	h.text(p + Vector2(27, 32), title, 32, a, "destaque", -1)
	h.text(p + Vector2(628, 32), s.NAMES[s.stage], 20, Hud.CHALK, "texto_forte", 1)
	for side in 2:
		var x := 28 if side == 0 else 558
		h.flag(_teams[side]["pais"], Rect2(p + Vector2(x, 93), Vector2(72, 48)))
		h.text(p + Vector2(116 if side == 0 else 542, 117), _teams[side]["pais"], 35, Hud.WHITE, "destaque", -1 if side == 0 else 1)
		h.text(p + Vector2(286 if side == 0 else 372, 117), str(s.pts[side]), 61, Hud.WHITE, "numero", 1 if side == 0 else -1, 0, 83)
	h.text(p + Vector2(329, 116), "–", 43, Hud.DIM, "texto_forte")
	h.text(p + Vector2(329, 172), _headline(s), 24, Hud.CHALK, "texto_forte", 0, 0, 594)
	var detail := _side == 1 and not _second.is_empty()
	var rows := _second if detail else _rows
	var elapsed := t - length * 0.52 if detail else t
	var dy := 232.0 / rows.size()
	for i in rows.size():
		var r: Array = rows[i]
		var n0 := int(r[1])
		var n1 := int(r[2])
		var row := p + Vector2(329, 201 + dy * (i + 0.5))
		var fill := (0.0 if n0 + n1 == 0 else float(n0) / (n0 + n1))
		var grow := 1.0 if Hud.calm else smoothstep(0.25, 0.65, elapsed - i * 0.08)
		h.text(row + Vector2(-301,-7), str(n0) + str(r[3]), 25, Hud.CHALK, "numero", -1)
		h.text(row + Vector2(301,-7), str(n1) + str(r[3]), 25, Hud.CHALK, "numero", 1)
		h.text(row + Vector2(0,-7), r[0], 21, Hud.CHALK, "texto_forte")
		h.rect(Rect2(row + Vector2(-300, 14), Vector2(600, 5)), Color(Hud.WHITE, 0.12), 0)
		if n0 + n1 > 0:
			h.rect(Rect2(row + Vector2(-300,14), Vector2(598 * grow * fill, 5)), a, 0)
			var move := 598 * grow * (1.0 - fill)
			h.rect(Rect2(row + Vector2(300 - move,14), Vector2(move, 5)), b, 0)
	h.rect(Rect2(p + Vector2(0,451), Vector2(658,162)), Hud.NAVY2, 0)
	var plan := TelasProvas.choice(s.ev, s.game_plan)
	var info: String = BALANCED[s.ev["script"]] if s.game_plan == 0.0 else plan[1]
	h.text(p + Vector2(329,478), "PLANO PARA O %dº %s" % [period + 1, _period_name], 18, Hud.DIM, "texto_forte")
	h.text(p + Vector2(329,520), str(plan[0]).to_upper(), 31, a, "destaque")
	h.key(p + Vector2(61,520), "left", 31, Ctl.held("left"))
	h.key(p + Vector2(597,520), "right", 31, Ctl.held("right"))
	h.text(p + Vector2(329,564), info, 21, Hud.WHITE, "texto", 0, 0, 604)
	h.rect(Rect2(p + Vector2(0,608), Vector2(658 * clampf(left / length, 0, 1), 5)), a, 0)
	h.text(p + Vector2(658, 643), "Volta em %d s" % ceili(left), 21, Hud.WHITE, "texto_forte", 1, 4)
	h.hint_at(p + Vector2(8,643), "{ok} Continuar", 22)


func _lower_third(s: Node, h: Hud, p: Vector2) -> void:
	var who := _focus[_side].a.info
	var name := Person.full(who).to_upper()
	var team: String = s.name_of(_teams[_side])
	var accent := Hud.GOLD if _side == 0 else Hud.TEAL
	h.rect(Rect2(p, Vector2(478, 88)), Color(Hud.NAVY, 0.88), 0)
	h.rect(Rect2(p, Vector2(6, 88)), accent, 0)
	h.flag(_teams[_side]["pais"], Rect2(p + Vector2(23,24), Vector2(59,40)))
	h.text(p + Vector2(100,29), name, 29, Hud.WHITE, "destaque", -1, 0, 360)
	h.text(p + Vector2(100,63), team, 21, accent, "texto_forte", -1, 0, 360)
