extends BaseScreen
## A promoção da luta vivida de dentro: ensaio do cartaz, treino aberto, coletiva, corte de peso, pesagem e encarada, em 3D e jogáveis.
## Monta o lugar atrás da cartela, entrega a cena para quem a conduz (`fightweek/act_*.gd`) e mostra o que ela deixou. As regras
## são de `athlete_promo.gd`. Parâmetros: {"step": passo}; sem ele, abre o próximo da agenda.
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Stage := preload("res://scripts/ui/fightweek/week_stage.gd")
const Wall := preload("res://scripts/ui/fightweek/week_wall.gd")
const Cast := preload("res://scripts/ui/fightweek/week_cast.gd")
const Sheet := preload("res://scripts/ui/fightweek/week_card.gd")
const Act := preload("res://scripts/ui/fightweek/week_act.gd")
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const ACTS := {
	"coletiva": "res://scripts/ui/fightweek/act_press.gd",
	"corte": "res://scripts/ui/fightweek/act_cut.gd",
	"pesagem": "res://scripts/ui/fightweek/act_scale.gd",
	"encarada": "res://scripts/ui/fightweek/act_stare.gd",
	"anuncio": "res://scripts/ui/fightweek/act_poster.gd",
	"treino_aberto": "res://scripts/ui/fightweek/act_open.gd",
}
const SETS := {"anuncio": "estudio", "treino_aberto": "tatame", "coletiva": "sala", "corte": "quarto", "pesagem": "palco", "encarada": "palco"}
const WEAR := {"estudio": "luta", "tatame": "treino", "sala": "treino", "quarto": "balanca", "palco": "balanca"}
const CROWD := [0.35, 0.60, 0.92, 1.18]

var _w: GameWorld
var _f: Fighter
var _b: Bout
var _step := ""
var _set := ""
var _view: View
var _stage: Stage
var _cast := {}
var _art := {}
var _act: Act
var _card: Sheet
var _veil: Control
var _jobs: Array = []
var _veil_t := 0.0
var _out := false ## a cartela está saindo
var _skip := Rect2()
var _skip_btn: Button


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	(get_node("Body") as Control).visible = false


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null or _view != null or not _jobs.is_empty():
		return
	_b = Camp.bout_of(_w, _f)
	var step := String(params.get("step", ""))
	if step == "":
		step = Promo.next(_w, _f)
	if _b == null or step == "" or not ACTS.has(step) or not ResourceLoader.exists(String(ACTS[step])):
		leave.call_deferred()
		return
	_open(step)


func on_show() -> void:
	super.on_show()
	AudioManager.music("", 1.2)


func on_hide() -> void:
	super.on_hide()
	AudioManager.crowd_stop(0.5)


func leave() -> void:
	if UIManager.current() == self and not UIManager.back():
		UIManager.switch_area("hub")


## Uma cena aberta pode ser largada: ela continua na agenda.
func editor_back() -> bool:
	return false


# --- Abrir ------------------------------------------------------------------------------------

func _open(step: String) -> void:
	_step = step
	_drop_act()
	if _veil == null:
		_veil = Control.new()
		_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_veil.mouse_filter = MOUSE_FILTER_STOP
		_veil.draw.connect(_paint_veil)
		add_child(_veil)
	_veil_t = 0.0
	_out = false
	_veil.visible = true
	_veil.modulate.a = 1.0
	_veil.queue_redraw()
	var kind := String(SETS[step])
	_jobs = []
	if kind != _set or _view == null:
		_jobs = [_make_set.bind(kind), _make_me.bind(String(WEAR[kind]))]
		if kind in ["sala", "palco", "estudio"]:
			_jobs.append(_make_rival.bind(String(WEAR[kind])))
		if kind in ["sala", "palco"]:
			_jobs.append(func() -> void: _cast["host"] = Cast.promoter(_view.room, _w, _w.event(_b.event_id), Promo.closed(_w, _b)))
		if kind == "palco" and Promo.size_of(_w, _b) >= 1 and _rich():
			_jobs.append(func() -> void: _cast["oficial"] = Cast.crew(_view.room, hash([_b.event_id, "oficial"]), "oficial"))
		if kind in ["quarto", "tatame"]:
			_jobs.append(func() -> void: _cast["coach"] = Cast.coach(_view.room, _w))
		if kind == "estudio":
			_jobs.append(func() -> void: _cast["foto"] = Cast.crew(_view.room, hash([_w.seed, "fotografo"]), "fotografo"))
	_jobs.append(_start)


