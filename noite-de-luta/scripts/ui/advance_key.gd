class_name AdvanceKey
extends Button
## A tecla do tempo da carreira: uma tira de fita vermelha na ponta da barra de áreas, em toda tela que
## mostra a barra. Diz o que vem agora (avançar, lutar, ir para a noite) e faz isso num toque, sem voltar
## ao Início. Uma tela que tenha um passo próprio devolve `{text, sub, go}` em `key()`.

const AWAIT := 132.0

## No alto da tela (PC) a fita sobra por baixo da barra; no pé, por cima.
var hangs := false
var _step := {}
var _down := 0.0
var _tw: Tween


func _init() -> void:
	name = "AdvanceKey"
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(AWAIT, 0)
	var bare := StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, bare)
	pressed.connect(_go)
	button_down.connect(_press.bind(1.0))
	button_up.connect(_press.bind(0.0))
	resized.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## O próximo passo do tempo para o papel do jogador. Vazio: não há o que avançar.
static func next(w: GameWorld, screen: BaseScreen = null) -> Dictionary:
	if w == null or w.user_team() == null:
		return {}
	if is_instance_valid(screen) and screen.has_method(&"key"):
		var own: Dictionary = screen.call(&"key")
		if not own.is_empty():
			return own
	match w.role:
		"presidente":
			return _president(w)
		"atleta":
			return _athlete(w)
	return _manager(w)


static func _forward(w: GameWorld) -> Dictionary:
	var d := GameWorld.date_of(w.week + 1)
	return {"id": "semana", "text": I18n.t("Avançar"), "full": I18n.t("Avançar semana"),
		"sub": I18n.t("até %s") % Fmt.date_short(int(d["day"]), int(d["month"])), "go": turn.bind(false)}


static func _manager(w: GameWorld) -> Dictionary:
	var bouts := Career.pending_user_bouts(w)
	if bouts.is_empty() or Assistant.on(w, "lutas"):
		return _forward(w)
	var b: Bout = bouts[0]
	return {"id": "luta", "text": I18n.t("Lutar"), "full": I18n.t("Ir para a luta"), "sub": I18n.t("Hoje"),
		"go": UIManager.push.bind("fight_plan", {"bout": b.id})}


static func _president(w: GameWorld) -> Dictionary:
	var night := Org.night_this_week(w)
	if night == null:
		return _forward(w)
	var urgent := FightWeek.pending(w, night)
	if not urgent.is_empty():
		var first: Dictionary = urgent[0]
		return {"id": "problema", "text": I18n.t("Resolver"), "full": I18n.t("Resolver problemas (%d)") % urgent.size(),
			"sub": Fmt.plural(urgent.size(), "problema", "problemas"),
			"go": func(): WeekKit.open_incident(w, first, func(): UIManager.refresh_current())}
	return {"id": "noite", "text": I18n.t("A noite"), "full": I18n.t("Ir para a noite"), "sub": I18n.t("Hoje"),
		"go": UIManager.push.bind("night", {"id": night.id})}


static func _athlete(w: GameWorld) -> Dictionary:
	var mine := w.user_fighters()
	if mine.is_empty() or (mine[0] as Fighter).retired:
		return {}
	if not Career.pending_user_bouts(w).is_empty():
		return {"id": "luta", "text": I18n.t("Lutar"), "full": I18n.t("Plano de luta"), "sub": I18n.t("Hoje"), "go": _athlete_step.bind(&"_fight")}
	var step := _forward(w)
	step["go"] = _athlete_step.bind(&"_advance")
	return step


## A carreira de atleta confere propostas e decisões antes de virar a semana: quem faz isso é a tela dela.
static func _athlete_step(what: StringName) -> void:
	if not UIManager.current().has_method(what):
		UIManager.switch_area("hub")
	if UIManager.current().has_method(what):
		UIManager.current().call(what)


## Fecha a semana de onde o jogador estiver e mostra o Início com o que mudou. `many` adianta até a próxima
## luta ou decisão.
static func turn(many: bool) -> void:
	await DashKit.close_week(UIManager.current(), many)


func sync(w: GameWorld, screen: BaseScreen) -> void:
	_step = next(w, screen)
	visible = not _step.is_empty()
	accessibility_name = String(_step.get("full", ""))
	tooltip_text = accessibility_name
	queue_redraw()


func _go() -> void:
	if GameManager.turning or not _step.has("go"):
		return
	Sfx.click()
	(_step["go"] as Callable).call()


func _press(to: float) -> void:
	if _tw != null:
		_tw.kill()
	if not Anim.on():
		_down = to
		queue_redraw()
		return
	_tw = create_tween()
	_tw.tween_method(func(v: float):
		_down = v
		queue_redraw(), _down, to, 0.06 if to > 0.0 else 0.12)


func _draw() -> void:
	if size.x < 20.0 or _step.is_empty():
		return
	# A fita passa um pouco do alto da barra: está colada por cima dela, não encaixada nela.
	var over := 7.0 - 3.0 * _down
	var r := Rect2(0.0, 0.0 if hangs else -over, size.x, size.y + over)
	TapeBox.paint(get_canvas_item(), r, UIColors.L_RED.darkened(0.18 * _down), 9.0)
	var sub := String(_step.get("sub", ""))
	var pad := 15.0
	var words := String(_step.get("text", "")).to_upper()
	var tall := clampi(int(r.size.y * 0.42), 24, 40)
	var mid := r.get_center().y - (9.0 if sub != "" else 0.0)
	PosterLabel.print_line(self, Rect2(pad, mid - tall * 0.5, size.x - pad * 2.0, tall), words, tall, Color.WHITE, 104.0, HORIZONTAL_ALIGNMENT_CENTER)
	if sub != "":
		var font := Fonts.cut(640.0, 88.0)
		var px := 17
		while px > 12 and font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 22.0:
			px -= 1
		draw_string(font, Vector2(8.0, mid + tall * 0.5 + 13.0), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, px, Color(1, 1, 1, 0.88))
	if has_focus():
		draw_rect(r.grow(-3.0), Color.WHITE, false, 3.0)
