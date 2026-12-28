extends SceneTree
## Exercita a ativação em movimento e o desenho com os ossos imobilizados.
## godot --headless --path . --script res://tools/muscle_probe.gd

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _measure(r: Rig2D, j: Dictionary, load_k: float) -> PackedFloat32Array:
	r.effort = load_k
	r.guard_load = load_k
	r._parts.clear()
	r._ol = 1.0
	r._arm(j, "na", r.skin, 1.0, j.U)
	var flexor := r._at(0.68, 1.0).distance_to(r._at(0.68, 0.0))
	var extensor := r._at(0.72, -1.0).distance_to(r._at(0.72, 0.0))
	var wrist := r._at(2.51, -1.0).distance_to(r._at(2.51, 1.0))
	r._leg(j, "nl", Vector2.ZERO, r.skin, 1.0, j.U)
	var quad := r._at(1.14, 1.0).distance_to(r._at(1.14, 0.0))
	var axis := ((j.neck as Vector2) - (j.hip as Vector2)).normalized()
	r._torso(j, r.skin, axis, Vector2(-axis.y, axis.x) * r.dir, 0.2, j.U)
	var chest := r._at(1.85, 1.0).distance_to(r._at(1.85, -1.0))
	r._ol = 0.0
	r._arm(j, "na", r.skin, 1.0, j.U)
	r._leg(j, "nl", Vector2.ZERO, r.skin, 1.0, j.U)
	r._torso(j, r.skin, axis, Vector2(-axis.y, axis.x) * r.dir, 0.2, j.U)
	var valid := r._mp.size() % 2 == 0 and r._mp.size() == r._mu.size() and r._mp.size() == r._mc.size()
	for i in r._mp.size():
		var uv := r._mu[i]
		valid = valid and r._mp[i].is_finite() and uv.is_finite()
		valid = valid and uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0
	_check(valid, "malha de musculatura inválida")
	r._mp.clear()
	r._mu.clear()
	r._mc.clear()
	return PackedFloat32Array([flexor, extensor, wrist, quad, chest])


## Compara o mesmo gesto com velocidades diferentes de atualização.
## A coxa permanece elevada para separar a extensão do joelho da carga no pé.
func _motion(rate: int) -> Vector4:
	var r := Rig2D.new()
	var dt := 1.0 / rate
	var peak := Vector4.ZERO
	r.pose = {"na_s": 82.0, "na_e": 117.0, "nl_h": 80.0, "nl_k": 108.0}
	r.secondary(dt)
	var flexed := r.pose.duplicate()
	for i in range(1, rate / 3 + 1):
		var t := 1.0 - absf(6.0 * i / rate - 1.0)
		r.pose = {"na_s": 82.0, "na_e": 117.0 - 110.0*t, "nl_h": 80.0, "nl_k": 108.0 - 101.0*t}
		r.secondary(dt)
		peak = peak.max(Vector4(r.pose.push_na, r.pose.quad_nl, r.pose.flex_na, r.pose.ham_nl))
		if is_equal_approx(t, 1.0):
			_check(r.pose.push_na > r.pose.push_fa + 0.35, "extensão do braço sem ativar tríceps")
			_check(r.pose.quad_nl > r.pose.quad_fl + 0.35, "extensão da perna sem ativar quadríceps")
			var opposite := Rig2D.swap_sides(r.pose)
			var halfway := Rig2D.blend(flexed, r.pose, 0.5)
			for k in Rig2D.MUSCLES.size():
				var key: String = Rig2D.MUSCLES[k]
				_check(opposite[key] == r.pose[Rig2D.MUSCLES[k ^ 1]], "câmera invertida em " + key)
				_check(is_equal_approx(halfway[key], 0.5*(r.pose[key] + flexed[key])), "reprise de " + key)
	_check(r.pose.flex_na > r.pose.flex_fa + 0.38, "recolhimento sem ativar bíceps")
	_check(r.pose.ham_nl > r.pose.ham_fl + 0.38, "recolhimento sem ativar posterior")
	r.ko = true
	for i in rate:
		r.secondary(dt)
	for key in Rig2D.MUSCLES:
		_check(r.pose[key] < 0.001, "contração residual em " + key)
	return peak


