class_name MatchPoster
extends FightPoster
## O cartaz que se monta ao vivo na seleção de lutador: a tinta e a marca da competição, os dois corpos em 3D
## impressos em guarda, um de frente para o outro, e os nomes em tipo de madeira. Trocar de atleta, de liga ou de
## cinturão reimprime só o que mudou. Sem 3D no aparelho entram os bustos, como nos outros cartazes.

const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const PRINT := preload("res://scripts/ui/poster/corpo.gdshader")
## Onde começa a cabeça e onde a folha corta o corpo, em fração da altura da imagem.
const CROWN := 0.10
const CUT := 0.545
const CORNERS := [Color("#D20A0A"), Color("#1F55B4")]

signal touched(side: int)

## Com um atleta só (Fliperama, Torneio, Reinado), o cartaz é dele e traz as marcas na outra metade.
var alone := false
## De quem é a vez de escolher: a fita vai no nome dele. -1 quando a escolha aparece ao lado, na lista.
var turn := -1:
	set(v):
		turn = v
		if _type != null:
			_type.queue_redraw()
## Quem o jogador comanda (0 ou 1). -1 quando ele só assiste.
var mine := -1:
	set(v):
		mine = v
		if _type != null:
			_type.queue_redraw()
## O que vai escrito nessa tira.
var tag := "Você"
## [[nome, 0 a 100], ...] do atleta sozinho.
var marks: Array = []
## O que vai em letra de cartaz no lugar do nome de cada um (a escola dele); o nome desce para o pé, no lugar do cartel.
var titles: Array = []
var _bodies: Array[Figure] = []
## O rosto de cada um, que aparece na hora e fica até o corpo dele sair da montagem.
var _busts: Array[Portrait] = []
const BUST := 150
## Os corpos são mais altos que o cartaz: o que passa da folha dos nomes fica cortado aqui.
var _stage: Control
var _taps: Array[Button] = []


static func table(single := false) -> MatchPoster:
	var p := MatchPoster.new()
	p.alone = single
	p._make()
	for i in (1 if single else 2):
		p._tap(i)
	return p


func _tap(i: int) -> void:
	var b := Button.new()
	b.name = "Canto%d" % i
	b.theme_type_variation = "RowOverlay"
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.anchor_left = 0.0 if alone else 0.5 * i
	b.anchor_right = 1.0 if alone else 0.5 * (i + 1)
	b.anchor_bottom = 1.0
	b.pressed.connect(func():
		Sfx.click()
		touched.emit(i))
	_taps.append(b)
	add_child(b)


func _cast() -> void:
	_stage = Control.new()
	_stage.clip_contents = true
	_layer(_stage, false)
	if not Figure.solid():
		return
	for i in (1 if alone else 2):
		var face := Portrait.new()
		face.cutout = true
		face.inked = true
		face.flip = i == 1
		face.hide()
		_busts.append(face)
		_stage.add_child(face)
		var g := Figure.new(i)
		g.waiting.connect(_stand_in.bind(i))
		g.faceoff = true
		g.printed = true
		var m := ShaderMaterial.new()
		m.shader = PRINT
		g.material = m
		_bodies.append(g)
		_stage.add_child(g)


func _stand_in(on: bool, i: int) -> void:
	var face := _busts[i]
	if face.has_meta(&"saida"):
		(face.get_meta(&"saida") as Tween).kill()
		face.remove_meta(&"saida")
	if on or not face.visible or not Anim.on() or not is_inside_tree():
		face.modulate.a = 1.0
		face.visible = on
		return
	var leave := create_tween()
	leave.tween_property(face, ^"modulate:a", 0.0, 0.14)
	leave.tween_callback(face.hide)
	face.set_meta(&"saida", leave)


## Põe o atleta no lado dele. `guard` é a escolha confirmada: ele vira de perfil para o rival.
func seat(i: int, w: GameWorld, f: Fighter, guard := false) -> void:
	if i == 0:
		a = f
	else:
		b = f
	_taps[i].accessibility_name = f.display_name() if f != null else ""
	if f == null:
		_type.queue_redraw()
		return
	if _bodies.is_empty():
		if _faces.size() <= i:
			_face(_faces.size(), w, f)
			move_child(_faces[-1], _back.get_index() + 1)
		else:
			_faces[i].setup(Portraits.spec_of(w, f), 300)
			_faces[i].custom_minimum_size = Vector2.ZERO
	else:
		var tall := maxi(a.height_cm if a != null else 0, b.height_cm if b != null else 0)
		for g in _bodies:
			g.rival_cm = tall
		_busts[i].setup(Portraits.spec_of(w, f), BUST)
		_busts[i].custom_minimum_size = Vector2.ZERO
		_bodies[i].show_athlete(w, f, guard)
	_place()


## Os próximos da lista, para os corpos ficarem prontos antes da escolha.
func warm(i: int, people: Array) -> void:
	if i < _bodies.size():
		for one: Array in people:
			Portraits.want(Portraits.spec_of(one[0], one[1]), BUST)
		_bodies[i].warm(people)


