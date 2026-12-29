extends RefCounted
## Estado tático exclusivo da luta. As decisões do córner usam observações
## de rounds encerrados. O resultado continua reproduzível por semente e ordens.
const DETAILS := ["jab_att","jab_hit","power_att","power_hit","body_att","counter_att","counter_hit",
	"lead_hit","parry","slip","block","ropes","pivots","traps","feints","bait","rush","gas_cost"]
const PROFILES := ["Volume", "Impacto", "Precisão", "Defesa", "Domínio do ringue", "Contragolpe"]
const OFFICIALS := ["Separa cedo", "Intervenção regular", "Tolera o clinch"]
var judges: Array[String] = []
var referee := ""
var strict := 0
var plans := []
var voices := [{},{}]
var heard := []
var closing := [false,false]
var survival := [false,false]
var pressure := [false,false]
## Até quando vale a arrancada pedida num momento decisivo (`BoxingMatch.MOMENTS`) e quanto ela
## soma à força do golpe.
var surge := [-1.0,-1.0]
var drive := [0.0,0.0]
var _now := 0.0
var _read := [{},{}]
var _habits := [0.0,0.0]
var _held := [0,0]
var _trapped := [0.0,0.0]


func setup(seed_value: int, pair: Array) -> void:
	# Sorteio independente. Alterar o corpo de jurados não muda os golpes.
	var pick := RandomNumberGenerator.new()
	pick.seed = seed_value ^ 0x14702
	var pool := PROFILES.duplicate()
	for j in 3:
		judges.append(pool.pop_at(pick.randi_range(0,pool.size()-1)))
	strict = pick.randi_range(0,2)
	referee = OFFICIALS[strict]
	for boxer in pair:
		for field in DETAILS:
			boxer.total[field] = 0


func start(pair: Array, left: Array, right: Array) -> void:
	plans = [left,right]
	heard.clear()
	for i in 2:
		for field in DETAILS:
			pair[i].stats[field] = 0
		_trapped[i] = 0.0
		_held[i] = 0
		_habits[i] *= 0.65
		for key in _read[i]:
			_read[i][key] *= 0.65
		closing[i] = false
		survival[i] = false
		pressure[i] = false
		surge[i] = -1.0
	_now = 0.0


func read(i: int, pair: Array, n: int, rounds: int, trend: int) -> Array:
	var a = pair[i]
	var b = pair[1-i]
	var reach := float(a.reach - b.reach)
	var long: bool = reach > 4 or a.style == "distancia"
	var lead := "duplo" if long else ("tronco" if a.style == "corpo" else "isca")
	var step := "pivo" if long or a.style == "contra" else "cerco"
	var threat := "salvar" if a.style == "contra" else "ferir"
	var force := "livre"
	var note := "Faça a primeira mão provocar a reação. Ataque a abertura com a outra."
	if long:
		note = "Dobre o jab e saia de lado antes de perder a vantagem de alcance."
	elif reach < -4:
		lead = "tronco"
		note = "O rival tem braços mais longos. Entre no peito e feche a saída."
	elif a.southpaw != b.southpaw:
		step = "pivo"
		note = "Bases opostas. Tire o pé da frente da linha da mão forte do rival."
	if n:
		var mine: Dictionary = a.stats
		var rival: Dictionary = b.stats
		if a.damage() > 0.76 or a.stamina < 0.27 or rival.kd > 0:
			note = "Você precisa recuperar as pernas. Solte a mão leve e evite uma troca aberta."
			step = "pivo" if a.warning or strict == 0 else "amarrar"
			lead = "duplo"
			threat = "salvar"
			force = "toque"
		elif trend < 0 and n + 1 == rounds:
			note = "O canto estima desvantagem. Corte a saída e guarde uma arrancada para os 30 segundos finais."
			step = "cerco"
			threat = "roubar"
			force = "peso" if a.stamina > 0.52 else "livre"
		elif mine.kd > 0 and a.stamina > 0.44:
			note = "O rival foi à lona. Corte a saída e aperte quando ele perder o equilíbrio."
			threat = "ferir"
			step = "cerco"
			force = "peso"
		elif mine.ropes >= 24:
			note = "Você ficou %d s nas cordas. Saia pelo lado depois da primeira mão." % mine.ropes
			step = "pivo"
			force = "toque"
		elif rival.counters >= 3:
			note = "O rival acertou %d contragolpes. Faça-o reagir à finta antes de se comprometer." % rival.counters
			lead = "isca"
			force = "toque"
		elif rival.pivots >= 3:
			note = "O rival girou para sair %d vezes. Intercepte o passo em vez de perseguir." % rival.pivots
			step = "cerco"
			lead = "tronco"
		elif mine.jabs >= 8 and mine.jab_landed * 5 < mine.jabs:
			note = "Só %d de %d jabs entraram. Mude a altura da primeira mão." % [mine.jab_landed,mine.jabs]
			lead = "tronco"
		elif mine.thrown > 32 and mine.power_hit * 4 < mine.power_att:
			note = "A mão forte está passando no vazio. Mostre o ombro e atraia a guarda antes de bater."
			lead = "isca"
			force = "toque"
	return [lead,step,threat,force,note]


