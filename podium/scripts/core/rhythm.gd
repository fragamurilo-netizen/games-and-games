class_name Rhythm
extends RefCounted
## Trilha de ritmo: notas que chegam a uma linha e pedem uma tecla. Base das corridas, da natação,
## do remo, da canoagem e das séries com música.

var pos := 0.0                     # batida atual
var freq := 2.0                    # batidas por segundo
var notes: Array = []              # {b, k, done, len, held}
var gen: Callable                  # gen(i) -> {b, k} ou {} para acabar
var window := 0.17                 # segundos aceitos para cada lado
var perfect := 0.055
var on_judge: Callable             # (nota, qualidade 0..1, "perfeito"|"bom"|"ruim"|"perdeu")
var streak := 0
var last := ""
var last_t := 9.0
var last_err := 0.0
var strict := true                 # tecla fora de hora conta como erro
var _i := 0
var _flash := {}
var _bot_plan := -1
var _bot_err := 0.0


func _init(g: Callable, j: Callable, f := 2.0) -> void:
	gen = g
	on_judge = j
	freq = f
	window *= Sport.ease_k()
	perfect *= Sport.ease_k()


func _fill() -> void:
	while notes.is_empty() or float(notes[-1]["b"]) < pos + 9.0:
		var n: Dictionary = gen.call(_i)
		if n.is_empty():
			return
		_i += 1
		n["done"] = 0
		notes.append(n)


## Próxima nota ainda não julgada.
func next() -> Dictionary:
	for n: Dictionary in notes:
		if n["done"] == 0:
			return n
	return {}


func step(dt: float) -> void:
	pos += freq * dt
	last_t += dt
	_fill()
	for k: String in ["left", "right", "up", "down", "a", "b", "x", "y"]:
		if Ctl.hit(k):
			_press(k)
	# no controle, ombros e gatilhos também fazem esquerda e direita
	if Ctl.pad:
		if Ctl.hit("l"):
			_press("left")
		if Ctl.hit("r"):
			_press("right")
	for n: Dictionary in notes:
		if n["done"] == 0 and (float(n["b"]) - pos) / freq < -window:
			n["done"] = -1
			_result(n, 0.0, "perdeu")
	while notes.size() > 0 and float(notes[0]["b"]) < pos - 3.0:
		notes.pop_front()


func _press(k: String) -> void:
	var n := next()
	if n.is_empty():
		return
	var e := (float(n["b"]) - pos) / freq
	if absf(e) <= window:
		if n["k"] != k:
			if strict:
				n["done"] = -1
				_result(n, 0.0, "ruim")
			return
		n["done"] = 1
		last_err = -e
		var q := clampf(1.0 - maxf(0.0, absf(e) - perfect) / (window - perfect), 0.0, 1.0)
		_flash[k] = 1.0
		_result(n, 0.35 + 0.65 * q, "perfeito" if absf(e) <= perfect else "bom")
	elif strict and e < 0.55 / freq + window and n["k"] == k:
		n["done"] = -1
		last_err = -e
		_result(n, 0.0, "ruim")


func _result(n: Dictionary, q: float, g: String) -> void:
	streak = streak + 1 if q > 0.0 else 0
	last = g
	last_t = 0.0
	if g == "perfeito":
		Ctl.rumble(0.22, 0.0, 0.05)
	elif q <= 0.0:
		Ctl.rumble(0.0, 0.3, 0.10)
	on_judge.call(n, q, g)


## Robô: aperta na hora com erro proporcional a (1 - skill).
func bot(skill: float, rng: RandomNumberGenerator) -> void:
	for k: String in ["a", "b", "x", "y"]:
		Ctl.bot_btn[k] = false
	Ctl.bot_dir = Vector2.ZERO
	var n := next()
	if n.is_empty():
		return
	var id := int(float(n["b"]) * 1000.0)
	if id != _bot_plan:
		_bot_plan = id
		_bot_err = rng.randfn(0.0, (1.0 - skill) * 0.12)
	if (float(n["b"]) - pos) / freq <= _bot_err + 0.008:
		match n["k"]:
			"left": Ctl.bot_dir.x = -1
			"right": Ctl.bot_dir.x = 1
			"up": Ctl.bot_dir.y = 1
			"down": Ctl.bot_dir.y = -1
			_: Ctl.bot_btn[n["k"]] = true


const COLS := {"left": Color("#F1F4F5"), "right": Color("#4FB4EE"), "up": Color("#F2B93B"), "down": Color("#a98cf0"), "a": Color("#F2B93B"), "b": Color("#8f6bff"), "x": Color("#58b6ff"), "y": Color("#ff8ac0")}


func draw(h: Hud, y := -1.0, w := 760.0) -> void:
	if y < 0.0:
		y = h.H - 128.0
	var x0 := h.W * 0.5 - w * 0.5
	var hx := x0 + 130.0
	h.slab(Rect2(x0, y - 42, w, 84), Color(Hud.NAVY, 0.82), 22)
	h.draw_line(Vector2(hx, y), Vector2(x0 + w - 24, y), Color(1, 1, 1, 0.14), 4)
	var pw := perfect * freq * 95.0
	h.draw_rect(Rect2(hx - maxf(pw, 4.0), y - 36, maxf(pw, 4.0) * 2, 72), Color(Hud.TEAL, 0.25))
	h.draw_circle(Vector2(hx, y), 33, Color(1, 1, 1, 0.12), true, -1, true)
	h.draw_arc(Vector2(hx, y), 33, 0, TAU, 40, Color.WHITE if last_t > 0.12 else (Hud.TEAL if last in ["perfeito", "bom"] else Hud.CORAL), 4 + 6 * maxf(0, 1 - last_t * 8), true)
	for n: Dictionary in notes:
		var x := hx + (float(n["b"]) - pos) * 95.0
		if x < x0 + 20 or x > x0 + w - 30:
			continue
		var c: Color = COLS[n["k"]]
		var p := Vector2(x, y)
		if n["done"] == 1:
			h.draw_circle(p, 26 + 30 * minf(last_t * 4, 1), Color(c, maxf(0.0, 0.6 - last_t * 3)), true, -1, true)
			continue
		if n["done"] == -1:
			c = Color(0.45, 0.48, 0.6)
		var r := 26.0 if n["k"] in ["left", "right", "up", "down"] or not n.has("big") else 32.0
		h.draw_circle(p, r, Color(Hud.NAVY, 0.9), true, -1, true)
		h.draw_circle(p, r - 3, c, true, -1, true)
		var a: Variant = {"left": PI, "right": 0.0, "up": -PI / 2, "down": PI / 2}.get(n["k"])
		if a != null:
			var d := Vector2.from_angle(a)
			var s := d.orthogonal()
			h.draw_colored_polygon(PackedVector2Array([p + d * 14, p - d * 9 + s * 13, p - d * 9 - s * 13]), Hud.NAVY)
		else:
			h.in_circle(p, n["k"], 20, Hud.NAVY, 46)
	if last_t < 0.5:
		var tx: String = {"perfeito": "PERFEITO", "bom": "BOM", "ruim": "CEDO" if last_err < 0 else "FORA", "perdeu": "PERDEU"}[last]
		h.text(Vector2(hx, y - 62 - 14 * minf(last_t * 6, 1)), tx, 28, Color(Hud.TEAL if last == "perfeito" else (Hud.GOLD if last == "bom" else Hud.CORAL), 1.0 - last_t * 2), "destaque", 0, 6)
	if streak >= 5:
		h.text(Vector2(x0 + 52, y), "%dx" % streak, 34, Hud.GOLD, "numero")
