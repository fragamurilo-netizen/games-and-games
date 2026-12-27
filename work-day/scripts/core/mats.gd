class_name Mats
extends RefCounted
## Biblioteca de materiais. Toda superfície do mundo sai do shader procedural surface.gdshader com
## parâmetros vindos de data/surfaces.json ("reboco_creme", "tijolo_aparente"...) ou de um
## dicionário em linha {"p": "tecido", "a": "#c44", "b": "#822", "s": 1.0}. Materiais iguais são
## reaproveitados (cache), o que mantém poucos draw calls.

const PATTERNS := {
	"liso": 0, "reboco": 1, "tijolo": 2, "ceramica": 3, "madeira": 4, "asfalto": 5, "concreto": 6,
	"areia": 7, "grama": 8, "telha": 9, "tecido": 10, "metal": 11, "pedra_portuguesa": 12,
	"carpete": 13, "couro": 14, "cimento": 15, "ladrilho_hidraulico": 16, "intertravado": 17,
	"piso_tatil": 18, "granito": 19, "meio_fio_pintado": 20, "folhas": 21, "terra": 22,
	"carpete_placas": 23, "folheado": 24,
}

static var _cache: Dictionary = {}
static var _maps: Dictionary = {}


## Imagem que já veio da importação comprimida para a placa (BC7, com mipmaps): usa direto, sem abrir e copiar.
## São 1,3 MB por imagem de 1024 em vez de 5,3 MB.
static func pronta(t: Texture2D) -> bool:
	return t is CompressedTexture2D and ((t as CompressedTexture2D).load_path.contains(".bptc.") or (t as CompressedTexture2D).load_path.contains(".s3tc."))


## Uma única pirâmide de mipmaps por arquivo, compartilhada por todas as cores.
static func _map(path: String) -> Texture2D:
	if not _maps.has(path):
		var tex := load(path) as Texture2D
		if pronta(tex):
			_maps[path] = tex
			return tex
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_maps[path] = ImageTexture.create_from_image(img)
	return _maps[path]

static var _surface_shader: Shader
static var _glass_shader: Shader
static var _foliage_shader: Shader


