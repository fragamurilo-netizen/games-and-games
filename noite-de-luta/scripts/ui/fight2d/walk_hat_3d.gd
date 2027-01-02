class_name WalkHat3D
extends RefCounted
## O chapéu que alguns atletas usam até a grade: a papakha de lã do Cáucaso e o tymaq cazaque.
## A malha é medida na cabeça já individualizada, no espaço de repouso, e segue o osso da cabeça.
## Só existe com a roupa de entrada: na luta ele já ficou com o córner.

const SHADER := preload("res://scripts/ui/fight2d/walk_hat.gdshader")
const SIDES := 56
## A equipe do córner trabalha de boné.
const CREW := ["tecnico", "auxiliar", "cutman"]


## Equipe de um atleta se veste igual: a mesma camiseta, com o sobrenome dele nas costas, e quase sempre o boné da noite.
## `who` decide quem vai de boné, e é a mesma pessoa toda vez.
static func uniform(r: Rig2D, name: String, nation: String, who: int) -> void:
	r.walk_name = name
	r.kit_nation = nation
	# O fio grisalho é sorteado um a um, e no corte baixo da equipe isso virava um quadriculado claro e escuro. Aqui o
	# cabelo e a barba ficam de um cinza só.
	var gray := clampf(float(r.face.get("gray", 0.0)), 0.0, 1.0)
	if gray > 0.0:
		r.face = r.face.duplicate()
		r.face["gray"] = 0.0
		r.hair = r.hair.lerp(Color("#77746F"), 0.75 * gray)
		r.beard = r.beard.lerp(Color("#6E6B67"), 0.75 * gray)
	if not r.beard_recipe.is_empty():
		r.beard_recipe = r.beard_recipe.duplicate()
		r.beard_recipe.merge({"salt": 0.0, "chin_salt": 0.0, "wing": 0.0}, true)
		# Barba aparada: a cheia é de cacho, e a câmera do córner chega perto o bastante para ver cada um como um gomo.
		r.beard_recipe["ln"] = minf(float(r.beard_recipe.get("ln", 0.0)), 0.03)
		r.beard_length = clampf(float(r.beard_recipe.ln) * 1.09, 0.0, 0.51) if r.has_beard else 0.0
	if float(r._hair_style.get("wing", 0.0)) > 0.0:
		r._hair_style = r._hair_style.duplicate()
		r._hair_style["wing"] = 0.0
	var habit := 0 if r.hair.get_luminance() > 0.30 and not r.bald else absi(who) % 7
	r.headwear = "" if habit >= 5 else ("bone_tras" if habit == 4 else "bone")
	r.tee_cap = Color("#15171B")
	r.tee_cap_brim = Color("#15171B")


static func make(r: Rig2D, body: Human3D, parent: Node3D) -> MeshInstance3D:
	if (r.tee or r.outfit == "walk" or r.duty in CREW) and r.headwear.begins_with("bone"):
		return _cap(r, body, parent)
	_press(body, false)
	if r.outfit != "walk" or not r.headwear in ["papakha", "tymaq"]:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(r, body)
	mi.layers = 2
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("unit", body.unit)
	var fox := r.headwear == "tymaq"
	m.set_shader_parameter("wool", Color("#7A5230") if fox else Color("#E4DED2"))
	m.set_shader_parameter("lining", Color("#2A2E3C") if fox else Color("#D8D0C2"))
	m.set_shader_parameter("curl", 0.25 if fox else 1.0)
	mi.material_override = m
	parent.add_child(mi)
	return mi


## Cabelo achatado pelo boné, e de volta ao corte dele quando o boné sai.
static func _press(body: Human3D, on: bool) -> void:
	for m: ShaderMaterial in body.hair_mats:
		if on and not m.has_meta("solto"):
			var was: Variant = m.get_shader_parameter("hair_a")
			if was is Vector4:
				m.set_meta("solto", was)
				m.set_shader_parameter("hair_a", Vector4(minf(was.x, 0.03), minf(was.y, 0.03), 0.0, 0.0))
		elif not on and m.has_meta("solto"):
			m.set_shader_parameter("hair_a", m.get_meta("solto"))
			m.remove_meta("solto")


