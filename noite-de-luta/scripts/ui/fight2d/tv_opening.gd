extends RefCounted
## O relógio da abertura da luta na transmissão com cortes (4.63). O palco segue contando a apresentação de 0 a 1, que é o
## que decide vozes, placas e poses; aqui cada trecho ganha os segundos que ele tem na TV. Quem monta as cenas é
## `tv_intro_3d.gd`.

## A ficha dos dois em tela cheia e depois o locutor no centro: as falas dele saem nestes instantes.
const CARD := 4.4
const HOST := 5.3
const FIRST_LINE := 0.45
const SHOUT := 2.45
## [até onde vai o trecho, nome, segundos na luta principal e na co-principal, segundos no resto da noite].
const PLAN := [[0.22, "azul", 6.8, 5.2], [0.44, "vermelho", 7.2, 5.4], [0.50, "juiz", 2.4, 0.0], [0.68, "centro", 2.9, 2.7],
	[0.775, "encarada", 6.2, 4.0], [0.86, "luvas", 2.1, 2.0], [0.94, "placa", 3.0, 1.1], [1.0, "sinal", 3.0, 2.7]]


static func _span(e: Array, full: bool) -> float:
	return float(e[2 if full else 3])


## O andamento depois de `dt` segundos. Trecho que não vai ao ar é pulado.
static func advance(p: float, dt: float, full: bool) -> float:
	var from := 0.0
	for e: Array in PLAN:
		var to := float(e[0])
		if p < to - 0.000001:
			var span := _span(e, full)
			if span > 0.0:
				var rate := (to - from) / span
				if dt * rate < to - p:
					return p + dt * rate
				dt -= (to - p) / rate
			p = to
		from = to
	return p


## Em que trecho está: {name, t, span, since}. `since` conta desde o fim do locutor.
static func where(p: float, full: bool) -> Dictionary:
	var from := 0.0
	var since := 0.0
	for e: Array in PLAN:
		var to := float(e[0])
		var span := _span(e, full)
		if p < to - 0.000001 and span > 0.0 or e == PLAN[-1]:
			var t := clampf((p - from) / (to - from), 0.0, 1.0) * span
			return {"name": e[1], "t": t, "span": span, "since": since + t}
		since += span
		from = to
	return {}


## Quantos segundos a apresentação inteira dura, com a ficha e o locutor.
static func total(full: bool) -> float:
	var sum := CARD + HOST
	for e: Array in PLAN:
		sum += _span(e, full)
	return sum
