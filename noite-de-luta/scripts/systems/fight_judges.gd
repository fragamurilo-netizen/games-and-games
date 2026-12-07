class_name FightJudges
extends RefCounted
## Elenco fictício estável. Os critérios não mudam quando o mesmo juiz volta a trabalhar.
## O painel e seus coeficientes ficam no resultado, inclusive após atualizar o jogo.

const ROSTER := [
	["brandao", "A. Brandão", 1.03, 0.98, 0.30, 0.90],
	["okafor", "D. Okafor", 0.98, 1.04, 0.28, 1.00],
	["lindqvist", "M. Lindqvist", 1.00, 1.00, 0.24, 0.75],
	["tavares", "R. Tavares", 1.04, 0.97, 0.32, 1.15],
	["yamada", "S. Yamada", 0.97, 1.03, 0.26, 0.80],
	["castellano", "J. Castellano", 1.02, 1.01, 0.25, 1.05],
	["novak", "P. Novak", 0.99, 1.02, 0.29, 0.95],
	["mwangi", "H. Mwangi", 1.01, 0.99, 0.27, 0.85],
]


static func panel(seed_value: int) -> Array:
	var draw := RandomNumberGenerator.new()
	draw.seed = seed_value
	var available := ROSTER.duplicate()
	var out: Array = []
	for _i in 3:
		var at := draw.randi_range(0, available.size() - 1)
		var row: Array = available.pop_at(at)
		out.append({"id": row[0], "name": row[1], "st": row[2], "gr": row[3], "ag": row[4], "noise": row[5]})
	return out
