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
const Dance = preload("res://scripts/reality/view/dance.gd")
var _music := ""
var _act := -1
var _light_t := 0.0
var _hour := -1.0
var _walk_room := ""
const Pack = preload("res://scripts/reality/pack.gd")
var offline := preload("res://scripts/reality/talk/offline.gd").new()
var refiner := preload("res://scripts/reality/talk/llm.gd").new()
var _requested := {}
var _generation := 0
var replay: Control
var cinema := true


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
	add_child(refiner)
	add_child(offline)
	offline.changed.connect(func(message: String) -> void:
		refiner.configure(offline.online, offline.endpoint + "/v1/chat/completions" if offline.online else "", "vigiados")
		refiner.token = offline.token
		if hud != null: hud.notice(message))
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
		audio.set_profile(o.get("mix", "tv"))
		audio.tts = bool(o.get("tts", false))


func open_menu() -> void:
	close_season()
	house.finishes.select(Pack.default_style())
	house.set_palette(0)
	house.set_cutaway(false)
	house.set_daylight(17.2)
	house.set_housekeeping(null)
	cam.house = null
	menu = load(MENU).new()
	menu.theme = Kit.theme()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	if menu.has_method("setup"):
		menu.setup({"portrait": portrait, "audio": audio, "house": house})
	menu.start.connect(_premiere)
	menu.load_save.connect(load_season)
	menu.quit.connect(func() -> void: close_app())
	audio.music("tensao_leve" if audio.has_sound("tensao_leve") else "emocao", 2.0)


func close_season() -> void:
	offline.stop()
	refiner.configure(false)
	refiner.cache.clear()
	_generation += 1
	_requested.clear()
	stage = null
	reactions = null
	cam.stage = null
	audio.stop_voices()
	speed = 1
	hold = false
	skip_to = -1.0
	skip_kind = ""
	_was.clear()
	audio.field.listen(Vector3.INF, null)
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


func _premiere(cfg: Dictionary) -> void:
	begin(cfg)
	feature("entrada", maxi(0, s.player))


