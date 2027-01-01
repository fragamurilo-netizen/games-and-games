extends RefCounted
## Faltas e lesões dentro da luta (3.63). O árbitro adverte, tira ponto, dá até cinco minutos de
## recuperação ou encerra; a mão quebrada, o pé que bateu no joelho e a costela trincada mudam o que
## o lutador consegue fazer até o fim e viram a lesão de depois (`Health.after_fight`).
##
## Sorteio próprio, tirado da semente da luta: uma luta sem incidente corre exatamente como antes.
## Réguas (tools/incident_probe.gd): dedo no olho em 7 a 8% das lutas e ponto descontado em 1,6%
## (agentmma.com, 397 e 7.491 lutas); sem resultado 0,8% e desclassificação 0,2% (3.579 lutas do UFC
## desde 2016 em data/world/lutas_ufc.json, com as anuladas por doping dentro dos 0,8%).

## [nome para o detalhe, aviso do árbitro, texto do lance]
const FOULS := {
	"olho": ["dedo no olho", "{a} acerta o dedo no olho de {b}. O árbitro para a luta e chama o médico."],
	"baixa": ["golpe baixo", "Golpe baixo de {a}. {b} se dobra e o árbitro dá até cinco minutos."],
	"grade": ["segurar a grade", "{a} segura a grade para não cair. O árbitro bate na mão e adverte."],
	"nuca": ["golpe na nuca", "O árbitro avisa {a}: nada de bater na nuca."],
	"ilegal": ["golpe ilegal", "{a} acerta a cabeça de {b}, que já estava no chão. Golpe ilegal!"],
	"cabeca": ["choque de cabeças", "Choque de cabeças entre {a} e {b}. O árbitro para para olhar."],
}
## Chance por oportunidade, já no volume médio de golpes de uma luta.
const EYE_P := 0.0015
## Na simulação o volume e a pontaria são os do UFC: erra menos golpe na cabeça, e cada erro leva mais dedo.
const EYE_SIM := 0.0022
const LOW_P := 0.0036
const FENCE_P := 0.055
const NAPE_P := 0.011
const ILLEGAL_P := 0.0035
const CLASH_P := 0.0042
## Ponto na hora e ponto na reincidência da mesma falta.
const POINT := {"olho": [0.05, 0.5], "baixa": [0.02, 0.38], "grade": [0.03, 0.32], "nuca": [0.02, 0.3],
	"ilegal": [0.75, 1.0], "cabeca": [0.0, 0.0]}
## Chance de quem sofreu não voltar.
const OUT := {"olho": 0.036, "baixa": 0.009, "grade": 0.0, "nuca": 0.006, "ilegal": 0.36, "cabeca": 0.05}

## Lesões: o que cada uma tira enquanto a luta segue (pontos no grau 1; o grau 2 dobra).
const HARM := {
	"mao": {"potencia": 8.0, "maos": 6.0},
	"tornozelo": {"chutes": 11.0, "movimentacao": 6.0, "velocidade": 2.0},
	"joelho": {"movimentacao": 9.0, "queda": 6.0, "def_queda": 5.0, "chutes": 7.0, "velocidade": 4.0},
	"costela": {"cardio": 8.0, "clinch": 4.0, "queda": 3.0},
	"nariz": {"cardio": 4.0, "defesa": 2.0},
	"ombro": {"queda": 6.0, "clinch": 6.0, "maos": 4.0, "finalizacao": 6.0},
}
const PART := {"mao": "a mão", "tornozelo": "o pé", "joelho": "o joelho", "costela": "a costela", "nariz": "o nariz", "ombro": "o ombro"}
const HURT_TEXT := {
	"mao": "{a} balança a mão depois do golpe. Pode ter quebrado.",
	"tornozelo": "O pé de {a} bateu no osso. A pisada mudou.",
	"joelho": "O joelho de {a} dobrou errado na queda.",
	"costela": "{a} cola o cotovelo na costela depois do golpe no corpo.",
	"nariz": "O nariz de {a} quebrou. Agora só respira pela boca.",
	"ombro": "{a} caiu em cima do ombro e segura o braço.",
}
const BREAK_TEXT := {
	"mao": "{a} mostra a mão para o árbitro. Não dá para continuar.",
	"tornozelo": "A perna de {a} cede no chute defendido! O árbitro entra na hora.",
	"joelho": "O joelho de {a} não segura o corpo e o árbitro para a luta!",
	"costela": "{a} não consegue respirar com a costela quebrada. Acabou.",
	"nariz": "O médico olha o nariz de {a} e não deixa seguir.",
	"ombro": "O ombro de {a} saiu do lugar! O árbitro interrompe.",
}

