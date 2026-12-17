class_name PromoMarks
extends RefCounted
## Marcas das promoções do mundo (1.54): as 39 promoções nacionais (Amazônia Fight, Kingdom Cage,
## Bars FC...) e as séries regionais de nome genérico ("Curitiba Fight Night", "Arena Recife").
## Cada uma no jeito das marcas de liga de verdade: a sigla ou a palavra desenhada com o contorno
## da Saira, cores chapadas, filete, um símbolo simples que combina com o nome e, nos selos
## redondos, o nome e a sede escritos em volta. Tudo inventado.
##
## A ficha de cada promoção nacional fica em mma.json › promo_marks (ver Promotions.series_mark):
## s (sigla ou palavra), sub (linha menor), f (forma), m (símbolo), c1 (campo), c2 (filete e
## símbolo), c3 (destaque), ink (letras), mc (cor do símbolo na palavra solta: "c1" ou "c3"),
## r1/r2 (texto em volta do selo redondo, em cima e embaixo).
##
## Formas: placa (inclinada, com o símbolo por cima), escudo, circulo (selo com o nome em volta),
## octogono, hexagono, losango e palavra (a palavra solta com contorno escuro, sem moldura).

const INK := "#0D0E12"
const FORMS := ["placa", "escudo", "circulo", "octogono", "hexagono", "losango", "palavra"]
const MOTIFS := ["folhas", "chapeu", "predios", "cuia", "chevron", "malha", "cacto", "estrela", "coroa", "colmeia", "trevo", "asa",
	"raio", "grade", "garras", "montanhas", "bigorna", "hexagono", "torres", "sol_disco", "brilho", "luz", "muralha", "pagode",
	"piramide", "bussola", "pinheiros", "arvore", "shanyrak", "chifres", "sabres", "zigue", "planalto", "inti", "delta", "machado",
	"falcao", "tigre", "boleadeira", "lua", "arena", "cinturao", "louros"]


## A marca rasterizada com `px` de altura (a largura é 1,2 vez), em cache.
static func texture(m: Dictionary, px: int, mono: bool = false) -> Texture2D:
	var k := "P|%d|%d|%s" % [m.hash(), px, mono]
	return OrgEmblems._tex(k, func() -> String: return svg(m, px <= 80), px, mono)


static func _h(c: Color) -> String:
	return "#" + c.to_html(false)


static func _col(m: Dictionary, k: String, fallback: String) -> Color:
	return Color(String(m.get(k, fallback)))


## O SVG da marca (240 x 200).
static func svg(m: Dictionary, compact: bool = false) -> String:
	var c1 := _col(m, "c1", "#2D6CDF")
	var c2 := _col(m, "c2", "#F1F0EC")
	var c3 := _col(m, "c3", String(m.get("c2", "#F1F0EC")))
	var trim: Color = c2 if UIColors.contrast(c2, c1) >= 1.6 else (Color("#F1F0EC") if c1.get_luminance() < 0.55 else Color("#111111"))
	var ink_c: Color
	if m.has("ink"):
		ink_c = _col(m, "ink", "#FFFFFF")
	else:
		ink_c = trim if UIColors.contrast(trim, c1) >= 2.6 else (Color.WHITE if c1.get_luminance() < 0.55 else Color("#111111"))
	var p := {"field": _h(c1), "key": _h(trim), "ink": _h(ink_c), "acc": _h(c3), "deep": _h(c1.darkened(0.28)),
		"s": String(m.get("s", "")).to_upper(), "sub": String(m.get("sub", "")).to_upper(), "m": String(m.get("m", "")),
		"r1": String(m.get("r1", "")).to_upper(), "r2": String(m.get("r2", "")).to_upper(),
		"mc": _h(c3) if String(m.get("mc", "c1")) == "c3" else _h(c1)}
	var body := ""
	var shape := String(m.get("f", "octogono"))
	if shape != "palavra" and UIColors.contrast(ink_c, c1.darkened(0.16)) < 3.1:
		var bright := UIColors.contrast(Color.WHITE, c1.darkened(0.16)) > UIColors.contrast(Color(INK), c1.darkened(0.16))
		p["ink"] = "#FFFFFF" if bright else INK
	if compact:
		# No calendário e nas listas, a sigla e o símbolo ocupam o lugar
		# das inscrições de cidade e ano, ilegíveis em poucos pixels.
		p["sub"] = ""
		p["r1"] = ""
		p["r2"] = ""
	match shape:
		"placa":
			body = _placa(p)
		"escudo":
			body = _escudo(p)
		"circulo":
			body = _circulo(p)
		"hexagono":
			body = _hexagono(p)
		"losango":
			body = _losango(p)
		"palavra":
			body = _palavra(p)
		_:
			body = _octogono(p)
	return OrgEmblems._open() + body + "</svg>"


# --- Letras ----------------------------------------------------------------------------------

## Peso, largura, inclinação e espaço da sigla pelo tamanho da palavra (as longas mais estreitas).
static func _word_spec(t: String, lean: float) -> Array:
	var n := t.length()
	var width := 112.0 if n <= 3 else (104.0 if n == 4 else (94.0 if n <= 6 else 82.0))
	return [900.0, width, lean, 0.03]


static func _sub_spec(t: String, lean: float) -> Array:
	return [720.0, 116.0, lean, 0.34 if t.length() <= 8 else 0.16]


## Largura e altura que `text` ocupa quando encaixado em `box` (para pôr os filetes do lado).
static func _fit_size(text: String, spec: Array, box: Rect2) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var x := 0.0
	var skew := float(spec[2])
	for i in text.length():
		var g := OrgEmblems._glyph(text.substr(i, 1), float(spec[0]), float(spec[1]))
		for cont: Array in g[0]:
			for it: Array in cont:
				var q: Vector2 = it[0]
				var v := Vector2(q.x + x - skew * q.y, q.y)
				lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
				hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
		x += float(g[1]) + float(spec[3]) * 70.0
	if lo.x == INF:
		return Vector2.ZERO
	var sz := hi - lo
	var k := minf(box.size.x / maxf(1.0, sz.x), box.size.y / maxf(1.0, sz.y))
	return sz * k


## A linha menor (sub) centrada em `cy`, com os dois filetes inclinados do lado quando `bars`.
static func _sub_line(t: String, cx: float, cy: float, h: float, maxw: float, col: String, lean: float, bars: bool) -> String:
	if t == "":
		return ""
	var spec := _sub_spec(t, lean)
	var box := Rect2(cx - maxw * 0.5, cy - h * 0.5, maxw, h)
	var s := OrgEmblems._letters(t, spec, box, col)
	if bars:
		var w := _fit_size(t, spec, box).x
		var x0 := cx - w * 0.5 - 7.0
		var x1 := cx + w * 0.5 + 7.0
		var bl := clampf(maxw * 0.5 - w * 0.5 + 8.0, 10.0, 30.0)
		s += '<path d="%s" fill="%s"/>' % [OrgEmblems._slant(x0 - bl, cy - 1.6, x0, cy + 1.6, 1.0), col]
		s += '<path d="%s" fill="%s"/>' % [OrgEmblems._slant(x1, cy - 1.6, x1 + bl, cy + 1.6, 1.0), col]
	return s


