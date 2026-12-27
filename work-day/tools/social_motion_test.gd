extends Node
## --headless -- --tool=social_motion_test testa gestos e o contrato da simulação.
## Em Vulkan -- --tool=social_motion_test --record --out=/tmp/gestos
## grava um convite da simulação com a câmera dentro da sala da diretoria.

const B = preload("res://scripts/actors/body/bones.gd")
const FPS := 12
const FRAMES := 5 # atualizações de esqueleto entre dois quadros da gravação
const DT := 1.0 / (FPS * FRAMES)
var sim := OfficeSim.new()
var boss := Worker.new()
var employee := Worker.new()
var e: Employee
var out := "user://gestos"
var checks := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var record := "--record" in args
	var capture := record or "--photos" in args
	for arg in args:
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if capture and DisplayServer.get_name() == "headless":
		push_error("A captura exige imagem")
		get_tree().quit(1)
		return
	sim.setup("agencia", "m", 78)
	sim._next_check = INF
	e = sim.by_id.camila
	e.status = "presente"
	e.moving = false
	e.pos = Vector3(5.61, 0.0, 4.35)
	e.yaw = -PI * 0.5
	e.pose = "em_pe"
	e.slot = {}
	e.atracao_chefe = 0.9
	e.vida.estado_civil = "solteiro"
	e.recusou = false
	e.estado.merge({"simpatia":90.0, "respeito":85.0, "medo":5.0, "estresse":15.0}, true)
	sim.boss.merge({"pos":Vector3(4.39, 0.0, 4.35), "pose":"em_pe", "sentado":false, "yaw":PI * 0.5}, true)
	boss.setup_boss(sim)
	employee.setup_employee(e, sim)
	add_child(boss)
	add_child(employee)
	var deadline := Time.get_ticks_msec() + 90000
	while not boss.ready_body() or not employee.ready_body():
		_tick(0.0)
		if Time.get_ticks_msec() > deadline:
			push_error("Tempo esgotado ao montar corpos")
			get_tree().quit(1)
			return
		await get_tree().process_frame
	if capture:
		_camera()
		DirAccess.make_dir_recursive_absolute(out)
	await _actual_invite(capture, record)
	if not capture:
		_expressions()
		await _peers()
	else:
		Worker.view_cam = null
		for node: Node in get_children():
			node.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("GESTOS | verificações ", checks, " | falhas ", failed)
	get_tree().quit(1 if failed else 0)


func _tick(delta: float) -> void:
	boss.tick(delta, delta)
	employee.tick(delta, delta)


