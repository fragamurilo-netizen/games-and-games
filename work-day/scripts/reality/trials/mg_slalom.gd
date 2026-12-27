extends "res://scripts/reality/trials/mg_base.gd"

const ROW := 512.0
var gates: Array = []
var index := 0
var x := 640.0
var vx := 0.0
var points := 0.0
var hits := 0
var span := 60.0
var period := 1.5
var current := 0.0
var spray: Array = []


func setup() -> void:
	title = "Entre boias"
	hint = "A e D ou setas para remar. Com o mouse, segure na direção desejada. Passe entre as boias."
	span = lerpf(89.0, 55.0, d)
	period = lerpf(1.95, 1.42, d)
	current = float(h.def.get("corrente", 1.0))
	var n := int(h.def.get("portais", 16))
	var prev := x
	for i in n:
		var center := clampf(prev + rng.randf_range(-290.0, 290.0), 330.0, 950.0)
		gates.append({"time": (i + 1) * period, "base": center, "swing": rng.randf_range(-33.0, 33.0) * current, "err": gauss(1.0)})
		prev = center
	time_total = period * n + 0.25
	curve = [[0.0, 0.0], [0.55, 0.56], [0.92, 1.0]]


func _center(g: Dictionary, time: float) -> float:
	return g.base + sin(time * 2.6 + g.time) * g.swing


func tick(dt: float) -> void:
	var steering := float(held("dir")) - float(held("esq"))
	if held("botao"): steering = clampf((h.mouse.x - x - vx * 0.13) / 50.0, -1.0, 1.0)
	vx += (steering * 514.0 - vx) * (1.0 - exp(-7.2 * dt))
	x = clampf(x + dt * (vx + sin(t * 3.1) * current * (36.0 + 42.0 * d)), 210.0, 1070.0)
	if spray.is_empty() or t - spray.back().y > 0.036:
		spray.append(Vector2(x, t))
		if spray.size() > 14: spray.pop_front()
	while index < gates.size() and t >= gates[index].time:
		var miss := absf(x - _center(gates[index], gates[index].time))
		var pos := Vector2(x, ROW)
		if miss <= span:
			points += 1.0 - 0.3 * miss / span
			hits += 1
			h.burst(pos, 8, C_CYAN)
			h.snd("ponto")
		else:
			h.pop(pos, "FORA", C_MAG, 26)
			h.snd("erro")
		index += 1
	done = index == gates.size()


func bot(p: float, _dt: float) -> void:
	if index >= gates.size(): return
	var g: Dictionary = gates[index]
	var goal: float = _center(g, g.time) + g.err * lerpf(182.0, 0.0, p)
	var delta: float = goal - x - vx * 0.122
	for key_id: String in ["esq", "dir"]:
		if delta * (-1 if key_id == "esq" else 1) > 4: h.press(key_id)
		else: h.release(key_id)


func hud() -> String: return "%d / %d" % [hits, gates.size()]
func raw() -> float: return points / gates.size()
func summary() -> String: return "%d de %d portais • precisão no centro vale mais" % [hits, gates.size()]


func draw() -> void:
	h.rbox(Rect2(170, 112, 940, 516), Color("083352"), 24, 4, Color("257793"))
	for i in 68:
		var y := 135.0 + fposmod(117.0 * i + t * (155.0 + 6.0 * (i % 7)), 452.0)
		var px := 205.0 + fposmod(i * 183.4, 860.0) + sin(3.1 * t + i) * 11.0
		h.limb(Vector2(px, y), Vector2(px + 5, y + 21), 2.5, Color(0.2, 0.85, 1, 0.23))
	for i in range(index, mini(index + 4, gates.size())):
		var g: Dictionary = gates[i]
		var y: float = ROW - (g.time - t) * 310.0 / period
		if y < 132: continue
		var tx := _center(g, t)
		var color := C_GREEN if i == index else C_CYAN
		h.draw_dashed_line(Vector2(tx - span, y), Vector2(tx + span, y), color, 3.0, 10.0)
		for s: float in [-1.0, 1.0]:
			var buoy := Vector2(tx + s * (span + 14), y)
			h.disc(buoy + Vector2(1, 6), 16, C_DARK)
			h.disc(buoy, 15, color)
			h.ring(buoy, 9, C_WHITE, 3)
			h.txt(str(i + 1), buoy + Vector2(s * 38, 8), 22, color)
	var pos := Vector2(x, ROW)
	for sample: Vector2 in spray:
		var sec := t - sample.y
		for side: float in [-1.0, 1.0]:
			h.disc(Vector2(sample.x + side * (12.0 + sec * 58.0), ROW + sec * 198.0), 4.0 - sec * 6, Color(0.72, 0.97, 1, 0.58))
	h.push_xf(pos, vx * 0.0007, Vector2.ONE)
	h.limb(Vector2(0, -32), Vector2(0, 31), 31, C_YEL)
	h.limb(Vector2(0, -19), Vector2(0, 17), 17, C_PANEL)
	var tip := Vector2.from_angle(sin(t * 8.0) * 0.46) * 49.0
	h.limb(-tip, tip, 5, C_WHITE)
	for side: float in [-1.0, 1.0]: h.limb(tip * side * 0.67, tip * side, 12, C_MAG)
	h.disc(Vector2.ZERO, 12, Color("bc764a"))
	h.disc(Vector2(0, 2), 9, Color("45283a"))
	h.reset_xf()
