extends Node
## O jogo: estados, navegação, campanha dos Jogos Mundiais, provas e cerimônia do pódio.
## O desenho das telas fica em scripts/ui (TelasInicio, TelasJogos, TelasProvas) e o cenário dos menus em Studio.

const DAYS := 12

var hud: Hud
var sport: Sport
var ev: Dictionary = {}
var people: Array = []
var state := "titulo"
var sel := 0
var sel2 := 0
var scroll := 0
var t := 0.0
var back: Node3D                   # cenário do fundo: Studio nos menus, estádio na cerimônia
var back_cam: TvCam
var back_ath: Array = []
var job := -1
var results: Array = []
var mode := "livre"                # livre ou jogos
var paused := false
var filt: ColorRect
var _said := ""
var _pod_shot := -1
var _regras := false              # a lista de provas mostra o regulamento no lugar dos controles
var show_fps := false              # F3
var psel := 0
var flash_rec := false
var fade := 0.0
var _next: Callable
var _mouse := Vector2.ZERO
var _clicked := false
var _wheel := 0
var _hover := ""
var _lift: Array = []              # bandeiras subindo na cerimônia
var filter := "Todos"
var pcol := 1                      # coluna da tela de controles: 0 teclado, 1 controle
var ctab := 0                      # aba da carreira: medalhas, recordes, campanhas
var in_pause := false              # opções abertas no meio de uma prova
var notice := ""                   # aviso de controle ligado ou desligado
var notice_t := 0.0
var resume_t := 0.0                # contagem para voltar da pausa
const RESUME := 1.35


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(Sfx.new())
	add_child(Gfx.new())
	Save.read()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.sport = self
	layer.add_child(hud)
	AthleteBody.warm_up()
	Clips.load_all()
	_backdrop()
	var fl := CanvasLayer.new()
	fl.layer = 10
	add_child(fl)
	filt = ColorRect.new()
	filt.set_anchors_preset(Control.PRESET_FULL_RECT)
	filt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	fm.shader = load("res://assets/shaders/daltonismo.gdshader")
	filt.material = fm
	fl.add_child(filt)
	_access()
	_menu_sound()
	Input.joy_connection_changed.connect(_joy)
	Input.ignore_joypad_on_unfocused_application = true
	if not Input.get_connected_joypads().is_empty():
		# com um controle já ligado, a abertura mostra os botões dele
		Ctl.dev = Input.get_connected_joypads()[0]
		Ctl.pad = true


## Filtro de cores e tamanho da interface, conforme as opções de acessibilidade.
func _access() -> void:
	filt.visible = int(Save.opt("cores")) > 0
	(filt.material as ShaderMaterial).set_shader_parameter("tipo", int(Save.opt("cores")))


## Controle ligado ou desligado no meio do jogo: avisa e pausa a prova se era o que estava em uso.
func _joy(d: int, on: bool) -> void:
	notice = "Controle ligado: " + Input.get_joy_name(d) if on else "Controle desligado"
	notice_t = 3.5
	if on:
		# um segundo controle não toma o lugar do que está em uso; basta apertar um botão nele para trocar
		if not Ctl.dev in Input.get_connected_joypads():
			Ctl.dev = d
		if state != "prova":
			Ctl.pad = true
	elif d == Ctl.dev:
		var l := Input.get_connected_joypads()
		if not l.is_empty():
			Ctl.dev = l[0]
		if Ctl.pad:
			notice = "Controle desligado. Ligue de novo ou siga pelo teclado"
			notice_t = 6.0
			_pause()


## Pausa a prova em andamento e guarda o que estava apertado.
func _pause() -> void:
	if state != "prova" or sport == null or paused or fade > 0.0:
		return
	paused = true
	psel = 0
	resume_t = 0.0
	Ctl.freeze()
	Ctl.rumble_stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Volta à prova. No meio da disputa há uma contagem curta para as mãos voltarem ao lugar.
func _resume() -> void:
	paused = false
	Ctl.mute()
	_grab_mouse()
	if sport != null and sport.phase == "play":
		resume_t = RESUME
	else:
		Ctl.thaw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not Ctl.bot_on:
		_pause()


func _input(e: InputEvent) -> void:
	Ctl.feed(e)
	if e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_F3:
		show_fps = not show_fps
	if e is InputEventMouseMotion:
		_mouse = _to_hud((e as InputEventMouseMotion).position)
	elif e is InputEventMouseButton and e.is_pressed():
		var b := (e as InputEventMouseButton).button_index
		_mouse = _to_hud((e as InputEventMouseButton).position)
		if b == MOUSE_BUTTON_LEFT:
			_clicked = true
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel += 1
		elif b == MOUSE_BUTTON_WHEEL_UP:
			_wheel -= 1


func _to_hud(p: Vector2) -> Vector2:
	return p


# ------------------------------------------------------------------ campanha

func games() -> Dictionary:
	return Save.d["jogos"]


func day_events(day: int) -> Array:
	var out: Array = []
	for i in DB.sports.size():
		if _day_of(i) == day:
			out.append(DB.sports[i])
	return out


static func _day_of(i: int) -> int:
	# espalha cada esporte por vários dias
	return (i * 7 + i / 12) % DAYS


func new_games(cod: String) -> void:
	Save.d["jogos"] = {"pais": cod, "sd": randi() % 100000 + 1, "dia": 0, "res": {}}
	Save.write()


func medals() -> Array:
	var m := {}
	for id: String in games().get("res", {}):
		var r: Array = games()["res"][id]["podio"]
		for k in mini(3, r.size()):
			if not m.has(r[k]):
				m[r[k]] = [0, 0, 0]
			m[r[k]][k] += 1
	var rows: Array = []
	for c: String in m:
		rows.append([c, m[c][0], m[c][1], m[c][2]])
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		if a[1] != b[1]: return a[1] > b[1]
		if a[2] != b[2]: return a[2] > b[2]
		if a[3] != b[3]: return a[3] > b[3]
		return a[0] < b[0])
	return rows


