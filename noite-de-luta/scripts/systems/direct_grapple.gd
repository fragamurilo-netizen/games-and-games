extends RefCounted
## Um apoio de cada vez. Trocar a pegada ou abrir o quadril tem custo,
## dá uma ação de vantagem e deixa uma resposta possível para o rival.
const STRIKES := ["bater", "soco", "martelo", "cotovelada", "joelhada"]
const EXITS := ["raspar", "levantar", "repor"]
const TRIPS := ["queda", "trip", "corpo"]
const WINDOW := 1.9
const BOXING := ["soco_curto", "uppercut_curto", "gancho_costela"]
const CATCH_TIME := 0.30
const CATCH_REPLY := 1.24
const BOXING_REPLY := 1.36
## Tempo para trabalhar o quadril depois da pancada. O motor já reserva
## 0,34 s aos dois para concluir o contato antes de aceitar a saída.
const RECOVERY := 1.46

var owner := -1
var setup := ""
var until := 0.0
var _last := ["", ""]
var _repeat := [0.0, 0.0]
var _stamp := [-10.0, -10.0]
var _turn := 0.0
var _guard_low := false
var _catch_until := 0.0
var _catch_ready := 0.0


func reset() -> void:
	owner = -1
	setup = ""
	until = 0.0
	_turn = 0.0


func clear_tie() -> void:
	reset()
	_guard_low = false
	_catch_until = 0.0
	_catch_ready = 0.0


func ready(e: FightEngine, i: int, kind: String) -> bool:
	return e.t < until and owner == i and setup == kind and (kind != "grade" or wall(e))


func give(e: FightEngine, i: int, kind: String) -> void:
	owner = i
	setup = kind
	_turn = 0.0
	match kind:
		"resposta": until = e.t + RECOVERY
		"perna": until = e.t + CATCH_REPLY
		"costela", "queixo": until = e.t + BOXING_REPLY
		_: until = e.t + WINDOW


func _body_knee(e: FightEngine, action: String) -> bool:
	return action.begins_with("joelhada") and e.STRIKES.has(action) and e.STRIKES[action].zone == "body"


## A barra de resposta e a conta do motor consultam a mesma posição.
func opening(e: FightEngine, i: int, action: String) -> float:
	if e.t >= until or e._submission != null or (setup == "grade" and not wall(e)):
		return 0.0
	var own := i == owner
	var allowed := false
	if e.pos == "clinch":
		match setup:
			"esgrima", "testa":
				if own:
					allowed = action in TRIPS or action in BOXING or action in ["soltar", "nuca"] or (action == "dominar" and setup == "esgrima")
				else:
					allowed = action == "esgrima"
			"nuca":
				allowed = _body_knee(e, action) if own else action in ["esgrima", "gancho_costela"] or action in TRIPS
			"perna":
				allowed = own and action in ["trip", "soltar"]
			"costela":
				allowed = own and action == "gancho_costela"
			"queixo":
				allowed = own and action in ["uppercut_curto", "soco_curto"]
	elif e.pos == "chao":
		match setup:
			"postura": allowed = action in STRIKES if own else action in EXITS or action in ["ponte", "prender"]
			"prender": allowed = (action in EXITS or action == "finalizar") if own else action in ["dominar", "passar"]
			"ponte": allowed = own and action in EXITS
			"resposta":
				if own:
					allowed = action == "repor" or (e.gpos in ["guarda", "meia"] and action in ["raspar", "levantar"])
				else:
					allowed = action == "dominar"
			"grade": allowed = action in ["levantar", "repor"] if own else action in ["dominar", "passar"]
			"pressao": allowed = own and action in ["passar", "pegar_costas", "finalizar", "postura"]
	return clampf((until - e.t) / 1.1, 0.0, 1.0) if allowed else 0.0


## Perder a base ou insistir na mesma entrada reduz a vantagem disponível.
func bonus(e: FightEngine, i: int, action: String) -> float:
	# Colar o peito deixa o cotovelo curto. Uma alavanca conquistada
	# com as costas na tela deixa de servir se o rival tira a base dali.
	if e.control_side >= 0 and e.pos == "chao":
		if ready(e, i, "pressao") and action == "bater":
			return -0.52
		if ready(e, 1 - i, "pressao") and action in EXITS:
			return -0.52 * e._support(1 - i)
		if ready(e, i, "grade") and action == "levantar":
			return 1.45 * leg_drive(e, i) * _leverage(e, i)
	if e.pos == "clinch":
		# As duas mãos na nuca deixam a cintura exposta.
		if action in TRIPS and ready(e, 1 - i, "nuca"):
			return 0.76 * leg_drive(e, i)
		if ready(e, i, "perna") and action in ["trip", "soltar"]:
			return 1.64 * leg_drive(e, i) * _leverage(e, i)
	if opening(e, i, action) <= 0.0:
		return 0.0
	if e.pos == "clinch" and setup == "testa" and owner == i:
		return 0.78 * leg_drive(e, i) * _leverage(e, i)
	if e.control_side >= 0:
		if setup == "resposta":
			var force := 1.0 if action == "repor" else 0.84
			return force * leg_drive(e, i) * opening(e, i, action)
		if setup == "ponte":
			return leg_drive(e, i) * _leverage(e, i)
		return e._support(i) * _leverage(e, i)
	return e._support(i) * (1.0 - 0.56 * habit(e, i))


