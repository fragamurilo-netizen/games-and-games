extends RefCounted


const B := preload("res://scripts/actors/human_builder.gd")


static func held(a: Object, r: Array, root: Vector3, side: int, id: String, xf: Transform3D, weight := 1.0) -> void:
	var grip: Vector3 = a.palm_at(r, root, side).origin
	a.items.append([id, xf, {"side": side, "grip": grip, "weight": weight}])


static func _fingers(a: Object, hand: int, first: float, other: float) -> void:
	a.curl = Vector2(first, other) if hand == 1 else Vector2(other, first)


static func drink(a: Object, r: Array, root: Vector3) -> void:
	var rim := Vector3(0, 0.05, -0.0342)
	var offset := Vector3(-0.036, 0, 0)
	var spin := Basis.IDENTITY
	match a.drink:
		"taca":
			rim = Vector3(0, 0.084, -0.0286)
			offset = Vector3(-0.018, -0.024, 0.0)
		"caipirinha":
			rim = Vector3(-0.023, 0.093, 0.0)
			spin = Basis(Vector3.UP, 0.54)
		"lata":
			rim = Vector3(0, 0.061, 0.02)
			spin = Basis(Vector3.UP, PI)
	var sip: float = a.meal.sip
	var xf: Transform3D = a.meal.cup
	xf.basis *= spin
	var target: Vector3 = a.meal.mouth + Vector3(0, -0.004, 0.009)
	xf.origin = xf.origin.lerp(target - xf.basis * rim, sip)
	var palm := xf * offset
	var hand: Quaternion = a.qy(32 + 49 * sip) * a.qx(-82 - 35 * sip)
	a.meal.cup = xf
	a.meal.palm = palm
	a.meal.wrist = palm - hand * a.meal.grip_offset(a.H)
	a._reach_handle(r, root, -1, a.meal.wrist, 1.0, hand, sip)
	held(a, r, root, -1, a.drink, xf, 1.0 - 0.75 * sip)


static func meal(a: Object, r: Array, root: Vector3) -> void:
	var kind := posmod(int(a.style.get("var", 0)), 4)
	held(a, r, root, -1, "garfo", Transform3D(a.meal.fork, a.meal.palm), 1.0 - 0.8 * float(a.meal.lift))
	var center := Vector3(0, float(a.meal.table_height) + 0.012, float(a.meal.table_distance))
	a.items.append(["fatia_bolo" if a.drink == "comer_bolo" else "pf%d" % kind, Transform3D(Basis.IDENTITY, center)])
	var bite: float = a.meal.bite
	if bite > 0.001:
		var rot: Basis = a.meal.fork.scaled(Vector3.ONE * sqrt(bite))
		held(a, r, root, -1, "migalha" if a.drink == "comer_bolo" else "garfada" if kind == 2 else "comida", Transform3D(rot, a.meal.tip), 1.0 - 0.8 * float(a.meal.lift))


static func cook(a: Object, r: Array, root: Vector3, hand: int) -> void:
	var t: float = a.pose_t
	var motion: float = t * (2.55 + 0.69 * a._var)
	var scrape := 0.5 + 0.5 * cos(motion * 0.51)
	var lift := smoothstep(0.72, 0.99, sin(motion * 0.42))
	var pan := Vector3(0.009 * hand, 0.953 + 0.046 * lift, 0.54 - 0.054 * lift)
	var pan_pose := Transform3D(Basis(Vector3.UP, deg_to_rad((39.0 + 3.2 * lift) * hand)) * Basis(Vector3.RIGHT, -0.15 * lift), pan)
	var handle := pan_pose * Vector3(0, 0.016, -0.232)
	var tip := pan_pose * Vector3(0.065 * cos(motion), -0.004 + 0.038 * scrape, 0.055 * sin(motion))
	var up := Vector3(0.39 * hand, 0.85, -0.61).normalized()
	var grip := tip + up * 0.242
	var tool := Transform3D(Basis.looking_at(-up, Vector3.UP, true) * Basis(Vector3.BACK, 0.34 * sin(motion)), grip)
	a.reach(r, root, hand, grip, Vector3(-0.55 * hand, -0.45, 0.75), Vector3(-hand, 0.2, 0.2), Vector3(hand, -0.8, -0.4))
	a.reach(r, root, -hand, handle, Vector3(0.63 * hand, -0.35, 0.42), Vector3.DOWN, Vector3(-hand, -0.8, -0.4))
	a.items.append(["frigideira", pan_pose, {"spoon": pan_pose.affine_inverse() * tip}])
	held(a, r, root, hand, "espatula", tool, 0.56)
	_fingers(a, hand, 0.91, 0.91)


