extends Node
## Navegação dos menus (3.92): as abas que encostam embaixo da barra de cima, o arrasto lateral
## que troca de seção, a linha de categoria dos Rankings, os filtros em folha, a edição do atleta
## num lugar só, o caixa que leva ao extrato e os avisos fora do título.
## bash tools/ci_run.sh menus-navegacao res://tools/design_shots.gd -- --runner=menus_navegacao_runner
## Com tela (xvfb) também grava as capturas em --out. `--escuro` usa a aparência escura.

var out_dir := "user://shots"
var prefix := ""
var fails := 0


func _ready() -> void:
	_run()


func _frames(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("FALHOU: " + what)


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _frames(6)
	var guard := 0
	while Portraits.pending() > 0 and guard < 600:
		await get_tree().process_frame
		guard += 1
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])


func _tap(text: String, scope: Node = null) -> bool:
	if scope == null:
		scope = UIManager.current() if UIManager._modals.is_empty() else UIManager._modals.back()
	for b: Button in scope.find_children("*", "Button", true, false):
		# Linha de programa, de ajuste e de menu se acham pelo nome impresso, sem o valor ao lado.
		var line := String(b.get(&"title")).to_lower() if b is TapedButton and &"title" in b else ""
		if b.is_visible_in_tree() and not b.disabled and text.to_lower() in [b.text.to_lower(), b.accessibility_name.to_lower(), line]:
			b.pressed.emit()
			await _frames(6)
			await get_tree().create_timer(0.25).timeout
			return true
	_check(false, "botão não encontrado: " + text)
	return false


## Arrasta o dedo de `from` por `by`, em passos, como o toque emulado do celular.
func _drag(from: Vector2, by: Vector2) -> void:
	var vp := get_viewport()
	var at := from
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.position = at
	press.global_position = at
	vp.push_input(press, true)
	for i in 8:
		at += by / 8.0
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = at
		move.global_position = at
		move.relative = by / 8.0
		vp.push_input(move, true)
		await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = at
	up.global_position = at
	vp.push_input(up, true)
	await _frames(8)
	await get_tree().create_timer(0.25).timeout


func _pinned() -> Control:
	var bar := UIManager.current().get_node_or_null(^"PinnedSections") as Control
	return bar if bar != null and bar.visible else null


func _run() -> void:
	AppSettings.appearance = "escuro" if "--escuro" in OS.get_cmdline_user_args() else "claro"
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	await UIManager.screens_ready()
	RealWorld.pending = true
	var w := Career.new_career("Equipe Nova Era", "NOV", "BRA", "São Paulo", Color("#D20A0A"), Color("#101114"), 250000, 8)
	for f: Fighter in w.fighters.values():
		if f.team_id < 0 and not f.retired and f.is_pro():
			f.team_id = w.user_team().id
			if w.user_fighters().size() >= 3:
				break
	GameManager.start_career(w)
	Tutorial.skip(w)
	var mine: Fighter = w.user_fighters()[0]
	await _profile(mine)
	await _rankings()
	await _market()
	await _chrome(w)
	print("Navegação dos menus · %d falhas" % fails)
	GameManager.close_career()
	get_tree().quit(int(fails > 0))


func _profile(f: Fighter) -> void:
	UIManager.goto("fighter", {"id": f.id})
	await _frames(8)
	await _shot("ficha")
	var page := UIManager.current()
	_check(page.has_swipe(), "A ficha tem seções")
	_check(_pinned() == null, "No alto, só as abas do conteúdo")
	var sc := page.scroll()
	sc.scroll_vertical = 900
	await _frames(4)
	_check(_pinned() != null, "As abas encostam embaixo da barra")
	await _shot("ficha_abas_presas")
	if _pinned() != null:
		_check(absf(_pinned().global_position.y - sc.global_position.y) < 2.0, "Coladas no alto da lista")
		await _tap("Contrato", _pinned())
		_check(page.get("_tab") == "contrato", "A aba presa troca a seção")
		_check(sc.scroll_vertical <= int(page._strip_top()) + 4, "Cai no começo da seção nova")
	await _shot("ficha_contrato")
	sc.scroll_vertical = 0
	await _frames(4)
	var mid := sc.global_position + Vector2(sc.size.x * 0.7, 60)
	await _drag(mid, Vector2(-240, 6))
	_check(page.get("_tab") == "biografia", "Arrastar para a esquerda traz a seguinte")
	await _drag(mid - Vector2(240, 0), Vector2(240, -4))
	_check(page.get("_tab") == "contrato", "Arrastar para a direita volta")
	await _drag(mid, Vector2(-40, 0))
	_check(page.get("_tab") == "contrato", "Arrasto curto não troca")
	_check(is_zero_approx(page._margin_node.position.x), "O conteúdo volta ao lugar")
	await _tap("Ficha")
	await _drag(mid, Vector2(8, -260))
	_check(page.get("_tab") == "ficha" and sc.scroll_vertical > 0, "Rolar não troca de seção")
	sc.scroll_vertical = 0
	await _drag(mid - Vector2(240, 0), Vector2(240, 0))
	_check(page.get("_tab") == "ficha", "Antes da primeira não há nada")
	await _tap("Editar")
	_check(UIManager.has_modal(), "Editar abre a folha")
	await _shot("ficha_editar")
	await _tap("Editar atleta")
	_check(UIManager.current().screen_name == "career_editor", "A folha leva ao editor")
	UIManager.back()
	await _frames(6)


