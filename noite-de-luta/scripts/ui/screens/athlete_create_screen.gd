extends BaseScreen
## Começar do zero: a ficha de matrícula na prancheta, com o atleta ao vivo na academia ao lado. Cada escolha aparece nele na
## hora: a cidade na parede, a altura na régua, a arte nos golpes. Depois da ficha o treinador faz duas perguntas, o atleta
## assina e só então o mundo é criado.
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Moves := preload("res://scripts/ui/gym3d/walk_moves.gd")
const Talk := preload("res://scripts/ui/gym3d/talk_box.gd")
const Lens := preload("res://scripts/ui/gym3d/place_lens.gd")
const Enroll := preload("res://scripts/ui/create/place_enroll.gd")
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const Pen := preload("res://scripts/ui/create/sign_pad.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const Origin := preload("res://scripts/systems/athlete_origin.gd")
const M := ArenaBowl.METER
## Onde o treinador espera enquanto a ficha não é com ele.
const AWAY := Vector2(-2.9, -1.9)
## E de onde ele vê o atleta assinar.
const ASIDE := Vector2(-0.24, -2.72)
const PAGES := ["Quem é", "Corpo", "De onde vem", "Assinatura"]

var _s := {}
var _f: Fighter
var _box: GameWorld
var _rng := RandomNumberGenerator.new()
var _page := 0
var _mode := "ficha" ## ficha, conversa, fim
var _view: View
var _room: Enroll
var _coach: Body
var _coach_look := {}
var _sheet: Parts.Board
var _tabs: Array = []
var _body: VBoxContainer
var _foot: BoxContainer
var _talk: Talk
var _pen: Pen
var _seal: Parts.Stamp
var _cap: Label
var _cap_plate: PanelContainer
var _cap_t := 0.0
var _slide := 1.0 ## 1 com a prancheta na tela
var _dirty := 0.0
var _wear := ""
var _demo: Array = []
var _demo_t := 0.0
var _read_row: Label
var _photo: Parts.Photo
var _photo_wait := 0
var _turn_by := 0.0
var _dragging := false
var _peek := 0.0 ## abre o quadro para mostrar a placa da cidade
var _cap_fit := 0
var _refit := 0 ## quadros até a folha se ajustar ao conteúdo


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	(get_node("Body") as Control).visible = false
	_rng.randomize()
	if p.has("seed"):
		_rng.seed = int(p.seed)
	_box = Origin.sketch()
	_s = Origin.roll(_rng, String(p.get("nation", "BRA")))
	_new_coach()


func _new_coach() -> void:
	var from: Dictionary = NameGenerator.pick_origin(_rng, String(_s.nation), false)
	_coach_look = {"face": _rng.randi() % 99991, "eth": int(from["eth"]), "age": _rng.randi_range(46, 61)}


func refresh() -> void:
	if _view == null:
		Z.k = 1.0 if size.y > size.x or size.y < 700.0 else clampf(size.y / 690.0, 1.0, 1.55)
		_build()


func on_show() -> void:
	super.on_show()
	AudioManager.screen_changed("place")
	if _f != null:
		_look_page()


func editor_back() -> bool:
	if _mode == "conversa":
		_end_talk()
		return true
	if _mode == "fim":
		return true
	if _page > 0:
		_go(_page - 1)
		return true
	return false


# --- Montagem -----------------------------------------------------------------------------------

func _build() -> void:
	var wood := ColorRect.new()
	wood.color = Color("#17120E")
	wood.mouse_filter = MOUSE_FILTER_IGNORE
	wood.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(wood)
	_view = View.new()
	add_child(_view)
	_room = Enroll.new()
	_view.build(func(place: Node3D) -> void: _room.build(place, {"short": "", "clock": "18:40", "wins": 0}))
	_view.busy = true
	_view.mood("estudio", Color("#FFC98A"), Color("#A9C4E6"))
	_make_hero(true)
	_make_coach()
	_room.put_home(String(_s.city), String(_s.nation))
	var catch := Control.new()
	catch.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	catch.gui_input.connect(_spin_input)
	add_child(catch)
	_cap_plate = PanelContainer.new()
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0.045, 0.048, 0.056, 0.92)
	flat.border_color = Color("#D20A0A")
	flat.border_width_left = 5
	flat.content_margin_left = 18
	flat.content_margin_right = 18
	flat.content_margin_top = 10
	flat.content_margin_bottom = 11
	_cap_plate.add_theme_stylebox_override(&"panel", flat)
	_cap_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_cap_plate.visible = false
	add_child(_cap_plate)
	_cap = Parts.words("", 22, Color(1, 1, 1, 0.97), 650.0)
	_cap_plate.add_child(_cap)
	_sheet = Parts.Board.new()
	_sheet.title = I18n.t("Ficha de matrícula")
	_sheet.number = "%s %04d" % [I18n.t("Nº"), 100 + _rng.randi() % 800]
	add_child(_sheet)
	var v := Parts.column(12)
	_sheet.box.add_child(v)
	var tabs := Parts.row(6)
	v.add_child(tabs)
	for i in PAGES.size():
		var t := Parts.Tab.new()
		t.words = I18n.t(PAGES[i])
		t.accessibility_name = t.words
		t.chosen = i == _page
		t.pressed.connect(func() -> void:
			AudioManager.play("tab", -6.0)
			_go(i))
		tabs.add_child(t)
		_tabs.append(t)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	_body = Parts.column(12)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_foot = Parts.row(12)
	v.add_child(_foot)
	_talk = Talk.new()
	add_child(_talk)
	_talk.speaking.connect(func(on: bool, mine: bool) -> void:
		_coach.talk = 1.0 if on and not mine else 0.0
		_view.hero.talk = 1.0 if on and mine else 0.0)
	resized.connect(_arrange)
	_arrange()
	_fill()
	_look_page(true)


