extends RefCounted
## As peças do quadro do camp: a fita de cada sessão, a curva da forma até a noite, as barras do corpo e a régua da
## balança. O peso do treino aparece no peso da letra: sparring é impresso largo e preto, solto é fino.
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const PAPER := Color("#ECEAE4")
const GREY := Color("#BDB8AD")
const PLATE := Color("#2B2B2D")
const INK := Color("#121110")


## Uma sessão do quadro. Fita clara para o que pesa, placa para o que solta e nada para o descanso.
class Strip extends TapedButton:
	var words := ""
	var load_ := 0.0
	var off := false
	var done := -1.0
	var lost := false
	var still := false

	static func make(kind: String, weight: float, go: Callable) -> Strip:
		var b := Strip.new()
		b.say(kind, weight)
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		if go.is_valid():
			b.pressed.connect(func() -> void:
				Sfx.click()
				go.call())
		return b

	## Risco de caneta: uma linha que não sai reta, sempre a mesma para a mesma semente.
	static func pen(ci: CanvasItem, from: Vector2, to: Vector2, tint: Color, wide: float, salt := 0) -> void:
		var pts := PackedVector2Array()
		var side := (to - from).orthogonal().normalized()
		for i in 9:
			var t := i / 8.0
			pts.append(from.lerp(to, t) + side * sin(t * 7.0 + salt * 1.3) * wide * 0.45)
		ci.draw_polyline(pts, tint, wide, true)

	func say(kind: String, weight: float) -> void:
		words = I18n.t(String(Rt.SESSIONS[kind].n))
		off = kind == "off"
		load_ = weight
		accessibility_name = words
		queue_redraw()

	func _draw() -> void:
		if size.x < 20.0:
			return
		var on := _stuck() > 0.0
		var r := Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2)
		var heavy := clampf((load_ - 0.6) / 5.4, 0.0, 1.0)
		var ink := INK
		if on:
			TapeBox.paint(get_canvas_item(), r, UIColors.L_RED, 6.0, 0.0, 0.0, true, Vector2.ZERO, _grow)
			ink = Color.WHITE
		elif off:
			ink = Color(UIColors.TEXT, 0.72 if is_hovered() else 0.42)
			if is_hovered():
				TapeBox.paint(get_canvas_item(), r, HOVER, 6.0)
		elif heavy < 0.2:
			TapeBox.paint(get_canvas_item(), r, Color("#3A3A3D") if is_hovered() else PLATE, 6.0)
			ink = UIColors.TEXT if UIColors.TEXT.get_luminance() > 0.5 else Color.WHITE
		else:
			var paper := GREY.lerp(PAPER, smoothstep(0.2, 0.75, heavy))
			TapeBox.paint(get_canvas_item(), r, paper.lightened(0.35) if is_hovered() else paper, 6.0)
		if disabled:
			ink = Color(ink, 0.34)
		var px := roundi(clampf(size.y * 0.40, 17.0, 27.0))
		var box := Rect2(12.0, 0.0, size.x - 24.0 - (22.0 if done >= 0.0 else 0.0), size.y)
		var used := write(words.to_upper(), box, px, lerpf(560.0, 900.0, heavy), ink, HORIZONTAL_ALIGNMENT_LEFT, lerpf(80.0, 112.0, heavy))
		if lost:
			pen(self, Vector2(8.0, size.y * 0.56), Vector2(18.0 + used, size.y * 0.46), Color.WHITE if on else UIColors.L_RED, 4.0, int(size.x))
		if done >= 0.0:
			# O visto do técnico: um bom treino ganha o traço mais comprido.
			var c := Vector2(size.x - 24.0, size.y * 0.54)
			var k := lerpf(0.8, 1.25, done)
			var tint := Color.WHITE if on else UIColors.L_RED
			draw_polyline(PackedVector2Array([c + Vector2(-7, -1) * k, c + Vector2(-1, 7) * k, c + Vector2(12, -12) * k]), tint, 4.0, true)


