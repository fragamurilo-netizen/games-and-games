class_name GameEmblem
extends RefCounted
## O emblema do jogo (1.54): o octógono com o canto vermelho e o azul acolchoados, aro de aço com
## parafusos, a lona de noite com estrelas, fachos de luz e o alambrado, a lua dourada com crateras
## e, na frente dela, o punho com a luva de MMA. Sai em SVG (lado 512) e o jogo rasteriza no
## tamanho de cada tela (`texture`); `tools/gera_emblema.gd` grava os PNG do ícone e da abertura.

const RED := Color("#C21F2B")
const BLUE := Color("#2457A6")
const GOLD_HI := Color("#FBE3A0")
const GOLD := Color("#E2B24C")
const GOLD_LO := Color("#A8741F")
const STEEL := Color("#C9CDD3")
const INK := Color("#0B0C10")
## Raio de fora no quadro de 512 (o desenho ocupa 94% da textura, como a `BrandLogo` espera).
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


static func _h(c: Color) -> String:
	return "#" + c.to_html(false)


static func _oct(r: float, cx: float = 256.0, cy: float = 256.0) -> String:
	var d := ""
	for k in 8:
		var a := PI / 8.0 + k * TAU / 8.0
		d += ("M" if k == 0 else " L") + " %.2f %.2f" % [cx + cos(a) * r, cy + sin(a) * r]
	return d + " Z"


static func _oct_pt(r: float, k: int) -> Vector2:
	var a := PI / 8.0 + k * TAU / 8.0
	return Vector2(256.0 + cos(a) * r, 256.0 + sin(a) * r)


## A lua crescente: círculo de centro `c` e raio `r` menos o círculo de centro `c2` e raio `r2`.
static func _crescent(c: Vector2, r: float, c2: Vector2, r2: float) -> String:
	var dv := c2 - c
	var dist := dv.length()
	var a := (r * r - r2 * r2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(0.0, r * r - a * a))
	var mid := c + dv * (a / dist)
	var n := Vector2(-dv.y, dv.x) / dist
	var p1 := mid + n * h
	var p2 := mid - n * h
	# Arco de fora (o grande) de p1 a p2, e volta por dentro pelo arco do círculo que corta.
	return "M %.2f %.2f A %.2f %.2f 0 1 1 %.2f %.2f A %.2f %.2f 0 0 0 %.2f %.2f Z" % [p1.x, p1.y, r, r, p2.x, p2.y, r2, r2, p1.x, p1.y]


static func _sparkle(x: float, y: float, s: float, op: float) -> String:
	var d := "M %.1f %.1f Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f Z" % [
		x, y - s, x, y, x + s, y, x, y, x, y + s, x, y, x - s, y, x, y, x, y - s]
	return '<path d="%s" fill="#FFFFFF" fill-opacity="%.2f"/>' % [d, op]


const MOON_C := Vector2(226.0, 240.0)
const MOON_R := 112.0
const MOON_CUT := Vector2(282.0, 198.0)
const MOON_CUT_R := 96.0


## Só o punho (para recortar a folga em volta dele na versão de uma cor). `grow`: largura do
## contorno a mais, em unidades do quadro de 512.
static func fist_mask_svg(grow: float) -> String:
	var d: Dictionary = GymLogoArt.ICON_DEF["punho"]
	return ('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512"><g transform="rotate(-10 322 304) translate(240 222) scale(1.64)">'
		+ '<path d="%s" fill="#FFFFFF" stroke="#FFFFFF" stroke-width="%.2f" stroke-linejoin="round"/></g></svg>' % [d["sil"], grow / 1.64])


