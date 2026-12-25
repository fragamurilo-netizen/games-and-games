extends Node
## O jogo: abertura, menus, campanha dos Jogos Mundiais, provas e cerimônia do pódio.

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
var back: Node3D                   # cenário do fundo dos menus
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
var notice := ""                   # aviso de controle ligado ou desligado
var notice_t := 0.0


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
	Sfx.music("tema")
	Sfx.crowd(0.25)
	Input.joy_connection_changed.connect(_joy)


## Filtro de cores e tamanho da interface, conforme as opções de acessibilidade.
func _access() -> void:
	filt.visible = int(Save.opt("cores")) > 0
	(filt.material as ShaderMaterial).set_shader_parameter("tipo", int(Save.opt("cores")))


## Controle ligado ou desligado no meio do jogo: avisa e pausa a prova se era o que estava em uso.
func _joy(d: int, on: bool) -> void:
	notice = "Controle ligado: " + Input.get_joy_name(d) if on else "Controle desligado"
	notice_t = 3.5
	if on:
		Ctl.dev = d
	elif d == Ctl.dev:
		var l := Input.get_connected_joypads()
		if not l.is_empty():
			Ctl.dev = l[0]
		if Ctl.pad and state == "prova" and sport != null and not paused:
			paused = true
			psel = 0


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

var _scene := 0                     # troca a cada cenário: o que terminar de montar tarde demais é descartado


func _clear_scene() -> void:
	for n: Node in [back, sport]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	back = null
	sport = null
	back_ath = []
	_lift = []
	_scene += 1
	Sfx.stop_loops()
	Engine.time_scale = 1.0


func _backdrop() -> void:
	_clear_scene()
	Sport.draw_anim = true
	var mine := _scene
	var w := Node3D.new()
	await Mount.run(func() -> void: Venues.athletics(w, "tarde"))
	if mine != _scene:
		w.free()
		return
	back = w
	add_child(back)
	Stage.hype(0.3)
	back_cam = TvCam.new()
	back.add_child(back_cam)
	back_cam.make_current()
	back_cam.cut(Vector3(26, 1.9, 47.2), Vector3(17.9, 1.25, 40.5), 38)
	job = 0
	_load_back()


func _load_back() -> void:
	var cods := ["BRA", "KEN", "JPN", "USA"]
	if games().has("pais"):
		cods[0] = games()["pais"]
	var ks := [["atletismo", "veloz", "f"], ["judogi", "luta", "m"], ["volei", "alto", "f"], ["basquete", "alto", "m"]]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ps: Array = []
	var sp: Array = []
	for i in 4:
		var p := Person.create(cods[i], ks[i][2], ks[i][1], rng)
		p["eu"] = false
		ps.append([p, ks[i][0]])
		sp.append(Cast.spec_of(p, Kits.make(ks[i][0], p)[0]))
	var here := back
	var id := Cast.start(sp)
	while not Cast.ready(id):
		await get_tree().process_frame
	Cast.wait(id)
	for i in 4:
		if here != back or not is_instance_valid(here):
			return
		var a := Cast.make(ps[i][0], ps[i][1])
		here.add_child(a)
		a.position = Vector3(18.2 + i * 1.15, 0, 40.6 + 0.35 * (i % 2))
		a.rotation.y = 0.42 - i * 0.1
		a.play(["parado", "parado", "parado", "parado"][i], {"from": i * 1.3})
		back_ath.append(a)
		await get_tree().process_frame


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
	var s := await Mount.event(ev, people, hud, int(Save.opt("dif")))
	add_child(s)
	s.finished.connect(_on_finished)
	sport = s
	state = "prova"
	paused = false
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
	state = "carrega"
	Mount.progress = 0.0
	var w := Node3D.new()
	await Mount.run(func() -> void: _podium_scene(w))
	state = "cerimonia"
	t = 0.0
	_pod_shot = -1
	add_child(w)
	Stage.hype(0.75)
	Sfx.crowd(0.6)
	Sfx.music("fanfarra")


## Palco, medalhistas, bandeiras e voluntários da cerimônia, montados fora da árvore.
func _podium_scene(w: Node3D) -> void:
	back = w
	Venues.athletics(back, "noite")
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


func _exit_tree() -> void:
	Mount.finish()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	t += dt
	notice_t = maxf(0.0, notice_t - dt)
	var big := float(Save.opt("texto")) if state == "prova" and not paused else 1.0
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
			paused = not paused
			psel = 0
			Sfx.play("ui_ok")
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused or not ev.get("mouse", false) else Input.MOUSE_MODE_CAPTURED
		elif paused:
			_pause_menu()
		elif sport != null:
			sport.step(dt * float(Save.opt("ritmo")))
	else:
		if state != "carrega":
			Ctl.poll(dt)
		_menus(dt)
	_clicked = false
	_wheel = 0


func _pause_menu() -> void:
	var n := _nav(3, psel)
	psel = n
	if _ok("p"):
		paused = false
		match psel:
			0: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ev.get("mouse", false) else Input.MOUSE_MODE_VISIBLE
			1: _go(func() -> void:
				_clear_scene()
				state = "carrega"
				_load_event())
			2: _go(func() -> void:
				hud.clear_msgs()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				state = "programa" if mode == "jogos" else "lista"
				_backdrop()
				Sfx.music("tema"))


