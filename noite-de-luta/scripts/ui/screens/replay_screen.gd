extends BaseScreen
## Recortes da luta resolvida. O palco anima as ações arquivadas sem chamar o motor.
const Reel := preload("res://scripts/systems/fight_reel.gd")

var _b: Bout
var _slot: VBoxContainer
var _buttons: Array[Button] = []
var _toggle: Button
var _stage: FightStage2D
var _index := 0
var _pending: Array
var _pause := false
var _slow := false
var _done := false
var _gap := 0.0
var _clock_action := -1
## Fila local de ids. Fechar a tela descarta a sessão sem gravar nada na carreira.
var _lineup: Array[int] = []
var _cursor := 0
var _summary: Label
var _countdown := 0.0
const BREAK_S := 3.0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Melhores momentos")
	show_nav = false
	intro_enabled = false
	fit_content = false
	set_process(false)
	for id: int in p.get("queue", []):
		if not _lineup.has(id) and Reel.playable(world(), world().bout(id)):
			_lineup.append(id)
	if not _lineup.is_empty():
		_cursor = maxi(0, _lineup.find(int(p.get("bout", -1))))
		params.bout = _lineup[_cursor]


func refresh() -> void:
	var w := world()
	var c := reset()
	_b = w.bout(int(params.get("bout", -1)))
	if _b == null or _b.reel.is_empty() or w.fighter(_b.a) == null or w.fighter(_b.b) == null:
		set_process(false)
		c.add_child(UIKit.state_block("empty", I18n.t("Luta sem gravação")))
		return
	var ev := w.event(_b.event_id)
	screen_subtitle = ev.name if ev != null else GameWorld.fight_date_text(_b.week)
	UIManager.refresh_chrome()
	var details := UIKit.vbox(12)
	var wide := UILayout.is_landscape()
	_slot = UIKit.vbox(0)
	_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wide:
		var split := UIKit.hbox(16)
		c.add_child(split)
		split.add_child(_slot)
		details.custom_minimum_size.x = clampf(content_width() * 0.38, 452.0, 510.0)
		split.add_child(details)
	else:
		c.add_child(_slot)
		c.add_child(details)
	var vs := "%s × %s" % [w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name()]
	if _lineup.size() > 1:
		vs = "%d/%d    %s" % [_cursor + 1, _lineup.size(), vs]
	var title := UIKit.fit_font(UIKit.label(vs, "Section"), 21)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	details.add_child(title)
	_summary = UIKit.label("", "H3", true)
	_summary.visible = false
	details.add_child(_summary)
	var controls := UIKit.hbox(6)
	if _lineup.size() > 1:
		var prev := UIKit.icon_button("back", _jump.bind(_cursor - 1), I18n.t("Luta anterior"))
		prev.disabled = _cursor == 0
		controls.add_child(prev)
	_toggle = UIKit.button("", "InkButton", _toggle_play)
	_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_toggle)
	if _lineup.size() > 1:
		var next := UIKit.icon_button("forward", _jump.bind(_cursor + 1), I18n.t("Próxima luta"))
		next.disabled = _cursor + 1 >= _lineup.size()
		controls.add_child(next)
		UIKit.shrink_button(_toggle)
	var speed := UIKit.button("0,5×" if _slow else "1×", "GhostButton")
	speed.custom_minimum_size.x = 82 if wide else 108
	speed.tooltip_text = I18n.t("Câmera lenta")
	speed.toggle_mode = true
	speed.button_pressed = _slow
	speed.toggled.connect(func(on: bool):
		_slow = on
		speed.text = "0,5×" if on else "1×"
		_stage.time_scale = _rate())
	controls.add_child(speed)
	details.add_child(controls)
	_buttons.clear()
	for i in _b.reel.size():
		var clip: Array = _b.reel[i]
		var end: Dictionary = Reel.unpack(clip).back()
		var caption := _caption(end)
		var text := "R%d   %s    %s" % [int(clip[0]), Fmt.clock(FightEngine.ROUND_S - float(end.t)), caption.left(1).to_upper() + caption.substr(1)]
		var btn := UIKit.button(text, "GhostButton", _play.bind(i), "play")
		UIKit.shrink_button(btn)
		_buttons.append(btn)
		details.add_child(btn)
	if _lineup.size() > 1:
		_queue_rows(w, c)
	elif ev != null:
		_related(w, ev, c)
	_play(clampi(_index, 0, _b.reel.size() - 1))


func _queue_rows(w: GameWorld, c: VBoxContainer) -> void:
	var rows: Array = []
	for i in _lineup.size():
		var b := w.bout(_lineup[i])
		if not Reel.playable(w, b):
			continue
		var title := "%02d   %s × %s" % [i + 1, w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]
		var info := "%s  ·  %s" % [w.event(b.event_id).name, Matchmaker.division_short(b.division)]
		var row := UIKit.menu_row("play" if i == _cursor else "", title, info, _jump.bind(i))
		rows.append(row)
	c.add_child(UIKit.section_header(I18n.t("Em sequência")))
	c.add_child(UIKit.menu_group(rows))


## Mesma tela e velocidade de reprodução ao avançar. Voltar leva à seleção original.
func _jump(i: int) -> void:
	if i < 0 or i >= _lineup.size():
		return
	_cursor = i
	params.bout = _lineup[_cursor]
	_index = 0
	refresh()


