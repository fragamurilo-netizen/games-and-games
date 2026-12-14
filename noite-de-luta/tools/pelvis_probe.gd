extends SceneTree
## godot --headless --path . --script res://tools/pelvis_probe.gd
## Verifica o perfil renderizado, além da posição do esqueleto.

var failures := 0
var poses := 0
var feet := 0
var max_turn := 0.0


func _check(ok: bool, why: String) -> void:
	if not ok:
		if failures < 7:
			push_error(why)
		failures += 1


func _foot(r: Rig2D, side: String, floor_y: float, unit: float) -> void:
	var data: Array = r._parts[side + "p"]
	_check(data[0].size() == Rig2D.SOLE_X.size(), "Faltam vértices do arco plantar")
	for i in Rig2D.SOLE_X.size():
		var sole := Rig2D._foot_surface(data, Rig2D.SOLE_X[i], 0.0)
		var top := Rig2D._foot_surface(data, Rig2D.SOLE_X[i], 1.0)
		_check(sole.is_finite() and top.is_finite(), "Coordenada inválida no pé")
		_check(maxf(sole.y, top.y) <= floor_y + 0.0001 * unit, "A sola atravessou a lona")
		_check(top.distance_to(sole) > 0.001 * unit, "Pé colapsou")
	# O calcâneo deve manter o tamanho, mesmo ao dobrar o antepé.
	var length := unit * r.foot_size * (0.95 + 0.1 * r.leg_k)
	var heel := Rig2D._foot_surface(data, -0.19, 0.5)
	var joint := Rig2D._foot_surface(data, 0.0, 0.5)
	_check(heel.distance_to(joint) < 0.282 * length, "Calcâneo alongado na projeção")
	feet += 1


func _case(r: Rig2D, pose: Dictionary) -> void:
	r.pose = pose
	var j := r.joints(170.0, 312.0, 35.0)
	var unit := float(j.U)
	var axis := ((j.neck as Vector2) - (j.hip as Vector2)).normalized()
	var across := Vector2(-axis.y, axis.x) * r.dir
	r._ol = 0.81
	r._parts.clear()
	r._mp.clear()
	r._mc.clear()
	r._mu.clear()
	r._torso(j, r.skin, axis, across, sin(deg_to_rad(32.0 - float(pose.tw))), unit)
	var last := Vector2.ZERO
	var tangent := Vector2.ZERO
	var count := 0
	for i in r._tt.size():
		if r._tt[i] > 0.54:
			break
		var edge := r._cs[i] - r._ns[i] * r._bk[i]
		_check(edge.is_finite() and r._fr[i] > 0.0 and r._bk[i] > 0.0, "Seção da bacia inválida")
		if i > 0:
			var delta := edge - last
			if delta.length() < 0.0001 * unit:
				continue # troca de material do cós
			_check(delta.dot(axis) > -0.001 * unit, "Perfil do quadril invertido")
			if tangent != Vector2.ZERO:
				max_turn = maxf(max_turn, absf(delta.angle_to(tangent)))
			tangent = delta
		last = edge
		count += 1
	_check(count >= 16, "Amostragem insuficiente para o arco da bacia")
	_check(r._bk[0] + r._fr[0] < unit * 0.15, "Base da pelve em linha reta")
	var offset := across * (unit * 0.09 * sin(deg_to_rad(32.0 - float(pose.tw) * 0.6)))
	r._leg(j, "nl", offset, r.skin, 1.0, unit)
	r._leg(j, "fl", -offset, r.skin, Rig2D.FAR, unit)
	_foot(r, "nl", j.gy, unit)
	_foot(r, "fl", j.gy, unit)
	if pose.get("kneeling", false):
		var shin: Vector2 = j.nl_an - j.nl_kn
		var toes: Vector2 = j.nl_toe - j.nl_an
		_check(shin.dot(toes) > 0.0 and toes.x * r.dir < 0.0, "Pé virado contra o joelho")
		var data: Array = r._parts["nlp"]
		var heel := Rig2D._foot_surface(data, 0.0, 0.5)
		var tip := Rig2D._foot_surface(data, 0.75, 0.5)
		_check((tip - heel).x * r.dir < -0.32 * unit, "Dorso encurtado ao ajoelhar")
		var nail := Rig2D._foot_surface(data, 0.71, 1.0)
		_check(absf(nail.y-j.gy) < 0.037 * unit, "Dorso do pé flutuando sobre a lona")
	poses += 1


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 94518
	for division: String in ["F52", "F57", "F66", "M57", "M77", "M120"]:
		for preset: String in ["Base larga", "Atlético leve", "Posteriores", "Encorpado"]:
			var f := FighterGenerator.make(world, division, 77.0, 28)
			for key: String in VisualIdentity.BUILDS[preset]:
				f.look["an_" + key] = VisualIdentity.BUILDS[preset][key]
			var initial := JSON.stringify(f.look)
			var rng := world.rng.state
			for facing: float in [-1.0, 1.0]:
				var r := Rig2D.from_fighter(world, f, facing)
				r._prep()
				_case(r, {"tw": -7.0, "torso": 15.0, "nl_h": 29.0, "nl_k": 119.0,
					"fl_h": 35.0, "fl_k": 143.0, "kneeling": true})
				for turn: float in [-58.0, 21.0, 87.0]:
					for t in 7:
						_case(r, {"tw": turn, "torso": [3, 9, -27, 31, 17, -4, 0][t],
							"spine": [-2, 21, -12, 24, 13, 4, 0][t],
							"nl_h": [17, 38, 113, 44, 114, 40, 76][t],
							"nl_k": [12, 43, 7, 71, 97, 94, 76][t],
							"fl_h": [-12, -17, 4, 74, -13, 24, 67][t], "fl_k": 29,
							"sit": 1.0 if t >= 5 else 0.0, "rot": [0, 0, 0, 0, 0, 52, 89][t]})
			_check(initial == JSON.stringify(f.look) and rng == world.rng.state, "Desenho alterou o atleta")
	# Um canto de mais de 30 graus entre seções vizinhas forma um bico visível.
	_check(max_turn < deg_to_rad(30.0), "Mudança abrupta de direção no quadril")
	print("Bacia e pés • %d poses • %d pés • ângulo máximo %.2f° • %d falhas" % [poses, feet, rad_to_deg(max_turn), failures])
	quit(int(failures > 0))