var _rep := 0.0
func _nav(n: int, cur: int, cols := 1) -> int:
	var c := cur
	_rep -= 1.0 / 60.0
	var mv := Vector2i.ZERO
	for k: Array in [["up", 0, -1], ["down", 0, 1], ["left", -1, 0], ["right", 1, 0]]:
		if Ctl.hit(k[0]):
			mv = Vector2i(k[1], k[2])
			_rep = 0.4
		elif Ctl.held(k[0]) and _rep <= 0.0:
			mv = Vector2i(k[1], k[2])
			_rep = 0.09
	if mv.y != 0:
		c += mv.y * cols
	if mv.x != 0 and cols > 1:
		c += mv.x
	if n <= 0:
		return 0
	if c < 0:
		c = cur if cols > 1 else n - 1
	elif c >= n:
		c = cur if cols > 1 else 0
	if _hover.is_valid_int() and int(_hover) < n and _hover_new:
		c = int(_hover)
	if c != cur:
		Sfx.play("ui_move")
	return c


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
		else:
			back_cam.to(Vector3(26 + sin(t * 0.12) * 0.9, 1.75 + sin(t * 0.09) * 0.12, 46.8), Vector3(17.9, 1.15, 40.5), 38, 2.0)
		back_cam.step(dt)
	match state:
		"titulo":
			if t > 0.6 and (_ok() or _clicked):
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
				Save.d["jogos"] = {}
				Save.write()
				_open("menu")
		"lista":
			var l := list()
			sel = _nav(l.size(), sel)
			sel = clampi(sel + _wheel, 0, l.size() - 1)
			if Ctl.hit("left") or Ctl.hit("right"):
				var fs := filters()
				filter = fs[(fs.find(filter) + (1 if Ctl.hit("right") else fs.size() - 1)) % fs.size()]
				sel = 0
				Sfx.play("ui_move")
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
			sel = clampi(_nav(DB.sports.size(), sel) + _wheel * 2, 0, DB.sports.size() - 1)
			if _back():
				_open("menu")
		"opcoes", "acesso":
			var L: Array = OPTS if state == "opcoes" else ACCESS
			var bt: Array = ["controles", "acesso", "creditos", "menu"] if state == "opcoes" else ["opcoes"]
			sel = _nav(L.size() + bt.size(), sel)
			var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
			if _clicked and _hover.is_valid_int():
				d = 1
				sel = int(_hover)
			if sel >= L.size():
				if _ok():
					_open(bt[sel - L.size()])
				elif _back():
					_open(bt[-1])
			elif d != 0 or Ctl.hit("ok"):
				_opt(L[sel], d if d != 0 else 1)
			elif _back():
				_open(bt[-1])
		"controles":
			_controls()
		"creditos":
			if _ok() or _back() or (_clicked and t > 0.4):
				_open("opcoes")
		"resultado":
			if t > 0.8 and (_ok() or _clicked):
				var pos := 99
				for i in results.size():
					if results[i]["p"]["eu"]:
						pos = i
				if pos < 3:
					_go(_ceremony)
				else:
					_leave_event()
		"cerimonia":
			if t > 1.5 and (_ok() or _clicked or _back()):
				_leave_event()


func _leave_event() -> void:
	_go(func() -> void:
		hud.clear_msgs()
		_open("programa" if mode == "jogos" else "lista")
		_backdrop()
		Sfx.music("tema")
		Sfx.crowd(0.25))


func _open(s: String) -> void:
	state = s
	sel = 0
	t = 0.0
	_hover = ""
	if s == "lista" and not ev.is_empty():
		sel = maxi(0, list().find(ev))


func filters() -> Array:
	var f: Array = ["Todos"]
	for e: Dictionary in DB.sports:
		if not (e["esporte"] in f):
			f.append(e["esporte"])
	return f


## [nome, chave, tipo, valores]. Tipos: l lista de nomes, n lista de números, b sim ou não, v volume, m sensibilidade.
const OPTS := [["Dificuldade", "dif", "l", ["Fácil", "Normal", "Difícil"]], ["Duração das partidas", "dur", "l", ["Curta", "Normal", "Longa"]], ["Câmera", "cam", "l", ["TV", "Próxima", "Alta", "No atleta"]],
	["Qualidade gráfica", "quality", "l", Gfx.NAMES], ["Resolução automática", "fps", "l", ["Desligada", "Meta de 30 quadros", "Meta de 60 quadros", "Meta de 120 quadros"]], ["Tela cheia", "full", "b"], ["Volume dos efeitos", "fx", "v"], ["Volume da música", "music", "v"], ["Volume da torcida", "crowd", "v"], ["Sensibilidade do mouse", "mouse", "m"]]
const ACCESS := [["Velocidade do jogo", "ritmo", "n", [1.0, 0.85, 0.7, 0.55]], ["Tempo para apertar", "janela", "l", ["Normal", "Maior", "Bem maior"]], ["Arrancar", "alterna", "l", ["Segurar o botão", "Apertar uma vez"]],
	["Correr sozinho", "corre", "b"], ["Tremor da câmera", "tremor", "v"], ["Tamanho da interface", "texto", "n", [1.0, 1.15, 1.3]], ["Alto contraste", "contraste", "b"],
	["Cores para daltonismo", "cores", "l", ["Desligado", "Protanopia", "Deuteranopia", "Tritanopia"]], ["Legendas dos sons", "legenda", "b"], ["Ler menus e avisos em voz alta", "voz", "b"]]


func _opt(o: Array, d: int) -> void:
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
			v = 0.0 if float(v) > 1.05 else clampf(float(v), 0.0, 1.0)
		"m":
			v = float(v) + d * 0.1
			v = 0.3 if float(v) > 2.05 else clampf(float(v), 0.3, 2.0)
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

var _load_k := 0.0                  # barra do carregamento, alisada
var _veil := 1.0                    # fundo liso dos menus enquanto o estádio é montado em segundo plano


