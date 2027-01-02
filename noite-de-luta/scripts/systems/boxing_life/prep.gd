extends RefCounted
## Camp: as semanas entre a assinatura e a balança. Cada semana tem um trabalho, cada
## trabalho mexe em coisas que o jogador vê: gás, ritmo, leitura do rival, desgaste e peso.

const KINDS: Array[String] = ["fisico", "tecnica", "sparring", "estudo", "descanso"]
## Efeito de uma semana: gás, ritmo, leitura, desgaste, parte do peso perdido.
const EFFECT := {
	"fisico": [9.0, 1.0, 0.0, 13.0, 1.15],
	"tecnica": [3.5, 5.0, 6.0, 5.0, 0.9],
	"sparring": [5.0, 13.0, 8.0, 17.0, 1.05],
	"estudo": [-1.0, 1.0, 22.0, -5.0, 0.7],
	"descanso": [-3.0, -3.0, 2.0, -26.0, 0.55]}
## Foco: o que fica para sempre, o que ajuda naquela noite e o plano que nasce dele.
const FOCUS := {
	"jab": [["maos", "movimentacao"], {"maos": 2, "movimentacao": 2}, "distancia"],
	"curta": [["potencia", "forca"], {"potencia": 2, "clinch": 2}, "pressao"],
	"contra": [["defesa", "qi"], {"defesa": 2, "qi": 2}, "contra"],
	"tronco": [["forca", "cardio"], {"forca": 2, "cardio": 2}, "corpo"],
	"rapidez": [["velocidade", "maos"], {"velocidade": 3, "maos": 1}, "equilibrado"],
	"escudo": [["defesa", "movimentacao"], {"defesa": 3, "movimentacao": 1}, "distancia"]}
## Reforços que se paga para ter no camp: custo fixo, parte da bolsa e o que melhora.
const EXTRAS := {
	"parceiros": [250, 0.025, "ritmo"], "preparador": [300, 0.02, "gas"], "video": [150, 0.01, "leitura"],
	"nutri": [200, 0.012, "peso"], "fisio": [220, 0.015, "carga"], "altitude": [1400, 0.03, "gas"]}
const DIETS := {"gradual": 1.1, "regular": 1.0, "tardia": 0.72}


static func suggest(weeks: int, load: float, ready: bool) -> Array:
	var out: Array = []
	if weeks <= 2:
		for i in weeks:
			out.append("estudo" if i == 0 and weeks == 2 else "descanso")
		return out
	for i in weeks:
		var left := weeks - 1 - i
		if left == 0:
			out.append("descanso")
		elif left == 1:
			out.append("estudo" if weeks < 6 else "tecnica")
		elif i < int(weeks * 0.34):
			out.append("fisico" if i % 2 == 0 or not ready else "tecnica")
		else:
			out.append(["sparring", "tecnica", "sparring", "estudo"][i % 4])
	if load > 45.0 and weeks >= 6:
		out[0] = "descanso"
	return out


static func open(weeks: int, focus: String, card: Dictionary, limit: float) -> Dictionary:
	return {"weeks": weeks, "done": 0, "focus": focus, "plan": suggest(weeks, float(card.load), float(card.gas) > 66.0),
		"diet": "regular", "extras": [], "limit": limit, "start": float(card.kg)}


static func extra_cost(key: String, purse: int) -> int:
	return roundi((int(EXTRAS[key][0]) + purse * float(EXTRAS[key][1])) / 10.0) * 10


static func _boost(camp: Dictionary, what: String) -> float:
	var v := 1.0
	for key: String in camp.get("extras", []):
		if EXTRAS[key][2] == what:
			v += 0.24
	return v