static func slice(a: Object, r: Array, root: Vector3, hand: int) -> void:
	var clock: float = a.pose_t * (1.2 + 0.44 * a._var)
	var cycle := fposmod(clock, 8.0)
	var cut := mini(6, int(cycle))
	var phase := minf(cycle - cut, 1.0)
	var contact := smoothstep(0.05, 0.41, phase) * (1.0 - smoothstep(0.55, 0.95, phase))
	var advance := smoothstep(0.6, 0.99, phase)
	var board := Vector3(0, 0.948, 0.536)
	var edge := (0.073 - 0.009 * (cut + advance)) * hand
	var lift := 0.074 * (1.0 - contact)
	var handle := board + Vector3(edge + 0.022 * hand, 0.016 + lift, -0.144 + 0.035 * contact)
	var blade := Transform3D(Basis(Vector3.UP, -0.15 * hand) * Basis(Vector3.RIGHT, lift * 1.8), handle)
	var at := board + Vector3(0, 0.023, 0.0)
	a.items.append(["tabua", Transform3D(Basis.IDENTITY, board)])
	var left := 0.094 - 0.009 * (cut + smoothstep(0.38, 0.46, phase))
	var rot := Basis(Vector3.UP, PI if hand < 0 else 0.0)
	var veg := Transform3D(rot.scaled_local(Vector3(left / 0.094, 1, 1)), at + Vector3.RIGHT * hand * (left * 0.5 - 0.021))
	a.items.append(["pepino", veg])
	for i in 7:
		var passed := cycle - float(i) - 0.41
		if passed < 0.0: break
		var settle := smoothstep(0.0, 0.45, passed)
		var x := (0.077 - float(i) * 0.009 + settle * (0.073 - i * 0.006)) * hand
		var p := at + Vector3(x, -0.017 * settle, settle * 0.012 * sin(i * 8.4))
		var spin := Basis(Vector3.BACK, -hand * (1.26 + 0.21 * cos(i)) * settle)
		a.items.append(["fatia", Transform3D(spin, p), {"index": i}])
	a.reach(r, root, hand, handle, Vector3(-hand, -0.3, 0.5), Vector3.DOWN, Vector3(hand, -0.8, -0.4))
	a.reach(r, root, -hand, at + Vector3(-0.073 * hand, 0.018, -0.004), Vector3(0.34 * hand, -0.47, 0.8), Vector3.DOWN, Vector3(-hand, -0.9, -0.4))
	held(a, r, root, hand, "faca", blade, 0.25)
	_fingers(a, hand, 0.85, 0.5)


static func wash(a: Object, r: Array, root: Vector3, hand: int) -> void:
	var c: float = a.t * (4.2 + 1.1 * a._var)
	var center := Vector3(0.024 * -hand, 1.086 + 0.012 * sin(c * 0.42), 0.455)
	var basis := Basis(Vector3.RIGHT, -1.0 + 0.13 * sin(c * 0.4)) * Basis(Vector3.UP, 0.33 * sin(c * 0.33))
	var plate := Transform3D(basis, center)
	var rim := plate * Vector3(-0.109 * hand, 0.011, 0.0)
	var wipe := plate.translated_local(Vector3(0.037 * cos(c), 0.013, 0.045 * sin(c)))
	var rub := wipe * Vector3(0, 0.032, 0)
	a.reach(r, root, -hand, rim, Vector3(0.43 * hand, 0.35, 0.8), Vector3(hand, 0.2, -0.2), Vector3(-hand, -0.9, -0.3))
	a.reach(r, root, hand, rub, basis * Vector3(-0.8 * hand, 0, 0.6), -basis.y, Vector3(hand, -0.7, -0.4))
	a.items.append(["prato", plate])
	held(a, r, root, hand, "esponja", wipe, 0.35)
	held(a, r, root, hand, "espuma", wipe, 0.35)
	_fingers(a, hand, 0.4, 0.65)


