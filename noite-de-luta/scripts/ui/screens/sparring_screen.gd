extends BaseScreen
## O round de sparring: o octógono da academia, o parceiro e o técnico do lado de fora. Mesmo motor, mesmos comandos e mesma
## imagem da luta jogada, sem transmissão, juiz nem torcida. Abre com `fight_training.gd` (`Training.open`).
##
## Do gongo ao gongo só param a finalização (bateu, soltou, de novo) e a queda de quem treina em pé. Entre rounds, um resumo
## curto e o botão do próximo.

const Training := preload("res://scripts/systems/fight_training.gd")
const Level := preload("res://scripts/systems/fight_level.gd")
const PlayPad := preload("res://scripts/ui/components/play_pad.gd")
const FightPad := preload("res://scripts/ui/components/fight_pad.gd")
const Hud := preload("res://scripts/ui/components/spar_hud.gd")
const Hall := preload("res://scripts/ui/gym3d/spar_hall.gd")
const Theater := preload("res://scripts/ui/components/fight_theater.gd")
const CanvasArt := preload("res://scripts/ui/fight2d/canvas_art.gd")
const ME := 0
## Quanto a imagem segura a chave depois que alguém bateu, e o último golpe depois do gongo.
const TAP_S := 1.0
const TAIL_S := 1.0
## Descanso até o próximo round começar sozinho.
const REST_S := 14.0
const BOOK := "user://sparring.cfg"

var _p: Dictionary
var _e: FightEngine
var _spar: Training
var _stage: FightStage2D
var _view: Control
var _hall: Hall
var _pad: Control
var _hud: Hud
var _box: MarginContainer
var _card: PanelContainer
var _go: Button
## "" nada, "luta", "bateu", "fecha", "descanso" ou "fim".
var _phase := ""
var _fed := 0
var _clock := 0.0
var _hold_t := 0.0
var _seconds := 0.0
var _rounds := 0
var _held := false
var _told := false
var _clap := false
var _pending := {}


## A lista dos treinos, com o recorde de cada um. Tocou, o round abre.
static func choose(me: Fighter, mate: Fighter) -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Sparring"), "Title", true))
	var best := ConfigFile.new()
	best.load(BOOK)
	for key: String in Training.BEHAVIORS:
		var top := int(best.get_value("melhor", key, 0))
		v.add_child(ProgrammeLine.make(I18n.t(String(Training.BEHAVIORS[key].n)), Fmt.thousands(top) if top > 0 else "", func():
			UIManager.close_modal()
			Training.open(me, mate, {"behavior": key, "level": AppSettings.fight_level, "adapt": true, "intensity": 0.45})))
	UIManager.show_modal(v, true)


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	intro_enabled = false
	fit_content = false
	_p = Training.params(p.me, p.mate, p)


func refresh() -> void:
	if _stage != null:
		return
	get_node(^"Body").visible = false
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_box = MarginContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	_hud = Hud.new()
	add_child(_hud)
	resized.connect(_fit)
	Theater.lie_down(true)
	_mount()
	_begin()


# --- Montagem -------------------------------------------------------------------------------

func _gym() -> Dictionary:
	var out := {"tier": 1, "name": I18n.t("Academia"), "c1": Color("#B3262E"), "c2": Color("#F1F0EC"), "seed": 7, "wins": 0}
	out.merge(_p.get("gym", {}), true)
	return out


