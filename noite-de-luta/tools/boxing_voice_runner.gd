extends "res://tools/boxing_runner.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=boxing_voice_runner
const League := preload("res://scripts/systems/boxing_world.gd")
const Match := preload("res://scripts/systems/boxing_match.gd")


func _exercise() -> bool:
	UIManager.goto("boxing",{"path":path,"seed":78})
	var home = UIManager.current()
	var l: League = home.league
	home._expand_circuit()
	_check(l.ladder.size() == 21 and l.w.fighters.size() == 294,"Circuito ampliado")
	home._all_weights()
	await _shot("01-categorias",home)
	UIManager.close_modal()
	home._start(l.ladder[2][10])
	for women: bool in [false,true]:
		var top := League.Record.leaders(l,women)
		_check(top.size() == (56 if women else 238),"Classificação por sexo")
		for i in range(1,top.size()):
			_check(top[i].score <= top[i-1].score,"Ordem dos pontos")
		home._rank_page = "geral"
		home._women = women
		home._navigate("ranking")
		await _shot("02-feminino" if women else "02-masculino",home,true)
	home._navigate("camp")
	home._training()
	home._book()
	home._live(home.league.pending,"career")
	var ring = UIManager.current()
	var full := AppSettings.fight_theater
	AppSettings.fight_theater = false
	ring._use_order("pressao|alta|regular|folego|duplo|pivo|livre|livre")
	var base: String = ring._order()
	ring._start_round()
	AppSettings.fight_theater = full
	ring.set_process(false)
	if not headless:
		for frame in 12:
			await get_tree().process_frame
	ring._stage.set_process(false)
	ring._stage.intro = false
	ring._clock = 10.0
	ring._feed()
	var known: Array = ring._round.beats.duplicate()
	var n: int = ring._index
	_check(n > 0 and ring._can_call(),"Comandos disponíveis com golpes já enviados")
	ring._call_menu()
	await _shot("03-corner",ring)
	_check(UIManager.has_modal() and ring._paused,"Relógio parado durante a escolha")
	_check(not ring._call("ilegal") and ring._call("baixo"),"Aceitar somente a ordem permitida")
	UIManager.close_modal()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not ring._paused and ring._clock == 10.0,"Retomar a partir do mesmo instante")
	_check(not ring._call("agora") and not ring._can_call(),"Uma única chamada")
	var command: String = ring._plans.back()[0]
	_check(command == base+"@11.baixo","Gravar hora e instrução")
	for i in n:
		_check(is_same(known[i],ring._round.beats[i]),"Preservar a fila de animação")
	var heard := 0
	for beat: Dictionary in ring._round.beats:
		for voice: Dictionary in beat.get("calls",[]):
			_check(beat.t >= 11 and voice.key == "baixo" and voice.side == 0,"O canto correto ouviu após a instrução")
			heard += 1
	_check(heard == 1 and known != ring._round.beats,"A instrução alcança as próximas trocas")
	ring._skip()
	_check(ring._state == "corner" and ring._manual and ring._order() == base,"Retorno ao plano após a chamada")
	UIManager.back()
	_check(l.restore(path,false) and l.pending.plans[0][0] == command,"Ler do arquivo no intervalo")
	home._live(l.pending,"career")
	ring = UIManager.current()
	_check(ring._order() == base and ring._manual and ring._engine.round_no == 1,"Reconstrução do canto")
	ring._start_round()
	ring.set_process(false)
	if not ring._full:
		ring._expand()
	if not headless:
		for frame in 12:
			await get_tree().process_frame
	ring._theater.press("call")
	_check(ring._theater.button("baixo") != null and ring._paused,"Escolha em tela cheia")
	await _shot("04-comandos",ring)
	ring._theater.press("cancel")
	_check(not ring._paused and ring._can_call(),"Cancelar sem gastar a intervenção")
	ring._pause()
	ring._theater.press("call")
	ring._theater.press("sair")
	_check(ring._paused and not ring._can_call() and ring._plans.back()[0].ends_with("@1.sair"),"Chamada em pausa")
	ring._skip()
	ring._resolve()
	_check(l.restore(path,false),"Reabrir carreira com 21 categorias")
	var row: Dictionary = l.journal.front()
	var replay = l.open_match(row)
	replay.replay(row.plans)
	_check(row.result == replay.result and row.plans[0][0] == command,"Reprodução exata da luta chamada")
	_check(League.Record.measure(l,l.player).get("n",0) == 1,"Última luta no estudo do rival")
	_check(not League.Record.measure(l,row.b).is_empty(),"Estudo do outro canto")
	_check(League.Record.hall(l).size() == l.legacy.size()+21,"Reinados ativos e encerrados")
	UIManager.back()
	home._rank_page = "hall"
	home._navigate("ranking")
	await _shot("04-reinados",home)
	home._live(row,"replay")
	ring = UIManager.current()
	ring._start_round()
	_check(not ring._can_call() and not ring._call("sair"),"Arquivo da TV imutável")
	ring._skip()
	UIManager.back()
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
	_check(await _exercise(),"Percurso da instrução ao vivo")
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
	print("Voz do córner • %d verificações, %d falhas" % [checks,failures])
	get_tree().quit(int(failures > 0))