static func beauty(a: Object, r: Array, root: Vector3, hand: int) -> void:
	var t: float = a.pose_t
	var head: Transform3D = a.fk(r, root, B.CABECA)
	var hair: bool = a.drink == "cabelo"
	var phase := fposmod(t / 4.8, 1.0)
	var dip := smoothstep(0.03, 0.21, phase) * (1.0 - smoothstep(0.31, 0.52, phase))
	var target := head * Vector3(0.043 * hand, 0.004 + 0.009 * sin(6.0 * t), 0.091)
	var dir := head.basis * Vector3(0.66 * hand, -0.52, 0.59).normalized()
	if hair:
		var stroke := 0.5 - 0.5 * cos(3.42 * t)
		target = head * Vector3((0.092 + 0.02 * stroke) * hand, 0.138 - 0.118 * stroke, 0.017 - 0.032 * stroke)
		dir = head.basis * Vector3(0.45 * hand, -0.61, 0.65).normalized()
		a.reach(r, root, -hand, head * Vector3(-0.1 * hand, 0.082, 0.006), Vector3(0.15 * hand, 0.8, -0.4), Vector3(hand, 0, -0.1), Vector3(-hand, -0.65, 0.24))
	else:
		var box := Vector3(-0.08 * hand, a.H * 0.73 + 0.016 * sin(2.0 * t), 0.304)
		var lid := Transform3D(Basis(Vector3.RIGHT, -0.23), box)
		target = target.lerp(lid * Vector3(0.012, 0.014, -0.013), dip)
		dir = dir.lerp(Vector3(0.34 * hand, 0.93, -0.15), dip).normalized()
		a.reach(r, root, -hand, box - Vector3.UP * 0.015, Vector3(0.4 * hand, 0.08, 0.8), Vector3.UP, Vector3(-hand, -0.75, -0.2))
		held(a, r, root, -hand, "estojo", lid)
	var grip := target + dir * 0.103
	var up := Vector3(-hand, 0, -0.2) if hair else Vector3.UP
	var xf := Transform3D(Basis.looking_at(-dir, up, true), grip)
	a.reach(r, root, hand, grip, Vector3(-0.5 * hand, 0.81, -0.25), Vector3(-hand, 0, -0.4), Vector3(hand, -0.72, 0.25))
	held(a, r, root, hand, "pente" if hair else "pincel", xf)
	_fingers(a, hand, 0.75, 0.22)


static func stretch(a: Object, r: Array, root: Vector3) -> void:
	var breath: float = 0.5 + 0.5 * cos(a.pose_t * 1.22)
	var side: float = sin(a.pose_t * 0.87)
	r[B.COLUNA] *= a.qz(side * 12.0)
	r[B.PEITO] *= a.qz(side * 9.0)
	r[B.CABECA] *= a.qz(-side * 8.0)
	var chest: Transform3D = a.fk(r, root, B.PEITO)
	for s in [-1, 1]:
		var at: Vector3 = chest * Vector3(0.066 * s, 0.43 + 0.017 * breath, 0.06) * 1.0
		a.reach(r, root, s, at, chest.basis * Vector3(-s, 0.23, 0), chest.basis * Vector3.UP, Vector3(s, 0.21, -0.22))
	_fingers(a, 1, 0.34, 0.33)


static func snack(a: Object, r: Array, root: Vector3, hand: int) -> void:
	var t: float = a.pose_t
	var open := smoothstep(0.0, 0.54, t)
	var fetch := smoothstep(0.54, 1.36, t)
	var bite := smoothstep(1.37, 2.46, t)
	var mouth: Vector3 = a.mouth_at(r, root)
	var pos := Vector3(0.079 * hand, 1.284, 0.518)
	var ready := Vector3(0.16 * hand, 1.14, 0.31)
	var palm := ready.lerp(pos, fetch).lerp(ready, bite)
	var taste := smoothstep(0.08, 0.36, fposmod((t - 2.34) / 4.6, 1.0)) * (1.0 - smoothstep(0.56, 0.86, fposmod((t - 2.34) / 4.6, 1.0)))
	var distance := Vector3(hand * 0.033, -0.028, 0.051)
	palm = palm.lerp(mouth + distance, taste * bite)
	var handle := Vector3(-hand * (0.036 + 0.23 * open), 1.22, 0.43 - 0.24 * open)
	a.reach(r, root, -hand, handle, Vector3(0.6 * hand, 0.02, 0.45), Vector3(hand, 0, 0.1), Vector3(-hand, -0.87, -0.33), 1.0 - fetch)
	a.reach(r, root, hand, palm, Vector3(-0.4 * hand, 0.6, 0.16), Vector3(-hand, 0.15, -0.31), Vector3(hand, -0.78, -0.29))
	if fetch >= 0.87:
		held(a, r, root, hand, "maca", Transform3D(Basis(Vector3.RIGHT, -taste * 0.35), palm))
	a.jaw_open = 4.0 * bite * taste
	_fingers(a, hand, 0.42 + 0.18 * fetch, 0.63 - 0.32 * fetch)