func _hud(h: Hud) -> void:
	_veil = 1.0 if back == null else maxf(0.0, _veil - get_process_delta_time() * 1.6)
	if _veil > 0.0 and not (state in ["prova", "resultado", "carrega", "cerimonia"]):
		h.draw_rect(Rect2(0, 0, h.W, h.H), Color(Hud.NAVY, _veil))
	match state:
		"titulo": _title(h)
		"menu": _menu(h)
		"pais", "pais_livre": _countries(h)
		"programa": _program(h)
		"quadro", "quadro_livre", "final": _table(h)
		"lista": _list(h)
		"recordes": _records(h)
		"opcoes": _options(h, "Opções", OPTS, ["Controles e botões", "Acessibilidade", "Créditos", "Voltar"])
		"creditos": _credits(h)
		"acesso": _options(h, "Acessibilidade", ACCESS, ["Voltar"])
		"controles": _pads(h)
		"carrega": _card(h, 1.0)
		"prova":
			if sport != null:
				sport._hud(h)
				if sport.phase == "intro":
					_card(h, 0.0)
			if paused:
				_pause(h)
		"resultado": _result(h)
		"cerimonia": _podium(h)
	if notice_t > 0.0:
		var nw := h.text_w(notice, 26, "texto_forte") + 90
		var k := Hud.ease_out(clampf(minf(notice_t, 3.5 - notice_t) * 4.0, 0, 1))
		h.slab(Rect2(h.W * 0.5 - nw * 0.5, -60 + 84 * k, nw, 54), Color(Hud.NAVY, 0.94), 14)
		h.text(Vector2(h.W * 0.5, -33 + 84 * k), notice, 26, Hud.WHITE, "texto_forte")
	if show_fps:
		h.text(Vector2(h.W - 24, 26), "%d quadros por segundo  ·  %s  ·  qualidade %s  ·  3D a %d%%" % [Engine.get_frames_per_second(), RenderingServer.get_video_adapter_name(), str(Gfx.NAMES[Gfx.level]).to_lower(), int(Gfx.scale * 100.0)], 20, Hud.WHITE, "texto_forte", 1, 5)
	if fade != 0.0:
		h.draw_rect(Rect2(0, 0, h.W, h.H), Color(Hud.NAVY, clampf(absf(fade), 0, 1)))


func logo(h: Hud, c: Vector2, s: float) -> void:
	# três degraus do pódio e o nome
	var u := s / 100.0
	for k: Array in [[-1, 0.42, Hud.TEAL], [0, 0.72, Hud.GOLD], [1, 0.26, Hud.CORAL]]:
		h.slab(Rect2(c.x - 300 * u + k[0] * 44 * u, c.y + 45 * u - 110 * u * float(k[1]), 41 * u, 110 * u * float(k[1])), k[2], 6 * u)
	h.text(Vector2(c.x - 215 * u, c.y), "PODIUM", 150 * u, Hud.WHITE, "destaque", -1)


func _shade(h: Hud, a := 0.62) -> void:
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(Hud.NAVY, a))


func _side(h: Hud, w: float) -> void:
	h.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w + 90, 0), Vector2(w - 90, h.H), Vector2(0, h.H)]), Color(Hud.NAVY, 0.88))
	h.draw_colored_polygon(PackedVector2Array([Vector2(w + 90, 0), Vector2(w + 104, 0), Vector2(w - 76, h.H), Vector2(w - 90, h.H)]), Hud.CORAL)


func _title(h: Hud) -> void:
	var u := Hud.ease_out(clampf(t / 0.7, 0, 1))
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(Hud.NAVY, 0.35))
	logo(h, Vector2(h.W * 0.5 + 20, h.H * 0.36), 170 * (0.8 + 0.2 * u))
	h.text(Vector2(h.W * 0.5, h.H * 0.36 + 150), "JOGOS MUNDIAIS 2028", 44, Hud.GOLD, "destaque", 0, 6)
	if fmod(t, 1.2) < 0.85:
		h.hint("{ok} para começar", h.H - 110, 34)


func _head(h: Hud, a: String, b := "") -> void:
	h.text(Vector2(70, 74), a.to_upper(), 62, Hud.WHITE, "destaque", -1)
	if b != "":
		h.text(Vector2(72, 122), b, 26, Hud.DIM, "texto_forte", -1)


func _menu(h: Hud) -> void:
	_side(h, 620)
	logo(h, Vector2(370, 150), 100)
	h.text(Vector2(92, 236), "JOGOS MUNDIAIS 2028 · LOS ANGELES", 24, Hud.GOLD, "texto_forte", -1)
	var on := not games().is_empty()
	var it := [["Os Jogos", ("Dia %d de %d com %s" % [mini(int(games()["dia"]) + 1, DAYS), DAYS, Person.country(games()["pais"])["nome"]]) if on else "Escolha um país e dispute o quadro de medalhas"], ["Prova livre", "Qualquer uma das %d provas" % DB.sports.size()], ["Recordes", "Suas marcas e as mundiais"], ["Opções", "Dificuldade, câmera, som e acessibilidade"], ["Sair", ""]]
	if str(it[sel][0]) != _said:
		_said = it[sel][0]
		Hud.speak("%s. %s" % [it[sel][0], it[sel][1]])
	for i in it.size():
		var y := 320.0 + i * 96
		_button(h, Rect2(70, y, 500 - i * 14, 80), it[i][0], it[i][1], i == sel, str(i))


func _button(h: Hud, r: Rect2, a: String, b: String, on: bool, id: String) -> void:
	h.clickables.append([r, id])
	if on:
		h.slab(r.grow_individual(6, 0, 14, 0), Hud.CORAL, 16)
	else:
		h.slab(r, Color(1, 1, 1, 0.07), 16)
	h.text(r.position + Vector2(34, 32 if b != "" else r.size.y * 0.5), a, 40, Hud.WHITE, "destaque", -1)
	if b != "":
		h.text(r.position + Vector2(34, 62), b, 20, Color(1, 1, 1, 0.85) if on else Hud.DIM, "texto_forte", -1, 0, r.size.x - 60)