const COLS := 60
const TURNS := 24
const TILTS := 10
const TILT_LOW := -0.62


## Distância do crânio até `c` em cada direção (volta × inclinação), lida na malha da própria cabeça, sem as orelhas.
static func _skull(body: Human3D, c: Vector3) -> PackedFloat32Array:
	var d := HumanData.get_one()
	var sum := PackedFloat32Array()
	var many := PackedFloat32Array()
	sum.resize(TURNS * TILTS)
	many.resize(TURNS * TILTS)
	for q in d.tris["head"]:
		var v: int = d.rpos[q]
		var a := d.pos[v]
		if a.y < 7.45 and (a.x > -0.15 or a.y < 6.9):
			continue
		var p := body.shape_pos[v] - c
		var far := p.length()
		var i := posmod(roundi(atan2(p.z, p.x) / TAU * TURNS), TURNS)
		var k := clampi(roundi((asin(clampf(p.y / maxf(far, 0.001), -1.0, 1.0)) - TILT_LOW) / (PI * 0.5 - TILT_LOW) * (TILTS - 1)), 0, TILTS - 1)
		sum[k * TURNS + i] += far
		many[k * TURNS + i] += 1.0
	var out := PackedFloat32Array()
	out.resize(TURNS * TILTS)
	# Buraco da malha leva a média de quem está em volta; duas passadas deixam o pano sem calombo.
	for turn in 3:
		for k in TILTS:
			for i in TURNS:
				var total := 0.0
				var weight := 0.0
				for dk in range(-1 - int(turn == 0), 2 + int(turn == 0)):
					for di in range(-1 - int(turn == 0), 2 + int(turn == 0)):
						var n := clampi(k + dk, 0, TILTS - 1) * TURNS + posmod(i + di, TURNS)
						var near := 1.0 / (1.0 + 3.0 * (dk * dk + di * di))
						if turn == 0:
							if many[n] > 0.0:
								total += near * sum[n] / many[n]
								weight += near
						else:
							total += near * sum[n]
							weight += near
				out[k * TURNS + i] = total / weight if weight > 0.0 else 0.0
		sum = out.duplicate()
	return out


static func _reach(skull: PackedFloat32Array, a: float, tilt: float) -> float:
	var x := fposmod(a / TAU * TURNS, float(TURNS))
	var y := clampf((tilt - TILT_LOW) / (PI * 0.5 - TILT_LOW) * (TILTS - 1), 0.0, TILTS - 1.001)
	var i := int(x)
	var k := int(y)
	var j := (i + 1) % TURNS
	var i0 := i % TURNS
	return lerpf(lerpf(skull[k * TURNS + i0], skull[k * TURNS + j], x - i), lerpf(skull[(k + 1) * TURNS + i0], skull[(k + 1) * TURNS + j], x - i), y - k)


## Um ponto do pano: `a` em volta da cabeça, `h` da borda (0) ao botão (1). O boné segue o crânio com a folga da carneira,
## e a frente, armada, fica um pouco mais de pé.
static func _on_cap(skull: PackedFloat32Array, c: Vector3, u: float, a: float, h: float, nose: float) -> Vector3:
	var low := _rim(cos(a), nose < 0.0) * u
	var base := asin(clampf(low / maxf(0.01, _reach(skull, a, 0.0)), -0.6, 0.6))
	var tilt := lerpf(base, PI * 0.5, h)
	var front := smoothstep(0.20, 0.85, cos(a) * nose)
	var gap := 0.050 + 0.075 * smoothstep(0.0, 0.34, h) + 0.055 * front * smoothstep(0.0, 0.34, h) * (1.0 - smoothstep(0.42, 1.0, h)) - 0.007 * pow(absf(cos(a * 3.0)), 30.0) * smoothstep(0.02, 0.15, h)
	return c + Vector3(cos(a) * cos(tilt), sin(tilt), sin(a) * cos(tilt)) * (_reach(skull, a, tilt) + gap * u)