static func svg(mono: bool = false) -> String:
	var s := PackedStringArray()
	s.append('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">')
	var moon := _crescent(MOON_C, MOON_R, MOON_CUT, MOON_CUT_R)
	var fist := _fist_svg(mono)
	if mono:
		# Uma cor só (ícone monocromático do Android): o aro, a lua e o punho.
		s.append('<path d="%s %s" fill="#FFFFFF" fill-rule="evenodd"/>' % [_oct(R), _oct(R * 0.78)])
		s.append('<path d="%s" fill="#FFFFFF"/>' % moon)
		s.append(fist)
		s.append("</svg>")
		return "".join(s)
	s.append("<defs>")
	s.append('<linearGradient id="steel" x1="0" y1="0" x2="0.4" y2="1"><stop offset="0" stop-color="#F4F6F8"/><stop offset="0.3" stop-color="%s"/><stop offset="0.55" stop-color="#7C828C"/><stop offset="0.8" stop-color="#D5D9DE"/><stop offset="1" stop-color="#5D626B"/></linearGradient>' % _h(STEEL))
	s.append('<linearGradient id="red" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="0.5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_h(RED.lightened(0.25)), _h(RED), _h(RED.darkened(0.45))])
	s.append('<linearGradient id="blue" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="0.5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_h(BLUE.lightened(0.25)), _h(BLUE), _h(BLUE.darkened(0.45))])
	s.append('<radialGradient id="night" cx="0.5" cy="0.32" r="0.75"><stop offset="0" stop-color="#2B3A5E"/><stop offset="0.55" stop-color="#121A2C"/><stop offset="1" stop-color="#05070C"/></radialGradient>')
	s.append('<radialGradient id="moon" cx="0.32" cy="0.3" r="0.85"><stop offset="0" stop-color="%s"/><stop offset="0.45" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>' % [_h(GOLD_HI), _h(GOLD), _h(GOLD_LO)])
	s.append('<radialGradient id="halo" cx="0.5" cy="0.5" r="0.5"><stop offset="0.55" stop-color="%s" stop-opacity="0.16"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % [_h(GOLD), _h(GOLD)])
	s.append('<radialGradient id="rimr" cx="0.12" cy="0.5" r="0.45"><stop offset="0" stop-color="%s" stop-opacity="0.35"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % [_h(RED), _h(RED)])
	s.append('<radialGradient id="rimb" cx="0.88" cy="0.5" r="0.45"><stop offset="0" stop-color="%s" stop-opacity="0.38"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % [_h(BLUE), _h(BLUE)])
	s.append('<linearGradient id="beam" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.16"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>')
	s.append('<linearGradient id="gls" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.30"/><stop offset="0.42" stop-color="#FFFFFF" stop-opacity="0.06"/><stop offset="0.6" stop-color="#000000" stop-opacity="0"/><stop offset="1" stop-color="#000000" stop-opacity="0.22"/></linearGradient>')
	s.append('<clipPath id="canvas"><path d="%s"/></clipPath>' % _oct(170.0))
	s.append('<clipPath id="left"><rect x="0" y="0" width="256" height="512"/></clipPath><clipPath id="right"><rect x="256" y="0" width="256" height="512"/></clipPath>')
	s.append('<clipPath id="moonclip"><path d="%s"/></clipPath>' % moon)
	s.append("</defs>")
	# Contorno, aro de aço e o filete de luz.
	s.append('<path d="%s" fill="%s"/>' % [_oct(R + 8.0), _h(INK)])
	s.append('<path d="%s" fill="url(#steel)"/>' % _oct(R))
	s.append('<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.6" stroke-width="2"/>' % _oct(R - 2.0))
	s.append('<path d="%s" fill="%s"/>' % [_oct(R - 10.0), _h(INK)])
	# Os acolchoados: vermelho à esquerda, azul à direita, com costura e as emendas nos cantos.
	var pads := "%s %s" % [_oct(R - 13.0), _oct(186.0)]
	s.append('<g clip-path="url(#left)"><path d="%s" fill="url(#red)" fill-rule="evenodd"/></g>' % pads)
	s.append('<g clip-path="url(#right)"><path d="%s" fill="url(#blue)" fill-rule="evenodd"/></g>' % pads)
	s.append('<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.38" stroke-width="2" stroke-dasharray="7 6"/>' % _oct(R - 21.0))
	s.append('<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.32" stroke-width="2" stroke-dasharray="7 6"/>' % _oct(194.0))
	s.append('<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.22" stroke-width="5"/>' % _oct(R - 34.0))
	for k in 8:
		var a := _oct_pt(R - 13.0, k)
		var b := _oct_pt(186.0, k)
		s.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-opacity="0.75" stroke-width="3"/>' % [a.x, a.y, b.x, b.y, _h(INK)])
	# A emenda branca dos dois cantos, em cima e embaixo.
	for y0: Array in [[256.0 - R + 12.0, 256.0 - 184.0], [256.0 + 184.0, 256.0 + R - 12.0]]:
		s.append('<rect x="247" y="%.1f" width="18" height="%.1f" fill="%s"/><rect x="250" y="%.1f" width="12" height="%.1f" fill="#F1F0EC"/>' % [y0[0], y0[1] - y0[0], _h(INK), y0[0], y0[1] - y0[0]])
	# Parafusos nas oito pontas do aro.
	for k in 8:
		var p := _oct_pt(R - 5.0, k)
		s.append('<circle cx="%.1f" cy="%.1f" r="7" fill="%s"/><circle cx="%.1f" cy="%.1f" r="5.4" fill="#9AA0A8"/><circle cx="%.1f" cy="%.1f" r="2.2" fill="#FFFFFF" fill-opacity="0.8"/>' % [p.x, p.y, _h(INK), p.x, p.y, p.x - 1.6, p.y - 1.8])
		s.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.6"/>' % [p.x - 3.2, p.y + 3.2, p.x + 3.2, p.y - 3.2, _h(INK)])
	# A lona de noite.
	s.append('<path d="%s" fill="%s"/>' % [_oct(186.0), _h(INK)])
	s.append('<path d="%s" fill="url(#steel)"/>' % _oct(180.0))
	s.append('<path d="%s" fill="url(#night)"/>' % _oct(170.0))
	s.append('<g clip-path="url(#canvas)">')
	# Fachos de luz cruzando de cima.
	s.append('<path d="M 150 60 L 196 60 L 380 460 L 250 460 Z" fill="url(#beam)"/>')
	s.append('<path d="M 362 60 L 316 60 L 132 460 L 262 460 Z" fill="url(#beam)"/>')
	# O alambrado na parte de baixo, sumindo para cima.
	s.append('<g stroke="#9FB3D9" stroke-width="1.4" fill="none">')
	for k in 22:
		var x := -100.0 + k * 34.0
		var op := 0.10
		s.append('<line x1="%.1f" y1="520" x2="%.1f" y2="220" stroke-opacity="%.2f"/><line x1="%.1f" y1="520" x2="%.1f" y2="220" stroke-opacity="%.2f"/>' % [x, x + 300.0, op, x + 300.0, x, op])
	s.append("</g>")
	# Estrelas.
	var stars := [[330, 120, 10.0, 0.95], [376, 168, 6.0, 0.8], [292, 96, 5.0, 0.7], [400, 236, 5.0, 0.6], [356, 92, 4.0, 0.6],
		[120, 120, 5.0, 0.6], [104, 372, 4.0, 0.45], [254, 112, 3.6, 0.55], [410, 300, 3.4, 0.45], [150, 96, 3.4, 0.5]]
	for st: Array in stars:
		s.append(_sparkle(float(st[0]), float(st[1]), float(st[2]), float(st[3])))
	# A luz dos dois cantos na lona.
	s.append('<rect x="0" y="0" width="512" height="512" fill="url(#rimr)"/><rect x="0" y="0" width="512" height="512" fill="url(#rimb)"/>')
	# O brilho da lua.
	s.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="url(#halo)"/>' % [MOON_C.x, MOON_C.y, MOON_R * 1.35])
	s.append("</g>")
	# A lua: contorno, ouro, crateras e a luz da borda.
	s.append('<path d="%s" fill="none" stroke="%s" stroke-width="9" stroke-linejoin="round"/>' % [moon, _h(INK)])
	s.append('<path d="%s" fill="url(#moon)"/>' % moon)
	s.append('<g clip-path="url(#moonclip)">')
	for cr: Array in [[150, 230, 16, 12], [176, 300, 11, 9], [205, 340, 18, 12], [140, 280, 7, 6], [196, 196, 8, 6], [250, 352, 9, 6], [168, 160, 10, 8]]:
		s.append('<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="%s" fill-opacity="0.32"/><ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="%s" fill-opacity="0.35"/>' % [
			cr[0], cr[1], cr[2], cr[3], _h(GOLD_LO), cr[0] + 1, cr[1] + 2, int(cr[2] * 0.7), int(cr[3] * 0.6), _h(GOLD_HI)])
	s.append('<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.55" stroke-width="5" transform="translate(4 4)"/>' % moon)
	s.append('<rect x="0" y="0" width="512" height="512" fill="url(#gls)"/>')
	s.append("</g>")
	s.append(fist)
	s.append("</svg>")
	return "".join(s)


## O punho com a luva vermelha, na frente da lua (o mesmo desenho do símbolo das academias).
static func _fist_svg(mono: bool) -> String:
	var p := {"m": RED, "mid": RED.darkened(0.2), "shade": RED.darkened(0.35), "deep": RED.darkened(0.6), "light": RED.lightened(0.45),
		"ink": INK, "acc": GOLD, "white": Color.WHITE, "gold": GOLD, "c1": Color("#121A2C")}
	if mono:
		var w := Color.WHITE
		p = {"m": w, "mid": w, "shade": w, "deep": w, "light": w, "ink": w, "acc": w, "white": w, "gold": w, "c1": w}
		var d: Dictionary = GymLogoArt.ICON_DEF["punho"]
		return '<g transform="rotate(-10 322 304) translate(%.1f %.1f) scale(%.3f)"><path d="%s" fill="#FFFFFF"/></g>' % [240.0, 222.0, 1.64, d["sil"]]
	return '<g transform="rotate(-10 322 304)">%s</g>' % GymLogo._icon_svg("punho", p, 322.0, 304.0, 164.0)