func _mount() -> void:
	_e = Training.engine(_p, randi())
	_spar = _e.spar
	_hud.spar = _spar
	var house := _gym()
	_stage = FightStage2D.new()
	_stage.setup(GameWorld.new(), _e.f[0], _e.f[1], house.c1)
	# O octógono de treino tem 25 pés, como o do estúdio.
	_stage.bout_info = {"venue": "Meta APEX"}
	# A lona e a grade são da casa.
	var word := String(house.name).to_upper()
	CanvasArt.gyms[word] = [house.c1, house.c2]
	_stage.apply_identity({"key": "treino", "name": house.name, "logo": word, "c1": house.c1, "c2": house.c2})
	_stage._ads = [word, word, word]
	_stage.intro = false
	_stage.walkout = false
	_view = _stage
	if AppSettings.fight_view != "2d":
		var view := FightView3D.new()
		view.setup(_stage, _stage._org, _stage.logo)
		_view = view
		_dress(view, house)
	_view.custom_minimum_size = Vector2.ZERO
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(_view)
	_stage.time_scale = 1.0
	_stage.theater_gas = true
	_stage.set_theater(true, false)
	_stage.impact_shown.connect(func(beat: Dictionary, blocked: bool):
		if _pad != null and not _held:
			_pad.contact_feedback(beat, blocked))


## Tira o prédio, a torcida e o juiz e põe a academia. Quem chamou pode trazer o próprio cenário.
func _dress(view: FightView3D, house: Dictionary) -> void:
	view._hall.visible = false
	view._env.fog_enabled = false
	if not view._ref_fig.is_empty():
		view._ref_fig.root.queue_free()
		view._ref_fig = {}
	if _p.scenery is Callable and (_p.scenery as Callable).is_valid():
		var root := Node3D.new()
		view._venue.add_child(root)
		_p.scenery.call(root)
		return
	_hall = Hall.new()
	_hall.build(view, house)


func _fit() -> void:
	var on := _pad != null
	_box.add_theme_constant_override(&"margin_top", ceili(_pad.header_height()) if on else 0)
	_box.add_theme_constant_override(&"margin_bottom", ceili(_pad.tray_height()) if on else 0)
	_hud.top = _pad.caption_top() if _pad is PlayPad else 0.0


func _take_pad() -> void:
	if _pad != null:
		return
	_pad = PlayPad.new() if AppSettings.fight_controls == "jogo" else FightPad.new()
	if _pad is PlayPad:
		_pad.tv = _stage
	add_child(_pad)
	move_child(_hud, -1)
	_pad.resized.connect(_fit)
	_pad.command.connect(_command)
	if UIManager.main != null:
		UIManager.main.controller.release()
	_pad.setup(_e, _view is FightView3D)
	_sync(0.0)
	_fit()


func _drop_pad() -> void:
	if _pad == null:
		return
	_pad.clear_input()
	remove_child(_pad)
	_pad.queue_free()
	_pad = null
	_fit()


# --- O round --------------------------------------------------------------------------------

func _begin() -> void:
	_close_card()
	_fed = _e.beats.size()
	_clock = 0.0
	_clap = false
	_pending = {}
	_e.begin_round()
	_e.set_control(ME)
	_phase = "luta"
	_stage.set_direct_state(_e.direct_state())
	_take_pad()
	_stage.restart()
	_hud.quiet = false
	Sfx.play("sino_round", -6.0)
	var head := I18n.t("%dº round") % _e.round_no if int(_p.rounds) > 1 or _rounds > 0 else I18n.t(String(Training.BEHAVIORS[_p.behavior].n))
	_hud.flash(head, Hud.PAPER, 1.3)
	_feed()
	set_process(true)


func _process(dt: float) -> void:
	if _held or _stage == null or _e == null:
		return
	if _hall != null:
		_hall.follow((_view as FightView3D)._cam_pos)
	match _phase:
		"luta":
			if not _stage.in_replay():
				_frame(dt)
			_feed()
			_sync(dt)
			if _phase == "luta" and not _e.round_live and _pending.is_empty():
				_phase = "fecha"
				_hold_t = 0.0
				if not _e.finished:
					Sfx.play("sino_round", -6.0)
		"bateu":
			_hold_t += dt
			_sync(dt)
			if _hold_t >= TAP_S:
				_phase = "luta"
				_resume(_pending)
				_pending = {}
		"fecha":
			_hold_t += dt
			if _hold_t >= (3.4 if _e.finished else TAIL_S):
				_rest()
		"descanso":
			_hold_t -= dt
			if _go != null:
				_go.text = I18n.t("Próximo round") + "  %d" % ceili(maxf(0.0, _hold_t))
			if _hold_t <= 0.0 and not UIManager.has_modal():
				_again()


