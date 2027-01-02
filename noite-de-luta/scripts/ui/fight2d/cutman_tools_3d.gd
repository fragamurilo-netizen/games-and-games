extends RefCounted
## As ferramentas do cutman vistas de perto (4.63), quando a pessoa trata o atleta com a própria mão. Cada uma encosta
## pela ponta: o ferro deita a chapa na pele, o cotonete entra no corte, a garrafa mira a boca. A palma fica de lado,
## para a ferida continuar à vista.
const Props := preload("res://scripts/ui/fight2d/ceremony_props_3d.gd")
## Da pele até o meio da palma: quanto para fora do rosto e quanto para o lado, em unidades de corpo.
const ARM := {"ferro": Vector2(0.17, 0.46), "cotonete": Vector2(0.34, 0.46), "vaselina": Vector2(0.10, 0.47), "agua": Vector2(0.34, 0.66),
	"gelo": Vector2(0.30, 0.20), "toalha": Vector2(0.30, 0.10)}
## Com a mão aberta a ponta é o dedo.
const PALMS := {"vaselina": 0.94, "ferro": 0.10, "cotonete": 0.16, "agua": 0.24}
## Quanto a mão vem de baixo em vez de vir do lado: a garrafa fica abaixo do queixo, com o canudo na boca.
const LOW := {"agua": 0.95, "vaselina": 0.50}


static func arm(what: String) -> Vector2:
	return ARM.get(what, Vector2(0.28, 0.30))


static func low(what: String) -> float:
	return LOW.get(what, 0.62)


## `tip` é onde encosta, `skin` a direção para fora do rosto, `palm` o meio da mão. `cold` e `soak`, de 0 a 1, são o gelo
## no metal e o sangue no algodão.
static func put(scene: RefCounted, what: String, tip: Vector3, skin: Vector3, palm: Vector3, u: float, cold: float, soak: float) -> void:
	match what:
		"ferro":
			var n: Node3D = scene.thing("ferro na mão", _iron)
			var side := (palm - tip).slide(skin).normalized()
			n.transform = Transform3D(Basis(side, skin.cross(side), skin).scaled(Vector3.ONE * u), tip + skin * 0.045 * u)
			var frost: StandardMaterial3D = n.get_child(1).material_override
			frost.albedo_color.a = 0.34 * smoothstep(0.1, 1.0, cold)
		"cotonete":
			var n: Node3D = scene.thing("cotonete na mão", _swab)
			_along(n, tip, palm, u)
			var cotton: StandardMaterial3D = n.get_child(1).material_override
			cotton.albedo_color = Color("#F7F4EE").lerp(Color("#8E1620"), clampf(soak, 0.0, 1.0) * 0.85)
		"vaselina":
			var n: Node3D = scene.thing("vaselina no dedo", _gel)
			n.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * u), tip + skin * 0.02 * u)
		"agua":
			_along(scene.thing("garrafa na mão", _bottle), tip, palm, u)
		"gelo":
			var n: Node3D = scene.thing("bolsa na mão", _bag)
			n.transform = Transform3D(Basis.looking_at(-skin).scaled(Vector3.ONE * u), tip + skin * 0.12 * u)


## Haste da ponta para a palma: o +Y da peça sai da pele.
static func _along(n: Node3D, tip: Vector3, palm: Vector3, u: float) -> void:
	var up := (palm - tip).normalized()
	var flat := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(flat, up, flat.cross(up)).scaled(Vector3.ONE * u), tip)


# --- Peças ----------------------------------------------------------------------------------

## Chapa de aço com a quina arredondada, do tamanho de uma caixa de fósforos, e cabo lateral com punho de borracha.
static func _iron(n: Node3D) -> void:
	var steel := Props._finish(Color("#8E979F"))
	steel.metallic = 0.45
	steel.metallic_specular = 0.9
	steel.roughness = 0.24
	var plate := Props._piece(n, slab(Vector3(0.27, 0.19, 0.070), 0.045, 0.020), steel, Vector3.ZERO)
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var frost := Props._finish(Color(0.90, 0.96, 1.0, 0.34))
	frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost.roughness = 0.95
	Props._piece(n, slab(Vector3(0.276, 0.196, 0.076), 0.046, 0.020), frost, Vector3.ZERO)
	# O pescoço sobe da chapa e vira para o lado de quem segura.
	_rod(n, steel, Vector3(0.04, 0.0, 0.03), Vector3(0.16, 0.0, 0.085), 0.019)
	_rod(n, steel, Vector3(0.16, 0.0, 0.085), Vector3(0.28, 0.0, 0.115), 0.019)
	var rubber := Props._finish(Color("#1B1E24"))
	rubber.roughness = 0.62
	_rod(n, rubber, Vector3(0.27, 0.0, 0.113), Vector3(0.62, 0.0, 0.155), 0.042)


