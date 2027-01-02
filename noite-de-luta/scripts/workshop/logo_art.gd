class_name LogoArt
extends RefCounted
## O desenho do logo feito pelo jogador (LogoDesign): a moldura com a borda e o fundo, o símbolo, as letras e os
## enfeites, tudo em SVG, em volta de (0, 0), numa folha de 200 por 200. As letras entram como traçado: o logo inteiro
## é uma imagem só, e vale igual na lista, na lona, no calção e no cinturão.
##
## `data` é a ficha só com o que mudou; `who` é a casa: {nome, sigla, cidade, c1, c2}. O nome e as cores acompanham a
## casa enquanto o jogador não escrever outros na ficha.
##
## Três níveis, pelo tamanho na tela: 0 (lista e placar) só a moldura e o símbolo ou a sigla, maiores; 1 sem as
## letras miúdas; 2 tudo.

## Molduras: [nome, traçado, caixa do conteúdo [meio x, meio y, largura, altura], raio do texto em volta (0 = não leva)].
const FRAMES := {
	"circulo": ["Círculo", "M0 -98A98 98 0 1 1 0 98A98 98 0 1 1 0 -98Z", [0, 0, 138, 138], 98],
	"escudo": ["Escudo", "M-82 -92H82V-4C82 46 44 78 0 97C-44 78 -82 46 -82 -4Z", [0, -12, 142, 132], 0],
	"escudo_suico": ["Escudo suíço", "M-86 -88C-50 -76 -22 -78 0 -94C22 -78 50 -76 86 -88V-10C86 48 42 76 0 97C-42 76 -86 48 -86 -10Z", [0, -8, 144, 128], 0],
	"escudo_reto": ["Escudo francês", "M-82 -92H82V62C82 76 72 80 56 80H28C14 80 6 86 0 97C-6 86 -14 80 -28 80H-56C-72 80 -82 76 -82 62Z", [0, -6, 142, 148], 0],
	"escudo_curvo": ["Escudo curvo", "M0 -96C24 -82 54 -80 82 -88C92 -30 86 50 0 97C-86 50 -92 -30 -82 -88C-54 -80 -24 -82 0 -96Z", [0, -14, 142, 124], 0],
	"cavaleiro": ["Cavaleiro", "M-60 -94H60L70 -80H94L84 -10C80 44 42 76 0 97C-42 76 -80 44 -84 -10L-94 -80H-70Z", [0, -14, 142, 128], 0],
	"pontudo": ["Pontudo", "M-84 -90H84L70 10L0 97L-70 10Z", [0, -24, 132, 110], 0],
	"torre": ["Muralha", "M-84 -94H-50V-76H-18V-94H18V-76H50V-94H84V30C84 60 44 84 0 97C-44 84 -84 60 -84 30Z", [0, 2, 142, 128], 0],
	"distintivo": ["Distintivo", "M0 -97L26 -78C46 -74 62 -80 74 -92L95 -66C82 -48 82 -30 88 -8C92 40 48 72 0 97C-48 72 -92 40 -88 -8C-82 -30 -82 -48 -95 -66L-74 -92C-62 -80 -46 -74 -26 -78Z", [0, -4, 136, 122], 0],
	"octogono": ["Octógono", "M40.5 -98L98 -40.5V40.5L40.5 98H-40.5L-98 40.5V-40.5L-40.5 -98Z", [0, 0, 150, 150], 96],
	"hexagono": ["Hexágono", "M0 -98L86 -49V49L0 98L-86 49V-49Z", [0, 0, 140, 126], 84],
	"hexagono_deitado": ["Hexágono deitado", "M-50 -86H50L99 0L50 86H-50L-99 0Z", [0, 0, 138, 136], 84],
	"pentagono": ["Pentágono", "M0 -97L97 -26L60 90H-60L-97 -26Z", [0, 14, 126, 126], 0],
	"losango": ["Losango", "M0 -99L99 0L0 99L-99 0Z", [0, 0, 104, 104], 0],
	"quadrado": ["Quadrado", "M-70 -90H70A20 20 0 0 1 90 -70V70A20 20 0 0 1 70 90H-70A20 20 0 0 1 -90 70V-70A20 20 0 0 1 -70 -90Z", [0, 0, 152, 152], 86],
	"chanfrado": ["Chanfrado", "M-64 -92H92V64L64 92H-92V-64Z", [0, 0, 152, 152], 0],
	"triangulo": ["Triângulo", "M0 -94L99 84H-99Z", [0, 32, 96, 92], 0],
	"ponta_baixo": ["Ponta para baixo", "M-99 -82H99L0 97Z", [0, -32, 104, 86], 0],
	"oval": ["Oval", "M-99 0A99 72 0 1 1 99 0A99 72 0 1 1 -99 0Z", [0, 0, 142, 98], 0],
	"placa": ["Placa", "M-84 -62H84L99 -46V46L84 62H-84L-99 46V-46Z", [0, 0, 168, 104], 0],
	"inclinada": ["Placa inclinada", "M-70 -62H99L70 62H-99Z", [0, 0, 142, 104], 0],
	"cinturao": ["Cinturão", "M-99 -34H-64C-56 -70 -28 -92 0 -92C28 -92 56 -70 64 -34H99V34H64C56 70 28 92 0 92C-28 92 -56 70 -64 34H-99Z", [0, 0, 108, 122], 0],
	"flamula": ["Flâmula", "M-84 -94H84V66L0 97L-84 66Z", [0, -10, 142, 138], 0],
	"bandeira": ["Estandarte", "M-84 -94H84V94L0 64L-84 94Z", [0, -14, 142, 138], 0],
	"engrenagem": ["Engrenagem", "", [0, 0, 124, 124], 84],
	"selo": ["Lacre", "", [0, 0, 132, 132], 90],
	"flor": ["Ondulado", "", [0, 0, 130, 130], 88],
	"sol": ["Raiado", "", [0, 0, 106, 106], 72],
	"estrela": ["Estrela", "", [0, 6, 92, 88], 0],
	"garra": ["Espinhos", "M-99 -72L-42 -52L0 -97L42 -52L99 -72L78 -10L94 32L54 44L0 97L-54 44L-94 32L-78 -10Z", [0, -6, 112, 92], 0],
	"chama": ["Chama", "M0 97C-54 94 -88 58 -82 14C-78 -14 -60 -28 -58 -62C-38 -50 -28 -30 -24 -12C-12 -34 -6 -64 -16 -97C30 -76 50 -40 48 -8C58 -18 62 -30 62 -44C80 -22 90 6 86 32C80 72 44 96 0 97Z", [0, 30, 112, 100], 0],
	"nenhuma": ["Sem moldura", "", [0, 0, 176, 176], 0],
}
const LAYOUTS := [["faixa", "Nome na faixa"], ["selo", "Nome em volta"], ["dentro", "Nome dentro"], ["embaixo", "Nome embaixo"], ["letreiro", "Letreiro"],
	["lado", "Nome ao lado"], ["sigla", "Sigla grande"], ["simbolo", "Só o símbolo"]]