## As condições se atualizam antes de cada troca. Uma instrução defensiva
## permanece por alguns segundos depois de o pugilista recuperar a base.
func listen(seconds: float) -> void:
	_now = seconds
	for i in 2:
		var call: Dictionary = voices[i]
		if call.is_empty() or call.at > seconds:
			continue
		# A voz leva tempo para chegar. O boxeador nunca interrompe
		# o golpe que já iniciou nem recebe outro minuto de descanso.
		match call.key:
			"sair": plans[i] = ["","","","","duplo","pivo","salvar","toque"]
			"cortar": plans[i] = ["","","","","isca","cerco","ferir","livre"]
			"pare": plans[i] = ["","","","","livre","amarrar","salvar","toque"]
			"baixo": plans[i] = ["","","","","tronco","cerco","livre","livre"]
			"agora": plans[i] = ["","","","","livre","cerco","roubar","peso"]
			"acabar":
				plans[i] = ["","","","","livre","cerco","ferir","peso"]
				surge[i] = seconds + 34.0
				drive[i] = 0.34
			"trocar":
				# Troca franca: o rival aceita, e os dois batem mais.
				plans[i] = ["","","","","livre","cerco","ferir","peso"]
				surge = [seconds + 26.0,seconds + 26.0]
				drive[i] = 0.95
				drive[1-i] = 0.2
			"aposta":
				plans[i] = ["","","","","livre","cerco","roubar","peso"]
				surge[i] = seconds + 75.0
				drive[i] = 0.95
		heard.append({"side":i,"key":call.key})
		voices[i] = {}


func surging(i: int) -> bool:
	return surge[i] > _now


func situation(pair: Array, left: float) -> void:
	for i in 2:
		var a = pair[i]
		var d = pair[1-i]
		var trigger: String = plans[i][6]
		var vulnerable := float(a.shock) > (0.17 if survival[i] else 0.38) or float(a.winded) > 0.29
		survival[i] = trigger == "salvar" and vulnerable and not surging(i)
		closing[i] = trigger == "roubar" and left <= 30.0 and a.stamina > 0.14 and a.shock < 0.4
		pressure[i] = (trigger == "ferir" and (d.shock >= 0.32 or d.winded > 0.28)
			and a.shock < 0.30 and a.stamina > 0.16) or surging(i)
		if closing[i] or pressure[i] or survival[i]:
			a.stats.rush += 1


func tempo() -> float:
	var change := 1.0
	for i in 2:
		if closing[i] or pressure[i]:
			change -= 0.14
		elif survival[i]:
			change += 0.11
	return change


func initiative(i: int) -> float:
	if survival[i]:
		return -0.087
	if closing[i] or pressure[i]:
		return 0.124
	return -0.026 if plans[i][4] == "isca" else 0.0


func spend(a, amount: float) -> void:
	var loss := minf(amount, maxf(0.0,a.stamina - 0.065))
	a.stamina -= loss
	a.stats.gas_cost += roundi(loss * 1000.0)


func track(seconds: float, space: float, pair: Array) -> void:
	if absf(space) > 0.74:
		var i := 1 if space > 0.0 else 0
		_trapped[i] += seconds
		pair[i].stats.ropes = roundi(_trapped[i])


func pivot(i: int) -> bool:
	return plans[i][5] == "pivo" or survival[i]


