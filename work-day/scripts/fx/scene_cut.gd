class_name SceneCut
extends CanvasLayer
## Corte de cena: escurece a tela, mostra uma linha curta ("Mais tarde...") e volta. Serve para os
## momentos íntimos (o casal some atrás da porta; nada é mostrado) e para pular tempo.
##   var cut := SceneCut.play(self, "Mais tarde...")
##   await cut.dark          # tela preta: hora de mover gente, trocar pose, avançar relógio
##   await cut.finished
## Usa tempo real (não para com o jogo pausado nem acelera com a velocidade).

signal dark
signal finished

var text := ""
var fade_in := 0.6
var hold := 1.4
var fade_out := 0.8
var _rect: ColorRect
var _label: Label


static func play(parent: Node, line := "", hold_s := 1.4) -> SceneCut:
	var c := SceneCut.new()
	c.text = line
	c.hold = hold_s
	parent.add_child(c)
	return c


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP   # nada de clique no meio do corte
	add_child(_rect)
	_label = Label.new()
	_label.text = text
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 30)
	_label.add_theme_color_override("font_color", Color(0.92, 0.9, 0.86))
	_label.modulate.a = 0.0
	add_child(_label)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_rect, "color:a", 1.0, fade_in).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: dark.emit())
	if text != "":
		tw.tween_property(_label, "modulate:a", 1.0, 0.3)
		tw.tween_interval(maxf(hold - 0.6, 0.1))
		tw.tween_property(_label, "modulate:a", 0.0, 0.3)
	else:
		tw.tween_interval(hold)
	tw.tween_property(_rect, "color:a", 0.0, fade_out).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		finished.emit()
		queue_free())
