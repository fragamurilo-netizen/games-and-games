class_name OrgEmblems
extends RefCounted
## Emblemas das organizações e campeonatos (1.54), no jeito das marcas de liga de verdade: letras
## fortes (a sigla desenhada com o contorno da Saira, dentro do próprio SVG), cores chapadas, filete
## de contorno, cortes e um símbolo simples. Nada de mascote ou brilho de desenho animado. Tudo
## inventado: nenhuma marca real além do UFC licenciado (que não passa por aqui).
##
## - Imperium FC (Europa): escudo azul com filete dourado, coroa chapada e "IFC".
## - Condor FC (América do Sul): condor geométrico de asas abertas sobre a placa inclinada "CFC".
## - Frontier FC (América do Norte): placa inclinada azul, estrela vermelha e "FFC" com o risco.
## - Savanna FC (África): o sol de raios nascendo atrás da placa "SFC", com a acácia.
## - Lotus FC (Ásia): círculo carmim, a flor de lótus em pétalas chapadas e "LFC" espaçado.
## - Southern Cross FC (Oceania): "SXFC" no meio das quatro estrelas do Cruzeiro do Sul.
## - Contender Series: placa preta com a estrela e "CONTENDER / SERIES".
## - Liga Global de Combate (o topo sem o nome do UFC): octógono preto, "LGC" e o meridiano.
##
## As promoções nacionais e as séries regionais têm marca própria em PromoMarks (ver
## Promotions.series_mark). A organização do presidente usa a marca de liga (`mark_texture`): a
## sigla na forma escolhida (octógono, escudo, faixa, círculo, losango, hexágono) e um detalhe.
##
## `draw` mantém a assinatura antiga (centro, raio, cores, `mono`): o emblema ocupa 2,4 raios de
## largura e 2 de altura. `mono` pinta numa cor só, guardando o desenho pela claridade (a lona e a
## marca d'água da transmissão).

const KEYS := ["UEFA", "CONMEBOL", "CONCACAF", "CAF", "AFC", "OFC", "dwcs", "lgc"]
## Letra de cada casa (peso, largura, espaçamento, inclinação) sobre a Saira.
const TYPE := {
	"UEFA": [720.0, 125.0, 3, 0.0],
	"CONMEBOL": [900.0, 82.0, 0, 0.2],
	"CONCACAF": [860.0, 112.0, 1, 0.0],
	"CAF": [760.0, 100.0, 2, 0.0],
	"AFC": [520.0, 100.0, 5, 0.0],
	"OFC": [800.0, 92.0, 1, 0.1],
	"dwcs": [900.0, 118.0, 1, 0.12],
	"lgc": [900.0, 100.0, 2, 0.14],
}
## A palavra da marca, sem o "FC".
const WORD := {"UEFA": "IMPERIUM", "CONMEBOL": "CONDOR", "CONCACAF": "FRONTIER", "CAF": "SAVANNA", "AFC": "LOTUS",
	"OFC": "SOUTHERN CROSS", "dwcs": "CONTENDER", "lgc": "LIGA GLOBAL"}

## As formas da marca de liga (séries regionais e organização do presidente).
const MARK_FRAMES := ["octogono", "escudo", "faixa", "circulo", "losango", "hexagono"]
## O detalhe da marca das séries regionais pelo pedaço do nome.
const SERIES_ACCENT := {"fight night": "lua", "arena": "arco", "desafio": "riscos", "combat": "riscos", "cage": "grade", "gala": "estrela",
	"ring": "sol", "league": "estrela", "series": "riscos", "fight": "riscos"}

const SAIRA := "res://assets/fonts/Saira-Variable.ttf"
const INK := "#0D0E12"

static var _fonts := {}
static var _cache := {}
static var _glyphs := {}
static var _mark_fonts := {}


static func has(key: String) -> bool:
	return KEYS.has(key)


static func word(key: String) -> String:
	return "PROSPECT" if key == "dwcs" and MirrorWorld.active() else String(WORD.get(key, ""))


## A letra da casa (a Saira com o peso e a largura de cada marca).
static func font(key: String) -> Font:
	if not TYPE.has(key):
		return null
	if not _fonts.has(key):
		var t: Array = TYPE[key]
		# Carregada na hora: a BrandLogo puxa o UIKit (e os autoloads), e este arquivo é lido também
		# pela geração do mundo (GymLogo) nas sondas sem tela.
		var f: FontVariation = load("res://scripts/ui/brand/brand_logo.gd").font(float(t[0]), float(t[1]), int(t[2]))
		if float(t[3]) != 0.0:
			f.variation_transform = Transform2D(Vector2(1, 0), Vector2(float(t[3]), 1), Vector2.ZERO)
		_fonts[key] = f
	return _fonts[key]


## Desenha o emblema de `key` com centro `c` e raio `r` (a altura é 2r; a largura, até 2,4r).
static func draw(ci: CanvasItem, key: String, c: Vector2, r: float, c1: Color, c2: Color, mono: Color = Color(0, 0, 0, 0)) -> void:
	if not has(key) or r < 1.0:
		return
	var m := mono.a > 0.0
	var px := _px_for(ci, r * 2.0)
	var tex := texture(key, px, Color(c1, 1.0), Color(c2, 1.0), m)
	if tex == null:
		return
	var tint := mono if m else Color(1, 1, 1, minf(c1.a, c2.a))
	ci.draw_texture_rect(tex, Rect2(c - Vector2(r * 1.2, r), Vector2(r * 2.4, r * 2.0)), false, tint)


