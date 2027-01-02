extends BaseScreen
## A promoção da luta para quem não está dentro dela (4.63): coletiva, pesagem, encarada e o anúncio dos contratos do Contender
## Series, em 3D, rodando sozinhos como na TV. Empresário, presidente e fã assistem; no modo atleta as mesmas cenas são jogáveis
## (`promo_screen.gd`). Cada cena está em `scripts/ui/promo/film_*.gd` e não decide nada: lê o que o mundo já resolveu.
##
## Parâmetros: {"event": id, "bout": id, "kind": "coletiva" | "pesagem" | "encarada" | "contratos"}. Tocar adianta a cena.
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Stage := preload("res://scripts/ui/fightweek/week_stage.gd")
const Wall := preload("res://scripts/ui/fightweek/week_wall.gd")
const Cast := preload("res://scripts/ui/fightweek/week_cast.gd")
const Act := preload("res://scripts/ui/fightweek/week_act.gd")
const Cage := preload("res://scripts/ui/promo/contract_set.gd")
const FILMS := {
	"coletiva": "res://scripts/ui/promo/film_press.gd",
	"pesagem": "res://scripts/ui/promo/film_scale.gd",
	"encarada": "res://scripts/ui/promo/film_stare.gd",
	"contratos": "res://scripts/ui/promo/film_contracts.gd",
}
const SETS := {"coletiva": "sala", "pesagem": "palco", "encarada": "palco", "contratos": "jaula"}
const NAMES := {"coletiva": "Coletiva", "pesagem": "Pesagem", "encarada": "Encarada", "contratos": "Contratos da noite"}
const WEAR := {"sala": "treino", "palco": "balanca"}
const CROWD := [0.35, 0.60, 0.92, 1.18]

var _w: GameWorld
var _ev: FightEvent
var _b: Bout
var _kind := ""
var _view: View
var _stage: RefCounted
var _cast := {}
var _art := {}
var _act: Act
var _veil: Control
var _jobs: Array = []
var _veil_t := 0.0
var _out := false ## a cartela está saindo
var _ending := -1.0
var _skip_btn: Button


## Abre a cena por cima da tela de agora. Devolve falso quando não há o que mostrar.
static func open(w: GameWorld, ev: FightEvent, b: Bout, kind: String) -> bool:
	if not ready_for(w, ev, b, kind):
		return false
	UIManager.push("film", {"event": ev.id, "bout": b.id, "kind": kind})
	return true


static func ready_for(w: GameWorld, ev: FightEvent, b: Bout, kind: String) -> bool:
	if w == null or ev == null or b == null or w.fighter(b.a) == null or w.fighter(b.b) == null:
		return false
	if kind == "pesagem" and (b.weigh.get("kg", []) as Array).size() < 2:
		return false
	return kind != "contratos" or not ContenderSeries.order(w, ev).is_empty()


## O que já dá para ver desta luta: [[cena, nome da linha]]. A coletiva e a encarada valem na semana da luta e depois dela; a pesagem,
## quando os dois subiram na balança.
static func week(w: GameWorld, ev: FightEvent, b: Bout) -> Array:
	var out: Array = []
	if w == null or not ready_for(w, ev, b, "encarada") or b.status not in ["marcada", "feita"]:
		return out
	if ev.week - w.week <= 0 and _size_of(ev, b) >= 1:
		out.append(["coletiva", I18n.t("Ver a coletiva")])
	if not (b.weigh.get("kg", []) as Array).is_empty():
		out.append(["pesagem", I18n.t("Ver a pesagem")])
	out.append(["encarada", I18n.t("Ver a encarada")])
	return out


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	(get_node("Body") as Control).visible = false


func refresh() -> void:
	_w = world()
	if _w == null or _view != null or not _jobs.is_empty():
		return
	_ev = _w.event(int(params.get("event", -1)))
	_b = _w.bout(int(params.get("bout", -1)))
	_kind = String(params.get("kind", ""))
	if not FILMS.has(_kind) or not ready_for(_w, _ev, _b, _kind):
		leave.call_deferred()
		return
	_open()


func on_show() -> void:
	super.on_show()
	AudioManager.music("", 1.2)


func on_hide() -> void:
	super.on_hide()
	AudioManager.crowd_stop(0.5)


