extends Node
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=look_studio_runner
## Sem --headless grava exemplos de dois atletas fictícios.
const Sample := preload("res://tools/career_editor_probe.gd")
const Studio := preload("res://scripts/generation/look_studio.gd")
const Look := preload("res://scripts/ui/screens/look_screen.gd")
var out_dir := "user://look_studio"
var errors := 0
var checks := 0
var _accepted: Fighter


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(text)


func _shot(page: Control, title: String) -> void:
	for i in 6:
		await get_tree().process_frame
	_check(page.scroll().get_h_scroll_bar().max_value <= page.scroll().size.x + 1.0, title + " largura")
	if DisplayServer.get_name() == "headless":
		return
	while Portraits.pending() > 0 or PortraitView.async_pending > 0 or BodyView.pending > 0:
		await get_tree().process_frame
	await get_tree().create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(out_dir + "/" + title + ".png")
	_check(err == OK, "Captura")
	print(title)


func _logic(w: GameWorld, f: Fighter) -> void:
	var feat := FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look)
	var groups := Studio.areas(f.is_female())
	for ticket in 12:
		for power in [35, 70, 100]:
			var all := Studio.proposals(f, feat, Look.FRAMES, groups, power, ticket)
			var eye := Studio.proposals(f, feat, Look.FRAMES, ["eyes"], power, ticket)
			_check(all.size() == 3, "Três opções")
			for i in all.size():
				var delta := Studio.values(all[i])
				_check(all[i].size() == 7, "Sete regiões")
				_check(all[i].eyes == eye[i].eyes and eye[i].size() == 1, "Independência por grupo")
				_check(not delta.has("bd" if f.is_female() else "mk"), "Acabamento compatível")
				for k: String in delta:
					_check(Studio.area_of(k) in groups, "Campo conhecido " + k)
					if k.begins_with("an_"):
						_check(absf(delta[k]) <= 1.0, "Proporção " + k)
				_check(all[i].hair != all[(i+1)%3].hair, "Cortes diferentes")


func _ready() -> void:
	var no_gpu := DisplayServer.get_name() == "headless"
	if no_gpu:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	var w := Sample.scene_world()
	GameManager.world = w
	Tutorial.skip(w)
	var male := w.fighter(w.bouts.values()[0].a)
	var female := FighterGenerator.make(w, "F61", 79.0, 28, false, "BRA")
	female.first = "Laís"
	female.last = "Flor"
	female.nickname = ""
	w.fighters[female.id] = female
	var state := w.rng.state
	_logic(w, male)
	_logic(w, female)
	_check(w.rng.state == state, "O sorteio não afeta a simulação")
	UIManager.goto("settings")
	for f: Fighter in [male, female]:
		var sample := Fighter.from_dict(f.to_dict().duplicate(true))
		var kg := sample.natural_kg
		var initial := f.look.duplicate(true)
		var copy := sample.look.duplicate(true)
		UIManager.push("wardrobe", {"id":f.id, "sample":sample, "accept":func(v): _accepted = v, "tab":"estudio"})
		var page = UIManager.current()
		if not is_instance_valid(page) or not page.has_method("_studio_pick"):
			get_tree().quit(1)
			return
		page._studio_ticket = 128 if not f.is_female() else 329
		page.refresh()
		page._studio_pick(1)
		_check(sample.look == copy and page._undo.is_empty(), "Prévia sem gravação")
		await _shot(page, "01-estudio" if f == male else "05-estudio")
		page._studio_pin("eyes")
		_check(not page._studio_rows[1].has("eyes"), "Fixar olhos")
		page._studio_pin("eyes")
		page._studio_intensity("100")
		page._studio_apply()
		_check(page._undo.size() == 1 and sample.look != copy, "Aplicar uma única vez")
		var restored := Fighter.from_dict(JSON.parse_string(JSON.stringify(sample.to_dict())))
		_check(restored.look.hs == sample.look.hs and absf(restored.look.an_nose - sample.look.an_nose) < 0.001, "Salvar e carregar")
		page._undo_last()
		_check(sample.look == copy and page._undo.is_empty(), "Desfazer o conjunto")
		page._tab = "rosto"
		page.refresh()
		page._put("an_nose", -0.69)
		page._tab = "estudio"
		page.refresh()
		_check(not page._studio_rows[0].has("nose"), "Edição manual protegida")
		page._studio_isolate("eyes")
		page._studio_pick(0)
		if f == male:
			await _shot(page, "02-olhos")
		page._studio_isolate("body")
		page._studio_pick(2)
		if f == male:
			await _shot(page, "03-corpo")
		page._studio_isolate("hair" if f.is_female() else "beard")
		page._studio_pick(2)
		await _shot(page, "04-barba" if f == male else "06-cabelo")
		page._studio_apply()
		_check(sample.look.an_nose == -0.69 and sample.natural_kg == kg, "Preserva edições e medidas")
		page._done()
		_check(_accepted == sample and f.look == initial, "Editor trabalha com cópia")
		for i in 8:
			await get_tree().process_frame
	# O driver headless não produz frame_post_draw para os SubViewports.
	while BodyView.pending > 0 or PortraitView.async_pending > 0 or (not no_gpu and Portraits.pending() > 0):
		await get_tree().process_frame
	UIManager.goto("menu")
	for t in 10:
		await get_tree().process_frame
	for screen_name: String in UIManager.SCREENS:
		if UIManager._script_cache.has(screen_name):
			continue
		var file: String = UIManager.SCREENS[screen_name]
		while ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(file)
	main.queue_free()
	await get_tree().process_frame
	UIManager.stacks.clear()
	UIManager.stack.clear()
	UIManager.main = null
	GameManager.world = null
	await get_tree().process_frame
	while BodyView.pending > 0 or PortraitView.async_pending > 0 or (not no_gpu and Portraits.pending() > 0):
		await get_tree().process_frame
	print("Estúdio · %d verificações · %d falhas" % [checks,errors])
	get_tree().quit(int(errors > 0))