const FIELDS := [["liso", "Lisa"], ["metades", "Metades"], ["quartos", "Quatro partes"], ["diagonal", "Diagonal"], ["banda", "Banda"], ["pala", "Listra no meio"], ["divisa", "Divisa"], ["chefe", "Faixa no alto"],
	["raiado", "Raios de luz"]]
const BORDERS := [["simples", "Simples"], ["dupla", "Dupla"], ["fio", "Fio por dentro"], ["costura", "Costura"], ["corda", "Corda"], ["rebites", "Rebites"], ["sem", "Sem borda"]]
const RIBBONS := [["dobrada", "Dobrada"], ["reta", "Reta"], ["curva", "Curva"], ["inclinada", "Inclinada"], ["rasgada", "Rasgada"]]
const LETTER_FX := [["liso", "Lisa"], ["contorno", "Contorno"], ["sombra", "Sombra"], ["metal", "Metal"], ["cortada", "Cortada"]]
const FINISHES := [["volume", "Com volume"], ["chapado", "Chapado"], ["bordado", "Bordado"], ["antigo", "Gasto"]]
const EXTRAS := [["asas", "Asas"], ["louros", "Louros"], ["coroa", "Coroa"], ["espadas", "Espadas"], ["raios", "Raios"], ["estrelas", "Estrelas"], ["gaiola", "Gaiola"]]

const INK := "#101014"
const KEEP := 220
const SMALL := 52.0
const MIDDLE := 88.0

static var _made := {}
static var _paths := {}


# --- Entrada -----------------------------------------------------------------------------------

## A casa de uma equipe, para o desenho.
static func who(t: Team) -> Dictionary:
	return {"nome": t.name, "sigla": t.short, "cidade": t.city, "c1": t.color1, "c2": t.color2}


## O logo montado de uma equipe. Organização sai na proporção do próprio logo; academia, numa folha quadrada.
static func of_team(t: Team, px: int, detail := 2, mono := false, square := true) -> Texture2D:
	return texture(t.logo_art, who(t), px, detail, square, mono)


static func level(px: float) -> int:
	return 0 if px < SMALL else (1 if px < MIDDLE else 2)


## A imagem pronta. `px`: a altura; `square`: numa folha quadrada (as listas), senão na proporção do próprio logo.
## `mono`: branca, com o desenho guardado na transparência, para tingir (lona, metal do cinturão).
static func texture(data: Dictionary, house: Dictionary, px: int, detail := 2, square := true, mono := false) -> Texture2D:
	var key := "%s|%s|%d|%d|%s|%s" % [JSON.stringify(data).md5_text(), "|".join([house.get("nome", ""), house.get("sigla", ""), house.get("cidade", ""),
		(house.c1 as Color).to_html(false), (house.c2 as Color).to_html(false)]), px, detail, square, mono]
	if _made.has(key):
		var kept: Texture2D = _made[key]
		_made.erase(key)
		_made[key] = kept
		return kept
	var img := image(data, house, px, detail, square)
	if img == null:
		return null
	if mono:
		_whiten(img)
	img.generate_mipmaps()
	while _made.size() >= KEEP:
		_made.erase(_made.keys()[0])
	_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


static func image(data: Dictionary, house: Dictionary, px: int, detail := 2, square := true) -> Image:
	var img := Image.new()
	if img.load_svg_from_string(svg(data, house, detail, square), px / 200.0) != OK:
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _whiten(img: Image) -> void:
	var raw := img.get_data()
	for i in range(0, raw.size(), 4):
		if raw[i + 3] > 0:
			var light := (raw[i] * 0.2126 + raw[i + 1] * 0.7152 + raw[i + 2] * 0.0722) / 255.0
			raw[i + 3] = roundi(raw[i + 3] * (0.10 + 0.90 * smoothstep(0.08, 0.86, light)))
			raw[i] = 255
			raw[i + 1] = 255
			raw[i + 2] = 255
	img.set_data(img.get_width(), img.get_height(), img.has_mipmaps(), Image.FORMAT_RGBA8, raw)


## A folha do logo: só o letreiro e o nome ao lado passam da quadrada.
static func bounds(d: Dictionary, detail: int) -> Rect2:
	if detail == 0:
		return Rect2(-104, -104, 208, 208)
	match String(d.montagem):
		"lado":
			return Rect2(-150, -62, 300, 124)
		"letreiro":
			return Rect2(-136, -104, 272, 208) if String(d.moldura) != "nenhuma" else Rect2(-136, -78, 272, 156)
		"faixa", "embaixo":
			return Rect2(-118, -108, 236, 216)
	return Rect2(-118, -108, 236, 216) if "asas" in (d.enfeites as Array) or "espadas" in (d.enfeites as Array) or "louros" in (d.enfeites as Array) else Rect2(-104, -104, 208, 208)