## A forma: o que já aconteceu em traço cheio, o que vem se ele cumprir o quadro em tracejado, e a noite no fim.
class Arc extends Control:
	var past: PackedFloat32Array = []
	var future: PackedFloat32Array = []
	var words := ""
	var left := 0
	var _shown: PackedFloat32Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		set_process(false)

	func put(before: PackedFloat32Array, next: PackedFloat32Array, word: String, weeks: int) -> void:
		past = before
		future = next
		words = word
		left = weeks
		accessibility_name = word
		if _shown.size() != next.size() or not Anim.on():
			_shown = next.duplicate()
		else:
			set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		var far := 0.0
		for i in _shown.size():
			_shown[i] = lerpf(_shown[i], future[i], 1.0 - exp(-11.0 * delta))
			far = maxf(far, absf(_shown[i] - future[i]))
		if far < 0.0008:
			_shown = future.duplicate()
			set_process(false)
		queue_redraw()

	static func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
		if pts.size() < 3:
			return pts
		var c := Curve2D.new()
		for i in pts.size():
			var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) / 6.0
			c.add_point(pts[i], -t, t)
		return c.tessellate(4, 3.0)

	## Traço de caneta tracejado, com o mesmo passo do começo ao fim.
	func _dash(line: PackedVector2Array, tint: Color, wide: float) -> void:
		var run := 0.0
		for i in line.size() - 1:
			var far := line[i].distance_to(line[i + 1])
			var at := 0.0
			while at < far - 0.01:
				var phase := fposmod(run + at, 19.0)
				var step := minf(far - at, (12.0 if phase < 12.0 else 19.0) - phase)
				if phase < 12.0:
					draw_line(line[i].lerp(line[i + 1], at / far), line[i].lerp(line[i + 1], (at + step) / far), tint, wide, true)
				at += maxf(step, 0.5)
			run += far

	func _draw() -> void:
		if size.x < 80.0 or _shown.is_empty():
			return
		var big := 32 if AppSettings.only_3d() else 40
		var n := past.size() + _shown.size()
		var foot := 30.0
		var roof := big * 0.9 + 14.0
		var h := size.y - foot - roof - 14.0
		var step := (size.x - 20.0) / maxf(1.0, n - 1)
		var at := func(i: int, v: float) -> Vector2:
			return Vector2(8.0 + i * step, roof + h * (1.0 - clampf((v - 0.42) / 0.44, 0.0, 1.0)))
		var ink := UIColors.TEXT
		var base := size.y - foot
		draw_line(Vector2(0, base), Vector2(size.x, base), Color(ink, 0.5), 2.0)
		var font := Fonts.cut(640.0, 88.0)
		var px := 17 if AppSettings.only_3d() else 20
		var today := maxi(0, past.size() - 1)
		for i in n:
			var x: float = 8.0 + i * step
			# O último ponto é a noite; o penúltimo, a segunda-feira da semana da luta.
			var wk := n - 2 - i
			draw_line(Vector2(x, base), Vector2(x, base - 5.0), Color(ink, 0.5), 2.0)
			if wk <= 0 or n > 9 and wk % 2 == 1 and i != today:
				continue
			draw_string(font, Vector2(x - 20.0, base + px + 4.0), str(wk), HORIZONTAL_ALIGNMENT_CENTER, 40.0, px, ink if i == today else UIColors.MUTED)
		var done := PackedVector2Array()
		for i in past.size():
			done.append(at.call(i, past[i]))
		var ahead := PackedVector2Array([done[done.size() - 1]])
		for i in _shown.size():
			ahead.append(at.call(past.size() + i, _shown[i]))
		var all := _smooth(done) if done.size() > 1 else done
		if all.size() > 1:
			draw_polyline(all, ink, 6.0, true)
		draw_circle(done[done.size() - 1], 7.0, ink)
		_dash(_smooth(ahead), ink, 4.0)
		var end: Vector2 = ahead[ahead.size() - 1]
		draw_line(Vector2(end.x, base), Vector2(end.x, end.y), UIColors.L_RED, 4.0)
		draw_rect(Rect2(end - Vector2(8, 8), Vector2(16, 16)), UIColors.L_RED)
		PosterLabel.print_line(self, Rect2(size.x * 0.3, 0.0, size.x * 0.7, big * 0.86), words.to_upper(), big, ink, 100.0, HORIZONTAL_ALIGNMENT_RIGHT)


