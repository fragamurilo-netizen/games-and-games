extends "res://scripts/reality/trials/mg_base.gd"
## Sequência de luzes e sons: seis painéis, a sequência cresce, dois erros encerram.

const COLS := [Color("ff2e7e"), Color("19e3ff"), Color("ffc93c"), Color("3df08f"), Color("a678ff"), Color("ff8a3c")]
var seq: Array[int] = []
var idx := 0
var mode := "mostra"    # mostra, repete, pausa
var clk := 0.0
var lit := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var lives := 2
var best := 0
var _shown := -1
var _wait := 0.0
var _fail := 0.0


func setup() -> void:
	title = "Luz e som"
	hint = "Veja a ordem das luzes e repita com as teclas 1 a 6 ou com o mouse"
	time_total = 80.0
	curve = [[1.0, 0.0], [4.0, 0.15], [5.5, 0.35], [7.1, 0.57], [8.5, 0.88], [11.0, 1.0]]
	for i in 2:
		_add()
	mode = "pausa"


func _add() -> void:
	var n := rng.randi_range(0, 5)
	if seq.size() and n == seq[-1] and rng.randf() < 0.8:
		n = (n + rng.randi_range(1, 5)) % 6
	seq.append(n)


func pad(i: int) -> Vector2:
	return Vector2(440 + 200 * (i % 3), 268 + 210 * (i / 3))


func _beat() -> float:
	return maxf(0.30, lerpf(0.68, 0.48, d) - 0.018 * seq.size())


func tick(dt: float) -> void:
	clk += dt
	_fail = maxf(0.0, _fail - dt)
	for i in 6:
		lit[i] = maxf(0.0, lit[i] - dt * 3.4)
	if mode == "pausa" and clk > 0.75:
		mode = "mostra"
		clk = 0.0
		_shown = -1
	elif mode == "mostra":
		var i := int(clk / _beat())
		if i != _shown:
			_shown = i
			if i < seq.size():
				lit[seq[i]] = 1.0
				h.snd("nota_%d" % seq[i])
			else:
				mode = "repete"
				idx = 0
				clk = 0.0
				_wait = 0.0


func _hit(i: int) -> void:
	if mode != "repete":
		return
	lit[i] = 1.0
	if i == seq[idx]:
		h.snd("nota_%d" % i)
		h.burst(pad(i), 10, COLS[i], 240, 0.5)
		idx += 1
		if idx >= seq.size():
			best = seq.size()
			h.pop(Vector2(640, 380), "%d CERTAS!" % best, C_GREEN, 46)
			h.snd("ponto")
			_add()
			mode = "pausa"
			clk = 0.0
	else:
		lives -= 1
		_fail = 0.6
		h.snd("erro")
		h.shake(0.6)
		h.flash(C_MAG, 0.3)
		if lives <= 0:
			done = true
		else:
			mode = "pausa"
			clk = -0.4


func key(k: String, down: bool) -> void:
	if down and k.is_valid_int() and int(k) in range(1, 7):
		_hit(int(k) - 1)


func click(p: Vector2, down: bool) -> void:
	if down:
		for i in 6:
			if p.distance_to(pad(i)) < 92:
				_hit(i)


func raw() -> float:
	return best + (float(idx) / seq.size() * 0.8 if mode == "repete" else 0.0)


func hud() -> String:
	return "NÍVEL %d" % seq.size()


func summary() -> String:
	return "Repetiu uma sequência de %d luzes" % best


func bot(p: float, dt: float) -> void:
	if mode != "repete":
		_wait = lerpf(0.75, 0.4, p)
		return
	_wait -= dt
	if _wait <= 0.0:
		_wait = lerpf(0.55, 0.28, p) * rng.randf_range(0.8, 1.3)
		# a memória de trabalho falha quando a sequência passa do alcance da pessoa
		var span := lerpf(3.4, 9.6, p) - 1.2 * (d - 0.5)
		var err := lerpf(0.02, 0.003, p) + 0.16 / (1.0 + exp(-(seq.size() - span) * 1.3))
		_hit(rng.randi_range(0, 5) if rng.randf() < err else seq[idx])


func draw() -> void:
	crowd(660, Color("0a0d20"))
	h.rbox(Rect2(310, 128, 660, 490), Color(C_PANEL, 0.9), 34, 3, C_MAG if _fail > 0 else C_LINE)
	for i in 6:
		var p := pad(i)
		var c: Color = COLS[i]
		var l: float = lit[i]
		var hov: bool = mode == "repete" and h.mouse.distance_to(p) < 92
		h.light(p, 190, Color(c, 0.55 * l))
		h.disc(p + Vector2(0, 9), 84, Color("05081a"))
		h.disc(p, 84 + (3 if hov else 0), c.darkened(0.62 - 0.62 * l))
		h.disc(p, 66, c.darkened(0.45 - 0.45 * l).lerp(Color.WHITE, 0.45 * l))
		h.ring(p, 84, Color(c, 0.9), 4.0)
		icon([0, 7, 1, 6, 5, 4][i], p + Vector2(0, -6), 27, Color(1, 1, 1, 0.55 + 0.45 * l))
		h.txt(str(i + 1), p + Vector2(0, 54), 24, Color(1, 1, 1, 0.85))
	# progresso
	var n := seq.size()
	for i in n:
		var x := 640.0 + (i - (n - 1) * 0.5) * 26.0
		var on := mode == "repete" and i < idx or mode == "mostra" and i <= _shown
		h.disc(Vector2(x, 643), 8, (C_GREEN if mode == "repete" else C_YEL) if on else C_LINE)
	h.txt("OLHE..." if mode != "repete" else "SUA VEZ!", Vector2(640, 119), 34, C_YEL if mode != "repete" else C_GREEN, 0, "t")
	h.txt("VIDAS", Vector2(1100, 290), 24, C_DIM)
	for i in 2:
		icon(4, Vector2(1072 + 56 * i, 330), 22, C_MAG if i < lives else C_LINE)
	h.txt("RECORDE", Vector2(180, 290), 24, C_DIM)
	h.txt(str(best), Vector2(180, 356), 70, C_YEL)
