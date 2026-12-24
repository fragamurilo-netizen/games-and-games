extends Node
## A partida: monta a cidade, a navegação, o trânsito, os moradores, o jogador, a câmera, a
## polícia e a interface, e cuida do que é do mundo inteiro (dia e noite, postes acesos, luz das
## janelas, recorte do prédio onde o jogador entra, nomes de lugares, morrer e ser preso).

var profile := {}
var world: Node3D
var sky: SkyRig
var city: CityBuilder.Result
var costa: CostaVerde              ## o resto do estado em volta da fatia feita à mão (pode ser null)
var interiors: InteriorStreamer    ## prédios do mapa grande montados por dentro ao chegar perto
var crew: VehicleCrew              ## gente de verdade dentro de todo veículo em movimento
var state_map: StateMap
var ferry: Control
var region: RegionSim              ## moradores do mapa gerado (fora da fatia)
var region_traffic: RegionTraffic  ## carros nas ruas geradas
var life: LifeSystem               ## percepção, emoção, memória, reação e conversa dos moradores
var nav: Nav
var traffic: Traffic
var sim: SimWorld
var missions: Missions
var phone: Phone
var closet: CanvasLayer
var consequences: Node
var outings: Node
var college: Node
var family: Node
var careers: Node
var grooming: Node
var minigames: Minigames
var daily: Node
var director: Node3D
var household: Node
var dealers: Dealerships          ## concessionárias do mapa
var race: RaceDay                 ## corridas no autódromo
var npcs: NpcManager
var voices: Voices                 ## a fala dos moradores em áudio
var crime: CrimeSystem
var fx: Fx
var gore: GoreFx                 # sangue, furos de bala, cápsulas, explosões (cap. 4.3)
var player: Player
var camera: CameraRig
var hud: Hud
var horses: HorseHerds             ## cavalos nos piquetes e o cavalo do jogador
var wildlife: Wildlife             ## bichos do campo e do mato (data/animais.json)
var piers: Array = []              ## píeres de pesca da cidade
var doors: Array = []
var rng := RandomNumberGenerator.new()
var loose_vehicles: Array = []
var rides: RideSpots               ## bicicletas, skates e pranchas soltos no mundo; pistas de skate
var _lamp_pool: Array = []
var _light_t := 0.0
var _shader_focus := Vector3.INF
var _cut: Building
var _land_frames := 0              ## quadros ajustando o pé no chão depois de um teleporte
var _night := false
var _down := false
var _wanted := 0                   ## nível de procurado (luz do DualSense)
var _pad_dir := Vector3.FORWARD    ## mira do controle: direção no chão
var _pad_dist := 3.0
var _pad_adjusted := false
var _pad_bino := Vector3.ZERO      ## binóculo no controle: quanto o ponto de vista andou

signal progress(frac: float, label: String)   ## em etapas: quanto da abertura já foi e o que vem
signal ready_to_play                           ## partida montada (em etapas ou de uma vez)
var staged := false        ## true (antes do add_child): monta em etapas, um quadro entre cada uma
var built := false
var stage_ms: Dictionary = {}                  ## etapa -> ms (para medir a abertura)
var stage_max_block_ms := 0.0                  ## maior tempo sem desenhar um quadro, em etapas
var _st_t := 0
var _st_i := 0
var _blk_t := 0
const STAGE_COUNT := 17
const STAGE_LABELS := {
	"cidade": "Erguendo Porto Aurora", "mapa": "Abrindo o mapa da Costa Verde",
	"celulas": "Montando as ruas em volta", "interiores": "Preparando os interiores",
	"navegacao": "Traçando as calçadas", "transito": "Colocando os carros na rua",
	"moradores": "Acordando os moradores", "tripulacao": "Gente nos veículos",
	"pessoas": "Gente na rua", "regiao": "Moradores do estado", "policia": "Polícia e efeitos",
	"clima": "Tempo e mar", "jogador": "Você", "cavalos": "Cavalos e haras", "interface": "Interface", "luzes": "Luzes da rua",
}


func _ready() -> void:
	# Os parâmetros globais sobrevivem à troca de partida pelo menu.
	RenderingServer.global_shader_parameter_set("cv_cut_building", -1.0)
	if staged:
		# nada roda até a partida estar inteira; a tela de carregamento continua desenhando
		process_mode = Node.PROCESS_MODE_DISABLED
	_build()


## Fecha a etapa que acabou de rodar: guarda o tempo e, em etapas, deixa a tela desenhar um quadro.
func _stage(done: String, next: String) -> void:
	var now := Time.get_ticks_msec()
	var ms := now - _st_t
	stage_ms[done] = float(stage_ms.get(done, 0.0)) + ms
	stage_max_block_ms = maxf(stage_max_block_ms, now - maxi(_blk_t, _st_t))
	_st_i += 1
	if staged:
		progress.emit(clampf(float(_st_i) / STAGE_COUNT, 0.0, 1.0), String(STAGE_LABELS.get(next, "")))
		await get_tree().process_frame
	_st_t = Time.get_ticks_msec()
	_blk_t = _st_t


func _frame() -> void:
	## Pausa de um quadro no meio de uma etapa longa (só em etapas); conta para o maior bloco.
	var now := Time.get_ticks_msec()
	stage_max_block_ms = maxf(stage_max_block_ms, now - _blk_t)
	await get_tree().process_frame
	_blk_t = Time.get_ticks_msec()


