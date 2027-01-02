extends RefCounted
## As leituras da trocação pertencem à dupla que está sob controle
## direto. Não consultam a entrada futura nem o relógio de renderização.
var tap := 0.0
var tap_lock := 0.0
var raised := 0.0
var check_lock := 0.0
var guarding := false

## O comando escolhe a técnica. A família continua indexando combinações,
## estatísticas, contato e defesas. Só a luta jogada usa estes perfis.
## Reach é a diferença de extensão em metros para a família do gesto.
const SPECIAL := {
	"jab_chicote": {"base":"jab", "label":"Jab chicote", "cost":.0019, "acc":.54, "pow":.24,
		"reach":-.048, "duration":.36, "lock":.22, "tempo":.89},
	"soco_bolo": {"base":"uppercut", "label":"Soco bolo", "cost":.0051, "acc":.30, "pow":1.14,
		"reach":.058, "duration":.76, "lock":.34, "tempo":1.17},
	"chute_travao": {"base":"chute_obliquo", "label":"Chute de contenção", "cost":.0038, "acc":.58, "pow":.39,
		"reach":-.076, "duration":.70, "lock":.32, "tempo":.93},
	"chute_brasileiro": {"base":"chute_alto", "label":"Chute brasileiro", "cost":.0075, "acc":.25, "pow":1.39,
		"reach":-.042, "duration":1.03, "lock":.46, "tempo":1.19},
}
## Chutes no modo Jogo. Em metros entre eixos, room é o espaço para
## desdobrar a perna, reach é o alcance e width a saída lateral que
## tira o alvo da trajetória. Cycle mede o retorno em segundos. Brake
## é o esforço para frear o gesto sem encontrar resistência.
## A perna alcança um palmo além da mão: é dela a primeira distância de quem chega da zona de fora.
const SHORT := {"room":.57, "reach":1.04, "width":.38, "cycle":.64, "brake":.09}
const LOW := {"room":.74, "reach":1.38, "width":.40, "cycle":.78, "brake":.16}
const BODY_KICK := {"room":.80, "reach":1.36, "width":.43, "cycle":.86, "brake":.20}
const HIGH := {"room":.86, "reach":1.31, "width":.36, "cycle":.95, "brake":.24}
const PUSH := {"room":.87, "reach":1.44, "width":.22, "cycle":.81, "brake":.11}
const SIDE := {"room":.91, "reach":1.47, "width":.24, "cycle":.89, "brake":.16}
const SPIN := {"room":.94, "reach":1.37, "width":.38, "cycle":1.04, "brake":.31}
const JUMP := {"room":.96, "reach":1.36, "width":.25, "cycle":1.10, "brake":.33}


static func _kick(kind: String, zone: String) -> Dictionary:
	match kind:
		"chute_curto":
			return SHORT
		"chute_voador", "chute_frontal_salto":
			return JUMP
		"chute_giratorio", "chute_rodado", "chute_meia_lua":
			return SPIN
		"chute_obliquo", "chute_escora", "chute_joelho_falso", "chute_pontape":
			return PUSH
	if kind.begins_with("chute_frontal"):
		return PUSH
	if kind.begins_with("chute_lateral"):
		return SIDE
	return LOW if zone == "legs" else (HIGH if zone == "head" else BODY_KICK)


## Segundos entre a saída do gesto e o alvo, com o atleta inteiro. A mão reta chega antes do arco e
## a perna leva o tempo de passar o quadril. O palco toca o golpe neste mesmo tempo.
const TRAVEL := {"jab":.15, "direto":.19, "uppercut":.19, "overhand":.22, "superman":.24, "cotovelada":.18,
	"joelhada":.26, "maos":.20, "legs":.26, "body":.29, "head":.32, "giro":.37, "salto":.35, "passo":.03}


