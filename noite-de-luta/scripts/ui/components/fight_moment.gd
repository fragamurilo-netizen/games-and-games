extends Control
## Folha do momento decisivo (4.23): a luta para, a imagem parada continua à vista em cima e quem
## joga escolhe. Em pé as escolhas ficam uma embaixo da outra; deitado, lado a lado no rodapé.
## A tela dona recebe `chosen` com a escolha, ou com {} quando a pessoa deixa correr.

signal chosen(pick: Dictionary)

const PC := preload("res://scripts/ui/pc_controls.gd")

const ACCENT_H := 4

var picks: Array = []
var _panel: PanelContainer
var _wide := false
var _buttons: Array[Button] = []
var _done := false


## `leave`: texto de quem não quer decidir ("" quando as opções já dizem tudo). `wide` 1 força as opções
## lado a lado: no boxe em tela cheia a imagem deita mesmo com o celular em pé.
func setup(moment: Dictionary, when: String, leave: String, accent: Color, wide := -1) -> void:
	picks = moment.picks
	_wide = UILayout.is_landscape() if wide < 0 else wide == 1
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#101217")
	sb.border_color = accent
	sb.border_width_top = ACCENT_H
	sb.content_margin_left = UITokens.GUTTER_DENSE
	sb.content_margin_right = UITokens.GUTTER_DENSE
	sb.content_margin_top = UITokens.S2
	sb.content_margin_bottom = UITokens.S2
	_panel.add_theme_stylebox_override(&"panel", sb)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_panel)
	var v := UIKit.vbox(UITokens.S2)
	_panel.add_child(v)
	var head := UIKit.hbox(UITokens.S2)
	var title := UIKit.label(String(moment.title), "H2", not _wide)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var clock := UIKit.label(when, "Meta")
	clock.add_theme_font_override(&"font", DataTable.tabular_font())
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(clock)
	if _wide and leave != "":
		head.add_child(UIKit.button(leave, "GhostButton", _choose.bind({})))
	v.add_child(head)
	var list: BoxContainer = UIKit.hbox(UITokens.S1) if _wide else UIKit.vbox(UITokens.S1)
	v.add_child(list)
	for p: Dictionary in picks:
		list.add_child(_row(p))
	if not _wide and leave != "":
		v.add_child(UIKit.button(leave, "GhostButton", _choose.bind({})))


func _ready() -> void:
	var edge: Rect2 = Rect2()
	if is_instance_valid(UIManager.main) and UIManager.main.has_method(&"safe_margins") and get_parent() is Control:
		edge = UIManager.main.safe_margins()
	# A tela cheia passa por baixo da barra de gestos; os botões ficam acima dela.
	if get_global_rect().end.y > get_viewport_rect().size.y - edge.size.y + 1.0:
		_panel.offset_bottom = -edge.size.y
	# No toque, uma opção já marcada parece a resposta certa. O foco é para teclado e controle.
	if not _buttons.is_empty() and (PC.enabled() or not Input.get_connected_joypads().is_empty()):
		_buttons[0].grab_focus.call_deferred()
	if Anim.on():
		_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_panel, "modulate:a", 1.0, 0.14)


func _row(p: Dictionary) -> Control:
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UIKit.fit_font(UIKit.label(String(p.text), "H3"), 18))
	var note := UIKit.label(String(p.note), "Meta", true)
	note.max_lines_visible = 2
	v.add_child(note)
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(v)
	if not _wide:
		h.add_child(UIKit.icon_rect("forward", 20, UIColors.DIM))
	var row := UIKit.tap_row(h, _choose.bind(p))
	row.custom_minimum_size.y = UITokens.H_ROW
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.set_meta(&"pick", String(p.key))
	var tap := row.find_child("Tap", true, false) as Button
	tap.accessibility_name = String(p.text)
	tap.accessibility_description = String(p.note)
	_buttons.append(tap)
	return row


func _choose(p: Dictionary) -> void:
	if _done:
		return
	_done = true
	chosen.emit(p)


## Teclas 1, 2 e 3 no computador; Esc e o voltar do Android deixam correr.
func pick_index(i: int) -> void:
	if i >= 0 and i < picks.size():
		_choose(picks[i])


func leave() -> void:
	_choose({})


## Altura que a folha ocupa, para a imagem parada caber acima dela.
func cover() -> float:
	return _panel.get_combined_minimum_size().y
