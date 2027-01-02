class_name KitArt
extends RefCounted
## O desenho do calção. As camadas são pintadas numa folha só, o calção aberto: no meio fica a costura da
## frente; para a esquerda vai a perna direita do atleta até o meio das costas, para a direita a perna esquerda.
## O pano 3D lê a folha pelo molde (`print_color` em human_cloth.gdshader). As medidas são em centésimos de
## decímetro, para o círculo continuar redondo em qualquer corte.
##
## `art`: {d: a ficha do calção (ShortsDesign), nome, pais, casa: o escudo da academia [símbolo, moldura, cor, cor]}.

const NationFlagArt := preload("res://scripts/ui/components/nation_flag.gd")
const LEG := 540.0
const SIZE := Vector2i(1024, 512)
const KEEP := 14

const FACES := {
	"cartaz": ["Cartaz", "res://assets/fonts/Anton-Regular.ttf", {}],
	"larga": ["Larga", "res://assets/fonts/Archivo-Jogo.ttf", {"weight": 900.0, "width": 125.0}],
	"estreita": ["Estreita", "res://assets/fonts/BarlowCondensed-ExtraBold.ttf", {}],
	"reta": ["Reta", "res://assets/fonts/Barlow-Bold.ttf", {}],
	"tecnica": ["Técnica", "res://assets/fonts/Saira-Variable.ttf", {"weight": 850.0, "width": 112.0}],
	"fina": ["Fina", "res://assets/fonts/Oswald-Variable.ttf", {"weight": 400.0}],
	"apertada": ["Apertada", "res://assets/fonts/Saira-Variable.ttf", {"weight": 900.0, "width": 50.0}],
	"robusta": ["Robusta", "res://assets/fonts/Archivo-Jogo.ttf", {"weight": 900.0, "width": 88.0}],
	"jornal": ["Jornal", "res://assets/fonts/Jornal-Bold.ttf", {}],
	"oficial": ["Oficial", "res://assets/fonts/Oswald-Variable.ttf", {"weight": 700.0}],
	"espacial": ["Espacial", "res://assets/fonts/Saira-Variable.ttf", {"weight": 500.0, "width": 125.0}],
	"leve": ["Leve", "res://assets/fonts/BarlowCondensed-Medium.ttf", {}],
}

## Formas chapadas numa caixa de 100 por 100 com o meio em (0, 0).
const SHAPES := {
	"circulo": ["Círculo", "M0 -50A50 50 0 1 1 0 50A50 50 0 1 1 0 -50Z"],
	"anel": ["Anel", "M0 -50A50 50 0 1 1 0 50A50 50 0 1 1 0 -50ZM0 -34A34 34 0 1 0 0 34A34 34 0 1 0 0 -34Z"],
	"quadrado": ["Quadrado", "M-44 -44H44V44H-44Z"],
	"losango": ["Losango", "M0 -50L36 0L0 50L-36 0Z"],
	"triangulo": ["Triângulo", "M0 -46L50 42H-50Z"],
	"hexagono": ["Hexágono", "M0 -50L43 -25V25L0 50L-43 25V-25Z"],
	"octogono": ["Octógono", "M19 -46L46 -19V19L19 46H-19L-46 19V-19L-19 -46Z"],
	"estrela": ["Estrela", "M0 -50L12.5 -16.5L47.5 -15.5L19.5 6.5L29.5 40.5L0 21L-29.5 40.5L-19.5 6.5L-47.5 -15.5L-12.5 -16.5Z"],
	"faisca": ["Faísca", "M0 -50C6 -14 14 -6 50 0C14 6 6 14 0 50C-6 14 -14 6 -50 0C-14 -6 -6 -14 0 -50Z"],
	"raio": ["Raio", "M14 -50L-32 9H-5L-16 50L34 -15H7L28 -50Z"],
	"chevron": ["Divisa", "M-50 -34L0 6L50 -34V-4L0 36L-50 -4Z"],
	"flecha": ["Flecha", "M0 -50L42 -6H17V50H-17V-6H-42Z"],
	"escudo": ["Escudo", "M-40 -46H40V-4C40 26 20 42 0 50C-20 42 -40 26 -40 -4Z"],
	"coroa": ["Coroa", "M-50 -22L-25 4L0 -38L25 4L50 -22L42 24H-42ZM-42 30H42V40H-42Z"],
	"chama": ["Chama", "M2 50C-30 50 -42 28 -35 5C-31 -8 -22 -12 -21 -28C-10 -20 -6 -10 -6 0C5 -10 9 -30 0 -50C25 -35 41 -8 39 16C37 38 25 50 2 50Z"],
	"gota": ["Gota", "M0 -50C20 -20 34 -2 34 17A34 33 0 0 1 -34 17C-34 -2 -20 -20 0 -50Z"],
	"lua": ["Lua", "M18 -47A50 50 0 1 0 18 47A40 50 0 0 1 18 -47Z"],
	"mais": ["Mais", "M-16 -50H16V-16H50V16H16V50H-16V16H-50V-16H-16Z"],
	"coracao": ["Coração", "M0 46C-60 4 -52 -44 -23 -44C-8 -44 0 -34 0 -25C0 -34 8 -44 23 -44C52 -44 60 4 0 46Z"],
	"garras": ["Garras", "M-20 -50C-22 -14 -30 18 -48 46C-28 26 -14 -8 -20 -50ZM8 -46C6 -12 -4 22 -24 50C2 28 16 -6 8 -46ZM38 -50C36 -14 26 18 6 48C32 26 46 -10 38 -50Z"],
	"onda": ["Onda", "M-50 24C-38 24 -34 -30 2 -34C26 -36 38 -18 32 -4C26 -14 12 -14 8 -2C4 14 24 24 50 24V36H-50Z"],
	"asa": ["Asa", "M-50 -30C-14 -44 24 -38 50 -18C30 -20 18 -19 10 -15C24 -12 34 -6 40 2C26 -3 14 -3 6 0C16 4 23 10 27 17C14 12 4 12 -4 14C2 18 6 23 8 30C-16 20 -40 4 -50 -30Z"],
	"pincelada": ["Pincelada", "M-50 -12L-40 -17L-46 -22L-20 -19L10 -24L2 -20L46 -21L50 -14L42 -11L49 -5L44 2L50 9L40 12L46 18L8 17L16 22L-24 18L-44 21L-38 15L-50 11L-44 4L-49 -3Z"],
	"respingo": ["Respingo", ""],
}

const BORDERS := [["reta", "Reta"], ["dente", "Dentes"], ["onda", "Onda"], ["rasgo", "Rasgada"], ["pincel", "Pincel"]]
const MESHES := [["bolinhas", "Bolinhas"], ["listras", "Listras"], ["zigue", "Zigue-zague"], ["ondas", "Ondas"], ["xadrez", "Xadrez"],
	["losangos", "Losangos"], ["triangulos", "Triângulos"], ["colmeia", "Colmeia"], ["grade", "Alambrado"], ["tijolos", "Tijolos"],
	["escamas", "Escamas"], ["carbono", "Fibra de carbono"], ["estrelas", "Estrelas"], ["raios", "Raios"], ["cruzes", "Mais"],
	["onca", "Onça"], ["tigre", "Tigre"], ["manchas", "Camuflado"], ["tinta", "Respingos"], ["rachado", "Rachado"]]
