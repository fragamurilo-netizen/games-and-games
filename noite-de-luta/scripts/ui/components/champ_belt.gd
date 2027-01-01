class_name ChampBelt
extends Control
## Cinturão de campeão por cima do ombro do retrato. Desde a 4.63 é a foto do cinturão 3D da casa (BeltStudio):
## o couro dobra por cima do ombro e a placa desce pelo peito, cortada pela beira do quadro como nas fotos
## oficiais. Fica num nó filho do Portrait (o material do retrato não pega aqui).
##
## Sem placa de vídeo (testes) vale o desenho antigo: `ChampBelt.draw_plate` e as peças dela também servem a quem
## desenha joia, chanfro e costura em qualquer CanvasItem.
##
## `mirror`: espelha (o retrato do corner azul, virado para a esquerda).

const GOLD_HI := Color("#FBE7A6")
const GOLD := Color("#D6A846")
const GOLD_LO := Color("#7A5418")
const CHROME_HI := Color("#F4F5F7")
const CHROME := Color("#A9AEB6")
const CHROME_LO := Color("#4B4F57")
const LEATHER := Color("#121214")
const LEATHER_HI := Color("#3A3A40")
## Marca gravada no centro da placa (null: estrela).
var logo: Texture2D = null
## Miolo dos cinturões sem marca: a pedra do centro.
var gem := Color("#C8102E")
var mirror := false:
	set(v):
		mirror = v
		queue_redraw()
## Corte fechado do retrato (Portrait.zoom); o desenho já é do quadro visível.
var zoom := 1.0
var profile := false
## Pacote da casa (OrgLook) e o jeito dela (BeltDesigns.of): sem isto o cinturão é o da liga do topo.
var look: Dictionary = {}:
	set(v):
		look = v
		queue_redraw()
var kind := ""
var _shown := false
var _photo: Texture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s < 20.0:
		return
	if BeltStudio.available():
		_draw_photo(s)
		return
	var o := (size - Vector2(s, s)) * 0.5
	var base := Transform2D.IDENTITY
	if mirror:
		base = Transform2D(0.0, Vector2(-1, 1), 0.0, Vector2(size.x, 0))
	draw_set_transform_matrix(base)
	# A tira de couro atravessa o peito na diagonal, do canto de baixo até o alto do ombro.
	var p0 := o + Vector2(-0.10, 1.0) * s
	var p1 := o + Vector2(0.58, 0.78) * s
	var dir := (p1 - p0).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	draw_strap(self, p0, p1, s * 0.08, s)
	var ang := dir.angle()
	# Placa lateral em cima do ombro e a placa central grande no canto de baixo.
	draw_side_plate(self, p0.lerp(p1, 0.84), s * 0.06, ang)
	draw_plate(self, p0.lerp(p1, 0.42) - nrm * s * 0.01, s * 0.165, ang, logo, gem, base)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Onde a dobra do couro encosta no ombro (fração do lado, a partir do meio do quadro), a inclinação e a largura da
## foto. Nunca passa na frente do rosto. A ficha e os cartazes mostram a placa maior.
const ON_SHOULDER := {false: [Vector2(0.335, 0.165), 0.50, 0.49], true: [Vector2(0.342, 0.148), 0.53, 0.535]}