func store(e: Dictionary, rows: Array, played: bool) -> void:
	var pod: Array = []
	var pos := 0
	for i in rows.size():
		if i < 3:
			pod.append(rows[i]["p"]["pais"])
		if rows[i]["p"]["eu"]:
			pos = i + 1
	games()["res"][e["id"]] = {"podio": pod, "pos": pos, "jogou": played}


func end_day() -> void:
	for e: Dictionary in day_events(int(games()["dia"])):
		if not games()["res"].has(e["id"]):
			store(e, Roster.simulate(e, int(games()["sd"]), games()["pais"]), false)
	games()["dia"] = int(games()["dia"]) + 1
	Save.write()


# ------------------------------------------------------------------ cenário de fundo

func _clear_scene() -> void:
	for n: Node in [back, sport]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	back = null
	sport = null
	back_ath = []
	_lift = []
	Sfx.stop_loops()
	Engine.time_scale = 1.0


func _backdrop() -> void:
	_clear_scene()
	Sport.draw_anim = true
	var st := Studio.new()
	back = st
	add_child(st)
	back_cam = st.cam
	st.cast_trio(str(games().get("pais", "BRA")))


## O que o estúdio mostra em cada tela: quem está em cena, a cor da luz e o enquadramento.
func _studio(st: Studio, dt: float) -> void:
	st.lit = 0.0 if state == "titulo" and t < 2.2 else (0.35 if state == "titulo" else 1.0)
	st.tint = Brand.GOLD
	var sway := 0.0 if Hud.calm else 1.0
	var o := Vector3(sin(t * 0.21) * 0.16, sin(t * 0.17) * 0.05, 0) * sway
	var wide := clampf(hud.W / maxf(1.0, hud.H) / 1.778, 0.72, 1.35)      # em tela estreita, o atleta chega mais perto do menu
	var view := [Vector3(-0.5, 1.15, 6.9) + o, Vector3(-1.62 * wide, 1.20, 0), 33.0]
	var hero := [Vector3(-0.6, 1.25, 5.3) + o, Vector3(-0.30 * wide, 1.00, 0), 29.0]
	match state:
		"titulo":
			st.show_trio()
			view = [Vector3(0, 0.75, 7.6 - 0.5 * smoothstep(0.0, 6.0, t)) + o, Vector3(0, 2.05, 0), 38.0]
		"lista":
			var l := list()
			if sel < l.size():
				var e: Dictionary = l[sel]
				_hero_for(st, e, str(Save.d["opcoes"].get("pais_livre", games().get("pais", "BRA"))), 7)
			view = hero
		"programa":
			var es := day_events(int(games().get("dia", 0)))
			if sel < es.size():
				_hero_for(st, es[sel], str(games()["pais"]), int(games()["sd"]))
			view = hero
		"pais", "pais_livre":
			if sel < DB.countries.size():
				var cod := str(DB.countries[sel]["cod"])
				var fs := TelasJogos.forts(DB.countries[sel])
				var e := Roster.event("100m")
				for q: Dictionary in DB.sports:
					if not fs.is_empty() and q["esporte"] == fs[0]:
						e = q
						break
				_hero_for(st, e, cod, 7)
			view = [Vector3(-0.9, 1.25, 4.9) + o, Vector3(-1.34 * wide, 1.02, 0), 29.0]
		"menu":
			st.show_trio()
			view[0] += Vector3((sel - 2) * 0.22, 0, 0) * sway
			view[1] += Vector3((sel - 2) * 0.05, 0, 0) * sway
		_:
			st.show_trio()
	st.step(dt, view)


func _hero_for(st: Studio, e: Dictionary, cod: String, sd: int) -> void:
	st.tint = Brand.place(str(e["esporte"]))
	var key := "%s|%s|%d" % [e["id"], cod, sd]
	if st._want != key:
		var p := Roster.person(e, cod, sd)
		p["eu"] = false
		st.show_hero(key, p, str(e.get("kit", "atletismo")))


# ------------------------------------------------------------------ provas

func open_event(e: Dictionary, m: String) -> void:
	ev = e
	mode = m
	var cod := str(games().get("pais", "BRA")) if m == "jogos" else str(Save.d["opcoes"].get("pais_livre", games().get("pais", "BRA")))
	var sd := int(games()["sd"]) if m == "jogos" else randi() % 100000
	people = Roster.make(e, cod, sd)
	Sfx.play("ui_ok")
	_go(func() -> void:
		_clear_scene()
		state = "carrega"
		_load_event())


func _load_event() -> void:
	Cast.trim()
	Sport.draw_anim = true
	Sfx.music("")
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	s.dif = int(Save.opt("dif"))
	add_child(s)
	s.setup(ev, people, hud)
	var id := Cast.start(s.specs())
	while not Cast.ready(id):
		await get_tree().process_frame
	Cast.wait(id)
	await get_tree().process_frame
	s.build()
	s.finished.connect(_on_finished)
	sport = s
	state = "prova"
	paused = false
	resume_t = 0.0
	t = 0.0
	Ctl.clear()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ev.get("mouse", false) else Input.MOUSE_MODE_VISIBLE


func _on_finished(rows: Array) -> void:
	results = rows
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	flash_rec = false
	var pos := 0
	for i in rows.size():
		if rows[i]["p"]["eu"]:
			pos = i + 1
			flash_rec = Save.record(ev, rows[i])
	if mode == "jogos":
		store(ev, rows, true)
	Save.d["total"][ev["id"]] = mini(pos, int(Save.d["total"].get(ev["id"], 99)))
	Save.write()
	state = "resultado"
	t = 0.0
	Sfx.stop_loops()
	if flash_rec:
		Sfx.play("recorde")