static func flight(command: String) -> float:
	var kind := family(command)
	var spec: Dictionary = FightEngine.STRIKES[kind]
	var time := float(TRAVEL.maos)
	if kind in FightEngine.SPINNING:
		time = TRAVEL.giro
	elif kind == "joelhada_voadora" or kind.contains("salto") and spec.skill != "maos":
		time = TRAVEL.salto
	elif spec.skill == "chutes":
		time = .23 if kind == "chute_curto" else float(TRAVEL[spec.zone])
	else:
		for family_name: String in ["jab", "direto", "uppercut", "overhand", "superman", "cotovelada", "joelhada"]:
			if kind.begins_with(family_name):
				time = TRAVEL[family_name]
				break
	if kind.contains("passo") or kind.contains("troca") or kind in ["gancho_gazela", "joelhada_entrada"]:
		time += TRAVEL.passo
	return time * (float(SPECIAL[command].tempo) if SPECIAL.has(command) else 1.0)


## No ringue a luva vem de mais longe, com o quadril por trás, e a cabeça tem tempo de sair da frente dela.
const RING := 1.52


## Segundos de viagem com este atleta, cansado como está. No ringue vale para os dois lados.
static func voyage(e: FightEngine, i: int, command: String) -> float:
	var time := flight(command) * (RING if e.ducking() else 1.0)
	return time * clampf(1.16 - e._at(i, "velocidade") * 0.0023, 0.88, 1.19) * (1.0 + 0.14 * float(e.s[i].effort))


static func _lead(e: FightEngine, i: int, command: String) -> float:
	return EARLY * (voyage(e, i, command) if e.ducking() else flight(command))


## Válido apenas enquanto o motor resolve o golpe, inclusive na gravação
## de uma defesa ou de um nocaute. Não acompanha a próxima ação da fila.
var variant := ""


static func family(command: String) -> String:
	return SPECIAL[command].base if SPECIAL.has(command) else command


func strike(e: FightEngine, i: int, index: int, counter: bool, kind: String, zone: String, command: String) -> bool:
	variant = command if SPECIAL.has(command) else ""
	var landed := e._strike(i, index, counter, kind, -1, zone)
	variant = ""
	return landed


func timed(e: FightEngine, d: int, kind: String, zone: String) -> String:
	if e.pos != "solto" or d != e.control_side:
		return ""
	if e.direct_guard == "checar" and raised > 0.0 and zone == "legs" and e.STRIKES[kind].skill == "chutes":
		return "check"
	if e.direct_guard == "guarda" and tap > 0.0 and zone == "head" and (kind.begins_with("jab") or kind.begins_with("direto")):
		return "parry"
	return ""


## Folga em metros entre o fim útil do golpe e o alvo. A distância do
## piso é entre troncos e a extensão inclui o avanço do ombro e o alvo.
## A reta aproveita toda a envergadura. No arco, o cotovelo dobrado deixa
## menos braço disponível. As referências são as do espaço de jogo.
func _margin(e: FightEngine, i: int, command: String, zone: String) -> float:
	var kind := family(command)
	var gap := e._pilot._step.metres(e.direct_range)
	var support := e._support(i)
	var build := clampf((float(e.f[i].height_cm) - 178.0) * 0.003, -0.08, 0.08)
	var advance := kind.contains("passo") or kind.contains("salto") or kind in ["superman", "gancho_gazela", "joelhada_voadora", "chute_voador"]
	var extra := 0.18 * support if advance else 0.0
	var skill := String(e.STRIKES[kind].skill)
	var extension: float
	if skill == "chutes":
		if e.play_rules:
			extension = float(_kick(kind, zone).reach) + build - 0.13 * (1.0 - support)
			# Elevar a ponta para um rosto mais alto encurta a projeção horizontal.
			if zone == "head":
				extension -= clampf((float(e.f[1-i].height_cm) - 164.) * .0024, -.02, .10)
		else:
			extension = 1.29 + build - 0.13 * (1.0 - support)
			extension += 0.05 if zone == "legs" else (-0.06 if zone == "head" else 0.0)
	elif skill == "clinch":
		extension = 0.81 if kind.begins_with("cotovel") else 0.94
		if kind == "joelhada_longa":
			extension = 1.15
		elif kind == "cotovelada_giratoria":
			extension += 0.08
		extension += 0.65 * build - 0.09 * (1.0 - support)
	else:
		var span := clampf((float(e.f[i].reach_cm) - 181.0) * 0.00204, -0.041, 0.041)
		var reach := span + 0.034 * e._edge(i, e._span_edge)
		if kind.begins_with("jab") or kind.begins_with("direto"):
			# A reta sem passo já tem uma régua no extremo da faixa longa.
			var limit := 0.13 if e.POOL[0].has(kind) else 0.27
			extension = e._pilot._step.metres(limit - (0.07 if kind.begins_with("jab") else 0.0))
		elif kind.begins_with("uppercut") or kind == "soco_curto":
			extension = 0.96
		elif kind.begins_with("gancho") and kind != "gancho_longo":
			extension = 1.01
		else:
			extension = 1.15 if e.POOL[0].has(kind) else 1.08
		extension += reach - 0.078 * (1.0 - support)
		if e.ducking():
			# O tronco que avança ou recua leva o ombro junto.
			extension += e._pilot._heads.lengthen(i)
	# As pistas da interface podem consultar o alcance antes do golpe.
	var technique := command if SPECIAL.has(command) else variant
	if not technique.is_empty() and kind == SPECIAL[technique].base:
		extension += float(SPECIAL[technique].reach)
	return extension + extra - gap