var rng := RandomNumberGenerator.new()
## Lesões de cada lado: [{key, sev, r, t, seen (o rival já percebeu)}].
var hurts: Array = [[], []]
## Faltas de cada lado, por tipo, e a ata: [round, segundo, lado, tipo, ponto (0/1/2)].
var fouls: Array = [{}, {}]
var ledger: Array = []
## Pontos a descontar na papeleta do round que está correndo e no total da luta.
var points := [0, 0]
var lost := [0, 0]
## Olho atingido: tira leitura até passar (1 na hora, some em um round).
var blur := [0.0, 0.0]
## Ordem do córner na cabeça: atributo somado por um tempo curto ou até o fim do round.
var lift: Array = [{}, {}]
var lift_until := [0.0, 0.0]
## A conversa do intervalo, guardada por baixo de uma ordem curta: ela volta quando a ordem acaba.
var under: Array = [{}, {}]
## Soma pronta para o motor (`FightEngine._at`): o que a lesão, o olho e o córner mudam agora.
var adj: Array = [{}, {}]
var active := [false, false]
var _due: Array = []


func setup(seed_value: int) -> void:
	rng.seed = seed_value


## Refaz a soma de um lado. Só é chamada quando algo muda, nunca por golpe.
func rebuild(i: int) -> void:
	var out := {}
	for h: Dictionary in hurts[i]:
		var harm: Dictionary = HARM[String(h.key)]
		for k: String in harm:
			out[k] = float(out.get(k, 0.0)) - float(harm[k]) * (0.55 + 0.45 * float(h.sev))
	if float(blur[i]) > 0.02:
		out["defesa"] = float(out.get("defesa", 0.0)) - 9.0 * float(blur[i])
		out["maos"] = float(out.get("maos", 0.0)) - 4.0 * float(blur[i])
	var up: Dictionary = lift[i]
	for k: String in up:
		out[k] = float(out.get(k, 0.0)) + float(up[k])
	adj[i] = out
	active[i] = not out.is_empty()


func has(i: int, key: String) -> bool:
	for h: Dictionary in hurts[i]:
		if String(h.key) == key:
			return true
	return false


# --- Faltas -------------------------------------------------------------------------------

## Mão mais solta no cumprimento da regra: quem é esquentado ou afobado comete mais.
func _dirt(e: Variant, i: int) -> float:
	var p: Dictionary = e.pers[i]
	return clampf(0.75 + 0.6 * (float(p.get("boldness", 0.5)) - float(p.get("composure", 0.5))) + 0.35 * float(e.grudge), 0.45, 1.6)


## Um golpe em pé acabou de sair. `landed` diz se tocou o alvo que queria.
func on_strike(e: Variant, att: int, zone: String, hands: bool, landed: bool) -> void:
	if not _due.is_empty():
		return
	if hands:
		# A mão aberta que mede a distância fica perto do rosto quando o golpe não entra.
		if not landed and zone == "head":
			var reach := clampf(float(e._span_edge) * (1.0 if att == 0 else -1.0), -1.0, 1.0)
			if rng.randf() < float(e._cal(EYE_SIM, EYE_P)) * _dirt(e, att) * (1.0 + 0.35 * reach):
				_due = [att, "olho"]
	elif zone != "head" and rng.randf() < LOW_P * _dirt(e, att) * (1.35 if zone == "legs" else 0.7):
		_due = [att, "baixa"]


## Queda defendida ou disputada na grade: o reflexo de segurar a tela.
func on_fence(e: Variant, defender: int) -> void:
	if _due.is_empty() and rng.randf() < FENCE_P * _dirt(e, defender):
		_due = [defender, "grade"]


func on_ground_strike(e: Variant, tp: int, gpos: String, kind: String) -> void:
	if not _due.is_empty():
		return
	if gpos == "costas" and rng.randf() < NAPE_P * _dirt(e, tp):
		_due = [tp, "nuca"]
	elif kind == "joelhada" and not bool(e.rules.get("ground_knees", false)) and rng.randf() < ILLEGAL_P * _dirt(e, tp):
		_due = [tp, "ilegal"]


## Os dois entram juntos: a cabeça encontra antes da mão.
func on_clash(e: Variant, i: int) -> void:
	if _due.is_empty() and rng.randf() < CLASH_P:
		_due = [i, "cabeca"]


func pending() -> bool:
	return not _due.is_empty()


