extends "res://scripts/ui/screens/place_screen.gd"
## O dia do campeonato amador vivido no ginásio: balança de manhã, sorteio na parede, e entre uma luta e outra só dá
## tempo de três coisas. O atleta anda até o gelo, o colchonete, a comida, a câmera do técnico, a maca, a família ou o
## tatame de aquecer; quando chamam, entra na jaula e luta de verdade. No fim, pódio e a folha com o que ele leva para casa.
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Hall := preload("res://scripts/ui/gym3d/place_hall.gd")
const Plates := preload("res://scripts/ui/amateur/hall_hud.gd")
const Bracket := preload("res://scripts/ui/amateur/bracket_sheet.gd")
const Outcome := preload("res://scripts/ui/amateur/cup_sheet.gd")
const Wall := preload("res://scripts/ui/amateur/wall_parts.gd")
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const Lens := preload("res://scripts/ui/gym3d/place_lens.gd")
const Rope := preload("res://scripts/ui/gym3d/drill_rope.gd")
const Medal := preload("res://scripts/ui/gym3d/neck_medal.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const TIERS := {"inter": 0, "copa": 0, "est": 1, "nac": 1, "cont": 2, "mun": 2}
## Hora de cada luta do dia, em minutos, conforme quantas o dia tem.
const STARTS := {1: [840.0], 2: [660.0, 930.0], 3: [630.0, 840.0, 1080.0]}
const BLOCK := 42.0
const DAYS := ["Primeiro dia", "Segundo dia", "Terceiro dia", "Quarto dia"]

var _c: Dictionary = {}
var _clock := 470.0
var _clock_to := 470.0
var _from := "" ## por onde ele volta: "" porta, "luta" jaula, "dia" manhã seguinte
var _last := {} ## a luta que acabou de acontecer
var _t := 0.0
var _len := 0.0
var _run := Callable()
var _then := Callable()
var _folio: Control ## folha aberta por cima do ginásio
var _folio_go: Callable
var _prop: Node3D
var _medals: Array = []
var _flying: Array = [] ## bandeiras que sobem no pódio internacional
var _ask_as := "" ## "luta" ou "peso": o que o técnico veio perguntar
var _said := ""
var _noise_t := 4.0
var _heat := 0.12
var _card: Label


func setup(p: Dictionary) -> void:
	super.setup(p)
	_from = String(p.get("from", ""))


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null or not Am.on(_w):
		return
	if _view == null:
		_build()
	else:
		_numbers()


func on_show() -> void:
	if _from == "luta":
		_rebuild()
		return
	super.on_show()


func on_hide() -> void:
	super.on_hide()
	AudioManager.crowd_stop(0.4)


func _hide_scene() -> void:
	# A luta precisa da memória do ginásio inteiro; ele volta quando ela acabar.
	if _view != null:
		_view.queue_free()
		_view = null


func _rebuild() -> void:
	_hide_scene()
	for n: Node in [_pad, _hud, _talk, _drill, _folio, _card]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_drill = null
	_folio = null
	_card = null
	_medals = []
	_flying = []
	_prop = null
	_listener = null
	_speaker = null
	_lens = []
	_queue = []
	_run = Callable()
	_then = Callable()
	_mode = "anda"
	if _shade != null:
		_shade.queue_free()
		_shade = null
	_holding = false
	_w = world()
	_f = Mode.selected(_w)
	_build()


func _build() -> void:
	_c = Am.open_cup(_w, _f)
	if _c.is_empty():
		_gone.call_deferred()
		return
	Z.k = 1.0 if size.x < size.y else clampf(size.y / 860.0, 0.9, 1.5)
	_clock = _time()
	_clock_to = _clock
	super._build()
	AudioManager.crowd_start([0.30, 0.55, 0.95][_tier])
	AudioManager.crowd(0.25)


func _gone() -> void:
	if UIManager.current() == self:
		_exit()


# --- O lugar ---------------------------------------------------------------------------------

func _scene() -> void:
	var ev: Dictionary = _c.ev
	var k := String(ev.k)
	_tier = int(TIERS[k])
	var look: Array = Wall.LOOKS[k if k != "copa" or int(ev.get("v", 0)) == 0 else "copa%d" % int(ev.v)]
	var c1 := Color(String(look[1]))
	var c2 := Color(String(look[2]))
	if c1.get_luminance() < 0.03:
		c1 = Color("#22252C")
	var t := Day.home(_w)
	_view = View.new()
	add_child(_view)
	_gym = Hall.new()
	var codes: Array = []
	for m: Array in _c.tree[0]:
		for s in 2:
			var x := Am.who(_w, _f, int(m[s]))
			if x != null and x.nation not in codes:
				codes.append(x.nation)
	var hall := {"tier": _tier, "name": Am.title(ev), "small": "%s · %s" % [String(ev.city), GameWorld.week_short(int(ev.week))], "short": "MMA", "c1": c1, "c2": c2,
		"seed": int(ev.id), "flags": codes, "clock": _hour(), "hour": _clock / 60.0, "city": String(ev.city)}
	if String(_c.phase) == "noite":
		hall["fill"] = 0.0
	_view.build(func(place: Node3D) -> void: _gym.build(place, hall))
	match _tier:
		0:
			var late := _clock / 60.0
			_view.mood("quadra", Color("#FFE9CC") if late < 16.0 else Color("#FFD9A8"), Color("#DCE8F6"))
		1:
			_view.mood("quadra", Color("#FFF7EC"), Color("#C9DBF2"))
		_:
			_view.mood("arena", Color("#BFD2FF"), Color("#FFE0C2"))
	_life = Life.new()
	_life.begin(_view, _gym, hash([_w.seed, int(ev.id), int(_c.r), "ginasio"]))
	var hero := _dressed("balanca" if String(_c.phase) == "peso" else "treino")
	var at: Vector2 = _spot("entrada").at
	var face := PI
	if _from == "luta":
		at = (_spot("jaula").at as Vector2) + Vector2(-0.9, 0.5)
		hero.tired = clampf(float((_c.body as Dictionary).gas) * 1.4, 0.0, 1.0)
	_view.put_hero(hero, at, face)
	_board_3d()


## O corpo do atleta: sem camisa até bater o peso, com a camisa da academia o resto do dia.
func _dressed(wear: String) -> RefCounted:
	var t := Day.home(_w)
	var b := Body.new()
	b.athlete(_view.room, _f, wear, Color("#16181D"), t.color1 if t != null else (_gym as Hall).c1, t.short if t != null else "")
	return b


## Troca de roupa no lugar, na hora em que a câmera corta.
func _change(wear: String) -> void:
	var was := _view.hero
	_view.hero = _dressed(wear)
	_view.hero.place(was.at, was.yaw)
	was.leave()


## A folha da chave pregada na parede do ginásio, com o que já foi escrito nela.
func _board_3d() -> void:
	var b: Dictionary = _gym.s.props.chave
	var vp := SubViewport.new()
	vp.size = Vector2i(960, 640)
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view.add_child(vp)
	var sh := Bracket.new()
	sh.still = true
	vp.add_child(sh)
	sh.size = Vector2(960, 640)
	sh.deal(_w, _f, _c)
	if String(_c.phase) == "peso" and int(_c.day) == 0:
		sh.blank(I18n.t("Sorteio às 9h"))
	_gym.s.picture(b.at, b.span, vp.get_texture(), float(b.turn), Color(0.86, 0.86, 0.86))


func _plates() -> Hud:
	var h := Plates.new()
	h.tool = "chave"
	return h


func _welcome() -> void:
	if bool(_c.get("over", false)):
		_mode = "folha"
		_outcome(_c.out)
		return
	if _from == "luta":
		_from = ""
		_after_fight()
		return
	_from = ""
	var ph := String(_c.phase)
	var small: String = I18n.t(DAYS[mini(int(_c.day), 3)]) if Am.days(_c.ev) > 1 else Am.venue(_c.ev)
	_hud.announce(Am.title(_c.ev), small)
	match ph:
		"peso":
			_word = _coach_says(Book.COACH_IN[String(_c.ev.k)] if int(_c.day) == 0 and (_c.fights as Array).is_empty() else Book.COACH_SCALE)
		"espera":
			_word = _coach_says([Book.GOALS[String(_c.goal)].t])


# --- Relógio do dia --------------------------------------------------------------------------

func _time() -> float:
	var plan: Array = Am.KINDS[String(_c.ev.k)].plan
	var day := int(_c.day)
	match String(_c.phase):
		"peso":
			return 470.0 + 60.0 * int(_c.sweat)
		"chave":
			return 540.0
		"noite":
			return 1290.0 - BLOCK * int(_c.left)
		"podio", "fim":
			return 1160.0
	var today := plan.filter(func(d: int) -> bool: return d == day).size()
	var at := int(_c.r) - plan.find(day)
	var hours: Array = STARTS[clampi(today, 1, 3)]
	return float(hours[clampi(at, 0, hours.size() - 1)]) - 12.0 - BLOCK * int(_c.left)


func _hour() -> String:
	var m := int(_clock)
	return "%02d:%02d" % [(m / 60) % 24, m % 60]


## A que horas é a próxima luta.
func _due() -> String:
	var was := int(_c.left)
	var at := _time() + 12.0 + BLOCK * was
	return "%02d:%02d" % [int(at) / 60, int(at) % 60]


# --- Gente -----------------------------------------------------------------------------------

func _cast() -> void:
	var wide := not OS.has_feature("mobile")
	var ph := String(_c.phase)
	_queue = [{"k": "tecnico"}]
	if ph == "podio":
		return
	if ph != "noite":
		for one: Array in _pair():
			_queue.append({"k": "jaula", "f": one[0], "i": one[1]})
	if wide or ph == "peso":
		_queue.append({"k": "mesario"})
	if wide and ph in ["espera", "chave"] and Am.foe(_w, _f) != null:
		_queue.append({"k": "rival"})
	if wide:
		for i in mini((_c.fam as Array).size(), 2 if AppSettings.fight_quality < 2 else 3):
			_queue.append({"k": "familia", "i": i})


## Dois da chave que estão lutando agora, enquanto ele espera a vez.
func _pair() -> Array:
	if int(_c.r) >= (_c.tree as Array).size():
		return []
	for m: Array in _c.tree[int(_c.r)]:
		if int(m[0]) == _f.id or int(m[1]) == _f.id:
			continue
		var a := Am.who(_w, _f, int(m[0]))
		var b := Am.who(_w, _f, int(m[1]))
		if a != null and b != null:
			return [[a, 0], [b, 1]]
	return []


func _enter(one: Dictionary) -> void:
	var b := Body.new()
	var t := Day.home(_w)
	var c1 := t.color1 if t != null else Color("#3B4A5C")
	Human3D.reduce = not (String(one.k) == "tecnico" and AppSettings.fight_quality >= 1)
	match String(one.k):
		"tecnico":
			var c := Day.coach(_w)
			b.person(_view.room, {"seed": int(c.face), "ethnic": int(c.eth), "age": int(c.age), "fem": int(c.get("fem", 0)), "name": String(c.name)}, "tecnico", c1, t.color2 if t != null else Color.WHITE)
			b.role = "tecnico"
			var at := _coach_spot()
			_view.add_person(b, at[0], at[1])
			b.perform("cruza", {"home": b.yaw})
		"mesario":
			b.person(_view.room, {"seed": absi(hash([_w.seed, "mesario", _c.ev.id])) % 9999, "ethnic": 1 + absi(int(_c.ev.id)) % 3, "age": 52, "fem": absi(int(_c.ev.id)) % 2, "name": I18n.t("Mesa")}, "oficial", Color("#1B1E24"), Color.WHITE)
			b.role = "mesario"
			var spot: Array = _gym.s.props.mesario
			_view.add_person(b, spot[0], spot[1])
			b.perform("anota", {"home": b.yaw})
		"jaula":
			b.athlete(_view.room, one.f, "luta")
			b.role = ""
			var side := -1.0 if int(one.i) == 0 else 1.0
			var mid: Vector2 = (_gym as Hall).cage_at
			var post := {"act": "dupla", "at": mid + Vector2(0.62 * side, 0.1), "face": 0.0 if side < 0.0 else PI, "y": Hall.DECK}
			_view.add_person(b, post.at, post.face)
			_life.put(b, post)
			b.act_data["mute"] = true
		"rival":
			var o := Am.foe(_w, _f)
			b.athlete(_view.room, o, "treino", Color("#7A1620"), Color.WHITE, "")
			b.role = "rival"
			var warm: Vector2 = _gym.s.props.aquece
			_view.add_person(b, warm + Vector2(-1.5, -0.3), 0.3)
			b.perform("sombra" if float((_c.body as Dictionary).gas) < 0.5 else "aquece", {"home": b.yaw})
		"familia":
			_relative(int(one.i))
			b = null
	Human3D.reduce = false


## Quem veio da casa dele, encostado na grade da arquibancada.
func _relative(i: int) -> RefCounted:
	var p := People.by_id(_w, int((_c.fam as Array)[i]))
	if p.is_empty():
		return null
	var b := Body.new()
	Human3D.reduce = true
	b.person(_view.room, {"seed": int(p.get("face", 1)), "ethnic": int(p.get("eth", _f.eth)), "age": People.age(_w, p), "fem": int(p.get("fem", 0)), "name": String(p.name)}, "casa", Color("#4A5A70") if i % 2 == 0 else Color("#7A4A3A"), Color.WHITE)
	Human3D.reduce = false
	b.role = "familia"
	b.act_data["who"] = int(p.id)
	var s := _spot("familia")
	_view.add_person(b, (s.mark as Vector2) + Vector2(-0.9 + 0.8 * i, 0.30), -PI * 0.5)
	b.act_data["home"] = b.yaw
	return b


func _coach_spot() -> Array:
	var cage: Vector2 = (_gym as Hall).cage_at
	return [cage + Vector2(-(_gym as Hall).cage_r - Hall.APRON - 1.0, 1.75), -0.35]


func _coach_home(b: RefCounted) -> void:
	var at := _coach_spot()
	b.place((at[0] as Vector2) * M, at[1])
	b.perform("cruza", {"home": b.yaw})


func _coach() -> RefCounted:
	var c: RefCounted = _view.person("tecnico")
	if c == null:
		_enter({"k": "tecnico"})
		_queue = _queue.filter(func(q: Dictionary) -> bool: return String(q.k) != "tecnico")
		c = _view.person("tecnico")
	return c


func _say(text: String) -> String:
	var t := Pedidos.gender(_f, I18n.t(text))
	t = t.replace("#tec", String(Day.coach(_w).name).get_slice(" ", 0)).replace("#kg", Fmt.kg(Am.heavy(_f, _c))).replace("#hora", _due())
	var o := Am.foe(_w, _f)
	return t.replace("#opp", o.last if o != null else "")


func _pick_line(rows: Array, salt: Variant = 0) -> String:
	return _say(String(rows[absi(hash([_w.seed, _c.ev.id, _c.r, _c.day, _c.phase, _c.left, salt])) % rows.size()]))


func _coach_says(rows: Array) -> String:
	return "%s: %s" % [String(Day.coach(_w).name).get_slice(" ", 0), _pick_line(rows)]


# --- Números e o que está aberto --------------------------------------------------------------

func _bars() -> Array:
	var b: Dictionary = _c.body
	return [[I18n.t("Fôlego"), clampf(1.0 - float(b.gas) / 0.9, 0.0, 1.0), 0.0],
		[I18n.t("Pernas"), clampf(1.0 - maxf(float(b.legs), float(b.calf)) / 1.5, 0.0, 1.0), 0.0],
		[I18n.t("Corpo"), clampf(1.0 - float(b.body) / 1.3, 0.0, 1.0), 0.0],
		[I18n.t("Cabeça"), clampf(1.0 - float(b.head) / 2.5 * 0.75 - float(b.cut) / 1.05 * 0.25, 0.0, 1.0), 0.0]]


## O ponto que a organização espera.
func _next_id() -> String:
	match String(_c.phase):
		"peso":
			return "balanca"
		"chave":
			return "chave"
		"espera":
			return "jaula" if int(_c.left) <= 0 else ""
		"noite":
			return "saida" if int(_c.left) <= 0 else ""
		"podio":
			return "podio"
	return "saida"


func _numbers() -> void:
	if _view == null or _c.is_empty():
		return
	var h := _hud as Plates
	var ph := String(_c.phase)
	var o := Am.foe(_w, _f)
	h.total = Am.BLOCKS if ph == "espera" else (Am.EVENING if ph == "noite" else 0)
	h.open_n = int(_c.left) if ph in ["espera", "noite"] else 0
	h.unread = 0
	h.body_now(_bars())
	h.show_bars = ph in ["espera", "noite"]
	h.stars = int(_c.stars)
	h.goal = ""
	h.who = ""
	match ph:
		"peso":
			h.title = I18n.t("Pesagem")
			h.sub = I18n.t("Limite %s") % Fmt.kg(Am.limit(_f))
		"chave":
			h.title = I18n.t("Sorteio")
			h.sub = Am.title(_c.ev)
		"espera":
			h.title = Am.round_title(_c)
			h.sub = I18n.t("%s às %s") % [o.display_name() if o != null else "", _due()]
			h.goal = I18n.t(String(Book.GOALS[String(_c.goal)].s)) if String(_c.goal) != "" else ""
			h.who = String(Day.coach(_w).name).get_slice(" ", 0)
		"noite":
			h.title = I18n.t("Noite")
			h.sub = I18n.t("Amanhã, %s") % Am.round_title(_c).to_lower()
		"podio":
			h.title = I18n.t("Pódio")
			h.sub = Am.title(_c.ev)
		_:
			h.title = Am.title(_c.ev)
			h.sub = I18n.t("Fim do campeonato")
	h.must = _next_id()
	if ph == "espera" and int(_c.left) > 0:
		h.must = Am.advice(_w, _f)
	_clock_to = maxf(_clock, _time())
	_sync()


## Só aparece marcado o que dá para fazer agora.
func _sync() -> void:
	var ph := String(_c.phase)
	for s: Dictionary in _view.place.spots:
		var id := String(s.id)
		var name := ""
		match id:
			"balanca":
				name = I18n.t("Balança") if ph == "peso" else ""
			"chave":
				name = I18n.t("Chave") if ph != "peso" or int(_c.day) > 0 else ""
			"aquece":
				if ph == "peso":
					name = I18n.t("Corda") if Am.heavy(_f, _c) > 0.0 and int(_c.sweat) < 2 else ""
				else:
					name = I18n.t("Aquecimento") if Am.can(_w, _f, id) else ""
			"gelo", "deita", "come", "video", "fisio", "familia":
				name = I18n.t(String(Book.ACTS[id][0])) if Am.can(_w, _f, id) else ""
			"jaula":
				name = I18n.t("Jaula") if ph == "espera" else ""
			"podio":
				name = I18n.t("Pódio") if ph == "podio" else ""
			"saida":
				name = I18n.t("Ir dormir") if ph == "noite" else I18n.t("Saída")
		s["name"] = name


func _verb(spot: Dictionary) -> String:
	if spot.is_empty():
		return ""
	if spot.has("who"):
		return I18n.t("Falar com %s") % String(spot.name).get_slice(" ", 0) if String(spot.who.role) != "mesario" else I18n.t("Falar com a mesa")
	var id := String(spot.id)
	match id:
		"balanca":
			return I18n.t("Subir na balança")
		"chave":
			return I18n.t("Ver a chave")
		"jaula":
			return I18n.t("Entrar na jaula")
		"aquece":
			return I18n.t("Pular corda") if String(_c.phase) == "peso" else I18n.t("Aquecer")
		"podio":
			return I18n.t("Subir no pódio")
		"saida":
			return I18n.t("Ir dormir") if String(_c.phase) == "noite" else I18n.t("Ir embora")
	return I18n.t(String(Book.ACTS[id][1])) if Book.ACTS.has(id) else String(spot.name)


# --- Quadro ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	if _view == null or not is_visible_in_tree():
		return
	var step := minf(delta, 0.1)
	if _mode == "cena":
		_t += step
		if _run.is_valid():
			_run.call(_t)
		if _t >= _len:
			_end_scene()
	if _view == null:
		return
	if _clock < _clock_to:
		_clock = minf(_clock_to, _clock + step * maxf(20.0, (_clock_to - _clock) * 2.2))
		if _view.place.props.has("relogio"):
			(_view.place.props.relogio as Label3D).text = _hour()
	if _prop != null:
		_prop.global_position = _view.hero.hands[0]
	for one: Node3D in _medals:
		one.step(step)
	for one: Array in _flying:
		(one[0] as Node3D).position.y = move_toward((one[0] as Node3D).position.y, float(one[1]), step * 0.42 * M)
	_house(step)


## A arquibancada tem vida própria: conversa baixa e, de vez em quando, um golpe na jaula acorda todo mundo.
func _house(step: float) -> void:
	var crowd: Node3D = (_gym as Hall).crowd
	if crowd == null or String(_c.phase) == "noite":
		return
	_noise_t -= step
	if _noise_t <= 0.0:
		_noise_t = randf_range(5.0, 11.0)
		if _mode == "anda" and not _pair().is_empty():
			_heat = randf_range(0.45, 0.8)
			AudioManager.react("aplauso" if randf() < 0.5 else "uuuh", [-20.0, -16.0, -12.0][_tier])
	_heat = lerpf(_heat, 0.12 if _mode != "podio" else 0.9, 1.0 - exp(-step * 0.8))
	crowd.heat = _heat
	crowd.step(step)


## Uma cena curta: `run` recebe o segundo; `then` fecha. Um toque pula.
func _play(seconds: float, run: Callable, then: Callable) -> void:
	_mode = "cena"
	_t = 0.0
	_len = seconds if Anim.on() else 0.7
	_run = run
	_then = then


func _end_scene() -> void:
	var cb := _then
	_run = Callable()
	_then = Callable()
	_mode = "espera"
	if cb.is_valid():
		cb.call()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or UIManager.current() != self:
		return
	var press: bool = (e is InputEventScreenTouch or e is InputEventJoypadButton) and e.pressed
	if e is InputEventMouseButton:
		press = e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION
	elif e is InputEventKey:
		press = e.pressed and not e.echo and e.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	if press and _mode == "cena" and _t > 0.5:
		_t = _len
		get_viewport().set_input_as_handled()
	elif press and _mode == "folha" and _folio != null and not (e is InputEventScreenTouch or e is InputEventMouseButton) and not UIManager.has_modal():
		_turn_page()
		get_viewport().set_input_as_handled()


# --- O que fazer -----------------------------------------------------------------------------

func _open(spot: Dictionary) -> void:
	if spot.has("who"):
		_talk_to(spot.who)
		return
	match String(spot.id):
		"balanca":
			_scale_up()
		"chave":
			if String(_c.phase) == "chave":
				_open_tree("sorteio", _lots_done)
			else:
				_open_tree("ver", Callable())
		"jaula":
			_call_fight()
		"aquece":
			if String(_c.phase) == "peso":
				_skip_rope()
			else:
				_warm_menu()
		"podio":
			_ceremony()
		"saida":
			_ask_leave()
		_:
			_rest(String(spot.id))


func _phone() -> void:
	if _mode != "anda":
		return
	if String(_c.phase) == "peso" and int(_c.day) == 0:
		_refuse(I18n.t("O sorteio é depois da balança."))
	elif String(_c.phase) == "chave":
		_open_tree("sorteio", _lots_done)
	else:
		_open_tree("ver", Callable())


func _shoot(at: Vector3, span: Vector2, dir: Vector3, fov := 34.0, area := Rect2(0.04, 0.10, 0.92, 0.70)) -> void:
	var e := Lens.eye(size, at, span, dir, fov, area, _room_for(at, dir))
	_view.shot(e[0], e[1], e[2], true)


## Até onde a câmera recua nesta direção sem entrar na parede, na arquibancada nem atrás da grade da jaula.
func _room_for(at: Vector3, dir: Vector3) -> float:
	var hall := _gym as Hall
	var half: Vector3 = _gym.s.size * 0.5 - Vector3.ONE * 0.35
	var d := dir.normalized()
	var most := 7.5
	for i: int in [0, 2]:
		if absf(d[i]) > 0.01:
			most = minf(most, (signf(d[i]) * half[i] - at[i]) / d[i])
	if d.z > 0.01 and at.z < hall.front - 0.4:
		most = minf(most, (hall.front - 0.4 - at.z) / d.z)
	var from := Vector2(at.x, at.z) - hall.cage_at
	var flat := Vector2(d.x, d.z)
	var ring := hall.cage_r + 0.25
	if from.length() > ring and from.dot(flat) < 0.0:
		var a := flat.length_squared()
		var b := from.dot(flat)
		var root := b * b - a * (from.length_squared() - ring * ring)
		if root > 0.0:
			most = minf(most, (-b - sqrt(root)) / a)
	return maxf(1.3, most)


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Um dos tempos livres gasto com o corpo ou com a cabeça.
func _rest(k: String) -> void:
	if not Am.can(_w, _f, k):
		if String(_c.phase) == "podio":
			_refuse(I18n.t("Estão chamando para o pódio."))
		else:
			_refuse(I18n.t("Agora não dá mais tempo.") if int(_c.left) <= 0 else I18n.t("Isso você já fez."))
		return
	var got := Am.act(_w, _f, k)
	GameManager.save_now()
	var hero := _view.hero
	var spot := _spot(k)
	var coach: RefCounted = null
	var guests: Array = []
	hero.gaze = Vector3.INF
	match k:
		"gelo":
			var g: Dictionary = _gym.s.props.gelo
			hero.place((g.at as Vector2) * M, float(g.face))
			hero.perform("senta", {"seat": float(g.seat) * M, "lean": 0.34})
			var out := Vector2.from_angle(float(g.face))
			_slide_to_pail(hero, g.pail, out)
			_shoot(_v(g.at, 0.72) + _v(out * 0.3, 0.0), Vector2(1.5, 1.45), _v(out + out.orthogonal() * 0.8, 0.28), 34.0)
			AudioManager.play("grade", -22.0)
		"deita":
			var bed: Dictionary = _gym.s.props.colchonete
			var mid := Vector2(bed.at.x, bed.at.z)
			var pillow := Vector2(-0.78, 0).rotated(-float(bed.turn))
			hero.place((mid + pillow * 0.14) * M, (-pillow).angle())
			hero.perform("deita", {"bed": 0.16, "rate": lerpf(2.0, 4.2, float((got.was as Dictionary).gas))})
			var side := Vector2(-1, 0) if mid.x > 0.0 else Vector2(1, 0)
			if size.y > size.x:
				# Tela em pé: a câmera sobe no pé do colchonete e o corpo ocupa a altura.
				_shoot(_v(mid, 0.15), Vector2(1.25, 1.9), _v(-pillow.normalized() * 0.55 + side * 0.28, 1.2), 36.0)
			else:
				_shoot(_v(mid, 0.25), Vector2(2.1, 1.0), _v(side, 0.95), 36.0)
			AudioManager.crowd(0.06)
		"come":
			hero.place((spot.at as Vector2) * M, ((spot.mark as Vector2) - (spot.at as Vector2)).angle())
			hero.perform("come", {"t": 0.0})
			_hold_food()
			var to := ((spot.mark as Vector2) - (spot.at as Vector2)).normalized()
			_shoot(_v(spot.at, 1.18), Vector2(1.1, 1.3), _v(-to * 0.55 + to.orthogonal(), 0.10), 32.0)
		"video":
			coach = _coach()
			var eye: Vector2 = spot.mark
			var mine: Vector2 = spot.at
			var line := (mine - eye).normalized()
			hero.place((mine + line.orthogonal() * 0.22) * M, (-line).angle())
			coach.place((mine - line.orthogonal() * 0.52) * M, (-line).angle())
			hero.perform("calmo")
			coach.perform("aponta", {"up": -0.35, "side": wrapf((eye - (mine - line.orthogonal() * 0.52)).angle() - (-line).angle(), -PI, PI)})
			hero.gaze = _v(eye, 1.42) * M
			coach.gaze = hero.gaze
			_shoot(_v(mine, 1.42), Vector2(1.5, 1.2), _v(-line + line.orthogonal() * 0.35, 0.05), 32.0)
		"fisio":
			coach = _coach()
			var bed: Vector2 = spot.mark
			var way := ((spot.at as Vector2) - bed).normalized()
			hero.place((bed + way * 0.16) * M, way.angle())
			hero.perform("senta", {"seat": 0.75 * M, "lean": 0.10})
			coach.place((bed + way * 0.98) * M, (-way).angle())
			coach.perform("entrega", {"up": -0.95, "hold": 1.2})
			coach.gaze = Vector3.INF
			_shoot(_v(bed + way * 0.5, 1.15), Vector2(1.7, 1.5), _v(-way.orthogonal(), 0.12) + _v(way * 0.55, 0.0), 32.0)
		"familia":
			guests = _view.people.filter(func(p: RefCounted) -> bool: return String(p.role) == "familia")
			if guests.is_empty():
				var one := _relative(0)
				if one != null:
					guests = [one]
					_extra = one
			if not guests.is_empty():
				# Encosta na grade bem na frente de quem veio.
				hero.place(Vector2(guests[0].at.x, ((spot.mark as Vector2).y - 0.58) * M), PI * 0.5)
			hero.perform("calmo")
			for i in guests.size():
				guests[i].perform("fala" if i == 0 else "calmo")
				guests[i].talk = 1.0 if i == 0 else 0.0
				guests[i].gaze = hero.head
			if not guests.is_empty():
				hero.gaze = guests[0].head
			var gap := Vector2(hero.at.x / M, (spot.mark as Vector2).y - 0.12)
			_shoot(_v(gap, 1.38), Vector2(1.35 if size.y > size.x else 2.2, 1.15), Vector3(-1.0, 0.07, -0.50), 32.0)
	(_hud as Plates).tell(_say(String(got.t)), 3.6)
	_hud.near = {}
	_numbers()
	_play(3.6, func(t: float) -> void:
		if k == "come":
			hero.act_data["t"] = t
		elif k == "fisio" and coach != null:
			coach.act_data["hold"] = 1.15 + 0.10 * sin(t * 6.0), func() -> void:
			_up_again(spot)
			if coach != null:
				_coach_home(coach)
			for g: RefCounted in guests:
				g.talk = 0.0
				g.perform("", {"home": g.yaw}))


var _extra: RefCounted


## Desliza no banco até a canela cair dentro do balde, seja qual for o tamanho da perna.
func _slide_to_pail(hero: RefCounted, pail: Vector2, out: Vector2) -> void:
	hero._from = {}
	hero._blend = 1.0
	hero.tick(0.0)
	var side := out.orthogonal()
	var best := 0
	for i in 2:
		var foot := Vector2(hero.feet[i].x, hero.feet[i].z)
		if (foot - hero.at).dot(side) > (Vector2(hero.feet[best].x, hero.feet[best].z) - hero.at).dot(side):
			best = i
	var at := Vector2(hero.feet[best].x, hero.feet[best].z)
	hero.place(hero.at + side * (pail * M - at).dot(side), hero.yaw)


## Levanta, volta a andar e vê se já estão chamando.
func _up_again(spot: Dictionary) -> void:
	var hero := _view.hero
	hero.perform("")
	hero.gaze = Vector3.INF
	hero.root.position.y = 0.0
	hero.tired = clampf(float((_c.body as Dictionary).gas) * 1.2, 0.0, 1.0)
	if _prop != null:
		_prop.queue_free()
		_prop = null
	if _extra != null:
		_view.people.erase(_extra)
		_extra.leave()
		_extra = null
	AudioManager.crowd(0.25)
	_mode = "anda"
	_numbers()
	(_hud as Plates).caption_t = 0.0
	# Levanta olhando para o próximo lugar: a câmera mostra o caminho sem ninguém explicar.
	_view.put_hero(hero, spot.at, _toward(spot.at))
	_view.release_shot()
	if String(_c.phase) == "espera" and int(_c.left) <= 0:
		_called()


func _toward(from: Vector2) -> float:
	var next := _spot((_hud as Plates).must)
	var goal: Vector2 = next.at if not next.is_empty() else (_gym as Hall).cage_at
	if goal.distance_to(from) < 0.6:
		goal = (_gym as Hall).cage_at
	return (goal - from).angle()


func _hold_food() -> void:
	_prop = Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#E8C23A")
	mat.roughness = 0.6
	for i in 5:
		var ball := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.016 * M
		mesh.height = 0.062 * M
		ball.mesh = mesh
		ball.material_override = mat
		var a := lerpf(-0.9, 0.9, i / 4.0)
		ball.position = Vector3(0, (0.085 * sin(a) + 0.03), 0.085 * (1.0 - cos(a))) * M
		ball.rotation.x = a
		_prop.add_child(ball)
	_view.room.add_child(_prop)


## Chamaram: o nome dele ecoa no ginásio.
func _called() -> void:
	var o := Am.foe(_w, _f)
	if o == null:
		return
	_hud.announce("%s × %s" % [_f.last, o.last], I18n.t("Chamada para a jaula"))
	AudioManager.play("sino_round", -10.0)
	AudioManager.react("aplauso", -14.0)
	_heat = 0.8
	_word = _coach_says(Book.COACH_CALL)


# --- Balança ---------------------------------------------------------------------------------

func _scale_up() -> void:
	var s: Dictionary = _gym.s.props.balanca
	var at := Vector2(s.at.x, s.at.z)
	var hero := _view.hero
	hero.place(at * M, -PI * 0.5)
	hero.root.position.y = float(s.at.y) * M
	hero.perform("calmo")
	hero.gaze = _v(at + Vector2(0, -2.0), 1.5) * M
	var clerk: RefCounted = _view.person("mesario")
	if clerk != null:
		clerk.gaze = Vector3(at.x, 1.5, at.y) * M
	_shoot(_v(at, 1.28), Vector2(1.3, 1.25), Vector3(-1.0, 0.03, -0.80), 30.0, Rect2(0.08, 0.20, 0.84, 0.66))
	var h := _hud as Plates
	h.verdict = 0
	h.show_bars = false
	var kg := float(_c.kg)
	var fine := Am.heavy(_f, _c) <= 0.0
	var told := [false]
	AudioManager.play("torcida_suspense", -18.0)
	_play(3.4, func(t: float) -> void:
		if t < 1.9:
			# O ponteiro procura o peso: passa, volta e para.
			h.digits = Fmt.dec(kg + sin(t * 9.0) * 1.6 * pow(1.0 - t / 1.9, 1.6), 1)
		elif not told[0]:
			told[0] = true
			h.digits = Fmt.dec(kg, 1)
			h.verdict = 1 if fine else -1
			AudioManager.play("notify_good" if fine else "notify_bad", -8.0)
			if fine:
				hero.perform("muque", {"kind": 2})
				AudioManager.react("aplauso", -14.0)
				_heat = 0.6
			else:
				hero.perform("baixa"), func() -> void: _weighed(fine))


func _weighed(fine: bool) -> void:
	var h := _hud as Plates
	h.digits = ""
	var tries := int(_c.sweat)
	Am.weigh(_w, _f)
	GameManager.save_now()
	if fine:
		# Bateu: veste a camisa da academia enquanto a câmera troca de plano.
		_change("treino")
	_up_again(_spot("balanca"))
	if fine:
		if String(_c.phase) == "espera":
			_word = _coach_says([Book.GOALS[String(_c.goal)].t])
		return
	if tries >= 2:
		_hud.say(_coach_says([Book.COACH_MISS]), 5.0)
		return
	_ask_as = "peso"
	_beside(_spot("balanca").at + Vector2(0.4, 0.5))


func _after_scale(key: String) -> void:
	match key:
		"corda":
			_skip_rope()
		"solta":
			_sweated(0.5)


func _skip_rope() -> void:
	if int(_c.sweat) >= 2 or Am.heavy(_f, _c) <= 0.0:
		_refuse(I18n.t("O peso já está certo."))
		return
	_mode = "treino"
	_change("casa")
	var d := Rope.new()
	_drill = d
	d.ctx = {"spot": (_gym.s.props.aquece as Vector2) * M, "face": 0.0, "seconds": 20.0}
	d.off = 0.0
	d.touch = _pad.touch
	d.pad = _pad.stickpad
	add_child(d)
	move_child(_shade, -1)
	d.begin(_view, _view.hero, _f.a("cardio"), hash([_w.seed, _c.ev.id, _c.day, _c.sweat]))
	d.finished.connect(func(score: float, _parts: Array) -> void:
		_drill.queue_free()
		_drill = null
		_sweated(score))


func _sweated(score: float) -> void:
	var off := Am.sweat(_w, _f, score)
	GameManager.save_now()
	_change("balanca")
	_up_again(_spot("aquece"))
	_hud.say(I18n.t("Saíram %s. De volta à balança.") % Fmt.kg(off), 4.0)
	AudioManager.play("notify_good", -12.0)


# --- Chave -----------------------------------------------------------------------------------

## Abre a folha da chave. `kind`: "sorteio" escreve os nomes, "rodada" o que acabou de acontecer, "ver" só mostra.
func _open_tree(kind: String, done: Callable) -> void:
	_mode = "folha"
	var sh := Bracket.new()
	sh.deal(_w, _f, _c)
	var tall := size.y > size.x
	var wide := size.x - 32.0 if tall else minf(size.x - 90.0, 1240.0 * Z.k)
	var first := (_c.tree[0] as Array).size()
	var high := clampf(Bracket.tall_for(first, wide), 320.0 * Z.k, size.y - 126.0 * Z.k)
	if not tall and first > 1:
		high = clampf(high, 560.0 * Z.k, size.y - 126.0 * Z.k)
	_page(sh, Vector2(wide, high), func() -> void:
		if sh.writing():
			sh.skip()
			return
		_shut_page()
		_mode = "anda"
		if done.is_valid():
			done.call())
	match kind:
		"sorteio":
			sh.draw_lots()
		"rodada":
			var r := maxi(0, (_c.fights as Array).size() - 1)
			sh.write_round(r, int(_c.get("place", 0)) > 1)


## Uma folha no meio da tela com o botão de fita embaixo.
func _page(sh: Control, span: Vector2, go: Callable, words := "") -> void:
	_folio = Control.new()
	_folio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_folio.mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_folio.add_child(dim)
	add_child(_folio)
	move_child(_shade, -1)
	_folio.add_child(sh)
	var foot := 78.0 * Z.k
	sh.size = span
	sh.position = Vector2((size.x - span.x) * 0.5, maxf(14.0, (size.y - span.y - foot) * 0.5))
	_folio_go = go
	var b := Parts.Go.new()
	b.words = words if words != "" else I18n.t("Continuar")
	b.size = Vector2(minf(320.0 * Z.k, size.x - 48.0), 58.0 * Z.k)
	b.position = Vector2((size.x - b.size.x) * 0.5, sh.position.y + span.y + 12.0 * Z.k)
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(_turn_page)
	_folio.add_child(b)
	if Anim.on():
		sh.pivot_offset = span * 0.5
		sh.scale = Vector2(0.94, 0.94)
		_folio.modulate.a = 0.0
		var tw := _folio.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(sh, ^"scale", Vector2.ONE, 0.20)
		tw.tween_property(_folio, ^"modulate:a", 1.0, 0.14)


func _turn_page() -> void:
	if _folio != null and _folio_go.is_valid():
		AudioManager.click()
		_folio_go.call()


func _shut_page() -> void:
	if _folio != null:
		_folio.queue_free()
		_folio = null


func _lots_done() -> void:
	Am.seen_draw(_w)
	GameManager.save_now()
	_numbers()
	_hud.say(_coach_says([Book.GOALS[String(_c.goal)].t]), 5.0)


# --- Aquecimento e luta ----------------------------------------------------------------------

func _warm_menu() -> void:
	if not Am.can(_w, _f, "aquece"):
		_refuse(I18n.t("Agora não dá mais tempo."))
		return
	_mode = "conversa"
	var picked := [""]
	_talk.touch = _pad.touch
	_talk.pad = _pad.stickpad
	_talk.open({"name": I18n.t("Aquecimento"), "role": "", "lines": [], "options": [{"k": "manopla", "t": I18n.t("Manopla com o técnico")}, {"k": "solto", "t": I18n.t("Só soltar o corpo")}, {"k": "", "t": I18n.t("Agora não")}]}, func(key: String) -> Dictionary:
		picked[0] = key
		return {}, func() -> void: _after_warm_menu(String(picked[0])))


func _after_warm_menu(key: String) -> void:
	_mode = "anda"
	match key:
		"manopla":
			_mitts()
		"solto":
			_loosen()


func _loosen() -> void:
	var got := Am.act(_w, _f, "aquece", 0.45)
	GameManager.save_now()
	var spot := _spot("aquece")
	var hero := _view.hero
	var mid: Vector2 = _gym.s.props.aquece
	hero.place(mid * M, 0.4)
	hero.perform("sombra", {"clip": "sombra_b"})
	_shoot(_v(mid, 0.98), Vector2(1.9, 1.95), Vector3(0.50, 0.05, 1.0), 34.0)
	(_hud as Plates).tell(_pick_line(Book.LOOSE), 3.6)
	_numbers()
	_play(3.6, Callable(), func() -> void: _up_again(spot))


func _mitts() -> void:
	_mode = "treino"
	var coach := _coach()
	coach.act_data["mute"] = true
	var d: Control = (load(DRILLS["manopla"]) as GDScript).new()
	_drill = d
	var mid: Vector2 = _gym.s.props.aquece
	d.ctx = {"gym": _gym, "coach": coach, "mates": [], "w": _w, "f": _f, "opp": Am.foe(_w, _f), "spot": mid * M, "face": 0.35, "marks": {}, "borrow": func(_p: RefCounted) -> void: pass}
	d.touch = _pad.touch
	d.pad = _pad.stickpad
	add_child(d)
	move_child(_shade, -1)
	d.begin(_view, _view.hero, (_f.a("maos") + _f.a("defesa")) * 0.5, hash([_w.seed, _c.ev.id, _c.r, _c.left]))
	d.finished.connect(func(score: float, _parts: Array) -> void:
		_drill.queue_free()
		_drill = null
		coach.act_data["mute"] = false
		_coach_home(coach)
		var got := Am.act(_w, _f, "aquece", score)
		GameManager.save_now()
		_up_again(_spot("aquece"))
		if int(_c.left) > 0:
			_hud.say(_say(String(got.t)), 3.6))


func _call_fight() -> void:
	if String(_c.phase) != "espera":
		return
	_ask_as = "luta"
	_beside(_spot("jaula").at)


## O técnico chega perto do atleta e a conversa começa com os dois no quadro.
func _beside(at: Vector2) -> void:
	var hero := _view.hero
	var coach := _coach()
	var cage: Vector2 = (_gym as Hall).cage_at
	var out := (at - cage).normalized()
	hero.place(at * M, (-out).angle())
	coach.place((at + out * 0.25 + out.orthogonal() * 1.0) * M, (-out).angle())
	_talk_to(coach)


## Caminha até a porta da jaula, a tela escurece e a luta começa.
func _go_in(how: String) -> void:
	_word = ""
	if how == "ja":
		_last = Am.quick(_w, _f)
		GameManager.save_now()
		_after_fight()
		return
	var hero := _view.hero
	var gate: Vector2 = _spot("jaula").at
	var start := gate + Vector2(-2.9, 0.9)
	hero.perform("")
	_view.put_hero(hero, start, (gate - start).angle())
	hero.entry = "concentrado"
	hero.lead = true
	hero.will = (gate - start).normalized() * 1.25 * M
	var coach := _coach()
	coach.perform("")
	coach.place((start + Vector2(-0.9, 0.75)) * M, (gate - start).angle())
	coach.lead = true
	coach.will = hero.will * 0.96
	_shoot(_v(gate, 1.45), Vector2(2.6, 2.1), Vector3(-1.0, 0.20, 0.75), 40.0)
	AudioManager.react("grito", -8.0)
	_heat = 1.0
	_play(2.5, func(t: float) -> void:
		_heat = 1.0
		_holding = true
		_shade.color.a = smoothstep(1.7, 2.45, t), func() -> void:
			hero.lead = false
			hero.will = Vector2.ZERO
			_shade.color.a = 1.0
			_start_fight(how))


func _start_fight(how: String) -> void:
	var aw := Am.bout_world(_w, _f)
	if aw == null:
		_holding = false
		_mode = "anda"
		return
	_from = "luta"
	_last = {}
	GameManager.flush()
	UIManager.push("fight", {"exhibition": aw, "bout": aw.bouts.keys()[0], "spectator": true, "control": 0 if how == "luta" else -1, "view": AppSettings.fight_view,
		"campaign_walk": false, "portal": 1, "campaign_result": _fought})
	_hide_scene()


func _fought(aw: GameWorld) -> void:
	_last = Am.record(_w, _f, aw)
	GameManager.save_now()


## Voltou da jaula: a caneta escreve o resultado na chave e o técnico diz o que viu.
func _after_fight() -> void:
	if _last.is_empty():
		_numbers()
		return
	_numbers()
	_open_tree("rodada", _verdict)


func _verdict() -> void:
	var won := bool(_last.won)
	var rows: Array = Book.COACH_WIN if won else (Book.COACH_KO if String(_last.m) in ["KO", "TKO"] else Book.COACH_LOSS)
	if String(_c.phase) == "podio":
		rows = Book.PODIUM[int(_c.place)]
	var line := _coach_says(rows)
	if bool(_last.ok):
		line += " " + I18n.t(Book.COACH_STAR)
	_last = {}
	_numbers()
	_hud.say(line, 5.5)
	if String(_c.phase) == "noite":
		_word = _coach_says(Book.COACH_NIGHT)


# --- Conversas -------------------------------------------------------------------------------

func _lines_of(b: RefCounted, key: Dictionary) -> Dictionary:
	match String(b.role):
		"tecnico":
			return _coach_lines(key)
		"rival":
			return _rival_lines(key)
		"mesario":
			return {"name": I18n.t("Mesa"), "role": "", "lines": [_pick_line(Book.DESK)], "options": []}
		"familia":
			return {"name": String(key.name), "role": "", "lines": [_pick_line(Book.FAMILY, int(b.act_data.get("who", 0)))], "options": []}
	return {"name": String(key.name), "role": "", "lines": [], "options": []}


func _coach_lines(key: Dictionary) -> Dictionary:
	var lines: Array = []
	if _ask_as == "luta":
		var left := int(_c.left)
		var options: Array = [{"k": "luta", "t": I18n.t("Lutar")}, {"k": "ver", "t": I18n.t("Assistir")}, {"k": "ja", "t": I18n.t("Ver só o resultado")}]
		lines = [_pick_line(Book.COACH_CALL), _say(String(Book.GOALS[String(_c.goal)].t))]
		if left > 0:
			options.append({"k": "", "t": I18n.t("Ainda não")})
			lines = [I18n.t("Ainda sobra tempo para mais uma coisa.") if left == 1 else I18n.t("Ainda sobra tempo para mais %d coisas.") % left]
		return {"name": String(key.name), "role": "Técnico", "lines": lines, "options": options}
	if _ask_as == "peso":
		return {"name": String(key.name), "role": "Técnico", "lines": [_pick_line(Book.COACH_HEAVY) if int(_c.sweat) == 0 else _say(Book.COACH_LAST)],
			"options": [{"k": "corda", "t": I18n.t("Pular corda de agasalho")}, {"k": "solta", "t": I18n.t("Deixar o técnico puxar o treino")}, {"k": "", "t": I18n.t("Agora não")}]}
	match String(_c.phase):
		"peso":
			lines = [_pick_line(Book.COACH_SCALE)]
		"espera":
			lines = [_say(String(Book.GOALS[String(_c.goal)].t))]
			var k := Am.advice(_w, _f)
			if k != "":
				lines.append(_pick_line(Book.ADVICE[k]))
		"noite":
			lines = [_pick_line(Book.COACH_NIGHT)]
		"podio":
			lines = [_pick_line(Book.PODIUM[int(_c.place)])]
		_:
			lines = [_pick_line(Book.COACH_LOSS)]
	return {"name": String(key.name), "role": "Técnico", "lines": lines, "options": []}


func _rival_lines(key: Dictionary) -> Dictionary:
	var o := Am.foe(_w, _f)
	if o == null or _c.has("spoke"):
		return {"name": String(key.name), "role": "", "lines": [I18n.t("Lá dentro a gente conversa.")], "options": []}
	var met: Array = Am.find(_w, o.id).get("met", [0, 0])
	var kind := "novo"
	if int(met[0]) + int(met[1]) > 0:
		kind = "empate" if int(met[0]) == int(met[1]) else ("venceu" if int(met[0]) > int(met[1]) else "perdeu")
	return {"name": String(key.name), "role": "Próximo adversário", "lines": [_pick_line(Book.RIVAL[kind])],
		"options": Book.RIVAL_SAY.keys().map(func(k: String) -> Dictionary: return {"k": k, "t": I18n.t(String(Book.RIVAL_SAY[k][0]))})}


func _answer(who: Dictionary, k: String) -> Dictionary:
	if _ask_as != "":
		_said = k
		return {}
	if String(who.role) != "rival" or not Book.RIVAL_SAY.has(k):
		return {}
	Am.speak(_w, k)
	GameManager.save_now()
	var back: Array = Book.RIVAL_SAY[k][1]
	if back.is_empty():
		return {}
	if k == "fogo":
		AudioManager.react("uuuh", -14.0)
		_heat = 0.7
	return {"name": String(who.name), "role": "Próximo adversário", "lines": [{"t": I18n.t(String(Book.RIVAL_SAY[k][0])), "me": true}, _pick_line(back, k)], "options": []}


func _end_talk(b: RefCounted) -> void:
	super._end_talk(b)
	var was := _ask_as
	var key := _said
	_ask_as = ""
	_said = ""
	if was == "luta" and key != "":
		_go_in(key)
		return
	if was == "peso" and key != "":
		_after_scale(key)
		return
	if String(b.role) in ["mesario", "familia", "rival"]:
		b.perform({"mesario": "anota", "familia": "", "rival": "sombra"}[String(b.role)], {"home": b.act_data.get("home", b.yaw)})


# --- Noite e manhã ---------------------------------------------------------------------------

func _ask_leave() -> void:
	if _mode != "anda":
		return
	var ph := String(_c.phase)
	if ph == "fim":
		_go_home()
		return
	_mode = "conversa"
	var options: Array = []
	var line := ""
	match ph:
		"noite":
			line = I18n.t("Amanhã, balança às oito.")
			options = [{"k": "dormir", "t": I18n.t("Ir dormir")}]
		"podio":
			line = I18n.t("Seu lugar no pódio está vazio.")
			options = [{"k": "casa", "t": I18n.t("Receber a medalha e ir embora")}]
		_:
			line = I18n.t("O campeonato não acabou.")
			options = [{"k": "rapido", "t": I18n.t("Deixar o resto do dia com o técnico")}]
	options.append({"k": "menu", "t": I18n.t("Sair do ginásio e voltar depois")})
	options.append({"k": "", "t": I18n.t("Continuar aqui")})
	var picked := [""]
	_talk.touch = _pad.touch
	_talk.pad = _pad.stickpad
	_talk.open({"name": _f.display_name(), "role": "", "lines": [line], "options": options}, func(key: String) -> Dictionary:
		picked[0] = key
		return {}, func() -> void: _door(String(picked[0])))


func _door(key: String) -> void:
	_mode = "anda"
	match key:
		"dormir":
			_sleep()
		"casa":
			_go_home()
		"rapido":
			_rush()
		"menu":
			_exit()


func _dark(text: String) -> void:
	_mode = "espera"
	_holding = true
	_shade.mouse_filter = MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_shade, "color:a", 1.0, 0.35 if Anim.on() else 0.02)
	await tw.finished
	if text == "":
		return
	_card = Label.new()
	_card.text = text.to_upper()
	_card.add_theme_font_override(&"font", UfcTv.heavy())
	_card.add_theme_font_size_override(&"font_size", roundi(64 * Z.k))
	_card.add_theme_color_override(&"font_color", Color.WHITE)
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_card)
	await get_tree().create_timer(1.1 if Anim.on() else 0.05).timeout


