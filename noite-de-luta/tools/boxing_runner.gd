extends Node
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=boxing_runner
var out_dir := "user://boxe-teste"
var failures := 0
var checks := 0
var path := "user://boxe-teste-%d.cpb" % Time.get_ticks_usec()
var headless := DisplayServer.get_name() == "headless"


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _shot(title: String, page: BaseScreen, portraits := false) -> void:
	for frame in (2 if headless else 6):
		await get_tree().process_frame
	if not headless:
		if portraits:
			for frame in 1300:
				if Portraits.pending() == 0:
					break
				await get_tree().process_frame
			for frame in 4:
				await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(title + ".png"))
	var view := page.scroll()
	_check(view.get_h_scroll_bar().max_value <= view.size.x + 2.0, "Largura " + title)
	print("Boxe ",title)


func _ready() -> void:
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	UIManager.goto("menu")
	await _shot("00-menu",UIManager.current())
	var prev := GameManager.world
	UIManager.push("boxing",{"path":path,"seed":78})
	var home = UIManager.current()
	await _shot("01-escolha",home,true)
	_check(home.league.player == 0 and home.league.w.fighters.size() == 112,"Elenco")
	home._navigate("quick")
	home.group = 6
	home.refresh()
	await _shot("02-exibicao",home,true)
	if headless:
		_check(Portraits._jobs.is_empty(), "Fila de retratos desativada durante a exibição")
	home.group = 2
	home._navigate("choose")
	home._start(home.league.ladder[2][10])
	await _shot("03-carreira",home,true)
	home._training()
	await _shot("04-treino",home,true)
	UIManager.close_modal()
	home._book()
	await _shot("04b-coletiva",home,true)
	_check(home.Talk.open(home.league),"Coletiva aberta depois de assinar")
	home.Talk.pick(home.league,"provocar")
	home.refresh()
	await _shot("04c-coletiva-respondida",home,true)
	_check(home.league.pending.press.k == "provocar","Resposta guardada")
	home._live(home.league.pending,"career")
	var ring = UIManager.current()
	await _shot("05-luta",ring,true)
	_check(ring.screen_name == "boxing_fight","Abertura")
	ring._start_round()
	ring._stage.intro = false
	ring._speed = 1
	ring._stage.time_scale = 2.0
	if headless:
		for frame in 300:
			ring._stage._process(1.0/30.0)
			ring._process(1.0/30.0)
			if ring._shown > 1:
				break
	else:
		for i in 230:
			await get_tree().process_frame
			if ring._index >= 8:
				break
	await _shot("06-ringue",ring)
	_check(ring._stage.ring and ring._stage.boxing,"Ringue")
	ring._pause()
	var time: float = ring._clock
	await get_tree().process_frame
	_check(ring._clock == time, "Pausa")
	_check(ring._shown > 0 and ring._shown <= ring._index, "Lances exibidos")
	var beats: Array = ring._round.beats
	var shown: int = ring._shown
	var secs := int(ring._engine.limit)
	_check(DamageMap.boxing_round(beats,0,secs).is_empty(), "Sem antecipar o primeiro lance")
	_check(DamageMap.boxing_round(beats,shown,secs) == DamageMap.boxing_round(beats.slice(0,shown),shown,secs), "Sem antecipar dano")
	if shown > 0:
		var red: Dictionary = beats[shown-1].stats[0]
		_check(ring._score[0].text == "%d / %d" % [red.landed,red.thrown], "Placar do contato")
	ring._open_damage()
	await _shot("06a-danos",ring)
	UIManager.close_modal()
	await get_tree().process_frame
	_check(ring._paused and ring._clock == time, "Mapa mantém a pausa")
	ring._expand()
	await _shot("06b-ampliado",ring)
	_check(ring._stage.size.x >= ring._stage.size.y and ring._stage.bug.r == 1, "Placar em tela ampla")
	_check(ring._stage.theater and ring._theater.awake(), "Tela cheia com placar pequeno e comandos")
	ring._theater.press("score")
	_check(not ring._stage.theater_score, "Boxe sem placar")
	ring._theater.press("score")
	ring._expand()
	_check(not ring._stage.theater and ring._theater == null, "Volta aos painéis")
	ring._pause()
	if headless:
		ring._speed = 2
		ring._stage.time_scale = 6
		for frame in 3600:
			if ring._state != "live":
				break
			ring._stage._process(1.0/30.0)
			ring._process(1.0/30.0)
		_check(ring._state == "corner", "Round completo sem pular")
		_check(ring._shown == beats.size(), "Todos os lances chegaram ao placar")
	if ring._state == "live":
		ring._skip()
	if ring._state == "corner":
		await _shot("07-intervalo",ring)
		UIManager.back()
		home._live(home.league.pending, "career")
		ring = UIManager.current()
		_check(ring._engine.round_no == 1, "Retomada")
		_check(ring._reports.size() == 1 and ring._reports[0] == DamageMap.boxing_round(beats,beats.size(),secs), "Mapa ao retomar")
		ring._plan = "contra"
		ring._resolve()
	await _shot("08-veredito",ring,true)
	_check(ring._reports.size() == ring._engine.round_no, "Mapa até o veredito")
	ring._open_damage()
	await _shot("08b-mapa",ring)
	UIManager.close_modal()
	await get_tree().process_frame
	_check(home.league.cycle == 1 and home.league.journal.size()==1 and home.league.archive.size()==16,"Liquidação")
	UIManager.back()
	home._navigate("ranking")
	await _shot("09-ranking",home,true)
	home._navigate("tv")
	await _shot("10-tv",home)
	var money: int = home.league.balance
	for bout in [home.league.journal[0],home.league.archive[0]]:
		home._live(bout,"replay")
		ring = UIManager.current()
		ring._resolve()
		_check(ring._engine.result == bout.result, "Mesmo resultado na TV")
		_check(ring._reports.size() == ring._engine.round_no and ring._reports.back().size() == 2, "Mapa na reprise")
		UIManager.back()
	_check(money == home.league.balance and home.league.cycle == 1,"Reprise não paga bolsa")
	home._navigate("settings")
	await _shot("11-opcoes",home)
	UIManager.back()
	UIManager.push("boxing",{"path":path})
	home = UIManager.current()
	_check(home.league.player > 0 and home.league.cycle == 1 and home.league.balance == money,"Save independente")
	_check(prev == GameManager.world,"Carreira de MMA preservada")
	print("Circuito de boxe • %d verificações, %d falhas" % [checks,failures])
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	get_tree().quit(1 if failures else 0)
