extends BaseScreen
## Virar profissional: a conversa com o treinador no canto em que ele preencheu a ficha, o contrato na pasta de couro, a
## assinatura ao lado da primeira e a foto de quem agora luta por bolsa. Assinou, acabou o amador.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Talk := preload("res://scripts/ui/gym3d/talk_box.gd")
const Lens := preload("res://scripts/ui/gym3d/place_lens.gd")
const Enroll := preload("res://scripts/ui/create/place_enroll.gd")
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const Deal := preload("res://scripts/ui/create/contract_sheet.gd")
const Pen := preload("res://scripts/ui/create/sign_pad.gd")
const Wall := preload("res://scripts/ui/amateur/wall_parts.gd")
const Art := preload("res://scripts/ui/amateur/medal_art.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const M := ArenaBowl.METER
## Onde cada um fica: o atleta e o técnico para conversar, e a família perto da porta.
const KIN := Vector2(1.72, -1.28)
## De onde o técnico vê o atleta assinar.
const ASIDE := Vector2(-0.16, -2.86)

var _w: GameWorld
var _f: Fighter
var _mode := "conversa" ## conversa, folha, foto, fim
var _view: View
var _room: Enroll
var _coach: Body
var _kin: Body
var _kin_row := {}
var _talk: Talk
var _sheet: Deal.Folder
var _body: VBoxContainer
var _foot: BoxContainer
var _pen: Pen
var _seal: Parts.Stamp
var _records: Deal.Records
var _light: ColorRect
var _print: Deal.Print
var _go: Control
var _line: Label
var _slide := 0.0 ## 1 com a pasta aberta na tela
var _asked: Array = []
var _steps: Array = []
var _step_t := 0.0
var _refit := 0
var _busy := false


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
	if _f == null or _view != null:
		return
	if not Am.on(_w):
		UIManager.back.call_deferred()
		return
	Z.k = 1.0 if size.y > size.x else clampf(size.y / 752.0, 0.88, 1.5)
	_build()


func on_show() -> void:
	super.on_show()
	AudioManager.screen_changed("place")


func key() -> Dictionary:
	return {}


func editor_back() -> bool:
	match _mode:
		"conversa":
			_mode = "fora"
			_talk._done = Callable()
			_talk.close()
			return false
		"folha":
			if _busy:
				return true
			_open_talk()
			return true
		"foto":
			return true
		"fim":
			_leave()
			return true
	return false


# --- Montagem ------------------------------------------------------------------------------------

func _build() -> void:
	var t := Day.home(_w)
	var c1 := t.color1 if t != null else Color("#3B4A5C")
	var c2 := t.color2 if t != null else Color("#F1F0EC")
	_view = View.new()
	add_child(_view)
	_room = Enroll.new()
	var hung: Array = _medals().map(func(m: Array) -> Array: return [m[2], _ribbon(String(m[1]))])
	var data := {"short": t.short if t != null else "", "clock": "19:20", "wins": 0, "c1": c1, "c2": c2, "medals": hung}
	_view.build(func(place: Node3D) -> void: _room.build(place, data))
	_view.busy = true
	_view.mood("estudio", Color("#FFC98A"), Color("#A9C4E6"))
	_room.put_home(Am.home_city(_w, _f), _f.nation)
	_view.put_hero(_dressed("treino"), Enroll.HERO, (Enroll.COACH - Enroll.HERO).angle())
	_view.hero.wait = Body.CALM
	_view.hero.lead = true
	var c := Day.coach(_w)
	_coach = Body.new()
	Human3D.reduce = AppSettings.fight_quality < 1
	_coach.person(_view.room, {"seed": int(c.face), "ethnic": int(c.eth), "age": int(c.age), "fem": int(c.get("fem", 0)), "name": String(c.name)}, "tecnico", c1, c2)
	_coach.role = "tecnico"
	_coach.wait = Body.CALM
	_view.add_person(_coach, Enroll.COACH, (Enroll.HERO - Enroll.COACH).angle())
	_coach.lead = true
	_make_kin(c1)
	Human3D.reduce = false
	_light = ColorRect.new()
	_light.color = Color(1, 1, 1, 0)
	_light.mouse_filter = MOUSE_FILTER_IGNORE
	_light.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sheet = Deal.Folder.new()
	_sheet.title = I18n.t("Contrato profissional")
	_sheet.house = Day.gym_name(_w)
	_sheet.number = "%s %04d" % [I18n.t("Nº"), 100 + absi(hash([_w.seed, _f.id, "contrato"])) % 9000]
	_sheet.visible = false
	add_child(_sheet)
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
	add_child(_light)
	_talk = Talk.new()
	_talk.touch = _finger()
	add_child(_talk)
	_talk.speaking.connect(func(on: bool, mine: bool) -> void:
		_coach.talk = 1.0 if on and not mine else 0.0
		_view.hero.talk = 1.0 if on and mine else 0.0)
	resized.connect(_arrange)
	_arrange()
	_look(true)
	_open_talk()


func _dressed(wear: String) -> Body:
	var t := Day.home(_w)
	var b := Body.new()
	b.athlete(_view.room, _f, wear, Color("#16181D"), t.color1 if t != null else Color("#3B4A5C"), t.short if t != null else "")
	return b


## Quem da família veio: o mais próximo, se for adulto e o vínculo não estiver quebrado.
func _make_kin(c1: Color) -> void:
	var rows := People.kin(_w)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.bond) > float(b.bond))
	for p: Dictionary in rows:
		if People.age(_w, p) >= 18 and p.has("face"):
			_kin_row = p
			break
	if _kin_row.is_empty() or float(_kin_row.bond) < 45.0 or (OS.has_feature("mobile") and AppSettings.fight_quality <= 0):
		return
	_kin = Body.new()
	Human3D.reduce = true
	_kin.person(_view.room, {"seed": int(_kin_row.face), "ethnic": int(_kin_row.get("eth", _f.eth)), "age": People.age(_w, _kin_row), "fem": int(_kin_row.get("fem", 0)), "name": String(_kin_row.name)}, "casa", c1.lerp(Color("#8FA3B5"), 0.6))
	_kin.role = "familia"
	_kin.wait = Body.CALM
	_view.add_person(_kin, KIN, (Enroll.HERO - KIN).angle())
	_kin.lead = true
	_kin.perform("calmo")