func _ceremony() -> void:
	_clear_scene()
	state = "cerimonia"
	t = 0.0
	_pod_shot = -1
	back = Node3D.new()
	add_child(back)
	Venues.athletics(back, "noite")
	Stage.hype(0.75)
	Sfx.crowd(0.6)
	Sfx.music("fanfarra")
	back_cam = TvCam.new()
	back.add_child(back_cam)
	back_cam.make_current()
	var o := POD
	Podium.build(back, o, str(ev.get("prova", "")).to_upper() if not ev.is_empty() else "")
	var ps := results.slice(0, 3)
	var sp: Array = []
	for r: Dictionary in ps:
		sp.append(Cast.spec_of(r["p"], _pod_kit(r["p"])[0]))
	for i in mini(3, ps.size()):
		var a := Athlete.create(sp[i], _pod_kit(ps[i]["p"])[1])
		back.add_child(a)
		a.position = Podium.spot(o, i)
		a.info = ps[i]["p"]
		a.play("parado")
		a.expr = {"sorriso": 1.0 if i == 0 else 0.7, "boca": 0.25 if i == 0 else 0.1, "testa": 0.3}
		# o ouro comemora, a prata e o bronze acenam e aplaudem; na hora das bandeiras todos param para olhar
		a.emote_seq([["bracos", 2.6], ["aceno", 3.2], ["punho", 1.6], ["", 9.0], ["aceno", 3.0], ["aplauso", 2.4]] if i == 0
			else [["aceno", 2.8 + 0.5 * i], ["aplauso", 2.6], ["", 10.0], ["aplauso", 2.4], ["aceno", 2.6]], true)
		back_ath.append(a)
		var m := Build.new()
		var chest: Vector3 = a.gp[2]
		var hu := a.height() / 1.75
		var y := a.height() * 0.70 - chest.y
		var zc := 0.178 * hu - chest.z
		# fita larga que desce dos ombros em V e medalha com aro, relevo e argola
		m.color(Color("#2457c8"), 0.85)
		for s: float in [-1.0, 1.0]:
			var top := Vector3(0.085 * s * hu, y + 0.30 * hu, 0.02 * hu - chest.z)
			var mid := Vector3(0.075 * s * hu, y + 0.20 * hu, zc * 0.86)
			var low := Vector3(0.012 * s * hu, y + 0.035 * hu, zc + 0.004)
			for q: Array in [[top, mid], [mid, low]]:
				var d: Vector3 = ((q[1] as Vector3) - (q[0] as Vector3))
				var sd := d.cross(Vector3(0, 0, 1)).normalized() * 0.013
				m.quad((q[0] as Vector3) - sd, (q[0] as Vector3) + sd, (q[1] as Vector3) + sd, (q[1] as Vector3) - sd)
				m.quad((q[0] as Vector3) + sd, (q[0] as Vector3) - sd, (q[1] as Vector3) - sd, (q[1] as Vector3) + sd)
		var mc: Color = [Hud.GOLD, Hud.SILVER, Hud.BRONZE][i]
		m.color(mc, 0.22)
		m.ring(Vector3(0, y + 0.028 * hu, zc + 0.006), 0.011, 0.003, Vector3(0, 0, 1), 10, 5)
		m.at(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, y - 0.035 * hu, zc + 0.008)))
		m.lathe(Vector3.ZERO, [[0.0, -0.006], [0.050, -0.006], [0.056, -0.002], [0.056, 0.002], [0.050, 0.006], [0.040, 0.004], [0.036, 0.007], [0.0, 0.008]], 28)
		m.color(mc.lightened(0.25), 0.18)
		m.lathe(Vector3.ZERO, [[0.0, 0.008], [0.018, 0.008], [0.018, 0.0105], [0.0, 0.0105]], 5)
		a.attach(2, m.node())
		var f := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.2, 1.65)
		qm.subdivide_width = 8
		f.mesh = qm
		var fm := ShaderMaterial.new()
		fm.shader = load("res://assets/shaders/flag.gdshader")
		fm.set_shader_parameter("tex", Stage.flag_tex(ps[i]["p"]["pais"]))
		f.material_override = fm
		back.add_child(f)
		f.position = o + Vector3(Podium.X[i] * 1.75, 4.95, -5.5)
		_lift.append([f, [7.2, 6.5, 6.0][i]])
	# quem entrega as medalhas: dois voluntários ao lado da mesa e do outro lado do palco, aplaudindo
	for k in 2:
		var vp: Dictionary = Roster.make(ev if not ev.is_empty() else Roster.event("100m"), str(ps[0]["p"]["pais"]), 61 + k * 7)[0]
		var v := Cast.make(vp, "arbitro")
		back.add_child(v)
		v.position = o + Vector3([-3.9, 4.2][k], Podium.FLOOR, [0.0, -0.2][k])
		v.rotation.y = [0.5, -0.5][k]
		v.play("parado")
		v.expr = {"sorriso": 0.6}
		v.emote_seq([["aplauso", 3.0], ["", 2.0 + k], ["aplauso", 2.6], ["quadril", 3.0]], true)
		back_ath.append(v)
	Fx.confetti(back, o + Vector3(0, 6.5, 0.5))
	back_cam.cut(o + Vector3(-4.6, 1.5, 9.5), o + Vector3(0, 1.5, 0), 34)


const POD := Vector3(10, 0, 24)