const FADES := [["barra", "Da barra"], ["cos", "Do cós"], ["frente", "Da frente"], ["tras", "De trás"], ["lado", "Da lateral"]]

## Tatuagens de estúdio do jogo que ficam bem no pano.
const MOTIFS := ["storm_dragon", "tiger", "koi", "wolf", "lion", "raven", "eagle", "wings", "snake", "panther", "owl", "fox", "orca", "kraken",
	"skull", "tribal", "polinesio", "mandala", "waves", "tide", "web", "barbed", "geo", "prism", "honeycomb", "scales", "meander", "crown",
	"dagger", "anchor", "compass", "star", "sun", "crescent", "eclipse", "sunburst", "red_bolt", "pulse", "rose", "lotus", "peony", "sakura",
	"bamboo", "palm", "mountain", "sierra", "swallow", "crane", "moth", "scarab", "cards", "hourglass", "balloon", "heart", "leaves"]

static var _textures := {}
const BATCH := 3
static var _paths := {}
static var _inks := {}
static var _flags := {}
static var _crests := {}
static var _spots: Array = []


## Tamanho da folha deste corte: as duas pernas de ponta a ponta, do alto do cós à barra.
static func sheet(cut: Vector4) -> Vector2:
	return Vector2(LEG * 2.0, (5.4 * -cut.w + 4.18 * cut.x) * 100.0)


static func has_art(d: Dictionary) -> bool:
	return bool(d.duas) or int(d.estampa) in range(1, Wardrobe.ALL_OVER) or (d.camadas as Array).any(func(l: Dictionary) -> bool: return not bool(l.oculta))


## Ligado, a folha sai em metade do tamanho: é como a prévia acompanha o dedo que arrasta a régua.
static var sketch := false


static func texture(art: Dictionary, cut: Vector4) -> Texture2D:
	var px := SIZE / 2 if sketch else (SIZE * 2 if PcAssets.on() else SIZE)
	var size := sheet(cut)
	var key := "%s|%d|%d" % [JSON.stringify(art).md5_text(), px.x, roundi(size.y)]
	if _textures.has(key):
		var kept: Texture2D = _textures[key]
		_textures.erase(key)
		_textures[key] = kept
		return kept
	var img := Image.new()
	if img.load_svg_from_string(svg(art, size, px, 540.0 * -cut.w), 1.0) != OK:
		return null
	# A cor vai multiplicada pela transparência: reduzida ao longe, a borda do desenho não ganha um fio escuro.
	img.premultiply_alpha()
	img.generate_mipmaps()
	while _textures.size() >= KEEP:
		_textures.erase(_textures.keys()[0])
	_textures[key] = ImageTexture.create_from_image(img)
	return _textures[key]


static func svg(art: Dictionary, size: Vector2, px: Vector2i, waist := 97.0) -> String:
	return _root(px, '<g transform="scale(%.5f %.5f)">%s</g>' % [px.x / size.x, px.y / size.y, body(art, size, waist)])


static func _root(px: Vector2i, inside: String) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [px.x, px.y, px.x, px.y, inside]


## Onde o cós acaba e o pano começa. As malhas, os degradês e a cor da perna não cobrem o cós.
static func band_of(art: Dictionary) -> float:
	return float(art.get("cos", 39.0)) - 1.5


## `waist`: a altura do quadril, do alto do cós até onde a perna começa. `flat`: a miniatura, que não tem o pano
## 3D para desenhar as estampas de corpo inteiro.
static func body(art: Dictionary, size: Vector2, waist: float, flat := false) -> String:
	var d: Dictionary = art.d
	var out := ""
	if bool(d.duas):
		out += '<rect x="0" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % [band_of(art), LEG, size.y, d.pano2]
	if int(d.estampa) > 0 and (flat or int(d.estampa) < Wardrobe.ALL_OVER):
		out += _classic(d, size, waist)
	var i := 0
	for l: Dictionary in d.camadas:
		i += 1
		if not bool(l.oculta):
			out += layer(l, i, art, size)
	return out


## O calção visto de frente, para a linha da lista: a folha recortada na silhueta, com o cós e a barra.
static func thumb(art: Dictionary, px: Vector2i) -> Texture2D:
	var d: Dictionary = art.d
	var tall := [330.0, 260.0, 210.0, 440.0, 290.0, 330.0, 320.0, 380.0][clampi(int(d.corte), 0, 7)] as float
	var key := "mini|%s|%s" % [JSON.stringify(art).md5_text(), px]
	if _textures.has(key):
		return _textures[key]
	var size := Vector2(LEG * 2.0, tall)
	var fork := minf(tall - 40.0, 205.0)
	var shape := "M-168 0H168C176 50 196 110 204 150L232 %.0fH30L0 %.0fL-30 %.0fH-232L-204 150C-196 110 -176 50 -168 0Z" % [tall, fork, tall]
	var inside := '<defs><clipPath id="corpo"><path d="%s"/></clipPath></defs>' % shape
	inside += '<g clip-path="url(#corpo)"><rect x="-260" y="0" width="520" height="%.0f" fill="%s"/>' % [tall, d.pano]
	inside += '<rect x="-260" y="0" width="520" height="44" fill="%s"/>' % d.cos
	inside += '<g transform="scale(0.84 1) translate(%.1f 0)">%s</g>' % [-LEG, body(art, size, 97.0, true)]
	inside += '<path d="%s" fill="none" stroke="%s" stroke-width="16"/>' % [shape, d.vivo]
	inside += '<path d="M0 44V%.0f" stroke="#000000" stroke-opacity="0.35" stroke-width="5"/></g>' % fork
	var k := minf(px.x / 490.0, px.y / (tall + 24.0))
	var img := Image.new()
	if img.load_svg_from_string(_root(px, '<g transform="translate(%.1f %.1f) scale(%.4f)">%s</g>' % [px.x * 0.5, (px.y - tall * k) * 0.5, k, inside]), 1.0) != OK:
		return null
	while _textures.size() >= 90:
		_textures.erase(_textures.keys()[0])
	_textures[key] = ImageTexture.create_from_image(img)
	return _textures[key]


## A estampa pronta do jogo, no lugar em que o pano 3D a põe: a face da frente e de fora de cada perna.
static func _classic(d: Dictionary, size: Vector2, waist: float) -> String:
	var n := int(d.estampa)
	var heavy := int(d.traco)
	var top := waist + 18.0
	var out := ""
	for side: float in [-1.0, 1.0]:
		out += '<g transform="translate(%.1f %.1f) scale(%.4f %.4f)" fill="%s" stroke="%s">' % [LEG + side * LEG * 0.051, top, side * LEG * 0.0044, (size.y - top - 3.0) / 100.0, d.tinta, d.tinta]
		for strip_: Array in Wardrobe.inlays(n, [0.65, 1.0, 1.82][heavy]):
			var left := ""
			var right := ""
			for i in range(1, strip_.size()):
				var p: Vector4 = strip_[i] * 100.0
				left += "%s%.1f %.1f" % ["M" if i == 1 else "L", p.x, p.y]
				right = "L%.1f %.1f" % [p.z, p.w] + right
			out += '<path d="%s%sZ" fill-opacity="%.2f" stroke="none"/>' % [left, right, strip_[0]]
		var line := ""
		for p: Vector4 in Wardrobe.PANELS[n]:
			line += "M%.1f %.1fL%.1f %.1f" % [p.x * 100.0, p.y * 100.0, p.z * 100.0, p.w * 100.0]
		if line != "":
			out += '<path d="%s" fill="none" stroke-width="%.1f" stroke-linecap="round" stroke-opacity="0.85"/>' % [line, [2.0, 3.0, 5.4][heavy] * (2.0 if n == 2 else 1.0)]
		out += "</g>"
	return out


