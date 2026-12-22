extends SceneTree
## Distância em unidades do palco entre a superfície de ataque e o eixo da região
## atingida, na primeira imagem de impacto. Roda os dois lados em ritmos diferentes.
## godot --headless --path . --script res://tools/strike_reach_probe.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scripts/ui/fight2d/fight_stage_2d.gd") as GDScript
	var count := 0
	var worst := 0.0
	var total := 0.0
	var bad := 0
	for side in 2:
		var w := GameWorld.new()
		w.rng.seed = 5 + side
		var div := "M77" if side == 0 else "F57"
		var stage: Control = scene.new()
		var fa := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
		var fb := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
		stage.setup(w, fa, fb)
		stage.size = Vector2(568, 384)
		root.add_child(stage)
		await process_frame
		stage.set_process(false)
		var dt := 1.0 / (60.0 if side == 0 else 30.0)
		for k: String in FightEngine.STRIKES:
			for frame in 30:
				stage._process(dt)
			var z: String = FightEngine.STRIKES[k]["zone"]
			stage.add_beat({"r": 1, "t": 12.3, "type": "golpe", "side": side, "pos": "solto", "g": "", "top": -1,
				"dist": 1, "cage": false, "k": k, "z": z, "hit": true, "dmg": 0.64})
			var found := false
			for frame in 180:
				stage._process(dt)
				if not found and stage._act.get("hit", false):
					var tip: Vector2 = stage._strike_tip(side, k)
					var defender: Rig2D = stage.rigs[1 - side]
					var j := SubScenes.joints_of(defender)
					var pt: Vector2 = j["head"]
					if z == "body":
						pt = Geometry2D.get_closest_point_to_segment(tip, j["neck"], j["hip"])
					elif z == "legs":
						var knee: Vector2 = j[defender.lead() + "l_kn"]
						pt = Geometry2D.get_closest_point_to_segment(tip, knee, j[defender.lead() + "l_an"] if k.begins_with("chute_panturrilha") else j["hip"])
					else:
						pt = Geometry2D.get_closest_point_to_segment(tip, j["chin"], pt)
					var gap := tip.distance_to(pt)
					found = true
					total += gap
					count += 1
					worst = maxf(worst, gap)
					print("%s %d %.3f %s" % [k, side, gap, str(tip - pt)])
					if gap > 0.78:
						bad += 1
				if stage.idle():
					break
			if not found:
				push_error("Contato ausente em " + k)
				bad += 1
		stage.queue_free()
	print("%d contatos, média %.3f U, máximo %.3f U, fora %d" % [count, total / maxi(count, 1), worst, bad])
	quit(1 if bad > 0 else 0)