## Texto em volta do selo redondo: em cima lendo da esquerda para a direita por fora, embaixo
## lendo da esquerda para a direita por dentro. `mid` é o raio do meio da faixa, `cap` a altura.
static func _ring_text(text: String, c: Vector2, mid: float, cap: float, top: bool, col: String, max_span: float = 2.6) -> String:
	if text == "":
		return ""
	var weight := 760.0
	var width := 108.0
	var track := 12.0
	var glyphs: Array = []
	var total := 0.0
	for i in text.length():
		var g := OrgEmblems._glyph(text.substr(i, 1), weight, width)
		glyphs.append([g, total])
		total += float(g[1]) + track
	total -= track
	var k := cap / 70.0
	var span := total * k / mid
	if span > max_span:
		k *= max_span / span
		span = max_span
	var base := mid - cap * 0.5 if top else mid + cap * 0.5
	var d := ""
	for it: Array in glyphs:
		var g: Array = it[0]
		var x0 := float(it[1])
		for cont: Array in g[0]:
			var tc: Array = []
			for pt: Array in cont:
				var q: Vector2 = pt[0]
				var ang := -span * 0.5 + (x0 + q.x) * k / mid
				var pos: Vector2
				if top:
					pos = c + Vector2(sin(ang), -cos(ang)) * (base - q.y * k)
				else:
					pos = c + Vector2(sin(ang), cos(ang)) * (base + q.y * k)
				tc.append([pos, pt[1]])
			d += OrgEmblems._contour_d(tc) + " "
	return '<path d="%s" fill="%s"/>' % [d, col]


# --- Formas ----------------------------------------------------------------------------------

## Símbolo encaixado em `box` (o desenho é feito numa caixa de 100 x 100).
static func _place(content: String, box: Rect2) -> String:
	var k := minf(box.size.x, box.size.y) / 100.0
	var off := box.position + (box.size - Vector2(100, 100) * k) * 0.5
	return '<g transform="translate(%.2f %.2f) scale(%.4f)">%s</g>' % [off.x, off.y, k, content]


## Símbolo solto (fora da moldura) com um contorno escuro em volta, para ler em qualquer fundo.
static func _haloed(name: String, box: Rect2, a: String, b: String, c: String) -> String:
	var halo := '<g stroke="%s" stroke-width="7" stroke-linejoin="round" stroke-linecap="round">%s</g>' % [INK, _motif(name, INK, INK, INK)]
	return _place(halo, box) + _place(_motif(name, a, b, c), box)


## Silhuetas que ligam o símbolo solto à placa. O recorte acompanha a
## marca da promoção e continua legível quando a inscrição menor some.
static func _crest(p: Dictionary) -> String:
	var a := String(p["key"])
	var b := String(p["field"])
	var c := String(p["acc"])
	var d := ""
	match String(p["m"]):
		"folhas", "arvore":
			d = "M101 82Q47 70 29 21Q79 26 101 82ZM139 82Q193 70 211 21Q161 26 139 82Z"
		"colmeia":
			var cells := ""
			for side in [-1,1]:
				for i in 2:
					var pt := Vector2(120 + side*(42+i*32),48+i*11)
					cells += '<path d="%s" fill="%s" stroke="%s" stroke-width="4"/>' % [OrgEmblems._ngon(pt,19,6,PI*0.5),b,a]
			return cells
		"torres", "pagode":
			d = "M32 79V63H43V46H52V62H58V34L66 18L74 34V62H79V47H85V79ZM208 79V63H197V46H188V62H182V34L174 18L166 34V62H161V47H155V79Z"
		"garras":
			return '<path d="M59 74Q66 19 120 13Q174 19 181 74Z" fill="%s" stroke="%s" stroke-width="5"/>' % [b,a]
		"falcao":
			d = "M104 77L82 44L15 19L35 42L75 57L27 45L44 59L81 74L41 62L52 78ZM136 77L158 44L225 19L205 42L165 57L213 45L196 59L159 74L199 62L188 78Z"
		"montanhas":
			d = "M25 82L59 33L73 48L90 26L109 77ZM131 77L154 31L166 48L187 24L214 81Z"
		"sol_disco":
			d = "M36 61L90 40L84 55ZM149 31L204 17L153 45ZM55 34L83 32L80 40ZM160 52L188 47L161 60Z"
		"raio", "delta":
			d = "M38 36L79 41L72 51L95 62L55 59L64 52ZM140 49L181 32L173 44L204 42L157 63L166 50Z"
		"malha":
			d = "M60 74V31L84 17V67ZM180 74V31L156 17V67Z"
	if d.is_empty():
		return ""
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/><path d="%s" fill="url(#metal)"/>' % [d,c if c != b else a,INK,d]


static func _placa(p: Dictionary) -> String:
	var s := _crest(p)
	if String(p["m"]) != "":
		s += _haloed(p["m"], Rect2(78, 2, 84, 68), p["key"], p["field"], p["acc"])
	s += OrgEmblems._keyed(OrgEmblems._slant(16, 72, 224, 172, 14), OrgEmblems._slant(23, 79, 217, 165, 13), p["key"], p["field"])
	var t: String = p["s"]
	var sub: String = p["sub"]
	var box := Rect2(40, 86, 160, 50) if sub != "" else Rect2(38, 92, 164, 60)
	s += '<path d="M37 83 H87 L75 88 H36 Z M203 161 H156 L169 155 H205 Z" fill="%s"/>' % p["key"]
	s += OrgEmblems._letters(t, _word_spec(t, 0.18), box, p["ink"])
	s += _sub_line(sub, 120, 150, 12, 116, p["key"], 0.18, true)
	return s


