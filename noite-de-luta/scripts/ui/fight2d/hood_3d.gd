extends RefCounted
## Capuz do moletom e do roupão: erguido, cobre o crânio deste atleta e deixa o rosto na sombra da borda; caído, é o rolo de pano
## dobrado atrás do pescoço. A forma é medida na cabeça dele, como a do capacete.

const Sheet := preload("res://scripts/ui/fight2d/boxing_headgear_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")


static func wear(body: Human3D, r: Rig2D, up: bool) -> MeshInstance3D:
	var tool := Sheet.new()
	var fine := Quality.of("corpo") >= Quality.HIGH
	if up:
		_raised(tool, body, r, 44 if fine else 28, 13 if fine else 9)
	else:
		_fallen(tool, body, 36 if fine else 22, 14 if fine else 9)
	var arr := tool.arrays(Human3D.B_HEAD if up else Human3D.B_CHEST)
	_hang(body, arr, up)
	if not up:
		_tone = PackedColorArray()
		_tone.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		_tone.fill(r.shirt)
	arr[Mesh.ARRAY_COLOR] = _tone
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.5 if r.boxing else 0.92
	m.metallic_specular = 0.32 if r.boxing else 0.14
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := body._instance(mesh, m)
	mi.name = "Capuz"
	if up:
		WalkHat3D._press(body, true)
	return mi


## Casca em volta do eixo que sai pelo rosto: cada linha é uma volta inteira, da borda até o fundo.
static func _raised(tool: RefCounted, body: Human3D, r: Rig2D, cols: int, steps: int) -> void:
	tool._measure(body)
	var u := body.unit
	var bulk: float = 0.20 * r.hair_bulk_under_gear()
	var rows := []
	var heights := []
	# A borda é dobrada: duas linhas por dentro antes da de fora.
	for j in range(-2, steps + 1):
		var v := maxf(0.0, float(j) / steps)
		var row := PackedVector3Array()
		for i in cols + 1:
			var phi := TAU * (float(i) / cols)
			var down := 0.5 - 0.5 * cos(phi)
			var open := lerpf(0.98, 1.42, smoothstep(0.05, 0.75, down))
			var away := lerpf(open, PI, pow(v, 0.86))
			if j < 0:
				away += 0.05 * (-j)
			var dir := Vector3(cos(away), sin(away) * cos(phi), sin(away) * sin(phi))
			var tilt := clampf(asin(dir.y), -1.25, 1.5)
			var side := atan2(dir.z, dir.x)
			var gap := 0.17 + bulk + 0.16 * sin(PI * v) + 0.20 * smoothstep(0.55, 1.0, v) * (1.0 - down)
			gap += 0.030 * sin(phi * 9.0 + 5.0 * v) * v * (1.0 - v) * 4.0
			# No alto a borda avança como uma aba mole.
			gap += 0.16 * (1.0 - smoothstep(0.0, 0.28, v)) * (1.0 - down)
			if j < 0:
				gap -= 0.055 * (-j)
			row.append(tool._c + Vector3(cos(side) * cos(tilt), sin(tilt), sin(side) * cos(tilt)) * (tool._reach(side, tilt) + gap * u))
		rows.append(row)
		heights.append(v)
	tool._sheet(rows, heights, Rect2(0, 0, 1, 1), true)
	_paint(tool, r, cols, rows.size(), 4)


## Rolo caído: um tubo que nasce na frente da gola, engrossa e desce atrás da nuca.
static func _fallen(tool: RefCounted, body: Human3D, cols: int, steps: int) -> void:
	var u := body.unit
	var neck: Vector3 = body.joint_pos["neck"]
	var rows := []
	var heights := []
	for j in steps + 1:
		var s := TAU * float(j) / steps
		var row := PackedVector3Array()
		for i in cols + 1:
			var a := lerpf(0.62, TAU - 0.62, float(i) / cols)
			var back := 0.5 - 0.5 * cos(a)
			var thick := lerpf(0.10, 0.34, smoothstep(0.1, 0.95, back)) * (0.25 + 0.75 * smoothstep(0.0, 0.10, sin(PI * float(i) / cols)))
			thick *= 1.0 + 0.08 * sin(a * 7.0 + s)
			var ring := Vector3(cos(a) * lerpf(0.80, 0.98, back), 0.0, sin(a) * 0.98)
			var mid := neck + (Vector3(0.05, 0.0, 0.0) + ring + Vector3.UP * (lerpf(-0.62, -0.10, smoothstep(0.0, 0.5, back)) - 0.30 * smoothstep(0.7, 1.0, back))) * u
			var out := ring.normalized()
			# A parte de baixo pesa: o rolo cai em gota para fora.
			var drop := Vector3.DOWN * 0.34 * smoothstep(0.55, 1.0, back) * maxf(0.0, -sin(s)) * u
			row.append(mid + (out * cos(s) + Vector3.UP * sin(s) * 0.85) * thick * u + drop + out * 0.10 * u * smoothstep(0.55, 1.0, back) * maxf(0.0, -sin(s)))
		rows.append(row)
		heights.append(float(j) / steps)
	tool._sheet(rows, heights, Rect2(0, 0, 1, 1), false, true)


static var _tone := PackedColorArray()


static func _paint(tool: RefCounted, r: Rig2D, cols: int, rows: int, seam: int) -> void:
	_tone = PackedColorArray()
	for j in rows:
		for i in cols + 1:
			# A borda com o vivo e, no meio do alto, a costura que divide o capuz em dois.
			var c := r.shirt
			if r.boxing and j < seam:
				c = r.trim
			elif j == seam or i == 0 or i == cols:
				c = r.shirt.darkened(0.22)
			_tone.append(c)


## O pano de baixo do capuz segue o pescoço e o peito, para não girar por cima do ombro.
static func _hang(body: Human3D, arr: Array, up: bool) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var neck: float = (body.joint_pos["neck"] as Vector3).y
	for i in v.size():
		var held := (1.0 - smoothstep(-0.35, 1.05, (v[i].y - neck) / body.unit)) if up else 0.86
		bones[i * 4 + 1] = Human3D.B_CHEST if up else Human3D.B_NECK
		weights[i * 4] = 1.0 - held if up else held
		weights[i * 4 + 1] = held if up else 1.0 - held
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
