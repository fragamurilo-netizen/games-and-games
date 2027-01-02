extends BaseScreen
## Depois da luta no Contender Series: a espera no vestiário, o presidente dizendo os nomes (`fightweek/act_names.gd`) e, para quem
## fica, o contrato na mesa e a foto do dia. Num aparelho sem bonecos a noite sai impressa na folha do cartaz e o contrato é o mesmo.
const Cs := preload("res://scripts/systems/athlete_contender.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Desk := preload("res://scripts/systems/scale_desk.gd")
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Cast := preload("res://scripts/ui/fightweek/week_cast.gd")
const Set := preload("res://scripts/ui/fightweek/contender_set.gd")
const Act := preload("res://scripts/ui/fightweek/act_names.gd")
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const Deal := preload("res://scripts/ui/create/contract_sheet.gd")
const Pen := preload("res://scripts/ui/create/sign_pad.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const Lens := preload("res://scripts/ui/gym3d/place_lens.gd")
const M := ArenaBowl.METER

var _w: GameWorld
var _f: Fighter
var _ev: FightEvent
var _b: Bout
var _view: View
var _set: Set
var _act: Act
var _cast := {}
var _jobs: Array = []
var _veil: Control
var _veil_t := 0.0
var _mode := "abre" ## abre, cena, papel, folha, foto, fim
var _skip: Button
var _sheet: Deal.Folder
var _body: VBoxContainer
var _foot: BoxContainer
var _pen: Pen
var _seal: Parts.Stamp
var _light: ColorRect
var _print: Deal.Print
var _go: Control
var _slide := 0.0
var _busy := false
var _debut := {}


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
	if _mode != "abre" or _veil != null or _f == null:
		return
	_ev = Cs.pending(_w, _f)
	if _ev == null:
		_exit.call_deferred()
		return
	_b = Cs.bout_of(_w, _ev, _f)
	Z.k = 1.0 if size.y > size.x else clampf(size.y / 752.0, 0.88, 1.5)
	_veil = Control.new()
	_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_veil.mouse_filter = MOUSE_FILTER_STOP
	_veil.draw.connect(_paint_veil)
	add_child(_veil)
	resized.connect(_arrange)
	if AppSettings.no_rigs:
		_paper()
		return
	_jobs = [_make_set, _make_me, _make_staff]
	for id: int in _guests():
		_jobs.append(_make_guest.bind(id))
	_jobs.append(_start)


func on_show() -> void:
	super.on_show()
	AudioManager.music("", 1.2)


func on_hide() -> void:
	super.on_hide()
	AudioManager.crowd_stop(0.5)


func editor_back() -> bool:
	match _mode:
		"folha":
			_ask_refuse()
			return true
		"fim":
			_exit()
			return true
	return _mode in ["cena", "foto"]


func _exit() -> void:
	if UIManager.current() == self:
		UIManager.goto("hub")


func _rich() -> bool:
	return not OS.has_feature("mobile") and AppSettings.fight_quality >= 1


# --- Montagem ------------------------------------------------------------------------------------

## Quem mais aparece de corpo inteiro: os que serão chamados, de quem lutou mais perto dele para trás.
func _guests() -> Array:
	var out: Array = ContenderSeries.order(_w, _ev).filter(func(id: int) -> bool: return id != _f.id)
	return out.slice(0, 4 if _rich() else (2 if AppSettings.fight_quality >= 1 else 1))


func _gold() -> Color:
	var look := Promotions.identity(_w, _ev)
	var c: Color = look.get("c1", Color("#C9A227"))
	return c.lightened(0.12)


func _make_set() -> void:
	_mode = "cena"
	var ident := Promotions.identity(_w, _ev)
	var when := ContenderSeries.temporada(_ev.week)
	var art := Set.wall(self, ident, ContenderSeries.nome(), I18n.t("Temporada %d, noite %d") % [when, maxi(1, ContenderSeries.noite(_ev.week))], _gold())
	_set = Set.new()
	_view = View.new()
	add_child(_view)
	move_child(_view, 0)
	var data := {"art": art, "gold": _gold(), "c1": ident.get("c1", Color("#C9A227")), "c2": Color("#F1F0EC")}
	_view.build(func(place: Node3D) -> void: _set.build(place, data))
	_view.busy = true
	_view.mood("palco", _gold(), Color("#BFD0E8"))


func _make_me() -> void:
	var me := Body.new()
	me.athlete(_view.room, _f, "treino", Color("#1A1C21"), _gold())
	_hurt(me, _f)
	_cast["me"] = me
	_view.put_hero(me, Vector2(-3.35, -2.96), PI * 0.5)


func _make_staff() -> void:
	_cast["coach"] = Cast.coach(_view.room, _w)
	_cast["boss"] = Cast.promoter(_view.room, _w, _ev, true)
	if _rich():
		_cast["host"] = Cast.crew(_view.room, hash([_ev.kind, "apresenta"]), "oficial")


func _make_guest(id: int) -> void:
	var c := Body.new()
	var who := _w.fighter(id)
	Human3D.reduce = not _rich()
	c.athlete(_view.room, who, "treino", Color("#22252B"), _gold())
	Human3D.reduce = false
	_hurt(c, who)
	_cast[id] = c


## O rosto de quem acabou de lutar: o que ele levou na cabeça vira inchaço e roxo, e a pele ainda está molhada.
func _hurt(c: Body, who: Fighter) -> void:
	var it: Bout = null
	for x: Bout in Card.bouts(_w, _ev):
		if x.has(who.id):
			it = x
	if it == null or c.rig == null:
		return
	var stats: Array = it.result.get("stats", [])
	var took := 0.0
	if stats.size() == 2:
		took = float((stats[1 if it.a == who.id else 0] as Dictionary).get("sig_land", 0))
	c.worn = {"sheen": 0.55, "bruise": clampf(took / 90.0, 0.0, 0.75), "swelling": clampf(took / 130.0 - 0.10, 0.0, 0.5)}
	c.mark_up()


func _start() -> void:
	for key: Variant in _cast:
		var c: Body = _cast[key]
		c.lead = true
		c.wait = Body.CALM
		if not key is String or key != "me":
			_view.add_person(c, Vector2(14.0, 3.0), 0.0)
	_view.near_ok = _cast.values()
	_act = Act.new()
	_act.view = _view
	_act.place = _set
	_act.w = _w
	_act.f = _f
	_act.b = _b
	_act.o = _w.fighter(_b.other(_f.id))
	_act.ev = _ev
	_act.n = 1
	_act.cast = _cast
	_act.me = _cast.me
	_act.coach = _cast.coach
	_act.boss = _cast.boss
	_act.host = _cast.get("host")
	for key: Variant in _cast:
		if key is int:
			_act.others[key] = _cast[key]
	_act.art = {"left": _gold(), "right": Color("#8FB2DE")}
	_act.touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	add_child(_act)
	_act.finished.connect(_heard)
	move_child(_veil, -1)
	_act.begin()
	_skip = Button.new()
	_skip.flat = true
	_skip.focus_mode = FOCUS_NONE
	_skip.text = I18n.t("Pular")
	_skip.add_theme_font_override(&"font", Fonts.ui(700, 84))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_skip.add_theme_color_override(key, Color(1, 1, 1, 0.62 if key == "font_color" else 1.0))
	_skip.pressed.connect(func() -> void: _heard({"ok": _mine_ok()}))
	add_child(_skip)
	_arrange()
	_veil_t = 0.3


func _mine_ok() -> bool:
	return bool(ContenderSeries.nota_de(_b, _f.id).get("ok", false))


## A resposta foi dada: contrato na mesa ou caminho de casa.
func _heard(r: Dictionary) -> void:
	if _mode != "cena":
		return
	if _skip != null:
		_skip.visible = false
	if _act != null:
		_act._over = true
		_act.visible = false
		_act.mouse_filter = MOUSE_FILTER_IGNORE
	if not bool(r.ok):
		Cs.done(_w, _ev)
		GameManager.rev += 1
		GameManager.save_now()
		_exit()
		return
	_open_folder()


# --- Sem bonecos ---------------------------------------------------------------------------------

func _paper() -> void:
	_mode = "papel"
	_veil.visible = false
	var back := ColorRect.new()
	back.color = Color("#0E0F12")
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
	v.add_theme_constant_override(&"separation", 16)
	add_child(v)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var page := ContenderKit.noite(_w, _ev, Callable(), Callable())
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(page)
	var go := Parts.Go.new()
	go.words = I18n.t("Assinar contrato") if _mine_ok() else I18n.t("Continuar")
	go.accessibility_name = go.words
	go.pressed.connect(func() -> void:
		AudioManager.click()
		if _mine_ok():
			v.visible = false
			_open_folder()
		else:
			Cs.done(_w, _ev)
			GameManager.save_now()
			_exit())
	v.add_child(go)


# --- O contrato ----------------------------------------------------------------------------------

func _open_folder() -> void:
	_mode = "folha"
	AudioManager.play("vento", -20.0)
	_light = ColorRect.new()
	_light.color = Color(1, 1, 1, 0)
	_light.mouse_filter = MOUSE_FILTER_IGNORE
	_light.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sheet = Deal.Folder.new()
	_sheet.title = I18n.t("Contrato de atleta")
	_sheet.house = Promotions.top_name()
	_sheet.number = I18n.t("%d lutas") % Promotions.CONTRACT
	add_child(_sheet)
	add_child(_light)
	var v := Parts.column(12)
	_sheet.box.add_child(v)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	_body = Parts.column(10)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_foot = Parts.row(12)
	v.add_child(_foot)
	_terms()
	_footer()
	_arrange()
	if _view != null:
		# Os dois ficam de pé do lado da mesa: ele lê, o presidente espera.
		var me: Body = _cast.me
		var boss: Body = _cast.boss
		me.place(Vector2(3.0, -1.35) * M, PI * 0.5 + 0.20)
		boss.place(Vector2(3.95, -1.60) * M, PI * 0.5 + 0.62)
		for c: Body in [me, boss]:
			c.will = Vector2.ZERO
			c.talk = 0.0
			c.perform("calmo" if c == me else "cruza", {"blind": true})
		for id: Variant in _cast:
			if id is int or id == "coach":
				(_cast[id] as Body).place(Vector2(14.0, 3.0) * M, 0.0)
		me.gaze = Vector3(3.0 * M, 0.9 * M, 0.2 * M)
		boss.gaze = me.head


func _terms() -> void:
	var full := _f.display_name()
	var wide := _wide()
	var row := Deal.Filled.new()
	row.label = I18n.t("Atleta")
	row.value = "%s, %s" % [full, _f.record_text()]
	_body.add_child(row)
	var at: Dictionary = ContenderSeries.nota_de(_b, _f.id).get("next", {})
	var first := Deal.Filled.new()
	first.label = I18n.t("Estreia")
	first.value = "%s, %s" % [GameWorld.fight_date_text(int(at.week)), String(at.city)] if not at.is_empty() else I18n.t("data a combinar")
	_body.add_child(first)
	var was := _b.purse_of(_f.id)
	var now := Matchmaker.purse(_w, _f, 2, false)
	var list := Parts.column(0)
	_body.add_child(list)
	var i := 0
	for one: Array in [[I18n.t("Luta"), ContenderSeries.nome(), Promotions.top_name()], [I18n.t("Bolsa"), Fmt.money(float(was.show)), Fmt.money(float(now.show))],
			[I18n.t("Vitória"), "+ " + Fmt.money(float(was.win)), "+ " + Fmt.money(float(now.win))], [I18n.t("Duração"), I18n.t("uma noite"), I18n.t("%d lutas") % Promotions.CONTRACT],
			[I18n.t("Outras ligas"), I18n.t("liberado"), I18n.t("só com autorização")]]:
		var s := Deal.Shift.new()
		s.label = one[0]
		s.old = one[1]
		s.now = one[2]
		s.wait = 0.5 + 0.28 * i
		i += 1
		list.add_child(s)
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(gap)
	var foot: BoxContainer = Parts.row(26) if wide else Parts.column(8)
	_body.add_child(foot)
	var boss := Desk.profile("ufc")
	var left := Deal.Signed.new()
	left.strokes = Pen.scribble(String(boss.name), int(boss.face))
	left.who = String(boss.name)
	left.size_flags_stretch_ratio = 0.5
	foot.add_child(left)
	_pen = Pen.new()
	_pen.custom_minimum_size.y = (132 if wide else 124) * Z.k
	_pen.size_flags_horizontal = SIZE_EXPAND_FILL
	_pen.label = full
	foot.add_child(_pen)
	_seal = Parts.Stamp.new()
	_seal.words = I18n.t("Contratado") if not _f.is_female() else I18n.t("Contratada")
	_seal.below = GameWorld.week_text(_w.week)
	_pen.add_child(_seal)
	_seal.size = Vector2(330, 112) * Z.k


func _footer() -> void:
	for one: Array in [[I18n.t("Recusar"), 0.5, _ask_refuse], [I18n.t("Assinar por mim"), 0.8, _auto_sign]]:
		var slip := Parts.Slip.new()
		slip.words = one[0]
		slip.accessibility_name = slip.words
		slip.size_flags_stretch_ratio = one[1]
		slip.pressed.connect(one[2])
		_foot.add_child(slip)
	var go := Parts.Go.new()
	go.words = I18n.t("Assinar")
	go.accessibility_name = go.words
	go.pressed.connect(_finish)
	_foot.add_child(go)
	if not DisplayServer.is_touchscreen_available():
		go.grab_focus.call_deferred()


func _ask_refuse() -> void:
	if _busy:
		return
	UIManager.confirm(I18n.t("Recusar o contrato?"), I18n.t("A proposta morre esta noite. Para ser chamado de novo, você vai ter que vencer lá fora.") if not _f.is_female() else I18n.t("A proposta morre esta noite. Para ser chamada de novo, você vai ter que vencer lá fora."), I18n.t("Recusar"), func() -> void:
		Cs.refuse(_w, _f, _ev)
		GameManager.rev += 1
		GameManager.save_now()
		_exit())


## A mesma letra de sempre: a da assinatura de profissional, se ele desenhou uma.
func _auto_sign() -> void:
	if _busy:
		return
	AudioManager.click()
	_pen.auto(_f.display_name(), absi(hash([_w.seed, _f.id])))
	var old: Array = Am.state(_w).get("sign_pro", [])
	if old.is_empty():
		old = Am.signed_pen(_w)
	if not old.is_empty():
		_pen.strokes = old.duplicate(true)


func _finish() -> void:
	if _busy:
		return
	if _pen.empty():
		_auto_sign()
		_busy = true
		await get_tree().create_timer(1.25 if Anim.on() else 0.1).timeout
	_busy = true
	_pen.editable = false
	AudioManager.play("click", -10.0)
	_seal.position = Vector2(_pen.size.x - _seal.size.x - 6.0, 2.0)
	_seal.hit()
	if _view != null:
		_view.kick_camera(0.5)
	_debut = Cs.accept(_w, _f, _ev)
	GameManager.rev += 1
	GameManager.save_now()
	AudioManager.react("aplauso", -12.0)
	await get_tree().create_timer(1.4 if Anim.on() else 0.3).timeout
	if is_inside_tree():
		_shoot_day()


# --- A foto ----------------------------------------------------------------------------------------

func _shoot_day() -> void:
	_sheet.visible = false
	_mode = "foto"
	if _view == null:
		_end(null)
		return
	_light.color.a = 1.0 if Anim.on() else 0.0
	var me: Body = _cast.me
	var boss: Body = _cast.boss
	var coach: Body = _cast.coach
	me.place(Vector2(2.62, -1.45) * M, PI * 0.5 - 0.10)
	boss.place(Vector2(3.46, -1.50) * M, PI * 0.5 + 0.18)
	coach.place(Vector2(1.84, -1.62) * M, PI * 0.5 - 0.22)
	me.perform("ergue", {})
	me.smile = 1.0
	boss.perform("calmo", {})
	boss.smile = 0.8
	coach.perform("calmo", {"blind": true})
	coach.smile = 0.8
	for c: Body in [me, boss, coach]:
		c.will = Vector2.ZERO
	_arrange()
	_look(true)
	if Anim.on():
		create_tween().tween_property(_light, "color:a", 0.0, 0.45)
	await get_tree().create_timer(1.8 if Anim.on() else 0.5).timeout
	if not is_inside_tree():
		return
	AudioManager.play("flash", -5.0)
	AudioManager.vibrate(30)
	var live := DisplayServer.get_name() != "headless"
	if live:
		await RenderingServer.frame_post_draw
	var img := _view._view.get_texture().get_image() if live else null
	if Anim.on():
		_light.color.a = 1.0
		create_tween().tween_property(_light, "color:a", 0.0, 0.5)
	_end(img)


func _end(img: Image) -> void:
	_mode = "fim"
	var k := Z.k
	var tall := size.y > size.x
	var frame := Vector2(minf(size.x - 64.0, 520.0) if tall else minf(size.x * 0.46, 620.0 * k), 0)
	frame.y = (frame.x - 30.0 * k) * (1.02 if tall else 0.80) + 67.0 * k
	_print = Deal.Print.new()
	if img != null and not img.is_empty():
		var full := Vector2(img.get_size())
		var ratio := 1.0 / 1.02 if tall else 1.25
		var area := _free()
		var high := minf(area.size.y * full.y, area.size.x * full.x / ratio)
		var cut := Rect2(area.get_center() * full - Vector2(high * ratio, high) * 0.5, Vector2(high * ratio, high)).intersection(Rect2(Vector2.ZERO, full))
		var small := img.get_region(Rect2i(cut))
		small.convert(Image.FORMAT_RGB8)
		if small.get_width() > 960:
			small.resize(960, roundi(960.0 * small.get_height() / small.get_width()), Image.INTERPOLATE_BILINEAR)
		_print.shot = ImageTexture.create_from_image(small)
		Feed.keep_photo(_w, _f, small, 1.0)
	_print.line = I18n.t("O dia do contrato, %s") % GameWorld.week_text(_w.week)
	_print.size = frame
	var top := maxf(24.0, (size.y - frame.y - 150.0 * k) * (0.40 if tall else 0.5))
	_print.position = Vector2((size.x - frame.x) * 0.5, top)
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.02, 0.025, 0.0)
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dark)
	move_child(dark, _light.get_index())
	if _print.shot == null:
		var poster := AthletePoster.of_athlete(_w, _f)
		poster.position = _print.position
		poster.size = _print.size
		_print = null
		add_child(poster)
		move_child(poster, _light.get_index())
	else:
		add_child(_print)
		move_child(_print, _light.get_index())
	create_tween().tween_property(dark, "color:a", 0.72, 0.5 if Anim.on() else 0.01)
	if _print != null:
		_print.drop()
	AudioManager.play("achievement", -7.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", roundi(12 * k))
	add_child(box)
	var line := Parts.words("", 23, Color(1, 1, 1, 0.96), 650.0)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.text = I18n.t("A estreia é em %s, daqui a %s.") % [String(_debut.city), Fmt.plural(int(_debut.week) - _w.week, "semana", "semanas")] if not _debut.is_empty() else I18n.t("A data da estreia sai nas próximas semanas.")
	line.custom_minimum_size.x = frame.x
	box.add_child(line)
	var go := Parts.Go.new()
	_go = go
	go.words = I18n.t("Voltar para casa")
	go.accessibility_name = go.words
	go.custom_minimum_size.x = frame.x
	go.pressed.connect(func() -> void:
		AudioManager.click()
		_exit())
	box.add_child(go)
	box.size = Vector2(frame.x, 0)
	box.position = Vector2((size.x - frame.x) * 0.5, top + frame.y + 24.0 * k)
	if not DisplayServer.is_touchscreen_available():
		go.grab_focus.call_deferred()


# --- Quadro --------------------------------------------------------------------------------------

func _wide() -> bool:
	return size.x > size.y * 1.05


func _sheet_rect() -> Rect2:
	if _wide():
		return Rect2(16, 14, clampf(size.x * 0.54, minf(size.x - 40.0, 600.0), 960.0), size.y - 28)
	var need := _sheet.wrap(_body.get_combined_minimum_size().y + 56.0 + 14.0)
	var top := clampf(size.y - need, size.y * 0.24, size.y * 0.46)
	return Rect2(0, roundf(top), size.x, size.y - roundf(top))


func _arrange() -> void:
	if _skip != null:
		var s := clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)
		_skip.add_theme_font_size_override(&"font_size", roundi(19.0 * s))
		_skip.size = Vector2(92.0, 48.0) * s
		_skip.position = Vector2(size.x - 100.0 * s, 6.0 * s)
	if _sheet == null or size.x < 4.0:
		return
	_sheet.flat = not _wide()
	var r := _sheet_rect()
	var k := smoothstep(0.0, 1.0, _slide)
	_sheet.position = r.position - (Vector2((1.0 - k) * (r.end.x + 40.0), 0) if _wide() else Vector2(0, -(1.0 - k) * (size.y - r.position.y + 40.0)))
	_sheet.size = r.size
	_sheet._fit()
	_sheet.visible = _slide > 0.01 and _mode == "folha"