static func svg(data: Dictionary, house: Dictionary, detail := 2, square := true) -> String:
	var d := LogoDesign.full(data)
	var c := colors(d, house)
	if square and detail == 1 and String(d.montagem) in ["letreiro", "embaixo", "lado"]:
		# Numa folha quadrada pequena o nome comprido não se lê: fica só o símbolo, grande.
		detail = 0
	var r := bounds(d, detail)
	if square and not is_equal_approx(r.size.x, r.size.y):
		var side := maxf(r.size.x, r.size.y)
		r = Rect2(r.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	var out := '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%.1f" height="200" viewBox="%.1f %.1f %.1f %.1f">' % [
		200.0 * r.size.x / r.size.y, r.position.x, r.position.y, r.size.x, r.size.y]
	var body := _defs(c) + _compose(d, house, c, detail)
	if String(d.acabamento) == "antigo" and detail > 0:
		body += '<mask id="gasto"><rect x="-160" y="-160" width="320" height="320" fill="#ffffff"/>%s</mask>' % _wear()
		body = '<g mask="url(#gasto)">%s</g>' % body
	return out + body + "</svg>"


# --- Cores -------------------------------------------------------------------------------------

static func _h(c: Color) -> String:
	return "#" + c.to_html(false)


static func _on(c: Color) -> Color:
	return Color("#F6F3EC") if c.get_luminance() < 0.46 else Color("#141418")


## A primeira destas cores que se lê em cima de `ground`.
static func _readable(ground: Color, wishes: Array, least := 2.6) -> Color:
	for w: Color in wishes:
		if UIColors.contrast(w, ground) >= least:
			return w
	return _on(ground)


static func colors(d: Dictionary, house: Dictionary) -> Dictionary:
	var c := {}
	var own := String(d.cores) == "proprias"
	var a: Color = house.c1
	var b: Color = house.c2
	if bool(d.trocadas):
		a = house.c2
		b = house.c1
	c.campo = Color(String(d.fundo)) if own else a
	c.borda = Color(String(d.cor_borda)) if own else (b if UIColors.contrast(b, a) >= 1.5 else _on(a))
	c.marca = Color(String(d.cor_simbolo)) if own else _readable(a, [b], 2.0)
	c.contorno = Color(String(d.cor_contorno)) if own else Color(INK)
	c.campo2 = Color(String(d.fundo2)) if own else (a.darkened(0.38) if a.get_luminance() > 0.12 else a.lightened(0.14))
	c.fita = Color(String(d.cor_faixa)) if own else c.borda
	c.letra = Color(String(d.cor_letra)) if own else Color(0, 0, 0, 0)
	c.propria = own
	# No desenho com volume o símbolo sombreia a partir destas duas.
	c.pal = GymLogo.palette(c.campo, c.marca)
	if own:
		c.pal.m = c.marca
	c.chapado = String(d.acabamento) in ["chapado", "antigo"]
	return c


## A cor das letras em cima de `ground`: a escolhida ou a que se lê.
static func _letter(c: Dictionary, ground: Color, wishes: Array) -> Color:
	# A cor escolhida vale, menos quando some no fundo: trocar a montagem muda o que fica atrás das letras.
	return c.letra if (c.letra as Color).a > 0.0 and UIColors.contrast(c.letra, ground) >= 1.5 else _readable(ground, wishes, 3.4)


static func _defs(c: Dictionary) -> String:
	var f: Color = c.campo
	var g: Color = c.borda
	var t: Color = c.fita
	var flat: bool = c.chapado
	var ramp := func(id: String, x: float, stops: Array) -> String:
		var out := '<linearGradient id="%s" x1="0" y1="0" x2="%.2f" y2="1">' % [id, x]
		for s: Array in stops:
			out += '<stop offset="%.2f" stop-color="%s" stop-opacity="%.2f"/>' % [s[0], _h(s[1]), (s[1] as Color).a]
		return out + "</linearGradient>"
	var out := "<defs>"
	out += ramp.call("campo", 0.0, [[0.0, f], [1.0, f]] if flat else [[0.0, f.lightened(0.16)], [0.5, f], [1.0, f.darkened(0.34)]])
	out += ramp.call("borda", 1.0, [[0.0, g], [1.0, g]] if flat else [[0.0, g.lightened(0.42)], [0.34, g], [0.62, g.darkened(0.3)], [1.0, g.lightened(0.14)]])
	out += ramp.call("fita", 0.0, [[0.0, t], [1.0, t]] if flat else [[0.0, t.lightened(0.2)], [0.55, t], [1.0, t.darkened(0.2)]])
	out += ramp.call("gls", 0.35, [[0.0, Color(1, 1, 1, 0.3)], [0.42, Color(1, 1, 1, 0.06)], [0.6, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.22)]])
	out += ramp.call("metal", 0.0, [[0.0, Color(1, 1, 1, 0.55)], [0.47, Color(1, 1, 1, 0.08)], [0.5, Color(0, 0, 0, 0.3)], [1.0, Color(1, 1, 1, 0.16)]])
	return out + "</defs>"


# --- Molduras ----------------------------------------------------------------------------------

static func frame_path(k: String) -> String:
	var ready := String((FRAMES.get(k, FRAMES.circulo) as Array)[1])
	if ready != "" or k == "nenhuma":
		return ready
	if not _paths.has(k):
		var d := ""
		match k:
			"engrenagem":
				for i in 16:
					var a := TAU * i / 16.0
					for it: Array in [[-0.115, 84.0], [-0.085, 99.0], [0.085, 99.0], [0.115, 84.0]]:
						var p := Vector2.from_angle(a + it[0]) * float(it[1])
						d += "%s%.1f %.1f" % ["M" if d == "" else "L", p.x, p.y]
				d += "Z"
			"selo", "sol":
				var n := 28 if k == "selo" else 18
				for i in n * 2:
					var p := Vector2.from_angle(TAU * i / (n * 2.0) - PI * 0.5) * (99.0 if i % 2 == 0 else (90.0 if k == "selo" else 72.0))
					d += "%s%.1f %.1f" % ["M" if i == 0 else "L", p.x, p.y]
				d += "Z"
			"flor":
				for i in 13:
					var p := Vector2.from_angle(TAU * i / 12.0) * 88.0
					d += "M%.1f %.1f" % [p.x, p.y] if i == 0 else "A23 23 0 0 1 %.1f %.1f" % [p.x, p.y]
				d += "Z"
			"estrela":
				for i in 10:
					var p := Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * (104.0 if i % 2 == 0 else 56.0) + Vector2(0, 6)
					d += "%s%.1f %.1f" % ["M" if i == 0 else "L", p.x, p.y]
				d += "Z"
		_paths[k] = d
	return _paths[k]


static var _rows := {}


## Entre que x a moldura vai, por dentro da borda, em todas as alturas de `y0` a `y1`: o texto cabe aí.
static func _chord(d: Dictionary, y0: float, y1: float) -> Vector2:
	var k := String(d.moldura)
	if k == "nenhuma":
		return Vector2(-100, 100)
	if not _rows.has(k):
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="104" height="104" viewBox="-104 -104 208 208"><path d="%s" fill="#ffffff"/></svg>' % frame_path(k))
		var rows: Array[Vector2] = []
		for y in 104:
			var span := Vector2.ZERO
			if img.get_pixel(52, y).a > 0.5:
				var a := 52
				var b := 52
				while a > 0 and img.get_pixel(a - 1, y).a > 0.5:
					a -= 1
				while b < 103 and img.get_pixel(b + 1, y).a > 0.5:
					b += 1
				span = Vector2(a * 2.0 - 104.0, b * 2.0 - 102.0)
			rows.append(span)
		_rows[k] = rows
	var inner := 1.0 - (0.0 if String(d.borda) == "sem" else lerpf(4.0, 22.0, float(d.larg_borda)) / 98.0) - 0.02
	if String(d.borda) == "fio":
		inner *= 0.92
	var out := Vector2(-100, 100)
	for y in range(clampi(roundi((y0 / inner + 104.0) * 0.5), 0, 103), clampi(roundi((y1 / inner + 104.0) * 0.5), 0, 103) + 1):
		var span: Vector2 = _rows[k][y]
		out = Vector2(maxf(out.x, span.x), minf(out.y, span.y))
	return out * inner


## A linha que cabe na moldura nesta altura, com uma folga.
static func _inside(d: Dictionary, r: Rect2) -> Rect2:
	var w := _chord(d, r.position.y, r.end.y)
	var a := maxf(r.position.x, w.x + 7.0)
	var b := minf(r.end.x, w.y - 7.0)
	return Rect2(a, r.position.y, maxf(12.0, b - a), r.size.y)


static func _box(d: Dictionary) -> Rect2:
	var b: Array = (FRAMES[d.moldura] as Array)[2]
	return Rect2(b[0] - b[2] * 0.5, b[1] - b[3] * 0.5, b[2], b[3])


