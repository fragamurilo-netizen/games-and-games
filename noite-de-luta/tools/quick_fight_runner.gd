extends "res://tools/menus_navegacao_runner.gd"
## godot --headless --script res://tools/design_shots.gd -- --runner=quick_fight_runner
## Com imagem, --out=DIR. Não cria nem apaga carreira ou modelos do jogador.
const Quick := preload("res://scripts/ui/screens/quick_fight_screen.gd")


func _run() -> void:
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	await UIManager.screens_ready()
	var before := GameManager.world
	var summary := GameManager.save_summary()
	var view := AppSettings.fight_view
	var text := AppSettings.no_rigs
	AppSettings.no_rigs = false
	UIManager.goto("menu")
	await _frames(6)
	await _shot("1-menu")
	# O cartaz com escolas e modelos virou o Duelo de estilos, aberto pela folha "A noite" da Luta rápida.
	if not await _open():
		get_tree().quit(1)
		return
	var quick := UIManager.current() as Quick
	_check(quick != null, "Luta rápida abre o duelo de estilos")
	await _shot("2-cartaz")
	_check(quick.content().size.x <= quick.size.x, "Cartaz cabe na tela")
	if await _tap("Duelos clássicos"):
		if await _tap(Styles.short("boxe") + " vs " + Styles.short("wrestling")):
			_check(quick._pair[0].base == "boxe" and quick._pair[1].base == "wrestling", "Confronto de estilos")
			_check(quick._pool.fighters.size() == 2 and GameManager.world == before, "O sorteio local preserva a carreira")
	var source := GameWorld.new()
	source.rng.seed = 4733
	var old := FighterGenerator.make(source, "M70", 76.0, 28, false, "BRA", "muay_thai")
	var data := Quick.Model.decode(JSON.stringify(Quick.Model.capture(source, old)))
	quick._select(0)
	await _frames(3)
	await _shot("3-estilo")
	UIManager.close_all_modals()
	await _frames(2)
	quick._choose(0, "bjj")
	_check(quick._pair[0].base == "bjj", "Escolha da escola")
	quick._change_division("F57")
	_check(not quick._use_model(0, data), "Modelo incompatível não substitui a atleta")
	quick._change_division("M70")
	_check(quick._use_model(0, data), "Modelo compatível na divisão de origem")
	_check(quick._pair[0].display_name() == old.display_name(), "Nome do modelo")
	_check(quick._pair[0].base == old.base, "Estilo do modelo")
	quick._select(1)
	await _frames(2)
	if await _tap("Editar"):
		var editor: Variant = UIManager.current()
		_check(editor._desk() == quick._pool and not editor._has_values(), "Editor só vê a dupla da exibição")
		editor._edit.draft.nickname = "Arco"
		editor._review()
		await _frames(3)
		await _tap("Aplicar ao cartaz")
		_check(UIManager.current() == quick and quick._pair[1].nickname == "Arco", "Edição devolvida ao cartaz")
		_check(GameManager.world == before and GameManager.save_summary() == summary, "Editor não gravou carreira")
	# 3 rounds, 5, 1: a linha dá a volta.
	await _tap("Rounds")
	await _tap("Rounds")
	await _tap("Você")
	await _tap("Arena")
	_check(quick._rounds == 1 and quick._side == "1" and quick._ring, "As linhas trocam rounds, lado e arena")
	quick._view = "2d"
	AppSettings.no_rigs = true
	await _tap("Lutar")
	var screen := UIManager.current() as FightScreen
	_check(screen != null and screen._pad != null, "Exibição abre o controle")
	var w := screen.world()
	var bout := screen._b
	var e := screen._e
	_check(w != before and GameManager.world == before, "Mundo separado")
	_check(e.ring and e.whole_fight() and e.rounds == 1, "Regulamento e duração do ringue")
	_check(e.control_side == 1 and screen._stage != null and screen._view3d == null, "Controle azul em 2D")
	_check(e.f[1].nickname == "Arco", "Edição aplicada à luta")
	_check(e.f[0] != quick._pair[0] and e.f[0].base == old.base, "Atleta copiado do cartaz")
	await _shot("4-luta")
	screen._set_control(-1)
	screen._clock = 99999.0
	screen._skip = true
	# Por tempo, não por quadros: o fim por nocaute ou finalização espera a cena do palco (uns 3 s),
	# e uma máquina rápida gasta 300 quadros antes disso.
	var limit := Time.get_ticks_msec() + 20000
	while screen._state != "done" and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_check(screen._state == "done" and bout.status == "feita" and not bout.result.is_empty(), "Resultado de exibição")
	_check(GameManager.world == before and GameManager.save_summary() == summary, "Carreira intacta")
	_check(AppSettings.fight_view == view and AppSettings.no_rigs, "Preferências da carreira intactas")
	await _shot("5-resultado")
	if screen._cinema:
		# Com a imagem inteira a revanche já está à mão, e a página do resultado abre pelo botão.
		var near: Array = screen._theater.extra.find_children("*", "Button", true, false).map(func(x: Button) -> String: return x.text.to_lower())
		_check(screen._theater.extra.visible and I18n.t("Revanche").to_lower() in near, "Revanche à mão na imagem inteira: %s %s" % [near, screen._state])
		# Durante a cerimônia a bandeja some depois de uns segundos: quem joga toca na imagem e ela volta.
		screen._theater.wake()
		await _tap("Ver resultado")
	# A exibição usa 2D mesmo com a carreira em outra câmera.
	AppSettings.fight_view = "octagon3d"
	if await _tap("CagePulse TV"):
		var replay := UIManager.current()
		_check(replay.world() == w and replay.get("_display") is FightStage2D, "Reprise mantém o mundo e a câmera da exibição")
		_check(AppSettings.fight_view == "octagon3d", "Reprise preserva a câmera da carreira")
		UIManager.back()
		await _frames(8)
		_check(UIManager.current() == screen and GameManager.world == before, "Reprise volta ao resultado sem trocar de carreira")
	_check(screen._series_score(-1) == Vector2i.ZERO, "Empate não dá ponto")
	var score := screen._series_score(int(bout.result.winner_id))
	if await _tap("Revanche"):
		var repeat := UIManager.current() as FightScreen
		_check(repeat.world() != w and repeat.world().seed != w.seed and repeat.params.series == score, "Revanche em mundo novo com o placar certo")
		_check(repeat._e.ring and repeat._e.rounds == 1 and repeat._e.control_side == 1 and repeat._view3d == null, "Mantém arena, rounds, canto inicial e câmera")
		_check(repeat._e.f[1].nickname == "Arco" and repeat._e.f[1] != e.f[1], "Revanche com cópia das fichas editadas")
		_check(repeat._series_score(repeat._b.a) == score + Vector2i.RIGHT and repeat._series_score(repeat._b.b) == score + Vector2i.DOWN, "Cada vitória vale um ponto")
		repeat._rematch(Vector2i(2,1))
		_check(UIManager.current() == repeat and GameManager.save_summary() == summary, "Duas vitórias fecham a série sem gravar a carreira")
	AppSettings.fight_view = view
	UIManager.back()
	await _frames(4)
	_check(UIManager.current() == quick, "Volta para o mesmo cartaz")
	quick._rounds = 5
	quick._ring = false
	quick._side = "-1"
	quick._view = "octagon3d"
	quick.refresh()
	await _frames(2)
	await _tap("Assistir")
	var second := UIManager.current() as FightScreen
	_check(second.world() != w and second._b != bout and second._b.status == "marcada", "Nova luta independente")
	_check(not second._e.ring and second._e.rounds == 5 and second._e.control_side == -1, "Grade e simulação")
	_check(second._view3d != null and second._pad == null, "Exibição em 3D sem controle")
	UIManager.back()
	await _frames(4)
	AppSettings.no_rigs = text
	print("Duelo de estilos · %d falhas" % fails)
	get_tree().quit(int(fails > 0))


func _open() -> bool:
	if not await _tap("Luta rápida"):
		return false
	var pick: Variant = UIManager.current()
	while not pick._loaded:
		await get_tree().process_frame
	pick._open_night()
	await _frames(3)
	return await _tap("Duelo de estilos")
