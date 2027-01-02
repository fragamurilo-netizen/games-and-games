extends "res://tools/luta_rapida_runner.gd"
## Torneio, Noite de lutas e Arcade de ponta a ponta, em diretório de dados isolado.
## bash tools/ci_run.sh modos res://tools/design_shots.gd -- --runner=modos_runner [--ficticio]
## Com tela, grava as fotos de cada fase em --out.
const Cup := preload("res://scripts/systems/cup_run.gd")
const Arcade := preload("res://scripts/systems/arcade_run.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Builder := preload("res://scripts/ui/screens/card_builder_screen.gd")
const Select := preload("res://scripts/ui/screens/select_screen.gd")


func _run() -> void:
	AppSettings.world_real = not "--ficticio" in OS.get_cmdline_user_args()
	if "--alta" in OS.get_cmdline_user_args():
		AppSettings.fight_quality = 2
	for path: String in [Cup.file(), Cup.file(Cup.HISTORY), Arcade.file(), Arcade.file(Arcade.SCORES), Builder.path(), Night.FILE]:
		if FileAccess.file_exists(path):
			if "--limpo" in OS.get_cmdline_user_args():
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			else:
				printerr("O teste exige um diretório de dados vazio para proteger as partidas do jogador.")
				get_tree().quit(1)
				return
	AppSettings.fight_view = "2d"
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5)
	UIManager.goto("menu")
	await _frames(6)
	await _shot("m1-menu")
	if only in ["", "competicao"]:
		await _cup()
	if only in ["", "noite"]:
		await _night()
	if only in ["", "arcade"]:
		await _arcade()
	await _close()


func _loaded(screen: Variant) -> void:
	# O limite é em tempo: sem desenhar, milhares de quadros passam antes de o elenco chegar.
	var limit := Time.get_ticks_msec() + 60000
	while not screen._loaded and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_check(screen._loaded, "Elencos prontos")
	await _frames(6)


## Escolhe o atleta na tela de seleção aberta por um modo.
func _choose(at: int) -> Fighter:
	var s := UIManager.current() as Select
	_check(s != null and s._solo, "A seleção de um atleta abre")
	await _wait_ready(s)
	s._wheels[0].go(at)
	await _settle()
	await _shot("m2-escolha")
	_fits(s)
	var f := s._pick[0]
	await _pad(JOY_BUTTON_START)
	await _frames(6)
	return f


func _cup() -> void:
	UIManager.goto("menu")
	await _tap("Torneio")
	var c: Variant = UIManager.current()
	await _loaded(c)
	await _shot("c1-montar")
	await _tap("Escolher lutador")
	var me := await _choose(5)
	_check(UIManager.current() == c and c._mine.display_name() == me.display_name(), "O atleta volta para o torneio")
	await _shot("c2-montar")
	await _tap("Começar torneio")
	var run: Cup = c._run
	_check(run != null and run.state.cards.size() == 8 and run.stage_total() == 3, "Chave de oito")
	var first := (run.state.stages[0] as Array).map(func(m: Dictionary) -> int: return m.a + m.b)
	_check(first == [7, 7, 7, 7], "Cabeças de chave cruzam com os últimos")
	_check(not run.mine().is_empty(), "O jogador tem luta na primeira fase")
	await _shot("c3-chave")
	await _tap("Lutar")
	var fight := UIManager.current() as FightScreen
	_check(fight != null and fight.world().fighter(fight._b.a).display_name() == me.display_name(), "O jogador entra no canto vermelho")
	await _finish(fight)
	UIManager.back()
	await _frames(6)
	_check((run.state.stages[0] as Array).filter(func(m: Dictionary) -> bool: return m.has("w")).size() == 1, "O resultado entra na chave")
	c._simulate_others()
	_check(run.state.stages.size() == 2, "A fase seguinte abre sozinha")
	await _frames(4)
	await _shot("c4-semifinal")
	var again: Cup = Cup.restore()
	_check(again != null and again.state.stages.size() == 2 and again.stage() == run.stage(), "Retoma a chave do arquivo")
	for guard in 12:
		if run.finished():
			break
		run.simulate(c._pick)
		c._after()
	c.refresh()
	_check(run.finished() and Cup.history().size() == 1, "Um campeão, guardado uma vez")
	await _settle()
	await _shot("c5-campeao")
	await _tap("Novo torneio")
	_check(Cup.restore() == null, "Começa do zero")
	await _tap("Formato")
	_check(c._format == "temporada", "O formato troca na linha")
	await _tap("Só assistir")
	await _tap("Começar torneio")
	run = c._run
	_check(run.state.cards.size() == 6 and run.state.stages.size() == 5, "Seis atletas em cinco rodadas")
	var met := {}
	for stage: Array in run.state.stages:
		for m: Dictionary in stage:
			met[Vector2i(mini(m.a, m.b), maxi(m.a, m.b))] = true
	_check(met.size() == 15, "Todos contra todos, sem repetir")
	c._simulate_others()
	await _frames(4)
	await _shot("c6-temporada")
	for guard in 20:
		if run.finished():
			break
		c._simulate_others()
	var table := run.table()
	_check(run.finished() and run.champion() in [table[0].i, table[1].i], "A final sai dos dois primeiros")
	c._quit()