# --- Camadas -----------------------------------------------------------------------------------

static func layer(l: Dictionary, i: int, art: Dictionary, size: Vector2) -> String:
	match String(l.tipo):
		"faixa":
			return _band(l, i, size)
		"malha":
			return _mesh(l, i, size, band_of(art))
		"degrade":
			return _fade(l, i, size, band_of(art))
	var made := piece(l, i, art)
	return _stick(l, made, size) if made != "" else ""


## Uma peça solta (texto, forma, símbolo, tatuagem, bandeira, escudo, imagem), em volta do ponto (0, 0).
static func piece(l: Dictionary, i: int, art: Dictionary) -> String:
	var tall := float(l.tam) * 100.0
	match String(l.tipo):
		"texto":
			if String(l.txt) != "":
				return _text(l, String(l.txt), tall)
			var mine := String(art.get("nome", ""))
			return _text(l, mine, tall, _snug(mine, String(l.letra)))
		"forma":
			var key := String(l.forma)
			return _inked(l, splash(7, 50.0) if key == "respingo" else String(SHAPES[key][1]), tall / 100.0, 'fill-rule="evenodd"')
		"simbolo":
			return _symbol(l, i, tall)
		"tatuagem":
			return _motif(l, tall)
		"bandeira":
			return _flag(l, i, String(l.pais) if String(l.pais) != "" else String(art.get("pais", "BRA")), tall)
		"academia":
			return _house(art.get("casa", []), tall)
		"imagem":
			return _picture(l, tall)
	return ""


## Um traçado com a cor e, por baixo, o contorno.
static func _inked(l: Dictionary, path: String, k: float, more := "") -> String:
	var out := '<g transform="scale(%.4f)">' % k
	if float(l.borda) > 0.0:
		out += '<path d="%s" %s fill="%s" stroke="%s" stroke-width="%.2f" stroke-linejoin="round"/>' % [path, more, l.cor2, l.cor2, float(l.borda) * 24.0]
	return out + '<path d="%s" %s fill="%s"/></g>' % [path, more, l.cor]


## Cola a peça na perna escolhida. Nas duas pernas ela sai espelhada, menos o que tem leitura. O que passa do
## meio das costas continua do outro lado da folha.
static func _stick(l: Dictionary, made: String, size: Vector2) -> String:
	var out := ""
	var reads := String(l.tipo) in ["texto", "bandeira", "academia", "imagem"]
	var away := float(l.x) / 100.0 * LEG
	var y := float(l.y) / 100.0 * size.y
	for side: float in {"direita": [-1.0], "esquerda": [1.0]}.get(String(l.perna), [1.0, -1.0]):
		var twin: bool = side < 0.0 and l.perna == "duas"
		var turn := -float(l.giro) if twin else float(l.giro)
		var flip := -1.0 if twin and not reads else 1.0
		for lap: float in [0.0, -side * LEG * 2.0]:
			var x := LEG + side * away + lap
			if lap != 0.0 and absf(x - LEG) > LEG + 420.0:
				continue
			out += '<g transform="translate(%.1f %.1f) rotate(%.1f) scale(%.3f 1)" opacity="%.3f">%s</g>' % [x, y, turn, flip * float(l.larg), float(l.alfa), made]
	return out


static func _half(l: Dictionary, i: int, size: Vector2) -> String:
	var x := LEG if l.perna == "esquerda" else 0.0
	return '<defs><clipPath id="meia%d"><rect x="%.0f" y="0" width="%.0f" height="%.0f"/></clipPath></defs>' % [i, x, LEG, size.y]


# --- Texto -------------------------------------------------------------------------------------

## As letras como traçado, na altura de uma unidade por ponto da fonte: {letras: [[traçado, x, largura]], largura}.
static func letters(words: String, face: String) -> Dictionary:
	var key := face + "|" + words
	if _paths.has(key):
		return _paths[key]
	var spec: Array = FACES.get(face, FACES.cartaz)
	var font: Font = load(spec[1])
	if not (spec[2] as Dictionary).is_empty():
		var v := FontVariation.new()
		v.base_font = font
		v.variation_opentype = spec[2]
		font = v
	var line := TextLine.new()
	line.add_string(words, font, 200)
	var ts := TextServerManager.get_primary_interface()
	var rows := []
	var pen := 0.0
	for g: Dictionary in ts.shaped_text_get_glyphs(line.get_rid()):
		var rid: RID = g.get("font_rid", RID())
		var wide := float(g.advance) * maxi(1, int(g.get("repeat", 1)))
		if rid.is_valid() and int(g.index) != 0:
			rows.append([_outline(ts.font_get_glyph_contours(rid, int(g.font_size), int(g.index))), pen + (g.offset as Vector2).x, wide])
		pen += wide
	if _paths.size() > 120:
		_paths.clear()
	_paths[key] = {"letras": rows, "largura": pen}
	return _paths[key]


## Contorno de uma letra em SVG. Vale para a curva do TrueType (um controle) e a do OpenType (dois).
static func _outline(got: Dictionary) -> String:
	var pts: PackedVector3Array = got.get("points", PackedVector3Array())
	var out := ""
	var from := 0
	for end: int in got.get("contours", PackedInt32Array()):
		var n := end - from + 1
		if n >= 2:
			out += _ring(pts.slice(from, end + 1))
		from = end + 1
	return out


static func _ring(p: PackedVector3Array) -> String:
	var n := p.size()
	var first := 0
	while first < n and p[first].z != 1.0:
		first += 1
	var start := Vector2(p[0].x + p[n - 1].x, p[0].y + p[n - 1].y) * 0.5 if first == n else Vector2(p[first].x, p[first].y)
	if first == n:
		first = n - 1
	var out := "M%.1f %.1f" % [start.x, start.y]
	var held: Array[Vector2] = []
	for k in range(1, n + 1):
		var q := p[(first + k) % n]
		var at := Vector2(q.x, q.y)
		if k == n:
			at = start
			q.z = 1.0
		if q.z == 1.0:
			match held.size():
				0:
					out += "L%.1f %.1f" % [at.x, at.y]
				1:
					out += "Q%.1f %.1f %.1f %.1f" % [held[0].x, held[0].y, at.x, at.y]
				_:
					out += "C%.1f %.1f %.1f %.1f %.1f %.1f" % [held[0].x, held[0].y, held[1].x, held[1].y, at.x, at.y]
			held.clear()
		elif q.z == 0.0 and held.size() == 1:
			var mid := (held[0] + at) * 0.5
			out += "Q%.1f %.1f %.1f %.1f" % [held[0].x, held[0].y, mid.x, mid.y]
			held = [at]
		else:
			held.append(at)
	return out + "Z"


## O desenho é feito com um nome curto, e o do atleta entra sozinho: o comprido estreita, e o muito comprido também
## encolhe, para não dar a volta na perna.
static func _snug(words: String, face: String) -> Vector2:
	var fits := minf(1.0, float(letters("SILVAS", face).largura) / maxf(1.0, float(letters(words, face).largura)))
	var high := minf(1.0, fits / 0.72)
	return Vector2(fits, high)


