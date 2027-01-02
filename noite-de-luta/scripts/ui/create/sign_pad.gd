extends Control
## Linha de assinatura: caneta no dedo, no mouse ou no controle. Os traços ficam em pontos de 0 a 1000 dentro da linha, e a
## mesma assinatura volta no contrato profissional e no autógrafo. Quem não quer desenhar recebe uma, feita do próprio nome.
signal changed

const PEN := Color("#1F3C8A")
const LINE := Color("#121110")
const MAX_POINTS := 420

var strokes: Array = []
var editable := true
var ink := PEN
var label := ""
var _now := PackedVector2Array()
var _from := -1
var _show := 1.0 ## quanto da assinatura automática já foi escrito


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_CROSS
	resized.connect(queue_redraw)


func empty() -> bool:
	return strokes.is_empty()


func wipe() -> void:
	strokes = []
	_now = PackedVector2Array()
	_show = 1.0
	queue_redraw()
	changed.emit()


## Escreve a assinatura feita do nome, na velocidade de quem assina.
func auto(name: String, seed_v: int) -> void:
	strokes = scribble(name, seed_v)
	_show = 1.0 if AppSettings.reduce_motion else 0.0
	AudioManager.play("click", -16.0)
	queue_redraw()
	changed.emit()


func _process(delta: float) -> void:
	if _show < 1.0:
		_show = minf(1.0, _show + delta / 1.15)
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if not editable:
		return
	if e is InputEventMouseButton and e.device == InputEvent.DEVICE_ID_EMULATION or e is InputEventMouseMotion and e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		var finger: int = e.index if e is InputEventScreenTouch else 0
		if e.pressed and _from < 0:
			_from = finger
			if _show < 1.0 or _count() > MAX_POINTS:
				strokes = []
			_show = 1.0
			_now = PackedVector2Array([_in(e.position)])
		elif not e.pressed and finger == _from:
			_from = -1
			if _now.size() > 1:
				strokes.append(_pack(_now))
				changed.emit()
			_now = PackedVector2Array()
		queue_redraw()
		accept_event()
	elif (e is InputEventScreenDrag and e.index == _from) or (e is InputEventMouseMotion and _from >= 0):
		var at := _in(e.position)
		if _now.is_empty() or _now[-1].distance_to(at) > 7.0:
			_now.append(at)
			queue_redraw()
		accept_event()


func _count() -> int:
	var n := 0
	for s: Array in strokes:
		n += s.size() / 2
	return n


func _in(at: Vector2) -> Vector2:
	return Vector2(clampf(at.x / maxf(1.0, size.x), 0.0, 1.0), clampf(at.y / maxf(1.0, size.y), 0.0, 1.0)) * 1000.0


static func _pack(line: PackedVector2Array) -> Array:
	var out: Array = []
	for p in line:
		out.append(roundi(p.x))
		out.append(roundi(p.y))
	return out


func _draw() -> void:
	var base := size.y * 0.80
	draw_line(Vector2(6, base), Vector2(size.x - 6, base), Color(LINE, 0.75), 2.0)
	if label != "":
		draw_string(Fonts.ui(650, 88), Vector2(6, size.y - 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(LINE, 0.62))
	paint(self, Rect2(Vector2.ZERO, size), strokes, ink, _show)
	if _now.size() > 1:
		paint(self, Rect2(Vector2.ZERO, size), [_pack(_now)], ink)


## Traço de caneta em qualquer desenho: afina na corrida, engrossa na curva. `part` de 0 a 1 escreve aos poucos.
static func paint(on: CanvasItem, box: Rect2, rows: Array, tint: Color, part := 1.0, fat := 1.0) -> void:
	var total := 0
	for s: Array in rows:
		total += s.size() / 2
	var left := ceili(total * part)
	# A largura da caneta acompanha o tamanho em que a assinatura aparece.
	var thick := clampf(box.size.y * 0.026, 1.1, 4.6) * fat
	for s: Array in rows:
		if left <= 1:
			return
		var n := mini(left, s.size() / 2)
		left -= n
		var pts := PackedVector2Array()
		for i in n:
			pts.append(box.position + Vector2(float(s[i * 2]), float(s[i * 2 + 1])) * 0.001 * box.size)
		if pts.size() < 2:
			continue
		pts = _round(pts)
		var side := PackedVector2Array()
		var back := PackedVector2Array()
		var width := thick * 0.7
		for i in pts.size():
			var way := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)])
			var fast := clampf(way.length() / maxf(1.0, box.size.y * 0.14), 0.0, 1.0)
			width = lerpf(width, thick * lerpf(1.25, 0.55, fast), 0.35)
			var tip := minf(1.0, 0.35 + minf(i, pts.size() - 1 - i) * 0.22)
			var flat := way.normalized().orthogonal() * width * 0.5 * tip
			side.append(pts[i] + flat)
			back.append(pts[i] - flat)
		for i in pts.size() - 1:
			var quad := PackedVector2Array([side[i], side[i + 1], back[i + 1], back[i]])
			if absf((quad[1] - quad[0]).cross(quad[3] - quad[0])) > 0.01 or absf((quad[2] - quad[3]).cross(quad[0] - quad[3])) > 0.01:
				on.draw_primitive(quad, PackedColorArray([tint, tint, tint, tint]), PackedVector2Array())
			on.draw_circle(pts[i], width * 0.18, tint)


