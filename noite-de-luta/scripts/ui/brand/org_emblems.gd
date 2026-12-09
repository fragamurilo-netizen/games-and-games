class_name OrgEmblems
extends RefCounted
## Emblemas das organizações e campeonatos (1.54, refeitos sobre os da 1.25): cada um é um SVG
## montado aqui e rasterizado pelo Godot, com contorno grosso, aro de metal, campo com luz,
## sombra e brilho, como as marcas de liga de verdade (tudo inventado).
##
## - Imperium FC (Europa): escudo azul, louros, a coluna romana e a coroa, estrelas no chefe.
## - Condor FC (América do Sul): losango verde, os Andes com neve, o sol e o condor de asas abertas.
## - Frontier FC (América do Norte): distintivo de xerife de sete pontas, montanhas e horizonte.
## - Savanna FC (África): hexágono com o pôr do sol em raios, a acácia, o capim e os pássaros.
## - Lotus FC (Ásia): círculo carmim, o sol nascente e a flor de lótus dourada em três camadas.
## - Southern Cross FC (Oceania): o Cruzeiro do Sul no céu e a onda com a espiral (koru).
## - Contender Series: estrela facetada dourada entre louros, no preto, com a faixa.
## - Liga Global de Combate (o topo sem o nome do UFC): o globo com o octógono.
##
## As séries regionais e a organização inventada do presidente usam as molduras de liga
## (`league_texture`): louros, estrela, cinturão e escudo com coroa, com o símbolo das academias
## (GymLogo) no meio.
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

## As molduras de liga (regionais e organização do presidente).
const LEAGUE_FRAMES := ["louros", "estrela", "cinturao", "coroa"]
## O símbolo das séries regionais pelo nome (além das palavras das academias).
const SERIES_ICONS := {
	"amazônia": "felino", "nordeste": "raio", "paulista": "punho", "pampa": "touro", "proving": "elmo", "cagefront": "punho",
	"desert": "escorpiao", "lone star": "touro", "kingdom": "coroa", "northern": "lobo", "celtic": "espadas", "wojowników": "elmo",
	"sztorm": "raio", "klec": "punho", "bars": "felino", "kavkaz": "montanha", "ural": "montanha", "hexa": "punho", "german": "aguia",
	"tenka": "kabuto", "shinsei": "kabuto", "hanbit": "fenix", "great wall": "dragao", "siam": "tigre", "azteca": "aguia",
	"norte": "lobo", "ironbark": "punho", "steppe": "aguia", "colchis": "espadas", "kozak": "espadas", "naija": "leao",
	"highveld": "leao", "inti": "fenix", "delta": "tubarao", "nordic": "elmo", "falcons": "aguia", "turon": "tigre",
	"fight night": "raio", "arena": "elmo", "desafio": "punho", "combat": "espadas", "cage series": "punho", "noite de gala": "coroa",
}

static var _fonts := {}
static var _cache := {}


static func has(key: String) -> bool:
	return KEYS.has(key)


static func word(key: String) -> String:
	return String(WORD.get(key, ""))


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
		k = clampf(ci.get_viewport().get_screen_transform().get_scale().x * ci.get_global_transform_with_canvas().get_scale().y, 1.0, 3.0) * 1.25
	return clampi(int(ceil(h * k / 32.0)) * 32, 32, 640)


## O emblema rasterizado com `px` de altura (a largura é 1,2 vez). `mono`: branco, com o alfa
## guardando o desenho pela claridade.
static func texture(key: String, px: int, c1: Color, c2: Color, mono: bool = false) -> Texture2D:
	return _tex("%s|%d|%s|%s|%s" % [key, px, c1.to_html(false), c2.to_html(false), mono], svg(key, c1, c2), px, mono)


## Emblema de liga (série regional, organização do presidente): moldura `frame`, símbolo `icon`.
static func league_texture(icon: String, frame: String, c1: Color, c2: Color, px: int, mono: bool = false) -> Texture2D:
	return _tex("L|%s|%s|%d|%s|%s|%s" % [icon, frame, px, c1.to_html(false), c2.to_html(false), mono], league_svg(icon, frame, c1, c2), px, mono)


## A marca gravada na placa do cinturão de campeão (branca, para o ouro tingir): a LGC quando o
## topo não usa o nome do UFC, a liga do presidente na organização inventada; null no UFC.
static func belt_logo(w: GameWorld) -> Texture2D:
	if w == null:
		return null
	if w.is_president():
		var t := w.user_team()
		if t == null or w.plays_ufc():
			return null
		var st := GymLogo.style_of(t)
		return league_texture(GymLogo.icon_of(t), st if GymLogo.is_league(st) else "louros", t.color1, t.color2, 160, true)
	if Promotions.licensed():
		return null
	var o: Dictionary = Promotions.ORGS["lgc"]
	return texture("lgc", 160, Color(String(o["c1"])), Color(String(o["c2"])), true)


static func _tex(cache_key: String, src: String, px: int, mono: bool) -> Texture2D:
	if _cache.has(cache_key):
		return _cache[cache_key]
	if _cache.size() > 160:
		_cache.clear()
	var img := Image.new()
	var tex: Texture2D = null
	if img.load_svg_from_string(src, float(px) / 200.0) == OK:
		img.convert(Image.FORMAT_RGBA8)
		if mono:
			for y in img.get_height():
				for x in img.get_width():
					var p := img.get_pixel(x, y)
					if p.a > 0.0:
						img.set_pixel(x, y, Color(1, 1, 1, p.a * (0.3 + 0.7 * p.get_luminance())))
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_cache[cache_key] = tex
	return tex


# --- Peças comuns ----------------------------------------------------------------------------

static func _h(c: Color) -> String:
	return "#" + c.to_html(false)


static func _open() -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="200" viewBox="0 0 240 200">'


