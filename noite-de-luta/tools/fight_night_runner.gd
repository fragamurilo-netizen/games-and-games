extends "res://tools/menus_navegacao_runner.gd"
## Usar diretório de dados isolado. A noite de teste é gravada como uma partida normal.
const Screen := preload("res://scripts/ui/screens/fight_night_screen.gd")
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
	var night := UIManager.current() as Screen
	_check(night != null and night.content().size.x <= night.size.x, "Card cabe na tela")
	await _tap("Nova noite")
	await _tap("Tóquio")
	await _tap("3")
	await _tap("Substituir card")
	var w := night._world
	var first := night._pick
	_check(night._event.slots == 3 and night._event.city == "Tóquio", "Sede e número de lutas")
	_check(w.fighters.size() == 6 and w != career, "Duplas independentes")
	await _shot("2-evento")
	await _tap("Comparar")
	await _shot("2-comparar")
	await _tap("Voltar")
	await _tap("Editar confronto")
	var edit: Variant = UIManager.current()
	edit._change_division("F57")
	await _tap("1")
	await _tap("Aplicar ao card")
	_check(first.rounds == 1 and first.division == "F57" and w.fighter(first.b).division == "F57", "Mudança de categoria e duração")
	await _tap("Azul")
	await _tap("2D")
	await _tap("Entrar na luta")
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
	for frame in 300:
		if fight._state == "done":
			break
		await get_tree().process_frame
	_check(first.status == "feita" and not first.reel.is_empty(), "Partida ao vivo gravada")
	UIManager.back()
	await _frames(5)
	_check(night._pick != first, "Avança para a próxima luta")
	await _tap("Simular luta")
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
	await _tap("Simular luta")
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
		await _tap("Voltar ao resultado")
	UIManager.back()
	await _frames(5)
	await _tap("Nova noite")
	await _tap("7")
	await _tap("Substituir card")
	_check(night._event.slots == 7 and night._library.size() == 1, "Arquiva o evento anterior")
	await _tap("Noites anteriores")
	await _tap(night._library[0].name)
	_check(night._event.done and night._pick.result.winner_id == main.result.winner_id, "Abre noite concluída")
	await _tap("Voltar à noite atual")
	_check(night._event.slots == 7 and not night._event.done, "Preserva o card em andamento")
	_check(GameManager.world == career and GameManager.save_summary() == slots, "Carreira intacta")
	print("Noite de lutas · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
