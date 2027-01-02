extends RefCounted
## O contrato na pasta de couro. Serve para virar profissional e para as outras assinaturas grandes da carreira: cabeçalho
## impresso, o que muda riscado à caneta, os cartéis, as medalhas, a assinatura de antes e a de agora.
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const Ink := preload("res://scripts/ui/create/sign_pad.gd")
const Art := preload("res://scripts/ui/amateur/medal_art.gd")


## Pasta de couro com cantoneiras de latão e a folha dentro.
class Folder extends "res://scripts/ui/create/sheet_parts.gd".Board:
	var house := "" ## quem contrata, no alto da folha

	func edge() -> Vector2:
		return Vector2(8, 10) if flat else Vector2(18, 18) * Z.k

	func head() -> float:
		return 78.0 if flat else 98.0 * Z.k

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1B1715"))
		draw_rect(Rect2(0, 0, size.x, 2), Color("#3A322C"))
		var m := 7.0
		var thread := Color("#7B6A52")
		draw_dashed_line(Vector2(m, m), Vector2(size.x - m, m), thread, 1.6, 7.0)
		if flat:
			return
		draw_dashed_line(Vector2(m, size.y - m), Vector2(size.x - m, size.y - m), thread, 1.6, 7.0)
		draw_dashed_line(Vector2(m, m), Vector2(m, size.y - m), thread, 1.6, 7.0)
		draw_dashed_line(Vector2(size.x - m, m), Vector2(size.x - m, size.y - m), thread, 1.6, 7.0)
		var c := 30.0 * Z.k
		for one: Array in [[Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)], [Vector2(size.x, 0), Vector2(-1, 0), Vector2(0, 1)], [Vector2(0, size.y), Vector2(1, 0), Vector2(0, -1)], [size, Vector2(-1, 0), Vector2(0, -1)]]:
			var at: Vector2 = one[0]
			var a: Vector2 = at + (one[1] as Vector2) * c
			var b: Vector2 = at + (one[2] as Vector2) * c
			draw_colored_polygon(PackedVector2Array([at, a, b]), Color("#9C7F45"))
			draw_line(a, b, Color("#D8BE82"), 2.0)

	func _print() -> void:
		var e := edge()
		var left := e.x + side()
		var room := size.x - left * 2.0
		var top := e.y + (12.0 if flat else 18.0 * Z.k)
		var f := Fonts.ui(700, 100)
		var small := roundi((17.0 if flat else 18.0) * Z.k)
		_over.draw_string(f, Vector2(left, top + small * 0.8), house.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, room * 0.72, small, Color("#5F584B"))
		var w := f.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		_over.draw_string(f, Vector2(size.x - left - w, top + small * 0.8), number, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color("#D20A0A"))
		var px := 31 if flat else roundi(38 * Z.k)
		PosterLabel.print_line(_over, Rect2(left, top + small * 1.12, room, px * 0.86), title.to_upper(), px, Color("#121110"), 112.0)
		var y := top + small * 1.12 + px * 1.02
		_over.draw_rect(Rect2(left, y, room, 4), Color("#121110"))
		_over.draw_rect(Rect2(left, y + 7, room, 1.5), Color("#121110"))