static func _defs(c1: Color, c2: Color) -> String:
	var s := "<defs>"
	s += '<linearGradient id="fld" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="0.55" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_h(c1.lightened(0.2)), _h(c1), _h(c1.darkened(0.38))]
	s += '<radialGradient id="glow" cx="0.5" cy="0.4" r="0.62"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>' % [_h(c1.lightened(0.25)), _h(c1.darkened(0.35))]
	s += '<linearGradient id="met" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="%s"/><stop offset="0.35" stop-color="%s"/><stop offset="0.6" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_h(c2.lightened(0.45)), _h(c2), _h(c2.darkened(0.3)), _h(c2.lightened(0.15))]
	s += '<linearGradient id="gold" x1="0" y1="0" x2="0.3" y2="1"><stop offset="0" stop-color="#FCE7A8"/><stop offset="0.45" stop-color="#E0B04A"/><stop offset="1" stop-color="#9C6B1B"/></linearGradient>'
	s += '<linearGradient id="steel" x1="0" y1="0" x2="0.4" y2="1"><stop offset="0" stop-color="#F4F6F8"/><stop offset="0.3" stop-color="#C9CDD3"/><stop offset="0.55" stop-color="#7C828C"/><stop offset="0.8" stop-color="#D5D9DE"/><stop offset="1" stop-color="#5D626B"/></linearGradient>'
	s += '<linearGradient id="gls" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.30"/><stop offset="0.42" stop-color="#FFFFFF" stop-opacity="0.06"/><stop offset="0.6" stop-color="#000000" stop-opacity="0"/><stop offset="1" stop-color="#000000" stop-opacity="0.22"/></linearGradient>'
	s += '<linearGradient id="band" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_h(c1.darkened(0.15)), _h(c1.darkened(0.5))]
	return s + "</defs>"


const INK := "#0D0E12"


## Contorno + aro (gradiente `rim`) + filete claro + campo: a base de toda moldura fechada.
static func _plate(d_out: String, d_rim: String, d_in: String, rim: String, field: String) -> String:
	var s := '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/>' % [d_out, INK, INK]
	s += '<path d="%s" fill="%s"/>' % [d_rim, rim]
	s += '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.4" stroke-width="1.3"/>' % d_rim
	s += '<path d="%s" fill="%s"/><path d="%s" fill="%s"/>' % [d_in, INK, d_in, field]
	return s


static func _clip(id: String, d: String, body: String) -> String:
	return '<clipPath id="%s"><path d="%s"/></clipPath><g clip-path="url(#%s)">%s</g>' % [id, d, id, body]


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


static func _circle(c: Vector2, r: float) -> String:
	return "M %.1f %.1f A %.1f %.1f 0 1 0 %.1f %.1f A %.1f %.1f 0 1 0 %.1f %.1f Z" % [c.x - r, c.y, r, r, c.x + r, c.y, r, r, c.x - r, c.y]


