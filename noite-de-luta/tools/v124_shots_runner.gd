extends Node
## Capturas da 1.24: identidade do UFC (cartaz do evento, card no estilo oficial, logo), cards de
## lutadores, campeão com cinturão e a última luta na ficha.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=v124_shots_runner --out=DIR [--weeks=N]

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
	while Portraits.pending() > 0 and _pw < 1500:
		await get_tree().process_frame
		_pw += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _run() -> void:
	var weeks := 10
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.get_slice("=", 1))
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	GameManager.start_career(w)
	await _frames(6)
	for i in weeks:
		Career.advance_week(w, true)
	await _frames(6)
	# Próxima noite do UFC com card e uma noite que já aconteceu.
	var nxt: FightEvent = null
	var done: FightEvent = null
	var evs: Array = w.events.values()
	evs.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	for ev: FightEvent in evs:
		if ev.tier != 2 or Card.bouts(w, ev).size() < 4:
			continue
		if ev.done and (done == null or ev.week > done.week):
			done = ev
		if not ev.done and ev.week >= w.week and (nxt == null or (ev.ppv and not nxt.ppv and ev.week < nxt.week + 5)):
			if nxt == null or ev.ppv:
				nxt = ev
	if nxt != null:
		UIManager.push("event", {"id": nxt.id})
		await _shot("01-evento-cartaz")
		UIManager.current().scroll().scroll_vertical = 560
		await _shot("02-evento-card-principal")
		UIManager.back()
		await _frames(4)
	if done != null:
		UIManager.push("event", {"id": done.id})
		UIManager.current().scroll().scroll_vertical = 520
		await _shot("03-evento-resultados")
		UIManager.back()
		await _frames(4)
	AppSettings.roster_view = "cards"
	UIManager.push("rankings", {"div": "M70"})
	await _shot("04-ranking-cards")
	UIManager.current().scroll().scroll_vertical = 900
	await _shot("05-ranking-cards-rolado")
	UIManager.back()
	await _frames(4)
	AppSettings.roster_view = "lista"
	UIManager.push("rankings", {"div": "M70"})
	await _shot("06-ranking-lista-campeao")
	UIManager.back()
	await _frames(4)
	var champ := w.fighter(int(w.champions.get("M77", -1)))
	if champ != null:
		UIManager.push("fighter", {"id": champ.id})
		await _shot("07-ficha-campeao")
		UIManager.back()
		await _frames(4)
	# Um lutador que já lutou no jogo: a "Última luta".
	for ev2: FightEvent in evs:
		if ev2.done and ev2.tier == 2:
			var bs := Card.bouts(w, ev2)
			if bs.is_empty():
				continue
			var b: Bout = bs[0]
			var wid := int(b.result.get("winner_id", b.a))
			UIManager.push("fighter", {"id": wid, "tab": "carreira"})
			await _frames(4)
			var s := UIManager.current()
			for l: Node in s.find_children("*", "Label", true, false):
				if (l as Label).text == "ÚLTIMA LUTA" and (l as Label).is_visible_in_tree():
					s.scroll().scroll_vertical = int((l as Label).global_position.y - s.scroll().global_position.y + s.scroll().scroll_vertical) - 80
					break
			await _shot("08-ficha-ultima-luta")
			UIManager.back()
			break
	get_tree().quit()
