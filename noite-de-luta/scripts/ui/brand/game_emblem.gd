class_name GameEmblem
extends RefCounted
## CagePulse. A jaula em octógono atravessada pela linha do pulso, sem letras. As iniciais do jogo
## não entram na marca (pedido do dono, 30/12/2026). A jaula abre igual dos dois lados: aberta só
## à direita ela volta a parecer um C.
const R := 240.0

static var _cache := {}


static func texture(px: int, mono: bool = false) -> Texture2D:
	var key := "%d|%s" % [px, mono]
	if _cache.has(key):
		return _cache[key]
	var img := Image.new()
	var tex: Texture2D = null
	if img.load_svg_from_string(svg(mono), float(px) / 512.0) == OK:
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func svg(mono: bool = false) -> String:
	var ink := "#FFFFFF" if mono else "#FF293B"
	return ('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">'
		+ '<path fill="%s" d="M24 210L24 160L160 24L352 24L488 160L488 210L428 210L428 185L327 84L185 84L84 185L84 210ZM24 302L24 352L160 488L352 488L488 352L488 302L428 302L428 327L327 428L185 428L84 327L84 302Z"/>' % ink
		+ '<path fill="#FFFFFF" d="M24 279L159 279L184 253L232 385L292 229L319 279L488 279L488 233L347 233L285 116L233 252L202 166L139 233L24 233Z"/>'
		+ '</svg>')
