extends "res://scripts/reality/trials/mg_base.gd"
## Empilhar: a caixa vem balançando; o que sobra para fora é cortado. Três erros totais encerram.

const BH := 40.0
const GOAL := 18
var tower: Array[Dictionary] = []    # {x, w, c}
var x := 640.0
var w := 260.0
var phase0 := 0.0
var clk := 0.0
var perfect := 0
var cuts: Array[Dictionary] = []
var cam := 0.0
var end_t := -1.0
var wob := 0.0
var _aim := -1.0


func setup() -> void:
	title = "Torre de caixas"
	hint = "Aperte ESPAÇO ou clique para soltar a caixa bem em cima da torre"
	time_total = 60.0
	w = lerpf(290, 240, d)
	curve = [[0.0, 0.0], [0.3, 0.15], [0.56, 0.4], [0.72, 0.58], [1.0, 0.86], [1.08, 1.0]]
	tower.append({"x": 640.0, "w": w, "c": C_MAG})
	phase0 = 0.0


func _freq() -> float:
	return lerpf(0.30, 0.40, d) * (1.0 + 0.052 * (tower.size() - 1))


func _bx(c: float) -> float:
	# vai e vem em triângulo suavizado
	return 640.0 + 330.0 * sin(TAU * c * _freq() + phase0)


func tick(dt: float) -> void:
	clk += dt
	x = _bx(clk)
	wob = move_toward(wob, 0.0, dt * 1.4)
	cam = lerpf(cam, maxf(0.0, (tower.size() - 7) * BH), dt * 5.0)
	for c in cuts:
		c.v += 1100 * dt
		c.y += c.v * dt
		c.x += c.vx * dt
		c.r += c.vr * dt
	if cuts.size() > 8:
		cuts.pop_front()
	if end_t >= 0.0 and t > end_t + 1.0:
		done = true


func _drop() -> void:
	if end_t >= 0.0 or clk < 0.15:
		return
	var b := tower[-1]
	var off: float = x - b.x
	var col := Color.from_hsv(fposmod(0.93 - tower.size() * 0.045, 1.0), 0.72, 1.0)
	var y := 610.0 - tower.size() * BH
	if absf(off) >= w:
		cuts.append({"x": x, "y": y, "w": w, "c": col, "v": 0.0, "vx": 0.0, "vr": signf(off) * 2.0, "r": 0.0})
		h.snd("erro")
		h.shake(0.8)
		end_t = t
		return
	if absf(off) < lerpf(11.0, 8.0, d):
		off = 0.0
		perfect += 1
		w = minf(w + 7.0, 290.0)
		h.pop(Vector2(b.x, y + cam), "PERFEITO!", C_YEL, 40)
		h.burst(Vector2(b.x, y + cam), 22, C_YEL, 360)
		h.snd("ponto")
	else:
		var cut := absf(off)
		w -= cut
		var cx: float = b.x + off * 0.5
		cuts.append({"x": cx + signf(off) * (w * 0.5 + cut * 0.5), "y": y, "w": cut, "c": col, "v": 0.0, "vx": signf(off) * 90.0, "vr": signf(off) * 3.0, "r": 0.0})
		off = off * 0.5
		h.snd("bloco")
		h.shake(0.16)
		wob = 0.5
	tower.append({"x": b.x + off, "w": w, "c": col})
	clk = 0.0
	phase0 = PI if rng.randf() < 0.5 else 0.0
	phase0 += PI / 2
	_aim = -1.0
	if w < 9.0 or tower.size() > GOAL:
		end_t = t
		if tower.size() > GOAL:
			h.snd("vitoria_curta")


func key(k: String, down: bool) -> void:
	if down and k in ["acao", "ok"]:
		_drop()


func click(_p: Vector2, down: bool) -> void:
	if down:
		_drop()


func raw() -> float:
	return (tower.size() - 1.0) / GOAL + (0.1 * (time_total - end_t) / time_total if tower.size() > GOAL else 0.0)


