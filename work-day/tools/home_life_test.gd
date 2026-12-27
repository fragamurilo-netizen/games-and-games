extends Node
## --tool=home_life_test. Para conferir a planta em Vulkan, acrescente --out=/pasta.
var count := 0
var failed := 0
var out := ""
var finished := false


func _check(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		failed += 1
		push_error(what)


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	for cid: String in ["agencia","advocacia","atendimento"]:
		_case(cid)
	await _display()
	print("HOME_REPORT ",JSON.stringify({"checks":count,"failed":failed}))
	get_tree().quit(1 if failed else 0)


func _case(cid: String) -> void:
	Campanha.reset()
	var sim := OfficeSim.new()
	sim.setup(cid,"f",1924)
	var home := HomeSim.new()
	home.setup("f",95)
	_check(home.family.all(func(m: Dictionary) -> bool: return m.especie != "gente" or m.idade >= 22), "Elenco adulto da casa")
	sim.report.entregues.append("Projeto de hoje")
	sim.boss.merge({"legal_news": "Uma ocorrência na firma.", "legal_day": 1,"legal_total":200,"detained":true},true)
	var company_balance := sim.money
	home.after_work(sim)
	home.arrive_home(18.6,1)
	var cash := home.balance
	_check(home.stories[0].id == "legal" and home.stories[0].texto.contains("200"),"Família reage à ocorrência de hoje")
	_check(home.balance == 480,"Saldo, contas e prêmio por entrega")
	home.arrive_home(18.6,1)
	_check(home.balance == cash,"Entrada repetida não gera renda")
	_check(not home.use(home.objects.find_kind("carro").id,"trabalho").ok,"Sem viagem antes de dormir")
	_check(home.decide("legal",1) and home.balance == cash-180,"Consulta pessoal com custo")
	_check(not home.decide("legal",1) and home.balance == cash-180,"Não repete escolha")
	_check(home.decide("feira",0) and home.promises.size() == 1,"Combina ajuda")
	_check(home.buy("mercado") and home.house.ingredientes == 9,"Abastece despensa")
	_check(sim.money == company_balance,"Despesas domésticas separadas das empresariais")
	var snap: Dictionary = JSON.parse_string(JSON.stringify(home.to_save()))
	var fresh := HomeSim.new()
	fresh.setup("f",56)
	fresh.from_save(snap)
	_check(fresh.balance == home.balance and fresh.promises.size() == 1 and is_equal_approx(fresh.hour, home.hour),"Reabre escolhas e orçamento")
	_check(not fresh.decide("feira",0),"Não repete a mesma escolha após restaurar")
	var affection: float = home.member("filho").afeto
	_check(home.use(home.objects.find_kind("escrivaninha").id,"licao").ok,"Revisa o projeto da faculdade")
	_check(home.promises.is_empty() and home.member("filho").afeto > affection + 6,"Cumpre o combinado")
	_check(not home.use(home.objects.find_kind("escrivaninha").id,"licao").ok,"Sem repetir bônus na mesma noite")
	var stove := home.objects.find_kind("fogao")
	home.house.ingredientes = 0
	_check(not home.use(stove.id,"cozinhar").ok,"Sem estoque não cozinha")
	home.sleep_until_morning()
	fresh.advance(400)
	fresh.sleep_until_morning()
	_check(Campanha.need("energia") < 0.99,"Madrugada diminui recuperação")
	_check(fresh.member("filho").afeto < affection and fresh.member("filho").memoria.contains("faltando"), "Combinado esquecido afeta vínculo")
	_check(fresh.member("conjuge").sala == "Z","Família na cozinha de manhã")
	_check(not fresh.use(fresh.objects.find_kind("cama_casal").id,"dormir").ok, "Sem pular o expediente")
	for d in range(2,8):
		fresh.arrive_home(18.9,d)
		_check(fresh.stories.size() == 1 and fresh.stories[0].id != "legal","Não repete notícia antiga")
		_check(fresh.decide(fresh.stories[0].id,0),"Decisão disponível em " + str(d))
		fresh.sleep_until_morning()
	fresh.balance = 1
	var stock := fresh.house.duplicate()
	_check(not fresh.buy("pizza") and fresh.house == stock,"Falha sem gasto quando não há saldo")


func _capture(name: String) -> void:
	if out.is_empty():
		return
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	_check(shot.save_png(out.path_join(name+".png")) == OK, "Captura " + name)
	print("HOME_SHOT ", name)


func _display() -> void:
	Campanha.reset()
	var home := HomeSim.new()
	home.setup("m",11)
	var sim := OfficeSim.new()
	sim.setup("agencia","m",902)
	home.after_work(sim)
	home.arrive_home(18.6,1)
	var panel := HomeScreen.new()
	var original := get_viewport().disable_3d
	add_child(panel)
	panel.bind(home,null)
	panel.done.connect(func() -> void: finished = true)
	panel.refresh()
	for i in 5:
		await get_tree().process_frame
	if not out.is_empty():
		for i in 20:
			if panel.view._actors.values().all(func(a: Dictionary) -> bool: return a.job == null):
				break
			await get_tree().process_frame
	_check(get_viewport().get_visible_rect().encloses(panel._quick.get_global_rect()),"Ação principal acessível")
	_check(get_viewport().disable_3d and not panel.view.view.disable_3d, "Só a casa desenha 3D durante a noite")
	for room: Dictionary in home.layout.rooms.values():
		_check(DB.surfaces.has(room.piso), "Piso instalado " + str(room.piso))
	await _capture("casa")
	panel._decide("feira",0)
	_check(home.promises.size() == 1,"Escolha na tela de casa")
	var mouse := InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = panel.view.eye.unproject_position(home.layout.room_center("S")) * panel.view.size / Vector2(panel.view.view.size)
	panel.view._gui_input(mouse)
	_check(panel._room == "S","Clique no piso da sala")
	for i in 3:
		await get_tree().process_frame
	panel.view.focus("S",true)
	await _capture("sala")
	for tab: String in HomeScreen.TABS:
		panel._page(tab)
		_check(panel._body.get_child_count() > 0,"Aba " + tab)
	panel._next()
	_check(not home.morning,"Dormir pede confirmação")
	panel._next()
	_check(home.morning and home.day == 2,"Amanheceu")
	for i in 3:
		await get_tree().process_frame
	await _capture("manha")
	panel._next()
	_check(finished,"Retorna ao trabalho")
	panel.visible = false
	_check(get_viewport().disable_3d == original,"Restaura a cena do escritório")
	panel.visible = true
	_check(get_viewport().disable_3d,"Retorna na noite seguinte")
	panel.queue_free()
	await get_tree().process_frame
	_check(get_viewport().disable_3d == original,"Restaura viewport ao fechar")
