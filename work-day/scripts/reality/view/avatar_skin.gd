extends RefCounted
## Material de pele, olho e unha do reality: o mesmo shader dos corpos numa cópia ajustada
## (assets/shaders/reality_body.gdshader), trocado só nas nossas instâncias.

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


static func apply(body: Node3D) -> void:
	var mi: MeshInstance3D = body.get_node("esqueleto/malha")
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == HumanBuilder.material():
			mi.set_surface_override_material(i, material())
		elif mi.mesh.surface_get_material(i) == HumanBuilder.material_wear():
			mi.set_surface_override_material(i, wear())
		elif mi.mesh.surface_get_material(i) == MhBody.card_material("fios"):
			mi.set_surface_override_material(i, strands())
