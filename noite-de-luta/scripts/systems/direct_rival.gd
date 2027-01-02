extends RefCounted
## O rival guarda o que ocorreu nas trocas em pé. Nunca recebe o direcional
## nem os botões. A leitura só vale após o apoio e perde força sem confirmação.
enum Pattern { OTHER, STRAIGHT, SWING, KICK }
var _pattern := Pattern.OTHER
var _repeats := 0
var _strike_at := -1.0
var _defense_at := -1.0
var _shown := ""
var _low := 0.0
var high := 0.0
var slips := 0.0
var fakes := 0.0
var exit_until := 0.0
var exit_arc := 0.0
var distance_change := 0.0
var just_feinted := false
var drew_sprawl := false
var _replied := ""


## Conferir a defesa no contato. Depois de uma pausa longa, a primeira
## amostra volta a ser um indício, mesmo que repita a leitura anterior.
func observe(defense: String, now := 0.0) -> void:
	var keep := _freshness(now, _defense_at)
	high = minf(1.0, high * 0.63 * keep + (0.55 if defense == "guarda" else 0.0))
	slips = minf(1.0, slips * 0.65 * keep + (0.64 if defense == "esquiva" else 0.0))
	_low = minf(1.0, _low * 0.63 * keep + (0.55 if defense == "guarda_baixa" else 0.0))
	_shown = defense
	_defense_at = now


## A defesa que o jogador acabou de mostrar. Depois de um instante já não vale como leitura.
func last_seen(now: float) -> String:
	return _shown if _defense_at >= 0.0 and now >= _defense_at and now - _defense_at < 1.5 else ""


## Um jab e um direto seguidos são duas entradas pela mesma linha.
## Uma variação quebra a sequência. Contamos só tentativas já resolvidas.
func observe_strike(kind: String, now: float) -> void:
	var line := Pattern.OTHER
	if kind.begins_with("jab") or kind.begins_with("direto"):
		line = Pattern.STRAIGHT
	elif kind.begins_with("chute"):
		line = Pattern.KICK
	elif kind.begins_with("gancho") or kind.begins_with("cruzado") or kind.begins_with("overhand"):
		line = Pattern.SWING
	var follows := line == _pattern and now > _strike_at and now - _strike_at <= 3.4
	_repeats = mini(3, _repeats + 1) if follows else 1
	_pattern = line
	_strike_at = now


## Só escolhe a variação a partir dos últimos gestos já vistos. A
## preparação fica decidida antes de o jogador começar a defesa.
func variation(e: FightEngine, i: int, kind: String) -> String:
	if not e.play_rules or e.pos != "solto" or e.s[i].st < .31 or e.s[i].rock > .16:
		return ""
	var defense := _freshness(e.t, _defense_at)
	var recent := _repeats >= 2 and e.t - _strike_at <= 3.4
	match kind:
		"jab":
			if e.dist == 1 and recent and _pattern == Pattern.SWING:
				return "jab_chicote"
		"uppercut":
			if e.dist == 2 and defense * slips > .65:
				return "soco_bolo"
		"chute_obliquo", "chute_baixo":
			if e.dist <= 1 and recent and _pattern == Pattern.STRAIGHT:
				return "chute_travao"
		"chute_alto":
			if e.dist <= 1 and defense * _low > .65:
				return "chute_brasileiro"
	return ""


static func _freshness(now: float, at: float) -> float:
	if at < 0.0 or now < at:
		return 0.0
	return 1.0 - smoothstep(4.0, 10.0, now - at)


## Mesmo depois de duas entradas iguais, ainda é preciso reconhecer a
## repetição e ter apoio. A janela encolhe se o rival mudar o ritmo.
func _read(e: FightEngine, i: int) -> float:
	if _repeats < 2 or _pattern == Pattern.OTHER:
		return 0.0
	var age := e.t - _strike_at
	var effort := float(e.s[i].effort)
	var seen := smoothstep(0.13, 0.32 + 0.17 * effort, age)
	var memory := 1.0 - smoothstep(1.8, 5.0, age)
	return seen * memory * (0.68 if _repeats == 2 else 1.0) * e._savvy(i) * e._support(i)


## Já viu a mesma entrada vezes bastantes para esperar a próxima?
func reads(e: FightEngine, i: int) -> float:
	return e._savvy(i) * e._support(i) if _repeats >= 3 and _pattern != Pattern.OTHER else 0.0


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
	if not pause or cautious:
		return
	var read := _read(e, i)
	# Quem devolve retas precisa sair do eixo. Contra o arco, recuar se
	# houver espaço. Contra chutes em série, encurtar antes da extensão.
	if _pattern == Pattern.STRAIGHT:
		exit_arc += sign_out * 0.32 * read
	elif _pattern == Pattern.SWING and room and e.plans[i].jogo != 2:
		distance_change = lerpf(distance_change, -0.92, read)
	elif _pattern == Pattern.KICK and e.plans[i].distancia > 0:
		distance_change = lerpf(distance_change, 0.94, read)


