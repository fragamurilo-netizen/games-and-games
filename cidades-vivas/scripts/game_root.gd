extends Node
## A partida: monta a cidade, a navegação, o trânsito, os moradores, o jogador, a câmera, a
## polícia e a interface, e cuida do que é do mundo inteiro (dia e noite, postes acesos, luz das
## janelas, recorte do prédio onde o jogador entra, nomes de lugares, morrer e ser preso).

var world: Node3D
var sky: SkyRig
var city: CityBuilder.Result
var costa: CostaVerde              ## o resto do estado em volta da fatia feita à mão (pode ser null)
var interiors: InteriorStreamer    ## prédios do mapa grande montados por dentro ao chegar perto
var crew: VehicleCrew              ## gente de verdade dentro de todo veículo em movimento
var state_map: StateMap
var region: RegionSim              ## moradores do mapa gerado (fora da fatia)
var region_traffic: RegionTraffic  ## carros nas ruas geradas
var life: LifeSystem               ## percepção, emoção, memória, reação e conversa dos moradores
var nav: Nav
var traffic: Traffic
var sim: SimWorld
var missions: Missions
var phone: Phone
var minigames: Minigames
var npcs: NpcManager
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
var _cut: Building
var _land_frames := 0              ## quadros ajustando o pé no chão depois de um teleporte
var _night := false
var _down := false
var _wanted := 0                   ## nível de procurado (luz do DualSense)
var _pad_dir := Vector3.FORWARD    ## mira do controle: direção no chão
var _pad_dist := 3.0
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
const STAGE_COUNT := 16
const STAGE_LABELS := {
	"cidade": "Erguendo Porto Aurora", "mapa": "Abrindo o mapa da Costa Verde",
	"celulas": "Montando as ruas em volta", "interiores": "Preparando os interiores",
	"navegacao": "Traçando as calçadas", "transito": "Colocando os carros na rua",
	"moradores": "Acordando os moradores", "tripulacao": "Gente nos veículos",
	"pessoas": "Gente na rua", "regiao": "Moradores do estado", "policia": "Polícia e efeitos",
	"clima": "Tempo e mar", "jogador": "Você", "interface": "Interface", "luzes": "Luzes da rua",
}


func _ready() -> void:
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
	if costa and start != city.spawn:
		var hit := world.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(start + Vector3(0, 40, 0), start - Vector3(0, 40, 0), 1))
		if hit:
			start.y = (hit["position"] as Vector3).y
	player.global_position = start + Vector3(0, 0.2, 0)
	camera.set_target(player)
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
	await _stage("jogador", "interface")
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	player.prompt_changed.connect(hud.set_prompt)
	if costa:
		state_map = StateMap.new()
		hud.add_child(state_map)
		state_map.setup(self, costa)
	player.taxi_menu.connect(hud.show_taxi_menu)
	traffic.taxi_arrived.connect(player.on_taxi_arrived)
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
	phone = Phone.new()
	phone.name = "Celular"
	hud.add_child(phone)
	phone.setup(self)
	var start_opts: Dictionary = get_meta("opcoes_inicio", {})
	if start_opts.get("continuar", false):
		if SaveGame.restore(self):
			hud.toast("Partida carregada.", "info")
		else:
			hud.toast("Não achei um save válido. Começando do zero.", "info")
	var tool := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tool="):
			tool = true
	if not tool:
		Clock.hour_changed.connect(func(_h: int) -> void: SaveGame.write(self))
	await _stage("final", "")
	built = true
	if staged:
		process_mode = Node.PROCESS_MODE_INHERIT
	ready_to_play.emit()


func _start_point() -> Vector3:
	## "mundo.inicio" no config: "mapa" começa numa praça do mapa gerado de Porto Aurora, perto da
	## fatia feita à mão; "fatia" começa no ponto de sempre.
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
	var lk: Dictionary = DB.cfg("jogador.aparencia", {})
	if lk.is_empty():
		lk = DB.characters["protagonista"]["aparencia"].duplicate(true)
	return lk