func _frame(dt: float) -> void:
	if _stage.direct_stopped():
		_pad.clear_input()
		return
	var axis: Vector2 = _pad.direction()
	var action: String = _pad.take_action()
	if _stage.finishing() and action == "segue":
		_stage.pounce()
		action = ""
	var before := _clock
	if _e.round_live:
		_e.direct_aim(_pad.aim())
		_e.direct_hold(_pad.anchored())
		_e.direct_lean(_pad.lean())
		_e.direct_spin(_pad.spin())
		_e.direct_step(minf(dt, 0.2), axis, action)
	_clock = _e.t
	_seconds += maxf(0.0, _clock - before)
	if not _waiting():
		_stage.set_direct_state(_e.direct_state())
	for i in 2:
		_stage.stamina[i] = float(_e.s[i].st)
	if not _clap and before < _e.round_s - 10.0 and _clock >= _e.round_s - 10.0 and _e.round_live:
		_clap = true
		Sfx.play("batida_10s", -5.0)


## O motor já recomeçou e a imagem ainda segura a chave de quem bateu?
func _waiting() -> bool:
	for n in range(_fed, _e.beats.size()):
		if _e.beats[n].type in ["bateu", "posicao", "de_pe"]:
			return true
	return false


func _feed() -> void:
	while _fed < _e.beats.size():
		var b: Dictionary = _e.beats[_fed]
		if _e.round_live and float(b.get("cue", b.t)) > _clock + 0.0005:
			break
		_fed += 1
		match String(b.type):
			"round", "fim_round", "aviso", "estudo":
				continue
			"bateu":
				_phase = "bateu"
				_hold_t = 0.0
				_pending = b
				_pad.clear_input()
				_hud.flash(I18n.t("Bateu!"), Hud.GOOD if int(b.side) == ME else Hud.BAD, 1.1)
				# O lance seguinte, se houver, é o da posição em que recomeçam.
				if _fed < _e.beats.size() and _e.beats[_fed].type == "posicao":
					_pending = _e.beats[_fed]
					_fed += 1
				return
			"posicao", "de_pe":
				if _clock > 0.2:
					_hud.flash(I18n.t("De pé!") if b.type == "de_pe" else I18n.t("De novo!"), Hud.PAPER, 0.8)
				_resume(b)
				continue
			"fim":
				Sfx.play("sino_round", -4.0)
		b["stats"] = _tally()
		_stage.add_beat(b)


## Os dois no meio, ou na posição do treino, num corte de câmera.
func _resume(b: Dictionary) -> void:
	_stage.restart(0.9)
	if b.get("pos", "solto") == "chao":
		_stage._apply_state(b, true)
	_stage.set_direct_state(_e.direct_state())


func _tally() -> Array:
	var out := []
	for i in 2:
		out.append({"landed": int(_spar.landed[i]), "thrown": int(_spar.thrown[i]), "kd": int(_e.s[i].kd)})
	return out


func _sync(dt: float) -> void:
	if _pad == null:
		return
	var text := Fmt.clock(maxf(0.0, _e.round_s - _clock))
	if _pad is PlayPad:
		_pad.replaying = _stage.in_replay()
	_pad.finishing = _stage.finishing()
	_pad.sync(_e, text, _view is FightView3D, not _e.round_live or _phase != "luta", dt, _stage.direct_stopped())
	_hud.clock = text
	_hud.late = _clap
	_hud.sync(dt)


# --- Entre os rounds ------------------------------------------------------------------------

func _rest() -> void:
	_rounds += 1
	_stage.set_direct_state({})
	_drop_pad()
	_hud.quiet = true
	if not _e.finished:
		_e.between_rounds()
	var last: bool = _e.finished or _rounds >= int(_p.rounds)
	var record := _keep_best()
	_phase = "fim" if last else "descanso"
	_hold_t = REST_S
	_open_card(last, record)