static func _cue(a: Object, r: Array, root: Vector3, hand: int, t: float) -> void:
	var phase := fposmod(t, 4.0)
	var rise := smoothstep(2.38, 3.1, phase) * (1.0 - smoothstep(3.15, 4.0, phase))
	var draw := smoothstep(1.22, 1.82, phase)
	var hit := smoothstep(1.82, 2.06, phase) * (1.0 - smoothstep(2.11, 2.74, phase))
	var practice := 0.046 * sin(phase * 8.0) * smoothstep(0.0, 0.2, phase) * (1.0 - draw)
	var z := lerpf(0.915 + practice, 0.77, draw) + 0.30933 * hit + 0.145 * smoothstep(2.69, 3.9, phase)
	var rot := Basis(Vector3.UP, -0.22 * hand) * Basis(Vector3.RIGHT, 0.135 - 0.25 * rise)
	var xf := Transform3D(rot, Vector3(0, 0.775 + 0.31 * rise, z) - rot.z * 0.96)
	r[B.COLUNA] *= a.qx(33.0 - 20.0 * rise) * a.qy(-17.0 * hand)
	r[B.PEITO] *= a.qx(15.0 - 9.0 * rise)
	r[B.CABECA] *= a.qx(-23.0 + 19.0 * rise) * a.qy(13.0 * hand)
	var bridge := xf * Vector3(0, -0.017, 0.96 - (z - 0.651) / rot.z.z)
	a.reach(r, root, -hand, bridge, Vector3(0.4 * hand, -0.18, 1), Vector3(0, -1, 0), Vector3(-hand, -0.85, -0.27))
	a.reach(r, root, hand, xf.origin, Vector3(-0.12 * hand, -1, 0.3), Vector3(-hand, 0.15, 0), Vector3(hand, 0.2, -1))
	held(a, r, root, hand, "taco", xf, 0.0)
	_fingers(a, hand, 0.84, 0.26)


static func _pour(a: Object, r: Array, root: Vector3, hand: int, t: float, garden: bool) -> void:
	var pour := smoothstep(-0.52, 0.3, -cos(t * 1.27))
	var tilt := Basis(Vector3.RIGHT, pour * (1.02 if garden else 1.26))
	var pos := Vector3(0.071 * hand, 1.047 - 0.115 * pour, 0.302 + 0.15 * pour) if garden else Vector3(0.056 * hand, 1.18 + 0.072 * pour, 0.33 + 0.08 * pour)
	var xf := Transform3D(tilt, pos)
	r[B.COLUNA] *= a.qx((10.0 if garden else 4.0) + 9.0 * pour)
	r[B.CABECA] *= a.qx(13 + 7.0 * pour)
	var grip := xf * Vector3(0, 0, -0.141)
	a.reach(r, root, hand, grip, tilt * Vector3(-hand, -0.08, 0.55), tilt * Vector3(-hand, 0.15, 1), Vector3(hand, -1, -0.25))
	a.reach(r, root, -hand, xf * Vector3(-hand * 0.074, -0.093, 0.0), tilt * Vector3(0.59 * hand, -0.4, 1), tilt * Vector3(hand, 1, 0), Vector3(-hand, -1, -0.17))
	held(a, r, root, hand, "regador" if garden else "jarra", xf, 0.08)
	_fingers(a, hand, 0.84, 0.22)
	if garden and pour > 0.79 and a.lod == 0:
		var source := xf * Vector3(0, 0.079, 0.253)
		for k in 13:
			var f := fposmod(4.1 * t + k / 13.0, 1.0)
			var at := source + Vector3(0.019 * sin(1.8 * k), -0.32 * f * f - 0.04 * f, 0.085 * f + 0.012 * cos(k))
			a.items.append(["gota", Transform3D(Basis.IDENTITY, at), {"index": k}])