func short_of_target(e: FightEngine, att: int, kind: String, zone := "") -> bool:
	if e.pos != "solto":
		return false
	return _margin(e, att, kind, zone if zone != "" else e.STRIKES[family(kind)].zone) < 0.0


const CHECK := 0.34
const RESET := 1.12
const CHAIN := 0.52
## A mão que saiu da guarda só volta depois do quadril. A outra
## consegue mudar a altura sem esperar o recolhimento completo.
const HEAD := ["direto", "gancho", "gancho_tras", "uppercut", "uppercut_frente", "jab", "overhand"]
const BODY := ["direto_corpo", "jab_corpo_passo", "gancho_costela", "gancho_figado", "cruzado_corpo"]
const LEVEL_TIME := 0.38
var _history := [[], []]
var _next := [{}, {}]
var _until := [0.0, 0.0]
var target := ["", ""]
var _patterns := [{}, {}]
var _low_read := 0.0
var _checked := 0.0
var _parried := 0.0


func advance(dt: float, high: bool) -> void:
	tap_lock = maxf(0.0, tap_lock - dt)
	tap = maxf(0.0, tap - dt)
	raised = maxf(0.0, raised - dt)
	check_lock = maxf(0.0, check_lock - dt)
	_low_read = maxf(0.0, _low_read - 0.07*dt)
	_checked = maxf(0.0, _checked - 0.084*dt)
	_parried = maxf(0.0, _parried - 0.084*dt)
	if high and not guarding and tap_lock <= 0.0:
		tap = 0.145
		tap_lock = 0.74
	if not high:
		tap = 0.0
	guarding = high


func lift() -> void:
	check_lock = RESET
	raised = CHECK
	tap = 0.0


func break_series(side: int) -> void:
	_history[side].clear()
	_next[side].clear()
	_until[side] = 0.0


## Só o que foi executado entra na memória do rival. Uma defesa de canela
## abre espaço para variar em cima. O aparo de reta convida ao golpe curvo.
func observe(e: FightEngine, i: int, kind: String, hit: bool) -> void:
	var pair := _pair(e, i, kind)
	if not pair.is_empty() and target[i] == e.STRIKES[kind].zone:
		# Só grava a sequência executada. Mostrar a dica ou deixar
		# um golpe na fila não entrega informação ao defensor.
		var seen := _frequency(e, i, pair)
		_patterns[i][pair] = Vector2(minf(3., seen + 1.), e.t)
	if i == e.control_side:
		_low_read = minf(2.4, _low_read + 0.81) if e.STRIKES[kind].zone == "legs" else _low_read * 0.45
	elif e.direct_guard == "checar":
		_checked = minf(1.8, _checked + 0.75)
	elif not hit and e._last_defense == "parry" and tap > 0.0:
		_parried = minf(1.8, _parried + 0.75)
	if hit:
		break_series(1 - i)


