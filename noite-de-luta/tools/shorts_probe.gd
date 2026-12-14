extends SceneTree
## godot --headless --path . --script res://tools/shorts_probe.gd
## Verifica o movimento e a malha usados pelo jogo, em ambos os lados.

var failures := 0
var rows := 0
var samples := 0


func _check(ok: bool, note: String) -> void:
	if not ok:
		if failures < 6:
			push_error(note)
		failures += 1


func _mesh(r: Rig2D, side: String) -> void:
	var j := r.joints(0.0, 0.0, 56.0)
	var u := float(j.U)
	var hip: Vector2 = j.hip
	var axis := ((j[side + "_kn"] as Vector2) - hip) / Rig2D.L_THIGH
	var across := Vector2(axis.y, -axis.x).normalized() * r.dir
	var dim := 1.0 if side == "nl" else Rig2D.FAR
	r._ol = 0.8
	r._parts.clear()
	r._mp.clear()
	r._mc.clear()
	r._mu.clear()
	r._leg(j, side, Vector2.ZERO, r.skin, dim, u)
	r._shorts_leg(j, side, Vector2.ZERO, dim, u)
	var body: Array = r._parts[side]
	var cloth: Array = r._parts[side + "c"]
	var ts: PackedFloat32Array = cloth[5]
	var last := Vector2(-1.0, -1.0)
	for i in ts.size():
		for edge in 2:
			var sign_edge := 1.0 if edge == 0 else -1.0
			var point: Vector2 = cloth[0][i] + cloth[1][i] * cloth[2 + edge][i] * sign_edge
			var at := (point - hip).dot(axis) / axis.length_squared()
			_check(point.is_finite() and at >= last[edge] - 0.002, "Fileira invertida em " + side)
			last[edge] = at
			# Na região da coxa, a peça deve envolver a musculatura
			# contraída, inclusive no painel que sofre a pressão da lona.
			if at >= 0.0 and at <= 0.98:
				var skin := Rig2D._thigh_edge(body, at, edge == 0)
				_check(sign_edge * (point - skin).dot(across) >= -0.02, "Pele atravessou a roupa em " + side)
				_check(point.y <= maxf(j.gy, skin.y) + 0.02, "Folga sob a lona em " + side)
			rows += 1
	_check(is_equal_approx(ts[-2], ts[-3]), "A costura perdeu a barra")
	_check(is_zero_approx(r._hem_drop(-1.0)) and is_zero_approx(r._hem_drop(1.0)), "A bainha abriu nos extremos")
	if r.kit_cut in ["sunga","vale"]:
		_check(is_zero_approx(r._hem_vent), "Compressão não tem fenda")


func _series(r: Rig2D, hz: int) -> float:
	var peak := 0.0
	var dt := 1.0 / hz
	for i in range(hz * 2):
		var t := float(i) * dt
		var kick := smoothstep(0.11, 0.42, t) * (1.0 - smoothstep(0.54, 0.93, t))
		var down := smoothstep(1.07, 1.52, t)
		r.px = 0.43 * kick - 0.4 * down
		r.pose = {"nl_h": 21.0 + kick * 94.0 + down * 48.0, "nl_k": 24.0 + down * 71.0,
			"fl_h": -18.0 + 67.0 * down, "fl_k": 18.0 + 49.0 * down, "tw": 35.0 * kick,
			"sit": down, "rot": 88.0 * down, "torso": 10.0 - 39.0 * kick}
		r.pose.cloth = r.waist_tension(r.pose)
		if i == roundi(1.50 * hz):
			r.secondary_impact(1.0, "mat")
		r.secondary(dt)
		if t < 1.0:
			peak = maxf(peak, absf(r.pose.vent_nl))
		for k in [2, 3, 4, 5, 8, 11, 12, 13, 14]:
			var value := float(r.pose[Rig2D.SOFT[k]])
			_check(is_finite(value) and absf(value) <= float(Rig2D.FLEX_LIMIT[k]) + 0.0001, "Limite de " + Rig2D.SOFT[k])
		if hz == 60 and i % 10 == 0:
			_mesh(r, "nl")
			_mesh(r, "fl")
		samples += 1
	r.px += 8.0
	r.pose = {}
	r.secondary(dt)
	_check(r._panel_rate.is_zero_approx() and is_zero_approx(r.pose.curl_nl), "Inércia residual após corte")
	return peak


func _initialize() -> void:
	for fem in [false, true]:
		var r := Rig2D.new()
		r.fem = fem
		r.dir = -1.0 if fem else 1.0
		r.face = FaceGen.features(3201, 1, 28, {"fem": int(fem)})
		r._read_face()
		r._prep()
		for fabric in Wardrobe.FABRICS.size():
			r.kit_fabric = fabric
			var loose := 0.0
			for cut: String in Wardrobe.CUT_IDS:
				r.kit_cut = cut
				var a := _series(r, 30)
				var b := _series(r, 60)
				var c := _series(r, 120)
				_check(b > 0.004 and absf(b - c) < 0.024 and absf(a - c) < 0.04, "Resposta instável em " + cut)
				if cut == "curto":
					loose = b
				if cut in ["sunga","vale"]:
					_check(b < loose * 0.58, "Compressão com folga excessiva em " + cut)
	print("Calções • %d amostras • %d vértices • %d falhas" % [samples, rows, failures])
	quit(1 if failures else 0)
