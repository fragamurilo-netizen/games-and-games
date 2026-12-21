extends RefCounted
## Fotografias de acervo. O menu controla a janela de enquadramento e os
## degradês. Os JPEG de origem não foram retocados. Créditos em FONTES.md.

const ROOT := "res://assets/ui/menu/"
const ART := ["charles-oliveira", "islam-makhachev", "valentina-shevchenko"]
const KEYS := ["alex-pereira", "kayla-harrison", "ilia-topuria", "alex-cinturoes"] + ART
const COVERS := [
	["charles-oliveira", "CHARLES OLIVEIRA", "BRA", "PESO-LEVE"],
	["islam-makhachev", "ISLAM MAKHACHEV", "RUS", "PESO-MEIO-MÉDIO"],
	["valentina-shevchenko", "VALENTINA SHEVCHENKO", "KGZ", "PESO-MOSCA FEMININO"],
	["alex-pereira", "ALEX PEREIRA", "BRA", "PESO-PESADO"],
	["kayla-harrison", "KAYLA HARRISON", "USA", "PESO-GALO FEMININO"],
	["ilia-topuria", "ILIA TOPURIA", "GEO", "PESO-LEVE"],
	["alex-cinturoes", "ALEX PEREIRA", "BRA", "PESO-PESADO"],
]
const INK := Color("#06080B")
const CLEAR := Color(0.0235, 0.0314, 0.0431, 0.0)
static var _images := {}
static var _framing := {}
const PATH := "user://capas/"
const CONFIG := PATH + "enquadramento.cfg"


static func custom(key: String) -> bool:
	return key in KEYS and FileAccess.file_exists(PATH + key + ".png")


static func photo(key: String) -> Texture2D:
	if key not in KEYS:
		return null
	if not _images.has(key):
		if custom(key):
			var img := Image.load_from_file(PATH + key + ".png")
			if img != null and not img.is_empty():
				_images[key] = ImageTexture.create_from_image(img)
		if not _images.has(key):
			if key in ART:
				var poster := AtlasTexture.new()
				poster.atlas = load(ROOT + "estrelas.png")
				var width := poster.atlas.get_width() / 3.0
				poster.region = Rect2(width * ART.find(key) + 2, 0, width - 4, poster.atlas.get_height())
				poster.filter_clip = true
				_images[key] = poster
			else:
				_images[key] = load(ROOT + key + ".jpg")
	return _images[key]


static func install(key: String, path: String) -> Error:
	if key not in KEYS:
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 32 * 1024 * 1024:
		return ERR_FILE_CANT_READ
	file.close()
	var img := RealPhotos.gallery_image(path)
	if img == null or mini(img.get_width(), img.get_height()) < 240:
		return ERR_INVALID_DATA
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH))
	if error != OK:
		return error
	var temp := PATH + key + ".tmp.png"
	error = img.save_png(temp)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(PATH + key + ".png"))
	if error == OK:
		_images.erase(key)
		set_frame(key, Vector3(.5, .5, 1))
	return error


static func restore(key: String) -> void:
	if custom(key):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + key + ".png"))
		_images.erase(key)
	_framing.erase(key)


static func framing(key: String) -> Vector3:
	if not _framing.has(key):
		var cfg := ConfigFile.new()
		var frame := Vector3(.5, .5, 1)
		if FileAccess.file_exists(CONFIG) and cfg.load(CONFIG) == OK:
			var stored: Variant = cfg.get_value("capas", key, frame)
			if stored is Vector3 and stored.is_finite():
				frame = stored.clamp(Vector3(0, 0, 1), Vector3(1, 1, 3))
		_framing[key] = frame
	return _framing[key]


static func set_frame(key: String, frame: Vector3) -> void:
	_framing[key] = frame
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(CONFIG):
		cfg.load(CONFIG)
	cfg.set_value("capas", key, frame)
	cfg.save(CONFIG)



static func apply_filter(panel: Control) -> void:
	if AppSettings.cover_filter == 0:
		panel.material = null
		return
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/ui/components/cover_film.gdshader")
	material.set_shader_parameter("monochrome", AppSettings.cover_filter == 2)
	panel.material = material


static func _gradient(panel: Control, rect: Rect2, left: Color, right: Color, vertical: bool = false) -> void:
	var p := rect.position
	var q := rect.end
	panel.draw_polygon(PackedVector2Array([p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)]),
		PackedColorArray([left, left if vertical else right, right, right if vertical else left]))


static func draw(panel: Control, key: String, mobile := false) -> void:
	var s := panel.size
	if minf(s.x, s.y) < 2:
		return
	panel.draw_rect(Rect2(Vector2.ZERO, s), INK)
	if key not in KEYS:
		return
	var picture := photo(key)
	if picture == null:
		return
	var ts := picture.get_size()
	var alex := key == "alex-pereira"
	var zoom := 1.33 if alex else (1.24 if key == "ilia-topuria" else 1.08)
	var k := maxf(s.y * zoom / ts.y, (s.x if mobile else s.x * 0.56) / ts.x)
	var extent := ts * k
	var center := 0.5 if mobile else 0.73
	var focus := Vector2(0.51, 0.43) if alex else Vector2(0.5, 0.33)
	var x := clampf(s.x * center - extent.x * focus.x, s.x - extent.x, maxf(0, s.x - 1))
	var y := clampf(s.y * 0.42 - extent.y * focus.y, s.y - extent.y, 0.0) if alex else 0.0
	if key in ART and not custom(key):
		# O olhar fica acima do centro em cada uma das três artes verticais.
		k = maxf(s.y / ts.y, s.x * (1.0 if mobile else 0.56) / ts.x)
		extent = ts * k
		x = (s.x - extent.x) * 0.5 if mobile else s.x - extent.x
		y = clampf(s.y * 0.37 - extent.y * 0.34, s.y - extent.y, 0.0)
	if custom(key):
		var frame := framing(key)
		extent = ts * maxf(s.y / ts.y, s.x * (1.0 if mobile else .58) / ts.x) * frame.z
		k = extent.x / ts.x
		x = (s.x - extent.x) * frame.x if mobile else s.x - extent.x + maxf(0, extent.x - s.x * .58) * (1.0 - frame.x)
		y = (s.y - extent.y) * frame.y
	var rect := Rect2(Vector2(x, y), extent)
	var window := rect.intersection(Rect2(Vector2.ZERO, s))
	panel.draw_texture_rect_region(picture, window, Rect2((window.position - rect.position) / k, window.size / k))
	if not mobile:
		var start := maxf(0.0, x)
		_gradient(panel, Rect2(start, 0, s.x * 0.62 - start, s.y), INK, CLEAR)
		_gradient(panel, Rect2(0, 0, s.x * 0.68, s.y), INK, CLEAR)
		_gradient(panel, Rect2(0, s.y * 0.57, s.x, s.y * 0.43), CLEAR, INK, true)
	else:
		_gradient(panel, Rect2(0, 0, s.x, s.y * 0.25), Color(INK, 0.76), CLEAR, true)
