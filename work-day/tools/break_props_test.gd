extends Node
## --headless -- --tool=break_props_test
## Com renderizador use --photos --out=/tmp/pausas para os contatos e a tragada.
const B = preload("res://scripts/actors/body/bones.gd")
var checks := 0
var failures := 0
var out := ""
var cam: Camera3D


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)


func _ready() -> void:
	if "--photos" in OS.get_cmdline_user_args():
		out = "user://pausas"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--out="):
				out = arg.trim_prefix("--out=")
		DirAccess.make_dir_recursive_absolute(out)
	HumanBuilder.warm_up()
	for i in ([1] if out else [0,1,2]):
		var s := OfficeSim.new()
		s.setup(["advocacia","agencia","atendimento"][i], "f" if i == 0 else "m", 78)
		s.boss.merge({"pos":Vector3(5.0,0,4.35), "yaw":PI*0.5, "pose":"em_pe","sentado":false, "moving":false}, true)
		var w := Worker.new()
		add_child(w)
		w.is_boss = true
		w.sim = s
		w._common()
		w.head_h = [1.55,1.74,1.95][i]
		var appearance: Dictionary = s.boss.aparencia.duplicate()
		appearance.merge({"sexo":s.boss.sexo,"altura":w.head_h,"idade":38},true)
		w.body = HumanBuilder.instantiate(appearance)
		w.add_child(w.body)
		w.anim = HumanAnimator.new()
		w.anim.setup(w.body.get_node("esqueleto"), w.body.get_meta("j"), 4241 + i)
		if out:
			_office(s)
		_camera(w)
		w.tick(0,0)
		for kind in ["smoke","beer","water","coffee","snack"]:
			await _sample(w, kind)
		if not out:
			_live(w)
		Worker.view_cam = null
		w.queue_free()
		await get_tree().process_frame
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	print("PAUSAS | verificações ",checks," | falhas ",failures)
	get_tree().quit(1 if failures else 0)