## O melhor round de cada treino fica no aparelho. Devolve [melhor de antes, bateu agora].
func _keep_best() -> Array:
	var book := ConfigFile.new()
	book.load(BOOK)
	var was := int(book.get_value("melhor", _p.behavior, 0))
	var now: int = _spar.round_points
	if now > was:
		book.set_value("melhor", _p.behavior, now)
		book.save(BOOK)
	return [was, now > was and was > 0]


func _open_card(last: bool, record: Array) -> void:
	_close_card()
	_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.045, 0.90)
	sb.set_content_margin_all(UITokens.S4)
	sb.border_width_left = 5
	sb.border_color = _gym().c1
	_card.add_theme_stylebox_override(&"panel", sb)
	var v := UIKit.vbox(UITokens.S3)
	_card.add_child(v)
	var coach: RefCounted = _spar.coach
	var head := UIKit.hbox(UITokens.S3)
	head.add_child(UIKit.label(I18n.t("%dº round") % _rounds, "H3"))
	head.add_child(UIKit.spacer())
	var score := UIKit.label(Fmt.thousands(_spar.round_points), "Title")
	head.add_child(score)
	v.add_child(head)
	if record[1]:
		v.add_child(UIKit.colored(I18n.t("Recorde! O anterior era %s.") % Fmt.thousands(record[0]), Hud.GOLD, "Meta"))
		Sfx.play("achievement", -4.0)
	elif int(record[0]) > 0:
		v.add_child(UIKit.colored(I18n.t("Seu melhor: %s") % Fmt.thousands(maxi(int(record[0]), _spar.round_points)), Hud.SOFT, "Meta"))
	var rows := [[I18n.t("Golpes certos"), "%d / %d" % [_spar.landed[ME], _spar.thrown[ME]]],
		[I18n.t("Pedidos do técnico"), "%d / %d" % [coach.done, coach.asked]],
		[I18n.t("Maior sequência"), str(_spar.best_combo)],
		[I18n.t("Levou"), str(_spar.landed[1])]]
	for g: Dictionary in _spar.goals:
		rows.append([g.t, I18n.t("Feito") if _spar.goal_met(g) else str(_spar.goal_at(g))])
	for row: Array in rows:
		var line := UIKit.hbox(UITokens.S3)
		line.add_child(UIKit.colored(row[0], Hud.SOFT))
		line.add_child(UIKit.spacer())
		line.add_child(UIKit.label(row[1], "H3"))
		v.add_child(line)
	var say := UIKit.label("“%s”" % coach.advice(_e), "", true)
	v.add_child(say)
	if _e.finished:
		say.text = "“%s”" % (I18n.t("Chega por hoje. Nocaute no treino a gente não repete.") if int(_e.result.winner) != ME else I18n.t("Segura a mão! Ele precisa treinar amanhã."))
	var foot := UIKit.hbox(UITokens.S2)
	v.add_child(foot)
	_go = UIKit.button(I18n.t("Terminar") if last and _p.done.is_valid() else (I18n.t("Mais um round") if last else I18n.t("Próximo round")), "Primary", _finish if last and _p.done.is_valid() else _again)
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_go)
	if not last or not _p.done.is_valid():
		foot.add_child(UIKit.button(I18n.t("Sair"), "", _finish))
	elif not _e.finished and not bool(_p.get("one", false)):
		foot.add_child(UIKit.button(I18n.t("Mais um round"), "", _again))
	add_child(_card)
	var fit := func():
		if _card == null:
			return
		var wide := size.x > size.y
		_card.custom_minimum_size.x = minf(size.x - 2.0 * UITokens.S3, 430.0)
		_card.reset_size()
		_card.position = Vector2(size.x - _card.size.x - UITokens.S5, (size.y - _card.size.y) * 0.5) if wide else Vector2((size.x - _card.size.x) * 0.5, size.y - _card.size.y - UITokens.S5)
	fit.call_deferred()
	(func():
		if is_instance_valid(_go) and _go.is_visible_in_tree():
			_go.grab_focus()).call_deferred()


func _close_card() -> void:
	if _card != null:
		_card.queue_free()
		_card = null
		_go = null


