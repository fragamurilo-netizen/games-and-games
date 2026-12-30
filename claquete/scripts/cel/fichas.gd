class_name Fichas
extends ScrollContainer
## As abas de um lugar no celular: uma fileira que corre para o lado, com a aberta sempre à vista.

var _linha: BoxContainer
var _aberta: Button


static func nova(itens: Array, atual: Variant, acao: Callable) -> Fichas:
	var f := Fichas.new()
	f.horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
	f.vertical_scroll_mode = SCROLL_MODE_DISABLED
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	f.set_meta("cel_rola", true)
	f._linha = BoxContainer.new()
	f._linha.add_theme_constant_override("separation", 6)
	for x in itens:
		var sim: bool = x[0] == atual
		var b := Button.new()
		b.text = x[1]
		b.pressed.connect(func(): Sons.toque("passa"); acao.call(x[0]))
		b.set_meta("valor", x[0])
		b.add_theme_font_size_override("font_size", 15)
		for e in ["normal", "hover", "pressed"]:
			var s := StyleBoxFlat.new()
			s.set_corner_radius_all(19)
			s.bg_color = Ui.destaque if sim else (Color(Ui.BARRA, 0.88) if e != "pressed" else Ui.SOBRE)
			s.content_margin_left = 15; s.content_margin_right = 15
			s.content_margin_top = 9; s.content_margin_bottom = 9
			if not sim:
				s.set_border_width_all(1)
				s.border_color = Ui.LINHA
			b.add_theme_stylebox_override(e, s)
		var c: Color = Ui.ESCURO if Ui.contraste(Ui.ESCURO, Ui.destaque) > 4.2 else Color.WHITE
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, c if sim else Ui.TINTA)
		if sim: f._aberta = b
		f._linha.add_child(b)
	f.add_child(Ui.margem(f._linha, Cel.MARGEM, 0, Cel.MARGEM, 0))
	return f


func _ready() -> void:
	if _aberta == null: return
	await get_tree().process_frame
	if not is_instance_valid(_aberta) or not is_inside_tree(): return
	scroll_horizontal = int(_aberta.position.x - (size.x - _aberta.size.x) * 0.5)
