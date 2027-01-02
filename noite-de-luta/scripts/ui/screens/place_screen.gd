extends BaseScreen
## A vida do atleta por dentro: anda pela academia, treina nos aparelhos, conversa com quem está lá e fecha a semana
## saindo pela porta. Os menus continuam valendo; aqui é o mesmo mundo visto do chão.
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Pad := preload("res://scripts/ui/gym3d/walk_pad.gd")
const Hud := preload("res://scripts/ui/gym3d/place_hud.gd")
const Talk := preload("res://scripts/ui/gym3d/talk_box.gd")
const Result := preload("res://scripts/ui/gym3d/drill_result.gd")
const Gym := preload("res://scripts/ui/gym3d/place_gym.gd")
const Life := preload("res://scripts/ui/gym3d/gym_life.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Words := preload("res://scripts/systems/athlete_talk.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const Crew := preload("res://scripts/systems/athlete_crew.gd")
const Rec := preload("res://scripts/ui/gym3d/rec_frame.gd")
const Poster := preload("res://scripts/ui/fightweek/shoot_poster.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const M := ArenaBowl.METER
const Lens := preload("res://scripts/ui/gym3d/place_lens.gd")
## Largura por altura do alto da tela inicial no celular.
const HOME_SHAPE := 1.37
const DRILLS := {
	"saco": "res://scripts/ui/gym3d/drill_bag.gd",
	"pera": "res://scripts/ui/gym3d/drill_pear.gd",
	"teto": "res://scripts/ui/gym3d/drill_cord.gd",
	"manopla": "res://scripts/ui/gym3d/drill_mitts.gd",
	"chutes": "res://scripts/ui/gym3d/drill_kicks.gd",
	"forca": "res://scripts/ui/gym3d/drill_lift.gd",
	"corrida": "res://scripts/ui/gym3d/drill_run.gd",
	"sprawl": "res://scripts/ui/gym3d/drill_sprawl.gd",
	"video": "res://scripts/ui/gym3d/drill_tape.gd",
}
## O que o atleta usa do próprio corpo em cada treino: define a dificuldade.
const SKILL := {"saco": ["maos", "potencia"], "pera": ["maos", "velocidade"], "teto": ["maos", "defesa"], "manopla": ["maos", "defesa"], "chutes": ["chutes", "movimentacao"], "forca": ["forca"], "corrida": ["cardio"], "sprawl": ["def_queda", "velocidade"], "video": ["qi"]}
## Hora do relógio da parede depois de cada sessão da semana.
const HOURS := ["08:10", "10:45", "16:20", "19:05", "20:30"]

var _w: GameWorld
var _f: Fighter
var _view: View
var _pad: Pad
var _hud: Hud
var _talk: Talk
var _gym: Gym
var _life: Life
var _drill: Control
## O quadro da câmera quando a produção está filmando, e o que ela achou no fim.
var _rec: Control
var _crew_said := ""
var _word := "" ## recado para quando a cartela de chegada sair
var _result: Result
var _mode := "anda"
var _queue: Array = []
var _queue_t := 0.0
var _speaker: RefCounted
var _listener: RefCounted
var _shade: ColorRect
var _holding := false
## Quanto ainda espera no escuro pela leitura do rosto dele.
var _face_t := 1.8
var _tier := 1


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
	if _f == null:
		return
	if _view == null:
		_build()
	else:
		_numbers()


func on_show() -> void:
	super.on_show()
	if _view != null:
		_pad.release()
		_numbers()
		AudioManager.screen_changed("place")


func on_hide() -> void:
	if _pad != null:
		_pad.release()


# --- Montagem --------------------------------------------------------------------------------

func _build() -> void:
	_scene()
	_controls()
	_numbers()
	_cast()
	_welcome()


## O lugar e o atleta dentro dele.
func _scene() -> void:
	var t := Day.home(_w)
	_tier = Day.tier(_w)
	var c1 := t.color1 if t != null else Color("#3B4A5C")
	var c2 := t.color2 if t != null else Color("#F1F0EC")
	_view = View.new()
	add_child(_view)
	_gym = Gym.new()
	var data := {"tier": _tier, "name": Day.gym_name(_w), "short": t.short if t != null else "", "c1": c1, "c2": c2,
		"seed": t.id if t != null else 1, "wins": int(_f.record.w), "flags": Day.wall_flags(_w, _f), "posters": _wall(), "clock": _hour()}
	if t != null:
		data["logo"] = GymLogo.texture(t, 256)
	_view.build(func(place: Node3D) -> void: _gym.build(place, data))
	_life = Life.new()
	_life.begin(_view, _gym, hash([_w.seed, _w.week, "salao"]))
	var hero := Body.new()
	hero.athlete(_view.room, _f, "treino", Color("#16181D"), c1, data.short)
	var door := _spot("saida")
	var into := ((door.at as Vector2) - (door.mark as Vector2)).normalized()
	var wish := String(params.get("go", ""))
	var goal_ := _spot(wish)
	if goal_.is_empty() and wish != "":
		goal_ = _spot("tatame")
	if goal_.is_empty():
		_view.put_hero(hero, (door.at as Vector2) + into * 1.9, into.angle())
	else:
		# Veio do quadro com a sessão escolhida: já entra na frente do aparelho.
		_view.put_hero(hero, goal_.at, ((goal_.mark as Vector2) - (goal_.at as Vector2)).angle())


## Comandos, o que se lê por cima da imagem, a caixa de conversa e o escuro das passagens.
func _controls() -> void:
	_view.near_changed.connect(_near)
	_view.arrived.connect(func(goal: Dictionary) -> void:
		if not goal.is_empty() and _mode == "anda":
			_open(goal))
	_pad = Pad.new()
	add_child(_pad)
	_pad.act.connect(_act)
	_pad.turned.connect(func(by: Vector2) -> void: _view.look(by))
	_pad.tapped.connect(_tap)
	_pad.back.connect(_ask_leave)
	_pad.phone.connect(_phone)
	_hud = _plates()
	_hud.view = _view
	add_child(_hud)
	_pad.hud = _hud
	_hud.act.connect(_act)
	_hud.phone.connect(_phone)
	_hud.leave.connect(_ask_leave)
	_talk = Talk.new()
	add_child(_talk)
	_talk.speaking.connect(_speak)
	_shade = ColorRect.new()
	_shade.color = Color.BLACK
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_shade)


func _plates() -> Hud:
	return Hud.new()


func _welcome() -> void:
	_hud.announce(Day.gym_name(_w), GameWorld.week_text(_w.week))
	var past := Day.overtaken(_w, _f)
	if not past.is_empty():
		_word = I18n.t("%s passou sua marca: %s, %s") % [(past.who as Fighter).short_name(), I18n.t(String(Day.STATIONS[past.id].name)), Fmt.thousands(int(past.mark))]


func _spot(id: String) -> Dictionary:
	for s: Dictionary in _view.place.spots:
		if s.id == id:
			return s
	return {}


func _hour() -> String:
	return HOURS[mini((Day.state(_w).done as Array).size(), HOURS.size() - 1)]


## Quem está na academia hoje. Entram um a um, atrás da cartela de chegada, para o lugar não travar ao abrir.
func _cast() -> void:
	var near := 3
	if not OS.has_feature("mobile"):
		near = 7 if AppSettings.fight_quality >= 2 else 5
	elif AppSettings.fight_quality <= 0:
		near = 2
	_queue = [{"k": "tecnico"}]
	var mates: Array = Day.mates(_w, _f, near)
	var posts: Array = (_view.place.props.get("postos", []) as Array).duplicate()
	# A dupla só existe com dois colegas livres.
	if mates.size() < 2 or near < 3:
		posts = posts.filter(func(p: Dictionary) -> bool: return String(p.act) != "dupla")
	for i in mini(mates.size(), posts.size()):
		_queue.append({"k": "colega", "f": mates[i], "post": posts[i]})


func _enter(one: Dictionary) -> void:
	var b := Body.new()
	var t := Day.home(_w)
	var c1 := t.color1 if t != null else Color("#3B4A5C")
	Human3D.reduce = not (one.k == "tecnico" and AppSettings.fight_quality >= 1)
	if one.k == "tecnico":
		var c := Day.coach(_w)
		b.person(_view.room, {"seed": int(c.face), "ethnic": int(c.eth), "age": int(c.age), "fem": int(c.get("fem", 0)), "name": String(c.name)}, "tecnico", c1, t.color2 if t != null else Color.WHITE)
		b.role = "tecnico"
		var s := _spot("treinador")
		_view.add_person(b, s.at, ((s.mark as Vector2) - (s.at as Vector2)).angle() + PI * 0.5)
		b.perform("cruza", {"home": b.yaw, "news": Words.news(_w, _f, "tecnico")})
	else:
		var m: Fighter = one.f
		b.athlete(_view.room, m, "treino", Color("#1D1F25") if m.id % 3 != 0 else Color("#DAD8D2"), c1, t.short if t != null else "")
		b.role = "colega"
		var at := _life.seat(one.post)
		_view.add_person(b, at[0], at[1])
		_life.put(b, one.post)
	Human3D.reduce = false


func _numbers() -> void:
	_hud.title = Day.gym_name(_w)
	_hud.sub = GameWorld.week_text(_w.week)
	_hud.open_n = Day.left(_w, _f)
	_hud.total = Day.slots(_w, _f)
	_hud.unread = Mode.pending(_w)
	if _view != null and _view.place.props.has("relogio"):
		(_view.place.props.relogio as Label3D).text = _hour()


# --- Quadro ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _view == null or not is_visible_in_tree():
		return
	var step := minf(delta, 0.1)
	if _face_t > 0.0:
		_face_t = 0.0 if Body.studied(_f) else _face_t - step
	if _shade.color.a > 0.0 and not _holding and _face_t <= 0.0:
		_shade.color.a = maxf(0.0, _shade.color.a - step * 1.9)
	if not _queue.is_empty():
		_queue_t -= step
		if _queue_t <= 0.0:
			_queue_t = 0.16
			_enter(_queue.pop_front())
	if _word != "" and _mode == "anda" and _hud._card <= 0.0:
		_hud.say(_word, 5.5)
		_word = ""
	var walking := _mode == "anda"
	_pad.active = walking and not UIManager.has_modal()
	_view.busy = not walking
	_view.drive = _pad.stick if walking else Vector2.ZERO
	_view.spin = _pad.spin if walking else Vector2.ZERO
	_hud.touch = _pad.touch
	_hud.pad = _pad.stickpad
	_hud.quiet = not walking
	_hud.step(step)
	_life.tick(step)
	if _drill != null:
		_drill.step(step)
	if _result != null:
		_result.step(step)
	_follow(step)
	if _listener != null:
		for b: RefCounted in [_view.hero, _listener]:
			b.talk = lerpf(b.talk, 1.0 if b == _speaker else 0.0, 1.0 - exp(-step * 14.0))


func _near(spot: Dictionary) -> void:
	_hud.near = spot
	_hud.verb = _verb(spot)


func _verb(spot: Dictionary) -> String:
	if spot.is_empty():
		return ""
	if spot.has("who"):
		return I18n.t("Falar com %s") % String(spot.name).get_slice(" ", 0)
	match String(spot.id):
		"saco":
			return I18n.t("Bater saco")
		"pera":
			return I18n.t("Bater pera")
		"teto":
			return I18n.t("Treinar no teto-solo")
		"sparring":
			return I18n.t("Fazer sparring")
		"tatame":
			return I18n.t("Treinar no tatame")
		"forca":
			return I18n.t("Pegar na barra")
		"corrida":
			return I18n.t("Correr")
		"video":
			return I18n.t("Estudar o adversário")
		"balanca":
			return I18n.t("Subir na balança")
		"fisio":
			return I18n.t("Deitar na maca")
		"quadro":
			return I18n.t("Ver a parede")
		"saida":
			return I18n.t("Ir para casa")
	return String(spot.name)


func _act() -> void:
	if _mode != "anda" or _hud.near.is_empty():
		return
	_view.halt()
	_open(_hud.near)


## Toque no salão: aparelho ou pessoa vai até lá e abre; piso livre só anda.
func _tap(at: Vector2) -> void:
	if _mode != "anda":
		return
	var goal: Dictionary = _view.picked(at)
	if not goal.is_empty():
		_view.go_to(goal.at, goal)
		return
	var floor_at: Vector2 = _view.floor_at(at)
	if floor_at != Vector2.INF:
		_view.go_to(floor_at)


func _open(spot: Dictionary) -> void:
	if spot.has("who"):
		_talk_to(spot.who)
		return
	match String(spot.id):
		"saco", "pera", "teto", "forca", "corrida", "video":
			_try_drill(String(spot.id), spot)
		"tatame":
			_menu(I18n.t("Tatame"), [["manopla", I18n.t("Manopla")], ["chutes", I18n.t("Aparador de chute")], ["sprawl", I18n.t("Sprawl no apito")],
				["queda", I18n.t("Wrestling")], ["chao", I18n.t("Jiu-jitsu")]], spot)
		"sparring":
			_try_sparring("sparring", spot)
		"saida":
			_ask_leave()
		_:
			_desk(String(spot.id))


## Escolha rápida num aparelho: as opções aparecem na mesma caixa da conversa.
func _menu(name: String, rows: Array, spot: Dictionary) -> void:
	var options: Array = []
	for r: Array in rows:
		var more := I18n.t("feito") if Day.done_this_week(_w, r[0]) else ""
		var now := _study(r[0])
		options.append({"k": r[0], "t": String(r[1]) + ("  ·  " + (String(now.name) if not now.is_empty() else more) if more != "" or not now.is_empty() else "")})
	options.append({"k": "", "t": I18n.t("Agora não")})
	_mode = "conversa"
	var picked := [""]
	_talk.touch = _pad.touch
	_talk.pad = _pad.stickpad
	_talk.open({"name": name, "role": "", "lines": [], "options": options}, func(key: String) -> Dictionary:
		picked[0] = key
		return {}, func() -> void:
			_mode = "anda"
			if picked[0] in ["queda", "chao"]:
				_try_sparring(picked[0], spot)
			elif picked[0] != "":
				_try_drill(picked[0], spot))


## Os cartazes da parede: os três últimos que ele fez no estúdio vêm na frente dos da casa.
func _wall() -> Array:
	var out := Day.wall_posters(_w, _f)
	var own: Array = Crew.Promo.state(_w).posters
	for row: Dictionary in own.slice(maxi(0, own.size() - 3)):
		var tex := Poster.stored(row)
		if tex != null:
			out.push_front({"tex": tex})
	return out


# --- Treinos ---------------------------------------------------------------------------------

func _refuse(why: String) -> void:
	_hud.say(why)
	AudioManager.play("notify_bad", -14.0)


## O golpe que ele está aprendendo, quando este aparelho ensina: como ele sai no treino e quantas vezes o técnico quer.
func _study(id: String) -> Dictionary:
	var now := Arms.studying(_w, _f)
	if now.is_empty() or not Arms.is_strike(String(now.k)) or Arms.fit(String(now.k), id) < 0.5:
		return {}
	var k := String(now.k)
	var limb := String({"mf": "mao_frente", "mt": "mao_tras", "pf": "perna_frente", "pt": "perna_tras"}[Arms.slot_of(k)])
	return {"k": k, "limb": limb, "move": Arms.gym_move(k), "name": I18n.t(Arms.label(k, _f)), "n": 8 if Arms.rare(k) else 12, "leg": Arms.is_leg(k)}


func _try_drill(id: String, spot: Dictionary) -> void:
	var opp := Rt.rival(_w, _f, Rt.bout(_w, _f))
	if id == "video" and opp == null:
		_refuse(I18n.t("Sem luta marcada, não há adversário para estudar."))
		return
	var why := Day.blocked(_w, _f, id)
	if why != "":
		_refuse(why)
		return
	_mode = "treino"
	var d: Control = (load(DRILLS[id]) as GDScript).new()
	_drill = d
	var coach: RefCounted = _view.person("tecnico")
	var mates := _view.people.filter(func(p: RefCounted) -> bool: return p.role == "colega")
	var used: Array = []
	if id in ["manopla", "chutes", "sprawl"]:
		if coach == null:
			_enter({"k": "tecnico"})
			_queue = _queue.filter(func(q: Dictionary) -> bool: return String(q.k) != "tecnico")
			coach = _view.person("tecnico")
		used.append(coach)
	if id == "sprawl":
		mates = mates.slice(0, 2)
		used.append_array(mates)
	for p: RefCounted in used:
		_life.busy_with(p)
		p.act_data["mute"] = true
	var skill := 0.0
	for key: String in SKILL[id]:
		skill += _f.a(key)
	d.ctx = {"gym": _gym, "coach": coach, "mates": mates, "w": _w, "f": _f, "opp": opp, "spot": (spot.at as Vector2) * M, "face": ((spot.mark as Vector2) - (spot.at as Vector2)).angle(),
		"marks": Day.marks(_w, _f, id), "study": _study(id), "borrow": func(p: RefCounted) -> void:
			if p not in used:
				used.append(p)
			_life.busy_with(p)
			p.act_data["mute"] = true}
	d.touch = _pad.touch
	d.pad = _pad.stickpad
	add_child(d)
	move_child(_shade, -1)
	d.begin(_view, _view.hero, skill / (SKILL[id] as Array).size(), hash([_w.seed, _w.week, id, (Day.state(_w).done as Array).size()]))
	if Crew.filming(_w, _f) != "":
		_rec = Rec.new()
		add_child(_rec)
		move_child(_shade, -1)
	var home := [spot.at, ((spot.mark as Vector2) - (spot.at as Vector2)).angle()]
	d.finished.connect(func(score: float, parts: Array) -> void: _drill_done(id, score, parts, home, used))


func _drill_done(id: String, score: float, parts: Array, home: Array, used: Array) -> void:
	var extra := {}
	if id == "video":
		extra["learned"] = _drill.get("learned")
	if _drill.has_method("total"):
		extra["points"] = int(_drill.total())
	if _drill.get("clean") != null:
		extra["study"] = int(_drill.get("clean"))
	var won: Array = (_drill.get("goals") as Array) if _drill.get("goals") is Array else []
	var got := Day.finish(_w, _f, id, score, extra)
	_snap(score)
	_crew_said = Crew.filmed(_w, _f, score)
	if _rec != null:
		_rec.queue_free()
		_rec = null
	_drill.queue_free()
	_drill = null
	_view.hero.root.position.y = 0.0
	_view.hero.perform("")
	_view.put_hero(_view.hero, home[0], home[1])
	_view.release_shot()
	for p: RefCounted in used:
		p.act_data["mute"] = false
		if p.role == "tecnico":
			_coach_home(p)
		else:
			_life.back_to_work(p)
	_show_result(id, got, parts, won)


## O último quadro do treino vira a foto que ele pode postar na semana.
func _snap(score: float) -> void:
	var cut := _frame() if score >= 0.25 else null
	if cut != null:
		Feed.keep_photo(_w, _f, cut, score)


## O quadro de agora, recortado no formato do post.
func _frame() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var img := _view._view.get_texture().get_image()
	if img == null or img.is_empty():
		return null
	var wide := mini(img.get_width(), roundi(img.get_height() * 1.34))
	var tall := mini(img.get_height(), roundi(img.get_width() * 1.0))
	var cut := img.get_region(Rect2i((img.get_width() - wide) >> 1, (img.get_height() - tall) >> 1, wide, tall))
	cut.convert(Image.FORMAT_RGB8)
	if cut.get_width() > 800:
		cut.resize(800, roundi(800.0 * cut.get_height() / cut.get_width()), Image.INTERPOLATE_BILINEAR)
	return cut


func _coach_home(b: RefCounted) -> void:
	var s := _spot("treinador")
	b.place((s.at as Vector2) * M, ((s.mark as Vector2) - (s.at as Vector2)).angle() + PI * 0.5)
	b.perform("cruza", {"home": b.yaw, "news": Words.news(_w, _f, "tecnico")})


func _show_result(id: String, got: Dictionary, parts: Array, goals: Array = []) -> void:
	_mode = "nota"
	GameManager.save_now()
	var r := Result.new()
	_result = r
	r.title = I18n.t(String(Day.STATIONS[id].name))
	r.verdict = I18n.t(Day.verdict(float(got.score)))
	r.parts = parts
	r.goals = goals
	if got.has("points"):
		r.points = int(got.points)
		r.board = Day.board(_w, _f, id)
		r.record = bool(got.get("record", false))
	for g: Array in got.gains:
		r.gains.append([I18n.t(Fighter.ATTR_NAMES[g[0]]), g[1], g[2]])
	if got.has("camp"):
		r.note = I18n.t("Preparação para a luta +%s") % Fmt.dec(float(got.camp), 1)
	elif bool(got.get("best", false)) and not got.has("points"):
		r.note = I18n.t("Sua melhor marca aqui")
	var art: Dictionary = got.get("arte", {})
	if String(art.get("k", "")) != "":
		var now := Arms.studying(_w, _f)
		r.study = {"name": I18n.t(Arms.label(String(art.k), _f)), "was": float(art.was), "now": float(art.now), "say": Arms.left_words(_f, now) if not now.is_empty() else ""}
	for up: Array in art.get("grown", []):
		# Um golpe do arsenal mudou de degrau: vale mais que a conta da preparação.
		r.note = "%s: %s" % [I18n.t(Arms.label(String(up[0]), _f)), I18n.t(Arms.word(float(up[2]), String(up[0])))]
	r.touch = _pad.touch
	r.pad = _pad.stickpad
	add_child(r)
	move_child(_shade, -1)
	AudioManager.play("notify_good" if float(got.score) >= 0.5 else "click", -10.0)
	r.closed.connect(func() -> void:
		r.queue_free()
		_result = null
		_mode = "anda"
		_numbers()
		var line := Words.after_session(_w, _f, id, float(got.score))
		if _crew_said != "":
			line = I18n.t("Produção: %s") % _crew_said
			_crew_said = ""
		if line != "":
			_hud.say(line, 4.2)
		if bool(art.get("done", false)):
			_desk("golpe_novo"))


# --- Sparring --------------------------------------------------------------------------------

func _try_sparring(id: String, _spot_at: Dictionary) -> void:
	var why := Day.blocked(_w, _f, id)
	if why != "":
		_refuse(why)
		return
	UIManager.push("athlete_spar", {"go": "" if id == "sparring" else id, "who": _spar_who})
	_spar_who = -1


var _spar_who := -1


# --- Conversas -------------------------------------------------------------------------------

func _talk_to(b: RefCounted) -> void:
	_mode = "conversa"
	_life.busy_with(b)
	var hero := _view.hero
	var line: Vector2 = (b.at - hero.at).normalized()
	# Cara a cara, à distância de conversa.
	var post_seated := String(b.act) == "senta"
	if not post_seated:
		b.place(b.at, (-line).angle())
		b.settle()
		b.perform("fala", {"home": b.act_data.get("home", b.yaw)})
	hero.settle()
	hero.place(b.at - line * (1.15 if not post_seated else 1.3) * M, line.angle())
	hero.perform("fala")
	hero.gaze = b.head
	b.gaze = hero.head
	var key := {"role": b.role, "fid": b.fid, "name": b.label}
	_talk.touch = _pad.touch
	_talk.pad = _pad.stickpad
	_speaker = null
	_listener = b
	_lens = []
	_view.near_ok = []
	var scene := _lines_of(b, key)
	_over(hero, b, true)
	_talk.open(scene, func(k: String) -> Dictionary: return _answer(key, k), func() -> void: _end_talk(b))


## O que esta pessoa tem a dizer agora.
func _lines_of(_b: RefCounted, key: Dictionary) -> Dictionary:
	return Words.open(_w, _f, key)


func _answer(who: Dictionary, k: String) -> Dictionary:
	var next := Words.pick(_w, _f, who, k)
	if next.has("open"):
		_spar_who = int(who.get("fid", -1)) if String(next.open) == "sparring" else -1
		_after_talk = next.open
		return {}
	return next


var _after_talk := ""


func _end_talk(b: RefCounted) -> void:
	_speaker = null
	_listener = null
	_lens = []
	_view.near_ok = []
	b.talk = 0.0
	var hero := _view.hero
	hero.talk = 0.0
	hero.perform("")
	hero.gaze = Vector3.INF
	_view.release_shot()
	_mode = "anda"
	if b.role == "tecnico":
		_coach_home(b)
	else:
		_life.back_to_work(b)
	_numbers()
	if _after_talk != "":
		var next := _after_talk
		_after_talk = ""
		_desk(next)


## Plano e contraplano por cima do ombro de quem ouve. A câmera segue as cabeças, com folga de operador: quem muda o
## peso de perna não some atrás do outro. A linha entre os dois nunca é cruzada.
var _lens := [] ## [quem ouve, quem fala, olho, mira]
var _lens_t := 0.0


func _over(from: RefCounted, to: RefCounted, cut := false) -> void:
	_view.near_ok = [from, to]
	_lens = [from, to, Vector3.INF, Vector3.INF]
	_lens_t = 0.0
	_follow(0.0, cut)


func _follow(delta: float, cut := false) -> void:
	if _lens.is_empty():
		return
	var from: RefCounted = _lens[0]
	var to: RefCounted = _lens[1]
	var gap: Vector3 = to.head - from.head
	var line := Vector2(gap.x, gap.z).normalized()
	# Sempre do mesmo lado da linha: o outro fica à direita do quadro e o atleta à esquerda.
	var side := -line.orthogonal() if from == _view.hero else line.orthogonal()
	var tall := size.y > size.x
	var back: float = (1.02 if tall else 0.76) * M
	var wide: float = (0.34 if tall else 0.50) * M
	var eye := Vector3(from.head.x - line.x * back + side.x * wide, lerpf(from.head.y, to.head.y, 0.4) + 0.24, from.head.z - line.y * back + side.y * wide)
	var mark: Vector3 = to.head + Vector3(0, -0.95 if tall else -0.55, 0)
	if not tall:
		mark -= Vector3(side.x, 0, side.y) * 0.16 * M
	if _lens[2] == Vector3.INF:
		_lens[2] = eye
		_lens[3] = mark
	# No começo os dois ainda estão se virando: a câmera acompanha de perto e depois só respira.
	_lens_t += delta
	var k := 1.0 - exp(-delta * lerpf(9.0, 2.0, smoothstep(0.3, 1.2, _lens_t)))
	_lens[2] = (_lens[2] as Vector3).lerp(eye, k)
	_lens[3] = (_lens[3] as Vector3).lerp(mark, k)
	_view.shot(_lens[2], _lens[3], 44.0 if tall else 30.0, cut)


func _speak(on: bool, mine: bool) -> void:
	if _listener == null or not on:
		if _listener != null:
			_speaker = null
			if _lens.size() > 1 and _lens[1] == _view.hero and not _talk.visible:
				return
		return
	var b := _listener
	_speaker = _view.hero if mine else b
	var to: RefCounted = _speaker
	if _lens.is_empty() or _lens[1] != to:
		_over(b if mine else _view.hero, to, true)


# --- O resto do salão ------------------------------------------------------------------------

func _desk(id: String) -> void:
	match id:
		"sparring":
			_try_sparring("sparring", {})
		"quadro":
			UIManager.push("athlete_history")
		"balanca", "camp":
			UIManager.push("athlete_train")
		"fisio":
			UIManager.push("athlete_train")
		"propostas":
			UIManager.push("athlete_phone")
		"escritorio":
			UIManager.push("athlete_office")
		"golpes":
			UIManager.push("athlete_moves")
		"golpe_novo":
			UIManager.push("athlete_moves", {"novo": Arms.fresh(_w, _f)})
		_:
			pass


func _phone() -> void:
	if _mode == "anda":
		UIManager.push("athlete_phone")


func _ask_leave() -> void:
	if _mode != "anda":
		return
	_mode = "conversa"
	var left := Day.left(_w, _f)
	var fight := not Career.pending_user_bouts(_w).is_empty()
	var options: Array = []
	if fight:
		options.append({"k": "luta", "t": I18n.t("Ir para a luta")})
	elif not _f.retired:
		options.append({"k": "semana", "t": I18n.t("Fechar a semana")})
	options.append({"k": "menu", "t": I18n.t("Sair da academia")})
	options.append({"k": "", "t": I18n.t("Continuar aqui")})
	var line := I18n.t("Ainda cabem %d sessões nesta semana.") % left if left > 1 else (I18n.t("Ainda cabe uma sessão nesta semana.") if left == 1 else I18n.t("O treino da semana está feito."))
	if fight:
		line = I18n.t("É semana de luta.")
	var picked := [""]
	_talk.touch = _pad.touch
	_talk.pad = _pad.stickpad
	_talk.open({"name": _f.display_name(), "role": "", "lines": [line], "options": options}, func(key: String) -> Dictionary:
		picked[0] = key
		return {}, func() -> void: _door(String(picked[0])))


func _door(key: String) -> void:
	_mode = "anda"
	match key:
		"semana":
			_close_week()
		"luta":
			GameManager.flush()
			UIManager.push("fight_plan", {"bout": Career.pending_user_bouts(_w)[0].id})
		"menu":
			_exit()


func _exit() -> void:
	_shade.color.a = 1.0
	await _souvenir()
	if not UIManager.back():
		UIManager.goto("hub")


## A última coisa antes de sair, com a tela já no escuro: a foto dele na academia que abre a tela inicial do celular. No
## computador a academia fica viva lá atrás e não precisa dela.
func _souvenir() -> void:
	if AppSettings.only_3d() or _f.retired or _view == null or _view.hero == null or DisplayServer.get_name() == "headless" or not RenderingServer.render_loop_enabled:
		return
	const Stage := preload("res://scripts/ui/home/home_stage.gd")
	var b := Rt.bout(_w, _f)
	var now := Stage.state_of(_w, _f, b != null and b.week - _w.week <= 1)
	var at: Vector2 = Stage.SPOTS[clampi(Day.tier(_w), 0, 2)][0]
	var hero := _view.hero
	_view.halt()
	hero.place(at * M, PI * 0.5 - 0.32)
	hero.tired = float(now[3])
	hero.perform(String(now[1]), (now[2] as Dictionary).merged({"home": hero.yaw}))
	var box := Vector2(_view._view.size)
	# Em pé, a faixa do meio na proporção do alto da tela inicial, com ele do lado direito. Deitado, a tela inteira, com
	# ele entre o menu e o cartaz.
	var flat := box.x > box.y
	var wide := 1.0 if flat else minf(1.0, box.y * HOME_SHAPE / box.x)
	var band := 1.0 if flat else minf(1.0, box.x / HOME_SHAPE / box.y)
	var spot := Rect2(0.36, 0.03, 0.34, 0.95) if flat else Rect2(0.5, 0.5 - band * 0.5, wide * 0.5, band)
	var shot := Lens.eye(box, Vector3(at.x, 1.18, at.y), Vector2(0.95, 1.36), Vector3(0.16, 0.03, 1.0), 34.0, spot, 3.9)
	_view.shot(shot[0], shot[1], shot[2], true)
	for i in 9:
		_view._process(0.08)
	await RenderingServer.frame_post_draw
	var img := _view._view.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var cut := Vector2i(roundi(box.x * wide), roundi(box.y * band))
	img = img.get_region(Rect2i((Vector2i(box) - cut) / 2, cut))
	img.convert(Image.FORMAT_RGB8)
	Feed.keep_home(_w, _f, img, flat)


func _close_week() -> void:
	_mode = "espera"
	_holding = true
	_shade.mouse_filter = MOUSE_FILTER_STOP
	if not AppSettings.reduce_motion:
		var tw := create_tween()
		tw.tween_property(_shade, "color:a", 1.0, 0.35)
		await tw.finished
	else:
		_shade.color.a = 1.0
	await _souvenir()
	var gone: bool = await Turn.advance(_w, _f)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_holding = false
	if not is_inside_tree():
		return
	if not gone:
		_mode = "anda"
		return
	# Semana nova na mesma academia: todo mundo no lugar, relógio da manhã e a pauta do dia.
	if UIManager.current() == self:
		UIManager.replace("place", params)


func editor_back() -> bool:
	if _mode == "anda":
		_ask_leave()
	elif _mode == "conversa":
		_talk.close()
	return true
