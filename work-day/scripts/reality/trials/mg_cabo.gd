extends "res://scripts/reality/trials/mg_base.gd"
## Cabo de guerra: puxe quando o anel fecha no alvo; o outro time não descansa.

var rope := 0.0       # -1 perdeu, +1 venceu
var rv := 0.0
var ring_t := 0.0     # 0..1, fecha em 1
var period := 1.0
var used := false
var acc := 0.0
var nb := 0
var pull := 0.0
var rival := 0.0
var end_t := -1.0
var last := ""
var last_c := C_WHITE
var last_t := -9.0
var _plan := -1.0


func setup() -> void:
	title = "Cabo de guerra"
	hint = "Aperte ESPAÇO ou clique quando o anel encostar no círculo do meio"
	time_total = 38.0
	period = 1.1
	curve = [[0.0, 0.0], [0.3, 0.32], [0.5, 0.52], [0.8, 0.8], [1.0, 1.0]]


func _next() -> void:
	nb += 1
	ring_t = 0.0
	used = false
	_plan = -1.0
	period = lerpf(1.05, 0.80, d) * rng.randf_range(0.78, 1.22) * (1.0 - 0.22 * t / time_total)


func tick(dt: float) -> void:
	pull = maxf(0.0, pull - dt * 3.0)
	rival = maxf(0.0, rival - dt * 2.5)
	if end_t >= 0.0:
		rope = move_toward(rope, signf(rope) * 1.25, dt * 0.6)
		if t > end_t + 1.2:
			done = true
		return
	ring_t += dt / period
	if ring_t > 1.22:
		if not used:
			_say("PERDEU O TEMPO", C_DIM)
		_next()
	# o outro time puxa em ondas
	var wave := 0.5 + 0.5 * sin(t * 1.3) * sin(t * 0.47 + 1.0)
	if wave > 0.75:
		rival = 1.0
	rv -= lerpf(0.070, 0.100, d) * (0.7 + 0.6 * wave) * (1.0 + 0.25 * t / time_total) * dt * 2.0
	rv *= exp(-1.9 * dt)
	rope += rv * dt
	if absf(rope) >= 1.0:
		end_t = t
		h.snd("vitoria_curta" if rope > 0 else "erro")
		h.shake(0.9)


func _say(s: String, c: Color) -> void:
	last = s
	last_c = c
	last_t = t


func _pull() -> void:
	if used or end_t >= 0.0:
		return
	used = true
	var e := absf(ring_t - 1.0) * period
	var g := 0.0
	if e < 0.045:
		g = 1.0
		_say("JUNTOS!", C_YEL)
		h.burst(Vector2(640, 250), 26, C_YEL, 380)
		h.snd("ponto_alto")
	elif e < 0.10:
		g = 0.72
		_say("BOA!", C_GREEN)
		h.snd("ponto")
	elif e < 0.18:
		g = 0.35
		_say("FRACO", C_WHITE)
		h.snd("corda")
	else:
		g = -0.15
		_say("ESCORREGOU", C_MAG)
		h.snd("erro_leve")
	acc += maxf(0.0, g)
	rv += g * 0.31
	pull = maxf(0.0, g)
	h.shake(0.14 * g)


func key(k: String, down: bool) -> void:
	if down and k in ["acao", "ok"]:
		_pull()


func click(_p: Vector2, down: bool) -> void:
	if down:
		_pull()


func raw() -> float:
	var tm := (end_t if end_t >= 0.0 else t) / time_total
	if rope >= 1.0:
		return 1.0 - 0.25 * tm
	if rope <= -1.0:
		return 0.36 * tm
	return 0.5 + 0.25 * rope


func hud() -> String:
	return "%+d%%" % int(clampf(rope, -1, 1) * 100)


func summary() -> String:
	if rope >= 1.0: return "Seu time arrastou todo mundo"
	if rope <= -1.0: return "O outro time levou a corda"
	return "A corda parou %s" % ("do seu lado" if rope >= 0 else "do lado de lá")


func bot(p: float, _dt: float) -> void:
	if _plan < 0.0:
		_plan = 9.0 if rng.randf() < lerpf(0.16, 0.0, p) else 1.0 + gauss(lerpf(0.125, 0.03, p)) / period
	if ring_t >= _plan and not used:
		_pull()


func draw() -> void:
	crowd(470, Color("0d1230"))
	h.rbox(Rect2(-200, 560, 1700, 300), Color("5a3a22"), 0)
	h.draw_rect(Rect2(-200, 560, 1700, 8), Color("8a5c36"))
	h.rbox(Rect2(560, 566, 160, 96), Color("3a2414"), 20)
	h.txt("LAMA", Vector2(640, 624), 30, Color("8a5c36"))
	var dx := -rope * 150.0
	var y := 494.0
	h.draw_line(Vector2(40 + dx, y), Vector2(1240 + dx, y + 0), Color("d8b98a"), 9.0, true)
	for i in 40:
		h.draw_line(Vector2(48 + dx + i * 30, y - 4), Vector2(56 + dx + i * 30, y + 4), Color("a5834f"), 2.0)
	h.draw_colored_polygon(PackedVector2Array([Vector2(640 + dx - 16, y), Vector2(640 + dx + 16, y), Vector2(640 + dx, y + 54)]), C_YEL)
	for i in 3:
		var bob := sin(h.life * 7 + i) * 0.02
		var x := 420.0 - i * 128.0 + dx
		person(Vector2(x, 584), 1.32, C_CYAN.darkened(0.1), -0.16 - 0.26 * pull + bob, [-1.35, -1.2], [-0.35, -0.6], 0.6 + pull * 0.6, [Color("c98a5e"), Color("7a4a30"), Color("e3b48c")][i])
		var xr := 860.0 + i * 128.0 + dx
		person(Vector2(xr, 584), 1.32, C_MAG.darkened(0.1), 0.16 + 0.2 * rival - bob, [1.2, 1.35], [0.6, 0.35], 0.6 + rival * 0.4, [Color("8d5a3b"), Color("e3b48c"), Color("a96f47")][i])
	# marcador
	h.rbox(Rect2(340, 110, 600, 22), C_DARK, 11, 2)
	var mx := 640.0 + clampf(-rope, -1, 1) * 288.0
	h.rbox(Rect2(minf(640, mx), 113, absf(mx - 640) + 1, 16), C_CYAN if rope > 0 else C_MAG, 6)
	h.disc(Vector2(mx, 121), 17, C_YEL)
	h.txt("SEU TIME", Vector2(318, 131), 26, C_CYAN, 1)
	h.txt("ELES", Vector2(962, 131), 26, C_MAG, -1)
	# anel
	var c := Vector2(640, 270)
	h.disc(c, 112, Color(C_DARK, 0.75))
	h.disc(c, 40 + 6 * pull, Color(C_YEL, 0.95) if not used else Color(C_YEL, 0.4))
	h.ring(c, 48, C_WHITE, 4.0)
	if end_t < 0.0 and not used:
		var r := lerpf(150, 48, minf(ring_t, 1.0)) if ring_t <= 1.0 else 48 - (ring_t - 1.0) * 100
		var near := absf(ring_t - 1.0) < 0.12
		h.ring(c, maxf(6, r), C_GREEN if near else C_CYAN, 8.0)
	if t - last_t < 0.6 and h.phase == "jogo":
		h.txt(last, Vector2(640, 432), 40, last_c, 0, "t")
