extends "res://tools/boxing_camp_shots.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=boxing_weeks_runner
## Sem --headless, acrescente --out=DIR para capturar o gráfico e os controles.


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
	home._training("camp")
	home._terms("camp","acelerado")
	home._terms("cut","late")
	home._review_contract()
	_check(not UIManager.has_modal() and home._training_view == "weight","Excesso impede assinar")
	await _shot(home,"01-Peso")
	var action: Button = home.footer().find_children("*","Button",true,false).back()
	action.pressed.emit()
	_check(home._section == "deal","O botão de sobrepeso permite rever a duração")
	home._terms("camp","longo")
	home._terms("cut","gradual")
	home._training_tab("weeks")
	home._select_week(7)
	home._session("spar",12)
	home._select_week(11)
	home._session("rest",12)
	_check(home.prep.finish == "rest" and home.prep.schedule[7] == "spar","Agenda altera a reta final")
	await _shot(home,"02-Agenda")
	home._terms("finish","timing")
	_check(home.prep.schedule.back() == "tech","Reta final altera a última semana")
	home._auto_schedule()
	_check(not home.prep.has("schedule"),"Voltar ao calendário proposto")
	home._training_tab("weight")
	await _shot(home,"03-Balanca")
	home._terms("camp","normal")
	home._terms("cut","balanced")
	home._training_tab("weeks")
	_check(home._week == 0,"Nova duração reinicia a distribuição")
	home._select_week(4)
	await _shot(home,"04-AgendaCurta")
	home._review_contract()
	_check(UIManager.has_modal(),"Contrato em ordem")
	await _shot(home,"05-Contrato")
	UIManager.close_modal()
	_check(home.league.book(home.opp,home.focus,home.contract,home.camp,home.prep),"Contrato assinado")
	home._navigate("camp")
	for button: Button in home.content().find_children("*","Button",true,false):
		if button.text.begins_with("Ver o camp"):
			button.pressed.emit()
			break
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
