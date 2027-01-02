extends Control
## A luta de boxe no controle. Leva o comando ao motor, entrega os lances ao palco e, no gongo, avisa a tela para o round
## entrar na papeleta da luta do circuito. O mesmo palco continua no ar entre um round e outro.
##
## Quem decide o round é `FightEngine` com as regras de `boxing_rules.gd`. Quem decide a luta é `BoxingMatch`.

## O gongo bateu ou a luta parou: o round está pronto para guardar.
signal round_over
## A pessoa larga o controle no meio do round. `watch`: acompanha o resto em vez de só saber o resultado.
signal gave_up(watch: bool)
## O minuto do canto acabou. `care` é o trabalho da mão (`cutman.gd`), vazio se ninguém encostou; `onward`, tocar o gongo já.
signal tended(care: Array, onward: bool)
## Do canto para o painel de instruções.
signal plan

const Bout := preload("res://scripts/systems/boxing_bout.gd")
const PlayPad := preload("res://scripts/ui/components/play_pad.gd")
const FightPad := preload("res://scripts/ui/components/fight_pad.gd")
const Gauge := preload("res://scripts/ui/components/count_gauge.gd")
const Hands := preload("res://scripts/ui/components/corner_hands.gd")
const Exam := preload("res://scripts/ui/components/doctor_exam.gd")
const Doctor := preload("res://scripts/systems/ring_doctor.gd")
## Depois do gongo o último golpe termina na imagem antes de o palco ir para o canto.
const TAIL_S := 1.3
const MINE := 0

var e: FightEngine
var stage: FightStage2D
var view: Control
var pad: Control
var clock := 0.0
## Primeiro lance deste round na lista do motor.
var from := 0
var title := false
var _box: MarginContainer
var _gauge: Gauge
var _foot: HBoxContainer
var _fed := 0
## "" parado, "abre" a noite antes do gongo, "luta" no comando, "fecha" o último gesto depois do gongo.
var _phase := ""
var _down := false
var _tail := 0.0
var _clap := false
var _held := false
var _hands: Hands
var _exam: Exam


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_box = MarginContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	_gauge = Gauge.new()
	_gauge.player = MINE
	add_child(_gauge)
	resized.connect(_fit)


## Recebe o palco já montado. `shown` é a vista 3D dele ou o próprio palco.
func mount(the_stage: FightStage2D, shown: Control) -> void:
	stage = the_stage
	view = shown
	view.custom_minimum_size = Vector2.ZERO
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if view.get_parent() != null:
		view.reparent(_box, false)
	else:
		_box.add_child(view)
	stage.time_scale = 1.0
	stage.theater_gas = true
	stage.set_theater(true, false)
	stage.impact_shown.connect(_on_impact)


## Os dois corpos como estão no gongo. A entrada e o locutor tocam antes, e o comando chega quando a luta começa.
func begin(m: RefCounted, engine: FightEngine) -> void:
	e = engine
	from = e.beats.size()
	Bout.enter(m, e, MINE)
	_fed = from
	clock = 0.0
	_tail = 0.0
	_clap = false
	_down = false
	offer([])
	stage.gloved = true
	e.doctor.hands_on = true
	if stage.intro and e.round_no == 1:
		_phase = "abre"
		stage.boxing = true
	else:
		_engage()
	_feed()


## O gongo: os corpos passam a andar no motor direto, com o comando na mão.
func _engage() -> void:
	_phase = "luta"
	_down = false
	stage.boxing = false
	stage.set_direct_state(e.direct_state())
	_take_pad()


## O palco volta a mover os dois: contagem, intervalo e anúncio.
func _disengage() -> void:
	stage.set_direct_state({})
	stage.boxing = true


func _take_pad() -> void:
	if pad != null:
		return
	pad = PlayPad.new() if AppSettings.fight_controls == "jogo" else FightPad.new()
	if pad is PlayPad:
		pad.belt_fight = title
		pad.tv = stage
	add_child(pad)
	move_child(_gauge, -1)
	pad.resized.connect(_fit)
	pad.command.connect(_command)
	if UIManager.main != null:
		UIManager.main.controller.release()
	pad.setup(e, view is FightView3D)
	_sync(0.0)
	_fit()


func drop_pad() -> void:
	if pad == null:
		return
	pad.clear_input()
	remove_child(pad)
	pad.queue_free()
	pad = null
	_fit()


func _fit() -> void:
	var framed := pad != null and _exam == null
	var top := ceili(pad.header_height()) if framed else 0
	var low := ceili(pad.tray_height()) if framed else 0
	_box.add_theme_constant_override(&"margin_top", top)
	_box.add_theme_constant_override(&"margin_bottom", low)
	_gauge.foot = low


func playing() -> bool:
	return _phase != ""


