extends Node
## --headless -- --tool=first_person_view_test
## Vulkan --tool=first_person_view_test --out=/tmp/pov [--preset=alta]
## Cada enquadramento é comparado com a mesma cena sem o corpo local.
## Na terceira pessoa a diferença precisa ser não nula, na primeira deve sumir.

var _boss := Worker.new()
var _rig := CameraRig.new()
var _sim := OfficeSim.new()
var _out := ""
var _preset := ""
var _checks := 0
var _failed := 0
var _render := false


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("POV_FAIL ",label)


func _stage() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("28879a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.88
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-41,37,0)
	add_child(light)
	# Testemunha na camada dos demais personagens. Desativar todos os corpos
	# para esconder apenas a chefia também reprova o teste.
	for i in 3:
		var marker := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.38,1+i*0.48,0.2)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color("ffc35c") if i != 1 else Color("efe8d4")
		mesh.material = paint
		marker.mesh = mesh
		marker.layers = HumanBuilder.BODY_LAYER
		marker.position = Vector3(8+(i-1)*0.53,1.53,12.8)
		add_child(marker)
	_sim.setup("agencia","f",865)
	_sim.boss.aparencia.merge({"nome":"Isabela","idade":38,"altura":1.72,"oculos":"grau",
		"cabelo":"longo","cor_cabelo":"#301f1b","pele":"#dc9373","blusa":"camisa","cor_blusa":"#604971"},true)
	_sim.boss.merge({"pos":Vector3(8,0,8),"yaw":0.0,"pose":"em_pe","sentado":false,"moving":false},true)
	_boss.setup_boss(_sim)
	add_child(_boss)
	var layout := OfficeLayout.new()
	var rows := []
	for i in 16:
		rows.append("S".repeat(16))
	layout.build({"planta":rows,"salas":{"S":{"nome":"Estúdio"}},"pe_direito":5})
	add_child(_rig)
	_rig.set_process(false)
	_rig.configure_player(_boss,layout)
	Worker.view_cam = _rig.cam
	# Primeira pessoa antes de a geração assíncrona do corpo terminar.
	_rig.set_mode(CameraRig.Mode.PRIMEIRA)
	_rig.snap()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--preset="):
			_preset = arg.trim_prefix("--preset=")
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	_render = DisplayServer.get_name() != "headless"
	_stage()
	while not _boss.ready_body():
		_boss.tick(0,0)
		_rig._process(0.016)
		await get_tree().process_frame
	_check(is_instance_valid(_boss.body),"corpo real")
	var sequence := GraphicsQuality.ORDER if _preset.is_empty() else [_preset]
	for quality: String in sequence:
		if not GraphicsQuality.levels().has(quality):
			_check(false,"preset inexistente "+quality)
			continue
		GraphicsQuality.apply(get_viewport(),null,GraphicsQuality.levels()[quality])
		_sim.boss.pos = Vector3(8,0,8)
		await _view(quality,"frente",CameraRig.Mode.PRIMEIRA,0,0,"em_pe")
		await _view(quality,"passo",CameraRig.Mode.PRIMEIRA,64,-8,"andar")
		await _view(quality,"sentada",CameraRig.Mode.PRIMEIRA,-93,19,"sentado")
		await _view(quality,"terceira",CameraRig.Mode.TERCEIRA,0,-12,"em_pe")
		await _view(quality,"retorno",CameraRig.Mode.PRIMEIRA,180,6,"em_pe")
	Worker.view_cam = null
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("POV_REPORT checks ",_checks," failed ",_failed," display ",DisplayServer.get_name())
	get_tree().quit(1 if _failed else 0)


func _view(quality: String, label: String, mode: int, turn: float, pitch: float, pose: String) -> void:
	var name_ := quality+"_"+label
	var first := mode == CameraRig.Mode.PRIMEIRA
	_check(_rig.set_mode(mode),name_+" modo")
	_rig._look_yaw = deg_to_rad(180+turn)
	_rig._look_pitch = deg_to_rad(pitch)
	_sim.boss.pose = pose
	_sim.boss.moving = pose == "andar"
	_sim.boss.sentado = pose == "sentado"
	for frame in 40:
		if _sim.boss.moving:
			_sim.boss.pos += Vector3.BACK*0.028
		_boss.tick(1.0/30,1.0/30)
		_rig._process(1.0/30)
	var meshes := _boss.body.find_children("*","MeshInstance3D",true,false)
	_check(not meshes.is_empty(),name_+" malha")
	var seen := false
	for mesh: MeshInstance3D in meshes:
		seen = seen or (mesh.is_visible_in_tree() and (mesh.layers & _rig.cam.cull_mask) != 0)
	_check(not seen if first else seen,name_+" visibilidade local")
	_check(_rig.cam.get_cull_mask_value(CameraRig.PLAYER_LAYER) == (not first),name_+" camada local")
	_check((_rig.cam.cull_mask & HumanBuilder.BODY_LAYER) != 0,name_+" demais personagens visíveis")
	print("POV ",name_," local=",seen," malha=",meshes[0].layers," camera=",_rig.cam.cull_mask)
	if not _render:
		return
	var shot := await _capture()
	var prior := _boss.body.visible
	_boss.body.hide()
	var reference := await _capture()
	_boss.body.visible = prior
	if label == "frente":
		var center := reference.get_pixelv(reference.get_size()/2)
		_check(center.r > 0.68 and center.g > 0.6,name_+" testemunha renderizada")
	var ratio := _changed(shot,reference)
	print("POV_PIXELS ",name_," ",snappedf(ratio*100.0,0.001),"%")
	_check(ratio < 0.002 if first else ratio > 0.01,name_+" pixels")
	if not _out.is_empty():
		_check(shot.save_png(_out.path_join(name_+".png")) == OK,name_+" foto")
		_check(reference.save_png(_out.path_join(name_+"_referencia.png")) == OK,name_+" referência")


func _capture() -> Image:
	for i in 5:
		await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	frame.convert(Image.FORMAT_RGBA8)
	return frame


func _changed(a: Image, b: Image) -> float:
	var x := a.get_data()
	var y := b.get_data()
	var count := 0
	for i in range(0,x.size(),4):
		if absi(x[i]-y[i])+absi(x[i+1]-y[i+1])+absi(x[i+2]-y[i+2]) > 76:
			count += 1
	return float(count)/(a.get_width()*a.get_height())