func _rankings() -> void:
	UIManager.goto("rankings", {"div": "M70"})
	await _frames(8)
	await _shot("rankings")
	var page := UIManager.current()
	if page.content_width() >= 990 and not UILayout.is_short():
		_check(not page.has_swipe(), "Na tela larga os filtros ficam à vista")
		return
	await _tap("Escolher categoria")
	await _shot("rankings_folha")
	await _tap("Feminino")
	_check(page.get("_sex") == "f" and UIManager.has_modal(), "O sexo troca com a folha aberta")
	await _tap("Masculino")
	await _tap(Matchmaker.division_short("M77"))
	_check(page.get("_div") == "M77" and not UIManager.has_modal(), "A categoria fecha a folha")
	await _tap("Categoria anterior")
	_check(page.get("_div") == "M70", "A seta volta uma categoria")
	var sc := page.scroll()
	await _drag(sc.global_position + sc.size * 0.6, Vector2(-230, 0))
	_check(page.get("_div") == "M77", "Arrastar troca de categoria")
	await _tap("Radar")
	_check(page.get("_radar"), "Radar")
	await _tap("Lista")
	_check(not page.get("_radar"), "Lista")
	await _tap("Critérios")
	await _tap("Fechar")
	await _tap("Escolher categoria")
	await _tap("BMF")
	_check(page.get("_div") == "bmf" and not page.can_swipe(1), "BMF fecha a fila")
	await _shot("rankings_bmf")


func _market() -> void:
	UIManager.goto("market")
	await _frames(8)
	await _shot("mercado")
	var page := UIManager.current()
	await _tap("Categoria: Categorias")
	await _shot("mercado_folha")
	await _tap(Matchmaker.division_short("M61"))
	_check(page.get("_div") == "M61", "Filtro de categoria")
	await _shot("mercado_filtrado")
	await _tap("Staff")
	_check(page.get("_tab") == "staff", "Staff")


func _chrome(w: GameWorld) -> void:
	var bar: TopBar = UIManager.main.top_bar
	for name: String in ["hub", "gym", "season", "legacy", "history", "inbox"]:
		UIManager.goto(name)
		await _frames(8)
		if bar.visible:
			_check(not bar.title_lbl.text.is_empty(), "Título em " + name)
			if bar.subtitle_lbl.visible and bar.subtitle_lbl.size.x > 20.0:
				var font := bar.subtitle_lbl.get_theme_font(&"font")
				var need := font.get_string_size(bar.subtitle_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bar.subtitle_lbl.get_theme_font_size(&"font_size")).x
				_check(need <= bar.subtitle_lbl.size.x + 1.0, "Apoio inteiro em %s: %s" % [name, bar.subtitle_lbl.text])
		await _shot("tela_" + name)
	UIManager.goto("hub")
	await _frames(8)
	UIManager.toast("Contrato renovado por 4 lutas.", UIColors.GREEN)
	await _frames(12)
	var host: VBoxContainer = UIManager.main.toast_host
	if host.get_child_count() > 0 and bar.visible:
		var note := host.get_child(0) as Control
		var foot := UIManager.current().scroll()
		_check(note.global_position.y > bar.get_global_rect().end.y, "O aviso não cobre o título")
		_check(note.get_global_rect().end.y <= foot.get_global_rect().end.y, "O aviso não cobre o rodapé")
	await _shot("aviso")
	if bar.visible:
		(bar.find_child("MoneyTap", true, false) as Button).pressed.emit()
		await _frames(8)
		_check(UIManager.current().get("_tab") == "fin", "O caixa abre as contas")
		await _shot("caixa")
	_check(w.week >= 0, "Carreira aberta")
