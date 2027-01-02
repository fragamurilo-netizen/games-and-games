extends RefCounted
## Momentos decisivos (4.23). A luta para duas ou três vezes e quem joga escolhe; no resto, assiste.
## Vale para quem tem atleta no octógono (empresário, atleta e luta rápida com técnico) e para o
## presidente, na mesa da liga (`table`).
##
## `spot` só lê o que a transmissão também mostra: quem balançou, quem está preso por baixo, o gás,
## a lesão que aconteceu na luta e o relógio. Cada escolha troca o plano e soma atributos por um
## tempo curto (`FightIncidents.push`), sempre com um preço do outro lado. Nada aqui usa o sorteio
## da luta: a mesma luta assistida sem escolher nada corre como sempre correu.

const PER_FIGHT := 3
## Um lugar fica guardado para o último round.
const BEFORE_LAST := 2
## Segundos de luta entre dois momentos.
const GAP := 50.0
## Tempo preso por baixo até o momento aparecer.
const PINNED := 38.0


## Memória de uma luta: quantos já houve, quais, quando foi o último e há quanto tempo dura a posição.
static func memo() -> Dictionary:
	return {"n": 0, "used": [], "last": -999.0, "under": 0.0, "slow": 0}


static func clock(e: FightEngine) -> float:
	return float(e.round_no - 1) * e.round_s + e.t


## Chamado a cada passo do motor: só conta tempo.
static func watch(e: FightEngine, i: int, m: Dictionary, dt: float) -> void:
	if i < 0:
		return
	m.under = float(m.under) + dt if e.pos == "chao" and e.top == 1 - i else 0.0


static func _free(e: FightEngine, m: Dictionary) -> bool:
	if e.finished or not e.round_live or e.t >= e.round_s - 6.0:
		return false
	if int(m.n) >= (PER_FIGHT if e.round_no == e.rounds else mini(BEFORE_LAST, e.rounds)):
		return false
	return clock(e) - float(m.last) >= GAP


