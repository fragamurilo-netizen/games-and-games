extends Node


const Pack = preload("res://scripts/reality/pack.gd")
const CHANNELS := ["diff", "nor_gl", "arm"]
const RESOLUTION := {"baixa": 512, "media": 1024, "alta": 2048, "ultra": 4096, "cinema": 4096}
var style := "Original"
var catalog: Dictionary
var surfaces := {}
var walls := {}
var fabrics := {}
var loaded := {}
var failed := {}
var wanted := {}
var room := ""
var resolution := 0
var poll := 0.0
var thread := Thread.new()
var _current := ""
var _size := 0
var _images: Array = []
var _textures: Array = []
var _base := ""


func _ready() -> void:
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/reality/acabamentos.json"))
	_base = Pack.root().path_join("Casa")
	set_process(false)


func tint(material: Material, role: String) -> Material:
	if not Pack.has_art() or not material is ShaderMaterial: return material
	var key := "%s/%d" % [role, material.get_instance_id()]
	if not fabrics.has(key):
		var copy: ShaderMaterial = material.duplicate()
		fabrics[key] = [copy, role, copy.get_shader_parameter("color_a"), copy.get_shader_parameter("color_b")]
	return fabrics[key][0]


func register(room_id: String, wall: bool, material: ShaderMaterial) -> void:
	if not Pack.has_art() or room_id.is_empty(): return
	var original := {}
	for key: String in ["map_diff", "map_arm", "map_nor_gl", "map_params", "pattern", "studio_surface"]:
		original[key] = material.get_shader_parameter(key)
	for i in catalog.salas.size():
		if (i >= 7) == wall and room_id in catalog.salas[i]:
			if not surfaces.has(i): surfaces[i] = []
			surfaces[i].append([material, original])
			break


func select(id: String) -> void:
	if not Pack.has_art() or not catalog.estilos.has(id): id = "Original"
	if style == id: return
	for group: Array in surfaces.values():
		for entry: Array in group:
			for key: String in entry[1]:
				entry[0].set_shader_parameter(key, entry[1][key])
	style = id
	for entry: Array in fabrics.values():
		var mat: ShaderMaterial = entry[0]
		if style == "Original":
			mat.set_shader_parameter("color_a", entry[2])
			mat.set_shader_parameter("color_b", entry[3])
		else:
			var color := Color(str(catalog.cores[style][entry[1]]))
			mat.set_shader_parameter("color_a", color)
			mat.set_shader_parameter("color_b", color.darkened(0.22))
	wanted.clear()
	loaded.clear()
	failed.clear()
	room = ""
	resolution = 0
	poll = 0
	set_process(id != "Original" or thread.is_started() or not _images.is_empty())


func focus(id: String, pixels: int) -> void:
	if style == "Original": return
	if not Pack.has_hd(): pixels = 512
	if id in ["", "G"]: id = "P" if id == "G" else "S"
	if room == id and resolution == pixels: return
	room = id
	resolution = pixels
	wanted.clear()
	var names: Array = catalog.estilos[style]
	for i: int in surfaces:
		if id in catalog.salas[i]: wanted[names[i]] = pixels
	for i: int in surfaces:
		var slug: String = names[i]
		if not wanted.has(slug): wanted[slug] = 512
		if loaded.has(slug):
			var current: Dictionary = loaded[slug]
			if current.has(512) and current.get("active") != wanted[slug]:
				_bind(slug, 512)
			if current.has(512):
				for size: Variant in current.keys():
					if size is int and size != 512 and size != wanted[slug]: current.erase(size)


func _process(dt: float) -> void:
	poll -= dt
	if style != "Original" and poll <= 0:
		var camera := get_viewport().get_camera_3d()
		var key: String = get_parent().layout.room_at(camera.global_position) if camera != null else "S"
		focus(key, RESOLUTION.get(GraphicsQuality.current_id(), 1024))
		poll = 0.35
	pump()


func pump() -> void:
	if thread.is_started():
		if thread.is_alive(): return
		_images = thread.wait_to_finish()
		if _images.is_empty(): failed[_current] = true
	if not _images.is_empty():
		if not wanted.has(_current) or (_size > 512 and wanted[_current] != _size):
			_images.clear()
			_textures = []
			return
		_textures.append(ImageTexture.create_from_image(_images.pop_front()))
		if _images.is_empty():
			if not loaded.has(_current): loaded[_current] = {}
			loaded[_current][_size] = _textures
			_textures = []
			_bind(_current, _size)
		return
	if style == "Original":
		set_process(false)
		return
	for slug: String in wanted:
		if failed.has(slug): continue
		var size: int = wanted[slug] if loaded.has(slug) else 512
		if loaded.get(slug, {}).has(size): continue
		_current = slug
		_size = size
		if thread.start(_read.bind(_base, slug, size), Thread.PRIORITY_LOW) != OK:
			failed[slug] = true
		return


func _bind(slug: String, size: int) -> void:
	var maps: Array = loaded[slug][size]
	var info: Array = catalog.mapas[slug]
	var index: int = catalog.estilos[style].find(slug)
	for entry: Array in surfaces[index]:
		var mat: ShaderMaterial = entry[0]
		for i in CHANNELS.size():
			mat.set_shader_parameter("map_" + CHANNELS[i], maps[i])
		mat.set_shader_parameter("pattern", 1)
		mat.set_shader_parameter("map_params", Vector4(info[0], maxf(info[1], 0.025), 0.96, 0.78))
		mat.set_shader_parameter("studio_surface", true)
	loaded[slug]["active"] = size


static func _read(base: String, slug: String, size: int) -> Array:
	var result := []
	for ch: String in CHANNELS:
		var file := "%s_%s.jpg" % [slug, ch]
		var path := base.path_join(file)
		var proxy := base.path_join("512").path_join(file)
		if size == 512 and FileAccess.file_exists(proxy): path = proxy
		if not FileAccess.file_exists(path): return []
		var img := Image.load_from_file(path)
		if img == null or img.is_empty(): return []
		if size < img.get_width(): img.resize(size, size, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps(ch == "nor_gl")
		result.append(img)
	return result


func _exit_tree() -> void:
	if thread.is_started(): thread.wait_to_finish()