## Cerimônia em planos de transmissão: geral do palco, o ouro de perto, passeio pelos três, as bandeiras
## subindo vistas de baixo e a geral final.
func _pod_cam() -> void:
	var o := POD
	var shot := 0 if t < 3.6 else (1 if t < 6.6 else (2 if t < 9.6 else (3 if t < 15.5 else 4)))
	var u := 0.0
	var p := Vector3.ZERO
	var l := Vector3.ZERO
	var z := 34.0
	match shot:
		0:
			u = t / 3.6
			p = o + Vector3(lerpf(-4.6, -3.2, u), 1.5, lerpf(9.5, 8.6, u))
			l = o + Vector3(0, 1.5, 0)
		1:
			u = (t - 3.6) / 3.0
			p = o + Vector3(lerpf(0.9, 0.5, u), 2.2, 4.4)
			l = o + Vector3(0, Podium.FLOOR + Podium.H[0] + 1.42, 0)
			z = 17.0
		2:
			u = (t - 6.6) / 3.0
			p = o + Vector3(lerpf(-2.4, 2.4, u), 2.0, 6.4)
			l = o + Vector3(lerpf(-1.3, 1.3, u), 1.72, 0)
			z = 26.0
		3:
			u = (t - 9.6) / 5.9
			p = o + Vector3(lerpf(1.8, 0.6, u), 1.3, 10.5)
			l = o + Vector3(0, lerpf(4.6, 5.9, smoothstep(0.0, 1.0, u)), -5.5)
			z = 30.0
		_:
			u = smoothstep(0.0, 8.0, t - 15.5)
			p = o + Vector3(lerpf(3.4, 1.2, u), lerpf(1.3, 1.7, u), lerpf(8.4, 7.2, u))
			l = o + Vector3(0, 1.7, 0)
			z = 36.0
	if shot != _pod_shot:
		_pod_shot = shot
		back_cam.cut(p, l, z)
	else:
		back_cam.to(p, l, z, 3.0)


func _pod_kit(p: Dictionary) -> Array:
	var k := Kits.make("mira", p)
	k[1]["top_sleeve"] = 0.95
	k[1]["bot_col"] = Person.col(p["pais"], 2).lerp(Color("#1c2438"), 0.6)
	return k


# ------------------------------------------------------------------ laço

func _go(f: Callable) -> void:
	fade = 0.001
	_next = f


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	t += dt
	notice_t = maxf(0.0, notice_t - dt)
	var big := float(Save.opt("texto"))
	if not is_equal_approx(get_tree().root.content_scale_factor, big):
		get_tree().root.content_scale_factor = big
	if Ctl.pad and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif not Ctl.pad and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if fade > 0.0:
		fade += dt * 4.5
		if fade >= 1.0:
			fade = -1.0
			_next.call()
	elif fade < 0.0:
		fade = minf(0.0, fade + dt * 3.0)
	if state == "prova" and sport != null:
		Ctl.poll(dt)
		if Ctl.hit("start"):
			Sfx.play("ui_ok")
			if paused:
				_resume()
			else:
				_pause()
		elif paused:
			_pulse(dt)
			_pause_menu()
		elif fade > 0.0:
			pass                       # a tela já está trocando
		elif resume_t > 0.0:
			resume_t -= dt
			if resume_t <= 0.0:
				Ctl.thaw()
		else:
			sport.step(dt * float(Save.opt("ritmo")))
	else:
		if state != "carrega":
			Ctl.poll(dt)
		_pulse(dt)
		_menus(dt)
	_clicked = false
	_wheel = 0


func _pause_menu() -> void:
	psel = _nav(TelasProvas.PAUSE.size(), psel)
	if Ctl.hit("back") and not Ctl.hit("start"):
		_resume()
	elif _ok("p"):
		if psel == 0:
			_resume()
			return
		paused = false
		match psel:
			1: _go(func() -> void:
				_clear_scene()
				state = "carrega"
				_load_event())
			2:
				paused = true
				in_pause = true
				_open("opcoes")
			3: _go(func() -> void:
				Ctl.clear()
				hud.clear_msgs()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				state = "programa" if mode == "jogos" else "lista"
				_backdrop()
				_menu_sound())


func _grab_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ev.get("mouse", false) else Input.MOUSE_MODE_VISIBLE


func _menu_sound() -> void:
	Sfx.music("tema")
	Sfx.crowd(0.08)


## Sai das opções: volta para o menu ou para a prova pausada.
func _leave_opts() -> void:
	if in_pause:
		in_pause = false
		state = "prova"
		t = 0.0
		paused = true
		psel = 2
	else:
		_open("menu")
		sel = 3


var _rep := 0.0
var _go4 := {}                     # direções que valem um passo neste quadro
## Passo das direções nos menus: um ao apertar e, segurando, repetição que acelera. Na diagonal vale o eixo mais forte.
func _pulse(dt: float) -> void:
	_go4 = {}
	var k := ""
	if absf(Ctl.dir.x) > absf(Ctl.dir.y):
		k = "right" if Ctl.held("right") else ("left" if Ctl.held("left") else "")
	else:
		k = "down" if Ctl.held("down") else ("up" if Ctl.held("up") else "")
	if k == "" or k != _rep_k:
		_rep_n = 0
		_rep = 0.38
		if k != "" and (_rep_k == "" or Ctl.hit(k)):
			_go4[k] = true
	else:
		_rep -= dt
		if _rep <= 0.0:
			_go4[k] = true
			_rep_n += 1
			_rep = 0.11 if _rep_n < 6 else 0.055
	_rep_k = k


var _rep_k := ""
var _rep_n := 0
func _step(a: String, b: String) -> int:
	return int(_go4.has(b)) - int(_go4.has(a))


func _nav(n: int, cur: int, cols := 1) -> int:
	if n <= 0:
		return 0
	var c := cur + _step("up", "down") * cols
	if cols > 1:
		c += _step("left", "right")
	if c < 0:
		c = cur if cols > 1 else (n - 1 if _rep_n == 0 else 0)
	elif c >= n:
		if cols > 1:
			c = n - 1 if cur / cols < (n - 1) / cols else cur
		else:
			c = 0 if _rep_n == 0 else n - 1      # segurando, a lista para na ponta em vez de dar a volta
	if _hover.is_valid_int() and int(_hover) < n and _hover_new:
		c = int(_hover)
	if c != cur:
		Sfx.play("ui_move")
	return c


