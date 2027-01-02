extends RefCounted
## Resultado rápido das lutas que o jogador não vê. A curva de quem vence é a do motor
## de boxe; a de nocaute vem das disputas mundiais reais de cada categoria.

const Pug := preload("res://scripts/systems/boxing_life/pug.gd")
enum {DU, DM, DD, KO, TKO, DRAW}
const METHOD: Array[String] = ["DU", "DM", "DD", "KO", "TKO", "EMP"]
## Inclinação da curva do motor, por ponto de nível, numa luta de 10 assaltos.
const SLOPE := 0.2986
## Parte das disputas mundiais que acaba antes do fim, na ordem de `DIVISIONS`.
const STOPS: Array[float] = [0.504, 0.489, 0.519, 0.541, 0.541, 0.605, 0.21, 0.19, 0.435, 0.487,
	0.472, 0.424, 0.492, 0.539, 0.502, 0.561, 0.477, 0.448, 0.567, 0.21, 0.20]
const LENGTH := {3: 0.34, 4: 0.6, 6: 0.77, 8: 0.9, 10: 0.97, 12: 1.0}


static func edge(gap: float, rounds: int) -> float:
	return 1.0 / (1.0 + exp(-SLOPE * sqrt(rounds / 10.0) * gap))


## Devolve [vencedor (0, 1 ou -1), método, assalto].
static func run(a, b, rounds: int, rng: RandomNumberGenerator, home: float = 0.0) -> Array:
	var gap: float = a.skill - b.skill + home + rng.randfn(0.0, 2.2) + (b.wear - a.wear) * 0.04
	if rng.randf() < 0.004 + 0.034 * exp(-gap * gap * 0.04):
		return [-1, DRAW, rounds]
	var side := 0 if rng.randf() < edge(gap, rounds) else 1
	var x = a if side == 0 else b
	var y = b if side == 0 else a
	var lead := clampf(gap if side == 0 else -gap, -10.0, 26.0)
	var risk: float = STOPS[a.div] * float(LENGTH.get(rounds, 0.9))
	risk *= 0.79 + 0.021 * lead + 0.019 * (x.punch() - y.chin()) + y.wear * 0.006
	if rng.randf() < clampf(risk, 0.04, 0.93):
		var at := 1 + int(rounds * pow(rng.randf(), 0.72 + maxf(0.0, lead) * 0.045))
		return [side, KO if rng.randf() < 0.42 else TKO, mini(at, rounds)]
	var close := exp(-absf(gap) * 0.28)
	var roll := rng.randf()
	return [side, DD if roll < 0.24 * close else (DM if roll < 0.34 * close else DU), rounds]