static func _text(l: Dictionary, words: String, tall: float, snug := Vector2.ONE) -> String:
	if words == "":
		return ""
	var got := letters(words, String(l.letra))
	var rows: Array = got.letras
	var gap := float(l.espaco) * 200.0
	var wide: float = float(got.largura) + gap * maxi(0, rows.size() - 1)
	# A maiúscula destas fontes tem perto de sete décimos do corpo.
	var k := tall / 146.0
	var bend := deg_to_rad(float(l.arco))
	var out := ""
	var i := 0
	for row: Array in rows:
		var at := float(row[1]) + gap * i - wide * 0.5
		i += 1
		if absf(bend) < 0.02:
			out += '<path transform="translate(%.1f 73)" d="%s"/>' % [at, row[0]]
			continue
		var radius := wide / bend
		var turn := (at + float(row[2]) * 0.5) / radius
		out += '<path transform="translate(%.1f %.1f) rotate(%.2f) translate(%.1f 73)" d="%s"/>' % [
			radius * sin(turn), radius * (1.0 - cos(turn)), rad_to_deg(turn), -float(row[2]) * 0.5, row[0]]
	var lean := 'transform="scale(%.4f %.4f) skewX(%.1f)"' % [k * snug.x, k * snug.y, -float(l.inclina)]
	var edge := ""
	if float(l.borda) > 0.0:
		edge = '<g %s fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round">%s</g>' % [lean, l.cor2, l.cor2, float(l.borda) * 44.0, out]
	return edge + '<g %s fill="%s">%s</g>' % [lean, l.cor, out]


# --- Símbolos, tatuagens, bandeira, imagem -----------------------------------------------------

static func _symbol(l: Dictionary, i: int, tall: float) -> String:
	var icon := String(l.simbolo)
	if l.estilo == "cores":
		var pal := GymLogo.palette(Color(String(l.cor2)), Color(String(l.cor)))
		return GymLogo._defs(pal).replace('id="', 'id="s%d' % i) + GymLogo._icon_svg(icon, pal, 0.0, 0.0, tall).replace('id="', 'id="s%d' % i).replace("url(#", "url(#s%d" % i)
	# Uma cor: a silhueta cheia e, vazado nela, o que no desenho colorido é traço escuro.
	var d: Dictionary = GymLogoArt.ICON_DEF[icon]
	var k := tall / 100.0
	var out := '<g transform="scale(%.4f) translate(-50 -50)">' % k
	for hv: String in (["", ' transform="translate(100 0) scale(-1 1)"'] if bool(d.sym) else [""]):
		out += "<g%s>" % hv
		if float(l.borda) > 0.0:
			out += '<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>' % [d.sil, l.cor2, l.cor2, float(l.borda) * 24.0]
		out += "</g>"
	for hv: String in (["", ' transform="translate(100 0) scale(-1 1)"'] if bool(d.sym) else [""]):
		out += '<g%s><path d="%s" fill="%s"/>' % [hv, d.sil, l.cor]
		for part: Array in d.layers:
			if part[0] in ["ink", "deep", "shade"]:
				var dim := 1.0 if part[0] == "ink" else 0.5
				if part.size() > 2:
					out += '<path d="%s" fill="none" stroke="%s" stroke-opacity="%.1f" stroke-width="%.1f" stroke-linecap="round"/>' % [part[1], l.cor2, dim, part[2]]
				else:
					out += '<path d="%s" fill="%s" fill-opacity="%.1f"/>' % [part[1], l.cor2, dim]
		out += "</g>"
	return out + "</g>"


static func _motif(l: Dictionary, tall: float) -> String:
	var name := String(l.motivo)
	if not _inks.has(name):
		var wide := name in InkStudio.WIDE and name not in ["tribal", "polinesio"]
		var at := ["", ""]
		for it: Dictionary in InkArt.motif({"z": "pec", "m": name, "sd": 11, "sx": 1.0, "col": false, "asp": 2.2 if wide else 1.0}):
			var tone := 0 if int(it.get("c", 0)) == 0 else 1
			match int(it.k):
				InkArt.STROKE:
					at[tone] += _ribbon(it.p, it.w)
				InkArt.FILL:
					if float(it.get("a", 1.0)) > 0.3:
						at[tone] += _closed(it.p)
		_inks[name] = at
	var got: Array = _inks[name]
	return '<g transform="scale(%.4f)"><path d="%s" fill="%s"/><path d="%s" fill="%s"/></g>' % [tall / 200.0, got[0], l.cor, got[1], l.cor2]


static func _closed(p: PackedVector2Array) -> String:
	var out := ""
	for i in p.size():
		out += "%s%.1f %.1f" % ["M" if i == 0 else "L", p[i].x * 100.0, p[i].y * 100.0]
	return out + "Z"


## O traço com pressão vira uma fita: a tinta no pano não tem espessura de caneta.
static func _ribbon(p: PackedVector2Array, w: PackedFloat32Array) -> String:
	var n := p.size()
	if n < 2:
		return ""
	var left := ""
	var right := ""
	for i in n:
		var d := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * maxf(0.011, w[i] * 0.5)
		var a := (p[i] + d) * 100.0
		var b := (p[i] - d) * 100.0
		left += "%s%.1f %.1f" % ["M" if i == 0 else "L", a.x, a.y]
		right = "L%.1f %.1f" % [b.x, b.y] + right
	return left + right + "Z"


static func _flag(l: Dictionary, i: int, code: String, tall: float) -> String:
	if not _flags.has(code):
		var at: int = NationFlagArt._codes.find(code)
		if at < 0:
			_flags[code] = ""
		else:
			var page := NationFlagArt.FLAGS.get_image()
			if page.is_compressed():
				page.decompress()
			var img := page.get_region(Rect2i(104 * (at % 16) + 4, 72 * (at >> 4) + 4, 96, 64))
			img.convert(Image.FORMAT_RGBA8)
			img.resize(384, 256, Image.INTERPOLATE_LANCZOS)
			_flags[code] = "data:image/png;base64," + Marshalls.raw_to_base64(img.save_png_to_buffer())
	if _flags[code] == "":
		return ""
	var h := tall
	var w := h * 1.5
	var pic := '<image x="%.1f" y="%.1f" width="%.1f" height="%.1f" href="%s"/>' % [-w * 0.5, -h * 0.5, w, h, _flags[code]]
	var outline := ""
	var shape := ""
	match String(l.recorte):
		"circulo":
			shape = '<circle r="%.1f"/>' % (h * 0.5)
			outline = '<circle r="%.1f" fill="%s"/>' % [h * (0.5 + float(l.borda) * 0.12), l.cor2]
		"escudo":
			shape = '<path transform="scale(%.4f)" d="%s"/>' % [h / 96.0, SHAPES.escudo[1]]
			outline = '<path transform="scale(%.4f)" d="%s" fill="%s"/>' % [h / 96.0 * (1.0 + float(l.borda) * 0.24), SHAPES.escudo[1], l.cor2]
		"rasgada":
			shape = '<path d="%s"/>' % torn_box(w, h, 5)
			outline = '<path d="%s" fill="%s"/>' % [torn_box(w * (1.0 + float(l.borda) * 0.14), h * (1.0 + float(l.borda) * 0.2), 9), l.cor2]
		_:
			var e := float(l.borda) * h * 0.12
			outline = '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % [-w * 0.5 - e, -h * 0.5 - e, w + e * 2.0, h + e * 2.0, l.cor2]
	if float(l.borda) <= 0.0:
		outline = ""
	if shape != "":
		pic = '<clipPath id="pano%d">%s</clipPath><g clip-path="url(#pano%d)">%s</g>' % [i, shape, i, pic]
	return outline + pic


