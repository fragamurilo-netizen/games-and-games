extends "res://scripts/reality/trials/mg_base.gd"
## Reflexo: nove botões; acerte o ciano na hora, nunca o magenta.

const ROUNDS := 18
var lit := -1
var bad := -1
var on_t := 0.0
var gap := 1.0
var nr := 0
var pts := 0.0
var rts: Array[float] = []
var flash_i := -1
var flash_c := C_GREEN
var flash_t := 0.0
var live := 1.3
var _react := -1.0


func setup() -> void:
	title = "Reflexo"
	hint = "Bata no botão ciano assim que acender (mouse ou teclas 1 a 9); nunca no magenta"
	time_total = 48.0
	live = lerpf(1.6, 1.15, d)
	curve = [[0.1, 0.0], [0.4, 0.33], [0.6, 0.62], [0.78, 0.88], [0.92, 1.0]]


func pos(i: int) -> Vector2:
	return Vector2(640 + (i % 3 - 1) * 178, 372 + (i / 3 - 1) * 172)


func tick(dt: float) -> void:
	flash_t = maxf(0.0, flash_t - dt)
	if lit < 0 and bad < 0:
		gap -= dt
		if gap <= 0.0:
			if nr >= ROUNDS:
				done = true
				return
			nr += 1
			var trap := rng.randf() < 0.22
			var i := rng.randi_range(0, 8)
			if trap:
				bad = i
				if rng.randf() < 0.5:
					lit = (i + rng.randi_range(1, 8)) % 9
			else:
				lit = i
			on_t = 0.0
			_react = -1.0
			h.snd("acende")
		return
	on_t += dt
	if on_t > (live if lit >= 0 else 0.85):
		if lit < 0:
			pts += 1.0     # resistiu à armadilha
			h.pop(pos(bad), "SEGUROU!", C_YEL, 30)
		else:
			h.pop(pos(lit), "TARDE", C_DIM, 32)
			h.snd("erro_leve")
		_clear()


func _clear() -> void:
	lit = -1
	bad = -1
	gap = rng.randf_range(0.45, 1.5)


func _hit(i: int) -> void:
	if lit < 0 and bad < 0:
		if gap < 0.35 or flash_t <= 0.0:
			pts -= 0.35
			h.pop(pos(i), "CEDO!", C_MAG, 32)
			h.snd("erro_leve")
			flash_i = i
			flash_c = C_MAG
			flash_t = 0.25
		return
	flash_i = i
	flash_t = 0.3
	if i == lit:
		rts.append(on_t)
		pts += clampf(remap(on_t, 0.32, live, 1.0, 0.1), 0.0, 1.0)
		flash_c = C_GREEN
		h.snd("ponto")
		h.burst(pos(i), 20, C_CYAN, 380)
		h.pop(pos(i), "%d ms" % int(on_t * 1000), C_WHITE, 34)
		_clear()
	else:
		pts -= 0.5
		flash_c = C_MAG
		h.snd("erro")
		h.shake(0.5)
		h.pop(pos(i), "ARMADILHA!" if i == bad else "ERROU", C_MAG, 32)
		_clear()


func key(k: String, down: bool) -> void:
	if down and k.is_valid_int():
		_hit(int(k) - 1)


func click(p: Vector2, down: bool) -> void:
	if down:
		for i in 9:
			if p.distance_to(pos(i)) < 74:
				_hit(i)


func _avg() -> float:
	var s := 0.0
	for r in rts:
		s += r
	return s / maxf(1, rts.size())


func raw() -> float:
	return clampf(pts / ROUNDS, 0.0, 1.0)


func hud() -> String:
	return "%d/%d" % [nr, ROUNDS]


func summary() -> String:
	return "Reação média de %d milésimos" % int(_avg() * 1000) if rts.size() else "Nenhum acerto dessa vez"


func bot(p: float, _dt: float) -> void:
	if lit < 0 and bad < 0:
		return
	if _react < 0.0:
		_react = maxf(0.22, lerpf(1.0, 0.40, p) + gauss(lerpf(0.22, 0.05, p)))
		if bad >= 0 and rng.randf() < lerpf(0.5, 0.04, p):
			lit = lit
			_react = 0.5
			set_meta("trap", true)
		else:
			set_meta("trap", false)
	if on_t >= _react:
		if get_meta("trap"):
			_hit(bad)
		elif lit >= 0:
			_hit(lit)


func draw() -> void:
	h.light(Vector2(640, 372), 520, Color(C_CYAN, 0.08))
	h.rbox(Rect2(352, 100, 576, 546), Color(C_PANEL, 0.95), 34, 3)
	for i in 9:
		var p := pos(i)
		var c := Color("2a346f")
		var g := 0.0
		if i == lit:
			c = C_CYAN
			g = 1.0
		elif i == bad:
			c = C_MAG
			g = 1.0
		elif i == flash_i and flash_t > 0.0:
			c = flash_c
			g = flash_t * 2.0
		if g > 0.0:
			h.light(p, 150, Color(c, 0.6 * minf(1.0, g)))
		h.disc(p + Vector2(0, 10), 70, Color("05081a"))
		h.disc(p + Vector2(0, 5), 70, c.darkened(0.5))
		h.disc(p, 66, c)
		h.disc(p + Vector2(0, -10), 50, c.lightened(0.22 if g > 0 else 0.05))
		if i == lit:
			h.ring(p, 76 + 8 * sin(h.life * 18), Color(C_WHITE, 0.8), 4.0)
			h.draw_arc(p, 88, -PI / 2, -PI / 2 + TAU * (1.0 - on_t / live), 48, C_CYAN, 6.0, true)
		if i == bad:
			for a in [PI / 4, -PI / 4]:
				var v := Vector2(cos(a), sin(a)) * 28
				h.draw_line(p - v, p + v, C_WHITE, 11.0, true)
		else:
			h.txt(str(i + 1), p + Vector2(0, 12), 38, C_DARK if i == lit else Color(1, 1, 1, 0.55))
	h.txt("MÉDIA", Vector2(180, 300), 26, C_DIM)
	h.txt("%d" % int(_avg() * 1000) if rts.size() else "--", Vector2(180, 366), 72, C_CYAN)
	h.txt("milésimos", Vector2(180, 398), 22, C_DIM, 0, "c")
	h.txt("PONTOS", Vector2(1100, 300), 26, C_DIM)
	h.txt("%d" % int(maxf(0, pts) * 100), Vector2(1100, 366), 72, C_YEL)
