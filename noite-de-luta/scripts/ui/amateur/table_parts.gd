extends RefCounted
## As fichas de papel do dia de campeonato para quem joga sem bonecos: o adversário da vez, o estado do corpo, o recado
## do técnico, o visor da balança e o que dá para fazer entre uma luta e outra.
const Wall := preload("res://scripts/ui/amateur/wall_parts.gd")
const Glyphs := preload("res://scripts/ui/gym3d/place_glyphs.gd")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const INK := Color("#121110")
const PEN := Color("#1F3C8A")
const RED := Color("#D20A0A")


## Um jeito de gastar o tempo livre: desenho e nome numa etiqueta de papel. A que o técnico mandaria leva um visto.
class Act extends TapedButton:
	var id := ""
	var words := ""
	var tip := false

	func _draw() -> void:
		var hot := _stuck() > 0.0 and not disabled
		var k := Z.k
		if disabled:
			draw_rect(Rect2(Vector2(5, 0), size - Vector2(10, 0)), Color(0.93, 0.91, 0.86, 0.20))
		else:
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), INK if hot else Color("#F1EEE6"), 5.0, 0.0, 0.0, true, Vector2(3, 3) if hot else Vector2.ZERO)
		var tone := Color(1, 1, 1, 0.38) if disabled else (Color.WHITE if hot else INK)
		var flat := size.x > size.y * 1.9
		if flat:
			Glyphs.paint(self, Vector2(30 * k, size.y * 0.5), id, 14.0 * k, tone)
			write(words, Rect2(56 * k, 0, size.x - 68 * k, size.y), roundi(21 * k), 750.0, tone, HORIZONTAL_ALIGNMENT_LEFT, 94.0)
		else:
			Glyphs.paint(self, Vector2(size.x * 0.5, size.y * 0.38), id, 17.0 * k, tone)
			write(words, Rect2(6, size.y * 0.64, size.x - 12, size.y * 0.30), roundi(18 * k), 750.0, tone, HORIZONTAL_ALIGNMENT_CENTER, 94.0)
		if tip and not disabled:
			# O visto do técnico, à caneta.
			var c := Vector2(size.x - 22 * k, 17 * k)
			draw_polyline(PackedVector2Array([c + Vector2(-9, -1) * k, c + Vector2(-3, 7) * k, c + Vector2(11, -11) * k]), RED, 4.0 * k, true)


## O corpo em quatro barras, na ficha do médico: de onde estava para onde foi.
class BodyCard extends Wall.Sheet:
	var rows: Array = [] ## [[nome, agora, antes], ...]
	var _t := 1.0

	func _init() -> void:
		super()
		tint = Color("#F4F1E9")
		pin = Color("#1F3C8A")
		focus_mode = FOCUS_NONE
		mouse_filter = MOUSE_FILTER_IGNORE

	func put(list: Array) -> void:
		var was := rows
		rows = list
		for i in rows.size():
			rows[i][2] = float(was[i][1]) if i < was.size() else float(rows[i][1])
		_t = 0.0 if Anim.on() and not was.is_empty() else 1.0
		set_process(_t < 1.0)
		queue_redraw()

	func _process(delta: float) -> void:
		_t = minf(1.0, _t + delta / 1.1)
		queue_redraw()
		if _t >= 1.0:
			set_process(false)

	func _draw() -> void:
		var k := Z.k
		var m := 18.0 * k
		var step := (size.y - 34 * k) / maxf(1.0, rows.size())
		var go := smoothstep(0.0, 0.8, _t)
		for i in rows.size():
			var r: Array = rows[i]
			var y := 24 * k + step * i
			text(String(r[0]), Vector2(m, y + step * 0.5 + 7 * k), roundi(19 * k), INK, 750.0, 92.0, 78 * k)
			var bar := Rect2(m + 86 * k, y + step * 0.5 - 6 * k, size.x - m * 2 - 86 * k, 12 * k)
			var now := lerpf(float(r[2]), float(r[1]), go)
			draw_rect(bar, Color(0, 0, 0, 0.12))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(now, 0.0, 1.0), bar.size.y)), INK if now >= 0.55 else (Color("#C77A00") if now >= 0.32 else RED))
			if _t < 1.0 and absf(float(r[1]) - float(r[2])) > 0.004:
				var from := bar.size.x * minf(float(r[2]), now)
				var to := bar.size.x * maxf(float(r[2]), now)
				draw_rect(Rect2(bar.position + Vector2(from, 0), Vector2(to - from, bar.size.y)), Color("#2C9A5B") if float(r[1]) > float(r[2]) else RED)
		pin_it()


