extends RefCounted
## Estampas pessoais opcionais da seleção, em user://uniformes/BRA/.
## Um erro em um PNG não desativa o outro nem o bordado gerado pelo jogo.

const MAX_FILE := 8 * 1024 * 1024
const MAX_SIDE := 2048
const HEADER := "89504e470d0a1a0a0000000d49484452"
static var _cache: Dictionary = {}
static var _lock := Mutex.new()


static func apply(k: Dictionary, country: String) -> void:
	if country.length() != 3:
		return
	for i in 3:
		if country.unicode_at(i) < 65 or country.unicode_at(i) > 90:
			return
	_lock.lock()
	var cached := _cache.has(country)
	var art: Dictionary = _cache.get(country, {})
	_lock.unlock()
	if not cached:
		var folder := "user://uniformes/%s/" % country
		_load_mark(art, folder + "escudo.png", "team", 512)
		_load_mark(art, folder + "patrocinio.png", "sponsor", 1024)
		# Só a roupa em uso mantém a textura viva após sair desta janela.
		_lock.lock()
		if _cache.size() >= 32:
			_cache.erase(_cache.keys()[0])
		_cache[country] = art
		_lock.unlock()
	k.merge(art)


static func _load_mark(art: Dictionary, path: String, key: String, max_size: int) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 45 or file.get_length() > MAX_FILE:
		return
	if file.get_buffer(16).hex_encode() != HEADER:
		return
	# O cabeçalho do PNG é big-endian. Limitar antes de descompactar.
	file.big_endian = true
	var w := file.get_32()
	var h := file.get_32()
	if mini(w, h) < 1 or maxi(w, h) > MAX_SIDE:
		return
	file.seek(0)
	var img := Image.new()
	if img.load_png_from_buffer(file.get_buffer(file.get_length())) != OK:
		return
	img.convert(Image.FORMAT_RGBA8)
	if not img.get_used_rect().has_area():
		return
	img.fix_alpha_edges()
	if maxi(w, h) > max_size:
		var ratio := float(max_size) / maxi(w, h)
		img.resize(maxi(1, roundi(w * ratio)), maxi(1, roundi(h * ratio)), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	art[key + "_png"] = ImageTexture.create_from_image(img)
	art[key + "_ratio"] = float(w) / h