func leave() -> void:
	if UIManager.current() == self and not UIManager.back():
		UIManager.switch_area("hub")


func editor_back() -> bool:
	return false


# --- Abrir ------------------------------------------------------------------------------------

func _size() -> int:
	return _size_of(_ev, _b) if _kind != "contratos" else 1


## O porte do palco, na mesma régua do modo atleta (`AthletePromo.size_of`).
static func _size_of(ev: FightEvent, b: Bout) -> int:
	var n := 2 if ev.tier >= 2 else (1 if ev.tier == 1 or b.lg != "" else 0)
	return mini(3, n + (1 if b.title or b.interim or b.main_event else 0))


func _rich() -> bool:
	return not OS.has_feature("mobile") and AppSettings.fight_quality >= 1


func _open() -> void:
	_veil = Control.new()
	_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_veil.mouse_filter = MOUSE_FILTER_STOP
	_veil.draw.connect(_paint_veil)
	add_child(_veil)
	var kind := String(SETS[_kind])
	_jobs = [_make_set.bind(kind)]
	if kind == "jaula":
		var ids: Array = ContenderSeries.order(_w, _ev)
		for i in ids.size():
			_jobs.append(_make_fighter.bind("c%d" % i, int(ids[i]), i))
		_jobs.append(func() -> void: _cast["repórter"] = Cast.crew(_view.room, hash([_ev.id, "reporter"]), "oficial"))
	else:
		_jobs.append(_make_fighter.bind("me", _b.a, 0))
		_jobs.append(_make_fighter.bind("op", _b.b, 1))
		if kind == "palco" and _size() >= 1 and _rich():
			_jobs.append(func() -> void: _cast["oficial"] = Cast.crew(_view.room, hash([_b.event_id, "oficial"]), "oficial"))
	_jobs.append(func() -> void: _cast["host"] = Cast.promoter(_view.room, _w, _ev))
	_jobs.append(_start)


func _make_set(kind: String) -> void:
	var n := _size()
	var led: Vector2 = Stage.LED[n]
	_art = Wall.make(self, _w, _ev, _b, n, led.x / led.y)
	_view = View.new()
	add_child(_view)
	move_child(_view, 0)
	var data := {"n": n, "left": _art.left, "right": _art.right, "led": _art.tex, "logo": _art.logo, "kind": kind, "seed": hash([_ev.id, kind]), "bare": _kind == "encarada"}
	if kind == "jaula":
		var cage := Cage.new()
		_stage = cage
		data["night"] = ContenderSeries.noite(_ev.week)
		data["season"] = ContenderSeries.temporada(_ev.week)
		data["ident"] = _art.ident
		_view.build(func(place: Node3D) -> void: cage.build(place, kind, data))
	else:
		var hall := Stage.new()
		_stage = hall
		_view.build(func(place: Node3D) -> void: hall.build(place, kind, data))
	_view.busy = true
	_view.near_ok = []
	var wash := 0.75 if n == 0 and kind != "jaula" else 0.0
	if kind == "jaula":
		_view.mood("palco", Color("#F2DFA6"), Color("#DCE6F6"))
	else:
		_view.mood("palco", (_art.left as Color).lerp(Color.WHITE, wash), (_art.right as Color).lerp(Color.WHITE, wash))


func _make_fighter(key: String, fid: int, i: int) -> void:
	var f := _w.fighter(fid)
	if f == null:
		return
	var who := Body.new()
	Human3D.reduce = i > 0 and not _rich()
	# No anúncio ninguém foi ao vestiário ainda: calção, e a camisa que a equipe trouxe para metade deles.
	var wear := String(WEAR.get(String(SETS[_kind]), "balanca" if hash([fid, _ev.id]) % 3 > 0 else "treino"))
	var tone: Color = _art.left if i % 2 == 0 else _art.right
	who.athlete(_view.room, f, wear, Color.from_hsv(tone.h, minf(tone.s, 0.45), 0.24), tone)
	Human3D.reduce = false
	who.lead = true
	_cast[key] = who


