class_name MedicKit3D
extends RefCounted
## O que o médico da noite leva no corpo: óculos de grau, cordão e credencial. Os óculos são medidos no rosto
## já individualizado e seguem a cabeça; o cordão deita na camisa pelos mesmos ossos dela; a credencial
## pende do cordão com peso próprio e balança quando ele se abaixa para olhar o atleta.

const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
## Largura, altura e espessura da credencial, em decímetros.
const CARD := Vector3(0.84, 1.22, 0.022)
## Até onde o cordão desce no peito, no molde.
const DROP := 4.42

var glasses: MeshInstance3D
var card: MeshInstance3D
var _pivot := Vector3.ZERO
var _tip := Vector3.ZERO
var _was := Vector3.ZERO
var _fresh := true
var _unit := 0.44


static func make(r: Rig2D, body: Human3D, parent: Node3D) -> MedicKit3D:
	if r.duty != "medico":
		return null
	var k := MedicKit3D.new()
	k._unit = body.unit
	var seed_v := absi(hash(int(r.face.get("seed", r.face.get("texture_seed", 7)))))
	if seed_v % 5 < 3 or int(r.face.get("age", 40)) > 52:
		k.glasses = _node(parent, _spectacles(body, seed_v), null)
		k.glasses.set_surface_override_material(0, _frame(seed_v))
		k.glasses.set_surface_override_material(1, _lens())
	k._pivot = _sternum(body)
	k.card = _node(parent, _badge(body.unit), null)
	k.card.set_surface_override_material(0, _print())
	k.card.set_surface_override_material(1, _metal())
	return k


static func _node(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = 2
	parent.add_child(mi)
	return mi


func free_nodes() -> void:
	for mi: MeshInstance3D in [glasses, card]:
		if is_instance_valid(mi):
			mi.queue_free()


## Um quadro: os óculos colam na cabeça e a credencial cai do cordão com a gravidade.
func pose(body: Human3D, dt: float) -> void:
	if glasses != null:
		glasses.transform = body.block(Body3D.B_HEAD)
	var chest := body.block(Body3D.B_CHEST)
	var at: Vector3 = chest * _pivot
	var out := chest.basis.x.normalized()
	var long := CARD.y * _unit
	var rest := at + Vector3.DOWN * long
	if _fresh or _tip.distance_to(at) > long * 3.0:
		_tip = rest
		_was = rest
		_fresh = false
	var step := clampf(dt, 0.0, 0.05)
	if step > 0.0:
		var speed := (_tip - _was) * pow(0.14, step)
		_was = _tip
		_tip += speed + Vector3.DOWN * 39.2 * step * step
	var arm := (_tip - at).normalized() * long
	# Não entra na barriga: encosta na camisa e escorrega por ela.
	var gap := arm.dot(out)
	if gap < 0.05 * long:
		arm = (arm + out * (0.05 * long - gap)).normalized() * long
	_tip = at + arm
	var down := arm.normalized()
	var front := (out - down * out.dot(down)).normalized()
	card.transform = Transform3D(Basis(front, -down, front.cross(-down)).orthonormalized(), at)


## Ponto da camisa no osso do peito onde as duas pontas do cordão se juntam.
static func _sternum(body: Human3D) -> Vector3:
	var d := HumanData.get_one()
	return _shirt(d, body, DROP, 0.0) + Vector3(0.075, 0.0, 0.0) * body.unit


## Frente da camisa nesta altura e lado do molde, pela média dos pontos mais próximos.
static func _shirt(d: HumanData, body: Human3D, y: float, z: float) -> Vector3:
	var spot := Vector3.ZERO
	var total := 0.0
	for v in _front(d):
		var g := d.pos[v]
		var gap := (g.y - y) * (g.y - y) + (g.z - z) * (g.z - z)
		if gap > 0.16:
			continue
		var w := 1.0 / pow(gap + 0.004, 2.0)
		spot += body.shape_pos[v] * w
		total += w
	return spot / maxf(total, 1e-6)


static var _plane := PackedInt32Array()


static func _front(d: HumanData) -> PackedInt32Array:
	if _plane.is_empty():
		var seen := {}
		for q in d.tris["cloth"]:
			var v: int = d.rpos[q]
			var g := d.pos[v]
			if not seen.has(v) and g.x > 0.15 and g.y > 3.6 and g.y < 6.1 and absf(g.z) < 1.3:
				seen[v] = true
				_plane.append(v)
	return _plane


## Cordão: duas fitas que saem de baixo da gola e se juntam no peito. Devolve os arrays com os ossos da camisa.
static func lanyard(d: HumanData, p: PackedVector3Array, ns: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, unit: float, tape: Color) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var idx := PackedInt32Array()
	const STEPS := 18
	for side: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		var up := PackedVector3Array()
		var near := PackedInt32Array()
		for s in STEPS + 1:
			var t := float(s) / STEPS
			var y := lerpf(5.72, DROP, t)
			var z := side * 0.66 * pow(1.0 - t, 0.82)
			var best := -1
			var least := INF
			var spot := Vector3.ZERO
			var turn := Vector3.ZERO
			var total := 0.0
			for q in _front(d):
				var g := d.pos[q]
				var gap := (g.y - y) * (g.y - y) + (g.z - z) * (g.z - z)
				if gap < least:
					least = gap
					best = q
				if gap < 0.12:
					var w := 1.0 / pow(gap + 0.004, 2.0)
					spot += p[q] * w
					turn += ns[q] * w
					total += w
			if total <= 0.0:
				spot = p[best]
				turn = ns[best]
				total = 1.0
			turn = turn.normalized()
			line.append(spot / total + turn * (0.17 + 0.02 * sin(t * PI)) * unit)
			up.append(turn)
			near.append(best)
		for s in STEPS + 1:
			var go := (line[mini(s + 1, STEPS)] - line[maxi(s - 1, 0)]).normalized()
			var across := go.cross(up[s]).normalized() * 0.072 * unit
			for k in 2:
				v.append(line[s] + across * (1.0 if k == 0 else -1.0))
				n.append(up[s])
				c.append(tape if s % 4 != 1 else tape.lightened(0.10))
				bs.append_array(bones.slice(near[s] * 4, near[s] * 4 + 4))
				ws.append_array(weights.slice(near[s] * 4, near[s] * 4 + 4))
			if s < STEPS:
				var o := v.size() - 2
				idx.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_BONES] = bs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Armação e lentes no espaço de repouso da cabeça. Superfície 0: armação; 1: lentes.
