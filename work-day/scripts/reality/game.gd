extends Node3D
## VIGIADOS: cola do jogo. Liga simulação, casa em 3D, corpos, câmeras, som e interface.

const Season = preload("res://scripts/reality/sim/season.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const Stage = preload("res://scripts/reality/stage.gd")
const House = preload("res://scripts/reality/view/house.gd")
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Portrait = preload("res://scripts/reality/view/portrait.gd")
const TvCamera = preload("res://scripts/reality/view/tv_camera.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
const Audio = preload("res://scripts/reality/audio/audio.gd")
const Plan = preload("res://scripts/reality/sim/plan.gd")
const Kit = preload("res://scripts/reality/ui/kit.gd")
const Archive = preload("res://scripts/reality/archive.gd")
const Reactions = preload("res://scripts/reality/reactions.gd")
const Leave = preload("res://scripts/reality/leave.gd")
const Marks = preload("res://scripts/reality/view/house_marks.gd")
const SPEEDS := [0.0, 1.0, 3.0, 8.0, 40.0]
const MIN_PER_SEC := 1.0 / 1.5
const HUD := "res://scripts/reality/ui/hud.gd"
const MENU := "res://scripts/reality/ui/menu.gd"

var _closing := false
var s: RefCounted                    # temporada
var house: Node3D
var cam: Node3D
var stage: RefCounted
var reactions: RefCounted
var avatars: Dictionary = {}
var portrait: Node
var audio: Node
var marks: Node3D                    # o que ficou pelo chão
var hud: Control
var menu: Control
var ui: CanvasLayer
var lens: ColorRect
var _was: Dictionary = {}
var _wx := {"tipo": "sol", "chuva": 0.0, "nuvem": 0.0, "nevoa": 0.0}
var mode := "espectador"
var speed := 1
var hold := false                    # interface pediu pausa (escolha, cerimônia, minigame)
var skip_budget := 14000             # microssegundos de simulação por quadro no avanço do tempo
var skip_to := -1.0                  # avanço rápido até este instante
var skip_kind := ""
var faces: Dictionary = {}           # id -> textura do retrato
var said: Dictionary = {}            # falas já ouvidas
var programa := "VIGIADOS"
var _music := ""
var _light_t := 0.0
var _hour := -1.0
var _walk_room := ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_app()


## Sair do programa, pelo menu ou pelo X da janela. O som que ainda estava sendo feito é largado.
func close_app() -> void:
	if _closing:
		return
	_closing = true
	if s != null and not s.finished and hud != null:
		save("auto")             # quem fecha no X continua de onde parou
	audio._stop.v = true
	Leave.close(get_tree())


func _ready() -> void:
	get_tree().auto_accept_quit = false
	DirAccess.make_dir_recursive_absolute("user://vigiados")
	audio = Audio.new()
	add_child(audio)
	portrait = Portrait.new()
	add_child(portrait)
	house = House.new()
	house.thunder.connect(func(d: float) -> void:
		await get_tree().create_timer(d).timeout
		audio.play("trovao"))
	add_child(house)
	house.build(Plan.load_layout())
	GraphicsQuality.apply(get_viewport(), house)
	marks = Marks.new()
	add_child(marks)
	cam = TvCamera.new()
	add_child(cam)
	Avatar.view_cam = cam.cam
	Avatar.plan = house.layout
	_lens()
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	_options()


func _lens() -> void:
	## Acabamento de câmera por baixo da interface.
	var cl := CanvasLayer.new()
	cl.layer = 1
	cl.name = "Lente"
	add_child(cl)
	lens = ColorRect.new()
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_lente.gdshader")
	lens.material = m
	cl.add_child(lens)


func _tune_lens() -> void:
	var k := float(GraphicsQuality.current().get("nitidez", 0.0))
	lens.visible = k > 0.0
	(lens.material as ShaderMaterial).set_shader_parameter("nitidez", k)


func _options() -> void:
	var p := "res://scripts/reality/ui/options.gd"
	if ResourceLoader.exists(p):
		var o: Dictionary = load(p).load_options()
		for b: String in o.get("volumes", {}):
			audio.set_volume(b, float(o["volumes"][b]))
		audio.tts = bool(o.get("tts", false))


func open_menu() -> void:
	close_season()
	house.set_daylight(20.6)
	cam.house = null
	menu = load(MENU).new()
	menu.theme = Kit.theme()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	if menu.has_method("setup"):
		menu.setup({"portrait": portrait, "audio": audio})
	menu.start.connect(func(cfg: Dictionary) -> void:
		begin(cfg)
		hud.cer.entrance())
	menu.load_save.connect(load_season)
	menu.quit.connect(func() -> void: close_app())
	audio.music("tensao_leve" if audio.has_sound("tensao_leve") else "emocao", 2.0)


func close_season() -> void:
	for a: Node in avatars.values():
		a.queue_free()
	avatars.clear()
	faces.clear()
	marks.clear()
	house.set_dark({}, false)
	if hud != null:
		hud.queue_free()
		hud = null
	s = null
	cam.s = null


func begin(cfg: Dictionary) -> void:
	mode = cfg.get("modo", "espectador")
	programa = cfg.get("programa", "VIGIADOS")
	s = Season.new()
	s.talk = Talk.new()
	s.text_on = true
	var r: Dictionary = cfg.get("regras", {}).duplicate()
	r["modo"] = mode
	r["programa"] = programa
	if not cfg.get("elenco", []).is_empty():
		r["participantes"] = cfg["elenco"].size()
	s.create(r, int(cfg.get("seed", randi() % 999999)), cfg.get("elenco", []), int(cfg.get("jogador", -1)))
	_enter()


func load_season(path: String) -> void:
	s = Season.new()
	s.talk = Talk.new()
	if not s.load_file(path):
		s = null
		return
	s.text_on = true
	mode = s.cfg.get("modo", "espectador")
	programa = s.cfg.get("programa", "VIGIADOS")
	_enter()


func _enter() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	if s.talk.has_method("set_cast"):
		s.talk.set_cast(s.cast)
	s.talk.programa = programa
	stage = Stage.new()
	stage.setup(s)
	for p: RefCounted in s.cast:
		var a := Avatar.new()
		add_child(a)
		a.setup(p.looks, hash(p.nome))
		avatars[p.id] = a
		portrait.request(p.looks, hash(p.nome), Vector2i(256, 256), func(t: Texture2D) -> void:
			faces[p.id] = t
			house.set_face(p.id, p.apelido, t)
			if hud != null:
				hud.face_ready(p.id))
	s.rich = true
	reactions = Reactions.new()
	reactions.setup(s, stage, avatars, audio)
	s.happened.connect(reactions.on_event)
	s.acts.acted.connect(reactions.on_act)
	s.acts.spoke.connect(reactions.on_spoke)
	s.acts.acted.connect(_on_act)
	s.acts.acted.connect(cam.act)
	s.happened.connect(cam.on_event)
	cam.setup(s, stage, house, avatars)
	cam.set_mode(TvCamera.Mode.TERCEIRA if s.player >= 0 else TvCamera.Mode.DIRETOR)
	hud = load(HUD).new()
	hud.theme = Kit.theme()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(hud)
	hud.setup(self)
	s.happened.connect(hud.on_event)
	s.ceremony.connect(hud.on_ceremony)
	s.prompted.connect(hud.on_prompt)
	s.day_done.connect(hud.on_day)
	s.acts.refused.connect(func(why: String) -> void: hud.notice(why, Kit.GOLD))
	s.happened.connect(_on_event)
	s.ceremony.connect(_on_ceremony)
	said.clear()
	_party_view()
	audio.music("", 1.5)
	if not s.prompt.is_empty():
		hud.on_prompt(s.prompt)


func skip(kind: String) -> void:
	## Avança até algo: "evento", "prova", "festa", "votacao", "manha", "hora".
	if s == null or s.finished:
		return
	skip_kind = kind
	match kind:
		"hora": skip_to = s.now + 60.0
		"manha": skip_to = (floorf((s.now - 480.0) / 1440.0) + 1.0) * 1440.0 + 480.0
		"evento": skip_to = s.now + 2880.0
		_:
			var want: Array = {"prova": ["lider", "imunidade"], "festa": ["festa"], "votacao": ["paredao"], "eliminacao": ["eliminacao"], "final": ["final"]}.get(kind, [])
			skip_to = s.now + 1440.0
			for a: Dictionary in s.agenda:
				if a["etapa"] in want:
					skip_to = a["abs"] - 1.0
					break
	if hud != null:
		hud.on_skip(true)


func stop_skip() -> void:
	skip_to = -1.0
	skip_kind = ""
	if hud != null:
		hud.on_skip(false)


func _process(dt: float) -> void:
	if s == null:
		if menu != null:
			_menu_cam()
		return
	var g := 0.0
	var before: float = s.now
	if not s.finished and s.prompt.is_empty() and not hold:
		if skip_to > 0.0:
			# avanço: gasta até 14 ms por quadro, sem travar a tela
			var t0 := Time.get_ticks_usec()
			while Time.get_ticks_usec() - t0 < skip_budget and skip_to > 0.0 and s.prompt.is_empty() and not hold and not s.finished:
				s.run_until(minf(skip_to, s.now + 10.0))
				if s.now >= skip_to - 0.01:
					stop_skip()
			if not s.prompt.is_empty() or hold or s.finished:
				stop_skip()
		else:
			g = minf(dt, 0.1) * SPEEDS[speed] * MIN_PER_SEC
			if g > 0.0:
				s.run_until(s.now + g)
	if s == null:
		return      # a temporada foi fechada durante o avanço
	_player_move(dt)
	var live: float = dt if not hold and skip_to < 0.0 and speed > 0 and speed < 4 else 0.0
	s.cruise = skip_to > 0.0
	reactions.tick(live)
	_private_night()
	var people := PackedVector3Array()
	var swim: Array = []
	var bath: Array = []
	for p: RefCounted in s.cast:
		var a: Node3D = avatars[p.id]
		if not p.in_house():
			if a.visible:
				a.tick({"visible": false}, 0.0, dt)
				a.visible = false
			continue
		# no quadro em que o avanço termina o relógio ainda pulou: sem isto a casa inteira sai correndo atrás do atraso
		var warp: bool = skip_to > 0.0 or speed == 4 or s.now - before > 1.5
		var st: Dictionary = stage.state(p, avatars, warp)
		st["warp"] = warp
		if live > 0.0 and st["visible"]:
			reactions.mood(p, st)
			var eye: Vector3 = reactions.gaze(p, live)
			if eye.is_finite() and not (p.id == s.player and _ctl(p)):
				st["look_at"] = eye
			elif p.conv < 0:
				st["look_at"] = Vector3.INF
		if st.get("to_cam", false):
			_face_camera(p, st)
		if p.id == s.player and _ctl(p):
			st["moving"] = _pl_speed > 0.1
			if st["moving"]:
				st["pose"] = "nadar" if st.get("swim", false) else "andar"
				st["pace"] = _pl_speed
			if p.conv < 0 and not (st["look_at"] as Vector3).is_finite() and cam.mode == 5:
				# o corpo acompanha para onde você aponta a câmera
				var f: Vector3 = -cam.cam.global_transform.basis.z
				if f.dot(Vector3(sin(a._yaw), 0, cos(a._yaw))) > 0.05:
					st["look_at"] = a.head_pos() + f * 4.0
		if st["moving"] and st["visible"]:
			st["door"] = house.door_hand(a.position, Vector3(sin(a._yaw), 0, cos(a._yaw)))
		if a.outfit_id != p.outfit and not (p.outfit == "banho" and p.act.get("id", "") != "nadar" and p.act.get("id", "") != "sol" and p.act.get("id", "") != "piscina_borda" and a.outfit_id != ""):
			a.set_outfit(p.outfit)
		if p.look_rev != int(a.get_meta("rev", 0)) and (p.act.get("id", "") in ["dormir", "banho"] or skip_to > 0.0):
			a.set_meta("rev", p.look_rev)       # o corpo novo entra quando ninguém está olhando
			a.set_looks(p.looks)
		if (st["pos"] as Vector3).z > house.OUT_Z:
			st["rain"] = _wx["chuva"]
		if st["talking"] and audio.is_speaking(p.id):
			st["mouth"] = audio.mouth_level(p.id)
		if st["pose"] in ["nadar", "boiar"] and st["visible"] and swim.size() < 8:
			swim.append(Vector4(st["pos"].x, st["pos"].z, 1.0 if st["pose"] == "nadar" else 0.3, p.id * 1.7))
		if st["shower"] and st["visible"] and bath.size() < 5:
			bath.append(st["pos"])
		if _was.get(p.id, "") == "banheiro" and p.act.get("id", "") != "banheiro" and _cam_room() == "W" and live > 0.0:
			audio.play("descarga")
		_was[p.id] = p.act.get("id", "")
		a.selected = p.id == cam.subject or p.id == s.player
		a.tick(st, minf(dt, 0.1) * clampf(SPEEDS[speed], 0.0, 1.6) if not hold and skip_to < 0.0 else dt * 0.6, dt)
		people.append(st["pos"])
	house.set_people(people)
	house.set_swimmers(swim)
	house.set_showers(bath)
	house.set_dark(s.acts.luz, s.now < s.acts.apagao)
	marks.sync(s.acts.marcas, dt)
	marks.smoke(s.acts.fumaca, s.now)
	_voices()
	_light_t -= dt
	if _light_t <= 0.0:
		_light_t = 0.25
		_tune_lens()
		_wx = s.weather()
		house.set_weather(_wx, 0.25 * (1.0 if skip_to < 0.0 else 40.0))
		audio.rain = float(_wx["chuva"])
		var h: float = s.minute() / 60.0
		if absf(h - _hour) > 0.04:
			_hour = h
			house.set_daylight(h)
		if (s.party != "") != (_music != ""):
			_party_view()
		audio.ambience(_cam_room(), h)


func _private_night() -> void:
	## A noite do casal fica fora de quadro. Se o jogador é um dos dois, a tela escurece e a noite passa.
	if s.player < 0 or skip_to > 0.0:
		return
	var p: RefCounted = s.cast[s.player]
	if p.conv >= 0 and s.convs.has(p.conv) and stage.lights_out(s.convs[p.conv]):
		hud.blackout("Vocês apagam a luz. O resto é só de vocês.")
		skip_kind = "noite"
		skip_to = float(s.convs[p.conv]["t1"]) + 0.5


func _cam_room() -> String:
	return house.layout.room_at(cam.cam.global_position) if house.layout != null else "S"


func _party_view() -> void:
	house.set_party(s.party_def if s.party != "" else {}, s.party != "")
	_music = str(s.party_def.get("musica", "pop")) if s.party != "" else ""
	audio.music(_music, 2.5)


func _voices() -> void:
	## Toca a fala nova das conversas perto da câmera.
	if speed > 2 or skip_to > 0.0 or hold or s.party != "" and randf() < 0.0:
		return
	var eye: Vector3 = cam.cam.global_position
	for k: int in s.convs:
		var c: Dictionary = s.convs[k]
		var l: Dictionary = stage.line_now(c)
		if l.is_empty() or float(said.get(k, -1.0)) >= float(l["t"]):
			continue
		said[k] = l["t"]
		var at: Vector3 = avatars[l["id"]].head_pos()
		if at.distance_to(eye) > 11.0 or s.now - float(l["t"]) > 3.0:
			continue
		var p: RefCounted = s.cast[l["id"]]
		if l["mv"] == "riso":
			audio.react("riso", p.voz, at, p.id)
		else:
			audio.say(l["txt"], p.voz, p.emotion(), at, p.id)
	for l: Dictionary in s.acts.lines:
		# frase solta, fora de conversa
		if l.has("v"):
			continue
		l["v"] = true
		if not avatars.has(l["id"]) or s.now - float(l["t"]) > 3.0:
			continue
		var at: Vector3 = avatars[l["id"]].head_pos()
		if at.distance_to(eye) < (17.0 if l["alto"] else 11.0):
			var p: RefCounted = s.cast[l["id"]]
			audio.say(l["txt"], p.voz, p.emotion(), at, p.id)
	if said.size() > 400:
		said.clear()


var _faced: Dictionary = {}          # pessoa -> {ini, yaw}


func _face_camera(p: RefCounted, st: Dictionary) -> void:
	## Fala com o público: escolhe a câmera no começo e fica com ela, mesmo que a imagem corte.
	var o: Dictionary = _faced.get(p.id, {})
	if o.is_empty() or o["ini"] != p.act.get("ini", 0.0):
		var d: Vector3 = cam.cam.global_position - (st["pos"] as Vector3)
		o = {"ini": p.act.get("ini", 0.0), "yaw": atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 0.7 and d.length() < 14.0 else p.yaw, "at": cam.cam.global_position if d.length() < 14.0 else Vector3.INF}
		_faced[p.id] = o
	st["yaw"] = o["yaw"]
	st["look_at"] = o["at"]


func _on_act(i: Dictionary) -> void:
	## Som do que aconteceu, para quem está perto.
	if skip_to > 0.0 or speed > 2 or not avatars.has(i["quem"]):
		return
	var id: String = {"quebrar_copo": "vidro", "puxar_coro": "aplauso", "aplaudir": "aplauso", "tapa": "tapa", "tapinha": "tapinha", "cumprimento_mao": "tapinha", "bater_porta": "porta", "panela": "panela", "bater_confessionario": "bumbo", "pular_piscina": "mergulho", "jogar_piscina": "mergulho", "beijo_cam": "beijo", "beijo_mao": "beijo", "beijo_rosto": "beijo", "apagar_luz": "clique", "chutar_almofada": "bumbo"}.get(i["id"], "")
	if str(i.get("efeito", "")) != "":
		id = i["efeito"]
	if id != "" and audio.has_sound(id):
		audio.play(id, avatars[i["quem"]].head_pos())


func _on_event(e: Dictionary) -> void:
	if skip_kind == "evento" and skip_to > 0.0 and s.audience.airtime(e) > 0.72 and e["tipo"] not in ["festa", "chegada"]:
		stop_skip()
		speed = 1
		if e["quem"].size() > 0 and s.cast[e["quem"][0]].in_house():
			cam.subject = e["quem"][0]


func _on_ceremony(kind: String, _steps: Array) -> void:
	if kind == "final":
		Archive.store(self)
	if skip_to > 0.0 and kind in ["lider", "imunidade", "paredao", "eliminacao", "final", "volta", "desistencia", "expulsao"]:
		stop_skip()


# ------------------------------------------------------------------ participante no controle

var _pl_speed := 0.0


func _ctl(p: RefCounted) -> bool:
	return not p.auto and p.conv < 0 and not p.busy and p.act.is_empty() and p.trip.is_empty()


var _leaving := 0.0                  # há quanto tempo a pessoa está pedindo para sair da conversa andando


func _player_move(dt: float) -> void:
	if s.player < 0 or hold or skip_to > 0.0:
		_pl_speed = 0.0
		return
	var p: RefCounted = s.cast[s.player]
	if not p.in_house() or p.auto or p.busy or hud.typing() or cam.mode not in [TvCamera.Mode.TERCEIRA, TvCamera.Mode.PRIMEIRA]:
		_pl_speed = 0.0
		return
	var m := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): m.y -= 1
	if Input.is_key_pressed(KEY_S): m.y += 1
	if Input.is_key_pressed(KEY_A): m.x -= 1
	if Input.is_key_pressed(KEY_D): m.x += 1
	if m == Vector2.ZERO or speed == 0:
		_pl_speed = 0.0
		_leaving = 0.0
		return
	if p.conv >= 0:
		# andar no meio da conversa é dar as costas: precisa insistir um instante
		_leaving += dt
		if _leaving > 0.55 and s.convs.has(p.conv):
			s.player_walk_out()
		return
	if not p.act.is_empty() or not s.acts.fila.is_empty() or p.slot >= 0 and p.trip.is_empty():
		s.acts.drop(p)
	var lay: OfficeLayout = s.space.layout
	var me: Node3D = avatars[p.id]
	var from: Vector3 = s.pos_at(p)
	var far := Vector2(me.position.x - from.x, me.position.z - from.z).length() > 0.7
	var body := Vector3(me.position.x, from.y, me.position.z)
	if not me.settled() or far and lay.nav.is_point_solid(lay.to_cell(body)):
		_pl_speed = 0.0            # espera o corpo levantar e sair do móvel, senão ele atravessa o que estiver no meio
		return
	if far:
		from = body                # quem manda é onde a pessoa está na tela, não onde a simulação já chegou
	var b := Basis(Vector3.UP, cam.yaw)
	var dir := (b.x * m.x + b.z * m.y).normalized()
	_pl_speed = 3.2 if Input.is_key_pressed(KEY_SHIFT) else 1.75
	for tryd: Vector3 in [dir, Vector3(dir.x, 0, 0), Vector3(0, 0, dir.z)]:
		var to: Vector3 = from + tryd * _pl_speed * dt
		if tryd.length() > 0.1 and not lay.nav.is_point_solid(lay.to_cell(to + tryd * 0.12)):
			s.player_go(to, lay.room_at(to), atan2(dir.x, dir.z))
			return
	_pl_speed = 0.0


func _menu_cam() -> void:
	var t := Time.get_ticks_msec() * 0.00004
	var c := Vector3(house.layout.W * 0.5, 0, house.layout.D * 0.5)
	cam.cam.position = c + Vector3(sin(t) * 30.0, 13.0, cos(t) * 26.0)
	cam.cam.look_at(c + Vector3(0, 1.0, 0))
	cam.cam.fov = 40.0


func save(name_: String) -> bool:
	return Archive.save(self, name_)
