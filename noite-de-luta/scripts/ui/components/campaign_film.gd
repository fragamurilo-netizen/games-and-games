extends Control
## A direção de cena nunca grava o progresso. Só entrega a resposta
## depois da réplica. Fechar o jogo no meio permite rever a conversa.
const K := preload("res://scripts/ui/components/campaign_kit.gd")
const Stage := preload("res://scripts/ui/components/campaign_stage.gd")
const Story := preload("res://scripts/systems/campaign_story.gd")

signal finished(answer: String)
signal leave

var _stage: Stage
var _scene: Dictionary
var _replies: Array
var _line := 0
var _reply := ""
var _last := false
var _auto := false
var _clock := .0
var _time := .0
var _waiting := false
var _lower: VBoxContainer
var _toggle: Button
var _skip: Button
var _player: Fighter
var _narrow := false
var _low := false
var _run
var _progress: Control
var _running := true
var _speaker: Label
var _sub: Label
var _more: Button


func setup(run, auto: bool) -> void:
	_run = run
	_scene = Story.scene(run)
	_auto = auto
	_player = run.hero()
	if run.state.phase == "weigh":
		_replies = Story.replies(run)
	_narrow = UILayout.viewport.x < 900
	_low = UILayout.viewport.y < 700
	name = "CampaignFilm"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	var place := String(_scene.place)
	var rival: Fighter = run.rival()
	if AppSettings.no_rigs:
		# O perfil sem modelos conserva todas as falas e todas as escolhas.
		var picture := TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.texture = load("res://assets/ui/menu/%s.png" % ("arena" if place in ["cage","belt"] else ("encarada" if place in ["scale","press"] else "academia")))
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(picture)
	else:
		_stage = Stage.new()
		_stage.setup(place, _player, rival, int(run.state.seed))
		_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_stage)
	K.shade(self, true, 0., .26, .87)
	K.shade(self, false, .53, .94, .99)
	var bottom := K.Kit.strip(K.INK)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom.anchor_top = .94
	add_child(bottom)
	var sheet := UIKit.vbox(0)
	var px := 26 if _narrow else clampi(int(UILayout.viewport.x*.052), 32, 130)
	var inset := UIKit.margin(sheet, px, 16 if _low else 26, px, 16 if _low else 32)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inset)
	var bar := UIKit.hbox(9)
	var info := UIKit.vbox(1)
	info.size_flags_horizontal = K.WIDE
	info.add_child(K.tag(_scene.location, 16 if _low else 18))
	if not _narrow:
		info.add_child(K.title(_scene.title, 29))
	bar.add_child(info)
	_toggle = K.slim("", _change_auto)
	_toggle.name = "Auto"
	bar.add_child(_toggle)
	_skip = K.slim(I18n.t("Pular cena"), _jump)
	_skip.name = "Skip"
	bar.add_child(_skip)
	bar.add_child(K.slim(I18n.t("Sair"), func(): leave.emit()))
	sheet.add_child(bar)
	if _narrow:
		sheet.add_child(K.title(_scene.title, 33))
	sheet.add_child(UIKit.spacer())
	_lower = UIKit.vbox(8)
	sheet.add_child(_lower)
	_label_auto()
	_dialogue()
	_show_line(_scene.lines[0])


func _label_auto() -> void:
	_toggle.text = I18n.t("Auto" if _auto else "Manual").to_upper()
	_toggle.accessibility_name = I18n.t("Avanço automático" if _auto else "Avanço manual")
	_toggle.add_theme_color_override(&"font_color", K.GOLD if _auto else K.PAPER)


func _change_auto() -> void:
	_auto = not _auto
	_clock = 0.
	_label_auto()


