class_name KitLabel
extends RefCounted
## Identificação do calção: bandeira do país e sobrenome, na frente da coxa. A ficha, o boneco 2D e o
## corpo 3D desenham o mesmo conjunto de traços. Letras próprias do jogo, sem marca comercial.
## O retângulo da etiqueta vai de (0, 0) a (1, 1): a bandeira em cima, o nome embaixo.

const NationFlag := preload("res://scripts/ui/components/nation_flag.gd")
## Largura dividida pela altura.
const RATIO := 2.5
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
const FLAG_BOX := Rect2(0.36, 0.0, 0.28, 0.46)
const NAME_TOP := 0.58
const CELLS := Vector2i(12, 8)
const SIZE := Vector2i(640, 256)
## Letras em traços, numa caixa de 4 por 6.
const GLYPHS := {
	"A": "06 02 20 42 46|04 44", "B": "00 06 36 45 44 33 03|33 42 41 30 00", "C": "41 30 10 01 05 16 36 45",
	"D": "00 06 26 44 42 20 00", "E": "40 00 06 46|03 33", "F": "40 00 06|03 33", "G": "41 30 10 01 05 16 36 45 43 23",
	"H": "00 06|40 46|03 43", "I": "20 26", "J": "40 45 36 16 05", "K": "00 06|40 03 46", "L": "00 06 46",
	"M": "06 00 23 40 46", "N": "06 00 46 40", "O": "10 30 41 45 36 16 05 01 10", "P": "06 00 30 41 42 33 03",
	"Q": "10 30 41 45 36 16 05 01 10|24 46", "R": "06 00 30 41 42 33 03|23 46", "S": "41 30 10 01 02 13 33 44 45 36 16 05",
	"T": "00 40|20 26", "U": "00 05 16 36 45 40", "V": "00 26 40", "W": "00 16 23 36 40", "X": "00 46|40 06",
	"Y": "00 23 40|23 26", "Z": "00 40 06 46", "-": "13 33", "'": "20 21",
}
static var _flags := {}
static var _names := {}
static var _textures := {}
static var _atlas: Image
static var _lock := Mutex.new()


## Sobrenome como vai no pano: maiúsculas, sem acento, no máximo doze letras.
static func text_of(f: Fighter) -> String:
	var words := RealPhotos.slug(f.last, "").replace("-", " ").strip_edges().to_upper().split(" ", false)
	if words.is_empty():
		return ""
	var last := " ".join(words)
	if last.length() > 12:
		last = words[-1] if not words[-1] in ["JR", "JUNIOR", "FILHO", "NETO"] else words[0]
	return last.left(14)


## Letra clara no pano escuro e escura no pano claro, também no calção de campeão.
static func ink(base: Color) -> Color:
	return Wardrobe.badge_ink(base, false)


## Quanto o traço afina para um nome comprido continuar legível.
static func weight(text: String) -> float:
	return clampf(7.0 / maxf(1.0, text.length()), 0.55, 1.0)


## Traços do nome dentro da etiqueta, já centralizados.
static func strokes(text: String) -> Array:
	_lock.lock()
	var out: Array = _names.get(text, [])
	_lock.unlock()
	if not out.is_empty() or text.is_empty():
		return out
	var tall := 1.0 - NAME_TOP
	var step := tall * 0.86 / RATIO
	var glyph := tall * 0.62 / RATIO
	var total := step * text.length() - (step - glyph)
	var fit := minf(1.0, 1.0 / total)
	var x := 0.5 - total * fit * 0.5
	out = []
	for i in text.length():
		var g: String = GLYPHS.get(text[i], "")
		for part in g.split("|", false):
			var path := PackedVector2Array()
			for point in part.split(" ", false):
				path.append(Vector2(x + int(point[0]) / 4.0 * glyph * fit, NAME_TOP + int(point[1]) / 6.0 * tall))
			out.append(path)
		x += step * fit
	_lock.lock()
	_names[text] = out
	_lock.unlock()
	return out


## Cores da bandeira numa grade, para o desenho 2D. Vazio quando o país não está na prancha.
static func flag_cells(nation: String) -> PackedColorArray:
	_lock.lock()
	if not _flags.has(nation):
		var cells := PackedColorArray()
		var img := _flag(nation)
		if img != null:
			img.resize(CELLS.x, CELLS.y, Image.INTERPOLATE_LANCZOS)
			for y in CELLS.y:
				for x in CELLS.x:
					cells.append(Color(img.get_pixel(x, y), 1.0))
		_flags[nation] = cells
	var out: PackedColorArray = _flags[nation]
	_lock.unlock()
	return out


static func _flag(nation: String) -> Image:
	var index := NationFlag._codes.find(nation)
	if index < 0:
		return null
	if _atlas == null:
		_atlas = NationFlag.FLAGS.get_image()
		if _atlas == null:
			return null
		if _atlas.is_compressed():
			_atlas.decompress()
		_atlas.clear_mipmaps()
		_atlas.convert(Image.FORMAT_RGBA8)
	return _atlas.get_region(Rect2i(104 * (index % 16) + 4, 72 * (index >> 4) + 4, 96, 64))


## A etiqueta pronta para o tecido 3D.
static func texture(text: String, nation: String, tint: Color) -> Texture2D:
	var key := "%s|%s|%s" % [text, nation, tint.to_html(false)]
	_lock.lock()
	var saved: Texture2D = _textures.get(key)
	_lock.unlock()
	if saved != null:
		return saved
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(tint, 0.0))
	_lock.lock()
	var flag := _flag(nation)
	_lock.unlock()
	if flag != null:
		var box := Rect2i(Vector2i(FLAG_BOX.position * Vector2(SIZE)) + Vector2i(0, 6), Vector2i(FLAG_BOX.size * Vector2(SIZE)) - Vector2i(0, 6))
		flag.resize(box.size.x, box.size.y, Image.INTERPOLATE_LANCZOS)
		img.blit_rect(flag, Rect2i(Vector2i.ZERO, box.size), box.position)
	elif nation == "+":
		# Posto médico: cruz na cor do nome, no lugar da bandeira.
		var mid := Vector2i((FLAG_BOX.get_center() * Vector2(SIZE)).round()) + Vector2i(0, 3)
		img.fill_rect(Rect2i(mid - Vector2i(17, 50), Vector2i(34, 100)), tint)
		img.fill_rect(Rect2i(mid - Vector2i(50, 17), Vector2i(100, 34)), tint)
	if text != "":
		# Letra de verdade, inteira: em traço fino o nome serrilhava e tremia na dobra do pano.
		var word := KitBrands.letters(text, KitBrands.FACES[1], 128)
		var high := int((1.0 - NAME_TOP) * SIZE.y) - 4
		var wide := mini(roundi(word.get_width() * float(high) / word.get_height()), SIZE.x - 12)
		word.resize(wide, high, Image.INTERPOLATE_LANCZOS)
		var left := (SIZE.x - wide) >> 1
		var top := int(NAME_TOP * SIZE.y)
		for y in high:
			for x in wide:
				img.set_pixel(left + x, top + y, Color(tint, word.get_pixel(x, y).r))
	img.generate_mipmaps()
	var made := ImageTexture.create_from_image(img)
	_lock.lock()
	if _textures.size() > 32:
		_textures.clear()
	_textures[key] = made
	_lock.unlock()
	return made