func adjust(e: FightEngine, i: int, kind: String, zone: String) -> float:
	var gain := 0.056 * e._support(i) if follow(e, i, kind) > 0.0 else 0.0
	if zone == e.STRIKES[kind].zone:
		var pair := _pair(e, i, kind)
		if not pair.is_empty():
			# O cotovelo alto libera a costela e vice-versa. Duas
			# repetições próximas permitem esperar a segunda mão.
			var exposed := 0.067 if _next[i][kind].covered else 0.027
			gain += exposed * e._support(i) - 0.185 * _read(e, i, pair)
	# Na curta não há espaço para ganhar velocidade. Na longa o
	# golpe roça o alvo. Usar o pior limite sem somar penalidades.
	if e.play_rules and e.STRIKES[kind].skill == "chutes":
		gain -= .23 * (1. - _kick_fit(e, i, kind, zone))
	else:
		gain -= 0.10 * (1.0 - smoothstep(0.0, 0.09, _margin(e, i, kind, zone)))
	# Na curta o bolo alcança por baixo. O brasileiro aproveita
	# a expectativa de outro chute baixo.
	match variant:
		"soco_bolo":
			gain += .09 if e.direct_range >= 1.34 else -.06
		"chute_brasileiro":
			var bait := _low_read if i == e.control_side else _checked
			gain += .12 * clampf(bait, 0., 1.) * e._support(i)
	if i == e.control_side:
		if e.play_rules:
			gain -= e.mind(1 - i).braced(e, 1 - i, kind)
		if zone == "legs":
			gain -= 0.115 * maxf(0.0,_low_read-0.70) * e._savvy(1-i)
		return gain
	match timed(e, 1-i, kind, zone):
		"check": return gain - 0.48 * e._support(1-i)
		"parry": return gain - 0.21 * e._support(1-i)
	if e.direct_guard == "checar" and zone != "legs":
		return gain + 0.09
	return gain


func reads_low(e: FightEngine, d: int) -> float:
	return 0.24 * maxf(0.0, _low_read-0.78) * e._savvy(d)


## Exige que a série tenha chegado ao alvo ou à cobertura. A mão aparada,
## a canela checada ou o soco no vazio cortam a transferência para a próxima.
func connect_strike(e: FightEngine, i: int, kind: String, hit: bool, recovery: float, zone := "") -> void:
	if not hit and e._last_defense not in ["block", "cover"]:
		break_series(i)
		return
	if e.t > _until[i]:
		break_series(i)
	var history: Array = _history[i]
	history.append(kind)
	if history.size() > 4:
		history.pop_front()
	var next: Dictionary = _next[i]
	next.clear()
	_until[i] = e.t + recovery + CHAIN
	for combo: Dictionary in e.prof[i].combos:
		if combo.elbows and not e.rules.get("elbows",true):
			continue
		var parts: Array = combo.parts
		# O fim da série atual precisa coincidir com o início da treinada.
		for length in range(mini(history.size(), parts.size()-1), 0, -1):
			var valid := true
			for j in length:
				var action: String = history[history.size() - length + j]
				if action != parts[j][0] or (parts[j][1] != "" and e.STRIKES[action].zone != parts[j][1]):
					valid = false
					break
			var k: String = parts[length][0]
			if not valid or (parts[length][1] != "" and e.STRIKES[k].zone != parts[length][1]):
				continue
			var priority := float(combo.w) * length
			if not next.has(k) or priority > float(next[k].priority):
				next[k] = {"priority":priority, "mask":int(combo.range_mask)}
			break
	if e.STRIKES[kind].skill != "maos" or history.size() > 2:
		return
	if zone.is_empty():
		zone = e.STRIKES[kind].zone
	var lead := kind in PadMoves.FRONT
	for reply: String in (BODY if zone == "head" else HEAD):
		if lead == (reply in PadMoves.FRONT):
			continue
		if not next.has(reply):
			# Na média e na curta, a própria extensão decide se chega.
			next[reply] = {"priority":0.62, "mask":6, "level_only":true}
		next[reply].pair = kind + "/" + reply
		next[reply].covered = not hit