static func _house(house: Array, tall: float) -> String:
	if house.size() < 4:
		house = ["punho", "octogono", "#1c1d22", "#e8e4da"]
	var key := "|".join(house.map(func(v: Variant) -> String: return str(v)))
	if not _crests.has(key):
		var img := Image.new()
		var style := "octogono" if GymLogo.is_league(house[1]) else String(house[1])
		if house.size() > 4:
			img = LogoArt.image(house[4].d, {"nome": house[4].nome, "sigla": house[4].sigla, "cidade": house[4].cidade, "c1": Color(String(house[2])), "c2": Color(String(house[3]))}, 360)
			if img == null:
				return ""
		elif img.load_svg_from_string(GymLogo.svg(house[0], style, Color(String(house[2])), Color(String(house[3]))), 1.8) != OK:
			return ""
		if _crests.size() > 24:
			_crests.clear()
		_crests[key] = "data:image/png;base64," + Marshalls.raw_to_base64(img.save_png_to_buffer())
	return '<image x="%.1f" y="%.1f" width="%.1f" height="%.1f" xlink:href="%s"/>' % [-tall * 0.5, -tall * 0.5, tall, tall, _crests[key]]


static func _picture(l: Dictionary, tall: float) -> String:
	var got := WorkshopImages.embed(String(l.img), String(l.fundo))
	if got.is_empty():
		return ""
	var w: float = tall * float(got.razao)
	return '<image x="%.1f" y="%.1f" width="%.1f" height="%.1f" href="%s"/>' % [-w * 0.5, -tall * 0.5, w, tall, got.uri]


# --- Faixa, degradê e malha --------------------------------------------------------------------

## Uma ou várias faixas lado a lado, de ponta a ponta da folha.
static func _band(l: Dictionary, i: int, size: Vector2) -> String:
	var n := int(l.quantas)
	var one := float(l.tam) * 100.0
	var step := one * (1.0 + float(l.vao))
	var reach := size.length() * 1.25
	var strips := ""
	for k in n:
		strips += '<path d="%s"/>' % strip(reach, one, (k - (n - 1) * 0.5) * step, String(l.ponta), 31 * i + k)
	var out := ""
	var y := float(l.y) / 100.0 * size.y
	var away := float(l.x) / 100.0 * LEG
	for side: float in {"direita": [-1.0], "esquerda": [1.0]}.get(String(l.perna), [1.0, -1.0]):
		var turn := float(l.giro) * (-1.0 if side < 0.0 and l.perna == "duas" else 1.0)
		var flat := absf(sin(deg_to_rad(turn))) < 0.02
		var clip := "" if flat and l.perna == "duas" else ' clip-path="url(#lado%d%s)"' % [i, "e" if side > 0.0 else "d"]
		if clip != "":
			out += '<clipPath id="lado%d%s"><rect x="%.0f" y="-2" width="%.0f" height="%.0f"/></clipPath>' % [i, "e" if side > 0.0 else "d", LEG if side > 0.0 else 0.0, LEG, size.y + 4.0]
		var body_ := '<g transform="translate(%.1f %.1f) rotate(%.1f)">%s</g>' % [LEG + side * away, y, turn, strips]
		var edge := ""
		if float(l.borda) > 0.0:
			edge = '<g fill="%s" stroke="%s" stroke-width="%.1f">%s</g>' % [l.cor2, l.cor2, float(l.borda) * minf(one, 120.0) * 0.5, body_]
		out += '<g%s opacity="%.3f">%s<g fill="%s">%s</g></g>' % [clip, float(l.alfa), edge, l.cor, body_]
		if flat and l.perna == "duas":
			break
	return out


## Passada de pincel seco: o miolo cheio e, nas bordas, os fios do pincel soltando no sentido da passada.
static func _brush(reach: float, tall: float, at: float, r: RandomNumberGenerator) -> String:
	var out := ""
	var core := tall * 0.3
	var up := ""
	var low := ""
	var n := ceili(reach * 2.0 / 40.0)
	for k in n + 1:
		var x := -reach + k * 40.0
		up += "%s%.1f %.1f" % ["M" if k == 0 else "L", x, at - core + r.randf_range(-1.0, 1.0) * tall * 0.03]
		low = "L%.1f %.1f" % [x, at + core + r.randf_range(-1.0, 1.0) * tall * 0.03] + low
	out = up + low + "Z"
	for k in clampi(roundi(reach / 9.0), 40, 150):
		var side := 1.0 if k % 2 == 0 else -1.0
		var off := pow(r.randf(), 1.4)
		var long := r.randf_range(0.5, 1.9) * (110.0 + tall) * (1.15 - off * 0.7)
		var fat := tall * r.randf_range(0.018, 0.05) * (1.1 - off * 0.5)
		var c := Vector2(r.randf_range(-reach, reach), at + side * (core + off * tall * 0.2))
		out += "M%.1f %.1fQ%.1f %.1f %.1f %.1fQ%.1f %.1f %.1f %.1fZ" % [c.x - long, c.y, c.x, c.y - fat * 2.0, c.x + long, c.y, c.x, c.y + fat * 2.0, c.x - long, c.y]
	return out


## Faixa deitada, de -reach a reach, com a borda escolhida.
static func strip(reach: float, tall: float, at: float, edge: String, seed_value: int) -> String:
	if edge == "reta":
		return "M%.1f %.1fH%.1fV%.1fH%.1fZ" % [-reach, at - tall * 0.5, reach, at + tall * 0.5, -reach]
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	if edge == "pincel":
		return _brush(reach, tall, at, r)
	var step: float = {"dente": clampf(tall * 0.45, 12.0, 60.0), "onda": 9.0, "rasgo": 9.0}[edge]
	var top := ""
	var low := ""
	var n := ceili(reach * 2.0 / step)
	for k in n + 1:
		var x := -reach + k * step
		var a := 0.0
		var b := 0.0
		match edge:
			"dente":
				a = -tall * 0.5 + (step * 0.5 if k % 2 == 0 else -step * 0.5)
				b = tall * 0.5 + (step * 0.5 if k % 2 == 0 else -step * 0.5)
			"onda":
				var wave := sin(x / clampf(tall * 0.9, 30.0, 160.0) * TAU * 0.5) * clampf(tall * 0.22, 5.0, 40.0)
				a = -tall * 0.5 + wave
				b = tall * 0.5 + wave
			"rasgo":
				a = -tall * 0.5 + r.randf_range(-1.0, 1.0) * minf(9.0, tall * 0.16) + 5.0 * sin(x * 0.03 + seed_value)
				b = tall * 0.5 + r.randf_range(-1.0, 1.0) * minf(9.0, tall * 0.16) + 5.0 * sin(x * 0.027 + seed_value * 2.0)
		top += "%s%.1f %.1f" % ["M" if k == 0 else "L", x, at + a]
		low = "L%.1f %.1f" % [x, at + b] + low
	return top + low + "Z"


