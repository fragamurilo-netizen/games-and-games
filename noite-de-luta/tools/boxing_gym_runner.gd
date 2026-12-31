extends Node
## godot --headless --script res://tools/design_shots.gd -- --runner=boxing_gym_runner [--pc]
var out_dir := "user://academia"
var failures := 0
var checks := 0
var headless := DisplayServer.get_name() == "headless"


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _tap(label: String) -> void:
	var scope: Node = UIManager._modals.back() if UIManager.has_modal() else UIManager.current()
	for b: Button in scope.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.text.to_lower().begins_with(label.to_lower()) or b.accessibility_name == label):
			b.pressed.emit()
			for i in 3:
				await get_tree().process_frame
			return
	_check(false,"Controle indisponível • " + label)


func _shot(view: BaseScreen, label: String) -> void:
	for i in 5:
		await get_tree().process_frame
	if not headless:
		for i in 420:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		await get_tree().create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		_check(image.save_png(out_dir.path_join(label+".png")) == OK,"Imagem " + label)
	var scroller := view.scroll()
	_check(scroller.get_h_scroll_bar().max_value <= scroller.size.x + 2.0,"Largura " + label)
	if UIManager.has_modal():
		for scroll: ScrollContainer in UIManager._modals.back().find_children("*","ScrollContainer",true,false):
			_check(scroll.get_h_scroll_bar().max_value <= scroll.size.x + 2.0,"Painel " + label)
	print("Academia • ",label)


func _ready() -> void:
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 7:
		await get_tree().process_frame
	await UIManager.screens_ready()
	if main.desktop != null:
		get_tree().root.size = Vector2i(1440,900)
	var path := "user://academia-%d.cpb" % Time.get_ticks_usec()
	UIManager.goto("boxing",{"path":path,"seed":78})
	var home = UIManager.current()
	var league = home.league
	var first := int(league.ladder[2][10])
	var second := int(league.ladder[6][13])
	var third := int(league.ladder[1][13])
	home._start(first)
	await _tap("Academia")
	_check(home.tab == "gym","Entrada na academia")
	await _tap("Recrutar")
	home.group = 6
	home.refresh()
	await _shot(home,"01-Mercado")
	await _tap(league.w.fighter(second).display_name())
	await _shot(home,"02-Contratacao")
	await _tap("Contratar")
	_check(league.gym.holds(second) and home._member == second,"Atleta contratado")
	home._assign(second,"tour","pernas")
	home._recruit()
	home.group = 1
	home.refresh()
	await _tap(league.w.fighter(third).display_name())
	await _tap("Contratar")
	home._assign(third,"spar","sparring")
	home.scroll_to_top()
	await _shot(home,"03-Academia")
	await home._inspect(second if home.wide() else third)
	await _shot(home,"04-Rotina")
	if home.wide():
		await home._inspect(third)
	await _tap("Avançar 4 semanas")
	await _shot(home,"05-Calendario")
	var initial := int(league.w.week)
	await _tap("Avançar")
	_check(league.w.week == initial + 4,"Avanço do calendário")
	await _tap("Assumir o canto")
	_check(home.tab == "camp" and league.player == third,"Troca do canto")
	await _shot(home,"06-Carreira")
	home._training()
	home._terms("camp","longo")
	home._book()
	_check(home.tab == "camp","Coletiva depois de assinar")
	home._live(league.pending,"career")
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight","Abertura")
	if ring.screen_name == "boxing_fight":
		ring._resolve()
		UIManager.back()
		_check(league.gym.cards[third].bouts == 1 and league.gym.cards[second].bouts == 1,"Duas lutas na mesma noite")
	home._navigate("gym")
	await _shot(home,"07-Equipe")
	home._ledger()
	await _shot(home,"08-Extrato")
	UIManager.close_modal()
	await home._inspect(second)
	await _tap("Dispensar")
	await _tap("Dispensar")
	_check(not league.gym.holds(second) and league.gym.holds(first),"Saída individual")
	UIManager.goto("menu")
	for i in 5:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Academia • %d verificações, %d falhas" % [checks,failures])
	get_tree().quit(int(failures > 0))
