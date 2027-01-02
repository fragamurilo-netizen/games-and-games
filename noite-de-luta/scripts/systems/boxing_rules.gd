extends RefCounted
## O ringue dentro da luta jogada: só mãos, clinch que o juiz separa, queda com contagem e estatística de soco. Os passos,
## o contato, a esquiva e o ritmo continuam sendo os do motor. Só nasce com `rules.boxing`; sem isso ninguém lê nada daqui.
##
## O castigo se junta no rosto e nas costelas, a mão certa balança, a seguinte derruba e quem cai precisa achar as pernas
## antes do dez. Nenhum golpe especial, nenhum medidor de poder: o que muda a luta é tempo, distância, fôlego e estrago.
##
## As contas de dano, corte, inchaço e queda usam a mesma régua de `BoxingMatch`, para um round jogado e um simulado caberem
## na mesma luta.

const Striking := preload("res://scripts/systems/direct_striking.gd")

const STEP := 1.0 / 30.0
const MOVES := ["esquiva", "trocar_base", "passo", "arrancada", "provocar", "empurrar", "clinch", "soltar", "finta", "guarda", "guarda_baixa"]
## Mão aberta, giro e salto são falta ou coisa de outro esporte.
const BARRED := ["backfist", "superman", "palmada", "cruzado_salto"]
## O que cabe com um braço preso.
const INSIDE := ["soco_curto", "gancho_costela", "uppercut_curto", "soltar"]