static func _round(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size() - 1:
		var a := p[maxi(i - 1, 0)]
		var b := p[i]
		var c := p[i + 1]
		var d := p[mini(i + 2, p.size() - 1)]
		var steps := clampi(ceili(b.distance_to(c) / 5.0), 1, 8)
		for k in steps:
			out.append(b.cubic_interpolate(c, a, d, float(k) / steps))
	out.append(p[-1])
	return out


## Assinatura inventada a partir do nome: a inicial grande, o resto em ondas, o sobrenome maior e o risco embaixo.
static func scribble(name: String, seed_v: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([name, seed_v, "assinatura"])
	var out: Array = []
	var words := name.strip_edges().split(" ", false)
	if words.is_empty():
		words = PackedStringArray(["X"])
	if words.size() > 2:
		words = PackedStringArray([words[0], words[-1]])
	var total := 0.0
	for w in words:
		total += 1.7 + w.length() * 0.62
	var unit := 800.0 / total
	var x := 90.0
	var tilt := r.randf_range(-0.06, 0.02)
	for w in words:
		var line := PackedVector2Array()
		var tall := r.randf_range(430.0, 560.0)
		var wide := unit * 1.7
		# A inicial: uma volta alta que desce e corta a base.
		var turn := r.randf_range(0.8, 1.35)
		for i in 15:
			var t := i / 14.0
			var ang := lerpf(-PI * 0.35, TAU * turn, t)
			line.append(Vector2(x + wide * (0.42 + 0.40 * cos(ang) * (1.0 - t * 0.35)), 790.0 - tall * (0.52 + 0.50 * sin(ang + 0.5)) * lerpf(1.0, 0.72, t)))
		x += wide
		# As outras letras: ondas que vão baixando, com uma haste alta ou uma perna de vez em quando.
		var n := w.length() - 1
		for i in n:
			var high := 95.0 * lerpf(1.25, 0.55, float(i) / maxf(1.0, n))
			var code := w.to_lower().unicode_at(i + 1)
			if char(code) in ["l", "b", "d", "t", "h", "k", "f"]:
				high = 300.0
			line.append(Vector2(x + unit * 0.16, 790.0 - high))
			line.append(Vector2(x + unit * 0.34, 790.0 + (150.0 if char(code) in ["g", "y", "j", "p", "q", "z"] else r.randf_range(-6.0, 14.0))))
			line.append(Vector2(x + unit * 0.56, 770.0))
			x += unit * 0.62
		out.append(line)
		x += unit * 0.12
	# O risco final.
	if r.randf() < 0.8:
		var tail := PackedVector2Array([Vector2(x - 20.0, 760.0), Vector2(x + 60.0, 700.0), Vector2(x - 120.0, 850.0), Vector2(x * 0.45, 905.0), Vector2(x * 0.28, 880.0), Vector2(x * 0.7, 845.0)])
		out.append(tail)
	var rows: Array = []
	for line: PackedVector2Array in out:
		var bent := PackedVector2Array()
		for p in line:
			bent.append(Vector2(clampf(p.x, 15.0, 985.0), clampf(p.y + (p.x - 500.0) * tilt - 60.0, 20.0, 985.0)))
		rows.append(_pack(_round(bent) if bent.size() > 3 and bent.size() < 24 else bent))
	return rows