func _sleep() -> void:
	await _dark(I18n.t(DAYS[mini(int(_c.day) + 1, 3)]))
	if not is_inside_tree():
		return
	Am.sleep(_w, _f)
	GameManager.save_now()
	_from = "dia"
	_rebuild()


## O técnico conduz o resto do campeonato: nada se perde, só não se vê.
func _rush() -> void:
	await _dark("")
	if not is_inside_tree():
		return
	var out := Am.auto(_w, _f)
	GameManager.save_now()
	_holding = false
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_mode = "folha"
	_numbers()
	_outcome(out)


# --- Pódio e volta para casa -----------------------------------------------------------------

## Os quatro do pódio: ouro no meio, prata de um lado, os dois bronzes do outro.
func _ceremony() -> void:
	if String(_c.phase) != "podio":
		return
	var hall := _gym as Hall
	var place := int(_c.place)
	_hud.near = {}
	_mode = "espera"
	# Sai quem não sobe: o celular aguenta quatro pessoas de corpo inteiro.
	for b: RefCounted in _view.people.duplicate():
		if String(b.role) != "tecnico" or OS.has_feature("mobile"):
			_view.people.erase(b)
			b.leave()
	_queue = []
	var order: Array = []
	for i in 3:
		for p: Array in Am.places(_c):
			if int(p[1]) == i + 1:
				order.append([int(p[0]), i + 1])
	var hero := _view.hero
	var others := 3 if not OS.has_feature("mobile") else 2
	var at3 := 2
	var nations: Array = []
	for it: Array in order:
		var slot := int(it[1]) - 1
		if int(it[1]) == 3:
			slot = at3
			at3 += 1
		var step: Vector3 = hall.steps[mini(slot, 3)]
		nations.append([Am.who(_w, _f, int(it[0])).nation, step])
		var b: RefCounted = hero
		if int(it[0]) != _f.id:
			if others <= 0:
				continue
			others -= 1
			b = Body.new()
			Human3D.reduce = true
			b.athlete(_view.room, Am.who(_w, _f, int(it[0])), "treino", [Color("#7A1620"), Color("#1E3A5F"), Color("#35523A")][slot % 3], Color.WHITE, "")
			Human3D.reduce = false
			_view.add_person(b, Vector2(step.x, step.z), PI * 0.5)
			b.act_data["mute"] = true
			_neck(b, int(it[1]))
		b.place(Vector2(step.x, step.z) * M, PI * 0.5)
		b.root.position.y = step.y * M
		b.perform("calmo")
	# Quem entrega a medalha, com a fita nas mãos.
	var clerk := Body.new()
	Human3D.reduce = true
	clerk.person(_view.room, {"seed": absi(hash([_w.seed, "presidente", _c.ev.id])) % 9999, "ethnic": 1, "age": 58, "fem": 0, "name": ""}, "terno", Color("#15171C"), Color.WHITE)
	Human3D.reduce = false
	var mine: Vector3 = hall.steps[0 if place == 1 else (1 if place == 2 else 2)]
	_view.add_person(clerk, Vector2(mine.x + 0.03, mine.z + 0.84), -PI * 0.5)
	clerk.act_data["mute"] = true
	clerk.perform("entrega", {"up": mine.y * 1.9 - 0.20, "hold": 0.0})
	clerk.gaze = hero.head
	hero.gaze = clerk.head
	var medal := _neck(hero, place, clerk)
	AudioManager.react("aplauso", -6.0)
	AudioManager.crowd(0.7)
	_heat = 0.9
	# A câmera fica entre o pódio e a jaula; de lado, no celular, para o corpo caber em pé.
	var tall := size.y > size.x
	if tall:
		_shoot(Vector3(mine.x, 1.35, mine.z + 0.25), Vector2(1.9, 2.7), Vector3(0.95, 0.10, 0.75), 36.0)
	else:
		_shoot(Vector3(hall.steps[0].x + 0.55, 1.35, mine.z), Vector2(4.4, 2.5), Vector3(0.42, 0.08, 1.0), 34.0)
	var done := [false, false, false]
	_play(6.2, func(t: float) -> void:
		_heat = maxf(_heat, 0.75)
		if t > 1.6 and not done[0]:
			done[0] = true
			hero.perform("baixa")
			clerk.perform("entrega", {"up": mine.y * 1.9 - 0.20})
			clerk.gaze = Vector3.INF
			_shoot(Vector3(mine.x, mine.y + 1.35, mine.z + 0.15), Vector2(1.25, 1.15), Vector3(1.0, 0.05, 0.62), 30.0)
		if t > 2.62 and not done[1]:
			done[1] = true
			medal.drop()
			AudioManager.play("achievement", -6.0)
			AudioManager.react("explode" if place == 1 else "aplauso", -5.0)
			_view.pop(0.9)
			_heat = 1.0
		if t > 3.3 and not done[2]:
			done[2] = true
			hero.gaze = Vector3.INF
			hero.perform("calmo")
			clerk.perform("")
			clerk.lead = true
			clerk.will = Vector2(1.25, 0.95) * M
			_shoot(Vector3(mine.x, mine.y + 1.30, mine.z), Vector2(1.5, 1.5), Vector3(0.55, 0.04, 1.0), 30.0), func() -> void:
		_view.people.erase(clerk)
		clerk.leave()
		if String(_c.ev.k) in ["cont", "mun"]:
			_anthem(nations, mine)
		else:
			_pose_podium(mine))


