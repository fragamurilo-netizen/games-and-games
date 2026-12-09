class_name ChampBelt
extends Control
## Cinturão de campeão por cima do ombro do retrato (1.24.0), como nas fotos oficiais dos
## campeões: a placa central de metal dourado com o miolo preto, as placas laterais e a tira de
## couro preto que sobe para o ombro. Fica num nó filho do Portrait (o material do retrato não
## pega aqui) e acompanha o quadrado do retrato: o desenho é todo em frações do lado.
##
## `mirror`: espelha (o retrato do corner azul, virado para a esquerda).

const GOLD_HI := Color("#F6E3A1")
const GOLD := Color("#D3A646")
const GOLD_LO := Color("#7A5418")
const LEATHER := Color("#121214")
const LEATHER_HI := Color("#3A3A40")
## Miolo da placa: preto com um ponto vermelho no centro (a cor do UFC licenciado) ou dourado.
var gem := Color("#C8102E")
var mirror := false:
	set(v):
		mirror = v
		queue_redraw()
## Corte fechado do retrato (Portrait.zoom); o desenho já é do quadro visível.
var zoom := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s < 20.0:
		return
	var o := (size - Vector2(s, s)) * 0.5
	if mirror:
		draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	# A tira de couro atravessa o peito na diagonal, do canto de baixo até o alto do ombro
	# (o desenho é do quadro que aparece; o corte fechado do retrato já põe o ombro embaixo).
	var p0 := o + Vector2(-0.12, 1.06) * s
	var p1 := o + Vector2(0.56, 0.80) * s
	var dir := (p1 - p0).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var bw := s * 0.075
	var strap := PackedVector2Array([p0 - nrm * bw, p1 - nrm * bw * 0.8, p1 + nrm * bw * 0.8, p0 + nrm * bw])
	draw_colored_polygon(strap, LEATHER)
	draw_line(p0 - nrm * bw * 0.85, p1 - nrm * bw * 0.7, LEATHER_HI, maxf(1.0, s * 0.008), true)
	# Costura dourada nas duas beiras da tira.
	var st := maxf(1.0, s * 0.005)
	for side: float in [-0.62, 0.62]:
		var n := 12
		for i in n:
			var q0 := p0.lerp(p1, (float(i) + 0.15) / n) + nrm * bw * side
			var q1 := p0.lerp(p1, (float(i) + 0.55) / n) + nrm * bw * side
			draw_line(q0, q1, Color(GOLD, 0.65), st)
	var ang := dir.angle()
	# Placa lateral em cima do ombro e a placa central grande no canto de baixo.
	_plate(p0.lerp(p1, 0.84), s * 0.07, s * 0.085, ang, false)
	_plate(p0.lerp(p1, 0.36), s * 0.24, s * 0.16, ang, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Placa de metal: octógono alongado com degradê (luz de cima), borda clara e sombra embaixo.
## `main`: a central, com o miolo preto, o ponto colorido e os raios gravados.
func _plate(c: Vector2, hw: float, hh: float, rot: float, main: bool) -> void:
	var xf := Transform2D(rot, c)
	var outer := _octo(hw, hh, 0.34)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for p in outer:
		pts.append(xf * p)
		var t := clampf((p.y / hh) * 0.5 + 0.5, 0.0, 1.0)
		cols.append(GOLD_HI.lerp(GOLD, smoothstep(0.0, 0.45, t)).lerp(GOLD_LO, smoothstep(0.45, 1.0, t)))
	# Sombra de contato no ombro.
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(hw * 0.05, hh * 0.18))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	draw_polygon(pts, cols)
	var rim := pts.duplicate()
	rim.append(pts[0])
	draw_polyline(rim, Color(GOLD_HI, 0.9), maxf(1.0, hw * 0.035), true)
	# Faixa de brilho na diagonal (metal polido).
	var shine := PackedVector2Array([xf * Vector2(-hw * 0.55, -hh * 0.92), xf * Vector2(-hw * 0.25, -hh * 0.92), xf * Vector2(-hw * 0.7, hh * 0.92), xf * Vector2(-hw * 0.95, hh * 0.92)])
	draw_colored_polygon(shine, Color(1, 1, 1, 0.18))
	if not main:
		var inner := PackedVector2Array()
		for p in _octo(hw * 0.62, hh * 0.5, 0.3):
			inner.append(xf * p)
		draw_colored_polygon(inner, Color(LEATHER, 0.85))
		return
	# Miolo preto, raios gravados e o ponto no centro.
	var core := PackedVector2Array()
	for p in _octo(hw * 0.7, hh * 0.66, 0.36):
		core.append(xf * p)
	draw_colored_polygon(core, LEATHER)
	var core_rim := core.duplicate()
	core_rim.append(core[0])
	draw_polyline(core_rim, GOLD, maxf(1.0, hw * 0.03), true)
	for k in 12:
		var ang := TAU * float(k) / 12.0
		var p0 := xf * (Vector2(cos(ang) * hw * 0.16, sin(ang) * hh * 0.2))
		var p1 := xf * (Vector2(cos(ang) * hw * 0.62, sin(ang) * hh * 0.56))
		draw_line(p0, p1, Color(GOLD, 0.45), maxf(1.0, hw * 0.018))
	var cc := xf * Vector2.ZERO
	draw_circle(cc, hh * 0.24, GOLD)
	draw_circle(cc, hh * 0.17, gem)
	draw_circle(cc + Vector2(-hh * 0.05, -hh * 0.06), hh * 0.05, Color(1, 1, 1, 0.6))
	# Placas pequenas dos lados do miolo (como as bandeirinhas dos cinturões).
	for sx: float in [-1.0, 1.0]:
		var sp := PackedVector2Array()
		for p in _octo(hw * 0.1, hh * 0.3, 0.3):
			sp.append(xf * (p + Vector2(sx * hw * 0.84, 0)))
		draw_colored_polygon(sp, GOLD_LO)


static func _octo(hw: float, hh: float, cut: float) -> PackedVector2Array:
	var cx := hw * cut
	var cy := hh * cut
	return PackedVector2Array([Vector2(-hw + cx, -hh), Vector2(hw - cx, -hh), Vector2(hw, -hh + cy), Vector2(hw, hh - cy),
		Vector2(hw - cx, hh), Vector2(-hw + cx, hh), Vector2(-hw, hh - cy), Vector2(-hw, -hh + cy)])