## O momento de agora, ou vazio. {key, title, text, picks: [{key, text, note, plan, add, secs, gas}]}
static func spot(e: FightEngine, i: int, m: Dictionary) -> Dictionary:
	if i < 0 or not _free(e, m):
		return {}
	var o := 1 - i
	var me: Fighter = e.f[i]
	var rival: Fighter = e.f[o]
	var mine: Dictionary = e.s[i]
	var his: Dictionary = e.s[o]
	var used: Array = m.used
	if e.pos == "solto" and float(mine.rock) > 0.38 and "abalo" not in used:
		return _make("abalo", I18n.t("%s sentiu o golpe") % me.short_name(), [
			_pick("agarrar", I18n.t("Agarrar e respirar"), _versus("Clinch", me.a("clinch"), rival.a("clinch"), "Se soltar, vem mais."),
				{"distancia": 2, "postura": 0, "ritmo": 0, "jogo": 1}, {"clinch": 16.0, "defesa": 5.0, "maos": -8.0}, 24.0),
			_pick("andar", I18n.t("Circular longe"), I18n.t("Mãos altas e pernas. Entrega o round."),
				{"distancia": 0, "postura": 0, "ritmo": 0, "contra": 0}, {"movimentacao": 16.0, "defesa": 9.0, "maos": -12.0, "potencia": -8.0}, 26.0),
			_open(_pick("trocar", I18n.t("Trocar no meio"), I18n.t("Ou vira a luta ou acaba ali."),
				{"postura": 2, "ritmo": 2, "contra": 1, "alvo": 1}, {"potencia": 13.0, "maos": 8.0, "coracao": 12.0, "defesa": -13.0}, 22.0), 1.15)])
	if e.pos == "solto" and float(his.rock) > 0.34 and float(mine.rock) < 0.3 and "abalou" not in used:
		return _make("abalou", I18n.t("%s sentiu o golpe") % rival.short_name(), [
			_pick("acabar", I18n.t("Acabar agora"), I18n.t("Golpes em série. Sua guarda abre."),
				{"postura": 2, "ritmo": 2, "combinacoes": 2, "alvo": 1}, {"maos": 12.0, "velocidade": 8.0, "potencia": 8.0, "defesa": -14.0}, 24.0, 0.05),
			_pick("escolher", I18n.t("Escolher o golpe"), I18n.t("Um golpe limpo por vez. Dá tempo de respirar."),
				{"postura": 1, "ritmo": 1, "combinacoes": 0, "alvo": 1}, {"maos": 9.0, "potencia": 6.0, "defesa": 3.0}, 30.0),
			_pick("derrubar", I18n.t("Levar ao chão"), _versus("Queda", me.a("queda"), rival.a("def_queda"), "Tira o nocaute da mesa."),
				{"jogo": 2, "por_cima": 0}, {"queda": 16.0, "por_cima": 9.0, "finalizacao": 5.0, "potencia": -4.0}, 34.0)])
	if e.pos == "chao" and e.top == i and e.gpos in ["costas", "montada"] and "dominio" not in used:
		return _make("dominio", (I18n.t("%s pegou as costas") if e.gpos == "costas" else I18n.t("%s montou")) % me.short_name(), [
			_pick("finalizar", I18n.t("Buscar a finalização"), _versus("Finalização", me.a("finalizacao"), rival.a("def_finalizacao"), "Errar perde a posição."),
				{"por_cima": 1}, {"finalizacao": 13.0, "por_cima": -6.0}, 40.0),
			_pick("bater", I18n.t("Bater sem parar"), I18n.t("O árbitro pode parar. Abre espaço para a fuga."),
				{"por_cima": 0, "ritmo": 2}, {"por_cima": 9.0, "potencia": 9.0, "finalizacao": -6.0}, 40.0, 0.04),
			_pick("segurar", I18n.t("Segurar e pontuar"), I18n.t("Garante o round. A luta segue."),
				{"por_cima": 2}, {"por_cima": 14.0, "potencia": -6.0}, 50.0)])
	if e.pos == "chao" and e.top == o and float(m.under) >= PINNED and "preso" not in used:
		return _make("preso", (I18n.t("%s está presa por baixo") if me.is_female() else I18n.t("%s está preso por baixo")) % me.short_name(), [
			_pick("explodir", I18n.t("Explodir para levantar"), _versus("Saída", me.a("por_baixo"), rival.a("por_cima"), "Gasta fôlego."),
				{"por_baixo": 0, "jogo": 0}, {"por_baixo": 18.0, "velocidade": 8.0, "def_queda": 6.0}, 34.0, 0.05),
			_pick("raspar", I18n.t("Raspar"), I18n.t("Pode cair por cima. Errar entrega a guarda."),
				{"por_baixo": 1}, {"por_baixo": 18.0, "por_cima": 6.0, "defesa": -7.0}, 38.0, 0.02),
			_pick("chave", I18n.t("Caçar a finalização"), _versus("Finalização", me.a("finalizacao"), rival.a("def_finalizacao"), "Se errar, apanha."),
				{"por_baixo": 2}, {"finalizacao": 18.0, "por_baixo": 5.0, "defesa": -9.0}, 38.0, 0.02) if e.gpos in ["guarda", "meia"] else
			_pick("repor", I18n.t("Repor a guarda"), _versus("Guarda", me.a("por_baixo"), rival.a("por_cima"), "Segue por baixo, com menos risco."),
				{"por_baixo": 0}, {"por_baixo": 12.0, "defesa": 9.0}, 45.0)])
	var hurt := _fresh_hurt(e, i)
	if hurt != "" and "lesao" not in used:
		return _injury(me, rival, hurt)
	if e.pos == "solto" and float(mine.st) < 0.38 and float(his.st) > float(mine.st) - 0.06 and e.t < 230.0 and "gas" not in used:
		return _make("gas", I18n.t("O gás de %s está no fim") % me.short_name(), [
			_pick("poupar", I18n.t("Poupar o que resta"), I18n.t("Entrega minutos para ter pernas depois."),
				{"ritmo": 0, "postura": 0, "combinacoes": 0}, {"defesa": 9.0, "movimentacao": 7.0, "cardio": 22.0, "maos": -4.0}, 90.0, -0.05),
			_pick("amarrar", I18n.t("Amarrar na grade"), _versus("Clinch", me.a("clinch"), rival.a("clinch"), "A torcida vaia."),
				{"distancia": 2, "ritmo": 0, "jogo": 1}, {"clinch": 17.0, "queda": 8.0, "def_queda": 8.0, "movimentacao": -6.0}, 80.0),
			_open(_pick("tudo", I18n.t("Gastar tudo agora"), I18n.t("Se não acabar já, não sobra nada."),
				{"ritmo": 2, "postura": 2, "alvo": 1}, {"potencia": 24.0, "maos": 18.0, "velocidade": 16.0, "coracao": 12.0, "defesa": -10.0}, 40.0, -0.08, 0.2), 1.6)])
	if e.round_no == e.rounds and e.rounds > 1 and e.pos == "solto" and e.t >= 165.0 and "final" not in used:
		return _closing(e, i)
	return {}