## A moldura inteira: o contorno de fora, a borda, o fundo com a divisão e a estampa.
static func _frame(d: Dictionary, c: Dictionary, detail: int) -> String:
	var path := frame_path(d.moldura)
	if path == "":
		return ""
	var flat: bool = c.chapado
	var out := ""
	var edge := float(d.contorno) * 11.0 * (1.5 if detail == 0 else 1.0)
	if edge > 0.2:
		out += '<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>' % [path, _h(c.contorno), _h(c.contorno), edge]
	var style := String(d.borda)
	var wide := 0.0 if style == "sem" else lerpf(4.0, 22.0, float(d.larg_borda)) * (1.25 if detail == 0 else 1.0)
	var inner := 1.0 - wide / 98.0
	if wide > 0.0:
		out += '<path d="%s" fill="url(#borda)"/>' % path
		if not flat and detail > 0:
			out += '<path d="%s" transform="scale(0.985)" fill="none" stroke="#ffffff" stroke-opacity="0.35" stroke-width="1.3"/>' % path
		if style == "dupla" and detail > 0:
			out += '<path d="%s" transform="scale(%.4f)" fill="%s"/>' % [path, lerpf(1.0, inner, 0.34), _h(c.contorno)]
			out += '<path d="%s" transform="scale(%.4f)" fill="url(#borda)"/>' % [path, lerpf(1.0, inner, 0.6)]
		elif detail > 0 and style in ["costura", "corda", "rebites"]:
			var dash: Array = {"costura": ["7 5", 0.16, "butt"], "corda": ["%.1f %.1f" % [wide * 0.5, wide * 0.5], 0.62, "butt"], "rebites": ["0.1 %.1f" % maxf(13.0, wide * 1.5), 0.42, "round"]}[style]
			out += '<path d="%s" transform="scale(%.4f)" fill="none" stroke="%s" stroke-opacity="0.72" stroke-width="%.1f" stroke-dasharray="%s" stroke-linecap="%s"/>' % [
				path, lerpf(1.0, inner, 0.5), _h(c.contorno), maxf(1.8, wide * float(dash[1])), dash[0], dash[2]]
		# A linha escura que separa a borda do fundo.
		out += '<path d="%s" transform="scale(%.4f)" fill="%s"/>' % [path, inner, _h(c.contorno)]
		inner -= 0.022
	out += '<g transform="scale(%.4f)"><path d="%s" fill="url(#campo)"/>' % [inner, path]
	var inside := _field(d, c, detail)
	if inside != "":
		out += '<clipPath id="dentro"><path d="%s"/></clipPath><g clip-path="url(#dentro)">%s</g>' % [path, inside]
	if style == "fio" and detail > 0:
		out += '<path d="%s" transform="scale(0.92)" fill="none" stroke="%s" stroke-width="2.2"/>' % [path, _h(c.borda)]
	return out + "</g>"


static func _field(d: Dictionary, c: Dictionary, detail: int) -> String:
	var two := _h(c.campo2)
	var out := ""
	match String(d.campo):
		"metades":
			out = '<path d="M0 -110H110V110H0Z" fill="%s"/>' % two
		"quartos":
			out = '<path d="M0 -110H110V0H-110V110H0Z" fill="%s"/>' % two
		"diagonal":
			out = '<path d="M110 -110V110H-110Z" fill="%s"/>' % two
		"banda":
			out = '<path d="M-110 -72L-72 -110L110 72L72 110Z" fill="%s"/>' % two
		"pala":
			out = '<path d="M-34 -110H34V110H-34Z" fill="%s"/>' % two
		"divisa":
			out = '<path d="M-110 30L0 -36L110 30V84L0 18L-110 84Z" fill="%s"/>' % two
		"chefe":
			out = '<path d="M-110 -110H110V-48H-110Z" fill="%s"/>' % two
		"raiado":
			var rays := ""
			for k in 14:
				var a := Vector2.from_angle(TAU * k / 14.0) * 160.0
				var b := Vector2.from_angle(TAU * (k + 0.5) / 14.0) * 160.0
				rays += "M0 0L%.1f %.1fL%.1f %.1fZ" % [a.x, a.y, b.x, b.y]
			out = '<path d="%s" fill="%s" fill-opacity="0.75"/>' % [rays, two]
	if String(d.estampa) != "nenhuma" and detail > 0:
		out += '<g opacity="%.2f">%s</g>' % [float(d.forca), KitArt.mesh(d.estampa, lerpf(11.0, 34.0, float(d.tam_estampa)), 130.0, two, two, 5)]
	if not c.chapado and detail > 0:
		out += '<path d="M-110 -110H60L-60 110H-110Z" fill="#ffffff" fill-opacity="0.07"/>'
	return out


# --- Montagem ----------------------------------------------------------------------------------

static func _name(d: Dictionary, house: Dictionary) -> String:
	return String(d.nome if String(d.nome) != "" else house.get("nome", "")).to_upper()


static func _second(d: Dictionary, house: Dictionary) -> String:
	match String(d.segunda):
		"cidade":
			return String(house.get("cidade", "")).to_upper()
		"propria":
			return String(d.linha2).to_upper()
	return ""


static func initials(d: Dictionary, house: Dictionary) -> String:
	return String(d.sigla if String(d.sigla) != "" else house.get("sigla", "")).to_upper().left(5)


static func _compose(d: Dictionary, house: Dictionary, c: Dictionary, detail: int) -> String:
	var on: Array = d.enfeites
	if detail > 0 and String(d.montagem) not in ["embaixo", "lado"] and ("raios" in on or "gaiola" in on):
		# O que fica atrás aparece em volta: o resto encolhe um pouco.
		return _extras(d, c, detail, false) + '<g transform="scale(0.84)">%s</g>' % _plan(d.merged({"enfeites": on.filter(func(k: String) -> bool: return k not in ["raios", "gaiola"])}, true), house, c, detail)
	return _plan(d, house, c, detail)


