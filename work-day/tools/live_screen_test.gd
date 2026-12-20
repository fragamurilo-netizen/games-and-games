extends Node
## --tool=live_screen_test. Com Vulkan acrescente --out=/pasta para capturar a tela da agência.
const View = preload("res://scripts/computer/workstation.gd").View
var checks := 0
var failed := 0
var out := ""


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error(label)


func _capture(label: String) -> void:
	if out.is_empty():
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	_check(shot.save_png(out.path_join(label + ".png")) == OK,label)


func _case(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid,"m",240)
	s.hour = 10.0
	var e := s.staff[0]
	e.status = "presente"
	e.pos = s.layout.room_center("O")
	s.boss.pos = e.pos
	e.slot = s.workstation_slot(e.mesa,"trabalhar")
	e.moving = false
	e.talking = false
	e.ocupado_chefe = false
	e.partner = null
	e.act = DB.activities.trabalhar
	e.phase = "fazendo"
	e.estado.simpatia = 95.0
	e.estado.respeito = 90.0
	e.estado.estresse = 10.0
	e.chegada_h = 8
	var room := Node3D.new()
	add_child(room)
	var targets := []
	var batch := MeshBatch.new()
	var context := {"xf":Transform3D(Basis.IDENTITY,e.pos), "mb":batch, "f":{"id":e.mesa}, "ctx":{"desk_targets":targets}}
	Furniture._monitor(context,0,0,0.75)
	Furniture._monitor(context,0.635,0,0.75,-0.17)
	batch.box_at(e.pos + Vector3(0.18,0.715,0.0),Vector3(1.63,0.07,0.87),Mats.surface("mesa_branca"))
	var mesh := MeshInstance3D.new()
	mesh.mesh = batch.commit()
	room.add_child(mesh)
	var focus := DeskScreenFocus.new()
	room.add_child(focus)
	var gate := DeskInteractions.new()
	gate.setup(s,targets)
	var pc := gate.pc
	var rig := CameraRig.new()
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.fov = 31
	camera.position = targets[0].position + Vector3(-0.13,0.07,0.75)
	camera.look_at(targets[0].position)
	camera.make_current()
	var light := DirectionalLight3D.new()
	room.add_child(light)
	light.rotation_degrees = Vector3(-36, -14, 0)
	focus.tick(0.1,gate,targets,rig)
	_check(focus.multimesh.instance_count == 2 and focus._view == null, "Duas telas em um único lote")
	_check(not pc.screen_snapshot(e.mesa).has("frame"),"Privacidade")
	await _capture("01-bloqueada")
	_check(gate.request(e.mesa).begins_with("Autorizado"),"Permissão real")
	focus.tick(0.1,gate,targets,rig)
	var document := focus._document
	_check(document != null and document.frame.mode == View.PROJECT, "Projeto")
	if document == null:
		rig.free()
		room.free()
		return
	var delivery := pc.chat_assign_delivery(e.id,s.projects[0].id,"marca_privada_nao_exibir")
	_check(not delivery.is_empty(),"Solicitação por conversa")
	pc.tick()
	for step in 3:
		e.trabalho_min_hoje = [2.0,6.0,10.5][step]
		s.hour += 0.05
		pc.tick()
		focus.tick(0.1,gate,targets,rig)
		var fraction := e.trabalho_min_hoje/12
		_check(document.frame.mode == View.EDIT and is_equal_approx(document.frame.progress,fraction),"Produção no relógio do funcionário")
		_check(document.visible_text == str(pc.work.portal.sample).left(floori(str(pc.work.portal.sample).length()*fraction)), "Digitação gradual")
		var point := document.pointer
		focus.tick(0.3,gate,targets,rig)
		_check(document.pointer == point, "Pausa preserva cursor")
		_check(not JSON.stringify(document.frame).contains("marca_privada"), "Sem instrução privada")
		await _capture("02-trabalho-" + str(step))
	e.trabalho_min_hoje = 12
	s.hour += 0.1
	pc.tick()
	focus.tick(0.1,gate,targets,rig)
	_check(document.frame.mode == View.REVIEW and document.visible_text == pc.work.portal.sample,"Arquivo enviado")
	await _capture("03-revisao")
	_check(pc.chat_review_delivery(e.id,pc.chat_deliveries(e.id)[0],"revise","Ajustar"),"Solicitar revisão")
	s.hour += 0.04
	pc.tick()
	e.trabalho_min_hoje += 4
	focus.tick(0.1,gate,targets,rig)
	_check(document.frame.mode == View.EDIT and document.frame.version == 2 and document.frame.progress == 0.5,"Segunda versão")
	await _capture("04-ajustes")
	e.talking = true
	focus.tick(0.1,gate,targets,rig)
	_check(pc.work.screen_frame(e).mode == View.BREAK and not focus._surface.get_shader_parameter("authorized"),"Conversa pausa o trabalho")
	await _capture("05-conversa")
	e.moving = true
	focus.tick(0.1,gate,targets,rig)
	_check(pc.work.screen_frame(e).mode == View.OFF,"Estação vazia")
	e.moving = false
	e.talking = false
	s.boss.pos += Vector3(10.0,0,0)
	focus.tick(0.1,gate,targets,rig)
	_check(not focus._surface.get_shader_parameter("authorized") and not focus._tag.visible,"Revoga ao se afastar")
	rig.free()
	room.free()
	await get_tree().process_frame


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		await _case(cid)
		out = ""
	print("LIVE_SCREEN_REPORT ", JSON.stringify({"checks":checks,"failed":failed}))
	get_tree().quit(1 if failed > 0 else 0)