func _build() -> void:
	_st_t = Time.get_ticks_msec()
	_inputs()
	Game.reset()
	var start_opts: Dictionary = get_meta("opcoes_inicio", {})
	var saved := SaveGame.read() if start_opts.get("continuar", false) else {}
	if int(saved.get("versao", 0)) != SaveGame.VERSION:
		saved = {}
	profile = saved.get("perfil", start_opts.get("perfil", {}))
	rng.seed = int(DB.cfg("semente", 2026)) + 5
	world = Node3D.new()
	world.name = "Mundo"
	add_child(world)
	sky = SkyRig.new()
	world.add_child(sky)
	var cid: String = DB.cfg("cidade_inicial", "porto_aurora")
	await _stage("inicio", "cidade")
	if staged:
		# Os dados do estado não dependem da cidade, só as malhas finais dependem dela.
		costa = CostaVerde.new()
		world.add_child(costa)
		costa.preload_data()
		city = await CityBuilder.build_staged(DB.cities[cid], world, _frame)
	else:
		city = CityBuilder.build(DB.cities[cid], world)
	for b: Building in city.buildings:
		for d in b.doors:
			doors.append(d)
	await _stage("cidade", "mapa")
	if staged:
		while not costa.data_ready():
			await _frame()
	else:
		costa = CostaVerde.new()
		world.add_child(costa)
	var costa_ok := costa.setup(city.terrain, city.root)
	await _stage("mapa", "celulas")
	var start := city.spawn
	if costa_ok:
		GrassField.attach(costa, city)
		FarForest.attach(costa)
		start = _start_point()
		if staged:
			await costa.preload_around(start, 1, _frame)
		else:
			costa.preload_around(start, 1)
		await _stage("celulas", "interiores")
		interiors = InteriorStreamer.new()
		world.add_child(interiors)
		interiors.setup(costa, city.index)
		interiors.built.connect(func(b: Building) -> void: doors.append_array(b.doors))
		interiors.built.connect(CivicService.on_built)
		interiors.dropped.connect(func(b: Building) -> void:
			for d in b.doors:
				doors.erase(d))
	else:
		costa.queue_free()
		costa = null
	await _stage("interiores", "navegacao")
	nav = Nav.new()
	nav.build(city)
	await _stage("navegacao", "transito")
	traffic = Traffic.new()
	traffic.name = "Transito"
	world.add_child(traffic)
	if staged:
		await traffic.setup(city, _frame)
	else:
		traffic.setup(city)
	await _stage("transito", "moradores")
	sim = SimWorld.new()
	sim.name = "Moradores"
	add_child(sim)
	sim.setup(city, nav)
	traffic.bus_at_stop.connect(sim.on_bus_at_stop)
	await _stage("moradores", "tripulacao")
	CarSounds.warm()
	crew = VehicleCrew.new()
	add_child(crew)
	crew.setup(sim, traffic, costa.data.districts if costa else city.def.get("bairros", []))
	await _stage("tripulacao", "pessoas")
	npcs = NpcManager.new()
	npcs.name = "Pessoas"
	world.add_child(npcs)
	npcs.setup(sim, city.index)
	await _stage("pessoas", "regiao")
	if costa:
		region = RegionSim.new()
		add_child(region)
		region.setup_region(self, costa, world)
		region_traffic = RegionTraffic.new()
		add_child(region_traffic)
		region_traffic.setup(self, region)
		# A praça inicial pode ficar várias células longe da fatia. A tela de carregamento
		# espera as famílias próximas enquanto a fila roda em pequenos lotes.
		region.prime(start, 250.0 if start == city.spawn else 0.0)
	life = LifeSystem.new()
	add_child(life)
	life.setup(self)
	await _stage("regiao", "policia")
	crime = CrimeSystem.new()
	crime.name = "Policia"
	world.add_child(crime)
	crime.setup(self)
	fx = Fx.new()
	world.add_child(fx)
	gore = GoreFx.new()
	world.add_child(gore)
	await _stage("policia", "clima")
	Weather.build(self, rng.randi())
	WeatherFx.build(world, sky)
	Atmosphere.build(world, sky)
	var city_audio := CityAudio.new()
	city_audio.name = "SomDaCidade"
	add_child(city_audio)
	var engine_audio := EngineAudio.new()
	engine_audio.setup(self)
	add_child(engine_audio)
	voices = Voices.new()
	add_child(voices)
	voices.setup(self)
	BeachSafety.build(world, city, sim, self)
	rides = RideSpots.new()
	rides.name = "BicicletasSkatesPranchas"
	world.add_child(rides)
	rides.setup(self)
	FishWater.bind(costa)
	piers = Pier.build_all(world, city.terrain, cid)
	await _stage("clima", "jogador")
	camera = CameraRig.new()
	world.add_child(camera)
	player = Player.new()
	world.add_child(player)
	player.setup(self, _player_looks())
	var tracks := preload("res://scripts/world/sand_tracks.gd").new()
	world.add_child(tracks)
	tracks.setup(self)
	if costa and start != city.spawn:
		var hit := world.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(start + Vector3(0, 40, 0), start - Vector3(0, 40, 0), 1))
		if hit:
			start.y = (hit["position"] as Vector3).y
	player.global_position = start + Vector3(0, 0.2, 0)
	camera.set_target(player)
	_start_extras()
	await _stage("jogador", "cavalos")
	horses = HorseHerds.new()
	world.add_child(horses)
	horses.setup(self, costa)
	horses.place_player_horse(player.global_position)
	if costa:
		wildlife = Wildlife.new()
		world.add_child(wildlife)
		wildlife.setup(self, costa)
	camera.zoom = 22.0
	camera._apply(true)
	if not _is_tool():
		var prefs := TitleScreen.load_options()
		camera.set_view(maxi(CameraRig.VIEWS.find(String(prefs.get("visao", ""))), CameraRig.ISO))
		player.apply_options(prefs)
	await _stage("cavalos", "interface")
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	hud.dialogue.set_profile(profile)
	player.prompt_changed.connect(hud.set_prompt)
	if costa:
		var passage := CanvasLayer.new()
		passage.layer = 125
		add_child(passage)
		ferry = preload("res://scripts/play/ferry.gd").new()
		passage.add_child(ferry)
		ferry.setup(self)
		state_map = StateMap.new()
		hud.add_child(state_map)
		state_map.setup(self, costa)
	player.taxi_menu.connect(hud.show_taxi_menu)
	traffic.taxi_arrived.connect(player.on_taxi_arrived)
	if region_traffic:
		region_traffic.service.taxi_arrived.connect(player.on_taxi_arrived)
	await _stage("interface", "luzes")
	# luzes de poste de verdade perto da câmera (o resto da rua usa a poça de luz do CostaVerde)
	for i in 22:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.58)
		l.light_energy = 2.6
		l.omni_range = 16.5
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		l.visible = false
		world.add_child(l)
		_lamp_pool.append(l)
	Clock.hour_changed.connect(func(_h: int) -> void: player.wake_if_morning())
	# vidro, cerca ou hidrante quebrado: barulho assusta quem está perto; de propósito é crime
	Bus.wanted_changed.connect(func(lv: int) -> void: _wanted = lv)
	Bus.broken.connect(func(pos: Vector3, kind: String, by_player: bool) -> void:
		sim.scare(pos, 12.0 if kind == "vidro" else 8.0, "barulho", by_player)
		if by_player:
			crime.commit("dano", pos))
	hud.show_intro(String(city.def.get("nome", "Porto Aurora")), "Cidade %d de 5  ·  %s" % [int(city.def.get("ordem", 1)), Clock.long_label()])
	hud.toast("Bem-vindo a %s. Esc mostra os comandos. J abre o celular." % city.def.get("nome", "Porto Aurora"), "missao")
	missions = Missions.new()
	missions.name = "Missoes"
	add_child(missions)
	missions.setup(self)
	minigames = Minigames.new()
	minigames.name = "Minijogos"
	add_child(minigames)
	minigames.setup(self)
	daily = preload("res://scripts/play/daily_life.gd").new()
	daily.name = "Cotidiano"
	add_child(daily)
	daily.setup(self)
	director = preload("res://scripts/world/city_director.gd").new()
	world.add_child(director)
	director.setup(self)
	daily.market = director.market
	phone = Phone.new()
	phone.name = "Celular"
	hud.add_child(phone)
	phone.setup(self)
	closet = preload("res://scripts/ui/closet.gd").new()
	closet.name = "Armario"
	add_child(closet)
	closet.setup(self)
	closet.changed.connect(_change_clothes)
	household = preload("res://scripts/play/household.gd").new()
	household.name = "Patrimonio"
	add_child(household)
	household.setup(self)
	if costa:
		dealers = Dealerships.new()
		dealers.name = "Concessionarias"
		add_child(dealers)
		dealers.setup(self)
		race = RaceDay.new()
		race.name = "Corridas"
		add_child(race)
		race.setup(self)
	consequences = preload("res://scripts/life/consequences.gd").new()
	consequences.name = "Consequencias"
	add_child(consequences)
	consequences.setup(self)
	outings = preload("res://scripts/life/outings.gd").new()
	outings.name = "Encontros"
	add_child(outings)
	outings.setup(self)
	family = preload("res://scripts/life/family.gd").new()
	family.name = "Familia"
	add_child(family)
	family.setup(self)
	college = preload("res://scripts/play/college.gd").new()
	college.name = "Faculdade"
	add_child(college)
	college.setup(self)
	grooming = preload("res://scripts/play/grooming.gd").new()
	grooming.name = "Cuidados"
	add_child(grooming)
	grooming.setup(self)
	careers = preload("res://scripts/play/careers.gd").new()
	careers.name = "Carreiras"
	add_child(careers)
	careers.setup(self)
	if start_opts.get("continuar", false):
		if not saved.is_empty():
			SaveGame.apply(self, saved)
			hud.toast("Partida carregada.", "info")
		else:
			hud.toast("Não achei um save válido. Começando do zero.", "info")
	if not _is_tool():
		Clock.hour_changed.connect(func(_h: int) -> void: SaveGame.write(self))
	await _stage("final", "")
	built = true
	if staged:
		process_mode = Node.PROCESS_MODE_INHERIT
	ready_to_play.emit()


