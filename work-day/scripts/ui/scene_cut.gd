class_name SceneCut
extends CanvasLayer
## Corte de cena: a tela escurece, mostra uma frase e volta. Com a censura ligada no menu
## (Campanha.settings.censura_mosaico), cobre a tela com mosaico antes de escurecer. Nada é
## mostrado: momentos íntimos e o banho acontecem fora de quadro.

signal finished

const MOSAIC := preload("res://assets/shaders/mosaico.gdshader")

var _mosaic: ColorRect
var _black: ColorRect
var _text: Label
var busy := false


func _ready() -> void:
	layer = 30
	_mosaic = ColorRect.new()
	_mosaic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mosaic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = MOSAIC
	_mosaic.material = m
	_mosaic.visible = false
	add_child(_mosaic)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_text = Label.new()
	_text.set_anchors_preset(Control.PRESET_CENTER)
	_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_text.grow_vertical = Control.GROW_DIRECTION_BOTH
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 28)
	_text.modulate = Color(1, 1, 1, 0)
	add_child(_text)


func play(text: String, censor: bool, hold := 1.6) -> void:
	if busy:
		return
	busy = true
	_black.mouse_filter = Control.MOUSE_FILTER_STOP
	_text.text = text
	_mosaic.visible = censor and Campanha.censor_on()
	var t := create_tween()
	t.tween_property(_black, "color:a", 1.0, 0.7 if not _mosaic.visible else 1.1)
	t.tween_property(_text, "modulate:a", 1.0, 0.3)
	t.tween_interval(hold)
	t.tween_callback(func() -> void: _mosaic.visible = false)
	t.tween_property(_text, "modulate:a", 0.0, 0.3)
	t.tween_property(_black, "color:a", 0.0, 0.6)
	t.tween_callback(func() -> void:
		busy = false
		_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
		finished.emit())
