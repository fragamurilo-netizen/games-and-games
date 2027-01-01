extends RefCounted
## O rival guarda o que ocorreu nas trocas em pé. Nunca recebe o direcional
## nem os botões. Uma leitura só vale para a próxima decisão, após o apoio.
var high := 0.0
var slips := 0.0
var fakes := 0.0
var exit_until := 0.0
var exit_arc := 0.0
var distance_change := 0.0
var just_feinted := false
var drew_sprawl := false


## O que o adversário mostrou no instante em que o golpe chegou.
func observe(defense: String) -> void:
	high = minf(1.0, high * 0.63 + (0.55 if defense == "guarda" else 0.0))
	slips = minf(1.0, slips * 0.65 + (0.64 if defense == "esquiva" else 0.0))


## Quem estuda gira e mede de novo. Quem combina se mantém perto, mas
## precisa fincar os pés para o próximo golpe. Não recuar contra a grade.
func recover(e: FightEngine, i: int, rest: float, delay: float) -> void:
	var blitz := e._tr(i, "blitz")
	var pressure := maxf(e._tr(i, "cage"), e._tr(i, "chain"))
	var room := e._edge(i, e.space) > -0.68
	var cautious := float(e.s[i].st) < 0.34 or float(e.s[i].rock) > 0.2
	var pause := rest > 0.5 and e._late_risk[i] < 0.32
	var separate: bool = room and (cautious or (pause and e.plans[i].distancia < 2 and pressure < 0.6))
	distance_change = -(0.48 + 0.42 * blitz) if separate else 0.16 + 0.30 * pressure
	exit_until = e.t + delay + (minf(rest, 1.1) if separate else 0.42)
	var sign_out := -1.0 if e.lane > 0.0 else 1.0
	if absf(e.lane) < 0.15:
		sign_out = 1.0 if (e._stance(i) == 1) == (i == 0) else -1.0
	exit_arc = sign_out * (0.16 + 0.17 * maxf(blitz, e._tr(i, "head_movement"))) if pause else 0.0


## Resposta de escola à mão que voltou pelo vazio. Entrar nas pernas ou
## amarrar requer distância e o plano de luta livre. Sem base, não insistir.
func answer(e: FightEngine, i: int, repeated: float, roll: float) -> String:
	if float(e.s[i].st) < 0.24 or float(e.s[i].rock) > 0.21:
		return ""
	var chance := (0.22 + 0.28 * e._tr(i, "counter") + 0.23 * repeated) * e._support(i)
	if e.plans[i].contra == 1:
		chance += 0.13
	if e.dist > 0 and e.plans[i].jogo > 0:
		var grip := maxf(e._tr(i, "throws"), e._tr(i, "plum"))
		var drive := e._tr(i, "chain")
		var grab := maxf(grip, drive) * (0.44 if e.plans[i].jogo == 2 else 0.23) * e._support(i)
		if roll < grab:
			return "clinch" if grip > drive and e.dist == 2 else "queda"
		roll -= grab
	if roll < chance:
		var options: Array = e._counters[i]
		if not e._secondary[i].is_empty() and roll < chance * 0.19:
			options = e._secondary[i]
		if options.size() > e.dist:
			var kind := String(options[e.dist])
			if kind in e.ELBOWS and not e.rules.get("elbows", true):
				return "soco_curto"
			if kind.begins_with("chute") and float(e.s[i].legs) > 0.72:
				return "jab"
			return kind
	return ""


## Alternar a linha após encontrar duas guardas altas. Quem sai da linha
## cedo demais convida a uma finta. A ameaça é indistinguível de uma mão
## até o gesto parar. Uma segunda finta seguida não serve de preparação.
func setup_attack(e: FightEngine, i: int, roll: float) -> String:
	var below := maxf(high, slips)
	if below <= 0.65:
		below = 0.0
	if just_feinted and (high > 0.5 or slips > 0.5):
		below = 1.0
	if e.plans[i].alvo == 0 and roll > 1.0 - 0.55 * below * e._savvy(i):
		if e.dist == 2:
			return "joelhada" if e._tr(i, "plum") > 0.45 else "gancho_costela"
		if e._tr(i, "low_kicks") > 0.4 and float(e.s[i].legs) < 0.70:
			return "chute_baixo"
		return "direto_corpo" if e._at(i, "maos") >= e._at(i, "chutes") else "chute_corpo"
	var bait := 0.07 + 0.05 * e._savvy(i) + 0.23 * slips + 0.05 * e._tr(i, "counter")
	if not e.adjustments.is_empty() and int(e.plans[i].alvo) != 2:
		bait += e.adjustments[i].probe_rate(e.dist) * e._support(i)
	if not just_feinted and e._late_risk[i] < 0.5 and roll < bait:
		return "finta"
	return ""


## Ler apenas os passos visíveis ao rever a distância. Quem pressiona
## não persegue a cabeça, desloca o pé para o corredor já ocupado.
func cut_lane(e: FightEngine, i: int, drift: float) -> float:
	if absf(drift) < 0.16 or float(e.s[i].st) < 0.26 or e._edge(i, e.space) < -0.30:
		return 0.0
	var pressure := maxf(e._tr(i, "cage"), e._tr(i, "chain"))
	if e.plans[i].jogo == 2:
		pressure = maxf(pressure, 0.80)
	if pressure < 0.20 and e._edge(i, e.space) < 0.55:
		return 0.0
	return clampf(drift, -0.95, 0.95) * (0.44 + 0.44 * pressure) * e._savvy(i)


func punish(e: FightEngine, i: int, roll: float, drift: float) -> String:
	if float(e.s[i].st) < 0.28 or float(e.s[i].rock) > 0.18:
		return ""
	var drive := e._savvy(i) * e._support(i)
	if e.dist > 0 and e.plans[i].jogo == 2 and float(e._unstable[1 - i]) > 0.19:
		if roll < 0.54 * drive:
			return "queda"
	if e.dist > 0 and absf(drift) > 0.28 and roll < drive * 0.40:
		if e.dist == 2 and e._tr(i, "plum") > 0.45:
			return "clinch"
		return "gancho" if (drift > 0.0) == ((e._stance(i) == 1) == (i == 1)) else "gancho_tras"
	if e.dist == 0 and e.f[i].base == "boxe" and roll < 0.34 * drive:
		return "jab_passo" if e.direct_range < 0.25 else "jab"
	return ""
