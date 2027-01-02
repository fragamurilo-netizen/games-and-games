extends SceneTree
## godot --headless --path . --script res://tools/direct_stage_probe.gd
## Com vídeo: --resolution 720x480 --script res://tools/direct_stage_probe.gd -- --out=PASTA
## Os mesmos deslocamentos, trocas de base e golpes passam pelas duas câmeras.
const RoundTV := preload("res://scripts/ui/fight2d/round_broadcast.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const DT := 1.0 / 60.0
var _failed := 0
var _out := ""
var _stage: RoundTV
var _view: FightView3D
var _shown := 0
var _mode := ""


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(_out)
	for spatial: bool in [false, true]:
		_mode = "3D" if spatial else "2D"
		_check(await _test(spatial), "completou o ensaio")
	await _jab_pivot()
	print("direct_stage_probe: %d falhas" % _failed)
	quit(int(_failed > 0))


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
		push_error("%s: %s" % [_mode, label])


func _advance(n: int) -> void:
	for i in n:
		_stage._process(DT)
		if _view != null:
			_view._process(DT)


func _capture(key: String) -> void:
	if _out == "":
		return
	await process_frame
	await process_frame
	var path := _out.path_join(_mode + "-" + key + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, "captura " + key)


func _on_beat(beat: Dictionary) -> void:
	if beat.type == "golpe":
		_shown += 1


func _test(spatial: bool) -> bool:
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, "M77", 70.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 70.0, 0, false, "USA")
	fa.southpaw = false
	fb.southpaw = true
	_shown = 0
	_stage = RoundTV.new()
	_stage.setup(w, fa, fb)
	_stage.event_shown.connect(_on_beat)
	_stage.custom_minimum_size = Vector2.ZERO
	_stage.size = Vector2(720, 480)
	var shown: Control = _stage
	if spatial:
		_view = FightView3D.new()
		_view.setup(_stage)
		_view.size = Vector2(720, 480)
		shown = _view
	root.add_child(shown)
	await process_frame
	shown.set_process(false)
	_stage.set_process(false)
	var red: Rig2D = _stage.rigs[0]
	var blue: Rig2D = _stage.rigs[1]
	var beat := {"r": 1, "t": 0.0, "type": "round", "side": -1, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 0, "n": 1}
	_stage.add_beat(beat)
	# Pular antes do primeiro quadro e durante a entrada.
	if spatial:
		_advance(3)
	_check(_stage.holding(), "abertura")
	var state := {"side": 0, "range": 0.0, "dist": 0, "pos": "solto", "guard": "", "space": 0.0, "lane": 0.0,
		"angle": 0.0, "move": "circular", "mover": 0, "cage": false, "stance": 0, "stances": [0, 1]}
	_stage.set_direct_state(state)
	_stage.skip_intro()
	_check(not _stage.holding() and not _stage._bypass, "pula só a abertura")
	_advance(48)
	var far := blue.px - red.px
	await _capture("longa")
	state.merge({"dist": 2, "range": 2.0, "stance": 1, "stances": [1, 1], "space": 0.15, "guard": "guarda",
		"preparing": "queda", "winds": 0.04}, true)
	_stage.set_direct_state(state)
	_advance(65)
	var near := blue.px - red.px
	_check(near < far - 1.6 and near > 3.5 and red.px + blue.px > 0.5, "alcance e avanço")
	_check(red.southpaw != spatial and not fa.southpaw, "base sem mudar a ficha")
	_check(_stage.motion_cue().protect.x > 0.96 and red.pose.na_e > 118.0, "guarda")
	_check(_stage.motion_cue().tell.z > 0.96 and blue.pose.crouch > 0.35, "leitura da queda")
	var frame := _stage._frame(DT)
	await _capture("guarda")
	var guard_hip := float(red.pose.x)
	state.merge({"guard": "sprawl", "brace": 0.31, "entry": true}, true)
	_stage.set_direct_state(state)
	_advance(16)
	print("%s: quadril de %.3f a %.3f, flexão %.3f, sprawl %.3f" % [_mode, guard_hip, red.pose.x, red.pose.crouch, _stage.motion_cue().sprawl])
	_check(_stage.motion_cue().sprawl > 0.96 and red.pose.x < guard_hip - 0.14 and red.pose.crouch > 0.29, "sprawl abaixa e recua o quadril")
	_check(red.plant and red.pose.torso > 16.0, "sprawl com apoio")
	await _capture("sprawl")
	state.merge({"guard": "", "brace": 0.0, "entry": false}, true)
	_stage.set_direct_state(state)
	_advance(12)
	_check(is_zero_approx(_stage.motion_cue().sprawl), "fim da janela de defesa")
	state.merge({"side": 1, "lane": -0.81, "guard": "esquiva", "stance": 0, "stances": [0, 0], "preparing": ""}, true)
	_stage.set_direct_state(state)
	_advance(40)
	_check(blue.southpaw == spatial and red.southpaw == spatial, "troca de atleta")
	_check(red.pose.orbit < -0.3 and blue.pose.orbit > 0.3, "circulação")
	_check(_stage.motion_cue().protect.y > 0.96 and blue.pose.crouch > 0.25, "esquiva")
	await _capture("esquiva")
	state.merge({"lane": 0.0, "guard": "", "space": 0.0}, true)
	_stage.set_direct_state(state)
	_advance(36)
	var jab := beat.merged({"type": "golpe", "side": 1, "k": "jab", "dist": 2, "z": "head",
		"hit": true, "quality": 0.72, "dmg": 0.26, "t": 1.0, "direct": true, "space": 0.0}, true)
	_stage.add_beat(jab)
	var contact := 0
	while _shown == 0 and contact < 20:
		_advance(1)
		contact += 1
	_check(_shown == 1 and contact <= 14, "contato do jab antes de 234 ms")
	await _capture("jab")
	_advance(40)
	_check(_shown == 1 and _stage.idle(), "um só contato e retorno")
	if spatial:
		_check(_view._shot == "aberto" and absf(_view._live_yaw) < 0.46, "câmera de jogo")
	var foul := beat.merged({"type":"falta", "side":1, "k":"grade", "secs":0, "pts":0, "direct":true}, true)
	_stage.add_beat(foul)
	_check(not _stage.direct_stopped(), "advertência sem pausa")
	_stage.add_beat(jab)
	_stage.add_beat(foul.merged({"k":"olho", "secs":45}, true))
	_check(_stage.direct_stopped(), "pausa com falta na fila")
	_advance(36)
	_check(_stage.direct_stopped() and _stage._act.get("type") == "falta", "árbitro em cena")
	_advance(160)
	_check(not _stage.direct_stopped() and _stage.idle(), "fim da paralisação")
	# A entrada, o sprawl e o encaixe chegam no mesmo passo do motor.
	var stuffed := beat.merged({"type":"queda", "side":1, "ok":false, "td":"duas_pernas", "direct":true}, true)
	var neck := beat.merged({"type":"pega_pescoco", "side":0, "sub":"guilhotina", "pos":"chao", "direct":true}, true)
	var lock := neck.merged({"type":"fin", "lock":true, "top":1, "g":"guarda"}, true)
	state.merge({"pos":"chao", "gpos":"guarda", "guard":""}, true)
	_stage.set_direct_state(state)
	for event: Dictionary in [stuffed, neck, lock]:
		_stage.add_beat(event)
	_advance(48)
	_check(_stage._sub.get("lock", false) and _stage.st.top == 1, "guilhotina visível no primeiro ajuste")
	var squeeze := lock.merged({"type":"aperta", "n":1, "of":2}, true)
	_stage.add_beat(squeeze)
	_advance(38)
	_check(_stage._act.get("type", "aperta") == "aperta" and _stage._queue.is_empty() and _stage._sub.has("peak"), "primeiro aperto antes do segundo ajuste")
	_stage.add_beat(squeeze.merged({"n":2}, true))
	_stage.add_beat(lock.merged({"type":"escapa", "side":1}, true))
	_advance(50)
	_check(_stage.idle() and _stage._sub.is_empty(), "escape libera as mãos")
	state.pos = "solto"
	_stage.add_beat(beat.merged({"type":"levanta", "side":1, "direct":true}, true))
	_advance(70)
	var drop := beat.merged({"type": "queda", "side": 0, "top": 0, "pos": "chao", "g": "guarda",
		"dist": 2, "t": 2.0, "td": "duas_pernas", "ok": true, "direct": true}, true)
	state.merge({"pos": "chao", "gpos": "guarda", "guard": "guarda"}, true)
	_stage.set_direct_state(state)
	_stage.add_beat(drop)
	_advance(116)
	_check(_stage.st.pos == "chao" and not blue.plant and blue.pose.sit > 0.5, "queda e solo")
	_check(_stage.motion_cue().get("ground_cover", 0.0) > 0.96 and blue.pose.na_e > 105.0, "cobertura por baixo")
	await _capture("solo")
	state.merge({"top": 0, "guard": "enquadrar", "pressure": 0.45, "brace": 0.27}, true)
	_stage.set_direct_state(state)
	_advance(17)
	var support: Vector2 = _stage.motion_cue().ground_brace
	_check(support.y > 0.9 and support.x == 0.0 and _stage.motion_cue().ground_cover == 0.0, "enquadra sem somar guarda")
	_check(_stage._ikw["1:na"].tgt == "0:chest" and _stage._ikw["1:fa"].tgt == "0:hip", "antebraços em apoio")
	if spatial:
		_check(_view._floor.open[1].x > 0.71, "mão aberta no enquadramento 3D")
	await _capture("enquadrar")
	state.merge({"side": 0, "guard": "pesar"}, true)
	_stage.set_direct_state(state)
	_advance(17)
	support = _stage.motion_cue().ground_brace
	_check(support.x > 0.9 and support.y == 0.0 and _stage.st.top == 0, "transfere o peso sem mudar o controle")
	await _capture("pesar")
	state.top = 1
	_stage.set_direct_state(state)
	_advance(10)
	_check(_stage.motion_cue().ground_brace.is_zero_approx(), "não adianta a troca de posição do motor")
	var floor_pose := blue.pose.duplicate()
	_stage.set_spatial_view(not spatial)
	_check(blue.pose == floor_pose, "troca de câmera no solo")
	_stage.set_spatial_view(spatial)
	_stage._apply_frame(frame)
	_check(red.southpaw != spatial and blue.southpaw != spatial, "reprise preserva a base")
	_stage.set_direct_state({})
	_check(red.southpaw == spatial and blue.southpaw != spatial and _stage.direct_side() == -1, "devolve o controle")
	_check(not _stage.motion_cue().has("player"), "fim da guarda comandada")
	# A fita da TV atravessa o JSON da carreira sem depender dos quadros ao vivo.
	var engine := FightEngine.new()
	engine.setup(fa, fb, 1, false, w.rng, {"capture":true, "narrate":false})
	engine.begin_round()
	engine.set_control(0)
	for i in 2:
		engine.set_plan(i, engine.plans[i].merged({"base":1}, true))
	engine.direct_step(0.60, Vector2.ZERO, "trocar_base")
	engine.direct_step(0.07, Vector2.ZERO, "jab")
	var clips: Array = JSON.parse_string(JSON.stringify(engine.reel.pack()))
	var recorded: Dictionary = Reel.unpack(clips.front()).front()
	var bases: Array = recorded.get("stances", [])
	_check(recorded.k == "jab" and bases.size() == 2 and int(bases[0]) == 1 and int(bases[1]) == 0, "fita gravou a troca das duas bases")
	_stage.archive_clip = true
	_stage.add_beat(recorded)
	_advance(2)
	_check(red.southpaw != spatial and blue.southpaw == spatial and _stage.direct_side() < 0, "TV usa a base gravada sem ativar controle")
	_stage.set_spatial_view(not spatial)
	_check(red.southpaw == spatial and blue.southpaw != spatial, "trocar a câmera da TV conserva a base")
	_stage.set_spatial_view(spatial)
	_advance(40)
	var old := recorded.duplicate()
	old.erase("stances")
	_stage.add_beat(old)
	_advance(2)
	_check(red.southpaw == spatial and blue.southpaw != spatial and not fa.southpaw and fb.southpaw, "fita antiga volta à base da ficha")
	_advance(40)
	_stage.add_beat(recorded)
	_advance(40)
	engine.set_control(-1)
	engine.narrate = true
	engine._feint(0)
	var automatic: Dictionary = engine.beats.front()
	# Desde a 4.2 todo lance traz a base do motor. O que não pode ficar é a marca do controle direto.
	var held := [engine._stance(0), engine._stance(1)]
	_check(not automatic.has("direct") and automatic.get("stances", []) == held, "fita automática mantém o formato")
	_stage.add_beat(automatic)
	_advance(2)
	_check(red.southpaw == ((int(held[0]) == 1) != spatial) and blue.southpaw == ((int(held[1]) == 1) != spatial), "lance automático após base manual")
	print("%s: longa %.2f, curta %.2f, jab %d quadros" % [_mode, far, near, contact])
	shown.queue_free()
	await process_frame
	return true


