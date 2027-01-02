extends Control
## Uma cena da campanha, como no cinema: a imagem entre duas faixas pretas e a fala na faixa de baixo. A cena nunca grava
## o progresso. Ela só entrega a resposta depois da réplica, e fechar o jogo no meio permite rever a conversa.
const Stage := preload("res://scripts/ui/components/campaign_stage.gd")
const Story := preload("res://scripts/systems/campaign_story.gd")
## Sem 3D no aparelho, a foto que conta o lugar.
const STILLS := {"gym": "carreira", "locker": "campanha", "scale": "luta", "press": "luta", "cage": "noite", "belt": "reinado"}

signal finished(answer: String)
signal leave

var _stage: Stage
var _scene: Dictionary
var _replies: Array = []
var _line := 0
var _reply := ""
var _last := false
var _auto := false
var _clock := 0.0
var _time := 0.0
var _waiting := false
var _running := true
var _player: Fighter
var _upright := false
## A altura da fala mais comprida, réplica incluída.
var _room := 0.0
var _ticket: Control
var _lower: VBoxContainer
var _steps: Control
var _speaker: PosterLabel
var _speech: Speech
var _more: Button
var _toggle: KeyHint
var _skip: KeyHint


func setup(run: Variant, auto: bool) -> void:
	name = "CampaignFilm"
	_scene = Story.scene(run)
	_auto = auto
	_player = run.hero()
	if run.state.phase == "weigh":
		_replies = Story.replies(run)
	_upright = not UILayout.side_by_side()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	var black := ColorRect.new()
	black.color = UIColors.D_BG
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var bar := _bar()
	var band := _band()
	_label_auto()
	_dialogue()
	# A faixa já nasce com a altura da fala mais comprida: a imagem não muda de tamanho no meio da conversa.
	var frame := Control.new()
	frame.clip_contents = true
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_top = bar.custom_minimum_size.y
	frame.offset_bottom = -band.get_combined_minimum_size().y + 6.0
	add_child(frame)
	_picture(frame, run)
	_ticket = _title_ticket()
	frame.add_child(_ticket)
	add_child(band)
	add_child(bar)
	_show_line(_scene.lines[0])


func _picture(frame: Control, run: Variant) -> void:
	var place := String(_scene.place)
	if AppSettings.no_rigs:
		var photo := InkPhoto.new()
		photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.add_child(photo)
		photo.paste(MenuShots.photo(STILLS[place]), MenuShots.focus(STILLS[place]), false)
	else:
		_stage = Stage.new()
		_stage.setup(place, _player, run.rival(), int(run.state.seed))
		_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.add_child(_stage)
	# Tocar na imagem também passa a fala.
	var tap := Button.new()
	tap.name = "Picture"
	tap.theme_type_variation = "RowOverlay"
	tap.focus_mode = Control.FOCUS_NONE
	tap.accessibility_name = I18n.tc("campanha", "Avançar")
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(_next)
	frame.add_child(tap)


func _side() -> int:
	return UITokens.GUTTER if _upright else clampi(roundi(UILayout.viewport.x * 0.04), 24, 96)


func _bar() -> Control:
	var row := UIKit.hbox(6)
	row.add_child(KeyHint.make(I18n.t("Sair"), func(): leave.emit(), ["Esc"], ["leste"]))
	row.add_child(UIKit.spacer())
	_toggle = KeyHint.make("", _change_auto, ["A"], ["norte"])
	_toggle.name = "Auto"
	row.add_child(_toggle)
	_skip = KeyHint.make(I18n.t("Pular cena"), _jump, ["S"], ["start"])
	_skip.name = "Skip"
	row.add_child(_skip)
	var bar := UIKit.margin(row, _side() - 10, 0, _side() - 10, 0)
	bar.custom_minimum_size.y = 56.0 if AppSettings.only_3d() else (78.0 if _upright else 60.0)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	return bar


func _band() -> Control:
	var band := PanelContainer.new()
	band.add_theme_stylebox_override(&"panel", TornBox.make(UIColors.D_BG, _side(), 26, 24 if _upright else 20))
	band.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lower = UIKit.vbox(10)
	band.add_child(_lower)
	return band