## Uma semana de treino. `teach` é o nível do treinador (0 a 1), `luck` o acaso da semana.
static func week(card: Dictionary, camp: Dictionary, kind: String, teach: float, steady: float) -> Dictionary:
	var fx: Array = EFFECT[kind]
	var tired := clampf((float(card.load) - 48.0) * 0.016, 0.0, 0.6)
	var use := (1.0 - tired) * steady
	card.gas = clampf(float(card.gas) + _toward(float(card.gas), fx[0] * _boost(camp, "gas")) * use, 20.0, 100.0)
	card.ritmo = clampf(float(card.ritmo) + _toward(float(card.ritmo), fx[1] * _boost(camp, "ritmo")) * use, 20.0, 100.0)
	card.leitura = clampf(float(card.leitura) + _toward(float(card.leitura), fx[2] * (0.75 + teach * 0.6) * _boost(camp, "leitura")) * use, 0.0, 100.0)
	card.load = clampf(float(card.load) * (0.9 if _boost(camp, "carga") <= 1.0 else 0.84) + fx[3] + float(card.get("shift", 0.0)), 0.0, 100.0)
	var limit := float(camp.get("limit", 0.0))
	if limit > 0.0:
		var left := maxi(1, int(camp.weeks) - int(camp.done))
		var need := maxf(0.0, float(card.kg) - limit * 1.022)
		var drop := minf(limit * 0.0125, need / left * 1.25) * float(fx[4]) * float(DIETS.get(camp.get("diet", "regular"), 1.0)) * _boost(camp, "peso")
		card.kg = maxf(limit * 1.005, float(card.kg) - drop)
	camp.done = int(camp.done) + 1
	return {"use": use, "tired": tired}


static func _toward(now: float, gain: float) -> float:
	return gain * (1.0 - now / 125.0) * 1.6 if gain > 0.0 else gain


## Projeção até a balança com o plano atual, para a tela mostrar antes de o jogador decidir.
static func project(card: Dictionary, camp: Dictionary, teach: float, steady: float) -> Dictionary:
	var c := card.duplicate(true)
	var p := camp.duplicate(true)
	for i in range(int(p.done), int(p.weeks)):
		week(c, p, String((p.plan as Array)[i]), teach, steady)
	return {"gas": c.gas, "ritmo": c.ritmo, "leitura": c.leitura, "load": c.load, "kg": c.kg, "scale": scale(float(c.kg), float(p.limit))}


## Corte final na água: até 4,2% do peso em poucos dias. Devolve peso na balança, excesso e castigo.
static func scale(kg: float, limit: float) -> Dictionary:
	if limit <= 0.0:
		return {"kg": snappedf(kg, 0.1), "over": 0.0, "tax": 0.0, "night": kg}
	var floor_kg := kg * (1.0 - 0.042)
	var on := maxf(minf(kg, limit), floor_kg)
	var cut := maxf(0.0, kg - on) / kg
	return {"kg": snappedf(on, 0.1), "over": snappedf(maxf(0.0, on - limit), 0.1), "tax": maxf(0.0, cut - 0.018) * 260.0, "night": on + (kg - on) * 0.85}


## O que o camp vira na noite: pontos somados aos atributos do boxeador.
static func night(card: Dictionary, camp: Dictionary, weigh: Dictionary) -> Dictionary:
	var boost := {}
	var gas := (float(card.gas) - 72.0) * 0.2
	var rhythm := (float(card.ritmo) - 66.0) * 0.12
	var tired := maxf(0.0, float(card.load) - 32.0) * 0.14
	var mood := (float(card.moral) - 55.0) * 0.07
	boost.cardio = gas - tired * 1.3 - float(weigh.get("tax", 0.0))
	boost.velocidade = rhythm + gas * 0.35 - tired - float(weigh.get("tax", 0.0)) * 0.5
	boost.maos = rhythm
	boost.defesa = rhythm * 0.8 + float(card.leitura) * 0.035
	boost.qi = float(card.leitura) * 0.055 + mood * 0.5
	boost.movimentacao = gas * 0.3 - tired * 0.8
	boost.queixo = -float(weigh.get("tax", 0.0)) * 0.6 - maxf(0.0, float(card.head) - 25.0) * 0.12
	boost.coracao = mood
	boost.potencia = -tired * 0.5 - float(card.hand) * 0.05
	if int(camp.get("done", 0)) >= 3:
		var extra: Dictionary = FOCUS[camp.focus][1]
		for key: String in extra:
			boost[key] = float(boost.get(key, 0.0)) + float(extra[key])
	return boost


## Semana sem luta marcada: mantém a forma ou relaxa.
static func idle(card: Dictionary, effort: float) -> void:
	card.gas = lerpf(float(card.gas), 48.0 + effort * 22.0, 0.14)
	card.ritmo = lerpf(float(card.ritmo), 34.0 + effort * 20.0, 0.16)
	card.leitura = 0.0
	card.load = maxf(6.0, float(card.load) - 11.0 + effort * 5.0)
