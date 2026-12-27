extends RefCounted
## Material de pele, olho e unha do reality: o mesmo shader dos corpos numa cópia ajustada
## (assets/shaders/reality_body.gdshader), trocado só nas nossas instâncias.

static var _mat: ShaderMaterial = null
static var _wear: ShaderMaterial = null


static func _bind_relief(m: ShaderMaterial) -> void:
	var layers: Array[Image] = []
	for name: String in MhBody.SKIN_LAYERS:
		var path := "res://assets/humanos/makehuman/relevo_%s.png" % name
		if not ResourceLoader.exists(path):
			return
		var t := load(path) as Texture2D
		var img := t.get_image() if t != null else null
		if img == null or img.get_size() != Vector2i(2048, 2048):
			return
		if img.is_compressed() and img.decompress() != OK:
			return
		img.convert(Image.FORMAT_R8)
		img.generate_mipmaps()
		layers.append(img)
	var relief := Texture2DArray.new()
	if relief.create_from_images(layers) == OK:
		m.set_shader_parameter("skin_relief", relief)
		m.set_shader_parameter("has_relief", true)


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = HumanBuilder.material().duplicate() as ShaderMaterial
		if ResourceLoader.exists("res://assets/shaders/reality_body.gdshader"):
			_mat.shader = load("res://assets/shaders/reality_body.gdshader")
			HumanBuilder._textures(_mat)
			_bind_relief(_mat)
	return _mat


## Roupa e cabelo: igual ao do escritório, com cabelo escuro menos brilhante e raiz esfumada.
static func wear() -> ShaderMaterial:
	if _wear == null:
		_wear = HumanBuilder.material_wear().duplicate() as ShaderMaterial
		_wear.shader = load("res://assets/shaders/reality_wear.gdshader")
		HumanBuilder._textures(_wear)
	return _wear


static func apply(body: Node3D) -> void:
	var mi: MeshInstance3D = body.get_node("esqueleto/malha")
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == HumanBuilder.material():
			mi.set_surface_override_material(i, material())
		elif mi.mesh.surface_get_material(i) == HumanBuilder.material_wear():
			mi.set_surface_override_material(i, wear())