func _is_tool() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tool="):
			return true
	return false


func _start_point() -> Vector3:
	## "mundo.inicio" no config: "mapa" começa numa praça do mapa gerado de Porto Aurora, perto da
	## fatia feita à mão; "fatia" começa no ponto de sempre.
	var pick := String((get_meta("opcoes_inicio", {}) as Dictionary).get("inicio", ""))
	if pick == "casa":
		return city.spawn
	if costa != null and pick in ["rodoviaria", "praia"]:
		var q := _start_place(pick)
		if q.is_finite():
			return q
	if costa == null or String(DB.cfg("mundo.inicio", "fatia")) != "mapa":
		return city.spawn
	var best := Vector3.INF
	var bd := INF
	var ref := city.spawn
	for a: Dictionary in costa.data.meta.get("areas", []):
		if String(a["tipo"]) != "praca":
			continue
		var c: Array = a["c"]
		var q := Vector3(float(c[0]), 0, float(c[1]))
		if costa.data.pa_rect.grow(80.0).has_point(Vector2(q.x, q.z)):
			continue
		var d := q.distance_to(ref)
		if d < bd:
			bd = d
			best = q
	if best == Vector3.INF:
		return city.spawn
	best.y = costa.ground_height(best.x, best.z) + 0.5
	return best