func _pair(e: FightEngine, i: int, kind: String) -> String:
	if e.pos != "solto" or e.dist == 0 or _until[i] - e.t <= CHAIN - LEVEL_TIME:
		return ""
	if not _next[i].has(kind) or not e.POOL[e.dist].has(kind) or e.s[i].st < 0.23 or e.s[i].rock > 0.20:
		return ""
	return _next[i][kind].get("pair", "")


func _frequency(e: FightEngine, i: int, pair: String) -> float:
	var memory: Vector2 = _patterns[i].get(pair, Vector2.ZERO)
	return memory.x * (1.0 - smoothstep(3.0, 10.0, e.t - memory.y))


func _read(e: FightEngine, i: int, pair: String) -> float:
	return smoothstep(1.0, 2.2, _frequency(e, i, pair)) * e._savvy(1 - i) * e._support(1 - i)


func changing_level(e: FightEngine, i: int, kind: String) -> bool:
	return not _pair(e, i, kind).is_empty()


func anticipated(e: FightEngine, i: int, kind: String) -> bool:
	var pair := _pair(e, i, kind)
	return not pair.is_empty() and _read(e, i, pair) >= 0.40


func follow(e: FightEngine, i: int, command: String) -> float:
	var kind := family(command)
	if e.pos != "solto" or e.t >= _until[i] or not _next[i].has(kind):
		return 0.0
	if e.s[i].st < 0.19 or e.s[i].rock > 0.20 or not e.POOL[e.dist].has(kind):
		return 0.0
	if short_of_target(e, i, command):
		return 0.0
	if anticipated(e, i, kind):
		return 0.0
	# Um golpe que também existe numa sequência da escola pode caber
	# na troca de altura mesmo fora da distância treinada naquela série.
	if _next[i][kind].get("level_only", false) or not (int(_next[i][kind].mask) & (1 << e.dist)):
		if not changing_level(e, i, kind):
			return 0.0
		return minf(1.0, (_until[i] - e.t - CHAIN + LEVEL_TIME) / LEVEL_TIME)
	return minf(1.0, (_until[i] - e.t) / CHAIN)


## O jab de encontro tem de sair depois que o ombro abre e antes
## da extensão final. Sem espaço para esticar o braço não há corte.
## `travel` é o voo do golpe do rival: com ele, `left` conta até a luva chegar.
func can_stop(e: FightEngine, i: int, kind: String, incoming: String, left: float, travel := 0.0) -> bool:
	if i != e.control_side or e.pos != "solto" or kind not in ["jab", "jab_encontro"]:
		return false
	if not e.STRIKES.has(incoming) or e.STRIKES[incoming].zone != "head" or not e.Pilot.Footwork.arc(incoming):
		return false
	if e.direct_range < 0.49 or e.direct_range > 1.56 or e.s[i].st < 0.25 or e.s[i].rock > 0.16:
		return false
	if e._support(i) < 0.70 or passed(e, i, kind) or short_of_target(e, i, kind):
		return false
	if travel > 0.0:
		return left >= _lead(e, i, kind) and left <= travel + 0.16
	return left >= 0.11 and left <= 0.29


## Quem aperta com o golpe do outro já no ar ainda pode chegar antes. Vale a mão ou a perna cujo
## caminho cabe no tempo que falta: a reta contra o arco, qualquer mão contra o chute e o giro.
const EARLY := 0.86


func beats_to_it(e: FightEngine, i: int, command: String, left: float) -> bool:
	if e.pos != "solto" or e.s[i].st < 0.18 or e.s[i].rock > 0.24 or e._support(i) < 0.55:
		return false
	return left >= _lead(e, i, command) and not short_of_target(e, i, command)


func answer(e: FightEngine, i: int, roll: float) -> String:
	if e.s[i].st < 0.24 or e.s[i].rock > 0.17:
		return ""
	if _checked > 0.46 and roll < _checked * 0.48:
		return "direto" if e.dist == 1 else ("jab_passo" if e.dist == 0 else "uppercut")
	if _parried > 0.46 and roll < _parried * 0.51:
		return "gancho" if e.dist > 0 else "finta"
	if roll > 0.36 + 0.16 * float(e.plans[i].combinacoes):
		return ""
	var choice := ""
	var best := 0.0
	for kind: String in _next[i]:
		if follow(e,i,kind) == 0.0:
			continue
		var value := float(_next[i][kind].priority)
		if e.STRIKES[kind].skill == "chutes":
			value *= e._support(i)
		if value > best:
			best = value
			choice = kind
	return choice