## Mais um round, depois do último também: quem quer continuar continua.
func _again() -> void:
	if _phase not in ["descanso", "fim"]:
		return
	if _e.finished:
		# Alguém foi nocauteado. Outro treino começa do zero, com os dois inteiros.
		_e = Training.engine(_p, randi())
		_spar = _e.spar
		_hud.spar = _spar
		_rounds = 0
	_e.rounds = maxi(_e.rounds, _e.round_no + 1)
	_p.rounds = maxi(int(_p.rounds), _rounds + 1)
	_begin()


func _finish() -> void:
	_tell(true)
	if UIManager.current() == self:
		UIManager.back()


func _tell(finished: bool) -> void:
	if _told:
		return
	_told = true
	if _p.done is Callable and (_p.done as Callable).is_valid():
		_p.done.call(_spar.report(_e, finished, _rounds, _seconds, _marks()))


## As marcas que ficam no rosto de quem treina, no formato da ficha da luta.
func _marks() -> Array:
	return _e.damage_snapshot()


# --- Comando e pausa ------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if UIManager.current() != self or UIManager.has_modal() or _held:
		return
	if _pad != null and _pad.handle(event):
		get_viewport().set_input_as_handled()


func _command(key: String) -> void:
	match key:
		"cut": _stage.cut_replay()
		"view": AppSettings.set_player_camera(AppSettings.player_camera + 1)
		_: _pause_menu()


func _hold(on: bool) -> void:
	_held = on
	if _pad != null:
		_pad.clear_input()
	if _stage != null:
		_stage.set_process(not on)
		_stage.ring_voice.pause(on)
	if _view is FightView3D:
		(_view as FightView3D).play_motion(not on)


func _pause_menu() -> void:
	if _held or UIManager.has_modal() or _phase not in ["luta", "bateu"]:
		return
	_hold(true)
	var lines: Array = [{"title": I18n.t("Continuar")}]
	lines.append_array(ReplayDeck.lines(_stage, func() -> Control: return _view))
	PauseMenu.open({"stage": func() -> Control: return _view, "head": "%s  %s" % [I18n.t("%dº round") % _e.round_no, Fmt.clock(maxf(0.0, _e.round_s - _clock))],
		"lines": lines + [PauseMenu.moves_line(ControlGuide.page_for(_e.pos, _e._submission != null), ControlGuide.gamepad_shown()),
			PauseMenu.options_line({"fight": true, "playing": true, "fixed_level": true, "changed": func(what: String):
				if what == "graficos" and _view is FightView3D:
					(_view as FightView3D).retune()}),
			{"title": I18n.t("Recomeçar o round"), "go": _restart},
			{"title": I18n.t("Encerrar o treino"), "go": _leave}],
		"hide": [_pad, _hud], "closed": func():
			if not is_inside_tree() or not _held:
				return
			if _pad != null:
				_pad.visible = true
				if (_pad is PlayPad) != (AppSettings.fight_controls == "jogo"):
					_drop_pad()
					_take_pad()
			_hold(false)})


func _restart() -> void:
	_hold(false)
	_e = Training.engine(_p, randi())
	_spar = _e.spar
	_hud.spar = _spar
	_rounds = 0
	_drop_pad()
	_begin()


func _leave() -> void:
	_hold(false)
	_tell(false)
	if UIManager.current() == self:
		UIManager.back()


## Voltar do Android e Esc.
func editor_back() -> bool:
	if _phase in ["descanso", "fim"]:
		_finish()
	else:
		_pause_menu()
	return true


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and _pad != null and is_inside_tree() and is_visible_in_tree():
		_pause_menu()


func on_show() -> void:
	super.on_show()
	Theater.lie_down(true)


func on_hide() -> void:
	Theater.lie_down(false)
	if _pad != null:
		_pad.clear_input()


func _exit_tree() -> void:
	Theater.lie_down(false)
	# Fechada por fora no meio do treino: quem abriu ainda recebe o que aconteceu.
	if _e != null:
		_tell(false)