static func home(a: Object, r: Array, root: Vector3, id: String) -> void:
	var hand := int(a.style.get("mao", -1))
	var t: float = a.pose_t
	var arc := smoothstep(-0.92, 0.88, -cos(1.56 * t))
	var sway := sin(1.26 * t + a._var * 4.7)
	var origin := Vector3(0, 1.1, 0.3)
	var rot := Basis.IDENTITY
	var item := ""
	var grip := Vector3(0.108, 0, -0.017)
	match id:
		"sinuca":
			_cue(a, r, root, hand, t)
			return
		"regar", "cafe_passado":
			_pour(a, r, root, hand, t, id == "regar")
			return
		"fornada", "servir_bolo":
			item = "assadeira" if id == "fornada" else "bolo"
			var push := arc if id == "fornada" else 1.0 - arc
			origin = Vector3(0, 1.03 - 0.13 * push + 0.017 * sway, 0.312 + 0.386 * push)
			grip = Vector3(0.159, 0.015, 0)
			r[B.COLUNA] *= a.qx(7.0 + 27.0 * push)
			r[B.CABECA] *= a.qx(12.0 + 2.3 * sway)
		"repor":
			item = "mantimentos"
			origin = Vector3(0.085 * sway, 0.97 + 0.28 * arc, 0.31 + 0.14 * arc)
			grip = Vector3(0.159, -0.059, 0)
			r[B.COLUNA] *= a.qx(8.0 + 3.0 * arc) * a.qy(8.0 * sway)
			r[B.CABECA] *= a.qx(15.0 - 12.0 * arc)
		"arrumar_mala", "secar_roupa", "recolher_roupa":
			item = "roupa"
			var lift := 1.0 - arc if id == "recolher_roupa" else arc
			origin = Vector3(0.12 * sway, 0.992 + lift * (0.31 if id == "arrumar_mala" else 0.57), 0.33 + 0.24 * lift)
			rot = Basis(Vector3.RIGHT, 0.14 + lift * 0.73) * Basis(Vector3.UP, sway * 0.16)
			r[B.COLUNA] *= a.qx(9.0 + lift * 4.0) * a.qy(11.0 * sway)
			r[B.CABECA] *= a.qx(14.0 - lift * 25)
		"sessao":
			var point := smoothstep(0.51, 0.94, sin(t * 0.81))
			r[B.CABECA] *= a.qx(-5 + 2 * sway) * a.qy(3.1 * sin(t))
			origin = Vector3(hand * 0.117, a.seat_h + 0.245 + point * 0.186, 0.307 + point * 0.181)
			rot = Basis(Vector3.UP, -hand * 0.16) * Basis(Vector3.RIGHT, -0.19 - 0.13 * point)
			a.reach(r, root, hand, origin + Vector3(hand * 0.009, -0.014, -0.019), Vector3(-hand, 0.4, 0.51), Vector3(-hand, 0.92, 0), Vector3(hand, -1, -0.25))
			held(a, r, root, hand, "controle", Transform3D(rot, origin))
			_fingers(a, hand, 0.57, 0.37)
			return
		"roda_fogo":
			r[B.COLUNA] = a.qx(15 + 6 * arc)
			r[B.CABECA] *= a.qx(5.0 + 6.0 * sway)
			for s in [-1, 1]:
				origin = Vector3(s * (0.046 + 0.122 * arc), a.seat_h + 0.398 + 0.046 * s * sway, 0.372 + 0.228 * arc)
				a.reach(r, root, s, origin, Vector3(-s * 0.38, 1, 0.38), Vector3(-s * (1.0 - arc), -0.41, 0.33 + arc), Vector3(s, -1, 0.11))
			_fingers(a, hand, 0.16, 0.21)
			return
		"descanso_rede":
			r[B.COLUNA] *= a.qz(sway * 4.8)
			r[B.CABECA] *= a.qz(-sway * 3.2) * a.qy(4.2 * sin(t * 0.75))
			return
	var xf := Transform3D(rot, origin)
	for side in [-1, 1]:
		var palm := xf * Vector3(grip.x * side, grip.y, grip.z)
		a.reach(r, root, side, palm, rot * Vector3(-0.22 * side, 0.07, 0.9), rot * Vector3(-side, 0.37, 0), Vector3(side, -1, -0.28))
	held(a, r, root, hand, item, xf, 0.34)
	_fingers(a, hand, 0.48, 0.53)