## A orelha divide o atlas com os reflexos. Verifica o recorte,
## inclusive nas tomadas de perto, e a transparência das margens.
func _profile_light() -> void:
	var atlas := Image.create(int(Rig2D.ATLAS_W), Rig2D.SHADE_H, false, Image.FORMAT_RGBA8)
	var spot := Rect2i(Rig2D.SPOT_X, Rig2D.SPOT_Y, Rig2D.SPOT_SIZE, Rig2D.SPOT_SIZE)
	var ear := Rect2i(Rig2D.EAR_X, Rig2D.SPOT_Y, Rig2D.EAR_W, Rig2D.EAR_H)
	_check(not spot.intersects(ear) and Rect2i(Vector2i.ZERO, atlas.get_size()).encloses(ear), "Cartilagem fora do atlas")
	Rig2D._ear_shade(atlas)
	for uv: Vector2 in Rig2D._ear_uv:
		var px := Vector2i(uv * Vector2(atlas.get_size()))
		_check(ear.has_point(px) and atlas.get_pixelv(px).a < 0.01, "Contorno da orelha sem transparência")
	var center := ear.get_center()
	var canal := atlas.get_pixelv(center + Vector2i(7, 6))
	var ridge := atlas.get_pixelv(center + Vector2i(-6, 0))
	_check(canal.a > 0.9 and ridge.get_luminance() > canal.get_luminance() + 0.21, "Relevo da orelha invertido")
	var nape := Rig2D.NAPE_RECT
	_check(not nape.intersects(spot) and not nape.intersects(ear) and Rect2i(Vector2i.ZERO, atlas.get_size()).encloses(nape), "Nuca fora do atlas")
	Rig2D._nape_shade(atlas)
	var lit := atlas.get_pixelv(nape.get_center() + Vector2i(4,0))
	var pit := atlas.get_pixelv(nape.get_center() + Vector2i(-6,0))
	_check(lit.a > 0.99 and lit.get_luminance() > pit.get_luminance() + 0.081, "Relevo do pescoço sem sombra lateral")
	_check(atlas.get_pixelv(center + Vector2i(7, 6)) == canal, "Nuca invadiu a orelha")


## Altera a composição sem recriar o atleta. O editor precisa refazer o
## perfil da musculatura, mantendo as articulações e os pontos de contato.
func _composition(rig: Rig2D) -> void:
	var original := rig.face.duplicate(true)
	var joints := rig.joints(123.0, 389.0, 48.0)
	var widths: Array[Vector3] = []
	for mass: float in [57.0, 101.0, 57.0]:
		rig.face.merge({"weight_kg": mass, "stature_cm": 178.0, "body_fat": 0.16, "muscle": 0.64}, true)
		rig._prep()
		var arm := (rig._arm_p[0] as PackedFloat32Array).bsearch(0.71)
		var leg := (rig._leg_p[0] as PackedFloat32Array).bsearch(1.03)
		var cuff := (rig._arm_p[0] as PackedFloat32Array).bsearch(2.51)
		widths.append(Vector3(rig._arm_p[2][arm], rig._leg_p[1][leg], rig._arm_p[1][cuff]))
		var current := rig.joints(123.0, 389.0, 48.0)
		for key in ["na_el", "na_wr", "nl_kn", "nl_an"]:
			_check(joints[key] == current[key], "O volume mudou o contato em " + key)
	_check(widths[1].x > 1.08 * widths[0].x and widths[1].y > 1.06 * widths[0].y, "Distribuição da massa no perfil")
	_check(widths[1].z / widths[0].z < widths[1].x / widths[0].x, "O punho engrossou na proporção do braço")
	_check(widths[0] == widths[2], "Contorno residual após desfazer")
	rig.face = original
	rig._prep()