## A luva espalha o choque: quanto da força do motor vira impulso na régua do boxe.
const GLOVE := 1.40
## Quem está de mãos prontas e parado ainda apara com a luva grande. Mãos baixas ou ocupadas, não.
const COVER := 0.03
const OPEN := 0.17
## O mesmo para o rival em pé. A cabeça dele já tira do caminho parte do que as luvas paravam.
const RIVAL := -0.02
## Altura natural das mãos, de 0 (cotovelos na costela) a 1 (luvas na testa).
const HANDS := 0.62
## Fôlego: um round de 55 socos com defesa e pernas cobra perto de um quinto do tanque, o de 100, um terço.
const TANK := Vector3(0.06, 0.36, 0.17)
## Abalo que passa por segundo. A cabeça do boxeador clareia depressa, e é por isso que o outro vai buscar.
const CLEAR := 0.045
## Onde eles medem, na régua da distância. Sem perna nem queda para temer, o boxe mora mais perto.
const STAND := [-0.85, -0.30, 0.50]
## Séries: as mesmas famílias da luta simulada, com a distância de onde partem.
const BOOK := [
	{"s": ["jab"], "at": 0, "w": 2.0}, {"s": ["jab_passo"], "at": 0, "w": 1.3}, {"s": ["jab", "jab_passo"], "at": 0, "w": 1.5},
	{"s": ["jab_passo", "direto"], "at": 0, "w": 1.8}, {"s": ["jab", "jab_passo", "direto"], "at": 0, "w": 1.3}, {"s": ["jab_finta", "direto_passo"], "at": 0, "w": 0.7},
	{"s": ["jab_passo", "direto", "gancho"], "at": 0, "w": 1.2}, {"s": ["jab_corpo_passo", "direto_passo", "gancho_longo"], "at": 0, "w": 0.8},
	{"s": ["jab_angulo", "direto_cruzado", "gancho_pivo"], "at": 0, "w": 0.6}, {"s": ["jab_corpo_passo", "overhand"], "at": 0, "w": 0.6}, {"s": ["jab_corpo_passo"], "at": 0, "w": 0.8},
	{"s": ["jab", "direto"], "at": 1, "w": 1.9}, {"s": ["jab", "jab", "direto"], "at": 1, "w": 1.2}, {"s": ["jab", "direto", "gancho"], "at": 1, "w": 1.6},
	{"s": ["jab", "direto", "gancho", "direto"], "at": 1, "w": 1.0}, {"s": ["jab"], "at": 1, "w": 1.1}, {"s": ["direto", "gancho"], "at": 1, "w": 1.0},
	{"s": ["gancho", "direto"], "at": 1, "w": 0.9}, {"s": ["jab", "gancho"], "at": 1, "w": 0.8}, {"s": ["jab", "direto_corpo"], "at": 1, "w": 1.0},
	{"s": ["jab", "direto_corpo", "gancho"], "at": 1, "w": 1.0}, {"s": ["jab", "direto", "gancho_figado"], "at": 1, "w": 1.1}, {"s": ["jab_plexo", "direto", "gancho_figado", "uppercut"], "at": 1, "w": 0.7},
	{"s": ["jab", "uppercut", "gancho_figado", "direto"], "at": 1, "w": 0.7}, {"s": ["jab_vertical", "direto_alto", "gancho_figado"], "at": 1, "w": 0.6},
	{"s": ["direto", "gancho_retorno", "direto_cruzado"], "at": 1, "w": 0.7}, {"s": ["overhand", "gancho"], "at": 1, "w": 0.5},
	{"s": ["gancho_figado", "gancho"], "at": 2, "w": 1.3}, {"s": ["gancho_figado", "uppercut", "gancho"], "at": 2, "w": 1.1}, {"s": ["gancho_costela", "gancho"], "at": 2, "w": 1.1},
	{"s": ["uppercut_curto", "gancho_tras"], "at": 2, "w": 1.0}, {"s": ["gancho", "uppercut_curto", "gancho_pivo"], "at": 2, "w": 0.9}, {"s": ["gancho_costela", "uppercut_frente", "direto"], "at": 2, "w": 0.8},
	{"s": ["soco_curto", "soco_curto", "gancho_figado"], "at": 2, "w": 0.7}, {"s": ["gancho_pa", "gancho_interno"], "at": 2, "w": 0.6}, {"s": ["uppercut", "gancho", "gancho_costela"], "at": 2, "w": 0.8},
]
## O que espera quem vem andando sem nada na frente.
const MEET := [["jab", "jab", 1.0], ["direto", "reta", 0.9], ["jab_recuo", "jab", 0.6], ["gancho", "gancho", 0.7], ["uppercut", "gancho", 0.35]]
## Socos por minuto, pressão, espera, parte no corpo, faro de quem viu o outro balançar e vontade de amarrar.
const STYLE := {
	"equilibrado": {"volume": 22.0, "pressao": 0.05, "contra": 0.35, "corpo": 0.24, "faro": 0.60, "clinch": 1.0},
	"pressao": {"volume": 27.0, "pressao": 0.85, "contra": 0.15, "corpo": 0.28, "faro": 0.90, "clinch": 0.5},
	"distancia": {"volume": 21.0, "pressao": -0.45, "contra": 0.45, "corpo": 0.13, "faro": 0.42, "clinch": 1.3},
	"contra": {"volume": 16.0, "pressao": -0.25, "contra": 0.95, "corpo": 0.20, "faro": 0.58, "clinch": 0.8},
	"corpo": {"volume": 25.0, "pressao": 0.55, "contra": 0.25, "corpo": 0.46, "faro": 0.72, "clinch": 0.7},
	"clinch": {"volume": 13.0, "pressao": 0.10, "contra": 0.40, "corpo": 0.24, "faro": 0.40, "clinch": 3.2},
}
const TASTE := {
	"equilibrado": {"jab": 1.1, "reta": 1.0, "gancho": 1.0, "corpo": 1.0, "entra": 0.3},
	"pressao": {"jab": 0.8, "reta": 1.0, "gancho": 1.5, "corpo": 1.5, "entra": 0.6},
	"distancia": {"jab": 2.1, "reta": 1.3, "gancho": 0.5, "corpo": 0.5, "entra": 0.2},
	"contra": {"jab": 1.1, "reta": 1.4, "gancho": 1.1, "corpo": 0.7, "entra": 0.2},
	"corpo": {"jab": 0.8, "reta": 0.8, "gancho": 1.2, "corpo": 2.7, "entra": 0.4},
	"clinch": {"jab": 1.3, "reta": 0.8, "gancho": 0.8, "corpo": 1.2, "entra": 0.2},
}
## distância, postura, ritmo, combinações, alvo, contragolpe: o mesmo plano que o córner do MMA usa.
const PLAN := {
	"equilibrado": [1, 1, 1, 1, 0, 0], "pressao": [2, 2, 2, 2, 0, 0], "distancia": [0, 1, 1, 1, 0, 0], "contra": [1, 0, 0, 1, 0, 1],
	"corpo": [2, 2, 1, 1, 2, 0], "clinch": [2, 0, 0, 0, 0, 0],
}
const PACE := {"medido": 0.80, "regular": 1.0, "forte": 1.24}
## Chaves da estatística de `BoxingMatch.Boxer.new_stats` e de `BoxingRing.DETAILS`.
const TALLY := ["thrown", "landed", "body", "kd", "jabs", "jab_landed", "counters", "clean", "blocked", "body_thrown", "clinches", "pressure", "deductions", "warnings",
	"jab_att", "jab_hit", "power_att", "power_hit", "body_att", "counter_att", "counter_hit", "lead_hit", "parry", "slip", "block", "ropes", "pivots", "traps", "feints", "bait", "rush"]

