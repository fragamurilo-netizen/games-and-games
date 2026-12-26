extends "res://scripts/reality/trials/mg_base.gd"
## Ritmo: quatro pistas, notas caindo no compasso.

const COLS := [Color("ff2e7e"), Color("ffc93c"), Color("3df08f"), Color("19e3ff")]
const NAMES := ["A", "S", "J", "K"]
const Y_HIT := 590.0
var notes: Array[Dictionary] = []
var speed := 420.0
var beat := 0.5
var pts := 0.0
var combo := 0
var top := 0
var glow_l := [0.0, 0.0, 0.0, 0.0]
var last := ""
var last_t := -9.0
var _bi := -1
var _plan := {}


func setup() -> void:
	title = "No compasso"
	hint = "Aperte A S J K (ou clique na pista) quando a nota cruzar a linha"
	time_total = 36.0
	beat = 60.0 / lerpf(96, 128, d)
	speed = lerpf(330, 470, d)
	curve = [[0.2, 0.0], [0.56, 0.32], [0.72, 0.57], [0.92, 0.86], [0.98, 1.0]]
	var x := 2.0
	var lane := 1
	while x < time_total - 1.6:
		var dens := 0.25 + 0.35 * x / time_total + 0.15 * d
		lane = clampi(lane + [-1, 1, 1, -1, 2, -2][rng.randi() % 6], 0, 3) if rng.randf() < 0.85 else lane
		notes.append({"t": x, "l": lane, "s": 0})
		if rng.randf() < dens * 0.32:
			notes.append({"t": x, "l": (lane + 2) % 4, "s": 0})
		x += beat * (0.5 if rng.randf() < dens * 0.55 else 1.0)


func lx(l: int) -> float:
	return 454.0 + 124.0 * l


func tick(dt: float) -> void:
	for i in 4:
		glow_l[i] = maxf(0.0, glow_l[i] - dt * 5.0)
	var b := int(t / beat)
	if b != _bi:
		_bi = b
		h.snd("bumbo" if b % 2 == 0 else "caixa")
	for n in notes:
		if n.s == 0 and t - n.t > 0.15:
			n.s = -1
			combo = 0
			last = "PASSOU"
			last_t = t


func _hit(l: int) -> void:
	glow_l[l] = 1.0
	var bn := {}
	var bd := 0.15
	for n in notes:
		if n.s == 0 and n.l == l and absf(n.t - t) < bd:
			bd = absf(n.t - t)
			bn = n
	var p := Vector2(lx(l), Y_HIT)
	if bn.is_empty():
		combo = 0
		pts -= 0.25
		h.snd("erro_leve")
		return
	bn.s = 1
	combo += 1
	top = maxi(top, combo)
	last_t = t
	h.snd("nota_%d" % (l + 1))
	bd *= lerpf(0.72, 1.28, d)     # mais folga nas provas fáceis
	if bd < 0.055:
		pts += 1.0
		last = "NA MOSCA!"
		h.burst(p, 18, COLS[l], 340)
	elif bd < 0.1:
		pts += 0.7
		last = "BOA"
		h.burst(p, 9, COLS[l], 240)
	else:
		pts += 0.35
		last = "QUASE"


func key(k: String, down: bool) -> void:
	if down:
		var l: int = {"esq": 0, "baixo": 1, "j": 2, "k": 3, "f": 1, "cima": 2, "1": 0, "2": 1, "3": 2, "4": 3}.get(k, -1)
		if l >= 0:
			_hit(l)


func click(p: Vector2, down: bool) -> void:
	if down:
		for l in 4:
			if absf(p.x - lx(l)) < 60:
				_hit(l)


func raw() -> float:
	return pts / maxf(1.0, notes.size())


func hud() -> String:
	return "x%d" % combo


func summary() -> String:
	return "Maior sequência: %d notas seguidas" % top


func bot(p: float, _dt: float) -> void:
	for i in notes.size():
		var n := notes[i]
		if n.s != 0 or n.t - t > 0.3:
			continue
		if not _plan.has(i):
			var miss := rng.randf() < lerpf(0.28, 0.01, p)
			_plan[i] = INF if miss else n.t + gauss(lerpf(0.095, 0.022, p))
		if t >= _plan[i]:
			_plan[i] = INF
			_hit(n.l)


func draw() -> void:
	crowd(660, Color("0a0d20"))
	var pulse := pow(1.0 - fmod(t, beat) / beat, 3.0) if h.phase == "jogo" else 0.0
	h.light(Vector2(230, 380), 170 + 50 * pulse, Color(C_MAG, 0.25 + 0.3 * pulse))
	h.light(Vector2(1050, 380), 170 + 50 * pulse, Color(C_CYAN, 0.25 + 0.3 * pulse))
	for x in [230.0, 1050.0]:
		h.rbox(Rect2(x - 82, 230, 164, 330), Color("10163a"), 16, 3)
		for q: Vector2 in [Vector2(x, 460), Vector2(x, 312)]:
			var r := (62.0 if q.y > 400 else 38.0) * (1.0 + 0.05 * pulse)
			h.disc(q, r, Color("2b3570"))
			h.disc(q, r * 0.78, Color("0a0e22"))
			h.disc(q, r * 0.34, Color("3f4b98"))
	h.rbox(Rect2(384, 92, 512, 560), Color(C_DARK, 0.92), 18, 3)
	for l in 4:
		var x := lx(l)
		var c: Color = COLS[l]
		var g: float = glow_l[l]
		h.draw_polygon(PackedVector2Array([Vector2(x - 58, 100), Vector2(x + 58, 100), Vector2(x + 58, 645), Vector2(x - 58, 645)]),
			PackedColorArray([Color(c, 0.0), Color(c, 0.0), Color(c, 0.12 + 0.35 * g), Color(c, 0.12 + 0.35 * g)]))
		h.draw_line(Vector2(x - 62, 100), Vector2(x - 62, 645), C_LINE, 1.5)
		h.ring(Vector2(x, Y_HIT), 41 + 5 * g, Color(c, 0.9), 5.0)
		h.disc(Vector2(x, Y_HIT), 33, Color(c, 0.12 + 0.5 * g))
		h.txt(NAMES[l], Vector2(x, Y_HIT + 13), 38, C_WHITE)
	h.draw_line(Vector2(390, Y_HIT), Vector2(890, Y_HIT), Color(1, 1, 1, 0.18), 3.0)
	for n in notes:
		if n.s == 1:
			continue
		var y: float = Y_HIT - (n.t - t) * speed
		if y < 104 or y > 640:
			continue
		var p := Vector2(lx(n.l), y)
		var c: Color = COLS[n.l] if n.s == 0 else Color("4a5280")
		h.light(p, 60, Color(c, 0.4))
		h.rbox(Rect2(p - Vector2(44, 15), Vector2(88, 30)), c, 15)
		h.rbox(Rect2(p - Vector2(34, 9), Vector2(68, 8)), Color(1, 1, 1, 0.55), 4)
	if t - last_t < 0.5 and h.phase == "jogo":
		h.txt(last, Vector2(640, 420), 44, C_DIM if last == "PASSOU" else C_WHITE, 0, "t")
	if combo >= 4:
		h.txt("%d SEGUIDAS" % combo, Vector2(1050, 205), 38, C_YEL, 0, "t")
