extends RefCounted
## Um apoio de cada vez. Trocar a pegada ou abrir o quadril tem custo,
## dá uma ação de vantagem e deixa uma resposta possível para o rival.
const STRIKES := ["bater", "soco", "martelo", "cotovelada", "joelhada"]
const EXITS := ["raspar", "levantar", "repor"]
const TRIPS := ["queda", "trip", "corpo"]
const WINDOW := 1.9
## Tempo para trabalhar o quadril depois da pancada. O motor já reserva
## 0,34 s aos dois para concluir o contato antes de aceitar a saída.
const RECOVERY := 1.46

var owner := -1
var setup := ""
var until := 0.0
var _last := ["", ""]
var _repeat := [0.0, 0.0]
var _stamp := [-10.0, -10.0]


func reset() -> void:
	owner = -1
	setup = ""
	until = 0.0


func ready(e: FightEngine, i: int, kind: String) -> bool:
	return e.t < until and owner == i and setup == kind and (kind != "grade" or wall(e))


func give(e: FightEngine, i: int, kind: String) -> void:
	owner = i
	setup = kind
	until = e.t + (RECOVERY if kind == "resposta" else WINDOW)


## A barra de resposta e a conta do motor consultam a mesma posição.
func opening(e: FightEngine, i: int, action: String) -> float:
	if e.t >= until or e._submission != null or (setup == "grade" and not wall(e)):
		return 0.0
	var own := i == owner
	var allowed := false
	if e.pos == "clinch" and setup in ["esgrima", "testa"]:
		allowed = (action in TRIPS or action == "soltar" or action == "dominar" and setup == "esgrima") if own else action == "esgrima"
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
		if ready(e, i, "testa") and fresh:
			return "joelhada_puxada" if e._tr(i, "plum") > 0.55 else "corpo"
		if ready(e, i, "esgrima"):
			if i != e.tie_owner:
				return "soltar" if p.jogo == 0 else "dominar"
			if p.jogo > 0 and fresh:
				return "trip" if e._tr(i, "throws") >= 0.5 else "corpo"
			return "soltar" if p.distancia < 2 else "joelhada_puxada"
		if (ready(e, o, "esgrima") or ready(e, o, "testa")) and roll < read * 0.70:
			return "esgrima"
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