func _draw_photo(s: float) -> void:
	var at: Array = ON_SHOULDER[profile]
	# Na ficha o cinturão fica à esquerda de quem olha; nos quadros pequenos, à direita. O espelho troca.
	var right := profile == mirror
	var side := 1.0 if right else -1.0
	var wide := s * float(at[2])
	var dense := maxf(1.0, get_global_transform_with_canvas().get_scale().x * get_viewport().get_screen_transform().get_scale().x)
	var photo := BeltStudio.photo(look if not look.is_empty() else top_look(), {"shot": "ombro_dir" if right else "ombro", "px": roundi(wide * dense), "kind": kind})
	if photo == null:
		BeltStudio.wait(self)
		return
	_photo = photo
	if not _shown:
		_shown = true
		self_modulate.a = 0.0
		create_tween().tween_property(self, ^"self_modulate:a", 1.0, 0.18)
	var tall := wide * float(photo.get_height()) / maxf(1.0, float(photo.get_width()))
	var spot: Vector2 = size * 0.5 + Vector2(side * (at[0] as Vector2).x, (at[0] as Vector2).y) * s
	draw_set_transform(spot, side * float(at[1]), Vector2.ONE)
	var r := Rect2(-wide * 0.5, 0, wide, tall)
	# Sombra de contato no peito: três passadas para a beira sair macia.
	for i in 3:
		var d := s * (0.006 + 0.006 * float(i))
		draw_texture_rect(photo, Rect2(r.position + Vector2(-side * d * 0.5, d), r.size), false, Color(0, 0, 0, 0.26))
	draw_texture_rect(photo, r, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A casa do topo, quando quem chamou não disse de quem é o cinturão.
static func top_look() -> Dictionary:
	var w: GameWorld = Autoloads.world()
	return OrgLook.top(w) if w != null else OrgLook.of(Promotions.ident_of_name(null, "UFC 1"))


## Tira de couro de `a` a `b` com meia largura `hw`: costura dourada nas beiras e as pontas de
## seta gravadas no couro, como no cinturão oficial.
static func draw_strap(ci: CanvasItem, a: Vector2, b: Vector2, hw: float, s: float) -> void:
	var dir := (b - a).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	ci.draw_colored_polygon(PackedVector2Array([a - nrm * hw, b - nrm * hw * 0.85, b + nrm * hw * 0.85, a + nrm * hw]), LEATHER)
	ci.draw_line(a - nrm * hw * 0.9, b - nrm * hw * 0.78, LEATHER_HI, maxf(1.0, s * 0.007), true)
	var st := maxf(1.0, s * 0.004)
	for side: float in [-0.7, 0.7]:
		var n := 14
		for i in n:
			var q0 := a.lerp(b, (float(i) + 0.15) / n) + nrm * hw * side
			var q1 := a.lerp(b, (float(i) + 0.55) / n) + nrm * hw * side
			ci.draw_line(q0, q1, Color(GOLD, 0.55), st)
	# Ponta de seta gravada entre a placa central e a lateral.
	var c := a.lerp(b, 0.64)
	var ch := hw * 0.55
	ci.draw_colored_polygon(PackedVector2Array([c - dir * ch, c + dir * ch * 0.4 - nrm * ch, c + dir * ch * 0.1, c + dir * ch * 0.4 + nrm * ch]), Color(GOLD_LO, 0.9))


## Placa lateral: octógono pequeno dourado com uma pedra branca no meio.
static func draw_side_plate(ci: CanvasItem, c: Vector2, r: float, rot: float) -> void:
	var xf := Transform2D(rot, c)
	_gradient_poly(ci, xf, _octo(r * 0.9, r, 0.3), r, GOLD_HI, GOLD, GOLD_LO)
	var inner := PackedVector2Array()
	for p in _octo(r * 0.55, r * 0.62, 0.3):
		inner.append(xf * p)
	ci.draw_colored_polygon(inner, LEATHER)
	jewel(ci, c, r * 0.26, Color("#D2D9E7"), GOLD)


## A placa central do cinturão, com raio `r` (meia altura), girada `rot`. `logo`: a marca gravada
## na faixa do meio (o logo do UFC tingido de ouro); sem marca, uma estrela com a pedra `gem`.
## `base`: a transformação de desenho que já está valendo (o logo precisa dela para ficar no
## lugar; com espelho, ele é desvirado para ler direito).
static func draw_plate(ci: CanvasItem, c: Vector2, r: float, rot: float, logo: Texture2D = null, gem: Color = Color("#C8102E"), base: Transform2D = Transform2D.IDENTITY) -> void:
	var xf := Transform2D(rot, c)
	var wk := 1.22 # octógono largo
	# Sombra de contato.
	var sh := PackedVector2Array()
	for p in _octo(r * wk, r, 0.29):
		sh.append(xf * p + Vector2(r * 0.06, r * 0.14))
	ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
	# Aro cromado com dentes, aro dourado, aro cromado fino e o fundo preto.
	_gradient_poly(ci, xf, _octo(r * wk, r, 0.29), r, CHROME_HI, CHROME, CHROME_LO)
	var ring := _octo(r * wk * 0.93, r * 0.93, 0.29)
	for k in 28:
		ci.draw_circle(xf * _along(ring, float(k) / 28.0), maxf(0.6, r * 0.022), Color(CHROME_LO, 0.9))
	_gradient_poly(ci, xf, _octo(r * wk * 0.86, r * 0.86, 0.29), r, GOLD_HI, GOLD, GOLD_LO)
	_gradient_poly(ci, xf, _octo(r * wk * 0.74, r * 0.74, 0.29), r, CHROME_HI, CHROME, CHROME_LO)
	var core := PackedVector2Array()
	for p in _octo(r * wk * 0.69, r * 0.69, 0.29):
		core.append(xf * p)
	ci.draw_colored_polygon(core, Color("#0D0D0F"))
	# Pedras em volta do fundo (as brancas e as bandeirinhas coloridas).
	var stones := _octo(r * wk * 0.6, r * 0.6, 0.29)
	var flag_cols := [Color("#C8102E"), Color("#1F7A3A"), Color("#2A57B8")]
	for k in 20:
		var p := _along(stones, (float(k) + 0.5) / 20.0)
		if absf(p.y) < r * 0.2:
			continue
		if k % 5 == 2:
			var fc: Color = flag_cols[(k / 5) % 3]
			ci.draw_colored_polygon(PackedVector2Array([xf * (p + Vector2(-r * 0.05, -r * 0.025)), xf * (p + Vector2(r * 0.05, -r * 0.025)),
				xf * (p + Vector2(r * 0.05, r * 0.025)), xf * (p + Vector2(-r * 0.05, r * 0.025))]), fc)
		else:
			jewel(ci, xf * p, maxf(0.7, r * 0.04), Color("#CEDCEE"), GOLD)
	# Faixa dourada no meio, mais larga que o fundo, com a marca gravada.
	var band_w := r * wk * 0.98
	var band_h := r * 0.3
	var band := PackedVector2Array([Vector2(-band_w, -band_h), Vector2(band_w, -band_h), Vector2(band_w * 1.04, 0), Vector2(band_w, band_h),
		Vector2(-band_w, band_h), Vector2(-band_w * 1.04, 0)])
	_gradient_poly(ci, xf, band, band_h * 3.4, GOLD_HI, GOLD, GOLD_LO)
	ci.draw_line(xf * Vector2(-band_w, -band_h), xf * Vector2(band_w, -band_h), Color(GOLD_HI, 0.9), maxf(1.0, r * 0.025), true)
	if logo != null:
		var lh := band_h * 1.35
		var lw := lh * float(logo.get_width()) / maxf(1.0, float(logo.get_height()))
		var lx := base * xf
		if base.determinant() < 0.0:
			lx = lx * Transform2D(0.0, Vector2(-1, 1), 0.0, Vector2.ZERO)
		ci.draw_set_transform_matrix(lx)
		# Gravado: a sombra um pouco abaixo e o metal claro por cima.
		ci.draw_texture_rect(logo, Rect2(Vector2(-lw * 0.5, -lh * 0.45), Vector2(lw, lh)), false, Color(0.32, 0.2, 0.04, 0.8))
		ci.draw_texture_rect(logo, Rect2(Vector2(-lw * 0.5, -lh * 0.5), Vector2(lw, lh)), false, Color(1.0, 0.88, 0.55))
		ci.draw_set_transform_matrix(base)
	else:
		var star := PackedVector2Array()
		for k in 10:
			var a := TAU * float(k) / 10.0 - PI * 0.5
			var rr := band_h * (0.95 if k % 2 == 0 else 0.42)
			star.append(xf * Vector2(cos(a) * rr, sin(a) * rr))
		ci.draw_colored_polygon(star, GOLD_LO)
		ci.draw_circle(xf * Vector2.ZERO, band_h * 0.3, gem)
	# Brilho diagonal do metal polido.
	ci.draw_colored_polygon(PackedVector2Array([xf * Vector2(-r * 0.75, -r * 0.95), xf * Vector2(-r * 0.45, -r * 0.95),
		xf * Vector2(-r * 0.95, r * 0.95), xf * Vector2(-r * 1.2, r * 0.95)]), Color(1, 1, 1, 0.12))


## Polígono com degradê de cima (claro) para baixo (escuro), no sistema `xf`.
static func _gradient_poly(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, r: float, hi: Color, mid: Color, lo: Color) -> void:
	var out := PackedVector2Array()
	var cols := PackedColorArray()
	for p in pts:
		out.append(xf * p)
		var t := clampf(p.y / maxf(0.001, r) * 0.5 + 0.5, 0.0, 1.0)
		cols.append(hi.lerp(mid, smoothstep(0.0, 0.45, t)).lerp(lo, smoothstep(0.5, 1.0, t)))
	ci.draw_polygon(out, cols)
	bevel(ci, out, xf.origin, mid, 0.062)


## Um chanfro por aresta, orientado pela luz no espaço da tela, inclusive no ombro inclinado.
static func bevel(ci: CanvasItem, poly: PackedVector2Array, center: Vector2, metal: Color, width: float) -> void:
	var key := Vector2(-0.42, -0.907)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var n := (b - a).orthogonal().normalized()
		var exposure := clampf(n.dot(key) * 0.5 + 0.5, 0.0, 1.0)
		var shine := metal.darkened(0.68).lerp(metal.lightened(0.75), exposure)
		var facet := PackedVector2Array([a, b, b.lerp(center, width), a.lerp(center, width)])
		ci.draw_polygon(facet, PackedColorArray([shine, shine.lightened(0.15), shine.darkened(0.32), shine.darkened(0.14)]))


static func jewel(ci: CanvasItem, p: Vector2, r: float, gem: Color, metal: Color) -> void:
	if r < 1.55:
		ci.draw_circle(p, r, gem.lightened(0.34))
		return
	ci.draw_circle(p, r * 1.26, metal.darkened(0.62))
	ci.draw_circle(p, r * 1.12, metal.lightened(0.46))
	ci.draw_circle(p, r, gem.darkened(0.48))
	ci.draw_circle(p + Vector2(0.13, 0.19) * r, r * 0.78, gem)
	ci.draw_circle(p - Vector2(0.28, 0.34) * r, r * 0.34, gem.lightened(0.95))


## Ponto a uma fração `t` (0 a 1) do perímetro do polígono fechado.
static func _along(poly: PackedVector2Array, t: float) -> Vector2:
	var total := 0.0
	for i in poly.size():
		total += poly[i].distance_to(poly[(i + 1) % poly.size()])
	var want := fposmod(t, 1.0) * total
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := a.distance_to(b)
		if want <= d:
			return a.lerp(b, want / maxf(0.0001, d))
		want -= d
	return poly[0]


static func _octo(hw: float, hh: float, cut: float) -> PackedVector2Array:
	var cx := hw * cut
	var cy := hh * cut * 1.25
	return PackedVector2Array([Vector2(-hw + cx, -hh), Vector2(hw - cx, -hh), Vector2(hw, -hh + cy), Vector2(hw, hh - cy),
		Vector2(hw - cx, hh), Vector2(-hw + cx, hh), Vector2(-hw, hh - cy), Vector2(-hw, -hh + cy)])
