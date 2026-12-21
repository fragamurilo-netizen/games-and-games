extends "res://tools/confront_motion_test.gd"
## Executar sem tela com --tool=sidearm_shot
## Captura em Vulkan com --photos --out=/tmp/disparo, opcionalmente --prank.
## --detail limita a captura às quatro imagens de maior aproximação.
## A mesma execução permite conferir a gag sem reconstruir o escritório.
var _camera_pose := Transform3D.IDENTITY
var _camera_fov := 55.0
var _detail := false


func _ready() -> void:
	var with_gag := false
	_detail = "--detail" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg == "--photos":
			photos = true
		elif arg == "--prank":
			with_gag = true
		elif arg.begins_with("--out="):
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
		_camera_pose = Worker.view_cam.global_transform
		_camera_fov = Worker.view_cam.fov
	else:
		var cam := Camera3D.new()
		add_child(cam)
		cam.position = Vector3(5.16,1.36,6.54)
		cam.look_at(Vector3(5.12,0.972,4.35))
		cam.make_current()
		Worker.view_cam = cam
	await _shot(false)
	if not photos:
		await _shot(true)
	if photos and with_gag:
		await _comedy()
	if photos:
		await get_tree().process_frame
	Worker.view_cam = null
	for child in get_children():
		child.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("ADEREÇO | verificações ",checks," | falhas ",failures)
	get_tree().quit(1 if failures else 0)


func _advance() -> void:
	sim.tick(1.0/90.0)
	boss.tick(1.0/60.0,1.0/60.0)
	peer.tick(1.0/60.0,1.0/60.0)


