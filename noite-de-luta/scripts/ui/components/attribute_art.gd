extends RefCounted
## Atlas decorativo autorizado. O nome e o número seguem sendo os do jogo.
## Quatro campos de gestão estão mapeados, sem entrar nas 18 notas esportivas.
const DIR := "res://assets/ui/atributos/"
const CELL := 64
const COLS := 6
const ORDER: Array[String] = [
	"maos", "chutes", "potencia", "clinch", "movimentacao", "defesa",
	"queda", "def_queda", "por_cima", "por_baixo", "finalizacao", "def_finalizacao",
	"forca", "velocidade", "cardio", "queixo", "coracao", "qi",
	"potential", "popularity", "condition", "morale",
]
static var _atlas: Texture2D
static var _slices := {}
static var _plates := {}


static func part(key: String, atlas: Texture2D) -> AtlasTexture:
	var idx := ORDER.find(key)
	if idx < 0 or atlas == null or atlas.get_width() != CELL * COLS or atlas.get_height() != CELL * 4:
		return null
	var tile := AtlasTexture.new()
	tile.atlas = atlas
	tile.region = Rect2((idx % COLS) * CELL, floori(float(idx) / COLS) * CELL, CELL, CELL)
	tile.filter_clip = true
	return tile


static func texture(key: String) -> Texture2D:
	if key not in ORDER:
		return null
	if _atlas == null:
		var path := DIR + "atributos-atlas.png"
		if ResourceLoader.exists(path):
			_atlas = load(path) as Texture2D
		if _atlas == null:
			return null
	if not _slices.has(key):
		var tile := part(key, _atlas)
		if tile != null:
			_slices[key] = tile
	return _slices.get(key)


static func icon(key: String, px: int) -> TextureRect:
	var art := texture(key)
	if art == null:
		return null
	var tile := TextureRect.new()
	tile.name = "Glyph_" + key
	tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tile.texture = art
	tile.custom_minimum_size = Vector2(px, px)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tile


static func portrait_frame(light: bool) -> TextureRect:
	var mode := "claro" if light else "escuro"
	if not _plates.has(mode):
		var path := DIR + "perfil-placa-%s.jpg" % mode
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				_plates[mode] = tex
	if not _plates.has(mode):
		return null
	var bg := TextureRect.new()
	bg.name = "AttributePortraitPlate"
	bg.set_meta(&"art_mode", mode)
	bg.texture = _plates[mode]
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg
