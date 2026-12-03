extends Node

## Academia que cresce (estrutura de 0 a 15, com obra), mercado só de conterrâneos, proposta com
## mensalidade e a terra pesando, ranking e ficha de um daguestanês, para conferir a 1.8.0.
## Roda pelo design_shots.gd com --runner=gym_shots_runner.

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


func _gym(w: GameWorld, fac: Dictionary, works: Dictionary, name: String) -> void:
	var t := w.user_team()
	t.facilities = fac
	t.works = works
	UIManager.switch_area("hub")
	UIManager.switch_area("gym")
	UIManager.current().refresh()
	await _shot(name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	StaffMarket.hire(w, w.staff_market[0])
	GameManager.start_career(w)
	await _gym(w, {}, {}, "20_academia_0")
	await _gym(w, {"tatame": 1, "ringue": 1}, {"key": "fisico", "left": 3, "to": 1}, "21_academia_obra")
	await _gym(w, {"tatame": 2, "ringue": 2, "fisico": 2, "recup": 1, "aloja": 1}, {}, "22_academia_media")
	await _gym(w, {"tatame": 3, "ringue": 3, "fisico": 3, "recup": 3, "aloja": 3}, {}, "23_academia_max")
	UIManager.current().scroll().scroll_vertical = 700
	await _shot("23b_academia_max_partes")
	w.user_team().facilities = {}
	UIManager.switch_area("market")
	var ms: BaseScreen = UIManager.current()
	ms.set("_from", "terra")
	ms.refresh()
	await _shot("24_mercado_terra")
	var y := w.year()
	var m := w.month()
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired)
	var home_am: Fighter = null
	var foreign_pro: Fighter = null
	for f: Fighter in free:
		if home_am == null and f.nation == "BRA" and f.stage(y, m) == "amador":
			home_am = f
		if foreign_pro == null and f.nation != "BRA" and f.stage(y, m) == "profissional":
			foreign_pro = f
	if home_am != null:
		ContractSheet.open(w, home_am, func(): pass)
		await _shot("25_contrato_terra")
		UIManager.close_modal()
	if foreign_pro != null:
		ContractSheet.open(w, foreign_pro, func(): pass)
		await _shot("26_contrato_fora")
		UIManager.close_modal()
	UIManager.switch_area("rankings")
	await _shot("27_ranking")
	var dag: Fighter = null
	for f: Fighter in w.fighters.values():
		if not f.retired and f.team_id >= 0 and String(f.look.get("cu", "")).begins_with("dag") and f.level() >= 70 and f.base in ["wrestling", "combat_sambo", "sambo"]:
			dag = f
			break
	if dag != null:
		UIManager.push("fighter", {"id": dag.id})
		await _shot("28_ficha_daguestao")
	get_tree().quit()