## As melhores medalhas, da mais pesada para a mais leve.
func _medals() -> Array:
	var rows: Array = (_f.vida.get("medalhas", []) as Array).duplicate()
	var big := ["mun", "cont", "nac", "est", "copa", "inter"]
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		var x := big.find(String(a[1])) * 3 + int(a[2])
		var y := big.find(String(b[1])) * 3 + int(b[2])
		return x < y if x != y else int(a[0]) > int(b[0]))
	return rows


static func _ribbon(kind: String) -> Color:
	return Art.tape(kind, Color(String((Wall.LOOKS[kind] as Array)[1])))


func _finger() -> bool:
	return DisplayServer.is_touchscreen_available()


# --- Conversa ------------------------------------------------------------------------------------

func _say(rows: Array) -> Array:
	return rows.map(func(t: String) -> String: return Pedidos.gender(_f, I18n.t(t)))


func _open_talk() -> void:
	var back := _mode == "folha"
	_mode = "conversa"
	_arrange()
	_look()
	_view.hero.perform("calmo")
	_coach.will = Vector2.ZERO
	_coach.place(Enroll.COACH * M, (Enroll.HERO - Enroll.COACH).angle() + 0.30)
	_coach.perform("cruza", {"blind": true}, true)
	var c := Day.coach(_w)
	var lines: Array = []
	if not back:
		lines = _say(Book.PRO["lembra" if not Am.signed_pen(_w).is_empty() else "abre"]).slice(0, 1)
		lines.append(Am.coach_words(_w, _f))
	_talk.open({"name": String(c.name), "role": "Treinadora" if int(c.get("fem", 0)) == 1 else "Treinador", "lines": lines, "options": _options()}, _answer, _end_talk)


func _options() -> Array:
	var out: Array = []
	for k: String in Book.PRO_ASK:
		if k in _asked or (k == "casa" and _kin_row.is_empty()):
			continue
		out.append({"k": k, "t": I18n.t(String(Book.PRO_ASK[k]))})
	return out


func _answer(k: String) -> Dictionary:
	match k:
		"vai":
			_mode = "folha"
			return {"lines": _say(Book.PRO.vai), "options": []}
		"nao":
			_mode = "fora"
			return {"lines": _say(Book.PRO.nao), "options": []}
		"casa":
			_asked.append(k)
			var b := float(_kin_row.bond)
			var who := (I18n.t("Sua %s") if int(_kin_row.get("fem", 0)) == 1 or String(_kin_row.k) == "casa" else I18n.t("Seu %s")) % I18n.t(People.role_name(_kin_row)).to_lower()
			var rows := _say(Book.PRO["perto" if b >= 62.0 else ("meio" if b >= 40.0 else "longe")])
			return {"lines": rows.map(func(t: String) -> String: return t.replace("#quem", who)), "options": _options()}
	_asked.append(k)
	return {"lines": _say(Book.PRO[k]), "options": _options()}