func _countries(h: Hud) -> void:
	_shade(h, 0.86)
	_head(h, "Escolha seu país", "A força de cada país muda de esporte para esporte")
	var cols := 11
	var cw := (h.W - 140.0) / cols
	var ch := minf(100.0, (h.H - 300.0) / 6.0)
	for i in DB.countries.size():
		var c: Dictionary = DB.countries[i]
		var r := Rect2(70 + (i % cols) * cw, 160 + (i / cols) * ch, cw - 12, ch - 10)
		h.clickables.append([r, str(i)])
		if i == sel:
			h.rect(r.grow(4), Hud.CORAL, 8)
		else:
			h.rect(r, Color(1, 1, 1, 0.07), 8)
		var fh := r.size.y * 0.58
		h.flag(c["cod"], Rect2(r.position.x + r.size.x * 0.5 - fh * 0.667, r.position.y + 6, fh * 1.333, fh))
		h.text(Vector2(r.get_center().x, r.end.y - 14), c["cod"], 20, Hud.WHITE, "texto_forte")
	var c: Dictionary = DB.countries[sel]
	var y := h.H - 100.0
	h.slab(Rect2(70, y - 36, h.W - 140, 78), Color(Hud.NAVY2, 0.95), 14)
	h.flag(c["cod"], Rect2(100, y - 24, 72, 54))
	h.text(Vector2(192, y - 12), c["nome"], 36, Hud.GOLD, "destaque", -1)
	h.text(Vector2(192, y + 22), "Pontos fortes: " + ", ".join(forts(c)), 21, Hud.WHITE, "texto_forte", -1, 0, h.W - 480)
	for i in 5:
		h.draw_circle(Vector2(h.W - 230 + i * 30, y + 2), 11, Hud.GOLD if i < int(c["nivel"]) else Color(1, 1, 1, 0.15), true, -1, true)