## O árbitro resolve a falta no fim da troca, com a luta parada.
func referee(e: Variant) -> void:
	var off := int(_due[0])
	var kind := String(_due[1])
	_due = []
	if e.finished:
		return
	var vic := 1 - off
	var times := int((fouls[off] as Dictionary).get(kind, 0))
	fouls[off][kind] = times + 1
	var strict := clampf(float(e.ref_stop), 0.75, 1.3)
	var row: Array = POINT[kind]
	var taken := 0
	if rng.randf() < float(row[0 if times == 0 else 1]) * strict:
		# Falta com intenção e lesão custa dois pontos; a outra, um.
		taken = 2 if kind == "ilegal" and rng.randf() < 0.3 else 1
	var stopped := kind in ["olho", "baixa", "ilegal", "cabeca"]
	var secs := 0
	if stopped:
		secs = clampi(roundi({"olho": 45.0, "baixa": 75.0, "ilegal": 70.0, "cabeca": 40.0}[kind] * rng.randf_range(0.5, 1.9)), 15, 300)
		e.pos = "solto"
		e.dist = 1
		e.space = 0.0
		e.top = -1
		e.gpos = ""
		e.cage = false
		e.tie_owner = -1
		if e.control_side >= 0:
			# Nenhuma raspagem ou chave pendente sobrevive ao reinício em pé.
			e._submission = null
			e._pilot.reset_position(e)
		# Os dois respiram enquanto o relógio está parado.
		for i in 2:
			e.s[i].st = minf(1.0, float(e.s[i].st) + (1.0 - float(e.s[i].st)) * 0.18 * float(secs) / 100.0)
			e.s[i].effort = 0.0
			e.s[i].flurry = 0.0
	ledger.append([e.round_no, roundi(e.t), off, kind, taken])
	var out_p := float(OUT[kind])
	# Quem tem coração aguenta mais; quem está por baixo na luta também não corre para voltar.
	out_p *= clampf(1.5 - float(e._at(vic, "coracao")) / 120.0, 0.6, 1.4)
	var gone := out_p > 0.0 and rng.randf() < out_p
	e._beat("falta", off, {"k": kind, "pts": taken, "secs": secs, "out": gone})
	var a: String = e.f[off].short_name()
	var b: String = e.f[vic].short_name()
	e._log(off, "forte", String(FOULS[kind][1]).format({"a": a, "b": b}))
	match kind:
		"olho":
			blur[vic] = 1.0
			rebuild(vic)
		"baixa":
			e.s[vic].winded = minf(1.0, float(e.s[vic].winded) + 0.35)
			e.s[vic].st = maxf(0.05, float(e.s[vic].st) - 0.05)
		"ilegal":
			e.s[vic].rock = minf(0.7, float(e.s[vic].rock) + 0.3)
			e.s[vic].head = float(e.s[vic].head) + 0.25
		"cabeca":
			var side := vic if rng.randf() < 0.5 else off
			# O corte fica no lugar da pancada, como o de um golpe: sangra, reabre e o córner trata.
			e._bleeding(side, 1.0, "cabecada", rng.randf_range(0.15, 0.6))
	if gone:
		_stop(e, off, kind)
		return
	if taken > 0:
		points[off] += taken
		lost[off] += taken
		e._log(off, "forte", ("O árbitro tira %d pontos de %s!" if taken > 1 else "O árbitro tira %d ponto de %s!") % [taken, a])
	elif kind == "grade" and times > 0:
		e._log(off, "info", "Segundo aviso para %s. Na próxima é ponto." % a)
	if stopped and e.narrate:
		e._log(vic, "info", ("%s usou %s de recuperação. Volta a luta!" % [b, Fmt.clock(float(secs))]))


## Quem sofreu não volta. Falta com intenção desclassifica; a acidental anula a luta ou, com a
## luta já na segunda metade, vai para as papeletas (Regras Unificadas da ABC).
func _stop(e: Variant, off: int, kind: String) -> void:
	var vic := 1 - off
	var b: String = e.f[vic].short_name()
	var why := String(FOULS[kind][0])
	if (kind == "ilegal" and rng.randf() < 0.62) or (kind != "cabeca" and int(fouls[off].get(kind, 0)) > 2):
		e._finish(vic, "DEC", "desclassificação")
		e.result["foul"] = kind
		e._log(vic, "fim", "%s não pode continuar e o árbitro desclassifica %s!" % [b, e.f[off].short_name()])
		return
	var done: int = e.round_no - 1
	# O torneio precisa de um classificado: a papeleta decide em qualquer round.
	if done < (int(e.rounds) + 1) / 2 and not e._must_decide():
		e._finish(-1, "SR", "sem resultado (%s)" % why)
		e._log(-1, "fim", "%s não consegue voltar. A luta termina sem resultado." % b)
		return
	e.technical_decision()
	e._log(-1, "fim", "%s não consegue voltar. A decisão vai para as papeletas." % b)


