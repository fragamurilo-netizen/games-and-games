extends RefCounted
## Material de pele, olho e unha do reality: o mesmo shader dos corpos numa cópia ajustada
## (assets/shaders/reality_body.gdshader), trocado só nas nossas instâncias.

const Fine = preload("res://scripts/reality/view/avatar_head.gd")
const Pano = preload("res://scripts/reality/view/avatar_pano.gd")

static var _mat: ShaderMaterial = null
static var _wear: ShaderMaterial = null
static var _strands: ShaderMaterial = null


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = HumanBuilder.material().duplicate() as ShaderMaterial
		if ResourceLoader.exists("res://assets/shaders/reality_body.gdshader"):
			_mat.shader = load("res://assets/shaders/reality_body.gdshader")
	return _mat


## Roupa e cabelo: igual ao do escritório, com cabelo escuro menos brilhante e raiz esfumada.
static func wear() -> ShaderMaterial:
	if _wear == null:
		_wear = HumanBuilder.material_wear().duplicate() as ShaderMaterial
		_wear.shader = load("res://assets/shaders/reality_wear.gdshader")
	return _wear


## Mechas de cabelo, sobrancelha, cílio e barba (avatar_groom.gd).
static func strands() -> ShaderMaterial:
	if _strands == null:
		_strands = ShaderMaterial.new()
		_strands.shader = load("res://assets/shaders/reality_fios.gdshader")
		_strands.set_shader_parameter("fios", load("res://assets/reality/fios/fios.png"))
	return _strands


## Penteado em fitas (avatar_fitas.gd). A cor vem do vértice, então um material por tipo serve para todo mundo.
static var _ribbons: Dictionary = {}


static func ribbons(kind: String) -> ShaderMaterial:
	if not _ribbons.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/reality_fitas.gdshader")
		m.set_shader_parameter("tex", load("res://assets/humanos/makehuman/cartao_fios.png"))
		m.set_shader_parameter("crespo", 1.0 if kind == "cacho" else 0.0)
		m.set_shader_parameter("curl", 1.0 if kind == "cacho" else 0.0)
		m.set_shader_parameter("nasce", {"preso": 0.016, "longo": 0.05}.get(kind, 0.095))
		_ribbons[kind] = m
	return _ribbons[kind]


static var _maps: Dictionary = {}


static func _map(id: String) -> Texture2D:
	if not _maps.has(id):
		_maps[id] = MhBody._textura(MhBody.DIR + id + ".png")
	return _maps[id]


static func fur(d: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/reality_pelos.gdshader")
	for k: String in d:
		m.set_shader_parameter(k, d[k])
	return m


## Pele e pelos do rosto têm um material por pessoa: é nele que ficam os 16 canais da expressão (avatar_head.gd).
static func apply(body: Node3D) -> void:
	var mi: MeshInstance3D = body.get_node("esqueleto/malha")
	var olho: Vector4 = (body.get_meta("j") as Dictionary).get("olho", Vector4(1, 1, 0, 0))
	var face: Array = []
	var loose: Array = []
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var id := str((mi.mesh as ArrayMesh).surface_get_name(i))
		if id.begins_with("fitas:"):
			mi.set_surface_override_material(i, ribbons(id.substr(6)))
			continue
		if id == "pelos":
			var hairs := fur((body.get_meta("j") as Dictionary)["pelos"])
			Fine.setup(hairs)
			hairs.set_shader_parameter("expr_k", olho)
			mi.set_surface_override_material(i, hairs)
			face.append(hairs)
			continue
		if id == "tenis":
			var shoes := ShaderMaterial.new()
			shoes.shader = load("res://assets/shaders/reality_tenis.gdshader")
			shoes.set_shader_parameter("tex", _map("roupa_shoes05"))
			var look: Dictionary = (body.get_meta("j") as Dictionary)["tenis"]
			for k: String in look:
				shoes.set_shader_parameter(k, look[k])
			mi.set_surface_override_material(i, shoes)
			continue
		if id.begins_with("pano:"):
			var d: Dictionary = (body.get_meta("j") as Dictionary)[id]
			var cloth := wear().duplicate() as ShaderMaterial
			cloth.shader = load("res://assets/shaders/reality_tecido.gdshader")
			for k: Array in [["peca_tipo", "tipo"], ["peca_cor", "tinta"], ["peca_medida", "medida"], ["eixo_perna", "eixo"]]:
				cloth.set_shader_parameter(k[0], d[k[1]])
			mi.set_surface_override_material(i, cloth)
			loose.append({"material": cloth, "dados": d, "tecido": d["tecido"]})
			continue
		if m == HumanBuilder.material_wear():
			mi.set_surface_override_material(i, wear())
		elif m == HumanBuilder.material() or m == MhBody.card_material("fios"):
			var own := (material() if m == HumanBuilder.material() else strands()).duplicate() as ShaderMaterial
			Fine.setup(own)
			own.set_shader_parameter("expr_k", olho)
			if m == HumanBuilder.material():
				var mj: Dictionary = body.get_meta("j")
				for k: Array in [["pele_relevo", "pele_relevo_m" if mj.get("homem", false) else "pele_relevo_f"], ["pele_zonas", "pele_zonas"], ["pele_musculos", "musculos"], ["pele_fina", "pele_fina"]]:
					own.set_shader_parameter(k[0], _map(str(k[1])))
				own.set_shader_parameter("pele_corpo", mj.get("pele_corpo", Vector3.ZERO))
			mi.set_surface_override_material(i, own)
			face.append(own)
	body.get_node("esqueleto").set_meta("rosto", face)
	Pano.dress(body.get_node("esqueleto"), loose)