## O nome da cena num papel colado na imagem, só na primeira fala.
func _title_ticket() -> Control:
	var title := String(_scene.title).to_upper()
	var px := 62 if _upright else (70 if AppSettings.only_3d() else 52)
	var room := UILayout.viewport.x * (0.84 if _upright else 0.5)
	var v := UIKit.vbox(0)
	v.add_child(PosterLabel.make(title, px, FightPoster.INK, 104.0))
	var low := PosterLabel.make(String(_scene.location), roundi(px * 0.44), FightPoster.INK, 92.0)
	low.air = 0.5
	v.add_child(low)
	var sheet := PaperSheet.of(v, 20)
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sheet.custom_minimum_size.x = maxf(PosterLabel.span(title, px, room, 104.0), PosterLabel.span(String(_scene.location).to_upper(), roundi(px * 0.44), room, 92.0)) + 42.0
	sheet.position = Vector2(_side() - 6, 22)
	sheet.rotation_degrees = -1.2
	return sheet


func _label_auto() -> void:
	_toggle.words = I18n.t("Automático" if _auto else "Manual")
	_toggle.accessibility_name = I18n.t("Avanço automático" if _auto else "Avanço manual")
	_toggle._fit()


func _change_auto() -> void:
	_auto = not _auto
	_clock = 0.0
	_label_auto()


func _dialogue() -> void:
	UIKit.clear(_lower)
	_steps = Control.new()
	_steps.custom_minimum_size.y = 4
	_steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steps.draw.connect(_draw_steps)
	_lower.add_child(_steps)
	_speaker = PosterLabel.make("", 32 if _upright or AppSettings.only_3d() else 27, UIColors.TEXT, 100.0)
	_speech = Speech.new()
	var act := 0.0 if _upright else 250.0
	var all: Array = _scene.lines.map(func(row: Dictionary) -> String: return row.text)
	for opt: Dictionary in _replies:
		all.append_array([opt.text, opt.reaction.text])
	_room = maxf(_room, _speech.measure(all, UILayout.viewport.x - _side() * 2.0 - act - (0.0 if _upright else 48.0)))
	_speech.custom_minimum_size.y = _room
	var said := UIKit.vbox(4)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.add_child(_speaker)
	said.add_child(_speech)
	_more = UIKit.button(I18n.tc("campanha", "Avançar"), "PrimaryButton", _next)
	_more.name = "PCDefault"
	var row: BoxContainer = UIKit.vbox(12) if _upright else UIKit.hbox(48)
	row.add_child(said)
	row.add_child(_more)
	if not _upright:
		_more.custom_minimum_size.x = act
		_more.size_flags_vertical = Control.SIZE_SHRINK_END
	_lower.add_child(row)


## Girar a tela durante a réplica pode remover os botões da pergunta no mesmo quadro, antes de o foco ser aplicado. No
## toque ninguém precisa de foco: a fita só aparece para teclado e controle.
func _focus_visible(button: Button) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree() and not UIManager.has_modal():
		button.grab_focus(not (AppSettings.only_3d() or KeyHint.with_pad()))


## Um traço por fala. No automático, o da vez enche até a próxima.
func _draw_steps() -> void:
	var n: int = _scene.lines.size()
	var wide := minf(_steps.size.x / n, 64.0)
	for i in n:
		var dash := Rect2(i * wide, 0, maxf(2.0, wide - 7.0), 4.0)
		_steps.draw_rect(dash, UIColors.TEXT if i < _line else Color(UIColors.TEXT, 0.24))
		if i == _line:
			dash.size.x *= clampf(_clock / maxf(0.1, _time), 0.0, 1.0) if _auto else 1.0
			_steps.draw_rect(dash, UIColors.TEXT)