func _shot(seated: bool) -> void:
	var ok := _start("shoot","critical",false,seated)
	_check(ok,"início do disparo")
	if not ok:
		return
	var fx := boss._incident_fx
	var trigger := roundi(float(sim.confrontation.active.impact)*90.0)
	var duration := ceili(float(sim.confrontation.active.duration)*90.0)
	var flashes := 0
	var rise := 0.0
	var travel := 0.0
	var flare_gap := 0.0
	var recoil := 0.0
	var fired := false
	var smoke := false
	var ejection := false
	var first := Vector3.ZERO
	var first_fleck := Vector3.ZERO
	var grip_error := 0.0
	var held := true
	var restored := false
	var peak := -1.0
	var ready := 0.0
	var extinguished := false
	var top := 0.0
	var surface_count := 0
	for frame in range(1,duration+8):
		_advance()
		if fx.prop == null:
			continue
		var part := fx.prop
		surface_count = part.mesh.get_surface_count() + part.slide.mesh.get_surface_count()
		var right := boss.anim.sk.global_transform * boss.anim.sk.get_bone_global_pose(B.MAO_D)
		var palm := right * boss.anim.confront.grip_offset(boss.anim.H)
		grip_error = maxf(grip_error,palm.distance_to(part.global_position))
		held = held and part.global_transform.is_finite() and part.slide.global_transform.is_finite()
		travel = maxf(travel,absf(part.slide.position.z))
		if frame in [trigger-11,trigger+3]:
			var hand_space := part.global_transform.affine_inverse() * boss.anim.sk.global_transform
			var index := hand_space * boss.anim.sk.get_bone_global_pose(B.finger(-1,1,2)).origin
			var middle := hand_space * boss.anim.sk.get_bone_global_pose(B.finger(-1,2,1)).origin
			var outer := hand_space * boss.anim.sk.get_bone_global_pose(B.finger(1,2,2)).origin
			_check(index.y > 0.0 and index.y < 0.032,"indicador abaixo do corpo da peça")
			_check(index.x < -0.009 if frame < trigger else absf(index.x) < 0.013,"flexão do indicador no instante do disparo")
			_check(middle.y < -0.016 and outer.y < -0.019,"apoio sob o arco")
			_check(outer.z > middle.z,"a mão livre envolve a principal")
		if frame == trigger-30:
			ready = boss.anim.confront.gun_pitch
		if frame in range(trigger,trigger+12):
			rise = maxf(rise,ready-boss.anim.confront.gun_pitch)
		if frame == trigger-4:
			var left := boss.anim.sk.global_transform * boss.anim.sk.get_bone_global_pose(B.MAO_E)
			var point := left * Vector3(-0.022,-0.042*boss.anim.H,0.004)
			_check(point.distance_to(palm) < 0.093,"apoio da mão livre")
			first = part.global_position
		if frame > trigger and frame < trigger+18:
			recoil = maxf(recoil,part.global_position.distance_to(first))
		if frame == trigger+32:
			restored = absf(part.slide.position.z) < 0.001
		if part.fleck.visible:
			if not ejection:
				first_fleck = part.fleck.global_position
			peak = maxf(peak,first_fleck.distance_to(part.fleck.global_position))
			ejection = true
		if part.smoke.visible:
			smoke = true
		if part.flare.visible:
			flashes += 1
			fired = true
			flare_gap = maxf(flare_gap,part.flare.global_position.distance_to(part.global_transform*part.MOUTH))
			top = maxf(top,part.light.light_energy)
			if flashes == 2:
				var frozen := part.slide.global_transform
				var spark := part.flare.global_transform
				boss.tick(0,0)
				_check(frozen.is_equal_approx(part.slide.global_transform) and spark.is_equal_approx(part.flare.global_transform),"pausa mantém deslocamento e clarão")
		elif fired:
			extinguished = not part.flare.is_visible_in_tree()
		if not photos and frame == trigger-11:
			_frame(2)
		if photos:
			if frame == trigger-11:
				await _photo("01_empunhadura",1)
				await _photo("02_perfil",2)
			elif frame == trigger+3:
				await _photo("03_disparo",0)
				await _photo("04_clarao",2)
			elif frame == trigger+11 and not _detail:
				await _photo("05_reacao",0)
				await _photo("06_recuo",1)
			elif frame == trigger+89 and not _detail:
				await _photo("07_queda",0)
	_check(held and grip_error < 0.001,"adereço alinhado à palma")
	_check(surface_count >= 6,"acabamentos separados")
	_check(flashes in range(4,10) and top > 1.5 and extinguished,"clareia e apaga")
	_check(flare_gap < 0.001,"origem do clarão")
	_check(travel > 0.025 and restored,"recuo da carcaça")
	_check(rise > 7.0 and recoil > 0.05,"punho e ombros participam")
	_check(smoke and ejection and peak > 0.18,"elementos soltos independentes")
	_check(fx.prop == null and fx.flash == null,"fim sem adereço")
	print("Disparo sentado=",seated," | pegada ",grip_error," | giro ",rise," | pulso ",recoil," | superfícies ",surface_count)
	if not photos:
		await get_tree().process_frame


func _comedy() -> void:
	var ok := _start("prank","humiliated",false,false)
	_check(ok,"início da gag")
	if not ok:
		return
	var trigger := roundi(float(sim.confrontation.active.impact)*90.0)
	for frame in range(1,trigger+97):
		_advance()
		if frame-trigger in [-8,4,16,50,96]:
			await _photo("prank_%03d" % frame,0)


func _frame(mode: int) -> void:
	var cam := Worker.view_cam
	boss._bubble.hide()
	peer._bubble.hide()
	if mode == 0:
		cam.global_transform = _camera_pose
		cam.fov = _camera_fov
	else:
		var anchor := boss._incident_fx.prop.global_position
		if mode == 1:
			cam.global_position = anchor + Vector3(0.22,0.18,0.97)
			cam.look_at(anchor + Vector3(-0.165,0.093,0))
			cam.fov = 38
		else:
			cam.global_position = anchor + Vector3(0.275,0.112,0.505)
			cam.look_at(anchor + Vector3(0.051,0.034,0))
			cam.fov = 30


func _photo(label: String, mode: int) -> void:
	_frame(mode)
	for i in 3:
		await RenderingServer.frame_post_draw
	var path := out.path_join(label+".png")
	_check(get_viewport().get_texture().get_image().save_png(path)==OK,"captura")
	print(path)