func forts(c: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in c["fortes"]:
		for e: Dictionary in DB.sports:
			if e["forte"] == f and not (str(e["esporte"]).to_lower() in out):
				out.append(str(e["esporte"]).to_lower())
				break
	if out.is_empty():
		out.append("equilibrado")
	return out


func _program(h: Hud) -> void:
	if games().is_empty() or int(games()["dia"]) >= DAYS:
		return
	_side(h, 900)
	var day := int(games()["dia"])
	var c := Person.country(games()["pais"])
	_head(h, "Dia %d" % (day + 1), "Escolha as provas em que você compete. O resto do dia é simulado.")
	var es := day_events(day)
	var rh := minf(82.0, (h.H - 330.0) / maxf(1, es.size()))
	for i in es.size():
		var e: Dictionary = es[i]
		var r := Rect2(70, 160 + i * rh, 740, rh - 8)
		h.clickables.append([r, str(i)])
		var dn: bool = games()["res"].has(e["id"])
		h.slab(r, Hud.CORAL if i == sel else Color(1, 1, 1, 0.05 if dn else 0.09), 14)
		var sub := "%s · %s" % [e["esporte"], SEX[e["sexo"]]]
		var tint := Color(1, 1, 1, 0.5 if dn and i != sel else 1.0)
		if rh >= 66.0:
			h.text(r.position + Vector2(34, r.size.y * 0.5 - 13), e["prova"], 30, tint, "destaque", -1, 0, 480)
			h.text(r.position + Vector2(34, r.size.y * 0.5 + 16), sub, 19, Color(1, 1, 1, 0.75), "texto_forte", -1)
		else:
			# dia cheio: uma linha só por prova
			h.text(r.position + Vector2(28, r.size.y * 0.5), e["prova"], 25, tint, "destaque", -1, 0, 285)
			h.text(r.position + Vector2(322, r.size.y * 0.5), sub, 17, Color(1, 1, 1, 0.75), "texto_forte", -1, 0, 205)
		if dn:
			var p: Array = games()["res"][e["id"]]["podio"]
			for k in p.size():
				h.flag(p[k], Rect2(r.end.x - 170 + k * 50, r.get_center().y - 13, 36, 27))
			var ps := int(games()["res"][e["id"]]["pos"])
			h.text(Vector2(r.end.x - 200, r.get_center().y), "%dº" % ps, 30, Hud.GOLD if ps <= 3 else Hud.DIM, "numero", 1)
		elif c["fortes"].has(e["forte"]):
			h.text(Vector2(r.end.x - 40, r.get_center().y), "PONTO FORTE", 18, Hud.GOLD, "destaque", 1)
	var y := h.H - 150.0
	_button(h, Rect2(70, y, 380, 62), "Encerrar o dia", "", sel == es.size(), str(es.size()))
	_button(h, Rect2(480, y, 330, 62), "Medalhas", "", sel == es.size() + 1, str(es.size() + 1))
	_medal_box(h, h.W - 480, 90, 9)
	h.hint("{ok} escolhe  ·  {back} volta", -1, 22)


func _medal_box(h: Hud, x: float, y: float, n: int) -> void:
	var m := medals()
	h.slab(Rect2(x, y, 430, 48), Hud.CORAL, 12)
	h.text(Vector2(x + 26, y + 24), "QUADRO DE MEDALHAS", 27, Hud.WHITE, "destaque", -1)
	for k in 3:
		h.medal(Vector2(x + 262 + k * 46, y + 24), k, 14)
	var mine := str(games()["pais"])
	var shown := 0
	for i in m.size():
		if shown >= n and m[i][0] != mine:
			continue
		if shown > n:
			break
		_medal_row(h, x, y + 52 + shown * 43, 430, i + 1, m[i], m[i][0] == mine)
		shown += 1
	if m.is_empty():
		h.slab(Rect2(x, y + 52, 430, 40), Color(Hud.NAVY, 0.85), 12)
		h.text(Vector2(x + 215, y + 72), "Nenhuma medalha ainda", 22, Hud.DIM, "texto_forte")


func _medal_row(h: Hud, x: float, y: float, w: float, pos: int, m: Array, mine: bool) -> void:
	h.slab(Rect2(x, y, w, 40), Color(Hud.NAVY2 if mine else Hud.NAVY, 0.92), 12)
	h.text(Vector2(x + 30, y + 20), str(pos), 24, Hud.WHITE, "numero")
	h.flag(m[0], Rect2(x + 54, y + 8, 32, 24))
	h.text(Vector2(x + 98, y + 20), Person.country(m[0])["nome"], 23, Hud.GOLD if mine else Hud.WHITE, "texto_forte", -1, 0, w - 288)
	for k in 3:
		h.text(Vector2(x + w - 168 + k * 46, y + 20), str(m[k + 1]), 25, [Hud.GOLD, Hud.SILVER, Hud.BRONZE][k], "numero")
	h.text(Vector2(x + w - 26, y + 20), str(int(m[1]) + int(m[2]) + int(m[3])), 23, Hud.DIM, "numero")


func _table(h: Hud) -> void:
	if games().is_empty():
		return
	_shade(h, 0.84)
	var m := medals()
	var mine := str(games()["pais"])
	if state == "final":
		var pos := 0
		for i in m.size():
			if m[i][0] == mine:
				pos = i + 1
		_head(h, "Fim dos Jogos", ("%s terminou em %dº lugar" % [Person.country(mine)["nome"], pos]) if pos > 0 else "Seu país ficou sem medalhas desta vez")
	else:
		_head(h, "Quadro de medalhas", "Depois de %d dias de disputa" % int(games()["dia"]) if state == "quadro" else "Até agora")
	var per := int((h.H - 260) / 43.0)
	for i in mini(m.size(), per * 2):
		_medal_row(h, 70 + (i / per) * ((h.W - 140) * 0.5 + 8), 160 + (i % per) * 43, (h.W - 140) * 0.5 - 12, i + 1, m[i], m[i][0] == mine)
	h.hint("{ok} continua", -1, 28)


const SEX := {"m": "masculino", "f": "feminino", "x": "misto"}
func _list(h: Hud) -> void:
	_side(h, 860)
	_head(h, "Prova livre", "")
	h.text(Vector2(72, 124), "◀  %s  ▶" % filter, 28, Hud.GOLD, "texto_forte", -1)
	var l := list()
	var per := int((h.H - 270) / 58.0)
	scroll = clampi(scroll, sel - per + 1, sel)
	scroll = clampi(scroll, 0, maxi(0, l.size() - per))
	for k in mini(per, l.size() - scroll):
		var i := scroll + k
		var e: Dictionary = l[i]
		var r := Rect2(70, 160 + k * 58, 700, 52)
		h.clickables.append([r, str(i)])
		h.slab(r, Hud.CORAL if i == sel else Color(1, 1, 1, 0.07), 12)
		h.text(r.position + Vector2(28, 26), e["prova"], 28, Hud.WHITE, "destaque", -1, 0, 350)
		h.text(Vector2(r.end.x - 60, r.position.y + 26), "%s · %s" % [e["esporte"], SEX[e["sexo"]]], 19, Color(1, 1, 1, 0.8), "texto_forte", 1)
		var b := int(Save.d["total"].get(e["id"], 99))
		if b <= 3 and b > 0:
			h.medal(Vector2(r.end.x - 32, r.position.y + 26), b - 1, 14)
	if l.size() > per:
		var bh := (per * 58.0) * per / l.size()
		h.rect(Rect2(782, 160 + (per * 58.0 - bh) * scroll / maxf(1, l.size() - per), 6, bh), Color(1, 1, 1, 0.4), 3)
	if sel < l.size():
		var e: Dictionary = l[sel]
		if str(e["id"]) != _said:
			_said = str(e["id"])
			Hud.speak("%s, %s, %s" % [e["prova"], e["esporte"], SEX[e["sexo"]]])
		var x := h.W - 560.0
		h.slab(Rect2(x, 90, 500, 58), Hud.CORAL, 14)
		h.text(Vector2(x + 30, 119), str(e["prova"]).to_upper(), 36, Hud.WHITE, "destaque", -1, 0, 440)
		h.rect(Rect2(x, 150, 484, 460), Color(Hud.NAVY, 0.88), 0)
		var y := 172.0
		if _regras:
			# regulamento: como é na competição de verdade e o que esta versão encurta
			var rg: Array = rules().get(str(e["esporte"]), [])
			for k in rg.size():
				h.text(Vector2(x + 26, y + 10), ["NA COMPETIÇÃO OFICIAL", "NESTE JOGO"][k], 17, Hud.GOLD, "texto_forte", -1)
				y += 26
				y += _help_line(h, Vector2(x + 26, y), str(rg[k]), 436, 19.0) + 10
		else:
			_help_box(h, Vector2(x + 26, y), e["ajuda"], 436, 425)
		y = 624
		h.rect(Rect2(x, y, 484, 84), Color(Hud.NAVY, 0.88), 0)
		if e.has("rm"):
			h.text(Vector2(x + 26, y + 24), "Recorde mundial: " + mark(e, float(e["rm"])), 22, Hud.GOLD, "texto_forte", -1)
			var rr: Dictionary = Save.d["recordes"].get(e["id"], {})
			h.text(Vector2(x + 26, y + 58), "Sua melhor marca: " + (str(rr["txt"]) if not rr.is_empty() else "nenhuma"), 22, Hud.WHITE, "texto_forte", -1)
		else:
			h.text(Vector2(x + 26, y + 42), "Melhor colocação: " + ("%dº" % int(Save.d["total"][e["id"]]) if Save.d["total"].has(e["id"]) else "ainda não disputou"), 22, Hud.WHITE, "texto_forte", -1)
		var cod := str(Save.d["opcoes"].get("pais_livre", games().get("pais", "BRA")))
		var pr := Rect2(x, 722, 484, 62)
		h.clickables.append([pr, "pais"])
		h.rect(pr, Color(Hud.NAVY2, 0.95), 0)
		h.flag(cod, Rect2(x + 26, 736, 46, 34))
		h.text(Vector2(x + 88, 753), Person.country(cod)["nome"], 26, Hud.WHITE, "texto_forte", -1)
		h.key(Vector2(x + 420, 753), "x", 32)
	h.hint("{ok} disputa  ·  {left}{right} esporte  ·  {x} país  ·  {y} " + ("controles" if _regras else "regras") + "  ·  {back} volta", -1, 22)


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
	var id := "%d %d %.1f %s" % [w, room, h.text_w("M", 22.0, "texto"), "|".join(lines)]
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
	["Letras", "Barlow, de Jeremy Tribby, licença SIL Open Font 1.1."],
	["Sons, texturas, placas, cavalos e arenas", "Gerados pelos programas do próprio jogo."],
	["Sem vínculo oficial", "Atletas, nomes e marcas são inventados. O jogo não tem ligação com nenhuma entidade esportiva."],
]