func _camera() -> void:
	var office := OfficeBuilder.new()
	add_child(office)
	office.build(sim.layout, {"empresa_nome": sim.company.nome, "andar": 11})
	office.set_daylight(10.5)
	office.set_lights_on(true)
	CameraRig.cutaway_enabled = false
	RenderingServer.global_shader_parameter_set("cv_cut_height", sim.layout.height + 1.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 35
	cam.near = 0.04
	cam.position = Vector3(4.79, 1.47, 6.55)
	cam.look_at(Vector3(5.0, 1.33, 4.35))
	cam.make_current()
	Worker.view_cam = cam


func _actual_invite(capture: bool, record: bool) -> void:
	_check(sim.boss_act(e.id, "sair_junto").is_empty(), "convite pela ação do jogo")
	for w: Worker in [boss, employee]:
		var sk := w.anim.sk
		var back := sk.get_bone_global_pose(B.PEITO).basis.get_euler().x
		_check(absf(back) < 0.23, "tronco sem arqueamento na entrada")
	var offer := sim.encounter("boss")
	_check(not offer.is_empty(), "existe encontro do chefe e funcionário")
	if offer.is_empty():
		return
	_check(offer.mood == "warm", "convite com interesse recíproco")
	var duration := float(offer.duration) * 1.5
	print("Convite ", offer.kind, " / ", offer.mood, " / ", duration, " s")
	var positions := [sim.boss.pos, e.pos]
	var spoke := [false, false]
	var start := sim.abs_min
	var frames := ceili(duration * FPS)
	for frame in frames:
		for i in FRAMES:
			sim.tick(DT / 1.5)
			_tick(DT)
		if sim.abs_min - start < float(offer.duration) - 0.05:
			_check(boss.anim.talking != employee.anim.talking, "um locutor no quadro %d" % frame)
			spoke[0] = spoke[0] or boss.anim.talking
			spoke[1] = spoke[1] or employee.anim.talking
			_check(positions == [sim.boss.pos, e.pos], "gesto respeita a reserva de posição")
		if capture and (record or frame in [7, int(0.4 * frames) + 6, int(0.4 * frames) + 12]):
			boss._bubble.hide()
			employee._bubble.hide()
			await RenderingServer.frame_post_draw
			var path := out.path_join("gesture_%04d.png" % frame)
			_check(get_viewport().get_texture().get_image().save_png(path) == OK, "gravou " + path)
	_check(spoke == [true, true], "pergunta e resposta")
	if capture:
		print("Captura ", out, " a ", FPS, " fps")
		return
	sim.tick(0.05)
	for i in 30:
		_tick(DT)
	_check(boss.anim.encounter.weight == 0.0 and employee.anim.encounter.weight == 0.0, "fim sem gesto residual")


func _sample_motion(kind: String, mood: String, seconds: float) -> void:
	for w: Worker in [boss, employee]:
		var other: Worker = employee if w == boss else boss
		var delta := other.global_position - w.global_position
		w.chat_performance = {"kind":kind, "mood":mood, "role":"lead" if w == boss else "reply",
			"other":e.id if w == boss else "boss", "position":other.global_position, "yaw":atan2(delta.x, delta.z),
			"elapsed":seconds / 1.5, "since":sim.abs_min, "duration":3.0, "speaking":(w == boss) == (seconds < 1.8)}
	_tick(DT)


func _expressions() -> void:
	e.moving = false
	e.pose = "em_pe"
	e.yaw = -PI * 0.5
	e.slot.clear()
	e.phase = ""
	e.fala = ""
	e.talking = false
	sim.boss.pose = "em_pe"
	var before := [e.memoria, e.pos, e.estado, sim.boss.pos].duplicate(true)
	var unique := {}
	var hands := [B.MAO_D, B.MAO_E]
	for pair in [["flertar","warm"], ["sair_junto","warm"], ["sair_junto","boundary"], ["peer_friend","friendly"],
			["bond_invite","hesitant"], ["peer_conflict","tense"], ["peer_support","support"], ["chat","neutral"]]:
		var max_step := 0.0
		var prev := {}
		var min_distance := 2.0
		var a := employee.anim
		var b := boss.anim
		for i in range(271):
			_sample_motion(pair[0], pair[1], DT * i)
			if i > 25 and i < 243:
				for joint: int in hands:
					var pos := (a.sk.global_transform * a.sk.get_bone_global_pose(joint)).origin
					for other: int in hands:
						var target := (b.sk.global_transform * b.sk.get_bone_global_pose(other)).origin
						min_distance = minf(min_distance, pos.distance_to(target))
					if prev.has(joint):
						max_step = maxf(max_step, pos.distance_to(prev[joint]))
					prev[joint] = pos
			if i == 143:
				var card := []
				for bone: int in [B.CABECA, B.PEITO, B.MAO_E, B.MAO_D]:
					card.append(a.sk.get_bone_pose_rotation(bone).get_euler().snapped(Vector3.ONE * 0.05))
				unique[card] = true
				_check(a.encounter.reply and not b.encounter.reply and a.talking and not b.talking, "turno da resposta")
				_check(a.sk.get_bone_pose_rotation(B.finger(1, 3, 1)).angle_to(Quaternion.IDENTITY) > 0.01, "flexão de falanges")
				if pair[1] in ["tense", "boundary"]:
					var hand: int = a.encounter._hand
					var wrist := a.sk.get_bone_global_pose(B.MAO_E if hand == 1 else B.MAO_D)
					# A palma olha na direção em que os dedos se dobram.
					var curl_axis: Vector3 = -hand * a._hand_a[0 if hand == 1 else 1]
					var toward_palm := wrist.basis * curl_axis.cross(Vector3.DOWN)
					_check(toward_palm.z > 0.35, "palma para fora")
					_check(a.emo.sorriso < 0.0 and a.emo.franze > 0.3, "limite sem sorriso")
				if pair[1] == "warm":
					_check(a.emo.sorriso > 0.55 and b.emo.sorriso > 0.55, "interesse recíproco")
		print(pair, " | menor distância ", snappedf(min_distance, 0.001), " m | maior passo ", snappedf(max_step, 0.001), " m")
		_check(min_distance > 0.22, "preserva espaço pessoal")
		_check(max_step < 0.105, "mão sem salto entre quadros")
	_check(unique.size() == 8, "oito reações distintas")
	e.pose = "sentado_mesa"
	e.yaw = 0.0
	for i in 132:
		_sample_motion("chat", "neutral", i * DT)
	_check(employee.anim._cur_root.y < -0.22 and employee.anim.encounter.pitch < -5.0, "assento e olhar para cima")
	_check(boss.anim.encounter.pitch > 5.0, "chefe olha para a pessoa sentada")
	e.moving = true
	e.pose = "andar"
	e.fala = "Teste"
	e.fala_ate = sim.abs_min + 5.0
	for i in 45:
		_sample_motion("chat", "friendly", i * DT)
	_check(e.moving and e.pose == "andar" and employee.anim.pose == "conversar", "chat pausa só a caminhada visual")
	_check(not employee.anim.talking and not employee._bubble.visible, "fala anterior silenciosa durante o chat")
	for w: Worker in [boss, employee]:
		w.chat_performance = {}
	for i in 30:
		_tick(DT)
	_check(employee.anim.pose == "andar", "retoma caminhada ao fechar o chat")
	_check(before == [e.memoria, e.pos, e.estado, sim.boss.pos], "a animação não controla a simulação")



func _peers() -> void:
	var partner: Employee = sim.by_id.renata
	var coworker := Worker.new()
	partner.status = "presente"
	partner.pos = e.pos - Vector3.RIGHT * 1.25
	partner.yaw = PI * 0.5
	partner.moving = false
	partner.slot.clear()
	partner.pose = "conversar"
	partner.talking = true
	partner.mente["peer_plan"] = {"other":e.id, "kind":"peer_support", "until":sim.abs_min + 5.0}
	partner.mente.erase("listener")
	e.status = "presente"
	e.moving = false
	e.pose = "conversar"
	e.talking = true
	e.yaw = -PI * 0.5
	e.mente["listener"] = partner.id
	e.rel(partner.id).amizade = 40.0
	e.estado.estresse = 76.0
	coworker.setup_employee(partner, sim)
	add_child(coworker)
	var deadline := Time.get_ticks_msec() + 90000
	while not coworker.ready_body() and Time.get_ticks_msec() < deadline:
		coworker.tick(0.0, 0.0)
		await get_tree().process_frame
	_check(coworker.ready_body(), "modelo de colega")
	if not coworker.ready_body():
		return
	var first := sim.social.begin(partner, e, sim.day, sim.abs_min, "", 0.0)
	_check(not first.is_empty(), "início da conversa entre colegas")
	var answer := false
	for step in 370:
		sim.abs_min += DT / 1.5
		var turn := sim.social.advance(partner, e, sim.day, sim.abs_min)
		if not turn.is_empty():
			answer = true
		coworker.tick(DT, DT)
		employee.tick(DT, DT)
		if step == 60:
			_check(coworker.anim.talking and not employee.anim.talking, "colega inicia e outra pessoa ouve")
			_check(employee.anim.encounter.mood == "support", "apoio reconhecido pela animação")
		if step == 246:
			_check(answer and employee.anim.talking and not coworker.anim.talking, "escuta troca com a resposta")
			_check(employee.anim.encounter.weight > 0.98 and coworker.anim.encounter.weight > 0.98, "reações do encontro autônomo")
	_check(absf(employee.anim.encounter.elapsed - coworker.anim.encounter.elapsed) < 0.02, "mesma fase para ambos")
