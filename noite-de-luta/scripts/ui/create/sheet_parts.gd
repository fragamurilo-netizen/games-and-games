extends RefCounted
## As peças da ficha de matrícula: prancheta, linhas de preencher, quadradinhos de marcar, trena da altura, retrato
## preso com fita e carimbo. Papel e tinta têm cor própria, porque a ficha aparece por cima do 3D. O que já vem impresso é preto;
## o que o atleta preenche é caneta azul.
const PAPER := Color("#E0D8C6")
const INK := Color("#121110")
const FAINT := Color("#5F584B")
const PEN := Color("#1F3C8A")
const RED := Color("#D20A0A")
const BOARD := Color("#3A2A1E")
const Z := preload("res://scripts/ui/create/sheet_size.gd")


## A prancheta e a folha. O conteúdo entra em `box`.
class Board extends Control:
	const SHEET := preload("res://scripts/ui/poster/cartaz.gdshader")
	var box := MarginContainer.new()
	var title := ""
	var number := ""
	var flat := false ## no celular em pé a prancheta encosta nas bordas da tela
	var _paper := ColorRect.new()
	var _over := Control.new()

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		_paper.mouse_filter = MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = SHEET
		m.set_shader_parameter(&"paper", Color("#E0D8C6"))
		m.set_shader_parameter(&"torn", Vector4(0, 0, 0, 0))
		_paper.material = m
		add_child(_paper)
		add_child(box)
		_over.mouse_filter = MOUSE_FILTER_IGNORE
		_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_over.draw.connect(_print)
		add_child(_over)
		resized.connect(_fit)

	func edge() -> Vector2:
		return Vector2(8, 24) if flat else Vector2(16, 34) * Z.k

	func head() -> float:
		return 58.0 if flat else 66.0 * Z.k

	func side() -> float:
		return 20.0 if flat else 30.0 * Z.k

	## Altura da prancheta para um conteúdo de `tall`.
	func wrap(tall: float) -> float:
		return tall + head() + edge().y + (10.0 if flat else 18.0 * Z.k + edge().x)

	func _fit() -> void:
		var e := edge()
		_paper.position = Vector2(e.x, e.y)
		_paper.size = Vector2(maxf(1.0, size.x - e.x * 2.0), maxf(1.0, size.y - e.y - e.x + (e.x if flat else 0.0)))
		(_paper.material as ShaderMaterial).set_shader_parameter(&"extent", _paper.size)
		box.position = _paper.position + Vector2(side(), head())
		box.size = Vector2(maxf(1.0, _paper.size.x - side() * 2.0), maxf(1.0, _paper.size.y - head() - (10.0 if flat else 18.0 * Z.k)))
		queue_redraw()
		_over.queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#3A2A1E"))
		# Canto gasto da madeira: dois tons chapados.
		draw_rect(Rect2(0, 0, size.x, 3), Color("#56402F"))
		draw_rect(Rect2(0, 0, 3, size.y), Color("#56402F"))

	## O impresso e o prendedor ficam por cima do papel.
	func _print() -> void:
		var e := edge()
		var mid := size.x * 0.5
		var clip := 62.0 if flat else 84.0 * Z.k
		_over.draw_rect(Rect2(mid - clip, 2, clip * 2.0, e.y * 0.62), Color("#7F858C"))
		_over.draw_rect(Rect2(mid - clip, 2, clip * 2.0, 3), Color("#B9BEC4"))
		_over.draw_rect(Rect2(mid - clip * 1.25, e.y * 0.62, clip * 2.5, e.y * 0.62), Color("#5D636A"))
		_over.draw_rect(Rect2(mid - clip * 1.25, e.y * 0.62, clip * 2.5, 2), Color("#969CA3"))
		for k: float in [-0.8, 0.8]:
			_over.draw_circle(Vector2(mid + clip * k, e.y * 0.93), 3.0 if flat else 4.0, Color("#2B2E32"))
		var left := e.x + side()
		var room := size.x - left * 2.0
		var top := e.y + (18.0 if flat else 18.0 * Z.k)
		var px := 30 if flat else roundi(34 * Z.k)
		PosterLabel.print_line(_over, Rect2(left, top, room * 0.74, px * 0.8), title.to_upper(), px, Color("#121110"), 112.0)
		var f := Fonts.ui(700, 88)
		var small := roundi(19 * Z.k)
		var w := f.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		_over.draw_string(f, Vector2(size.x - left - w, top + px * 0.74), number, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color("#D20A0A"))
		_over.draw_rect(Rect2(left, top + px * 0.98, room, 3), Color("#121110"))


