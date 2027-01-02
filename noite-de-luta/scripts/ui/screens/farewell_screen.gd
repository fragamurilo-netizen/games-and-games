extends BaseScreen
## Depois da última luta: a jaula ainda acesa, o microfone e as luvas no meio da lona (`fightweek/act_farewell.gd`). Quando ele
## sai, a carreira fecha e a página seguinte pergunta o que vem depois. Num aparelho sem bonecos, a despedida sai em cartaz.
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Cast := preload("res://scripts/ui/fightweek/week_cast.gd")
const Set := preload("res://scripts/ui/fightweek/farewell_set.gd")
const Act := preload("res://scripts/ui/fightweek/act_farewell.gd")
const Art := preload("res://scripts/ui/brand/competition_art.gd")

var _w: GameWorld
var _f: Fighter
var _view: View
var _set: Set
var _act: Act
var _cast := {}
var _jobs: Array = []
var _veil: Control
var _veil_t := 0.0
var _out := -1.0
var _skip: Button
var _done := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	(get_node("Body") as Control).visible = false


func refresh() -> void:
	if _veil != null:
		return
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null or _f.retired:
		(func() -> void:
			if UIManager.current() == self:
				UIManager.goto("hub")).call_deferred()
		return
	_veil = Control.new()
	_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_veil.mouse_filter = MOUSE_FILTER_STOP
	_veil.draw.connect(_paint_veil)
	add_child(_veil)
	resized.connect(_arrange)
	if AppSettings.no_rigs:
		_paper()
		return
	_jobs = [_make_set, _make_me, _make_rest, _start]


func on_show() -> void:
	super.on_show()
	AudioManager.music("", 1.2)


func on_hide() -> void:
	super.on_hide()
	AudioManager.crowd_stop(0.8)


func editor_back() -> bool:
	return not _done


func _rich() -> bool:
	return not OS.has_feature("mobile") and AppSettings.fight_quality >= 1


func _make_set() -> void:
	var ident := Art.ident_of(_w, _f)
	_set = Set.new()
	_view = View.new()
	add_child(_view)
	move_child(_view, 0)
	var logo := OrgMarks.logo(ident, true)
	var data := {"c1": ident.get("c1", Color("#B8141A")), "c2": ident.get("c2", Color.WHITE), "logo": logo, "rich": _rich()}
	_view.build(func(place: Node3D) -> void: _set.build(place, data))
	_view.busy = true
	_view.mood("arena", data.c1, Color("#BFD0E8"))


func _make_me() -> void:
	var me := Body.new()
	me.athlete(_view.room, _f, "luta")
	me.worn = {"sheen": 0.75, "bruise": 0.35, "swelling": 0.10}
	me.mark_up()
	_cast["me"] = me
	_view.put_hero(me, Vector2.ZERO, PI * 0.5)


func _make_rest() -> void:
	_cast["coach"] = Cast.coach(_view.room, _w)
	_cast["host"] = Cast.crew(_view.room, hash([_w.seed, "locutor"]), "oficial")


func _start() -> void:
	for key: String in _cast:
		var c: Body = _cast[key]
		c.lead = true
		c.wait = Body.CALM
		if key != "me":
			_view.add_person(c, Vector2(0, 30), 0.0)
	_view.near_ok = _cast.values()
	_act = Act.new()
	_act.view = _view
	_act.place = _set
	_act.w = _w
	_act.f = _f
	_act.b = _w.bout(int(Turns.state(_w).get("ultima", -1)))
	_act.cast = _cast
	_act.me = _cast.me
	_act.coach = _cast.coach
	_act.host = _cast.host
	_act.n = 2
	_act.art = {"left": Color("#E8E2D2"), "right": Color("#8FB2DE")}
	_act.touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	add_child(_act)
	_act.finished.connect(func(_r: Dictionary) -> void: _out = 0.0)
	move_child(_veil, -1)
	_act.begin()
	_skip = Button.new()
	_skip.flat = true
	_skip.focus_mode = FOCUS_NONE
	_skip.text = I18n.t("Pular")
	_skip.add_theme_font_override(&"font", Fonts.ui(700, 84))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_skip.add_theme_color_override(key, Color(1, 1, 1, 0.62 if key == "font_color" else 1.0))
	_skip.pressed.connect(func() -> void:
		if _out < 0.0:
			_out = 0.0)
	add_child(_skip)
	_arrange()
	_veil_t = 0.3