static func _escudo(p: Dictionary) -> String:
	var s := OrgEmblems._keyed(OrgEmblems._shield(48, 4, 192, 196), OrgEmblems._shield(55, 11, 185, 186), p["key"], p["field"])
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.5"/>' % [OrgEmblems._shield(61, 17, 179, 177), p["key"]]
	if String(p["m"]) != "":
		s += _place(_motif(p["m"], p["key"], p["field"], p["acc"]), Rect2(88, 24, 64, 52))
	var t: String = p["s"]
	# Faixa dobrada sobre as laterais do escudo.
	s += '<path d="M46 132L12 148L21 126L9 105L46 99ZM194 129L228 140L220 119L232 99L194 94Z" fill="%s" stroke="%s" stroke-width="3"/>' % [p["key"],INK]
	s += OrgEmblems._keyed("M28 77L212 70V128L28 136Z","M33 82L207 75V123L33 131Z",p["key"],p["deep"])
	s += OrgEmblems._letters(t, _word_spec(t, 0.05), Rect2(40, 83, 160, 39), p["ink"])
	s += _sub_line(p["sub"], 120, 139, 10, 84, p["key"], 0.0, false)
	s += '<path d="M 120 151 L 126 157 L 120 163 L 114 157 Z" fill="%s"/>' % p["acc"]
	s += '<path d="M 96 157 L 108 157 M 132 157 L 144 157" stroke="%s" stroke-width="2"/>' % p["key"]
	return s


static func _circulo(p: Dictionary) -> String:
	var c := Vector2(120, 100)
	var s := OrgEmblems._keyed(OrgEmblems._circle(c, 98.5), OrgEmblems._circle(c, 94.0), p["key"], p["deep"])
	var ring := String(p["r1"]) != ""
	if ring:
		s += _ring_text(p["r1"], c, 82.5, 13.0, true, p["key"])
		s += _ring_text(p["r2"], c, 82.5, 11.0, false, p["key"], 1.7)
		for sd: float in [-1.0, 1.0]:
			s += OrgEmblems._star(c + Vector2(82.5 * sd, 0), 6.0, p["acc"])
		s += OrgEmblems._keyed(OrgEmblems._circle(c, 70.0), OrgEmblems._circle(c, 66.0), p["key"], p["field"])
		if String(p["m"]) != "":
			s += _place(_motif(p["m"], p["key"], p["field"], p["acc"]), Rect2(96, 38, 48, 38))
		var t: String = p["s"]
		var sub: String = p["sub"]
		if sub == "" or String(p["r1"]).contains(sub):
			s += OrgEmblems._letters(t, _word_spec(t, 0.08), Rect2(64, 79, 112, 42), p["ink"])
			s += '<path d="M76 128Q120 154 164 128L145 144L120 151L95 144Z" fill="%s"/>' % p["key"]
			s += OrgEmblems._star(Vector2(120,137),10.0,p["acc"])
		else:
			s += OrgEmblems._letters(t, _word_spec(t, 0.08), Rect2(72, 80, 96, 36), p["ink"])
			s += _sub_line(sub, 120, 128, 8, 64, p["key"], 0.08, false)
		return s
	s += '<path d="%s" fill="%s"/>' % [OrgEmblems._circle(c, 92.0), p["field"]]
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [OrgEmblems._circle(c, 85.0), p["key"]]
	if String(p["m"]) != "":
		s += _place(_motif(p["m"], p["key"], p["field"], p["acc"]), Rect2(92, 22, 56, 46))
	var t2: String = p["s"]
	s += OrgEmblems._letters(t2, _word_spec(t2, 0.08), Rect2(56, 74, 128, 48), p["ink"])
	s += _sub_line(p["sub"], 120, 140, 11, 96, p["key"], 0.08, true)
	return s


static func _octogono(p: Dictionary) -> String:
	var c := Vector2(120, 100)
	var s := OrgEmblems._keyed(OrgEmblems._oct(c, 99.0, 1.18), OrgEmblems._oct(c, 92.0, 1.18), p["key"], p["field"])
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [OrgEmblems._oct(c, 85.0, 1.18), p["key"]]
	if String(p["m"]) != "":
		s += _place(_motif(p["m"], p["key"], p["field"], p["acc"]), Rect2(94, 20, 52, 44))
	var t: String = p["s"]
	for side: int in [-1, 1]:
		for row in 3:
			var x := 120 + side * (75 + row * 6)
			s += '<path d="M%d 77 l%d 18 l%d 18 h%d l%d -18 l%d -18 Z" fill="%s"/>' % [x, side * 6, -side * 6, side * 3, side * 6, -side * 6, p["key"]]
	s += OrgEmblems._letters(t, _word_spec(t, 0.12), Rect2(50, 69, 140, 50), p["ink"])
	s += _sub_line(p["sub"], 120, 133, 11, 108, p["key"], 0.12, true)
	s += OrgEmblems._star(Vector2(120, 160), 7.0, p["acc"])
	return s


static func _hexagono(p: Dictionary) -> String:
	var c := Vector2(120, 100)
	var s := OrgEmblems._keyed(OrgEmblems._ngon(c, 99.0, 6, 0.0, 1.18), OrgEmblems._ngon(c, 91.0, 6, 0.0, 1.18), p["key"], p["field"])
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.6"/>' % [OrgEmblems._ngon(c, 84.0, 6, 0.0, 1.18), p["key"]]
	if String(p["m"]) != "":
		s += _place(_motif(p["m"], p["key"], p["field"], p["acc"]), Rect2(94, 22, 52, 42))
	var t: String = p["s"]
	s += '<path d="M50 63L92 42L86 61ZM190 63L148 42L154 61ZM38 81L26 100L38 119ZM202 81L214 100L202 119Z" fill="%s"/>' % p["key"]
	s += OrgEmblems._letters(t, _word_spec(t, 0.12), Rect2(45, 69, 150, 50), p["ink"])
	s += _sub_line(p["sub"], 120, 133, 11, 104, p["key"], 0.12, true)
	s += '<path d="%s" fill="%s"/>' % [OrgEmblems._slant(102, 156, 138, 161, 1.5), p["acc"]]
	return s


static func _losango(p: Dictionary) -> String:
	var s := OrgEmblems._keyed(OrgEmblems._poly(PackedVector2Array([Vector2(120, 2), Vector2(238, 100), Vector2(120, 198), Vector2(2, 100)])),
		OrgEmblems._poly(PackedVector2Array([Vector2(120, 12), Vector2(226, 100), Vector2(120, 188), Vector2(14, 100)])), p["key"], p["field"])
	s += '<path d="%s" fill="none" stroke="%s" stroke-width="1.5"/>' % [OrgEmblems._poly(PackedVector2Array([Vector2(120, 21), Vector2(215, 100), Vector2(120, 179), Vector2(25, 100)])), p["key"]]
	if String(p["m"]) != "":
		s += _place(_motif(p["m"], p["key"], p["field"], p["acc"]), Rect2(97, 22, 46, 44))
	var t: String = p["s"]
	s += '<path d="M35 100 L57 88 V112 Z M205 100 L183 88 V112 Z M97 147 L120 155 L143 147 L120 166 Z" fill="%s"/>' % p["key"]
	s += OrgEmblems._letters(t, _word_spec(t, 0.12), Rect2(62, 72, 116, 42), p["ink"])
	s += _sub_line(p["sub"], 120, 126, 9, 64, p["key"], 0.12, false)
	return s