func _start() -> void:
	for key: String in _cast:
		var b: RefCounted = _cast[key]
		b.lead = true
		b.will = Vector2.ZERO
		if _view.hero == null:
			_view.put_hero(b, Vector2(-1.0, 0.0), 0.0)
		elif b not in _view.people:
			_view.add_person(b, Vector2(0, -1.0), PI * 0.5)
	_view.near_ok = _cast.values()
	_act = (load(String(FILMS[_kind])) as GDScript).new()
	_act.view = _view
	_act.stage = _stage
	_act.w = _w
	_act.f = _w.fighter(_b.a)
	_act.o = _w.fighter(_b.b)
	_act.b = _b
	_act.ev = _ev
	_act.n = _size()
	_act.cast = _cast
	_act.art = _art
	_act.touch = OS.has_feature("mobile")
	add_child(_act)
	_act.finished.connect(_done)
	move_child(_veil, -1)
	AudioManager.crowd_start(float(CROWD[_act.n]))
	_act.begin()
	_add_skip()
	_veil_t = 0.25
	_out = true


func _add_skip() -> void:
	_skip_btn = Button.new()
	_skip_btn.flat = true
	_skip_btn.focus_mode = FOCUS_NONE
	_skip_btn.text = I18n.t("Pular")
	_skip_btn.add_theme_font_override(&"font", Fonts.ui(700, 84))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_skip_btn.add_theme_color_override(key, Color(1, 1, 1, 0.62 if key == "font_color" else 1.0))
	_skip_btn.pressed.connect(leave)
	add_child(_skip_btn)
	_place_skip()


func _place_skip() -> void:
	if _skip_btn == null:
		return
	var s := clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)
	_skip_btn.add_theme_font_size_override(&"font_size", roundi(19.0 * s))
	_skip_btn.size = Vector2(92.0, 48.0) * s
	_skip_btn.position = Vector2(size.x - 100.0 * s, 6.0 * s)


func _done(_r: Dictionary) -> void:
	if _ending < 0.0:
		_ending = 0.0
		_skip_btn.visible = false
		_veil.visible = true
		_veil.modulate.a = 0.0
		_out = false
		_veil.queue_redraw()


# --- Quadro -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _jobs.is_empty():
		_veil_t += delta
		# Uma peça por quadro, com a cartela já pintada.
		if _veil_t > 0.06:
			var job: Callable = _jobs.pop_front()
			job.call()
		_veil.queue_redraw()
		return
	var step := minf(delta, 0.08)
	if _out and _veil != null and _veil.visible:
		_veil_t += delta
		_veil.modulate.a = 1.0 - smoothstep(0.55, 1.05, _veil_t)
		if _veil.modulate.a <= 0.01:
			_veil.visible = false
	if _stage != null:
		_stage.step(step)
	if _act != null and is_instance_valid(_act):
		_act.step(step)
	if _ending >= 0.0:
		_ending += delta
		_veil.modulate.a = smoothstep(0.0, 0.5, _ending)
		if _ending > 0.55:
			_ending = -9.0
			leave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place_skip()


## Cartela de abertura: o compromisso e quem está nele. No fim ela volta só como preto.
func _paint_veil() -> void:
	var c := _veil
	var s := clampf(minf(c.size.x, c.size.y) / 600.0, 0.85, 1.9)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#0B0B0C"))
	if _ending >= 0.0 or _ev == null:
		return
	var wide := minf(c.size.x - 48.0 * s, 900.0 * s)
	var x := 24.0 * s if c.size.y > c.size.x else 56.0 * s
	var y := c.size.y * 0.5 - 70.0 * s
	var title := RealOrgs.title_of(_w, _ev, false)
	c.draw_string(Fonts.ui(700, 84), Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(22.0 * s), Color(1, 1, 1, 0.7))
	PosterLabel.print_line(c, Rect2(x, y + 8.0 * s, wide, 84.0 * s), I18n.t(String(NAMES[_kind])).to_upper(), roundi(82.0 * s), Color.WHITE, 112.0)
	if _kind != "contratos":
		PosterLabel.print_line(c, Rect2(x, y + 92.0 * s, wide, 42.0 * s), ("%s × %s" % [_w.fighter(_b.a).short_name(), _w.fighter(_b.b).short_name()]).to_upper(), roundi(34.0 * s), Color("#D20A0A").lightened(0.10), 100.0)
