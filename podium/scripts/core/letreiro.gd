class_name Letreiro
extends RefCounted
## Nomes do uniforme em tira única: o país no peito da regata e o sobrenome nas costas. As letras saem do mesmo atlas dos
## números, cada uma com a sua largura, para "ILHA" não ocupar o espaço de "MOMO".

const LADO := 128                  # célula do atlas
const COLS := 8
const ACENTOS := {"Á": "A", "À": "A", "Â": "A", "Ã": "A", "Ä": "A", "Å": "A", "Ā": "A", "Ă": "A", "Ą": "A", "Æ": "AE",
	"Ç": "C", "Ć": "C", "Č": "C", "Ď": "D", "Đ": "D", "Ð": "D", "É": "E", "È": "E", "Ê": "E", "Ë": "E", "Ē": "E", "Ė": "E", "Ę": "E", "Ě": "E",
	"Ğ": "G", "Ģ": "G", "Í": "I", "Ì": "I", "Î": "I", "Ï": "I", "Ī": "I", "İ": "I", "Ķ": "K", "Ł": "L", "Ļ": "L", "Ľ": "L", "Ñ": "N", "Ń": "N", "Ň": "N", "Ņ": "N",
	"Ó": "O", "Ò": "O", "Ô": "O", "Õ": "O", "Ö": "O", "Ø": "O", "Ő": "O", "Œ": "OE", "Ř": "R", "Ś": "S", "Š": "S", "Ş": "S", "Ș": "S", "ß": "SS",
	"Ť": "T", "Ţ": "T", "Ț": "T", "Þ": "TH", "Ú": "U", "Ù": "U", "Û": "U", "Ü": "U", "Ū": "U", "Ů": "U", "Ű": "U", "Ý": "Y", "Ź": "Z", "Ž": "Z", "Ż": "Z"}
static var _feitos := {}
static var _atlas: Image
static var _corte: Array[Vector2i] = []


static func limpa(s: String) -> String:
	var r := ""
	for ch in s.to_upper():
		ch = str(ACENTOS.get(ch, ch))
		for c in ch:
			if c >= "A" and c <= "Z" or c >= "0" and c <= "9" or c == " " or c == "-":
				r += c
	return r.strip_edges()


## Nome curto o bastante para o peito: o do país ou, se for comprido, a sigla.
static func pais(cod: String) -> String:
	var n := limpa(str(Person.country(cod)["nome"]))
	return n if n.length() <= 10 else cod


## A tira pronta e a proporção dela (largura sobre altura). Vazia devolve proporção zero.
static func tira(s: String) -> Array:
	s = limpa(s)
	if s.is_empty():
		return [null, 0.0]
	if _feitos.has(s):
		return _feitos[s]
	if _atlas == null:
		_abre()
	var alt := 72
	var pecas: Array[Image] = []
	var larg := 8
	for ch in s:
		var im: Image = null
		if ch >= "A" and ch <= "Z" or ch >= "0" and ch <= "9":
			var g := ch.unicode_at(0) - 65 if ch >= "A" else 26 + ch.unicode_at(0) - 48
			var c := _corte[g]
			im = _atlas.get_region(Rect2i((g % COLS) * LADO + c.x, (g / COLS) * LADO + 8, c.y - c.x, LADO - 16))
			im.resize(maxi(8, roundi((c.y - c.x) * 0.50)), alt - 8, Image.INTERPOLATE_LANCZOS)
		elif ch == "-":
			im = Image.create(16, alt - 8, false, Image.FORMAT_R8)
			im.fill_rect(Rect2i(0, (alt - 8) / 2 - 5, 16, 10), Color.WHITE)
		pecas.append(im)
		larg += (im.get_width() if im != null else 18) + 7
	var tudo := Image.create(larg, alt, false, Image.FORMAT_R8)
	var x := 7
	for im in pecas:
		if im != null:
			tudo.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, 4))
		x += (im.get_width() if im != null else 18) + 7
	tudo.generate_mipmaps()
	var r := [ImageTexture.create_from_image(tudo), float(larg) / float(alt)]
	_feitos[s] = r
	return r


static func _abre() -> void:
	_atlas = AthleteBody.glyphs().get_image()
	_atlas.clear_mipmaps()
	for g in 36:
		var x0 := LADO
		var x1 := 0
		for x in range(0, LADO, 2):
			for y in range(8, LADO - 8, 6):
				if _atlas.get_pixel((g % COLS) * LADO + x, (g / COLS) * LADO + y).r > 0.25:
					x0 = mini(x0, x)
					x1 = maxi(x1, x + 2)
					break
		_corte.append(Vector2i(maxi(0, x0 - 1), mini(LADO, x1 + 1)))