## A trama pode ceder nas duas direções. A deformação só muda o
## material e não pode inverter os fios nem invadir as ilhas vizinhas.
func _cloth_and_skin() -> void:
	var rig := Rig2D.new()
	rig._begin()
	for i in 31:
		rig._row(Vector2.DOWN * i,Vector2.RIGHT,6.0,6.0,Color.WHITE,i*0.05)
	var points := PackedVector2Array()
	var original := PackedVector2Array()
	for twist: float in [0.0, -0.169, 0.169]:
		rig._mp.clear()
		rig._mu.clear()
		rig._mc.clear()
		rig._fabric_grain(0.0,1.5,0.82,twist)
		if twist == 0.0:
			points = rig._mp.duplicate()
			original = rig._mu.duplicate()
		else:
			_check(points == rig._mp and original != rig._mu, "cisalhamento da trama")
		for i in rig._mu.size():
			var y := rig._mu[i].y * Rig2D.SHADE_H
			_check(y > Rig2D.FIBER_Y and y < Rig2D.GLOSS_Y, "trama fora do atlas")
			_check(i < 2 or rig._mu[i-2].y < rig._mu[i].y, "trama invertida")
	# Conferir a fileira do atlas na malha desenhada, incluindo a
	# inserção configurada no editor e a carga do golpe ao mesmo tempo.
	for part: int in [4, 5]:
		for sign_k: float in [-1.0, 1.0]:
			rig.face["anatomy"] = {"bicep_peak": sign_k * 0.107, "calf_height": sign_k * 0.093}
			rig.pose = {"flex_na": 1.0, "push_na": 1.0, "quad_nl": 1.0, "ham_nl": 1.0}
			var joint := Rig2D.L_UARM if part == 4 else Rig2D.L_THIGH
			var length := joint + (Rig2D.L_FARM if part == 4 else Rig2D.L_SHIN)
			rig._begin()
			rig._mp.clear()
			rig._mu.clear()
			rig._mc.clear()
			for i in 201:
				var t := lerpf(0.0, joint, i / 100.0) if i <= 100 else lerpf(joint, length, (i - 100) / 100.0)
				rig._row(Vector2.DOWN * 50.0 * t, Vector2.RIGHT, 12.0, 12.0, Color.WHITE, t)
			rig._emit("na" if part == 4 else "nl", 1.0, 0.0, 1.0, 0, part)
			_check(rig._mu.size() == 6 * 201, "Faixas de iluminação incompletas")
			for first in [0, 4 * 201 + 1]:
				var previous := -1.0
				for i in 201:
					var v := rig._mu[first + i * 2].y * Rig2D.SHADE_H
					v = (v - 24.5 - 192.0 * rig.surface_row) / 191.0
					_check(v > previous and v <= 1.00001, "Relevo anatômico invertido")
					if i == 100:
						_check(is_equal_approx(v, joint / length), "Inserção deslocada sobre a articulação")
					previous = v


## Mantém a seção central fixa e fecha apenas as duas adjacentes.
## O cotovelo recebe sombra pela frente, o joelho pelo lado de trás.
func _fold_light() -> void:
	for part in [4,5]:
		var rig := Rig2D.new()
		var t := Rig2D.L_UARM if part == 4 else Rig2D.L_THIGH
		var shades := PackedVector2Array()
		for angle: float in [0.0,1.05]:
			rig._begin()
			rig._mp.clear()
			rig._mu.clear()
			rig._mc.clear()
			for i in range(-6,7):
				var n := Vector2.RIGHT.rotated(signf(i) * angle)
				rig._row(Vector2.DOWN * i * 7.0,n,14.0,14.0,Color("#815337"),t + i * 0.1)
			rig._emit("na" if part == 4 else "nl",1.0,0.0,1.0,0,part)
			var front := rig._mc[12].get_luminance()
			var back := rig._mc[4 * 13 + 13].get_luminance()
			shades.append(Vector2(front,back))
		var loss := shades[0] - shades[1]
		var inside := 0 if part == 4 else 1
		_check(loss[inside] > loss[1 - inside] + 0.034, "Sombra no lado errado da flexão")


func _sweat() -> void:
	# O fio desce na tela mesmo quando o braço aponta para o alto.
	for angle: float in [0.0, PI / 2.0, PI, -PI / 2.0]:
		var rig := Rig2D.new()
		var axis := Vector2.DOWN.rotated(angle)
		rig._begin()
		for i in 9:
			rig._row(axis * 25.0 * i, axis.orthogonal(), 42.0, 42.0, Color.WHITE, i * 0.25)
		rig.sweat_phase = 0.69
		rig.sheen = 0.0
		rig._runoff(1.0, 0.0, 0.0, 100.0, 0.013, 1.0)
		_check(rig._mp.is_empty(), "Suor em pele seca")
		rig.sheen = 1.0
		rig._runoff(1.0, 0.0, 0.0, 100.0, 0.013, 1.0)
		_check(not rig._mp.is_empty(), "Gota de suor ausente")
		for point in rig._mp:
			_check(point.is_finite() and point.y > axis.y * 100.0, "Gota subiu pela pele")


## A normal lateral atravessa a volta inteira, inclusive a passagem
## de +π para -π. Nenhuma marca pode trocar o atleta ou a ilha no atlas.
func _lateral_normals() -> void:
	for side in 2:
		var rig := Rig2D.new()
		rig.skin_slot = side
		rig.sculpt = true
		rig._begin()
		for row in 257:
			var axis := Vector2.RIGHT.rotated(TAU * row / 256.0)
			rig._row(Vector2.DOWN * row, axis, 10., 10., Color.WHITE, row * .01)
		rig._emit("fa", .76, 0., 1., 0, 4.)
		_check(rig._mu.size() == 514, "A marca da pele mudou a topologia")
		for i in rig._mu.size():
			var uv := rig._mu[i]
			var code := floori(uv.x * .5)
			var pixel := (uv.x - 2. * code) * Rig2D.ATLAS_W
			var angle := float((code - 1) >> 1) * TAU / 256.
			var axis := Vector2.RIGHT.rotated(angle)
			_check(((code - 1) & 1) == side, "Suor atribuído ao outro atleta")
			_check(axis.dot(rig._ns[i >> 1]) > .9999, "A normal mudou de fileira")
			_check(absf(pixel - (639.5 if i % 2 == 0 else 512.5)) < .07, "A textura do braço migrou no atlas")


