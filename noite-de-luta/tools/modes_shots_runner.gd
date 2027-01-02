extends "res://tools/inicio_shots_runner.gd"
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=modes_shots_runner
const Desk := preload("res://scripts/ui/season_desk.gd")
var _failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		_failed += 1


func _shot(file: String) -> void:
	await _frames(5)
	var sc := UIManager.current().scroll()
	_check(sc.get_h_scroll_bar().max_value - sc.size.x <= 1.0, "Largura de " + file)
	if DisplayServer.get_name() != "headless":
		await super._shot(file)


func _run() -> void:
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	for president: bool in [false, true]:
		var w: GameWorld
		if president:
			w = Org.new_career("Prime Combat", "PC", "USA", Color.RED, Color.BLACK, Org.START_FUNDS[1], 2027)
		else:
			w = Career.new_career("Equipe Nova Era", "NE", "BRA", "Recife", Color.RED, Color.BLACK, 500000.0, 2027)
		GameManager.world = w
		Tutorial.skip(w)
		UIManager.goto("hub")
		await _frames(17)
		HubKit.desk(w, func() -> void: pass)
		await _frames(30)
		for f: Fighter in w.fighters.values():
			Repute.ensure(f)
		# Depois de a folha abrir: o que as fichas guardam de quem aparece (a fama) já está pronto.
		var rng := w.rng.state
		var before := JSON.stringify(w.to_dict()).sha256_text()
		var name := "presidente" if president else "empresario"
		var desk: Desk
		desk = _locate(UIManager._modals.back())
		if desk == null or desk._previews.is_empty():
			push_error("Sem painel")
			get_tree().quit(1)
			return
		if president:
			desk._move(1)
			desk._move(-1)
		var ev := desk._event
		var price: OptionRow = desk.find_child("Prices", true, false)
		while price.index < desk._previews.size() - 1:
			price.nudge(1)
		_check(desk._choice == desk._previews.size() - 1, "Seleção visual da faixa")
		await _frames(8)
		await _shot(name)
		_check(before == JSON.stringify(w.to_dict()).sha256_text() and w.rng.state == rng, "Prévia alterou a carreira")
		_check(Desk.apply_price(w, ev, -1) != "", "Preço inválido")
		_check(Desk.apply_price(w, ev, desk._choice) == "", "Aplicar faixa")
		var expected := float(desk._previews.back().net)
		var actual := float(Org.projection(w, ev).profit) if president else Career.weekly_net(w)
		_check(is_equal_approx(expected, actual), "O resultado diverge da projeção")
		if president:
			ev.closed = true
			_check(Desk.apply_price(w, ev, 0) != "", "Noite fechada")
		_check(w.rng.state == rng, "Sorteios intactos")
		print("Mesa da semana · ", name, " · ", desk._previews.size(), " faixas · ", _failed, " falhas")
	get_tree().quit(int(_failed > 0))


func _locate(root: Node) -> Desk:
	for child in root.get_children():
		if child is Desk:
			return child
		var desk := _locate(child)
		if desk != null:
			return desk
	return null
