class_name LeagueMast
extends Control
## O cabeçalho da página de uma liga: uma faixa na tinta da casa com a marca no meio. As pontas passam para a liga
## vizinha, como as setas de um ajuste, e a marca abre a lista inteira.

var look := {}
var _inks := {}
var _mark: Texture2D
var _back: Control


## `sides` = [[nome da vizinha, ação], [nome da vizinha, ação]]; nome vazio trava a ponta. `names` escreve as vizinhas.
static func make(house_look: Dictionary, sides: Array, pick: Callable) -> LeagueMast:
	var m := LeagueMast.new()
	m.look = house_look
	m._make(sides, pick)
	return m


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = tall()


static func tall() -> float:
	return 76.0 if AppSettings.only_3d() or UILayout.is_short() else 104.0


## Deitado e no computador, o que sobra de altura abaixo da faixa e das abas.
static func free_height() -> float:
	return HubKit.free_height(true) - tall() - UITokens.S3


func _make(sides: Array, pick: Callable) -> void:
	_inks = FightPoster.inks(look)
	_mark = OrgLook.mark(look, 256, true)
	accessibility_name = String(look.get("name", ""))
	var paper := ShaderMaterial.new()
	paper.shader = FightPoster.SHEET
	paper.set_shader_parameter(&"paper", _inks["block"])
	paper.set_shader_parameter(&"block", _inks["block"])
	paper.set_shader_parameter(&"torn", Vector4(0, 5, 0, 6))
	material = paper
	resized.connect(func():
		paper.set_shader_parameter(&"extent", size)
		queue_redraw())
	_back = Control.new()
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.draw.connect(_print)
	add_child(_back)
	var wear := ColorRect.new()
	wear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wear.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = FightPoster.WORN
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"amount", 0.34)
	m.set_shader_parameter(&"inner", Vector4(0, 5, 0, 6))
	wear.material = m
	wear.resized.connect(func(): m.set_shader_parameter(&"extent", wear.size))
	add_child(wear)
	var row := UIKit.hbox(0)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(row)
	row.add_child(End.new().of(sides[0], -1, _inks["on"]))
	var mid := Button.new()
	mid.name = "OrgPicker"
	mid.theme_type_variation = "CoverOverlay"
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_stretch_ratio = 1.5
	mid.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mid.accessibility_name = "%s. %s" % [String(look.get("name", "")), I18n.t("Trocar de liga")]
	mid.pressed.connect(func():
		Sfx.click()
		pick.call())
	row.add_child(mid)
	row.add_child(End.new().of(sides[1], 1, _inks["on"]))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _print() -> void:
	if _mark == null or size.x < 40.0:
		return
	var full := _mark.get_size()
	var k := minf((size.y - 26.0) / full.y, size.x * 0.44 / full.x)
	var s := full * k
	_back.draw_texture_rect(_mark, Rect2(((size - s) * 0.5).round(), s), false, _inks["on"])


## Uma ponta da faixa: a seta e, com a tela larga, o nome da liga vizinha.
class End extends TapedButton:
	var words := ""
	var _dir := 1
	var _ink := Color.WHITE

	func of(side: Array, dir: int, ink: Color) -> End:
		words = String(side[0])
		_dir = dir
		_ink = ink
		name = "OrgPrev" if dir < 0 else "OrgNext"
		disabled = words == ""
		accessibility_name = "%s: %s" % [I18n.t("Liga anterior") if dir < 0 else I18n.t("Próxima liga"), words]
		custom_minimum_size.x = 76
		if disabled:
			focus_mode = Control.FOCUS_NONE
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			var go: Callable = side[1]
			pressed.connect(func():
				Sfx.click()
				go.call())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		return self

	func _draw() -> void:
		if disabled or size.x < 20.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			var tape := UIColors.L_RED if on else Color(_ink, 0.16)
			TapeBox.paint(get_canvas_item(), Rect2(Vector2(4, 10), size - Vector2(8, 21)), tape, 6.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		var ink := Color.WHITE if on else _ink
		var mid := size.y * 0.5
		var at := 26.0 if _dir < 0 else size.x - 26.0
		var s := 9.0
		draw_colored_polygon(PackedVector2Array([Vector2(at + _dir * s, mid), Vector2(at - _dir * s * 0.7, mid - s), Vector2(at - _dir * s * 0.7, mid + s)]), ink)
		if size.x < 200.0:
			return
		var room := Rect2(50.0, 0.0, size.x - 74.0, size.y) if _dir < 0 else Rect2(24.0, 0.0, size.x - 74.0, size.y)
		PosterLabel.print_line(self, room, words.to_upper(), 24, Color(ink, 1.0 if on else 0.82), 88.0, HORIZONTAL_ALIGNMENT_LEFT if _dir < 0 else HORIZONTAL_ALIGNMENT_RIGHT)