static func _plan(d: Dictionary, house: Dictionary, c: Dictionary, detail: int) -> String:
	var b := _box(d)
	var mid := b.get_center()
	var least := minf(b.size.x, b.size.y)
	var plan := String(d.montagem)
	var frame := _frame(d, c, detail) + _laurel(d, c, detail)
	var back := _extras(d, c, detail, false)
	var front := _extras(d, c, detail, true)
	var words := _name(d, house)
	var second := _second(d, house) if detail == 2 else ""
	var has_mark := String(d.simbolo) != "" or String(d.figura) != ""
	if detail == 0:
		# Pequeno: a marca sozinha, do tamanho que couber.
		if plan == "sigla" or not has_mark:
			return frame + _initials(d, house, c, Rect2(mid - Vector2(b.size.x * 0.5, least * 0.34), Vector2(b.size.x, least * 0.68)), detail)
		return frame + _mark(d, c, mid, least * 1.1, detail)
	match plan:
		"simbolo":
			return back + frame + _mark(d, c, mid, least * 1.04, detail) + _free(d, house, c) + front
		"sigla":
			var out := back + frame
			var box := Rect2(b.position + Vector2(0, b.size.y * 0.2), Vector2(b.size.x, b.size.y * 0.6))
			if has_mark:
				out += _mark(d, c, Vector2(mid.x, b.position.y + b.size.y * 0.2), least * 0.46, detail)
				box = Rect2(b.position + Vector2(0, b.size.y * 0.44), Vector2(b.size.x, b.size.y * 0.38))
			box = _inside(d, box)
			out += _initials(d, house, c, box, detail)
			if detail == 2:
				out += _line(words, d, _inside(d, Rect2(b.position.x - 4.0, box.end.y + 6.0, b.size.x + 8.0, b.size.y * 0.12)), _letter(c, c.campo, [c.borda]), c, 0.0, true)
			return out + _free(d, house, c) + front
		"selo":
			return back + _seal(d, house, c, frame, words, second, detail) + _free(d, house, c) + front
		"dentro":
			if has_mark and String(d.moldura) == "ponta_baixo":
				return back + frame + _name_on_top(d, c, b, words, second, detail) + _free(d, house, c) + front
			var high := b.size.y * (0.26 if second == "" else 0.22)
			var box := Rect2(b.position.x, b.end.y - high - (b.size.y * 0.13 if second != "" else 0.0), b.size.x, high)
			var room := box.position.y - b.position.y
			var out := back + frame + _mark(d, c, Vector2(mid.x, b.position.y + room * 0.47), minf(room, b.size.x) * 1.02, detail)
			if not has_mark:
				box = Rect2(b.position.x, mid.y - b.size.y * 0.24, b.size.x, b.size.y * 0.48)
			out += _line(words, d, _inside(d, box), _letter(c, c.campo, [c.borda, c.marca]), c, 1.0)
			if second != "":
				out += _line(second, d, _inside(d, Rect2(b.position.x, box.end.y + b.size.y * 0.04, b.size.x, b.size.y * 0.09)), _letter(c, c.campo, [c.borda]), c, 0.0, true)
			return out + _free(d, house, c) + front
		"embaixo":
			var out := '<g transform="translate(0 -30) scale(0.72)">%s%s%s%s</g>' % [back, frame, _mark(d, c, mid, least * 1.04, detail), front]
			var high := 36.0 if second == "" else 28.0
			var ground := _outside(c)
			out += _line(words, d, Rect2(-112, 48 if second != "" else 52, 224, high), ground, c, 1.0, false, true)
			if second != "":
				out += _line(second, d, Rect2(-90, 84, 180, 14), ground, c, 0.0, true, true)
			return out + _free(d, house, c)
		"lado":
			var out := '<g transform="translate(-92 0) scale(0.56)">%s%s%s%s</g>' % [back, frame, _mark(d, c, mid, least * 1.04, detail), front]
			var box := Rect2(-30, -34 if second == "" else -38, 172, 68 if second == "" else 54)
			out += _line(words, d, box, _outside(c), c, 1.0, false, true, HORIZONTAL_ALIGNMENT_LEFT)
			if second != "":
				out += _line(second, d, Rect2(-30, 24, 172, 15), _outside(c), c, 0.0, true, true, HORIZONTAL_ALIGNMENT_LEFT)
			return out + _free(d, house, c)
		"letreiro":
			var bare := String(d.moldura) == "nenhuma"
			var out := back + frame
			var bar := Rect2(-130, -6, 260, 62)
			out += _mark(d, c, Vector2(mid.x, -48.0), 82.0, detail)
			if not has_mark:
				bar = Rect2(-130, -34, 260, 68)
			if bare:
				out += _line(words, d, bar.grow(-4.0), _outside(c), c, 1.0, false, true)
			else:
				out += _ribbon(String(d.fita), bar, c)
				out += _line(words, d, bar.grow_individual(-20, -11, -20, -11), _letter(c, c.fita, [c.campo]), c, 1.0)
			if second != "":
				out += _line(second, d, _inside(d, Rect2(-80, bar.end.y + 9.0, 160, 12)), _outside(c) if bare else _letter(c, c.campo, [c.borda]), c, 0.0, true, bare)
			return out + _free(d, house, c) + front
	# "faixa": o símbolo em cima e o nome na fita que atravessa a moldura.
	var out := back + frame
	var tape := Rect2(-112, b.end.y - 34.0, 224, 40)
	var room := tape.position.y - b.position.y
	var top := 0.0
	if second != "":
		top = 15.0
		out += _line(second, d, _inside(d, Rect2(mid.x - b.size.x * 0.5, b.position.y, b.size.x, 12.0)), _letter(c, c.campo, [c.borda]), c, 0.0, true)
	out += _mark(d, c, Vector2(mid.x, b.position.y + top + (room - top) * 0.5), minf(room - top, b.size.x) * 1.1, detail)
	out += _ribbon(String(d.fita), tape, c)
	var write := tape.grow_individual(-27, -9, -27, -9)
	out += _line(words, d, write, _letter(c, c.fita, [c.campo]), c, 1.0, false, false, HORIZONTAL_ALIGNMENT_CENTER, String(d.fita) == "curva")
	return out + _free(d, house, c) + front


## Moldura que afina para baixo: o nome vai na parte larga, e o símbolo embaixo, do tamanho que o bico deixa.
static func _name_on_top(d: Dictionary, c: Dictionary, b: Rect2, words: String, second: String, detail: int) -> String:
	var line := Rect2(-100, b.position.y + 4.0, 200, 32)
	var out := _line(words, d, _inside(d, line), _letter(c, c.campo, [c.borda, c.marca]), c, 1.0)
	var y := line.end.y + 3.0
	if second != "":
		out += _line(second, d, _inside(d, Rect2(-100, y, 200, 10)), _letter(c, c.campo, [c.borda]), c, 0.0, true)
		y += 12.0
	var side := 96.0 if second == "" else 84.0
	return _mark(d, c, Vector2(b.get_center().x, y + side * 0.5), side, detail) + out


## O nome em volta, entre a borda e um disco no meio.
static func _seal(d: Dictionary, house: Dictionary, c: Dictionary, frame: String, words: String, second: String, detail: int) -> String:
	var ring := float((FRAMES[d.moldura] as Array)[3])
	var b := _box(d)
	var mid := Vector2.ZERO if ring > 0.0 else b.get_center()
	if ring <= 0.0:
		ring = minf(b.size.x, b.size.y) * 0.56
	ring -= 0.0 if String(d.borda) == "sem" else lerpf(4.0, 22.0, float(d.larg_borda)) + 2.0
	if detail == 1:
		return frame + _mark(d, c, mid, ring * 1.5, detail)
	var disc := ring * 0.66
	var cap := ring * 0.19 * float(d.tam_nome)
	var band := (ring + disc) * 0.5
	var ground: Color = (c.campo as Color).darkened(0.32) if not c.propria else c.campo2
	var ink := _letter(c, ground, [c.borda, c.marca])
	var out := frame
	out += '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % [mid.x, mid.y, ring, _h(ground)]
	out += '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="url(#borda)"/>' % [mid.x, mid.y, disc + 3.5, _h(c.contorno), mid.x, mid.y, disc + 2.0]
	out += '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="url(#campo)"/>' % [mid.x, mid.y, disc - 1.0]
	if not c.chapado:
		out += '<clipPath id="disco"><circle cx="%.1f" cy="%.1f" r="%.1f"/></clipPath><path clip-path="url(#disco)" d="M-110 -110H50L-50 110H-110Z" fill="#ffffff" fill-opacity="0.07"/>' % [mid.x, mid.y, disc - 1.0]
	out += _arc(words, d, mid, band, cap, true, ink, 3.7 if second == "" else 2.9)
	if second != "":
		out += _arc(second, d, mid, band, cap * 0.82, false, ink, 1.9)
		for side: float in [-1.0, 1.0]:
			out += star(mid + Vector2(side * band, 7.0 if words.length() < 16 else 16.0), cap * 0.36, _h(ink))
	else:
		out += star(mid + Vector2(0, band), cap * 0.5, _h(ink))
	return out + _mark(d, c, mid, disc * 1.5, detail)


