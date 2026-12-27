extends Node
const Visit := preload("res://scripts/story/date_visit.gd")
var checks := 0
var failures := 0
var count := 0
var out := ""
var audio_path := ""


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audio="):
			audio_path = arg.substr(8)
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	for cid: String in ["agencia","advocacia","atendimento"]:
		await _visit(cid,count)
		if not out.is_empty() or "--quick" in OS.get_cmdline_user_args():
			break
	if out.is_empty() and "--quick" not in OS.get_cmdline_user_args():
		await _visit("agencia",-1)
	_check(count == (4 if out.is_empty() and "--quick" not in OS.get_cmdline_user_args() else 1),"Todas as cenas foram concluídas")
	# O driver Dummy também devolve os playbacks na próxima mixagem.
	await get_tree().create_timer(0.4).timeout
	print("Bistrô | ",checks," verificações | ",failures," falhas")
	get_tree().quit(1 if failures else 0)


func _shot(visit: Visit, label: String) -> void:
	if out.is_empty():
		return
	for _i in 3:
		await RenderingServer.frame_post_draw
	var path := out.path_join(label+".png")
	_check(get_viewport().get_texture().get_image().save_png(path)==OK,"Captura "+label)
	print(path)


func _visit(cid: String, choice: int) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid,"m",114)
	var e := sim.staff[0]
	e.status = "presente"
	e.vida.estado_civil = "solteiro"
	e.mente.erase("peer_partner")
	e.atracao_chefe = 0.91
	e.estado.simpatia = 88
	e.estado.respeito = 86
	e.estado.estresse = 12
	e.estado.medo = 5
	e.tracos.romantismo = 0.78
	e.pos = sim.layout.room_center("O")
	sim.boss.pos = e.pos+Vector3.RIGHT
	var result := sim.bonds.respond(e,"sair_junto",{})
	_check(result.get("ato")=="date" and sim.bonds.dates.available(),cid+" convite")
	if not sim.bonds.dates.available():
		print(result)
		return
	sim.day_over = true
	var before := count
	var visit := Visit.new()
	add_child(visit)
	visit.finished.connect(func() -> void: count+=1)
	visit.begin(sim)
	visit.set_process(false)
	var invite: Dictionary = sim.bonds.dates.invitation
	_check(visit._host==e and visit.actors.host.id==e.id and visit.actors.boss.id=="boss",cid+" elenco")
	_check(visit.room.get_node("Bistro").mesh.get_surface_count()>10,cid+" ambiente")
	_check(visit._line.text==invite.welcome,cid+" chegada")
	_check(visit._music.playing and visit._music.stream.get_length()>20,cid+" trilha")
	if not audio_path.is_empty() and before == 0:
		_check(visit._music.stream.save_to_wav(audio_path)==OK,"Faixa do bistrô")
	_check(not visit._toggle.get_global_rect().intersects(visit._leave.get_global_rect()),cid+" música e sair sem sobreposição")
	visit._toggle.pressed.emit()
	_check(not visit._music.playing,cid+" silenciar")
	visit._toggle.pressed.emit()
	for i in 39:
		visit._process(1.0/30.0)
	await _shot(visit,"mesa")
	if not out.is_empty():
		visit._shot("plate")
		await _shot(visit,"prato")
	visit.advance()
	_check(visit._line.text==invite.greeting,cid+" cumprimento")
	visit._process(0.05)
	await _shot(visit,"chefia")
	visit.advance()
	_check(visit._line.text==invite.joke,cid+" piada")
	for i in 32:
		visit._process(1.0/30.0)
	await _shot(visit,"pessoa")
	visit.advance()
	visit._process(0.05)
	await get_tree().process_frame
	_check(visit._deciding and visit._options.get_child_count()==3,cid+" escolhas")
	for b: Button in visit._options.get_children():
		_check(get_viewport().get_visible_rect().encloses(b.get_global_rect()),cid+" escolha visível")
	await _shot(visit,"escolha")
	if choice>=0:
		visit._options.get_child(choice).pressed.emit()
		visit.choose((choice+1)%3)
		_check(invite.choice==choice and invite.state=="complete" and e.encontros==1,cid+" escolha única")
		visit.advance()
		visit._process(0.05)
		_check(not visit._line.text.is_empty() and visit._speaker.text==e.apelido.to_upper(),cid+" reação")
		await _shot(visit,"resposta")
		if choice != 1:
			visit.advance()
			visit.advance()
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	visit._input(key)
	visit.leave()
	_check(count==before+1 and not visit.visible and not visit._music.playing,cid+" sair uma vez e desligar trilha")
	_check(e.encontros==int(choice>=0) and invite.state==("complete" if choice>=0 else "cancel"),cid+" consequências preservadas")
	visit.queue_free()
	await get_tree().process_frame
