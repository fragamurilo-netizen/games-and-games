extends Node
## Capturas da navegação da 1.72: o Menu do cabeçalho (seções, busca, vistos por último) e as
## páginas de leitura com a barra de baixo. Também confere, sem imagem, que a busca acha atletas.
## xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 \
##   --script res://tools/design_shots.gd -- --runner=nav_shots_runner --out=DIR --in=SAVE.json [--tablet]

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(name: String) -> void:
	await _frames(6)
	var guard := 0
	while Portraits.pending() > 0 and guard < 1200:
		await get_tree().process_frame
		guard += 1
	var host: Node = UIManager.main.toast_host if UIManager.main != null else null
	guard = 0
	while host != null and host.get_child_count() > 0 and guard < 600:
		await get_tree().process_frame
		guard += 1
	await get_tree().create_timer(0.8).timeout
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _type(text: String) -> void:
	var s := UIManager.current()
	var le: LineEdit = s.find_children("*", "LineEdit", true, false)[0]
	le.text = text
	le.text_changed.emit(text)
	await _frames(3)


func _run() -> void:
	var in_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			in_path = a.substr(5)
		if a == "--tablet":
			UILayout.force_tablet = true
		if a.begins_with("--prefix="):
			prefix = a.substr(9)
	var raw := FileAccess.get_file_as_string(in_path)
	if raw.find("\n") > 0 and raw.find("\n") < 400:
		raw = raw.substr(raw.find("\n") + 1)
	var w := GameWorld.from_dict(JSON.parse_string(raw))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	GameManager.world = w
	GameManager.world_changed.emit()
	UIManager.goto("hub")
	await _snap("n01_inicio_com_menu")
	# Abre dois atletas para encher "Vistos por último".
	var some: Array = w.user_fighters()
	for f: Fighter in w.fighters.values():
		if some.size() >= 3:
			break
		if not f.retired and w.rank_of(f) == 0:
			some.append(f)
	for f: Fighter in some:
		UIManager.push("fighter", {"id": f.id})
		await _frames(4)
	UIManager.goto("hub")
	UIManager.push("secoes")
	await _snap("n02_menu")
	UIManager.current().scroll().scroll_vertical = 900
	await _snap("n03_menu_baixo")
	UIManager.current().scroll().scroll_vertical = 0
	# Busca: um sobrenome de alguém do mundo, sem acento e pela metade.
	var target: Fighter = some[0] if not some.is_empty() else w.fighters.values()[0]
	var part := String(target.last).substr(0, 4)
	await _type(part.to_lower())
	await _snap("n04_busca_sobrenome")
	await _type("brasil")
	await _snap("n05_busca_pais")
	await _type("zzqx")
	await _snap("n06_busca_vazia")
	for s: String in ["combate", "results", "season"]:
		UIManager.goto("hub")
		UIManager.push(s)
		await _snap("n07_" + s)
	print("fim")
	get_tree().quit()