## Ombros: pulam uma página nas listas longas.
func _page(n: int, cur: int, by: int) -> int:
	var d := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if d == 0 or n <= 0:
		return cur
	var c := clampi(cur + d * by, 0, n - 1)
	if c != cur:
		Sfx.play("ui_move")
	return c


## Ombros nas opções: primeira linha da seção vizinha.
func _section(L: Array, n: int, cur: int) -> int:
	var d := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if d == 0:
		return cur
	var st: Array = []
	for i in L.size():
		if i == 0 or L[i][4] != L[i - 1][4]:
			st.append(i)
	st.append(L.size())
	var at := 0
	for i in st.size():
		if cur >= int(st[i]):
			at = i
	Sfx.play("ui_move")
	return mini(int(st[posmod(at + d, st.size())]), n - 1)


var _hover_new := false
func _ok(_ctx := "") -> bool:
	if Ctl.hit("ok") or (_clicked and _hover != ""):
		Sfx.play("ui_ok")
		return true
	return false


func _back() -> bool:
	if Ctl.hit("back") or (Ctl.hit("ok") == false and _clicked and _hover == "voltar"):
		Sfx.play("ui_volta")
		return true
	return false


func _mouse_scan() -> void:
	var h := ""
	for c: Array in hud.clickables:
		if (c[0] as Rect2).has_point(_mouse):
			h = str(c[1])
	_hover_new = h != _hover
	_hover = h


func list() -> Array:
	if filter == "Todos":
		return DB.sports
	return DB.sports.filter(func(e: Dictionary) -> bool: return e["esporte"] == filter)


func _menus(dt: float) -> void:
	_mouse_scan()
	if back_cam != null and is_instance_valid(back_cam):
		if state == "cerimonia":
			_pod_cam()
			for i in _lift.size():
				var f: Node3D = _lift[i][0]
				f.position.y = lerpf(4.95, float(_lift[i][1]), smoothstep(9.0, 15.5, t))
			back_cam.step(dt)
		elif back is Studio:
			_studio(back, dt)
	if fade > 0.0:
		return                         # a tela já está trocando: apertar de novo não repete a escolha
	match state:
		"titulo":
			if t > 0.6 and (_ok() or _clicked or Ctl.hit("start")):
				state = "menu"
				sel = 0
				t = 0.0
		"menu":
			sel = _nav(5, sel)
			if _ok():
				match sel:
					0:
						if games().is_empty():
							_open("pais")
						else:
							_open("programa")
					1: _open("lista")
					2: _open("recordes")
					3: _open("opcoes")
					4: get_tree().quit()
		"pais", "pais_livre":
			sel = _nav(DB.countries.size(), sel, 11)
			if _back():
				_open("menu" if state == "pais" else "lista")
			elif _ok():
				var cod := str(DB.countries[sel]["cod"])
				if state == "pais":
					new_games(cod)
					_open("programa")
					_backdrop()
				else:
					Save.d["opcoes"]["pais_livre"] = cod
					Save.write()
					_open("lista")
		"programa":
			if int(games()["dia"]) >= DAYS:
				_open("final")
				return
			var es := day_events(int(games()["dia"]))
			sel = _nav(es.size() + 2, sel)
			if _back():
				_open("menu")
			elif _ok():
				if sel < es.size():
					if not games()["res"].has(es[sel]["id"]):
						open_event(es[sel], "jogos")
					else:
						Sfx.play("erro")
				elif sel == es.size():
					end_day()
					_open("quadro")
				else:
					_open("quadro_livre")
		"quadro", "quadro_livre":
			if _ok() or _back() or (_clicked and t > 0.4):
				_open("programa")
		"final":
			if _ok() or _back():
				_archive()
				Save.d["jogos"] = {}
				Save.write()
				_open("menu")
		"lista":
			var l := list()
			sel = _page(l.size(), _nav(l.size(), sel), 8)
			sel = clampi(sel + _wheel, 0, l.size() - 1)
			var hop := _step("left", "right") + int(_clicked and _hover == "prox") - int(_clicked and _hover == "ant")
			if hop != 0 or (_clicked and _hover.begins_with("esp:")):
				var fs := filters()
				filter = fs[posmod(fs.find(filter) + hop, fs.size())] if hop != 0 else _hover.substr(4)
				sel = 0
				_clicked = false
				Sfx.play("ui_move")
				l = list()
			if Ctl.hit("y"):
				_regras = not _regras
				Sfx.play("ui_move")
			if Ctl.hit("x"):
				_open("pais_livre")
			elif _back():
				_open("menu")
			elif _ok():
				if _hover == "pais" and _clicked:
					_open("pais_livre")
				else:
					open_event(l[sel], "livre")
		"recordes":
			var hop := clampi(_step("left", "right") + int(Ctl.hit("r")) - int(Ctl.hit("l")), -1, 1)
			if hop != 0 or (_clicked and _hover.begins_with("aba")):
				ctab = posmod(ctab + hop, TelasJogos.TABS.size()) if hop != 0 else int(_hover.substr(3))
				sel = 0
				t = 0.0
				Sfx.play("ui_move")
			var n: int = [0, record_list().size(), Save.d["historico"].get("lista", []).size()][ctab]
			sel = clampi(_nav(n, sel) + _wheel * 2, 0, maxi(0, n - 1))
			if _back():
				_open("menu")
				sel = 2
		"opcoes", "acesso":
			var L: Array = OPTS if state == "opcoes" else ACCESS
			var bt: Array = ["controles", "acesso", "creditos", "sai"] if state == "opcoes" else ["opcoes"]
			sel = _section(L, L.size() + bt.size(), _nav(L.size() + bt.size(), sel))
			var d := _step("left", "right")
			var turn := d == 0         # confirmar e clicar dão a volta; as direções param no fim da barra
			if _clicked and _hover.is_valid_int():
				d = 1
				sel = int(_hover)
			var to := ""
			if sel >= L.size():
				if _ok():
					to = bt[sel - L.size()]
				elif _back():
					to = bt[-1]
			elif d != 0 or Ctl.hit("ok"):
				_opt(L[sel], d if d != 0 else 1, turn)
			elif _back():
				to = bt[-1]
			if to == "sai":
				_leave_opts()
			elif to != "":
				_open(to)
		"controles":
			_controls()
		"creditos":
			if _ok() or _back() or (_clicked and t > 0.4):
				_open("opcoes")
		"resultado":
			if mode == "livre" and t > 0.8 and Ctl.hit("x"):
				open_event(ev, mode)
			elif t > 0.8 and (_ok() or _clicked or Ctl.hit("start")):
				var pos := 99
				for i in results.size():
					if results[i]["p"]["eu"]:
						pos = i
				if pos < 3:
					_go(_ceremony)
				else:
					_leave_event()
		"cerimonia":
			if t > 1.5 and (_ok() or _clicked or _back() or Ctl.hit("start")):
				_leave_event()