## A cor das letras soltas, fora da moldura: a mais clara da casa, com o contorno escuro em volta.
static func _outside(c: Dictionary) -> Color:
	if (c.letra as Color).a > 0.0 and UIColors.contrast(c.letra, c.contorno) >= 1.5:
		return c.letra
	return _readable(c.contorno, [c.borda, c.campo, c.marca], 4.5)


# --- Símbolo -----------------------------------------------------------------------------------

static func _mark(d: Dictionary, c: Dictionary, at: Vector2, side: float, detail: int) -> String:
	var pic := String(d.figura)
	if String(d.simbolo) == "" and pic == "":
		return ""
	var k := float(d.tam_simbolo) if detail > 0 else clampf(float(d.tam_simbolo), 0.85, 1.15)
	var size := side * k
	if detail > 0:
		at += Vector2(float(d.sx), float(d.sy)) * side * 0.01
	var art := ""
	if pic != "":
		art = KitArt._picture({"img": pic, "fundo": d.figura_fundo}, size)
	else:
		var style := String(d.estilo)
		if c.chapado and style == "cores":
			style = "contorno"
		var gap: Color = c.campo if String(d.moldura) != "nenhuma" else c.contorno
		art = LogoSymbols.svg(d.simbolo, style, size * 0.92, c.pal, _h(gap), _h(c.contorno), "s")
		if art.contains("url(#glss)"):
			art = art.replace("url(#glss)", "url(#gls)")
	if art == "":
		return ""
	var out := '<g transform="translate(%.1f %.1f) rotate(%.1f) scale(%s1 1)">' % [at.x, at.y, float(d.giro) if detail > 0 else 0.0, "-" if bool(d.espelhado) else ""]
	return out + art + "</g>"


# --- Letras ------------------------------------------------------------------------------------

## O traçado de uma linha com o pé em y = 0 e a maiúscula com 100 de altura: [traçado, largura].
static func _run(words: String, face: String, gap: float) -> Array:
	var got := KitArt.letters(words, face)
	var out := ""
	var i := 0
	var tall := _cap(face)
	var k := 100.0 / tall
	for row: Array in got.letras:
		out += '<path transform="translate(%.1f 0)" d="%s"/>' % [(float(row[1]) + gap * 200.0 * i), row[0]]
		i += 1
	var wide: float = float(got.largura) + gap * 200.0 * maxi(0, i - 1)
	return ['<g transform="scale(%.4f)">%s</g>' % [k, out], wide * k]


static var _caps := {}


## A altura da maiúscula de cada letra no corpo 200.
static func _cap(face: String) -> float:
	if not _caps.has(face):
		var top := 0.0
		for row: Array in KitArt.letters("H", face).letras:
			for bit: String in String(row[0]).replace("M", "L").replace("Z", "").split("L", false):
				var n := bit.split(" ", false)
				if n.size() == 2:
					top = minf(top, float(n[1]))
		_caps[face] = maxf(60.0, -top)
	return _caps[face]


## Uma palavra ou um nome dentro de `box`, do tamanho que couber: estreita até três quartos, depois encolhe, e um
## nome comprido pode sair em duas linhas. `small`: linha de apoio, sem efeito e com letras afastadas.
static func _line(words: String, d: Dictionary, box: Rect2, ink: Color, c: Dictionary, two: float, small := false, outlined := false,
		align := HORIZONTAL_ALIGNMENT_CENTER, bent := false) -> String:
	if words.strip_edges() == "":
		return ""
	var face := String(d.letra) if not small else String(d.letra2)
	var gap := float(d.espaco) + (0.1 if small else 0.0)
	if not small:
		var k := float(d.tam_nome)
		box = Rect2(box.get_center() - box.size * 0.5 * Vector2(minf(k, 1.0), k), box.size * Vector2(minf(k, 1.0), k))
		box.position.y += float(d.ny) * 0.6
	var rows := [words]
	if two > 0.0 and box.size.y > 30.0 and words.contains(" "):
		rows = _halves(words, face, gap, box)
	var out := ""
	var vao := box.size.y * 0.14
	var tall := (box.size.y - vao * (rows.size() - 1)) / rows.size()
	for i in rows.size():
		out += _put(rows[i], face, gap, Rect2(box.position.x, box.position.y + i * (tall + vao), box.size.x, tall), d, ink, c, small, outlined, align, bent)
	return out


## Uma linha ou duas, o que der a letra maior.
static func _halves(words: String, face: String, gap: float, box: Rect2) -> Array:
	var one := _fits(words, face, gap, box.size).y
	var best := [words]
	var parts := words.split(" ", false)
	for i in range(1, parts.size()):
		var a := " ".join(parts.slice(0, i))
		var b := " ".join(parts.slice(i))
		var size := Vector2(box.size.x, box.size.y * 0.43)
		var high := minf(_fits(a, face, gap, size).y, _fits(b, face, gap, size).y)
		if high > one * 1.12:
			one = high
			best = [a, b]
	return best


## [o quanto estreita, a altura da maiúscula] para caber em `size`.
static func _fits(words: String, face: String, gap: float, size: Vector2) -> Vector2:
	var wide: float = _run(words, face, gap)[1]
	var high := size.y
	var squeeze := size.x / maxf(1.0, wide * high / 100.0)
	if squeeze >= 1.0:
		return Vector2(1.0, high)
	if squeeze < 0.76:
		high *= squeeze / 0.76
		squeeze = 0.76
	return Vector2(squeeze, high)