## 0 separa cedo, 1 regular, 2 deixa brigar por dentro.
var strict := 1
## Round de 1 ou 2 minutos com o resultado de um de 3: cada soco pesa e cansa na mesma proporção.
var gain := 1.0
var style: Array[String] = ["equilibrado", "equilibrado"]
var pace: Array[String] = ["regular", "regular"]
var stats: Array[Dictionary] = [{}, {}]
## Quedas de cada um na luta inteira e neste round.
var downs: Array[int] = [0, 0]
var fallen: Array[int] = [0, 0]
## Amarrações que o juiz contou neste round e quem já foi advertido na luta.
var held: Array[int] = [0, 0]
## Altura das mãos de cada um. Quem apanha em cima sobe a guarda e descobre a costela; quem apanha no corpo baixa os
## cotovelos e descobre o queixo. É o investimento de todo boxeador, e o que dá motivo para misturar os alvos.
var hands: Array[float] = [HANDS, HANDS]
var warned: Array[bool] = [false, false]
## A contagem em curso. Vazia quando a luta corre. `side` é quem caiu, `t` os segundos desde a queda.
var count := {}
## Último aviso do juiz para quem joga: "", "solta", "advertencia", "ponto", "responda".
var call := ""
var call_at := -9.0
## Com quem o juiz fala, ou -1 quando é com os dois.
var call_to := -1
var _tied := 0.0
var _part_at := 2.0
var _ropes: Array[float] = [0.0, 0.0]
var _cornered: Array[float] = [0.0, 0.0]
var _axis := 0.0
var _fuel: Array[float] = [1.0, 1.0]


func setup(e: FightEngine, rules: Dictionary) -> void:
	strict = clampi(int(rules.get("strict", 1)), 0, 2)
	gain = clampf(float(rules.get("gain", 1.0)), 0.5, 4.0)
	var styles: Array = rules.get("styles", [])
	var paces: Array = rules.get("paces", [])
	var before: Array = rules.get("downs", [0, 0])
	var told: Array = rules.get("warned", [false, false])
	for i in 2:
		var own := String(styles[i]) if i < styles.size() else String(e.f[i].look.get("bx_style", _style_of(e, i)))
		style[i] = own if STYLE.has(own) else "equilibrado"
		pace[i] = String(paces[i]) if i < paces.size() and PACE.has(paces[i]) else "regular"
		downs[i] = int(before[i])
		warned[i] = bool(told[i])
		e.plans[i] = plan(i)
	open()


## As ordens do canto para o round que começou e o que o juiz já contou na luta.
func brief(e: FightEngine, styles: Array, paces: Array, fell: Array, told: Array) -> void:
	for i in 2:
		style[i] = String(styles[i]) if STYLE.has(styles[i]) else "equilibrado"
		pace[i] = String(paces[i]) if PACE.has(paces[i]) else "regular"
		downs[i] = int(fell[i])
		warned[i] = bool(told[i])
		e.plans[i] = plan(i)
		_fuel[i] = float(e.s[i].st)


## Quem vem do MMA para um treino de boxe leva o jeito dele.
func _style_of(e: FightEngine, i: int) -> String:
	return {"pressao": "pressao", "brigador": "pressao", "contragolpe": "contra", "distancia": "distancia", "nocauteador": "contra", "grade": "corpo"}.get(Archetype.of(e.f[i]), "equilibrado")


func plan(i: int) -> Dictionary:
	var p: Array = PLAN[style[i]]
	var tempo := clampi(int(p[2]) + (1 if pace[i] == "forte" else (-1 if pace[i] == "medido" else 0)), 0, 2)
	return {"distancia": p[0], "postura": p[1], "ritmo": tempo, "combinacoes": p[3], "alvo": p[4], "jogo": 0, "por_cima": 0, "por_baixo": 0, "contra": p[5], "base": 0}


## Começa um round.
func open() -> void:
	count = {}
	fallen = [0, 0]
	held = [0, 0]
	hands = [HANDS, HANDS]
	_tied = 0.0
	_ropes = [0.0, 0.0]
	_cornered = [0.0, 0.0]
	call = ""
	for i in 2:
		stats[i] = {"power": 0.0, "gas_cost": 0}
		for key: String in TALLY:
			stats[i][key] = 0


# --- O que vale ---------------------------------------------------------------------------

static func hand(command: String) -> bool:
	var kind := Striking.family(command)
	return FightEngine.STRIKES.has(kind) and FightEngine.STRIKES[kind].skill == "maos" and not kind in BARRED


static func legal(command: String) -> bool:
	return command in MOVES or hand(command)


## O rival pensou em algo que não existe aqui: fica com a mão que faz o mesmo papel.
func clean(e: FightEngine, i: int, a: String) -> String:
	if a.is_empty() or legal(a):
		return a
	match a:
		"finta_queda":
			return "finta"
		"queda", "agarrar", "trip", "corpo", "dominar", "nuca", "esgrima":
			if float(e.s[i].rock) > 0.15 and e.dist > 0:
				return "clinch"
			return "jab_corpo_passo" if e.dist < 2 else "gancho_costela"
		"superman", "cruzado_salto", "backfist":
			return "overhand_passo" if e.dist < 2 else "overhand_curto"
	var zone := String(FightEngine.STRIKES[Striking.family(a)].zone) if FightEngine.STRIKES.has(Striking.family(a)) else "head"
	if e.dist == 2:
		return "gancho_costela" if zone != "head" else "uppercut_curto"
	return "jab_passo" if zone == "head" else ("jab_corpo_passo" if e.dist == 0 else "direto_corpo")