func _player_looks() -> Dictionary:
	if profile.has("aparencia") and profile.aparencia is Dictionary and not profile.aparencia.is_empty():
		return profile.aparencia.duplicate(true)
	var lk: Dictionary = DB.cfg("jogador.aparencia", {})
	if lk.is_empty():
		lk = DB.characters["protagonista"]["aparencia"].duplicate(true)
	return lk


func _inputs() -> void:
	var keys := {
		"mover_frente": [KEY_W, KEY_UP], "mover_tras": [KEY_S, KEY_DOWN], "mover_esq": [KEY_A, KEY_LEFT], "mover_dir": [KEY_D, KEY_RIGHT],
		"pedal_frente": [KEY_W, KEY_UP], "pedal_re": [KEY_S, KEY_DOWN],
		"correr": [KEY_SHIFT], "agachar": [KEY_C], "interagir": [KEY_E], "veiculo": [KEY_F], "taxi": [KEY_T], "binoculo": [KEY_B],
		"girar_esq": [KEY_Q], "girar_dir": [KEY_R], "freio_mao": [KEY_SPACE], "buzina": [KEY_H], "sirene": [KEY_G],
		"mapa": [KEY_M], "arma_1": [KEY_1], "arma_2": [KEY_2], "arma_3": [KEY_3], "arma_4": [KEY_4], "arma_5": [KEY_5],
		"arma_6": [KEY_6], "arma_7": [KEY_7], "arma_8": [KEY_8], "arma_9": [KEY_9],
		"recarregar": [KEY_X], "modo_tiro": [KEY_N], "pausar": [KEY_ESCAPE], "sair": [KEY_F10],
		"seta_esq": [KEY_COMMA], "seta_dir": [KEY_PERIOD], "alerta": [KEY_K], "farol": [KEY_L],
		"celular": [KEY_J], "salvar": [KEY_F5], "armario": [KEY_O],
		"camera_aproximar": [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD], "camera_afastar": [KEY_MINUS, KEY_KP_SUBTRACT],
		"roda_armas": [KEY_TAB], "camera_cima": [KEY_PAGEUP], "camera_baixo": [KEY_PAGEDOWN], "camera_padrao": [KEY_HOME], "camera_vista": [KEY_V],
		"trocar_acao": [KEY_Z], "trocar_ombro": [KEY_K],
	}
	for a in keys:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	for pair: Array in [["atacar", MOUSE_BUTTON_LEFT], ["mirar", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var mb := InputEventMouseButton.new()
			mb.button_index = pair[1]
			InputMap.action_add_event(pair[0], mb)
	Keymap.setup()
	# controle (DualSense, Xbox, 8BitDo...): ver scripts/core/pad.gd
	Pad.bind_actions()


func _input(ev: InputEvent) -> void:
	if Pad.note(ev) and hud:
		hud.on_pad_switched()


func open_closet() -> void:
	if not closet or not player or get_tree().paused or closet.visible:
		return
	if careers and int(careers.shift.get("etapa", -1)) >= 0:
		hud.toast("Termine o turno para tirar o uniforme.", "info")
		return
	if player.mode != Player.FOOT or player.carrying or player.swim.state != Swimmer.DRY or player.binoculars:
		hud.toast("Fique a pé, fora da água e com as mãos livres para trocar de roupa.", "info")
		return
	closet.open()


func _change_clothes(outfit: Dictionary) -> void:
	player.looks = outfit.duplicate(true)
	player.refresh_body()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("armario") and not get_tree().paused:
		open_closet()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("mapa") and state_map and not get_tree().paused:
		state_map.open()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("camera_vista") and not ev.is_echo():
		change_view((camera.view + 1) % 3)
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("trocar_ombro") and camera.view == CameraRig.THIRD and player.mode == Player.FOOT:   # no carro, K é o pisca-alerta (PR 264)
		camera.swap_shoulder()
	elif ev.is_action_pressed("camera_padrao"):
		if ev is InputEventJoypadButton:
			_pad_adjusted = false
		else:
			camera.reset_view()
	elif ev is InputEventJoypadButton and ev.is_action_released("camera_padrao"):
		if not _pad_adjusted:
			camera.reset_view(true)
	elif ev is InputEventMouseMotion and not Pad.captured and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		# botão do meio arrastando: gira para os lados e inclina para cima e para baixo
		camera.orbit((ev as InputEventMouseMotion).relative)
	elif ev is InputEventMouseButton and ev.pressed:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE and camera.view == CameraRig.THIRD:
			camera.swap_shoulder()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.double_click:
			camera.reset_view()
		elif mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			# Alguns touchpads mandam frações de um passo da roda.
			var factor := mb.factor if mb.factor > 0.0 else 1.0
			camera.scroll(factor if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -factor, mb.ctrl_pressed)


## Troca a vista, avisa na tela e guarda a escolha para a próxima partida.
func change_view(v: int) -> void:
	camera.set_view(v)
	hud.toast(["Câmera isométrica", "3ª pessoa", "1ª pessoa"][camera.view] + "  ·  %s troca a câmera" % Keymap.label("camera_vista"), "info")
	Hud.Preferences.store("visao", CameraRig.VIEWS[camera.view])


func _physics_process(_delta: float) -> void:
	## Depois do teleporte, cola o pé na colisão de verdade (a malha da célula entra no espaço
	## físico um quadro depois de montada). Só mexe na altura, e só por alguns quadros.
	if _land_frames <= 0 or player == null:
		return
	if player.mode != Player.FOOT:
		_land_frames = 0
		return
	_land_frames -= 1
	var space := player.get_world_3d().direct_space_state
	var origin := player.global_position
	var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0, 4.0, 0), origin + Vector3(0, -30.0, 0), 1)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3 = hit["normal"]
	if n.y < 0.42:
		return
	var y := float((hit["position"] as Vector3).y) + 0.08
	if y > origin.y + 2.4:
		return
	if absf(origin.y - y) > 0.3:
		player.global_position.y = y
		player.velocity.y = 0.0
	if absf(player.global_position.y - y) <= 0.3:
		_land_frames = 0


