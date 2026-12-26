extends "res://scripts/reality/trials/mg_base.gd"
## Equilíbrio na plataforma sobre a água: rajadas empurram, o apoio encolhe com o tempo, quem cai termina.

var ang := 0.0
var vel := 0.0
var gust := 0.0
var gust_to := 0.0
var next_gust := 2.0
var warn := 0.0
var fall := -1.0
var fall_v := Vector2.ZERO
var fall_p := Vector2.ZERO
var ctl := 0.0
var rivals := []
var _obs: Array[float] = []
var _hold := 0.0
var _pulse := 0.0
var _c := 0.0


func setup() -> void:
	title = "Equilíbrio"
	hint = "Use A/D, as setas ou o mouse para os lados e não caia na água"
	time_total = 45.0
	curve = [[0.0, 0.0], [0.12, 0.12], [0.45, 0.5], [0.72, 0.8], [1.0, 1.0]]
	ang = rng.randf_range(-0.05, 0.05)
	for i in 4:
		rivals.append({"x": [190.0, 380.0, 900.0, 1090.0][i], "t": rng.randf_range(9, 50), "f": -1.0, "s": rng.randf() * 9.0, "c": [C_CYAN, C_YEL, C_GREEN, Color("a678ff")][i]})


func tick(dt: float) -> void:
	for r: Dictionary in rivals:
		if r.f < 0.0 and t > r.t:
			r.f = 0.0
			h.snd("mergulho")
		elif r.f >= 0.0:
			r.f += dt
	if fall >= 0.0:
		fall += dt
		fall_v.y += 900 * dt
		var before := fall_p.y
		fall_p += fall_v * dt
		if before < 590 and fall_p.y >= 590:
			h.burst(Vector2(fall_p.x, 590), 46, C_CYAN, 420, 1.0)
			h.shake(0.8)
			h.snd("mergulho")
		if fall > 1.7:
			done = true
		return
	next_gust -= dt
	warn = 1.0 if next_gust < 0.7 else maxf(0.0, warn - dt * 2.0)
	if next_gust <= 0.0:
		var f := 0.35 + 1.1 * t / time_total
		gust_to = (1.0 if rng.randf() < 0.5 else -1.0) * f * rng.randf_range(0.7, 1.25) * (0.8 + 0.5 * d)
		next_gust = rng.randf_range(1.7, 3.2) - 0.8 * t / time_total
		h.snd("vento")
	gust = lerpf(gust, gust_to, dt * 3.0)
	gust_to = lerpf(gust_to, 0.0, dt * 1.1)
	var want := (1.0 if held("dir") else 0.0) - (1.0 if held("esq") else 0.0)
	if want == 0.0 and h.held.get("botao", false):
		want = clampf((h.mouse.x - 640.0) / 160.0, -1.0, 1.0)
	ctl = move_toward(ctl, want, dt * 9.0)
	var k := (1.3 + 1.1 * d) * (1.0 + 3.2 * pow(t / time_total, 1.3))
	vel += (sin(ang) * k + gust + ctl * (2.7 + 1.4 * t / time_total) + sin(t * 1.7) * 0.12) * dt
	vel *= exp(-0.75 * dt)
	ang += vel * dt
	if absf(ang) > 0.62:
		fall = 0.0
		fall_p = Vector2(640 + sin(ang) * 60, 420)
		fall_v = Vector2(signf(ang) * 210, -230)
		h.snd("erro")
		h.shake(0.5)


func raw() -> float:
	return clampf((t - maxf(0.0, fall)) / time_total, 0.0, 1.0)


func hud() -> String:
	return num(t - maxf(0.0, fall)) + " s"


func summary() -> String:
	return "Aguentou até o fim da prova" if fall < 0.0 else "Ficou %s segundos em cima da plataforma" % num(t - fall)


func bot(p: float, dt: float) -> void:
	# vê com atraso e ruído, corrige aos trancos
	_obs.append(ang + vel * lerpf(0.36, 0.50, p) + gauss(lerpf(0.09, 0.015, p)))
	var lag := int(lerpf(23, 6, p))
	_hold -= dt
	if _obs.size() > lag:
		var o := _obs[_obs.size() - 1 - lag]
		if _hold <= 0.0:
			# toque curto para desvio pequeno, tecla presa para desvio grande
			_hold = lerpf(0.20, 0.10, p)
			_pulse = clampf(absf(o) / 0.30, 0.0, 1.0) * _hold
			_c = -signf(o)
	_pulse -= dt
	if _pulse <= 0.0:
		_c = 0.0
	if _c < 0.0:
		h.release("dir")
		h.press("esq")
	elif _c > 0.0:
		h.release("esq")
		h.press("dir")
	else:
		h.release("esq")
		h.release("dir")


