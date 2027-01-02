extends "res://tools/modos_cenas_runner.gd"
## Fotos do boxe em cada ponto da carreira: a escolha, a luta avulsa, o torneio, o acerto da luta, a academia, a TV.
## --runner=boxe_cenas_runner --out=DIR [--so=escolha,avulsa,chave,carreira,acerto,assinada,academia,ranking,tv,opcoes,ficha]

var _home: Variant


func _boxing(career: bool) -> void:
	UIManager.goto("menu")
	await _frames(2)
	var path := "user://boxe-fotos-%d.cpb" % Time.get_ticks_usec()
	UIManager.push("boxing", {"path": path, "seed": 78})
	_home = UIManager.current()
	await _frames(4)
	if career:
		_home._start(_home.league.ladder[2][10])
		await _frames(3)


func _page(tab: String, label: String) -> void:
	_home._navigate(tab)
	await _frames(3)
	await _snap(label)


func _escolha() -> void:
	await _boxing(false)
	await _snap("boxe-entrada")
	await _page("choose", "boxe-escolha")


func _avulsa() -> void:
	await _boxing(false)
	await _page("quick", "boxe-avulsa")


func _chave() -> void:
	await _boxing(false)
	_home._cup_drop()
	await _page("cup", "boxe-torneio")
	_home._cup_start()
	_home._cup_sim()
	_home._cup_sim()
	await _snap("boxe-chave")
	_home._cup_sim(true)
	await _snap("boxe-campeao")
	_home._cup_drop()


func _carreira() -> void:
	await _boxing(true)
	await _snap("boxe-carreira")


func _acerto() -> void:
	await _boxing(true)
	_home._training()
	await _frames(3)
	await _snap("boxe-acerto")
	for sheet: Array in [["_open_work", "boxe-treino"], ["_open_scale", "boxe-balanca"], ["_open_bill", "boxe-conta"], ["_scout", "boxe-rival"]]:
		_home.call(sheet[0])
		await _frames(3)
		await _snap(sheet[1])
		UIManager.close_all_modals()
		await _frames(3)


func _assinada() -> void:
	await _boxing(true)
	_home._training()
	_home._book()
	await _frames(3)
	await _snap("boxe-coletiva")
	UIManager.close_all_modals()
	await _frames(3)
	await _snap("boxe-assinada")
	_home._live(_home.league.pending, "career")
	await _frames(3)
	await _snap("boxe-canto")


func _academia() -> void:
	await _boxing(true)
	_home.league.balance = 60000
	for d: int in [6, 1]:
		_home.league.gym.sign(_home.league, int(_home.league.ladder[d][13]))
	await _page("gym", "boxe-academia")
	_home._recruit()
	await _frames(3)
	await _snap("boxe-mercado")


func _ranking() -> void:
	await _boxing(true)
	await _page("ranking", "boxe-ranking")
	for key: String in ["geral", "hall"]:
		_home._rank_page = key
		_home.refresh()
		await _snap("boxe-" + key)


func _tv() -> void:
	await _boxing(true)
	for k in 3:
		_home.opp = 0
		_home.refresh()
		if _home.league.options().is_empty():
			break
		_home.opp = _home.league.options()[0]
		_home._training()
		_home._book()
		var row: Dictionary = _home.league.pending
		_home._live(row, "career")
		await _frames(3)
		UIManager.current()._resolve()
		await _frames(2)
		UIManager.back()
		await _frames(2)
	await _page("camp", "boxe-depois")
	await _page("tv", "boxe-tv")


func _opcoes() -> void:
	await _boxing(true)
	_home._options()
	await _frames(3)
	await _snap("boxe-opcoes")


func _ficha() -> void:
	await _boxing(true)
	_home._bio(_home.league.w.fighter(_home.league.ladder[2][0]))
	await _frames(3)
	await _snap("boxe-ficha")
	UIManager.close_all_modals()
	_home._division_story(2)
	await _frames(3)
	await _snap("boxe-cinturoes")
	UIManager.close_all_modals()
	_home._ledger()
	await _frames(3)
	await _snap("boxe-extrato")