func _rich() -> bool:
	return not OS.has_feature("mobile") and AppSettings.fight_quality >= 1


func _make_set(kind: String) -> void:
	if _view != null:
		_view.queue_free()
		_view = null
	_cast.clear()
	_set = kind
	var ev := _w.event(_b.event_id)
	var n := Promo.size_of(_w, _b)
	_stage = Stage.new()
	var led: Vector2 = Stage.LED[n]
	_art = Wall.make(self, _w, ev, _b, n, led.x / led.y)
	_view = View.new()
	add_child(_view)
	move_child(_view, 0)
	var data := {"n": n, "left": _art.left, "right": _art.right, "led": _art.tex, "logo": _art.logo, "kind": kind, "closed": Promo.closed(_w, _b), "seed": hash([_b.event_id, kind])}
	if kind == "estudio":
		# Papel de estúdio: cinza escuro com um toque da cor da noite.
		var hue: Color = _art.left
		data["paper"] = Color.from_hsv(hue.h, minf(hue.s, 0.30), 0.40)
	_view.build(func(place: Node3D) -> void: _stage.build(place, kind, data))
	_view.busy = true
	_view.near_ok = []
	# Ginásio tem luz branca de teto; só palco de verdade pinta os lados.
	var wash := 0.75 if n == 0 and kind in ["sala", "palco", "tatame"] else 0.0
	_view.mood({"estudio": "estudio", "quarto": "quarto"}.get(kind, "palco"), (_art.left as Color).lerp(Color.WHITE, wash), (_art.right as Color).lerp(Color.WHITE, wash))


func _make_me(wear: String) -> void:
	var me := Body.new()
	me.athlete(_view.room, _f, wear, _shade_of(_art.left, 0.16), _art.left)
	if wear == "treino" and _set == "tatame":
		me.gloves(true)
	me.lead = true
	_cast["me"] = me
	_view.put_hero(me, Vector2(-1.0, 0.0), 0.0)


func _make_rival(wear: String) -> void:
	var op := Body.new()
	Human3D.reduce = not _rich()
	op.athlete(_view.room, _w.fighter(_b.other(_f.id)), wear, _shade_of(_art.right, 0.13), _art.right)
	Human3D.reduce = false
	op.lead = true
	_cast["op"] = op


## Roupa escura puxada para a cor do lado, para ninguém sumir no fundo preto.
func _shade_of(c: Color, v: float) -> Color:
	return Color.from_hsv(c.h, minf(c.s, 0.45), v + 0.10)


func _start() -> void:
	for key: String in _cast:
		var b: RefCounted = _cast[key]
		b.lead = true
		b.will = Vector2.ZERO
		if key != "me" and b not in _view.people:
			_view.add_person(b, Vector2(0, -1.0), PI * 0.5)
	_view.near_ok = _cast.values()
	_act = (load(String(ACTS[_step])) as GDScript).new()
	_act.view = _view
	_act.stage = _stage
	_act.w = _w
	_act.f = _f
	_act.b = _b
	_act.o = _w.fighter(_b.other(_f.id))
	_act.ev = _w.event(_b.event_id)
	_act.n = Promo.size_of(_w, _b)
	_act.cast = _cast
	_act.art = _art
	_act.touch = OS.has_feature("mobile") or UIManager.main != null and DisplayServer.is_touchscreen_available()
	add_child(_act)
	_act.finished.connect(_done)
	move_child(_veil, -1)
	if _set in ["sala", "palco", "tatame"]:
		AudioManager.crowd_start(0.14 if Promo.closed(_w, _b) else float(CROWD[_act.n]))
	_act.begin()
	_add_skip()
	# O nome da cena fica mais um instante: o primeiro quadro de cada lugar monta material e sombra.
	_veil_t = 0.25
	_out = true


func _add_skip() -> void:
	if _skip_btn == null:
		_skip_btn = Button.new()
		_skip_btn.flat = true
		_skip_btn.focus_mode = FOCUS_NONE
		_skip_btn.text = I18n.t("Pular")
		_skip_btn.add_theme_font_override(&"font", Fonts.ui(700, 84))
		for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			_skip_btn.add_theme_color_override(key, Color(1, 1, 1, 0.62 if key == "font_color" else 1.0))
		_skip_btn.pressed.connect(_ask_skip)
		add_child(_skip_btn)
	_skip_btn.visible = true
	_place_skip()
	move_child(_skip_btn, -1)


