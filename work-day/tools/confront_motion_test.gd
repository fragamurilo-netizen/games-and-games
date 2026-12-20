extends Node
## --tool=confront_motion_test
## Em Vulkan use --photos --out=/tmp/work-day-confront
## Com --record, cada sexto quadro de punch compõe a tomada a 10 fps.
const B = preload("res://scripts/actors/body/bones.gd")
var checks := 0
var failures := 0
var photos := false
var record := false
var out := "user://confront"
var boss := Worker.new()
var peer := Worker.new()
var sim: OfficeSim
var e: Employee


func _check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(title)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--record":
			record = true
			photos = true
		if arg == "--photos":
			photos = true
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var initial := OfficeSim.new()
	initial.setup("agencia","m",78)
	boss.setup_boss(initial)
	peer.setup_employee(initial.by_id.camila,initial)
	add_child(boss)
	add_child(peer)
	while not boss.ready_body() or not peer.ready_body():
		boss.tick(0,0)
		peer.tick(0,0)
		await get_tree().process_frame
	if photos:
		DirAccess.make_dir_recursive_absolute(out)
		_camera(initial)
		await _run("shoot","critical")
		await _run("punch","hurt",true)
		await _run("prank","humiliated")
	else:
		await _run("punch","hurt",true)
		await _run("punch","critical")
		await _run("punch","miss")
		await _run("shoot","critical")
		await _run("shoot","fatal")
		await _run("shoot","miss")
		await _run("shoot","hurt")
		await _run("shoot","critical",false,true)
		await _run("prank","humiliated")
		await _run("prank","miss")
		_witness()
	Worker.view_cam = null
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("CONFRONTO VISUAL | verificações ",checks," | falhas ",failures)
	get_tree().quit(1 if failures else 0)