## Ao fim do gesto, o adversário recupera o apoio. Antes disso
## há tempo para completar o segundo comando sem vantagem de FPS.
func _leverage(e: FightEngine, i: int) -> float:
	return smoothstep(0.0, 0.72, until - e.t) * (1.0 - 0.56 * habit(e, i))


## Desgaste do round, pernas atingidas e base atual. O mesmo impulso
## serve para andar na grade e para inverter a posição do clinch.
func leg_drive(e: FightEngine, i: int) -> float:
	return e._support(i) * lerpf(0.48, 1.0, float(e.s[i].st)) * (1.0 - 0.45 * minf(1.0, float(e.s[i].legs)))


func wall(e: FightEngine) -> bool:
	return e.pos == "chao" and not e.ring and e.cage and e._edge(e.top, e.space) > 0.83


## A ponte abre o quadril. Perto da grade o atleta pode sentar e
## firmar as costas. Precisa de outra ação para levantar ou repor.
func bridge(e: FightEngine, i: int) -> void:
	var reach := e._edge(e.top, e.space)
	_load(e, i, "ponte")
	var drive := leg_drive(e, i) * (1.0 - 0.42 * habit(e, i))
	if ready(e, 1 - i, "pressao"):
		drive *= 1.0 - 0.46 * e._support(1 - i)
	if e.gpos in ["guarda", "meia"] and not e.ring and reach > 0.50:
		var push := drive * (0.26 + 0.18 * e._hip_space) * (1.0 - 0.55 * maxf(0.0, e.pin_edge))
		e.space = e._edge(e.top, minf(1.0, reach + push))
		e.cage = absf(e.space) > 0.83
		if wall(e):
			# Uma mão posta na lona e a outra em apoio deixam o pescoço livre.
			e._hip_space = minf(1.0, e._hip_space + 0.46 * drive)
			e.pin_edge = maxf(-1.0, e.pin_edge - 0.13 * drive)
			e._beat("disputa", i, {"attempt":"sobe", "partial":true, "hips":e._hip_space, "wall":true})
			give(e, i, "grade")
			return
	give(e, i, "ponte")
	e._contest_ground(i, "ponte", true)


## O botão livre e o golpe escolhido pela máquina obedecem à mesma
## base. A mão que vem de longe não alcança com o peito colado.
func strikes(e: FightEngine, i: int) -> Array[String]:
	var list: Array[String] = ["soco"]
	var held := FightEngine.Holds.current(e)
	if not ready(e, i, "pressao") and held != "norte_sul":
		list.append("martelo")
	if held != "em_pe" and bool(e.rules.get("elbows", true)):
		list.append("cotovelada")
	if (e.gpos in ["lateral", "meia"] and held != "joelho") or held == "tartaruga":
		list.append("joelhada")
	return list


## Abrir para bater libera o quadril por um instante, mesmo quando a
## guarda segura o golpe. A defesa pode aproveitar isso antes do próximo.
func follow_strike(e: FightEngine, i: int, opened: bool) -> void:
	reset()
	if not opened or e.finished or e.pos != "chao" or i != e.top:
		return
	var defender := 1 - i
	e._hip_space = minf(1.0, e._hip_space + 0.15 * e._support(defender))
	# O braço de cima vai buscar a lona quando o golpe armado é
	# defendido. A saída exige um novo comando, sem inversão gratuita.
	if e.control_side < 0 or e._impact_kind not in ["block", "miss"] or e._submission != null:
		return
	if e.control_side == defender and e.direct_guard != "guarda":
		return
	if float(e.s[defender].fade) > 0.0 or float(e.s[defender].rock) > 0.42:
		return
	give(e, defender, "resposta")
	if e.control_side == defender:
		e._pilot._note(I18n.t("Espaço para sair"))
		e._pilot.feedback_time = RECOVERY
	else:
		# A máquina decide depois do contato, sem mudar um plano
		# já anunciado e sem pular o tempo de recuperação do braço.
		e._pilot._decide[defender] = minf(float(e._pilot._decide[defender]), 0.43)


