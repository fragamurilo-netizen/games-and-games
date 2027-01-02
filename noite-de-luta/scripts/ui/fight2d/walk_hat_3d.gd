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
	# Cabelo grisalho de perto vira chiado na imagem: esse vai sempre de boné.
	var habit := 0 if r.hair.get_luminance() > 0.30 and not r.bald else absi(who) % 7
	r.headwear = "" if habit >= 5 else ("bone_tras" if habit == 4 else "bone")
	r.tee_cap = Color("#15171B")
	r.tee_cap_brim = Color("#15171B")


static func make(r: Rig2D, body: Human3D, parent: Node3D) -> MeshInstance3D:
	if (r.tee or r.outfit == "walk" or r.duty in CREW) and r.headwear.begins_with("bone"):
		return _cap(r, body, parent)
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


## Boné de aba curva: seis gomos, pesponto, botão no alto e a marca na frente. "bone_tras" vai virado.
static func _cap(r: Rig2D, body: Human3D, parent: Node3D) -> MeshInstance3D:
	var at := _measure(body)
	var u := body.unit
	var c: Vector3 = at.c
	var hair := 0.0 if r.bald else clampf(float(r.hair_shape.get("side", 0.05)), 0.0, 0.16)
	var rx: float = at.half.x + (0.14 + hair * 1.25) * u
	var rz: float = at.half.z + (0.16 + hair * 1.25) * u
	var base: float = at.brow + 0.10 * u
	var top: float = at.top + (0.28 + hair) * u
	var back := r.headwear == "bone_tras"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 11
	for k in ROWS + 1:
		var h := float(k) / ROWS
		# Sobe quase reto até a metade e fecha redondo.
		var wide := pow(maxf(0.0, 1.0 - pow(h, 2.9)), 0.47)
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var gore := 1.0 - 0.012 * pow(absf(cos(a * 3.0)), 18.0)
			var tilt := _rim(cos(a)) * (1.0 - h) * u
			var shade := r.tee_cap.darkened(0.20 if k == 0 else 0.0)
			if absf(cos(a * 3.0)) > 0.995 and k > 0:
				shade = shade.lightened(0.20) if r.duty in CREW else shade.darkened(0.16)
			elif r.duty in CREW:
				# Os gomos da frente são lisos; do meio para trás o pano é mais claro, como o boné de duas cores da equipe.
				shade = shade.lightened(0.07 * smoothstep(0.35, -0.35, cos(a)))
			st.set_color(shade)
			st.set_uv(Vector2(float(i) / SIDES, h))
			# A borda abraça a cabeça: um pouco mais fechada que o corpo do boné.
			var hug := 0.955 + 0.045 * smoothstep(0.0, 0.22, h)
			st.add_vertex(Vector3(c.x + cos(a) * rx * wide * gore * hug, lerpf(base, top, h) + tilt, c.z + sin(a) * rz * wide * gore * hug))
	for k in ROWS:
		for i in SIDES:
			var p := k * (SIDES + 1) + i
			var q := p + SIDES + 1
			for v: int in [p, q, p + 1, p + 1, q, q + 1]:
				st.add_index(v)
	# Aba: nasce na borda do boné, na testa ou na nuca, avança e cai dos lados.
	var first := (ROWS + 1) * (SIDES + 1)
	const ACROSS := 18
	const OUT := 7
	for face in 2:
		for j in OUT + 1:
			var reach := float(j) / OUT
			for i in ACROSS + 1:
				var s := float(i) / ACROSS * 2.0 - 1.0
				var a := s * 1.12
				var root := Vector3(cos(a) * rx * 0.985, 0.0, sin(a) * rz * 0.95)
				var length := 0.94 * u * pow(maxf(0.0, 1.0 - pow(absf(s), 2.6)), 0.5)
				var y := base + (_rim(-cos(a) if back else cos(a)) + 0.02 - 0.05 * face * (1.0 - 0.4 * reach)) * u - (0.24 if back else 0.10) * u * reach - 0.19 * s * s * u * reach
				var x := cos(a) * rx * 0.95 + length * reach
				st.set_color((r.tee_cap_brim if face == 0 else r.tee_cap_brim.darkened(0.35)).darkened(0.12 if j == OUT else 0.0))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(Vector3(c.x + x * (-1.0 if back else 1.0), y, c.z + root.z * (1.0 - 0.10 * reach)))
	for face in 2:
		for j in OUT:
			for i in ACROSS:
				var p := first + face * (OUT + 1) * (ACROSS + 1) + j * (ACROSS + 1) + i
				var q := p + ACROSS + 1
				var quad := [p, p + 1, q, p + 1, q + 1, q] if (face == 0) != back else [p, q, p + 1, p + 1, q, q + 1]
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
	var house := r.tee_cap_mark
	# Equipe: a marca da noite na frente, pequena dos dois lados e na nuca. De cima e de trás também se sabe de quem é.
	var spots: Array = [[0.0, 0.42, 0.30], [1.55, 0.40, 0.17], [-1.55, 0.40, 0.17], [PI, 0.44, 0.18]] if r.duty in CREW else [[0.0, 0.42, 0.37]]
	var ratio := clampf(OrgMarks.aspect(house), 0.6, 4.0) if house != null else 1.0
	for one: Array in spots:
		var a := float(one[0])
		if back and absf(a) < 0.1:
			continue
		var high: float = float(one[2]) * u * (minf(1.0, 2.2 / ratio) if house != null else 1.0)
		var wide := pow(maxf(0.0, 1.0 - pow(clampf(float(one[1]) * u / (top - base), 0.0, 1.0), 2.9)), 0.47)
		var out := Vector3(cos(a), 0.0, sin(a))
		var at_cloth := Vector3(c.x + cos(a) * rx * wide, base + _rim(cos(a)) * u * 0.6 + float(one[1]) * u, c.z + sin(a) * rz * wide)
		_patch(mi, house if house != null else _emblem(r.kit_title), Vector2(high * ratio, high), at_cloth + out * 0.014 * u, out)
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


## Um bordado deitado no pano, virado para `out`.
static func _patch(on: Node3D, tex: Texture2D, size: Vector2, at: Vector3, out: Vector3) -> MeshInstance3D:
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
	var n := (out + Vector3.UP * 0.22).normalized()
	var up := (Vector3.UP - out * 0.22).normalized()
	logo.transform = Transform3D(Basis(up.cross(n), up, n), at)
	on.add_child(logo)
	return logo


## Altura da borda em volta da cabeça: na testa fica acima da sobrancelha; na orelha e na nuca ela desce, senão o boné parece
## pousado no alto da cabeça. `ahead`: 1 na testa, -1 na nuca.
static func _rim(ahead: float) -> float:
	return 0.05 - 0.52 * pow(0.5 - 0.5 * ahead, 1.25)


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