# --- Lesões -------------------------------------------------------------------------------

## Um golpe de força encontrou osso (cabeça ou guarda): a mão de quem bateu paga.
func on_punch_impact(e: Variant, att: int, power: float, blocked: bool) -> void:
	if power > 0.62 and rng.randf() < 0.0011 * power * (0.6 if blocked else 1.0) * (0.75 + float(e._at(att, "potencia")) / 200.0):
		hurt(e, att, "mao")


func on_checked_kick(e: Variant, att: int, power: float) -> void:
	if rng.randf() < 0.0085 * power:
		hurt(e, att, "tornozelo", 0.05)


func on_body(e: Variant, d: int, dmg: float) -> void:
	if dmg > 0.8 and rng.randf() < 0.0045 * dmg:
		hurt(e, d, "costela", 0.02)


func on_head(e: Variant, d: int, dmg: float) -> void:
	if dmg > 0.85 and rng.randf() < 0.0058 * dmg:
		hurt(e, d, "nariz", 0.015)


func on_takedown(e: Variant, i: int, o: int) -> void:
	if rng.randf() < 0.0031:
		hurt(e, o, "joelho", 0.15)
	elif rng.randf() < 0.0016:
		hurt(e, o if rng.randf() < 0.7 else i, "ombro", 0.12)


## `break_p`: chance de acabar ali mesmo.
func hurt(e: Variant, i: int, key: String, break_p: float = 0.01) -> void:
	if e.finished or has(i, key):
		return
	var sev := 2 if rng.randf() < 0.28 else 1
	(hurts[i] as Array).append({"key": key, "sev": sev, "r": e.round_no, "t": roundi(e.t), "seen": false})
	rebuild(i)
	var name: String = e.f[i].short_name()
	e._beat("lesao", i, {"k": key, "sev": sev})
	if rng.randf() < break_p:
		hurts[i][-1]["sev"] = 3
		e._finish(1 - i, "TKO", "interrupção médica (lesão)")
		e.result["hurt"] = key
		e._log(i, "fim", String(BREAK_TEXT[key]).format({"a": name}))
		return
	e._log(i, "forte", String(HURT_TEXT[key]).format({"a": name}))


# --- Relógio ------------------------------------------------------------------------------

## Passa o tempo: o olho volta, a ordem do córner esfria e o rival atento percebe a lesão.
func tick(e: Variant, dt: float) -> void:
	for i in 2:
		var changed := false
		if float(blur[i]) > 0.0:
			blur[i] = maxf(0.0, float(blur[i]) - dt / 260.0)
			changed = true
		if not (lift[i] as Dictionary).is_empty() and e.t >= float(lift_until[i]):
			lift[i] = under[i]
			under[i] = {}
			lift_until[i] = FightEngine.ROUND_S
			changed = true
		if changed:
			rebuild(i)


## Intervalo: o olho limpa quase todo e a ordem do round acaba.
func rest() -> void:
	for i in 2:
		blur[i] = float(blur[i]) * 0.3
		lift[i] = {}
		under[i] = {}
		rebuild(i)
	for i in 2:
		for h: Dictionary in hurts[1 - i]:
			# Um minuto olhando para o outro canto: o que era suspeita vira plano.
			h.seen = true


## Soma da ordem do córner por `secs` segundos deste round (o fim do round apaga). O que foi dito no
## intervalo continua valendo junto; outra ordem curta toma o lugar da anterior.
func push(e: Variant, i: int, add: Dictionary, secs: float) -> void:
	if (under[i] as Dictionary).is_empty() and float(lift_until[i]) >= FightEngine.ROUND_S:
		under[i] = lift[i]
	var out: Dictionary = (under[i] as Dictionary).duplicate()
	for k: String in add:
		out[k] = float(out.get(k, 0.0)) + float(add[k])
	lift[i] = out
	lift_until[i] = e.t + secs
	rebuild(i)


## Ata curta para o resultado da luta: faltas marcadas e lesões dos dois lados.
func pack() -> Dictionary:
	var out := {}
	if not ledger.is_empty():
		out["fouls"] = ledger.duplicate(true)
	if not (hurts[0] as Array).is_empty() or not (hurts[1] as Array).is_empty():
		out["hurts"] = hurts.map(func(l: Array) -> Array: return l.map(func(h: Dictionary) -> Array: return [h.key, h.sev, h.r, h.t]))
	return out