## Boné de aba curva: seis gomos, pesponto, botão no alto e a marca na frente. "bone_tras" vai virado.
static func _cap(r: Rig2D, body: Human3D, parent: Node3D) -> MeshInstance3D:
	_press(body, true)
	var at := _measure(body)
	var u := body.unit
	var c := Vector3(at.c.x, at.brow, at.c.z)
	var skull := _skull(body, c)
	var back := r.headwear == "bone_tras"
	var nose := -1.0 if back else 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 13
	for k in ROWS + 1:
		var h := float(k) / ROWS
		for i in COLS + 1:
			var a := TAU * i / COLS
			var shade := r.tee_cap.darkened(0.16 if k == 0 else 0.0)
			if i % (COLS / 6) == 0 and k > 0:
				shade = shade.lightened(0.035) if r.duty in CREW else shade.darkened(0.10)
			elif r.duty in CREW:
				# Os gomos da frente são lisos; do meio para trás o pano é mais claro, como o boné de duas cores da equipe.
				shade = shade.lightened(0.05 * smoothstep(0.35, -0.35, cos(a) * nose))
			st.set_color(shade)
			st.set_uv(Vector2(float(i) / COLS, h))
			st.add_vertex(_on_cap(skull, c, u, a, h, nose))
	for k in ROWS:
		for i in COLS:
			var p := k * (COLS + 1) + i
			var q := p + COLS + 1
			for v: int in [p, q, p + 1, p + 1, q, q + 1]:
				st.add_index(v)
	# Aba: nasce na borda do boné, na testa ou na nuca, avança sete centímetros e cai dos lados.
	var first := (ROWS + 1) * (COLS + 1)
	const ACROSS := 18
	const OUT := 7
	for face in 2:
		for j in OUT + 1:
			var reach := float(j) / OUT
			for i in ACROSS + 1:
				var s := float(i) / ACROSS * 2.0 - 1.0
				var a := s * 1.08 + (PI if back else 0.0)
				var root := _on_cap(skull, c, u, a, 0.012, nose)
				var wide := pow(maxf(0.0, 1.0 - pow(absf(s), 2.5)), 0.5)
				var length := 0.69 * u * wide
				# A queda acompanha o comprimento: na ponta de cada lado a aba morre na borda, sem quina.
				var fall := reach * wide
				var tone: Color = r.tee_cap_brim if face == 0 else r.tee_cap_brim.darkened(0.35)
				st.set_color(tone.darkened(0.12) if j == OUT else tone.lightened(0.035 * float(j % 2)))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(Vector3(root.x + nose * (length * reach - 0.02 * u), root.y - (0.03 * face * (1.0 - 0.4 * reach) + fall * ((0.30 if back else 0.13) + 0.06 * reach) + 0.34 * s * s * fall) * u,
					c.z + (root.z - c.z) * (1.0 - 0.10 * reach)))
	for face in 2:
		for j in OUT:
			for i in ACROSS:
				var p := first + face * (OUT + 1) * (ACROSS + 1) + j * (ACROSS + 1) + i
				var q := p + ACROSS + 1
				var quad := [p, p + 1, q, p + 1, q + 1, q] if (face == 0) else [p, q, p + 1, p + 1, q, q + 1]
				for v: int in quad:
					st.add_index(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.layers = 2
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.88
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	parent.add_child(mi)
	var button := MeshInstance3D.new()
	var bead := SphereMesh.new()
	bead.radius = 0.055 * u
	bead.height = 0.055 * u
	bead.radial_segments = 12
	bead.rings = 5
	button.mesh = bead
	button.layers = 2
	var felt := StandardMaterial3D.new()
	felt.albedo_color = r.tee_cap_brim
	felt.roughness = 0.88
	felt.metallic_specular = 0.2
	button.material_override = felt
	button.position = _on_cap(skull, c, u, 0.0, 1.0, nose) + Vector3.UP * 0.012 * u
	mi.add_child(button)
	var house := r.tee_cap_mark
	# Equipe: a marca da noite na frente, pequena dos dois lados e na nuca. De cima e de trás também se sabe de quem é.
	var spots: Array = [[0.0, 0.38, 0.30], [1.55, 0.42, 0.17], [-1.55, 0.42, 0.17], [PI, 0.46, 0.18]] if r.duty in CREW else [[0.0, 0.38, 0.34]]
	var ratio := clampf(OrgMarks.aspect(house), 0.6, 4.0) if house != null else 1.0
	for one: Array in spots:
		var a := float(one[0])
		if back and absf(a) < 0.1:
			continue
		var high: float = float(one[2]) * u * (minf(1.0, 2.2 / ratio) if house != null else 1.0)
		var foot := _on_cap(skull, c, u, a, 0.0, nose)
		var h := 0.05
		while h < 0.9 and _on_cap(skull, c, u, a, h, nose).y < foot.y + float(one[1]) * u:
			h += 0.02
		var here := _on_cap(skull, c, u, a, h, nose)
		var rise := _on_cap(skull, c, u, a, h + 0.08, nose) - _on_cap(skull, c, u, a, h - 0.05, nose)
		var out := Vector3(cos(a), 0.0, sin(a))
		_patch(mi, house if house != null else _emblem(r.kit_title), Vector2(high * ratio, high), here, out, clampf(-rise.dot(out) / maxf(0.001, rise.y), 0.0, 1.4), 0.016 * u)
	return mi


## Só o escudo do fabricante, sem a margem da folha em que ele vem.
static func _emblem(gold: bool) -> Texture2D:
	var key := int(gold)
	if not _marks.has(key):
		var img: Image = (preload("res://scripts/ui/fight2d/kit_print.gd").emblem(gold) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var w := img.get_width()
		var h := img.get_height()
		var cutout := img.get_region(Rect2i(roundi(w * 0.25), roundi(h * 0.328), roundi(w * 0.5), roundi(h * 0.625)))
		cutout.clear_mipmaps()
		cutout.generate_mipmaps()
		_marks[key] = ImageTexture.create_from_image(cutout)
	return _marks[key]


static var _marks := {}


## Um bordado deitado no pano, virado para `out`. `slope` é o quanto o pano já inclina para dentro ali.
static func _patch(on: Node3D, tex: Texture2D, size: Vector2, at: Vector3, out: Vector3, slope: float, off: float) -> MeshInstance3D:
	var logo := MeshInstance3D.new()
	var plate := QuadMesh.new()
	plate.size = size
	logo.mesh = plate
	logo.layers = 2
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = tex
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink.alpha_scissor_threshold = 0.45
	ink.roughness = 0.8
	logo.material_override = ink
	var n := (out + Vector3.UP * slope).normalized()
	var up := (Vector3.UP - out * slope).normalized()
	logo.transform = Transform3D(Basis(up.cross(n), up, n), at + n * off)
	on.add_child(logo)
	return logo


## Altura da borda em volta da cabeça, da sobrancelha para cima, em decímetros: dois dedos acima dela na testa, rente à orelha
## do lado e cobrindo o osso da nuca atrás. `ahead`: 1 na testa, -1 na nuca. Virado para trás ele sobe um pouco na nuca.
static func _rim(ahead: float, turned := false) -> float:
	return 0.17 - (0.56 if turned else 0.68) * pow(0.5 - 0.5 * ahead, 1.15)


static func pose(mi: MeshInstance3D, body: Human3D) -> void:
	mi.transform = body.block(Body3D.B_HEAD)


## Centro, meia largura e meio comprimento da cabeça acima da testa, e o alto dela.
static func _measure(body: Human3D) -> Dictionary:
	var d := HumanData.get_one()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var brow := 0.0
	var n := 0
	for q in d.tris["head"]:
		var v: int = d.rpos[q]
		var a := d.pos[v]
		if a.y < 7.70:
			continue
		var p := body.shape_pos[v]
		lo = lo.min(p)
		hi = hi.max(p)
		if a.y < 7.90 and a.x > 1.0:
			brow += p.y
			n += 1
	return {"c": (lo + hi) * 0.5, "half": (hi - lo) * 0.5, "top": hi.y, "brow": brow / maxi(1, n)}


static func _mesh(r: Rig2D, body: Human3D) -> ArrayMesh:
	var at := _measure(body)
	var u := body.unit
	var c: Vector3 = at.c
	# O cabelo achata sob o chapéu, mas o curto e armado ainda pede folga.
	var hair := 0.0 if r.bald else clampf(float(r.hair_shape.get("side", 0.05)), 0.0, 0.16)
	var rx: float = at.half.x + (0.10 + hair) * u
	var rz: float = at.half.z + (0.10 + hair) * u
	var base: float = at.brow + 0.02 * u
	var fox := r.headwear == "tymaq"
	var top: float = at.top + (0.42 if fox else 0.52) * u
	# Perfil: raio relativo e altura de cada anel; z do anel guarda se é pelo (1) ou tecido (0).
	var rings: Array[Vector3] = []
	if fox:
		rings = [Vector3(0.98, 0.0, 1.0), Vector3(1.13, -0.02, 1.0), Vector3(1.21, 0.10, 1.0), Vector3(1.22, 0.22, 1.0), Vector3(1.12, 0.34, 1.0),
				Vector3(1.00, 0.38, 0.0), Vector3(0.97, 0.52, 0.0), Vector3(0.84, 0.72, 0.0), Vector3(0.58, 0.89, 0.0), Vector3(0.27, 0.98, 0.0), Vector3(0.0, 1.0, 0.0)]
	else:
		rings = [Vector3(0.97, 0.02, 1.0), Vector3(1.04, 0.0, 1.0), Vector3(1.07, 0.10, 1.0), Vector3(1.08, 0.30, 1.0), Vector3(1.10, 0.52, 1.0), Vector3(1.12, 0.74, 1.0),
				Vector3(1.12, 0.88, 1.0), Vector3(1.05, 0.97, 1.0), Vector3(0.84, 1.0, 1.0), Vector3(0.46, 0.99, 1.0), Vector3(0.0, 0.98, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rings.size():
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var g := rings[k]
			# Assenta mais baixo na nuca que na testa.
			var tilt := (0.10 - 0.16 * (0.5 - 0.5 * cos(a))) * (1.0 - g.y) * u
			st.set_color(Color(g.z, 0.0, 0.0))
			st.set_uv(Vector2(float(i) / SIDES, g.y))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(c.x + cos(a) * rx * g.x, lerpf(base, top, g.y) + tilt, c.z + sin(a) * rz * g.x))
	for k in rings.size() - 1:
		for i in SIDES:
			var p := k * (SIDES + 1) + i
			var q := p + SIDES + 1
			for v: int in [p, q, p + 1, p + 1, q, q + 1]:
				st.add_index(v)
	if fox:
		for s: float in [1.0, -1.0]:
			_flap(st, Vector3(c.x - 0.10 * u, base + 0.14 * u, c.z + s * rz * 1.10), s, u, (rings.size()) * (SIDES + 1) + (0 if s > 0.0 else 45))
	st.generate_normals()
	return st.commit()


## Aba de pelo que cobre a orelha.
static func _flap(st: SurfaceTool, at: Vector3, side: float, u: float, first: int) -> void:
	for j in 5:
		var v := j / 4.0
		for i in 9:
			var h := i / 8.0
			var wide := lerpf(0.52, 0.34, v * v) * u
			var bulge := sin(h * PI) * 0.16 * u * (1.0 - 0.3 * v)
			st.set_color(Color(1.0, 0.0, 0.0))
			st.set_uv(Vector2(h, v))
			st.add_vertex(at + Vector3((h - 0.5) * 2.0 * wide, -v * 1.05 * u, side * (bulge - 0.10 * u * v)))
	for j in 4:
		for i in 8:
			var p := first + j * 9 + i
			var q := p + 9
			for v: int in ([p, p + 1, q, p + 1, q + 1, q] if side < 0.0 else [p, q, p + 1, p + 1, q, q + 1]):
				st.add_index(v)
