extends RefCounted
## O cálculo do camp é puro. Mudar o contrato ou comparar dois rivais não
## treina o atleta, não cobra a equipe e não avança o sorteio do circuito.

const Match := preload("res://scripts/systems/boxing_match.gd")
const Weeks := preload("res://scripts/systems/boxing_weeks.gd")
const POLICIES := {"coach":"Adaptar", "keep":"Manter", "late":"Arrancada"}
const POLICY_INFO := {
	"coach":"O técnico lê os acertos, o gás e os danos de cada round para mudar o plano.",
	"keep":"Repita a estratégia ensaiada. O técnico ainda decide o cuidado do intervalo.",
	"late":"Poupe nas primeiras trocas. No terço final, pressione se precisar buscar a luta."}
const DRILLS := {"jab":"Jab e saída", "inside":"Curta distância", "counter":"Resposta"}
const FINISH := {"rest":"Descarga", "timing":"Precisão", "hard":"Sparring duro"}
const STAFF := {"gym":"Equipe local", "coach":"Técnico", "physio":"Fisioterapia"}
const WORK := {"jab":["maos","movimentacao"], "inside":["forca","potencia"], "counter":["defesa","qi"]}
const TACTICS := {
	"distancia":["movel","medido","O jab pontua de longe. Menos combinações e menor iniciativa."],
	"pressao":["alta","forte","Feche as saídas. O volume alto consome o fôlego mais cedo."],
	"contra":["movel","regular","Espere a entrada para responder. Um rival cauteloso pode ditar o ritmo."],
	"corpo":["fechada","regular","Ataque o tronco para reduzir o gás do rival. A cabeça fica mais exposta."],
	"equilibrado":["movel","regular","Preserve o estilo natural e varie a altura dos ataques."],
	"clinch":["alta","medido","Interrompa a troca. Amarrar repetidamente pode custar um ponto."]}
const INTEL := {
	"distancia":"O rival pontua de fora. Corte a saída lateral antes de atacar.",
	"pressao":"O rival avança em séries. Saia da linha depois do primeiro golpe.",
	"contra":"O rival espera o erro. Use fintas e evite séries longas.",
	"corpo":"O rival procura as costelas. Feche os cotovelos e responda por cima.",
	"equilibrado":"O rival alterna os alvos. Teste a distância com jabs antes de entrar."}


static func scout(a: Fighter, b: Fighter, rounds: int) -> Dictionary:
	var rival := String(b.look.bx_style)
	var gap := a.reach_cm - b.reach_cm
	var plan := "equilibrado"
	var reason := "Sem vantagem clara de alcance. Comece no estilo natural."
	if gap >= 5 and a.a("movimentacao") + 7 >= b.a("movimentacao"):
		plan = "distancia"
		reason = "Você tem %d cm a mais de alcance e pés para sustentar a distância." % gap
	elif rival == "pressao" or (a.a("qi") - b.a("qi") > 6 and gap > -6):
		plan = "contra"
		reason = "Busque o contragolpe na entrada e evite disputar volume."
	elif rounds >= 8 and b.a("cardio") < a.a("cardio") - 3:
		plan = "corpo"
		reason = "Seu cardio é melhor. O ataque ao corpo pode render nos rounds finais."
	elif gap <= -5 or rival == "distancia":
		plan = "pressao"
		reason = "Encurte atrás do jab e não pare na média distância."
	elif rival == "contra":
		plan = "distancia"
		reason = "Diminua o volume para não oferecer tantas respostas."
	var drill := {"equilibrado":"jab", "pressao":"inside", "distancia":"jab", "contra":"counter", "corpo":"inside"}
	return {"plan":plan, "drill":drill[plan], "reason":reason, "threat":INTEL[rival],
		"power":roundi(100.0 * b.record.ko_w / maxi(1, b.record.w)), "gap":gap}


static func order(plan: String) -> String:
	return Match.command(plan, TACTICS[plan][0], TACTICS[plan][1], "folego")


## A ordem usa somente a leitura do próprio canto. As papeletas e os
## comandos do rival continuam indisponíveis antes do veredito.
static func next_order(prep: Dictionary, engine) -> String:
	var initial := order(prep.plan)
	if engine.round_no == 0:
		return initial
	if engine.pro and prep.get("policy","coach") == "coach":
		return engine.suggest(0).order
	var reading: Dictionary = engine.read_corner(0)
	var coach := Match.instructions(reading.order)
	var fields := Match.instructions(initial)
	match prep.get("policy","coach"):
		"keep":
			return Match.command(fields[0],fields[1],fields[2],coach[3])
		"late":
			if reading.reason == "recuperar":
				return reading.order
			if engine.round_no * 3 < engine.rounds:
				return Match.command(fields[0],coach[1],"medido",coach[3])
			if engine.round_no * 3 >= engine.rounds * 2 and reading.trend <= 0:
				return Match.command("pressao",coach[1],"forte",coach[3])
	return reading.order


