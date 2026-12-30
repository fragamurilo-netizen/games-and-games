extends "res://tools/boxing_runner.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=boxing_corner_runner
## Com vídeo, acrescente --pc ou --tablet depois de -- para as outras telas.
const Match := preload("res://scripts/systems/boxing_match.gd")
const Report := preload("res://scripts/ui/components/boxing_report.gd")


func _press(ring: BaseScreen, text: String) -> void:
	for button: Button in ring.content().find_children("*","Button",true,false):
		if button.text.to_lower() == text.to_lower() and not button.disabled:
			button.pressed.emit()
			return
	_check(false,"Botão indisponível • " + text)


func _labels(view: BaseScreen) -> String:
	var labels := PackedStringArray()
	for label: Label in view.content().find_children("*","Label",true,false):
		labels.append(label.text)
	return " ".join(labels)


func _old(home, row: Dictionary) -> bool:
	for corner in [true,false]:
		var legacy := row.duplicate(true)
		legacy.erase("pro")
		legacy.corner = corner
		legacy.plans = []
		var engine = home.league.open_match(legacy)
		for round_data in engine.replay([]):
			legacy.plans.append(round_data.plans)
		home._live(legacy,"replay")
		var ring = UIManager.current()
		ring._resolve()
		_check(not ring._engine.pro and ring._engine.result == engine.result,"Reprise anterior aos ajustes")
		_press(ring,"Rounds")
		_check(ring._metric == "attack" and not "Reações ao plano" in _labels(ring),"Indicadores da época")
		UIManager.back()
	return true


func _calls(home, row: Dictionary) -> bool:
	var sample := row.duplicate(true)
	sample.plans = [["distancia@27.sair","corpo@63.baixo"]]
	home._live(sample,"replay")
	var ring = UIManager.current()
	ring._resolve()
	_press(ring,"Rounds")
	_press(ring,"R1")
	var notes := _labels(ring)
	_check("Jab e saída" in notes and "Mude para o corpo" in notes,"Instruções dos dois cantos")
	_check("Antes de ouvir" in notes and "0:27" in notes,"Momento e produção antes e depois da chamada")
	await _shot("11-voz",ring,true)
	UIManager.back()
	return true


func _inspect(ring, chart: String) -> void:
	_press(ring,chart)
	await _shot("06-" + chart,ring)
	_check(not "JURADO 1" in _labels(ring).to_upper(),"Sem papeletas no intervalo")
	_check(not "Plano" in _labels(ring),"Sem revelar o plano do outro canto")