func habit(e: FightEngine, i: int) -> float:
	return maxf(0.0, float(_repeat[i]) - (e.t - float(_stamp[i])) * 0.12)


func _load(e: FightEngine, i: int, kind: String) -> void:
	_repeat[i] = minf(1.0, habit(e, i) + 0.76) if _last[i] == kind else 0.0
	_last[i] = kind
	_stamp[i] = e.t
	var effort := 1.0 + habit(e, i)
	e._spend(i, 0.009 * effort)
	e._grip_load[i] = minf(1.0, float(e._grip_load[i]) + 0.045 * effort)


## O braço por dentro melhora a alavanca. Não troca o dono do clinch
## antes da disputa de giro e não concede uma queda ou ponto de controle.
func pummel(e: FightEngine, i: int) -> bool:
	_load(e, i, "esgrima")
	var o := 1 - i
	var edge := (e._skill(i, "grade") - e._skill(o, "grade")) / 160.0
	edge += 0.10 * (e.tie_edge if e.tie_owner == i else -e.tie_edge)
	var chance := 0.82 + edge - 0.24 * habit(e, i) - 0.14 * float(e._grip_load[i])
	if e.control_side >= 0:
		chance += 0.16 * (leg_drive(e, i) - leg_drive(e, o))
		if ready(e, o, "testa"):
			chance -= 0.20 * leg_drive(e, o)
	if ready(e, o, "esgrima"):
		chance -= 0.18
	elif ready(e, o, "nuca"):
		# Quem puxa a cabeça deixa passagem por baixo dos cotovelos.
		chance += 0.10 * e._support(i)
	var won := e.rng.randf() < clampf(chance, 0.15, 0.94)
	if won:
		give(e, i, "esgrima")
		var shift := 0.16 * e._support(i)
		e.tie_edge = clampf(e.tie_edge + (shift if i == e.tie_owner else -shift), -1.0, 1.0)
	elif owner == i:
		reset()
	e._body_contact(i, 0.73)
	e._beat("clinch", i, {"grip":"esgrima", "ok":won})
	return won


## Um apoio lateral exige tempo, braço por dentro e perna firme.
## Trocar o lado do giro obriga o pé a passar pela base outra vez.
func clinch_tick(e: FightEngine, side: int, lateral: float, guard: String, dt: float) -> void:
	var low := guard == "guarda_baixa"
	if low and not _guard_low and e.t >= _catch_ready:
		_catch_until = e.t + CATCH_TIME
		_catch_ready = e.t + 0.86
	elif not low:
		_catch_until = 0.0
	_guard_low = low
	if not ready(e, owner, "esgrima") or owner == e.tie_owner:
		_turn = 0.0
		return
	var aim := lateral
	if owner != side:
		# A máquina abre o passo ao anunciar o giro, depois de ganhar o braço.
		aim = 0.0
		if e._pilot._preparing in ["dominar", "soltar"]:
			aim = -1.0 if e._stance(owner) == 0 else 1.0
	var drive := leg_drive(e, owner)
	var target := aim * drive if absf(aim) > 0.24 else 0.0
	_turn = move_toward(_turn, target, dt * (1.45 if target == 0.0 else 2.5 * drive))
	_turn = clampf(_turn, -drive, drive)
	if target != 0.0:
		e._spend(owner, 0.007 * absf(aim) * dt)


func turn(e: FightEngine, i: int) -> float:
	if i == e.tie_owner or not ready(e, i, "esgrima"):
		return 0.0
	return _turn * _leverage(e, i)


func collar(e: FightEngine, i: int) -> bool:
	var o := 1 - i
	var inside := ready(e, i, "esgrima") or ready(e, i, "testa")
	var framed := ready(e, o, "esgrima") or ready(e, o, "testa")
	_load(e, i, "nuca")
	var chance := 0.55 + (e._at(i, "clinch") - e._skill(o, "grade")) / 170.0
	chance += 0.12 * e._tr(i, "plum") + 0.14 * (leg_drive(e, i) - leg_drive(e, o))
	chance += 0.09 if e.tie_owner == i else (-0.15 if e.cage else -0.06)
	chance += 0.20 * e._support(i) if inside else 0.0
	chance -= 0.34 * e._support(o) if framed else 0.0
	chance -= 0.30 * habit(e, i) + 0.17 * float(e._grip_load[i])
	var won := e.rng.randf() < clampf(chance, 0.06, 0.94)
	if won:
		give(e, i, "nuca")
		var shift := 0.14 * e._support(i)
		e.tie_edge = clampf(e.tie_edge + (shift if i == e.tie_owner else -shift), -1.0, 1.0)
	elif owner == i:
		reset()
	e._body_contact(i, 0.82 if won else 0.52)
	e._beat("clinch", i, {"grip":"nuca" if won else e._grip(e.tie_owner), "ok":won, "inside":inside})
	return won


