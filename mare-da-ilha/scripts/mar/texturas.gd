class_name Texturas
extends RefCounted
## Carrega PNGs direto do pacote com mipmaps (as texturas do mar não passam pela compressão de vídeo).

static var _c := {}


static func mar(nome: String) -> Texture2D:
	return de("res://assets/ondas/%s.png" % nome)


static func de(caminho: String, normal := false) -> Texture2D:
	if _c.has(caminho):
		return _c[caminho]
	var im := Image.new()
	var b := FileAccess.get_file_as_bytes(caminho)
	var er := im.load_jpg_from_buffer(b) if caminho.ends_with("jpg") else im.load_png_from_buffer(b)
	if er != OK:
		push_error("textura " + caminho)
		return null
	im.generate_mipmaps(normal)
	var t := ImageTexture.create_from_image(im)
	_c[caminho] = t
	return t
