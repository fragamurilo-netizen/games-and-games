extends "res://tools/boxing_camp_shots.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=boxing_weeks_runner
## Sem --headless, acrescente --out=DIR para capturar o gráfico e os controles.


const Tela := preload("res://tools/tela.gd")


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 7:
		await get_tree().process_frame
	await UIManager.screens_ready()
	var path := "user://weeks-%d.cpb" % Time.get_ticks_usec()
	UIManager.goto("boxing",{"path":path,"seed":78})
	var home = UIManager.current()
	home._start(home.league.ladder[2][10])
	home.league.w.fighter(home.league.player).natural_kg = 73.1
	home._training()
	home._terms("camp","acelerado")
	home._terms("cut","late")
	home._sign()
	_check(UIManager.has_modal() and home.league.pending.is_empty(),"Excesso impede assinar e abre a balança")
	await _shot(home,"01-Peso")
	UIManager.close_modal()
	_check(Tela.button(home.footer(),"Ajustar o peso") != null and Tela.button(home.footer(),"Assinar") == null,"A tecla do rodapé leva à balança")
	Tela.tap(home.footer(),"Ajustar o peso")
	_check(UIManager.has_modal() and Tela.has(UIManager.top_modal(),"Duração"),"A balança permite rever a duração")
	home._terms("camp","longo")
	home._terms("cut","gradual")
	_check(Tela.button(home.footer(),"Assinar contrato") != null,"Com o peso em ordem dá para assinar")
	await _shot(home,"03-Balanca")
	UIManager.close_modal()
	home._open_work()
	home._select_week(7)
	home._session("spar",12)
	home._select_week(11)
	home._session("rest",12)
	_check(home.prep.finish == "rest" and home.prep.schedule[7] == "spar","Agenda altera a reta final")
	await _shot(home,"02-Agenda")
	home._terms("finish","timing")
	_check(home.prep.schedule.back() == "tech","Reta final altera a última semana")
	_check(Tela.tap(UIManager.top_modal(),"Voltar à agenda da equipe") and not home.prep.has("schedule"),"Voltar ao calendário proposto")
	home._select_week(0)
	var before: String = home._estimate().training.sessions[0].key
	_check(Tela.tap(UIManager.top_modal(),"Semana 1") and home._estimate().training.sessions[0].key != before,"Tocar na semana troca a sessão")
	home._auto_schedule()
	home._terms("camp","normal")
	home._terms("cut","balanced")
	_check(home._week == 0,"Nova duração reinicia a distribuição")
	home._select_week(4)
	await _shot(home,"04-AgendaCurta")
	UIManager.close_modal()
	await _shot(home,"05-Contrato")
	_check(Tela.button(home.footer(),"Assinar contrato") != null,"Contrato em ordem")
	_check(home.league.book(home.opp,home.focus,home.contract,home.camp,home.prep),"Contrato assinado")
	home._navigate("camp")
	_check(Tela.tap(home.content(),"Ver o camp"),"O camp assinado fica à vista")
	_check(UIManager.has_modal(),"Agenda congelada no contrato")
	await _shot(home,"06-CampAssinado")
	UIManager.close_modal()
	UIManager.goto("menu")
	for i in 5:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Boxe · agenda e pesagem na tela · %d falhas" % failures)
	get_tree().quit(int(failures > 0))