## Pódio internacional: as três bandeiras sobem devagar e o ginásio fica em silêncio.
func _anthem(nations: Array, mine: Vector3) -> void:
	var hall := _gym as Hall
	var codes: PackedStringArray = Hall.FLAGS._codes
	var atlas := Vector2(Hall.FLAGS.FLAGS.get_size())
	for i in nations.size():
		var index := codes.find(String(nations[i][0]))
		if index < 0:
			continue
		var tall := 0.95 if i == 0 else 0.72
		var x: float = hall.steps[0].x + [0.56, -1.30, 1.90, 3.20][i]
		var part := Rect2(Vector2(104 * (index % 16) + 4, 72 * (index >> 4) + 4) / atlas, Vector2(96, 64) / atlas)
		var n: MeshInstance3D = _gym.s.slice(Vector3(x, 1.6, mine.z - 0.62), Vector2(tall * 1.5, tall), Hall.FLAGS.FLAGS, part, 0.0, Color(0.92, 0.92, 0.92))
		_flying.append([n, (4.35 if i == 0 else 3.75) * M])
	var hero := _view.hero
	hero.perform("peito")
	hero.gaze = Vector3(hall.steps[0].x + 0.56, 5.2, mine.z + 3.0) * M
	AudioManager.crowd(0.05)
	var tall := size.y > size.x
	_shoot(Vector3(hall.steps[0].x + 0.55, 2.45, mine.z), Vector2(2.6 if tall else 5.0, 4.3), Vector3(0.30, -0.10, 1.0), 40.0, Rect2(0.04, 0.06, 0.92, 0.88))
	(_hud as Plates).tell(_say(String(Book.ANTHEM[int(_c.place)])), 6.0)
	var close := [false]
	_play(7.4, func(t: float) -> void:
		_heat = 0.25
		if t > 4.4 and not close[0]:
			close[0] = true
			_shoot(Vector3(mine.x, mine.y + 1.50, mine.z), Vector2(0.95, 0.85), Vector3(0.62, -0.05, 1.0), 26.0), func() -> void:
		hero.gaze = Vector3.INF
		_heat = 1.0
		AudioManager.react("aplauso", -5.0)
		_pose_podium(mine))