## Lesão que acabou de acontecer com o atleta de quem joga.
static func _fresh_hurt(e: FightEngine, i: int) -> String:
	for h: Dictionary in e.incidents.hurts[i]:
		if int(h.r) == e.round_no and e.t - float(h.t) <= 14.0:
			return String(h.key)
	return ""


static func _injury(me: Fighter, rival: Fighter, key: String) -> Dictionary:
	var title: String = {"mao": I18n.t("%s machucou a mão"), "tornozelo": I18n.t("%s machucou o pé"), "joelho": I18n.t("%s torceu o joelho"),
		"costela": I18n.t("%s levou na costela"), "nariz": I18n.t("%s quebrou o nariz"), "ombro": I18n.t("%s machucou o ombro")}[key] % me.short_name()
	var hide := _pick("esconder", I18n.t("Esconder a dor"), I18n.t("O rival demora a perceber. Menos golpes."),
		{"postura": 0, "contra": 1}, {"defesa": 6.0, "movimentacao": 4.0, "maos": -3.0}, 90.0)
	var force := _pick("forcar", I18n.t("Seguir como está"), I18n.t("Sem perder ritmo. A lesão pode piorar."),
		{"postura": 2}, {"coracao": 10.0, "potencia": 6.0, "maos": 5.0, "chutes": 5.0}, 90.0)
	force["worse"] = key
	var other: Dictionary
	if key in ["mao", "ombro"]:
		other = _pick("pernas", I18n.t("Lutar com as pernas"), _versus("Chutes", me.a("chutes"), rival.a("movimentacao"), "Cuidado com a queda."),
			{"distancia": 0, "alvo": 3, "combinacoes": 0}, {"chutes": 10.0, "movimentacao": 4.0, "def_queda": -5.0}, 90.0)
	elif key in ["tornozelo", "joelho"]:
		other = _pick("encurtar", I18n.t("Encurtar e prender"), _versus("Clinch", me.a("clinch"), rival.a("clinch"), "Menos espaço para chutar."),
			{"distancia": 2, "jogo": 1}, {"clinch": 10.0, "maos": 4.0, "chutes": -8.0}, 90.0)
	else:
		other = _pick("derrubar", I18n.t("Levar ao chão"), _versus("Queda", me.a("queda"), rival.a("def_queda"), "A entrada também dói."),
			{"jogo": 2, "por_cima": 2}, {"queda": 11.0, "por_cima": 6.0, "defesa": -4.0}, 90.0)
	return _make("lesao", title, [other, hide, force])