# --- O rival ------------------------------------------------------------------------------

## O jeito do atleta (temperamento, começo e fim de luta) com o volume e os hábitos do estilo dele no ringue.
func conduct(i: int, own: Dictionary) -> Dictionary:
	var c := own.duplicate(true)
	var s: Dictionary = STYLE[style[i]]
	# Na régua do ritmo 8,3 é o atleta médio do UFC, que no controle solta perto de 18 por minuto.
	c["volume"] = 8.3 * pow(float(s.volume) * float(PACE[pace[i]]) / 18.0, 1.25)
	for key: String in ["pressao", "contra", "corpo"]:
		c[key] = s[key]
	c["faro"] = lerpf(float(own.get("faro", 0.5)), float(s.faro), 0.6)
	c["clinch"] = 0.08 * float(s.clinch)
	c["quedas"] = 0.0
	c["perna"] = 0.0
	return c


## Agarrões por segundo. No boxe ele amarra por dentro, cansado ou machucado; o juiz separa.
func want_hold(e: FightEngine, i: int) -> float:
	var me: Dictionary = e.s[i]
	var tired := 1.0 - float(me.st) + 0.8 * float(me.winded) + 1.4 * float(me.rock)
	return float(STYLE[style[i]].clinch) * (0.45 + 1.5 * tired) / 180.0 * (0.55 + 0.45 * strict)


## Preso ou prendendo: quem amarrou descansa, quem está preso bate por dentro ou sai.
func tied(e: FightEngine, i: int) -> String:
	var hurt := float(e.s[i].rock) > 0.20 or float(e.s[i].st) < 0.30
	if e.tie_owner == i:
		if hurt or e.rng.randf() > 0.25 + 0.30 * float(STYLE[style[i]].faro):
			return ""
		return "gancho_costela" if e.rng.randf() < 0.7 else "soco_curto"
	var roll := e.rng.randf()
	if roll < 0.20 + (0.25 if hurt else 0.0):
		return "soltar"
	if roll < 0.55 + 0.35 * float(STYLE[style[i]].pressao):
		return ["gancho_costela", "gancho_costela", "uppercut_curto", "soco_curto"][e.rng.randi_range(0, 3)]
	return ""


# --- Contato ------------------------------------------------------------------------------

func chin(e: FightEngine, i: int) -> float:
	return (e._at(i, "queixo") - 65.0) / 50.0


## O estrago somado, na régua da luta simulada: rosto, corpo e corte.
func damage(e: FightEngine, i: int) -> float:
	var st: Dictionary = e.s[i]
	return clampf(float(st.head) / 2.5 + float(st.body) * 0.38 + float(st.cut) * 0.15, 0.0, 1.0)


## De costas para as cordas a saída acabou. 0 no meio do ringue, 1 encostado.
func ropes(e: FightEngine, i: int) -> float:
	if e._pilot == null:
		return 0.0
	return 1.0 - smoothstep(0.30, 0.95, float(e._pilot._step.fence_gap[i]))


func accuracy(e: FightEngine, i: int, _kind: String, zone: String) -> float:
	var d := 1 - i
	var delta := COVER
	if d == e.control_side:
		# O corpo de quem joga só se defende do que o dedo pediu. Com a cabeça fora do eixo as mãos desceram junto.
		delta = -COVER
		if e.pos == "solto":
			delta = OPEN if e.direct_guard.is_empty() else (0.75 * OPEN if e.direct_guard == "esquiva" else -COVER)
	elif e.pos == "solto":
		delta = RIVAL
		# A mão dele que saiu e ainda não voltou é a brecha: depois do golpe, e mais ainda se passou no vazio.
		delta += 0.16 * smoothstep(0.06, 0.34, float(e._pilot._cool[d])) + (0.05 if not e._pilot._flight.is_empty() else 0.0)
		delta += lerpf(-0.10, 0.15, hands[d]) if zone == "body" else lerpf(0.15, -0.05, hands[d])
	if not e._met.is_empty():
		# O soco achou a cabeça: no caminho dela, parada fora do eixo ou caindo para a frente atrás do próprio erro.
		delta += float(e._met.odds) + 0.10 * e._pilot._heads.over[d]
	# Encostado nas cordas sobra a guarda: o tronco não tem para onde ir.
	delta += 0.06 * ropes(e, d) * (1.0 if zone == "body" else 0.7)
	if e.pos == "clinch":
		# Por dentro o braço solto acha a costela. Quem segura tem uma mão só.
		delta += (0.14 if zone == "body" else -0.04) + (0.05 if e.tie_owner == d else -0.05)
	return delta