## O apoio traseiro invertia na extensão do jab, entre os quadros 12 e 17
## desta troca. Conferir a orientação da malha, já com o pivô e a flexão.
func _jab_pivot() -> void:
	const STEP := 1.0 / 24.0
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w, "M77", 70, 0, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 70, 0, false, "USA")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1042
	var sim := FightEngine.new()
	sim.setup(a, b, 3, false, rng, {"narrate": true})
	sim.begin_round()
	sim.set_control(0)
	var stage := RoundTV.new()
	stage.setup(w, a, b)
	stage.time_scale = 1.0
	stage.intro = false
	stage.custom_minimum_size = Vector2.ZERO
	stage.size = Vector2(1152, 648)
	var view := FightView3D.new()
	view.setup(stage)
	view.size = stage.size
	root.add_child(view)
	view.set_process(false)
	stage.set_process(false)
	await process_frame
	var index := 0
	var tested := 0
	var knees := 0
	var palms := 0
	var commands := {9:"jab", 26:"direto", 43:"gancho", 74:"chute_baixo"}
	# A tela da luta segura o comando até os dois saírem do canto (4.62). A troca desta prova é de perto: sem a espera o
	# jab, o direto e o gancho saíam com os dois ainda atravessando a lona.
	for beat: Dictionary in sim.beats:
		stage.add_beat(beat)
		index += 1
	var wait := 0
	while wait == 0 or stage.holding() and wait < 240:
		stage._process(STEP)
		view._process(STEP)
		wait += 1
	for frame in 77:
		var travel := Vector2(1.0 if frame < 44 else 0.0, -0.8 if frame in range(57, 75) else 0.0)
		sim.direct_step(STEP, travel, commands.get(frame, ""))
		stage.set_direct_state(sim.direct_state())
		for i in 2:
			stage.stamina[i] = float(sim.s[i].st)
		while index < sim.beats.size():
			var beat: Dictionary = sim.beats[index]
			if float(beat.get("cue", beat.t)) > sim.t:
				break
			stage.add_beat(beat)
			index += 1
		stage._process(STEP)
		view._process(STEP)
		var cue := stage.motion_cue()
		if cue.get("type") == "queda" and cue.td == "single" and cue.side == 1:
			var attacker: Skeleton3D = view._figs[1].body.skel
			var unit := float(view._figs[1].joints.U)
			var hips: Vector3 = view._figs[0].frame_hip
			for side in 2:
				var knee := attacker.get_bone_pose_position(Body3D.side_bone(side, Body3D.P_SHIN))
				var heel := attacker.get_bone_pose_position(Body3D.side_bone(side, Body3D.P_FOOT))
				var toes := attacker.get_bone_pose_position(Human3D.B_BALL + side)
				var forward := (toes-heel).normalized().x*(stage.rigs[1] as Rig2D).dir
				_check(toes.y >= -0.02*unit and forward > 0.2, "antepé invertido na queda no quadro %d" % frame)
				if knee.y < 0.44*unit:
					_check(knee.y >= 0.25*unit and heel.y >= 0.34*unit and toes.y >= -0.01*unit,
						"canela atravessou a lona no quadro %d" % frame)
					knees += 1
				if cue.p > 0.36 and cue.p < 0.79:
					var wrist := attacker.get_bone_pose_position(Human3D.B_HAND + side)
					_check(absf(wrist.z - hips.z) > 0.73*unit, "luva dentro do quadril no quadro %d" % frame)
					palms += 1
		if frame < 12 or stage.motion_cue().get("k") != "jab":
			continue
		var rig: Rig2D = stage.rigs[0]
		var side := 0 if (rig.rear() == "n") == (rig.dir > 0.0) else 1
		var body: Human3D = view._figs[0].body
		var foot := body.skel.get_bone_pose(Body3D.side_bone(side, Body3D.P_FOOT))
		var ball := body.skel.get_bone_pose(Human3D.B_BALL + side)
		_check(foot.basis.y.x * rig.dir > 0.0 and ball.basis.y.x * rig.dir > 0.0 and foot.basis.x.y > 0.0,
			"apoio traseiro invertido no quadro %d do jab" % frame)
		tested += 1
	_check(tested >= 4, "jab em movimento reproduzido")
	_check(knees >= 8 and palms >= 16, "entrada baixa reproduzida")
	print("Jab 3D · %d quadros com apoio conferido" % tested)
	print("Queda defendida · %d apoios no joelho e %d posições de luva" % [knees, palms])
	view.queue_free()
	await process_frame
