extends Control
## O que aparece por cima do lugar: nome, sessões da semana, celular, o que está ao alcance e as marcas de cada ponto.
## Tudo desenhado aqui, sem cartão: branco sobre a imagem, vermelho só na ação da vez.
signal act
signal phone
signal leave

const RED := Color("#D20A0A")
const INK := Color(0.045, 0.048, 0.056, 0.90)

var view: Control
var title := ""
var sub := ""
var open_n := 0 ## sessões que ainda cabem
var total := 3
var unread := 0
var tool := "" ## desenho do botão do alto; vazio é o celular
var touch := true
var pad := false ## o último comando veio do controle
var hint := "" ## fala curta no rodapé
var hint_t := 0.0
var quiet := false ## conversa ou treino no ar: some tudo
var near := {}
var verb := ""
var _act := Rect2()
var _phone := Rect2()
var _back := Rect2()
var _press := ""
var _bold := Fonts.cut(900.0, 68.0)
var _mid := Fonts.ui(700, 80)
var _text := Fonts.ui(600, 88)
var _pulse := 0.0
var _card := 0.0
var _card_text := ["", ""]


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func k() -> float:
	return clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)


## Cartela do lugar na chegada.
func announce(big: String, small: String) -> void:
	_card = 2.6
	_card_text = [big, small]


func say(text: String, seconds := 3.2) -> void:
	hint = text
	hint_t = seconds


func step(delta: float) -> void:
	_pulse = fposmod(_pulse + delta, 2.0)
	_card = maxf(0.0, _card - delta)
	hint_t = maxf(0.0, hint_t - delta)
	queue_redraw()


## O toque passou por um botão daqui? Devolve verdadeiro quando o HUD ficou com ele.
func grab(at: Vector2, down: bool) -> bool:
	var hit := ""
	if not quiet:
		if _act.has_area() and _act.grow(10).has_point(at):
			hit = "act"
		elif _phone.grow(10).has_point(at):
			hit = "phone"
		elif _back.grow(10).has_point(at):
			hit = "back"
	if down:
		_press = hit
		return hit != ""
	var was := _press
	_press = ""
	if was == "" or was != hit:
		return was != ""
	match hit:
		"act":
			act.emit()
		"phone":
			phone.emit()
		"back":
			leave.emit()
	return true


func _plate(r: Rect2, tint := INK) -> void:
	draw_rect(r, tint)