func _related(w: GameWorld, ev: FightEvent, c: VBoxContainer) -> void:
	var rows: Array = []
	for id: int in ev.bouts:
		var b := w.bout(id)
		if b == _b or not Reel.playable(w, b):
			continue
		var title := "%s × %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]
		var info := "%s  ·  %s  ·  R%d" % [Matchmaker.division_short(b.division), String(b.result.get("method", "")), int(b.result.get("round", 1))]
		rows.append(UIKit.menu_row("play", title, info, func(): UIManager.replace("replay", {"bout": b.id})))
		if rows.size() == 3:
			break
	if not rows.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Na mesma noite")))
		c.add_child(UIKit.button(ev.name, "GhostButton", func(): UIManager.replace("highlights", {"event": ev.id}), "list"))
		c.add_child(UIKit.menu_group(rows))


func _caption(end: Dictionary) -> String:
	match end.type:
		"fim": return I18n.t(String(_b.result.get("detail", end.m)))
		"kd": return I18n.t("Knockdown")
		"escapa": return I18n.t("Defesa de finalização")
		"fin": return I18n.t(String(Styles.sub(end.sub).get("name", "Finalização")))
		"balanca": return I18n.t("Golpe que abalou")
		"queda", "segura_chute": return I18n.t("Queda") if end.ok else I18n.t("Defesa de queda")
		"raspa": return I18n.t("Raspagem")
		"passa": return I18n.t("Passagem de guarda")
		"gnp": return I18n.t("Golpes no chão")
		"golpe":
			var strike := String(FightEngine.STRIKE_NAMES.get(end.k, "um golpe"))
			var local := I18n.t(strike)
			return local if local != strike else strike.split(" ", true, 1)[-1]
	return I18n.t("Disputa de posição")


func _rate() -> float:
	return AppSettings.FIGHT_MOTION[0] * (0.5 if _slow else 1.0)


func _play(index: int) -> void:
	_index = index
	_clock_action = -1
	scroll().scroll_vertical = 0
	_gap = 0.0
	_countdown = 0.0
	_summary.visible = false
	_done = false
	_pause = false
	_toggle.text = I18n.t("Pausar").to_upper()
	for i in _buttons.size():
		_buttons[i].theme_type_variation = &"InkButton" if i == index else &"GhostButton"
	var w := world()
	var fa := w.fighter(_b.a)
	var fb := w.fighter(_b.b)
	UIKit.clear(_slot)
	_stage = FightStage2D.new()
	_stage.setup(w, fa, fb)
	_stage.set_weigh(_b.weigh)
	_stage.set_event(w, w.event(_b.event_id))
	Sfx.crowd_start([0.55, 0.9, 1.12][clampi(_stage.production, 0, 2)])
	_stage.archive_clip = true
	_stage.intro = false
	_stage.walkout = false
	_stage.time_scale = _rate()
	_stage.set_scorebug({"a": fa.short_name().to_upper(), "b": fb.short_name().to_upper(),
		"ta": "", "tb": "", "title": I18n.t("REPLAY"), "rounds": _b.rounds})
	var h := UILayout.viewport.y - 168.0 if UILayout.is_landscape() else content_width() * 0.72
	_stage.custom_minimum_size = Vector2(0.0, clampf(h, 292.0, 818.0))
	_slot.add_child(_stage)
	_pending = Reel.unpack(_b.reel[index])
	_feed()
	set_process(true)


func _feed() -> void:
	_stage.add_beat(_pending.pop_front())


func _process(delta: float) -> void:
	if _pause or _done:
		return
	if _countdown > 0.0:
		var before := ceili(_countdown)
		_countdown = maxf(0.0, _countdown - delta)
		if _countdown <= 0.0:
			_jump(_cursor + 1)
		elif ceili(_countdown) != before:
			_score()
		return
	if not _stage._act.is_empty() and _stage._act_n != _clock_action:
		_clock_action = _stage._act_n
		var beat: Dictionary = _stage._act.get("b", {})
		if beat.has("r"):
			_stage.set_clock(int(beat.r), Fmt.clock(FightEngine.ROUND_S - float(beat.t)))
	# Só um lance na frente. Uma fila maior faria a transmissão correr para alcançar o relógio.
	if not _pending.is_empty():
		if _stage._queue.is_empty():
			_feed()
		return
	if not _stage.idle():
		return
	_gap += delta
	if _gap < 0.85:
		return
	if _index + 1 < _b.reel.size():
		_play(_index + 1)
		return
	_stage.set_process(false)
	if _cursor + 1 < _lineup.size():
		_countdown = BREAK_S
	else:
		_done = true
		_toggle.text = I18n.t("Rever").to_upper()
		Sfx.crowd_stop(0.7)
		set_process(false)
	_score()


func _score() -> void:
	var result := _b.result
	var winner := world().fighter(int(result.get("winner_id", -1)))
	var text := String(result.get("method", ""))
	if winner != null:
		text = "%s  ·  %s" % [I18n.t("Vitória de %s") % winner.short_name(), text]
	elif text == "EMP":
		text = I18n.t("Empate")
	if _countdown > 0.0:
		text += "    ·    " + I18n.t("Próxima luta em %d s") % ceili(_countdown)
	_summary.text = text
	_summary.visible = true


func _toggle_play() -> void:
	if _done:
		if _lineup.size() > 1:
			_jump(0)
		else:
			_play(0)
		return
	_pause = not _pause
	_stage.set_process(not _pause and _countdown <= 0.0)
	_toggle.text = (I18n.t("Continuar") if _pause else I18n.t("Pausar")).to_upper()