static func valid(p: Variant) -> bool:
	return p is Dictionary and DRILLS.has(p.get("drill")) and FINISH.has(p.get("finish")) \
		and STAFF.has(p.get("staff")) and TACTICS.has(p.get("plan")) and POLICIES.has(p.get("policy","coach")) \
		and Weeks.valid(p)


static func fee(gross: int, staff: String) -> int:
	if staff == "gym":
		return 0
	return roundi((240.0 if staff == "physio" else 380.0) + gross * (0.032 if staff == "physio" else 0.055))


static func valid_row(row: Dictionary) -> bool:
	if not row.has("prep"):
		return not row.has("advance") and not row.has("fatigue")
	if not valid(row.prep) or not row.get("advance") is int or not row.get("cost") is int:
		return false
	var load_value: Variant = row.get("fatigue", 0)
	return row.advance == fee(row.gross, row.prep.staff) and row.advance <= row.cost \
		and load_value is int and load_value >= 0 and load_value <= 7


static func calculate(f: Fighter, row: Dictionary, base: Array, p: Dictionary, development: float, form: int, debt: int, limit := 0.0) -> Dictionary:
	var weeks := int(row.weeks)
	var first := maxi(2, floori(weeks * 0.5))
	var last := 2 if weeks >= 10 else 1
	var volume := development * (1.27 if p.staff == "coach" else 1.0)
	# O repouso médico ocorre antes da primeira sessão. A fisioterapia e
	# o tempo de camp absorvem uma parte da carga trazida da última luta.
	var fatigue := maxi(0, debt - (3 if weeks == 12 else (1 if weeks == 8 else 0)) - (3 if p.staff == "physio" else 0))
	var schedule := {}
	var weights := {}
	if p.has("cut"):
		schedule = Weeks.project(f.natural_kg,limit,weeks,p,fatigue)
		if schedule.is_empty():
			return {}
		weights = Weeks.weights(schedule.work,weeks,base,WORK[p.drill])
		if p.cut == "gradual":
			volume *= 0.90
		elif p.cut == "late":
			volume *= 1.08
	else:
		# Contratos anteriores ao calendário mantêm as proporções dos blocos.
		for key: String in base:
			weights[key] = 0.68
		for key: String in WORK[p.drill]:
			weights[key] = float(weights.get(key, 0.0)) + 0.32
		if p.finish == "hard":
			weights.defesa = float(weights.get("defesa",0.0)) + 0.38
			weights.velocidade = float(weights.get("velocidade",0.0)) + 0.38
	var gains := {}
	for key: String in weights:
		if weights[key] <= 0.0:
			continue
		var value := f.a(key)
		var delta := (2.3 if value < f.potential else 0.45) * volume * float(weights[key])
		gains[key] = snappedf(minf(99.0, value + delta) - value, 0.01)
	var fresh := form - fatigue + (1 if p.staff == "physio" else 0)
	var boost := {}
	match p.drill:
		"jab": boost = {"maos":2, "movimentacao":2}
		"inside": boost = {"potencia":3, "clinch":2}
		"counter": boost = {"defesa":2, "qi":2}
	if not schedule.is_empty():
		if schedule.work.tech == 0:
			boost.clear()
		fresh -= int(schedule.training.strain) + int(schedule.weigh.penalty)
		if p.cut == "light":
			boost.movimentacao = int(boost.get("movimentacao",0)) + 2
			boost.potencia = int(boost.get("potencia",0)) - 2
		elif p.cut == "mass":
			boost.forca = 2
			boost.potencia = int(boost.get("potencia",0)) + 1
			fresh -= 2
	match p.finish:
		"hard": fresh -= 4
		"rest": fresh += 3
		"timing":
			boost.maos = int(boost.get("maos",0)) + 2
			boost.qi = int(boost.get("qi",0)) + 2
	boost.cardio = fresh
	boost.velocidade = fresh
	var advance := fee(row.gross, p.staff)
	var estimate := {"gains":gains, "boost":boost, "advance":advance, "fatigue":fatigue,
		"blocks":[first, weeks - first - last, last], "net":int(row.gross) - int(row.cost) - advance}
	if not schedule.is_empty():
		estimate.weigh = schedule.weigh
		estimate.training = schedule.training
	return estimate


static func carry(row: Dictionary, result: Dictionary) -> int:
	var damage: Array = result.get("damage", [0.0,0.0])
	var stamina: Array = result.get("stamina", [1.0,1.0])
	var value := roundi(float(damage[0]) * 4.0 + (1.0 - float(stamina[0])) * 2.0)
	value += int(row.get("training",{}).get("carry",0))
	if row.prep.finish == "hard":
		value += 2
	if row.prep.staff == "physio":
		value -= 1
	return clampi(value, 0, 7)