## O fim da luta, com a leitura que o córner tem do placar. Dois rounds atrás só o nocaute ou a
## finalização viram a conta, e aí a dúvida é outra: arriscar tudo ou sair inteiro.
static func _closing(e: FightEngine, i: int) -> Dictionary:
	var me: Fighter = e.f[i]
	var rival: Fighter = e.f[1 - i]
	var bal := int(e.corner_balance[i])
	var lost := bal >= 2 or (e.whole_fight() and bal > 0 and float(e.corner_margin[i]) < -2.4)
	var left := Fmt.clock(e.round_s - e.t)
	var title := I18n.t("Luta empatada a %s do fim") % left
	if lost:
		title = I18n.t("%s precisa acabar a luta em %s") % [me.short_name(), left]
	elif bal > 0:
		title = I18n.t("%s está atrás a %s do fim") % [me.short_name(), left]
	elif bal < 0:
		title = I18n.t("%s está na frente a %s do fim") % [me.short_name(), left]
	var knock := _pick("tudo", I18n.t("Buscar o nocaute"), _versus("Potência", me.a("potencia"), rival.a("queixo"), "Os dois se abrem."),
		{"postura": 2, "ritmo": 2, "alvo": 1, "combinacoes": 2}, {"potencia": 16.0, "maos": 12.0, "velocidade": 9.0, "coracao": 8.0, "defesa": -14.0}, 135.0, 0.05)
	_open(knock, 1.35)
	var take := _pick("derrubar", I18n.t("Fechar com a queda"), _versus("Queda", me.a("queda"), rival.a("def_queda"), "Controle ganha round."),
		{"jogo": 2, "por_cima": 2, "distancia": 1}, {"queda": 16.0, "por_cima": 11.0, "potencia": -5.0}, 135.0, 0.03)
	var third: Dictionary
	if lost:
		# Quem não tem mais nada a perder acha um último fôlego. O soco de sorte existe.
		knock = _open(_pick("tudo", I18n.t("Buscar o nocaute"), _versus("Potência", me.a("potencia"), rival.a("queixo"), "A guarda some."),
			{"postura": 2, "ritmo": 2, "alvo": 1, "combinacoes": 2}, {"potencia": 28.0, "maos": 22.0, "velocidade": 18.0, "coracao": 14.0, "defesa": -14.0}, 135.0, -0.14), 1.75)
		take = _pick("derrubar", I18n.t("Derrubar e finalizar"), _versus("Finalização", me.a("finalizacao"), rival.a("def_finalizacao"), "Precisa da queda primeiro."),
			{"jogo": 2, "por_cima": 1, "distancia": 1}, {"queda": 26.0, "finalizacao": 28.0, "por_cima": 12.0, "potencia": -5.0}, 135.0, -0.08)
		third = _pick("proteger", I18n.t("Chegar inteiro ao gongo"), I18n.t("Perde na decisão, volta a treinar antes."),
			{"postura": 0, "ritmo": 0, "distancia": 0, "contra": 1}, {"defesa": 11.0, "movimentacao": 10.0, "def_queda": 6.0, "maos": -8.0}, 135.0)
	elif bal < 0:
		third = _pick("proteger", I18n.t("Proteger a vantagem"), I18n.t("Um susto custa a luta."),
			{"postura": 0, "ritmo": 0, "distancia": 0, "contra": 1}, {"defesa": 9.0, "movimentacao": 9.0, "def_queda": 6.0, "maos": -5.0}, 135.0)
	else:
		third = _pick("volume", I18n.t("Ganhar no volume"), I18n.t("Mais golpes que o rival até o gongo."),
			{"ritmo": 2, "postura": 1, "combinacoes": 1, "alvo": 0}, {"velocidade": 12.0, "maos": 11.0, "chutes": 9.0, "cardio": 8.0, "potencia": -5.0}, 135.0, 0.03)
	var out := _make("final", title, [knock, take, third] if lost else [third, take, knock])
	out["bal"] = 2 if lost else bal
	return out


static func _make(key: String, title: String, picks: Array) -> Dictionary:
	return {"key": key, "title": title, "picks": picks}


## `gas`: fôlego que a escolha cobra na hora (negativo é último fôlego). `debt`: o que ela cobra quando
## a janela fecha.
static func _pick(key: String, text: String, note: String, plan: Dictionary, add: Dictionary, secs: float, gas := 0.0, debt := 0.0) -> Dictionary:
	return {"key": key, "text": text, "note": note, "plan": plan, "add": add, "secs": secs, "gas": gas, "debt": debt}


## Troca franca: enquanto durar, cada golpe pesa mais, dos dois lados.
static func _open(pick: Dictionary, k: float) -> Dictionary:
	pick["open"] = k
	return pick


## "Queda 71 × 54. Tira o nocaute da mesa."
static func _versus(what: String, a: float, b: float, price: String) -> String:
	return "%s %d × %d. %s" % [I18n.t(what), roundi(a), roundi(b), I18n.t(price)]


# --- A escolha entra na luta ----------------------------------------------------------------