func _inputs() -> void:
	var keys := {
		"mover_frente": [KEY_W, KEY_UP], "mover_tras": [KEY_S, KEY_DOWN], "mover_esq": [KEY_A, KEY_LEFT], "mover_dir": [KEY_D, KEY_RIGHT],
		"correr": [KEY_SHIFT], "agachar": [KEY_C], "interagir": [KEY_E], "veiculo": [KEY_F], "taxi": [KEY_T], "binoculo": [KEY_B],
		"girar_esq": [KEY_Q], "girar_dir": [KEY_R], "camera_vista": [KEY_V], "freio_mao": [KEY_SPACE], "buzina": [KEY_H], "sirene": [KEY_G],
		"mapa": [KEY_M], "arma_1": [KEY_1], "arma_2": [KEY_2], "arma_3": [KEY_3], "arma_4": [KEY_4], "arma_5": [KEY_5],
		"arma_6": [KEY_6], "arma_7": [KEY_7], "arma_8": [KEY_8], "arma_9": [KEY_9],
		"recarregar": [KEY_X], "modo_tiro": [KEY_N], "pausar": [KEY_ESCAPE], "sair": [KEY_F10],
		"celular": [KEY_J], "salvar": [KEY_F5],
		"roda_armas": [KEY_TAB], "camera_cima": [KEY_PAGEUP], "camera_baixo": [KEY_PAGEDOWN], "camera_padrao": [KEY_HOME],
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
	# controle (DualSense, Xbox, 8BitDo...): ver scripts/core/pad.gd
	Pad.bind_actions()


func _input(ev: InputEvent) -> void:
	if Pad.note(ev) and hud:
		hud.on_pad_switched()
	# R1 + R3 alterna a câmera isométrica/aberta (para controles sem touchpad)
	if ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_STICK \
			and Pad.button(JOY_BUTTON_RIGHT_SHOULDER) and not get_tree().paused:
		camera.toggle_view()
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("mapa") and state_map and not get_tree().paused:
		state_map.open()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("camera_padrao"):
		camera.reset_view()
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		# botão do meio arrastando: gira para os lados e inclina para cima e para baixo
		camera.orbit((ev as InputEventMouseMotion).relative)
	elif ev.is_action_pressed("camera_vista"):
		camera.toggle_view()
	elif ev is InputEventMouseButton and ev.pressed:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE and mb.double_click:
			camera.reset_view()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.ctrl_pressed:
			camera.tilt(-4.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.ctrl_pressed:
			camera.tilt(4.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom_by(0.88)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom_by(1.14)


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
		mouse = camera.cam.unproject_position(player.aim_point)
	elif not player.aim_lock:
		player.aim_point = camera.ground_point(mouse, player.global_position.y)
	# binóculo: a câmera vai até onde o mouse aponta
	if player.binoculars:
		var off := player.aim_point - player.global_position
		off.y = 0
		camera.offset = camera.offset.lerp(off.limit_length(75.0), clampf(delta * 3.0, 0.0, 1.0))
		camera.zoom = 11.0
		hud.show_person(_person_under_mouse(mouse))
	elif player.aim and player.mode == Player.FOOT and player.call("_firearm"):
		# mirando com arma de fogo: a câmera adianta um pouco para o lado do alvo
		var off2 := player.aim_point - player.global_position
		off2.y = 0
		camera.offset = camera.offset.lerp((off2 * 0.35).limit_length(7.0), clampf(delta * 4.0, 0.0, 1.0))
		if hud.dossier.visible:
			hud.show_person(null)
	else:
		camera.offset = camera.offset.lerp(Vector3.ZERO, clampf(delta * 5.0, 0.0, 1.0))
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
	RenderingServer.global_shader_parameter_set("cv_focus", player.global_position)
	_update_cut()
	_light_t -= delta
	if _light_t <= 0.0:
		_light_t = 0.5
		_update_lights(focus)


## Controle: o analógico direito mira (a pé), espia (binóculo) ou gira a câmera (no veículo e no
## cavalo, ou a pé segurando R1). Também cuida da luz do DualSense.
func _pad_frame(delta: float) -> void:
	var rs := Pad.stick(true)
	Pad.update_light(delta, player.health, _wanted)
	var cam_mode := player.mode != Player.FOOT or Pad.button(JOY_BUTTON_RIGHT_SHOULDER)
	if hud.wheel and hud.wheel.is_open:
		return
	if cam_mode and not player.binoculars:
		if rs != Vector2.ZERO:
			camera.yaw_deg -= rs.x * CameraRig.KEY_YAW_SPEED * 1.2 * delta
			camera.tilt(rs.y * CameraRig.KEY_PITCH_SPEED * delta * (-1.0 if camera.invert_y else 1.0))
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
	var aiming: bool = player.aim or Input.is_action_pressed("atacar")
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
	if aiming:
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
	if hit and hit["collider"] is NpcBody:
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
	# sentado, deitado ou usando um móvel o jogador continua dentro: o recorte não pode sumir
	var inside: bool = b != null and bool(info["inside"]) and player.mode in [Player.FOOT, Player.USE, Player.SLEEP]
	camera.indoor = inside
	# câmera aberta (V) dentro de casa é uma câmera comum: paredes e teto ficam, nada de raio-x
	var persp := camera.is_perspective()
	var xray := player.mode in [Player.FOOT, Player.USE, Player.SLEEP] and not (persp and inside)
	RenderingServer.global_shader_parameter_set("cv_xray", 3.2 if xray else 0.0)
	if inside and not persp:
		var fi: int = info["floor"]
		if _cut != b:
			if _cut:
				_cut.set_cut(-1)
			_cut = b
		b.set_cut(fi)
		RenderingServer.global_shader_parameter_set("cv_cut_building", float(b.bid))
		RenderingServer.global_shader_parameter_set("cv_cut_height", b.world_xf().origin.y + b.plan.floor_y(fi) + 1.0)
		npcs.cut_bid = b.bid
		npcs.cut_floor = fi
	elif _cut:
		_cut.set_cut(-1)
		_cut = null
		RenderingServer.global_shader_parameter_set("cv_cut_building", -1.0)
		npcs.cut_bid = -1


func is_night() -> bool:
	return sky.night > 0.45


func _update_lights(focus: Vector3) -> void:
	var night := is_night()
	if night != _night:
		_night = night
		traffic.set_night(night)
		for b: Building in city.buildings:
			for g in b.glass_meshes:
				(g as GeometryInstance3D).set_instance_shader_parameter("lit", 1.0 if night else 0.0)
	# luz de verdade só nos prédios e postes perto da câmera
	for b: Building in city.buildings:
		var near := night and b.entrance_world.distance_to(focus) < 55.0
		for l in b.room_lights:
			(l["light"] as OmniLight3D).visible = near
	if not night:
		for l: OmniLight3D in _lamp_pool:
			l.visible = false
		return
	var lamps: Array = city.lamps.duplicate()
	if costa:
		lamps.append_array(costa.lights_near(focus, 120.0))
	lamps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(focus) < b.distance_squared_to(focus))
	for i in _lamp_pool.size():
		var l: OmniLight3D = _lamp_pool[i]
		if i < lamps.size():
			l.global_position = (lamps[i] as Vector3) + Vector3(0, -0.3, 0)
			l.visible = true
			# os postes mais perto da câmera projetam sombra (gente e carro sob a luz)
			l.shadow_enabled = i < (int(Atmosphere.current.q("postes_com_sombra", 4)) if Atmosphere.current else 0)
		else:
			l.visible = false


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
	if rides:
		for v: Vehicle in rides.vehicles:
			if is_instance_valid(v):
				out.append(v)
	return out


func destinations() -> Array:
	var out: Array = []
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
		costa.focus = land
	if interiors:
		interiors.focus = land
	player.global_position = land
	player.velocity = Vector3.ZERO
	_clear_cut()
	camera.indoor = false
	camera.offset = Vector3.ZERO
	camera.set_target(player)
	camera._apply(true)
	npcs.focus = land
	traffic.focus = land
	if region:
		region.focus = land
	RenderingServer.global_shader_parameter_set("cv_focus", player.global_position)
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
	if _cut:
		_cut.set_cut(-1)
		_cut = null
	RenderingServer.global_shader_parameter_set("cv_cut_building", -1.0)
	if npcs:
		npcs.cut_bid = -1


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
	costa.preload_around(porta, 1)
	porta.y = costa.ground_height(porta.x, porta.z) + 0.5
	var msg := ""
	if preso:
		var cost := int(Game.money * 0.2)
		Game.add_money(-cost)
		player.ammo = mini(player.ammo, 12)
		msg = "PRESO · levado para %s, fiança de R$ %d. Solto na manhã seguinte." % [String(e["nome"]), cost]
	elif String(e["rede"]) == "publica":
		msg = "VOCÊ APAGOU · acordou em %s. Atendimento pelo SUS." % String(e["nome"])
	else:
		var cost := maxi(int(Game.money * 0.1), mini(Game.money, 350))
		Game.add_money(-cost)
		msg = "VOCÊ APAGOU · acordou em %s, conta de R$ %d." % [String(e["nome"]), cost]
	return {"porta": porta, "msg": msg}


func on_player_down(kind: String) -> void:
	if _down:
		return
	if kind == "afogado" and BeachSafety.current and BeachSafety.current.revive_player():
		return
	_down = true
	if player.mode == Player.DRIVE:
		player._exit_vehicle(true)
	var where: Vector3
	var msg := ""
	var civ := _civic_down(kind)
	if not civ.is_empty():
		where = civ["porta"]
		msg = civ["msg"]
	elif kind == "preso":
		var cost := int(Game.money * 0.2)
		Game.add_money(-cost)
		var del: Building = null
		for b: Building in city.buildings:
			if b.display_name.to_lower().contains("delegacia") or str(b.lot.get("predio", "")) == "delegacia":
				del = b
		where = del.entrance_world if del else city.spawn
		msg = "PRESO · fiança de R$ %d. Solto na manhã seguinte." % cost
		player.confiscate_weapons()
	else:
		var cost := int(Game.money * 0.1)
		Game.add_money(-cost)
		var home: Building = city.index.building(int(sim.player_home.get("bid", -1)))
		where = home.entrance_world if home else city.spawn
		msg = "VOCÊ APAGOU · acordou em casa, R$ %d a menos." % cost
	crime.clear()
	Clock.advance(6 * 60.0)
	player.health = 100.0
	player.global_position = where if not civ.is_empty() else sidewalk_near(where)
	player.velocity = Vector3.ZERO
	camera.set_target(player)
	hud.toast(msg, "crime")
	_down = false
