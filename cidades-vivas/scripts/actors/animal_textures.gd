extends RefCounted
## Tamanho do ladrilho em metros, relevo em metros e rugosidade.
const TYPES := {
	"pelo": [0.32, 0.00065, 0.77],
	"cerdas": [0.38, 0.0012, 0.86],
	"rosetas": [0.58, 0.0008, 0.73],
	"penas": [0.21, 0.0007, 0.64],
	"placas": [0.22, 0.0018, 0.72],
	"escamas": [0.36, 0.0026, 0.53],
}
static var _materials := {}
static var _textures := {}
static var _smooth: StandardMaterial3D


static func smooth() -> StandardMaterial3D:
	if not _smooth:
		_smooth = StandardMaterial3D.new()
		_smooth.vertex_color_use_as_albedo = true
		_smooth.vertex_color_is_srgb = true
		_smooth.roughness = 0.36
	return _smooth


static func material(kind: String, skinned := false) -> ShaderMaterial:
	var key := kind + ("_skin" if skinned else "")
	if not _materials.has(key):
		if not _textures.has(kind):
			var tex: Texture2D = load("res://assets/textures/fauna/%s.png" % kind)
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			_textures[kind] = ImageTexture.create_from_image(img)
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/fauna.gdshader")
		m.set_shader_parameter("coat", _textures[kind])
		m.set_shader_parameter("skinned", skinned)
		var params: Array = TYPES[kind]
		m.set_shader_parameter("repeats", 1.0 / params[0])
		m.set_shader_parameter("relief", params[1])
		m.set_shader_parameter("rough", params[2])
		_materials[key] = m
	return _materials[key]