## Aplica a escolha e devolve o que o placar precisa para contar o efeito depois. `pick` vazio =
## deixou com o atleta.
static func apply(e: FightEngine, i: int, m: Dictionary, moment: Dictionary, pick: Dictionary) -> Dictionary:
	(m.used as Array).append(String(moment.key))
	m.n = int(m.n) + 1
	m.last = clock(e)
	if pick.is_empty():
		return {}
	var plan: Dictionary = (e.plans[i] as Dictionary).duplicate()
	var old := {}
	for k: String in (pick.plan as Dictionary):
		old[k] = int(plan[k])
		plan[k] = int(pick.plan[k])
	e.set_plan(i, plan)
	e.incidents.push(e, i, pick.add, float(pick.secs))
	e.ko_factor *= float(pick.get("open", 1.0))
	e.s[i].st = clampf(float(e.s[i].st) - float(pick.get("gas", 0.0)), 0.05, 1.0)
	var me := _sample(e, i)
	var him := _sample(e, 1 - i)
	var from := e.t
	_act(e, i, String(pick.key))
	if pick.has("worse"):
		for h: Dictionary in e.incidents.hurts[i]:
			if String(h.key) == String(pick.worse) and int(h.sev) < 2:
				# O preço de forçar aparece na semana seguinte, no departamento médico.
				h.sev = 2
				e.incidents.rebuild(i)
	return {"moment": String(moment.key), "pick": String(pick.key), "text": String(pick.text), "r": e.round_no, "t": from,
		"until": minf(e.round_s, from + float(pick.secs)), "me": me, "him": him, "open": float(pick.get("open", 1.0)),
		"plan": pick.plan, "old": old, "debt": float(pick.get("debt", 0.0))}


## A escolha acontece agora, com as mesmas jogadas do motor: quem mandou derrubar entra na perna
## neste segundo. O resto da janela é plano e atributo.
static func _act(e: FightEngine, i: int, key: String) -> void:
	var o := 1 - i
	var first := e.beats.size()
	var before := e.t
	var phase := e.pos
	e.t = minf(e.round_s - 0.5, e.t + 1.8)
	match key:
		"agarrar", "encurtar", "amarrar":
			var hold := 0.62 + (e._at(i, "clinch") - maxf(e._at(o, "clinch"), e._at(o, "movimentacao"))) / 110.0
			if e.pos == "solto" and e.rng.randf() < clampf(hold, 0.2, 0.92):
				e._enter_clinch(i)
				e._beat("clinch", i, {"survive": true})
				e._log(i, "info", "%s fecha a distância e agarra %s." % [e.f[i].short_name(), e.f[o].short_name()])
				e.s[i].rock = float(e.s[i].rock) * 0.55
			elif e.pos == "solto":
				e._log(o, "info", "%s empurra e não deixa %s agarrar." % [e.f[o].short_name(), e.f[i].short_name()])
		"andar", "proteger", "poupar":
			if e.pos == "solto":
				e.dist = 0
				e.s[i].rock = float(e.s[i].rock) * 0.8
		"derrubar":
			if e.pos != "chao":
				e._takedown(i, e.pos == "clinch")
		"acabar", "tudo":
			_burst(e, i, 4, false, 0.4)
		"trocar":
			_burst(e, i, 3, true, 0.6)
		"escolher":
			_burst(e, i, 1, true, 0.1)
		"volume":
			_burst(e, i, 3, false, 0.25)
		"finalizar":
			if e.pos == "chao" and e.top == i and e._can_sub_from_top():
				e._sub_attempt(i, e._pick_sub(i, true))
		"bater":
			for _k in 4:
				if e.finished or e.pos != "chao" or e.top != i:
					break
				e._gnp(i)
		"segurar":
			e.pin_edge = minf(1.0, e.pin_edge + 0.35)
		"explodir", "repor":
			for _k in 2:
				if e.pos == "chao" and e.top == o and not (key == "repor" and e.gpos in ["guarda", "meia"]):
					e._get_up(i) if key == "explodir" else e._recover(i)
		"raspar":
			for _k in 2:
				if e.pos == "chao" and e.top == o:
					e._sweep(i) if e.gpos in ["guarda", "meia"] else e._recover(i)
		"chave":
			if e.pos == "chao" and e.gpos in ["guarda", "meia"]:
				e._sub_attempt(i, e._pick_sub(i, false))
	if not e.finished and e.incidents.pending():
		e.incidents.referee(e)
	if e.narrate:
		e._time_exchange(first, before)
	if e._track_time:
		e._track_step(before, phase)


## Sequência de golpes de quem escolheu bater. `answer`: chance de o rival responder no fim.
static func _burst(e: FightEngine, i: int, hits: int, counter: bool, answer: float) -> void:
	if e.pos != "solto":
		return
	e.dist = maxi(1, e.dist)
	for side in 2:
		e.s[side].opening = 0.0
		if not e.weapons.is_empty():
			e.weapons[side].start()
	e._last_strike = ""
	for k in hits:
		e._combo_i = k if hits > 1 else -1
		e._strike(i, k, counter and k == 0)
		if e.finished or e.pos != "solto":
			break
	e._combo_i = -1
	e._last_strike = ""
	if not e.finished and e.pos == "solto" and e.rng.randf() < answer * (1.0 - float(e.s[1 - i].rock)):
		e._strike(1 - i, 0, true)