## Aba da ficha.
class Tab extends TapedButton:
	var words := ""
	var mark := false ## já visitada

	func _init() -> void:
		super()
		custom_minimum_size.y = 46 * Z.k

	func _draw() -> void:
		if _stuck() > 0.0:
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), Color("#D20A0A") if chosen else Color("#121110"), 5.0, 0.0, 0.0, true, Vector2(3, 3), _grow)
		write(words.to_upper(), Rect2(6, 0, size.x - 12, size.y), roundi(21 * Z.k), 800.0, Color.WHITE if _grow > 0.0 else Color("#121110"), HORIZONTAL_ALIGNMENT_CENTER, 92.0)


## Linha de preencher à mão.
class Blank extends LineEdit:
	var label := ""

	func _init() -> void:
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = 66 * Z.k
		max_length = 18
		context_menu_enabled = false
		select_all_on_focus = true
		caret_blink = true
		var bare := StyleBoxEmpty.new()
		bare.content_margin_left = 4
		bare.content_margin_right = 4
		bare.content_margin_top = 20 * Z.k
		bare.content_margin_bottom = 4
		for k: StringName in [&"normal", &"focus", &"read_only"]:
			add_theme_stylebox_override(k, bare)
		add_theme_font_override(&"font", Fonts.ui(700, 96))
		add_theme_font_size_override(&"font_size", roundi(29 * Z.k))
		for k: StringName in [&"font_color", &"font_selected_color", &"font_uneditable_color"]:
			add_theme_color_override(k, Color("#1F3C8A"))
		add_theme_color_override(&"font_placeholder_color", Color(0.37, 0.345, 0.29, 0.55))
		add_theme_color_override(&"caret_color", Color("#121110"))
		add_theme_color_override(&"selection_color", Color(0.12, 0.24, 0.54, 0.22))
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var on := has_focus()
		draw_string(Fonts.ui(650, 90), Vector2(4, 16 * Z.k), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, roundi(17 * Z.k), Color("#D20A0A") if on else Color("#5F584B"))
		draw_rect(Rect2(0, size.y - (4.0 if on else 2.0), size.x, 4.0 if on else 2.0), Color("#121110"))


## Linha em que se escolhe: seta para os lados quando há poucos valores, ou abre a lista.
class Pick extends TapedButton:
	signal step(way: int)
	var label := ""
	var value := ""
	var arrows := false
	var flag := ""
	var _held := 0
	var _wait := 0.0

	func _init() -> void:
		super()
		custom_minimum_size.y = 66 * Z.k
		set_process(false)

	func _gui_input(e: InputEvent) -> void:
		if not arrows:
			return
		if e.is_action_pressed(&"ui_left") or e.is_action_pressed(&"ui_right"):
			_go(-1 if e.is_action_pressed(&"ui_left") else 1)
			accept_event()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_held = -1 if e.position.x < size.x * 0.5 else 1
			_wait = 0.38
			set_process(true)
			_go(_held)
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and has_focus():
			_go(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			accept_event()

	func _process(delta: float) -> void:
		if not button_pressed and not is_pressed():
			_held = 0
			set_process(false)
			return
		_wait -= delta
		if _wait <= 0.0:
			_wait = 0.11
			_go(_held)

	func _go(way: int) -> void:
		AudioManager.play("click", -12.0, 0.06)
		step.emit(way)

	func _draw() -> void:
		var k := Z.k
		var hot := _stuck()
		if hot > 0.0:
			TapeBox.paint(get_canvas_item(), Rect2(0, 20 * k, size.x, size.y - 20 * k), Color("#121110"), 6.0, 0.0, 0.0, true, Vector2(4, 4), _grow)
		draw_string(Fonts.ui(650, 90), Vector2(4, 16 * k), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, roundi(17 * k), Color("#5F584B"))
		var tint := Color.WHITE if hot > 0.0 else Color("#1F3C8A")
		var rail := Color.WHITE if hot > 0.0 else Color("#121110")
		if hot <= 0.0:
			draw_rect(Rect2(0, size.y - 2, size.x, 2), Color("#121110"))
		var row := Rect2(4, 22 * k, size.x - 8, size.y - 24 * k)
		var y := row.get_center().y
		var px := roundi(28 * k)
		if arrows:
			draw_colored_polygon(PackedVector2Array([Vector2(6, y), Vector2(6 + 14 * k, y - 10 * k), Vector2(6 + 14 * k, y + 10 * k)]), rail)
			draw_colored_polygon(PackedVector2Array([Vector2(size.x - 6, y), Vector2(size.x - 6 - 14 * k, y - 10 * k), Vector2(size.x - 6 - 14 * k, y + 10 * k)]), rail)
			write(value, Rect2(28 * k, row.position.y, size.x - 56 * k, row.size.y), px, 700.0, tint, HORIZONTAL_ALIGNMENT_CENTER, 96.0)
			return
		var x := 4.0 + (50.0 * k if flag != "" else 0.0)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x - 24 * k, y - 5 * k), Vector2(size.x - 8 * k, y - 5 * k), Vector2(size.x - 16 * k, y + 6 * k)]), rail)
		write(value, Rect2(x, row.position.y, size.x - x - 30 * k, row.size.y), px, 700.0, tint, HORIZONTAL_ALIGNMENT_LEFT, 96.0)


