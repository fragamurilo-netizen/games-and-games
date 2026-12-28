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
var _wrong_key := false
var _bot_plan := -1
var _bot_err := 0.0
var single_allowed := false


static func one_button() -> bool:
	return not Ctl.bot_on and bool(Save.d["opcoes"].get("ritmo_unico", false))


static func pulse() -> bool:
	return Ctl.hit("r") or Ctl.hit("l") or Ctl.hit("left") or Ctl.hit("right")


## Só as trilhas em que esquerda e direita são a mesma ação alternada.
func single() -> bool:
	return single_allowed and one_button()


func cue() -> String:
	return "Toque {r}" if single() else "Alterne {left} {right}"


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
	for n: Dictionary in notes:
		if n["done"] == 0 and (float(n["b"]) - pos) / freq < -window:
			n["done"] = -1
			_result(n, 0.0, "perdeu")
	# As duas entradas de cada lado são equivalentes. Direcional e ombro
	# no mesmo quadro batem uma só nota, mesmo nas janelas ampliadas.
	var one := single()
	if one and pulse():
		var target := next()
		if target.get("k", "") in ["left", "right"]:
			_press(str(target["k"]))
	for k: String in ["left", "right", "up", "down", "a", "b", "x", "y"]:
		if one and k in ["left", "right"]:
			continue
		var shoulder := Ctl.pad and ((k == "left" and Ctl.hit("l")) or (k == "right" and Ctl.hit("r")))
		if Ctl.hit(k) or shoulder:
			_press(k)
	while notes.size() > 0 and float(notes[0]["b"]) < pos - 3.0:
		notes.pop_front()


func _press(k: String) -> void:
	var n := next()
	if n.is_empty():
		return
	var e := (float(n["b"]) - pos) / freq
	if absf(e) <= window:
		# Em alta cadência, a próxima nota já pode estar mais perto do
		# centro. Recuperar o ritmo custa só a nota que ficou para trás.
		var equivalent := k in ["left", "right"] and single()
		if (n["k"] != k or equivalent) and e < 0.0 and strict:
			var i := notes.find(n) + 1
			if i < notes.size() and notes[i]["done"] == 0 and (notes[i]["k"] == k or (equivalent and notes[i]["k"] in ["left", "right"])):
				var next_error := (float(notes[i]["b"]) - pos) / freq
				if absf(next_error) < -e:
					n["done"] = -1
					_result(n, 0.0, "perdeu")
					n = notes[i]
					k = str(n["k"])
					e = next_error
		if n["k"] != k:
			if strict:
				last_err = -e
				n["done"] = -1
				_result(n, 0.0, "ruim", true)
			return
		n["done"] = 1
		last_err = -e
		var q := clampf(1.0 - maxf(0.0, absf(e) - perfect) / (window - perfect), 0.0, 1.0)
		_result(n, 0.35 + 0.65 * q, "perfeito" if absf(e) <= perfect else "bom")
	elif strict and e < 0.55 / freq + window and n["k"] == k:
		n["done"] = -1
		last_err = -e
		_result(n, 0.0, "ruim")


func _result(n: Dictionary, q: float, g: String, wrong_key := false) -> void:
	streak = streak + 1 if q > 0.0 else 0
	last = g
	last_t = 0.0
	_wrong_key = wrong_key
	if streak > 0 and streak % 5 == 0:
		Ctl.rumble(0.36, 0.16, 0.08)
	elif g == "perfeito":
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
	var hx := x0 + 231.0
	h.slab(Rect2(x0, y - 42, w, 84), Color(Hud.NAVY, 0.92), 22)
	_meter(h, Vector2(x0 + 76, y))
	h.draw_line(Vector2(x0 + 148, y - 28), Vector2(x0 + 148, y + 28), Color(1, 1, 1, 0.18), 2)
	h.draw_line(Vector2(hx, y), Vector2(x0 + w - 24, y), Color(1, 1, 1, 0.14), 4)
	var pw := perfect * freq * 95.0
	h.draw_rect(Rect2(hx - maxf(pw, 4.0), y - 36, maxf(pw, 4.0) * 2, 72), Color(Hud.TEAL, 0.25))
	h.draw_circle(Vector2(hx, y), 33, Color(1, 1, 1, 0.12), true, -1, true)
	h.draw_arc(Vector2(hx, y), 33, 0, TAU, 40, Color.WHITE if last_t > 0.12 else (Hud.TEAL if last in ["perfeito", "bom"] else Hud.CORAL), 4 + 6 * maxf(0, 1 - last_t * 8), true)
	var one := single()
	for n: Dictionary in notes:
		var x := hx + (float(n["b"]) - pos) * 95.0
		if x > x0 + w - 30 or n["done"] != 0:
			continue
		# A nota atrasada atravessa o alvo e cede espaço para a próxima.
		if x < hx:
			x = hx - minf(hx - x, 48.0)
		var c: Color = COLS[n["k"]]
		var p := Vector2(x, y)
		var r := 26.0 if n["k"] in ["left", "right", "up", "down"] or not n.has("big") else 32.0
		h.draw_circle(p, r, Color(Hud.NAVY, 0.9), true, -1, true)
		h.draw_circle(p, r - 3, c, true, -1, true)
		var a: Variant = {"left": PI, "right": 0.0, "up": -PI / 2, "down": PI / 2}.get(n["k"])
		if one and n["k"] in ["left", "right"]:
			h.in_circle(p, "r", 20, Hud.NAVY, 46)
		elif a != null:
			var d := Vector2.from_angle(a)
			var s := d.orthogonal()
			h.draw_colored_polygon(PackedVector2Array([p + d * 14, p - d * 9 + s * 13, p - d * 9 - s * 13]), Hud.NAVY)
		else:
			h.in_circle(p, n["k"], 20, Hud.NAVY, 46)


## O placar fica dentro da trilha, liberando a linha de cima para os avisos da prova.
## Cada grupo de cinco acertos enche as marcas. A cor nunca é a única indicação.
func _meter(h: Hud, p: Vector2) -> void:
	var fresh := last_t < 0.55 and not last.is_empty()
	var tint := Hud.TEAL if last == "perfeito" else (Hud.GOLD if last == "bom" else Hud.CORAL)
	var label := "RITMO"
	if fresh:
		match last:
			"perfeito": label = "PERFEITO"
			"bom": label = "ADIANTOU" if last_err < 0 else "ATRASOU"
			"ruim": label = "TROCOU" if _wrong_key else ("CEDO" if last_err < 0 else "TARDE")
			"perdeu": label = "PERDEU"
	var full := streak > 0 and streak % 5 == 0
	var lit := 5 if full else streak % 5
	var pulse := 0.0 if Hud.calm or not full else 1.0 - smoothstep(0.0, 0.20, last_t)
	h.text(p + Vector2(0, -17), label, 20, tint if fresh else Hud.WHITE, "destaque", 0, 0, 119)
	h.text(p + Vector2(0, 7), "%d SEGUIDOS" % streak if streak > 1 else ("1 ACERTO" if streak == 1 else "NO ALVO"), 16 + 2 * pulse, Hud.GOLD if full else Hud.WHITE, "texto_forte", 0, 0, 121)
	for i in 5:
		h.draw_rect(Rect2(p.x - 54 + 22 * i, p.y + 24, 19, 5), (Hud.GOLD if full else Hud.TEAL) if i < lit else Color(1, 1, 1, 0.18))
