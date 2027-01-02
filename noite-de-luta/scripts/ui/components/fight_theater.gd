extends Control
## Camada da luta em tela cheia. A imagem ocupa tudo e os comandos só aparecem quando a pessoa
## toca (ou mexe o mouse) e somem sozinhos. O avesso disso é `cue`: o que não pode esperar um
## toque (a janela que o córner viu, a toalha, o próximo round) fica sempre à vista.
## A tela dona liga `action` e trata cada comando. Aqui não há estado da luta.

signal action(command: String)

const HOLD_S := 3.2
const FADE_S := 0.18

## Lugar dos gritos do corner, junto dos comandos.
var extra: HBoxContainer
var cue: HBoxContainer
## Recado que fica à vista mesmo com a bandeja escondida (o que o atleta fez com o grito).
var note: HBoxContainer
## Fila no pé da tela para quem dirige o córner com o aparelho em pé: ali sobra altura embaixo da luta.
var calls: HBoxContainer

var _panel: Control
var _row: HBoxContainer
var _pad: MarginContainer
var _gap: Control
var _buttons := {}
var _left := HOLD_S
var _pinned := false


## Em aparelho de mão a luta deita. O sensor continua valendo entre os dois lados deitados.
static func lie_down(on: bool) -> void:
	if not OS.has_feature("mobile"):
		return
	var want := DisplayServer.SCREEN_SENSOR_LANDSCAPE if on else DisplayServer.SCREEN_SENSOR
	if DisplayServer.screen_get_orientation() != want:
		DisplayServer.screen_set_orientation(want)


## Bordas que o sistema reserva (recorte da câmera, barra de gestos). A imagem passa por baixo
## delas; placar e botões não.
static func insets() -> Rect2:
	var main: Node = UIManager.main
	return main.safe_margins() if is_instance_valid(main) and main.has_method(&"safe_margins") else Rect2()


## Estica `body` por baixo das bordas do sistema (`on`) ou devolve à área segura.
static func spread(body: Control, on: bool) -> Rect2:
	var edge := insets() if on else Rect2()
	body.offset_left = -edge.position.x
	body.offset_top = -edge.position.y
	body.offset_right = edge.size.x
	body.offset_bottom = edge.size.y
	var main: Node = UIManager.main
	if is_instance_valid(main) and &"screen_host" in main:
		main.screen_host.clip_contents = not on
	return edge


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pad = MarginContainer.new()
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A camada já nasce dentro da área segura: só uma folga até a borda.
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_pad.add_theme_constant_override(side, UITokens.S2)
	add_child(_pad)
	var col := UIKit.vbox(UITokens.S2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_END
	_pad.add_child(col)
	note = UIKit.hbox(0)
	note.size_flags_horizontal = Control.SIZE_SHRINK_END
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(note)
	cue = UIKit.hbox(UITokens.S2)
	cue.size_flags_horizontal = Control.SIZE_SHRINK_END
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(cue)
	var tray := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.84)
	sb.set_content_margin_all(UITokens.S2)
	tray.add_theme_stylebox_override(&"panel", sb)
	col.add_child(tray)
	tray.size_flags_horizontal = Control.SIZE_SHRINK_END
	_panel = tray
	var v := UIKit.vbox(UITokens.S2)
	tray.add_child(v)
	extra = UIKit.hbox(UITokens.S1)
	extra.visible = false
	v.add_child(extra)
	_row = UIKit.hbox(UITokens.S1)
	v.add_child(_row)
	_gap = Control.new()
	_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap.visible = false
	col.add_child(_gap)
	calls = UIKit.hbox(0)
	calls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calls.visible = false
	col.add_child(calls)


## Altura livre entre os comandos e o pé da tela: ali fica o placar da transmissão.
func clear_foot(px: float) -> void:
	_gap.visible = px > 0.0
	_gap.custom_minimum_size.y = maxf(0.0, px - 2.0 * UITokens.S2)


## Quanto a fila do córner ocupa no pé da tela.
func calls_height() -> float:
	return calls.get_combined_minimum_size().y + UITokens.S2 if calls.visible else 0.0


## `items`: [comando, ícone ou "", texto]. Sem texto o botão é só o ícone.
func set_buttons(items: Array, wide: bool = false) -> void:
	UIKit.clear(_row)
	_buttons.clear()
	for it: Array in items:
		var key := String(it[0])
		var fire := func(): press(key)
		var b: Button
		if String(it[2]) == "":
			b = UIKit.icon_button(String(it[1]), fire, String(it[3]) if it.size() > 3 else "")
		else:
			b = UIKit.button(String(it[2]), "GhostButton", fire, String(it[1]))
			# Em pé a bandeja divide a largura; deitado (ou girada, no boxe) sobra espaço.
			var room := maxf(UILayout.viewport.x, UILayout.viewport.y) if wide else UILayout.viewport.x
			UIKit.shrink_button(b)
			b.add_theme_constant_override(&"h_separation", 0)
			b.custom_minimum_size.x = minf(140.0, (room - 72.0) / items.size())
		_buttons[key] = b
		_row.add_child(b)


## Recado na tela cheia: numa tira escura, porque passa por cima da imagem.
func show_note(content: Control) -> void:
	UIKit.clear(note)
	var strip := PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.84)
	sb.content_margin_left = UITokens.S2
	sb.content_margin_right = UITokens.S2
	strip.add_theme_stylebox_override(&"panel", sb)
	strip.custom_minimum_size.x = minf(520.0, UILayout.viewport.x - 2.0 * UITokens.S2)
	strip.add_child(content)
	note.add_child(strip)


func button(key: String) -> Button:
	return _buttons.get(key)


func press(key: String) -> void:
	wake()
	action.emit(key)


## Com a luta parada os comandos ficam na tela. Soltar o que já estava solto não acende a bandeja: a troca de
## momento (sino, intervalo, reprise) não põe botão por cima da imagem.
func pin(on: bool) -> void:
	if on or _pinned:
		wake()
	_pinned = on


func wake() -> void:
	_left = HOLD_S
	_panel.visible = true


func rest() -> void:
	_left = 0.0
	_panel.visible = false


func awake() -> bool:
	return _panel.visible


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not DisplayServer.is_touchscreen_available():
			wake()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if awake() and not _pinned:
			rest()
		else:
			wake()


func _process(delta: float) -> void:
	if _pinned or not _panel.visible:
		_panel.modulate.a = 1.0
		return
	# O mouse parado em cima de um botão segura a bandeja.
	if not DisplayServer.is_touchscreen_available() and _panel.get_global_rect().has_point(get_global_mouse_position()):
		_left = maxf(_left, 0.6)
	_left -= delta
	_panel.modulate.a = clampf(_left / FADE_S, 0.0, 1.0)
	if _left <= 0.0:
		rest()