func _sample(w: Worker, kind: String) -> void:
	var s := w.sim
	var a := w.anim
	var m := a.break_motion
	var p := w._break_props
	var sk := a.sk
	var max_step := 0.0
	var max_lift := 0.0
	var near := [INF,INF]
	var last := Vector3.INF
	var puff := false
	var glow := 0.0
	var angle := 0.0
	var pinch := 0.0
	var size := Vector3.ZERO
	var jaw := 0.0
	var label := "%s %.2fm " % [kind, a.H]
	s.boss.task = {"acao":"break_time","kind":kind,"progress":0.0}
	s.boss.coffee = {"tipo":"cafe"}
	for frame in 361:
		var t := frame/360.0
		s.boss.task.progress = t
		w.tick(1.0/60.0,1.0/60.0)
		if frame == 0:
			_check(a.lod == 0 and w._pose == "break_time" and p.item.visible and p.item.mesh.get_surface_count() > 0, label + "objeto")
			_check(not a.office_cup and w._prop_node == null and not s.boss.coffee.is_empty(), label + "mão livre")
			size = p.level.scale
		var mouth: Vector3 = sk.get_bone_global_pose(B.CABECA) * a.j.mouth_anchor
		var rim := p.item.transform * m.contact
		var cycle := 0 if t < 0.5 else 1
		near[cycle] = minf(near[cycle], rim.distance_to(mouth))
		max_lift = maxf(max_lift, rim.y)
		if frame > 20:
			max_step = maxf(max_step, last.distance_to(rim))
		last = rim
		angle = maxf(angle, absf(p.item.rotation.x))
		jaw = maxf(jaw, sk.get_bone_pose_rotation(B.MANDIBULA).get_angle())
		if m.exhale > 0.5 and p.vapor.visible:
			puff = puff or p.vapor.multimesh.visible_instance_count > 18
		if kind == "smoke":
			glow = maxf(glow, p._glow.emission_energy_multiplier)
			if m.lift > 0.99:
				var fingers := sk.get_bone_global_pose(B.finger(-1,1,2)).origin.lerp(sk.get_bone_global_pose(B.finger(-1,2,2)).origin,0.5)
				pinch = maxf(pinch, fingers.distance_to(p.item.transform * m.PINCH))
		if frame == 150:
			var hold := p.item.transform
			var clouds := p.vapor.multimesh.visible_instance_count if p.vapor else 0
			w.tick(0,0)
			_check(hold.is_equal_approx(p.item.transform), label + "posição durante pausa")
			if p.vapor:
				_check(clouds == p.vapor.multimesh.visible_instance_count, label + "pausa no vapor")
		if out and (frame == (71 if kind == "snack" else 84) or (kind == "smoke" and frame == 160)):
			await _capture(kind + ("_exhale" if frame == 160 else ""))
	print(label, "distâncias mm ", near[0]*1000, " ", near[1]*1000, " passo ", max_step*1000, " dedos ", pinch*1000)
	_check(near[0] < 0.014 and near[1] < 0.014 and max_lift > a.H * 0.85, label + "dois contatos com lábios")
	_check(max_step < 0.04, label + "movimento contínuo")
	_check(jaw > 0.05, label + "mandíbula")
	match kind:
		"smoke":
			_check(puff and glow > 4.0 and p.level.scale.z < size.z, label + "fumaça, brasa e queima")
			_check(pinch < 0.014, label + "filtro entre dedos")
		"snack":
			_check(p.level.scale.y < size.y * 0.2 and jaw > 0.18, label + "mordida")
		"coffee":
			_check(p.vapor.visible and p.level.position.y < 0.0, label + "vapor e nível")
		"water":
			_check(angle > 1.0 and p.level.scale.y < size.y * 0.2, label + "garrafa")
		"beer":
			_check(angle > 0.8, label + "inclinação da lata")
	s.boss.task = {}
	s.boss.coffee = {}
	w.tick(0.32,0.32)
	_check(not p.item.visible and (p.vapor == null or not p.vapor.visible), label + "limpeza")


func _live(w: Worker) -> void:
	var s := w.sim
	s.boss.pos = s.layout.room_center("O")
	s.hour = 12.4
	w._display_ready = false
	w.tick(0,0)
	for kind in ["smoke","beer","coffee","water","snack"]:
		var reason := s.breaks.start(kind, "quiet")
		_check(reason == "", kind + " início pela simulação " + reason)
		if reason:
			continue
		var elapsed := float(s.breaks.data.items[kind].minutes) * 0.22
		s.tick(elapsed)
		w.tick(elapsed * 1.5, 0.1)
		var m := w.anim.break_motion
		_check(m.kind == kind and is_equal_approx(m.progress, 0.22) and m.lift > 0.99, kind + " primeiro contato no tempo do jogo")
		s.breaks.cancel()
		w.tick(0.36,0.36)
		_check(not w._break_props.item.visible and w._pose == "em_pe", kind + " cancelado")


func _office(s: OfficeSim) -> void:
	var office := OfficeBuilder.new()
	add_child(office)
	office.build(s.layout, {"empresa_nome":s.company.nome, "andar":11})
	office.set_daylight(11.5)
	office.set_lights_on(true)
	CameraRig.cutaway_enabled = false
	RenderingServer.global_shader_parameter_set("cv_cut_height", s.layout.height + 1.0)


func _camera(w: Worker) -> void:
	cam = Camera3D.new()
	add_child(cam)
	cam.fov = 36
	cam.make_current()
	Worker.view_cam = cam
	var anchor: Vector3 = w.sim.boss.pos + Vector3(0.114, w.anim.H * 0.835, 0)
	cam.position = anchor + Vector3(0.68, 0.088, 0.83)
	cam.look_at(anchor)


func _capture(what: String) -> void:
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(out + "/" + what + ".png") == OK, "Foto " + what)
