extends "res://scripts/reality/trials/mg_base.gd"
## Pontaria: alvos cruzam o palco em três faixas; miolo vale mais, coração não pode.

var tg: Array[Dictionary] = []
var next_in := 0.2
var pts := 0.0
var maxp := 0.0
var shots := 0
var hits := 0
var holes: Array[Dictionary] = []
var cool := 0.0
var kick := 0.0
var _tgt := -1
var _seq := 0
var _wait := 0.3
var _aimp := Vector2(640, 360)
var _err := Vector2.ZERO
var _key := false


func setup() -> void:
	title = "Pontaria"
	hint = "Mire com o mouse (ou setas) e clique nos alvos; o miolo vale mais e o coração desconta"
	time_total = 40.0
	curve = [[0.02, 0.0], [0.22, 0.22], [0.55, 0.56], [0.82, 0.88], [0.95, 1.0]]


func tick(dt: float) -> void:
	cool -= dt
	kick = maxf(0.0, kick - dt * 6.0)
	next_in -= dt
	if next_in <= 0.0:
		next_in = lerpf(1.35, 0.85, d) * rng.randf_range(0.8, 1.2) * (1.0 - 0.3 * t / time_total)
		if t < time_total - 2.0:
			var lane := rng.randi() % 3
			var dir := -1.0 if rng.randf() < 0.5 else 1.0
			var r := rng.randf()
			var kind := "ouro" if r < 0.12 else ("coracao" if r < 0.30 else "alvo")
			var sp := lerpf(190, 290, d) * rng.randf_range(0.8, 1.2) * (1.0 + 0.45 * t / time_total) * (1.35 if kind == "ouro" else 1.0)
			_seq += 1
			tg.append({"id": _seq, "k": kind, "p": Vector2(120.0 if dir > 0 else 1160.0, 210.0 + 140.0 * lane), "y0": 210.0 + 140.0 * lane,
				"v": dir * sp, "r": 34.0 if kind == "ouro" else 48.0, "a": rng.randf() * TAU, "w": rng.randf_range(0, 26), "dead": 0.0, "age": 0.0})
			if kind != "coracao":
				maxp += 1.5 if kind == "ouro" else 1.0
	for i in range(tg.size() - 1, -1, -1):
		var q := tg[i]
		q.age += dt
		if q.dead > 0.0:
			q.dead += dt
			if q.dead > 0.35:
				tg.remove_at(i)
			continue
		q.p.x += q.v * dt
		q.p.y = q.y0 + sin(q.a + q.age * 3.0) * q.w
		if q.p.x < 90 or q.p.x > 1190:
			tg.remove_at(i)
	for q in holes:
		q.t += dt
	while holes.size() and holes[0].t > 1.2:
		holes.pop_front()
	var v := Vector2(float(held("dir")) - float(held("esq")), float(held("baixo")) - float(held("cima")))
	if v != Vector2.ZERO:
		h.mouse = (h.mouse + v.normalized() * 620.0 * dt).clamp(Vector2(60, 100), Vector2(1220, 650))


func key(k: String, down: bool) -> void:
	if down and k in ["acao", "ok"]:
		_fire(h.mouse)


func click(p: Vector2, down: bool) -> void:
	if down:
		_fire(p)


func _fire(p: Vector2) -> void:
	if cool > 0.0:
		return
	cool = 0.22
	kick = 1.0
	shots += 1
	h.snd("disparo")
	for i in range(tg.size() - 1, -1, -1):
		var q := tg[i]
		if q.dead > 0.0:
			continue
		var dd: float = p.distance_to(q.p)
		if dd <= q.r:
			q.dead = 0.001
			if q.k == "coracao":
				pts -= 0.8
				h.pop(q.p, "ESSE NÃO!", C_MAG, 36)
				h.snd("erro")
				h.shake(0.5)
				h.burst(q.p, 16, C_MAG, 260)
			else:
				hits += 1
				var f: float = dd / q.r
				var g := 1.0 if f < 0.34 else (0.75 if f < 0.68 else 0.5)
				pts += g * (1.5 if q.k == "ouro" else 1.0)
				h.pop(q.p, "MIOLO!" if g == 1.0 else "+%d" % int(g * 100), C_YEL if g == 1.0 else C_WHITE, 38 if g == 1.0 else 30)
				h.snd("ponto" if g < 1.0 else "ponto_alto")
				h.burst(q.p, 24, C_YEL if q.k == "ouro" else C_CYAN, 380)
			return
	pts -= 0.12
	holes.append({"p": p, "t": 0.0})