## Uma qualidade do corpo: cheia até onde está, riscada até onde esta semana leva.
class Gauge extends Control:
	var words := ""
	var now := 0.0
	var next := 0.0
	## Cansaço: passou daqui, a barra fica vermelha.
	var limit := 101.0
	var _seen := -1.0

	static func make(name_: String) -> Gauge:
		var g := Gauge.new()
		g.words = name_
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.custom_minimum_size.y = 34 if AppSettings.only_3d() else 44
		g.resized.connect(g.queue_redraw)
		g.set_process(false)
		return g

	func put(a: float, b: float) -> void:
		now = a
		next = b
		accessibility_name = "%s %d" % [words, roundi(a)]
		if _seen < 0.0 or not Anim.on():
			_seen = b
		set_process(_seen != b)
		queue_redraw()

	func _process(delta: float) -> void:
		_seen = lerpf(_seen, next, 1.0 - exp(-11.0 * delta))
		if absf(_seen - next) < 0.1:
			_seen = next
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var px := 18 if AppSettings.only_3d() else 22
		var font := Fonts.cut(640.0, 90.0)
		var x := minf(size.x * 0.42, 176.0 if AppSettings.only_3d() else 210.0)
		draw_string(font, Vector2(0, size.y * 0.5 + px * 0.34), words, HORIZONTAL_ALIGNMENT_LEFT, x - 8.0, px, UIColors.TEXT)
		var box := Rect2(x, size.y * 0.5 - 7.0, size.x - x, 14.0)
		draw_rect(box, Color(UIColors.TEXT, 0.13))
		var full := box.size.x * clampf(now / 100.0, 0.0, 1.0)
		var to := box.size.x * clampf(_seen / 100.0, 0.0, 1.0)
		var solid := UIColors.L_RED if now >= limit else UIColors.TEXT
		draw_rect(Rect2(box.position, Vector2(minf(full, to), 14.0)), solid)
		var a := minf(full, to)
		var b := maxf(full, to)
		if b - a < 1.0:
			return
		var tint := UIColors.TEXT if to > full else UIColors.L_RED
		if limit <= 100.0:
			tint = UIColors.L_RED if _seen >= limit else UIColors.TEXT
		var sx := box.position.x + a
		while sx < box.position.x + b - 1.0:
			draw_rect(Rect2(sx + 2.0, box.position.y, minf(4.0, box.position.x + b - sx - 2.0), 14.0), tint)
			sx += 7.0


