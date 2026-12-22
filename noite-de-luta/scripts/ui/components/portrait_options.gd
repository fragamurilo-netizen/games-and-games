extends VBoxContainer
## As duas imagens de cada par usam o mesmo atleta, montado fora da carreira.
## Nenhum acesso à rede, ao gerador do save ou ao álbum pessoal no comparativo.
var _pair: Array[Fighter] = []
var _samples: HBoxContainer
var _sampled := false
var _buttons: Array[Node]


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	_samples = UIKit.hbox(6)
	add_child(_samples)
	var selector := UIKit.segment([["realista", "Realista"], ["2d", "2D"]], AppSettings.portrait_style, _change)
	_buttons = selector.find_children("*", "Button", true, false)
	add_child(selector)
	add_child(UIKit.label(I18n.t("As fotos salvas aparecem no estilo realista."), "Meta", true))
	visibility_changed.connect(_show_samples)


func _ready() -> void:
	_show_samples.call_deferred()


func _show_samples() -> void:
	if _sampled or not is_visible_in_tree():
		return
	_sampled = true
	var px := 176 if UILayout.viewport.x >= 1230 else 116
	for i in 2:
		var f := Fighter.new()
		f.first = "CagePulse"
		f.last = str(i)
		f.sex = "m" if i == 0 else "f"
		f.division = "M84" if i == 0 else "F57"
		f.face_seed = 208145 if i == 0 else 628401
		f.eth = 3 if i == 0 else 1
		f.look = {"fem":i, "body_kg":85.0 if i == 0 else 58.0}
		_pair.append(f)
	for style: String in ["realista", "2d"]:
		var faces := UIKit.hbox(0)
		faces.alignment = BoxContainer.ALIGNMENT_CENTER
		for f: Fighter in _pair:
			var portrait := Portrait.new()
			portrait.cutout = true
			portrait.setup(Portraits.spec_of(null, f, style), px)
			faces.add_child(portrait)
		var choice: Button = _buttons[_samples.get_child_count()]
		var plate := UIKit.tap_row(faces, _pick.bind(choice, style))
		var tap := plate.find_child("Tap", true, false) as Button
		# No teclado basta percorrer as duas opções já rotuladas.
		tap.focus_mode = Control.FOCUS_NONE
		tap.accessibility_name = I18n.t("Selecionar retrato") + " " + choice.text
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var frame := StyleBoxFlat.new()
		frame.bg_color = UIColors.INK
		frame.content_margin_top = 10
		plate.add_theme_stylebox_override(&"panel",frame)
		_samples.add_child(plate)


func _pick(button: Button, mode: String) -> void:
	button.button_pressed = true
	_change(mode)


func _change(mode: String) -> void:
	if AppSettings.portrait_style == mode:
		return
	AppSettings.portrait_style = mode
	AppSettings.save_settings()
	# Telas guardadas recriam os retratos na próxima exibição.
	GameManager.rev += 1