## Um soco resolvido entra na estatística, inclusive o que parou na guarda ou passou no vazio.
func tally(e: FightEngine, att: int, kind: String, zone: String, landed: bool, defense: String, counter: bool, impulse := 0.0, quality := 0.0) -> void:
	var a: Dictionary = stats[att]
	var d: Dictionary = stats[1 - att]
	var jab := kind.begins_with("jab")
	var body := zone == "body"
	a.thrown += 1
	a.jabs += int(jab)
	a.body_thrown += int(body)
	a.counter_att += int(counter)
	hands[1 - att] = lerpf(hands[1 - att], 0.0 if body else 1.0, (0.24 if landed else 0.13) * (1.0 if body else 0.55))
	if landed:
		a.landed += 1
		a.body += int(body)
		a.jab_landed += int(jab)
		a.clean += int(quality > 0.74)
		a.counters += int(counter)
		a.power += impulse
		a.lead_hit += int(e._combo_i <= 0)
	else:
		match defense:
			"parry":
				d.parry += 1
				a.blocked += 1
			"block", "cover":
				d.block += 1
				a.blocked += 1
			_: d.slip += 1
	a.jab_att = a.jabs
	a.jab_hit = a.jab_landed
	a.body_att = a.body_thrown
	a.power_att = a.thrown - a.jabs
	a.power_hit = a.landed - a.jab_landed
	a.counter_hit = a.counters


## A luva chegou. Marca o rosto ou tira o ar, e diz se as pernas aguentaram.
func land(e: FightEngine, att: int, kind: String, zone: String, dmg: float, quality: float, counter: bool) -> void:
	var d := 1 - att
	var foe: Dictionary = e.s[d]
	var body := zone == "body"
	var impulse := dmg * GLOVE
	var hit := impulse * gain
	tally(e, att, kind, zone, true, "", counter, impulse, quality)
	if body:
		if d == e.control_side and e._pilot != null:
			e._pilot.straighten()
		foe.winded = minf(1.0, float(foe.winded) + FightDamage.breath_loss(kind, impulse, quality))
		foe.body = minf(1.0, float(foe.body) + 0.021 * hit)
		foe.st = maxf(0.05, float(foe.st) - 0.011 * hit)
		foe.effort = minf(1.0, float(foe.effort) + 0.17 * impulse)
		if e.hurt != null:
			e.hurt.low(e, att, zone, kind, impulse, quality)
	elif e.hurt != null:
		foe.head = minf(2.5, float(foe.head) + hit * 0.0117 * 2.5 * (1.0 - 0.17 * chin(e, d)))
		e.hurt.head(e, att, kind, impulse, quality, false)
	else:
		var site := FightDamage.location(kind, e._heads(att))
		foe.head = minf(2.5, float(foe.head) + hit * 0.0117 * 2.5 * (1.0 - 0.17 * chin(e, d)))
		FightDamage.contusion(foe, site, hit * 0.35, quality)
		if site < 2:
			foe.swell = float(foe.swell) + hit * 0.0101
			foe.edema = float(foe.edema) + hit * 0.0139
		var gash := 0.0
		if quality > 0.52 and e.rng.randf() < (0.015 * impulse + float(foe.cut) * 0.033) * gain:
			gash = minf(1.0 - float(foe.cut), 0.27 * impulse + 0.09)
		if gash > 0.0 or float(foe.sites[site]) > 0.0:
			foe.cut = float(foe.cut) + gash
			foe.bleed = FightDamage.reopen(foe.sites, foe.flows, site, impulse * 0.64, gash)
			foe.source = foe.flows.find(foe.flows.max())
			foe.peak = maxf(float(foe.peak), float(foe.bleed))
	if e.narrate or e.reel != null:
		var data := {"k": kind, "z": zone, "hit": true, "dmg": impulse, "quality": quality, "ctr": counter}
		e._ducked(data)
		e._beat("golpe", att, data)
	if e.hurt != null:
		e.hurt.tell(e, att)
	_shake(e, att, kind, body, impulse, counter)


## Uma mão sozinha marca. Duas ou três no mesmo fôlego, a que pega no meio do gesto do outro ou a que encontra um queixo já
## gasto é que balançam. Balançado, a próxima boa derruba.
func _shake(e: FightEngine, att: int, kind: String, body: bool, impulse: float, counter: bool) -> void:
	var d := 1 - att
	var foe: Dictionary = e.s[d]
	var worn := damage(e, d)
	var rock := float(foe.rock)
	var recent := float(foe.shock)
	var jolt := impulse * (1.0 - 0.30 * chin(e, d)) * (1.0 + 0.55 * worn) * (1.0 + 0.45 * rock) * (1.0 + 0.25 * float(e._unstable[d]))
	jolt *= 1.0 + 0.18 * (1.0 - float(foe.st)) + (0.10 if counter else 0.0)
	if body:
		jolt *= 0.50 + 0.85 * float(foe.body) + 0.35 * float(foe.winded) + (0.12 if kind in e.LIVER else 0.0)
	elif kind.begins_with("jab"):
		jolt *= 0.80
	foe.shock = minf(1.0, recent + impulse * (0.13 if body else 0.22))
	var strain := jolt + 0.54 * recent
	if strain > 0.95:
		e.round_stats.back()[att].hurt += 1
		e.s[att].total.hurt += 1
	if e.rng.randf() >= 0.76 * smoothstep(1.02, 1.85, strain):
		_stop_or_warn(e, att)
		return
	var falls := 0.0
	if rock >= 0.26:
		falls = clampf(0.16 + 0.70 * (strain - 1.15) + 0.24 * (1.0 - float(foe.st)), 0.08, 0.80)
	elif strain > 1.45:
		falls = clampf((strain - 1.45) * 0.95, 0.0, 0.65)
	if body:
		falls *= 0.75
	if e.rng.randf() < falls:
		_down(e, att, kind, body, strain)
		return
	foe.rock = minf(1.0, rock + 0.30 + 0.28 * clampf(strain - 1.0, 0.0, 1.0))
	if body:
		foe.winded = 1.0
	if e.narrate or e.reel != null:
		e._beat("balanca", att, {"k": kind, "z": "body" if body else "head"})
	_stop_or_warn(e, att)