## A régua da balança: o limite numa ponta, o peso de hoje na fita e a marca de onde ele devia estar.
class Scale extends Control:
	var kg := 0.0
	var top := 70.0
	var walk := 80.0
	var mark := 0.0
	var late := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = 74 if AppSettings.only_3d() else 90
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resized.connect(queue_redraw)

	func put(now: float, limit: float, free: float, aim: float) -> void:
		kg = now
		top = limit
		walk = maxf(free * 1.02, now + 0.5)
		mark = aim
		late = now > aim * 1.012
		accessibility_name = I18n.t("Peso") + " " + Fmt.dec(now, 1)
		queue_redraw()

	func _draw() -> void:
		var base := size.y - (26.0 if AppSettings.only_3d() else 30.0)
		var ink := UIColors.TEXT
		var from := top * 0.995
		var place := func(v: float) -> float:
			return 10.0 + (size.x - 20.0) * clampf((v - from) / maxf(0.1, walk - from), 0.0, 1.0)
		draw_line(Vector2(0, base), Vector2(size.x, base), Color(ink, 0.5), 2.0)
		var v := ceilf(from)
		while v <= walk:
			var long := int(v) % 5 == 0
			var x: float = place.call(v)
			draw_line(Vector2(x, base), Vector2(x, base - (12.0 if long else 6.0)), Color(ink, 0.5), 2.0)
			v += 1.0
		var font := Fonts.cut(640.0, 90.0)
		var px := 17 if AppSettings.only_3d() else 20
		var edge: float = place.call(top)
		draw_rect(Rect2(edge - 2.0, base - 24.0, 4.0, 24.0), ink)
		draw_string(font, Vector2(maxf(0.0, edge - 10.0), base + px + 4.0), Fmt.dec(top, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		if mark > top * 1.002:
			var mx: float = place.call(mark)
			draw_colored_polygon(PackedVector2Array([Vector2(mx, base + 4.0), Vector2(mx - 7.0, base + 16.0), Vector2(mx + 7.0, base + 16.0)]), Color(ink, 0.8))
		var words := Fmt.dec(kg, 1) + " kg"
		var big := 24 if AppSettings.only_3d() else 29
		var wide := Fonts.cut(860.0, 92.0).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 24.0
		var at: float = place.call(kg)
		var r := Rect2(clampf(at - wide * 0.5, 0.0, size.x - wide), base - 24.0 - big * 1.3, wide, big * 1.3)
		TapeBox.paint(get_canvas_item(), r, UIColors.L_RED if late else PAPER, 5.0)
		draw_string(Fonts.cut(860.0, 92.0), Vector2(r.position.x + 12.0, r.get_center().y + big * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color.WHITE if late else INK)
		draw_line(Vector2(at, r.end.y), Vector2(at, base), UIColors.L_RED if late else ink, 3.0)


## Quem faz sparring com ele: o rosto, o nome e o quanto lembra o rival.
class Mate extends TapedButton:
	var title := ""
	var line := ""
	var price := ""
	var _tag: Control

	static func make(face: Control, name_: String, sub: String, cost: String, go: Callable) -> Mate:
		var m := Mate.new()
		m.title = name_
		m.line = sub
		m.price = cost
		m.accessibility_name = name_
		m.accessibility_description = sub + (". " + cost if cost != "" else "")
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(face)
		if cost != "":
			m._tag = Control.new()
			m._tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			m._tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			m._tag.draw.connect(m._price)
			m.add_child(m._tag)
		m.custom_minimum_size = Vector2(face.custom_minimum_size.x, face.custom_minimum_size.y + (46.0 if AppSettings.only_3d() else 56.0))
		m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		m.mouse_entered.connect(m.queue_redraw)
		m.mouse_exited.connect(m.queue_redraw)
		m.pressed.connect(func() -> void:
			Sfx.click()
			go.call())
		return m

	func _draw() -> void:
		var foot := 46.0 if AppSettings.only_3d() else 56.0
		var r := Rect2(0, size.y - foot, size.x, foot)
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), r, UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2.ZERO, _grow if on else 1.0)
		var ink := Color.WHITE if on else UIColors.TEXT
		write(title, Rect2(8, r.position.y + 3.0, size.x - 16.0, foot * 0.48), 19 if AppSettings.only_3d() else 23, 820.0, ink, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		write(line, Rect2(8, r.position.y + foot * 0.49, size.x - 16.0, foot * 0.42), 15 if AppSettings.only_3d() else 18, 520.0, Color(ink, 0.85) if on else UIColors.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 90.0)

	## A etiqueta de quem cobra para vir.
	func _price() -> void:
		var px := 16 if AppSettings.only_3d() else 20
		var font := Fonts.cut(820.0, 88.0)
		var wide := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 14.0
		TapeBox.paint(_tag.get_canvas_item(), Rect2(0, 4, wide, px * 1.45), PAPER, 4.0)
		_tag.draw_string(font, Vector2(7.0, 4.0 + px * 1.08), price, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
