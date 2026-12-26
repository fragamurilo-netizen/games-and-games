extends "res://scripts/reality/trials/mg_base.gd"
## Segurar no ponto: soltar desce, segurar sobe; manter o marcador na faixa verde que passeia.

var y := 0.4
var v := 0.0
var zone := 0.45
var zv := 0.0
var zto := 0.5
var znext := 1.0
var zh := 0.24
var good := 0.0
var streak := 0.0
var inside := false
var hist: Array[bool] = []
var _obs: Array[float] = []


func setup() -> void:
	title = "No ponto"
	hint = "Segure ESPAÇO ou o botão do mouse para puxar e fique dentro da faixa verde"
	time_total = 32.0
	zh = lerpf(0.29, 0.19, d)
	curve = [[0.12, 0.0], [0.55, 0.5], [0.8, 0.82], [0.95, 1.0]]


func tick(dt: float) -> void:
	znext -= dt
	if znext <= 0.0:
		zto = rng.randf_range(0.06 + zh * 0.5, 0.94 - zh * 0.5)
		znext = rng.randf_range(0.9, 2.1) * lerpf(1.2, 0.8, d)
	var sp := lerpf(1.8, 3.4, d) * (1.0 + 0.5 * t / time_total)
	zv += ((zto - zone) * sp * 4.0 - zv * 3.2) * dt
	zone += zv * dt
	var up := held("acao", "botao") or held("cima")
	v += ((2.1 if up else -1.9) - v * 1.5) * dt
	y += v * dt
	if y < 0.0:
		y = 0.0
		v = absf(v) * 0.25
	elif y > 1.0:
		y = 1.0
		v = -absf(v) * 0.25
	var was := inside
	inside = absf(y - zone) < zh * 0.5
	if inside:
		good += dt
		streak += dt
		if fmod(streak, 2.0) < dt and streak > 1.0:
			h.pop(Vector2(860, 300), "+ SEGURA!", C_GREEN, 30)
			h.snd("ponto")
	else:
		streak = 0.0
		if was:
			h.snd("rangido")


func raw() -> float:
	return good / maxf(t, 0.1) if t >= time_total * 0.98 else good / time_total


func hud() -> String:
	return "%d%%" % int(100.0 * good / maxf(t, 0.1))


func summary() -> String:
	return "%.0f segundos no ponto certo" % good


func bot(p: float, _dt: float) -> void:
	_obs.append((zone - y) - v * lerpf(0.12, 0.40, p) + zv * lerpf(0.0, 0.2, p) + gauss(lerpf(0.10, 0.015, p)))
	var lag := int(lerpf(22, 5, p))
	if _obs.size() > lag:
		if _obs[_obs.size() - 1 - lag] > 0.0:
			h.press("acao")
		else:
			h.release("acao")


func draw() -> void:
	crowd(640, Color("0a0d20"))
	h.rbox(Rect2(150, 600, 980, 40), Color("222b5e"), 12)
	h.rbox(Rect2(150, 600, 980, 10), Color("39458c"), 5)
	# tubo
	var r := Rect2(590, 118, 104, 470)
	var gc := C_GREEN if inside else C_MAG
	h.light(r.get_center(), 330, Color(gc, 0.16))
	h.rbox(r.grow(10), Color("39458c"), 40)
	h.rbox(r, C_DARK, 32)
	var fy := func(q: float) -> float: return lerpf(r.end.y - 14, r.position.y + 14, q)
	var zt: float = fy.call(zone + zh * 0.5)
	var zb: float = fy.call(zone - zh * 0.5)
	h.rbox(Rect2(r.position.x + 6, zt, 92, zb - zt), Color(C_GREEN, 0.85 if inside else 0.45), 14, 3, C_GREEN)
	for i in 11:
		var yy: float = fy.call(i / 10.0)
		h.draw_line(Vector2(r.end.x + 14, yy), Vector2(r.end.x + (34 if i % 5 == 0 else 24), yy), C_DIM, 3.0)
	var my: float = fy.call(y)
	h.light(Vector2(642, my), 70, Color(C_YEL, 0.5))
	h.rbox(Rect2(r.position.x - 22, my - 11, 148, 22), C_YEL, 11)
	h.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x - 52, my - 16), Vector2(r.position.x - 26, my), Vector2(r.position.x - 52, my + 16)]), C_YEL)
	# participante puxando a corda
	var up := held("acao", "botao")
	var pull := 0.14 if up else -0.02
	var px := 330.0
	h.draw_line(Vector2(px + 108, 462), Vector2(560, 104), Color("d8b98a"), 6.0, true)
	h.draw_line(Vector2(560, 104), Vector2(r.position.x - 40, my), Color("d8b98a"), 4.0, true)
	h.draw_line(Vector2(px + 108, 462), Vector2(px + 92, 598), Color("b89a6c"), 5.0, true)
	h.disc(Vector2(560, 104), 17, Color("5a66b0"))
	h.disc(Vector2(560, 104), 7, C_DARK)
	person(Vector2(px, 600), 1.7, C_CYAN.darkened(0.15), -pull * 1.6, [-1.25, -1.35], [0.35, -0.35], 0.7 if up else 0.2, Color("8d5a3b"), not inside)
	if not inside and int(h.life * 6.0) % 2 == 0:
		h.disc(Vector2(px - 46, 380), 5, C_CYAN)
	# painel da direita
	h.rbox(Rect2(800, 230, 300, 250), Color(C_PANEL, 0.92), 22, 2)
	var c := Vector2(950, 340)
	h.draw_arc(c, 74, 0, TAU, 64, C_DARK, 16.0, true)
	var f := good / time_total
	if f > 0.004:
		h.draw_arc(c, 74, -PI / 2, -PI / 2 + TAU * f, 64, C_GREEN, 16.0, true)
	h.txt(num(good), c + Vector2(0, 19), 54, C_WHITE)
	h.txt("segundos no ponto", Vector2(950, 456), 22, C_DIM, 0, "c")
	h.txt("NO PONTO" if inside else "FORA!", Vector2(950, 205), 44, gc, 0, "t")