func _process(delta: float) -> void:
	if player == null:
		return
	var mouse := get_viewport().get_mouse_position()
	if Pad.active:
		_pad_frame(delta)
		if not camera.is_perspective():
			mouse = camera.cam.unproject_position(player.aim_point)
	if camera.is_perspective():
		mouse = get_viewport().get_visible_rect().size * 0.5
		if not player.aim_lock:
			_center_aim()
	elif Pad.active:
		player.free_aim = false
	elif not player.aim_lock:
		player.free_aim = false
		player.aim_point = camera.ground_point(mouse, player.global_position.y)
	# binóculo: a câmera vai até onde o mouse aponta
	if player.binoculars:
		var off := player.aim_point - player.global_position
		off.y = 0
		camera.offset = camera.offset.lerp(off.limit_length(75.0), 1.0 - exp(-3.0 * delta))
		hud.show_person(_person_under_mouse(mouse))
	elif player.aim and player.mode == Player.FOOT and player.call("_firearm"):
		# mirando com arma de fogo: a câmera adianta um pouco para o lado do alvo
		var off2 := player.aim_point - player.global_position
		off2.y = 0
		camera.offset = camera.offset.lerp((off2 * 0.35).limit_length(7.0), 1.0 - exp(-4.0 * delta))
		if hud.dossier.visible:
			hud.show_person(null)
	else:
		camera.offset = camera.offset.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
		if hud.dossier.visible:
			hud.show_person(null)
	var focus := camera.focus
	npcs.focus = focus
	traffic.focus = focus
	if costa:
		costa.focus = focus
	if interiors:
		interiors.focus = player.global_position
		interiors.night = is_night()
	if _shader_focus != player.global_position:
		_shader_focus = player.global_position
		RenderingServer.global_shader_parameter_set("cv_focus", _shader_focus)
	_update_cut()
	_light_t -= delta
	if _light_t <= 0.0:
		_light_t = 0.5
		_update_lights(focus)


## Em 1ª e 3ª pessoa o tiro, o arremesso e o golpe vão para o centro da tela.
func _center_aim() -> void:
	var skip: Array[RID] = [player.get_rid()]
	if camera.target is CollisionObject3D and camera.target != player:
		skip.append((camera.target as CollisionObject3D).get_rid())
	if player.carrying:
		skip.append(player.carrying.get_rid())
	var hit := camera.center_hit(skip)
	player.free_aim = true
	player.aim_point = hit["ponto"]
	player.aim_body = hit["corpo"] as NpcBody
	if hit["corpo"] == null:
		# céu: longe na direção do olhar, mas o arremesso cai na altura do chão
		player.aim_sky = true
	else:
		player.aim_sky = false


## A pé e dirigindo, o direito gira e aproxima. Mirar empresta o analógico à arma.
func _pad_frame(delta: float) -> void:
	Pad.update_light(delta, player.health, _wanted)
	if hud and hud.wheel and hud.wheel.is_open:
		return
	var rs := Input.get_vector("olhar_esq", "olhar_dir", "olhar_cima", "olhar_baixo", Pad.DEAD)
	var held := Input.is_action_pressed("camera_padrao")
	if camera.is_perspective():
		if player.binoculars and held:
			camera.zoom_by(exp(rs.y * 1.45 * delta))
			_pad_adjusted = _pad_adjusted or absf(rs.y) > 0.06
		else:
			# a mira passa mais devagar por cima de uma pessoa
			var slow := 0.5 if player.aim and is_instance_valid(player.aim_body) else 1.0
			camera.look_stick(rs * slow, delta)
		return
	var aiming := player.mode == Player.FOOT and (player.aim or Input.is_action_pressed("atacar"))
	if player.binoculars and held:
		if absf(rs.y) > 0.06:
			camera.zoom_by(exp(rs.y * 1.45 * delta))
			_pad_adjusted = true
		return
	if not player.binoculars and (not aiming or held):
		var tilt := held or (player.mode == Player.FOOT and Pad.button(JOY_BUTTON_RIGHT_SHOULDER))
		if camera.control_stick(rs, delta, tilt) and held:
			_pad_adjusted = true
		if player.mode != Player.FOOT:
			return
		rs = Vector2.ZERO
	if player.aim_lock:
		return
	var pos := player.global_position
	var world := camera.right_flat() * rs.x - camera.forward_flat() * rs.y
	if player.binoculars:
		# espia: o analógico empurra o ponto de vista, que fica onde parou
		_pad_bino = (_pad_bino + world * 45.0 * delta).limit_length(75.0)
		player.aim_point = pos + _pad_bino
		return
	_pad_bino = Vector3.ZERO
	if world.length() > 0.05:
		_pad_dir = world.normalized()
		_pad_dist = lerpf(3.0, 18.0, rs.length())
	elif not aiming:
		# sem mira: a frente do personagem (soco, empurrão e arremesso vão para onde ele olha)
		var f: Vector3 = player.global_transform.basis.z
		f.y = 0.0
		if f.length() > 0.01:
			_pad_dir = f.normalized()
		_pad_dist = 3.0
	var aim_p := pos + _pad_dir * _pad_dist
	if aiming and npcs:
		aim_p = _pad_assist(pos, aim_p)
	player.aim_point = aim_p


