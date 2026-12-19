extends Node
## Capturas do Livro de recordes (Legado › Recordes) e do Editor do Mundo Real numa carreira de
## presidente do UFC no Mundo real. Roda pelo design_shots.gd com --runner=recordes_shots_runner.
## --semanas=N vira N semanas antes das capturas da carreira (padrão 0).
## xvfb-run -a -s "-screen 0 1400x1900x24" godot --path . --resolution 390x844 \
##   --script res://tools/design_shots.gd -- --runner=recordes_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	var guard := 0
	while Portraits.pending() > 0 and guard < 1200:
		await get_tree().process_frame
		guard += 1
	var host: Node = UIManager.main.toast_host if UIManager.main != null else null
	guard = 0
	while host != null and host.get_child_count() > 0 and guard < 600:
		await get_tree().process_frame
		guard += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll(px: int) -> void:
	var s: BaseScreen = UIManager.current()
	if s != null and s.scroll() != null:
		s.scroll().scroll_vertical = px


func _has_base() -> bool:
	return ResourceLoader.exists("res://scripts/systems/world_editor_base.gd")


func _run() -> void:
	var weeks := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
	AppSettings.appearance = "claro"
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(30)
	# Editor sem carreira (menu principal › Mundo Real).
	UIManager.push("world_editor")
	await _shot("01_editor_inicio")
	_scroll(900)
	await _shot("01b_editor_inicio_meio")
	if _has_base():
		WorldEditorBase.build_now()
	UIManager.replace("world_editor", {"org": "ufc"})
	await _shot("02_editor_ufc")
	_scroll(700)
	await _shot("02b_editor_ufc_tabela")
	UIManager.replace("world_editor", {"org": "ksw"})
	await _shot("02c_editor_ksw")
	var miller := ""
	for row: Dictionary in preload("res://scripts/systems/world_editor_index.gd").all().values():
		if String(row.name) == "Jim Miller":
			miller = String(row.id)
	if miller != "":
		for tab: String in ["resumo", "atributos", "lutas", "editar"]:
			UIManager.replace("world_editor", {"person": miller, "tab": tab})
			await _shot("03_editor_ficha_miller_" + tab)
	UIManager.replace("world_editor", {"person": "legacy-history:ngannou"})
	await _shot("04_editor_ficha_ngannou")
	if _has_base() and miller != "":
		var base: GameWorld = WorldEditorBase.world()
		var f = preload("res://scripts/systems/world_editor_index.gd").career_fighter(base, preload("res://scripts/systems/world_editor_index.gd").all()[miller])
		if f != null:
			UIManager.replace("career_editor", {"fighter": f.id, "base": base, "row": miller, "tab": "hub"})
			await _shot("06_editor_base_menu")
			UIManager.replace("career_editor", {"fighter": f.id, "base": base, "row": miller, "tab": "atributos"})
			await _shot("06b_editor_base_atributos")
	if UIManager.SCREENS.has("records"):
		UIManager.replace("records")
		await _shot("05_livro_sem_carreira")
	# Carreira de presidente do UFC no Mundo real.
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	GameManager.start_career(w)
	for i in weeks:
		GameManager.advance_week()
	UIManager.goto("hub")
	await _frames(10)
	UIManager.push("legacy", {"tab": "recordes"})
	await _shot("10_recordes")
	_scroll(900)
	await _shot("10b_recordes_meio")
	_scroll(1800)
	await _shot("10c_recordes_fim")
	var heavy: Array = w.rankings.get("M70", [])
	if heavy.size() > 1:
		UIManager.push("fighter", {"id": int(heavy[1])})
		await _shot("11_ficha_carreira")
	UIManager.push("career_editor")
	await _shot("12_editor_carreira")
	_scroll(500)
	await _shot("12b_editor_carreira_tabela")
	await _frames(10)
	get_tree().quit()