static func _sample(e: FightEngine, i: int) -> Dictionary:
	var tot: Dictionary = e.s[i].total
	return {"land": int(tot.sig_land), "att": int(tot.sig_att), "td": int(tot.td), "td_att": int(tot.td_att), "sub": int(tot.sub_att),
		"kd": int(tot.kd), "ctrl": float(tot.ctrl), "rev": int(tot.rev), "st": float(e.s[i].st)}


## Terminou a janela da escolha (ou a luta, ou o round)?
static func due(e: FightEngine, trail: Dictionary) -> bool:
	return e.finished or not e.round_live or e.round_no != int(trail.r) or e.t >= float(trail.until)


## O que a escolha rendeu, em uma linha: [1 deu certo, 0 nada mudou, -1 saiu caro, texto]. Chame uma
## vez, quando `due`: também fecha a troca franca, cobra o fôlego e devolve o plano de antes (menos
## o que um grito já tiver mudado).
static func outcome(e: FightEngine, i: int, trail: Dictionary) -> Array:
	e.ko_factor /= float(trail.get("open", 1.0))
	trail["open"] = 1.0
	if not e.finished:
		e.s[i].st = maxf(0.05, float(e.s[i].st) - float(trail.get("debt", 0.0)))
		var plan: Dictionary = (e.plans[i] as Dictionary).duplicate()
		var back := false
		for k: String in trail.old:
			if int(plan[k]) == int(trail.plan[k]) and int(trail.old[k]) != int(plan[k]):
				plan[k] = int(trail.old[k])
				back = true
		if back:
			e.set_plan(i, plan)
	var now := _sample(e, i)
	var foe := _sample(e, 1 - i)
	var d := {}
	var f := {}
	for k: String in now:
		d[k] = now[k] - trail.me[k]
		f[k] = foe[k] - trail.him[k]
	if e.finished:
		var w := int(e.result.get("winner", -1))
		if w == i:
			return [1, I18n.t("Acabou ali.") if String(e.result.get("method", "")) != "DEC" else I18n.t("Vitória.")]
		if w == 1 - i:
			return [-1, I18n.t("Custou a luta.")]
	if int(f.kd) > 0:
		return [-1, I18n.t("Levou um knockdown.")]
	if int(d.kd) > 0:
		return [1, I18n.t("Derrubou com um golpe.")]
	match String(trail.pick):
		"agarrar", "andar", "trocar":
			if float(e.s[i].rock) < 0.12:
				return [1, I18n.t("Recuperou as pernas.")]
			return [0, I18n.t("Ainda sente o golpe.")]
		"derrubar":
			if int(d.td) > 0:
				return [1, I18n.t("Derrubou. %d s de controle.") % roundi(float(d.ctrl))]
			return [-1 if int(d.td_att) > 1 else 0, (I18n.t("Tentou %d quedas e não derrubou.") % int(d.td_att)) if int(d.td_att) > 0 else I18n.t("Não achou a entrada.")]
		"finalizar", "chave":
			if int(d.sub) > 0:
				return [0, I18n.t("Encaixou, mas o rival escapou.")]
			return [0, I18n.t("Não achou o pescoço nem o braço.")] if String(trail.pick) == "finalizar" else [-1, I18n.t("Não achou o encaixe.")]
		"explodir", "raspar", "repor":
			if e.pos == "chao" and e.top == i:
				return [1, I18n.t("Virou a posição.")]
			if e.pos != "chao":
				return [1, I18n.t("Voltou em pé.")]
			return [-1, I18n.t("Segue por baixo.")]
		"segurar", "amarrar":
			if float(d.ctrl) >= 12.0:
				return [1, I18n.t("%d s de controle.") % roundi(float(d.ctrl))]
			return [0, I18n.t("Não conseguiu segurar.")]
		"poupar":
			var gain := roundi(100.0 * float(d.st))
			return [1 if gain >= 0 else 0, I18n.t("Fôlego em %d%%.") % roundi(100.0 * float(now.st))]
		"proteger":
			return [1 if int(f.land) <= int(d.land) + 2 else -1, I18n.t("Levou %d golpes, acertou %d.") % [int(f.land), int(d.land)]]
	var edge := int(d.land) - int(f.land)
	return [signi(edge) if absi(edge) >= 2 else 0, I18n.t("Acertou %d golpes, levou %d.") % [int(d.land), int(f.land)]]


