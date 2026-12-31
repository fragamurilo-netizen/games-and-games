extends SceneTree
## Chegada ao ringue e ao octógono (4.41.0): o caminho do atleta do fim do corredor ao canto não pode saltar de um
## quadro para o outro, ele anda em passo de gente, os pés não entram no piso, as fases vêm em ordem e cada um termina no canto dele.
## godot --headless --path . --script res://tools/chegada_probe.gd

var checks := 0
var failures := 0


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _init() -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var order := ["aquece", "escada", "passagem", "centro", "saudacao", "canto"]
	var site := RingEntry.site(15.5, 5.0, -5.6)
	for div: String in ["M57", "M77", "M120", "F52"]:
		var f := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.pose = {"crouch": 0.0, "torso": 4.0, "head": -4.0, "na_s": 12.0, "na_e": 20.0, "fa_s": -6.0, "fa_e": 18.0, "nl_h": 8.0,
			"nl_k": 4.0, "fl_h": -8.0, "fl_k": 6.0, "x": 0.0, "y": 0.0, "rot": 0.0, "sit": 0.0}
		var u := float(r.joints(0.0, 0.0, 1.0).U)
		for ropes: bool in [true, false]:
			for who in 2:
				for entry: String in ["equipe", "festa", "capuz"]:
					var tag := "%s %s canto %d %s" % [div, "ringue" if ropes else "octógono", who, entry]
					var total := RingEntry.total(ropes)
					var last_hip := Vector3.ZERO
					var worst := 0.0
					var stage := 0
					var low := 99.0
					var trail := []
					var fast := 0.0
					var steps := int(total * 60.0)
					for k in steps + 1:
						var at := minf(total, k / 60.0)
						var sc := RingEntry.solve(r, u, entry, ropes, who, at, site, -37.5, 6.0)
						var root: Transform3D = sc.root
						var hip: Vector3 = root * (sc.walk.hip as Vector3)
						if k > 0:
							worst = maxf(worst, hip.distance_to(last_hip))
						last_hip = hip
						trail.append(hip.x)
						if trail.size() > 16:
							trail.pop_front()
							fast = maxf(fast, absf(hip.x - float(trail[0])) / 0.25)
						var at_stage := order.find(String(sc.part))
						_check(at_stage >= stage, "%s: fase fora de ordem em %.2f s" % [tag, at])
						stage = maxi(stage, at_stage)
						var floor_y := float(site.ground) if at < float(RingEntry.marks(ropes)[0]) else (float(site.ground) if String(sc.part) == "escada" else 0.0)
						for leg: String in ["nl", "fl"]:
							var ankle: Vector3 = root * ((sc.walk[leg] as Array)[1] as Vector3)
							low = minf(low, ankle.y - floor_y)
					if OS.get_cmdline_user_args().has("--mostra"):
						print("%s  salto %.3f  passo %.2f U/s  pé %.3f" % [tag, worst, fast, low])
					# Anda, não corre: 8,5 U/s são 1,8 m/s.
					_check(fast < 8.5, "%s: atravessa a %.1f U/s" % [tag, fast])
					_check(worst < 0.3, "%s: salto de %.2f num quadro" % [tag, worst])
					_check(stage == order.size() - 1, "%s: não chegou ao canto" % tag)
					_check(low > -0.35, "%s: pé %.2f abaixo do piso" % [tag, low])
					var end := RingEntry.solve(r, u, entry, ropes, who, total, site, -37.5, 6.0)
					var want := -RingEntry.CORNER_X if who == 0 else RingEntry.CORNER_X
					_check(absf((end.root as Transform3D).origin.x - want) < 0.05, "%s: termina fora do canto" % tag)
					_check(float(end.inside) == 1.0, "%s: termina fora do ringue" % tag)
	# As cordas abrem para ele passar e fecham depois.
	for ropes: bool in [true, false]:
		var m := RingEntry.marks(ropes)
		_check(RingEntry.opening(0.0, ropes) == 0.0 and RingEntry.opening(RingEntry.total(ropes), ropes) == 0.0, "passagem fechada antes e depois")
		_check(RingEntry.opening(lerpf(float(m[1]), float(m[2]), 0.5), ropes) > 0.95, "passagem aberta na hora de entrar")
	print("Chegada • %d verificações, %d falhas" % [checks, failures])
	quit(1 if failures else 0)
