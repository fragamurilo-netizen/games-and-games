extends Node
## --headless -- --tool=heat_visual_test
## Vulkan --tool=heat_visual_test --out=/tmp/calor

const B = preload("res://scripts/actors/body/bones.gd")
const DT := 1.0/60.0

var _boss := Worker.new()
var _peer := Worker.new()
var _rig := CameraRig.new()
var _sim := OfficeSim.new()
var _out := ""
var _checks := 0
var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("HEAT_FAIL ",label)


func _stage() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("488082")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.72
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-34,34,0)
	add_child(light)
	_sim.setup("agencia","f",865)
	_sim.boss.aparencia.merge({"nome":"Isabela","idade":38,"altura":1.72,"oculos":"grau",
		"cabelo":"coque","cor_cabelo":"#301f1b","pele":"#bd8564","blusa":"camisa","cor_blusa":"#604971"},true)
	_sim.boss.merge({"pos":Vector3(8,0,8),"yaw":0.0,"pose":"em_pe","sentado":false,"moving":false,"task":{}},true)
	_boss.setup_boss(_sim)
	add_child(_boss)
	var e := _sim.staff[0]
	e.status = "presente"
	e.pos = Vector3(9,0,8)
	e.yaw = 0.0
	e.moving = false
	e.pose = "em_pe"
	e.act = {}
	e.slot = {}
	_peer.setup_employee(e,_sim)
	add_child(_peer)
	add_child(_rig)
	_rig.set_process(false)
	_rig.configure_player(_boss,_sim.layout)
	_rig.set_mode(CameraRig.Mode.PRIMEIRA)
	_rig.snap()


func _shot(tag: String) -> void:
	if _out.is_empty():
		return
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(_out.path_join(tag+".png")) == OK,tag)


func _lifted(arm: int) -> bool:
	return _boss.anim.sk.get_bone_pose_rotation(arm).angle_to(_boss.anim._cur_rot[arm]) > 0.08


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_out)
	_stage()
	while not _boss.ready_body() or not _peer.ready_body():
		_boss.tick(0,0)
		_peer.tick(0,0)
		_rig._process(DT)
		await get_tree().process_frame
	_check(not is_instance_valid(_boss._heat._drops),"sem custo de geometria no frio")
	_sim.climate._sweat["boss"] = 1.0
	_sim.climate._sweat[_peer.emp.id] = 0.64
	for i in 60:
		_boss.tick(DT,DT)
		_peer.tick(DT,DT)
		_rig._process(DT)
	var heat := _boss._heat
	var other := _peer._heat
	_check(is_instance_valid(heat._drops) and is_instance_valid(other._drops),"gotas de ambos")
	if is_instance_valid(heat._drops) and is_instance_valid(other._drops):
		_check(heat._drops.multimesh.visible_instance_count == 6,"chefia no calor máximo")
		_check(other._drops.multimesh.visible_instance_count == 4,"colega com calor moderado")
		_check(heat._drops.layers == heat._body.layers and heat._drops.layers & _rig.cam.cull_mask == 0,"ocultar gotas locais")
		_check(other._drops.layers & _rig.cam.cull_mask != 0,"mostrar gotas dos colegas")
	_rig.set_mode(CameraRig.Mode.GERENCIAL)
	_rig.snap()
	_rig.cam.position = Vector3(8.22,1.60,8.92)
	_rig.cam.look_at(Vector3(8,1.53,8))
	_rig.cam.fov = 39
	await _shot("gotas")
	heat._wait = 0
	for i in 46:
		_boss.tick(DT,DT)
	_check(heat._gesture == heat.WIPE and _lifted(B.BRACO_D),"limpar testa")
	_check(not _lifted(B.BRACO_E),"sem alterar outro braço")
	await _shot("testa")
	var t := heat._time
	var angle := _boss.anim.sk.get_bone_pose_rotation(B.BRACO_D)
	_boss.tick(0,0.2)
	_check(heat._time == t and angle.is_equal_approx(_boss.anim.sk.get_bone_pose_rotation(B.BRACO_D)),"pausa")
	for i in 56:
		_boss.tick(DT,DT)
	_check(heat._cooldown > 0 and heat._gesture == 0 and not _lifted(B.BRACO_D),"secagem e retorno")
	for i in 900:
		_boss.tick(DT,DT)
		if heat._gesture == heat.FAN and heat._elapsed > 0.76:
			break
	_check(heat._gesture == heat.FAN and _lifted(B.BRACO_E),"abanar depois do intervalo")
	await _shot("abanar")
	_sim.boss.task = {"acao":"break_time"}
	_boss.tick(DT,DT)
	_check(heat._gesture == 0 and not _lifted(B.BRACO_E),"ação tem prioridade")
	_sim.boss.task = {}
	_sim.boss.pose = "sentado"
	_sim.boss.sentado = true
	for i in 85:
		_boss.tick(DT,DT)
	heat._wait = 0
	for i in 32:
		_boss.tick(DT,DT)
	_check(heat._gesture == heat.WIPE and _lifted(B.BRACO_D),"limpar a testa sentado")
	_sim.boss.pose = "sentado_mesa"
	_boss.tick(DT,DT)
	_check(heat._gesture == 0 and not _lifted(B.BRACO_D),"digitação tem prioridade")
	other._wait = 0
	_peer.tick(DT,DT)
	_check(other._gesture != 0,"colega ocioso")
	_peer.emp.talking = true
	_peer.tick(DT,DT)
	_check(other._gesture == 0,"colega em conversa")
	var weather := _sim.climate
	_sim.climate = null
	_peer.tick(DT,DT)
	if is_instance_valid(other._drops):
		_check(not other._drops.visible,"cena sem climatização")
	_sim.climate = weather
	_sim.climate._sweat.clear()
	_boss.tick(DT,DT)
	_peer.tick(DT,DT)
	if is_instance_valid(heat._drops) and is_instance_valid(other._drops):
		_check(not heat._drops.visible and not other._drops.visible,"resfriou")
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("HEAT_REPORT checks ",_checks," failed ",_failures)
	get_tree().quit(1 if _failures else 0)