func _wide() -> bool:
	return size.x > size.y * 1.05


## Onde fica a prancheta e quanto da tela sobra para a academia. O 3D só é desenhado onde aparece.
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
	_place_cap()


func _place_cap() -> void:
	var free := _clear_of_sheet()
	var wide := minf(free.size.x - 28.0, 620.0 * Z.k)
	_cap.custom_minimum_size.x = wide - 41.0
	_cap_plate.reset_size()
	_cap_plate.position = Vector2(free.get_center().x - _cap_plate.size.x * 0.5, free.end.y - _cap_plate.size.y - 14.0)


func _sheet_rect() -> Rect2:
	if _wide():
		var w := clampf(size.x * 0.54, minf(size.x - 40.0, 600.0), 960.0)
		return Rect2(16, 14, w, size.y - 28)
	# Em pé, a folha ocupa o que a página pede e o resto é do atleta.
	var need := _sheet.wrap(_body.get_combined_minimum_size().y + 46.0 + 56.0 + 26.0) if _body != null else size.y * 0.6
	var top := clampf(size.y - need, size.y * 0.24, size.y * 0.47)
	return Rect2(0, roundf(top), size.x, size.y - roundf(top))


## A parte da tela sem prancheta, em px.
func _clear_of_sheet() -> Rect2:
	if _mode == "conversa":
		return Rect2(Vector2.ZERO, size)
	var r := _sheet_rect()
	return Rect2(r.end.x, 0, size.x - r.end.x, size.y) if _wide() else Rect2(0, 0, size.x, r.position.y)


## Onde o 3D é desenhado: a tela toda enquanto a prancheta corre, só o canto livre quando ela para.
func _stage() -> Rect2:
	if _mode == "conversa" or _slide < 1.0:
		return Rect2(Vector2.ZERO, size)
	var c := _clear_of_sheet()
	return c.grow_individual(20, 0, 0, 0) if _wide() else c.grow_individual(0, 0, 0, 24)


## Onde o assunto cabe, em fração do 3D.
func _free() -> Rect2:
	if _mode == "conversa":
		return Rect2(0.04, 0.06, 0.92, 0.56) if _wide() else Rect2(0.02, 0.08, 0.96, 0.50)
	var s := _stage()
	var c := _clear_of_sheet()
	return Rect2((c.position - s.position) / s.size, c.size / s.size).grow_individual(-0.015, -0.02, -0.015, -0.01)


# --- Gente --------------------------------------------------------------------------------------

func _make_hero(first := false) -> void:
	_f = Origin.make(_box, _s)
	_box.next_id = 900000
	_wear = "balanca" if _page == 1 else "treino"
	var b := Body.new()
	Human3D.reduce = false
	b.house = _box
	b.athlete(_view.room, _f, _wear, Color("#1B1D22"), Color("#C9C5BA"), "")
	if first:
		_view.put_hero(b, Enroll.HERO, PI * 0.5)
		b.wait = Body.CALM
	else:
		var old := _view.hero
		b.place(old.at, old.yaw)
		b.clock = old.clock
		b.wait = Body.CALM
		b.pose()
		_view.hero = b
		old.leave()
	b.perform("calmo")
	b._blend = 1.0
	b.lead = true


func _make_coach() -> void:
	_coach = Body.new()
	Human3D.reduce = AppSettings.fight_quality < 1
	_coach.person(_view.room, {"seed": int(_coach_look.face), "ethnic": int(_coach_look.eth), "age": int(_coach_look.age), "fem": 0, "height": 176.0}, "tecnico", Color("#2A3038"), Color("#C9C5BA"))
	Human3D.reduce = false
	_coach.role = "tecnico"
	_coach.act_data["blind"] = true
	_coach.wait = Body.CALM
	_view.add_person(_coach, AWAY, PI * 0.30)
	_coach.lead = true
	_coach.perform("anota", {"blind": true})


## O treinador chega perto quando o assunto é com ele e volta para o canto quando não é.
func _walk_coach(delta: float) -> void:
	var goal := AWAY if _mode == "ficha" and _page < 2 else (ASIDE if _page == 3 and _mode != "conversa" else Enroll.COACH)
	var left := goal * M - _coach.at
	if left.length() > 0.10 * M:
		if _coach.act != "":
			_coach.perform("")
		_coach.entry = "apressado"
		_coach.will = left.normalized() * minf(1.9, 0.5 + left.length() / M * 2.2) * M
		return
	_coach.will = Vector2.ZERO
	var does := "anota"
	if _mode == "conversa":
		does = "cruza" if _coach.talk <= 0.0 else "fala"
	elif _mode == "fim" or _page == 3:
		does = "cruza"
	_coach.perform(does, {"blind": true}, true)
	_coach.turn_to((Enroll.HERO - goal).angle() + (0.30 if _mode == "conversa" else 0.62), delta, 4.0)


## Muda o corpo só quando a escolha para de correr: arrastar a trena não refaz a pessoa a cada centímetro.
func _touch(wait := 0.16) -> void:
	_dirty = maxf(0.001, wait)


# --- Páginas ------------------------------------------------------------------------------------