func _label(font: Font, at: Vector2, text: String, px: int, tint := Color.WHITE, wide := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	# Sombra curta no lugar de contorno: lê em cima da parede clara sem virar etiqueta.
	draw_string(font, at + Vector2(0, maxf(1.0, px * 0.05)), text, align, wide, px, Color(0, 0, 0, 0.55 * tint.a))
	draw_string(font, at, text, align, wide, px, tint)


func _cap(at: Vector2, text: String, s: float) -> float:
	var px := roundi(18 * s)
	var w := maxf(28.0 * s, _mid.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 14.0 * s)
	draw_rect(Rect2(at, Vector2(w, 28.0 * s)), Color.WHITE)
	draw_string(_mid, at + Vector2(0, 20.5 * s), text, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color("#111111"))
	return w


func _draw() -> void:
	if view == null:
		return
	var s := k()
	var side := 22.0 * s
	var top := 20.0 * s
	if _card > 0.0:
		_arrival(s)
	if quiet:
		_act = Rect2()
		return
	var rise := 1.0 - smoothstep(0.0, 0.6, _card - 0.4) if _card > 0.4 else 1.0
	_marks(s, rise)
	# Sair e nome do lugar.
	_back = Rect2(side - 6 * s, top, 44 * s, 44 * s)
	var at := Vector2(_back.end.x + 6 * s, top + 27 * s)
	var room := size.x - at.x - 190 * s
	var px := UfcTv.fit(_bold, title.to_upper(), roundi(29 * s), room)
	var plate := maxf(_bold.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, _text.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(17 * s)).x)
	draw_rect(Rect2(_back.position - Vector2(0, 2 * s), Vector2(_back.size.x + (plate + 24 * s) * rise, 60 * s)), Color(INK, 0.86))
	var c := _back.get_center() + Vector2(0, 4 * s)
	draw_polyline(PackedVector2Array([c + Vector2(6, -11) * s, c + Vector2(-5, 0) * s, c + Vector2(6, 11) * s]), Color.WHITE, 3.4 * s, true)
	_label(_bold, at, title.to_upper(), px, Color(1, 1, 1, rise))
	_label(_text, at + Vector2(0, 22 * s), sub, roundi(17 * s), Color(1, 1, 1, 0.84 * rise), room)
	# Celular e sessões que restam.
	_phone = Rect2(size.x - side - 50 * s, top - 2 * s, 50 * s, 50 * s)
	_plate(_phone, INK if _press != "phone" else RED)
	if tool != "":
		_glyph(_phone.get_center(), tool, 15.0 * s)
	else:
		var body := Rect2(_phone.get_center() - Vector2(9.5, 15) * s, Vector2(19, 30) * s)
		draw_rect(body, Color.WHITE, false, 2.4 * s)
		draw_line(body.position + Vector2(6, 25) * s, body.position + Vector2(13, 25) * s, Color.WHITE, 2.0 * s)
	if unread > 0:
		var dot := Vector2(_phone.end.x - 3 * s, _phone.position.y + 3 * s)
		draw_circle(dot, 12 * s, RED, true, -1.0, true)
		draw_string(_mid, dot + Vector2(-12, 6) * s, str(mini(unread, 9)), HORIZONTAL_ALIGNMENT_CENTER, 24 * s, roundi(16 * s), Color.WHITE)
	for i in total:
		var r := Rect2(_phone.position.x - (14 + 20 * (total - i)) * s, _phone.position.y + 16 * s, 13 * s, 18 * s)
		if i < open_n:
			draw_rect(r, Color.WHITE)
		else:
			draw_rect(r.grow(-1.0 * s), Color(1, 1, 1, 0.55), false, 2.0 * s)
	if not touch:
		_cap(Vector2(_phone.position.x + (11 if not pad else 8) * s, _phone.end.y + 6 * s), "Y" if pad else "C", s * 0.9)
	# Ação da vez.
	_act = Rect2()
	if verb != "":
		if touch:
			var big := 62.0 * s
			var mid := Vector2(size.x - side - big - 4 * s, size.y - maxf(132.0 * s, size.y * 0.11))
			_act = Rect2(mid - Vector2(big, big), Vector2(big, big) * 2.0)
			var on := _press == "act"
			draw_circle(mid, big * (0.95 if on else 1.0), RED.darkened(0.2) if on else RED, true, -1.0, true)
			_glyph(mid, String(near.get("id", "")), 25.0 * s)
			var fs := UfcTv.fit(_mid, verb, roundi(21 * s), size.x * 0.52)
			var tw := _mid.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tag := Rect2(size.x - side - tw - 22 * s, _act.position.y - 42 * s, tw + 22 * s, 32 * s)
			_plate(tag)
			draw_string(_mid, tag.position + Vector2(11 * s, 22.5 * s), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		else:
			var fs := roundi(21 * s)
			var tw := _mid.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var spot := _anchor()
			var wide := tw + 64 * s
			var r := Rect2(clampf(spot.x - wide * 0.5, side, size.x - side - wide), clampf(spot.y - 56 * s, 96 * s, size.y - 90 * s), wide, 42 * s)
			_plate(r)
			_act = r
			var cw := _cap(r.position + Vector2(8, 7) * s, "A" if pad else "E", s)
			draw_string(_mid, r.position + Vector2(18 * s + cw, 28 * s), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if hint_t > 0.0 and hint != "":
		var fade := minf(1.0, hint_t * 3.0)
		var fs := roundi(20 * s)
		var wide := minf(size.x * 0.84, 620 * s)
		var tall := _text.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, wide - 30 * s, fs).y
		var r := Rect2((size.x - wide) * 0.5, size.y * (0.66 if size.y > size.x else 0.74) - tall * 0.5, wide, tall + 22 * s)
		_plate(r, Color(INK, INK.a * fade))
		draw_multiline_string(_text, r.position + Vector2(15 * s, 11 * s + _text.get_ascent(fs)), hint, HORIZONTAL_ALIGNMENT_CENTER, wide - 30 * s, fs, -1, Color(1, 1, 1, fade))


## Onde a placa da ação fica no PC: em cima do aparelho ou da pessoa.
func _anchor() -> Vector2:
	if near.is_empty():
		return size * 0.5
	var world: Vector3
	if near.has("who"):
		world = near.who.head + Vector3(0, 1.9, 0)
	else:
		world = Vector3(near.mark.x, 1.55, near.mark.y) * ArenaBowl.METER
	var p: Vector2 = view.on_screen(world)
	return p if p != Vector2.INF else size * 0.5


func _marks(s: float, a: float) -> void:
	for spot: Dictionary in view.place.spots:
		if String(spot.name) == "" or spot.get("at") == near.get("at"):
			continue
		var gap: float = (spot.mark as Vector2).distance_to(view.hero.at / ArenaBowl.METER)
		if gap > 9.0:
			continue
		var p: Vector2 = view.on_screen(Vector3(spot.mark.x, 1.75, spot.mark.y) * ArenaBowl.METER)
		if p == Vector2.INF or p.x < 20 or p.x > size.x - 20 or p.y < 92 * s or p.y > size.y - 60 * s:
			continue
		var fade := (1.0 - smoothstep(6.0, 9.0, gap)) * a
		draw_circle(p, 6.2 * s, Color(0, 0, 0, 0.45 * fade), true, -1.0, true)
		draw_circle(p, 4.2 * s, Color(1, 1, 1, 0.95 * fade), true, -1.0, true)
		if gap < 5.5:
			var near_a := (1.0 - smoothstep(4.2, 5.5, gap)) * a
			_label(_text, p + Vector2(-90 * s, -13 * s), String(spot.name), roundi(16 * s), Color(1, 1, 1, 0.92 * near_a), 180 * s, HORIZONTAL_ALIGNMENT_CENTER)
	# Nome de gente: do mais perto para o mais longe, e quem ficaria escrito em cima de outro espera a vez.
	var crowd: Array = []
	for b in view.people:
		if b.role == "" or near.get("who") == b or b.act_data.get("mute", false):
			continue
		var gap: float = b.at.distance_to(view.hero.at) / ArenaBowl.METER
		if gap <= 7.0:
			crowd.append([gap, b])
	crowd.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var taken: Array[Rect2] = []
	for one: Array in crowd:
		var b: RefCounted = one[1]
		var gap := float(one[0])
		var p: Vector2 = view.on_screen(b.head + Vector3(0, 1.7, 0))
		if p == Vector2.INF or p.y < 92 * s:
			continue
		var w := _text.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(16 * s)).x
		var box := Rect2(p.x - w * 0.5, p.y - 18 * s, w, 24 * s)
		if taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
			continue
		taken.append(box)
		var fade := (1.0 - smoothstep(4.6, 7.0, gap)) * a
		_label(_text, p + Vector2(-110 * s, 0), b.label, roundi(16 * s), Color(1, 1, 1, 0.92 * fade), 220 * s, HORIZONTAL_ALIGNMENT_CENTER)
		if b.act_data.get("news", false):
			draw_circle(p + Vector2(0, -24 * s), 7.5 * s, Color(RED, fade), true, -1.0, true)