## Cotovelo preso perde espaço. Na mão livre cabem o upper e o gancho curto.
func short_accuracy(e: FightEngine, i: int, kind: String) -> float:
	var o := 1 - i
	var delta := 0.0
	var knee := _body_knee(e, kind)
	if opening(e, i, kind) > 0.0:
		var power := 0.16 if setup == "nuca" and owner == i else 0.12
		delta += power * leg_drive(e, i) * _leverage(e, i)
	if ready(e, o, "testa") or ready(e, o, "esgrima"):
		delta -= (0.15 if knee else 0.08) * e._support(o)
	if ready(e, i, "nuca") and not knee:
		delta -= 0.08
	if kind == "joelhada_puxada" and not ready(e, i, "nuca"):
		delta -= 0.07
	return delta


## O joelho defendido dá uma tentativa de calço, sem resultado automático.
## A defesa precisa ter se fechado perto do contato. Manter o gatilho
## continua protegendo as costelas, mas não segura toda joelhada.
func after_short(e: FightEngine, i: int, kind: String, hit: bool) -> void:
	if e.finished or e.pos != "clinch":
		reset()
		return
	var o := 1 - i
	var dirty := ready(e, i, "esgrima") or ready(e, i, "testa")
	if owner == i:
		reset()
	elif hit and (setup in ["queixo", "costela", "perna"] or (setup == "nuca" and kind == "gancho_costela")):
		# Um golpe limpo interrompe a sequência. Com as duas mãos na
		# nuca, encaixar o gancho por baixo solta o pescoço.
		reset()
	if hit and dirty and kind in BOXING:
		var high := kind != "gancho_costela"
		give(e, i, "costela" if high else "queixo")
		if i == e.control_side:
			e._pilot._note(I18n.t("Costela aberta") if high else I18n.t("Queixo livre"))
		return
	if hit or not _body_knee(e, kind) or e._last_defense != "cover" or e._impact_kind != "block":
		return
	if float(e.s[o].rock) >= 0.38 or leg_drive(e, o) < 0.34:
		return
	if o == e.control_side:
		if not _guard_low or e.t >= _catch_until:
			return
		_catch_until = 0.0
		e._pilot._note(I18n.t("Joelho preso · Calço"))
		e._pilot.feedback_time = CATCH_REPLY
	else:
		# Só lê a repetição do golpe já visto. O plano anunciado é mantido.
		if not e._pilot._preparing.is_empty() or not _body_knee(e, e._pilot._last[i]) or e.rng.randf() >= 0.60 * e._savvy(o):
			return
		e._pilot._decide[o] = minf(float(e._pilot._decide[o]), 0.34)
		e._pilot._note(I18n.t("O rival prendeu o joelho"))
	give(e, o, "perna")


## A postura solta o peso do quadril. Na guarda, o de baixo pode quebrá-la
## puxando pelo braço. As duas mãos ocupadas facilitam a passagem.
func posture(e: FightEngine, i: int, kind: String) -> bool:
	_load(e, i, kind)
	var above := i == e.top
	var edge := (e._at(e.top, "por_cima") - e._at(1 - e.top, "por_baixo")) / 175.0
	edge += 0.12 * e.pin_edge - 0.07 * e._hip_space
	var chance := 0.83 + (edge if above else -edge) - 0.22 * habit(e, i)
	if above and ready(e, 1 - i, "prender"):
		chance -= 0.32
	if e.control_side >= 0:
		# Usar o braço livre na abertura sinalizada pela interface.
		chance += 0.10 * bonus(e, i, kind)
	var won := e.rng.randf() < clampf(chance * e._support(i), 0.12, 0.95)
	if won:
		give(e, i, kind)
		if above:
			e.pin_edge = maxf(-1.0, e.pin_edge - 0.16)
			e._hip_space = minf(1.0, e._hip_space + 0.22)
		else:
			e.pin_edge = minf(1.0, e.pin_edge + 0.12)
	elif owner == i:
		reset()
	e._beat("disputa", 1 - e.top, {"attempt":kind, "partial":won and not above, "ok":won, "hips":e._hip_space})
	return won


