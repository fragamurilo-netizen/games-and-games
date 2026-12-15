extends Node
## Capturas do editor com os atletas fictícios da sonda.
## godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=career_editor_shots_runner --out=/tmp/editor

const Sample := preload("res://tools/career_editor_probe.gd")
var out_dir := "user://shots"
var prefix := ""


func _shot(slug: String) -> void:
	for i in 10:
		await get_tree().process_frame
	var n := 0
	while Portraits.pending() > 0 and n < 480:
		await get_tree().process_frame
		n += 1
	for i in 16:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, slug])
	print("[editor] ", slug, " ", result)


## Confere o rascunho compartilhado com Visual sem gravar nenhum slot.
func _athlete(w: GameWorld, f: Fighter) -> void:
	var original := f.look.duplicate(true)
	var editor := UIManager.current()
	var draft: Dictionary = editor.get("_edit")
	var height := f.height_cm
	var meter := editor.find_children("*", "HSlider", true, false)[0] as HSlider
	meter.value = height + 2
	assert(f.height_cm == height and draft.draft.height_cm == height + 2)
	editor.call("_open_visual", "corpo")
	var look := UIManager.current()
	look.call("_apply_frame", "Compacto")
	look.call("_put", "hs", 371)
	await _shot("11_porte")
	look.call("_done")
	await _shot("12_rascunho")
	assert(f.look == original and f.height_cm == height)
	assert(editor.call("_visual_changed") and editor.get("_visual").look.hs == 371)
	editor.call("_open_visual", "rosto")
	look = UIManager.current()
	look.call("_put", "hs", 373)
	UIManager.back()
	await get_tree().process_frame
	assert(editor.get("_visual").look.hs == 371 and f.look == original)
	editor.call("_review")
	await _shot("13_comparacao")
	UIManager.close_modal()
	var undo: Button = editor.get("_undo_button")
	undo.pressed.emit()
	for i in 3:
		await get_tree().process_frame
	assert(not editor.call("_visual_changed") and draft.draft == draft.original)
	assert(f.look == original and f.height_cm == height)
	var event := InputEventJoypadButton.new()
	event.pressed = true
	event.button_index = JOY_BUTTON_RIGHT_SHOULDER
	editor.call("_unhandled_input", event)
	for i in 3:
		await get_tree().process_frame
	assert(editor.get("_tab") == "estilo")
	event.button_index = JOY_BUTTON_Y
	editor.call("_unhandled_input", event)
	assert(editor.get("_preview").get("_view") == 2)
	print("[editor] Rascunho, altura, comparação, descarte, controle e desfazer OK")


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	var w := Sample.scene_world()
	GameManager.world = w
	w.tut = {"on": false, "tips_on": false, "skipped": true}
	var b: Bout = w.bouts.values()[0]
	UIManager.goto("settings")
	UIManager.push("career_editor")
	await _shot("01_editor")
	UIManager.current().call("_open", "fighter", b.a)
	# 3.26: a ficha abre no menu do lutador (faixa vermelha, seções inclinadas, Aceitar/Aleatório).
	await _shot("02_menu")
	var hub := UIManager.current()
	assert(hub.get("_tab") == "hub")
	var looks_before: Dictionary = (hub.get("_visual") as Dictionary).duplicate(true)
	hub.call("_shuffle")
	await _shot("02b_menu_aleatorio")
	assert(hub.get("_visual") != looks_before and w.fighter(b.a).look == looks_before.look)
	hub.get("_undo_button").pressed.emit()
	for i in 3:
		await get_tree().process_frame
	assert(not hub.call("_visual_changed"))
	UIManager.back()
	UIManager.push("career_editor", {"fighter": b.a, "tab": "ficha"})
	await _shot("02c_ficha")
	await _athlete(w, w.fighter(b.a))
	UIManager.push("career_editor", {"fighter": b.a, "tab": "estilo"})
	await _shot("03_estilo")
	UIManager.push("career_editor", {"fighter": b.a, "tab": "atributos"})
	var values: Dictionary = UIManager.current().get("_edit")
	values.draft.defesa = 92
	values.draft.maos = 95
	UIManager.current().refresh()
	await _shot("04_atributos")
	UIManager.push("career_editor", {"fighter": b.a, "tab": "valor"})
	var edit: Dictionary = UIManager.current().get("_edit")
	edit.draft.show = "45000"
	edit.draft.win = "20000"
	edit.draft.cut = "12,5"
	UIManager.current().refresh()
	await _shot("05_contratos")
	UIManager.current().call("_review")
	await _shot("06_confirmacao")
	UIManager.close_modal()
	UIManager.push("career_editor", {"team": w.user_team_id, "tab": "marca"})
	await _shot("07_escudo")
	UIManager.push("career_editor", {"team": w.user_team_id})
	await _shot("10_academia")
	w = Sample.scene_world(true)
	GameManager.world = w
	w.tut = {"on": false, "tips_on": false, "skipped": true}
	UIManager.goto("settings")
	UIManager.push("career_editor", {"team": w.user_team_id})
	await _shot("08_presidencia")
	UIManager.push("career_editor", {"team": w.user_team_id, "tab": "valor"})
	await _shot("09_televisao")
	UIManager.goto("menu")
	while Portraits.pending() > 0:
		await get_tree().process_frame
	main.queue_free()
	for i in 3:
		await get_tree().process_frame
	UIManager.main = null
	UIManager.stacks.clear()
	UIManager.stack.clear()
	GameManager.close_career()
	get_tree().quit.call_deferred()