## Balançado e sem responder: o juiz chega perto, avisa e, se nada volta, entra no meio. Uma guarda ou um soco zeram a conta.
func _stop_or_warn(e: FightEngine, att: int) -> void:
	var d := 1 - att
	var foe: Dictionary = e.s[d]
	var alone := int(foe.unans)
	if float(foe.rock) < 0.42 or alone < 3:
		return
	if d == e.control_side:
		_say(e, "responda", d)
	if alone < 5 - int(strict == 0):
		return
	var danger := smoothstep(0.35, 0.9, float(foe.shock))
	if e.rng.randf() < (float(foe.rock) - 0.28) * (0.40 + 0.06 * (1 - strict)) * (0.5 + danger):
		e._finish(att, "TKO", "nocaute técnico (socos)", {"ko": "em_pe"})


func _say(e: FightEngine, what: String, to := -1) -> void:
	call = what
	call_at = e.t
	call_to = to


# --- Clinch -------------------------------------------------------------------------------

## Abraçar quem está perto. De longe ou contra quem viu, a tentativa falha e deixa o outro com a iniciativa.
func grab(e: FightEngine, i: int) -> bool:
	var d := 1 - i
	e._spend(i, 0.004)
	var near := smoothstep(0.45, 1.40, e.direct_range)
	var edge := (0.6 * e._at(i, "clinch") + 0.4 * e._at(i, "forca") - 0.6 * e._at(d, "movimentacao") - 0.4 * e._at(d, "forca")) / 150.0
	var chance := 0.48 + 0.38 * near + edge + 0.16 * float(e.s[d].effort) + 0.14 * ropes(e, d)
	if e.rng.randf() >= clampf(chance, 0.25, 0.97):
		e._pilot._open(e, d, i, 0.30)
		e._beat("solta", d, {"push": true, "force": 0.34})
		return false
	e._enter_clinch(i)
	_tied = 0.0
	_part_at = e.rng.randf_range(1.41, 3.11) * (0.73 + 0.26 * strict)
	stats[i].clinches += 1
	e._beat("clinch", i, {"control": i, "grip": "bracos", "tie": 0.21})
	return true


## Peito com peito. Quem segura respira, o outro procura a costela, e o juiz conta até separar.
func clinch_tick(e: FightEngine, dt: float) -> void:
	_tied += dt
	var i := e.tie_owner
	if i < 0:
		return
	var me: Dictionary = e.s[i]
	me.rock = maxf(0.0, float(me.rock) - 0.055 * dt)
	me.st = minf(1.0, float(me.st) + 0.010 * dt)
	me.effort = maxf(0.0, float(me.effort) - 0.030 * dt)
	e.s[1 - i].effort = maxf(0.0, float(e.s[1 - i].effort) - 0.012 * dt)
	if _tied >= _part_at:
		part(e, i, true)


## Um dos dois abre: sai girando ou empurrando, e fica com o próximo lance.
func slip_out(e: FightEngine, i: int) -> bool:
	e._spend(i, 0.005)
	var o := 1 - i
	var edge := (e._at(i, "forca") + e._at(i, "movimentacao") - e._at(o, "forca") - e._at(o, "clinch")) / 260.0
	if i != e.tie_owner and e.rng.randf() >= clampf(0.55 + edge + 0.30 * float(e.s[o].effort) + 0.10 * _tied, 0.20, 0.95):
		return false
	part(e, i, false)
	return true


