extends Node
## Tempos das equipes de pista fora da tela, por nível: confere trocas, fôlego e marcas da perseguição e da velocidade.
const E = preload("res://scripts/sports/equipe_pista.gd")

func _ready() -> void:
	for vel: bool in [false, true]:
		for fem: bool in [false, true]:
			for f: float in [0.55, 0.65, 0.8, 0.92]:
				var l := []
				var det := ""
				var t0 := Time.get_ticks_msec()
				for sd in 4:
					var r := RandomNumberGenerator.new()
					r.seed = sd * 77 + 5
					var d := []
					for k in 4 - int(vel):
						var q := {}
						for n: String in ["puxa", "resiste", "larga", "roda", "ritmo", "frio"]:
							q[n] = clampf(f + r.randfn(0.0, 0.07), 0.1, 1.0)
						d.append(q)
					var e := E.new()
					e.monta(range(d.size()), d, fem, vel, 0.0, 750.0 if vel else 2000.0, 1.0 if vel else 1.9, sd + 1)
					l.append(snappedf(e.corre(0.2), 0.01))
					det += " | " + ("%s inf%s" % [e.saidas.map(func(x: float) -> float: return snappedf(x, 0.1)), e.infracao] if vel else "base %.1f trocas %d fol %s" % [e.base * 3.6, e.trocas.size(), e.c.map(func(b: RefCounted) -> float: return snappedf(b.folego(), 0.01))])
					if sd == 0:
						det += " par %s" % [e.parciais.map(func(x: float) -> float: return snappedf(x, 0.1))]
				print("%s %s f=%.2f %s %d ms%s" % ["vel" if vel else "pers", "F" if fem else "M", f, l, Time.get_ticks_msec() - t0, det])
	get_tree().quit()
