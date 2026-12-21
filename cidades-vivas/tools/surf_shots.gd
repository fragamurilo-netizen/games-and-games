extends Node3D
## Reproduz a onda mais longa de ride_test com o mesmo relógio da água e a pose do Player.
## godot --path . -- --tool=surf_shots --out=/tmp/surfe [--serie]
## Os quadros da série são amostras de 15 Hz da manobra de 30 Hz.

const DT := 1.0 / 30.0
var _out := "/tmp/surfe"
var _frames: Array[Dictionary] = []
var _best := 0
var _duration := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	_run.call_deferred()


func _record(oc: Ocean, ride: SurfRide) -> void:
	var span := float(ride.ride_info().get("t", 0.0)) if ride.state == SurfRide.STAND else 0.0
	if span > _duration:
		_duration = span
		_best = _frames.size()
	_frames.append({"time": oc.t, "board": ride.board.global_transform, "body": ride.rider_xform(),
			"pose": ride.rider_pose(), "lean": rad_to_deg(ride.lean), "low": ride.crouch,
			"phase": ride.push_phase, "span": span, "wakes": oc.wakes.duplicate(),
			"axis": oc._wake_axis.duplicate(), "count": oc._wake_count})


func _run() -> void:
	Clock.paused = true
	var sky := SkyRig.new()
	sky.fixed_hour = 15.0
	add_child(sky)
	var city := CityBuilder.build(DB.cities[DB.cfg("cidade_inicial", "porto_aurora")], self)
	var oc := city.ocean
	oc.set_process(false)
	oc.set_condition("agitado")
	# O maior enquadramento só usa os 40 m centrais. Preserve todos os
	# vértices visíveis, sem processar o horizonte a cada quadro da série.
	oc.near.mesh = Ocean._lod_mesh(oc.near_size * 0.5, oc.near_step, Ocean.COARSE, 48.0, true)
	var board := Vehicle.new()
	board.setup(DB.vehicles["prancha_fun"], Color.WHITE)
	add_child(board)
	board.set_physics_process(false)
	var pilot := preload("res://tools/ride_test.gd").new()
	var result := pilot._auto_surf(oc, board, SurfRide.new(), DT, -55.0, false, _record)
	pilot.free()
	print("Surfe no mar agitado · ", result)
	if _duration < 3.0 or _best >= _frames.size():
		printerr("Faltou uma onda com pelo menos 3 segundos em pé")
		get_tree().quit(1)
		return
	var first := maxi(0, _best - roundi(_duration / DT))
	var outfit: Dictionary = preload("res://tools/preview_people.gd").PEOPLE[8].duplicate()
	outfit.merge({"blusa":"camisa_banho", "cor_blusa":"#ed542c", "calca":"bermuda_banho",
			"cor_calca":"#162d48", "calcado":"descalco", "chinelo":false}, true)
	var body := HumanBuilder.instantiate(outfit)
	add_child(body)
	Swimmer.apply_wet(body, 1.0, 2.0)
	var anim := HumanAnimator.new()
	anim.setup(body.get_node("esqueleto"), body.get_meta("j"), 1)
	var rig := CameraRig.new()
	add_child(rig)
	rig.set_process(false)
	rig.distance = 120.0
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_out)
	# Tempo relativo ao início do drop, tamanho do quadro, giro e inclinação.
	var shots := [["remada", -0.55, 8.0, -132.0, -28.0], ["drop", 0.4, 6.0, 150.0, -21.0],
			["parede", 1.4, 8.0, -150.0, -25.0], ["crista", 2.7, 10.0, 175.0, -16.0],
			["serie", _duration * 0.65, 22.0, 147.0, -31.0], ["linha", _duration * 0.8, 6.0, -120.0, -19.0]]
	if "--serie" in OS.get_cmdline_user_args():
		var begin := maxi(first - 27, 0)
		for i in range(begin, _best + 1, 2):
			shots.append(["onda_%04d" % ((i - begin) >> 1), (i - first) * DT, 6.7, 131.0, -20.0])
	for shot in shots:
		var sequence := String(shot[0]).begins_with("onda_")
		var frame := _frames[clampi(first + roundi(float(shot[1]) / DT), 0, _best)]
		board.global_transform = frame.board
		body.global_transform = frame.body
		anim.ride_lean = frame.lean
		anim.ride_crouch = frame.low
		anim.push_phase = frame.phase
		anim.set_pose(frame.pose, 0.22 if sequence and shot[0] != "onda_0000" else 0.01)
		for i in (2 if sequence else 8):
			anim.update(DT)
		rig.focus = board.global_position + Vector3.UP * (0.55 if frame.span > 0 else 0.1)
		if sequence:
			rig.focus = board.global_position + Vector3.UP * 0.45
		rig.zoom = shot[2]
		rig.yaw_deg = shot[3]
		rig.pitch_deg = shot[4]
		rig._apply(true)
		oc.t = frame.time
		oc.wakes = frame.wakes
		oc._wake_axis = frame.axis
		oc._wake_count = frame.count
		if oc._wake_count == 0:
			oc.mat_near.set_shader_parameter("wake_count", 0)
		oc.step(0.0)
		print("%s  %.2f s  %s  %s" % [shot[0], frame.span, frame.pose, board.global_position])
		if DisplayServer.get_name() == "headless":
			continue
		for k in (1 if sequence else 3):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image.save_png(_out.path_join(shot[0] + ".png")) != OK:
			get_tree().quit(1)
			return
	print("RESULTADO: ok")
	await get_tree().process_frame
	get_tree().quit()
