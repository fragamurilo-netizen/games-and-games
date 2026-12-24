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
}

static var _cache: Dictionary = {}
static var _lock := Mutex.new()     ## veículos e células são montados em outras threads
static var _surface_shader: Shader
static var _glass_shader: Shader
static var _foliage_shader: Shader
static var _regions: ImageTexture
static var _region_grid := Vector4.ZERO


## O mesmo atlas linear serve ao relevo, às vias e às duas versões dos edifícios.
## Evita criar uma textura por bairro ou por célula carregada.
static func bind_regions(mat: ShaderMaterial) -> void:
	if _regions == null:
		var raw := FileAccess.get_file_as_bytes("res://data/world/revestimentos.dat")
		if raw.size() < 24 or raw.slice(0, 4).get_string_from_ascii() != "COL1":
			push_error("Atlas de revestimentos ausente ou inválido.")
			return
		var w := raw.decode_u32(4)
		var h := raw.decode_u32(8)
		var step := raw.decode_float(20)
		var pixels := raw.slice(24).decompress(w * h * 8, FileAccess.COMPRESSION_DEFLATE)
		if w <= 0 or h <= 0 or step <= 0.0 or pixels.size() != w * h * 8:
			push_error("Dimensões inválidas no atlas de revestimentos.")
			return
		_region_grid = Vector4(0.5 * step - raw.decode_float(12), 0.5 * step - raw.decode_float(16),
				1.0 / (step * w), 1.0 / (step * h))
		_regions = ImageTexture.create_from_image(Image.create_from_data(w, h * 2, false, Image.FORMAT_RGBA8, pixels))
	mat.set_shader_parameter("region_atlas", _regions)
	mat.set_shader_parameter("region_grid", _region_grid)


static func bind_paving(mat: ShaderMaterial) -> void:
	const PREFIX := "res://assets/textures/vias/concrete_pavement_02"
	mat.set_shader_parameter("paving_base", load(PREFIX + "_diff_1k.jpg"))
	mat.set_shader_parameter("paving_normal", load(PREFIX + "_nor_gl_1k.jpg"))
	mat.set_shader_parameter("paving_rough", load(PREFIX + "_rough_1k.jpg"))


## A malha de célula usa os dois acabamentos. Cada material de um prédio
## com interior carrega só o conjunto necessário e reaproveita as texturas.
static func bind_masonry(mat: ShaderMaterial, plaster: bool, slab: bool) -> void:
	const ROOT := "res://assets/textures/construcao/"
	const MAPS := {"color": "diff", "arm": "arm", "normal": "nor_gl"}
	for kind: String in ["plaster", "slab"]:
		if (kind == "plaster" and not plaster) or (kind == "slab" and not slab):
			continue
		var photo := "plastered_wall_03" if kind == "plaster" else "dirty_concrete"
		for channel: String in MAPS:
			mat.set_shader_parameter(kind + "_" + channel, load(ROOT + photo + "_" + MAPS[channel] + "_2k.jpg"))


static func surface(spec: Variant, cut_mode := 0, outer_wall := false) -> Material:
	var d: Dictionary = _resolve(spec)
	var key := "s|%s|%d|%d" % [JSON.stringify(d), cut_mode, int(outer_wall)]
	_lock.lock()
	if _cache.has(key):
		var known: Material = _cache[key]
		_lock.unlock()
		return known
	if _surface_shader == null:
		_surface_shader = load("res://assets/shaders/surface.gdshader")
	if d.get("p", "") == "casca":
		# tronco dos objetos: a UV de MeshBatch.tube já vem em voltas e metros
		_cache[key] = bark(DB.col(d.get("a", "#6e5039")), bool(d.get("lisa", false)), float(d.get("musgo", 0.35)))
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = _surface_shader
	var pattern: int = PATTERNS.get(d.get("p", "liso"), 0)
	m.set_shader_parameter("pattern", pattern)
	if outer_wall or pattern in [5, 6, 9, 12, 15, 16, 17, 20, 22]:
		bind_regions(m)
	if outer_wall:
		m.set_shader_parameter("outer_wall", true)
	if pattern == 6 or pattern == 12:
		bind_paving(m)
	if pattern == 1 or pattern == 15:
		bind_masonry(m, pattern == 1, pattern == 15)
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
	_lock.unlock()
	return m


