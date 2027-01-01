extends RefCounted
## As leituras da trocação pertencem à dupla que está sob controle
## direto. Não consultam a entrada futura nem o relógio de renderização.
var tap := 0.0
var tap_lock := 0.0
var raised := 0.0
var check_lock := 0.0
var guarding := false


func timed(e: FightEngine, d: int, kind: String, zone: String) -> String:
	if e.pos != "solto" or d != e.control_side:
		return ""
	if e.direct_guard == "checar" and raised > 0.0 and zone == "legs" and e.STRIKES[kind].skill == "chutes":
		return "check"
	if e.direct_guard == "guarda" and tap > 0.0 and zone == "head" and (kind.begins_with("jab") or kind.begins_with("direto")):
		return "parry"
	return ""


## A faixa 0 inclui a zona em que só se alcança o rival com um passo.
## Um direto sem passo contra alguém que saiu do bolso não encontra a guarda.
func short_of_target(e: FightEngine, att: int, kind: String) -> bool:
	if e.pos != "solto" or e.dist != 0 or e.STRIKES[kind].skill != "maos":
		return false
	var reach := e._edge(att,e._span_edge)
	var limit := 0.27 if not e.POOL[0].has(kind) else 0.13
	if kind.contains("passo") or kind in ["superman", "gancho_gazela"]:
		return false
	if kind.begins_with("jab"):
		limit -= 0.07
	var span := clampf((float(e.f[att].reach_cm) - 181.0) * 0.006, -0.12, 0.12)
	var reach_loss := 0.23 * (1.0 - e._support(att))
	return e.direct_range < limit - 0.10 * reach - span + reach_loss


const CHECK := 0.34
const RESET := 1.12
const CHAIN := 0.52
var _history := [[], []]
var _next := [{}, {}]
var _until := [0.0, 0.0]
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
	if i == e.control_side:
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
func connect_strike(e: FightEngine, i: int, kind: String, hit: bool, recovery: float) -> void:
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


func follow(e: FightEngine, i: int, kind: String) -> float:
	if e.pos != "solto" or e.t >= _until[i] or not _next[i].has(kind):
		return 0.0
	if e.s[i].st < 0.19 or e.s[i].rock > 0.20 or not e.POOL[e.dist].has(kind):
		return 0.0
	if not (int(_next[i][kind].mask) & (1 << e.dist)) or short_of_target(e, i, kind):
		return 0.0
	return minf(1.0, (_until[i] - e.t) / CHAIN)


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


## Tempo em que a cadeia pé-quadril-ombro já comprometeu a direção.
func commit_time(kind: String) -> float:
	if kind.begins_with("jab"):
		return 0.13
	if kind.begins_with("direto"):
		return 0.21
	return 0.29 if kind.begins_with("chute") else 0.24


func passed(e: FightEngine, i: int, kind: String) -> bool:
	if e.pos != "solto" or not (kind.begins_with("jab") or kind.begins_with("direto")):
		return false
	var step := e._pilot._step
	var offset := step.off_axis(i) * step.metres(e.direct_range)
	return offset > (0.20 if kind.contains("passo") else 0.145)


func angle_bonus(e: FightEngine, i: int, kind: String) -> float:
	var step := e._pilot._step
	var curve := kind.begins_with("gancho") or kind.begins_with("cruzado")
	var edge := step.cut[i]
	if curve:
		return 0.14 * edge + 0.035 * minf(1.0, absf(step.drift[1 - i]))
	return 0.04 * edge - 0.23 * minf(0.65, step.off_axis(i))


## Potência transferida após a troca de apoio. Os dois cantos utilizam
## a mesma escala para punir um giro no vazio e premiar a base recomposta.
func transfer(e: FightEngine, i: int, kind: String) -> float:
	var step := e._pilot._step
	var unstable := 1.0 - e._support(i)
	var moving := minf(absf(step.drift[i]), 1.0)
	var planted := 1.0 - moving * (1.0 - step.cut[i])
	var weight := 0.40 if kind.begins_with("jab") else 1.0
	var loss := weight * (0.28 * unstable + 0.14 * (1.0 - planted))
	return 1.0 - loss - 0.10 * (1.0 - smoothstep(0.10, 0.54, float(e.s[i].st)))


func recover(e: FightEngine, i: int, kind: String, hit: bool) -> float:
	var load := 1.0 - smoothstep(0.12, 0.46, float(e.s[i].st))
	var delay := 0.16 * load + 0.08 * float(e.s[i].winded)
	if hit or e._last_defense not in ["slip", "roll", "lean", "back", "legback"]:
		return delay
	var heavy := kind.begins_with("chute") or kind in e.SPINNING
	var effort := 0.22 if heavy else (0.04 if kind.begins_with("jab") else 0.16)
	e._unstable[i] = minf(1.0, float(e._unstable[i]) + effort)
	e._spend(i, effort * 0.008)
	return delay + effort * (1.2 - e._support(i) * 0.55)