func _credits(h: Hud) -> void:
	_shade(h, 0.86)
	_head(h, "Créditos", "")
	var y := 150.0
	for c: Array in CREDITS:
		h.text(Vector2(100, y), str(c[0]), 24, Hud.GOLD, "texto_forte", -1)
		y += 14
		y += _help_line(h, Vector2(100, y), str(c[1]), h.W - 200.0, 20.0) + 16
	h.hint("{back} volta", -1, 22)


func _records(h: Hud) -> void:
	_shade(h, 0.86)
	_head(h, "Recordes", "")
	var per := int((h.H - 250) / 46.0)
	scroll = clampi(scroll, sel - per + 1, sel)
	scroll = clampi(scroll, 0, maxi(0, DB.sports.size() - per))
	h.text(Vector2(h.W * 0.52, 122), "Mundial", 22, Hud.GOLD, "texto_forte", 1)
	h.text(Vector2(h.W * 0.66, 122), "Sua marca", 22, Hud.TEAL, "texto_forte", 1)
	for k in mini(per, DB.sports.size() - scroll):
		var i := scroll + k
		var e: Dictionary = DB.sports[i]
		var y := 146.0 + k * 46
		var r := Rect2(70, y, h.W - 140, 42)
		h.clickables.append([r, str(i)])
		h.slab(r, Color(Hud.CORAL, 0.75) if i == sel else Color(1, 1, 1, 0.06), 12)
		h.text(Vector2(100, y + 21), "%s · %s, %s" % [e["prova"], e["esporte"], SEX[e["sexo"]]], 23, Hud.WHITE, "texto_forte", -1, 0, h.W * 0.32)
		if e.has("rm"):
			h.text(Vector2(h.W * 0.52, y + 21), mark(e, float(e["rm"])), 24, Hud.GOLD, "numero", 1)
		var rr: Dictionary = Save.d["recordes"].get(e["id"], {})
		if not rr.is_empty():
			h.text(Vector2(h.W * 0.66, y + 21), rr["txt"], 24, Hud.WHITE, "numero", 1)
			h.flag(rr["pais"], Rect2(h.W * 0.69, y + 9, 32, 24))
			h.text(Vector2(h.W * 0.72, y + 21), rr["nome"], 22, Hud.WHITE, "texto_forte", -1, 0, h.W * 0.2)
		var b := int(Save.d["total"].get(e["id"], 99))
		if b <= 3 and b > 0:
			h.medal(Vector2(h.W - 110, y + 21), b - 1, 14)
	h.hint("{back} volta", -1, 24)


func _options(h: Hud, title: String, L: Array, bt: Array) -> void:
	_side(h, 900)
	_head(h, title)
	for i in L.size():
		var o: Array = L[i]
		var r := Rect2(70, 130 + i * 58, 760 - i * 9, 51)
		h.clickables.append([r, str(i)])
		h.slab(r, Hud.CORAL if i == sel else Color(1, 1, 1, 0.07), 14)
		h.text(r.position + Vector2(32, 26), o[0], 27, Hud.WHITE, "texto_forte", -1)
		h.text(Vector2(r.end.x - 40, r.position.y + 26), opt_text(o), 27, Hud.GOLD if i != sel else Hud.WHITE, "numero", 1)
	var x := 70.0
	for i in bt.size():
		var w: float = [300.0, 230.0, 170.0, 150.0][i] if bt.size() > 1 else 230.0
		_button(h, Rect2(x, 130 + L.size() * 58 + 14, w, 58), bt[i], "", sel == L.size() + i, str(L.size() + i))
		x += w + 14
	h.hint("{left}{right} muda  ·  {back} volta", -1, 24)
	var say: String = "%s, %s" % [L[sel][0], opt_text(L[sel])] if sel < L.size() else str(bt[sel - L.size()])
	if say != _said:
		_said = say
		Hud.speak(say)