func _go(page: int) -> void:
	page = clampi(page, 0, PAGES.size() - 1)
	if page == _page:
		return
	_page = page
	for i in _tabs.size():
		_tabs[i].chosen = i == page
	_demo = []
	if ("balanca" if page == 1 else "treino") != _wear:
		_make_hero()
	_fill()
	_arrange()
	_look_page()


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _fill() -> void:
	var was := get_viewport().gui_get_focus_owner()
	var held := was.accessibility_name if was != null and _sheet.is_ancestor_of(was) else ""
	var spot := was.get_index() if held != "" else 0
	_clear(_body)
	_clear(_foot)
	_photo = null
	_read_row = null
	_pen = null
	_seal = null
	match _page:
		0: _who()
		1: _frame_of()
		2: _past()
		3: _sign_page()
	_footer()
	_refit = 3
	if DisplayServer.is_touchscreen_available():
		return
	# Quem está no teclado ou no controle continua onde estava depois que a página se refaz.
	var next := _find(_sheet, held) if held != "" else null
	if next == null and held != "" and spot < _foot.get_child_count():
		next = _foot.get_child(spot) as Control
	if next == null:
		next = _foot.get_child(_foot.get_child_count() - 1) as Control
	(func() -> void:
		if is_instance_valid(next) and next.is_inside_tree():
			next.grab_focus()).call_deferred()


func _find(from: Node, name_: String) -> Control:
	for c in from.get_children():
		if c is Control and (c as Control).accessibility_name == name_ and (c as Control).focus_mode == FOCUS_ALL:
			return c
		var deep := _find(c, name_)
		if deep != null:
			return deep
	return null


func _footer() -> void:
	var back := Parts.Arrow.new()
	back.accessibility_name = I18n.t("Voltar")
	back.pressed.connect(func() -> void:
		AudioManager.click()
		if not editor_back():
			UIManager.back())
	_foot.add_child(back)
	var dice := Parts.Slip.new()
	dice.words = I18n.t("Sortear") if _page < 3 else I18n.t("Limpar")
	dice.dice = _page < 3
	dice.accessibility_name = dice.words
	dice.size_flags_stretch_ratio = 0.5
	dice.pressed.connect(_dice)
	_foot.add_child(dice)
	if _page == 3:
		var auto := Parts.Slip.new()
		auto.words = I18n.t("Assinar por mim")
		auto.accessibility_name = auto.words
		auto.size_flags_stretch_ratio = 0.72
		auto.pressed.connect(_auto_sign)
		_foot.add_child(auto)
	var words := [I18n.t("Próximo"), I18n.t("Próximo"), I18n.t("Falar com o treinador"), I18n.t("Começar")]
	var go := Parts.Go.new()
	go.words = words[_page]
	go.accessibility_name = go.words
	go.pressed.connect(_next)
	_foot.add_child(go)


func _dice() -> void:
	AudioManager.click()
	match _page:
		0:
			Origin.names(_rng, _s)
			Origin.face(_rng, _s)
		1:
			var span := Origin.heights(String(_s.div))
			_s.height = _rng.randi_range(span.x + 3, span.y - 3)
			_s.southpaw = _rng.randf() < 0.25
			Origin.face(_rng, _s)
		2:
			var keys := Origin.ORIGINS.keys()
			keys.erase(_s.origin)
			_choose_origin(keys[_rng.randi_range(0, keys.size() - 1)])
			return
		3:
			_pen.wipe()
			return
	_fill()
	_touch(0.01)


func _next() -> void:
	if _page < 2:
		_go(_page + 1)
	elif _page == 2:
		_start_talk()
	else:
		_finish()


# Quem é.
func _who() -> void:
	var names := Parts.row()
	_body.add_child(names)
	for k: String in ["first", "last"]:
		var e := Parts.Blank.new()
		e.label = I18n.t("Nome") if k == "first" else I18n.t("Sobrenome")
		e.accessibility_name = e.label
		e.text = String(_s.get(k, ""))
		e.text_changed.connect(func(t: String) -> void:
			_s[k] = t.strip_edges())
		names.add_child(e)
	var more := Parts.row()
	_body.add_child(more)
	var nick := Parts.Blank.new()
	nick.label = I18n.t("Apelido")
	nick.accessibility_name = nick.label
	nick.placeholder_text = I18n.t("se já tiver")
	nick.text = String(_s.get("nick", ""))
	nick.text_changed.connect(func(t: String) -> void: _s["nick"] = t.strip_edges())
	more.add_child(nick)
	var age := Parts.Pick.new()
	age.label = I18n.t("Idade")
	age.arrows = true
	var tell := func() -> void:
		age.value = I18n.t("%d anos") % int(_s.age)
		age.accessibility_name = age.label + " " + age.value
		age.queue_redraw()
	tell.call()
	age.step.connect(func(way: int) -> void:
		_s.age = clampi(int(_s.age) + way, Origin.AGES.x, Origin.AGES.y)
		_s["aged"] = true
		tell.call()
		_touch(0.35))
	more.add_child(age)
	var sex := Parts.row(8)
	_body.add_child(sex)
	for k in 2:
		var t := Parts.Tick.new()
		t.words = I18n.t("Masculino") if k == 0 else I18n.t("Feminino")
		t.accessibility_name = t.words
		t.on = int(_s.fem) == k
		t.pressed.connect(_set_sex.bind(k))
		sex.add_child(t)
	var home := Parts.row()
	_body.add_child(home)
	var land := Parts.Pick.new()
	land.label = I18n.t("País")
	land.value = I18n.t(DataDB.nation_name(String(_s.nation)))
	land.flag = String(_s.nation)
	land.accessibility_name = land.label + " " + land.value
	var flag := FlagView.new()
	flag.code = String(_s.nation)
	flag.position = Vector2(5, 30) * Z.k
	flag.size = Vector2(42, 28) * Z.k
	flag.mouse_filter = MOUSE_FILTER_IGNORE
	land.add_child(flag)
	land.pressed.connect(_pick_nation)
	home.add_child(land)
	var town := Parts.Pick.new()
	town.label = I18n.t("Cidade")
	town.value = String(_s.city)
	town.accessibility_name = town.label + " " + town.value
	town.pressed.connect(_pick_city)
	home.add_child(town)
	_photo_row(false)