func feature(kind: String, hero: int, other := -1, done := Callable()) -> bool:
	if not cinema or s == null or replay != null or hero < 0 or hero >= s.cast.size(): return false
	replay = preload("res://scripts/reality/ui/feature.gd").new()
	ui.add_child(replay)
	replay.play(self, kind, hero, other, done)
	return true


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
	_generation += 1
	var version := _generation
	var options: Dictionary = preload("res://scripts/reality/ui/options.gd").load_options()
	cinema = options.cinema
	var opt: Dictionary = options.ia
	house.finishes.select(str(s.cfg.get("decor", Pack.default_style())))
	refiner.configure(opt.ligada and not opt.inclusa, opt.url, opt.modelo)
	if menu != null:
		menu.queue_free()
		menu = null
	if s.talk.has_method("set_cast"):
		s.talk.set_cast(s.cast)
	s.talk.programa = programa
	house.set_palette(int(s.flags.get("cenario", 0)))
	stage = Stage.new()
	stage.setup(s)
	for p: RefCounted in s.cast:
		var a := Avatar.new()
		add_child(a)
		a.set_personality(p.traits)
		a.wardrobe_start(p.habits.get("visual", {}), p.look_rev)
		a.setup(p.looks, hash(p.nome), p.outfit)
		avatars[p.id] = a
		portrait.request(p.looks, hash(p.nome), Vector2i(256, 256), func(t: Texture2D) -> void:
			if version != _generation: return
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
	cam.set_mode(TvCamera.Mode.TERCEIRA if s.confined() else TvCamera.Mode.DIRETOR)
	hud = load(HUD).new()
	hud.theme = Kit.theme()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(hud)
	hud.setup(self)
	if opt.ligada and opt.inclusa and not offline.launch():
		hud.notice("Modelo ausente ou incompatível. Diálogos do jogo ativos.", Kit.GOLD)
	s.happened.connect(hud.on_event)
	s.ceremony.connect(hud.on_ceremony)
	s.prompted.connect(hud.on_prompt)
	s.day_done.connect(hud.on_day)
	s.acts.refused.connect(func(why: String) -> void: hud.notice(why, Kit.GOLD))
	s.happened.connect(_on_event)
	s.ceremony.connect(_on_ceremony)
	said.clear()
	_party_view()
	if s.party == "": audio.music("", 1.5)
	if not s.prompt.is_empty():
		hud.on_prompt(s.prompt)
	elif s.finished:
		hud.panels.show_panel.call_deferred("retrospectiva")


func skip(kind: String) -> void:
	if s == null or s.finished or hold or replay != null:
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
					skip_to = a["abs"] + 1440.0 if marathon() else a["abs"] - 1.0
					break
	if hud != null:
		hud.on_skip(true)


func marathon() -> bool:
	return skip_kind == "final" and not s.confined()


func stop_skip() -> void:
	skip_to = -1.0
	skip_kind = ""
	if hud != null:
		hud.on_skip(false)


func play_clip(event: Dictionary, rest: Array = []) -> void:
	if replay != null or s == null or s.confined() or hud.cer.visible or skip_to > 0.0: return
	replay = preload("res://scripts/reality/ui/replay.gd").new()
	ui.add_child(replay)
	replay.play(self, event, rest)


func _process(dt: float) -> void:
	if replay != null or (hud != null and hud.panels != null and hud.panels.open_id == "menu"): return
	if s == null:
		if menu != null:
			_menu_cam()
		return
	var advancing := skip_to > 0.0
	s.cruise = advancing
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
	if replay != null: return
	audio.field.listen(cam.cam.global_position, house.layout)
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
		if p.status == "secreto":
			var room: Dictionary = s.space.by_tag["dormir_secreto"][p.id % s.space.by_tag["dormir_secreto"].size()]
			a.tick({"pos": room["pos"], "yaw": room["yaw"], "pose": "sentado", "seat": 0.46, "emotion": p.emotion(),
				"visible": not s.confined() or s.player == p.id, "warp": a.position.distance_to(room["pos"]) > 1.0}, dt, dt)
			if p.id == s.player and cam.mode == TvCamera.Mode.PRIMEIRA: a.visible = false
			continue
		if not p.in_house():
			if a.visible:
				a.tick({"visible": false}, 0.0, dt)
				a.visible = false
			continue
		# no quadro em que o avanço termina o relógio ainda pulou: sem isto a casa inteira sai correndo atrás do atraso
		var warp: bool = skip_to > 0.0 or speed == 4 or advancing or s.now - before > 1.5
		var st: Dictionary = stage.state(p, avatars, warp)
		st["warp"] = warp
		if live > 0.0 and st["visible"]:
			reactions.mood(p, st)
			var eye: Vector3 = reactions.gaze(p, live)
			if p.act.has("dupla") and st.look_at.is_finite():
				eye = st.look_at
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
		if not (p.id == s.player and _ctl(p)) and st.moving and not st.warp and not st.get("swim", false) and p.trip.has("para") and (st.pos as Vector3).distance_to(p.trip.para) > 0.56:
			st.pos = Locomotion.pass_by(s.space.layout, st.pos, st.yaw, _nearby(p.id, st.pos))
		a.sync_wardrobe(p, st, dt, self)
		if (st["pos"] as Vector3).z > house.OUT_Z:
			st["sunlight"] = house.sunlight()
			st["rain"] = _wx["chuva"]
		if st["talking"] and audio.is_speaking(p.id):
			st["mouth"] = audio.mouth_level(p.id)
		if st["shower"] and st["visible"] and bath.size() < 5:
			bath.append(st["pos"])
		if _was.get(p.id, "") == "banheiro" and p.act.get("id", "") != "banheiro" and _cam_room() == "W" and live > 0.0:
			audio.play("descarga")
		_was[p.id] = p.act.get("id", "")
		a.selected = p.id == cam.subject or p.id == s.player
		a.tick(st, minf(dt, 0.1) * clampf(SPEEDS[speed], 0.0, 1.6) if not hold and skip_to < 0.0 else dt * 0.6, dt)
		if a.anim != null and p.slot >= 0 and p.trip.is_empty():
			house.drive(p.slot, a.anim, st.pose)
		if p.id == s.player and cam.mode == TvCamera.Mode.PRIMEIRA: a.visible = false
		audio.field.follow(audio, p.id, a.position, p.act.get("id", ""), st.moving, live > 0.0 and st.visible and not st.warp)
		if audio.is_speaking(p.id): audio.move_voice(p.id, a.head_pos())
		if st.pose in ["nadar", "boiar"] and st.visible and swim.size() < 8:
			swim.append(Vector4(a.position.x, a.position.z, 0.75 if st.pose == "nadar" else 0.24, p.id * 1.7))
			var impact: Vector3 = a.stroke_impact()
			if impact.is_finite() and not st.warp: house.splash(impact)
		people.append(st["pos"])
	house.set_people(people)
	house.set_swimmers(swim, dt)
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
		house.set_housekeeping(s)
		audio.rain = float(_wx["chuva"])
		var h: float = s.minute() / 60.0
		if absf(h - _hour) > 0.04:
			_hour = h
			house.set_daylight(h)
		if (s.party != "") != (_music != "") or (s.party != "" and _act != s.party_def.get("ato", 0)):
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
	_act = s.party_def.get("ato", 0) if s.party != "" else -1
	house.set_party(s.party_def if s.party != "" else {}, s.party != "")
	_music = str(s.party_def.get("musica", "pop")) if s.party != "" else ""
	audio.music(_music, 2.5)
	Dance.bpm = float(s.party_def.get("bpm", 112.0)) if s.party != "" else 112.0
	for i: int in avatars:
		var p: RefCounted = s.cast[i]
		avatars[i].dance_style = Dance.pick(hash(p.nome), p.t("extroversao"), _music)
	if s.party != "" and s.party_def.has("artista") and hud != null and skip_to < 0:
		hud.notice(["Abertura", "No palco", "Última sequência"][_act] + "  ·  " + s.party_def.artista, Kit.GOLD)


func _voices() -> void:
	if speed > 2 or skip_to > 0.0 or hold or speed == 0:
		return
	var eye: Vector3 = cam.cam.global_position
	for k: int in s.convs:
		var c: Dictionary = s.convs[k]
		if s.social.reserved(c.inter) and s.player not in c.who: continue
		if s.confined() and not s.can_hear(s.cast[s.player], c):
			continue
		if refiner.enabled and not s.social.reserved(c.inter) and speed == 1 and avatars[c["a"]].head_pos().distance_to(eye) < 9.0:
			_refine(c)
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


func _refine(c: Dictionary) -> void:
	var key: int = c["id"]
	if _requested.has(key) or refiner.busy >= (1 if offline.online else refiner.MAX_BUSY): return
	if _requested.size() > 300: _requested.clear()
	_requested[key] = true
	var version := _generation
	var before := ""
	for line: Dictionary in c["lines"]:
		if line["id"] == s.player or line["t"] < s.now + (4.0 if offline.online else 0.8) or line["mv"] == "escuta":
			before = line["txt"]
			continue
		var person: RefCounted = s.cast[line["id"]]
		var context := {"a": person, "topic": c["topic"], "tone": c["tone"], "emotion": person.emotion()}
		if before != "": context["before"] = before
		var other: int = c["a"] if person.id != c["a"] else c["b"]
		var link: PackedFloat32Array = person.rel[other]
		context["stance"] = "em guarda" if link[7] > 0.25 or link[1] < -0.15 else ("à vontade" if link[1] > 0.3 else "conhecendo a pessoa")
		context["listener"] = s.cast[other].apelido
		refiner.refine(line["mv"], context, line["txt"], func(result: String) -> void:
			if version == _generation and s != null and s.convs.has(key) and s.now < line["t"]:
				line["txt"] = result)
		break


func _on_event(e: Dictionary) -> void:
	if s.confined() and not s.player in e["quem"] and (e["privado"] or e["sala"] != s.cast[s.player].room): return
	if e.tipo == "mutirao" and skip_to < 0.0 and speed in [1, 2] and e.quem.size() > 0:
		audio.play("aplauso", avatars[e.quem[0]].head_pos(), -6.0)
	if skip_kind == "evento" and skip_to > 0.0 and s.audience.airtime(e) > 0.72 and e["tipo"] not in ["festa", "chegada"]:
		stop_skip()
		speed = 1
		if e["quem"].size() > 0 and s.cast[e["quem"][0]].in_house():
			cam.subject = e["quem"][0]


func _on_ceremony(kind: String, _steps: Array) -> void:
	if s.player >= 0 and not s.confined() and cam.mode in [TvCamera.Mode.TERCEIRA, TvCamera.Mode.PRIMEIRA]:
		cam.set_mode(TvCamera.Mode.DIRETOR)
		hud.camera_controls()
	if kind == "final":
		Archive.store(self)
		save("auto")
	elif marathon():
		return
	if skip_to > 0.0 and kind in ["lider", "imunidade", "paredao", "eliminacao", "final", "volta", "desistencia", "expulsao"]:
		stop_skip()


const Locomotion = preload("res://scripts/reality/view/locomotion.gd")


# ------------------------------------------------------------------ participante no controle

var _pl_speed := 0.0
var _pl_velocity := Vector3.ZERO


func _nearby(exclude: int, at: Vector3) -> PackedVector3Array:
	var nearby := PackedVector3Array()
	for id: int in s.inside:
		if id == exclude: continue
		var a: Node3D = avatars.get(id)
		if a == null or not a.visible or absf(at.y - a.position.y) > 0.48: continue
		if at.distance_squared_to(a.position) < 2.89: nearby.append(a.position)
	return nearby


func _ctl(p: RefCounted) -> bool:
	return not p.auto and p.conv < 0 and not p.busy and p.act.is_empty() and p.trip.is_empty()


var _leaving := 0.0                  # há quanto tempo a pessoa está pedindo para sair da conversa andando


func _player_move(dt: float) -> void:
	if not s.confined() or hold or skip_to > 0.0 or hud.panels.open_id != "":
		_pl_velocity = Vector3.ZERO
		_pl_speed = 0.0
		return
	var p: RefCounted = s.cast[s.player]
	if not p.in_house() or p.auto or p.busy or hud.typing() or cam.mode not in [TvCamera.Mode.TERCEIRA, TvCamera.Mode.PRIMEIRA]:
		_pl_velocity = Vector3.ZERO
		_pl_speed = 0.0
		return
	var m := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): m.y -= 1
	if Input.is_key_pressed(KEY_S): m.y += 1
	if Input.is_key_pressed(KEY_A): m.x -= 1
	if Input.is_key_pressed(KEY_D): m.x += 1
	if speed == 0 or (m == Vector2.ZERO and not _ctl(p)):
		_pl_velocity = Vector3.ZERO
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
	var desired := dir * (3.2 if Input.is_key_pressed(KEY_SHIFT) else 1.75)
	var time := clampf(dt, 0.001, 0.18)
	var grip := 1.0 - (0.23 * float(_wx.get("chuva", 0.0)) if from.z > house.OUT_Z else 0.0)
	var accel := 17.0 if desired.dot(_pl_velocity) <= 0.0 else 11.0
	_pl_velocity = _pl_velocity.move_toward(desired, accel * grip * time)
	if _pl_velocity.is_zero_approx():
		_pl_speed = 0.0
		return
	var to := Locomotion.slide(lay, from, _pl_velocity * time, _nearby(p.id, from))
	_pl_velocity = (to - from) / time
	_pl_speed = _pl_velocity.length()
	if _pl_speed > 0.001:
		s.player_go(to, lay.room_at(to), atan2(_pl_velocity.x, _pl_velocity.z))


func _menu_cam() -> void:
	var t := Time.get_ticks_msec() * 0.000105
	cam.cam.position = Vector3(18.7 + sin(t) * 1.55, 2.32 + 0.23 * cos(t), 33.45)
	cam.cam.look_at(Vector3(22.7, 1.27, 23.0))
	cam.cam.fov = 53.0


func save(name_: String) -> bool:
	return Archive.save(self, name_)