# --- A mesa da liga -------------------------------------------------------------------------

## Golpes certos por minuto (os dois juntos) abaixo dos quais a torcida vaia e acima dos quais ela
## se levanta.
const SLOW := 4.6
const HOT := 10.5


## Momento do presidente, à mesa. Ele não grita com ninguém: decide sobre dinheiro, médico, multa e
## fila. `info` vem de `TableDeal.info`: {"champ": lado do campeão ou -1, "next": quem está na vez,
## "shot": quem vencer pode ganhar a disputa, "bonus": valor, "purses": bolsa de cada lado}
static func table(e: FightEngine, m: Dictionary, info: Dictionary) -> Dictionary:
	if not _free(e, m):
		return {}
	var used: Array = m.used
	if "medico" not in used:
		for i in 2:
			var why := _medical(e, i)
			if why == "":
				continue
			var rival: String = e.f[1 - i].short_name()
			return _at_table("medico", why % e.f[i].short_name(), i, [
				_pick("medico", I18n.t("Mandar o médico olhar"), I18n.t("Pode parar a luta. Se seguir, %s reclama da pausa.") % rival, {}, {}, 0.0),
				_pick("seguir", I18n.t("Deixar seguir"), I18n.t("A torcida quer mais. A conta vem no departamento médico."), {}, {}, 0.0)])
	if "falta" not in used:
		for i in 2:
			var times := 0
			for k: String in e.incidents.fouls[i]:
				times += int(e.incidents.fouls[i][k])
			if times >= 2:
				var fine := 0.1 * float((info.get("purses", [0.0, 0.0]) as Array)[i])
				return _at_table("falta", I18n.t("%s já fez %d faltas") % [e.f[i].short_name(), times], i, [
					_pick("multar", I18n.t("Multar em 10% da bolsa"), I18n.t("%s a menos no cheque. O vestiário não gosta.") % Fmt.money(fine), {}, {}, 0.0),
					_pick("arbitro", I18n.t("Deixar com o árbitro"), I18n.t("%s vai cobrar a liga depois.") % e.f[1 - i].short_name(), {}, {}, 0.0)])
	var champ := int(info.get("champ", -1))
	if champ >= 0 and e.round_no == e.rounds and e.t >= 120.0 and int(e.corner_balance[champ]) > 0 and "fila" not in used:
		var who: String = e.f[champ].short_name()
		return _at_table("fila", I18n.t("O cinturão pode mudar de dono"), champ, [
			_pick("revanche", I18n.t("Prometer revanche se cair"), (I18n.t("%s perde a vez prometida.") % String(info.next)) if String(info.get("next", "")) != "" else I18n.t("%s volta direto à disputa. A fila espera.") % who, {}, {}, 0.0),
			_pick("abrir", I18n.t("Manter a fila"), I18n.t("Quem está na vez continua. %s vai cobrar.") % who, {}, {}, 0.0)])
	if bool(info.get("shot", false)) and e.round_no == e.rounds and e.t >= 15.0 and e.t <= 200.0 and "desafio" not in used:
		return _at_table("desafio", I18n.t("Quem vencer entra na fila do cinturão"), -1, [
			_pick("anunciar", I18n.t("Anunciar a disputa agora"), I18n.t("Os dois se abrem. A liga tem %d semanas para cumprir.") % 20, {}, {}, 0.0),
			_pick("calar", I18n.t("Não prometer nada"), I18n.t("A fila fica aberta. O ranking decide."), {}, {}, 0.0)])
	if e.round_no < 2 or e.t < 30.0 or e.t > 220.0:
		return {}
	var land := int(e.s[0].total.sig_land) + int(e.s[1].total.sig_land)
	var falls := int(e.s[0].total.kd) + int(e.s[1].total.kd)
	var pace := float(land) / maxf(1.0, clock(e) / 60.0)
	if falls == 0 and pace < SLOW and "ritmo" not in used:
		return _at_table("ritmo", I18n.t("A torcida vaia"), -1, [
			_pick("bonus", I18n.t("Prometer bônus a quem acabar"), I18n.t("%s se não for à decisão. Os dois se abrem.") % Fmt.money(float(info.get("bonus", 0.0))), {}, {}, 0.0),
			_pick("nada", I18n.t("Deixar correr"), I18n.t("De graça. Os sócios veem a torcida vaiar."), {}, {}, 0.0)])
	if (pace >= HOT or falls >= 2) and "ritmo" not in used:
		return _at_table("ritmo", I18n.t("O ginásio está de pé"), -1, [
			_pick("premiar", I18n.t("Dar bônus aos dois agora"), I18n.t("%s para cada. Vira notícia antes do fim.") % Fmt.money(float(info.get("bonus", 0.0))), {}, {}, 0.0),
			_pick("esperar", I18n.t("Esperar o fim da noite"), I18n.t("O bônus fica para a melhor luta do card."), {}, {}, 0.0)])
	return {}


