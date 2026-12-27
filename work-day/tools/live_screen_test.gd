extends Node
## --tool=live_screen_test. Acrescente --out=/pasta para capturas em Vulkan.
## Mesma memória e móveis da empresa, com os monitores aproximados para a foto.
const View = preload("res://scripts/computer/workstation.gd").View
const BOSS := ComputerSystem.BOSS
const PRIVATE := "segredo_nao_exibir"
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
	# Os cortes instantâneos entre câmeras precisam renovar o histórico do TAA.
	var warmup := 9 if get_viewport().use_taa else 3
	for i in warmup:
		await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	_check(shot.save_png(out.path_join(label + ".png")) == OK,label)


func _employee(s: OfficeSim, e: Employee) -> void:
	e.status = "presente"
	e.pos = s.layout.room_center("O")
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


func _equipment(room: Node3D, e: Employee, peer: Employee) -> Array:
	var targets := []
	var batch := MeshBatch.new()
	var context := {"xf":Transform3D(Basis.IDENTITY,e.pos), "mb":batch, "f":{"id":e.mesa}, "ctx":{"desk_targets":targets}}
	Furniture._monitor(context,-0.64,0,0.75,0.095)
	Furniture._monitor(context,0,0,0.75)
	context.f.id = peer.mesa
	Furniture._monitor(context,0.64,0,0.75,-0.095)
	batch.box_at(e.pos+Vector3(0,0.715,0),Vector3(2.71,0.07,0.87),Mats.surface("mesa_branca"))
	Furniture._keyboard(context,-0.49,0.24,0.75)
	Furniture._keyboard(context,0.6,0.24,0.75)
	var mesh := MeshInstance3D.new()
	mesh.mesh = batch.commit()
	room.add_child(mesh)
	var light := DirectionalLight3D.new()
	room.add_child(light)
	light.rotation_degrees = Vector3(-36, -14, 0)
	return targets


func _aim(cam: Camera3D, at: Vector3, z: float) -> void:
	cam.position = at + Vector3(-0.042, 0.068, z)
	cam.look_at(at)


func _lod(focus: DeskScreenFocus, camera: Camera3D, gate: DeskInteractions, rig: CameraRig, targets: Array) -> void:
	var center: Vector3 = targets[1].position
	# O tamanho projetado, não a distância do jogador, controla a resolução.
	var scale := float(get_viewport().get_visible_rect().size.y)/720.0
	for index in 3:
		_aim(camera,center,[2.4,4.5,12.0][index]*scale)
		focus.tick(0.7,gate,targets,rig)
		_check(focus._sheets[index].length > 0,"resolução " + str(index))
		_check(focus._frames.size()==3,"todas as telas têm conteúdo em cada nível")
	var allocations := []
	for sheet in focus._sheets:
		allocations.append(sheet.cells.size())
	var cached := focus._frames.duplicate()
	var updates := focus._sheets[2].redraws
	camera.rotate_y(0.14)
	focus.tick(0.7,gate,targets,rig)
	_check(focus._frames == cached,"Girar câmera preserva regiões do atlas")
	camera.rotate_y(-0.14)
	for i in 5:
		focus.tick(0.71,gate,targets,rig)
	_check(updates == focus._sheets[2].redraws,"relógio parado não redesenha atlas")
	camera.rotate_y(PI)
	focus.tick(0.1,gate,targets,rig)
	_check(focus.multimesh.visible_instance_count==0 and focus._frames.is_empty(),"fora do enquadramento")
	_aim(camera, center,-2.4)
	focus.tick(0.1,gate,targets,rig)
	_check(focus.multimesh.visible_instance_count==0,"costas dos monitores")
	_aim(camera,center,2.4*scale)
	focus.tick(0.2,gate,targets,rig,false)
	_check(focus._frames.size()==3 and not focus._tag.visible,"telas mantidas sem legenda de interação")
	for i in 3:
		_check(allocations[i] == focus._sheets[i].cells.size(),"reuso dos controles")
	focus.clear()
	_check(not focus.visible and focus._frames.is_empty(),"saída do escritório")


func _capacity(s: OfficeSim, focus: DeskScreenFocus, camera: Camera3D, gate: DeskInteractions, rig: CameraRig, anchor: Dictionary) -> void:
	# Caso de estresse: projeta todas as estações grandes o bastante para
	# disputar a resolução máxima. As demais devem manter janelas próprias.
	var stacked := []
	for worker in s.active_staff():
		if worker.mesa.is_empty() or s.workstation_slot(worker.mesa,"trabalhar").is_empty():
			continue
		_employee(s, worker)
		var target := anchor.duplicate()
		target.desk = worker.mesa
		target.position += Vector3(0.003 * stacked.size(),0,0)
		stacked.append(target)
	_aim(camera, anchor.position, 0.88)
	focus.tick(0.7,gate,stacked,rig)
	_check(stacked.size() > 16 and focus._frames.size() == stacked.size(),"Todos os computadores do andar")
	_check(focus._sheets[0].length == 4 and focus._sheets[1].length == 12,"Limites de resolução")
	_check(focus._sheets[2].length == stacked.size() - 16,"Documentos ativos além do limite")
	for target: Dictionary in stacked:
		var doc := focus.document(target.desk)
		_check(doc != null and doc.frame.user == gate.owner(target.desk).apelido,"Titular de " + target.desk)
	focus.clear()