func _end_talk() -> void:
	if _mode == "folha":
		_fill()
		_arrange()
		_look()
	elif _mode == "fora":
		_exit()


# --- A pasta ---------------------------------------------------------------------------------------

func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _fill() -> void:
	_clear(_body)
	_clear(_foot)
	_refit = 3
	AudioManager.play("vento", -20.0)
	var full := _f.display_name()
	var wide := _wide()
	var name_row := Deal.Filled.new()
	name_row.label = I18n.t("Atleta")
	name_row.value = I18n.t("%s, %d anos, %s") % [full, _w.age_of(_f), Am.home_city(_w, _f)]
	_body.add_child(name_row)
	_records = Deal.Records.new()
	_records.was = Am.record_text(_f)
	_records.fresh = "0-0"
	_body.add_child(_records)
	var rows := _medals()
	if not rows.is_empty() and (wide or size.y > 1200.0):
		var shelf := Deal.Medals.new()
		shelf.rows = rows
		_body.add_child(shelf)
	var p := Am.debut_purse(_w, _f)
	var i := 0
	var list := Parts.column(0)
	_body.add_child(list)
	for one: Array in [[I18n.t("Luta"), I18n.t("3 rounds de 3 min"), I18n.t("3 rounds de 5 min")], [I18n.t("Caneleira"), I18n.t("obrigatória"), I18n.t("sem")],
			[I18n.t("Cotovelo"), I18n.t("proibido"), I18n.t("vale")], [I18n.t("Prêmio"), I18n.t("medalha"), "%s + %s" % [Fmt.money(float(p.show)), Fmt.money(float(p.win))]]]:
		var s := Deal.Shift.new()
		s.label = one[0]
		s.old = one[1]
		s.now = one[2]
		s.wait = 0.55 + 0.30 * i
		i += 1
		list.add_child(s)
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(gap)
	# No computador as assinaturas antigas ficam ao lado da linha nova; no celular, em cima dela.
	var foot: BoxContainer = Parts.row(26) if wide else Parts.column(8)
	_body.add_child(foot)
	var old: BoxContainer = Parts.column(4) if wide else Parts.row(22)
	old.size_flags_stretch_ratio = 0.46
	foot.add_child(old)
	var c := Day.coach(_w)
	var boss := Deal.Signed.new()
	boss.strokes = Pen.scribble(String(c.name), int(c.face))
	boss.who = String(c.name)
	old.add_child(boss)
	var first := Am.signed_pen(_w)
	if not first.is_empty():
		var was := Deal.Signed.new()
		was.strokes = first
		was.tint = Color(Parts.PEN, 0.72)
		was.who = I18n.t("Na matrícula, %s") % GameWorld.week_text(int(Am.state(_w).from))
		old.add_child(was)
	if wide:
		for one: Control in old.get_children():
			one.custom_minimum_size.y = 64 * Z.k
	_pen = Pen.new()
	_pen.custom_minimum_size.y = (132 if wide else 124) * Z.k
	_pen.size_flags_horizontal = SIZE_EXPAND_FILL
	_pen.label = full
	foot.add_child(_pen)
	_seal = Parts.Stamp.new()
	_seal.words = I18n.t("Profissional")
	_seal.below = GameWorld.week_text(_w.week)
	_pen.add_child(_seal)
	_seal.size = Vector2(330, 112) * Z.k
	_footer()


func _footer() -> void:
	var back := Parts.Arrow.new()
	back.accessibility_name = I18n.t("Voltar")
	back.pressed.connect(func() -> void:
		AudioManager.click()
		editor_back())
	_foot.add_child(back)
	var wipe := Parts.Slip.new()
	wipe.words = I18n.t("Limpar")
	wipe.accessibility_name = wipe.words
	wipe.size_flags_stretch_ratio = 0.5
	wipe.pressed.connect(func() -> void:
		AudioManager.click()
		_pen.wipe())
	_foot.add_child(wipe)
	var auto := Parts.Slip.new()
	auto.words = I18n.t("Assinar por mim")
	auto.accessibility_name = auto.words
	auto.size_flags_stretch_ratio = 0.78
	auto.pressed.connect(_auto_sign)
	_foot.add_child(auto)
	var go := Parts.Go.new()
	go.words = I18n.t("Assinar")
	go.accessibility_name = go.words
	go.pressed.connect(_finish)
	_foot.add_child(go)
	if not _finger():
		(func() -> void:
			if is_instance_valid(go) and go.is_inside_tree():
				go.grab_focus()).call_deferred()


