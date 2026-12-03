extends Node

## Site Combate: o cartão no Início, a capa, a leitura de uma matéria e cada aba (notícias,
## matérias, peso por peso, listas, promessas, aposentados, bastidores), depois de quase um ano de
## mundo andando. Roda pelo design_shots.gd com --runner=combate_shots_runner.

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
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[3], pros[7], pros[12]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8}
	GameManager.start_career(w)
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	# Uns dez meses de mundo: resultados, aposentadorias, promessas e bastidores para mostrar.
	for i in 42:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
		if i % 8 == 0:
			await get_tree().process_frame
	w.pops.clear()
	GameManager.save_now()
	UIManager.goto("hub")
	UIManager.current().refresh()
	await _frames(10)
	var hub: BaseScreen = UIManager.current()
	hub.scroll().scroll_vertical = maxi(0, _find(hub, "combate") - 160)
	await _shot("60_inicio_combate")
	UIManager.push("combate")
	await _frames(10)
	await _shot("61_combate_capa")
	var sc: BaseScreen = UIManager.current()
	sc.scroll().scroll_vertical = maxi(0, _find(sc, "últimas notícias") - 40)
	await _shot("62_combate_capa_baixo")
	var arts: Array = Combate.latest(w).get("a", [])
	for a: Dictionary in Combate.articles(w):
		if String(a["k"]) in ["resultado", "previa"]:
			arts = [a] + arts
			break
	if not arts.is_empty():
		UIManager.push("combate", {"art": arts[0]})
		await _frames(10)
		await _shot("63_combate_materia")
		UIManager.current().scroll().scroll_vertical = 700
		await _shot("64_combate_materia_fim")
		UIManager.back()
		await _frames(6)
	var n := 65
	for tab: String in ["noticias", "materias", "p4p", "listas", "promessas", "aposentados", "bastidores"]:
		UIManager.back()
		await _frames(4)
		UIManager.push("combate", {"tab": tab})
		await _frames(10)
		await _shot("%d_combate_%s" % [n, tab])
		n += 1
	for e: Dictionary in Combate.editions(w).slice(-2):
		for a: Dictionary in e.get("a", []):
			print("[matéria] %s: %s" % [Combate.kind_name(String(a["k"])), String(a["t"])])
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
