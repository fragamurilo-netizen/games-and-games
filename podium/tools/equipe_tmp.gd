extends Node
const E = preload("res://scripts/sports/equipe_pista.gd")
func dots(f: float, n: int) -> Array:
	var d := []
	for k in n:
		var q := {}
		for m: String in ["puxa", "resiste", "larga", "roda", "ritmo", "frio"]:
			q[m] = f
		d.append(q)
	return d
func _ready() -> void:
	for esc: float in [0.97, 0.985, 1.0, 1.015, 1.03, 1.05]:
		var l := []
		for sd in 4:
			var e := E.new()
			e.monta(range(4), dots(0.75, 4), false, false, 0.0, 2000.0, 1.9, sd + 3, 0.0, 1.0, 1.2)
			e.base *= esc
			e.alvo = e.base
			l.append(snappedf(e.corre(0.15), 0.01))
		print("base x%.3f %s" % [esc, l])
	for pl: Array in [[1,1,1,1],[2,2,2,2],[3,3,3,3],[4,4,4,4]]:
		var e := E.new()
		e.monta(range(4), dots(0.75, 4), false, false, 0.0, 2000.0, 1.9, 3, 0.0, 1.0, 1.2)
		e.plano = pl
		print("plano ", pl, " ", snappedf(e.corre(0.15), 0.01), " trocas ", e.trocas.size())
	for rec: float in [2.0, 2.4, 2.8, 3.2, 3.6, 4.0, 4.6]:
		var l := []
		for arr: float in [20.0, 35.0, 50.0, 65.0, 80.0, 95.0, 110.0]:
			var e := E.new()
			e.monta(range(3), dots(0.75, 3), false, true, 0.0, 750.0, 1.0, 3, 0.0, 1.0, 1.2)
			e.solta = 0.15
			e.t = 0.15
			while e.tempo < 0.0 and e.t < 70.0:
				var c: Dictionary = e.pensa(0.05)
				var falta: float = (e.ponta() + 1) * E.VOLTA - e.feito(e.ponta())
				c["recuo"] = rec
				c["ataca"] = falta < arr
				c["abre"] = falta < -0.5
				e.passo(0.05, c)
			l.append(snappedf(e.tempo, 0.01))
		print("recuo %.1f: %s" % [rec, l])
	for senta: float in [8.0, 10.0, 11.0, 12.0, 13.0, 14.0, 16.0]:
		var e := E.new()
		e.monta(range(3), dots(0.75, 3), false, true, 0.0, 750.0, 1.0, 3, 0.0, 1.0, 1.2)
		e.solta = 0.15
		e.t = 0.15
		while e.tempo < 0.0 and e.t < 70.0:
			var c: Dictionary = e.pensa(0.05)
			c["tudo"] = e.ponta() == 0 and e.c[0].v < senta
			e.passo(0.05, c)
		print("senta %.0f: %.2f" % [senta, e.tempo])
	get_tree().quit()