static func _put(words: String, face: String, gap: float, box: Rect2, d: Dictionary, ink: Color, c: Dictionary, small: bool, outlined: bool, align: int, bent: bool) -> String:
	var got := _run(words, face, gap)
	var fit := _fits(words, face, gap, box.size)
	var k := fit.y / 100.0
	var wide: float = got[1] * k * fit.x
	var x := box.get_center().x - wide * 0.5
	if align == HORIZONTAL_ALIGNMENT_LEFT:
		x = box.position.x
	var y := box.get_center().y + fit.y * 0.5
	var lean := -float(d.inclina) if not small else 0.0
	var art := String(got[0])
	var place := 'transform="translate(%.1f %.1f) scale(%.4f %.4f) skewX(%.1f)"' % [x + tan(deg_to_rad(lean)) * 0.0 - tan(deg_to_rad(-lean)) * fit.y * 0.5, y, k * fit.x, k, lean]
	if bent:
		# A fita curva desce nas pontas: cada letra acompanha.
		art = _bow(words, face, gap, wide / maxf(0.01, k * fit.x))
	var fx := String(d.efeito) if not small else "liso"
	var dark := _h(c.contorno) if UIColors.contrast(c.contorno, ink) >= 2.0 else _h(_on(ink))
	var out := ""
	if outlined:
		# Solta no ar: o contorno faz o papel da moldura.
		out += '<g %s fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round">%s</g>' % [place, _h(c.contorno), _h(c.contorno), (7.5 if not small else 3.6) / k, art]
	var pale := ink.get_luminance() > 0.3
	if fx in ["sombra", "metal"]:
		out += '<g transform="translate(%.1f %.1f)" opacity="%.2f"><g %s fill="%s">%s</g></g>' % [fit.y * 0.055, fit.y * 0.075, 1.0 if pale else 0.34, place, dark if pale else "#000000", art]
	elif fx == "contorno":
		out += '<g %s fill="%s" stroke="%s" stroke-width="17" stroke-linejoin="round">%s</g>' % [place, dark, dark, art]
	out += '<g %s fill="%s">%s</g>' % [place, _h(ink), art]
	if fx == "metal":
		out += '<g %s fill="url(#metal)" opacity="%.2f">%s</g>' % [place, 1.0 if pale else 0.45, art]
	elif fx == "cortada":
		var cut := _h(c.fita if String(d.montagem) in ["faixa", "letreiro"] and String(d.moldura) != "nenhuma" else (c.contorno if outlined else c.campo))
		# Só por cima das letras: o risco não passa pelo vão entre as palavras.
		var slit := ""
		var i := 0
		var unit := 100.0 / _cap(face) * k * fit.x
		for row: Array in KitArt.letters(words, face).letras:
			var a := x + (float(row[1]) + gap * 200.0 * i) * unit - 1.0
			var b := a + float(row[2]) * unit + 2.0
			i += 1
			if String(row[0]) != "":
				var ya := y - fit.y * lerpf(0.38, 0.54, (a - x) / maxf(1.0, wide))
				var yb := y - fit.y * lerpf(0.38, 0.54, (b - x) / maxf(1.0, wide))
				slit += "M%.1f %.1fL%.1f %.1fv%.1fL%.1f %.1fZ" % [a, ya, b, yb, fit.y * 0.085, a, ya + fit.y * 0.085]
		out += '<path d="%s" fill="%s"/>' % [slit, cut]
	return out


static func _bow(words: String, face: String, gap: float, span: float) -> String:
	var got := KitArt.letters(words, face)
	var k := 100.0 / _cap(face)
	var out := ""
	var i := 0
	for row: Array in got.letras:
		var at := (float(row[1]) + gap * 200.0 * i + float(row[2]) * 0.5) * k
		var t := at / maxf(1.0, span) * 2.0 - 1.0
		out += '<path transform="translate(%.1f %.1f) rotate(%.2f) scale(%.4f) translate(%.1f 0)" d="%s"/>' % [at, t * t * 26.0 - 12.0, t * 5.5, k, -float(row[2]) * 0.5, row[0]]
		i += 1
	return out


static func _initials(d: Dictionary, house: Dictionary, c: Dictionary, box: Rect2, detail: int) -> String:
	var plain := d.duplicate()
	plain.tam_nome = clampf(float(d.tam_nome), 0.8, 1.15) if detail == 0 else d.tam_nome
	if detail == 0:
		plain.ny = 0.0
		plain.efeito = "liso"
	var ground: Color = c.campo
	var bare := String(d.moldura) == "nenhuma"
	return _line(initials(d, house), plain, box, _outside(c) if bare else _letter(c, ground, [c.marca, c.borda]), c, 0.0, false, bare)


## O nome em arco. `mid` é o raio do meio da letra e `cap` a altura dela; não passa de `most` radianos.
static func _arc(words: String, d: Dictionary, at: Vector2, mid: float, cap: float, top: bool, ink: Color, most: float) -> String:
	if words.strip_edges() == "":
		return ""
	var face := String(d.letra) if top else String(d.letra2)
	var got := KitArt.letters(words, face)
	var k := cap / _cap(face)
	var gap := (float(d.espaco) + 0.07) * 200.0
	var wide: float = (float(got.largura) + gap * maxi(0, (got.letras as Array).size() - 1)) * k
	var squeeze := 1.0
	if wide / mid > most:
		squeeze = most * mid / wide
		if squeeze < 0.74:
			k *= squeeze / 0.74
			cap *= squeeze / 0.74
			squeeze = 0.74
		wide = most * mid
	var out := ""
	var i := 0
	for row: Array in got.letras:
		var along := (float(row[1]) + gap * i + float(row[2]) * 0.5) * k * squeeze - wide * 0.5
		i += 1
		var turn := along / mid
		var foot := mid - cap * 0.5 if top else mid + cap * 0.5
		var p := at + (Vector2(sin(turn), -cos(turn)) if top else Vector2(sin(turn), cos(turn))) * foot
		out += '<path transform="translate(%.2f %.2f) rotate(%.2f) scale(%.4f %.4f) translate(%.1f 0)" d="%s"/>' % [p.x, p.y, rad_to_deg(turn if top else -turn), k * squeeze, k, -float(row[2]) * 0.5, row[0]]
	return '<g fill="%s">%s</g>' % [_h(ink), out]


# --- Fita e enfeites ---------------------------------------------------------------------------

static func _ribbon(kind: String, r: Rect2, c: Dictionary) -> String:
	var ink := _h(c.contorno)
	var dark := _h((c.fita as Color).darkened(0.42))
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := r.position.y
	var y1 := r.end.y
	var out := ""
	match kind:
		"reta":
			out = '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="3" fill="url(#fita)" stroke="%s" stroke-width="5"/>' % [x0 + 5, y0, r.size.x - 10, r.size.y, ink]
			out += '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="1.5" fill="none" stroke="%s" stroke-opacity="0.5" stroke-width="1.4"/>' % [x0 + 10, y0 + 5, r.size.x - 20, r.size.y - 10, ink]
			return out
		"inclinada":
			return '<path d="M%.1f %.1fH%.1fL%.1f %.1fH%.1fZ" fill="url(#fita)" stroke="%s" stroke-width="5" stroke-linejoin="round"/>' % [x0 + 20, y0, x1 - 4, x1 - 20, y1, x0 + 4, ink]
		"rasgada":
			var t := KitArt.torn_box(r.size.x - 10.0, r.size.y, 5)
			return '<g transform="translate(%.1f %.1f)"><path d="%s" fill="url(#fita)" stroke="%s" stroke-width="5" stroke-linejoin="round"/></g>' % [r.get_center().x, r.get_center().y, t, ink]
	# Dobrada e curva: as pontas passam por trás.
	var sag := 9.0 if kind == "curva" else 0.0
	for side: float in [-1.0, 1.0]:
		var e := x1 if side > 0.0 else x0
		var i := e - side * 27.0
		out += '<path d="M%.1f %.1fL%.1f %.1fL%.1f %.1fL%.1f %.1fL%.1f %.1fZ" fill="%s" stroke="%s" stroke-width="4.5" stroke-linejoin="round"/>' % [
			i, y0 + 9 + sag, e - side, y0 + 9 + sag, e - side * 10, r.get_center().y + 9 + sag, e - side, y1 + 9 + sag, i, y1 + 9 + sag, dark, ink]
		out += '<path d="M%.1f %.1fv9L%.1f %.1fZ" fill="%s"/>' % [i, y1 + sag - 1, i - side * 11, y1 + sag - 1, ink]
	var a := x0 + 16.0
	var b := x1 - 16.0
	var body := "M%.1f %.1fQ%.1f %.1f %.1f %.1fV%.1fQ%.1f %.1f %.1f %.1fZ" % [a, y0 + sag, (a + b) * 0.5, y0 - sag, b, y0 + sag, y1 + sag, (a + b) * 0.5, y1 - sag, a, y1 + sag]
	out += '<path d="%s" fill="url(#fita)" stroke="%s" stroke-width="4.5" stroke-linejoin="round"/>' % [body, ink]
	return out + '<path d="M%.1f %.1fQ%.1f %.1f %.1f %.1f" fill="none" stroke="#ffffff" stroke-opacity="0.35" stroke-width="1.6"/>' % [a + 4, y0 + sag + 4, (a + b) * 0.5, y0 - sag + 4, b - 4, y0 + sag + 4]


