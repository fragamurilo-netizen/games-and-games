extends "res://tools/inicio_shots_runner.gd"
## godot --path . --resolution 600x1066 --script res://tools/design_shots.gd -- --runner=specials_shots_runner --out=DIR


func _shot(slug: String) -> void:
	if DisplayServer.get_name() == "headless":
		await _frames(2)
	else:
		await super._shot(slug)


func _run() -> void:
	# Sem tela só conferimos as chaves. Não inicie retratos que dependem
	# de frame_post_draw e podem ainda estar em execução ao sair.
	if DisplayServer.get_name() == "headless":
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := GameWorld.new()
	w.seed = 29345
	w.rng.seed = w.seed
	for sex in ["M70", "F57"]:
		for i in 15:
			var f := FighterGenerator.make(w, sex, 85 - i)
			w.fighters[f.id] = f
	GameManager.world = w
	var slot := -10000 - OS.get_process_id()
	GameManager.slot = slot
	Tutorial.skip(w)
	var before := w.to_dict().duplicate(true)
	UIManager.push("highlights")
	await _frames(10)
	UIManager.push("tv_specials")
	var tv = UIManager.current()
	await _shot("01-especiais")
	if tv._ids[0] != tv._pool[0].id or tv._ids[7] != tv._pool[7].id:
		push_error("A ordem dos convidados mudou sem sorteio")
	tv._pick(0)
	await _shot("02-elenco")
	tv._replace(tv._ids[1])
	tv._ring = true
	tv._night.start(tv._roster, tv._ids, false, true, 4755)
	tv._show_builder(false)
	for i in 4:
		tv._pick_winner(str(tv._night.pair_at(i)[0]))
		tv._play(false)
	tv._switch_program("bracket")
	await _shot("03-chave")
	tv._switch_program("archive")
	await _shot("03-reprises")
	tv._switch_program("fight")
	await _shot("03-semifinal")
	tv._play(true)
	await _frames(42)
	await _shot("04-assistir")
	var player = UIManager.current()
	if player.world() == w or player._b.id != 5:
		push_error("O GP não abriu a semifinal gravada")
	player._score()
	if not player._numbers.visible:
		push_error("Estatísticas da semifinal indisponíveis")
	UIManager.back()
	await _frames(20)
	tv._play(false)
	tv._play(false)
	await _shot("05-final")
	var rematch := Bout.new()
	rematch.id = 10000
	rematch.a = tv._ids[7]
	rematch.b = tv._ids[0]
	w.bouts[rematch.id] = rematch
	UIManager.push("tv_specials", {"rematch": rematch.id})
	var show = UIManager.current()
	if show._ids[0] != rematch.a or show._ids[7] != rematch.b or not show._planning:
		push_error("Revanche fora das quartas")
	UIManager.back()
	w.bouts.erase(rematch.id)
	tv._show_builder(true)
	tv._mode = "belt"
	tv._division = "F57"
	tv._invites()
	tv._ring = false
	tv.refresh()
	await _shot("06-defesas")
	tv._night.start(tv._roster, tv._ids, true, false, 889)
	tv._show_builder(false)
	tv._play(false)
	await _shot("07-defesa")
	if w.to_dict() != before:
		push_error("A TV alterou a carreira")
	DirAccess.remove_absolute(tv._night._path)
	print("Especiais | chave estável, troca de elenco, reprise, revanche, defesas e carreira intacta")
	get_tree().quit()