func hud() -> String:
	return "%d ANDARES" % (tower.size() - 1)


func summary() -> String:
	return "%d andares, %d encaixes perfeitos" % [tower.size() - 1, perfect]


func bot(p: float, _dt: float) -> void:
	if end_t >= 0.0:
		return
	if _aim < 0.0:
		# escolhe a passagem pelo centro e erra o tempo como gente
		var c := 0.45
		while c < 9.0 and signf(_bx(c) - tower[-1].x) == signf(_bx(c + 0.01) - tower[-1].x):
			c += 0.01
		_aim = maxf(0.2, c + gauss(lerpf(0.052, 0.012, p)))
	if clk >= _aim:
		_drop()


func _crate(p: Vector2, bw: float, c: Color) -> void:
	h.rbox(Rect2(p.x - bw * 0.5, p.y, bw, BH - 3), c.darkened(0.25), 5)
	h.draw_rect(Rect2(p.x - bw * 0.5 + 3, p.y + 3, maxf(1, bw - 6), 8), c.lightened(0.35))
	h.draw_rect(Rect2(p.x - bw * 0.5 + 3, p.y + 11, maxf(1, bw - 6), BH - 18), c)
	if bw > 60:
		for q in [-0.32, 0.32]:
			h.draw_rect(Rect2(p.x + bw * q - 5, p.y + 3, 10, BH - 9), Color(0, 0, 0, 0.16))


func draw() -> void:
	h.light(Vector2(640, 420), 520, Color(C_MAG, 0.13))
	# prédio de fundo e régua
	for i in 20:
		var y := 610.0 - i * BH + cam
		if y > 92 and y < 640:
			h.draw_line(Vector2(290, y), Vector2(310, y), C_LINE, 3)
			if i % 2 == 0:
				h.txt(str(i), Vector2(266, y + 9), 24, C_YEL if i == tower.size() - 1 else C_DIM)
	h.rbox(Rect2(250, 610 + cam, 780, 60), Color("222b5e"), 12)
	h.rbox(Rect2(250, 610 + cam, 780, 10), Color("39458c"), 5)
	var sway := sin(h.life * 9.0) * wob
	for i in tower.size():
		var b := tower[i]
		var y := 610.0 - (i + 1) * BH + cam + 0.0
		if y < 660:
			_crate(Vector2(b.x + sway * i * 0.8, y), b.w, b.c)
	for c in cuts:
		if c.y + cam < 760:
			h.push_xf(Vector2(c.x, c.y - 0 + cam), c.r)
			_crate(Vector2(0, -BH), c.w, c.c)
			h.reset_xf()
	if end_t < 0.0:
		var y := 610.0 - (tower.size() + 1) * BH + cam - 26
		h.draw_line(Vector2(300, 100), Vector2(980, 100), Color("4a5596"), 8.0, true)
		h.rbox(Rect2(x - 28, 92, 56, 20), C_YEL, 6)
		h.draw_line(Vector2(x, 110), Vector2(x, y), Color("d8b98a"), 3.0, true)
		h.draw_line(Vector2(x, y - 22), Vector2(x - w * 0.4, y), Color("d8b98a"), 3.0, true)
		h.draw_line(Vector2(x, y - 22), Vector2(x + w * 0.4, y), Color("d8b98a"), 3.0, true)
		_crate(Vector2(x, y), w, Color.from_hsv(fposmod(0.93 - tower.size() * 0.045, 1.0), 0.72, 1.0))
	person(Vector2(1120, 640), 1.5, C_CYAN.darkened(0.1), sin(h.life * 1.4) * 0.03, [2.5, -2.5] if perfect and wob == 0 else [0.5, -2.2])
	person(Vector2(150, 640), 1.5, C_YEL.darkened(0.15), 0.0, [0.4, -0.4 - 0.2 * sin(h.life * 2)], [0.15, -0.15], 0.0, Color("8d5a3b"))