func _leave_event() -> void:
	_go(func() -> void:
		hud.clear_msgs()
		_open("programa" if mode == "jogos" else "lista")
		_backdrop()
		_menu_sound())


func _open(s: String) -> void:
	state = s
	sel = 0
	t = 0.0
	_hover = ""
	if s == "lista" and not ev.is_empty():
		sel = maxi(0, list().find(ev))


## Guarda o resultado da campanha que terminou, para a tela de carreira.
func _archive() -> void:
	var mine := str(games().get("pais", ""))
	var l := medals()
	var row := {"pais": mine, "pos": 0, "medalhas": [0, 0, 0], "jogadas": 0}
	for i in l.size():
		if l[i][0] == mine:
			row["pos"] = i + 1
			row["medalhas"] = [l[i][1], l[i][2], l[i][3]]
	for id: String in games().get("res", {}):
		if games()["res"][id]["jogou"]:
			row["jogadas"] = int(row["jogadas"]) + 1
	var h: Array = Save.d["historico"].get("lista", [])
	h.append(row)
	Save.d["historico"]["lista"] = h.slice(-40)


## Provas que têm recorde medido.
func record_list() -> Array:
	return DB.sports.filter(func(e: Dictionary) -> bool: return e.has("rm"))


func filters() -> Array:
	var f: Array = ["Todos"]
	for e: Dictionary in DB.sports:
		if not (e["esporte"] in f):
			f.append(e["esporte"])
	return f


## [nome, chave, tipo, valores, seção, explicação]. Tipos: l lista de nomes, n lista de números, b sim ou não, v volume, m sensibilidade.
const OPTS := [
	["Dificuldade", "dif", "l", ["Fácil", "Normal", "Difícil"], "Jogo", "Força dos adversários e folga nos acertos. Vale a partir da próxima prova."],
	["Duração das partidas", "dur", "l", ["Curta", "Normal", "Longa"], "Jogo", "Tamanho dos tempos, sets e entradas nos esportes de confronto."],
	["Câmera", "cam", "l", ["TV", "Próxima", "Alta", "No atleta"], "Jogo", "Vista usada durante a disputa. Também dá para trocar no meio da prova, com View, Create ou - no controle e V no teclado."],
	["Sensibilidade do mouse", "mouse", "m", [], "Jogo", "Velocidade da mira nas provas de pontaria."],
	["Comandos na tela", "dicas", "l", ["Sempre", "Automático", "Nunca"], "Placar", "No automático, a linha de comandos se recolhe depois de alguns segundos e volta quando o comando muda."],
	["Classificação na prova", "quadro", "l", ["Completa", "Três primeiros e você", "Escondida"], "Placar", "Quanto da lista de posições fica na tela durante a disputa."],
	["Fundo das placas", "placas", "n", [0.92, 1.0, 0.75, 0.55], "Placar", "Opacidade do fundo atrás dos textos do placar."],
	["Qualidade gráfica", "quality", "l", Gfx.NAMES, "Imagem", "Luz, sombra, público e nitidez. Se o jogo engasgar, baixe um nível."],
	["Resolução automática", "fps", "l", ["Desligada", "Meta de 30 quadros", "Meta de 60 quadros", "Meta de 120 quadros"], "Imagem", "Desenha a cena um pouco menor quando a placa de vídeo não dá conta da meta. Menus e placar continuam nítidos."],
	["Tela cheia", "full", "b", [], "Imagem", "Ocupa a tela inteira, sem a borda da janela."],
	["Volume dos efeitos", "fx", "v", [], "Som", "Bola, apito, passos e batidas."],
	["Volume da música", "music", "v", [], "Som", "Tema dos menus, cerimônia e provas com música."],
	["Volume da torcida", "crowd", "v", [], "Som", "Ambiente das arquibancadas e reações do público."]]