static func _spectacles(body: Human3D, seed_v: int) -> ArrayMesh:
	var d := HumanData.get_one()
	var u := body.unit
	var eye := Vector3.ZERO
	var n := 0
	for q in d.tris["eyes"]:
		var p := body.shape_pos[d.rpos[q]]
		if p.z > 0.0:
			eye += p
			n += 1
	eye /= maxi(1, n)
	var head := {}
	for q in d.tris["head"]:
		head[d.rpos[q]] = true
	# A lente fica um dedo à frente da córnea, nunca dentro da sobrancelha ou da maçã do rosto.
	var front := -INF
	var ear := Vector3.ZERO
	for v: int in head:
		var p := body.shape_pos[v]
		if p.z < 0.0:
			continue
		if absf(p.y - eye.y) < 0.30 * u and absf(p.z - eye.z) < 0.26 * u:
			front = maxf(front, p.x)
		if absf(p.y - eye.y) < 0.35 * u and p.z > ear.z:
			ear = p
	var half := Vector2(0.255, 0.178 + 0.012 * (seed_v % 3)) * u
	var power := 3.4 if seed_v % 2 == 0 else 2.5
	var c := Vector3(front + 0.045 * u, eye.y - 0.035 * u, maxf(eye.z + 0.006 * u, 0.335 * u))
	# Lente curva: o lado de fora recua com a testa.
	var bend := func(z: float) -> float:
		return -0.34 / u * pow(maxf(0.0, absf(z) - 0.10 * u), 2.0)
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	var thick := (0.021 if seed_v % 4 != 1 else 0.012) * u
	const RIM := 44
	for side: float in [-1.0, 1.0]:
		var ring := PackedVector3Array()
		for i in RIM:
			var a := TAU * i / RIM
			var x := signf(cos(a)) * pow(absf(cos(a)), 2.0 / power) * half.x
			var y := signf(sin(a)) * pow(absf(sin(a)), 2.0 / power) * half.y
			# A parte de baixo é um pouco mais estreita que a de cima, como no rosto.
			x *= 1.0 - 0.07 * maxf(0.0, -y / half.y)
			var z := side * (c.z + x)
			ring.append(Vector3(c.x + bend.call(z), c.y + y, z))
		_tube(frame, ring, thick, thick * 1.25, true)
		var mid := Vector3(c.x + bend.call(side * c.z), c.y, side * c.z)
		lens.set_normal(Vector3.RIGHT)
		for i in RIM:
			for p: Vector3 in [mid, ring[i], ring[(i + 1) % RIM]]:
				# Curvatura da lente: a normal abre para fora, e o refletor vira um risco que corre nela.
				lens.set_normal((Vector3(1.0, 0.0, 0.0) + Vector3(0.0, (p.y - mid.y), (p.z - mid.z)) * 0.55 / u).normalized())
				lens.add_vertex(p)
		# Haste: sai da dobradiça, passa rente à têmpora e cai atrás da orelha.
		var hinge := Vector3(c.x + bend.call(c.z + half.x) - 0.01 * u, c.y + 0.55 * half.y, c.z + half.x + 0.018 * u)
		var top := Vector3(ear.x + 0.12 * u, ear.y + 0.215 * u, 0.0)
		var path := PackedVector3Array([Vector3(hinge.x + 0.012 * u, hinge.y, side * (hinge.z - 0.02 * u))])
		for k in 9:
			var t := float(k) / 8.0
			var x := lerpf(hinge.x, top.x, t)
			var y := lerpf(hinge.y, top.y, smoothstep(0.2, 1.0, t))
			var wide := hinge.z
			for v: int in head:
				var p := body.shape_pos[v]
				if p.z > 0.0 and absf(p.x - x) < 0.10 * u and absf(p.y - y) < 0.09 * u:
					wide = maxf(wide, p.z + 0.022 * u) if k < 7 else wide
			path.append(Vector3(x, y, side * lerpf(hinge.z, wide, smoothstep(0.0, 0.35, t))))
		var end := path[path.size() - 1]
		path.append(end + Vector3(-0.14, -0.05, -0.01 * side) * u)
		path.append(end + Vector3(-0.26, -0.20, -0.03 * side) * u)
		path.append(end + Vector3(-0.33, -0.38, -0.05 * side) * u)
		_tube(frame, path, thick * 0.72, thick * 1.25, false)
	# Ponte sobre o nariz.
	var inner := c.z - half.x
	var bridge := PackedVector3Array()
	for k in 7:
		var t := float(k) / 6.0 * 2.0 - 1.0
		bridge.append(Vector3(c.x + (0.030 - 0.012 * t * t) * u, c.y + 0.30 * half.y + 0.045 * u * (1.0 - t * t), t * inner))
	_tube(frame, bridge, thick * 0.9, thick * 1.1, false)
	frame.generate_normals()
	frame.index()
	var m := frame.commit()
	lens.index()
	lens.commit(m)
	return m


