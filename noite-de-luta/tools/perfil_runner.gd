extends Node
## Capturas do perfil do atleta, aba por aba e rolando até o fim (Mundo real): um astro do UFC e
## um atleta da própria equipe. Serve para comparar o antes e o depois do perfil.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844
##   --script res://tools/design_shots.gd -- --runner=perfil_runner --out=DIR [--nomes="Alex Pereira,Islam Makhachev"]
##   [--abas=biografia,linha] [--paginas=2] [--save=carreira.json] [--equipe=0] [--escuro]

var out_dir := "user://shots"
var prefix := ""
## Quantas telas descer em cada aba (--paginas=1 só o topo).
var _max_pages := 8


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var waited := 0
	while Portraits.pending() > 0 and waited < 1500:
		await get_tree().process_frame
		waited += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


## A página inteira: uma captura por tela, descendo até o fim.
func _pages(name: String) -> void:
	var s: BaseScreen = UIManager.current()
	var sc := s.scroll()
	sc.scroll_vertical = 0
	await _frames(3)
	var i := 0
	while i < _max_pages:
		await _shot("%s-%d" % [name, i])
		var before := sc.scroll_vertical
		sc.scroll_vertical = before + int(sc.size.y * 0.85)
		await _frames(3)
		if sc.scroll_vertical == before:
			break
		i += 1


func _run() -> void:
	var nomes := ["Alex Pereira"]
	var abas := ["ficha", "biografia", "linha", "carreira", "tecnicas", "treino", "contrato"]
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--nomes="):
			nomes = Array(a.trim_prefix("--nomes=").split(","))
		elif a.begins_with("--abas="):
			abas = Array(a.trim_prefix("--abas=").split(","))
		elif a.begins_with("--paginas="):
			_max_pages = int(a.trim_prefix("--paginas="))
	var saved := ""
	var with_team := true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			saved = a.trim_prefix("--save=")
		elif a == "--equipe=0":
			with_team = false
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w: GameWorld
	if saved != "":
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(saved)))
		GameManager.start_career(w)
	else:
		RealWorld.pending = true
		w = Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
		GameManager.start_career(w)
		for i in 2:
			Career.advance_week(w, true)
	await _frames(4)
	var alvos: Array = []
	for nome: String in nomes:
		for x: Fighter in w.fighters.values():
			if x.display_name() == nome or (x.first + " " + x.last) == nome:
				alvos.append([nome.to_lower().replace(" ", "_"), x])
				break
	var team := w.user_team()
	if team != null and with_team:
		for x: Fighter in w.fighters.values():
			if x.team_id == team.id:
				alvos.append(["equipe_" + x.last.to_lower().replace(" ", "_"), x])
				break
	for it: Array in alvos:
		var f: Fighter = it[1]
		for tab: String in abas:
			UIManager.push("fighter", {"id": f.id, "tab": tab})
			await _frames(4)
			await _pages("%s-%s" % [it[0], tab])
			UIManager.back()
			await _frames(2)
	get_tree().quit()