## Quanto as canelas erguidas pesam na vontade de chutar outra vez.
func checked() -> float:
	return minf(1.0, _checked)


## Tempo em que a cadeia pé-quadril-ombro já comprometeu a direção.
func commit_time(kind: String, play := false) -> float:
	if play and kind.begins_with("chute"):
		return .12 + .80 * float(_kick(kind, FightEngine.STRIKES[kind].zone).brake)
	if kind.begins_with("jab"):
		return 0.13
	if kind.begins_with("direto"):
		return 0.21
	return 0.29 if kind.begins_with("chute") else 0.24


func _deviation(e: FightEngine, i: int, kind: String) -> float:
	var step := e._pilot._step
	var offset := step.off_axis(i) * step.metres(e.direct_range)
	if e.play_rules and kind.begins_with("chute"):
		return offset / float(_kick(kind, e.STRIKES[kind].zone).width)
	if not (kind.begins_with("jab") or kind.begins_with("direto")):
		return 0.0
	return offset / (0.20 if kind.contains("passo") else 0.145)


func passed(e: FightEngine, i: int, kind: String) -> bool:
	return e.pos == "solto" and _deviation(e, i, kind) > 1.0


## A faixa útil acompanha a altura do atacante e o caminho da perna.
## Um giro ainda pode varrer o alvo que já escapou da linha de um frontal.
func _kick_fit(e: FightEngine, i: int, kind: String, zone: String) -> float:
	var room := float(_kick(kind, zone).room) * clampf(float(e.f[i].height_cm) / 178., .91, 1.10)
	var space := smoothstep(room - .27, room, e._pilot._step.metres(e.direct_range))
	var reach := smoothstep(0., .15, _margin(e, i, kind, zone))
	var line := 1. - smoothstep(.57, 1., _deviation(e, i, kind))
	return minf(space, minf(reach, line))


## A última parte da extensão só roça o alvo. A mesma qualidade limita
## o impulso, o dano, a reação facial e o registro de acerto na reprise.
## Uma saída quase completa da reta deixa apenas a lateral da luva.
func quality_limit(e: FightEngine, i: int, kind: String, zone: String) -> float:
	if e.play_rules and e.STRIKES[kind].skill == "chutes":
		return .18 + .82 * _kick_fit(e, i, kind, zone)
	var line := 1.0 - smoothstep(0.68, 1.0, _deviation(e, i, kind))
	if not e._met.is_empty():
		# No ringue quem mede a raspada é a cabeça: o quanto ela saiu e o que sobrou de braço até ela.
		return minf(float(e._met.limit), 0.18 + 0.82 * line)
	var reach := smoothstep(0.0, 0.12, _margin(e, i, kind, zone))
	return 0.18 + 0.82 * minf(reach, line)


func angle_bonus(e: FightEngine, i: int, kind: String) -> float:
	var step := e._pilot._step
	var curve := kind.begins_with("gancho") or kind.begins_with("cruzado")
	var edge := step.cut[i]
	if e.play_rules and kind.begins_with("chute"):
		return .04 * edge
	if curve:
		return 0.14 * edge + 0.035 * minf(1.0, absf(step.drift[1 - i]))
	return 0.04 * edge - 0.23 * minf(0.65, step.off_axis(i))