func cut_off(i: int) -> bool:
	return (plans[i][5] == "cerco" or pressure[i]) and not survival[i]


func smother(i: int) -> bool:
	return plans[i][5] == "amarrar" or survival[i]


## Fechar a saída exige mover ambos os pés. Sair por fora desgasta mais
## com o corpo castigado. Uma mão plantada rouba parte da mobilidade.
func legs(a, i: int) -> float:
	var base := clampf(0.51 + a.footwork * 0.005 + a.stamina * 0.16 - a.effort * 0.30
		- a.shock * 0.46 - a.body * 0.23, 0.12, 1.1)
	return base * (0.83 if plans[i][7] == "peso" else 1.0)


func shift(i: int, pair: Array, trapped: bool) -> float:
	var edge := 0.0
	if cut_off(i):
		var a = pair[i]
		edge += 0.37 * legs(a,i)
		spend(a, 0.00073 * (1.15 - a.cardio * 0.25))
	if pivot(1-i):
		edge -= 0.23 * legs(pair[1-i],1-i)
	if trapped and smother(1-i):
		edge += 0.08
	return edge


func corner_work(pair: Array, i: int, turned: bool, space: float, edge: float) -> void:
	if turned:
		pair[1-i].stats.pivots += 1
		spend(pair[1-i],0.0015)
	elif space > 0.66 and edge > 0:
		pair[i].stats.traps += 1


func referee_action(a, i: int) -> String:
	# O árbitro distingue o clinch de emergência de uma tática para
	# travar a luta. A advertência persiste até o gongo final.
	if not (a.favors("clinch") or smother(i)):
		return ""
	_held[i] += 1
	var tolerance := 2 + strict
	if _held[i] < tolerance or a.stats.deductions > 0:
		return ""
	if not a.warning:
		a.warning = true
		a.stats.warnings += 1
		return "warning"
	if a.stats.warnings == 0 or _held[i] >= tolerance + 2:
		a.stats.deductions += 1
		return "point"
	return ""


func feint_chance(i: int) -> float:
	return 0.40 if plans[i][4] == "isca" else 0.14


func feint(a, i: int, success: bool) -> void:
	a.stats.feints += 1
	a.stats.bait += int(success)
	_habits[i] = minf(1.0, _habits[i] + 0.18)
	spend(a,0.00054)


func feint_edge(i: int, a, d) -> float:
	return 0.12 * a.craft - 0.24 * _habits[i] * d.craft


func sequence(i: int, dist: int, counter: bool, fooled: bool, pick: float, fallback: Array) -> Array:
	if survival[i]:
		return ["jab_encontro","direto_recuo"] if dist < 2 else ["uppercut_curto","gancho_pivo"]
	if counter or dist == 2:
		return fallback
	_habits[i] *= 0.92
	match plans[i][4]:
		"duplo":
			if pick < 0.84:
				return ["jab_passo","jab","direto","gancho_pivo"] if pick < 0.42 else ["jab","jab_angulo","direto_corpo"]
		"tronco":
			if pick < 0.70:
				return ["jab_peito","direto_alto","gancho_figado"] if pick < 0.40 else ["jab_plexo","direto","gancho_pivo"]
		"isca":
			if fooled:
				return ["direto_cruzado","gancho_figado","uppercut"]
	return fallback


func volume(i: int) -> float:
	var extra := 0.18 if pressure[i] or closing[i] else (-0.23 if survival[i] else 0.0)
	if plans[i][7] == "peso":
		extra -= 0.072
	elif plans[i][7] == "toque":
		extra += 0.069
	return extra


func rhythm(i: int, a) -> float:
	var beat := 1.14 if plans[i][7] == "peso" else (0.89 if plans[i][7] == "toque" else 1.0)
	return beat * (1.06 - a.speed * 0.0013 + a.effort * 0.12 + a.winded * 0.12)


func opening(i: int) -> float:
	var gain := 0.076 if plans[i][7] == "peso" else (-0.022 if plans[i][7] == "toque" else 0.0)
	if pressure[i] or closing[i]:
		gain += 0.047
	return gain