## Altura da textura para desenhar `h` unidades na tela (com a escala da tela e uma folga).
static func _px_for(ci: CanvasItem, h: float) -> int:
	var k := 2.0
	if ci != null and ci.is_inside_tree():
		# Uma foto em SubViewport independente já está em pixels da textura.
		var view := ci.get_viewport()
		var scale_x := 1.0 if view is SubViewport and not view.get_parent() is SubViewportContainer else view.get_screen_transform().get_scale().x
		k = clampf(scale_x * ci.get_global_transform_with_canvas().get_scale().y, 1.0, 3.0) * 1.25
	return clampi(int(ceil(h * k / 32.0)) * 32, 32, 640)


## O emblema rasterizado com `px` de altura (a largura é 1,2 vez). `mono`: branco, com o alfa
## guardando o desenho pela claridade.
static func texture(key: String, px: int, c1: Color, c2: Color, mono: bool = false) -> Texture2D:
	if key == "dwcs" and MirrorWorld.active():
		return PromoMarks.texture({"s":"PROSPECT","sub":"VANTA SERIES","f":"placa","m":"estrela",
			"c1":"#07172F","c2":"#53EBCA","c3":"#FFFFFF","ink":"#FFFFFF"}, px, mono)
	return _tex("%s|%d|%s|%s|%s" % [key, px, c1.to_html(false), c2.to_html(false), mono], func() -> String: return svg(key, c1, c2), px, mono)


## Marca de liga: a sigla `letters` na forma `frame`, com o detalhe `accent` ("" = estrela).
static func mark_texture(letters: String, frame: String, c1: Color, c2: Color, px: int, mono: bool = false, accent: String = "") -> Texture2D:
	var k := "M|%s|%s|%s|%d|%s|%s|%s" % [letters, frame, accent, px, c1.to_html(false), c2.to_html(false), mono]
	return _tex(k, func() -> String: return mark_svg(letters, frame, c1, c2, accent), px, mono)


## Marca de uma série regional (identidade de Promotions.identity com a chave "reg").
static func series_texture(ident: Dictionary, px: int) -> Texture2D:
	var name := String(ident.get("name", ""))
	# A marca própria da promoção (PromoMarks); a ficha vem de Promotions.series_mark.
	var mk: Dictionary = ident.get("mark", {})
	if mk.is_empty() and name != "":
		mk = Promotions.series_mark(name)
	if not mk.is_empty():
		return PromoMarks.texture(mk, px)
	return mark_texture(String(ident.get("logo", "")), series_frame(ident), ident.get("c1", Color("#2D6CDF")), ident.get("c2", Color("#101216")), px, false, series_accent(name))


static func series_frame(ident: Dictionary) -> String:
	match String(ident.get("shape", "")):
		"escudo":
			return "escudo"
		"losango":
			return "losango"
		"hexagono":
			return "hexagono"
		"estrela":
			return "faixa"
		"circulo":
			return "circulo"
	return "octogono"


static func series_accent(series: String) -> String:
	var n := series.to_lower()
	for k: String in SERIES_ACCENT:
		if n.contains(k):
			return String(SERIES_ACCENT[k])
	return String(["estrela", "riscos", "sol", "arco"][absi(series.hash()) % 4])


## A marca gravada na placa do cinturão de campeão (branca, para o ouro tingir): a LGC quando o
## topo não usa o nome do UFC, a liga do presidente na organização inventada; null no UFC.
static func belt_logo(w: GameWorld) -> Texture2D:
	if w == null:
		return null
	if MirrorWorld.is_mirror(w) and (not w.is_president() or w.plays_ufc()):
		return MirrorMarks.texture("ufc","branco")
	if w.is_president():
		var t := w.user_team()
		if t == null or w.plays_ufc():
			return null
		if not t.logo_art.is_empty():
			return LogoArt.of_team(t, 320, 2, true, false)
		return mark_texture(t.short.to_upper(), GymLogo.style_of(t), t.color1, t.color2, 160, true)
	if Promotions.licensed():
		return null
	var o: Dictionary = Promotions.ORGS["lgc"]
	return texture("lgc", 160, Color(String(o["c1"])), Color(String(o["c2"])), true)


static func _tex(cache_key: String, make: Callable, px: int, mono: bool) -> Texture2D:
	if _cache.has(cache_key):
		return _cache[cache_key]
	if _cache.size() > 160:
		_cache.clear()
	var img := Image.new()
	var tex: Texture2D = null
	if img.load_svg_from_string(String(make.call()), float(px) / 200.0) == OK:
		img.convert(Image.FORMAT_RGBA8)
		if mono:
			for y in img.get_height():
				for x in img.get_width():
					var p := img.get_pixel(x, y)
					if p.a > 0.0:
						img.set_pixel(x, y, Color(1, 1, 1, p.a * (0.10 + 0.90 * smoothstep(0.025, 0.78, p.get_luminance()))))
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_cache[cache_key] = tex
	return tex


# --- Letras em SVG ---------------------------------------------------------------------------

## A Saira com peso e largura (o contorno das letras sai daqui).
static func _mark_font(weight: float, width: float) -> FontVariation:
	var k := "%d|%d" % [int(weight), int(width)]
	if not _mark_fonts.has(k):
		var f := FontVariation.new()
		f.base_font = load(SAIRA)
		f.variation_opentype = {"weight": weight, "width": width}
		_mark_fonts[k] = f
	return _mark_fonts[k]