## Campo preenchido à caneta: o rótulo impresso e o valor na mesma linha.
class Filled extends Control:
	var label := ""
	var value := ""

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size.y = 36 * Z.k

	func _draw() -> void:
		var k := Z.k
		var base := size.y - 9 * k
		draw_rect(Rect2(0, size.y - 2, size.x, 2), Color("#121110"))
		var tag := Fonts.ui(650, 92)
		var small := roundi(18 * k)
		draw_string(tag, Vector2(0, base), label, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color("#5F584B"))
		var x := tag.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + 14 * k
		var f := Fonts.ui(750, 94)
		var px := roundi(25 * k)
		while f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - x and px > 13:
			px -= 1
		draw_string(f, Vector2(x, base), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#1F3C8A"))


## Dois cartéis lado a lado: o de amador, que fecha quando ele assina, e o de profissional, que nasce.
class Records extends Control:
	var was := "0-0"
	var fresh := "0-0"
	var shut := false
	var _t := 0.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size.y = 98 * Z.k
		set_process(false)

	## Passa a caneta no cartel antigo e escreve o novo.
	func seal() -> void:
		shut = true
		_t = 1.0 if AppSettings.reduce_motion else 0.0
		set_process(_t < 1.0)
		queue_redraw()

	func _process(delta: float) -> void:
		_t = minf(1.0, _t + delta / 0.55)
		if _t >= 1.0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		if size.x < 40.0:
			return
		var k := Z.k
		var gap := 26.0 * k
		var half := (size.x - gap) * 0.5
		var tag := Fonts.ui(650, 92)
		var small := roundi(18 * k)
		var px := roundi(68 * k)
		for i in 2:
			var x := i * (half + gap)
			draw_string(tag, Vector2(x, small), I18n.t("Amador") if i == 0 else I18n.t("Profissional"), HORIZONTAL_ALIGNMENT_LEFT, half, small, Color("#5F584B"))
			draw_rect(Rect2(x, size.y - 3, half, 2.5), Color("#121110"))
			var words := was if i == 0 else fresh
			if i == 1 and not shut:
				continue
			var tint := Color("#121110") if i == 0 else Color(Color("#1F3C8A"), clampf(_t * 2.0 - 1.0, 0.0, 1.0))
			var f := Fonts.cut(900.0, 92.0)
			var fit := px
			var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x
			if w > half:
				fit = floori(fit * half / w)
				w = half
			var base := size.y - 13 * k
			draw_string(f, Vector2(x, base), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, tint)
			if i == 0 and shut:
				var y := base - fit * 0.36
				var end := Vector2(x + w + 9 * k, y - 9 * k)
				draw_line(Vector2(x - 6, y + 7 * k), Vector2(x - 6, y + 7 * k).lerp(end, clampf(_t * 2.0, 0.0, 1.0)), Color("#D20A0A"), 5.0 * k, true)


## Uma regra que muda com a assinatura: o que valia, riscado, e o que passa a valer, escrito do lado.
class Shift extends Control:
	var label := ""
	var old := ""
	var now := ""
	var wait := 0.0
	var _t := 0.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size.y = 34 * Z.k

	func _ready() -> void:
		if AppSettings.reduce_motion:
			wait = 0.0
			_t = 1.0
			set_process(false)

	func _process(delta: float) -> void:
		if wait > 0.0:
			wait -= delta
			return
		if _t == 0.0:
			AudioManager.play("click", -19.0, 0.12)
		_t = minf(1.0, _t + delta / 0.42)
		if _t >= 1.0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var k := Z.k
		var base := size.y - 10 * k
		draw_rect(Rect2(0, size.y - 1.5, size.x, 1.5), Color(0, 0, 0, 0.28))
		draw_string(Fonts.ui(650, 92), Vector2(0, base), label, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.28, roundi(18 * k), Color("#5F584B"))
		var x := size.x * 0.29
		var room := size.x * 0.30
		var f := Fonts.ui(600, 90)
		var px := roundi(21 * k)
		while f.get_string_size(old, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room and px > 13:
			px -= 1
		var w := f.get_string_size(old, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2(x, base), old, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Color("#121110"), 0.72))
		if _t > 0.0:
			var y := base - px * 0.32
			draw_line(Vector2(x - 4, y + 3 * k), Vector2(x - 4, y + 3 * k).lerp(Vector2(x + w + 5, y - 3 * k), clampf(_t * 1.8, 0.0, 1.0)), Color("#D20A0A"), 3.0 * k, true)
		x = size.x * 0.61
		room = size.x - x
		f = Fonts.ui(750, 94)
		px = roundi(23 * k)
		while f.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room and px > 13:
			px -= 1
		draw_string(f, Vector2(x, base), now, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Color("#1F3C8A"), clampf(_t * 2.0 - 0.8, 0.0, 1.0)))


