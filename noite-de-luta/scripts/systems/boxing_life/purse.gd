extends RefCounted
## Dinheiro do boxe: quanto vale uma luta e o que sobra dela. Os valores seguem as
## medianas da Comissão da Califórnia, as tabelas das entidades e relatos de boxeadores
## (fontes em docs/CARREIRA_BOXE.md).

const Atlas := preload("res://scripts/systems/boxing_life/atlas.gd")

## Peso de bilheteria de cada categoria, na ordem de `DIVISIONS`.
const DRAW: Array[float] = [0.85, 1.3, 1.55, 1.35, 1.0, 2.3, 0.4, 0.5, 0.3, 0.33, 0.42, 0.5, 0.62, 0.72, 0.95, 1.1, 1.05, 1.25, 0.75, 0.36, 0.38]
const SMALL := {4: 1500, 6: 3600, 8: 7200, 10: 19000, 12: 42000}
## País pequeno paga pouco na luta pequena; a mundial paga igual em toda parte.
const LOCAL := {"USA": 1.0, "ENG": 1.0, "SCO": 0.95, "WAL": 0.95, "IRL": 0.95, "JPN": 0.95, "GER": 0.9, "FRA": 0.9,
	"CAN": 0.9, "AUS": 0.9, "KSA": 1.3, "UAE": 1.2, "ITA": 0.7, "ESP": 0.65, "MEX": 0.55, "PUR": 0.7, "KAZ": 0.6, "POL": 0.6}
const TRAINER := 0.1
const CUTMAN := 0.02
const SANCTION := 0.03
const BELT := 1500


static func local_rate(nation: String) -> float:
	return float(LOCAL.get(nation, 0.42))


static func star_rate(fame: float) -> float:
	return (0.65 + fame / 75.0) * (1.0 if fame < 58.0 else exp((fame - 58.0) / 13.5))


## Bolsa de um lado. `rank` é a posição mundial (0 = campeão).
static func base(d: int, rounds: int, rank: int, fame: float, kind: String, nation: String, pay: float) -> int:
	var value := float(SMALL.get(rounds, 9000))
	var big := true
	match kind:
		"campeao": value = 640000.0
		"desafio": value = 330000.0
		"vago": value = 260000.0
		"eliminatoria": value = 190000.0
		_:
			if rank <= 4:
				value = maxf(value, 150000.0)
			elif rank <= 10:
				value = maxf(value, 76000.0)
			elif rank <= 15:
				value = maxf(value, 42000.0)
			elif rank <= 40:
				value = maxf(value, 21000.0)
				big = false
			else:
				big = false
	var rate := star_rate(fame) * pay
	if big:
		rate *= DRAW[d]
	else:
		rate *= (0.55 + DRAW[d] * 0.45) * local_rate(nation)
	return tidy(value * rate)


## Arredonda como um contrato: 1.250, 18.500, 240.000.
static func tidy(value: float) -> int:
	var step := 50
	if value >= 1000000.0:
		step = 50000
	elif value >= 100000.0:
		step = 5000
	elif value >= 10000.0:
		step = 500
	elif value >= 2000.0:
		step = 100
	return maxi(200, roundi(value / step) * step)


static func sanction(gross: int, belts: int, minor: int) -> int:
	var total := 0
	for i in belts:
		total += clampi(roundi(gross * (SANCTION if belts < 3 else 0.02)), 1500, 200000) + BELT / 3
	if minor > 0:
		total += maxi([0, 200, 600, 1000][minor], roundi(gross * 0.02))
	return total


static func tax_rate(gross: int) -> float:
	return 0.0 if gross < 2500 else (0.11 if gross < 15000 else (0.19 if gross < 90000 else (0.25 if gross < 600000 else 0.3)))


## O contracheque: cada desconto numa linha, na ordem em que a comissão paga.
## `terms`: {"manager": 0.0..0.33, "trainer": 0.1, "camp": custo do camp, "tickets": comissão, "fine": multa}
static func slip(deal: Dictionary, won: bool, terms: Dictionary) -> Dictionary:
	var gross := int(deal.get("purse", 0))
	var bonus := int(deal.get("win", 0)) if won else 0
	var tickets := int(terms.get("tickets", 0))
	var total := gross + bonus + tickets
	var lines: Array = []
	lines.append(["bolsa", gross])
	if bonus > 0:
		lines.append(["vitoria", bonus])
	if tickets > 0:
		lines.append(["ingressos", tickets])
	var fine := roundi(gross * float(terms.get("fine", 0.0)))
	if fine > 0:
		lines.append(["multa", -fine])
		total -= fine
	var cuts: Array = [["treinador", float(terms.get("trainer", TRAINER))], ["empresario", float(terms.get("manager", 0.0))],
		["cutman", CUTMAN if int(deal.rounds) >= 8 else 0.0]]
	var out := 0
	for cut: Array in cuts:
		var value := roundi(total * float(cut[1]))
		if value > 0:
			lines.append([cut[0], -value])
			out += value
	var fee := sanction(gross, (deal.get("belts", []) as Array).size(), int(deal.get("minor_level", 0)))
	if fee > 0:
		lines.append(["entidade", -fee])
		out += fee
	var exams := 120 if int(deal.rounds) <= 6 else (380 if int(deal.rounds) <= 10 else 900)
	lines.append(["exames", -exams])
	out += exams
	if int(terms.get("camp", 0)) > 0:
		lines.append(["camp", -int(terms.camp)])
		out += int(terms.camp)
	var tax := roundi(maxf(0.0, total - out) * tax_rate(total))
	if tax > 0:
		lines.append(["imposto", -tax])
		out += tax
	return {"gross": total, "lines": lines, "net": total - out}


## Dia de leilão: cada promotora entrega um envelope. Ganha o maior.
static func bids(rng: RandomNumberGenerator, houses: Array, worth: int) -> Array:
	var out: Array = []
	for h: int in houses:
		var size := float(Atlas.HOUSES[h][Atlas.H_SIZE])
		out.append([h, tidy(worth * (0.55 + size * 0.11) * rng.randf_range(0.8, 1.35))])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


## Divisão do leilão: 65/35 para o campeão, 85/15 contra desafiante fora do topo, 50/50 no vago.
static func split(champion: bool, rank: int, vacant: bool) -> float:
	if vacant:
		return 0.5
	var main := 0.65 if rank <= 2 else (0.75 if rank <= 6 else 0.85)
	return main if champion else 1.0 - main