## Contorno de um caractere (tamanho 100, y para baixo, linha de base em 0): [contornos, avanço].
## Cada contorno é uma lista de [ponto, tipo] (1 = na curva, 0 = controle quadrático, 2 = cúbico).
static func _glyph(ch: String, weight: float, width: float) -> Array:
	var k := "%s|%d|%d" % [ch, int(weight), int(width)]
	if _glyphs.has(k):
		return _glyphs[k]
	var ts := TextServerManager.get_primary_interface()
	var rid: RID = _mark_font(weight, width).get_rids()[0]
	var g := ts.font_get_glyph_index(rid, 100, ch.unicode_at(0), 0)
	var adv := ts.font_get_glyph_advance(rid, 100, g).x
	var out: Array = []
	var d: Dictionary = ts.font_get_glyph_contours(rid, 100, g)
	if not d.is_empty():
		var pts: PackedVector3Array = d["points"]
		var start := 0
		for end: int in d["contours"]:
			var c: Array = []
			for i in range(start, end + 1):
				c.append([Vector2(pts[i].x, pts[i].y), int(pts[i].z) & 3])
			out.append(c)
			start = end + 1
	_glyphs[k] = [out, adv]
	return _glyphs[k]


## Um contorno de fonte (pontos já transformados) em comandos de caminho SVG.
static func _contour_d(c: Array) -> String:
	var n := c.size()
	if n < 2:
		return ""
	# Começa num ponto da curva (ou no meio de dois controles quadráticos).
	var first := -1
	for i in n:
		if int(c[i][1]) == 1:
			first = i
			break
	var start: Vector2
	var order: Array = []
	if first < 0:
		start = ((c[0][0] as Vector2) + (c[n - 1][0] as Vector2)) * 0.5
		order = c.duplicate()
	else:
		start = c[first][0]
		for i in range(1, n + 1):
			order.append(c[(first + i) % n])
	var d := "M %.2f %.2f" % [start.x, start.y]
	var ctrl: Array = []
	for it: Array in order:
		var p: Vector2 = it[0]
		var tag := int(it[1])
		if tag == 1:
			if ctrl.size() == 1:
				d += " Q %.2f %.2f %.2f %.2f" % [ctrl[0].x, ctrl[0].y, p.x, p.y]
			elif ctrl.size() == 2:
				d += " C %.2f %.2f %.2f %.2f %.2f %.2f" % [ctrl[0].x, ctrl[0].y, ctrl[1].x, ctrl[1].y, p.x, p.y]
			else:
				d += " L %.2f %.2f" % [p.x, p.y]
			ctrl.clear()
		elif tag == 0:
			if ctrl.size() == 1:
				var mid := ((ctrl[0] as Vector2) + p) * 0.5
				d += " Q %.2f %.2f %.2f %.2f" % [ctrl[0].x, ctrl[0].y, mid.x, mid.y]
				ctrl.clear()
			ctrl.append(p)
		else:
			ctrl.append(p)
	if ctrl.size() == 1:
		d += " Q %.2f %.2f %.2f %.2f" % [ctrl[0].x, ctrl[0].y, start.x, start.y]
	elif ctrl.size() == 2:
		d += " C %.2f %.2f %.2f %.2f %.2f %.2f" % [ctrl[0].x, ctrl[0].y, ctrl[1].x, ctrl[1].y, start.x, start.y]
	return d + " Z"


## A sigla `text` em caminho SVG, encaixada (sem distorcer) na caixa `box` e centrada nela.
## `spec`: [peso, largura, inclinação, espaço entre letras em fração da altura].
## Com `stroke`, desenha antes o contorno grosso (o filete das letras de marca).
static func _letters(text: String, spec: Array, box: Rect2, fill: String, stroke: String = "", sw: float = 0.0) -> String:
	if text == "":
		return ""
	var weight := float(spec[0])
	var width := float(spec[1])
	var skew := float(spec[2]) if spec.size() > 2 else 0.0
	var track := float(spec[3]) if spec.size() > 3 else 0.0
	var contours: Array = []
	var x := 0.0
	for i in text.length():
		var ch := text.substr(i, 1)
		var g := _glyph(ch, weight, width)
		for cont: Array in g[0]:
			var moved: Array = []
			for it: Array in cont:
				var p: Vector2 = it[0]
				moved.append([Vector2(p.x + x - skew * p.y, p.y), it[1]])
			contours.append(moved)
		x += float(g[1]) + track * 70.0
	if contours.is_empty():
		return ""
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for cont: Array in contours:
		for it: Array in cont:
			lo = Vector2(minf(lo.x, it[0].x), minf(lo.y, it[0].y))
			hi = Vector2(maxf(hi.x, it[0].x), maxf(hi.y, it[0].y))
	var sz := hi - lo
	var k := minf(box.size.x / maxf(1.0, sz.x), box.size.y / maxf(1.0, sz.y))
	var off := box.position + (box.size - sz * k) * 0.5
	var d := ""
	for cont: Array in contours:
		var tc: Array = []
		for it: Array in cont:
			tc.append([off + ((it[0] as Vector2) - lo) * k, it[1]])
		d += _contour_d(tc) + " "
	var s := ""
	if stroke != "" and sw > 0.0:
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>' % [d, stroke, stroke, sw]
	# A sigla tem um filete de sombra e duas faces. As linhas de apoio e
	# as inscrições pequenas ficam em tinta sólida para preservar os vãos.
	if sz.y * k >= 24.0:
		s += '<path transform="translate(0 3)" d="%s" fill="#05070B" fill-opacity=".59"/>' % d
	s += '<path d="%s" fill="%s"/>' % [d, fill]
	if sz.y * k >= 24.0:
		if Color(fill).get_luminance() >= 0.10:
			s += '<path d="%s" fill="url(#metal)"/>' % d
	return s


# --- Formas ----------------------------------------------------------------------------------

static func _h(c: Color) -> String:
	return "#" + c.to_html(false)


