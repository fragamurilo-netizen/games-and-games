extends Node
const Visit := preload("res://scripts/story/dinner_visit.gd")
const Shot := preload("res://tools/dinner_shot.gd")
var checks := 0
var failed := 0
var completed := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _ready() -> void:
	for cid: String in ["agencia","advocacia","atendimento"]:
		await _visit(cid, completed)
	if "--quick" not in OS.get_cmdline_user_args():
		await _visit("agencia",-1)
		var empty := Visit.new()
		add_child(empty)
		var empty_sim := OfficeSim.new()
		empty_sim.setup("agencia","f",777)
		empty.begin(empty_sim)
		_check(empty._closed and empty.view == null and empty_sim.ai.dinner.invitation.is_empty(),"sem convite")
		empty.queue_free()
		await get_tree().process_frame
	_check(completed == (3 if "--quick" in OS.get_cmdline_user_args() else 4),"Todas as visitas foram concluídas")
	print("Visitas em casa | ",checks," verificações | ",failed," falhas")
	get_tree().quit(1 if failed else 0)


func _visit(cid: String, pick: int) -> void:
	var s := Shot.fixture(cid)
	_check(s != null and s.ai.dinner.available(),cid+" convite")
	if s == null:
		return
	var e := s.ai.dinner.host()
	var old := completed
	var visit := Visit.new()
	visit.finished.connect(func() -> void: completed += 1)
	add_child(visit)
	visit.begin(s)
	visit.set_process(false)
	await get_tree().process_frame
	_check(visit.actors.size()==2 and visit.actors.host.id==e.id,cid+" anfitrião")
	_check(visit.view.world_3d != get_viewport().world_3d and visit.camera.current,cid+" mundo separado")
	_check(visit.room.get_node("Casa").mesh.get_surface_count()>10,cid+" materiais da casa")
	var start: Vector3 = visit.actors.host.props.fork.position
	for j in 35:
		visit._process(1.0/30)
	_check(visit.actors.host.anim.pose=="comer" and visit.actors.host.props.fork.position.distance_to(start)>0.01,cid+" talheres")
	_check(visit.actors.host.anim.meal.portion<1 and visit.actors.boss.anim.meal.portion<1,cid+" porções")
	_check(visit.camera.global_transform.is_finite(),cid+" câmera")
	if pick >= 0:
		for j in 3:
			visit.advance()
		await get_tree().process_frame
		_check(visit._deciding and visit._options.get_child_count()==3,cid+" três opções")
		for button in visit._options.get_children():
			_check(get_viewport().get_visible_rect().encloses(button.get_global_rect()),cid+" opção visível")
		visit._options.get_child(pick).pressed.emit()
		visit.choose((pick+1)%3)
		visit.advance()
		_check(visit._line.text==s.ai.dinner.invitation.reply,cid+" resposta")
		visit.advance()
		visit.advance()
	else:
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_ESCAPE
		visit._input(key)
	visit.leave()
	_check(completed==old+1 and not visit.visible,cid+" encerramento único")
	_check(s.ai.dinner.invitation.choice==maxi(0,pick) and e.mente.personal.dinner.visits==1,cid+" efeito único")
	visit.queue_free()
	await get_tree().process_frame
