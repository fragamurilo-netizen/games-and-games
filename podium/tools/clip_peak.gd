extends Node
## Instante em que cada mão anda mais rápido num movimento: --clips=a,b  (bom para achar a soltura da bola)
func _ready() -> void:
	AthleteBody.warm_up()
	var cl := PackedStringArray()
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--clips="):
			cl = s.substr(8).split(",")
	var spec := {"sexo": "m", "altura": 1.82, "musculo": 0.8, "gordura": 0.3, "cabelo": "curto2", "pele": "#b87a50"}
	for c in cl:
		var a := Athlete.create(spec, {})
		a.set_process(false)
		add_child(a)
		var old := [Vector3.ZERO, Vector3.ZERO]
		var best := [[0.0, 0.0, Vector3.ZERO, Vector3.ZERO], [0.0, 0.0, Vector3.ZERO, Vector3.ZERO]]
		var n := int(Clips.length(c) * 60.0)
		for i in n:
			a.play(c, {"blend": 0.0, "from": i / 60.0})
			a.advance(0.0)
			for s in 2:
				var q := a.palm(s)
				var v: Vector3 = (q - (old[s] as Vector3)) * 60.0
				if i > 2 and v.length() > float(best[s][1]):
					best[s] = [i / 60.0, v.length(), q, v]
				old[s] = q
		print("%s %.2f s | esq %.2f s a %.1f m/s em %s | dir %.2f s a %.1f m/s em %s, rumo %s" % [c, Clips.length(c), best[0][0], best[0][1], best[0][2], best[1][0], best[1][1], best[1][2], (best[1][3] as Vector3).normalized()])
	get_tree().quit()