## Haste fina e algodão comprido, do tamanho dos de verdade.
static func _swab(n: Node3D) -> void:
	_rod(n, Props._finish(Color("#E9E2D2")), Vector3(0, 0.05, 0), Vector3(0, 0.78, 0), 0.0105)
	var cotton := Props._finish(Color("#F7F4EE"))
	cotton.roughness = 1.0
	var tip := CapsuleMesh.new()
	tip.radius = 0.030
	tip.height = 0.145
	tip.radial_segments = 14
	tip.rings = 5
	Props._piece(n, tip, cotton, Vector3(0, 0.055, 0))


static func _gel(n: Node3D) -> void:
	var gel := Props._finish(Color(1.0, 0.95, 0.76, 0.62))
	gel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gel.roughness = 0.06
	gel.metallic_specular = 0.8
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 14
	drop.rings = 7
	Props._piece(n, drop, gel, Vector3.ZERO).scale = Vector3(0.070, 0.052, 0.052)


## Garrafa de esguicho com canudo comprido: a ponta na boca, a mão no corpo da garrafa.
static func _bottle(n: Node3D) -> void:
	var milk := Props._finish(Color("#DCE9F0"))
	milk.roughness = 0.34
	var cap := Props._finish(Color("#C8202E"))
	cap.roughness = 0.45
	_cone(n, Props._finish(Color("#F2F4F5")), 0.155, 0.31, 0.014, 0.018)
	_cone(n, cap, 0.325, 0.05, 0.045, 0.085)
	_cone(n, cap, 0.375, 0.05, 0.092, 0.092)
	_cone(n, milk, 0.435, 0.07, 0.085, 0.118)
	_cone(n, milk, 0.680, 0.42, 0.118, 0.112)
	_cone(n, milk, 0.900, 0.02, 0.112, 0.090)


static func _bag(n: Node3D) -> void:
	var ice := Props._finish(Color("#D6E8F2"))
	ice.roughness = 0.30
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	Props._piece(n, ball, ice, Vector3.ZERO).scale = Vector3(0.58, 0.50, 0.28)


static func _cone(n: Node3D, mat: Material, at: float, tall: float, low: float, high: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 22
	mesh.rings = 1
	mesh.height = tall
	mesh.bottom_radius = low
	mesh.top_radius = high
	Props._piece(n, mesh, mat, Vector3(0, at, 0))


static func _rod(n: Node3D, mat: Material, from: Vector3, to: Vector3, radius: float) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = from.distance_to(to) + radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 4
	var piece := Props._piece(n, mesh, mat, (from + to) * 0.5)
	var up := (to - from).normalized()
	var flat := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	piece.basis = Basis(flat, up, flat.cross(up))


## Bloco de cantos redondos e quina chanfrada, com a normal suave: o aço pega a lâmpada na borda.
static func slab(size: Vector3, corner: float, bevel: float) -> ArrayMesh:
	const TURN := 6
	# Perfil da quina: recuo e altura, da face de baixo à de cima.
	var half := size.z * 0.5
	var rings := [[bevel, -half], [bevel * 0.30, -half + bevel * 0.30], [0.0, -half + bevel], [0.0, half - bevel], [bevel * 0.30, half - bevel * 0.30], [bevel, half]]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tris := PackedInt32Array()
	var around := TURN * 4
	for k in rings.size():
		var pull: float = rings[k][0]
		var z: float = rings[k][1]
		for c in 4:
			var mid := Vector2((size.x * 0.5 - corner) * (1.0 if c in [0, 3] else -1.0), (size.y * 0.5 - corner) * (1.0 if c < 2 else -1.0))
			for t in TURN:
				var way := Vector2.from_angle(PI * 0.5 * (c + t / float(TURN - 1)))
				var flat := mid + way * (corner - pull)
				points.append(Vector3(flat.x, flat.y, z))
				var rise := signf(z) * smoothstep(0.0, 1.0, pull / bevel)
				normals.append(Vector3(way.x * (1.0 - absf(rise)), way.y * (1.0 - absf(rise)), rise).normalized())
	for k in rings.size() - 1:
		for i in around:
			var a := k * around + i
			var b := k * around + (i + 1) % around
			tris.append_array([a, a + around, b, b, a + around, b + around])
	for cap: int in [0, rings.size() - 1]:
		var base := points.size()
		points.append(Vector3(0, 0, rings[cap][1]))
		normals.append(Vector3(0, 0, signf(rings[cap][1])))
		for i in around:
			var a := cap * around + i
			var b := cap * around + (i + 1) % around
			tris.append_array([base, a, b] if cap == 0 else [base, b, a])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = tris
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