const ACCESS := [
	["Velocidade do jogo", "ritmo", "n", [1.0, 0.85, 0.7, 0.55], "Ajuda para jogar", "Deixa a disputa inteira mais lenta, sem mudar marcas nem regras."],
	["Tempo para apertar", "janela", "l", ["Normal", "Maior", "Bem maior"], "Ajuda para jogar", "Aumenta a folga nos comandos que pedem a hora certa."],
	["Arrancar", "alterna", "l", ["Segurar o botão", "Apertar uma vez"], "Ajuda para jogar", "Troca o botão segurado por um toque que liga e desliga."],
	["Correr sozinho", "corre", "b", [], "Ajuda para jogar", "O atleta corre sempre que a direção está no máximo."],
	["Tamanho da interface", "texto", "n", [1.0, 1.15, 1.3], "Ver e ouvir", "Aumenta letras, ícones e placas em todas as telas."],
	["Alto contraste", "contraste", "b", [], "Ver e ouvir", "Placas sem transparência e letras com contorno forte."],
	["Cores para daltonismo", "cores", "l", ["Desligado", "Protanopia", "Deuteranopia", "Tritanopia"], "Ver e ouvir", "Desloca as cores que se confundem para tons que você distingue."],
	["Menus sem movimento", "calmo", "b", [], "Ver e ouvir", "Tira as entradas, os deslizes e o balanço da câmera nos menus."],
	["Tremor da câmera", "tremor", "v", [], "Ver e ouvir", "Balanço da câmera nas batidas e quedas. Zero desliga."],
	["Legendas dos sons", "legenda", "b", [], "Ver e ouvir", "Mostra em texto os sons que importam, como apito, trave e tiro de largada."],
	["Ler menus e avisos em voz alta", "voz", "b", [], "Ver e ouvir", "Usa a voz do sistema para ler a opção escolhida e os avisos da prova."]]


func _opt(o: Array, d: int, turn := true) -> void:
	var v: Variant = Save.opt(o[1])
	match o[2]:
		"l":
			var n := posmod(int(v) + d, (o[3] as Array).size())
			v = n == 1 if v is bool else n
		"n":
			var i := 0
			for k in (o[3] as Array).size():
				if absf(float(o[3][k]) - float(v)) < 0.01:
					i = k
			v = o[3][posmod(i + d, (o[3] as Array).size())]
		"b": v = not bool(v)
		"v":
			v = float(v) + d * 0.1
			v = 0.0 if float(v) > 1.05 and turn else clampf(float(v), 0.0, 1.0)
		"m":
			v = float(v) + d * 0.1
			v = 0.3 if float(v) > 2.05 and turn else clampf(float(v), 0.3, 2.0)
	Save.d["opcoes"][o[1]] = v
	Save.apply()
	Save.write()
	_access()
	Sfx.play("ui_ok")
	_said = ""


static func opt_text(o: Array) -> String:
	var v: Variant = Save.opt(o[1])
	match o[2]:
		"l": return o[3][int(v)]
		"b": return "Sim" if v else "Não"
	return "%d%%" % int(round(float(v) * 100))


# ------------------------------------------------------------------ telas

func _hud(h: Hud) -> void:
	match state:
		"titulo": TelasInicio.title(self, h)
		"menu": TelasInicio.menu(self, h)
		"pais", "pais_livre": TelasJogos.countries(self, h)
		"programa": TelasJogos.program(self, h)
		"quadro", "quadro_livre", "final": TelasJogos.table(self, h)
		"lista": TelasProvas.list(self, h)
		"recordes": TelasJogos.career(self, h)
		"opcoes": TelasInicio.options(self, h, "Opções", "opcoes", OPTS, ["Controles e botões", "Acessibilidade", "Créditos", "Voltar"])
		"acesso": TelasInicio.options(self, h, "Acessibilidade", "acesso", ACCESS, ["Voltar"])
		"creditos": TelasInicio.credits(self, h)
		"controles": TelasInicio.pads(self, h)
		"carrega": TelasProvas.loading(self, h)
		"prova":
			if resume_t > 0.0:
				TelasProvas.resume(self, h)
			if paused:
				TelasProvas.pause(self, h)
			elif sport != null:
				sport._hud(h)
				if sport.phase == "intro":
					TelasProvas.intro(self, h)
		"resultado": TelasJogos.result(self, h)
		"cerimonia": TelasJogos.podium(self, h)
	h.al = 1.0
	if notice_t > 0.0:
		var nw := h.text_w(notice, 24, "texto_forte") + 100
		var k := Hud.ease_out(clampf(minf(notice_t, 3.5 - notice_t) * 4.0, 0, 1))
		var y := -64 + 88 * k
		h._box(Rect2(h.W * 0.5 - nw * 0.5, y, nw, 54), Hud.CHALK, 0, 24, 0, 0)
		h.icon("jogo", Vector2(h.W * 0.5 - nw * 0.5 + 36, y + 27), 30, Hud.NAVY)
		h.text(Vector2(h.W * 0.5 - nw * 0.5 + 66, y + 28), notice, 24, Hud.NAVY, "texto_forte", -1)
	if show_fps:
		h.text(Vector2(h.W - 24, 26), "%d quadros por segundo  ·  %s  ·  qualidade %s  ·  3D a %d%%" % [Engine.get_frames_per_second(), RenderingServer.get_video_adapter_name(), str(Gfx.NAMES[Gfx.level]).to_lower(), int(Gfx.scale * 100.0)], 20, Hud.WHITE, "texto_forte", 1, 5)
	if fade != 0.0:
		Ui.wipe(h, fade)