const POSES := [["ergue", "Mostrar a medalha"], ["morde", "Morder a medalha"], ["muque", "Muque"], ["plateia", "Chamar a torcida"]]


## Hora da foto: cada pose dispara os flashes; a primeira vira a foto do feed.
func _pose_podium(mine: Vector3) -> void:
	_mode = "conversa"
	# No celular o fotógrafo fica de lado, onde cabe recuar; ele vira o corpo para a lente.
	var tall := size.y > size.x
	var lens := Vector2(0.80, 0.70) if tall else Vector2(0.24, 1.0)
	_view.hero.place(Vector2(mine.x, mine.z) * M, lens.angle())
	_view.hero.perform("calmo")
	_shoot(Vector3(mine.x, mine.y + 1.20, mine.z), Vector2(1.35, 1.40), _v(lens, 0.02), 30.0, Rect2(0.05, 0.10, 0.90, 0.50) if tall else Rect2(0.42, 0.05, 0.54, 0.90))
	var options: Array = POSES.map(func(p: Array) -> Dictionary: return {"k": p[0], "t": I18n.t(String(p[1]))})
	options.append({"k": "", "t": I18n.t("Descer do pódio")})
	var scene := {"name": I18n.t(["Ouro", "Prata", "Bronze"][int(_c.place) - 1]), "role": "", "lines": [], "options": options}
	var shot := [false]
	_talk.touch = _pad.touch
	_talk.pad = _pad.stickpad
	_talk.open(scene, func(key: String) -> Dictionary:
		if key == "":
			return {}
		_view.hero.perform(key, {"kind": 0} if key == "muque" else {})
		_heat = 1.0
		AudioManager.react("grito" if key == "plateia" else "aplauso", -7.0)
		_flashes(shot)
		return scene.duplicate(true), func() -> void: _down_podium())