static func surface(spec: Variant, cut_mode := 0) -> Material:
	var d: Dictionary = _resolve(spec)
	var kind: String = d.get("p", "liso")
	var tiles: String = DB.pbr["padrao"].get(kind, "")
	if spec is String:
		tiles = DB.pbr["por_nome"].get(spec, tiles)
	var key := "s|%s|%d|%s" % [JSON.stringify(d), cut_mode, tiles]
	if _cache.has(key):
		return _cache[key]
	if _surface_shader == null:
		_surface_shader = load("res://assets/shaders/surface.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _surface_shader
	if not tiles.is_empty():
		var cfg: Array = DB.pbr["mapas"][tiles]
		var path := "res://assets/pbr/" + tiles + "_%s_1k.jpg"
		for channel: String in ["diff", "nor_gl", "arm"]:
			m.set_shader_parameter("map_" + channel, _map(path % channel))
		m.set_shader_parameter("map_params", Vector4(cfg[0], cfg[1], cfg[2], cfg[3]))
	m.set_shader_parameter("pattern", PATTERNS.get(d.get("p", "liso"), 0))
	m.set_shader_parameter("color_a", DB.col(d.get("a", "#cccccc")))
	m.set_shader_parameter("color_b", DB.col(d.get("b", d.get("a", "#888888")), Color(0.5, 0.5, 0.5)))
	m.set_shader_parameter("scale", float(d.get("s", 1.0)))
	m.set_shader_parameter("rough", float(d.get("r", 0.85)))
	m.set_shader_parameter("metal", float(d.get("m", 0.0)))
	m.set_shader_parameter("bump", float(d.get("bump", 1.0)))
	m.set_shader_parameter("variation", float(d.get("v", 1.0)))
	m.set_shader_parameter("cut_mode", cut_mode)
	m.set_shader_parameter("two_sided", cut_mode == 1)
	if d.has("e"):
		m.set_shader_parameter("emission_strength", float(d["e"]))
		m.set_shader_parameter("emission_color", DB.col(d.get("ec", "#ffd9a0")))
	if cut_mode == 1:
		m.render_priority = 0
	_cache[key] = m
	return m


const SCREENS := ["studio", "contract", "service", "analytics"]


static func office_display(style: int) -> Material:
	## Quatro telas cenográficas, sem Viewport por monitor nem textura carregada por mesa.
	style = posmod(style, SCREENS.size())
	var key := "display|%d" % style
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/office_display.gdshader")
	m.set_shader_parameter("style", style)
	m.set_shader_parameter("desktop", _map("res://assets/displays/%s.png" % SCREENS[style]))
	_cache[key] = m
	return m


static func set_office_display_focus(center: Vector3, orientation: Basis, size: Vector2, state: int) -> void:
	# As variantes de material são compartilhadas. A máscara espacial seleciona apenas
	# a tela em foco; não há Viewport, textura decodificada ou material separado por mesa.
	for style in SCREENS.size():
		var key := "display|%d" % style
		if not _cache.has(key):
			continue
		var mat: ShaderMaterial = _cache[key]
		mat.set_shader_parameter("focus_origin", center)
		mat.set_shader_parameter("focus_right", orientation.x.normalized())
		mat.set_shader_parameter("focus_up", orientation.y.normalized())
		mat.set_shader_parameter("focus_normal", orientation.z.normalized())
		mat.set_shader_parameter("focus_size", size)
		mat.set_shader_parameter("focus_status", state)


static func glass(tint := Color(0.55, 0.7, 0.78), opacity := 0.38) -> Material:
	var key := "g|%s|%.2f" % [tint.to_html(), opacity]
	if _cache.has(key):
		return _cache[key]
	if _glass_shader == null:
		_glass_shader = load("res://assets/shaders/glass.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _glass_shader
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("opacity", opacity)
	_cache[key] = m
	return m


static func foliage(a: Color, b: Color, mode := 0) -> Material:
	var key := "f|%s|%s|%d" % [a.to_html(), b.to_html(), mode]
	if _cache.has(key):
		return _cache[key]
	if _foliage_shader == null:
		_foliage_shader = load("res://assets/shaders/foliage.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _foliage_shader
	m.set_shader_parameter("leaf_a", a)
	m.set_shader_parameter("leaf_b", b)
	m.set_shader_parameter("mode", mode)
	_cache[key] = m
	return m


static func emissive(c: Color, energy := 3.0) -> Material:
	var key := "e|%s|%.2f" % [c.to_html(), energy]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	_cache[key] = m
	return m


static func painted(c: Color, rough := 0.5, metal := 0.0, clearcoat := 0.0) -> Material:
	## Material liso para coisas que se mexem (carros, gente): padrões em coordenada de mundo
	## "escorregariam" sobre um objeto em movimento.
	var key := "p|%s|%.2f|%.2f|%.2f" % [c.to_html(), rough, metal, clearcoat]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.15
	_cache[key] = m
	return m


static func car_paint() -> Material:
	## Pintura de carro com a cor no vértice: todos os carros dividem o mesmo material (menos
	## trocas de estado na GPU) e a parte de baixo/caixas de roda saem escuras na mesma malha.
	if _cache.has("car_paint"):
		return _cache["car_paint"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	# Granulação fina sob o verniz. Mipmaps evitam cintilar à distância.
	var flakes := Image.create(128, 128, false, Image.FORMAT_R8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1741
	for y in 128:
		for x in 128:
			flakes.set_pixel(x, y, Color(rng.randf_range(0.55, 1.0), 0, 0))
	flakes.generate_mipmaps()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 3.0
	m.roughness_texture = ImageTexture.create_from_image(flakes)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 0.34
	m.metallic = 0.3
	m.clearcoat_enabled = true
	m.clearcoat = 0.9
	m.clearcoat_roughness = 0.1
	_cache["car_paint"] = m
	return m


static func vertex_colored(rough := 0.7) -> Material:
	var key := "vc|%.2f" % rough
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	_cache[key] = m
	return m


static func _resolve(spec: Variant) -> Dictionary:
	if spec is Dictionary:
		if (spec as Dictionary).has("base"):
			var d: Dictionary = _resolve(spec["base"]).duplicate()
			for k in spec:
				if k != "base":
					d[k] = spec[k]
			return d
		return spec
	if spec is String:
		var s: String = spec
		if DB.surfaces.has(s):
			return _resolve(DB.surfaces[s])
		if s.begins_with("#"):
			return {"p": "liso", "a": s}
	return {"p": "liso", "a": "#ff00ff"}