# --- O round ------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if _held or stage == null or e == null:
		return
	_gauge.sync(e.boxe, dt)
	if _exam != null:
		return
	match _phase:
		"abre":
			if not stage.holding() and stage._act.get("type", "") != "round" and stage._queue.is_empty():
				_engage()
		"luta":
			if stage.holding():
				stage.set_direct_state(e.direct_state())
			elif not stage.in_replay():
				_frame(dt)
				if e.examining():
					_time_out()
					return
			_feed()
			_watch_count()
			_sync(dt)
			if not e.round_live:
				_phase = "fecha"
				_disengage()
		"fecha":
			_tail += dt
			if e.finished or stage.idle() or _tail >= TAIL_S:
				_phase = ""
				drop_pad()
				round_over.emit()


func _frame(dt: float) -> void:
	# O juiz já mandou seguir no motor, mas na imagem ele ainda limpa as luvas de quem caiu.
	if _down and not e.boxe.counting() and stage.is_counting():
		return
	var axis: Vector2 = pad.direction()
	var action: String = pad.take_action()
	if e.round_live:
		e.direct_aim(pad.aim())
		e.direct_hold(pad.anchored())
		e.direct_lean(pad.lean())
		e.direct_spin(pad.spin())
		e.direct_step(minf(dt, 0.2), axis, action)
	var before := clock
	clock = e.t
	if not _down:
		stage.set_direct_state(e.direct_state())
	for i in 2:
		stage.stamina[i] = float(e.s[i].st)
	if not _clap and before < e.round_s - 10.0 and clock >= e.round_s - 10.0 and e.round_live:
		_clap = true
		Sfx.play("batida_10s", -5.0)


func _feed() -> void:
	while _fed < e.beats.size():
		var b: Dictionary = e.beats[_fed]
		if e.round_live and float(b.get("cue", b.t)) > clock + 0.0005:
			break
		_fed += 1
		b["stats"] = _tally()
		if b.type in ["fim", "fim_round"] or b.type == "medico" and b.get("shown", false):
			# O encerramento é da luta do circuito, com as papeletas dela. O exame a pessoa acabou de ver.
			continue
		if b.type == "kd":
			_disengage()
			_down = true
		stage.add_beat(b)


## O placar deste instante, no formato que a tela e a reprise leem.
func _tally() -> Array:
	var out := []
	for i in 2:
		var s: Dictionary = e.boxe.stats[i]
		out.append({"landed": int(s.landed), "thrown": int(s.thrown), "kd": int(s.kd)})
	return out


func _watch_count() -> void:
	if not _down:
		return
	if e.boxe.counting():
		var c: Dictionary = e.boxe.count
		if int(c.side) == MINE:
			stage.count_balance(float(c.up), float(c.lean), int(c.rise) if float(c.stood) > 0.0 else 0, float(c.wait))
	elif not stage.is_counting() and stage._queue.is_empty() and e.round_live:
		_engage()


func _sync(dt: float) -> void:
	if pad == null:
		return
	var text := Fmt.clock(maxf(0.0, e.round_s - clock))
	if pad is PlayPad:
		pad.replaying = stage.in_replay()
	pad.finishing = false
	pad.sync(e, text, view is FightView3D, not e.round_live, dt, false)
	stage.set_clock(e.round_no, text)


## Onde os dois pararam, para o encerramento partir dali.
func place() -> Dictionary:
	return {"space": e.space, "lane": e.lane, "dist": e.dist, "angle": e.angle_edge}


func _on_impact(beat: Dictionary, blocked: bool) -> void:
	if pad != null and not _held:
		pad.contact_feedback(beat, blocked)


# --- Comando e pausa ----------------------------------------------------------------------

func handle(event: InputEvent) -> bool:
	if _held:
		return false
	if _exam != null:
		return _exam.handle(event)
	return _hands.handle(event) if _hands != null else pad != null and pad.handle(event)


func _command(key: String) -> void:
	match key:
		"cut": stage.cut_replay()
		"view": AppSettings.set_player_camera(AppSettings.player_camera + 1)
		_: pause_menu()


func hold(on: bool) -> void:
	_held = on
	if pad != null:
		pad.clear_input()
	if _hands != null:
		_hands.hold(on)
	if _exam != null:
		_exam.hold(on)
	if stage != null:
		stage.set_process(not on)
		stage.ring_voice.pause(on)
	if view is FightView3D:
		(view as FightView3D).play_motion(not on)


func pause_menu() -> void:
	if _held or UIManager.has_modal() or _phase == "" and _hands == null and _exam == null:
		return
	hold(true)
	var lines: Array = [{"title": I18n.t("Continuar")}]
	lines.append_array(ReplayDeck.lines(stage, func() -> Control: return view))
	lines.append_array([PauseMenu.moves_line(0, ControlGuide.gamepad_shown(), "Boxe"),
		PauseMenu.options_line({"fight": true, "playing": true, "changed": func(what: String):
			if what == "graficos" and view is FightView3D:
				(view as FightView3D).retune()})])
	if _phase != "" and _hands == null:
		lines.append_array([{"title": I18n.t("Assistir o resto do round"), "go": _give.bind(true)},
			{"title": I18n.t("Simular o resto do round"), "go": _give.bind(false)}])
	PauseMenu.open({"stage": func() -> Control: return view, "head": "%s  %s" % [I18n.t("%dº round") % e.round_no, Fmt.clock(maxf(0.0, e.round_s - clock))],
		"lines": lines, "closed": func():
			if is_inside_tree() and _held:
				_swap_pad()
				hold(false)})