func _place_skip() -> void:
	if _skip_btn == null:
		return
	var s := clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)
	_skip_btn.add_theme_font_size_override(&"font_size", roundi(19.0 * s))
	_skip_btn.size = Vector2(92.0, 48.0) * s
	_skip_btn.position = Vector2(size.x - 100.0 * s, 6.0 * s)


func _ask_skip() -> void:
	var step := _step
	UIManager.confirm(Promo.name_of(step), I18n.t("A equipe resolve por você, sem brilho. Dá para viver a próxima."), I18n.t("Pular"), func() -> void:
		Promo.skip(_w, _f, step)
		GameManager.save_now()
		_after(true))


func _drop_act() -> void:
	if _act != null:
		_act.queue_free()
		_act = null
	if _card != null:
		_card.queue_free()
		_card = null
	if _skip_btn != null:
		_skip_btn.visible = false


# --- Fechar -----------------------------------------------------------------------------------

func _done(r: Dictionary) -> void:
	# A encarada precisa saber do resultado antes de acabar (mão recusada, confusão): ela mesma fecha a conta.
	var out: Dictionary = r.out if r.has("out") else Promo.finish(_w, _f, _step, String(r.get("k", "")), float(r.get("s", 0.5)), float(r.get("mark", 0.0)))
	GameManager.save_now()
	if _skip_btn != null:
		_skip_btn.visible = false
	_card = Sheet.new()
	_card.step_name = Promo.name_of(_step)
	_card.head = String(r.get("head", ""))
	_card.news = String(r.get("news", out.text))
	_card.rows = (r.get("rows", []) as Array) + (out.rows as Array)
	_card.mark = float(r.get("mark", 0.0))
	_card.unit = String(r.get("unit", ""))
	_card.best = float(out.before)
	_card.record = bool(out.record)
	_card.stamp = String(r.get("said", ""))
	_card.touch = _act.touch if _act != null else true
	var next := Promo.next(_w, _f)
	_card.next_name = Promo.name_of(next) if next != "" and ACTS.has(next) else ""
	_card.go.connect(_after)
	add_child(_card)
	if bool(out.record):
		AudioManager.play("notify_good", -6.0)


func _after(onward: bool) -> void:
	var next := Promo.next(_w, _f)
	if onward and next != "" and ACTS.has(next):
		_open(next)
	else:
		_drop_act()
		leave()


# --- Quadro -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _jobs.is_empty():
		_veil_t += delta
		# Uma peça por quadro, com a cartela já pintada.
		if _veil_t > 0.06 and (_veil_t > 2.2 or _jobs.size() > 1 or (Body.studied(_f) and Body.studied(_w.fighter(_b.other(_f.id))))):
			var job: Callable = _jobs.pop_front()
			job.call()
		_veil.queue_redraw()
		return
	var step := minf(delta, 0.08)
	if _out and _veil.visible:
		_veil_t += delta
		_veil.modulate.a = 1.0 - smoothstep(0.55, 1.05, _veil_t)
		if _veil.modulate.a <= 0.01:
			_veil.visible = false
	if _stage != null:
		_stage.step(step)
	if _act != null and is_instance_valid(_act):
		_act.step(step)
	if _card != null and is_instance_valid(_card):
		_card.step(step)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place_skip()


## Cartela de abertura: o compromisso, o dia e contra quem.
func _paint_veil() -> void:
	var c := _veil
	var s := clampf(minf(c.size.x, c.size.y) / 600.0, 0.85, 1.9)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#0B0B0C"))
	var wide := minf(c.size.x - 48.0 * s, 860.0 * s)
	var x := 24.0 * s if c.size.y > c.size.x else 56.0 * s
	var y := c.size.y * 0.5 - 70.0 * s
	var rival := _w.fighter(_b.other(_f.id)) if _b != null else null
	var day := I18n.t(String(Promo.DAYS[Promo.day_of(_w, _b, _step)])) if Promo.DAY.has(_step) else GameWorld.week_text(_w.week)
	c.draw_string(Fonts.ui(700, 84), Vector2(x, y), day, HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(22.0 * s), Color(1, 1, 1, 0.7))
	PosterLabel.print_line(c, Rect2(x, y + 8.0 * s, wide, 84.0 * s), Promo.name_of(_step).to_upper(), roundi(82.0 * s), Color.WHITE, 112.0)
	if rival != null:
		PosterLabel.print_line(c, Rect2(x, y + 92.0 * s, wide, 42.0 * s), (I18n.t("contra %s") % rival.display_name()).to_upper(), roundi(34.0 * s), Color("#D20A0A").lightened(0.10), 100.0)