## Potência transferida após a troca de apoio. Os dois cantos utilizam
## a mesma escala para punir um giro no vazio e premiar a base recomposta.
func transfer(e: FightEngine, i: int, kind: String, zone := "") -> float:
	var step := e._pilot._step
	var unstable := 1.0 - e._support(i)
	var moving := minf(absf(step.drift[i]), 1.0)
	var planted := 1.0 - moving * (1.0 - step.cut[i])
	var weight := 0.40 if kind.begins_with("jab") else 1.0
	var loss := weight * (0.28 * unstable + 0.14 * (1.0 - planted))
	var power := 1.0 - loss - 0.10 * (1.0 - smoothstep(0.10, 0.54, float(e.s[i].st)))
	if zone == "":
		zone = e.STRIKES[kind].zone
	# Se o defensor entrou antes de o braço estender, a mão perde
	# velocidade. No bolso vale a mão curta.
	if kind.begins_with("direto") or kind.begins_with("jab"):
		power *= 1.0 - 0.25 * smoothstep(1.44, 2.0, e.direct_range)
	# Quem esquivou para um lado carregou a mão daquele lado. A outra sai sem o quadril.
	var load := step.leaning(e) if i == e.control_side and e.STRIKES[kind].skill == "maos" else 0.0
	if e.ducking():
		power *= e._pilot._heads.power(e, i, kind)
	elif load != 0.0:
		var left := (kind in PadMoves.FRONT) == (e._stance(i) == 0)
		power *= 1.10 if left == (load > 0.0) else 0.94
	# Só a aproximação medida no chão entra na velocidade de encontro.
	# Duas passadas iguais e um giro lateral não somam potência.
	if step._ready:
		var relative: Vector2 = step.floor_speed[i] - step.floor_speed[1 - i]
		var axis: Vector2 = step.athlete[i].direction_to(step.athlete[1 - i])
		var closing := clampf(relative.dot(axis), -1.0, 1.0)
		power *= 1.0 + 0.14 * closing
	# Mesmo uma mão que entra pela guarda pode perder parte da força
	# no antebraço. A proteção cai conforme a defesa acumula esforço.
	var d := 1 - i
	if d == e.control_side:
		var high := zone == "head" and e.direct_guard == "guarda"
		var low := zone == "body" and e.direct_guard == "guarda_baixa"
		if high or low:
			power *= 1.0 - 0.18 * e._support(d) * (1.0 - float(e.s[d].guard_load))
	return power


## O piloto conserva a duração das técnicas especiais. O passo e a
## troca pedem mais um apoio, a perna da frente volta por caminho curto.
func kick_cycle(kind: String) -> float:
	var cycle := float(_kick(kind, FightEngine.STRIKES[kind].zone).cycle)
	if kind.contains("passo") or kind.contains("troca"):
		return cycle + .063
	return cycle - (.045 if kind in PadMoves.FRONT else 0.)


## A colisão do motor já registra o recuo e o dano da canela. Aqui
## só se cobra o trabalho de recolher a perna ou de freá-la no vazio.
func _land_foot(e: FightEngine, i: int, kind: String, hit: bool) -> float:
	var brake := float(_kick(kind, target[i]).brake)
	var base := e._support(i)
	var delay := brake * (1. - base)
	if hit:
		return delay
	if e._impact_kind == "block":
		var recoil := e._contact.y
		e._spend(i, .002 * brake * (1. + recoil))
		return delay + .16 * recoil + (.15 if e._last_defense == "check" else .04)
	# O motor já debitou o custo geral de errar. A frenagem depende
	# da inércia da perna, sobretudo se o pivô já perdeu o apoio.
	var effort := brake * (1.35 - .35 * base)
	e._unstable[i] = minf(1., float(e._unstable[i]) + effort)
	e._spend(i, effort * .008)
	return delay + effort * 1.36


func recover(e: FightEngine, i: int, kind: String, hit: bool) -> float:
	var load := 1.0 - smoothstep(0.12, 0.46, float(e.s[i].st))
	var delay := 0.16 * load + 0.08 * float(e.s[i].winded)
	if e.play_rules and e.STRIKES[kind].skill == "chutes":
		return delay + _land_foot(e, i, kind, hit)
	if hit or e._last_defense not in ["slip", "roll", "lean", "back", "legback"]:
		return delay
	var heavy := kind.begins_with("chute") or kind in e.SPINNING
	var effort := 0.22 if heavy else (0.04 if kind.begins_with("jab") else 0.16)
	e._unstable[i] = minf(1.0, float(e._unstable[i]) + effort)
	e._spend(i, effort * 0.008)
	return delay + effort * (1.2 - e._support(i) * 0.55)
