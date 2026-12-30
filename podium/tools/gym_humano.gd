extends Node
## bash tools/run.sh gym_humano: pessoa no teclado: reage com atraso e só aperta tudo ou nada. Mede queda e qualidade por manejo da rítmica.
func _ready() -> void:
	for at in [0, 9, 13, 17]:
		for k: String in ["arco", "bola"]:
			for pl in 3:
				var f := {}
				var q := {}
				for j in 60:
					var p := GymPerf.make(k, [pl, pl, pl, pl, pl], 500 + j, 1.0, 0.85, false) as GymRit
					var fila: Array = []
					var n := 0
					while not p.done and n < 6000:
						var c := p.ai()
						n += 1
						if p.st == "faz" and str(p.e["t"]) in ["rolo", "palma", "gira"]:
							var d: Vector2 = c[2]
							fila.append(Vector2(signf(d.x) if absf(d.x) > 0.3 else 0.0, signf(d.y) if absf(d.y) > 0.3 else 0.0))
							while fila.size() > at + 1:
								fila.pop_front()
							c[2] = fila[0]
						else:
							fila = []
						p.set_in(c[0], c[1], c[2])
						p.step(1.0 / 60.0)
					for e: Dictionary in p.E:
						var t := str(e["t"]) + str(e["sl"])
						if e.has("f"):
							f[t] = float(f.get(t, 0.0)) + float(e["f"]) / 60.0
						elif t.left(4) != "lanc":
							q[t] = int(q.get(t, 0)) + 1
				var l := ""
				for t: String in f:
					l += "%s %.2f (%d%%)  " % [t, f[t], 100 * int(q.get(t, 0)) / 60]
				print("atraso %d ms %s nivel %d: %s" % [at * 1000 / 60, k, pl, l])
	get_tree().quit()