## Tubo de seção achatada ao longo de uma linha; `loop` fecha a volta.
static func _tube(st: SurfaceTool, path: PackedVector3Array, wide: float, tall: float, loop: bool) -> void:
	const SIDES := 8
	var count := path.size()
	var rows := []
	for i in count:
		var before := path[(i - 1 + count) % count] if loop or i > 0 else path[i]
		var after := path[(i + 1) % count] if loop or i < count - 1 else path[i]
		var go := (after - before).normalized()
		var out := Vector3.RIGHT if absf(go.x) < 0.7 else Vector3(0.0, 0.0, 1.0)
		out = (out - go * go.dot(out)).normalized()
		var up := go.cross(out)
		var row := PackedVector3Array()
		for k in SIDES:
			var a := TAU * (k + 0.5) / SIDES
			row.append(path[i] + out * cos(a) * tall + up * sin(a) * wide)
		rows.append(row)
	for i in (count if loop else count - 1):
		var a: PackedVector3Array = rows[i]
		var b: PackedVector3Array = rows[(i + 1) % count]
		for k in SIDES:
			var q := (k + 1) % SIDES
			for p: Vector3 in [a[k], b[k], a[q], a[q], b[k], b[q]]:
				st.add_vertex(p)


## Credencial plastificada com o prendedor de metal. O alto do cartão fica na origem.
static func _badge(u: float) -> ArrayMesh:
	var half := Vector2(CARD.x, CARD.y) * 0.5 * u
	var deep := CARD.z * u * 0.5
	var top := -0.13 * u
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: float in [1.0, -1.0]:
		var edge := PackedVector2Array()
		const ROUND := 0.055
		for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			var start := corner.angle() - PI * 0.25
			for k in 5:
				var a := start + PI * 0.5 * k / 4.0
				edge.append(corner * (half - Vector2.ONE * ROUND * u) + Vector2(cos(a), sin(a)) * ROUND * u)
		for i in edge.size():
			var tri := [Vector2.ZERO, edge[i], edge[(i + 1) % edge.size()]]
			if face < 0.0:
				tri.reverse()
			for q: Vector2 in tri:
				st.set_normal(Vector3(face, 0.0, 0.0))
				st.set_uv(Vector2(0.5 - q.x / half.x * 0.5 * face, 0.5 - q.y / half.y * 0.5))
				st.add_vertex(Vector3(deep * face, top - half.y + q.y, -q.x))
	var m := st.commit()
	var clip := SurfaceTool.new()
	clip.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(clip, PackedVector3Array([Vector3(0.0, 0.02, 0.0) * u, Vector3(0.012, -0.05, 0.0) * u, Vector3(0.016, -0.12, 0.0) * u, Vector3(0.014, -0.19, 0.0) * u]), 0.030 * u, 0.012 * u, false)
	clip.generate_normals()
	clip.commit(m)
	return m