static func sunscreen(a: Object, r: Array, root: Vector3) -> void:
	var side := int(a.style.get("mao", -1))
	var t: float = a.pose_t
	var cycle := fposmod(t, 7.8)
	var dispense := smoothstep(0.3, 1.25, cycle) * (1.0 - smoothstep(1.56, 2.32, cycle))
	var rub := smoothstep(1.65, 2.57, cycle) * (1.0 - smoothstep(6.57, 7.71, cycle))
	r[B.COLUNA] = a.qx(6 + 4.7 * dispense)
	r[B.PEITO] *= a.qy(9.0 * rub * side)
	r[B.CABECA] *= a.qx(18.0 + 5.0 * rub) * a.qy(-side * 11.0 * rub)
	var center := Vector3(-side * (0.105 - 0.042 * dispense), a.seat_h + 0.414 + 0.121 * dispense, 0.332 + 0.024 * sin(t * 3.0))
	var rot := Basis(Vector3.BACK, -side * dispense * 2.55)
	var grip := center + Vector3(-side * 0.026, 0.002, 0.0)
	a.reach(r, root, -side, grip, rot * Vector3(0.44 * side, 0.09, 0.9), rot * Vector3(side, 0, -0.3), Vector3(-side, -1, -0.25))
	held(a, r, root, -side, "protetor", Transform3D(rot, center))
	var forearm: Transform3D = a.fk(r, root, B.ANTEBRACO_E if side < 0 else B.ANTEBRACO_D)
	var target: Vector3 = forearm.origin.lerp(grip, 0.49 + 0.19 * sin(t * 4.55)) + Vector3(0.028 * side, 0.05, 0.0)
	var palm := center + Vector3(0.13 * side, -0.07, 0)
	palm = palm.lerp(center + rot.y * 0.089, dispense).lerp(target, rub)
	var normal := Vector3(-side * 0.38, 1 - 2 * rub, 0.05)
	a.reach(r, root, side, palm, Vector3(-side, 0.06, 0.55), normal, Vector3(side, -0.82, -0.05))
	_fingers(a, side, 0.18, 0.75)


static func towel(a: Object, r: Array, root: Vector3) -> void:
	var t: float = a.pose_t
	var cycle := fposmod(t / 6.1, 1.0)
	var lift := smoothstep(0.04, 0.27, cycle) * (1.0 - smoothstep(0.77, 0.96, cycle))
	var top := smoothstep(0.37, 0.68, cycle)
	r[B.COLUNA] *= a.qx(4.0 + 7.0 * lift)
	r[B.CABECA] *= a.qx(12.0 + 14.0 * lift) * a.qz(4.0 * sin(t * 3.7) * lift)
	var head: Transform3D = a.fk(r, root, B.CABECA)
	var lap := Vector3(0, a.seat_h + 0.283, 0.359)
	var press := head * Vector3(0.023 * sin(6.6 * t), 0.021 + 0.118 * top, 0.121 - 0.024 * top)
	var at := lap.lerp(press, lift) + Vector3(0, 0, 0.078 * sin(lift * PI))
	var rot := Basis(Vector3.RIGHT, 0.87 * (1.0 - lift) - 0.41 * top * lift) * Basis(Vector3.BACK, 0.06 * sin(3.8 * t))
	var xf := Transform3D(rot, at)
	for side in [-1, 1]:
		var grip := xf * Vector3(side * 0.122, -0.014, 0.003)
		a.reach(r, root, side, grip, rot * Vector3(-0.76 * side, 0.57, 0), rot * Vector3(-0.23 * side, 0, -1), Vector3(side, -1, 0.17))
	held(a, r, root, 1, "toalha", xf, 0.31)
	a.eyes_shut = 0.9 * lift
	_fingers(a, 1, 0.47, 0.47)


static func cool_off(a: Object, r: Array, root: Vector3, lying := false) -> void:
	var t: float = a.pose_t
	var period: float = 11.7 + 4.6 * a._var
	var elapsed := fposmod(t + 0.8 * a._var, period)
	var weight := smoothstep(0.0, 0.64, elapsed) * (1.0 - smoothstep(2.22, 3.08, elapsed))
	if weight < 0.001: return
	var hand := int(a.style.get("mao", -1))
	var head: Transform3D = a.fk(r, root, B.CABECA)
	var stroke := smoothstep(0.63, 1.97, elapsed)
	var point := Vector3(hand * 0.159, -0.058, 0.205 + 0.044 * sin(t * 11))
	var fingers := Vector3(-0.22 * hand, 0.9, 0.26 * sin(t * 11))
	if a.drink == "testa" or lying:
		point = Vector3(hand * lerpf(-0.082, 0.079, stroke), 0.082 + 0.011 * sin(t * 7.8), 0.108)
		fingers = Vector3(-hand, 0.11, 0.29)
		a.eyes_shut = maxf(a.eyes_shut, 0.45 * weight)
	var normal := Vector3(-0.2 * hand, 0.18, -1)
	a.reach(r, root, hand, head * point, head.basis * fingers, head.basis * normal, head.basis * Vector3(hand, -1, 0.2), weight)
