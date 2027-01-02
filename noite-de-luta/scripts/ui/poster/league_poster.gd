class_name LeaguePoster
extends Control
## A capa de uma liga, como a de uma revista de luta: a marca dela no alto, o rosto de quem está em alta por cima da
## marca e, no papel, o nome dele, a liga e a data da próxima noite. Sem ninguém para pôr na capa, a marca fica sozinha.

var look := {}
## O nome grande do papel.
var headline := ""
## O pé: a liga de um lado, a próxima noite do outro.
var foot := ["", ""]
## Tem gente da casa nesta liga: a tira de fita embaixo do nome.
var mine := false

var _face: Portrait
var _mark: Texture2D
var _sheet: Control
var _back: Control
var _type: Control
var _wear: ColorRect
var _inks := {}
var _fold := 0.0
var _unit := 1.0


static func make(w: GameWorld, house_look: Dictionary, star: Fighter, name_: String, when := "") -> LeaguePoster:
	var p := LeaguePoster.new()
	p.look = house_look
	p.foot = [name_, when] if star != null else [when, ""]
	p.headline = star.short_name() if star != null else name_
	p._make(w, star)
	return p


func open(go: Callable, named: String) -> LeaguePoster:
	var tap := Button.new()
	tap.name = "Tap"
	tap.theme_type_variation = "CoverOverlay"
	tap.accessibility_name = named
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func():
		Sfx.click()
		go.call())
	add_child(tap)
	return self


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(_place)
	ready.connect(_place)


func _make(w: GameWorld, star: Fighter) -> void:
	_inks = FightPoster.inks(look)
	_mark = OrgLook.mark(look, 256, true)
	material = _paper()
	_back = _layer(Control.new())
	_back.draw.connect(_draw_back)
	if star != null:
		_face = Portrait.new()
		_face.cutout = true
		_face.inked = true
		_face.zoom = 1.06
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.setup(Portraits.spec_of(w, star), 200)
		_face.custom_minimum_size = Vector2.ZERO
		add_child(_face)
	_sheet = _layer(Control.new(), false)
	_sheet.material = _paper()
	_sheet.draw.connect(func(): _sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), Color.WHITE))
	_type = _layer(Control.new())
	_type.draw.connect(_draw_type)
	_wear = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = FightPoster.WORN
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"amount", 0.34)
	m.set_shader_parameter(&"inner", Vector4(0, 3, 0, 4))
	_wear.material = m
	_layer(_wear)
	_place()


func _layer(c: Control, full := true) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if full:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c


func _paper() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FightPoster.SHEET
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"block", _inks["block"])
	m.set_shader_parameter(&"torn", Vector4(0, 3, 0, 4))
	return m


## Onde a marca é impressa: no alto com alguém na capa, no meio da tinta sem ninguém.
func _mark_box() -> Rect2:
	if _mark == null:
		return Rect2()
	var full := _mark.get_size()
	var alone := _face == null
	var k := minf(size.x * (0.72 if alone else 0.80) / full.x, _fold * (0.50 if alone else 0.34) / full.y)
	var s := full * k
	return Rect2(Vector2((size.x - s.x) * 0.5, (_fold - s.y) * 0.5 if alone else 20.0 * _unit), s)


func _place() -> void:
	if _type == null or size.x < 8.0 or size.y < 8.0:
		return
	_unit = size.x / 400.0
	_fold = roundf(size.y - 132.0 * _unit)
	if _face != null:
		# A cabeça passa um pouco por cima da marca, como numa capa.
		var top := _mark_box()
		var side := minf(size.x * 0.96, (_fold - top.position.y - top.size.y * 0.84) / 0.90)
		_face.size = Vector2(side, side).round()
		_face.position = Vector2((size.x - side) * 0.5, _fold - side * 0.915).round()
	_sheet.position = Vector2(0, _fold)
	_sheet.size = Vector2(size.x, size.y - _fold)
	for one: Array in [[self, Vector2.ZERO], [_sheet, _sheet.position]]:
		var mat := (one[0] as Control).material as ShaderMaterial
		mat.set_shader_parameter(&"extent", size)
		mat.set_shader_parameter(&"origin", one[1])
		mat.set_shader_parameter(&"fold", _fold)
	var worn := _wear.material as ShaderMaterial
	worn.set_shader_parameter(&"extent", size)
	worn.set_shader_parameter(&"fold", _fold)
	queue_redraw()
	_back.queue_redraw()
	_type.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _draw_back() -> void:
	if _mark != null:
		_back.draw_texture_rect(_mark, _mark_box(), false, _inks["on"])


func _draw_type() -> void:
	var u := _unit
	var pad := 20.0 * u
	var room := size.x - pad * 2.0
	var y := _fold + 10.0 * u
	var accent := PaperStrip._accented(headline)
	var wide := _line(Rect2(pad, y + (6.0 * u if accent else 0.0), room, 66.0 * u), headline, 74.0 if accent else 84.0, FightPoster.INK, 116.0)
	if mine:
		TapeBox.paint(_type.get_canvas_item(), Rect2(pad, y + 69.0 * u, wide, maxf(5.0, 8.0 * u)), UIColors.L_RED, 3.0, 0.0, 0.0, false)
	y += 80.0 * u
	var when := 0.0
	if foot[1] != "":
		when = _line(Rect2(pad + room * 0.5, y, room * 0.5, 28.0 * u), foot[1], 31.0, _inks["second"], 76.0, HORIZONTAL_ALIGNMENT_RIGHT) + 14.0 * u
	_line(Rect2(pad, y, room - when, 28.0 * u), foot[0], 31.0, FightPoster.INK, 80.0)


func _line(box: Rect2, words: String, height: float, tint: Color, widest: float, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	return PosterLabel.print_line(_type, box, words.to_upper(), maxi(11, roundi(height * _unit)), tint, widest, side) if words != "" else 0.0
