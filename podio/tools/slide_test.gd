extends Node
## Mede quanto o pé de apoio escorrega no chão em cada velocidade (m/s de pé parado deveria dar 0).
## bash tools/run.sh slide_test [--mover]   Com --mover usa o Mover dos esportes de quadra (com peso).
func _ready() -> void:
	AthleteBody.warm_up()
	Cast.stub = true
	var a := Athlete.create({"sexo": "m", "altura": 1.80}, {"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3})
	add_child(a)
	a.set_process(false)
	var worst := 0.0
	for v: float in [0.8, 1.4, 2.0, 2.6, 3.5, 4.5, 5.5, 7.0, 8.5, 10.0]:
		var x := 0.0
		var last := [Vector3.ZERO, Vector3.ZERO]
		var sum := 0.0
		var n := 0
		var low := [INF, INF]
		for pass_ in 2:
			for i in 240:
				a.run_at(v)
				x += v / 120.0
				a.position = Vector3(0, 0, x)
				a.advance(1.0 / 120.0)
				for s in 2:
					var p := a.bone_pos(15 if s == 0 else 18)
					if pass_ == 0:
						low[s] = minf(low[s], p.y)
					elif i > 30:
						if p.y < float(low[s]) + 0.012:
							sum += Vector2(p.x - (last[s] as Vector3).x, p.z - (last[s] as Vector3).z).length() * 120.0
							n += 1
					last[s] = p
		var sl := sum / maxf(n, 1)
		worst = maxf(worst, sl / v)
		print("v=%4.1f m/s  clipe=%-13s ritmo=%.2f  escorrega %.2f m/s (%.0f%% da velocidade)" % [v, a.clip, a.speed, sl, 100.0 * sl / v])
	print("pior: %.0f%%" % (worst * 100.0))
	get_tree().quit()