const PAD_OPTS := [["Vibração", "vibra", "v"], ["Sensibilidade da alavanca", "stick", "m"], ["Zona morta", "dead", "z"], ["Inverter mira vertical", "invert", "b"], ["Desenho dos botões", "icons", "i"]]
const ACT_NAMES := {"a": "Ação principal", "b": "Segunda ação", "x": "Terceira ação", "y": "Quarta ação", "l": "Ombro esquerdo", "r": "Ombro direito", "start": "Pausa"}


## Tela de controles: troca de teclas e botões, vibração, alavancas.
func _controls() -> void:
	if not Ctl.bind.is_empty():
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
	var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if sel < na:
		if d != 0 and pcol != clampi(pcol + d, 0, 1):
			pcol = clampi(pcol + d, 0, 1)
			Sfx.play("ui_move")
		if _clicked and _hover == str(sel):
			pcol = 1 if _mouse.x > hud.W * 0.36 else 0
		if _ok():
			Ctl.bind = {"act": Ctl.ACTIONS[sel], "pad": pcol == 1}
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
				"v": v = 0.0 if float(v) + d * 0.1 > 1.05 else clampf(float(v) + d * 0.1, 0.0, 1.0)
				"m": v = 0.3 if float(v) + d * 0.1 > 2.05 else clampf(float(v) + d * 0.1, 0.3, 2.0)
				"z": v = 0.05 if float(v) + d * 0.03 > 0.42 else clampf(float(v) + d * 0.03, 0.05, 0.41)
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


func _pads(h: Hud) -> void:
	_side(h, 1000)
	var nm := Ctl.pad_name()
	_head(h, "Controles", nm if nm != "" else "Nenhum controle ligado")
	var na := Ctl.ACTIONS.size()
	var cx := [470.0, 700.0]
	h.text(Vector2(cx[0], 150), "Teclado", 22, Hud.TEAL, "texto_forte")
	h.text(Vector2(cx[1], 150), "Controle", 22, Hud.TEAL, "texto_forte")
	for i in na:
		var act: String = Ctl.ACTIONS[i]
		var r := Rect2(70, 170 + i * 46, 760, 42)
		h.clickables.append([r, str(i)])
		h.slab(r, Color(Hud.CORAL, 0.85) if i == sel else Color(1, 1, 1, 0.07), 12)
		h.text(r.position + Vector2(28, 21), ACT_NAMES[act], 24, Hud.WHITE, "texto_forte", -1)
		for c in 2:
			var p := Vector2(cx[c], r.position.y + 21)
			if i == sel and c == pcol:
				h.frame(Rect2(p.x - 88, p.y - 19, 176, 38), Hud.WHITE, 2, 10)
			if Ctl.bind.get("act", "") == act and c == pcol:
				h.text(p, "aperte...", 22, Hud.GOLD, "texto_forte")
				continue
			var g := {"k": "tecla", "t": Ctl.key_name(Ctl.keys[act][0])} if c == 0 else Ctl.pad_glyph(int(Ctl.pads[act]))
			h.glyph(p - Vector2(h.glyph_w(g, 30) * 0.5, 0), g, 30)
	for i in PAD_OPTS.size():
		var o: Array = PAD_OPTS[i]
		var k := na + i
		var r := Rect2(70, 180 + k * 46, 760, 42)
		h.clickables.append([r, str(k)])
		h.slab(r, Color(Hud.CORAL, 0.85) if k == sel else Color(1, 1, 1, 0.07), 12)
		h.text(r.position + Vector2(28, 21), o[0], 24, Hud.WHITE, "texto_forte", -1)
		var v: Variant = Save.opt(o[1])
		var s := ""
		match str(o[2]):
			"b": s = "Sim" if v else "Não"
			"i": s = ["Automático", "Xbox", "PlayStation", "Nintendo"][int(v)]
			"v": s = "%d%%" % int(round(float(v) * 100)) if float(v) > 0.0 else "Desligada"
			_: s = "%d%%" % int(round(float(v) * 100))
		h.text(Vector2(r.end.x - 34, r.position.y + 21), s, 25, Hud.GOLD if k != sel else Hud.WHITE, "numero", 1)
	var e := na + PAD_OPTS.size()
	_button(h, Rect2(70, 188 + e * 46, 420, 54), "Restaurar padrão", "", sel == e, str(e))
	_button(h, Rect2(520, 188 + e * 46, 210, 54), "Voltar", "", sel == e + 1, str(e + 1))
	h.hint("{ok} troca o botão  ·  {left}{right} muda  ·  {back} volta" if Ctl.bind.is_empty() else ("Aperte o botão novo no controle" if pcol == 1 else "Aperte a tecla nova. Esc cancela"), -1, 24)


