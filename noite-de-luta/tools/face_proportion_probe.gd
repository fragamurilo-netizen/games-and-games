extends SceneTree
## Proporções do rosto por população (1.58): para cada etnia do FaceGen, sorteia rostos e mostra
## a mediana e os extremos (5% e 95%) do comprimento do nariz (sobrancelha até a base, em
## relação à altura do rosto) e do filtro (base do nariz até a boca). Serve para ver quem foge
## das medidas de gente (Farkas): nariz ~0,27-0,33 e filtro ~0,1-0,15 na escala do FaceGen.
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
	print("eth   nariz p5/med/p95        filtro p5/med/p95")
	for e in FaceGen.ETH_COUNT:
		var nl: Array = []
		var ph: Array = []
		for i in n:
			var f := FaceGen.features(1000 + i * 7919, e, 22 + i % 15, {"fem": true} if fem else {})
			nl.append(float(f["nose_len"]))
			ph.append(float(f["mouth_y"]) - float(f["nose_len"]))
		print("%s   %.3f %.3f %.3f     %.3f %.3f %.3f" % [ETH_KEYS[e], _pct(nl, 0.05), _pct(nl, 0.5), _pct(nl, 0.95), _pct(ph, 0.05), _pct(ph, 0.5), _pct(ph, 0.95)])
	quit()