func _show_line(line: Dictionary) -> void:
	_clock = 0.0
	_time = clampf(1.45 + String(line.text).length() / 16.0, 2.8, 9.0)
	_speaker.text = String(line.name)
	_speech.say(line.text)
	_last = _line == _scene.lines.size() - 1
	_more.text = I18n.tc("campanha", ("Responder" if not _replies.is_empty() else "Continuar") if _last else "Avançar").to_upper()
	_more.accessibility_name = _more.text
	_steps.queue_redraw()
	if _stage != null:
		_stage.shot(_line, line.speaker)
	var opening := _line == 0 and _reply == ""
	if not AppSettings.reduce_motion and is_inside_tree():
		_speech.modulate.a = 0.0
		_speech.create_tween().tween_property(_speech, "modulate:a", 1.0, 0.14)
		if _ticket.visible and not opening:
			var away := _ticket.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
			away.tween_property(_ticket, "position:x", -_ticket.size.x - 40.0, 0.22)
			away.tween_callback(_ticket.hide)
	else:
		_ticket.visible = opening


func _process(dt: float) -> void:
	if not _running or not _auto or _waiting or UIManager.has_modal() or not is_visible_in_tree():
		return
	_clock += minf(dt, 0.125)
	_steps.queue_redraw()
	if _clock >= _time:
		_next()


func _next() -> void:
	if _waiting or not _running or not is_inside_tree():
		return
	if _last:
		_jump()
		return
	_line += 1
	_show_line(_scene.lines[_line])


func _jump() -> void:
	if _waiting or not _running or not is_inside_tree():
		return
	if not _replies.is_empty():
		_choices()
		return
	_running = false
	finished.emit(_reply)


func _choices() -> void:
	_waiting = true
	_skip.visible = false
	_toggle.visible = false
	_ticket.hide()
	UIKit.clear(_lower)
	var row: BoxContainer = UIKit.vbox(0) if _upright else UIKit.hbox(56)
	_lower.add_child(row)
	for opt: Dictionary in _replies:
		var hot: bool = opt.id == "heat"
		var b := AnswerRow.make(I18n.t("Provocar") if hot else I18n.t("Respeitar"), opt.text, _answer.bind(opt),
			[["Público", true], ["Rivalidade", true]] if hot else [["Descanso", true]])
		b.name = "Heat" if hot else "Respect"
		row.add_child(b)
		if row.get_child_count() == 1:
			_focus_visible.call_deferred(b)


func _answer(opt: Dictionary) -> void:
	if not _waiting:
		return
	_waiting = false
	_reply = opt.id
	_replies = []
	_skip.visible = true
	_toggle.visible = true
	_scene.lines = [{"speaker": "player", "name": _player.display_name(), "text": opt.text}, opt.reaction]
	_line = 0
	_dialogue()
	_show_line(_scene.lines.front())
	_focus_visible.call_deferred(_more)


func _unhandled_input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or UIManager.has_modal() or not _running or _waiting:
		return
	var code := 0
	if ev is InputEventKey and ev.pressed and not ev.echo:
		code = {KEY_S: 1, KEY_A: 2}.get(ev.keycode, 0)
	elif ev is InputEventJoypadButton and ev.pressed:
		code = {JOY_BUTTON_START: 1, JOY_BUTTON_Y: 2}.get(ev.button_index, 0)
	if code == 0:
		return
	get_viewport().set_input_as_handled()
	if code == 1:
		_jump()
	else:
		_change_auto()


## A fala, na altura da mais comprida da cena.
class Speech extends Control:
	var _text := TextParagraph.new()
	var _words := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text.line_spacing = 4.0
		resized.connect(func():
			_text.width = size.x
			queue_redraw())

	func _px() -> int:
		return 29 if AppSettings.only_3d() else (30 if not UILayout.side_by_side() else 25)

	func measure(all: Array, width: float) -> float:
		var tall := 0.0
		for words: String in all:
			_load(words)
			_text.width = width
			tall = maxf(tall, _text.get_size().y)
		return ceilf(tall) + 2.0

	func _load(words: String) -> void:
		_words = words
		_text.clear()
		_text.add_string(words, Fonts.cut(540.0, 97.0), _px())

	func say(words: String) -> void:
		_load(words)
		_text.width = size.x if size.x > 40.0 else 400.0
		accessibility_name = words
		queue_redraw()

	func _draw() -> void:
		_text.draw(get_canvas_item(), Vector2.ZERO, UIColors.TEXT)