## Ajuda de mira do controle: puxa para a pessoa mais perto da linha (até 9°, 32 m).
func _pad_assist(pos: Vector3, aim_p: Vector3) -> Vector3:
	var best: NpcBody = null
	var bd := deg_to_rad(9.0)
	for nb: NpcBody in npcs.bodies.values():
		if not nb.visible:
			continue
		var to := nb.global_position - pos
		to.y = 0.0
		var dl := to.length()
		if dl < 1.0 or dl > 32.0:
			continue
		var ang := absf(to.normalized().signed_angle_to(_pad_dir, Vector3.UP))
		if ang < bd:
			bd = ang
			best = nb
	if best == null:
		return aim_p
	var p := best.global_position
	p.y = pos.y
	return p


func _person_under_mouse(mouse: Vector2) -> Person:
	var from := camera.cam.project_ray_origin(mouse)
	var dir := camera.cam.project_ray_normal(mouse)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 600.0, 2)
	q.exclude = [player.get_rid()]
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit["collider"] is NpcBody and (hit["collider"] as NpcBody).visible:
		return (hit["collider"] as NpcBody).person
	# perdoa a mira: pega quem estiver mais perto do ponto no chão
	var gp := camera.ground_point(mouse, 0.0)
	var best: Person = null
	var bd := 1.6
	for nb: NpcBody in npcs.bodies.values():
		var d := Vector2(nb.global_position.x - gp.x, nb.global_position.z - gp.z).length()
		if d < bd and nb.visible:
			bd = d
			best = nb.person
	return best


func _update_cut() -> void:
	var info := city.index.building_at(player.global_position + Vector3(0, 0.3, 0))
	var b: Building = info["building"]
	# A posição física do jogador decide a unidade, mesmo com o binóculo ou sentado.
	var on_foot := player.mode in [Player.FOOT, Player.USE, Player.SLEEP]
	var inside := b != null and bool(info["inside"]) and on_foot
	camera.indoor = inside
	camera.set_silhouette(on_foot)
	var open_view := camera.is_perspective()
	if inside:
		npcs.set_observer(b.bid, info["floor"], info["unit"])
	else:
		npcs.set_observer()
	var active: Building = b if inside else null
	if consequences:
		consequences.observe(active, String(info["unit"]))
	if open_view:
		# em 1ª e 3ª pessoa as paredes, os andares de cima e o telhado ficam no lugar
		active = null
	if active != _cut:
		if is_instance_valid(_cut):
			_cut.set_cut(-1)
		_cut = active
		RenderingServer.global_shader_parameter_set("cv_cut_building", float(active.bid) if active else -1.0)
	if active:
		active.set_cut(info["floor"], info["unit"])


func is_night() -> bool:
	return sky.night > 0.45


func _update_lights(focus: Vector3) -> void:
	var night := is_night()
	var wx := Weather.current
	var poor_visibility := wx != null and (wx.rain > 0.36 or wx.fog > 0.48)
	if traffic.night != (night or poor_visibility):
		traffic.set_night(night or poor_visibility)
	if night != _night:
		_night = night
		for b: Building in city.buildings:
			for g in b.glass_meshes:
				(g as GeometryInstance3D).set_instance_shader_parameter("lit", 1.0 if night else 0.0)
	# luz de verdade só nos prédios e postes perto da câmera
	for b: Building in city.buildings:
		var near := night and b.entrance_world.distance_to(focus) < 55.0
		for l in b.room_lights:
			(l["light"] as OmniLight3D).visible = near
	preload("res://scripts/world/street_lights.gd").apply(_lamp_pool, focus, city.lamps, costa, sky.night)


# ------------------------------------------------------------------ serviços para os outros

func all_vehicles() -> Array:
	var out: Array = []
	for c: Traffic.Car in traffic.cars:
		if is_instance_valid(c.v):
			out.append(c.v)
	for v: Vehicle in traffic.parked:
		if is_instance_valid(v):
			out.append(v)
	for v: Vehicle in crime.cars:
		if is_instance_valid(v):
			out.append(v)
	if region_traffic:
		out.append_array(region_traffic.vehicles())
	# Um carro tomado sai da fila da IA, mas continua acessível quando estacionado.
	for v: Variant in loose_vehicles:
		if is_instance_valid(v) and v not in out:
			out.append(v)
	if rides:
		for v: Vehicle in rides.vehicles:
			if is_instance_valid(v):
				out.append(v)
	return out


func destinations() -> Array:
	var out: Array = []
	if hud and hud.waypoint.is_finite():
		out.append({"nome": "Destino marcado no mapa", "pos": hud.waypoint})
	var home: Building = city.index.building(int(sim.player_home.get("bid", -1)))
	if home:
		out.append({"nome": "Casa (%s)" % home.display_name, "pos": home.entrance_world})
	var seen := {}
	for b: Building in city.buildings:
		if b.kind == "residencia" or b.kind == "apartamentos":
			continue
		var k := b.display_name
		if seen.has(k):
			continue
		seen[k] = true
		out.append({"nome": k, "pos": b.entrance_world})
	out.append({"nome": "Praia (calçadão)", "pos": Vector3(0, 0, 44)})
	return out.slice(0, 9)


## Leva o jogador para (x, z) no mapa: sai de veículo ou interior, acha chão seguro e carrega
## as células em volta antes de soltar. Devolve onde ele ficou.
func teleport_player(xz: Vector2) -> Vector3:
	var land := _land_at(xz)
	player.release_for_teleport()
	if costa and costa.ready_ok:
		costa.preload_around(land, 1)
	return place_at(land, player)


