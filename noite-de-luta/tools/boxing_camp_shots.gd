extends Node
## godot --script res://tools/design_shots.gd -- --runner=boxing_camp_shots --pc --out=/tmp/boxe
var out_dir := "user://camp"
var failures := 0


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _shot(view: BaseScreen, label: String) -> void:
	for i in 6:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		for i in 420:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	var scroll := view.scroll()
	_check(scroll.get_h_scroll_bar().max_value <= scroll.size.x + 2, "Excesso de largura em " + label)
	print("Boxe ", label)


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 7:
		await get_tree().process_frame
	await UIManager.screens_ready()
	if main.desktop != null:
		get_tree().root.size = Vector2i(1280,720)
	var path := "user://camp-%d.cpb" % Time.get_ticks_usec()
	UIManager.goto("boxing",{"path":path,"seed":78})
	var home = UIManager.current()
	await _shot(home,"01-Elenco")
	home._start(home.league.ladder[2][10])
	await _shot(home,"02-Carreira")
	home._training()
	home._scout()
	await _shot(home,"03-Rival")
	UIManager.close_modal()
	home._terms("contract","vitoria")
	home._terms("staff","coach")
	home._terms("policy","late")
	await _shot(home,"04-Acerto")
	home._terms("finish","hard")
	home._open_work()
	await _shot(home,"05-Treino")
	UIManager.close_modal()
	var funds: int = home.league.balance
	home._open_bill()
	await _shot(home,"06-Conta")
	UIManager.close_modal()
	home._book()
	_check(UIManager.has_modal(),"A coletiva vem logo depois de assinar")
	UIManager.close_all_modals()
	home._live(home.league.pending,"career")
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight","Abertura do ringue")
	_check(home.league.balance == funds - ring._row.advance,"Entrada")
	await _shot(ring,"08-Canto")
	ring._simulate_one()
	await _shot(ring,"09-Intervalo")
	if ring._state == "corner":
		_check(ring._engine.round_no == 1 and home.league.pending.plans.size() == 1,"Simular um round")
		var predicted: Dictionary = home.league.simulate()
		ring._resolve()
		_check(predicted == ring._engine.result,"Mesmo resultado na simulação do camp e do canto")
	await _shot(ring,"10-Resultado")
	_check(home.league.balance == funds + ring._row.net,"Liquidação única")
	UIManager.back()
	home._navigate("camp")
	home._ledger()
	await _shot(home,"11-Extrato")
	UIManager.close_modal()
	UIManager.goto("menu")
	for i in 5:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Boxe • camp e canto • %d falhas" % failures)
	get_tree().quit(int(failures > 0))