static func _star_pts(c: Vector2, ro: float, ri: float, n: int = 5, rot: float = -PI * 0.5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := rot + PI * float(i) / float(n)
		pts.append(c + Vector2(cos(a), sin(a)) * (ro if i % 2 == 0 else ri))
	return pts


static func _star(c: Vector2, ro: float, col: String, n: int = 5, ri_k: float = 0.42) -> String:
	return '<path d="%s" fill="%s"/>' % [_poly(_star_pts(c, ro, ro * ri_k, n)), col]


## Estrela facetada (cada ponta com um lado claro e um escuro), com contorno.
static func _faceted_star(c: Vector2, ro: float, light: String, dark: String, n: int = 5) -> String:
	var pts := _star_pts(c, ro, ro * 0.42, n)
	var s := '<path d="%s" fill="%s" stroke="%s" stroke-width="5" stroke-linejoin="round"/>' % [_poly(pts), INK, INK]
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		s += '<path d="M %.1f %.1f L %.1f %.1f L %.1f %.1f Z" fill="%s"/>' % [c.x, c.y, a.x, a.y, b.x, b.y, light if i % 2 == 0 else dark]
	return s


## Raios de luz do centro (bem fracos).
static func _rays(c: Vector2, r: float, n: int, col: String = "#FFFFFF", op: float = 0.07) -> String:
	var d := ""
	for k in n:
		var a0 := TAU * float(k) / float(n)
		var a1 := a0 + TAU / float(n) * 0.5
		d += "M %.1f %.1f L %.1f %.1f L %.1f %.1f Z " % [c.x, c.y, c.x + cos(a0) * r, c.y + sin(a0) * r, c.x + cos(a1) * r, c.y + sin(a1) * r]
	return '<path d="%s" fill="%s" fill-opacity="%.2f"/>' % [d, col, op]


static func _rivet(x: float, y: float, r: float) -> String:
	return '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="url(#steel)"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="#FFFFFF" fill-opacity="0.75"/>' % [
		x, y, r + 1.0, INK, x, y, r, x - r * 0.3, y - r * 0.35, r * 0.36]


## Folha de louro (elipse pontuda) na direção `ang`.
static func _leaf(base: Vector2, ang: float, ln: float, wd: float) -> String:
	var dv := Vector2(cos(ang), sin(ang))
	var n := Vector2(-dv.y, dv.x)
	var tip := base + dv * ln
	var c1 := base + dv * ln * 0.3 + n * wd
	var c2 := base + dv * ln * 0.75 + n * wd * 0.8
	var c3 := base + dv * ln * 0.75 - n * wd * 0.8
	var c4 := base + dv * ln * 0.3 - n * wd
	return "M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f Z" % [base.x, base.y, c1.x, c1.y, c2.x, c2.y, tip.x, tip.y, c3.x, c3.y, c4.x, c4.y, base.x, base.y]


## Ramo de louro dos dois lados de `c`, em arco de raio `rad`, de `a0` (embaixo) a `a1` (em cima),
## em graus a partir de baixo. Folhas com contorno, luz e a nervura.
static func _laurel(c: Vector2, rad: float, a0: float, a1: float, leaves: int, fill: String, leaf_k: float = 1.0) -> String:
	var under := ""
	var over := ""
	for side: float in [-1.0, 1.0]:
		var stem := ""
		for i in leaves:
			var t := float(i) / float(leaves - 1)
			var a := deg_to_rad(lerpf(a0, a1, t))
			var p := c + Vector2(side * sin(a) * rad, cos(a) * rad)
			var tang := Vector2(side * cos(a), -sin(a)).angle()
			stem += ("M" if i == 0 else " L") + " %.1f %.1f" % [p.x, p.y]
			var ln := rad * 0.3 * leaf_k * (1.0 - 0.25 * t)
			var wd := ln * 0.36
			for out: float in [0.75, -0.4]:
				var lf := _leaf(p, tang - side * out, ln, wd)
				under += '<path d="%s" fill="%s" stroke="%s" stroke-width="3.2" stroke-linejoin="round"/>' % [lf, INK, INK]
				over += '<path d="%s" fill="%s"/>' % [lf, fill]
				var dv := Vector2(cos(tang - side * out), sin(tang - side * out))
				over += '<path d="M %.1f %.1f L %.1f %.1f" stroke="#000000" stroke-opacity="0.25" stroke-width="0.9"/>' % [p.x, p.y, p.x + dv.x * ln * 0.8, p.y + dv.y * ln * 0.8]
		under += '<path d="%s" fill="none" stroke="%s" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>' % [stem, INK]
		over += '<path d="%s" fill="none" stroke="%s" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>' % [stem, fill]
	return under + over


## Faixa de cetim com as pontas dobradas (como a dos logos das academias).
static func _ribbon(x0: float, x1: float, y: float, h: float, fill: String, dark: String) -> String:
	var s := ""
	var mid := (x0 + x1) * 0.5
	for sd: float in [-1.0, 1.0]:
		var xe := x0 if sd < 0.0 else x1
		var xi := xe - sd * 22.0
		var tail := "M %.1f %.1f L %.1f %.1f L %.1f %.1f L %.1f %.1f L %.1f %.1f Z" % [xi, y + 8.0, xe + sd * 6.0, y + 8.0, xe - sd * 4.0, y + h * 0.5 + 8.0, xe + sd * 6.0, y + h + 8.0, xi, y + h + 8.0]
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="4" stroke-linejoin="round"/>' % [tail, dark, INK]
		s += '<path d="M %.1f %.1f L %.1f %.1f L %.1f %.1f Z" fill="%s"/>' % [xi, y + h, xi, y + h + 8.0, xi + sd * 10.0, y + h, INK]
	var x0i := x0 + 14.0
	var x1i := x1 - 14.0
	var body := "M %.1f %.1f Q %.1f %.1f %.1f %.1f L %.1f %.1f Q %.1f %.1f %.1f %.1f Z" % [x0i, y, mid, y - 6.0, x1i, y, x1i, y + h, mid, y + h - 6.0, x0i, y + h]
	s += '<path d="%s" fill="%s" stroke="%s" stroke-width="4" stroke-linejoin="round"/>' % [body, fill, INK]
	s += '<path d="M %.1f %.1f Q %.1f %.1f %.1f %.1f" fill="none" stroke="#FFFFFF" stroke-opacity="0.4" stroke-width="2"/>' % [x0i + 4.0, y + 4.0, mid, y - 2.0, x1i - 4.0, y + 4.0]
	return s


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
	return _open() + _defs(c1, c2) + body + "</svg>"


const SHIELD := "M 36 8 L 204 8 L 204 92 C 204 142 168 174 120 196 C 72 174 36 142 36 92 Z"
const SHIELD_RIM := "M 42 14 L 198 14 L 198 92 C 198 138 164 168 120 189 C 76 168 42 138 42 92 Z"
const SHIELD_IN := "M 49 21 L 191 21 L 191 92 C 191 133 160 161 120 181 C 80 161 49 133 49 92 Z"


static func _imperium(c1: Color, c2: Color) -> String:
	var gold := "url(#met)"
	var s := _plate(SHIELD, SHIELD_RIM, SHIELD_IN, gold, "url(#fld)")
	var inner := '<path d="M 49 21 L 191 21 L 191 46 L 49 46 Z" fill="%s" fill-opacity="0.6"/>' % _h(c1.darkened(0.5))
	inner += _rays(Vector2(120, 104), 140.0, 22)
	# A grade de losangos fraca do campo (como o tecido de um estandarte).
	for k in 12:
		var x := 10.0 + k * 22.0
		inner += '<path d="M %.1f 46 L %.1f 200 M %.1f 46 L %.1f 200" stroke="#FFFFFF" stroke-opacity="0.05" stroke-width="1"/>' % [x, x + 90.0, x + 90.0, x]
	s += _clip("shc", SHIELD_IN, inner)
	s += '<path d="M 49 46 L 191 46" stroke="%s" stroke-width="2"/>' % _h(c2)
	for k in 5:
		s += _star(Vector2(80.0 + k * 20.0, 33.5), 6.0, _h(c2))
	# Louros em volta da coluna.
	s += _laurel(Vector2(120, 104), 56.0, 28.0, 150.0, 7, gold)
	# A coluna: capitel com volutas, fuste com caneluras, base. Contorno primeiro.
	var col := "M 96 66 L 144 66 L 144 74 L 138 74 L 136 80 L 134 80 L 134 136 L 138 136 L 140 142 L 146 142 L 146 152 L 94 152 L 94 142 L 100 142 L 102 136 L 106 136 L 106 80 L 104 80 L 102 74 L 96 74 Z"
	s += '<path d="%s" fill="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/>' % [col, INK, INK]
	s += '<path d="%s" fill="%s"/>' % [col, gold]
	for x: float in [96.0, 144.0]:
		s += '<circle cx="%.1f" cy="70" r="5" fill="%s" stroke="%s" stroke-width="2.5"/><circle cx="%.1f" cy="70" r="1.8" fill="%s"/>' % [x, gold, INK, x, INK]
	for k in 4:
		var x := 110.0 + k * 6.7
		s += '<path d="M %.1f 82 L %.1f 134" stroke="#000000" stroke-opacity="0.35" stroke-width="2.2"/><path d="M %.1f 82 L %.1f 134" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1"/>' % [x, x, x + 1.8, x + 1.8]
	s += '<path d="M 134 80 L 134 136 L 128 136 L 128 80 Z" fill="#000000" fill-opacity="0.22"/>'
	# A coroa de cinco pontas com pérolas.
	var crown := "M 98 58 L 96 38 L 106 48 L 113 32 L 120 46 L 127 32 L 134 48 L 144 38 L 142 58 Z"
	s += '<path d="%s" fill="%s" stroke="%s" stroke-width="5" stroke-linejoin="round"/><path d="%s" fill="%s"/>' % [crown, INK, INK, crown, gold]
	s += '<path d="M 98 52 L 142 52 L 142 58 L 98 58 Z" fill="#000000" fill-opacity="0.25"/>'
	for p: Vector2 in [Vector2(96, 37), Vector2(113, 31), Vector2(127, 31), Vector2(144, 37)]:
		s += '<circle cx="%.1f" cy="%.1f" r="3.4" fill="#FFFFFF" stroke="%s" stroke-width="2"/>' % [p.x, p.y, INK]
	s += '<path d="M 120 50 L 116.5 54.5 L 120 59 L 123.5 54.5 Z" fill="#D7263D" stroke="%s" stroke-width="1.5"/>' % INK
	s += _clip("shg", SHIELD_IN, '<rect x="0" y="0" width="240" height="200" fill="url(#gls)"/>')
	return s


static func _condor(c1: Color, c2: Color) -> String:
	var d_out := "M 120 2 L 236 100 L 120 198 L 4 100 Z"
	var d_rim := "M 120 10 L 226 100 L 120 190 L 14 100 Z"
	var d_in := "M 120 20 L 214 100 L 120 180 L 26 100 Z"
	var s := _plate(d_out, d_rim, d_in, "url(#met)", "url(#glow)")
	var sun := _h(c2)
	var inner := '<circle cx="120" cy="96" r="44" fill="%s" fill-opacity="0.9"/>' % sun
	inner += _rays(Vector2(120, 96), 120.0, 26, sun, 0.18)
	# Os Andes: duas camadas, a de trás mais clara, com neve.
	inner += '<path d="M 20 132 L 58 96 L 74 108 L 100 76 L 122 100 L 140 84 L 170 112 L 186 100 L 222 132 Z" fill="%s"/>' % _h(c1.lightened(0.25))
	inner += '<path d="M 100 76 L 92 88 L 98 86 L 103 91 L 108 84 Z M 140 84 L 134 92 L 139 91 L 143 95 L 147 90 Z M 58 96 L 52 102 L 57 101 L 61 104 Z" fill="#FFFFFF" fill-opacity="0.9"/>'
	inner += '<path d="M 20 150 L 52 122 L 78 136 L 108 112 L 138 134 L 168 116 L 222 150 L 222 200 L 20 200 Z" fill="%s"/>' % _h(c1.darkened(0.35))
	s += _clip("dic", d_in, inner)
	# O condor de frente, asas abertas com as primárias separadas como dedos.
	var bird := "#14161A"
	var wing := "M 116 92 C 104 80 88 72 70 70 C 56 69 44 72 30 78 L 40 82 L 30 88 L 42 90 L 34 97 L 47 97 L 42 104 L 56 101 L 54 108 L 68 102 C 82 104 98 106 116 110 Z"
	var tail := "M 112 136 L 104 152 L 112 150 L 116 158 L 120 150 Z"
	var body := "M 120 84 C 112 84 108 92 108 104 C 108 120 112 132 120 140 Z"
	var parts := ""
	for g: String in ['<g>', '<g transform="translate(240 0) scale(-1 1)">']:
		parts += g + '<path d="%s" fill="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/><path d="%s" fill="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/><path d="%s" fill="%s" stroke="%s" stroke-width="6"/></g>' % [wing, INK, INK, tail, INK, INK, body, INK, INK]
	for g: String in ['<g>', '<g transform="translate(240 0) scale(-1 1)">']:
		parts += g + '<path d="%s" fill="%s"/><path d="%s" fill="%s"/><path d="%s" fill="%s"/>' % [wing, bird, tail, bird, body, bird]
		# A faixa branca das asas e as penas em traço.
		parts += '<path d="M 112 96 C 98 90 84 86 66 84 C 76 92 92 98 112 102 Z" fill="#F1F0EC"/>'
		parts += '<path d="M 46 80 C 60 78 74 80 86 84 M 52 90 C 64 90 76 92 88 94 M 60 98 C 70 98 80 100 92 102" stroke="#FFFFFF" stroke-opacity="0.25" stroke-width="1.3" fill="none"/>'
		parts += "</g>"
	# A gola branca, a cabeça careca e o bico.
	parts += '<ellipse cx="120" cy="84" rx="15" ry="9" fill="#F4F2EC" stroke="%s" stroke-width="4"/>' % INK
	parts += '<path d="M 112 80 C 112 66 128 66 128 80 C 128 84 124 86 120 86 C 116 86 112 84 112 80 Z" fill="#9C3B2E" stroke="%s" stroke-width="4"/>' % INK
	parts += '<path d="M 120 76 L 126 82 L 120 90 L 116 82 Z" fill="%s" stroke="%s" stroke-width="2"/>' % [sun, INK]
	parts += '<circle cx="116" cy="75" r="1.6" fill="#FFFFFF"/><circle cx="124" cy="75" r="1.6" fill="#FFFFFF"/>'
	s += parts
	s += _clip("dig", d_in, '<rect x="0" y="0" width="240" height="200" fill="url(#gls)"/>')
	return s


static func _frontier(c1: Color, c2: Color) -> String:
	var c := Vector2(120, 100)
	# Distintivo de xerife: estrela de sete pontas com bolinhas nas pontas.
	var pts := _star_pts(c, 96.0, 70.0, 7)
	var s := '<path d="%s" fill="%s" stroke="%s" stroke-width="8" stroke-linejoin="round"/>' % [_poly(pts), INK, INK]
	for i in range(0, pts.size(), 2):
		s += '<circle cx="%.1f" cy="%.1f" r="9" fill="%s"/>' % [pts[i].x, pts[i].y, INK]
	s += '<path d="%s" fill="url(#steel)"/>' % _poly(_star_pts(c, 92.0, 66.0, 7))
	for i in range(0, pts.size(), 2):
		s += '<circle cx="%.1f" cy="%.1f" r="6.5" fill="url(#steel)"/><circle cx="%.1f" cy="%.1f" r="2.4" fill="#FFFFFF" fill-opacity="0.8"/>' % [pts[i].x, pts[i].y, pts[i].x - 1.8, pts[i].y - 2.0]
	s += '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.45" stroke-width="1.4"/>' % _poly(_star_pts(c, 86.0, 61.0, 7))
	# O miolo: anel vermelho com rebites e o campo azul.
	s += '<circle cx="120" cy="100" r="64" fill="%s"/><circle cx="120" cy="100" r="60" fill="%s"/>' % [INK, _h(c2)]
	s += '<circle cx="120" cy="100" r="60" fill="url(#gls)"/>'
	for k in 12:
		var a := TAU * k / 12.0
		s += _rivet(120.0 + cos(a) * 55.0, 100.0 + sin(a) * 55.0, 1.8)
	var d_in := _circle(c, 49.0)
	s += '<path d="%s" fill="%s"/><path d="%s" fill="url(#glow)"/>' % [_circle(c, 51.0), INK, d_in]
	var inner := _rays(Vector2(120, 104), 70.0, 18)
	inner += '<path d="M 66 118 L 88 92 L 98 102 L 116 78 L 136 102 L 146 94 L 174 118 Z" fill="#F1F0EC"/>'
	inner += '<path d="M 116 78 L 108 90 L 114 88 L 118 93 L 122 86 L 126 90 Z" fill="#FFFFFF"/><path d="M 116 78 L 136 102 L 146 94 L 174 118 L 128 118 L 124 98 Z" fill="#000000" fill-opacity="0.18"/>'
	for k in 3:
		inner += '<rect x="60" y="%.1f" width="120" height="6" fill="%s"/>' % [122.0 + k * 11.0, _h(c2)]
	inner += _faceted_star(Vector2(120, 66), 13.0, "#FFFFFF", "#C9CDD3")
	s += _clip("fic", d_in, inner)
	return s


static func _savanna(c1: Color, c2: Color) -> String:
	var d_out := _ngon(Vector2(120, 100), 100.0, 6, 0.0, 1.16)
	var d_rim := _ngon(Vector2(120, 100), 93.0, 6, 0.0, 1.16)
	var d_in := _ngon(Vector2(120, 100), 84.0, 6, 0.0, 1.16)
	var s := _plate(d_out, d_rim, d_in, "url(#met)", "url(#fld)")
	var inner := '<rect x="0" y="0" width="240" height="200" fill="#F6B33E" fill-opacity="0.35"/>'
	inner += _rays(Vector2(120, 112), 140.0, 30, "#FFE08A", 0.28)
	inner += '<circle cx="120" cy="112" r="40" fill="#FFD36B"/><circle cx="120" cy="112" r="34" fill="#FFE7A3"/>'
	# As faixas do sol cortadas pelo horizonte.
	for k in 3:
		inner += '<rect x="70" y="%.1f" width="100" height="3" fill="%s" fill-opacity="0.5"/>' % [100.0 + k * 8.0, _h(c1)]
	var dark := _h(c2)
	# O capim e o chão.
	inner += '<path d="M 0 128 C 40 122 80 124 120 128 C 160 132 200 126 240 124 L 240 200 L 0 200 Z" fill="%s"/>' % dark
	var grass := ""
	for k in 26:
		var x := 30.0 + k * 7.0
		grass += "M %.1f 128 L %.1f %.1f L %.1f 128 " % [x, x + 2.0, 118.0 - float(k % 3) * 3.0, x + 4.0]
	inner += '<path d="%s" fill="%s"/>' % [grass, dark]
	# A acácia: tronco que se abre e a copa achatada.
	inner += '<path d="M 146 130 C 148 116 146 104 140 94 L 144 94 C 150 102 152 110 152 116 C 156 108 162 100 170 96 L 172 98 C 164 104 158 112 156 130 Z" fill="%s"/>' % dark
	inner += '<path d="M 112 92 C 116 82 132 78 150 80 C 166 76 184 80 194 88 C 186 94 170 94 156 92 C 140 96 124 96 112 92 Z" fill="%s"/>' % dark
	inner += '<path d="M 120 88 C 136 86 160 86 186 87" stroke="#FFFFFF" stroke-opacity="0.12" stroke-width="2" fill="none"/>'
	# Três pássaros.
	for b: Vector2 in [Vector2(74, 70), Vector2(88, 62), Vector2(96, 74)]:
		inner += '<path d="M %.1f %.1f q 4 -4 8 0 q 4 -4 8 0" fill="none" stroke="%s" stroke-width="2" stroke-linecap="round"/>' % [b.x, b.y, dark]
	inner += '<rect x="0" y="0" width="240" height="200" fill="url(#gls)"/>'
	s += _clip("sic", d_in, inner)
	return s


static func _lotus(c1: Color, c2: Color) -> String:
	var c := Vector2(120, 100)
	var s := _plate(_circle(c, 99.0), _circle(c, 93.0), _circle(c, 82.0), "url(#met)", "url(#glow)")
	# O aro com o friso de pontos.
	for k in 40:
		var a := TAU * k / 40.0
		s += '<circle cx="%.1f" cy="%.1f" r="1.6" fill="%s" fill-opacity="0.7"/>' % [120.0 + cos(a) * 87.5, 100.0 + sin(a) * 87.5, _h(c1.darkened(0.3))]
	var gold := "url(#met)"
	var inner := _rays(Vector2(120, 112), 110.0, 24, _h(c2), 0.12)
	inner += '<circle cx="120" cy="96" r="38" fill="%s" fill-opacity="0.35"/>' % _h(c2)
	# A água.
	for k in 3:
		var y := 142.0 + k * 10.0
		var w := 70.0 - k * 14.0
		inner += '<path d="M %.1f %.1f q %.1f -5 %.1f 0 t %.1f 0 t %.1f 0 t %.1f 0" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % [120.0 - w, y, w * 0.25, w * 0.5, w * 0.5, w * 0.5, w * 0.5, _h(c2)]
	s += _clip("lic", _circle(c, 82.0), inner)
	# A flor: três camadas de pétalas, de trás para a frente.
	var base := Vector2(120, 134)
	var under := ""
	var over := ""
	for layer: Array in [[[-1.45, 54.0], [1.45, 54.0], [-1.0, 64.0], [1.0, 64.0]], [[-0.55, 74.0], [0.55, 74.0]], [[0.0, 86.0]]]:
		for pk: Array in layer:
			var ang := -PI * 0.5 + float(pk[0]) * 0.72
			var lf := _leaf(base, ang, float(pk[1]), float(pk[1]) * 0.27)
			under += '<path d="%s" fill="%s" stroke="%s" stroke-width="5" stroke-linejoin="round"/>' % [lf, INK, INK]
			under += '<path d="%s" fill="%s"/>' % [lf, gold]
			var dv := Vector2(cos(ang), sin(ang))
			under += '<path d="M %.1f %.1f L %.1f %.1f" stroke="#000000" stroke-opacity="0.28" stroke-width="1.6"/>' % [base.x + dv.x * 10.0, base.y + dv.y * 10.0, base.x + dv.x * float(pk[1]) * 0.8, base.y + dv.y * float(pk[1]) * 0.8]
			under += '<path d="%s" fill="#FFFFFF" fill-opacity="0.18" transform="translate(%.1f %.1f) scale(0.6) translate(%.1f %.1f)"/>' % [lf, base.x, base.y, -base.x, -base.y]
	s += under + over
	s += '<path d="M 94 136 C 104 142 136 142 146 136 C 140 146 100 146 94 136 Z" fill="%s" stroke="%s" stroke-width="3"/>' % [gold, INK]
	s += _clip("lig", _circle(c, 82.0), '<rect x="0" y="0" width="240" height="200" fill="url(#gls)"/>')
	return s


static func _cross(c1: Color, c2: Color) -> String:
	var c := Vector2(120, 100)
	var s := _plate(_circle(c, 99.0), _circle(c, 93.0), _circle(c, 82.0), "url(#met)", "url(#fld)")
	var ink := _h(c2)
	var inner := '<rect x="0" y="0" width="240" height="120" fill="#06121C" fill-opacity="0.35"/>'
	# Estrelinhas do fundo.
	for st: Array in [[70, 52, 1.6], [92, 36, 1.2], [160, 44, 1.4], [176, 70, 1.2], [64, 92, 1.2], [150, 30, 1.0], [184, 96, 1.0]]:
		inner += '<circle cx="%d" cy="%d" r="%.1f" fill="#FFFFFF" fill-opacity="0.7"/>' % [st[0], st[1], st[2]]
	# A onda com a espiral (koru) e a espuma.
	var wave := "M 30 150 C 50 130 70 124 92 128 C 112 132 118 150 108 160 C 100 168 88 162 90 152 C 92 144 102 146 102 152 C 110 142 100 134 90 136 C 74 140 66 156 70 170 C 90 172 130 170 150 160 C 170 150 190 146 214 150 L 214 200 L 30 200 Z"
	inner += '<path d="%s" fill="%s" stroke="%s" stroke-width="4" stroke-linejoin="round"/>' % [wave, ink, INK]
	inner += '<path d="M 120 168 C 140 160 162 154 190 156" fill="none" stroke="%s" stroke-width="3" stroke-opacity="0.5"/>' % _h(c1)
	inner += '<path d="M 40 160 C 60 150 80 150 96 158" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-opacity="0.5"/>'
	inner += '<rect x="0" y="0" width="240" height="200" fill="url(#gls)"/>'
	s += _clip("cic", _circle(c, 82.0), inner)
	# O Cruzeiro do Sul: quatro estrelas de sete pontas e a pequena.
	for st: Array in [[Vector2(122, 38), 15.0], [Vector2(118, 112), 16.0], [Vector2(80, 76), 13.0], [Vector2(156, 66), 12.0], [Vector2(138, 92), 7.0]]:
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/>' % [_poly(_star_pts(st[0], st[1], st[1] * 0.45, 7)), ink, INK]
		s += '<path d="%s" fill="#FFFFFF" fill-opacity="0.5"/>' % _poly(_star_pts(st[0] - Vector2(0, st[1] * 0.12), st[1] * 0.45, st[1] * 0.2, 7))
	return s


static func _contender(c1: Color, c2: Color) -> String:
	var c := Vector2(120, 96)
	var s := '<circle cx="120" cy="96" r="94" fill="%s"/><circle cx="120" cy="96" r="88" fill="url(#gold)"/>' % INK
	s += '<circle cx="120" cy="96" r="88" fill="none" stroke="#FFFFFF" stroke-opacity="0.45" stroke-width="1.3"/>'
	s += '<circle cx="120" cy="96" r="80" fill="%s"/>' % INK
	s += '<circle cx="120" cy="96" r="77" fill="%s"/>' % _h(c2.lightened(0.08))
	s += _clip("kic", _circle(c, 77.0), _rays(c, 90.0, 28, "#E0B04A", 0.12) + '<circle cx="120" cy="96" r="77" fill="url(#gls)"/>')
	s += _laurel(Vector2(120, 100), 60.0, 30.0, 140.0, 6, "url(#gold)")
	s += _faceted_star(Vector2(120, 92), 44.0, "#FCE7A8", "#B88424")
	s += _ribbon(26.0, 214.0, 152.0, 26.0, "url(#gold)", "#7A5414")
	return s


static func _lgc(c1: Color, c2: Color) -> String:
	var oct := func(r: float) -> String: return _ngon(Vector2(120, 100), r, 8, PI / 8.0)
	var s := _plate(oct.call(99.0), oct.call(92.0), oct.call(80.0), "url(#steel)", "url(#glow)")
	# O acolchoado vermelho entre o aro e o miolo.
	s += '<path d="%s %s" fill="%s" fill-rule="evenodd"/>' % [oct.call(88.0), oct.call(80.0), _h(c1)]
	for k in 8:
		var a := PI / 8.0 + k * TAU / 8.0
		s += _rivet(120.0 + cos(a) * 95.0, 100.0 + sin(a) * 95.0, 2.6)
	var d_in: String = oct.call(76.0)
	s += '<path d="%s" fill="%s"/>' % [d_in, _h(c2.lightened(0.06))]
	var inner := _rays(Vector2(120, 100), 100.0, 24, _h(c1), 0.14)
	# O globo: meridianos e paralelos em vermelho, com a luz de cima.
	inner += '<circle cx="120" cy="100" r="54" fill="%s"/><circle cx="120" cy="100" r="50" fill="%s"/>' % [INK, _h(c1)]
	inner += '<circle cx="120" cy="100" r="50" fill="url(#gls)"/>'
	var lines := ""
	for k in 5:
		var rx := 50.0 * cos(k * PI / 10.0)
		lines += '<ellipse cx="120" cy="100" rx="%.1f" ry="50" fill="none"/>' % rx
	for y: float in [-34.0, -17.0, 0.0, 17.0, 34.0]:
		var hw := sqrt(50.0 * 50.0 - y * y)
		lines += '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>' % [120.0 - hw, 100.0 + y, 120.0 + hw, 100.0 + y]
	inner += '<g stroke="%s" stroke-width="2.4" stroke-opacity="0.8">%s</g>' % [INK, lines]
	# A faixa que cruza o globo.
	inner += '<path d="M 50 118 C 90 96 150 96 190 82 L 190 96 C 150 110 90 110 50 132 Z" fill="%s" stroke="%s" stroke-width="3"/>' % [_h(c2), INK]
	inner += '<path d="M 52 122 C 92 100 150 100 188 87" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1.4" fill="none"/>'
	for k in 3:
		inner += _star(Vector2(98.0 + k * 22.0, 103.0 - k * 5.0), 4.6, "#FFFFFF")
	s += _clip("gic", d_in, inner)
	return s


# --- Molduras de liga (séries regionais e a organização do presidente) ------------------------

## O símbolo de uma série regional pelo nome.
static func series_icon(series: String) -> String:
	var n := series.to_lower()
	for k: String in SERIES_ICONS:
		if n.contains(k):
			return String(SERIES_ICONS[k])
	return GymLogo.icon_for_name(series)


static func series_frame(series: String) -> String:
	return String(LEAGUE_FRAMES[absi(series.hash() / 3) % LEAGUE_FRAMES.size()])


## Onde vão as letras da sigla (em 0..1 da largura e da altura) em cada moldura de liga.
static func league_band(frame: String) -> Rect2:
	match frame:
		"louros":
			return Rect2(0.22, 0.75, 0.56, 0.13)
		"estrela":
			return Rect2(0.2, 0.76, 0.6, 0.13)
		"cinturao":
			return Rect2(0.3, 0.73, 0.4, 0.11)
		"coroa":
			return Rect2(0.2, 0.75, 0.6, 0.13)
	return Rect2(0.25, 0.75, 0.5, 0.13)


static func league_svg(icon: String, frame: String, c1: Color, c2: Color) -> String:
	var p := GymLogo.palette(c1, c2)
	var trim: Color = p["c2"]
	# Acabamento quase preto vira metal escuro sem brilho: nas ligas, o aro fica dourado.
	if trim.get_luminance() < 0.12:
		trim = Color("#D3A94A")
	var s := _open() + _defs(c1, trim)
	var place := Vector3(120, 92, 100)
	match frame:
		"louros":
			# Octógono com a coroa de louros dourada em volta e três estrelas em cima.
			s += _laurel(Vector2(120, 104), 92.0, 26.0, 150.0, 9, "url(#gold)", 0.8)
			var oct := func(r: float) -> String: return _ngon(Vector2(120, 96), r, 8, PI / 8.0)
			s += _plate(oct.call(74.0), oct.call(68.0), oct.call(58.0), "url(#met)", "url(#glow)")
			s += _clip("lgr", oct.call(58.0), _rays(Vector2(120, 96), 80.0, 18))
			for k in 3:
				s += _star(Vector2(98.0 + k * 22.0, 12.0 + absf(k - 1.0) * 4.0), 7.5, INK) + _star(Vector2(98.0 + k * 22.0, 12.0 + absf(k - 1.0) * 4.0), 5.6, "url(#gold)")
			place = Vector3(120, 92, 92)
			s += "%ICON%"
			s += _ribbon(44.0, 196.0, 148.0, 26.0, "url(#met)", _h(trim.darkened(0.45)))
		"estrela":
			# Estrela de cinco pontas de metal com o miolo redondo.
			var pts := _star_pts(Vector2(120, 98), 100.0, 52.0, 5)
			s += '<path d="%s" fill="%s" stroke="%s" stroke-width="8" stroke-linejoin="round"/>' % [_poly(pts), INK, INK]
			s += '<path d="%s" fill="url(#met)"/>' % _poly(_star_pts(Vector2(120, 98), 94.0, 49.0, 5))
			var inner_pts := _star_pts(Vector2(120, 98), 94.0, 49.0, 5)
			for i in inner_pts.size():
				var a := inner_pts[i]
				var b := inner_pts[(i + 1) % inner_pts.size()]
				if i % 2 == 1:
					s += '<path d="M 120 98 L %.1f %.1f L %.1f %.1f Z" fill="#000000" fill-opacity="0.18"/>' % [a.x, a.y, b.x, b.y]
			s += '<circle cx="120" cy="98" r="56" fill="%s"/><circle cx="120" cy="98" r="52" fill="url(#steel)"/><circle cx="120" cy="98" r="46" fill="%s"/><circle cx="120" cy="98" r="44" fill="url(#glow)"/>' % [INK, INK]
			s += _clip("lgs", _circle(Vector2(120, 98), 44.0), _rays(Vector2(120, 98), 60.0, 16))
			place = Vector3(120, 94, 80)
			s += "%ICON%"
			s += _ribbon(36.0, 204.0, 150.0, 26.0, "url(#met)", _h(trim.darkened(0.45)))
		"cinturao":
			# A placa de cinturão: correia de couro, placas laterais e a placa grande no meio.
			s += '<path d="M 0 74 L 240 74 L 240 128 L 0 128 Z" fill="%s"/><path d="M 2 78 L 238 78 L 238 124 L 2 124 Z" fill="#1E1E24"/>' % INK
			s += '<path d="M 2 82 L 238 82 M 2 120 L 238 120" stroke="#FFFFFF" stroke-opacity="0.3" stroke-width="1.2" stroke-dasharray="4 3"/>'
			for x: float in [26.0, 214.0]:
				s += '<path d="%s" fill="%s"/><path d="%s" fill="url(#gold)"/>' % [_ngon(Vector2(x, 101), 26.0, 6, 0.0, 0.9), INK, _ngon(Vector2(x, 101), 22.0, 6, 0.0, 0.9)]
				s += '<circle cx="%.1f" cy="101" r="9" fill="%s"/><circle cx="%.1f" cy="101" r="7" fill="url(#glow)"/>' % [x, INK, x]
			var plate := "M 120 4 C 150 4 176 14 190 34 C 200 48 204 66 204 100 C 204 134 200 152 190 166 C 176 186 150 196 120 196 C 90 196 64 186 50 166 C 40 152 36 134 36 100 C 36 66 40 48 50 34 C 64 14 90 4 120 4 Z"
			s += '<path d="%s" fill="%s" stroke="%s" stroke-width="6"/>' % [plate, INK, INK]
			s += '<path d="%s" fill="url(#gold)" transform="translate(120 100) scale(0.95) translate(-120 -100)"/>' % plate
			s += '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.5" stroke-width="1.4" transform="translate(120 100) scale(0.95) translate(-120 -100)"/>' % plate
			for k in 16:
				var a := TAU * k / 16.0
				s += '<circle cx="%.1f" cy="%.1f" r="2.6" fill="#FFFFFF" stroke="%s" stroke-width="1.2"/>' % [120.0 + cos(a) * 76.0, 100.0 + sin(a) * 86.0, INK]
			s += '<ellipse cx="120" cy="96" rx="62" ry="68" fill="%s"/><ellipse cx="120" cy="96" rx="58" ry="64" fill="url(#glow)"/>' % INK
			s += '<clipPath id="lgc2"><ellipse cx="120" cy="96" rx="58" ry="64"/></clipPath><g clip-path="url(#lgc2)">%s</g>' % _rays(Vector2(120, 96), 80.0, 18)
			place = Vector3(120, 88, 88)
			s += "%ICON%"
			s += '<rect x="70" y="144" width="100" height="24" rx="3" fill="%s"/><rect x="73" y="147" width="94" height="18" rx="2" fill="url(#met)"/>' % INK
		"coroa":
			# Escudo com a coroa em cima e as faixas diagonais.
			var sh := "M 40 40 L 200 40 L 200 104 C 200 148 168 176 120 196 C 72 176 40 148 40 104 Z"
			var rim := "M 46 46 L 194 46 L 194 104 C 194 144 164 170 120 189 C 76 170 46 144 46 104 Z"
			var inn := "M 53 53 L 187 53 L 187 104 C 187 139 160 163 120 181 C 80 163 53 139 53 104 Z"
			s += _plate(sh, rim, inn, "url(#met)", "url(#fld)")
			var stripes := ""
			for k in 4:
				var x0 := 20.0 + k * 52.0
				stripes += '<path d="M %.1f 200 L %.1f 40 L %.1f 40 L %.1f 200 Z" fill="#000000" fill-opacity="0.12"/>' % [x0, x0 + 60.0, x0 + 76.0, x0 + 16.0]
			s += _clip("lgk", inn, stripes + _rays(Vector2(120, 104), 120.0, 18))
			var crown := "M 78 44 L 72 10 L 94 28 L 108 2 L 120 24 L 132 2 L 146 28 L 168 10 L 162 44 Z"
			s += '<path d="%s" fill="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/><path d="%s" fill="url(#gold)"/>' % [crown, INK, INK, crown]
			s += '<path d="M 78 36 L 162 36 L 162 44 L 78 44 Z" fill="#000000" fill-opacity="0.25"/>'
			for pt: Vector2 in [Vector2(72, 9), Vector2(108, 2), Vector2(132, 2), Vector2(168, 9)]:
				s += '<circle cx="%.1f" cy="%.1f" r="4.2" fill="#FFFFFF" stroke="%s" stroke-width="2"/>' % [pt.x, pt.y, INK]
			for k in 3:
				s += '<path d="M %.1f 31 L %.1f 35.5 L %.1f 40 L %.1f 35.5 Z" fill="#D7263D" stroke="%s" stroke-width="1.4"/>' % [100.0 + k * 20.0, 96.0 + k * 20.0, 100.0 + k * 20.0, 104.0 + k * 20.0, INK]
			place = Vector3(120, 104, 92)
			s += "%ICON%"
			s += _ribbon(26.0, 214.0, 150.0, 26.0, "url(#met)", _h(trim.darkened(0.45)))
	s = s.replace("%ICON%", GymLogo._icon_svg(icon, p, place.x, place.y, place.z))
	return s + "</svg>"
