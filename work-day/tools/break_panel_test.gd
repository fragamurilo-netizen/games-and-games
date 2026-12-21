extends Node
## O HUD abre o painel verdadeiro e só congela o expediente enquanto a comanda está em foco.
var sim := OfficeSim.new()
var hud := Hud.new()
var rig := CameraRig.new()
var story := {"ticket": Button.new()}
var boss_w := Worker.new()
var structure_panel := StructurePanel.new()
var panel := preload("res://scripts/ui/break_panel.gd").new()
var checks := 0
var failed := 0
var out := ""


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		push_error(reason)
		failed += 1


func _select(id: String) -> void:
	hud.show_person(id)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	if out != "":
		var bg := TextureRect.new()
		bg.texture = preload("res://assets/menu/agencia.webp")
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sim.setup("agencia", "m", 17)
	for who: Employee in sim.staff:
		sim._arrive_office(who, true)
	sim.hour = 12.4
	sim.boss.pos = sim.layout.room_center("O")
	story.ticket.hide()
	add_child(story.ticket)
	add_child(hud)
	hud.bind(sim)
	add_child(rig)
	rig._build_controls()
	var bridge := StructureBridge.new()
	bridge.setup(sim)
	add_child(structure_panel)
	structure_panel.bind(bridge, null)
	add_child(panel)
	panel.bind(self)
	hud.breaks = panel
	hud.set_speed(2)
	var menu := hud._destinations.get_popup()
	menu.id_pressed.emit(menu.get_item_id(menu.item_count - 1))
	await get_tree().process_frame
	_check(panel.panel.visible and hud.modal_open() and hud.speed_i == 0, "Atalho Locais")
	_check(get_viewport().get_visible_rect().encloses(panel._sheet.get_global_rect()), "Comanda na tela")
	for key: String in sim.breaks.data.items:
		panel._items[key].pressed.emit()
		for tone: String in sim.breaks.data.tones:
			panel._tones[tone].pressed.emit()
			_check(panel._kind == key and panel._tone == tone and panel._context.text == sim.breaks.data.tones[tone].note, "Seleção " + key + " e " + tone)
	_check(sim.breaks.spent == 0 and sim.boss.task.is_empty(), "Prévia sem consumir")
	panel._choose("beer")
	panel._set_tone("toast")
	var beer := sim.breaks.preview("beer", "toast")
	_check(str(beer.taxi) in panel._expense.text and str(beer.price + beer.taxi) in panel._proceed.text, "Táxi na primeira cerveja")
	await _shot("pausa")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	panel._input(escape)
	_check(not panel.panel.visible and hud.speed_i == 2, "Esc restaura a velocidade")
	sim.boss.coffee = {"nome": "Café"}
	panel.open()
	panel._choose("coffee")
	_check(panel._price.text == "Grátis", "Caneca recebida não tem custo")
	sim.breaks.counts.coffee = 2
	panel._refresh()
	_check(panel._effects.has("estresse"), "Terceiro café afeta estresse")
	panel._close(false)
	sim.boss.coffee = {}
	panel.open()
	panel._choose("snack")
	panel._set_tone("listen")
	await _shot("lanche")
	panel._proceed.pressed.emit()
	_check(sim.boss.task.get("kind") == "snack" and sim.boss.task.get("tone") == "listen" and hud.speed_i == 1, "Executa só a pausa confirmada")
	panel.open()
	_check(panel._proceed.disabled and panel._reason.text != "", "Não sobrepõe outra ação")
	panel._close(false)
	rig.follow = null
	boss_w.free()
	print("Comanda · %d verificações · %d falhas" % [checks, failed])
	get_tree().quit(1 if failed else 0)


func _shot(name_key: String) -> void:
	if out.is_empty():
		return
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(out.path_join(name_key + ".png")) == OK, name_key)
