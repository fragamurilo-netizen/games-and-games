extends "res://scripts/reality/trials/mg_base.gd"
## Sorte com juízo: abra caixas, junte pontos e pare antes da surpresa ruim. Cinco rodadas.

const ROUNDS := 5
const N := 12
var vals: Array[int] = []    # -1 = surpresa ruim
var opened := {}
var cur := 0
var pot := 0
var bank := 0
var rn := 0
var wait := 0.0
var state := "joga"
var log_r: Array[int] = []
var _w := 0.8


func setup() -> void:
	title = "Caixa surpresa"
	hint = "Abra caixas com clique ou ESPAÇO; ENTER guarda os pontos antes do azar"
	time_total = 75.0
	curve = [[0.0, 0.0], [60.0, 0.25], [150.0, 0.58], [250.0, 0.85], [380.0, 1.0]]
	_round()


func _round() -> void:
	rn += 1
	pot = 0
	opened.clear()
	vals.clear()
	var bad := 2 + int(rn >= 3) + int(rn >= 5 and d > 0.4)
	for i in N:
		vals.append(-1 if i < bad else [15, 20, 25, 30, 40, 60][mini(5, (i - bad) * 6 / (N - bad))])
	for i in range(N - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var a := vals[i]
		vals[i] = vals[j]
		vals[j] = a
	state = "joga"


func bads() -> int:
	return vals.count(-1)


func rect(i: int) -> Rect2:
	return Rect2(262 + 150 * (i % 4), 150 + 156 * (i / 4), 136, 136)


func stop_rect() -> Rect2:
	return Rect2(890, 430, 300, 92)


func tick(dt: float) -> void:
	if state != "joga":
		wait -= dt
		if wait <= 0.0:
			if rn >= ROUNDS:
				done = true
			else:
				_round()


func _open(i: int) -> void:
	if state != "joga" or opened.has(i):
		return
	opened[i] = true
	var p := rect(i).get_center()
	if vals[i] < 0:
		state = "azar"
		wait = 1.5
		log_r.append(0)
		pot = 0
		h.snd("estouro")
		h.shake(1.0)
		h.flash(C_MAG, 0.35)
		h.burst(p, 50, C_MAG, 460, 1.0)
		h.pop(p, "AZAR!", C_MAG, 54)
	else:
		pot += vals[i]
		h.snd("moeda")
		h.burst(p, 16, C_YEL, 280)
		h.pop(p, "+%d" % vals[i], C_YEL, 40)


func _stop() -> void:
	if state != "joga" or pot <= 0:
		return
	bank += pot
	log_r.append(pot)
	state = "guardou"
	wait = 1.3
	h.snd("ponto_alto")
	h.pop(Vector2(1040, 330), "+%d GUARDADOS" % pot, C_GREEN, 38)


func click(p: Vector2, down: bool) -> void:
	if not down:
		return
	if stop_rect().has_point(p):
		_stop()
	for i in N:
		if rect(i).has_point(p):
			cur = i
			_open(i)


func key(k: String, down: bool) -> void:
	if not down:
		return
	match k:
		"esq": cur = posmod(cur - 1, N)
		"dir": cur = (cur + 1) % N
		"cima": cur = posmod(cur - 4, N)
		"baixo": cur = (cur + 4) % N
		"acao": _open(cur)
		"ok": _stop()


func raw() -> float:
	return bank


func hud() -> String:
	return "%d PONTOS" % bank


func summary() -> String:
	return "%d pontos guardados em %d rodadas" % [bank, log_r.size()]


func bot(p: float, dt: float) -> void:
	if state != "joga":
		return
	_w -= dt
	if _w > 0.0:
		return
	_w = 0.7
	var left := N - opened.size()
	var risk := float(bads()) / left
	var sum := 0
	for i in N:
		if not opened.has(i) and vals[i] > 0:
			sum += vals[i]
	# vale a pena abrir? quem é bom calcula, quem não é chuta
	var gain := float(sum) / left - risk * pot
	if pot > 0 and gain + gauss(lerpf(26, 2, p)) < 0.0:
		_stop()
		return
	var i := rng.randi() % N
	while opened.has(i):
		i = (i + 1) % N
	_open(i)


func draw() -> void:
	h.light(Vector2(560, 380), 480, Color(C_YEL, 0.10))
	h.rbox(Rect2(236, 124, 638, 500), Color(C_PANEL, 0.92), 30, 3)
	for i in N:
		var r := rect(i)
		var c := r.get_center()
		var hov: bool = state == "joga" and (r.has_point(h.mouse) or i == cur) and not opened.has(i)
		var show: bool = opened.has(i) or state != "joga"
		var y := -5.0 if hov else 0.0
		if show:
			var col := C_MAG if vals[i] < 0 else C_YEL
			var a := 1.0 if opened.has(i) else 0.35
			h.rbox(r.grow(-6), Color(C_DARK, 0.9), 16, 3, Color(col, a))
			if vals[i] < 0:
				h.disc(c + Vector2(0, 6), 30, Color(C_MAG, a))
				h.draw_line(c + Vector2(14, -20), c + Vector2(28, -36), Color(C_YEL, a), 5.0, true)
				star(c + Vector2(31, -40), 12, Color(C_YEL, a), 6)
				for e: Vector2 in [Vector2(-10, 0), Vector2(10, 0)]:
					h.disc(c + e, 4.5, Color(C_DARK, a))
				h.draw_arc(c + Vector2(0, 22), 9, PI * 1.15, PI * 1.85, 12, Color(C_DARK, a), 4.0, true)
			else:
				h.txt(str(vals[i]), c + Vector2(0, 18), 54, Color(C_YEL, a))
		else:
			var col := Color.from_hsv(fposmod(0.92 - (i % 4) * 0.11 - (i / 4) * 0.05, 1.0), 0.72, 0.95)
			h.rbox(Rect2(r.position + Vector2(4, 40 + y + 8), Vector2(128, 90)), Color(0, 0, 0, 0.35), 12)
			h.rbox(Rect2(r.position + Vector2(8, 38 + y), Vector2(120, 90)), col.darkened(0.25), 10)
			h.rbox(Rect2(r.position + Vector2(2, 22 + y), Vector2(132, 32)), col, 9, 3 if hov else 0, C_WHITE)
			h.draw_rect(Rect2(c.x - 9, r.position.y + 22 + y, 18, 106), Color(1, 1, 1, 0.85))
			for s in [-1.0, 1.0]:
				h.draw_arc(Vector2(c.x + s * 15, r.position.y + 13 + y), 12, 0, TAU, 20, C_WHITE, 6.0, true)
	h.rbox(Rect2(890, 150, 300, 258), Color(C_PANEL, 0.92), 24, 3)
	h.txt("NA MÃO", Vector2(1040, 192), 28, C_DIM)
	h.txt(str(pot), Vector2(1040, 284), 100, C_WHITE if state != "azar" else C_MAG)
	h.txt("Surpresas ruins: %d de %d caixas" % [bads(), N], Vector2(1040, 326), 19, C_DIM, 0, "c")
	for i in ROUNDS:
		var c := Vector2(944 + 48 * i, 370)
		h.disc(c, 17, C_LINE if i >= log_r.size() else (C_GREEN if log_r[i] > 0 else C_MAG))
		if i == rn - 1:
			h.ring(c, 21, C_YEL, 3.0)
	var b := stop_rect()
	var on: bool = pot > 0 and state == "joga"
	h.rbox(b, C_GREEN.darkened(0.15 if b.has_point(h.mouse) else 0.35) if on else Color("27305f"), 24, 3, C_GREEN if on else C_LINE)
	h.txt("GUARDAR", b.get_center() + Vector2(0, 8), 46, C_WHITE if on else C_DIM, 0, "t")
	h.txt("ENTER", b.get_center() + Vector2(0, 34), 20, C_WHITE if on else C_DIM)
	person(Vector2(130, 640), 1.6, C_CYAN.darkened(0.15), 0.0, [2.4, -2.4] if state == "guardou" else ([1.9, -1.9] if state == "azar" else [0.4, -0.5]), [0.15, -0.15], 0.0, Color("a96f47"), state == "azar")