static func _fade(l: Dictionary, i: int, size: Vector2, top: float) -> String:
	var reach := clampf(float(l.ate) / 100.0, 0.05, 1.0)
	var out := ""
	for side: float in {"direita": [-1.0], "esquerda": [1.0]}.get(String(l.perna), [1.0, -1.0]):
		var a := Vector2.ZERO
		var b := Vector2.ZERO
		match String(l.de):
			"barra":
				a = Vector2(0, size.y)
				b = Vector2(0, lerpf(size.y, top, reach))
			"cos":
				a = Vector2(0, top)
				b = Vector2(0, lerpf(top, size.y, reach))
			"frente":
				a = Vector2(LEG, 0)
				b = Vector2(LEG + side * LEG * reach, 0)
			"tras":
				a = Vector2(LEG + side * LEG, 0)
				b = Vector2(LEG + side * LEG * (1.0 - reach), 0)
			"lado":
				a = Vector2(LEG + side * LEG * 0.5, 0)
				b = Vector2(LEG + side * LEG * 0.5 * (1.0 + reach), 0)
		var id := "grad%d%s" % [i, "e" if side > 0.0 else "d"]
		var x := LEG if side > 0.0 else 0.0
		var spread := ' spreadMethod="reflect"' if l.de == "lado" else ""
		out += '<defs><linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"%s>' % [id, a.x, a.y, b.x, b.y, spread]
		if l.de == "lado":
			# Dos dois lados da costura, e nada além do alcance.
			out = out.trim_suffix('>').trim_suffix(spread)
			var c := LEG + side * LEG * 0.5
			out = out.substr(0, out.rfind("<linearGradient"))
			out += '<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%.1f" y1="0" x2="%.1f" y2="0">' % [id, c - LEG * 0.5 * reach, c + LEG * 0.5 * reach]
			out += '<stop offset="0" stop-color="%s" stop-opacity="0"/><stop offset="0.5" stop-color="%s" stop-opacity="%.3f"/><stop offset="1" stop-color="%s" stop-opacity="0"/></linearGradient></defs>' % [l.cor, l.cor, float(l.alfa), l.cor]
		else:
			out += '<stop offset="0" stop-color="%s" stop-opacity="%.3f"/><stop offset="1" stop-color="%s" stop-opacity="0"/></linearGradient></defs>' % [l.cor, float(l.alfa), l.cor]
		out += '<rect x="%.0f" y="%.1f" width="%.0f" height="%.1f" fill="url(#%s)"/>' % [x, top, LEG, size.y, id]
	return out


static func _mesh(l: Dictionary, i: int, size: Vector2, top: float) -> String:
	var cell := float(l.tam) * 100.0
	var from := lerpf(top, size.y, minf(float(l.de), float(l.ate)) / 100.0)
	var to := lerpf(top, size.y, maxf(float(l.de), float(l.ate)) / 100.0)
	if to - from < 4.0:
		return ""
	var x := 0.0 if l.perna != "esquerda" else LEG
	var w := LEG if l.perna != "duas" else LEG * 2.0
	var mid := size * 0.5
	var reach := size.length() * 0.5 + cell
	var inside := mesh(String(l.malha), cell, reach, l.cor, l.cor2, 100 + i, mid, deg_to_rad(float(l.giro)))
	var out := '<defs><clipPath id="rede%d"><rect x="%.1f" y="%.1f" width="%.1f" height="%.1f"/></clipPath>' % [i, x, from, w, to - from]
	var hide := ""
	var soft := float(l.esfuma) / 100.0
	if soft > 0.01:
		# A malha some aos poucos para o lado do cós (ou da barra, quando começa no cós).
		var up := from > top + 1.0 or to >= size.y - 1.0
		var a := to - (to - from) * (1.0 - soft) if up else from + (to - from) * (1.0 - soft)
		var b := from if up else to
		out += '<linearGradient id="some%d" gradientUnits="userSpaceOnUse" x1="0" y1="%.1f" x2="0" y2="%.1f"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></linearGradient>' % [i, a, b]
		out += '<mask id="veu%d"><rect x="0" y="0" width="%.0f" height="%.0f" fill="url(#some%d)"/></mask>' % [i, size.x, size.y, i]
		hide = ' mask="url(#veu%d)"' % i
	out += "</defs>"
	return out + '<g opacity="%.3f"%s><g clip-path="url(#rede%d)"><g transform="translate(%.1f %.1f) rotate(%.1f)">%s</g></g></g>' % [float(l.alfa), hide, i, mid.x, mid.y, float(l.giro), inside]