static func _palavra(p: Dictionary) -> String:
	var s := _crest(p)
	if String(p["m"]) != "":
		s += _haloed(p["m"], Rect2(80, 0, 80, 64), p["mc"], INK, p["acc"])
	var t: String = p["s"]
	s += '<path d="M8 125 L19 79 L82 67 L67 83 H150 L229 72 L219 123 L155 142 L169 125 Z" fill="%s"/>' % p["field"]
	s += OrgEmblems._letters(t, _word_spec(t, 0.16), Rect2(12, 72, 216, 70), p["ink"], INK, 10.0)
	var sub: String = p["sub"]
	if sub != "":
		s += OrgEmblems._keyed(OrgEmblems._slant(64, 150, 176, 182, 6), OrgEmblems._slant(68, 154, 172, 178, 5), INK, p["field"])
		s += OrgEmblems._letters(sub, _sub_spec(sub, 0.16), Rect2(78, 159, 84, 14), "#FFFFFF")
	return s


# --- Símbolos (caixa de 100 x 100) -----------------------------------------------------------
## `a`: cor do símbolo; `b`: a do campo (os vãos e cortes); `c`: o destaque.

static func _motif(name: String, a: String, b: String, c: String) -> String:
	match name:
		"folhas":
			var s := ""
			for r: float in [-40.0, 40.0, 0.0]:
				var k := 1.0 if r == 0.0 else 0.8
				s += '<g transform="rotate(%.1f 50 96) translate(50 96) scale(%.2f) translate(-50 -96)"><path d="M 50 96 C 28 74 26 40 50 6 C 74 40 72 74 50 96 Z" fill="%s"/><path d="M 50 88 L 50 24" stroke="%s" stroke-width="3" stroke-linecap="round"/></g>' % [r, k, a, b]
			return s
		"chapeu":
			var s := '<path d="M 4 74 C 8 34 28 8 50 8 C 72 8 92 34 96 74 C 80 63 64 59 50 59 C 36 59 20 63 4 74 Z" fill="%s"/>' % a
			s += '<path d="M 12 65 C 28 55 72 55 88 65" fill="none" stroke="%s" stroke-width="3"/>' % b
			s += OrgEmblems._star(Vector2(50, 34), 14.0, b)
			for q: Vector2 in [Vector2(20, 50), Vector2(28, 40), Vector2(72, 40), Vector2(80, 50)]:
				s += '<circle cx="%.1f" cy="%.1f" r="2.8" fill="%s"/>' % [q.x, q.y, b]
			return s
		"predios":
			var s := '<rect x="2" y="90" width="96" height="7" fill="%s"/>' % a
			for bd: Array in [[6, 12, 40], [19, 10, 56], [30, 14, 70], [45, 9, 80], [55, 14, 62], [70, 10, 46], [81, 13, 56]]:
				s += '<rect x="%d" y="%d" width="%d" height="%d" fill="%s"/>' % [bd[0], 90 - int(bd[2]), bd[1], bd[2], a]
			s += '<path d="M 49.5 10 L 49.5 0" stroke="%s" stroke-width="2.6"/>' % a
			s += '<path d="M 34 28 L 34 86 M 40 28 L 40 86 M 59 34 L 59 86 M 65 34 L 65 86" stroke="%s" stroke-width="1.8"/>' % b
			return s
		"cuia":
			var s := '<path d="M 58 38 L 82 4" stroke="%s" stroke-width="5" stroke-linecap="round"/>' % a
			s += '<path d="M 30 44 C 16 54 16 80 32 90 C 42 97 60 97 70 90 C 86 80 86 54 72 44 Z" fill="%s"/>' % a
			s += '<path d="M 26 32 L 76 32 L 73 44 L 29 44 Z" fill="%s"/>' % c
			s += '<path d="M 22 64 C 40 72 62 72 80 64" fill="none" stroke="%s" stroke-width="3"/>' % b
			return s
		"chevron":
			var s := ""
			for i in 3:
				var y0 := 6.0 + float(i) * 29.0
				s += '<path d="%s" fill="%s"/>' % [OrgEmblems._poly(PackedVector2Array([Vector2(8, y0 + 24), Vector2(50, y0), Vector2(92, y0 + 24),
					Vector2(92, y0 + 38), Vector2(50, y0 + 14), Vector2(8, y0 + 38)])), a]
			return s
		"malha":
			# A tela de alambrado: diagonais cortadas no círculo de dentro, com o aro do octógono.
			var d := ""
			var r := 41.0
			for i in range(-4, 5):
				var off := float(i) * 9.5
				var hl := sqrt(maxf(0.0, r * r - off * off))
				for sg: float in [1.0, -1.0]:
					var dir := Vector2(1.0, sg).normalized()
					var nrm := Vector2(-dir.y, dir.x)
					var m0 := Vector2(50, 50) + nrm * off - dir * hl
					var m1 := Vector2(50, 50) + nrm * off + dir * hl
					d += "M %.1f %.1f L %.1f %.1f " % [m0.x, m0.y, m1.x, m1.y]
			var s := '<path d="%s" stroke="%s" stroke-width="3.2"/>' % [d, a]
			s += '<path d="%s" fill="none" stroke="%s" stroke-width="7"/>' % [OrgEmblems._oct(Vector2(50, 50), 46.0), a]
			return s
		"cacto":
			var s := '<circle cx="68" cy="30" r="20" fill="%s"/>' % c
			s += '<rect x="41" y="12" width="18" height="84" rx="9" fill="%s"/>' % a
			s += '<path d="M 41 62 L 28 62 C 22 62 18 58 18 52 L 18 36 C 18 29 28 29 28 36 L 28 52 L 41 52 Z" fill="%s"/>' % a
			s += '<path d="M 59 52 L 72 52 L 72 26 C 72 19 82 19 82 26 L 82 54 C 82 60 78 62 72 62 L 59 62 Z" fill="%s"/>' % a
			s += '<rect x="8" y="92" width="84" height="5" fill="%s"/>' % a
			return s
		"estrela":
			return '<path d="%s" fill="%s"/>' % [OrgEmblems._poly(OrgEmblems._star_pts(Vector2(50, 54), 48.0, 19.0)), a]
		"coroa":
			var s := '<path d="M 16 72 L 8 30 L 28 50 L 38 22 L 50 46 L 62 22 L 72 50 L 92 30 L 84 72 Z" fill="%s"/>' % a
			s += '<rect x="14" y="74" width="72" height="14" fill="%s"/>' % a
			for q: Vector2 in [Vector2(8, 27), Vector2(38, 19), Vector2(62, 19), Vector2(92, 27)]:
				s += '<circle cx="%.1f" cy="%.1f" r="5" fill="%s"/>' % [q.x, q.y, a]
			for x: float in [30.0, 50.0, 70.0]:
				s += '<circle cx="%.1f" cy="81" r="3.6" fill="%s"/>' % [x, b]
			s += '<path d="M 50 52 L 56 60 L 50 68 L 44 60 Z" fill="%s"/>' % b
			return s
		"colmeia":
			var s := ""
			for i in 7:
				var ctr := Vector2(50, 52)
				if i > 0:
					var ang := deg_to_rad(60.0 * float(i - 1))
					ctr += Vector2(cos(ang), sin(ang)) * 25.5
				s += '<path d="%s" fill="%s"/>' % [OrgEmblems._ngon(ctr, 14.0, 6, -PI * 0.5), c if i == 0 else a]
			return s
		"trevo":
			var s := '<path d="M 50 52 C 54 70 60 84 72 96" fill="none" stroke="%s" stroke-width="6" stroke-linecap="round"/>' % a
			for r: float in [0.0, 120.0, 240.0]:
				s += '<g transform="translate(50 50) rotate(%.0f)"><path d="M 0 0 C -6 -8 -24 -14 -24 -28 C -24 -38 -12 -42 0 -32 C 12 -42 24 -38 24 -28 C 24 -14 6 -8 0 0 Z" fill="%s"/><path d="M 0 -2 L 0 -28" stroke="%s" stroke-width="2.4"/></g>' % [r, a, b]
			return s
		"asa":
			var p0 := Vector2(30, 98)
			var p1 := Vector2(22, 62)
			var p2 := Vector2(32, 26)
			var p3 := Vector2(62, 4)
			var s := ""
			for i in 9:
				var t := 0.08 + 0.105 * float(i)
				var u := 1.0 - t
				var q := p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t
				var tan := ((p1 - p0) * 3.0 * u * u + (p2 - p1) * 6.0 * u * t + (p3 - p2) * 3.0 * t * t).normalized()
				var n := Vector2(-tan.y, tan.x)
				var dv := (n * 0.82 + tan * 0.57).normalized()
				var dn := Vector2(-dv.y, dv.x)
				var ln := 28.0 + 12.0 * sin(PI * t)
				s += '<path d="%s" fill="%s" stroke="%s" stroke-width="2"/>' % [OrgEmblems._poly(PackedVector2Array([q, q + dv * ln * 0.45 + dn * 7.0, q + dv * ln, q + dv * ln * 0.45 - dn * 7.0])), a, b]
			s += '<path d="M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="7" stroke-linecap="round"/>' % [p0.x, p0.y, p1.x, p1.y, p2.x, p2.y, p3.x, p3.y, a]
			return s
		"raio":
			return '<path d="M 60 2 L 18 56 L 44 56 L 34 98 L 82 38 L 55 38 L 72 2 Z" fill="%s"/>' % a
		"grade":
			var s := '<rect x="10" y="10" width="80" height="80" rx="8" fill="none" stroke="%s" stroke-width="7"/>' % a
			s += '<path d="M 30 12 L 30 88 M 50 12 L 50 88 M 70 12 L 70 88 M 12 30 L 88 30 M 12 50 L 88 50 M 12 70 L 88 70" stroke="%s" stroke-width="4"/>' % a
			return s
		"garras":
			var s := ""
			for x0: float in [14.0, 38.0, 62.0]:
				s += '<path d="M %.1f 4 C %.1f 30 %.1f 68 %.1f 96 C %.1f 66 %.1f 30 %.1f 4 Z" fill="%s"/>' % [x0, x0 + 24.0, x0 + 22.0, x0 + 4.0, x0 + 11.0, x0 + 7.0, x0, a]
			return s
		"montanhas":
			var s := '<path d="M 0 94 L 20 46 L 32 62 L 52 12 L 68 48 L 80 32 L 100 94 Z" fill="%s"/>' % a
			s += '<path d="M 52 12 L 44 32 L 48 29 L 52 35 L 56 30 L 61.8 34 Z" fill="%s"/>' % c
			s += '<path d="M 20 46 L 16.7 54 L 20 52 L 23 55 L 26 54 Z" fill="%s"/>' % c
			s += '<path d="M 80 32 L 74 40 L 78 38 L 81 42 L 83.2 42 Z" fill="%s"/>' % c
			return s
		"bigorna":
			var s := '<path d="M 8 32 L 70 32 C 82 32 92 38 96 46 C 86 46 78 48 74 52 L 64 52 L 64 66 L 78 82 L 78 92 L 22 92 L 22 82 L 36 66 L 36 52 L 20 52 C 14 52 8 44 8 32 Z" fill="%s"/>' % a
			for q: Array in [[Vector2(30, 16), 6.0], [Vector2(50, 9), 8.0], [Vector2(70, 18), 6.0]]:
				var v: Vector2 = q[0]
				var r := float(q[1])
				s += '<path d="M %.1f %.1f L %.1f %.1f L %.1f %.1f L %.1f %.1f Z" fill="%s"/>' % [v.x, v.y - r, v.x + r * 0.6, v.y, v.x, v.y + r, v.x - r * 0.6, v.y, c]
			return s
		"hexagono":
			var s := '<path d="%s" fill="none" stroke="%s" stroke-width="7"/>' % [OrgEmblems._ngon(Vector2(50, 50), 45.0, 6, -PI * 0.5), a]
			s += '<path d="%s" fill="%s"/>' % [OrgEmblems._ngon(Vector2(50, 50), 29.0, 6, -PI * 0.5), a]
			s += '<path d="%s" fill="%s"/>' % [OrgEmblems._ngon(Vector2(50, 50), 13.0, 6, -PI * 0.5), c]
			return s
		"torres":
			var s := ""
			for x0: float in [14.0, 68.0]:
				s += '<path d="M %.1f 94 L %.1f 38 L %.1f 38 L %.1f 2 L %.1f 38 L %.1f 38 L %.1f 94 Z" fill="%s"/>' % [x0, x0, x0 - 2.0, x0 + 9.0, x0 + 20.0, x0 + 18.0, x0 + 18.0, a]
				s += '<path d="M %.1f 62 L %.1f 51 Q %.1f 45 %.1f 51 L %.1f 62 Z" fill="%s"/>' % [x0 + 5.5, x0 + 5.5, x0 + 9.0, x0 + 12.5, x0 + 12.5, b]
			s += '<path d="M 32 94 L 32 54 L 50 40 L 68 54 L 68 94 Z" fill="%s"/>' % a
			s += '<circle cx="50" cy="62" r="6" fill="%s"/>' % b
			s += '<path d="M 44 94 L 44 80 Q 50 72 56 80 L 56 94 Z" fill="%s"/>' % b
			return s
		"sol_disco":
			var s := '<circle cx="50" cy="48" r="42" fill="%s"/>' % a
			s += '<path d="M 2 68 C 30 58 64 44 98 28 L 98 38 C 66 54 34 68 4 78 Z" fill="%s"/>' % c
			return s
		"brilho":
			var star := "M 50 4 C 54 38 62 46 96 50 C 62 54 54 62 50 96 C 46 62 38 54 4 50 C 38 46 46 38 50 4 Z"
			var s := '<g transform="translate(8 8) scale(0.84)"><path d="%s" fill="%s"/></g>' % [star, a]
			s += '<g transform="translate(74 2) scale(0.24)"><path d="%s" fill="%s"/></g>' % [star, c]
			s += '<g transform="translate(4 76) scale(0.2)"><path d="%s" fill="%s"/></g>' % [star, c]
			return s
		"luz":
			var d := ""
			for i in 16:
				var ang := TAU * float(i) / 16.0 - PI * 0.5
				var ln := 48.0 if i % 2 == 0 else 38.0
				d += "M %.1f %.1f L %.1f %.1f L %.1f %.1f Z " % [50.0 + cos(ang - 0.1) * 24.0, 50.0 + sin(ang - 0.1) * 24.0, 50.0 + cos(ang) * ln, 50.0 + sin(ang) * ln, 50.0 + cos(ang + 0.1) * 24.0, 50.0 + sin(ang + 0.1) * 24.0]
			var s := '<path d="%s" fill="%s"/>' % [d, a]
			s += '<circle cx="50" cy="50" r="21" fill="%s"/>' % a
			s += '<circle cx="50" cy="50" r="14" fill="none" stroke="%s" stroke-width="2.6"/>' % b
			s += '<circle cx="50" cy="50" r="7" fill="%s"/>' % c
			return s
		"muralha":
			var s := '<path d="M 36 94 L 36 22 L 42 22 L 42 13 L 48 13 L 48 22 L 52 22 L 52 13 L 58 13 L 58 22 L 64 22 L 64 94 Z" fill="%s"/>' % a
			s += '<path d="M 4 94 L 4 42 L 10 42 L 10 50 L 16 50 L 16 42 L 22 42 L 22 50 L 28 50 L 28 42 L 34 42 L 34 94 Z" fill="%s"/>' % a
			s += '<path d="M 66 94 L 66 42 L 72 42 L 72 50 L 78 50 L 78 42 L 84 42 L 84 50 L 90 50 L 90 42 L 96 42 L 96 94 Z" fill="%s"/>' % a
			s += '<path d="M 44 94 L 44 76 Q 50 66 56 76 L 56 94 Z" fill="%s"/>' % b
			s += '<path d="M 46 40 L 46 32 L 54 32 L 54 40 Z" fill="%s"/>' % b
			s += '<path d="M 4 70 L 34 70 M 66 70 L 96 70" stroke="%s" stroke-width="2"/>' % b
			return s
		"pagode":
			var s := '<path d="M 47 30 L 50 0 L 53 30 Z" fill="%s"/>' % a
			for i in 3:
				var y := 22.0 + float(i) * 22.0
				var hw := 14.0 + float(i) * 12.0
				s += '<path d="%s" fill="%s"/>' % [OrgEmblems._poly(PackedVector2Array([Vector2(50 - hw * 0.3, y), Vector2(50 + hw * 0.3, y), Vector2(50 + hw, y + 11),
					Vector2(50 + hw + 8, y + 6), Vector2(50 + hw + 4, y + 16), Vector2(50 - hw - 4, y + 16), Vector2(50 - hw - 8, y + 6), Vector2(50 - hw, y + 11)])), a]
				s += '<rect x="%.1f" y="%.1f" width="%.1f" height="6" fill="%s"/>' % [50.0 - hw * 0.6, y + 16.0, hw * 1.2, a]
			s += '<path d="M 30 88 L 30 82 M 42 88 L 42 82 M 58 88 L 58 82 M 70 88 L 70 82" stroke="%s" stroke-width="2"/>' % b
			s += '<rect x="12" y="88" width="76" height="8" fill="%s"/>' % a
			return s
		"piramide":
			var s := ""
			for i in 5:
				var x0 := 6.0 + float(i) * 8.0
				var y1 := 96.0 - float(i) * 13.0
				s += '<rect x="%.1f" y="%.1f" width="%.1f" height="12" fill="%s"/>' % [x0, y1 - 12.0, 100.0 - 2.0 * x0, a]
			s += '<rect x="43" y="31" width="14" height="65" fill="%s"/>' % b
			var d := ""
			for i in 12:
				d += "M 43 %.1f L 57 %.1f " % [35.0 + float(i) * 5.0, 35.0 + float(i) * 5.0]
			s += '<path d="%s" stroke="%s" stroke-width="1.8"/>' % [d, a]
			s += '<rect x="34" y="14" width="32" height="17" fill="%s"/><rect x="30" y="9" width="40" height="5" fill="%s"/>' % [a, a]
			s += '<rect x="45" y="20" width="10" height="11" fill="%s"/>' % c
			return s
		"bussola":
			var s := '<circle cx="50" cy="50" r="38" fill="none" stroke="%s" stroke-width="4"/>' % a
			var sm := PackedVector2Array()
			for i in 8:
				var ang := PI * 0.25 + TAU * float(i) / 8.0
				sm.append(Vector2(50, 50) + Vector2(cos(ang), sin(ang)) * (30.0 if i % 2 == 0 else 8.0))
			s += '<path d="%s" fill="%s"/>' % [OrgEmblems._poly(sm), a]
			s += '<path d="M 50 2 L 58 42 L 98 50 L 58 58 L 50 98 L 42 58 L 2 50 L 42 42 Z" fill="%s"/>' % a
			s += '<path d="M 50 2 L 58 42 L 50 50 L 42 42 Z" fill="%s"/>' % c
			s += '<circle cx="50" cy="50" r="4.5" fill="%s"/>' % b
			return s
		"pinheiros":
			var s := _pine(22, 96, 0.66, a, "", 0.0) + _pine(78, 96, 0.66, a, "", 0.0)
			s += _pine(50, 96, 1.0, a, b, 5.0)
			return s
		"arvore":
			var s := ""
			for q: Array in [[30.0, 38.0, 18.0], [50.0, 26.0, 22.0], [72.0, 36.0, 18.0], [40.0, 50.0, 14.0], [62.0, 50.0, 14.0]]:
				s += '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % [q[0], q[1], q[2], a]
			var trunk := "M 44 96 L 46 66 L 34 54 L 38 51 L 47 59 L 49 44 L 53 44 L 54 58 L 64 50 L 67 53 L 56 66 L 58 96 Z"
			s += '<path d="%s" fill="%s" stroke="%s" stroke-width="4" stroke-linejoin="round"/>' % [trunk, b, b]
			s += '<path d="%s" fill="%s"/>' % [trunk, a]
			return s
		"shanyrak":
			var d := ""
			for i in 16:
				var ang := TAU * float(i) / 16.0
				d += "M %.1f %.1f L %.1f %.1f L %.1f %.1f Z " % [50.0 + cos(ang - 0.08) * 39.0, 50.0 + sin(ang - 0.08) * 39.0, 50.0 + cos(ang) * 49.0, 50.0 + sin(ang) * 49.0, 50.0 + cos(ang + 0.08) * 39.0, 50.0 + sin(ang + 0.08) * 39.0]
			var s := '<path d="%s" fill="%s"/>' % [d, a]
			s += '<circle cx="50" cy="50" r="32" fill="none" stroke="%s" stroke-width="6"/>' % a
			var bars := ""
			for off: float in [-9.0, 0.0, 9.0]:
				var hl := sqrt(29.5 * 29.5 - off * off)
				bars += "M %.1f %.1f L %.1f %.1f M %.1f %.1f L %.1f %.1f " % [50.0 + off, 50.0 - hl, 50.0 + off, 50.0 + hl, 50.0 - hl, 50.0 + off, 50.0 + hl, 50.0 + off]
			s += '<path d="%s" stroke="%s" stroke-width="3.6"/>' % [bars, a]
			return s
		"chifres":
			var horn := "M 40 30 C 30 14 8 18 8 40 C 8 58 28 62 32 48 C 34 40 24 38 22 44"
			var s := '<path d="%s" fill="none" stroke="%s" stroke-width="9" stroke-linecap="round"/>' % [horn, a]
			s += '<g transform="translate(100 0) scale(-1 1)"><path d="%s" fill="none" stroke="%s" stroke-width="9" stroke-linecap="round"/></g>' % [horn, a]
			s += '<path d="M 38 28 C 44 23 56 23 62 28 L 60 64 C 58 76 54 86 50 94 C 46 86 42 76 40 64 Z" fill="%s"/>' % a
			s += '<circle cx="44" cy="46" r="3.2" fill="%s"/><circle cx="56" cy="46" r="3.2" fill="%s"/>' % [b, b]
			s += '<path d="M 45 80 L 55 80 L 50 87 Z" fill="%s"/>' % b
			return s
		"sabres":
			var one := '<path d="M 22 84 C 40 54 60 30 92 8 C 72 34 52 60 30 90 Z" fill="%s" stroke="%s" stroke-width="1.6"/>' % [a, b]
			one += '<path d="M 12 78 L 34 94" stroke="%s" stroke-width="5" stroke-linecap="round"/>' % a
			one += '<path d="M 24 88 L 12 98" stroke="%s" stroke-width="6" stroke-linecap="round"/>' % a
			return one + '<g transform="translate(100 0) scale(-1 1)">%s</g>' % one
		"zigue":
			var top := ""
			var bot := ""
			for i in 9:
				var x := 2.0 + float(i) * 12.0
				top += ("M" if i == 0 else " L") + " %.1f %.1f" % [x, 22.0 if i % 2 == 0 else 9.0]
				bot += ("M" if i == 0 else " L") + " %.1f %.1f" % [x, 78.0 if i % 2 == 0 else 91.0]
			var s := '<path d="%s %s" fill="none" stroke="%s" stroke-width="6" stroke-linejoin="miter"/>' % [top, bot, a]
			s += '<path d="M 50 30 L 72 50 L 50 70 L 28 50 Z" fill="%s"/>' % a
			s += '<path d="M 50 38 L 62 50 L 50 62 L 38 50 Z" fill="%s"/>' % b
			s += '<circle cx="50" cy="50" r="5" fill="%s"/>' % c
			s += '<path d="M 12 42 L 20 50 L 12 58 L 4 50 Z M 88 42 L 96 50 L 88 58 L 80 50 Z" fill="%s"/>' % a
			return s
		"planalto":
			var s := '<circle cx="54" cy="30" r="20" fill="%s"/>' % c
			s += '<path d="M 2 94 L 20 52 L 32 44 L 72 44 L 82 52 L 98 94 Z" fill="%s"/>' % a
			s += '<path d="M 26 60 L 76 60 M 18 72 L 84 72" stroke="%s" stroke-width="2.6"/>' % b
			return s
		"inti":
			var d := ""
			for i in 16:
				var ang := TAU * float(i) / 16.0 - PI * 0.5
				var ln := 48.0 if i % 2 == 0 else 39.0
				var hw := 0.12 if i % 2 == 0 else 0.09
				d += "M %.1f %.1f L %.1f %.1f L %.1f %.1f Z " % [50.0 + cos(ang - hw) * 26.0, 50.0 + sin(ang - hw) * 26.0, 50.0 + cos(ang) * ln, 50.0 + sin(ang) * ln, 50.0 + cos(ang + hw) * 26.0, 50.0 + sin(ang + hw) * 26.0]
			var s := '<path d="%s" fill="%s"/>' % [d, a]
			s += '<circle cx="50" cy="50" r="25" fill="%s"/><circle cx="50" cy="50" r="18" fill="%s"/><circle cx="50" cy="50" r="12" fill="%s"/>' % [a, b, a]
			return s
		"delta":
			var s := '<path d="M 50 4 L 96 84 L 4 84 Z" fill="%s"/>' % a
			s += '<path d="M 50 28 L 76 74 L 24 74 Z" fill="%s"/>' % b
			s += '<path d="M 50 44 L 64 68 L 36 68 Z" fill="%s"/>' % a
			s += '<path d="M 2 93 Q 14 87 26 93 T 50 93 T 74 93 T 98 93" fill="none" stroke="%s" stroke-width="4.5" stroke-linecap="round"/>' % c
			return s
		"machado":
			var one := '<path d="M 22 96 L 70 12" stroke="%s" stroke-width="6" stroke-linecap="round"/>' % a
			one += '<path d="M 60 10 C 72 4 88 10 96 22 C 86 26 80 34 78 46 C 72 38 66 32 58 28 Z" fill="%s" stroke="%s" stroke-width="1.6"/>' % [a, b]
			return one + '<g transform="translate(100 0) scale(-1 1)">%s</g>' % one
		"falcao":
			var s := '<path d="M 32 28 C 44 12 66 6 84 12 C 94 16 98 26 98 38 L 98 96 L 60 96 C 52 80 44 66 36 56 Z" fill="%s"/>' % a
			s += '<path d="M 34 28 C 24 28 12 34 6 47 C 12 45 18 45 22 48 C 24 50 26 52 30 54 L 37 56 Z" fill="%s"/>' % a
			s += '<path d="M 15 47 L 34 49 M 33 30 L 38 55" stroke="%s" stroke-width="2.4"/>' % b
			s += '<circle cx="51" cy="32" r="6.5" fill="%s"/><circle cx="50" cy="32" r="3" fill="%s"/>' % [b, a]
			s += '<path d="M 40 25 C 48 20 58 20 65 25" fill="none" stroke="%s" stroke-width="3.4" stroke-linecap="round"/>' % b
			s += '<path d="M 46 41 C 44 54 48 66 56 76 L 64 72 C 58 62 54 52 54 41 Z" fill="%s"/>' % b
			s += '<path d="M 70 80 L 98 70 M 76 92 L 98 84" stroke="%s" stroke-width="2.6"/>' % b
			return s
		"tigre":
			var s := '<path d="M 50 94 C 26 94 8 76 8 54 C 8 38 14 26 24 18 L 20 4 L 38 12 C 46 10 54 10 62 12 L 80 4 L 76 18 C 86 26 92 38 92 54 C 92 76 74 94 50 94 Z" fill="%s"/>' % a
			s += '<path d="M 50 16 L 45 30 L 50 36 L 55 30 Z M 36 18 L 38 32 L 43 26 Z M 64 18 L 62 32 L 57 26 Z" fill="%s"/>' % b
			s += '<path d="M 9 46 L 28 52 L 10 56 Z M 11 64 L 28 60 L 16 74 Z M 91 46 L 72 52 L 90 56 Z M 89 64 L 72 60 L 84 74 Z" fill="%s"/>' % b
			s += '<path d="M 28 44 Q 36 38 44 46 Q 36 50 28 44 Z M 72 44 Q 64 38 56 46 Q 64 50 72 44 Z" fill="%s"/>' % b
			s += '<path d="M 42 62 L 58 62 L 50 72 Z" fill="%s"/>' % b
			s += '<path d="M 50 72 L 50 80 M 40 82 Q 50 88 60 82" fill="none" stroke="%s" stroke-width="2.6"/>' % b
			return s
		"boleadeira":
			var s := '<path d="M 50 58 L 20 80 M 50 58 L 80 80 M 50 58 L 50 18" stroke="%s" stroke-width="3.5"/>' % a
			for q: Vector2 in [Vector2(18, 82), Vector2(82, 82), Vector2(50, 16)]:
				s += '<circle cx="%.1f" cy="%.1f" r="13" fill="%s"/>' % [q.x, q.y, a]
				s += '<path d="M %.1f %.1f L %.1f %.1f" stroke="%s" stroke-width="2.2"/>' % [q.x - 9.0, q.y, q.x + 9.0, q.y, b]
			s += '<circle cx="50" cy="58" r="5" fill="%s"/>' % a
			return s
		"lua":
			var s := '<path d="M 62 8 A 46 46 0 1 0 62 92 A 36 36 0 1 1 62 8 Z" fill="%s"/>' % a
			s += OrgEmblems._star(Vector2(78, 30), 9.0, c) + OrgEmblems._star(Vector2(88, 60), 6.0, c)
			return s
		"arena":
			var s := '<path d="M 6 94 L 6 34 Q 50 20 94 34 L 94 94 Z" fill="%s"/>' % a
			s += '<path d="M 6 42 Q 50 28 94 42" fill="none" stroke="%s" stroke-width="2.4"/>' % b
			var d := ""
			for i in 5:
				var x := 13.0 + float(i) * 16.0
				d += "M %.1f 62 L %.1f 52 Q %.1f 45 %.1f 52 L %.1f 62 Z " % [x, x, x + 5.0, x + 10.0, x + 10.0]
				d += "M %.1f 90 L %.1f 76 Q %.1f 68 %.1f 76 L %.1f 90 Z " % [x, x, x + 5.0, x + 10.0, x + 10.0]
			s += '<path d="%s" fill="%s"/>' % [d, b]
			return s
		"cinturao":
			var s := '<rect x="2" y="38" width="96" height="24" rx="5" fill="%s"/>' % a
			s += '<path d="M 8 44 L 26 44 M 8 56 L 26 56 M 74 44 L 92 44 M 74 56 L 92 56" stroke="%s" stroke-width="2"/>' % b
			s += '<path d="%s" fill="%s"/>' % [OrgEmblems._oct(Vector2(50, 50), 28.0, 1.1), a]
			s += '<path d="%s" fill="none" stroke="%s" stroke-width="2.4"/>' % [OrgEmblems._oct(Vector2(50, 50), 22.0, 1.1), b]
			s += OrgEmblems._star(Vector2(50, 51), 12.0, c)
			return s
		"louros":
			var s := ""
			for sd: float in [-1.0, 1.0]:
				var stem := ""
				for i in 7:
					var ang := deg_to_rad(100.0 + float(i) * 17.0)
					var q := Vector2(50.0 + cos(ang) * 40.0, 56.0 + sin(ang) * 40.0)
					var deg := rad_to_deg(ang) + 125.0
					if sd > 0.0:
						q.x = 100.0 - q.x
						deg = 180.0 - deg
					s += '<ellipse cx="%.1f" cy="%.1f" rx="10" ry="4.2" transform="rotate(%.1f %.1f %.1f)" fill="%s"/>' % [q.x, q.y, deg, q.x, q.y, a]
					stem += ("M" if i == 0 else " L") + " %.1f %.1f" % [q.x, q.y]
				s += '<path d="%s" fill="none" stroke="%s" stroke-width="2.4"/>' % [stem, a]
			s += OrgEmblems._star(Vector2(50, 44), 17.0, c)
			return s
	return ""


## Um pinheiro de três andares (base em `base`, centro em `cx`, escala `k`), com contorno opcional.
static func _pine(cx: float, base: float, k: float, a: String, outline: String, ow: float) -> String:
	var tiers := [[Vector2(0, -88), Vector2(-14, -60), Vector2(14, -60)], [Vector2(0, -72), Vector2(-20, -40), Vector2(20, -40)],
		[Vector2(0, -56), Vector2(-25, -16), Vector2(25, -16)]]
	var d := ""
	for tr: Array in tiers:
		var pts := PackedVector2Array()
		for v: Vector2 in tr:
			pts.append(Vector2(cx, base) + v * k)
		d += OrgEmblems._poly(pts) + " "
	d += OrgEmblems._poly(PackedVector2Array([Vector2(cx - 4.0 * k, base - 16.0 * k), Vector2(cx + 4.0 * k, base - 16.0 * k), Vector2(cx + 4.0 * k, base), Vector2(cx - 4.0 * k, base)]))
	var s := ""
	if outline != "":
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>' % [d, outline, outline, ow]
	return s + '<path d="%s" fill="%s"/>' % [d, a]