static func _at_table(key: String, title: String, side: int, picks: Array) -> Dictionary:
	var out := _make(key, title, picks)
	out["side"] = side
	return out


## Por que o médico entraria agora: corte aberto, lesão ou castigo demais. "" quando não há motivo.
static func _medical(e: FightEngine, i: int) -> String:
	var st: Dictionary = e.s[i]
	if float(st.cut) >= 0.9 and float(st.bleed) >= 0.3:
		return I18n.t("%s sangra muito")
	if e.pos != "solto":
		return ""
	for h: Dictionary in e.incidents.hurts[i]:
		if int(h.sev) >= 2 and int(h.r) == e.round_no and e.t - float(h.t) <= 14.0:
			return I18n.t("%s se machucou")
	if float(st.head) > 1.5 and float(st.head) > float(e.s[1 - i].head) + 0.45:
		return I18n.t("%s está apanhando demais")
	return ""


## A decisão da mesa muda a luta quando mexe com os dois lados ou com o médico. O dinheiro, a multa e
## a fila ficam para quem fecha a luta (`TableDeal.settle`). Devolve {"stopped": true} se o médico parou.
static func table_apply(e: FightEngine, m: Dictionary, moment: Dictionary, pick: Dictionary) -> Dictionary:
	(m.used as Array).append(String(moment.key))
	m.n = int(m.n) + 1
	m.last = clock(e)
	match String(pick.get("key", "")):
		"bonus", "anunciar":
			for i in 2:
				var plan: Dictionary = (e.plans[i] as Dictionary).duplicate()
				plan["postura"] = 2
				plan["ritmo"] = maxi(1, int(plan.ritmo))
				plan["alvo"] = 1
				e.set_plan(i, plan)
				e.incidents.push(e, i, {"potencia": 9.0, "maos": 6.0, "velocidade": 4.0, "coracao": 6.0, "defesa": -9.0}, e.round_s)
		"medico":
			var i := int(moment.side)
			var st: Dictionary = e.s[i]
			# Mesma régua do intervalo, com o jogo parado: corte fundo, lesão grave ou muito castigo
			# costumam acabar ali.
			var risk := (float(st.cut) - 0.7) * (0.42 + 0.5 * float(st.bleed))
			risk = maxf(risk, 0.3 * (float(st.head) - 1.1) + 0.4 * float(st.rock))
			for h: Dictionary in e.incidents.hurts[i]:
				risk = maxf(risk, 0.2 * float(h.sev))
			var roll := float(absi(hash([e.f[i].id, e.round_no, roundi(e.t), "medico"])) % 1000) / 1000.0
			if roll < clampf(risk, 0.12, 0.85):
				if e.narrate or e.reel != null:
					e._beat("medico", i, {"stop": true, "live": true})
				e._finish(1 - i, "TKO", "interrupção médica")
				e._log(i, "fim", "O médico olha %s e encerra a luta!" % e.f[i].short_name())
				return {"stopped": true}
			if e.hurt != null:
				e.hurt.hold(e, i)
			else:
				for site in 4:
					st.flows[site] = float(st.flows[site]) * 0.3
				st.bleed = float(st.bleed) * 0.3
			st.rock = float(st.rock) * 0.4
			for j in 2:
				e.s[j].st = minf(1.0, float(e.s[j].st) + 0.05)
		"seguir":
			var i := int(moment.side)
			if e.hurt != null:
				e.hurt.worsen(e, i)
			elif float(e.s[i].cut) > 0.6:
				e.s[i].cut = float(e.s[i].cut) + 0.35
	return {}