## Resposta de escola à mão que voltou pelo vazio. Entrar nas pernas ou
## amarrar requer distância e o plano de luta livre. Sem base, não insistir.
func answer(e: FightEngine, i: int, repeated: float, roll: float) -> String:
	if float(e.s[i].st) < 0.24 or float(e.s[i].rock) > 0.21:
		return ""
	var chance := (0.22 + 0.28 * e._tr(i, "counter") + 0.23 * repeated) * e._support(i)
	if e.plans[i].contra == 1:
		chance += 0.13
	if e.play_rules:
		chance *= e._pilot._rhythm.trap(e.mind(i).drawing()) * e.mind(i).patience(e, i)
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
			if e.play_rules:
				kind = _vary(e, i, kind)
			if kind in e.ELBOWS and not e.rules.get("elbows", true):
				return "soco_curto"
			if kind.begins_with("chute") and float(e.s[i].legs) > 0.72:
				return "jab"
			return kind
	return ""


## A escola dá uma resposta por distância. Repetir sempre a mesma faria o rival virar botão: o que
## entrou pelo vazio também sugere a mão, e a de agora nunca é a da vez passada.
func _vary(e: FightEngine, i: int, own: String) -> String:
	var bag: Array[String] = [own]
	match _pattern:
		Pattern.STRAIGHT: bag.append_array(["gancho_tras", "direto", "gancho_figado"] if e.dist > 0 else ["direto_passo", "jab_passo"])
		Pattern.SWING: bag.append_array(["direto", "uppercut", "jab"] if e.dist > 0 else ["direto_passo", "jab"])
		Pattern.KICK: bag.append_array(["direto", "gancho_tras"] if e.dist > 0 else ["direto_passo", "superman"])
		_: bag.append_array(["direto", "gancho"] if e.dist > 0 else ["jab_passo", "direto_passo"])
	bag = bag.filter(func(k: String) -> bool: return k != _replied and e.POOL[e.dist].has(k))
	_replied = own if bag.is_empty() else bag[e.rng.randi_range(0, bag.size() - 1)]
	return _replied


## A finta já mostrou a reação do outro. Sem ela, esperar duas
## coberturas parecidas antes de trocar o alvo. Uma guarda nova pesa
## mais que a antiga, sem perseguir cada troca de botão do jogador.
func setup_attack(e: FightEngine, i: int, roll: float) -> String:
	var fresh := _freshness(e.t, _defense_at)
	var below := maxf(high, slips)
	if below <= 0.65:
		below = 0.0
	var above := _low if _low > 0.65 else 0.0
	if just_feinted:
		# O que a finta revelou agora prevalece sobre a cobertura antiga.
		above = 1.0 if _shown == "guarda_baixa" else 0.0
		below = 1.0 if _shown in ["guarda", "esquiva"] else 0.0
	var read := fresh * e._savvy(i) * e._support(i)
	if e.plans[i].alvo == 0 and float(e.s[i].rock) < 0.20:
		# Se a guarda já desceu, parte das fintas vira mão rápida.
		# Sem fôlego o rival também prefere medir com a mão da frente.
		if roll < 0.12 * above * read or roll > 1.0 - 0.63 * above * read:
			if e.dist == 0:
				return "jab_passo"
			var load := roll > 0.84 and float(e.s[i].st) > 0.33
			if e.dist == 2:
				return "uppercut_curto" if load else "soco_curto"
			return "direto_alto" if load else "jab_ascendente"
		if roll > 1.0 - 0.55 * below * read:
			if e.dist == 2:
				return "joelhada" if e._tr(i, "plum") > 0.45 else "gancho_costela"
			var kick := float(e.s[i].legs) < 0.70 and float(e.s[i].st) > 0.28
			if kick and e._tr(i, "low_kicks") > 0.4:
				return "chute_baixo"
			if kick and e._at(i, "chutes") > e._at(i, "maos"):
				return "chute_corpo"
			return "jab_corpo_passo" if e.dist == 0 else "direto_corpo"
	var bait := 0.07 + 0.05 * e._savvy(i) + 0.23 * slips * fresh + 0.05 * e._tr(i, "counter")
	if not e.adjustments.is_empty() and int(e.plans[i].alvo) != 2:
		bait += e.adjustments[i].probe_rate(e.dist) * e._support(i)
	if e.play_rules:
		# Aqui a finta abre a série inteira, não mais um golpe em cada dois.
		bait *= 1.9
	if e.ducking():
		# Quem foi pego na volta mostra a mão antes de dar a mão.
		bait += 0.34 * float(e._pilot._heads.wary[i])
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
		# O gancho espera quem caminha para o lado da mão que o solta.
		return "gancho" if (drift > 0.0) == ((e._stance(i) == 1) == (i == 0)) else "gancho_tras"
	# Reservar parte das decisões para uma resposta ao que já aconteceu.
	# O sorteio vem do piloto. A leitura não ganha outra chance de acertar.
	var chance := _read(e, i) * (0.40 + 0.13 * e._tr(i, "counter"))
	if not just_feinted and roll > 1.0 - chance:
		if _pattern == Pattern.KICK:
			if e.dist == 0:
				return "direto_passo"
			if e.plans[i].jogo > 0 and e._tr(i, "chain") > 0.40:
				return "queda"
			return "soco_curto" if e.dist == 2 else "direto_passo"
		if e.dist == 0:
			return "jab_passo"
		if _pattern == Pattern.STRAIGHT:
			if e.dist == 2:
				return "gancho_costela" if e.plans[i].alvo != 1 else "gancho"
			return "direto_desvio" if roll > 1.0 - 0.6 * chance else "gancho_tras"
		return "uppercut_intercepta" if e.dist == 2 else "jab_encontro"
	if e.dist == 0 and e.f[i].base == "boxe" and roll < 0.34 * drive:
		return "jab_passo" if e.direct_range < 0.25 else "jab"
	return ""
