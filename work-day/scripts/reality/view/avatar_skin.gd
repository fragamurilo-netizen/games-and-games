extends RefCounted
## Material de pele, olho e unha do reality: o mesmo shader dos corpos numa cópia ajustada
## (assets/shaders/reality_body.gdshader), trocado só nas nossas instâncias.

static var _mat: ShaderMaterial = null
static var _wear: ShaderMaterial = null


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


static func apply(body: Node3D) -> void:
	var mi: MeshInstance3D = body.get_node("esqueleto/malha")
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == HumanBuilder.material():
			mi.set_surface_override_material(i, material())
		elif mi.mesh.surface_get_material(i) == HumanBuilder.material_wear():
			mi.set_surface_override_material(i, wear())