## Quadradinho de marcar com caneta. `line` é a frase embaixo, quando existe.
class Tick extends TapedButton:
	var words := ""
	var line := ""
	var on := false:
		set(v):
			if on != v:
				on = v
				_t = 0.0 if v and Anim.on() else 1.0
				set_process(v)
				queue_redraw()
	var _t := 1.0

	func _init() -> void:
		super()
		custom_minimum_size.y = 46 * Z.k

	func _process(delta: float) -> void:
		_t = minf(1.0, _t + delta * 7.0)
		if _t >= 1.0:
			set_process(false)
		queue_redraw()

	func wide() -> float:
		return 46.0 * Z.k + Fonts.cut(800.0, 78.0).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(22 * Z.k)).x

	func _draw() -> void:
		var z := Z.k
		var hot := _stuck()
		if hot > 0.0:
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), Color("#121110"), 6.0, 0.0, 0.0, true, Vector2(2, 2), _grow)
		var tint := Color.WHITE if hot > 0.0 else Color("#121110")
		var b := 24.0 * z
		var top := size.y * 0.5 - b * 0.5 if line == "" else 9.0 * z
		var r := Rect2(8, top, b, b)
		draw_rect(r, tint, false, 2.5)
		if on:
			var pen := Color("#8FB0FF") if hot > 0.0 else Color("#1F3C8A")
			var k := hash(words) % 5 - 2
			var a := [r.position + Vector2(-4, -3 + k), r.end + Vector2(5, 2 - k)]
			var c := [Vector2(r.end.x + 6, r.position.y - 5), Vector2(r.position.x - 3 + k, r.end.y + 4)]
			draw_line(a[0], (a[0] as Vector2).lerp(a[1], clampf(_t * 2.0, 0.0, 1.0)), pen, 4.0 * z, true)
			if _t > 0.5:
				draw_line(c[0], (c[0] as Vector2).lerp(c[1], clampf(_t * 2.0 - 1.0, 0.0, 1.0)), pen, 4.0 * z, true)
		var x := 8.0 + b + 12.0 * z
		if line == "":
			write(words, Rect2(x, 0, size.x - x - 4, size.y), roundi(22 * z), 750.0, tint, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		else:
			write(words, Rect2(x, 4 * z, size.x - x - 4, 32 * z), roundi(25 * z), 850.0, tint, HORIZONTAL_ALIGNMENT_LEFT, 96.0)
			write(line, Rect2(x, 35 * z, size.x - x - 4, size.y - 40 * z), roundi(18 * z), 550.0, Color(tint, 0.84), HORIZONTAL_ALIGNMENT_LEFT, 94.0)


## Trena: arrasta a fita métrica e a altura corre.
class Tape extends Control:
	signal changed(v: int)
	var label := ""
	var low := 160
	var high := 190
	var at := 175.0
	var _drag := false
	var _from := 0.0
	var _base := 0.0

	func _init() -> void:
		focus_mode = FOCUS_ALL
		mouse_default_cursor_shape = CURSOR_HSIZE
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size.y = 104 * Z.k
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		resized.connect(queue_redraw)

	func put(v: int) -> void:
		at = clampf(float(v), low, high)
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e.is_action_pressed(&"ui_left", true) or e.is_action_pressed(&"ui_right", true):
			_to(roundf(at) + (-1.0 if e.is_action_pressed(&"ui_left", true) else 1.0))
			accept_event()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			_from = e.position.x
			_base = at
			if e.pressed:
				grab_focus()
			else:
				at = roundf(at)
				queue_redraw()
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			_to(_base - (e.position.x - _from) / (16.0 * Z.k))
			accept_event()

	func _to(v: float) -> void:
		var was := roundi(at)
		at = clampf(v, low, high)
		queue_redraw()
		if roundi(at) != was:
			AudioManager.play("click", -18.0, 0.03)
			changed.emit(roundi(at))

	func _draw() -> void:
		var z := Z.k
		var on := has_focus()
		draw_string(Fonts.ui(650, 90), Vector2(4, 16 * z), label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(17 * z), Color("#D20A0A") if on else Color("#5F584B"))
		var top := 42.0 * z
		var tall := 46.0 * z
		var step := 16.0 * z
		draw_rect(Rect2(3, top + 4, size.x, tall), Color(0.07, 0.066, 0.06, 0.22))
		draw_rect(Rect2(0, top, size.x, tall), Color("#F0BE2C"))
		var mid := size.x * 0.5
		var f := Fonts.cut(850.0, 88.0)
		var px := roundi(19 * z)
		for v in range(floori(at - mid / step) - 1, ceili(at + mid / step) + 2):
			var x := mid + (v - at) * step
			if x < 1.0 or x > size.x - 1.0:
				continue
			var ink := Color(0.07, 0.066, 0.06, 0.25 if v < low or v > high else 1.0)
			var h := (22.0 if v % 10 == 0 else (16.0 if v % 5 == 0 else 9.0)) * z
			draw_line(Vector2(x, top), Vector2(x, top + h), ink, 2.0)
			if v % 5 == 0 and x > 20.0 * z and x < size.x - 20.0 * z:
				var t := str(v)
				draw_string(f, Vector2(x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, top + tall - 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		# O marcador e o número que vale.
		draw_rect(Rect2(mid - 1.5, top - 6, 3, tall + 12), Color("#D20A0A"))
		var big := Fonts.cut(850.0, 96.0)
		var words := "%d cm" % roundi(at)
		var w := big.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(27 * z)).x
		draw_string(big, Vector2(mid - w * 0.5, 30 * z), words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(27 * z), Color("#1F3C8A"))


## Tira de papel que se aperta: "Sortear", "Limpar", "Outro rosto".
class Slip extends TapedButton:
	var words := ""
	var dice := false

	func _init() -> void:
		super()
		custom_minimum_size.y = 50 * Z.k

	func _draw() -> void:
		var hot := _stuck() > 0.0
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), Color("#121110") if hot else Color("#F6F3EA"), 5.0, 0.0, 0.0, true)
		var tint := Color.WHITE if hot else Color("#121110")
		var x := 12.0
		if dice:
			var side := 24.0 * Z.k
			var d := Rect2(14, size.y * 0.5 - side * 0.5, side, side)
			draw_rect(d, tint, false, 2.5)
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, -1)]:
				draw_circle(d.get_center() + k * 6.2 * Z.k, 2.4 * Z.k, tint)
			x = 24.0 + side
		write(words, Rect2(x, 0, size.x - x - 12.0, size.y), roundi(22 * Z.k), 750.0, tint, HORIZONTAL_ALIGNMENT_LEFT if dice else HORIZONTAL_ALIGNMENT_CENTER, 94.0)


