extends Node
## XDG_DATA_HOME=$(mktemp -d) godot --resolution 390x844 --script res://tools/design_shots.gd -- --runner=ranking_event_layout_runner --out=DIR
## Para a versão de PC, use --resolution 1280x720 e acrescente --pc depois de --.
var out_dir := "user://ranking-eventos"
var prefix := ""
var fails := 0


func _check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		fails += 1


func _frames(n := 7) -> void:
	for i in n:
		await get_tree().process_frame


func _capture(label: String) -> void:
	await _frames()
	var current := UIManager.current()
	var sc := current.scroll()
	var margin := sc.get_child(0) as Control
	var minimum := margin.get_combined_minimum_size().x
	print(label, " | tela ", sc.size, " | conteúdo ", current.content().size, " | mínimo ", minimum)
	_check(minimum <= sc.size.x + 3, "Conteúdo cortado em " + label)
	if DisplayServer.get_name() == "headless":
		return
	for i in 240:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	await _frames(3)
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(prefix + label + ".png")
	_check(get_viewport().get_texture().get_image().save_png(path) == OK, path)


func _tap(text: String) -> void:
	var scope: Node = UIManager.current() if UIManager._modals.is_empty() else UIManager._modals.back()
	for b: Button in scope.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and (b.text.to_lower() == text.to_lower() or b.accessibility_name == text or (b is ProgrammeLine and (b as ProgrammeLine).title == text)):
			_check(b.size.y >= 44, "Toque muito baixo em " + text)
			b.pressed.emit()
			await _frames(4)
			return
	_check(false, "Ação ausente " + text)


## 3.92: no celular a categoria e o sexo ficam na folha aberta pelo nome da categoria.
func _pick(text: String) -> void:
	var picker := UIManager.current().find_child("DivisionPicker", true, false) as Button
	if picker != null:
		picker.pressed.emit()
		await _frames(4)
	await _tap(text)
	UIManager.close_all_modals()
	await _frames(4)


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	AppSettings.real_ufc = true
	AppSettings.roster_view = "lista"
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	var state := w.rng.state
	if "--agenda" not in OS.get_cmdline_user_args():
		await _ranks_and_events()
	UIManager.push("circuito", {"tab":"agenda"})
	await _capture("agenda")
	# Um card presidencial tem várias lutas da organização. A agenda deve
	# exibir a principal, e não a primeira preliminar vinculada à equipe.
	var event: FightEvent = Org.upcoming_events(w).front()
	var duel := RealOrgs.main_line(w, event).to_upper()
	var found := false
	for label: Label in UIManager.current().find_children("*", "Label", true, false):
		if label.text == duel:
			found = true
			break
	_check(not duel.is_empty() and found, "Agenda diverge da luta principal " + duel)
	await _tap("Regional")
	await _capture("regionais")
	UIManager.goto("menu")
	await _frames()
	_check(w.rng.state == state, "Navegação consumiu sorteio")
	UIManager.close_all_modals()
	GameManager.world = null
	RealWorld.sync(null)
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Layout dos rankings e eventos · %d falhas" % fails)
	get_tree().quit(int(fails > 0))


func _ranks_and_events() -> void:
	UIManager.goto("rankings", {"div":"M70"})
	await _capture("categoria")
	await _tap("Critérios")
	await _tap("Fechar")
	await _tap("Cards")
	await _capture("cards")
	await _tap("Lista")
	await _pick("BMF")
	await _capture("bmf")
	await _pick("Peso por peso")
	await _capture("p4p-lista")
	await _tap("TV")
	await _capture("p4p")
	await _tap("Ver pontos")
	await _tap("Fechar")
	await _pick("Feminino")
	await _capture("feminino")
	UIManager.goto("events")
	await _capture("eventos")
	if "--pc" in OS.get_cmdline_user_args():
		await _tap("Próxima")
		await _capture("pagina2")
		await _tap("Anterior")
	await _tap("Numerados")
	await _capture("numerados")
	await _tap("Anteriores")
	await _capture("anteriores")