## A malha repetida em volta de (0, 0), até `reach` para cada lado. `cell` é o passo dela.
static func mesh(kind: String, cell: float, reach: float, ink: String, ink2: String, seed_value: int, half := Vector2.INF, lean := 0.0) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var spin := Transform2D(lean, Vector2.ZERO)
	# Célula fora da folha não vira texto. Cada uma tem o sorteio dela: cortar uma não muda as outras.
	var seen := func(c: Vector2, more: float) -> bool:
		var at := spin * c
		r.seed = hash(Vector2i(roundi(c.x / cell * 8.0), roundi(c.y / cell * 8.0))) + seed_value
		return absf(at.x) <= half.x + more and absf(at.y) <= half.y + more
	var n := ceili(reach / cell)
	var d := ""
	var line := 0.0
	var second := ""
	match kind:
		"bolinhas":
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var c := Vector2(i + (0.5 if j % 2 else 0.0), j) * cell
					if seen.call(c, cell):
						d += _dot(c, cell * 0.27)
		"listras":
			for i in range(-n, n + 1):
				d += "M%.1f %.1fh%.1fv%.1fh%.1fZ" % [i * cell, -reach, cell * 0.5, reach * 2.0, -cell * 0.5]
		"zigue", "ondas":
			line = cell * 0.34
			for j in range(-n, n + 1):
				for i in range(-n * 2, n * 2 + 1):
					var at := Vector2(i * 0.5, j + (0.25 if i % 2 else -0.25)) * cell
					if i == -n * 2:
						d += "M%.1f %.1f" % [at.x, at.y]
					elif kind == "zigue":
						d += "L%.1f %.1f" % [at.x, at.y]
					else:
						var was := Vector2((i - 1) * 0.5, j + (0.25 if (i - 1) % 2 else -0.25)) * cell
						d += "C%.1f %.1f %.1f %.1f %.1f %.1f" % [was.x + cell * 0.25, was.y, at.x - cell * 0.25, at.y, at.x, at.y]
		"xadrez", "losangos":
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					if kind == "xadrez":
						if posmod(i + j, 2) == 0 and seen.call(Vector2(i, j) * cell, cell * 1.5):
							d += "M%.1f %.1fh%.1fv%.1fh%.1fZ" % [i * cell, j * cell, cell, cell, -cell]
					else:
						var c := Vector2(i + (0.5 if j % 2 else 0.0), j * 0.8) * cell
						if not seen.call(c, cell):
							continue
						d += "M%.1f %.1fl%.1f %.1fl%.1f %.1fl%.1f %.1fZ" % [c.x, c.y - cell * 0.72, cell * 0.44, cell * 0.72, -cell * 0.44, cell * 0.72, -cell * 0.44, -cell * 0.72]
		"triangulos":
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var c := Vector2(i + (0.5 if j % 2 else 0.0), j * 0.88) * cell
					if not seen.call(c, cell):
						continue
					d += "M%.1f %.1fl%.1f %.1fh%.1fZ" % [c.x, c.y, cell * 0.44, cell * 0.78, -cell * 0.88]
		"colmeia":
			line = cell * 0.13
			var a := cell * 0.5
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var c := Vector2(i + (0.5 if j % 2 else 0.0), j * 0.866) * cell
					if not seen.call(c, cell):
						continue
					d += "M%.1f %.1f" % [c.x, c.y - a * 1.155] + "L%.1f %.1fV%.1fL%.1f %.1f" % [c.x + a, c.y - a * 0.577, c.y + a * 0.577, c.x, c.y + a * 1.155]
		"grade":
			# Tiras cheias, todas girando no mesmo sentido: traço cruzado com traço custava dez vezes mais para pintar.
			for i in range(-n * 2, n * 2 + 1):
				for way: float in [1.0, -1.0]:
					var from := Vector2(i * cell - reach * way, -reach)
					var to := Vector2(i * cell + reach * way, reach)
					var side := (to - from).normalized().orthogonal() * cell * 0.065
					d += "M%.1f %.1fL%.1f %.1fL%.1f %.1fL%.1f %.1fZ" % [from.x + side.x, from.y + side.y, to.x + side.x, to.y + side.y, to.x - side.x, to.y - side.y, from.x - side.x, from.y - side.y]
		"tijolos":
			line = cell * 0.1
			for j in range(-n * 2, n * 2 + 1):
				d += "M%.1f %.1fH%.1f" % [-reach, j * cell * 0.5, reach]
				for i in range(-n, n + 1):
					d += "M%.1f %.1fv%.1f" % [(i + (0.5 if j % 2 else 0.0)) * cell, j * cell * 0.5, cell * 0.5]
		"escamas":
			line = cell * 0.13
			for j in range(-n * 2, n * 2 + 1):
				for i in range(-n, n + 1):
					var c := Vector2(i + (0.5 if j % 2 else 0.0), j * 0.5) * cell
					d += "M%.1f %.1fA%.1f %.1f 0 0 0 %.1f %.1f" % [c.x - cell * 0.5, c.y, cell * 0.5, cell * 0.55, c.x + cell * 0.5, c.y]
		"carbono":
			# Sarja de dois por dois: cada fio passa por cima de dois e por baixo de dois, um passo adiante por coluna.
			var c := cell * 0.5
			for i in range(-n * 2, n * 2 + 1):
				for k in range(-n / 2 - 1, n / 2 + 2):
					var at := (k * 4 - posmod(i, 4)) * c
					d += "M%.1f %.1fh%.1fv%.1fh%.1fZ" % [i * c + c * 0.05, at + c * 0.06, c * 0.9, c * 1.88, -c * 0.9]
					second += "M%.1f %.1fh%.1fv%.1fh%.1fZ" % [at + c * 2.06, i * c + c * 0.05, c * 1.88, c * 0.9, -c * 1.88]
		"estrelas", "raios", "cruzes":
			var shape: PackedVector2Array = _corners({"estrelas": "estrela", "raios": "raio", "cruzes": "mais"}[kind])
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var c := Vector2(i + (0.5 if j % 2 else 0.0), j) * cell
					if not seen.call(c, cell):
						continue
					for k in shape.size():
						d += "%s%.1f %.1f" % ["M" if k == 0 else "L", c.x + shape[k].x * cell * 0.0058, c.y + shape[k].y * cell * 0.0058]
					d += "Z"
		"onca":
			return _jaguar(cell, ink, ink2, half, spin) if half.is_finite() else _jaguar(cell, ink, ink2, Vector2.ONE * reach, spin)
		"tigre":
			for j in range(-n * 2, n * 2 + 1):
				for side: float in [-1.0, 1.0]:
					var y := (j + (0.5 if side > 0.0 else 0.0) + r.randf_range(-0.14, 0.14)) * cell * 0.62
					for lane in range(-2, 3):
						var x := lane * cell * 4.4 + side * cell * 1.1
						var long := cell * r.randf_range(1.5, 2.3)
						var bend := cell * r.randf_range(0.1, 0.5)
						var fat := cell * r.randf_range(0.13, 0.24)
						var tip := Vector2(x + side * long, y - bend)
						var tail := Vector2(x - side * long, y + bend * 1.5)
						var up := [Vector2(x + side * long * 0.4, y - bend * 0.4 - fat), Vector2(x - side * long * 0.2, y + bend * 0.5 - fat)]
						var low := [Vector2(x - side * long * 0.2, y + bend * 0.5 + fat), Vector2(x + side * long * 0.4, y - bend * 0.4 + fat * 1.3)]
						# As listras dos dois lados giram no mesmo sentido: onde se cruzam, a tinta soma em vez de furar.
						var way: Array = [tip, up[0], up[1], tail, low[0], low[1], tip] if side > 0.0 else [tip, low[1], low[0], tail, up[1], up[0], tip]
						d += "M%.1f %.1fC%.1f %.1f %.1f %.1f %.1f %.1fC%.1f %.1f %.1f %.1f %.1f %.1fZ" % [way[0].x, way[0].y, way[1].x, way[1].y, way[2].x, way[2].y, way[3].x, way[3].y, way[4].x, way[4].y, way[5].x, way[5].y, way[6].x, way[6].y]
		"manchas":
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var c := Vector2(i, j) * cell
					if not seen.call(c, cell * 1.6):
						continue
					c += Vector2(r.randf_range(-0.4, 0.4), r.randf_range(-0.4, 0.4)) * cell
					if r.randf() < 0.62:
						d += _blob(c, cell * r.randf_range(0.34, 0.62), 9, 0.55, r, Vector2(r.randf_range(0.95, 1.6), r.randf_range(0.6, 1.0)))
					if r.randf() < 0.5:
						second += _blob(c + Vector2(0.45, 0.4) * cell, cell * r.randf_range(0.22, 0.46), 8, 0.55, r, Vector2(r.randf_range(0.9, 1.5), r.randf_range(0.6, 1.0)))
		"tinta":
			for k in mini(900, n * n * 7):
				var c := Vector2(r.randf_range(-reach, reach), r.randf_range(-reach, reach))
				var fat := cell * (0.05 + 0.5 * pow(r.randf(), 3.0))
				if fat > cell * 0.2:
					d += splash(r.randi(), fat, c)
				elif k % 3 == 0:
					second += _dot(c, fat * 0.7)
				else:
					d += _dot(c, fat * 0.7)
		"rachado":
			# Os lados de uma colmeia com cada canto fora do lugar: as placas fecham sem linha cruzando linha.
			line = cell * 0.07
			var a := cell * 0.5
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var c := Vector2(i + (0.5 if j % 2 else 0.0), j * 0.866) * cell
					if not seen.call(c, cell * 1.5):
						continue
					var ring := [Vector2(c.x, c.y - a * 1.155), Vector2(c.x + a, c.y - a * 0.577), Vector2(c.x + a, c.y + a * 0.577), Vector2(c.x, c.y + a * 1.155)]
					var last := Vector2.ZERO
					for k in 4:
						var off := RandomNumberGenerator.new()
						off.seed = hash(Vector2i(roundi(ring[k].x / cell * 20.0), roundi(ring[k].y / cell * 20.0))) + seed_value
						var to: Vector2 = ring[k] + Vector2(off.randf_range(-0.34, 0.34), off.randf_range(-0.34, 0.34)) * cell
						if k == 0:
							d += "M%.1f %.1f" % [to.x, to.y]
						else:
							var m := (last + to) * 0.5 + (to - last).orthogonal() * off.randf_range(-0.16, 0.16)
							d += "L%.1f %.1fL%.1f %.1f" % [m.x, m.y, to.x, to.y]
						last = to
	var out := ""
	if second != "":
		out += '<g fill="%s">%s</g>' % [ink2, _batches(second)]
	if line > 0.0:
		return out + '<g fill="none" stroke="%s" stroke-width="%.2f" stroke-linejoin="round" stroke-linecap="round">%s</g>' % [ink, line, _batches(d)]
	return out + '<g fill="%s">%s</g>' % [ink, _batches(d)]