## Onde o assunto cabe, em fração da tela.
func _free() -> Rect2:
	if _mode in ["foto", "fim"]:
		return Rect2(0.14, 0.05, 0.72, 0.90) if _wide() else Rect2(0.03, 0.16, 0.94, 0.62)
	var r := _sheet_rect()
	return Rect2(r.end.x / size.x + 0.015, 0.04, 1.0 - r.end.x / size.x - 0.03, 0.92) if _wide() else Rect2(0.02, 0.02, 0.96, r.position.y / size.y - 0.03)


func _look(cut := false) -> void:
	if _view == null:
		return
	var shot: Array
	if _mode in ["foto", "fim"]:
		shot = Lens.eye(_view.size, Vector3(2.66, 1.24, -1.5), Vector2(2.35, 1.55), Vector3(0.02, 0.0, 1.0), 28.0, _free(), 6.0)
	else:
		shot = Lens.eye(_view.size, Vector3(3.42, 1.40, -1.5), Vector2(1.72, 1.15), Vector3(0.05, 0.03, 1.0), 29.0, _free(), 6.2)
	_view.shot(shot[0], shot[1], shot[2], cut)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _veil == null:
		return
	if not _jobs.is_empty():
		_veil_t += delta
		if _veil_t > 0.06 and (_jobs.size() != 2 + _guests().size() or _veil_t > 2.2 or Body.studied(_f)):
			(_jobs.pop_front() as Callable).call()
		_veil.queue_redraw()
		return
	var step := minf(delta, 0.08)
	if _veil.visible and _mode != "papel":
		_veil_t += delta
		_veil.modulate.a = 1.0 - smoothstep(0.55, 1.05, _veil_t)
		_veil.visible = _veil.modulate.a > 0.01
	if _mode == "cena" and _act != null:
		_act.step(step)
	elif _set != null:
		_set.step(step)
	if _mode == "folha" and _slide < 1.0:
		_slide = 1.0 if AppSettings.reduce_motion else move_toward(_slide, 1.0, delta * 3.0)
		_arrange()
		_look(_slide <= 0.2 or AppSettings.reduce_motion)
	if _mode in ["foto", "fim"] and _view != null:
		for key: String in ["me", "boss", "coach"]:
			(_cast[key] as Body).gaze = _view.cam.position


## Cartela de abertura: a noite e o que falta ouvir.
func _paint_veil() -> void:
	var c := _veil
	var s := clampf(minf(c.size.x, c.size.y) / 600.0, 0.85, 1.9)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#0B0B0C"))
	var wide := minf(c.size.x - 48.0 * s, 860.0 * s)
	var x := 24.0 * s if c.size.y > c.size.x else 56.0 * s
	var y := c.size.y * 0.5 - 70.0 * s
	c.draw_string(Fonts.ui(700, 84), Vector2(x, y), I18n.t("Terça, %s") % _ev.city if _ev.weekday() == 1 else _ev.city, HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(22.0 * s), Color(1, 1, 1, 0.7))
	PosterLabel.print_line(c, Rect2(x, y + 8.0 * s, wide, 84.0 * s), I18n.t("Quem leva contrato?").to_upper(), roundi(78.0 * s), Color.WHITE, 112.0)
	PosterLabel.print_line(c, Rect2(x, y + 92.0 * s, wide, 42.0 * s), ContenderSeries.nome().to_upper(), roundi(34.0 * s), _gold(), 100.0)