func place_at(land: Vector3, target: Node3D) -> Vector3:
	if costa:
		costa.focus = land
	if interiors:
		interiors.focus = land
	player.global_position = land
	player.velocity = Vector3.ZERO
	_clear_cut()
	camera.indoor = false
	camera.offset = Vector3.ZERO
	camera.set_target(target)
	camera._apply(true)
	npcs.focus = land
	traffic.focus = land
	if region:
		region.focus = land
	_shader_focus = player.global_position
	RenderingServer.global_shader_parameter_set("cv_focus", _shader_focus)
	_land_frames = 12
	return player.global_position


func _land_at(xz: Vector2) -> Vector3:
	if costa and costa.ready_ok and not costa.data.pa_rect.has_point(xz):
		return costa.data.safe_stand(xz.x, xz.y)
	return _land_in_city(xz)


func _land_in_city(xz: Vector2) -> Vector3:
	## Fatia feita à mão: a calçada e o chão da cidade, nunca o miolo de um prédio.
	var p := Vector3(xz.x, 1.2, xz.y)
	var info := city.index.building_at(p)
	if info["building"] != null and bool(info["inside"]):
		p = sidewalk_near(Vector3(xz.x, 0.0, xz.y))
	else:
		var c := nav.cell_of(p)
		var idx := c.y * nav.size.x + c.x
		if nav.in_grid(c) and not nav.grid.is_point_solid(c) and int(nav.bid_map[idx]) < 0:
			p.y = nav.ground_height(p) + 0.45
		else:
			p = sidewalk_near(p)
	p.y = maxf(p.y, CityBuilder.ground_y(city, Vector2(p.x, p.z)) + 0.4)
	return p


func _clear_cut() -> void:
	camera.indoor = false
	camera.set_silhouette(false)
	if is_instance_valid(_cut):
		_cut.set_cut(-1)
	_cut = null
	RenderingServer.global_shader_parameter_set("cv_cut_building", -1.0)
	if npcs:
		npcs.set_observer()


func sidewalk_near(p: Vector3) -> Vector3:
	var c := nav._free_near(nav.grid, nav.cell_of(p), Rect2i(Vector2i.ZERO, nav.size))
	for r in range(0, 12):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q := c + Vector2i(dx, dz)
				if nav.in_grid(q) and not nav.grid.is_point_solid(q) and nav.grid.get_point_weight_scale(q) < 2.0 and nav.bid_map[q.y * nav.size.x + q.x] < 0:
					var wp := nav.cell_pos(q)
					wp.y = nav.ground_height(wp) + 0.2
					return wp
	return p + Vector3(0, 0.3, 0)


func place_name(p: Vector3) -> String:
	if costa and not costa.in_handmade_slice(p):
		return costa.place_name(p)
	var info := city.index.building_at(p)
	if info["building"] != null:
		var b: Building = info["building"]
		return b.display_name
	var best := ""
	var bd := 14.0
	for rd: RoadNet.Road in city.net.roads.values():
		var rc := city.net.road_rect(rd).grow(6.0)
		if rc.has_point(Vector2(p.x, p.z)):
			var d := rc.get_center().distance_to(Vector2(p.x, p.z)) * 0.0
			if d < bd:
				bd = d
				best = rd.name
	if best != "":
		return best
	if p.z > city.terrain.sand_z:
		return "Praia de %s" % city.def.get("nome", "")
	for q in city.quadras:
		if (q["rect"] as Rect2).has_point(Vector2(p.x, p.z)):
			return String((q["def"] as Dictionary).get("nome", city.def.get("nome", "")))
	return String(city.def.get("nome", ""))


func _civic_down(kind: String) -> Dictionary:
	## Fora da fatia feita à mão: preso vai para a delegacia (ou batalhão) mais perto, quem apagou
	## acorda no hospital ou UPA mais perto. Público não cobra; particular cobra a conta.
	## Só calcula: quem cobra e leva é _finish_down, depois da escolha na tela de volta.
	if costa == null or interiors == null or interiors.civic == null:
		return {}
	var p := player.global_position
	if costa.data.pa_rect.has_point(Vector2(p.x, p.z)):
		return {}
	var preso := kind == "preso"
	var e := CivicService.nearest(costa.data, interiors.civic, p, ["delegacia", "batalhao"] if preso else ["hospital", "upa"])
	if e.is_empty():
		return {}
	var porta: Vector3 = e["porta"]
	var nome := String(e["nome"])
	var o := {"where": porta, "civic": true, "nome": nome, "icone": "delegacia" if preso else "hospital"}
	if preso:
		o["id"] = "delegacia"
		o["cost"] = int(Game.money * 0.2)
		o["msg"] = "PRESO · levado para %s, fiança de R$ %d. Solto na manhã seguinte." % [nome, o["cost"]]
		o["texto"] = "Fiança de R$ %d. Você sai na manhã seguinte." % o["cost"]
		o["limita_municao"] = true
	elif String(e["rede"]) == "publica":
		o["id"] = "hospital"
		o["cost"] = 0
		o["msg"] = "VOCÊ APAGOU · acordou em %s. Atendimento pelo SUS." % nome
		o["texto"] = "Atendimento pelo SUS, sem custo."
	else:
		o["id"] = "hospital"
		o["cost"] = maxi(int(Game.money * 0.1), mini(Game.money, 350))
		o["msg"] = "VOCÊ APAGOU · acordou em %s, conta de R$ %d." % [nome, o["cost"]]
		o["texto"] = "Hospital particular: conta de R$ %d." % o["cost"]
	return o