## A noite: a tinta da competição, o nome da edição, a arena e o pé (peso, cinturão, rounds).
func set_night(look_: Dictionary, name_: String, arena: String, city: String, low: String) -> void:
	title = name_
	date = arena
	place = city
	foot = low
	if look_.hash() != look.hash():
		look = look_
		_inks = inks(look)
		for one: Control in [self, _sheet]:
			(one.material as ShaderMaterial).set_shader_parameter(&"block", _inks["block"])
	queue_redraw()
	_place()
	_back.queue_redraw()
	_type.queue_redraw()


func _wide() -> bool:
	return size.x > size.y * 1.12


func _title_room() -> float:
	return (size.x - 40.0 * _unit) * (0.33 if _wide() else 0.374)


func _place() -> void:
	if _type == null or size.x < 8.0 or size.y < 8.0:
		return
	super()
	# Os nomes ocupam menos papel do que no cartaz pronto: aqui quem manda é o corpo.
	_unit = minf(size.y / 560.0, size.x / 860.0) if _wide() else size.x / 556.0
	_fold = roundf(size.y - (146.0 if _wide() or alone else 192.0) * _unit)
	_sheet.position = Vector2(0, _fold)
	_sheet.size = Vector2(size.x, size.y - _fold)
	(material as ShaderMaterial).set_shader_parameter(&"fold", _fold)
	(_sheet.material as ShaderMaterial).set_shader_parameter(&"fold", _fold)
	(_sheet.material as ShaderMaterial).set_shader_parameter(&"origin", _sheet.position)
	(_wear.material as ShaderMaterial).set_shader_parameter(&"fold", _fold)
	_stage.size = Vector2(size.x, _fold + 2.0)
	var h := (_fold - 30.0 * _unit) / (CUT - CROWN)
	var apart := clampf(h * 0.205, size.x * 0.19, size.x * 0.27)
	# O nome da noite não fica atrás da cabeça: quando ele chega até lá, os corpos descem.
	var head := size.x * (0.30 if alone else 0.5) - (0.0 if alone else apart) - h * 0.045
	if title != "" and 20.0 * _unit + PosterLabel.span(title.to_upper(), roundi(42.0 * _unit), _title_room(), 96.0) > head:
		h = (_fold - 54.0 * _unit) / (CUT - CROWN)
		apart = clampf(h * 0.205, size.x * 0.19, size.x * 0.27)
	# Sozinho e com as marcas do lado, a luva da frente para antes da primeira letra.
	if alone and not marks.is_empty():
		h = minf(h, size.x * ((0.60 if _wide() else 0.57) - 0.30) / 0.192)
	var w := h * Figure.ASPECT
	for i in _bodies.size():
		var mid := size.x * (0.30 if alone else 0.5) + (0.0 if alone else (apart if i == 1 else -apart))
		_bodies[i].size = Vector2(w, h).round()
		_bodies[i].position = Vector2(mid - w * 0.5, _fold - h * CUT).round()
	var side := minf(size.x * 0.60, (_fold - 30.0 * _unit) / 0.915)
	for faces: Array[Portrait] in [_faces, _busts]:
		for i in faces.size():
			var mid := size.x * 0.30 if alone else size.x * 0.5 + side * (0.36 if i == 1 else -0.36)
			faces[i].size = Vector2(side, side).round()
			faces[i].position = Vector2(mid - side * 0.5, _fold - side * 0.915).round()
	_back.queue_redraw()
	_type.queue_redraw()


## A marca da competição, do tamanho do bloco, atrás dos dois: clara o bastante para dizer de quem é a noite e escura o
## bastante para os corpos saltarem.
func _draw_back() -> void:
	if look.has("ropes"):
		ropes(_back, Vector2(size.x, _fold), Color(_inks["on"], 0.24))
		return
	var tex := OrgLook.mark(look, 400, true) if not look.is_empty() else null
	if tex == null:
		return
	var full := tex.get_size()
	var k := minf(_fold * 0.74 / full.y, size.x * 0.80 / full.x)
	var s := full * k
	_back.draw_texture_rect(tex, Rect2(Vector2((size.x - s.x) * 0.5, (_fold - s.y) * 0.5 + 14.0 * _unit), s), false, Color(_inks["on"], 0.24))


