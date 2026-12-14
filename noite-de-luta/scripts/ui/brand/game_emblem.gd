class_name GameEmblem
extends RefCounted
## CagePulse. O C em octógono abraça o P. O corte inferior deixa espaço
## negativo entre as letras mesmo no ícone monocromático de 48 dp.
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
		+ '<path fill="%s" d="M159 24H380L465 109H193L112 190V322L185 395H355L402 348H488V367L367 488H145L24 367V159Z"/>' % ink
		+ '<path fill="#FFFFFF" fill-rule="evenodd" d="M210 140H433L488 195V265L434 319H260L247 365H150ZM291 213L281 251H391L409 233V213Z"/>'
		+ '</svg>')