func _set_sex(k: int) -> void:
	if int(_s.fem) == k:
		return
	AudioManager.click()
	_s.fem = k
	var divs := Origin.divisions(k == 1)
	_s.div = divs[clampi(divs.size() / 2, 0, divs.size() - 1)]
	_s.height = 0
	if not Origin.bases(_s).has(_s.base):
		_s.base = Origin.bases(_s)[0]
	Origin.names(_rng, _s)
	Origin.face(_rng, _s)
	_fill()
	_touch(0.01)


## O 3x4 da ficha com o rosto, e o que dá para mexer nele.
func _photo_row(tools: bool) -> void:
	var r := Parts.row(18)
	_body.add_child(r)
	_photo = Parts.Photo.new()
	_photo.accessibility_name = I18n.t("Outro rosto")
	_photo.pressed.connect(_new_face)
	r.add_child(_photo)
	_photo_wait = 2
	var v := Parts.column(10)
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(v)
	var other := Parts.Slip.new()
	other.words = I18n.t("Outro rosto")
	other.dice = true
	other.accessibility_name = other.words
	other.pressed.connect(_new_face)
	v.add_child(other)
	var edit := Parts.Slip.new()
	edit.words = I18n.t("Editar rosto, corpo e tatuagens") if tools else I18n.t("Editar rosto")
	edit.accessibility_name = edit.words
	edit.pressed.connect(_studio.bind("corpo" if tools else "rosto"))
	v.add_child(edit)


func _new_face() -> void:
	AudioManager.click()
	Origin.face(_rng, _s)
	_photo_wait = 2
	_touch(0.01)


func _studio(tab: String) -> void:
	AudioManager.click()
	if _dirty > 0.0:
		_dirty = 0.0
		_make_hero()
	UIManager.push("look", {"id": _f.id, "tab": tab, "sample": Fighter.from_dict(_f.to_dict()), "desk": _box, "accept": func(made: Fighter) -> void:
		_s.look = made.look.duplicate(true)
		_s["look0"] = made.look0.duplicate(true)
		_s["oficina"] = Workshop.card_of(made)
		_s.height = made.height_cm
		_s["refit"] = false
		_photo_wait = 2
		_make_hero()
		_fill()})


func _nations() -> Array:
	var out: Array = ["BRA", "USA", "POR", "ENG", "IRL", "MEX", "ARG", "POL", "RUS", "JPN", "AUS", "CAN", "FRA", "ESP"]
	for code: String in DataDB.fight_nations():
		if not out.has(code):
			out.append(code)
	out = out.filter(func(c: String) -> bool: return not DataDB.cities(c).is_empty())
	out.sort_custom(func(a: String, b: String) -> bool: return I18n.t(DataDB.nation_name(a)).naturalnocasecmp_to(I18n.t(DataDB.nation_name(b))) < 0)
	return out


func _pick_nation() -> void:
	AudioManager.click()
	PickSheet.open("País", _nations().map(func(c: String) -> Array: return [c, I18n.t(DataDB.nation_name(c))]), String(_s.nation), func(code: String) -> void:
		if code == String(_s.nation):
			return
		_s.nation = code
		_s.city = ""
		if not Origin.bases(_s).has(_s.base):
			_s.base = Origin.bases(_s)[0]
		Origin.names(_rng, _s)
		Origin.face(_rng, _s)
		_room.put_home(String(_s.city), code)
		_show_sign()
		_fill()
		_touch(0.01))


## A câmera abre um instante para a cidade nova aparecer na parede.
func _show_sign() -> void:
	_peek = 2.2
	_look_page()


func _pick_city() -> void:
	AudioManager.click()
	PickSheet.open("Cidade", DataDB.cities(String(_s.nation)).map(func(c: Array) -> Array: return [String(c[0]), String(c[0])]), String(_s.city), func(city: String) -> void:
		_s.city = city
		_room.put_home(city, String(_s.nation))
		_show_sign()
		_fill())