## As medalhas que ele leva daqui, grampeadas na folha.
class Medals extends Control:
	const LOOKS := preload("res://scripts/ui/amateur/wall_parts.gd").LOOKS
	var rows: Array = [] ## [semana, tipo, lugar, nome], a melhor primeiro

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size.y = 86 * Z.k

	func _draw() -> void:
		var k := Z.k
		var wide := 104.0 * k
		var n := mini(rows.size(), maxi(1, floori(size.x / wide)))
		var f := Fonts.cut(700.0, 80.0)
		for i in n:
			var row: Array = rows[i]
			var at := Vector2(wide * (i + 0.5), 4 * k)
			var kind := String(row[1])
			Art.paint(self, at, at + Vector2(0, 42 * k), 0.78 * k, Art.tape(kind, Color(String((LOOKS[kind] as Array)[1]))), int(row[2]))
			var words := String(row[3])
			var px := roundi(15 * k)
			while f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide - 8 * k and px > 10:
				px -= 1
			var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(f, Vector2(at.x - w * 0.5, 82 * k), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#5F584B"))


## Linha já assinada: a do técnico, ou a da matrícula, de quando ele entrou.
class Signed extends Control:
	var strokes: Array = []
	var who := ""
	var tint := Color("#121110")

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size.y = 84 * Z.k

	func _draw() -> void:
		var base := size.y - 21 * Z.k
		draw_rect(Rect2(0, base, size.x, 1.5), Color("#121110"))
		Ink.paint(self, Rect2(0, 0, minf(size.x, size.y * 2.7), base + 8 * Z.k), strokes, tint, 1.0, 0.85)
		var f := Fonts.ui(650, 88)
		var px := roundi(16 * Z.k)
		while f.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x and px > 10:
			px -= 1
		draw_string(f, Vector2(0, size.y - 3), who, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#5F584B"))


## Foto revelada com borda branca, presa por dois pedaços de fita, com a data escrita embaixo.
class Print extends Control:
	var shot: Texture2D
	var line := ""
	var _t := 1.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func drop() -> void:
		_t = 1.0 if AppSettings.reduce_motion else 0.0
		set_process(_t < 1.0)
		queue_redraw()

	func _process(delta: float) -> void:
		_t = minf(1.0, _t + delta / 0.32)
		if _t >= 1.0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var k := Z.k
		var far := 1.0 - (1.0 - _t) * (1.0 - _t)
		var grow := lerpf(1.22, 1.0, far)
		draw_set_transform(size * 0.5, lerpf(0.06, -0.018, far), Vector2(grow, grow))
		var r := Rect2(-size * 0.5, size)
		draw_rect(Rect2(r.position + Vector2(7, 9), r.size), Color(0, 0, 0, 0.35 * far))
		draw_rect(r, Color("#F3F0E7"))
		var m := 15.0 * k
		var foot := 52.0 * k
		var hole := Rect2(r.position + Vector2(m, m), r.size - Vector2(m * 2.0, m + foot))
		if shot != null:
			var ts := shot.get_size()
			var cut := hole.size / maxf(hole.size.x / ts.x, hole.size.y / ts.y)
			draw_texture_rect_region(shot, hole, Rect2((ts - cut) * 0.5, cut))
		var px := roundi(25 * k)
		var f := Fonts.ui(700, 96)
		while f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > hole.size.x and px > 13:
			px -= 1
		draw_string(f, Vector2(hole.position.x, r.end.y - foot * 0.34), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#1F3C8A"))
		for one: Array in [[r.position + Vector2(6, 4), -0.72], [Vector2(r.end.x - 6, r.position.y + 4), 0.72]]:
			draw_set_transform(size * 0.5 + (one[0] as Vector2).rotated(lerpf(0.06, -0.018, far)) * grow, float(one[1]), Vector2(grow, grow))
			draw_rect(Rect2(-34 * k, -11 * k, 68 * k, 22 * k), Color(0.86, 0.80, 0.62, 0.82))
		draw_set_transform(Vector2.ZERO)