## A mesma assinatura da matrícula, se ele desenhou uma. Sem ela, sai do nome.
func _auto_sign() -> void:
	if _busy:
		return
	var first := Am.signed_pen(_w)
	_pen.auto(_f.display_name(), absi(hash([_w.seed, _f.id])))
	if not first.is_empty():
		_pen.strokes = first.duplicate(true)


## Assina, carimba e vira a página da vida.
func _finish() -> void:
	if _busy:
		return
	_busy = true
	_pen.editable = false
	if _pen.empty():
		_busy = false
		_auto_sign()
		_busy = true
		await get_tree().create_timer(1.25 if Anim.on() else 0.1).timeout
	_records.seal()
	AudioManager.play("click", -10.0)
	await get_tree().create_timer(0.55 if Anim.on() else 0.1).timeout
	_seal.position = Vector2(_pen.size.x - _seal.size.x - 6.0, 2.0)
	_seal.hit()
	_view.kick_camera(0.5)
	Am.state(_w)["sign_pro"] = _pen.strokes.duplicate(true)
	Am.turn_pro(_w, _f)
	GameManager.rev += 1
	GameManager.save_now()
	AudioManager.react("aplauso", -12.0)
	await get_tree().create_timer(1.35 if Anim.on() else 0.3).timeout
	if is_inside_tree():
		_shoot_day()


# --- A foto ------------------------------------------------------------------------------------------

## De calção e luva, na frente da régua, com o técnico do lado: a primeira foto de profissional.
func _shoot_day() -> void:
	_mode = "foto"
	_light.color.a = 1.0 if Anim.on() else 0.0
	_sheet.visible = false
	_slide = 0.0
	var was := _view.hero
	_view.hero = _dressed("luta")
	was.leave()
	_view.hero.lead = true
	_view.hero.wait = Body.CALM
	_view.hero.place(Enroll.HERO * M, PI * 0.5)
	_coach.will = Vector2.ZERO
	_coach.place(Vector2(-0.24, -2.80) * M, PI * 0.5 - 0.14)
	_coach.perform("cruza", {"blind": true})
	if _kin != null:
		_kin.place(Vector2(1.42, -2.78) * M, PI * 0.5 + 0.18)
		_kin.perform("calmo")
	_arrange()
	_look(true)
	if Anim.on():
		create_tween().tween_property(_light, "color:a", 0.0, 0.45)
	_steps = [["guarda", {}, 0.35], ["golpe", {"k": "jab"}, 0.36], ["golpe", {"k": "direto"}, 0.42], ["golpe", {"k": "gancho"}, 0.62], ["guarda", {}, 9.0]]
	_step_t = 0.0
	await get_tree().create_timer(2.5 if Anim.on() else 0.5).timeout
	if not is_inside_tree():
		return
	AudioManager.play("flash", -5.0)
	AudioManager.vibrate(30)
	await RenderingServer.frame_post_draw if DisplayServer.get_name() != "headless" else get_tree().process_frame
	var img := _view._view.get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	if Anim.on():
		_light.color.a = 1.0
		create_tween().tween_property(_light, "color:a", 0.0, 0.5)
	_reveal(img)


