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
static var _atlas := {}
static var _corte := {}


## No bloco o sinal fica: til em barra, acento em cunha, trema em dois pontos e a cedilha pendurada.
const SINAIS := {"Ç": "¸", "Ş": "¸", "Ã": "~", "Õ": "~", "Ñ": "~", "Á": "´", "É": "´", "Í": "´", "Ó": "´", "Ú": "´", "Ä": "¨", "Ö": "¨", "Ü": "¨",
	"Â": "^", "Ê": "^", "Ô": "^", "Č": "^", "Š": "^", "Ž": "^", "Ć": "´", "Ń": "´"}


static func limpa(s: String, sinais := false) -> String:
	var r := ""
	for ch in s.to_upper():
		if sinais and SINAIS.has(ch):
			r += ch
			continue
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
## bloco: o alfabeto de cantos cortados do basquete. abre: largura da letra (1 = a do alfabeto).
static func tira(s: String, bloco := false, abre := 1.0) -> Array:
	s = limpa(s, bloco)
	if s.is_empty():
		return [null, 0.0]
	var chave := "%s|%s|%.2f" % [s, bloco, abre]
	if _feitos.has(chave):
		return _feitos[chave]
	if not _atlas.has(bloco):
		_abre(bloco)
	var lado := LADO * (2 if bloco else 1)
	var alt := 104 if bloco else 72
	var vao := 13 if bloco else 7
	var branco := 28 if bloco else 18
	var atlas: Image = _atlas[bloco]
	var pecas: Array[Image] = []
	var larg := 8
	for letra in s:
		var ch := str(ACENTOS[letra]) if SINAIS.has(letra) else letra
		var im: Image = null
		if ch >= "A" and ch <= "Z" or ch >= "0" and ch <= "9":
			var g := ch.unicode_at(0) - 65 if ch >= "A" else 26 + ch.unicode_at(0) - 48
			var c: Vector2i = _corte[bloco][g]
			var topo := lado / 16
			im = atlas.get_region(Rect2i((g % COLS) * lado + c.x, (g / COLS) * lado + topo, c.y - c.x, lado - topo * 2))
			im.resize(maxi(8, roundi((c.y - c.x) * (0.36 if bloco else 0.50) * abre)), alt - 8, Image.INTERPOLATE_LANCZOS)
			if SINAIS.has(letra):
				im = _acentua(im, str(SINAIS[letra]))
		elif ch == "-":
			im = Image.create(branco - 2, alt - 8, false, Image.FORMAT_R8)
			im.fill_rect(Rect2i(0, (alt - 8) / 2 - alt / 14, branco - 2, alt / 7), Color.WHITE)
		pecas.append(im)
		larg += (im.get_width() if im != null else branco) + vao
	var tudo := Image.create(larg, alt, false, Image.FORMAT_R8)
	var x := vao
	for im in pecas:
		if im != null:
			tudo.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, 4))
		x += (im.get_width() if im != null else branco) + vao
	tudo.generate_mipmaps()
	var r := [ImageTexture.create_from_image(tudo), float(larg) / float(alt)]
	_feitos[chave] = r
	return r


## A letra perde um quinto da altura e o sinal entra no espaço que sobra.
static func _acentua(im: Image, sinal: String) -> Image:
	var w := im.get_width()
	var h := im.get_height()
	var corpo := roundi(h * 0.80)
	var g := Image.create(w, h, false, Image.FORMAT_R8)
	im.resize(w, corpo, Image.INTERPOLATE_LANCZOS)
	var baixo := sinal == "¸"
	g.blit_rect(im, Rect2i(0, 0, w, corpo), Vector2i(0, 0 if baixo else h - corpo))
	var alto := roundi(h * 0.13)
	for y in alto:
		var k := float(y) / alto
		match sinal:
			"~": g.fill_rect(Rect2i(roundi(w * 0.20), y, roundi(w * 0.60), 1), Color.WHITE)
			"´": g.fill_rect(Rect2i(roundi(w * (0.58 - 0.20 * k)), y, roundi(w * 0.24), 1), Color.WHITE)
			"^": g.fill_rect(Rect2i(roundi(w * (0.40 - 0.20 * k)), y, roundi(w * (0.20 + 0.40 * k)), 1), Color.WHITE)
			"¨":
				g.fill_rect(Rect2i(roundi(w * 0.16), y, roundi(w * 0.24), 1), Color.WHITE)
				g.fill_rect(Rect2i(roundi(w * 0.60), y, roundi(w * 0.24), 1), Color.WHITE)
			"¸": g.fill_rect(Rect2i(roundi(w * (0.42 - 0.06 * k)), h - roundi(h * 0.20) + y + 1, roundi(w * 0.24), 1), Color.WHITE)
	return g


static func _abre(bloco: bool) -> void:
	var lado := LADO * (2 if bloco else 1)
	var im := AthleteBody.glyphs(bloco).get_image()
	im.clear_mipmaps()
	var corte: Array[Vector2i] = []
	for g in 36:
		var x0 := lado
		var x1 := 0
		for x in range(0, lado, 2):
			for y in range(lado / 16, lado - lado / 16, 6):
				if im.get_pixel((g % COLS) * lado + x, (g / COLS) * lado + y).r > 0.25:
					x0 = mini(x0, x)
					x1 = maxi(x1, x + 2)
					break
		corte.append(Vector2i(maxi(0, x0 - 1), mini(lado, x1 + 1)))
	_atlas[bloco] = im
	_corte[bloco] = corte