static var _rules := {}
## Texto de regulamento por esporte: [como é na competição oficial, o que este jogo encurta].
static func rules() -> Dictionary:
	if _rules.is_empty():
		var f := FileAccess.open("res://data/regras.json", FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				_rules = v
	return _rules


static func mark(e: Dictionary, v: float) -> String:
	if e.get("un", "") == "s":
		return Sport.fmt_time(v) + (" s" if v < 60 else "")
	return Sport.num(v, int(e.get("dec", 2))) + " " + str(e.get("un", ""))


## Textos de ajuda numa caixa: a letra diminui até tudo caber em `room` de altura. O tamanho achado fica guardado.
var _fit := {}
func _help_box(h: Hud, p: Vector2, lines: Array, w: float, room: float) -> void:
	# os botões têm largura diferente em cada aparelho: a medida vale só para o que está em uso
	var id := "%d %d %.1f %s %s %s" % [w, room, h.text_w("M", 22.0, "texto"), Ctl.brand() if Ctl.pad else -1, Ctl.aiming, "|".join(lines)]
	if not _fit.has(id):
		var sz := 23.0
		var tall := INF
		while tall > room and sz > 13.0:
			sz -= 1.0
			tall = -sz * 0.55
			for q: String in lines:
				tall += _help_line(h, Vector2.ZERO, q, w, sz, false) + sz * 0.55
		_fit[id] = sz
	var k: float = _fit[id]
	var y := 0.0
	for q: String in lines:
		y += _help_line(h, p + Vector2(0, y), q, w, k) + k * 0.55


## Linha de ajuda com teclas no meio do texto e quebra de linha. Devolve a altura.
func _help_line(h: Hud, p: Vector2, s: String, w: float, sz := 22.0, draw := true) -> float:
	var x := 0.0
	var y := 14.0
	var step := 34.0 if sz >= 22.0 else sz + 8.0
	var ks := 28.0 * minf(1.0, (sz + 2.0) / 24.0)
	for part in s.replace("{", " {").replace("}", "} ").split(" ", false):
		if part.begins_with("{"):
			var b := part.substr(1, part.length() - 2)
			var kw := h.key_w(b, ks)
			if x + kw > w:
				x = 0
				y += step
			if draw:
				h.key(p + Vector2(x, y), b, ks)
			x += kw + 7
		else:
			var tw := h.text_w(part + " ", sz, "texto")
			if x + tw > w:
				x = 0
				y += step
			if draw:
				h.text(p + Vector2(x, y), part, sz, Hud.WHITE, "texto", -1)
			x += tw
	return y + minf(16.0, sz * 0.73)


## Créditos e licenças do que o jogo usa. O texto completo fica em CREDITOS.md.
const CREDITS := [
	["Podium", "Jogo independente feito no Godot Engine, de licença MIT. Marca fictícia: Jogos Mundiais 2028."],
	["Corpos, cabelos e roupas de base", "MakeHuman e MPFB 2, ativos em CC0 1.0."],
	["Movimentos", "CMU Graphics Lab Motion Capture Database, de uso livre, e Universal Animation Library, de Quaternius, em CC0 1.0."],
	["Bandeiras", "flag-icons, de Panayiotis Lipiridis, licença MIT."],
	["Letras", "Archivo, de Omnibus-Type, em cortes próprios do jogo, licença SIL Open Font 1.1."],
	["Marca, ícones, sons, texturas, placas, cavalos e arenas", "Gerados pelos programas do próprio jogo."],
	["Sem vínculo oficial", "Atletas, nomes e marcas são inventados. O jogo não tem ligação com nenhuma entidade esportiva."],
]


const PAD_OPTS := [["Vibração", "vibra", "v"], ["Sensibilidade da alavanca", "stick", "m"], ["Zona morta", "dead", "z"], ["Inverter mira vertical", "invert", "b"], ["Desenho dos botões", "icons", "i"]]
const ACT_NAMES := {"a": "Ação principal", "b": "Segunda ação", "x": "Terceira ação", "y": "Quarta ação", "l": "Ombro esquerdo", "r": "Ombro direito", "start": "Pausa"}


## Tela de controles: troca de teclas e botões, vibração, alavancas.
func _controls() -> void:
	if not Ctl.bind.is_empty():
		if Ctl.bind_left() <= 0.0:
			Ctl.cancel_bind()
			Sfx.play("ui_volta")
		return
	if Ctl.bound != "":
		Ctl.bound = ""
		Save.d["controles"] = Ctl.save_map()
		Save.write()
		Sfx.play("ui_ok")
		Ctl.rumble(0.4, 0.2, 0.15)
		return
	var na := Ctl.ACTIONS.size()
	sel = _nav(na + PAD_OPTS.size() + 2, sel)
	var d := _step("left", "right")
	var turn := d == 0
	if sel < na:
		if d != 0 and pcol != clampi(pcol + d, 0, 1):
			pcol = clampi(pcol + d, 0, 1)
			Sfx.play("ui_move")
		if _clicked and _hover == str(sel):
			pcol = 1 if _mouse.x > (float(TelasInicio.pad_cols(hud)[0]) + float(TelasInicio.pad_cols(hud)[1])) * 0.5 else 0
		if _ok():
			Ctl.start_bind(Ctl.ACTIONS[sel], pcol == 1)
	elif sel < na + PAD_OPTS.size():
		var o: Array = PAD_OPTS[sel - na]
		if _clicked and _hover == str(sel):
			d = 1
		if d == 0 and Ctl.hit("ok"):
			d = 1
		if d != 0:
			var v: Variant = Save.opt(o[1])
			match str(o[2]):
				"b": v = not bool(v)
				"v": v = 0.0 if float(v) + d * 0.1 > 1.05 and turn else clampf(float(v) + d * 0.1, 0.0, 1.0)
				"m": v = 0.3 if float(v) + d * 0.1 > 2.05 and turn else clampf(float(v) + d * 0.1, 0.3, 2.0)
				"z": v = 0.05 if float(v) + d * 0.03 > 0.42 and turn else clampf(float(v) + d * 0.03, 0.05, 0.41)
				"i": v = posmod(int(v) + d, 4)
			Save.d["opcoes"][o[1]] = v
			Save.apply()
			Save.write()
			Sfx.play("ui_ok")
			if o[1] == "vibra":
				Ctl.rumble(0.8, 0.8, 0.25)
	elif sel == na + PAD_OPTS.size():
		if _ok():
			Ctl.defaults()
			Save.d["controles"] = {}
			Save.write()
	elif _ok():
		_open("opcoes")
		return
	if _back():
		_open("opcoes")