func _night() -> void:
	UIManager.goto("menu")
	await _tap("Noite de lutas")
	await _frames(6)
	var b := UIManager.current() as Builder
	_check(b != null, "Sem noite guardada, abre a mesa do card")
	if b == null:
		return
	await _loaded(b)
	_check(b._bouts.size() == Builder.START, "A mesa abre com um card pronto para lutar")
	b._bouts.clear()
	b.refresh()
	await _tap("Adicionar luta")
	var s := UIManager.current() as Select
	await _wait_ready(s)
	s._cycle("belt", 1)
	await _shot("n1-dupla")
	var pair := s._pair()
	s._start()
	await _frames(6)
	_check(UIManager.current() == b and b._bouts.size() == 1 and b._bouts[0].belt and b._bouts[0].rounds == 5, "A dupla entra no card com cinturão")
	b._set_count(5)
	await _frames(4)
	_check(b._bouts.size() == 5 and b._fighter(b._bouts[4], "a").display_name() == pair[0].display_name(), "Completa o card e mantém a principal")
	await _shot("n2-card")
	var names := {}
	for row: Dictionary in b._bouts:
		names[b._fighter(row, "a").display_name()] = true
		names[b._fighter(row, "b").display_name()] = true
	_check(names.size() == 10, "Ninguém luta duas vezes")
	b._move(0, 1)
	b._edit(1)
	await _frames(4)
	s = UIManager.current() as Select
	await _wait_ready(s)
	_check(s._pick[0].display_name() == b._fighter(b._bouts[1], "a").display_name() and s._pick[1].display_name() == b._fighter(b._bouts[1], "b").display_name(), "Editar abre com a mesma dupla")
	UIManager.back()
	await _frames(4)
	await _tap("Abrir os portões")
	await _frames(6)
	var n: Variant = UIManager.current()
	_check(n.screen_name == "fight_night" and n._event.slots == 5, "A noite começa")
	await _shot("n3-noite")
	var order := []
	for i in 5:
		order.append(n._pick.id)
		if i == 0:
			n._side = "-1"
			n._open()
			await _frames(6)
			await _finish(UIManager.current())
			UIManager.back()
			await _frames(6)
		else:
			n._simulate()
	_check(order == Array(n._event.bouts) and n._event.done, "As lutas vêm em ordem até a principal")
	var kept := Night.restore()
	_check(kept != null and kept.has_meta(&"show") and kept.event_counters.has("_arena"), "Competição e arena ficam no arquivo")
	await _shot("n4-fim")
	n._new_card()
	await _frames(6)
	_check(UIManager.current() is Builder and Night.archived().size() >= 1, "A noite encerrada vai para o arquivo")


func _arcade() -> void:
	UIManager.goto("menu")
	await _tap("Arcade")
	var a: Variant = UIManager.current()
	await _loaded(a)
	await _shot("a1-abertura")
	await _tap("Escolher lutador")
	await _choose(12)
	var run: Arcade = a._run
	_check(UIManager.current() == a and run != null and run.state.floors.size() == 8, "Torre de oito andares")
	var levels := []
	for i in 8:
		levels.append(run.rival(i).level())
	_check(levels[0] < levels[4] and levels[4] < levels[6], "Os rivais ficam mais fortes: %s" % [levels])
	_check(run.state.floors[7].rule == "chefe" and int(run.state.floors[7].show.rounds) == 5, "O chefe vale cinturão em cinco rounds")
	await _shot("a2-torre")
	await _tap("Lutar")
	await _finish(UIManager.current())
	UIManager.back()
	await _frames(6)
	_check(run.state.log.size() == 1 and (int(run.state.floor) == 1 or run.state.down), "O resultado conta na torre")
	# Vitória e derrota forçadas: a tela depende do estado, não de quem ganhou a simulação.
	run.state.down = false
	_force(run, true)
	a._won = run.points(_card)
	a.refresh()
	await _shot("a3-vitoria")
	_force(run, false)
	a.refresh()
	await _frames(4)
	_check(run.state.down and is_instance_valid(a._digit) and not a._timer.is_stopped(), "A derrota abre a contagem")
	await _shot("a4-continuar")
	var credits := int(run.state.credits)
	a._continue()
	_check(not run.state.down and int(run.state.credits) == credits - 1, "Continuar gasta uma ficha")
	_force(run, false)
	a.refresh()
	for i in 11:
		a._tick()
	_check(run.state.over and not run.cleared() and Arcade.scores().size() == 1, "A contagem zerada encerra a corrida e vai para o placar")
	await _shot("a5-fim")
	await _tap("Jogar de novo")
	a._run = Arcade.create(Roster.fighters("ufc", "F57")[2], "facil", 11)
	run = a._run
	for i in 6:
		_force(run, true)
	a.refresh()
	_check(run.cleared() and run.state.over and Arcade.scores().size() == 2, "Vencer o chefe fecha a torre")
	await _settle()
	await _shot("a6-campea")
	a._quit()
	_check(Arcade.restore() == null, "Nova corrida")


var _card: Bout


func _force(run: Arcade, win: bool) -> void:
	var w := run.card_for()
	var b: Bout = w.bouts.values()[0]
	b.status = "feita"
	b.result = {"method": "TKO", "round": 2, "time": 131.0, "winner_id": b.a if win else b.b,
		"stats": [{"sig_land": 41}, {"sig_land": 8}]}
	_card = b
	run.record(w)
