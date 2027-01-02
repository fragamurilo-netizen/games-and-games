extends RefCounted
## As peças da página dos golpes: a linha de cada lugar do arsenal, a oferta de quem ensina, o golpe em treino e a placa
## com o nome debaixo da cena.
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const Hands := preload("res://scripts/ui/gym3d/strike_pad.gd")
const RED := Color("#D20A0A")
const LIMB := {"mf": "mao_frente", "mt": "mao_tras", "pf": "perna_frente", "pt": "perna_tras"}


## Um lugar do arsenal: o golpe que está nele, o lugar e o fio.
class Row extends TapedButton:
	var title := ""
	var under := ""
	var word := ""
	var edge := -1.0 ## 0 a 100; negativo não desenha a barra
	var house := false

	static func make(name_: String, below: String, now: String, sharp: float, is_house := false, high := 66) -> Row:
		var r := Row.new()
		r.title = name_
		r.under = below
		r.word = now
		r.edge = sharp
		r.house = is_house
		r.custom_minimum_size.y = high
		r.accessibility_name = below + ": " + name_ + (", " + now if now != "" else "")
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		return r

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
		var tone := Color.WHITE
		var soft := Color(1, 1, 1, 0.86 if on else 0.62)
		var big := roundi(size.y * 0.40)
		var small := maxi(17, roundi(size.y * 0.285))
		var right := clampf(size.x * 0.27, 112.0, 168.0) if edge >= 0.0 else 0.0
		var room := size.x - (right + 20.0 if right > 0.0 else 0.0)
		write(title.to_upper(), Rect2(0, size.y * 0.10, room, size.y * 0.46), big, 830.0, tone if title != "" else soft, HORIZONTAL_ALIGNMENT_LEFT, 86.0)
		var w := write(under, Rect2(0, size.y * 0.54, room, size.y * 0.36), small, 540.0, soft, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		if house:
			var tag := I18n.t("Golpe da casa")
			write(tag, Rect2(w + 14.0, size.y * 0.54, room - w - 14.0, size.y * 0.36), small, 760.0, tone if on else Color("#FF6A5E"), HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		if right > 0.0:
			var box := Rect2(size.x - right, 0, right, size.y)
			write(word, Rect2(box.position.x, size.y * 0.12, right, size.y * 0.42), small + 2, 680.0, tone if edge >= Arms.SHARP or on else soft, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
			_bar(Rect2(box.position.x, size.y * 0.66, right, 6.0), edge / Arms.MAX, Color.WHITE if on else (RED if edge >= Arms.MAX else Color(1, 1, 1, 0.92)))

	func _bar(r: Rect2, part: float, tint: Color) -> void:
		draw_rect(r, Color(1, 1, 1, 0.28 if _grow > 0.0 else 0.16))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(part, 0.0, 1.0), r.size.y)), tint)


## Um golpe que alguém se ofereceu para ensinar.
class Offer extends TapedButton:
	var title := ""
	var under := ""
	var when := ""
	var shut := false

	static func make(name_: String, below: String, left: String, locked: bool, high := 70) -> Offer:
		var r := Offer.new()
		r.title = name_
		r.under = below
		r.when = left
		r.shut = locked
		r.custom_minimum_size.y = high
		r.accessibility_name = name_ + ", " + below + ", " + left
		r.mouse_entered.connect(r.queue_redraw)
		r.mouse_exited.connect(r.queue_redraw)
		return r

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), (UIColors.L_RED if not shut else Color("#3A3A3E")) if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
		var tone := Color(1, 1, 1, 0.5 if shut and not on else 1.0)
		var soft := Color(1, 1, 1, 0.86 if on else (0.42 if shut else 0.62))
		var right := clampf(size.x * 0.26, 108.0, 160.0)
		write(title.to_upper(), Rect2(0, size.y * 0.10, size.x - right - 16.0, size.y * 0.46), roundi(size.y * 0.40), 830.0, tone, HORIZONTAL_ALIGNMENT_LEFT, 86.0)
		write(under, Rect2(0, size.y * 0.54, size.x - right * 0.4, size.y * 0.36), maxi(17, roundi(size.y * 0.285)), 540.0, soft, HORIZONTAL_ALIGNMENT_LEFT, 92.0)
		write(when, Rect2(size.x - right, size.y * 0.10, right, size.y * 0.46), maxi(18, roundi(size.y * 0.30)), 640.0, soft if shut else tone, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)


