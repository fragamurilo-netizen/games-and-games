extends Node
## --tool=team_network_test [--out=/pasta] com retratos reais das fichas.
const Network := preload("res://scripts/ui/team_network.gd")
var checks := 0
var failed := 0
var chat_id := ""
var out := ""


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		push_error(reason)
		failed += 1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	if out != "":
		var bg := TextureRect.new()
		bg.texture = preload("res://assets/menu/agencia.webp")
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		await _company(cid)
		await get_tree().process_frame
		if out != "":
			break
	print("Rede da equipe · %d verificações · %d falhas" % [checks, failed])
	get_tree().quit(1 if failed else 0)


func _texts(control: Node) -> String:
	var result := ""
	for label: Label in control.find_children("*", "Label", true, false):
		result += label.text + "\n"
	return result


func _company(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "m", 17)
	var pair: Array = sim.social.peers.home.data.cast[cid][0]
	var a: Employee = sim.by_id[pair[0]]
	var b: Employee = sim.by_id[pair[1]]
	for person: Employee in [a, b]:
		sim._arrive_office(person, true)
		person.estado.simpatia = 92
		person.estado.respeito = 92
		person.estado.medo = 1
		person.estado.estresse = 5
	_check(sim.social.peers.partner(a) == b, cid + " · namoro confirmado")
	var home := sim.social.peers.home
	if home.accept(a, b, "peer_family"):
		home.commit(a, b, "peer_family")
	var agenda: String = home.household(a).agenda
	_check(agenda != "", cid + " · programa combinado")
	var hud := Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.select_request.connect(hud.show_person)
	hud.chat_request.connect(func(id: String) -> void: chat_id = id)
	hud.show_person(a.id)
	hud._profile_tabs.current_tab = 2
	await get_tree().process_frame
	var open: Button = hud._panel_box.find_child("OpenTeamNetwork", true, false)
	_check(open != null, "Acesso pelo perfil")
	open.pressed.emit()
	var board: Network = hud._root.get_node("TeamNetwork")
	for i in 3:
		await get_tree().process_frame
	_check(hud.modal_open() and hud.over_ui(Vector2(9, 9)), "Suspende comandos de jogo")
	_check(board.picker.item_count == sim.active_staff().size(), "Equipe e chefia")
	_check(board.cards.has("") and board.cards.has(b.id), "Retratos da chefia e do par")
	_check(board.links[b.id].label == "Namoro", "Rótulo recíproco")
	_check(not a.mente.personal.relative in _texts(board.details), "Parentes não conhecidos")
	_check(agenda in _texts(board.details), "Compromisso visível")
	_check("Namora " + b.apelido in _texts(board.details), "Estado civil acompanha o par")
	_check(get_viewport().get_visible_rect().encloses(board.map.get_global_rect()), "Mapa dentro da tela")
	board.dismiss()
	_check(not hud.modal_open(), "Volta ao expediente")
	sim.ai.chat(a.id, "Como vai a família?")
	_check(a.mente.personal.shared.has("family"), "Familiar conhecido na conversa")
	var memory := str(a.mente.personal.shared.get("family", ""))
	open.pressed.emit()
	board = hud._root.get_node("TeamNetwork")
	var portrait: Button = board.cards[b.id].node
	portrait.pressed.emit()
	_check(portrait == board.cards[b.id].node, "Retrato permanece ao comparar")
	_check(memory != "" and memory in _texts(board.details), "Fala real na ficha")
	_check(board.selected == b.id and board.picker.get_item_metadata(board.picker.selected) == b.id, "Retrato muda a seleção")
	if out != "":
		for i in 2000:
			if not board.is_processing():
				break
			await get_tree().process_frame
		for card: Dictionary in board.cards.values():
			_check(card.node.get_node("Photo").texture != null, "Retrato exposto")
		for i in 4:
			await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(out.path_join("rede.png")) == OK, "Captura")
		board.dismiss()
		hud.queue_free()
		return
	var last := board.picker.item_count - 1
	board.picker.item_selected.emit(last)
	_check(board.cards.has(board.picker.get_item_metadata(last)), "Colega fora da seleção inicial")
	board._pick(b.id)
	board.find_child("Recenter", true, false).pressed.emit()
	_check(board.center == b and hud.selected_id == a.id, "Navega sem trocar seleção")
	board.back.pressed.emit()
	_check(board.center == a, "Volta ao centro anterior")
	board._pick(b.id)
	board.find_child("VisitProfile", true, false).pressed.emit()
	_check(hud.selected_id == b.id and not hud.modal_open(), "Abrir ficha pelo retrato")
	hud._panel_box.find_child("OpenTeamNetwork", true, false).pressed.emit()
	board = hud._root.get_node("TeamNetwork")
	board.find_child("Talk", true, false).pressed.emit()
	_check(chat_id == b.id and not hud.modal_open(), "Encaminha conversa")
	var rival: Employee = sim.staff[1] if sim.staff[1] != a and sim.staff[1] != b else sim.staff[3]
	a.rel(rival.id).amizade = 80
	rival.rel(a.id).amizade = -76
	hud.show_person(a.id)
	hud._profile_tabs.current_tab = 2
	hud._panel_box.find_child("OpenTeamNetwork", true, false).pressed.emit()
	board = hud._root.get_node("TeamNetwork")
	_check(board.links[rival.id].label == "Atrito", "Simpatia unilateral não gera amizade")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	board._unhandled_input(esc)
	_check(hud.selected_id == a.id and not hud.modal_open(), "Esc volta ao perfil")
	hud.queue_free()