## A foto revelada, com a data à caneta, e o telefone que já tocou.
func _reveal(img: Image) -> void:
	_mode = "fim"
	var tall := size.y > size.x
	var frame := Vector2(minf(size.x - 64.0, 520.0), 0) if tall else Vector2(minf(size.x * 0.46, 620.0 * Z.k), 0)
	var hole := frame.x - 30.0 * Z.k
	frame.y = hole * (1.02 if tall else 0.80) + 67.0 * Z.k
	if img != null and not img.is_empty():
		var area := _free()
		var full := Vector2(img.get_size())
		var mid := area.get_center() * full
		var ratio := 1.0 / 1.02 if tall else 1.25
		var high := minf(area.size.y * full.y, area.size.x * full.x / ratio)
		var cut := Rect2(mid - Vector2(high * ratio, high) * 0.5, Vector2(high * ratio, high)).intersection(Rect2(Vector2.ZERO, full))
		var small := img.get_region(Rect2i(cut))
		small.convert(Image.FORMAT_RGB8)
		if small.get_width() > 960:
			small.resize(960, roundi(960.0 * small.get_height() / small.get_width()), Image.INTERPOLATE_BILINEAR)
		_print = Deal.Print.new()
		_print.shot = ImageTexture.create_from_image(small)
		Feed.keep_photo(_w, _f, small, 1.0)
	else:
		_print = Deal.Print.new()
	_print.line = I18n.t("Primeiro dia de profissional, %s") % GameWorld.week_text(_w.week)
	_print.size = frame
	var k := Z.k
	_print.position = Vector2((size.x - frame.x) * 0.5, maxf(24.0, (size.y - frame.y - 150.0 * k) * (0.40 if tall else 0.5)))
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.02, 0.025, 0.0)
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dark.mouse_filter = MOUSE_FILTER_STOP
	add_child(dark)
	move_child(dark, _light.get_index())
	add_child(_print)
	move_child(_print, _light.get_index())
	create_tween().tween_property(dark, "color:a", 0.72, 0.5 if Anim.on() else 0.01)
	_print.drop()
	AudioManager.play("achievement", -7.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", roundi(12 * k))
	add_child(box)
	_line = Parts.words("", 23, Color(1, 1, 1, 0.96), 650.0)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var said := _say(Book.PRO.feito)
	_line.text = "%s: %s" % [People.first({"name": String(Day.coach(_w).name)}), String(said[absi(hash([_w.seed, _w.week])) % said.size()])]
	_line.custom_minimum_size.x = frame.x
	box.add_child(_line)
	var go := Parts.Go.new()
	_go = go
	go.words = I18n.t("Ver a primeira proposta") if not Mode.offers(_w, _f).is_empty() else I18n.t("Continuar")
	go.accessibility_name = go.words
	go.custom_minimum_size.x = frame.x
	go.pressed.connect(_leave)
	box.add_child(go)
	box.size = Vector2(frame.x, 0)
	box.position = Vector2(_print.position.x, _print.position.y + frame.y + 24.0 * k)
	if not _finger():
		go.grab_focus.call_deferred()


func _leave() -> void:
	if _busy and _mode != "fim":
		return
	AudioManager.click()
	var seen := not Mode.offers(_w, _f).is_empty()
	UIManager.goto("hub")
	if seen:
		UIManager.push("athlete_phone")


func _exit() -> void:
	if not UIManager.back():
		UIManager.goto("hub")


# --- Quadro ------------------------------------------------------------------------------------------

func _wide() -> bool:
	return size.x > size.y * 1.05


func _sheet_rect() -> Rect2:
	if _wide():
		var w := clampf(size.x * 0.54, minf(size.x - 40.0, 600.0), 960.0)
		return Rect2(16, 14, w, size.y - 28)
	var need := _sheet.wrap(_body.get_combined_minimum_size().y + 56.0 + 14.0) if _body != null else size.y * 0.6
	var top := clampf(size.y - need, size.y * 0.24, size.y * 0.46)
	return Rect2(0, roundf(top), size.x, size.y - roundf(top))


func _arrange() -> void:
	if _sheet == null or size.x < 4.0:
		return
	_sheet.flat = not _wide()
	var r := _sheet_rect()
	var k := smoothstep(0.0, 1.0, _slide)
	_sheet.position = r.position - (Vector2((1.0 - k) * (r.end.x + 40.0), 0) if _wide() else Vector2(0, -(1.0 - k) * (size.y - r.position.y + 40.0)))
	_sheet.size = r.size
	_sheet._fit()
	_sheet.visible = _slide > 0.01
	var stage := _stage()
	_view.set_anchors_preset(PRESET_TOP_LEFT)
	_view.position = stage.position
	_view.size = stage.size


func _clear_of_sheet() -> Rect2:
	var r := _sheet_rect()
	return Rect2(r.end.x, 0, size.x - r.end.x, size.y) if _wide() else Rect2(0, 0, size.x, r.position.y)


## O 3D ocupa a tela toda enquanto a pasta corre e só o canto livre quando ela para.
func _stage() -> Rect2:
	if _mode != "folha" or _slide < 1.0:
		return Rect2(Vector2.ZERO, size)
	var c := _clear_of_sheet()
	return c.grow_individual(20, 0, 0, 0) if _wide() else c.grow_individual(0, 0, 0, 24)


## Onde o assunto cabe, em fração do 3D.
func _free() -> Rect2:
	match _mode:
		"conversa", "fora":
			return Rect2(0.04, 0.06, 0.92, 0.56) if _wide() else Rect2(0.02, 0.08, 0.96, 0.50)
		"foto", "fim":
			return Rect2(0.14, 0.05, 0.72, 0.90) if _wide() else Rect2(0.03, 0.16, 0.94, 0.62)
	var s := _stage()
	var c := _clear_of_sheet()
	return Rect2((c.position - s.position) / s.size, c.size / s.size).grow_individual(-0.015, -0.02, -0.015, -0.01)


func _look(cut := false) -> void:
	if _view == null or _view.hero == null:
		return
	var h := Enroll.HERO
	var c := Enroll.COACH
	var on := _view.size
	var shot: Array
	match _mode:
		"foto", "fim":
			shot = Lens.eye(on, Vector3(0.60, 1.22, -2.45), Vector2(2.20, 1.58), Vector3(0.05, -0.03, 1.0), 27.0, _free(), 4.9)
		"folha":
			shot = Lens.eye(on, Vector3(0.34, 1.42, -2.45), Vector2(1.48, 1.10), Vector3(0.10, 0.03, 1.0), 29.0, _free(), 4.6)
		_:
			var mid := (h + c) * 0.5
			shot = Lens.eye(on, Vector3(mid.x - 0.10, 1.56, mid.y), Vector2(1.86, 0.90), Vector3(0.30, 0.02, 1.0), 29.0, _free(), 4.6)
	_view.shot(shot[0], shot[1], shot[2], cut)


## Enquanto a pasta abre, o técnico dá a volta e fica atrás do ombro dele.
func _walk_coach(delta: float) -> void:
	var left := ASIDE * M - _coach.at
	if left.length() > 0.10 * M:
		if _coach.act != "":
			_coach.perform("")
		_coach.entry = "apressado"
		_coach.will = left.normalized() * minf(1.9, 0.5 + left.length() / M * 2.2) * M
		return
	_coach.will = Vector2.ZERO
	_coach.perform("cruza", {"blind": true}, true)
	_coach.turn_to((Enroll.HERO - ASIDE).angle() + 0.62, delta, 4.0)


func _process(delta: float) -> void:
	if _view == null or not is_visible_in_tree():
		return
	var goal := 1.0 if _mode == "folha" and _body.get_child_count() > 0 else 0.0
	if _slide != goal:
		_slide = goal if AppSettings.reduce_motion else move_toward(_slide, goal, delta * 3.0)
		_arrange()
		_look(_slide == 1.0)
	if _refit > 0:
		_refit -= 1
		if _refit == 0:
			_arrange()
			_look(not _wide())
	var hero := _view.hero
	if not _steps.is_empty():
		_step_t -= delta
		if _step_t <= 0.0:
			var s: Array = _steps.pop_front()
			hero.perform(String(s[0]), (s[1] as Dictionary).duplicate())
			_step_t = float(s[2])
			if s[0] == "golpe":
				AudioManager.play("sopro_f" if _f.is_female() else "sopro_m", -9.0, 0.08)
	match _mode:
		"foto", "fim":
			hero.gaze = _view.cam.position
			_coach.gaze = _view.cam.position
			if _kin != null:
				_kin.gaze = _view.cam.position
		"folha":
			# Ele lê a folha; o técnico olha para ele; a família, para os dois.
			hero.turn_to(PI * 0.5 + 0.35, delta, 4.0)
			_walk_coach(delta)
			hero.gaze = Vector3((Enroll.HERO.x - 0.35) * M, 1.0 * M, (Enroll.HERO.y + 0.9) * M)
			_coach.gaze = hero.head
			if _kin != null:
				_kin.gaze = hero.head
		_:
			hero.turn_to((Enroll.COACH - Enroll.HERO).angle() + 0.42, delta, 5.0)
			_coach.turn_to((Enroll.HERO - Enroll.COACH).angle() + 0.30, delta, 5.0)
			_coach.perform("cruza" if _coach.talk <= 0.0 else "fala", {"blind": true}, true)
			hero.gaze = _coach.head
			_coach.gaze = hero.head
			if _kin != null:
				_kin.gaze = _coach.head if _coach.talk > 0.0 else hero.head
