extends SceneTree
## Apoio no mundo, comprimentos dos membros e contato visível durante avanço/recuo/pivô.
## A câmera não entra na medição: coordenadas físicas do Rig2D em unidades de cabeça.

func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 116
	var frames := 0
	var failures := 0
	var max_anchor_drift := 0.0
	var max_visible_drift := 0.0
	var max_length_error := 0.0
	for div: String in ["M57", "M120", "F52", "F66"]:
		for style: String in ["boxe", "muay_thai", "wrestling", "bjj", "judo", "karate"]:
			var f := FighterGenerator.make(world, div, 70.0)
			f.base = style
			f.base2 = ""
			var r := Rig2D.from_fighter(world, f, 1.0)
			r.plant = true
			r.pose = r.stance()
			r.pose["nl_pivot"] = 0.5
			r.reset_feet()
			for k in 600:
				var old := r.feet.duplicate()
				var prev := r.joints(0, 0, 1)
				var supporting := {}
				for side: String in ["nl", "fl"]:
					supporting[side] = r._fstep[side].is_empty() and float(r.feet_up[side]) < 0.001 and float(r._free_w[side]) < 0.001
				r.px = 0.8 * sin(float(k) / 120.0)
				r.pose["nl_pivot"] = 0.5 + 0.5 * sin(float(k) / 90.0)
				r.step_feet(1.0 / 60)
				var j := r.joints(0, 0, 1)
				for side: String in ["nl", "fl"]:
					var hip: Vector2 = j["hip"]
					var knee: Vector2 = j[side + "_kn"]
					var ankle: Vector2 = j[side + "_an"]
					var u := float(j["U"])
					var err := maxf(absf(hip.distance_to(knee) - r.thigh_length * u), absf(knee.distance_to(ankle) - r.shin_length * u))
					max_length_error = maxf(max_length_error, err)
					if err > 0.002:
						failures += 1
					if supporting[side] and r._fstep[side].is_empty():
						frames += 1
						var drift := absf(float(r.feet[side]) - float(old[side]))
						max_anchor_drift = maxf(max_anchor_drift, drift)
						var visible := absf((j[side + "_toe"] as Vector2).x - (prev[side + "_toe"] as Vector2).x)
						max_visible_drift = maxf(max_visible_drift, visible)
						if drift > 0.0001:
							failures += 1
	# A medida de antepé inclui o rolamento do calcanhar e a orientação do pé projetado.
	# Reporta separadamente; não confunde pé invertido com apoio estável.
	print("Apoios ", frames, "; deriva âncora U ", max_anchor_drift, "; deriva antepé projetado U ", max_visible_drift,
		"; erro comprimento U ", max_length_error, "; falhas ", failures)
	quit(int(failures > 0 or frames < 1000 or max_visible_drift > 0.002))