static var _art: Texture2D


## Frente da credencial: faixa marinho, cruz e a função. Sem foto nem nome de pessoa.
static func _print() -> StandardMaterial3D:
	if _art == null:
		var img := Image.create(252, 366, false, Image.FORMAT_RGB8)
		img.fill(Color("#E4E8EA"))
		var navy := Color("#18253C")
		img.fill_rect(Rect2i(0, 0, 252, 84), navy)
		img.fill_rect(Rect2i(106, 14, 40, 7), Color("#E4E8EA"))
		img.fill_rect(Rect2i(116, 40, 20, 34), Color("#E4E8EA"))
		img.fill_rect(Rect2i(109, 47, 34, 20), Color("#E4E8EA"))
		img.fill_rect(Rect2i(76, 104, 100, 124), Color("#AEB9C2"))
		img.fill_rect(Rect2i(104, 124, 44, 52), Color("#7D8894"))
		img.fill_rect(Rect2i(90, 180, 72, 48), Color("#7D8894"))
		var word := KitBrands.letters(word_of(), KitBrands.FACES[1], 96)
		var wide := mini(210, roundi(word.get_width() * 50.0 / word.get_height()))
		word.resize(wide, 50, Image.INTERPOLATE_LANCZOS)
		for y in 50:
			for x in wide:
				var k := word.get_pixel(x, y).r
				var at := Vector2i((252 - wide) / 2 + x, 250 + y)
				img.set_pixelv(at, img.get_pixelv(at).lerp(navy, k))
		img.fill_rect(Rect2i(0, 322, 252, 44), Color("#3E7FB4"))
		img.generate_mipmaps()
		_art = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _art
	m.albedo_color = Color(0.86, 0.86, 0.86)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.24
	m.metallic_specular = 0.5
	return m


## Nome da função no uniforme. Sem letra na fonte do pano (chinês, russo) vale o inglês dos eventos.
static func word_of() -> String:
	var word := I18n.t("MÉDICO")
	var face: Font = load(KitBrands.FACES[1])
	for i in word.length():
		if not face.has_char(word.unicode_at(i)):
			return "DOCTOR"
	return word


static func _frame(seed_v: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var metal := seed_v % 4 == 1
	m.albedo_color = Color("#8C8F93") if metal else [Color("#15161A"), Color("#2C1C13"), Color("#1C2434")][seed_v % 3]
	m.metallic = 0.8 if metal else 0.0
	m.roughness = 0.30
	m.metallic_specular = 0.55
	return m


static func _lens() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.88, 0.90, 0.055)
	m.roughness = 0.06
	m.metallic_specular = 0.72
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _metal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#9DA2A8")
	m.metallic = 0.85
	m.roughness = 0.32
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func tape_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.62
	m.metallic_specular = 0.28
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