## `by_referee`: os dois voltam para a distância e recomeçam juntos. Amarração sem estar machucado entra na conta do juiz.
func part(e: FightEngine, i: int, by_referee: bool) -> void:
	var owner := e.tie_owner
	var release := {"exit": "giro" if e.rng.randf() < 0.39 else "quadro"}
	if by_referee:
		release["referee"] = true
		var word := _sanction(e, owner)
		if not word.is_empty():
			release["sanction"] = word
			release["offender"] = owner
			_say(e, "advertencia" if word == "warning" else "ponto", owner)
		else:
			_say(e, "solta")
	e.pos = "solto"
	e.dist = 0
	e.cage = false
	e._pilot.reset_position(e)
	e._pilot.distance = -0.85 if by_referee else 0.10
	e._pilot._shared = 0.72 if by_referee else 0.34
	e.space *= 0.81
	e._pilot._sync(e)
	if not by_referee:
		e._pilot._cool[1 - i] = maxf(float(e._pilot._cool[1 - i]), 0.50)
	e._pilot._decide[1 - e.control_side] = 0.5 if by_referee else 0.3
	e._beat("solta", 1 - owner if by_referee else i, release)


## Machucado ou sem ar, abraçar é defesa. De pernas inteiras, é travar a luta: o juiz avisa uma vez e depois tira ponto.
func _sanction(e: FightEngine, i: int) -> String:
	if float(e.s[i].rock) > 0.16 or float(e.s[i].winded) > 0.30 or float(e.s[i].st) < 0.24:
		return ""
	held[i] += 1
	var patience := 2 + strict
	if held[i] < patience or int(stats[i].deductions) > 0:
		return ""
	if not warned[i]:
		warned[i] = true
		stats[i].warnings += 1
		return "warning"
	if int(stats[i].warnings) == 0 or held[i] >= patience + 2:
		stats[i].deductions += 1
		return "point"
	return ""


# --- Queda e contagem ---------------------------------------------------------------------

## O juiz abre a contagem, canta um número por segundo e espera o oito mesmo de quem já está de pé.
const CALL := 0.65
const MANDATORY := 8
const LAST := 9
const WAVE := 0.43
const THREE := 3


func counting() -> bool:
	return not count.is_empty()


## O número que o juiz está cantando.
func number() -> int:
	# De pé, ele para no número em que o juiz manda seguir.
	return 0 if count.is_empty() else clampi(floori(float(count.t) - CALL) + 1, 0, int(count.rise) if int(count.rise) > 0 else 10)


func _down(e: FightEngine, att: int, kind: String, body: bool, strain: float) -> void:
	var d := 1 - att
	var foe: Dictionary = e.s[d]
	downs[d] += 1
	fallen[d] += 1
	stats[att].kd += 1
	foe.kd = int(foe.kd) + 1
	e.round_stats.back()[att].kd += 1
	e.s[att].total.kd += 1
	foe.shock = 1.0
	foe.rock = 1.0
	foe.unans = 0
	var where := "body" if body else "head"
	var state := e._support(d)
	var how := "corpo" if body else ("desaba" if float(foe.st) < 0.55 or state < 0.55 else ("cara" if e.mover == d and e.movement == "cortar" else "costas"))
	if fallen[d] >= THREE:
		if e.narrate or e.reel != null:
			e._beat("kd", att, {"k": kind, "z": where, "next_guard": "", "count": MANDATORY})
		e._finish(att, "TKO", "três quedas no round", {"ko": how, "k": kind, "z": where})
		return
	var recovery := (e._at(d, "coracao") - 65.0) / 50.0
	var force := maxf(0.0, strain - 1.0)
	var tired := 1.0 - float(foe.st)
	var hurt := clampf(0.20 + 0.45 * damage(e, d) + 0.26 * force + 0.13 * (downs[d] - 1) + 0.22 * tired - 0.22 * recovery - 0.14 * chin(e, d), 0.08, 1.0)
	count = {"side": d, "by": att, "t": 0.0, "hurt": hurt, "body": body, "up": 0.0, "lean": 0.0, "speed": 0.0, "stun": 0.0, "fell": 0, "rise": 0,
		"wait": 1.5 + 2.7 * hurt, "need": 2.3 + 2.9 * hurt, "phase": e.rng.randf_range(0.0, TAU), "stood": 0.0, "how": how, "k": kind, "z": where}
	if d != e.control_side:
		# O rival levanta ou não pela mesma conta da luta simulada, com a força e o estrago deste lance.
		var out := 0.10 + 0.20 * force + 0.24 * damage(e, d) + 0.085 * (downs[d] - 1) + 0.19 * tired - 0.13 * recovery - 0.08 * chin(e, d)
		if e.rng.randf() < out:
			count = {}
			e._finish(att, "KO", "nocaute", {"ko": how, "count": 10, "k": kind, "z": where})
			return
		count.rise = MANDATORY if e.rng.randf() < 0.83 - 0.45 * damage(e, d) else LAST
	e._pilot._cancel()
	e._pilot._queued = ""
	if e.narrate or e.reel != null:
		e._beat("kd", att, {"k": kind, "z": where, "next_guard": "", "count": int(count.rise) if int(count.rise) > 0 else 10, "live": d == e.control_side, "fall": how})