# Corpo.
func _frame_of() -> void:
	var tape := Parts.Tape.new()
	var weight := Parts.Pick.new()
	weight.label = I18n.t("Categoria")
	weight.arrows = true
	var tell := func() -> void:
		var d := DataDB.division(String(_s.div))
		weight.value = "%s · %s" % [I18n.t(Matchmaker.division_short(String(_s.div))), Fmt.kg(float(d.limit_kg))]
		weight.accessibility_name = weight.label + " " + weight.value
		weight.queue_redraw()
		var span := Origin.heights(String(_s.div))
		tape.low = span.x
		tape.high = span.y
		tape.put(int(_s.height) if int(_s.height) > 0 else _f.height_cm)
	weight.step.connect(func(way: int) -> void:
		var divs := Origin.divisions(int(_s.fem) == 1)
		var at := clampi(divs.find(_s.div) + way, 0, divs.size() - 1)
		if divs[at] == _s.div:
			return
		# A altura acompanha: quem era alto para o peso continua alto.
		var was := Origin.heights(String(_s.div))
		var k := clampf(float((int(_s.height) if int(_s.height) > 0 else _f.height_cm) - was.x) / maxf(1.0, was.y - was.x), 0.0, 1.0)
		_s.div = divs[at]
		var now := Origin.heights(String(_s.div))
		_s.height = roundi(lerpf(now.x, now.y, k))
		_s["refit"] = true
		tell.call()
		_touch(0.30))
	_body.add_child(weight)
	tape.label = I18n.t("Altura")
	tape.accessibility_name = tape.label
	tape.changed.connect(func(v: int) -> void:
		_s.height = v
		_touch(0.28))
	_body.add_child(tape)
	tell.call()
	var feet := Parts.row(8)
	_body.add_child(feet)
	for k in 2:
		var t := Parts.Tick.new()
		t.words = I18n.t("Destro") if k == 0 else I18n.t("Canhoto")
		t.accessibility_name = t.words
		t.on = bool(_s.southpaw) == (k == 1)
		t.pressed.connect(func() -> void:
			if bool(_s.southpaw) == (k == 1):
				return
			AudioManager.click()
			_s.southpaw = k == 1
			for i in 2:
				(feet.get_child(i) as Parts.Tick).on = i == k
			_make_hero()
			_play([["guarda", {}, 0.5], ["golpe", {"k": "jab"}, 0.42], ["golpe", {"k": "direto"}, 0.6], ["guarda", {}, 0.7]]))
		feet.add_child(t)
	_photo_row(true)


# De onde vem.
func _past() -> void:
	var grid := GridContainer.new()
	grid.columns = 2 if _wide() else 1
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 4)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_child(grid)
	for k: String in Origin.ORIGINS:
		var o: Dictionary = Origin.ORIGINS[k]
		var t := Parts.Tick.new()
		t.words = _gendered(I18n.t(String(o.n)))
		t.line = I18n.t(String(o.t))
		t.custom_minimum_size.y = (60 if _wide() else 64) * Z.k
		t.accessibility_name = t.words + ". " + t.line
		t.on = _s.origin == k
		t.pressed.connect(_choose_origin.bind(k))
		grid.add_child(t)
	_chips(I18n.t("Arte"), Origin.bases(_s).map(func(b: String) -> Array: return [b, I18n.t(Styles.short(b))]), String(_s.base), _choose_base)
	_chips(I18n.t("Dom"), _gift_rows(), String(_s.gift), _choose_gift)
	_read_row = Parts.words("", 21, Parts.PEN, 700.0)
	_body.add_child(_read_row)
	_tell_read()


func _gendered(text: String) -> String:
	return Pedidos.gender(_f, text)


## Quatro dons por vez: os que combinam com a arte, com o escolhido sempre na lista.
func _gift_rows() -> Array:
	var all := Origin.gifts(String(_s.base))
	if not all.has(_s.gift):
		_s.gift = all[0]
	var r := RandomNumberGenerator.new()
	r.seed = hash([_s.face, _s.base, "dons"])
	var out: Array = [_s.gift]
	var pool := all.filter(func(k: String) -> bool: return k != _s.gift)
	while out.size() < 4 and not pool.is_empty():
		out.append(pool.pop_at(r.randi() % pool.size()))
	out.sort_custom(func(a: String, b: String) -> bool: return all.find(a) < all.find(b))
	return out.map(func(k: String) -> Array: return [k, I18n.t(String((Bio.doc().gifts[k] as Dictionary).name))])


func _chips(title: String, rows: Array, now: String, cb: Callable) -> void:
	var line := Parts.row(8)
	_body.add_child(line)
	var tag := Parts.words(title, 18, Parts.FAINT, 650.0, false)
	tag.custom_minimum_size = Vector2(52, 37 if _wide() else 44) * Z.k
	tag.size_flags_horizontal = SIZE_FILL
	tag.size_flags_vertical = SIZE_SHRINK_BEGIN
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(tag)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 4)
	flow.add_theme_constant_override(&"v_separation", 0)
	flow.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(flow)
	for it: Array in rows:
		var t := Parts.Tick.new()
		t.words = String(it[1])
		t.accessibility_name = t.words
		t.size_flags_horizontal = SIZE_FILL
		t.custom_minimum_size = Vector2(t.wide() + 10.0, (37 if _wide() else 44) * Z.k)
		t.on = String(it[0]) == now
		t.pressed.connect(cb.bind(String(it[0])))
		flow.add_child(t)


func _choose_origin(k: String) -> void:
	AudioManager.click()
	_s.origin = k
	if not bool(_s.get("aged", false)):
		_s.age = int(Origin.ORIGINS[k].age)
	_s.base = Origin.bases(_s)[0]
	var open := Origin.gifts(String(_s.base))
	_s.gift = open[_rng.randi_range(0, open.size() - 1)]
	_f = Origin.make(_box, _s)
	_box.next_id = 900000
	_fill()
	_touch(0.2)
	_caption(String(Origin.ORIGINS[k].q))
	_play(_steps_of(String(_s.base)))


func _choose_base(k: String) -> void:
	AudioManager.click()
	_s.base = k
	_f = Origin.make(_box, _s)
	_box.next_id = 900000
	_fill()
	_play(_steps_of(k))


func _choose_gift(k: String) -> void:
	AudioManager.click()
	_s.gift = k
	_f = Origin.make(_box, _s)
	_box.next_id = 900000
	_fill()
	_caption(String((Bio.doc().gifts[k] as Dictionary).desc))
	_play(GIFT.get(k, _steps_of(String(_s.base))))