## Seta de voltar, no canto da folha.
class Arrow extends TapedButton:
	func _init() -> void:
		super()
		custom_minimum_size = Vector2(56, 50) * Z.k
		size_flags_horizontal = SIZE_FILL

	func _draw() -> void:
		var hot := _stuck() > 0.0
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), Color("#121110") if hot else Color("#F6F3EA"), 5.0, 0.0, 0.0, true)
		var c := size * 0.5
		var k := Z.k
		draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 0) * k, c + Vector2(7, -12) * k, c + Vector2(7, 12) * k]), Color.WHITE if hot else Color("#121110"))


## A ação principal da folha: fita vermelha, letra branca no meio.
class Go extends TapedButton:
	var words := ""
	var px := 34

	func _init() -> void:
		super()
		px = roundi(34 * Z.k)
		custom_minimum_size.y = 56 * Z.k

	func _draw() -> void:
		var hot := has_focus(true) or is_hovered() or is_pressed()
		var tint := Color("#D20A0A")
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), tint.darkened(0.16) if is_pressed() else tint, clampf(size.y * 0.13, 4.0, 9.0), 0.0, 0.0, true, Vector2(4, 4) if hot else Vector2.ZERO)
		PosterLabel.print_line(self, Rect2(16, 0, size.x - 32, size.y), words.to_upper(), px, Color.WHITE, 104.0, HORIZONTAL_ALIGNMENT_CENTER)
		if has_focus(true):
			draw_rect(Rect2(10, size.y - 7, size.x - 20, 3), Color.WHITE)