func _card(h: Hud, solid: float) -> void:
	if solid > 0.5:
		h.draw_rect(Rect2(0, 0, h.W, h.H), Hud.NAVY)
		for i in 5:
			h.draw_colored_polygon(PackedVector2Array([Vector2(h.W * 0.62 + i * 90, 0), Vector2(h.W * 0.62 + i * 90 + 60, 0), Vector2(h.W * 0.62 + i * 90 - 160, h.H), Vector2(h.W * 0.62 + i * 90 - 220, h.H)]), Color([Hud.CORAL, Hud.GOLD, Hud.TEAL, Hud.VIOLET, Hud.CORAL][i], 0.9))
	var x := 70.0
	var y := h.H * 0.5 - 230.0
	h.slab(Rect2(x, y, 640, 104), Color(Hud.CORAL, 0.97), 22)
	h.text(Vector2(x + 44, y + 40), str(ev["prova"]).to_upper(), 52, Hud.WHITE, "destaque", -1, 0, 560)
	h.text(Vector2(x + 44, y + 80), "%s · %s" % [ev["esporte"], SEX[ev["sexo"]]], 24, Hud.WHITE, "texto_forte", -1)
	h.rect(Rect2(x, y + 108, 618, 330), Color(Hud.NAVY, 0.9), 0)
	_help_box(h, Vector2(x + 34, y + 126), ev["ajuda"], 556, 300)
	if not people.is_empty():
		# a ficha de quem está em destaque: o seu atleta e, com esquerda e direita, cada adversário
		var i := clampi(sport.destaque if sport != null and solid < 0.5 else 0, 0, people.size() - 1)
		var q: Dictionary = people[i]
		var tag := "" if not ev.get("time", false) else (" · capitã" if str(q.get("sexo", "m")) == "f" else " · capitão")
		var pw := 480.0
		var ph := h.profile(q, h.W - pw - 60, y, pw, tag)
		if people.size() > 1 and solid < 0.5:
			h.text(Vector2(h.W - pw * 0.5 - 60 - 11, y + ph + 26), "%d de %d  ·  %s" % [i + 1, people.size(), "você" if q.get("eu", false) else "adversário"], 20, Hud.WHITE, "texto_forte", 0, 6)
	if solid > 0.5:
		_load_k = maxf(_load_k + (Mount.progress - _load_k) * 0.12, 0.0) if Mount.progress > 0.0 else 0.0
		h.text(Vector2(h.W - 80, h.H - 78), "Preparando os atletas" if Mount.progress < 0.5 else "Montando a arena", 28, Hud.WHITE, "texto_forte", 1, 6)
		h.draw_rect(Rect2(h.W - 500, h.H - 50, 420, 6), Color(1, 1, 1, 0.25))
		h.draw_rect(Rect2(h.W - 500, h.H - 50, 420 * _load_k, 6), Hud.WHITE)
	elif sport.pt > 0.4:
		h.hint("{ok} começar   {left} {right} ver os atletas" if people.size() > 1 else "{ok} começar", -1, 34)


func _pause(h: Hud) -> void:
	_shade(h, 0.6)
	_mouse_scan()
	var x := h.W * 0.5 - 220
	h.text(Vector2(h.W * 0.5, h.H * 0.5 - 200), "PAUSA", 80, Hud.WHITE, "destaque")
	for i in 3:
		_button(h, Rect2(x, h.H * 0.5 - 120 + i * 84, 440, 70), ["Continuar", "Recomeçar", "Sair da prova"][i], "", i == psel, str(i))


func _result(h: Hud) -> void:
	_shade(h, 0.55)
	var w := 860.0
	var x := h.W * 0.5 - w * 0.5
	h.slab(Rect2(x, 70, w, 84), Hud.CORAL, 20)
	h.text(Vector2(x + 44, 98), str(ev["prova"]).to_upper(), 44, Hud.WHITE, "destaque", -1, 0, w - 90)
	h.text(Vector2(x + 44, 134), "Resultado final · " + str(ev["esporte"]), 22, Hud.WHITE, "texto_forte", -1)
	var n := mini(results.size(), int((h.H - 270) / 60.0))
	for i in n:
		var u := Hud.ease_out(clampf(t * 3.0 - (n - i) * 0.22, 0, 1))
		if u <= 0.0:
			continue
		var r: Dictionary = results[i]
		var p: Dictionary = r["p"]
		var y := 162.0 + i * 60
		h.slab(Rect2(x + (1 - u) * 90, y, w - (1 - u) * 90, 54), Color(Hud.NAVY2 if p["eu"] else Hud.NAVY, 0.95 * u), 14)
		if i < 3:
			h.medal(Vector2(x + 46, y + 27), i, 19)
		else:
			h.text(Vector2(x + 46, y + 27), str(i + 1), 28, Hud.WHITE, "numero")
		h.flag(p["pais"], Rect2(x + 84, y + 12, 40, 30))
		h.text(Vector2(x + 142, y + 27), p["time"] if p.has("time") else Person.full(p), 28, Hud.GOLD if p["eu"] else Hud.WHITE, "texto_forte", -1, 0, 440)
		h.text(Vector2(x + w - 44, y + 27), r["txt"], 32, Hud.WHITE, "numero", 1)
	if flash_rec:
		h.text(Vector2(h.W * 0.5, h.H - 105), "SEU NOVO RECORDE PESSOAL", 36, Color(Hud.GOLD, 0.6 + 0.4 * sin(t * 6)), "destaque", 0, 8)
	h.hint("{ok} continua", -1, 28)


func _podium(h: Hud) -> void:
	for i in mini(3, results.size()):
		var p: Dictionary = results[[1, 0, 2][i]]["p"] if results.size() > 2 else results[i]["p"]
		var k: int = [1, 0, 2][i]
		var w := 380.0
		var x := h.W * 0.5 + (i - 1) * (w + 16) - w * 0.5
		var y := h.H - 160.0
		h.slab(Rect2(x, y, w, 66), Color(Hud.NAVY, 0.92), 14)
		h.medal(Vector2(x + 40, y + 33), k, 19)
		h.flag(p["pais"], Rect2(x + 72, y + 18, 40, 30))
		h.text(Vector2(x + 126, y + 33), p["time"] if p.has("time") else Person.full(p), 25, Hud.GOLD if p["eu"] else Hud.WHITE, "texto_forte", -1, 0, w - 150)
	h.slab(Rect2(h.W * 0.5 - 330, 50, 660, 64), Color(Hud.CORAL, 0.95), 16)
	h.text(Vector2(h.W * 0.5, 82), str(ev["prova"]).to_upper(), 40, Hud.WHITE, "destaque", 0, 0, 600)
	if t > 2.0:
		h.hint("{ok} continua", -1, 24)
