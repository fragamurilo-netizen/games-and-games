extends Node
## Capturas do Início do empresário (e do Mundo, a tela que leva o resto), dobra por dobra, num
## começo de carreira com três lutadores e pendências na mesa. Diz no fim quantas dobras cada tela
## ocupa (a meta do estudo de melhorias é o Início numa dobra só).
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=inicio_shots_runner --out=DIR [--weeks=6]

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


## Captura a tela atual do topo ao fim; devolve quantas dobras ela tem.
func _pages(name: String) -> float:
	await _frames(8)
	var s := UIManager.current()
	var sc: ScrollContainer = s.scroll()
	sc.scroll_vertical = 0
	await _frames(4)
	var view := sc.size.y
	var total := sc.get_v_scroll_bar().max_value
	var folds := total / maxf(1.0, view)
	var i := 0
	var y := 0.0
	while true:
		sc.scroll_vertical = int(minf(y, maxf(0.0, total - view)))
		await _shot("%s-%d" % [name, i])
		i += 1
		if y >= total - view - 1.0 or i >= 8:
			break
		y += view * 0.9
	print("[dobras] %s: %.1f" % [name, folds])
	return folds


func _run() -> void:
	var weeks := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[3], pros[7], pros[12]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8}
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	for i in weeks:
		# Aceita as propostas avulsas e deixa os lotes na mesa (viram pendência no Início).
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o) and OfferRead.set_of(o) < 0:
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	Inbox.scan(w)
	UIManager.goto("hub")
	var a := await _pages("00-inicio")
	var b := -1.0
	if UIManager.SCREENS.has("hub_world"):
		UIManager.push("hub_world")
		b = await _pages("01-mundo")
	# Semana de luta: a noite de luta em cima, uma decisão e os números.
	var c := -1.0
	for i in 20:
		if not Career.pending_user_bouts(w).is_empty():
			break
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	if not Career.pending_user_bouts(w).is_empty():
		Inbox.scan(w)
		UIManager.goto("hub")
		c = await _pages("02-inicio-luta")
	# Gancho do fim da sessão (o voltar do Android no Início).
	UIManager.goto("hub")
	await _frames(6)
	UIManager.handle_back()
	await _shot("03-sair")
	UIManager.close_modal()
	print("[dobras] Início %.1f · Mundo %.1f · Início na semana de luta %.1f · pendências %d" % [a, b, c, Inbox.pending(w).size()])
	get_tree().quit()