## Reflexos vetoriais compartilhados. As cores de fundo, texto e moldura
## continuam vindo da identidade de cada competição, inclusive as editadas.
const FINISH := """<defs>
<linearGradient id="metal" x1="0" y1="0" x2=".15" y2="1">
<stop offset="0" stop-color="#FFFFFF" stop-opacity=".68"/>
<stop offset=".46" stop-color="#FFFFFF" stop-opacity=".09"/>
<stop offset=".48" stop-color="#180E05" stop-opacity=".24"/>
<stop offset=".92" stop-color="#FFFFFF" stop-opacity=".18"/>
<stop offset="1" stop-color="#11131A" stop-opacity=".26"/>
</linearGradient>
<linearGradient id="enamel" x1=".18" y1="0" x2=".84" y2="1">
<stop offset="0" stop-color="#FFFFFF" stop-opacity=".19"/>
<stop offset=".39" stop-color="#E2F2FF" stop-opacity=".02"/>
<stop offset=".4" stop-color="#020613" stop-opacity=".17"/>
<stop offset=".63" stop-color="#090612" stop-opacity=".06"/>
<stop offset="1" stop-color="#02030B" stop-opacity=".47"/>
</linearGradient></defs>"""


static func _open() -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="200" viewBox="0 0 240 200">' + FINISH


static func _poly(pts: PackedVector2Array) -> String:
	var d := ""
	for i in pts.size():
		d += ("M" if i == 0 else " L") + " %.1f %.1f" % [pts[i].x, pts[i].y]
	return d + " Z"


static func _ngon(c: Vector2, r: float, n: int, rot: float = 0.0, sx: float = 1.0) -> String:
	var pts := PackedVector2Array()
	for i in n:
		var a := rot + TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * sx, sin(a)) * r)
	return _poly(pts)


static func _oct(c: Vector2, r: float, sx: float = 1.0) -> String:
	return _ngon(c, r, 8, PI / 8.0, sx)


static func _circle(c: Vector2, r: float) -> String:
	return "M %.1f %.1f A %.1f %.1f 0 1 0 %.1f %.1f A %.1f %.1f 0 1 0 %.1f %.1f Z" % [c.x - r, c.y, r, r, c.x + r, c.y, r, r, c.x - r, c.y]