func _tell_read() -> void:
	if _read_row == null:
		return
	var rows := Origin.read(_f)
	_read_row.text = I18n.t("Forte: %s e %s. A trabalhar: %s.") % [I18n.t(Fighter.ATTR_NAMES[rows[0][0]]).to_lower(), I18n.t(Fighter.ATTR_NAMES[rows[1][0]]).to_lower(), I18n.t(Fighter.ATTR_NAMES[rows[2][0]]).to_lower()]


# --- Demonstração -------------------------------------------------------------------------------

const GIFT := {
	"mao_de_pedra": [["guarda", {}, 0.3], ["golpe", {"k": "overhand"}, 0.95]],
	"queixo_de_granito": [["orelha", {}, 1.5]],
	"folego_sem_fim": [["corda", {}, 2.4]],
	"guarda_de_borracha": [["sprawl", {"wave": true}, 1.6]],
	"giros": [["golpe", {"k": "lateral"}, 0.95], ["golpe", {"k": "chute_alto"}, 1.0]],
	"cacador_de_pernas": [["sprawl", {"wave": true}, 1.6]],
	"arremessos": [["sprawl", {"wave": true}, 1.4], ["golpe", {"k": "joelho"}, 0.9]],
	"intocavel": [["esquiva", {"side": 1.0}, 0.55], ["esquiva", {"side": -1.0}, 0.55], ["golpe", {"k": "direto"}, 0.6]],
	"joelho_voador": [["golpe", {"k": "joelho"}, 0.9]],
	"canela_de_ferro": [["golpe", {"k": "chute_baixo"}, 0.75], ["golpe", {"k": "chute_baixo"}, 0.9]],
	"pressao": [["golpe", {"k": "jab"}, 0.34], ["golpe", {"k": "direto"}, 0.40], ["golpe", {"k": "gancho"}, 0.42], ["golpe", {"k": "corpo_tras"}, 0.7]],
	"mata_leao": [["sprawl", {"wave": true}, 1.6]],
	"cotovelo": [["golpe", {"k": "cotovelo_frente"}, 0.5], ["golpe", {"k": "cotovelo"}, 0.9]],
	"prodigio": [["golpe", {"k": "jab"}, 0.36], ["golpe", {"k": "direto"}, 0.40], ["golpe", {"k": "chute_alto"}, 1.0]],
}


func _steps_of(base: String) -> Array:
	match base:
		"boxe":
			return [["golpe", {"k": "jab"}, 0.36], ["golpe", {"k": "jab"}, 0.36], ["golpe", {"k": "direto"}, 0.40], ["golpe", {"k": "gancho"}, 0.46], ["golpe", {"k": "upper"}, 0.8]]
		"muay_thai", "lethwei", "dutch_kb", "kickboxing":
			return [["golpe", {"k": "jab"}, 0.36], ["golpe", {"k": "direto"}, 0.42], ["golpe", {"k": "chute"}, 1.0], ["golpe", {"k": "joelho"}, 0.9]]
		"savate", "sanda", "karate", "kyokushin", "taekwondo", "capoeira", "kenpo", "kudo":
			return [["golpe", {"k": "frontal"}, 0.85], ["golpe", {"k": "chute_alto"}, 1.0], ["golpe", {"k": "lateral"}, 0.95]]
	if Styles.family(base) == "agarrada":
		return [["guarda", {}, 0.3], ["sprawl", {"wave": true}, 1.5], ["golpe", {"k": "overhand"}, 0.8]]
	return [["golpe", {"k": "jab"}, 0.36], ["golpe", {"k": "direto"}, 0.40], ["golpe", {"k": "chute_baixo"}, 0.8], ["sprawl", {"wave": true}, 1.5]]


func _play(steps: Array) -> void:
	_demo = steps.duplicate(true)
	_demo_t = 0.0


func _run_demo(delta: float) -> void:
	var hero := _view.hero
	if _demo_t > 0.0:
		_demo_t -= delta
		if hero.act == "sprawl":
			hero.act_data["k"] = sin(clampf(hero.act_t / 1.4, 0.0, 1.0) * PI)
		if _demo_t <= 0.0 and _demo.is_empty():
			hero.perform("calmo")
		return
	if _demo.is_empty() or _dirty > 0.0:
		return
	var step: Array = _demo.pop_front()
	var data: Dictionary = (step[1] as Dictionary).duplicate()
	if step[0] == "sprawl":
		data["k"] = 0.0
	hero.perform(String(step[0]), data)
	_demo_t = float(step[2])
	if step[0] == "golpe":
		AudioManager.play("sopro_f" if int(_s.fem) == 1 else "sopro_m", -9.0, 0.08)
	if _demo.is_empty() and step[0] != "guarda":
		_demo.append(["guarda", {}, 0.7])


func _caption(text: String) -> void:
	_cap.text = I18n.t(text)
	_cap_t = 2.2 + text.length() * 0.055
	_cap_plate.visible = true
	_cap_plate.modulate.a = 0.0
	_cap_fit = 3


# --- Conversa -----------------------------------------------------------------------------------

func _start_talk() -> void:
	AudioManager.click()
	if _dirty > 0.0:
		_dirty = 0.0
		_make_hero()
	_mode = "conversa"
	_demo = []
	_demo_t = 0.0
	_view.hero.perform("calmo")
	_arrange()
	_cap_t = 0.0
	_cap_plate.visible = false
	_talk.touch = DisplayServer.is_touchscreen_available()
	_look_page()
	var first := String(_s.first)
	_talk.open({"name": I18n.t("Treinador"), "role": "", "lines": [I18n.t(String(Origin.ORIGINS[_s.origin].q)), I18n.t("%s, né? %s") % [first, I18n.t((Origin.WHY.q as Array)[0])]], "options": _answers(false)}, _answer, _end_talk)