func _case(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid,"m",240)
	s.hour = 10.0
	var e := s.staff[0]
	var other := s.staff[1]
	_employee(s,e)
	_employee(s,other)
	s.boss.pos = e.pos
	var room := Node3D.new()
	add_child(room)
	var targets := _equipment(room,e,other)
	var focus := DeskScreenFocus.new()
	room.add_child(focus)
	var gate := DeskInteractions.new()
	gate.setup(s,targets)
	var pc := gate.pc
	var rig := CameraRig.new()
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.fov = 29
	var center: Vector3 = targets[1].position
	_aim(camera,center,2.35)
	camera.make_current()
	var far := Vector3(-40,0,-40)
	s.boss.pos = far
	focus.tick(0.3,gate,targets,rig)
	_check(focus.multimesh.visible_instance_count == 3 and focus._frames.size()==3, "Três telas em um lote")
	_check(not gate.access(e.mesa) and not gate.access(other.mesa), "Sem autorização para operar")
	_check(pc.read(BOSS,e.mesa,"files").is_empty() and not pc.may_use(BOSS,other.mesa),"Sem leitura administrativa")
	var current := focus.document(e.mesa)
	var side := focus.document(e.mesa,true)
	var peer := focus.document(other.mesa)
	if not current or not side or not peer:
		_check(false, cid + " falta documento")
		rig.free()
		room.free()
		return
	_check(current != side and peer != side and current != peer, "Documentos independentes")
	_check(current.frame.mode == View.PROJECT and side.frame.layout == "sheet","Projeto e planilha")
	_check(peer.frame.user == other.apelido and side.frame.user == e.apelido,"Dono correto")
	await _capture("01-estacoes")
	s.boss.pos = e.pos
	_check(not pc.may_use(BOSS,e.mesa), "Aproximar não autoriza")
	var delivery := pc.chat_assign_delivery(e.id,s.projects[0].id,PRIVATE)
	_check(not delivery.is_empty(),"Solicitação por conversa")
	s.boss.pos = far
	pc.tick()
	var last_size := 0
	for step in 3:
		e.trabalho_min_hoje = [2.0,6.0,10.5][step]
		other.trabalho_min_hoje = 3.0 + step
		s.hour += 0.05
		pc.tick()
		focus.tick(0.55,gate,targets,rig)
		current = focus.document(e.mesa)
		var fraction := e.trabalho_min_hoje/12
		_check(current.frame.mode == View.EDIT and is_equal_approx(current.frame.progress,fraction),"Produção no relógio do funcionário")
		_check(current.visible_text.length() > last_size,"Digitação gradual")
		last_size = current.visible_text.length()
		_check(peer.frame.clock != current.frame.clock and side.frame.clock == current.frame.clock,"Relógios por pessoa")
		var point := current.pointer
		focus.tick(0.6,gate,targets,rig)
		_check(current.pointer == point,"Pausa preserva cursor")
		_check(not JSON.stringify(current.frame).contains(PRIVATE),"Sem instrução privada")
		await _capture("02-trabalho-" + str(step))
	_aim(camera, targets[0].position,0.89)
	focus.tick(0.55,gate,targets,rig)
	_check(focus.document(e.mesa) != null and not gate.access(e.mesa),"Câmera em detalhe sem aproximação da chefia")
	await _capture("03-detalhe")
	e.trabalho_min_hoje = 12
	s.hour += 0.1
	pc.tick()
	focus.tick(0.55,gate,targets,rig)
	_check(focus.document(e.mesa).frame.mode == View.REVIEW,"Arquivo enviado")
	await _capture("04-revisao")
	s.boss.pos = e.pos
	_check(pc.chat_review_delivery(e.id,pc.chat_deliveries(e.id)[0],"revise",PRIVATE),"Solicitar revisão")
	s.boss.pos = far
	s.hour += 0.04
	pc.tick()
	e.trabalho_min_hoje += 4
	_aim(camera,center,2.35)
	focus.tick(0.55,gate,targets,rig)
	current = focus.document(e.mesa)
	_check(current.frame.mode == View.EDIT and current.frame.version == 2 and current.frame.progress == 0.5,"Segunda versão")
	await _capture("05-ajustes")
	_check(pc.work.send(BOSS,other.id,PRIVATE,""),"Correspondência criada")
	focus.tick(0.55,gate,targets,rig)
	var inbox := focus.document(other.mesa)
	_check(inbox.frame.mode==View.MAIL and not JSON.stringify(inbox.frame).contains(PRIVATE) and not inbox.visible_text.contains(PRIVATE),"Não expõe e-mail")
	e.talking = true
	focus.tick(0.1,gate,targets,rig)
	_check(focus.document(e.mesa).frame.mode == View.BREAK,"Conversa pausa o trabalho")
	await _capture("06-pausa")
	e.moving = true
	focus.tick(0.1,gate,targets,rig)
	_check(focus.document(e.mesa)==null and focus.document(e.mesa,true)==null and focus.document(other.mesa)!=null,"Só a estação vazia desliga")
	e.moving = false
	e.talking = false
	_lod(focus,camera,gate,rig,targets)
	if cid == "agencia":
		_capacity(s,focus,camera,gate,rig,targets[1])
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