func _water(y: float, c: Color, amp: float, sp: float) -> void:
	var v := PackedVector2Array()
	for i in 66:
		var x := -300.0 + i * 29.0
		v.append(Vector2(x, y + sin(x * 0.018 + h.life * sp) * amp + sin(x * 0.041 - h.life * sp * 1.4) * amp * 0.5))
	var line := v.duplicate()
	v.append(Vector2(1600, 1100))
	v.append(Vector2(-300, 1100))
	h.draw_colored_polygon(v, c)
	h.draw_polyline(line, Color(C_CYAN, 0.45), 2.5, true)


func _post(x: float, y: float, s: float, w: float, c: Color) -> void:
	h.draw_rect(Rect2(x - 13 * s, y, 26 * s, 500), Color("2a3366"))
	h.draw_rect(Rect2(x - 13 * s, y, 9 * s, 500), Color("3b4688"))
	h.rbox(Rect2(x - w * 0.5 * s, y - 12 * s, w * s, 20 * s), c, int(9 * s))
	h.rbox(Rect2(x - w * 0.5 * s, y - 12 * s, w * s, 7 * s), c.lightened(0.35), int(4 * s))


func draw() -> void:
	_water(540, Color("14317a"), 7, 0.9)
	for r: Dictionary in rivals:
		_post(r.x, 455, 0.62, 120, Color("4a5596"))
		var wob := sin(h.life * 1.6 + r.s) * 0.12 + sin(h.life * 2.9 + r.s * 2.0) * 0.06
		if r.f < 0.0:
			person(Vector2(r.x, 446), 0.62, r.c, wob, [1.35 + wob * 2, -1.35 + wob * 2])
		elif r.f < 0.9:
			var q := Vector2(r.x + 120 * r.f, 446 - 150 * r.f + 420 * r.f * r.f)
			if q.y < 560:
				person(q, 0.62, r.c, r.f * 3.0, [2.3, -2.3], [0.7, -0.7])
	_water(575, Color("10296b"), 9, 1.2)
	# plataforma do jogador encolhe com o tempo
	var w := lerpf(170, 104, t / time_total)
	_post(640, 432, 1.0, w, C_MAG)
	if fall < 0.0:
		var wob := ang
		person(Vector2(640, 421), 1.42, C_MAG.lightened(0.1), ang, [1.45 - wob * 2.4 - ctl * 0.3, -1.45 - wob * 2.4 - ctl * 0.3], [0.2 + wob * 0.4, -0.2 + wob * 0.4], 0.25 + absf(ang))
	elif fall_p.y < 640:
		person(fall_p, 1.42, C_MAG.lightened(0.1), ang + fall * 3.5 * signf(ang), [2.4, -2.4], [0.7, -0.7], 0.0, Color("c98a5e"), true)
	_water(612, Color("0c1f58"), 11, 1.6)
	# vento
	if absf(gust) > 0.12 or warn > 0.0:
		var g := clampf(absf(gust), 0.0, 1.4)
		for i in 16:
			var y := 130.0 + i * 24.0
			var x := fposmod(i * 173.0 + h.life * 900.0 * signf(gust), 1500.0) - 110.0
			h.draw_line(Vector2(x, y), Vector2(x - signf(gust) * (50 + 80 * g), y), Color(1, 1, 1, 0.22 * g), 2.5, true)
	# medidor
	var o := Vector2(640, 300)
	h.draw_arc(o, 175, -PI / 2 - 0.62, -PI / 2 + 0.62, 48, Color(C_DARK, 0.9), 18.0, true)
	h.draw_arc(o, 175, -PI / 2 - 0.24, -PI / 2 + 0.24, 32, Color(C_GREEN, 0.75), 18.0, true)
	var a := -PI / 2 + clampf(ang, -0.62, 0.62)
	var v := Vector2(cos(a), sin(a))
	var danger := absf(ang) / 0.62
	h.light(o + v * 175, 34, Color(C_WHITE.lerp(C_MAG, danger), 0.7))
	h.draw_line(o + v * 158, o + v * 192, C_WHITE.lerp(C_MAG, danger), 7.0, true)
	if warn > 0.0 and int(h.life * 8.0) % 2 == 0:
		h.txt("RAJADA!", Vector2(640, 190), 34, C_YEL, 0, "t")