func _give(watch: bool) -> void:
	if _phase == "abre":
		# Ainda na apresentação: quem quer só assistir pula direto para o gongo.
		stage.skip_ceremony()
		_engage()
	if _phase != "luta":
		return
	_phase = ""
	_drop_exam()
	_disengage()
	drop_pad()
	gave_up.emit(watch)


func _swap_pad() -> void:
	if pad == null or (pad is PlayPad) == (AppSettings.fight_controls == "jogo"):
		return
	drop_pad()
	_take_pad()


## Voltar do Android e Esc param a luta. Entre os rounds não há o que parar.
func back() -> void:
	if playing() or _hands != null or _exam != null:
		pause_menu()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and (pad != null or _hands != null or _exam != null) and is_inside_tree() and is_visible_in_tree():
		pause_menu()


# --- Médico -------------------------------------------------------------------------------

## O médico examina `found` e a noite espera. `decide` recebe a nota da luz e devolve a resposta; `then` segue com ela.
func examine(found: Dictionary, on_feet: bool, decide: Callable, then: Callable) -> void:
	offer([])
	stage.cut_replay()
	_exam = Exam.new()
	_exam.clock_text = Fmt.clock(maxf(0.0, e.round_s - clock)) if on_feet else ""
	add_child(_exam)
	if pad != null:
		pad.clear_input()
		pad.visible = false
	elif UIManager.main != null:
		UIManager.main.controller.release()
	_fit()
	_exam.done.connect(func(answer: Dictionary):
		_drop_exam()
		then.call(answer))
	_exam.open(view, stage, found, int(found.side) == MINE, on_feet, decide, Doctor.reads(found.chart, randfn(0.0, 1.0)))


func examining() -> bool:
	return _exam != null


func _drop_exam() -> void:
	if _exam == null:
		return
	_exam.close()
	remove_child(_exam)
	_exam.queue_free()
	_exam = null
	_fit()


## O juiz para o relógio e leva o boxeador até o médico.
func _time_out() -> void:
	var found := e.doctor.call
	examine(found, true, func(score: float) -> Dictionary: return e.examined(found, score), func(_a: Dictionary):
		if e.finished:
			return
		pad.visible = true
		_engage()
		stage.restart())


# --- Depois do gongo ----------------------------------------------------------------------

## O intervalo nas mãos de quem joga: a câmera vai para os olhos do cutman. `boxers` são os dois do circuito, como
## saíram do round.
func tend(w: GameWorld, boxers: Array) -> void:
	offer([])
	stage.cut_replay()
	if not stage._best.is_empty():
		# O melhor momento do round passa quando ninguém está cuidando do rosto dele.
		stage._best["played"] = true
	_hands = Hands.new()
	add_child(_hands)
	if UIManager.main != null:
		UIManager.main.controller.release()
	_hands.done.connect(_leave_corner)
	_hands.plan.connect(func():
		_leave_corner(_hands.cut.care(), false)
		plan.emit())
	_hands.open(view, stage, w, boxers, MINE, e.round_no)


func _leave_corner(care: Array, onward: bool) -> void:
	var worked := _hands.cut.worked
	_hands.close()
	remove_child(_hands)
	_hands.queue_free()
	_hands = null
	tended.emit(care if worked else [], onward)


## Um botão por cima da imagem: no pé para seguir a luta; `aside`, no alto à direita, fora do nome do vencedor, do locutor
## e das legendas da cerimônia.
func offer(items: Array, aside := false) -> void:
	if _foot != null:
		_foot.queue_free()
		_foot = null
	if items.is_empty():
		return
	var safe: Rect2 = UIManager.main.safe_margins() if UIManager.main != null else Rect2()
	_foot = UIKit.hbox(UITokens.S2)
	_foot.alignment = BoxContainer.ALIGNMENT_END if aside else BoxContainer.ALIGNMENT_CENTER
	_foot.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if aside else Control.PRESET_BOTTOM_WIDE)
	_foot.offset_left = UITokens.S3
	_foot.offset_right = -UITokens.S3 - safe.size.x
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if aside:
		_foot.offset_top = UITokens.S3 + safe.position.y
	else:
		_foot.offset_bottom = -UITokens.S3 - safe.size.y
		_foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for item: Array in items:
		var b := UIKit.button(I18n.t(String(item[0])), String(item[1]), item[2])
		b.custom_minimum_size.x = 0.0 if aside else 230.0
		b.modulate.a = 0.86 if aside else 1.0
		_foot.add_child(b)
	add_child(_foot)
