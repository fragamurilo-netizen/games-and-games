class_name FightDamage
extends RefCounted
## Um retrato por lado no instante do lance, antes do trabalho do corner.
## Índices de exposição de 0 a 100, não são porcentagens de saúde nem volume em ml.
## A ordem é também o formato compacto que vai para a carreira.
enum { HEAD, BODY, LEGS, SWELL, CUT, FLOW, PEAK, BROW, CHEEK, NOSE, LIP, TREND, SOURCE }
const SITES := [Vector2(0.62, 0.38), Vector2(0.65, -0.12), Vector2(0.89, -0.27), Vector2(0.78, -0.49)]
const NAMES := ["Supercílio", "Maçã do rosto", "Nariz", "Lábio"]


## Distribui o corte sem consumir o sorteio da luta. Golpes retos atingem mais o nariz,
## os ascendentes o lábio, os arcos a região do olho. Cortes no mesmo ponto se somam.
static func location(kind: String, contacts: int) -> int:
	if kind.begins_with("cotovelada") or kind == "martelo":
		return 1 if contacts % 4 == 0 else 0
	if kind.begins_with("jab") or kind.begins_with("direto") or kind in ["soco", "superman"]:
		return 0 if contacts % 3 == 0 else 2
	if kind.begins_with("joelhada") or kind.begins_with("uppercut"):
		return 2 if contacts % 3 == 0 else 3
	return 1 if contacts % 2 == 0 else 0


static func index_of(value: float, scale: float = 1.0) -> int:
	return clampi(roundi(value * 100.0 / scale), 0, 100)


static func snapshot(st: Dictionary) -> Array:
	# Mesma referência dos golpes no corpo e na perna, do exame do olho e do corte.
	var cuts: Array = st["sites"]
	return [index_of(st["head"], 2.5), index_of(st["body"], 1.3), index_of(st["legs"], 1.5),
		index_of(st["swell"], 1.5), index_of(st["cut"], 1.05), index_of(st["bleed"]), index_of(st["peak"]),
		index_of(cuts[0]), index_of(cuts[1]), index_of(cuts[2]), index_of(cuts[3]), st["trend"].duplicate(), st["source"]]


## O pior foco domina a leitura. Os outros também pesam, sem saturar a barra três vezes.
static func overall(v: Array) -> int:
	var worst := maxi(v[HEAD], maxi(v[BODY], v[LEGS]))
	return mini(100, worst + roundi(0.2 * (int(v[HEAD]) + int(v[BODY]) + int(v[LEGS]) - worst)))