func _exercise() -> bool:
	UIManager.goto("boxing",{"path":path,"seed":78})
	var home = UIManager.current()
	home._start(home.league.ladder[2][10])
	home._training()
	home._book()
	home._live(home.league.pending,"career")
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight" and ring._engine.pro,"Novas lutas com ajustes")
	var original: Dictionary = ring._row.duplicate(true)
	await _shot("01-plano",ring,true)
	var tip: Dictionary = ring._engine.suggest(0)
	_press(ring,"Aplicar")
	_check(ring._order() == tip.order,"Aplicar os oito canais")
	_press(ring,"Ajustes")
	_press(ring,"Finta")
	_press(ring,"Pivô")
	_press(ring,"30 s")
	_press(ring,"Toque")
	var order: String = ring._order()
	_check(Match.orders(order).slice(4) == ["isca","pivo","roubar","toque"],"Quatro ordens condicionais distintas")
	await _shot("02-ajustes",ring)
	_press(ring,"Plano")
	_press(ring,"Poupar")
	var manual: String = ring._order()
	_check(Match.orders(manual).slice(4) == Match.orders(order).slice(4),"Preservar ajustes ao mudar o ritmo")
	ring._simulate_one()
	_check(ring._state == "corner" and ring._plans[0][0] == manual,"Plano do R1 no histórico")
	_check(ring._order() == manual and ring._manual,"Retenção da ordem manual")
	await _shot("03-intervalo",ring)
	_check(not "JURADO 1" in _labels(ring).to_upper(),"Súmulas protegidas")
	var red: Dictionary = ring._history[0].stats[0]
	_check(red.jab_att + red.power_att == red.thrown and red.jab_hit + red.power_hit == red.landed,"Repartição de socos")
	_press(ring,"Análise")
	await _shot("04-analise",ring)
	_check(Report.accuracy(red) in _labels(ring),"Precisão visível")
	# Trocar as notas e a ordem oculta sem tocar no que foi visto no ringue
	# não pode mudar uma única linha da leitura de intervalo.
	var visible := _labels(ring)
	var cards: Array = ring._history[0].cards
	var plans: Array = ring._history[0].plans
	ring._history[0].cards = [[1,2],[3,4],[5,6]]
	ring._history[0].plans = [manual,"clinch"]
	ring.refresh()
	_check(_labels(ring) == visible,"O relatório de intervalo ignora dados privados")
	ring._history[0].cards = cards
	ring._history[0].plans = plans
	await _inspect(ring,"Defesa")
	await _inspect(ring,"Movimento")
	_check(ring._order() == manual,"Consultar conferência sem alterar o plano")
	var metrics: Dictionary = ring._history[0].stats[0].duplicate()
	UIManager.back()
	UIManager.goto("boxing",{"path":path})
	home = UIManager.current()
	home._live(home.league.pending,"career")
	ring = UIManager.current()
	_check(ring._order() == manual and ring._engine.round_no == 1,"Retomar após carregar o arquivo")
	_check(ring._history[0].stats[0] == metrics,"Retomar a análise sem sorteio novo")
	var book: String = ring._engine.suggest(0).order
	_press(ring,"Aplicar")
	_check(ring._order() == book,"Assistente usa o round já visto")
	var predicted: Dictionary = home.league.simulate(ring._plans)
	ring._resolve()
	_check(ring._engine.result == predicted,"Mesmo resultado com o plano do técnico")
	_check(ring._history.size() == predicted.round and ring._history.back().round == predicted.round,"Todas as parciais no laudo")
	await _shot("07-evolucao",ring,true)
	_press(ring,"Súmulas")
	_check(ring._report == "judges" and "JURADO 1" in _labels(ring).to_upper(),"Súmulas após o gongo")
	for j in 3:
		var a := 0
		var b := 0
		for r in ring._history:
			a += r.cards[j][0]
			b += r.cards[j][1]
		_check(predicted.cards[j] == [a,b] and "%d–%d" % [a,b] in _labels(ring),"Papeleta %d" % (j+1))
	await _shot("08-sumulas",ring)
	_press(ring,"Rounds")
	_press(ring,"R1")
	_check(ring._inspect == 0 and "Finta" in _labels(ring),"Plano original do R1 no relatório")
	await _shot("09-round",ring)
	_press(ring,"Bolsa")
	_check(ring._report == "payment" and home.cash(ring._row.net) in _labels(ring),"Balanço da luta")
	await _shot("10-bolsa",ring)
	var money: int = home.league.balance
	ring.footer().get_child(0).get_child(0).pressed.emit()
	_check(ring._mode == "replay" and ring._history.is_empty(),"Voltar ao início da reprise")
	ring._resolve()
	_check(ring._engine.result == predicted and home.league.balance == money,"Reprise idêntica e sem pagamento")
	UIManager.back()
	_check(await _calls(home,original),"Relatório com voz de córner")
	_check(_old(home,original),"Compatibilidade com as duas gerações de arquivo")
	return true


func _ready() -> void:
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	await UIManager.screens_ready()
	var prev := GameManager.world
	_check(await _exercise(),"Percurso completo de canto e relatório")
	_check(prev == GameManager.world,"Mundo de MMA intacto")
	UIManager.goto("menu")
	for i in 8:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Canto de boxe • %d verificações, %d falhas" % [checks,failures])
	get_tree().quit(int(failures > 0))