func _arrival(s: float) -> void:
	var a := smoothstep(0.0, 0.5, _card) * smoothstep(2.6, 2.25, _card)
	var big: String = (_card_text[0] as String).to_upper()
	var px := UfcTv.fit(_bold, big, roundi(66 * s), size.x - 64 * s)
	# No celular o pé da tela é do polegar: a cartela entra por cima.
	var y := 190.0 * s if touch else size.y * 0.80
	draw_rect(Rect2(32 * s, y - px * 0.98, 6 * s, px * 1.42), Color(RED, a))
	_label(_bold, Vector2(50 * s, y - px * 0.14), big, px, Color(1, 1, 1, a))
	_label(_mid, Vector2(51 * s, y + 21 * s), _card_text[1], roundi(21 * s), Color(1, 1, 1, 0.88 * a), size.x - 80 * s)


## Desenho da ação dentro do botão redondo.
func _glyph(c: Vector2, id: String, r: float) -> void:
	var w := maxf(2.5, r * 0.15)
	match id:
		"gente":
			var box := Rect2(c - Vector2(r * 0.95, r * 0.78), Vector2(r * 1.9, r * 1.25))
			draw_rect(box, Color.WHITE)
			draw_colored_polygon(PackedVector2Array([Vector2(box.position.x + r * 0.35, box.end.y - 1), Vector2(box.position.x + r * 0.95, box.end.y - 1), Vector2(box.position.x + r * 0.35, box.end.y + r * 0.5)]), Color.WHITE)
			for i in 3:
				draw_circle(c + Vector2((i - 1) * r * 0.48, -r * 0.15), r * 0.13, RED, true, -1.0, true)
		"saida":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r * 0.05), c + Vector2(0, -r * 0.95), c + Vector2(r, -r * 0.05)]), Color.WHITE)
			draw_rect(Rect2(c + Vector2(-r * 0.68, -r * 0.05), Vector2(r * 1.36, r * 0.92)), Color.WHITE)
			draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.25), Vector2(r * 0.4, r * 0.62)), RED)
		"forca":
			draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color.WHITE, w * 1.2)
			for k: float in [-0.62, 0.62]:
				draw_rect(Rect2(c + Vector2(r * k - r * 0.13, -r * 0.68), Vector2(r * 0.26, r * 1.36)), Color.WHITE)
				draw_rect(Rect2(c + Vector2(r * k * 1.42 - r * 0.1, -r * 0.42), Vector2(r * 0.2, r * 0.84)), Color.WHITE)
		"balanca":
			draw_rect(Rect2(c + Vector2(-r * 0.9, r * 0.35), Vector2(r * 1.8, r * 0.4)), Color.WHITE)
			draw_arc(c + Vector2(0, r * 0.1), r * 0.82, PI, TAU, 24, Color.WHITE, w * 1.3, true)
			draw_line(c + Vector2(0, r * 0.1), c + Vector2(r * 0.42, -r * 0.42), Color.WHITE, w, true)
		"video":
			draw_rect(Rect2(c + Vector2(-r, -r * 0.66), Vector2(r * 2.0, r * 1.2)), Color.WHITE, false, w * 1.2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, -r * 0.38), c + Vector2(r * 0.42, -r * 0.05), c + Vector2(-r * 0.25, r * 0.28)]), Color.WHITE)
			draw_line(c + Vector2(-r * 0.5, r * 0.82), c + Vector2(r * 0.5, r * 0.82), Color.WHITE, w)
		"fisio":
			draw_rect(Rect2(c + Vector2(-r * 0.24, -r * 0.85), Vector2(r * 0.48, r * 1.7)), Color.WHITE)
			draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.24), Vector2(r * 1.7, r * 0.48)), Color.WHITE)
		"corrida":
			draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.1), c + Vector2(-r * 0.4, r * 0.1), c + Vector2(-r * 0.15, -r * 0.75), c + Vector2(r * 0.2, r * 0.7), c + Vector2(r * 0.42, r * 0.1), c + Vector2(r, r * 0.1)]), Color.WHITE, w * 1.2, true)
		"sparring":
			var ring := PackedVector2Array()
			for i in 9:
				ring.append(c + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r * 0.98)
			draw_polyline(ring, Color.WHITE, w * 1.3, true)
			draw_circle(c - Vector2(r * 0.3, 0), r * 0.2, Color.WHITE, true, -1.0, true)
			draw_circle(c + Vector2(r * 0.3, 0), r * 0.2, Color.WHITE, true, -1.0, true)
		"tatame":
			for x in 2:
				for y in 2:
					draw_rect(Rect2(c + Vector2((x - 1) * r * 0.9 + r * 0.04, (y - 1) * r * 0.9 + r * 0.04), Vector2(r * 0.82, r * 0.82)), Color.WHITE)
		"quadro":
			draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.85), Vector2(r, r * 0.8)), Color.WHITE)
			draw_arc(c + Vector2(0, -r * 0.5), r * 0.78, -0.2, PI + 0.2, 20, Color.WHITE, w, true)
			draw_rect(Rect2(c + Vector2(-r * 0.12, -r * 0.1), Vector2(r * 0.24, r * 0.6)), Color.WHITE)
			draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.5), Vector2(r, r * 0.28)), Color.WHITE)
		_:
			# Luva: saco, manopla e o que mais for soco.
			draw_circle(c + Vector2(r * 0.05, -r * 0.25), r * 0.66, Color.WHITE, true, -1.0, true)
			draw_circle(c + Vector2(-r * 0.62, 0), r * 0.27, Color.WHITE, true, -1.0, true)
			draw_rect(Rect2(c + Vector2(-r * 0.36, r * 0.12), Vector2(r * 0.86, r * 0.3)), Color.WHITE)
			draw_rect(Rect2(c + Vector2(-r * 0.36, r * 0.52), Vector2(r * 0.86, r * 0.32)), Color.WHITE)
