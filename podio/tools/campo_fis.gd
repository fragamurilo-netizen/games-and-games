extends Node
## Tabelas do voo dos implementos (FieldFly): bash tools/run.sh campo_fis
func _ready() -> void:
	var cfg := {"peso": [false, 24.0, 2.15, 38.0], "disco": [true, 74.5, 1.7, 35.0], "martelo": [false, 87.5, 1.8, 42.0], "dardo": [false, 97.5, 2.0, 34.0]}
	for kind: String in cfg:
		var c: Array = cfg[kind]
		var v := FieldFly.speed_for(kind, c[0], c[1], c[3], c[2], c[3])
		print("== %s: v=%.2f m/s para %.1f m a %d graus" % [kind, v, c[1], int(c[3])])
		var l := "   angulo:"
		for a in range(22, 54, 4):
			l += "  %d=%.1f" % [a, float(FieldFly.throw(kind, c[0], v, a, 0.0, c[2], a, Vector3.ZERO)["x"])]
		print(l)
		if kind in ["disco", "dardo"]:
			for w: float in [-4.0, 0.0, 4.0]:
				for tilt: float in [-8.0, 0.0, 8.0]:
					l = "   vento %+.0f incl %+.0f:" % [w, tilt]
					for a in range(26, 46, 4):
						var r := FieldFly.throw(kind, c[0], v, a, 0.0, c[2], a + tilt, Vector3(w, 0, 0))
						l += "  %d=%.1f(%d)" % [a, float(r["x"]), int(rad_to_deg(float(r["att"])))]
					print(l)
	get_tree().quit()