func _answers(second: bool) -> Array:
	var bank: Dictionary = (Origin.HOW if second else Origin.WHY).a
	return Origin.answers(_s, second).map(func(k: String) -> Dictionary: return {"k": k, "t": I18n.t(String(bank[k]))})


func _answer(k: String) -> Dictionary:
	if String(_s.get("a1", "")) == "" or Origin.WHY.a.has(k):
		_s["a1"] = k
		_s["a2"] = ""
		return {"lines": [I18n.t(String(Origin.SAID[k])), I18n.t((Origin.HOW.q as Array)[0])], "options": _answers(true)}
	_s["a2"] = k
	_f.traits = [String(_s.a1), k]
	return {"lines": [I18n.t(String(Origin.SAID[k])), I18n.t("Assina aí. Amanhã, sete horas.")], "options": []}


func _end_talk() -> void:
	if _mode != "conversa":
		return
	_mode = "ficha"
	if _talk.visible:
		_talk._done = Callable()
		_talk.close()
	_arrange()
	_go(3)
	_look_page()


# --- Assinatura ---------------------------------------------------------------------------------

func _sign_page() -> void:
	var full := (String(_s.first) + " " + String(_s.last)).strip_edges()
	_body.add_child(Parts.words(I18n.t("Eu, %s, %d anos, de %s, entro hoje nesta academia para lutar.") % [full, int(_s.age), String(_s.city)], 25, Parts.INK, 650.0))
	var o: Dictionary = Origin.ORIGINS[_s.origin]
	var d := DataDB.division(String(_s.div))
	var lines := [[I18n.t("Categoria"), "%s · %s" % [I18n.t(Matchmaker.division_short(String(_s.div))), Fmt.kg(float(d.limit_kg))]],
		[I18n.t("Arte"), I18n.t(Styles.name(String(_s.base)))], [I18n.t("Origem"), _gendered(I18n.t(String(o.n)))],
		[I18n.t("Cartel amador"), "%d-%d" % [int(o.rec[0]), int(o.rec[1])]]]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 2)
	_body.add_child(grid)
	for one: Array in lines:
		var l := Parts.words(String(one[0]), 19, Parts.FAINT, 650.0, false)
		l.size_flags_horizontal = SIZE_FILL
		grid.add_child(l)
		grid.add_child(Parts.words(String(one[1]), 22, Parts.PEN, 750.0, false))
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(gap)
	_pen = Pen.new()
	_pen.custom_minimum_size.y = 168 * Z.k
	_pen.size_flags_horizontal = SIZE_EXPAND_FILL
	_pen.label = full
	if _s.has("sign"):
		_pen.strokes = _s.sign
	_pen.changed.connect(func() -> void: _s["sign"] = _pen.strokes)
	_body.add_child(_pen)
	_seal = Parts.Stamp.new()
	_seal.words = I18n.t("Matriculado") if int(_s.fem) == 0 else I18n.t("Matriculada")
	_pen.add_child(_seal)
	_seal.size = Vector2(330, 110) * Z.k


func _auto_sign() -> void:
	_pen.auto((String(_s.first) + " " + String(_s.last)).strip_edges(), _rng.randi())
	_s["sign"] = _pen.strokes


## Carimbo, flash e a carreira começa.
func _finish() -> void:
	if _mode == "fim":
		return
	if String(_s.first).length() < 1 or String(_s.last).length() < 1:
		UIManager.toast(I18n.t("Falta o nome na ficha."), UIColors.RED)
		_go(0)
		return
	_mode = "fim"
	if _pen.empty():
		_auto_sign()
		await get_tree().create_timer(1.25).timeout
	if String(_s.get("a1", "")) == "":
		var first := Origin.answers(_s, false)
		_s["a1"] = first[_rng.randi_range(0, first.size() - 1)]
	if String(_s.get("a2", "")) == "":
		var then := Origin.answers(_s, true)
		_s["a2"] = then[_rng.randi_range(0, then.size() - 1)]
	_seal.position = Vector2(_pen.size.x - _seal.size.x - 6.0, 4.0)
	_seal.hit()
	_view.kick_camera(0.5)
	await get_tree().create_timer(0.85).timeout
	_s["coach"] = _coach_look.duplicate()
	# O corpo e o rosto que entram na carreira são estes que estão na tela.
	_s.look = _f.look.duplicate(true)
	_s["look0"] = _f.look0.duplicate(true)
	_s["refit"] = false
	_s.height = _f.height_cm
	launch(_s, params)


## Cria o mundo e põe o atleta nele. Serve também a quem já tem a ficha pronta.
func launch(s: Dictionary, p: Dictionary) -> void:
	await UIManager.busy(I18n.t("Criando o mundo do MMA…"), I18n.t("São milhares de atletas, com história, equipe e rosto. Só acontece uma vez por carreira."), "criar")
	UIManager.hold_screens(true)
	var maker: GDScript = load("res://scripts/ui/screens/new_career_screen.gd")
	var config := {"role": "atleta", "real": bool(p.get("real", false)), "seed": int(p.get("world", int(Time.get_unix_time_from_system()) % 100000))}
	var w: GameWorld
	var thread := Thread.new()
	if DisplayServer.get_name() != "headless" and thread.start(maker._make_world.bind(config)) == OK:
		var shown := -1
		while thread.is_alive():
			if WorldGenerator.stage != shown:
				shown = WorldGenerator.stage
				UIManager.busy_text(I18n.t(WorldGenerator.STAGES[clampi(shown, 0, WorldGenerator.STAGES.size() - 1)]))
			await get_tree().process_frame
		w = thread.wait_to_finish()
	else:
		w = maker._make_world(config)
	var f: Fighter = Origin.launch(w, s) if w != null else null
	UIManager.hold_screens(false)
	if f == null:
		RealWorld.pending = false
		MirrorWorld.pending = false
		RealWorld.sync(GameManager.world)
		UIManager.busy_done()
		UIManager.toast(I18n.t("Não foi possível montar a carreira."), UIColors.RED)
		_mode = "ficha"
		return
	GameManager.use_slot(int(p.get("slot", GameManager.slot)))
	GameManager.start_career(w)
	if p.get("photos", false) and not RealPhotoFetcher.running():
		RealPhotoFetcher.start(get_tree())
	await UIManager.screens_ready()
	UIManager.busy_done()
	UIManager.restart_career()