func _dialogue() -> void:
	UIKit.clear(_lower)
	_speaker = K.tag("", 19)
	_sub = K.text("", 26 if _low or _narrow else 31, K.PAPER, true, 670)
	_sub.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	_sub.add_theme_constant_override(&"shadow_offset_y", 2)
	_sub.add_theme_constant_override(&"shadow_outline_size", 3)
	var column := UIKit.vbox(3)
	column.add_child(_speaker)
	column.add_child(_sub)
	column.size_flags_horizontal = K.WIDE
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_more = K.action(I18n.t("Avançar"), _next, true, 52, true)
	_more.name = "PCDefault"
	_more.custom_minimum_size.x = 146
	_more.size_flags_horizontal = Control.SIZE_SHRINK_END
	_more.size_flags_vertical = Control.SIZE_SHRINK_END
	var row: BoxContainer = UIKit.vbox(12) if _narrow else UIKit.hbox(54)
	row.add_child(column)
	row.add_child(_more)
	_lower.add_child(row)
	_progress = Control.new()
	_progress.custom_minimum_size.y = 4
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.draw.connect(_draw_steps)
	_lower.add_child(_progress)


# Girar a tela durante a réplica pode reconstruir e remover os botões
# da pergunta no mesmo quadro, antes de o foco ser aplicado.
func _focus_visible(button: Button) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree() and not UIManager.has_modal():
		button.grab_focus()


func _draw_steps() -> void:
	var n: int = _scene.lines.size()
	var width := _progress.size.x / n
	for i in n:
		var box := Rect2(i * width, 1., maxf(1.,width - 4.), 3.)
		_progress.draw_rect(box, K.PAPER if i < _line else K.RULE)
		if i == _line:
			var k := clampf(_clock / maxf(.1, _time), 0., 1.) if _auto else 1.
			box.size.x *= k
			_progress.draw_rect(box, K.GOLD)


func _show_line(line: Dictionary) -> void:
	_clock = 0.
	_time = clampf(1.45 + String(line.text).length() / 16., 2.8, 9.)
	_speaker.text = String(line.name).to_upper()
	_sub.text = line.text
	_last = _line == _scene.lines.size()-1
	_more.text = I18n.t(("Responder" if not _replies.is_empty() else "Continuar") if _last else "Avançar").to_upper()
	_more.accessibility_name = _more.text
	_progress.queue_redraw()
	if _stage != null:
		_stage.shot(_line, line.speaker)
	if not AppSettings.reduce_motion and is_inside_tree():
		_sub.modulate.a = .45
		_sub.create_tween().tween_property(_sub, "modulate:a", 1., .16)


func _process(dt: float) -> void:
	if not _running or not _auto or _waiting or UIManager.has_modal() or not is_visible_in_tree():
		return
	_clock += minf(dt,.125)
	_progress.queue_redraw()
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
	UIKit.clear(_lower)
	_lower.add_child(K.tag(I18n.t("Sua resposta"), 18))
	var row: BoxContainer = UIKit.vbox(8) if _narrow else UIKit.hbox(16)
	_lower.add_child(row)
	for opt: Dictionary in _replies:
		var detail := UIKit.vbox(4)
		var hot: bool = opt.id == "heat"
		detail.add_child(K.tag(I18n.t("Provocar  /  Mais mídia e rivalidade" if hot else "Respeitar  /  Menos desgaste"), 16, K.HOT if hot else K.GOLD))
		detail.add_child(K.text(opt.text, 22, K.PAPER, true, 660))
		var card := K.option(UIKit.margin(detail, 16, 12, 16, 12), opt.text, _answer.bind(opt))
		row.add_child(card)
		var b := card.get_child(1) as Button
		b.name = "Heat" if hot else "Respect"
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
	_scene.lines = [{"speaker":"player","name":_player.display_name(),"text":opt.text}, opt.reaction]
	_line = 0
	_dialogue()
	_show_line(_scene.lines.front())
	_focus_visible.call_deferred(_more)


func _unhandled_input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or UIManager.has_modal() or not _running or _waiting:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_S or ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		_jump()