func _flashes(shot: Array) -> void:
	for i in 3:
		await get_tree().create_timer(0.34 + 0.16 * i).timeout
		if not is_inside_tree() or _view == null:
			return
		AudioManager.play("flash", -8.0, 0.08)
		_view.pop(0.8)
		if i == 1 and not shot[0]:
			shot[0] = true
			_snap(1.0)


func _down_podium() -> void:
	_go_home()


func _neck(b: RefCounted, place: int, from: RefCounted = null) -> Node3D:
	var n := Medal.new()
	_view.room.add_child(n)
	b.tick(0.0)
	if from != null:
		from.tick(0.0)
	n.make(b, place, Wall.Art.tape(String(_c.ev.k), (_gym as Hall).c1), from)
	_medals.append(n)
	return n


func _go_home() -> void:
	_mode = "folha"
	_outcome(Am.finish(_w, _f) if not bool(_c.get("over", false)) else _c.out)
	GameManager.save_now()


func _outcome(out: Dictionary) -> void:
	if out.is_empty():
		_leave_hall()
		return
	var sh := Outcome.new()
	sh.fill(_w, _f, _c, out)
	var tall := size.y > size.x
	var span := Vector2(size.x - 36.0 if tall else 760.0 * Z.k, 0)
	span.y = minf(sh.tall(span.x), size.y - 110.0 * Z.k)
	_page(sh, span, func() -> void:
		if sh.busy():
			sh.skip()
			return
		_leave_hall(), I18n.t("Ir para casa"))
	sh.start()


func _leave_hall() -> void:
	Am.close(_w)
	GameManager.rev += 1
	GameManager.save_now()
	_exit()


func editor_back() -> bool:
	if _mode == "folha":
		_turn_page()
		return true
	if _mode == "cena":
		_t = _len
		return true
	return super.editor_back()