static func star(at: Vector2, r: float, ink: String) -> String:
	return '<path transform="translate(%.1f %.1f) scale(%.4f)" d="%s" fill="%s"/>' % [at.x, at.y, r / 50.0, KitArt.SHAPES.estrela[1], ink]


## O que fica atrás da moldura (`front` falso) ou por cima dela.
static func _extras(d: Dictionary, c: Dictionary, detail: int, front: bool) -> String:
	if detail == 0:
		return ""
	var on: Array = d.enfeites
	var ink := _h(c.contorno)
	var gold := _h(c.borda)
	var out := ""
	if not front:
		if "raios" in on:
			var rays := ""
			for k in 20:
				var a := TAU * k / 20.0
				rays += "M%.1f %.1fL%.1f %.1fL%.1f %.1fZ" % [cos(a - 0.15) * 62, sin(a - 0.15) * 62, cos(a) * 103, sin(a) * 103, cos(a + 0.15) * 62, sin(a + 0.15) * 62]
			out += '<path d="%s" fill="%s" stroke="%s" stroke-width="2"/>' % [rays, gold, ink]
		if "espadas" in on:
			for side: float in [-1.0, 1.0]:
				out += '<g transform="scale(%.0f 1) rotate(45)"><path d="M-6 -142L0 -152L6 -142V96H-6Z" fill="%s" stroke="%s" stroke-width="4" stroke-linejoin="round"/><path d="M0 -146V96" stroke="%s" stroke-width="1.6"/><path d="M-22 92H22V102H-22ZM-5 102H5V126H-5Z" fill="url(#borda)" stroke="%s" stroke-width="4" stroke-linejoin="round"/></g>' % [
					side, "#dfe3e8", ink, "#9aa3ad", ink]
		if "asas" in on:
			out += _wings(c)
		if "gaiola" in on:
			out += '<path d="%s" fill="%s"/><path d="%s" transform="scale(0.95)" fill="none" stroke="%s" stroke-width="5"/>' % [FRAMES.octogono[1], ink, FRAMES.octogono[1], gold]
		return out
	if "coroa" in on:
		out += '<g transform="translate(0 -88) scale(0.52)"><path d="%s" fill="%s" stroke="%s" stroke-width="14" stroke-linejoin="round"/><path d="%s" fill="%s"/></g>' % [KitArt.SHAPES.coroa[1], ink, ink, KitArt.SHAPES.coroa[1], gold]
	if "estrelas" in on:
		var n := int(d.estrelas)
		for k in n:
			var t := k - (n - 1) * 0.5
			var at := Vector2(t * 21.0, -95.0 + absf(t) * absf(t) * 2.2)
			out += star(at, 12.5, ink) + star(at, 9.5, gold)
	return out


static func _laurel(d: Dictionary, c: Dictionary, detail: int) -> String:
	if detail == 0 or not "louros" in (d.enfeites as Array):
		return ""
	var out := ""
	for side: float in [-1.0, 1.0]:
		var leaves := ""
		for k in 9:
			var a := deg_to_rad(104.0 + k * 15.5)
			var p := Vector2(cos(a), sin(a)) * 99.0
			leaves += '<path transform="translate(%.1f %.1f) rotate(%.1f)" d="M0 -15C9 -7 9 7 0 15C-9 7 -9 -7 0 -15Z"/>' % [p.x, p.y, rad_to_deg(a) + 28.0]
		out += '<g transform="scale(%.0f 1)" fill="%s" stroke="%s" stroke-width="2.6">%s</g>' % [side, _h(c.borda), _h(c.contorno), leaves]
	return out


static func _wings(c: Dictionary) -> String:
	var ink := _h(c.contorno)
	var out := ""
	for side: float in [-1.0, 1.0]:
		var one := ""
		for k in 6:
			var y := -56.0 + k * 19.0
			var far := 116.0 - k * 9.5
			var d := "M30 %.1fC60 %.1f %.1f %.1f %.1f %.1fC%.1f %.1f %.1f %.1f 30 %.1fZ" % [y, y - 8, far - 20, y - 26, far, y - 30 + k * 4, far - 4, y - 8 + k * 2, 74.0, y + 14, y + 19]
			one += '<path d="%s" fill="url(#borda)" stroke="%s" stroke-width="3.4" stroke-linejoin="round"/>' % [d, ink]
		out += '<g transform="scale(%.0f 1)">%s</g>' % [side, one]
	return out


# --- Peças soltas ------------------------------------------------------------------------------

## As camadas do jogador, por cima de tudo. As medidas delas são em centésimos da folha.
static func _free(d: Dictionary, house: Dictionary, c: Dictionary) -> String:
	var out := ""
	var i := 0
	for l: Dictionary in d.camadas:
		i += 1
		if bool(l.oculta):
			continue
		var art := ""
		if l.tipo == "simbolo":
			art = LogoSymbols.svg(l.simbolo, l.estilo, float(l.tam) * 92.0, GymLogo.palette(Color(String(l.cor2)), Color(String(l.cor))), l.cor2, l.cor2, "c%d" % i).replace("url(#glsc%d)" % i, "url(#gls)")
		else:
			var given := {"nome": initials(d, house), "pais": "BRA"}
			art = KitArt.piece(l, 100 + i, given)
		if art != "":
			out += '<g transform="translate(%.1f %.1f) rotate(%.1f) scale(%.3f 1)" opacity="%.3f">%s</g>' % [float(l.x) * 2.0 - 100.0, float(l.y) * 2.0 - 100.0, float(l.giro), float(l.larg), float(l.alfa), art]
	return out


static var _worn := ""


static func _wear() -> String:
	if _worn == "":
		var r := RandomNumberGenerator.new()
		r.seed = 41
		for k in 46:
			_worn += '<path d="%s"/>' % KitArt.splash(r.randi() % 900, r.randf_range(0.8, 5.5), Vector2(r.randf_range(-112, 112), r.randf_range(-108, 108)))
		for k in 16:
			var a := Vector2(r.randf_range(-110, 110), r.randf_range(-105, 105))
			var b := a + Vector2.from_angle(r.randf_range(-0.5, 0.2)) * r.randf_range(14, 52)
			_worn += '<path d="M%.1f %.1fL%.1f %.1fL%.1f %.1fZ"/>' % [a.x, a.y, (a.x + b.x) * 0.5, (a.y + b.y) * 0.5 - r.randf_range(0.6, 1.8), b.x, b.y]
	return '<g fill="#000000">%s</g>' % _worn
