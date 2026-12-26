extends Node3D
## Estúdio das vistas em 1ª e 3ª pessoa, sem montar a cidade: corpo ao olhar para baixo, mãos na
## arma e lugar do motorista. Rápido mesmo sem placa de vídeo.
##   xvfb-run -a godot --path . --rendering-driver vulkan --resolution 960x540 -- --tool=view_study --out=/tmp/estudo [--so=nome,nome]

var _out := ""
var _only := PackedStringArray()
var _bad := 0
var _game: Node
var _pl := Player.new()
var _rig := CameraRig.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
		elif a.begins_with("--so="):
			_only = a.substr(5).split(",")
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_bad += 1
		push_error("Falha · " + msg)


func _shot(nm: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless" or not (_only.is_empty() or nm in _only):
		return
	for i in 3:
		_rig._apply(true)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(nm + ".png"))
	print("foto: ", nm)


func _stage() -> void:
	var sky := SkyRig.new()
	sky.fixed_hour = 15.5
	add_child(sky)
	var floor_mesh := MeshBatch.new()
	floor_mesh.box(Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.1), Vector3(60, 0.2, 60), Mats.surface("piso_borracha"))
	for i in 7:
		floor_mesh.box(Transform3D(Basis.IDENTITY, Vector3(-9 + i * 3, 1.5, 12)), Vector3(1.6, 3.0, 1.0), Mats.painted(Color.from_hsv(i / 7.0, 0.35, 0.7), 0.8))
	var mi := MeshInstance3D.new()
	mi.mesh = floor_mesh.commit()
	add_child(mi)


func _pose(steps := 40) -> void:
	for i in steps:
		_pl.anim.update(1.0 / 60.0)
		if is_instance_valid(_pl.held):
			_pl.held.place(_pl._aim_target() - (_pl.global_position + Vector3.UP * 1.4), _pl.anim.aiming, _pl.global_basis.z)


func _look(yaw: float, pitch: float, point: Vector3) -> void:
	_pl.rotation.y = yaw
	_rig.yaw_deg = rad_to_deg(yaw) + 180.0
	_rig.look_deg = pitch
	_pl.free_aim = true
	_pl.aim_point = point


func _run() -> void:
	_stage()
	_game = load("res://scripts/game_root.gd").new()
	_game._inputs()
	_game.world = self
	_game.camera = _rig
	_game.player = _pl
	_pl.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_rig)
	_rig.set_process(false)
	add_child(_pl)
	_pl.setup(_game, DB.characters["protagonista"]["aparencia"])
	_rig.set_target(_pl)
	_rig.set_view(CameraRig.FIRST)
	_pl.anim.set_pose("em_pe", 0.01)
	_look(0.0, -4.0, Vector3(0, 1.4, 11))
	_pose()
	await _shot("a_parado")
	for p: float in [-40.0, -60.0, CameraRig.LOOK_MIN]:
		_look(0.0, p, Vector3(0, 0, 1))
		_pose(4)
		await _shot("b_chao_%d" % -p)
	for id: String in ["pst_tapajos_t9", "rev_cruzeiro_38", "esp_cruzeiro_bomba", "fz_guapore_a556", "smg_tapajos_m9"]:
		_pl.weapon = id
		_pl.refresh_weapon()
		for aim in [false, true]:
			_pl.aim = aim
			_pl.anim.aiming = aim
			_look(0.0, -2.0, Vector3(0, 1.4, 11))
			_pose()
			_rig.set_view(CameraRig.FIRST)
			for i in 30:
				_rig._perspective(1.0 / 60.0, false)
			var sk := _pl.anim.sk
			for side in [GripPose.Bn.MAO_D, GripPose.Bn.MAO_E]:
				var hand := sk.global_transform * sk.get_bone_global_pose(side)
				# distância da palma ao eixo do cano (a mão de apoio pode ir para a frente nele)
				var palm := _pl.held.global_transform.affine_inverse() * (hand.origin - hand.basis.y.normalized() * GripPose.PALM)
				if side == GripPose.Bn.MAO_E and _pl.held.long_gun:
					palm.z = 0.0
				var gap := palm.length()
				_check(gap < 0.08, "%s: mão %d a %.2f m da arma" % [id, side, gap])
			await _shot("c_%s_%s" % [id, "mira" if aim else "baixa"])
			_rig.set_view(CameraRig.THIRD)
			_look(0.0, -6.0, Vector3(0, 1.4, 11))
			_pose(3)
			await _shot("d_%s_%s_3a" % [id, "mira" if aim else "baixa"])
	_pl.weapon = "punhos"
	_pl.aim = false
	_pl.anim.aiming = false
	_pl.refresh_weapon()
	for kind: String in ["sedan", "moto"]:
		if not DB.vehicles.has(kind):
			continue
		var v := Vehicle.new()
		v.setup(DB.vehicles[kind], Color("265583"))
		add_child(v)
		v.set_physics_process(false)
		_pl.vehicle = v
		_pl.mode = Player.DRIVE
		_pl.free_aim = false
		_rig.set_target(v)
		for i in 40:
			_pl._ride_body()
			_pl.anim.update(1.0 / 60.0)
		for vw: Array in [["1a", CameraRig.FIRST, -7.0], ["1a_painel", CameraRig.FIRST, -30.0], ["3a", CameraRig.THIRD, -9.0]]:
			_rig.set_view(vw[1])
			_rig.look_deg = vw[2]
			await _shot("e_%s_%s" % [kind, vw[0]])
		v.position.y = -50.0
	print("Estúdio das vistas · %d falhas" % _bad)
	_game.free()
	get_tree().quit(1 if _bad else 0)