static func glass(tint := Color(0.55, 0.7, 0.78), opacity := 0.38) -> Material:
	var key := "g|%s|%.2f" % [tint.to_html(), opacity]
	_lock.lock()
	if _cache.has(key):
		var known: Material = _cache[key]
		_lock.unlock()
		return known
	if _glass_shader == null:
		_glass_shader = load("res://assets/shaders/glass.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _glass_shader
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("opacity", opacity)
	_cache[key] = m
	_lock.unlock()
	return m


static func foliage(a: Color, b: Color, mode := 0) -> Material:
	var key := "f|%s|%s|%d" % [a.to_html(), b.to_html(), mode]
	_lock.lock()
	if _cache.has(key):
		var known: Material = _cache[key]
		_lock.unlock()
		return known
	if _foliage_shader == null:
		_foliage_shader = load("res://assets/shaders/foliage.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _foliage_shader
	m.set_shader_parameter("leaf_a", a)
	m.set_shader_parameter("leaf_b", b)
	m.set_shader_parameter("mode", mode)
	_cache[key] = m
	_lock.unlock()
	return m


## Ramos do atlas de folhagem (cartas de TreeMesh) na cor da espécie.
static func branch(a: Color, b: Color, wood := Color("#5c4836")) -> Material:
	return _plant("ramo", {"leaf_a": a, "leaf_b": b, "wood": wood})


## Casca de árvore (lisa = estipe de palmeira, embaúba, eucalipto).
static func bark(tone: Color, smooth := false, moss := 0.5) -> Material:
	return _plant("casca", {"tone": tone, "kind": int(smooth), "moss": moss})


static func rock(tone: Color, moss := 0.5) -> Material:
	return _plant("rocha", {"tone": tone, "moss": moss})


static func _plant(shader: String, params: Dictionary) -> Material:
	var key := "n|%s|%s" % [shader, params]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	_cache[key] = m
	return m


static func emissive(c: Color, energy := 3.0) -> Material:
	var key := "e|%s|%.2f" % [c.to_html(), energy]
	_lock.lock()
	if _cache.has(key):
		var known: Material = _cache[key]
		_lock.unlock()
		return known
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	_cache[key] = m
	_lock.unlock()
	return m


static func painted(c: Color, rough := 0.5, metal := 0.0, clearcoat := 0.0) -> Material:
	## Material liso para coisas que se mexem (carros, gente): padrões em coordenada de mundo
	## "escorregariam" sobre um objeto em movimento.
	var key := "p|%s|%.2f|%.2f|%.2f" % [c.to_html(), rough, metal, clearcoat]
	_lock.lock()
	if _cache.has(key):
		var known: Material = _cache[key]
		_lock.unlock()
		return known
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.15
	_cache[key] = m
	_lock.unlock()
	return m


static func car_paint() -> Material:
	## Pintura de carro com a cor no vértice: todos os carros dividem o mesmo material (menos
	## trocas de estado na GPU) e a parte de baixo/caixas de roda saem escuras na mesma malha.
	_lock.lock()
	if _cache.has("car_paint"):
		var known: Material = _cache["car_paint"]
		_lock.unlock()
		return known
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
	_lock.unlock()
	return m


static func vertex_colored(rough := 0.7) -> Material:
	var key := "vc|%.2f" % rough
	_lock.lock()
	if _cache.has(key):
		var known: Material = _cache[key]
		_lock.unlock()
		return known
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	_cache[key] = m
	_lock.unlock()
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