func precision(i: int, a, d, kind: String, body: bool, step: int, dist: int, counter: bool) -> float:
	var jab := kind.begins_with("jab")
	var long_hand := jab or kind.begins_with("direto")
	var gain := 0.0
	if dist == 0:
		if not long_hand:
			gain -= 0.107
		elif jab:
			gain += 0.013
	elif dist == 2:
		gain += -0.067 if long_hand else 0.043
	if plans[i][7] == "peso":
		gain -= 0.014 if jab else 0.032
	elif plans[i][7] == "toque":
		gain += 0.035
	if counter:
		gain += opening(1-i) * 0.55
	if survival[1-i] and not body:
		gain -= 0.043 * legs(d,1-i)
	if pivot(1-i) and step >= 1:
		gain -= 0.025 * legs(d,1-i)
	if step == 0:
		# O defensor lê a família da primeira mão e a altura. O sinal
		# vem do que foi lançado, nunca da próxima escolha do jogador.
		var line := "jab" if jab else ("reta" if long_hand else "curva")
		if body:
			line += "_baixo"
		var memory: Dictionary = _read[i]
		gain -= 0.078 * float(memory.get(line,0.0)) * d.craft
		for key in memory:
			memory[key] *= 0.78
		memory[line] = float(memory.get(line,0.0)) + 0.22
	elif step == 1 and jab and plans[i][4] == "duplo":
		gain += 0.036 * a.craft
	gain -= 0.049 * a.winded + 0.032 * a.body
	# Quem arranca acerta mais e também fica mais fácil de acertar.
	if surging(i):
		gain += 0.08
	if surging(1-i):
		gain += 0.05
	return gain


func strength(i: int, a, jab: bool, dist: int) -> float:
	var adjustment := 1.0
	if plans[i][7] == "peso":
		adjustment += (0.07 if jab else 0.16) * legs(a,i)
	elif plans[i][7] == "toque":
		adjustment -= 0.16
	if surging(i):
		adjustment += float(drive[i])
	if jab and dist == 2:
		adjustment *= 0.77
	return adjustment * (1.0 - 0.09 * a.winded)


func expense(i: int) -> float:
	var cost := 1.29 if plans[i][7] == "peso" else (0.82 if plans[i][7] == "toque" else 1.0)
	return cost * (1.12 if closing[i] or pressure[i] else 1.0)


func count(a, d, step: int, counter: bool, landed: bool, defense: String) -> void:
	a.stats.jab_att = a.stats.jabs
	a.stats.jab_hit = a.stats.jab_landed
	a.stats.body_att = a.stats.body_thrown
	a.stats.power_att = a.stats.thrown - a.stats.jabs
	a.stats.power_hit = a.stats.landed - a.stats.jab_landed
	a.stats.counter_att += int(counter)
	a.stats.counter_hit = a.stats.counters
	a.stats.lead_hit += int(step == 0 and landed)
	if not landed:
		match defense:
			"parry": d.stats.parry += 1
			"slip", "lean", "duck", "roll", "back": d.stats.slip += 1
			"block","cover": d.stats.block += 1


## O processo de apuração não interfere nas escolhas de golpe. Todos
## privilegiam contato limpo e eficaz. Avançar sem marcar rende pouco.
func margin(j: int, a: Dictionary, b: Dictionary, baseline: float) -> float:
	var specialist := 0.0
	var attempts := maxf(1, a.thrown + b.thrown)
	match judges[j]:
		"Volume":
			specialist = float(a.landed - b.landed)
		"Impacto":
			specialist = 1.5 * (a.power - b.power) + 0.41 * (a.clean - b.clean)
		"Precisão":
			specialist = 0.56 * (a.clean-b.clean) + 0.35 * (a.landed-b.landed)
			specialist += 7.0 * (float(a.landed)/maxf(10,a.thrown) - float(b.landed)/maxf(10,b.thrown))
		"Defesa":
			specialist = 0.74 * (a.landed-b.landed)
			specialist += 7.0 * (a.slip + a.parry - b.slip - b.parry) / attempts
		"Domínio do ringue":
			specialist = 0.67 * (a.landed-b.landed) + 0.56 * (a.counters-b.counters)
			specialist += clampf((b.ropes-a.ropes)*0.021 + (a.traps-b.traps)*0.095,-1.6,1.6)
		"Contragolpe":
			specialist = 0.57 * (a.landed-b.landed) + 0.76 * (a.counters-b.counters)
	return 0.66 * baseline + 0.34 * specialist