func _finish() -> void:
	if _done:
		return
	_done = true
	Turns.stop(_w, _f)
	GameManager.rev += 1
	GameManager.save_now()
	UIManager.replace("athlete_turn", {"parte": "depois"})


## Sem boneco: o cartaz dele, o que ele escolhe dizer e o fim.
func _paper() -> void:
	_veil.visible = false
	var back := ColorRect.new()
	back.color = Color("#0E0F12")
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var wide := size.x > size.y * 1.05
	var poster := AthletePoster.of_athlete(_w, _f)
	poster.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	poster.anchor_right = 0.5 if wide else 1.0
	poster.anchor_bottom = 1.0 if wide else 0.5
	poster.offset_left = 20
	poster.offset_top = 16
	poster.offset_right = -20
	poster.offset_bottom = -16
	add_child(poster)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.anchor_left = 0.5 if wide else 0.0
	v.anchor_top = 0.0 if wide else 0.5
	v.offset_left = 20
	v.offset_right = -20
	v.offset_top = 20
	v.offset_bottom = -24
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override(&"separation", 4)
	add_child(v)
	v.add_child(UIKit.label(Turns.bill(_w, _f), "Body", true))
	v.add_child(UIKit.gap(12))
	for row: Dictionary in Turns.farewells(_w, _f):
		var b := ProgrammeLine.make(String(row.t), "", func() -> void:
			Turns.speak(_w, _f, String(row.k))
			_finish())
		b.custom_minimum_size.y = 62
		v.add_child(b)


func _arrange() -> void:
	if _skip != null:
		var s := clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)
		_skip.add_theme_font_size_override(&"font_size", roundi(19.0 * s))
		_skip.size = Vector2(92.0, 48.0) * s
		_skip.position = Vector2(size.x - 100.0 * s, 6.0 * s)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _veil == null or _done or AppSettings.no_rigs:
		return
	if not _jobs.is_empty():
		_veil_t += delta
		if _veil_t > 0.06 and (_jobs.size() != 2 or _veil_t > 2.2 or Body.studied(_f)):
			(_jobs.pop_front() as Callable).call()
		_veil.queue_redraw()
		return
	var step := minf(delta, 0.08)
	if _out >= 0.0:
		_out += delta
		_veil.visible = true
		_veil.modulate.a = smoothstep(0.0, 0.9, _out)
		if _out > 1.1:
			_finish()
			return
	elif _veil.visible:
		_veil_t += delta
		_veil.modulate.a = 1.0 - smoothstep(0.55, 1.05, _veil_t)
		_veil.visible = _veil.modulate.a > 0.01
	if _act != null:
		_act.step(step)
	if _set != null:
		_set.step(step)


func _paint_veil() -> void:
	var c := _veil
	var s := clampf(minf(c.size.x, c.size.y) / 600.0, 0.85, 1.9)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#08080A"))
	if _out >= 0.0:
		return
	var wide := minf(c.size.x - 48.0 * s, 860.0 * s)
	var x := 24.0 * s if c.size.y > c.size.x else 56.0 * s
	var y := c.size.y * 0.5 - 60.0 * s
	c.draw_string(Fonts.ui(700, 84), Vector2(x, y), _f.display_name(), HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(22.0 * s), Color(1, 1, 1, 0.7))
	PosterLabel.print_line(c, Rect2(x, y + 8.0 * s, wide, 84.0 * s), I18n.t("A última").to_upper(), roundi(78.0 * s), Color.WHITE, 112.0)
