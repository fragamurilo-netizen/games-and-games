extends Node
## Capturas do ritmo e das decisões: a noite da luta com a leitura do adversário, o "por que ganhou
## ou perdeu" no resultado, a folha de resumo do Adiantar, a caixa de entrada e os caminhos de luta
## (um lote de propostas lado a lado).
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=ritmo_shots_runner --out=DIR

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


func _advance(w: GameWorld, n: int) -> void:
	for i in n:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	Inbox.scan(w)


func _run() -> void:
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
	_advance(w, 3)
	# A noite da luta com a leitura do adversário (a primeira luta marcada da equipe).
	for b: Bout in w.bouts.values():
		if b.status == "marcada" and (w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))):
			UIManager.push("fight_plan", {"bout": b.id})
			await _shot("00-noite-leitura")
			UIManager.back()
			await _frames(4)
			break
	UIManager.push("inbox")
	await _shot("01-caixa-avisos")
	UIManager.back()
	await _frames(4)
	var snap := PeriodSheet.take(w)
	var start := w.week
	_advance(w, 8)
	UIManager.goto("hub")
	await _frames(8)
	PeriodSheet.open(w, snap, w.week - start)
	await _shot("02-resumo-adiantar")
	UIManager.close_modal()
	await _frames(4)
	var shown := 0
	for b: Bout in w.bouts.values():
		if b.status == "feita" and b.week >= start and not FightReading.lines_of(b).is_empty() and shown < 2:
			UIManager.push("fight", {"bout": b.id})
			await _frames(10)
			await _scroll_to_why()
			await _shot("0%d-por-que-%s" % [3 + shown, "ganhou" if FightReading.title(b, b.a if w.is_user_fighter(w.fighter(b.a)) else b.b) == "Por que ganhou" else "perdeu"])
			UIManager.back()
			await _frames(4)
			shown += 1
	# Caminhos de luta: espera um lote de propostas (sem aceitar) e mostra a caixa, a comparação e
	# uma proposta com o que está em jogo.
	var sid := -1
	for i in 16:
		for o: Dictionary in w.offers:
			if OfferRead.siblings(w, o).size() >= 2:
				sid = OfferRead.set_of(o)
		if sid >= 0:
			break
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o) and OfferRead.set_of(o) < 0:
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	if sid >= 0:
		Inbox.scan(w)
		UIManager.goto("hub")
		await _frames(8)
		UIManager.push("inbox")
		await _shot("05-caixa-caminhos")
		UIManager.back()
		await _frames(4)
		UIManager.push("offer_set", {"set": sid})
		await _shot("06-caminhos")
		var s := UIManager.current()
		s.scroll().scroll_vertical = 700
		await _shot("07-caminhos-fim")
		UIManager.push("offer", {"id": int((OfferRead.of_set(w, sid)[0] as Dictionary)["id"])})
		await _shot("08-proposta-em-jogo")
	else:
		print("[tela] nenhum lote de propostas em 16 semanas")
	get_tree().quit()


func _scroll_to_why() -> void:
	await _frames(3)
	var s := UIManager.current()
	for l: Node in s.find_children("*", "Label", true, false):
		var lt := (l as Label).text
		if lt.begins_with("Por que") or lt == "Como foi a luta":
			s.scroll().scroll_vertical = int((l as Label).global_position.y - s.scroll().global_position.y + s.scroll().scroll_vertical) - 420
			return