func _run() -> void:
	_lateral_normals()
	_cloth_and_skin()
	_fold_light()
	_sweat()
	_profile_light()
	var fast := _motion(120)
	for fps in [30, 60]:
		_check((_motion(fps) - fast).length() < 0.18, "carga variou com o tempo do quadro")
	var world := GameWorld.new()
	world.rng.seed = 27032
	var count := 0
	for category: String in ["M61", "M77", "M120", "F52", "F61"]:
		var athlete := FighterGenerator.make(world, category, 78.0, 27, false, "BRA")
		var stored := JSON.stringify(athlete.look)
		var rng := world.rng.state
		for facing: float in [1.0, -1.0]:
			var rig := Rig2D.from_fighter(world, athlete, facing)
			rig._prep()
			_composition(rig)
			rig._ink_ready()
			var contour := Rig2D._profile_curve(rig._hp)
			_check(not Geometry2D.triangulate_polygon(contour).is_empty(), "Curva de perfil inválida")
			var head := rig._jaw_mesh(rig._hp_fan, 1.0)
			_check(head.size() == rig._head_uv.size() and head != rig._hp_fan, "Mandíbula não acompanha a fala")
			var neck_pose := rig.joints(123.0, 389.0, 48.0)
			var axis := ((neck_pose.neck as Vector2) - (neck_pose.hip as Vector2)).normalized()
			var across := Vector2(-axis.y, axis.x) * facing
			rig._neck(neck_pose, rig.skin, across, neck_pose.U)
			var rest_neck := rig._mp.duplicate()
			rig._mp.clear()
			rig._mu.clear()
			rig._mc.clear()
			rig.talk = 1.0
			rig._neck(neck_pose, rig.skin, across, neck_pose.U)
			_check(rest_neck.size() == rig._mp.size() and rest_neck != rig._mp, "Sombra imóvel sob o queixo")
			rig.talk = 0.0
			for angle: int in [4, 41, 83, 111, 127]:
				rig.pose.merge({"na_s":66.0, "na_e":float(angle), "nl_k":31.0, "tw":15.0},true)
				var j := rig.joints(123.0, 389.0, 48.0)
				var rest := _measure(rig,j,0.0)
				var firm := _measure(rig,j,1.0)
				# Com a pose e o esforço global fixos, apenas o lado
				# que recebeu a carga deve mudar de contorno.
				if angle in [4,111]:
					var saved := rig.pose.duplicate()
					var flex := angle > 90
					var index := 0 if flex else 1
					for key in Rig2D.MUSCLES:
						rig.pose[key] = 0.0
					rig.pose["flex_fa" if flex else "push_fa"] = 0.94
					rig.pose.quad_fl = 0.92
					_check(_measure(rig,j,0.0) == rest, "carga de um lado contaminou o outro")
					var swapped := Rig2D.swap_sides(rig.pose)
					for key in Rig2D.MUSCLES:
						rig.pose[key] = swapped[key]
					var active := _measure(rig,j,0.0)
					_check(active[index] > rest[index], "o pulso de carga não chegou ao braço")
					_check(active[3] > rest[3], "o pulso de carga não chegou à coxa")
					_check(active[2] == rest[2], "o pulso de carga deformou o punho")
					rig.pose = saved
					count += 2
				if angle > 90:
					_check(firm[0] > rest[0], "bíceps sem resposta na guarda")
				if angle < 10:
					_check(firm[1] > rest[1], "tríceps sem resposta na extensão")
				_check(is_equal_approx(firm[2],rest[2]), "contração chegou à articulação do punho")
				_check(firm[3] > rest[3], "quadríceps insensível à carga")
				_check(firm[4] > rest[4], "parede torácica insensível à carga")
				count += 2
		_check(stored == JSON.stringify(athlete.look) and world.rng.state == rng, "desenho alterou a carreira")
	print("Musculatura · %d poses, %d falhas" % [count, failures])
	quit(1 if failures else 0)
