extends Node

## Telas da 1.56.0 depois de quase um ano de mundo: as abas Redes e Outras ligas do Combate, as
## listas de dinheiro e seguidores, a ficha de quem tem contrato numa liga rival e a de um astro
## (cartão de redes e dinheiro). Roda pelo design_shots.gd com --runner=v156_shots_runner.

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


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 400000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional" and f.bout_id < 0)
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[3], pros[7], pros[12]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8}
	GameManager.start_career(w)
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	for i in 42:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		w.decisions.clear()
		Career.advance_week(w, true)
		if i % 8 == 0:
			await get_tree().process_frame
	w.pops.clear()
	w.decisions.clear()
	GameManager.save_now()
	UIManager.goto("hub")
	UIManager.current().refresh()
	await _frames(10)
	var n := 1
	for tab: String in ["redes", "ligas", "listas"]:
		UIManager.push("combate", {"tab": tab})
		await _frames(10)
		await _shot("%02d_combate_%s" % [n, tab])
		n += 1
		var sc: BaseScreen = UIManager.current()
		for k in 2:
			sc.scroll().scroll_vertical += 700
			await _shot("%02d_combate_%s_%d" % [n, tab, k + 2])
			n += 1
		UIManager.back()
		await _frames(4)
	# Ficha de quem tem contrato numa liga rival e a de um astro do UFC.
	var lf: Fighter = null
	var star: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		if Leagues.signed(f) and (lf == null or f.level() > lf.level()):
			lf = f
		if Promotions.on_roster(w, f) and (star == null or Social.followers(f) > Social.followers(star)):
			star = f
	for pair: Array in [["liga", lf], ["astro", star]]:
		var f: Fighter = pair[1]
		if f == null:
			continue
		UIManager.push("fighter", {"id": f.id})
		await _frames(10)
		var fs: BaseScreen = UIManager.current()
		var at := maxi(_find(fs, "redes e dinheiro"), _find(fs, "contrato"))
		fs.scroll().scroll_vertical = maxi(0, at - 200)
		await _shot("%02d_ficha_%s" % [n, String(pair[0])])
		n += 1
		UIManager.back()
		await _frames(4)
	GameManager.delete_save()
	get_tree().quit()


## Altura de um rótulo (pelo começo do texto) dentro da rolagem da tela.
func _find(s: BaseScreen, start: String) -> int:
	var sc := s.scroll()
	for n in sc.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.to_lower().begins_with(start) and l.is_visible_in_tree():
			return int(l.global_position.y - sc.global_position.y + sc.scroll_vertical)
	return 0
