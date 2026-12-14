extends SceneTree
## Medidas do rosto montado, normalizadas como no PortraitView. Comprimento
## do nariz da pupila à base e filtro da base ao lábio superior, em meias
## alturas da cabeça. Confere filtro, olhos e boca contra o contorno de cada rosto.
## godot --headless --path . --script res://tools/face_proportion_probe.gd -- [--n=400] [--fem]
const ETH_KEYS := ["nor", "eur", "med", "arb", "lat", "and", "mix", "afr", "eas", "sas", "hae", "pac", "sea", "slv", "bal",
	"cel", "cau", "naf", "cas", "nil", "mel", "sah"]


func _pct(a: Array, q: float) -> float:
	a.sort()
	return float(a[clampi(int(q * (a.size() - 1)), 0, a.size() - 1)])


func _initialize() -> void:
	var n := 400
	var fem := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a == "--fem":
			fem = true
	var view := PortraitView.new()
	var failures := 0
	var count := 0
	n = maxi(n, 1)
	print("eth   nariz p5/med/p95        filtro p5/med/p95")
	for e in FaceGen.ETH_COUNT:
		var nl: Array = []
		var ph: Array = []
		for i in n:
			var look := {"fem": true} if fem else {}
			var f := FaceGen.features(1000 + i * 7919, e, 22 + i % 15, look)
			view._f = f
			view._setup(Vector2.ZERO, 220.0)
			nl.append(view._N - view._E)
			var philtrum := view._M - view._N - FaceGen.lip_heights(f).x
			ph.append(philtrum)
			count += 1
			var zygoma := view._hw(0.06)
			var aspect := view._fh / (view._fw * zygoma)
			var jaw := view._hw(view._M)
			var bad := not is_finite(aspect) or aspect < 1.15 or aspect > 1.90
			bad = bad or philtrum < FaceGen.PHILTRUM_MIN - 0.0001
			bad = bad or view._X + view._EW > zygoma * 0.84 or view._X - view._EW < zygoma * 0.1
			bad = bad or view._MW >= jaw or view._M + FaceGen.lip_heights(f).y >= 1.0 + float(f.chin_len)
			if bad:
				if failures < 4:
					print("Fora do contorno ", ETH_KEYS[e], " nº ", i, " proporção ", aspect, " filtro ", philtrum)
				failures += 1
		print("%s   %.3f %.3f %.3f     %.3f %.3f %.3f" % [ETH_KEYS[e], _pct(nl, 0.05), _pct(nl, 0.5), _pct(nl, 0.95), _pct(ph, 0.05), _pct(ph, 0.5), _pct(ph, 0.95)])
	view.free()
	print("Rostos ", count, " falhas ", failures)
	quit(1 if failures else 0)