## A resposta é escolhida pelo apoio que já apareceu, nunca pelo comando
## que ainda está na fila. O estilo e a situação decidem como aproveitá-lo.
func choice(e: FightEngine, i: int, roll: float, grip: float) -> String:
	var p: Dictionary = e.plans[i]
	var o := 1 - i
	var room := e.ROUND_S - e.t
	var fresh := float(e.s[i].st) > 0.22 and float(e.s[i].rock) < 0.42
	var read := e._savvy(i) * (1.0 + 0.32 * habit(e, o))
	if e.pos == "clinch":
		if ready(e, i, "perna"):
			return "trip" if fresh else "soltar"
		if ready(e, i, "costela"):
			return "gancho_costela"
		if ready(e, i, "queixo"):
			return "uppercut_curto"
		if ready(e, i, "nuca"):
			return "joelhada_puxada" if fresh else "soltar"
		if ready(e, o, "nuca") and roll < 0.86 * read:
			if fresh and p.jogo > 0 and roll < 0.23 * read:
				return "corpo"
			return "esgrima" if roll < 0.69 * read else "gancho_costela"
		if ready(e, i, "testa") and fresh:
			if e._tr(i, "plum") > 0.55:
				return "nuca"
			return "soco_curto" if p.jogo == 0 else "corpo"
		if ready(e, i, "esgrima"):
			if i != e.tie_owner:
				return "soltar" if p.jogo == 0 else "dominar"
			if p.jogo > 0 and fresh:
				return "trip" if e._tr(i, "throws") >= 0.5 else "corpo"
			if e._tr(i, "plum") > 0.55:
				return "nuca"
			return "soltar" if p.distancia < 2 else "gancho_costela"
		if (ready(e, o, "esgrima") or ready(e, o, "testa")) and roll < read * 0.70:
			return "esgrima"
		if fresh and room > 1.65 and i == e.tie_owner and habit(e, i) < 0.44:
			if roll > 0.95 - 0.25 * e._tr(i, "plum"):
				return "nuca"
		var need := 0.26 if i != e.tie_owner else 0.17 * maxf(e._tr(i, "chain"), e._tr(i, "throws"))
		if fresh and room > 2.2 and roll < need and habit(e, i) < 0.50:
			return "esgrima"
	elif i == e.top:
		if ready(e, o, "resposta") and roll < read and not e.ground_warned:
			return "dominar"
		if ready(e, o, "grade") and roll < read:
			return "dominar" if roll < read * 0.6 else "passar"
		if ready(e, i, "postura"):
			return "martelo" if e._tr(i, "gnp") > 0.40 and "martelo" in strikes(e, i) else "bater"
		if ready(e, i, "pressao"):
			if grip >= 1.0 and e._can_sub_from_top() and (p.por_cima == 1 or e.gpos == "costas"):
				return "finalizar"
			return "passar" if e.gpos != "costas" else "bater"
		if ready(e, o, "prender") and roll < 0.86 * read:
			return "passar" if roll < 0.40 or e.ground_warned else "dominar"
		if ready(e, o, "ponte") and roll < 0.78 * read:
			return "dominar" if not e.ground_warned else "bater"
		if fresh and e.gpos != "costas" and room > 2.4 and e.pin_edge > -0.12 and p.por_cima == 0:
			if roll > 0.84 - 0.22 * e._tr(i, "gnp"):
				return "postura"
	else:
		if ready(e, i, "resposta"):
			if roll >= read:
				return ""
			if e.gpos not in ["guarda", "meia"]:
				return "repor"
			return "levantar" if wall(e) or p.por_baixo == 0 else "raspar"
		if ready(e, i, "grade"):
			return "levantar"
		if FightEngine.Holds.current(e) == "em_pe":
			return "raspar" if fresh and roll < 0.56 else "levantar"
		if fresh and e.gpos in ["guarda", "meia"] and not e.ring and e._edge(e.top, e.space) > 0.58 and e._hip_space < 0.35 and roll < 0.22 and habit(e, i) < 0.50:
			return "ponte"
		if ready(e, i, "prender") and grip >= 1.0 and p.por_baixo == 2 and room > 1.55:
			return "finalizar"
		if ready(e, o, "postura") and e.gpos in ["guarda", "meia"] and roll < 0.52 * read:
			return "prender"
		if opening(e, i, "repor") > 0.0:
			if e.gpos not in ["guarda", "meia"]:
				return "repor"
			return "levantar" if p.por_baixo == 0 or e.cage else "raspar"
		if e.gpos in ["guarda", "meia"] and float(e.s[i].rock) > 0.28 and roll < read:
			return "prender"
	return ""
