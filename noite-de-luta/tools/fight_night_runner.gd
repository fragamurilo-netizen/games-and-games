extends "res://tools/menus_navegacao_runner.gd"
## Usar diretório de dados isolado. A noite de teste é gravada como uma partida normal.
const Screen := preload("res://scripts/ui/screens/fight_night_screen.gd")
const Desk := preload("res://scripts/ui/screens/card_builder_screen.gd")
const Night := preload("res://scripts/systems/fight_night.gd")


func _run() -> void:
	if FileAccess.file_exists(Night.FILE):
		printerr("O teste exige um diretório de dados vazio para proteger a noite do jogador.")
		get_tree().quit(1)
		return
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	# A página Escola é do painel de ações. O esquema de jogo tem a prova dele (`play_pad_runner`).
	AppSettings.fight_controls = "painel"
	var career := GameManager.world
	var slots := GameManager.save_summary()
	UIManager.goto("menu")
	await _frames(6)
	await _shot("1-menu")
	if not await _tap("Noite de lutas"):
		get_tree().quit(1)
		return
	# Sem noite guardada, o modo abre na mesa do card.
	var night := await _build(3) as Screen
	_check(night != null and night.content().size.x <= night.size.x, "Card cabe na tela")
	var w := night._world
	var first := night._pick
	_check(night._event.slots == 3 and night._world.event_counters["_arena"] == "Saitama Super Arena", "Sede e número de lutas")
	_check(w.fighters.size() == 6 and w != career, "Duplas independentes")
	await _shot("2-evento")
	await _tap("Comparar")
	await _shot("2-comparar")
	UIManager.close_all_modals()
	await _frames(2)
	await _tap("Editar confronto")
	var edit: Variant = UIManager.current()
	while not edit._loaded:
		await get_tree().process_frame
	edit._change_weight("F57")
	edit._show.rounds = 1
	edit._start()
	await _frames(4)
	_check(first.rounds == 1 and first.division == "F57" and w.fighter(first.b).division == "F57", "Mudança de categoria e duração")
	await _tap("Você")
	_check(night._side == "1", "O jogador fica com o azul")
	night._view = "2d"
	await _tap("Lutar")
	var fight := UIManager.current() as FightScreen
	_check(fight.world() == w and fight._e.ring and fight._e.control_side == 1, "Controle azul, ringue e card compartilhado")
	await _shot("3-luta")
	if fight._e.pos == "solto" and not fight._e.direct_school_actions().is_empty():
		fight._pad._press("more", -1)
		fight._pad._press("more", -1)
		_check(fight._pad._page == 2, "Página Escola")
		await _shot("3-escola")
	fight._set_control(-1)
	fight._clock = 99999.0
	fight._skip = true
	# Por tempo, não por quadros: o fim por nocaute ou finalização espera a cena do palco.
	var limit := Time.get_ticks_msec() + 20000
	while fight._state != "done" and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_check(first.status == "feita" and not first.reel.is_empty(), "Partida ao vivo gravada")
	UIManager.back()
	await _frames(5)
	_check(night._pick != first, "Avança para a próxima luta")
	await _tap("Simular")
	var replay := Night.restore()
	if replay == null:
		_check(false, "Abre o arquivo da noite")
		get_tree().quit(1)
		return
	_check(replay.fighters.size() == 6, "Retomar sem incluir atletas de outras ligas")
	_check(Night.totals(replay) == Night.totals(w) and Night.totals(w).done == 2, "Retomar placar")
	_check(night._pick.main_event, "Próxima luta é a principal")
	var expected := Night.engine(replay, replay.bout(night._pick.id)).run_all()
	var main := night._pick
	await _tap("Simular")
	_check(main.result.stats == expected.stats and main.result.method == expected.method, "Reproduz os mesmos números depois de recarregar")
	_check(night._event.done and Night.totals(w).done == 3 and Night.totals(w).sig_land > 0, "Fim da noite e estatísticas")
	await _shot("4-placar")
	UIManager.back()
	await _frames(4)
	await _tap("Noite de lutas")
	night = UIManager.current() as Screen
	_check(night._event.done and night._world != w and night._pick.result.winner_id == main.result.winner_id, "Resultados mantidos ao voltar pelo menu")
	await _tap("Ver resultado")
	if await _tap("CagePulse TV"):
		_check(UIManager.current().world() == night._world, "Reprise do arquivo restaurado")
		await _frames(8)
		UIManager.back()
		await _frames(8)
	UIManager.back()
	await _frames(5)
	await _tap("Nova noite")
	night = await _build(7) as Screen
	_check(night._event.slots == 7 and night._library.size() == 1, "Arquiva o evento anterior")
	await _tap("Noites anteriores")
	await _tap(night._library[0].name)
	_check(night._event.done and night._pick.result.winner_id == main.result.winner_id, "Abre noite concluída")
	await _tap("Voltar à noite atual")
	_check(night._event.slots == 7 and not night._event.done, "Preserva o card em andamento")
	_check(GameManager.world == career and GameManager.save_summary() == slots, "Carreira intacta")
	print("Noite de lutas · %d falhas" % fails)
	get_tree().quit(int(fails > 0))


## Monta o card pela mesa e abre os portões. Devolve a tela da noite.
func _build(count: int) -> Control:
	await _frames(4)
	var desk := UIManager.current() as Desk
	_check(desk != null, "A mesa do card abre")
	while not desk._loaded:
		await get_tree().process_frame
	desk._bouts.clear()
	desk._show.comp = "rizin"
	desk._show.arena = Desk.Show.HOME.rizin
	desk.refresh()
	await _frames(2)
	desk._set_count(count)
	await _frames(2)
	_check(desk._bouts.size() == count, "Card completo com lutas da casa")
	await _tap("Abrir os portões")
	await _frames(4)
	return UIManager.current()