static func _star_pts(c: Vector2, ro: float, ri: float, n: int = 5, rot: float = -PI * 0.5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := rot + PI * float(i) / float(n)
		pts.append(c + Vector2(cos(a), sin(a)) * (ro if i % 2 == 0 else ri))
	return pts


static func _star(c: Vector2, ro: float, col: String, n: int = 5, ri_k: float = 0.4) -> String:
	return '<path d="%s" fill="%s"/>' % [_poly(_star_pts(c, ro, ro * ri_k, n)), col]


## Paralelogramo inclinado (a "faixa" das marcas de esporte), de `x0` a `x1`, `y0` a `y1`.
static func _slant(x0: float, y0: float, x1: float, y1: float, lean: float) -> String:
	return _poly(PackedVector2Array([Vector2(x0 + lean, y0), Vector2(x1 + lean, y0), Vector2(x1 - lean, y1), Vector2(x0 - lean, y1)]))


## Forma cheia com filete: o contorno `d_out` na cor do filete e `d_in` (por dentro) no campo.
static func _keyed(d_out: String, d_in: String, key: String, field: String) -> String:
	var s := '<path d="%s" fill="%s" stroke="#080A10" stroke-width="2.2" stroke-linejoin="round"/>' % [d_out, key]
	s += '<path d="%s" fill="url(#metal)"/>' % d_out
	s += '<path d="%s" fill="%s" stroke="#000000" stroke-opacity=".44" stroke-width="2.4"/>' % [d_in, field]
	return s + '<path d="%s" fill="url(#enamel)"/>' % d_in


static func _shield(x0: float, y0: float, x1: float, y1: float) -> String:
	var cx := (x0 + x1) * 0.5
	var w := x1 - x0
	var mid := y0 + (y1 - y0) * 0.45
	return "M %.1f %.1f L %.1f %.1f L %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f Z" % [
		x0, y0, x1, y0, x1, mid, x1, mid + (y1 - mid) * 0.62, cx + w * 0.26, y1 - (y1 - mid) * 0.12, cx, y1,
		cx - w * 0.26, y1 - (y1 - mid) * 0.12, x0, mid + (y1 - mid) * 0.62, x0, mid]


# --- Os emblemas -----------------------------------------------------------------------------

static func svg(key: String, c1: Color, c2: Color) -> String:
	var body := ""
	match key:
		"UEFA":
			body = _imperium(c1, c2)
		"CONMEBOL":
			body = _condor(c1, c2)
		"CONCACAF":
			body = _frontier(c1, c2)
		"CAF":
			body = _savanna(c1, c2)
		"AFC":
			body = _lotus(c1, c2)
		"OFC":
			body = _cross(c1, c2)
		"dwcs":
			body = _contender(c1, c2)
		"lgc":
			body = _lgc(c1, c2)
	return _open() + body + "</svg>"


static func _imperium(c1: Color, c2: Color) -> String:
	var gold := _h(c2)
	var navy := _h(c1)
	var s := _keyed(_shield(42, 6, 198, 196), _shield(50, 13, 190, 186), gold, navy)
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [_shield(57, 20, 183, 177), gold]
	# As três lâminas externas lembram as ombreiras do elmo imperial.
	for side in 2:
		var mirror := ' transform="translate(240 0) scale(-1 1)"' if side else ''
		s += '<g%s>' % mirror
		var crest := "M38 42L7 34L17 63L38 71ZM38 77L11 67L22 95L39 102ZM39 108L20 99L34 125L45 132Z"
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="3"/>' % [crest,gold,INK]
		s += '<path d="%s" fill="url(#metal)"/>' % crest
		s += '<path d="M38 64L11 38L38 49ZM38 96L16 72L38 83ZM40 119L25 104L39 113Z" fill="%s"/></g>' % navy
	# Coroa chapada de três pontas, com a faixa vazada.
	s += '<path d="M 94 52 L 90 28 L 104 38 L 120 22 L 136 38 L 150 28 L 146 52 Z" fill="%s"/>' % gold
	s += '<path d="M 96 45 L 144 45" stroke="%s" stroke-width="2.4"/>' % navy
	for x: float in [107.0, 120.0, 133.0]:
		s += '<circle cx="%.1f" cy="49" r="1.6" fill="%s"/>' % [x, navy]
	for side: int in [-1, 1]:
		for row in 3:
			s += '<path d="M%d %d l%d 7 v6 l%d -7 Z" fill="%s"/>' % [120 + side * 56, 31 + row * 9, -side * 17, side * 17, gold]
	s += _letters("IFC", [888.0, 104.0, 0.0, 0.06], Rect2(63, 63, 114, 59), gold, INK, 3.6)
	s += '<path d="M95 29L104 38L120 22L136 38L145 29L136 43H104Z" fill="url(#metal)"/>'
	# Filete com o losango no meio e o "rabo" do escudo.
	s += '<path d="M 76 140 L 110 140 M 130 140 L 164 140" stroke="%s" stroke-width="2.6"/>' % gold
	s += '<path d="M 120 133 L 127 140 L 120 147 L 113 140 Z" fill="%s"/>' % gold
	s += '<path d="M 104 156 L 120 168 L 136 156" fill="none" stroke="%s" stroke-width="2.6" stroke-linejoin="miter"/>' % gold
	return s


static func _condor(c1: Color, c2: Color) -> String:
	var green := _h(c1)
	var yellow := _h(c2)
	var bird := "#111214"
	var s := ""
	# Sol dos Andes e as cristas nevadas por trás das penas.
	s += '<circle cx="120" cy="66" r="57" fill="%s" stroke="%s" stroke-width="4"/>' % [green, yellow]
	s += '<circle cx="120" cy="66" r="48" fill="%s"/>' % yellow
	s += '<path d="M61 62L87 29L107 63L129 62L151 24L184 62V92H61Z" fill="%s"/>' % green
	s += '<path d="M80 46L87 29L99 49L88 42L87 47ZM138 46L151 24L169 46L153 38L151 44Z" fill="#F4F2EC"/>'
	# O condor geométrico: asas com as primárias abertas, faixa branca, gola e a cabeça.
	var wing := PackedVector2Array([Vector2(114, 82), Vector2(96, 60), Vector2(70, 46), Vector2(36, 38), Vector2(8, 42), Vector2(30, 48),
		Vector2(14, 54), Vector2(38, 56), Vector2(24, 63), Vector2(48, 63), Vector2(40, 70), Vector2(66, 69), Vector2(62, 76), Vector2(88, 74)])
	var bar := PackedVector2Array([Vector2(98, 66), Vector2(72, 54), Vector2(42, 50), Vector2(68, 60), Vector2(94, 72)])
	for sd: float in [1.0, -1.0]:
		var wp := PackedVector2Array()
		for p in wing:
			wp.append(Vector2(120.0 + (p.x - 120.0) * sd, p.y))
		var bp := PackedVector2Array()
		for p in bar:
			bp.append(Vector2(120.0 + (p.x - 120.0) * sd, p.y))
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/><path d="%s" fill="#F4F2EC"/>' % [_poly(wp), bird, yellow, _poly(bp)]
	s += '<path d="M 108 58 L 132 58 L 128 96 L 112 96 Z" fill="%s"/>' % bird
	s += '<path d="M 104 58 L 112 50 L 128 50 L 136 58 L 128 64 L 112 64 Z" fill="#F4F2EC"/>'
	s += '<path d="M 112 50 L 114 34 L 124 30 L 130 38 L 128 50 Z" fill="%s"/>' % bird
	s += '<path d="M124 33L138 39L136 45L133 42L126 43Z" fill="%s"/><circle cx="121" cy="36" r="1.8" fill="#FFF"/>' % bird
	s += '<path d="M51 85L78 76L106 88ZM189 85L162 76L134 88Z" fill="%s"/>' % yellow
	# A placa inclinada com filete amarelo e os riscos de velocidade.
	s += _keyed(_slant(26, 92, 222, 182, 14), _slant(32, 98, 216, 176, 13), yellow, green)
	s += '<path d="M37 137L53 108H64ZM28 169L49 140L42 169ZM211 105L198 134L197 105ZM205 140L192 167H181Z" fill="%s"/>' % yellow
	s += _letters("CFC", [900.0, 92.0, 0.22, 0.02], Rect2(46, 106, 148, 60), yellow, INK, 7.0)
	return s


static func _frontier(c1: Color, c2: Color) -> String:
	var navy := _h(c1)
	var red := _h(c2)
	# Silhueta escalonada das montanhas do oeste.
	var s := '<path d="M76 50L111 18L126 33L152 8L206 50Z" fill="%s" stroke="#FFFFFF" stroke-width="4"/>' % navy
	s += '<path d="M91 45L111 18L124 34L113 30L110 37L105 33ZM133 38L152 8L184 35L158 26L159 34L151 27Z" fill="#FFFFFF"/>'
	s += _keyed(_slant(29, 49, 222, 169, 14), _slant(35, 55, 216, 163, 13), "#FFFFFF", navy)
	# A estrela vermelha com filete branco, saindo pelo canto.
	s += '<path d="%s" fill="#FFFFFF"/>' % _poly(_star_pts(Vector2(54, 58), 50.0, 21.0))
	s += '<path d="%s" fill="%s"/>' % [_poly(_star_pts(Vector2(54, 58), 42.0, 17.0)), red]
	s += '<path d="M38 96L70 85L76 97L34 113ZM32 123L74 107L70 125L28 141ZM28 151L68 135L64 155H28Z" fill="%s"/>' % red
	s += _star(Vector2(54, 58), 21.0, "#FFFFFF", 5, 0.41)
	s += _letters("FFC", [900.0, 98.0, 0.18, 0.03], Rect2(78, 69, 131, 65), "#FFFFFF")
	s += '<path d="M78 140H202L198 154H74Z" fill="%s"/>' % red
	for x in [78,120,162]:
		s += _star(Vector2(x,183), 10.0, "#FFFFFF")
	return s


static func _savanna(c1: Color, c2: Color) -> String:
	var orange := _h(c1)
	var green := _h(c2)
	var cream := "#F6E7C8"
	var s := ""
	# O sol de raios cortado pela placa.
	var rays := ""
	for k in 11:
		var a := PI + PI * (float(k) + 0.5) / 11.0
		var b0 := a - 0.07
		var b1 := a + 0.07
		rays += "M %.1f %.1f L %.1f %.1f L %.1f %.1f Z " % [120.0 + cos(b0) * 62.0, 104.0 + sin(b0) * 62.0, 120.0 + cos(a) * 96.0, 104.0 + sin(a) * 96.0, 120.0 + cos(b1) * 62.0, 104.0 + sin(b1) * 62.0]
	s += '<path d="%s" fill="%s"/>' % [rays, orange]
	s += '<path d="M 64 104 A 56 56 0 0 1 176 104 Z" fill="%s"/>' % orange
	# Estratos do pôr do sol. A copa da acácia avança sobre o horizonte.
	s += '<path d="M69 85H171M64 95H176" stroke="%s" stroke-width="4"/>' % cream
	s += '<path d="M28 103L70 81L83 85L100 72L129 91L181 92L217 103Z" fill="%s"/>' % green
	s += '<path d="M133 104L144 81L130 70L133 68L148 76L154 67H159L152 79L151 88L161 104Z" fill="%s"/>' % green
	s += '<path d="M106 67Q114 58 124 59Q128 52 143 53Q157 46 167 56Q178 54 188 65L166 67Q150 74 128 68L118 72Z" fill="%s" stroke="%s" stroke-width="2"/>' % [green,orange]
	s += '<path d="M85 51Q94 47 99 55Q103 49 111 50Q102 53 99 61Q95 54 85 51Z" fill="%s"/>' % green
	# A placa com os cantos cortados.
	var plate := _poly(PackedVector2Array([Vector2(22, 104), Vector2(218, 104), Vector2(232, 118), Vector2(232, 172), Vector2(218, 186), Vector2(22, 186), Vector2(8, 172), Vector2(8, 118)]))
	var inner := _poly(PackedVector2Array([Vector2(25, 110), Vector2(215, 110), Vector2(226, 121), Vector2(226, 169), Vector2(215, 180), Vector2(25, 180), Vector2(14, 169), Vector2(14, 121)]))
	s += _keyed(plate, inner, orange, green)
	s += '<path d="M20 120L42 145L20 170L30 145ZM220 120L198 145L220 170L210 145Z" fill="%s"/>' % orange
	s += _letters("SFC", [900.0, 108.0, 0.08, 0.06], Rect2(44, 118, 152, 54), cream)
	return s


static func _lotus(c1: Color, c2: Color) -> String:
	var red := _h(c1)
	var gold := _h(c2)
	var c := Vector2(120, 100)
	var s := _keyed(_circle(c, 98.0), _circle(c, 91.0), gold, red)
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [_circle(c, 84.0), gold]
	# A lótus em pétalas chapadas, com o vão na cor do fundo entre elas.
	var base := Vector2(120, 94)
	for pk: Array in [[-1.58, 60.0, 11.0], [1.58, 60.0, 11.0], [-1.15, 68.0, 15.0], [1.15, 68.0, 15.0], [-0.55, 65.0, 18.0], [0.55, 65.0, 18.0], [0.0, 70.0, 19.0]]:
		var ang := -PI * 0.5 + float(pk[0])
		var dv := Vector2(cos(ang), sin(ang))
		var n := Vector2(-dv.y, dv.x)
		var ln := float(pk[1])
		var wd := float(pk[2])
		var tip := base + dv * ln
		var a1 := base + dv * ln * 0.35 + n * wd
		var a2 := base + dv * ln * 0.8 + n * wd * 0.55
		var b2 := base + dv * ln * 0.8 - n * wd * 0.55
		var b1 := base + dv * ln * 0.35 - n * wd
		var d := "M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f Z" % [base.x, base.y, a1.x, a1.y, a2.x, a2.y, tip.x, tip.y, b2.x, b2.y, b1.x, b1.y, base.x, base.y]
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/>' % [d, gold, red]
		s += '<path d="M120 94Q%.1f %.1f %.1f %.1fQ%.1f %.1f 120 94" fill="url(#metal)"/>' % [a1.x,a1.y,tip.x,tip.y,b2.x,b2.y]
	s += '<path d="M120 91Q108 69 120 44Q132 69 120 91Z" fill="%s"/>' % red
	s += '<path d="M53 105H187M89 162H151" stroke="%s" stroke-width="2.6"/>' % gold
	s += _letters("LFC", [850.0, 99.0, 0.0, 0.24], Rect2(61, 111, 118, 45), gold)
	s += _star(Vector2(120, 163), 11.0, gold, 4)
	return s


static func _cross(c1: Color, c2: Color) -> String:
	var teal := _h(c1)
	var cream := _h(c2)
	var c := Vector2(120, 100)
	var s := _keyed(_circle(c, 98.0), _circle(c, 91.0), cream, teal)
	# O Cruzeiro do Sul em volta da sigla: as quatro estrelas e a pequena.
	for st: Array in [[Vector2(120, 26), 13.0], [Vector2(120, 172), 14.0], [Vector2(46, 92), 11.0], [Vector2(194, 80), 10.0], [Vector2(170, 140), 6.0]]:
		s += _star(st[0], st[1], cream, 7, 0.45)
	s += '<path d="M42 79 Q119 5 198 69 M46 121 Q100 196 191 124" stroke="%s" stroke-width="3" fill="none"/>' % cream
	s += '<path d="M64 73Q96 71 129 45Q118 61 112 59Q148 52 177 66Q153 65 150 73Q110 64 64 73ZM56 116Q93 135 128 120Q150 111 179 119Q156 120 140 128Q89 150 56 116Z" fill="%s"/>' % cream
	s += _letters("SXFC", [900.0, 84.0, 0.12, 0.02], Rect2(58, 73, 124, 44), cream, INK, 2.2)
	s += '<path d="M92 139Q115 143 138 134T169 132" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % cream
	return s


static func _contender(c1: Color, c2: Color) -> String:
	var gold := _h(c1)
	var black := _h(c2)
	var plate := "M120 3L217 31L230 124L206 165L120 198L34 165L10 124L23 31Z"
	var inner := "M120 10L211 36L223 123L201 159L120 191L39 159L17 123L29 36Z"
	var s := _keyed(plate, inner, gold, black)
	for side: int in [-1, 1]:
		for line in 3:
			var y := 41 + line * 13
			var x := 120 + (38 - line * 3) * side
			s += '<path d="M%d %d h%d l%d 7 h%d Z" fill="%s"/>' % [x, y, side * (42 - 7 * line), -side * 8, -side * (37 - 7 * line), gold]
	s += _star(Vector2(120, 56), 35.0, gold, 5, 0.42)
	s += _star(Vector2(120, 56), 17.0, black, 5, 0.42)
	s += _keyed("M12 88H237L225 140H2Z","M16 92H231L221 136H8Z",black,gold)
	s += _letters("CONTENDER", [900.0, 82.0, 0.12, 0.02], Rect2(19, 96, 201, 36), black)
	s += _letters("SERIES", [800.0, 118.0, 0.12, 0.4], Rect2(78, 147, 84, 18), gold)
	s += '<path d="M42 155H70M166 155H198M96 171L120 181L144 171" fill="none" stroke="%s" stroke-width="3.5"/>' % gold
	return s


static func _lgc(c1: Color, c2: Color) -> String:
	var red := _h(c1)
	var black := _h(c2)
	var c := Vector2(120, 100)
	var s := _keyed(_oct(c, 99.0, 1.18), _oct(c, 92.0, 1.18), red, black)
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [_oct(c, 85.0, 1.18), red]
	# Duas metades do globo divididas pela faixa da sigla. O vermelho
	# continua visível nos emblemas pequenos, mesmo sem o filete interno.
	s += '<path d="M56 70Q120 -13 184 70ZM62 138Q120 211 178 138Z" fill="%s"/>' % red
	s += '<path d="M56 70Q120 -13 184 70ZM62 138Q120 211 178 138Z" fill="url(#metal)" opacity=".28"/>'
	s += '<path d="M120 29V74M86 73Q99 34 120 29Q141 34 154 73M63 49Q120 68 177 49M92 135L109 170M148 135L131 170" fill="none" stroke="%s" stroke-width="4.5"/>' % black
	s += '<path d="M33 69H209L202 83H24ZM37 117H214L203 133H30Z" fill="%s"/>' % black
	s += _letters("LGC", [900.0, 102.0, 0.19, 0.06], Rect2(33, 71, 174, 58), "#FFFFFF", INK, 4.0)
	s += _star(Vector2(120, 150), 15.0, black)
	s += _star(Vector2(120, 150), 9.0, "#FFFFFF")
	return s


# --- Marca de liga (séries regionais e organização do presidente) ----------------------------

## A sigla `letters` na forma `frame` com as cores da casa e o detalhe `accent`.
static func mark_svg(letters: String, frame: String, c1: Color, c2: Color, accent: String = "") -> String:
	var field := _h(c1)
	var trim: Color = c2 if UIColors.contrast(c2, c1) >= 1.6 else (Color("#F1F0EC") if c1.get_luminance() < 0.55 else Color("#111111"))
	var key := _h(trim)
	var ink := trim if UIColors.contrast(trim, c1) >= 2.6 else (Color("#FFFFFF") if c1.get_luminance() < 0.55 else Color("#111111"))
	var txt := _h(ink)
	var t := letters.to_upper().substr(0, 4)
	var s := _open()
	var box := Rect2(58, 70, 124, 56)
	var cc := Vector2(120, 140)
	var decoration := "estrela"
	match frame:
		"sprint":
			s += _keyed("M5 39H237L198 161H1L22 119H9L31 76H18L42 53Z", "M40 46H226L192 154H20L39 111H26L49 69H34L58 46Z", key, field)
			s += '<path d="M200 158L228 84L216 158ZM221 158L235 110V158Z" fill="%s"/>' % key
			box = Rect2(62, 63, 125, 57)
			cc = Vector2(114, 135)
			decoration = "riscos"
		"podio":
			s += _keyed("M8 50H45V30H84V10H156V30H195V50H232V143L120 187L8 143Z", "M16 58H53V38H92V18H148V38H187V58H224V137L120 178L16 137Z", key, field)
			s += '<path d="M36 135L120 152L204 135L120 167Z" fill="%s"/>' % key
			box = Rect2(43, 70, 154, 58)
		"ponte":
			s += _keyed("M9 175V65L120 10L231 65V175H187C183 119 57 119 53 175Z", "M16 168V69L120 18L224 69V168H193C178 112 62 112 47 168Z", key, field)
			box = Rect2(43, 69, 154, 49)
			decoration = "arco"
		"falco":
			s += _keyed("M4 20L120 48L236 20L214 53H233L214 79H227L199 129L120 187L41 129L13 79H26L7 53H26Z", "M21 32L120 56L219 32L199 60H218L199 86H214L193 124L120 178L47 124L26 86H41L22 60H41Z", key, field)
			box = Rect2(53, 72, 134, 47)
			decoration = "grade"
		"sol":
			s += _keyed("M13 134A107 107 0 0 1 227 134ZM24 143H216L201 159H39ZM54 168H186L161 183H79Z", "M22 126A98 98 0 0 1 218 126Z", key, field)
			box = Rect2(52, 74, 136, 43)
			decoration = "sol"
		"anel":
			s += _keyed("M8 100A112 78 0 1 1 232 100A112 78 0 1 1 8 100Z", "M15 100A105 71 0 1 1 225 100A105 71 0 1 1 15 100Z", key, field)
			s += '<path d="M1 142Q57 185 237 99Q73 198 1 142Z" fill="%s"/>' % key
			box = Rect2(44, 67, 152, 54)
			decoration = "lua"
		"escudo":
			s += _keyed(_shield(46, 8, 194, 194), _shield(54, 15, 186, 184), key, field)
			box = Rect2(66, 56, 108, 54)
			cc = Vector2(120, 132)
		"faixa":
			s += _keyed(_slant(24, 44, 216, 158, 16), _slant(31, 51, 209, 151, 15), key, field)
			box = Rect2(50, 66, 140, 52)
			cc = Vector2(120, 135)
		"circulo":
			s += _keyed(_circle(Vector2(120, 100), 98.0), _circle(Vector2(120, 100), 91.0), key, field)
			s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [_circle(Vector2(120, 100), 84.0), key]
			box = Rect2(58, 72, 124, 52)
			cc = Vector2(120, 146)
		"losango":
			s += _keyed(_poly(PackedVector2Array([Vector2(120, 2), Vector2(238, 100), Vector2(120, 198), Vector2(2, 100)])),
				_poly(PackedVector2Array([Vector2(120, 12), Vector2(226, 100), Vector2(120, 188), Vector2(14, 100)])), key, field)
			box = Rect2(62, 76, 116, 46)
			cc = Vector2(120, 146)
		"hexagono":
			s += _keyed(_ngon(Vector2(120, 100), 99.0, 6, 0.0, 1.18), _ngon(Vector2(120, 100), 91.0, 6, 0.0, 1.18), key, field)
			box = Rect2(50, 72, 140, 54)
			cc = Vector2(120, 148)
		_:
			s += _keyed(_oct(Vector2(120, 100), 99.0, 1.18), _oct(Vector2(120, 100), 92.0, 1.18), key, field)
			s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [_oct(Vector2(120, 100), 85.0, 1.18), key]
			box = Rect2(52, 70, 136, 56)
			cc = Vector2(120, 148)
	if t.length() >= 4:
		box = box.grow_individual(8, 2, 8, 2)
	var acc := accent if accent != "" else decoration
	# Na faixa não cabe nada em cima das letras: o detalhe vai embaixo.
	if frame == "faixa" and not acc in ["riscos", "grade"]:
		acc = "riscos"
	s += _accent(acc, cc, key, box)
	s += _letters(t, [900.0, 104.0, 0.16, 0.03], box, txt)
	return s + "</svg>"


## O detalhe da marca: em cima das letras (lua, arco, estrela, sol) ou embaixo (riscos, grade).
static func _accent(kind: String, low: Vector2, key: String, box: Rect2) -> String:
	var top := Vector2(120, box.position.y - 16.0)
	match kind:
		"lua":
			return '<path d="M %.1f %.1f A 12 12 0 1 0 %.1f %.1f A 9 9 0 1 1 %.1f %.1f Z" fill="%s"/>' % [top.x + 2.0, top.y - 11.0, top.x + 2.0, top.y + 11.0, top.x + 2.0, top.y - 11.0, key]
		"arco":
			return '<path d="M %.1f %.1f Q %.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="4" stroke-linecap="round"/>' % [box.position.x + 10.0, box.position.y - 6.0, 120.0, box.position.y - 30.0, box.end.x - 10.0, box.position.y - 6.0, key]
		"sol":
			var rays := ""
			for k in 7:
				var a := PI + PI * (float(k) + 0.5) / 7.0
				rays += "M %.1f %.1f L %.1f %.1f " % [top.x + cos(a) * 9.0, top.y + 6.0 + sin(a) * 9.0, top.x + cos(a) * 17.0, top.y + 6.0 + sin(a) * 17.0]
			return '<path d="M %.1f %.1f A 7 7 0 0 1 %.1f %.1f Z" fill="%s"/><path d="%s" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % [top.x - 7.0, top.y + 6.0, top.x + 7.0, top.y + 6.0, key, rays, key]
		"riscos":
			return '<path d="%s" fill="%s"/>' % [_slant(low.x - 44.0, low.y - 8.0, low.x + 44.0, low.y - 1.0, 2), key] + '<path d="%s" fill="%s"/>' % [_slant(low.x - 26.0, low.y + 3.0, low.x + 26.0, low.y + 8.0, 1.5), key]
		"grade":
			return '<path d="%s" fill="none" stroke="%s" stroke-width="3"/>' % [_oct(low, 11.0, 1.2), key] + '<path d="M %.1f %.1f L %.1f %.1f M %.1f %.1f L %.1f %.1f" stroke="%s" stroke-width="2.4"/>' % [low.x - 40.0, low.y, low.x - 20.0, low.y, low.x + 20.0, low.y, low.x + 40.0, low.y, key]
	return _star(top, 11.0, key)