func raw() -> float:
	return clampf(pts / maxf(1.0, maxp), 0.0, 1.0)


func hud() -> String:
	return "%d PONTOS" % int(maxf(0.0, pts) * 100)


func summary() -> String:
	return "%d acertos em %d tiros" % [hits, shots]


func bot(p: float, dt: float) -> void:
	var q := {}
	for x in tg:
		if x.id == _tgt and x.dead == 0.0:
			q = x
	if q.is_empty():
		_wait -= dt
		if _wait > 0.0:
			return
		for x in tg:
			if x.dead == 0.0 and x.age > 0.25 and (x.k != "coracao" or rng.randf() < lerpf(0.02, 0.0, p)):
				_tgt = x.id
				_wait = lerpf(0.75, 0.16, p) * rng.randf_range(0.7, 1.3)
				var a := rng.randf() * TAU
				_err = Vector2(cos(a), sin(a)) * absf(gauss(lerpf(66, 13, p)))
				return
		return
	h.mouse = h.mouse.lerp(q.p + _err, 1.0 - exp(-dt * lerpf(5, 14, p)))
	_wait -= dt
	if _wait <= -0.12:
		_fire(q.p + _err)
		_tgt = -1
		_wait = lerpf(0.55, 0.12, p)


func draw() -> void:
	# barraca
	h.rbox(Rect2(70, 96, 1140, 556), Color("10163c"), 26, 4, C_LINE)
	for i in 19:
		var x := 82.0 + i * 59.0
		h.draw_colored_polygon(PackedVector2Array([Vector2(x, 100), Vector2(x + 59, 100), Vector2(x + 59, 122), Vector2(x + 29.5, 146), Vector2(x, 122)]), C_MAG if i % 2 == 0 else Color("eef0ff"))
	for k in 3:
		var y := 268.0 + 140.0 * k
		h.rbox(Rect2(86, y, 1108, 16), Color("39458c"), 8)
		h.rbox(Rect2(86, y, 1108, 5), Color("5a68b8"), 3)
	for q in tg:
		var s: float = 1.0 - clampf(q.dead / 0.35, 0.0, 1.0)
		var p: Vector2 = q.p
		h.draw_line(Vector2(p.x, p.y + q.r * 0.8), Vector2(p.x, q.y0 + 60), Color("8a94c8"), 6.0)
		h.push_xf(p, 0.0, Vector2(maxf(0.03, s), 1.0))
		if q.k == "coracao":
			h.disc(Vector2.ZERO, q.r, Color("fff0f6"))
			icon(4, Vector2(0, 2), q.r * 0.72, C_MAG)
		else:
			var gold: bool = q.k == "ouro"
			if gold:
				h.light(Vector2.ZERO, 90, Color(C_YEL, 0.6))
			h.disc(Vector2.ZERO, q.r, C_YEL if gold else C_WHITE)
			h.disc(Vector2.ZERO, q.r * 0.82, Color("b8791a") if gold else C_CYAN.darkened(0.25))
			h.disc(Vector2.ZERO, q.r * 0.6, C_YEL if gold else C_WHITE)
			h.disc(Vector2.ZERO, q.r * 0.34, C_MAG)
		h.reset_xf()
	for q in holes:
		h.disc(q.p, 6, Color(0, 0, 0, 0.8 * (1.0 - q.t / 1.2)))
	# mira
	var m: Vector2 = h.mouse
	var o := 16.0 + 14.0 * kick
	h.ring(m, o + 8, Color(C_WHITE, 0.95), 3.0)
	for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		h.draw_line(m + v * o * 0.6, m + v * (o + 20), C_MAG, 4.0, true)
	h.disc(m, 3, C_MAG)
