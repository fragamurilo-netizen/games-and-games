extends "res://scripts/reality/trials/mg_base.gd"
## Raciocínio rápido: contas, trocos, sequências e contagem, com quatro respostas.

var q := ""
var sub := ""
var opts: Array[int] = []
var ans := 0
var right := 0
var wrong := 0
var nq := 0
var freeze := 0.0
var picked := -1
var shapes: Array = []
var _wait := -1.0


func setup() -> void:
	title = "Conta rápida"
	hint = "Responda com as teclas 1 a 4 ou clique; erro desconta e trava por um instante"
	time_total = lerpf(50.0, 40.0, d)
	curve = [[0.0, 0.0], [5.0, 0.25], [9.5, 0.57], [17.0, 0.86], [23.0, 1.0]]
	_next()


func _next() -> void:
	nq += 1
	picked = -1
	shapes.clear()
	var lv := clampf(d * 0.6 + nq * 0.03, 0.0, 1.0)
	var k := rng.randi() % 6
	match k:
		0:
			var a := rng.randi_range(6, int(lerpf(20, 60, lv)))
			var b := rng.randi_range(4, int(lerpf(15, 45, lv)))
			sub = "Quanto dá?"
			q = "%d + %d" % [a, b]
			ans = a + b
		1:
			var a := rng.randi_range(15, int(lerpf(30, 90, lv)))
			var b := rng.randi_range(4, mini(a - 3, int(lerpf(12, 40, lv))))
			sub = "Quanto dá?"
			q = "%d - %d" % [a, b]
			ans = a - b
		2:
			var a := rng.randi_range(2, int(lerpf(6, 9, lv)))
			var b := rng.randi_range(3, int(lerpf(7, 12, lv)))
			sub = "Quanto dá?"
			q = "%d x %d" % [a, b]
			ans = a * b
		3:
			var s := rng.randi_range(2, int(lerpf(5, 11, lv)))
			var a := rng.randi_range(1, 12)
			sub = "Qual é o próximo número?"
			q = "%d   %d   %d   ?" % [a, a + s, a + s * 2]
			ans = a + s * 3
		4:
			var v := rng.randi_range(6, 45)
			var n: int = 50 if v > 20 else 20
			sub = "Quanto volta de troco?"
			q = "Paga %d com %d" % [v, n]
			if v == n:
				v -= 3
				q = "Paga %d com %d" % [v, n]
			ans = n - v
		5:
			var n := rng.randi_range(6, int(lerpf(10, 17, lv)))
			sub = "Quantas estrelas há aqui?"
			q = ""
			ans = n
			var cells := range(32)
			for i in n:
				var j := rng.randi() % cells.size()
				shapes.append(Vector2(cells[j] % 8, cells[j] / 8) + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)))
				cells.remove_at(j)
	opts = [ans]
	while opts.size() < 4:
		var o: int = ans + [1, -1, 2, -2, 10, -10, 3, -3][rng.randi() % 8] * (1 if rng.randf() < 0.8 else 2)
		if o >= 0 and not o in opts:
			opts.append(o)
	for i in range(3, 0, -1):
		var j := rng.randi_range(0, i)
		var a := opts[i]
		opts[i] = opts[j]
		opts[j] = a
	_wait = -1.0


func rect(i: int) -> Rect2:
	return Rect2(232 + 412 * (i % 2), 430 + 112 * (i / 2), 404, 100)


func tick(dt: float) -> void:
	if picked >= 0:
		freeze -= dt
		if freeze <= 0.0:
			_next()


func _pick(i: int) -> void:
	if picked >= 0:
		return
	picked = i
	if opts[i] == ans:
		right += 1
		freeze = 0.18
		h.snd("ponto")
		h.burst(rect(i).get_center(), 18, C_GREEN, 320)
	else:
		wrong += 1
		freeze = 0.9
		h.snd("erro")
		h.shake(0.4)


func key(k: String, down: bool) -> void:
	if down and k in ["1", "2", "3", "4"]:
		_pick(int(k) - 1)


func click(p: Vector2, down: bool) -> void:
	if down:
		for i in 4:
			if rect(i).has_point(p):
				_pick(i)


func raw() -> float:
	return maxf(0.0, right - wrong * 0.6)


func hud() -> String:
	return "%d CERTAS" % right


func summary() -> String:
	return "%d certas e %d erradas" % [right, wrong]


func bot(p: float, dt: float) -> void:
	if picked >= 0:
		return
	if _wait < 0.0:
		_wait = lerpf(5.6, 1.45, p) * rng.randf_range(0.65, 1.4) * (1.0 + (ans * 0.05 - 0.3 if shapes.size() else 0.0))
	_wait -= dt
	if _wait <= 0.0:
		var i := opts.find(ans)
		if rng.randf() < lerpf(0.26, 0.02, p):
			i = (i + rng.randi_range(1, 3)) % 4
		_pick(i)


func draw() -> void:
	h.light(Vector2(640, 260), 460, Color(C_CYAN, 0.10))
	h.rbox(Rect2(232, 112, 816, 296), Color(C_PANEL, 0.95), 30, 3)
	h.rbox(Rect2(262, 112, 756, 6), C_CYAN, 6)
	h.txt("PERGUNTA %d" % nq, Vector2(262, 162), 24, C_YEL, -1)
	h.txt(sub, Vector2(640, 172), 30, C_DIM, 0, "c")
	if shapes.size():
		for s: Vector2 in shapes:
			star(Vector2(640 + (s.x - 3.5) * 80, 225 + s.y * 46), 19, C_YEL)
	else:
		h.txt(q, Vector2(640, 318), 116, C_WHITE)
	for i in 4:
		var r := rect(i)
		var hov: bool = r.has_point(h.mouse) and picked < 0
		var bg := Color("232c68") if not hov else Color("313d8c")
		var bc := C_CYAN if hov else Color("4350ae")
		if picked >= 0:
			if opts[i] == ans:
				bg = Color("146b45")
				bc = C_GREEN
			elif i == picked:
				bg = Color("7a1440")
				bc = C_MAG
		h.rbox(Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.35), 20)
		h.rbox(r, bg, 20, 3, bc)
		h.rbox(Rect2(r.position + Vector2(18, 24), Vector2(52, 52)), C_DARK, 14)
		h.txt(str(i + 1), r.position + Vector2(44, 63), 36, C_YEL)
		h.txt(str(opts[i]), r.get_center() + Vector2(16, 22), 62, C_WHITE)
	person(Vector2(120, 640), 1.55, C_MAG, 0.0, [0.3, -2.75], [0.15, -0.15], 0.0, Color("c98a5e"), picked >= 0 and opts[picked] != ans)
	person(Vector2(1160, 640), 1.55, C_GREEN.darkened(0.25), 0.0, [0.4, -0.4], [0.15, -0.15], 0.0, Color("7a4a30"))
