extends Node
## Capturas da 1.25: placar do UFC, cinturão, mercado com conterrâneos, calção personalizado,
## torneios e menus. xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844
## --script res://tools/design_shots.gd -- --runner=v125_shots_runner --out=DIR [--only=calcao]

var out_dir := "user://shots"
var prefix := ""
var only := ""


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


func _want(k: String) -> bool:
	return only == "" or only.split(",").has(k)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1)
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(6)
	if _want("mercado"):
		UIManager.switch_area("market")
		await _shot("10-mercado")
	if _want("calcao"):
		var t := w.user_team()
		var am: Fighter = null
		for f: Fighter in w.fighters.values():
			if f.team_id < 0 and not f.is_pro() and f.sex == "m" and f.nation == "BRA":
				am = f
				break
		am.team_id = t.id
		UIManager.push("wardrobe", {"id": am.id, "tab": "calcao"})
		await _shot("11-calcao-equipe")
		am.look["sh_d"] = 3
		am.look["sh_c"] = 0
		am.look["sh_t"] = 9
		am.look["kit_cut"] = 1
		UIManager.current().refresh()
		await _shot("12-calcao-preto-dourado")
		am.look["sh_d"] = 4
		UIManager.current().refresh()
		await _shot("13-calcao-bandeira")
		UIManager.back()
		await _frames(4)
	if _want("tour") or _want("perfil"):
		# Dois contratados para as telas da equipe e do perfil terem o que mostrar.
		var t2 := w.user_team()
		var hired := 0
		for f: Fighter in w.fighters.values():
			if f.team_id < 0 and f.is_pro() and f.sex == "m" and hired < 2 and f.level() > 50.0:
				f.team_id = t2.id
				f.contract = {"cut": 0.2, "fights": 4}
				hired += 1
		for i in 6:
			Career.advance_week(w, true)
		await _frames(4)
	if _want("tour"):
		for a in ["hub", "team", "market", "gym"]:
			UIManager.switch_area(a)
			await _shot("20-%s" % a)
			UIManager.current().scroll().scroll_vertical = 700
			await _shot("21-%s-rolado" % a)
	if _want("perfil"):
		var mine: Array = w.user_fighters()
		if not mine.is_empty():
			UIManager.push("fighter", {"id": (mine[0] as Fighter).id})
			await _shot("30-perfil")
			for k in [1, 2, 3]:
				UIManager.current().scroll().scroll_vertical = 700 * k
				await _shot("3%d-perfil-rolado" % k)
			UIManager.back()
			await _frames(4)
	if _want("campeao"):
		var champ := w.fighter(int(w.champions.get("M77", -1)))
		if champ != null:
			UIManager.push("fighter", {"id": champ.id})
			await _shot("50-ficha-campeao")
			UIManager.back()
			await _frames(4)
		AppSettings.roster_view = "cards"
		UIManager.push("rankings", {"div": "M84"})
		await _shot("51-ranking-cards")
		UIManager.back()
		await _frames(4)
	if _want("circuito"):
		var cev: FightEvent = null
		for ev: FightEvent in w.events.values():
			if ev.tier == 1 and not ev.done and Card.bouts(w, ev).size() >= 4 and Promotions.org_key(w, ev) == "CONMEBOL":
				cev = ev
				break
		if cev != null:
			UIManager.push("event", {"id": cev.id})
			await _shot("40-circuito-cartaz")
			UIManager.back()
			await _frames(4)
	get_tree().quit()
