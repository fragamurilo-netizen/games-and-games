extends "res://tools/inicio_shots_runner.gd"
## Momentos para mostrar (Moment): grava as imagens que o jogador guarda (cartaz da luta, vitória,
## novo campeão e capa do Combate) e a noite da luta com o botão "Salvar o cartaz".
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=moment_shots_runner --out=DIR


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.is_pro())
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in free.slice(0, 2):
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 4}
	# Até a primeira noite de luta da casa.
	var night: Bout = null
	for i in 20:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		var pend := Career.pending_user_bouts(w)
		if not pend.is_empty():
			night = pend[0]
			break
		Career.advance_week(w, true)
	if night != null:
		UIManager.goto("hub")
		UIManager.push("fight_plan", {"bout": night.id})
		await _shot("00-noite-com-botao")
		var img: Image = await Moment.render(func() -> Control: return Moment.fight_poster(w, night))
		img.save_png("%s/%s01-cartaz.png" % [out_dir, prefix])
		print("[tela] 01-cartaz")
	# Uma vitória e um cinturão do mundo (qualquer luta feita serve para o cartaz).
	for i in 10:
		Career.advance_week(w, true)
	var win: Bout = null
	var belt: Bout = null
	for b: Bout in w.bouts.values():
		if b.status != "feita" or int(b.result.get("winner_id", -1)) < 0:
			continue
		if b.title and belt == null:
			belt = b
		elif not b.title and win == null and String(b.result.get("method", "")) in ["KO", "TKO", "FIN"]:
			win = b
	if win != null:
		var i2: Image = await Moment.render(func() -> Control: return Moment.win_poster(w, win))
		i2.save_png("%s/%s02-vitoria.png" % [out_dir, prefix])
		print("[tela] 02-vitoria")
	if belt != null:
		var i3: Image = await Moment.render(func() -> Control: return Moment.win_poster(w, belt))
		i3.save_png("%s/%s03-campeao.png" % [out_dir, prefix])
		print("[tela] 03-campeao")
	Combate.ensure(w)
	var i4: Image = await Moment.render(func() -> Control: return Moment.combate_cover(w))
	i4.save_png("%s/%s04-combate.png" % [out_dir, prefix])
	print("[tela] 04-combate")
	GameManager.delete_save()
	get_tree().quit()
