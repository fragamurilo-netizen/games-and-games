extends Node
## Voo, quique e recuo de cada taco em chão plano: bash tools/run.sh golfe_voo_test
func _ready() -> void:
	var G: GDScript = load("res://scripts/sports/golf.gd")
	var bad := 0
	var t0 := Time.get_ticks_msec()
	for caso: Array in [[0, 0, "fairway"], [1, 0, "fairway"], [2, 0, "green"], [3, 0, "green"], [4, 0, "green"], [5, 0, "green"], [6, 0, "green"], [3, 1, "fairway"], [6, 2, "green"], [5, 3, "green"]]:
		var i: int = caso[0]
		var tp: int = caso[1]
		var full: float = G.CLUBS[i][1] * [1.0, 0.85, 0.62, 1.0][tp]
		if tp == 3:
			full = 16.0
		var q := GolfeVoo.sai(Vector3.RIGHT, i, tp, full, full, 0.0, "fairway")
		var p := Vector3(0, 0.03, 0)
		var v: Vector3 = q[0]
		var w: Vector3 = q[1]
		var t := 0.0
		var topo := 0.0
		var cai := Vector3.ZERO
		var tc := 0.0
		var ar := true
		while t < 30.0:
			if ar:
				var o := GolfeVoo.voa(p, v, w, Vector3.ZERO, p.y, 1.0 / 60.0)
				p = o[0]; v = o[1]; w = o[2]
				topo = maxf(topo, p.y)
				if p.y <= 0.0:
					p.y = 0.0
					if cai == Vector3.ZERO:
						cai = p
						tc = t
					if v.y < -0.9:
						var b := GolfeVoo.quica(v, w, Vector3.UP, str(caso[2]))
						v = b[0]; w = b[1]
					else:
						ar = false
						v.y = 0.0
			else:
				v = v.move_toward(Vector3.ZERO, {"green": 0.62, "fairway": 2.6}[caso[2]] / 60.0)
				p += v / 60.0
				if v.length() < 0.05:
					break
			t += 1.0 / 60.0
		var ok := absf(cai.x - full) < maxf(2.0, full * 0.03)
		bad += 0 if ok else 1
		print("%s %-15s %-6s saída %5.1f m/s  voo %5.1f de %5.1f m  altura %4.1f m  no ar %.1f s  depois do pique %+.1f m (%s)" % ["OK    " if ok else "FALHOU", G.CLUBS[i][0], G.TYPES[tp], (q[0] as Vector3).length(), cai.x, full, topo, tc, p.x - cai.x, caso[2]])
	print("contas em %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit(1 if bad else 0)
