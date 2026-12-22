extends RefCounted
## Raster decorativo: quem chama escolhe a imagem a partir do estado real.
## Sem logos, texto embutido, escrita na carreira ou dependência de resolução.
const TYPE_PATH := "res://assets/fonts/Anton-Regular.ttf"
static var _images := {}
static var _headline: Font


static func layer(path: String, tint: Color = Color.WHITE) -> TextureRect:
	if path.is_empty():
		return null
	if not _images.has(path) and ResourceLoader.exists(path):
		var texture := load(path) as Texture2D
		if texture != null:
			_images[path] = texture
	if not _images.has(path):
		return null
	var img := TextureRect.new()
	img.texture = _images[path]
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	img.modulate = tint
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return img


static func headline() -> Font:
	if _headline == null and ResourceLoader.exists(TYPE_PATH):
		_headline = load(TYPE_PATH) as Font
	return _headline if _headline != null else Fonts.ui(800, 75)