func _draw_type() -> void:
	var on: Color = _inks["on"]
	var second: Color = _inks["second"]
	var u := _unit
	var wide := _wide()
	var pad := 20.0 * u
	var room := size.x - pad * 2.0
	var side := room * (0.30 if wide else 0.34)
	_line(Rect2(pad, 14.0 * u, _title_room(), 36.0 * u), title, 42.0, on, 96.0)
	_line(Rect2(size.x - pad - side, 14.0 * u, side, 19.0 * u), date, 22.0, on, 78.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(Rect2(size.x - pad - side, 35.0 * u, side, 19.0 * u), place, 22.0, on, 78.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if alone:
		_draw_alone(pad, room)
		return
	var who := [a, b]
	var y := _fold + 9.0 * u
	var h := (92.0 if wide else 70.0) * u
	var each := room * 0.452
	_name_px = roundi((116.0 if wide else 90.0) * u)
	for i in 2:
		if who[i] == null:
			continue
		var right := i == 1
		var box := Rect2(size.x - pad - each if right else pad, y, each, h) if wide else Rect2(pad, y + h * i, room, h)
		var ink := INK
		var name_: String = titles[i] if titles.size() == 2 else (who[i] as Fighter).short_name()
		if turn == i:
			var span := PosterLabel.span(name_.to_upper(), _name_px, box.size.x, 112.0)
			var tape := Rect2(box.end.x - span if right else box.position.x, box.position.y, span, box.size.y).grow_individual(11, -3.0 * u, 11, -3.0 * u)
			TapeBox.paint(_type.get_canvas_item(), tape, UIColors.L_RED, 8.0)
			ink = Color.WHITE
		_line(box, name_, _name_px / u, ink, 112.0, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
	if wide:
		_line(Rect2(size.x * 0.5 - room * 0.035, y, room * 0.07, h), "VS", 34.0, second, 90.0, HORIZONTAL_ALIGNMENT_CENTER)
	y += h if wide else h * 2.0
	# O pé: a cor do canto e o cartel de cada um nas pontas, o peso no meio.
	var line := Rect2(pad, y + 3.0 * u, room, 26.0 * u)
	var end := room * 0.30
	var dot := 15.0 * u
	# O peso fica no meio do que os dois cartéis deixam livre.
	var free := [line.position.x, line.end.x]
	for i in 2:
		if who[i] == null:
			continue
		var right := i == 1
		var low := (who[i] as Fighter).short_name() if titles.size() == 2 else (who[i] as Fighter).record_text()
		var taken := dot + 21.0 * u + PosterLabel.span(low.to_upper(), maxi(11, roundi(25.0 * u)), end, 78.0)
		free[i] += -taken if right else taken
		var c := Vector2(line.end.x - dot if right else line.position.x, line.get_center().y - dot * 0.5)
		_type.draw_rect(Rect2(c, Vector2(dot, dot)), CORNERS[i])
		_line(Rect2(line.end.x - end - dot - 7.0 * u if right else line.position.x + dot + 7.0 * u, line.position.y, end, line.size.y),
			low, 25.0, INK, 78.0, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
	_line(Rect2(free[0], line.position.y, free[1] - free[0], line.size.y), foot, 25.0, second, 78.0, HORIZONTAL_ALIGNMENT_CENTER)
	if mine in [0, 1]:
		_you(mine)


## A tira branca de esparadrapo, colada acima do nome de quem o jogador comanda.
func _you(i: int) -> void:
	var u := _unit
	var words := I18n.t(tag).to_upper()
	var px := roundi(23.0 * u)
	var font := Fonts.cut(880.0, 90.0)
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box := Rect2(0, 0, w + 22.0 * u, 31.0 * u)
	box.position = Vector2(size.x - 20.0 * u - box.size.x if i == 1 else 20.0 * u, _fold - box.size.y - 9.0 * u)
	_type.draw_set_transform(box.get_center(), deg_to_rad(-1.6 if i == 0 else 1.4))
	TapeBox.paint(_type.get_canvas_item(), Rect2(-box.size * 0.5, box.size), PAPER.lightened(0.5), 5.0)
	_type.draw_string(font, Vector2(-w * 0.5, px * PosterLabel.CAP * 0.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
	_type.draw_set_transform(Vector2.ZERO)


func _draw_alone(pad: float, room: float) -> void:
	if a == null:
		return
	var u := _unit
	var on: Color = _inks["on"]
	_line(Rect2(pad, _fold + 8.0 * u, room, 92.0 * u), a.short_name(), 116.0, INK, 118.0)
	var line := Rect2(pad, _fold + 104.0 * u, room, 28.0 * u)
	_line(line, a.record_text(), 27.0, INK, 78.0)
	_line(line, foot, 27.0, _inks["second"], 78.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if marks.is_empty():
		return
	# As marcas do atleta, na metade livre: nome, número e uma barra da própria tinta.
	var left := size.x * (0.60 if _wide() else 0.57)
	var wide := size.x - pad - left
	var step := minf((_fold - 86.0 * u) / marks.size(), 62.0 * u)
	var y := _fold - 16.0 * u - step * marks.size()
	for row: Array in marks:
		var v := clampf(float(row[1]), 0.0, 100.0)
		_line(Rect2(left, y, wide * 0.76, step * 0.52), I18n.t(String(row[0])), 23.0, on, 82.0)
		_line(Rect2(left, y, wide, step * 0.52), str(roundi(v)), 27.0, on, 88.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_type.draw_rect(Rect2(left, y + step * 0.62, wide, 7.0 * u), Color(on, 0.20))
		_type.draw_rect(Rect2(left, y + step * 0.62, wide * v * 0.01, 7.0 * u), on)
		y += step
