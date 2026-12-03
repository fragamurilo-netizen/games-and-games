extends Node

## O assistente (Assistant): os candidatos com os cinco atributos, a tela dele com as áreas
## delegadas e o diário, e o cartão no Início depois de umas semanas com tudo nas mãos dele. Para
## conferir a frente 3 da 2.0. Roda pelo design_shots.gd com --runner=assistant_shots_runner.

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
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[2], pros[5], pros[9]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	GameManager.start_career(w)
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	w.pops.clear()
	# Sem assistente: a tela mostra os candidatos.
	UIManager.goto("hub")
	UIManager.push("assistant")
	await _frames(10)
	await _shot("50_assistente_candidatos")
	# Contrata o do meio, delega quase tudo e deixa as semanas andarem com ele.
	var cands: Array = w.staff_market.filter(func(c: Dictionary) -> bool: return String(c["role"]) == "assistente")
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["quality"]) < float(b["quality"]))
	StaffMarket.hire(w, cands[1])
	for a: Array in Assistant.AREAS:
		if String(a[0]) != "academia":
			Assistant.set_area(w, String(a[0]), true)
	for i in 14:
		Career.advance_week(w)
	w.pops.clear()
	GameManager.save_now()
	UIManager.goto("hub")
	UIManager.current().refresh()
	await _frames(10)
	var hub: BaseScreen = UIManager.current()
	var y_card := _find(hub, "assistente")
	hub.scroll().scroll_vertical = maxi(0, y_card - 200)
	await _shot("51_inicio_assistente")
	UIManager.push("assistant")
	await _frames(10)
	await _shot("52_assistente")
	var sc: BaseScreen = UIManager.current()
	sc.scroll().scroll_vertical = maxi(0, _find(sc, "diário") - 120)
	await _shot("53_assistente_diario")
	for e: Dictionary in Assistant.recent(w, 40):
		print("[diário] sem %d %s %+d %s" % [int(e["wk"]), String(e.get("a", "")), int(e.get("k", 0)), String(e["t"])])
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