func _camera(initial: OfficeSim) -> void:
	var office := OfficeBuilder.new()
	add_child(office)
	office.build(initial.layout, {"empresa_nome":initial.company.nome, "andar":11})
	office.set_daylight(10.5)
	office.set_lights_on(true)
	CameraRig.cutaway_enabled = false
	RenderingServer.global_shader_parameter_set("cv_cut_height", initial.layout.height + 1.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 55
	cam.position = Vector3(5.16,1.36,6.54)
	cam.look_at(Vector3(5.12,0.972,4.35))
	cam.make_current()
	Worker.view_cam = cam


func _start(id: String, outcome: String, counter: bool, seated: bool) -> bool:
	sim = OfficeSim.new()
	sim.setup("agencia","m",78)
	sim._next_check = INF
	e = sim.by_id.camila
	e.status = "presente"
	e.moving = false
	e.slot = {}
	e.pose = "sentado" if seated else "em_pe"
	e.yaw = -PI*0.5
	var gap: float = {"shoot":1.75,"punch":0.78,"prank":1.21}[id]
	e.pos = Vector3(5.0 + gap*0.5,0,4.35)
	sim.boss.merge({"pos":Vector3(5.0 - gap*0.5,0,4.35),"pose":"em_pe","sentado":false,"yaw":PI*0.5},true)
	var scene := sim.confrontation
	for k in range(1,2000):
		scene._rng.seed = k
		var roll := scene._resolve(scene._index[id],e,seated)
		if roll.outcome == outcome and roll.counter == counter and (not counter or roll.wound):
			scene._rng.seed = k
			break
	var reason := scene.start(id,e.id)
	if reason != "" or scene.active.is_empty():
		print("Falha de cenário ",reason, " / ",sim.boss.task)
		return false
	peer.emp = e
	for w: Worker in [boss,peer]:
		w.sim = sim
		w._incident_fx.clear()
		w._display_ready = false
		w.tick(0.02,0.02)
	return scene.active.outcome == outcome and scene.active.counter == counter


func _run(id: String,outcome: String,counter := false,seated := false) -> void:
	var label := id + " " + outcome + (" sentado " if seated else " em pé ")
	var ok := _start(id,outcome,counter,seated)
	_check(ok,label+"início")
	if not ok:
		return
	var active := sim.confrontation.active
	var start := sim.abs_min
	var severe := outcome in ["critical","fatal"]
	var blood := outcome in ["critical","fatal","hurt"]
	var shown := false
	var covered := false
	var hit := false
	var countered := false
	var valid := true
	var lowest := 1.0
	var ankle := 1.0
	var hand_gap := INF
	var peak := 0.0
	var rest := 0.0
	var fx := boss._incident_fx
	var wound := peer._incident_fx
	var fist := boss.anim.sk.get_bone_pose_rotation(B.BRACO_D)
	var dt := 1.0/60.0
	var trigger := roundi(90.0*float(active.impact))
	var duration := roundi(float(active.duration)*90.0)
	for frame in range(1,duration+21):
		sim.tick(dt/1.5)
		boss.tick(dt,dt)
		peer.tick(dt,dt)
		if frame <= duration:
			if fx.flash != null and fx.flash.visible:
				shown = true
			if fx.cover != null and fx.splash.visible:
				covered = true
				valid = valid and fx.cover.visible and fx.cover._quad.visible
			if wound.drops != null:
				hit = true
			if fx.drops != null:
				countered = true
			if sim.abs_min - start < float(active.impact):
				valid = valid and not hit
			peak = maxf(peak, fist.angle_to(boss.anim.sk.get_bone_pose_rotation(B.BRACO_D)))
			for joint: int in [B.MAO_D,B.CABECA,B.PEITO,B.RAIZ,B.PE_E]:
				valid = valid and boss.anim.sk.get_bone_global_pose(joint).is_finite() and peer.anim.sk.get_bone_global_pose(joint).is_finite()
		if id == "punch" and frame < duration:
			for foot: int in [B.PE_E,B.PE_D]:
				ankle = minf(ankle,boss.anim.sk.get_bone_global_pose(foot).origin.y)
		if frame >= trigger and severe and not seated:
			for bone: int in [B.PE_D, B.PE_E, B.CABECA, B.MAO_E, B.MAO_D, B.CANELA_E, B.CANELA_D]:
				lowest = minf(lowest,peer.anim.sk.get_bone_global_pose(bone).origin.y)
		if id == "punch" and frame == trigger:
			var hand := boss.anim.sk.global_transform * boss.anim.sk.get_bone_global_pose(B.MAO_D) * Vector3(0.025,-0.099,0)
			var face := peer.anim.sk.global_transform * peer.anim.sk.get_bone_global_pose(B.CABECA) * Vector3(0,0.083,0.081)
			hand_gap = hand.distance_to(face)
		if frame == trigger+8:
			var hand := boss.anim.sk.get_bone_pose_rotation(B.MAO_D)
			boss.tick(0,0)
			_check(hand.angle_to(boss.anim.sk.get_bone_pose_rotation(B.MAO_D)) < 0.002,label+"pausa")
		if photos and ((record and counter and frame%6 == 0) or frame in [trigger-8,trigger+4,trigger+16] or (counter and frame == roundi(active.counter_at*90.0)+6) or (severe and frame == trigger+86)):
			boss._bubble.hide()
			peer._bubble.hide()
			if frame == trigger-8:
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var path := out.path_join("%s_%03d.png" % [id,frame])
			_check(get_viewport().get_texture().get_image().save_png(path)==OK,"captura")
			print(path)
	rest = peer.anim.sk.get_bone_global_pose(B.RAIZ).origin.y
	if severe and not seated:
		_check(lowest > 0.022,label+"altura durante a queda")
	if id == "punch":
		_check(ankle > 0.035,label+"sola da chefia no piso")
		_check(hand_gap > 0.20 if outcome == "miss" else hand_gap < 0.11,label+"alcance do punho")
	_check(valid and peak > 0.19,label+"movimento e cronologia")
	_check(shown == (id == "shoot"),label+"clarão")
	_check(covered == (id == "prank"),label+"censura")
	_check(hit == blood and countered == counter,label+"impactos")
	_check(not counter or boss.anim.limp>0.0,label+"revide")
	_check(fx.prop == null and fx.cover == null and fx.splash == null,label+"objetos guardados")
	if severe:
		_check(peer.anim.confront.fallen and wound.pool != null and wound.pool.visible,label+"permanece até o socorro")
		_check(rest > 0.32 if seated else rest < 0.20, label+"altura")
		e.status = "hospital"
		peer.tick(0.05,0.05)
		_check(not wound.active() and not peer.visible,label+"retirada")
	else:
		sim.abs_min += 8.0
		peer.tick(0.1,0.1)
		boss.tick(0.1,0.1)
		_check(not wound.active() and not fx.active(),label+"limpeza")
	if id == "punch":
		print(label, "punho ",snappedf(hand_gap,0.01)," m | tornozelo ",snappedf(ankle,0.01)," m")
	print(label,"quadril ",snappedf(rest,0.01)," m | amplitude ",snappedf(peak,0.01)," | falhas ",failures)
	if not photos:
		await get_tree().process_frame


func _witness() -> void:
	if not _start("shoot","miss",false,false):
		_check(false,"início com testemunha")
		return
	var witness: Employee = sim.staff[0] if sim.staff[0] != e else sim.staff[1]
	witness.status = "presente"
	witness.moving = false
	witness.pos = Vector3(6.31,0,3.81)
	witness.pose = "em_pe"
	witness.yaw = -0.58
	witness.ocupado_chefe = true
	peer.emp = witness
	peer._display_ready = false
	peer.tick(0.016,0.016)
	var hand := peer.anim.sk.get_bone_pose_rotation(B.BRACO_D)
	for i in 23:
		sim.tick(0.05)
		peer.tick(0.075,0.075)
	_check(sim.confrontation.active.witnesses.has(witness.id),"visão da testemunha")
	_check(peer.anim.confront.role == "audience" and peer.anim.confront.weight > 0.85,"reação da testemunha")
	_check(peer.anim.sk.get_bone_pose_rotation(B.BRACO_D).angle_to(hand) > 0.35,"testemunha protege o rosto")
	_check(not peer._incident_fx.active(),"testemunha sem ferimentos")