## O golpe que ele está aprendendo agora.
class Study extends TapedButton:
	var title := ""
	var who := ""
	var where := ""
	var left := ""
	var part := 0.0

	static func make(name_: String, teacher: String, place: String, wait: String, x: float, high := 104) -> Study:
		var s := Study.new()
		s.title = name_
		s.who = teacher
		s.where = place
		s.left = wait
		s.part = x / 100.0
		s.custom_minimum_size.y = high
		s.accessibility_name = I18n.t("Em treino") + ": " + name_ + ", " + wait
		s.mouse_entered.connect(s.queue_redraw)
		s.mouse_exited.connect(s.queue_redraw)
		return s

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow if on else 1.0)
		var soft := Color(1, 1, 1, 0.86 if on else 0.62)
		var big := roundi(size.y * 0.27)
		var small := maxi(17, roundi(size.y * 0.18))
		var w := write(left, Rect2(size.x * 0.58, size.y * 0.09, size.x * 0.42, size.y * 0.30), small + 2, 680.0, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
		write(title.to_upper(), Rect2(0, size.y * 0.09, size.x - w - 16.0, size.y * 0.30), big, 830.0, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 86.0)
		var r := Rect2(0, size.y * 0.46, size.x, 9.0)
		draw_rect(r, Color(1, 1, 1, 0.28 if on else 0.16))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(part, 0.0, 1.0), r.size.y)), Color.WHITE if on else RED)
		var far := write(who, Rect2(size.x * 0.5, size.y * 0.62, size.x * 0.5, size.y * 0.28), small, 540.0, soft, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
		write(where, Rect2(0, size.y * 0.62, size.x - far - 18.0, size.y * 0.28), small, 540.0, soft, HORIZONTAL_ALIGNMENT_LEFT, 92.0)


## Ação secundária: letra de cartaz no meio, sem fita até ser tocada.
class Quiet extends TapedButton:
	var words := ""

	static func make(text: String, go: Callable, high := 50) -> Quiet:
		var b := Quiet.new()
		b.words = text
		b.accessibility_name = text
		b.custom_minimum_size.y = high
		b.pressed.connect(func() -> void:
			Sfx.click()
			go.call())
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		return b

	func _draw() -> void:
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(4, 4), _grow if on else 1.0)
		PosterLabel.print_line(self, Rect2(16, 0, size.x - 32, size.y), words.to_upper(), roundi(size.y * 0.52), Color.WHITE, 84.0, HORIZONTAL_ALIGNMENT_CENTER)


## Debaixo da cena: para que lugar é, o nome em letra de cartaz, o que se sabe dele e como ele sai na luta.
class Plate extends Control:
	var place := ""
	var title := ""
	var facts: Array = [] ## linhas de texto
	var px := 72
	var tag := "" ## fita por cima do nome ("Golpe novo")
	var _hands: Control
	var _rows: PackedStringArray = []

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and is_instance_valid(_hands):
			_hands.free()

	## Lugar sem golpe: o nome do lugar em letra grande e o que o técnico acha disso.
	func bare(slot: String, lines: Array, big: int) -> void:
		title = I18n.t(String(Arms.PLACES[slot]))
		place = I18n.t("Sem golpe ainda")
		facts = lines
		px = big
		if is_instance_valid(_hands):
			_hands.free()
		_hands = null
		queue_redraw()

	## Só palavras: o que vai em cima, em letra grande e embaixo.
	func bare_text(top: String, name_: String, lines: Array, big: int) -> void:
		place = top
		title = name_
		facts = lines
		px = big
		tag = ""
		accessibility_name = ", ".join([name_, top] + lines)
		queue_redraw()

	func wear(k: String, f: Fighter, lines: Array, big: int) -> void:
		title = I18n.t(Arms.label(k, f))
		place = I18n.t(String(Arms.PLACES[Arms.slot_of(k)]))
		facts = lines
		px = big
		if is_instance_valid(_hands):
			_hands.free()
		_hands = null
		if Arms.is_strike(k):
			var h := Hands.new()
			h.pad = not Input.get_connected_joypads().is_empty()
			h.touch = not h.pad and not AppSettings.only_3d()
			h.stance = 1 if f.southpaw else 0
			h.ahead = -1.0 if f.southpaw else 1.0
			h.own_limb = String(LIMB[Arms.slot_of(k)])
			h.own_move = Arms.gym_move(k)
			_hands = h
		accessibility_name = ", ".join([title, place] + lines)
		queue_redraw()

	func _small() -> int:
		return clampi(roundi(px * 0.33), 20, 27)

	## A cedilha e a vírgula descem da linha: a letra de baixo abre espaço.
	func _tail() -> float:
		return px * 0.10 if title.to_upper().contains("Ç") or title.contains(",") else 0.0

	## Quebra os fatos na largura e diz a altura que a placa pede.
	func fit(room: float) -> float:
		_rows.clear()
		var f := Fonts.cut(540.0, 94.0)
		for words: String in facts:
			var line := ""
			for w: String in words.split(" "):
				var next := (line + " " + w).strip_edges()
				if line != "" and f.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, _small()).x > room:
					_rows.append(line)
					line = w
				else:
					line = next
			_rows.append(line)
		return _small() * 1.5 + px * 0.86 + _tail() + _rows.size() * _small() * 1.36 + 4.0

	func _draw() -> void:
		if size.x < 60.0 or title == "":
			return
		var s := _small()
		var x := 0.0
		if tag != "":
			var f := Fonts.cut(880.0, 84.0)
			var w := f.get_string_size(tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, s + 2).x + 22.0
			TapeBox.paint(get_canvas_item(), Rect2(0, 0, w, s * 1.42), RED, 4.0)
			draw_string(f, Vector2(11, s * 0.71 + (s + 2) * 0.35), tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, s + 2, Color.WHITE)
			x = w + 14.0
		var under := Fonts.cut(600.0, 94.0)
		draw_string(under, Vector2(x, s * 0.71 + s * 0.35), place, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(1, 1, 1, 0.74))
		if _hands != null:
			# O comando da luta fica na ponta direita, na linha do lugar.
			var h := s * 1.5
			var at := size.x - h * 1.9
			_hands.cue(self, "arma", Vector2(at, s * 0.72), h, Color.WHITE)
		PosterLabel.print_line(self, Rect2(0, s * 1.5, size.x, px * 0.86), title.to_upper(), px, Color.WHITE, 110.0)
		var y := s * 1.5 + px * 0.86 + _tail()
		var body := Fonts.cut(540.0, 94.0)
		for line: String in _rows:
			draw_string(body, Vector2(0, y + s * 1.0), line, HORIZONTAL_ALIGNMENT_LEFT, size.x, s, Color(1, 1, 1, 0.84))
			y += s * 1.36
