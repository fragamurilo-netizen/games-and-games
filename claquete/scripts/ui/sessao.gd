class_name Sessao
extends ColorRect
## A abertura do estúdio em tela cheia, com som, por cima de tudo. Some sozinha no fim ou ao primeiro toque.

var _saindo := false


static func nova(marca: Dictionary) -> Sessao:
	var s := Sessao.new()
	s.color = Color.BLACK
	s.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var a := Abertura.nova(marca)
	a.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	a.acabou.connect(s.sai)
	s.add_child(a)
	var l := Ui.fixa(Ui.rot("Toque para pular" if Ui.cel else "Qualquer tecla pula", 14), Color(1, 1, 1, 0.45))
	l.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 24)
	l.grow_horizontal = GROW_DIRECTION_BEGIN
	l.grow_vertical = GROW_DIRECTION_BEGIN
	s.add_child(l)
	return s


func sai() -> void:
	if _saindo: return
	_saindo = true
	mouse_filter = MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.5)
	t.tween_callback(queue_free)


func _input(e: InputEvent) -> void:
	if (e is InputEventKey or e is InputEventMouseButton) and e.is_pressed():
		if not _saindo: get_viewport().set_input_as_handled()
		sai()
