extends RefCounted

const PATHS := {
	"cameras": "M3 6H15V18H3Z M15 10L21 7V17L15 14Z",
	"casa": "M2 11L12 3L22 11 M5 10V21H10V14H14V21H19V10",
	"historias": "M3 5H21V19H3Z M10 9L15 12L10 15Z",
	"relacoes": "M12 8A3 3 0 1 1 12 2A3 3 0 1 1 12 8 M5 21A3 3 0 1 1 5 15A3 3 0 1 1 5 21 M19 21A3 3 0 1 1 19 15A3 3 0 1 1 19 21 M10 8L6 15 M14 8L18 15 M8 18H16",
	"votos": "M5 12L2 16V21H22V16L19 12 M3 16H21 M5 7L14 2L19 10L10 15Z M10 8L12 9L14 6",
	"publico": "M2 12Q12 -3 22 12Q12 27 2 12 M9 12A3 3 0 1 1 15 12A3 3 0 1 1 9 12",
	"redes": "M3 4H21V17H11L6 21V17H3Z M7 9H17 M7 13H13",
	"numeros": "M4 20V13H7V20Z M11 20V4H14V20Z M18 20V9H21V20Z",
	"producao": "M5 3V7 M5 13V21 M12 3V14 M12 20V21 M19 3V5 M19 11V21 M3 8H7V12H3Z M10 15H14V19H10Z M17 6H21V10H17Z",
	"calendario": "M3 6H21V21H3Z M7 3V8 M17 3V8 M3 11H21 M8 15H10 M14 15H16",
	"menu": "M3 6H21 M3 12H21 M3 18H21",
	"trajetorias": "M4 17V7L10 12Z M11 17V7L17 12Z M20 6V18",
	"episodios": "M3 5H21V20H3Z M3 10H21 M6 10L10 5 M13 10L17 5 M8 15H16",
	"reprises": "M3 10A9 9 0 1 1 5 18 M3 4V10H9 M12 8V13L16 15",
	"fome": "M3 3V9Q3 12 7 12Q11 12 11 9V3 M7 3V21 M20 21V3Q14 7 15 14H20",
	"sede": "M12 2C9 8 5 11 5 15A7 7 0 0 0 19 15C19 11 15 8 12 2Z M9 15Q9 18 12 18",
	"sono": "M21 15A10 10 0 1 1 9 3A9 9 0 0 0 21 15Z M17 3V9 M14 6H20",
	"higiene": "M3 21V6Q5 0 11 5 M8 11Q9 2 17 6L20 11Z M10 15L9 17 M15 15L14 18 M20 15L19 18",
	"diversao": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12 M8 14Q12 20 16 14 M9 9V10 M15 9V10",
	"social": "M2 4H18V15H10L5 19V15H2Z M21 8V19H17V22L13 19",
	"privacidade": "M5 10H19V21H5Z M8 10V7A4 4 0 0 1 16 7V10 M12 14V17",
	"calma": "M20 3Q10 5 6 10Q1 20 12 20Q21 20 20 3Z M3 22L15 10",
	"romance": "M12 21L3 12C-1 5 7 0 12 7C17 0 25 5 21 12Z",
	"ficha": "M6 9A6 6 0 1 1 18 9A6 6 0 1 1 6 9 M3 21Q12 11 21 21"
}
static var cache := {}

static func icon(key: String, px := 20) -> Texture2D:
	if not PATHS.has(key): return null
	var id := key + str(px)
	if cache.has(id): return cache[id]
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\"><path fill=\"none\" stroke=\"white\" stroke-width=\"1.85\" stroke-linecap=\"round\" stroke-linejoin=\"round\" d=\"" + str(PATHS[key]) + "\"/></svg>"
	var img := Image.new()
	if img.load_svg_from_string(svg, px / 8.0) != OK: return null
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	cache[id] = ImageTexture.create_from_image(img)
	return cache[id]