## Um passo fixo da contagem. `axis` é o empurrão do jogador na direção da tela, de -1 a 1.
func count_tick(e: FightEngine, axis: float) -> void:
	_axis = axis
	count.t += STEP
	var d := int(count.side)
	e.s[d].rock = maxf(0.35, float(e.s[d].rock) - 0.05 * STEP)
	if d != e.control_side:
		if float(count.t) >= CALL + float(count.rise) + WAVE:
			_resume(e)
		return
	_balance()
	if float(count.up) >= 1.0:
		if float(count.stood) <= 0.0:
			count.stood = count.t
			count.rise = clampi(ceili(float(count.t) - CALL + 0.35), MANDATORY, LAST)
		if float(count.t) >= CALL + float(count.rise) + WAVE:
			_resume(e)
	elif float(count.t) >= CALL + 9.0:
		var info := count
		count = {}
		e._finish(int(info.by), "KO", "nocaute", {"ko": info.how, "count": 10, "counted": true, "k": info.k, "z": info.z})


## Achar o equilíbrio. O corpo cai para um lado e para o outro; empurrar contra a queda mantém o eixo, e só no eixo ele
## sobe. Passou do ponto, volta ao joelho. Quanto mais machucado, mais depressa ele tomba e mais tempo precisa.
func _balance() -> void:
	if float(count.t) < float(count.wait) or float(count.up) >= 1.0:
		return
	if float(count.stun) > 0.0:
		count.stun = float(count.stun) - STEP
		return
	var hurt := float(count.hurt)
	var at := float(count.t) + float(count.phase)
	var gust := (0.42 + 0.95 * hurt) * (sin(at * 1.9) + 0.62 * sin(at * 3.7 + 1.1))
	var fall := float(count.lean) * (1.9 + 3.0 * hurt)
	count.speed = float(count.speed) + (fall + gust + 5.2 * _axis - 1.9 * float(count.speed)) * STEP
	count.lean = float(count.lean) + float(count.speed) * STEP
	var steady := 1.0 - smoothstep(0.24, 0.66, absf(float(count.lean)))
	count.up = clampf(float(count.up) + STEP * (steady / float(count.need) - 0.06 * (1.0 - steady)), 0.0, 1.0)
	if absf(float(count.lean)) >= 1.0:
		count.fell += 1
		count.up = float(count.up) * 0.45
		count.lean = 0.0
		count.speed = 0.0
		count.stun = 0.70


## O juiz limpa as luvas, olha nos olhos e manda seguir. Quem ficou de pé cedo respirou mais até o oito.
func _resume(e: FightEngine) -> void:
	var d := int(count.side)
	var hurt := float(count.hurt)
	var early := clampf(CALL + MANDATORY - float(count.stood), 0.0, 5.0) if float(count.stood) > 0.0 else 1.5
	e.s[d].rock = clampf(0.16 + 0.34 * hurt - 0.035 * early, 0.06, 0.48)
	e.s[d].shock = 0.30 + 0.25 * hurt
	e.s[d].unans = 0
	e.s[d].flurry = 0.0
	e._unstable[d] = 0.25
	count = {}
	e.dist = 0
	e._pilot.reset_position(e)
	e.space *= 0.54
	e._pilot.distance = e.Pilot.MEETING
	e._pilot._sync(e)
	e._pilot._shared = 0.45
	e._pilot._cool = [0.0, 0.0]
	e._pilot._decide[1 - e.control_side] = 0.6
	e._pilot._rhythm.drop()


# --- O relógio do round -------------------------------------------------------------------

func tick(e: FightEngine, dt: float) -> void:
	for i in 2:
		var st: Dictionary = e.s[i]
		hands[i] = move_toward(hands[i], HANDS, dt * 0.035)
		if float(st.rock) > 0.0:
			var calm := 1.35 if i == e.control_side and e.direct_guard == "guarda" else 1.0
			st.rock = maxf(0.0, float(st.rock) - dt * CLEAR * calm * (0.75 + 0.005 * e._at(i, "coracao")))
		var near := ropes(e, i)
		if near > 0.45:
			_ropes[i] += dt
			stats[i].ropes = roundi(_ropes[i])
			_cornered[i] += dt
			if _cornered[i] >= 2.5:
				# Encurralou: o juiz do domínio de ringue anota.
				_cornered[i] = 0.0
				stats[1 - i].traps += 1
		elif _cornered[i] > 0.0 and near < 0.08:
			if _cornered[i] > 0.5:
				stats[i].pivots += 1
			_cornered[i] = 0.0


## Fecha a conta do round: quem mandou no centro conta por tempo, como as entradas da luta simulada.
func close(e: FightEngine) -> void:
	for i in 2:
		stats[i].pressure = roundi(float(e.round_stats.back()[i].pressure) / 5.0)
		stats[i].gas_cost = roundi(1000.0 * maxf(0.0, _fuel[i] - float(e.s[i].st)))


## Os números do round no formato do intervalo.
func summary(i: int) -> Dictionary:
	var out: Dictionary = stats[i].duplicate()
	out["sig_att"] = out.thrown
	out["sig_land"] = out.landed
	out["head"] = int(out.landed) - int(out.body)
	return out
