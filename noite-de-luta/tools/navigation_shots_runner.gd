extends Node
## design_shots.gd -- --runner=navigation_shots_runner --out=DIR
## Confere paginação, volta do perfil, troca de visual e busca com uma carreira fictícia em memória.

const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")
var out_dir := "user://shots"
var prefix := ""
var failed := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("FALHA ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(file: String) -> void:
	await _frames(5)
	var screen := UIManager.current()
	var sc := screen.scroll()
	var over := sc.get_h_scroll_bar().max_value - sc.size.x
	print(file, " largura extra ", over, " rolagem ", sc.scroll_vertical)
	_check(over <= 1.0, "largura de " + file)
	if DisplayServer.get_name() == "headless":
		return
	while Portraits.pending() > 0 or PortraitView.async_pending > 0:
		await get_tree().process_frame
	await get_tree().create_timer(0.68).timeout
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(prefix + file + ".png")
	_check(get_viewport().get_texture().get_image().save_png(path) == OK, "gravar " + path)


func _bottom(sc: ScrollContainer, page: ProgressiveRoster, target: int) -> void:
	for i in 100:
		sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
		await get_tree().process_frame
		if page.loaded >= target:
			break
	_check(page.loaded == target, "paginação %d de %d" % [page.loaded, target])


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(8)
	await UIManager.screens_ready()
	AppSettings.intro = false
	await _shot("menu")
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.world = w
	GameManager.world_changed.emit()
	AppSettings.roster_view = "lista"
	UIManager.goto("rankings", {"div":"M70"})
	var ranking := UIManager.current()
	var sc := ranking.scroll()
	var page := ranking.content().get_child(-1) as ProgressiveRoster
	_check(page.loaded <= 6, "primeiro lote")
	await _shot("ranking")
	await _bottom(sc, page, 50)
	_check(page._more.visible, "botão de próxima página")
	page._more.pressed.emit()
	await _frames(4)
	_check(page.loaded > 50, "segunda página")
	var pos := sc.scroll_vertical
	UIManager.push("fighter", {"id":w.rankings["M70"][47]})
	await _frames(4)
	UIManager.back()
	await _frames(5)
	_check(absi(sc.scroll_vertical - pos) < 5, "voltar mantém a posição")
	AppSettings.roster_view = "cards"
	ranking.call("_switch_view")
	await _frames(6)
	page = ranking.content().get_child(-1) as ProgressiveRoster
	_check(page._list is GridContainer, "grade")
	sc.scroll_vertical = 720
	await _shot("cards")
	if "--completo" in OS.get_cmdline_user_args():
		# A troca de visual preserva as duas páginas já liberadas.
		var total := int(w.rankings["M70"].size())
		await _bottom(sc, page, mini(100, total))
		if total > 100:
			_check(page._more.visible, "terceira página da grade")
			page._more.pressed.emit()
			await _bottom(sc, page, mini(150, total))
			_check(page._more == null, "fim da grade")
	UIManager.push("secoes")
	var sections := UIManager.current()
	var field: LineEdit = sections.get("_field")
	for q: String in ["b", "br", "bra"]:
		field.text = q
		field.text_changed.emit(q)
	field.text_submitted.emit(field.text)
	await _shot("busca")
	var results: VBoxContainer = sections.get("_results")
	_check(results.get_child(-1) is ProgressiveRoster, "resultados")
	field.text_changed.emit("")
	_check(results.get_child_count() == 0, "limpar busca")
	UIManager.goto("menu")
	await get_tree().create_timer(1.0).timeout
	print("Navegação · falhas ", failed)
	get_tree().quit(0 if failed == 0 else 1)