## O recado do técnico colado no quadro, com uma estrela por meta já cumprida.
class Note extends Control:
	var who := ""
	var words := ""
	var stars := 0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var k := Z.k
		draw_rect(Rect2(Vector2(4, 5), size), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#FFE57A"))
		draw_string(Fonts.cut(850.0, 90.0), Vector2(14 * k, 25 * k), who, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28 * k, roundi(17 * k), INK)
		var f := Fonts.cut(700.0, 90.0)
		var px := roundi(21 * k)
		while px > 13 and f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28 * k, px).y > size.y - 44 * k:
			px -= 1
		draw_multiline_string(f, Vector2(14 * k, 32 * k + f.get_ascent(px)), words, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28 * k, px, -1, PEN)
		for i in mini(stars, 5):
			var out := PackedVector2Array()
			var c := Vector2(size.x - (20 + 24 * i) * k, size.y - 2)
			for j in 10:
				out.append(c + Vector2.from_angle(-PI * 0.5 + TAU * j / 10.0) * (12.0 if j % 2 == 0 else 5.4) * k)
			draw_colored_polygon(out, RED)


## Quem está do outro lado da chave. Tocar abre a ficha dele.
class FoeCard extends Wall.Sheet:
	var who := ""
	var line := ""
	var nation := ""
	var at := ""
	var _face: Control

	func _init() -> void:
		super()
		tint = Color("#E0D8C6")

	func show_face(p: Control) -> void:
		if _face != null:
			_face.queue_free()
		_face = Control.new()
		_face.clip_contents = true
		_face.mouse_filter = MOUSE_FILTER_IGNORE
		_face.show_behind_parent = true
		add_child(_face)
		p.mouse_filter = MOUSE_FILTER_IGNORE
		p.custom_minimum_size = Vector2.ZERO
		_face.add_child(p)
		_fit()

	func _fit() -> void:
		super._fit()
		if _face == null:
			return
		var k := Z.k
		var high := size.y - 74 * k
		_face.position = Vector2(0, 2)
		_face.size = Vector2(size.x, high)
		var p := _face.get_child(0) as Control
		p.size = Vector2(high, high)
		p.position = Vector2((size.x - high) * 0.5, 0)

	func _draw() -> void:
		var k := Z.k
		var band := Rect2(0, size.y - 72 * k, size.x, 72 * k)
		draw_rect(band, INK)
		PosterLabel.print_line(self, Rect2(12 * k, band.position.y + 6 * k, size.x - 24 * k, 34 * k), who.to_upper(), roundi(32 * k), Color.WHITE, 96.0)
		text(line, Vector2(12 * k, size.y - 11 * k), roundi(18 * k), Color(1, 1, 1, 0.82), 650.0, 92.0, size.x - 24 * k)
		if at != "":
			var f := Fonts.cut(850.0, 96.0)
			var px := roundi(22 * k)
			var w := f.get_string_size(at, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_rect(Rect2(size.x - w - 22 * k, 10 * k, w + 22 * k, 32 * k), RED)
			draw_string(f, Vector2(size.x - w - 11 * k, 34 * k), at, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		var flag := Flag._codes.find(nation)
		if flag >= 0:
			draw_texture_rect_region(Flag.FLAGS, Rect2(12 * k, 12 * k, 42 * k, 28 * k), Rect2(104 * (flag % 16) + 4, 72 * (flag >> 4) + 4, 96, 64))
		pin_it()
		frame_it()


## O visor da balança: os números sobem até o peso do dia.
class Readout extends Control:
	signal landed
	var kg := 0.0
	var limit := 0.0
	var verdict := 0 ## 0 parado, 1 bateu, -1 passou
	var _t := -1.0
	var _shown := ""

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func weigh(value: float, top: float) -> void:
		kg = value
		limit = top
		verdict = 0
		_t = 0.0
		set_process(true)

	func skip() -> void:
		if _t >= 0.0:
			_t = 9.0

	func rolling() -> bool:
		return _t >= 0.0

	func _process(delta: float) -> void:
		if _t < 0.0:
			set_process(false)
			return
		_t += delta
		var long := 1.5 if Anim.on() else 0.05
		var k := clampf(_t / long, 0.0, 1.0)
		# A agulha passa do ponto e volta, como balança de feira.
		var now := kg * (1.0 - pow(1.0 - k, 3.0)) + sin(k * PI * 5.0) * 0.9 * (1.0 - k)
		_shown = Fmt.dec(now if k < 1.0 else kg, 1)
		if k >= 1.0:
			_t = -1.0
			verdict = 1 if kg <= limit + 0.001 else -1
			landed.emit()
		queue_redraw()

	func _draw() -> void:
		var k := Z.k
		draw_rect(Rect2(Vector2(6, 7), size), Color(0, 0, 0, 0.34))
		draw_rect(Rect2(Vector2.ZERO, size), INK)
		var tone := Color.WHITE if verdict == 0 else (Color("#3CCB7F") if verdict > 0 else Color("#FF5A4A"))
		var px := roundi(minf(size.y * 0.46, size.x * 0.30))
		var f := Fonts.cut(850.0, 100.0)
		draw_string(f, Vector2(0, size.y * 0.5 + px * 0.34), _shown if _shown != "" else "--,-", HORIZONTAL_ALIGNMENT_CENTER, size.x, px, tone)
		draw_string(Fonts.cut(700.0, 92.0), Vector2(0, size.y - 18 * k), I18n.t("Limite %s") % Fmt.kg(limit), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(21 * k), Color(1, 1, 1, 0.75))