## Um traçado com centenas de pedaços custa muito mais para pintar do que os mesmos pedaços em punhados.
static func _batches(d: String) -> String:
	var bits := d.split("M", false)
	var out := ""
	for i in range(0, bits.size(), BATCH):
		out += '<path d="M%s"/>' % "M".join(bits.slice(i, i + BATCH))
	return out


## Pele de onça: um bloco de cinco por seis pintas, desenhado uma vez e repetido.
static func _jaguar(cell: float, ink: String, ink2: String, half: Vector2, spin: Transform2D) -> String:
	if _spots.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 9127
		var d := ""
		var second := ""
		for j in 6:
			for i in 5:
				var c := Vector2(i + (0.5 if j % 2 else 0.0) + r.randf_range(-0.16, 0.16), j * 0.86 + r.randf_range(-0.14, 0.14)) * 100.0
				var big := r.randf_range(30.0, 40.0)
				second += _blob(c, big * 0.95, 7, 0.16, r)
				var turn := r.randf() * TAU
				var parts := r.randi_range(3, 4)
				for part in parts:
					d += _arc_blob(c, big, turn + part * TAU / parts + r.randf_range(-0.12, 0.12), TAU / parts * r.randf_range(0.66, 0.86), r.randf_range(17.0, 24.0))
				if r.randf() < 0.55:
					d += _blob(c + Vector2(50.0, 42.0), r.randf_range(6.0, 10.0), 5, 0.2, r)
		_spots = [d, second]
	var k := cell / 100.0
	var step := Vector2(5.0, 5.16) * cell
	var far := half.length() + step.length()
	var out := ""
	for j in range(-ceili(far / step.y), ceili(far / step.y) + 1):
		for i in range(-ceili(far / step.x), ceili(far / step.x) + 1):
			var at := Vector2(i, j) * step
			var seen := spin * (at + step * 0.5)
			if absf(seen.x) <= half.x + step.length() * 0.6 and absf(seen.y) <= half.y + step.length() * 0.6:
				out += '<g transform="translate(%.1f %.1f) scale(%.4f)"><path d="%s" fill="%s"/><path d="%s" fill="%s"/></g>' % [at.x, at.y, k, _spots[1], ink2, _spots[0], ink]
	return out


static func _dot(c: Vector2, radius: float) -> String:
	return "M%.1f %.1fa%.1f %.1f 0 1 0 %.1f 0a%.1f %.1f 0 1 0 %.1f 0Z" % [c.x - radius, c.y, radius, radius, radius * 2.0, radius, radius, -radius * 2.0]


## Os cantos de uma forma só de retas, na caixa de 100.
static func _corners(key: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at := Vector2.ZERO
	var rx := RegEx.create_from_string("([MLHV])([^MLHVZ]+)")
	for m in rx.search_all(String(SHAPES[key][1])):
		var nums := m.get_string(2).strip_edges().split(" ", false)
		match m.get_string(1):
			"H":
				at.x = float(nums[0])
			"V":
				at.y = float(nums[0])
			_:
				at = Vector2(float(nums[0]), float(nums[1]))
		out.append(at)
	return out


## Mancha de contorno macio.
static func _blob(c: Vector2, radius: float, sides: int, rough: float, r: RandomNumberGenerator, stretch := Vector2.ONE) -> String:
	var p := PackedVector2Array()
	var turn := r.randf() * TAU
	for k in sides:
		var a := turn + TAU * k / sides
		p.append(c + Vector2(cos(a), sin(a)) * stretch * radius * (1.0 + r.randf_range(-rough, rough)))
	return _soft(p)


static func _soft(p: PackedVector2Array) -> String:
	var n := p.size()
	var start := (p[0] + p[n - 1]) * 0.5
	var out := "M%.1f %.1f" % [start.x, start.y]
	for k in n:
		var to := (p[k] + p[(k + 1) % n]) * 0.5
		out += "Q%.1f %.1f %.1f %.1f" % [p[k].x, p[k].y, to.x, to.y]
	return out + "Z"


## Pedaço grosso de anel: o contorno quebrado da pinta de onça.
static func _arc_blob(c: Vector2, radius: float, at: float, span: float, fat: float) -> String:
	var p := PackedVector2Array()
	for k in 5:
		var a := at - span * 0.5 + span * k / 4.0
		p.append(c + Vector2(cos(a), sin(a)) * (radius + fat * 0.5 * sin(PI * (0.15 + 0.7 * k / 4.0))))
	for k in range(4, -1, -1):
		var a := at - span * 0.5 + span * k / 4.0
		p.append(c + Vector2(cos(a), sin(a)) * (radius - fat * 0.5 * sin(PI * (0.15 + 0.7 * k / 4.0))))
	return _soft(p)


## Respingo de tinta: o miolo com pontas e gotas soltas em volta.
static func splash(seed_value: int, radius: float, c := Vector2.ZERO) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var p := PackedVector2Array()
	var sides := 22
	for k in sides:
		var a := TAU * k / sides
		var far := 0.52 + (r.randf_range(0.2, 0.44) if k % 2 == 0 and r.randf() < 0.7 else r.randf_range(-0.08, 0.06))
		p.append(c + Vector2(cos(a), sin(a)) * radius * far)
	var out := _soft(p)
	for k in 7:
		var a := r.randf() * TAU
		out += _dot(c + Vector2(cos(a), sin(a)) * radius * r.randf_range(0.8, 1.0), radius * r.randf_range(0.03, 0.09))
	return out


static func torn_box(w: float, h: float, seed_value: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var p := PackedVector2Array()
	var n := 16
	for k in n:
		p.append(Vector2(-w * 0.5 + w * k / n, -h * 0.5 + r.randf_range(0.0, h * 0.05)))
	for k in n:
		p.append(Vector2(w * 0.5 - r.randf_range(0.0, h * 0.12), -h * 0.5 + h * k / n))
	for k in n:
		p.append(Vector2(w * 0.5 - w * k / n, h * 0.5 - r.randf_range(0.0, h * 0.05)))
	for k in n:
		p.append(Vector2(-w * 0.5 + r.randf_range(0.0, h * 0.05), h * 0.5 - h * k / n))
	var out := ""
	for i in p.size():
		out += "%s%.1f %.1f" % ["M" if i == 0 else "L", p[i].x, p[i].y]
	return out + "Z"