## Retrato 3x4 preso com dois pedaços de fita. Tocar troca de rosto.
class Photo extends TapedButton:
	func _init() -> void:
		super()
		custom_minimum_size = Vector2(112, 146) * Z.k
		size_flags_horizontal = SIZE_SHRINK_BEGIN
		size_flags_vertical = SIZE_SHRINK_BEGIN

	func show_face(p: Control) -> void:
		for old in get_children():
			old.queue_free()
		if p == null:
			return
		var frame := Control.new()
		frame.clip_contents = true
		frame.mouse_filter = MOUSE_FILTER_IGNORE
		frame.position = Vector2(7, 7)
		frame.size = custom_minimum_size - Vector2(14, 14)
		frame.show_behind_parent = true
		add_child(frame)
		p.mouse_filter = MOUSE_FILTER_IGNORE
		frame.add_child(p)
		p.custom_minimum_size = Vector2.ZERO
		var wide := frame.size.y
		p.position = Vector2((frame.size.x - wide) * 0.5, 0)
		p.size = Vector2(wide, wide)
		move_child(frame, 0)

	func _draw() -> void:
		var tint := Color("#F6F3EA")
		draw_rect(Rect2(4, 5, size.x - 2, size.y - 2), Color(0.07, 0.066, 0.06, 0.22))
		for r: Rect2 in [Rect2(0, 0, size.x, 7), Rect2(0, size.y - 7, size.x, 7), Rect2(0, 0, 7, size.y), Rect2(size.x - 7, 0, 7, size.y)]:
			draw_rect(r, tint)
		if _stuck() > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#D20A0A"), false, 4.0)


## Carimbo de tinta vermelha.
class Stamp extends Control:
	var words := ""
	var below := ""
	var _t := 1.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		visible = false

	func hit() -> void:
		visible = true
		_t = 1.0 if AppSettings.reduce_motion else 0.0
		AudioManager.play("impacto_grave", -6.0)
		AudioManager.vibrate(40)
		queue_redraw()

	func _process(delta: float) -> void:
		if visible and _t < 1.0:
			_t = minf(1.0, _t + delta * 7.0)
			queue_redraw()

	func _draw() -> void:
		var k := lerpf(1.7, 1.0, _t * _t)
		draw_set_transform(size * 0.5, -0.11, Vector2(k, k))
		var tint := Color(0.78, 0.05, 0.05, 0.86 * minf(1.0, _t * 1.4))
		var r := Rect2(-size * 0.5 + Vector2(8, 8), size - Vector2(16, 16))
		draw_rect(r, tint, false, 5.0)
		draw_rect(r.grow(-8.0), tint, false, 2.0)
		PosterLabel.print_line(self, Rect2(r.position + Vector2(18, 10), r.size - Vector2(36, 42 if below != "" else 20)), words.to_upper(), 46, tint, 112.0, HORIZONTAL_ALIGNMENT_CENTER)
		if below != "":
			var f := Fonts.ui(700, 92)
			var w := f.get_string_size(below, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(f, Vector2(-w * 0.5, r.end.y - 16), below, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tint)


## Texto impresso solto na folha.
static func words(text: String, px := 20, tint := INK, weight := 600.0, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override(&"font", Fonts.ui(weight, 96))
	l.add_theme_font_size_override(&"font_size", roundi(px * Z.k))
	l.add_theme_color_override(&"font_color", tint)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func row(gap := 16) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", gap)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h


static func column(gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v