## Lugares para onde o jogador pode voltar depois de apagar ou ser preso, o padrão primeiro.
func down_options(kind: String) -> Array:
	var out: Array = []
	var civ := _civic_down(kind)
	if not civ.is_empty():
		out.append(civ)
	var home: Building = city.index.building(int(sim.player_home.get("bid", -1)))
	if kind == "preso":
		if civ.is_empty():
			var cost := int(Game.money * 0.2)
			var del: Building = null
			for b: Building in city.buildings:
				if b.display_name.to_lower().contains("delegacia") or str(b.lot.get("predio", "")) == "delegacia":
					del = b
			out.append({"id": "delegacia", "icone": "delegacia", "nome": del.display_name if del else "Delegacia",
				"where": del.entrance_world if del else city.spawn, "cost": cost, "confisca": true,
				"msg": "PRESO · fiança de R$ %d. Solto na manhã seguinte." % cost,
				"texto": "Fiança de R$ %d e as armas apreendidas. Você sai na manhã seguinte." % cost})
	else:
		var cost := int(Game.money * 0.1)
		out.append({"id": "casa", "icone": "casa", "nome": "Em casa", "where": home.entrance_world if home else city.spawn,
			"cost": cost, "msg": "VOCÊ APAGOU · acordou em casa, R$ %d a menos." % cost,
			"texto": "Alguém te levou para casa. R$ %d a menos na carteira." % cost})
	if FileAccess.file_exists(SaveGame.PATH):
		out.append({"id": "salvamento", "icone": "salvar", "nome": "Último salvamento",
			"texto": "Volta para a partida gravada. O que aconteceu depois dela se perde."})
	return out


func on_player_down(kind: String) -> void:
	if _down:
		return
	if kind == "afogado" and BeachSafety.current and BeachSafety.current.revive_player():
		return
	_down = true
	if player.mode == Player.BOARDING:
		player.release_for_teleport()
	elif player.mode == Player.DRIVE:
		player._exit_vehicle(true)
	var opts := down_options(kind)
	# Na partida de verdade, a tela de volta deixa escolher; nos testes (e com a opção desligada)
	# vai direto para o primeiro lugar, como sempre foi.
	if not _is_tool_run() and hud and bool(TitleScreen.load_options().get("escolher_volta", true)):
		hud.show_down(kind, opts, func(o: Dictionary) -> void: _finish_down(kind, o))
		return
	_finish_down(kind, opts[0])


func _finish_down(kind: String, o: Dictionary) -> void:
	if String(o.get("id", "")) == "salvamento":
		_down = false
		reload_save()
		return
	Game.add_money(-int(o.get("cost", 0)))
	if o.get("limita_municao", false):
		player.ammo = mini(player.ammo, 12)
	if o.get("confisca", false):
		player.confiscate_weapons()
	var where: Vector3 = o["where"]
	if o.get("civic", false):
		costa.preload_around(where, 1)
		where.y = costa.ground_height(where.x, where.z) + 0.5
	else:
		where = sidewalk_near(where)
	crime.clear()
	Clock.advance(6 * 60.0)
	player.health = 100.0
	player.global_position = where
	player.velocity = Vector3.ZERO
	camera.set_target(player)
	hud.toast(String(o.get("msg", "")), "crime" if kind == "preso" else "saude")
	_down = false


## Troca a partida atual pela gravada no disco (tela de volta, "Último salvamento").
func reload_save() -> void:
	var main := get_parent()
	get_tree().paused = false
	if main and main.has_method("start_game"):
		queue_free()
		main.call_deferred("start_game", {"continuar": true})


func _is_tool_run() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tool="):
			return true
	return false


## Rodoviária ou praia (escolha de "onde começar" na partida nova): a mais perto da fatia.
func _start_place(pick: String) -> Vector3:
	var ref := city.spawn
	var best := Vector3.INF
	var bd := INF
	if pick == "rodoviaria":
		for a: Dictionary in costa.data.meta.get("areas", []):
			if String(a["tipo"]) != "rodoviaria":
				continue
			var c: Array = a["c"]
			var q := Vector3(float(c[0]), 0, float(c[1]))
			# na calçada da frente, meia quadra para fora do pátio
			q += Vector3(0, 0, float(a.get("d", 80.0)) * 0.5 + 6.0).rotated(Vector3.UP, float(a.get("rot", 0.0)))
			if q.distance_to(ref) < bd:
				bd = q.distance_to(ref)
				best = q
	else:
		var sea := float(costa.data.meta.get("nivel_mar", 0.0))
		for praia: Dictionary in costa.data.meta.get("praias", []):
			var pts: Array = praia.get("pts", [])
			if pts.is_empty():
				continue
			var pt: Array = pts[pts.size() / 2]
			var q := Vector3(float(pt[0]), 0, float(pt[1]))
			var d := q.distance_to(ref) * (1.0 if praia.get("urbana", false) else 1.6)
			if d >= bd:
				continue
			# a areia fica para o lado de dentro da normal (que aponta para o mar)
			var n := Vector3(float(pt[2]), 0, float(pt[3]))
			for k: float in [0.5, 0.3, 0.1, -0.3]:
				var t := q - n * float(pt[4]) * k
				if costa.ground_height(t.x, t.z) > sea + 0.4:
					q = t
					break
			bd = d
			best = q
	if best.is_finite():
		best.y = costa.ground_height(best.x, best.z) + 0.5
	return best


## Partida nova: começar na porta de casa e na hora escolhidas no começo.
func _start_extras() -> void:
	var o: Dictionary = get_meta("opcoes_inicio", {})
	if o.get("continuar", false):
		return
	if String(o.get("inicio", "")) == "casa":
		var home: Building = city.index.building(int(sim.player_home.get("bid", -1)))
		if home:
			player.global_position = sidewalk_near(home.entrance_world)
	var hour := float(o.get("hora_inicio", -1.0))
	if hour >= 0.0:
		var now := Clock.minute_of_day()
		Clock.advance(fposmod(hour * 60.0 - now, 1440.0))