# --- Câmera e quadro ----------------------------------------------------------------------------

func _look_page(cut := false) -> void:
	if _view == null or _view.hero == null:
		return
	var hero := _view.hero
	var tall: float = hero.root.scale.y
	var h := Enroll.HERO
	var c := Enroll.COACH
	var shot: Array
	var face := PI * 0.5
	var on := _view.size
	if _mode == "conversa":
		var mid := (h + c) * 0.5
		shot = Lens.eye(on, Vector3(mid.x, 1.50, mid.y), Vector2(1.66, 0.80), Vector3(0.34, 0.03, 1.0), 28.0, _free(), 4.6)
		face = (c - h).angle() + 0.42
	else:
		match _page:
			0:
				if _peek > 0.0:
					shot = Lens.eye(on, Vector3(h.x, 1.98, h.y - 0.4), Vector2(1.55, 1.62), Vector3(-0.12, -0.05, 1.0), 33.0, _free(), 4.6)
				else:
					shot = Lens.eye(on, Vector3(h.x, 1.49 * tall + 0.02, h.y), Vector2(0.92, 0.84), Vector3(-0.22, 0.02, 1.0), 27.0, _free(), 4.6)
				face = PI * 0.5 + 0.10
			1:
				shot = Lens.eye(on, Vector3(h.x, 1.04, h.y), Vector2(1.3, 2.28), Vector3(0.06, 0.05, 1.0), 30.0, _free(), 5.2)
			2:
				shot = Lens.eye(on, Vector3(0.10, 1.06, -2.2), Vector2(2.2, 2.05), Vector3(0.42, 0.08, 1.0), 33.0, _free(), 4.8)
				face = PI * 0.5 - 0.65
			_:
				shot = Lens.eye(on, Vector3(0.32, 1.36, -2.45), Vector2(1.50, 1.06), Vector3(0.10, 0.03, 1.0), 29.0, _free(), 4.6)
	_want_face = face + _turn_by
	_view.shot(shot[0], shot[1], shot[2], cut)


var _want_face := PI * 0.5


func _spin_input(e: InputEvent) -> void:
	if _mode != "ficha":
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dragging = e.pressed
	elif e is InputEventMouseMotion and _dragging:
		_turn_by -= e.relative.x * 0.011
		_look_page()


func _unhandled_input(e: InputEvent) -> void:
	if _view == null or _mode != "ficha" or UIManager.has_modal():
		return
	if e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_go(_page + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1))
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_PAGEDOWN, KEY_PAGEUP]:
		_go(_page + (1 if e.physical_keycode == KEY_PAGEDOWN else -1))
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _view == null or not is_visible_in_tree():
		return
	var goal := 0.0 if _mode == "conversa" else 1.0
	if _slide != goal:
		_slide = goal if AppSettings.reduce_motion else move_toward(_slide, goal, delta * 3.4)
		_arrange()
		_look_page(_slide == 1.0)
	if _refit > 0:
		_refit -= 1
		if _refit == 0:
			_arrange()
			_look_page(not _wide())
	if _cap_fit > 0:
		_cap_fit -= 1
		_place_cap()
	if _peek > 0.0:
		_peek -= delta
		if _peek <= 0.0:
			_look_page()
	if _dirty > 0.0:
		_dirty -= delta
		if _dirty <= 0.0:
			_dirty = 0.0
			_make_hero()
			_photo_wait = maxi(_photo_wait, 1)
			_look_page()
	if _photo != null and _photo_wait > 0 and _dirty <= 0.0:
		_photo_wait -= 1
		if _photo_wait == 0:
			_photo.show_face(FightKit.portrait(_box, _f, roundi(132 * Z.k)))
	_run_demo(delta)
	var hero := _view.hero
	var spin := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(spin) > 0.25 and _mode == "ficha":
		_turn_by += spin * delta * 2.6
		_look_page()
	elif not _dragging and _page != 1 and _turn_by != 0.0:
		_turn_by = lerpf(_turn_by, 0.0, 1.0 - exp(-delta * 2.4))
		if absf(_turn_by) < 0.01:
			_turn_by = 0.0
		_look_page()
	hero.turn_to(_want_face, delta, 7.0)
	_walk_coach(delta)
	if _mode == "conversa":
		hero.gaze = _coach.head
		_coach.gaze = hero.head
	else:
		hero.gaze = _view.cam.position if absf(angle_difference(hero.yaw, PI * 0.5)) < 0.9 and _demo_t <= 0.0 else Vector3.INF
		_coach.gaze = hero.head if _page >= 2 else Vector3.INF
	if _cap_t > 0.0:
		_cap_t -= delta
		_cap_plate.modulate.a = clampf(_cap_t * 3.0, 0.0, 1.0) if _cap_fit == 0 else 0.0
		if _cap_t <= 0.0:
			_cap_plate.visible = false
