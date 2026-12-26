extends Node
## Exercita os controles reais sem gravar por cima do perfil de quem roda o teste.
const Profile := preload("res://scripts/sim/player_profile.gd")
var failed := 0
var _shots := ""
var _view: Control


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		push_error(what)


func _choose(key: String, item: String) -> void:
	var picker: OptionButton = _view._form.get_node(key)
	var index: int = DB.looks.editor[key].keys().find(item)
	check(index >= 0, key + " " + item)
	picker.select(index)
	picker.item_selected.emit(index)


func _shot(suffix: String) -> void:
	var end := Time.get_ticks_msec() + 60000
	while _view._job or _view._delay >= 0.0:
		if Time.get_ticks_msec() > end:
			check(false, "demora no espelho")
			return
		await get_tree().create_timer(0.015).timeout
	check(_view._body != null and _view._anim != null, "modelo animado")
	for b: Control in _view._form.get_children():
		if b is BaseButton or b is LineEdit or b is HSlider:
			check(_view._form.get_global_rect().grow(2).encloses(b.get_global_rect()), "controle fora da ficha " + str(b.name))
	if _shots != "":
		for f in 4:
			await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(_shots + suffix + ".png") == OK, "foto")


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_shots = arg.substr(6)
	Profile.path = "user://test_profile_%d.json" % OS.get_process_id()
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	var menu: Control = game._menu
	menu._personalize.pressed.emit()
	_view = menu._wardrobe
	var entry: LineEdit = _view._form.get_node("Nome")
	entry.text = "Gabriel Dias"
	entry.text_changed.emit(entry.text)
	_view._form.get_node("idade").value = 37
	_view._form.get_node("altura").value = 1.84
	_view._tabs[1].pressed.emit()
	_view._form.get_node("mandibula").value = 0.28
	_view._form.get_node("olhos_cor3").pressed.emit()
	var face: Dictionary = _view.look.rosto.duplicate()
	_view._tabs[2].pressed.emit()
	_choose("cabelo", "risca_lateral")
	_choose("barba", "cheia")
	_choose("oculos", "redondo")
	_view._form.get_node("mechas_cor4").pressed.emit()
	_view._form.get_node("barba_cor3").pressed.emit()
	_view._tabs[3].pressed.emit()
	_choose("blusa", "vestido")
	check(not _view.look.has("calca"), "vestido")
	_choose("blusa", "blazer")
	_choose("estampa_blusa", "risca")
	_view._form.get_node("cor_blusa4").pressed.emit()
	_view._tabs[4].pressed.emit()
	for accessory: String in ["gravata_borboleta", "gravata", "relogio"]:
		_view._form.get_node(accessory).button_pressed = true
	_view._form.get_node("cor_camisa0").pressed.emit()
	check(not "gravata_borboleta" in _view.look.acessorios, "uma gravata por vez")
	_view._tabs[0].pressed.emit()
	await _shot("-retrato")
	_view._tabs[2].pressed.emit()
	await _shot("-cabelo")
	_view._tabs[3].pressed.emit()
	await _shot("-roupa")
	_view._save()
	check(menu._sheet.visible and menu._wardrobe == null, "retorna ao menu")
	var saved := Profile.load_look("m")
	check(saved.nome == "Gabriel Dias" and int(saved.idade) == 37 and is_equal_approx(saved.altura, 1.84), "identidade")
	check(saved.cabelo == "risca_lateral" and saved.barba == "cheia" and saved.oculos == "redondo", "aparência")
	check(saved.blusa == "blazer" and saved.acessorios.has("gravata") and saved.acessorios.has("relogio"), "roupa")
	check(saved.rosto.olhos_cor == face.olhos_cor and is_equal_approx(saved.rosto.mandibula, face.mandibula), "preserva os traços")
	check(Profile.load_look("f") == Profile.original("f"), "dois perfis independentes")
	menu._personalize.pressed.emit()
	_view = menu._wardrobe
	_view._reset()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_view._input(esc)
	check(Profile.load_look("m") == saved, "cancelar não altera o perfil")
	var second := Profile.original("f")
	second.nome = "Elisa Prado"
	second.cabelo = "tranca_lateral"
	second.acessorios = ["brincos", "colar"]
	second.oculos = "quadrado"
	second.blusa = "blusa_social"
	second.cor_blusa = "#1f6256"
	check(Profile.save_look(second) == OK and Profile.preferred() == "f", "segundo perfil gravado")
	check(Profile.load_look("f").nome == second.nome and Profile.load_look("m") == saved, "perfis preservados")
	if _shots != "":
		var menu2: Control = load("res://scripts/ui/company_menu.gd").new()
		menu.get_parent().add_child(menu2)
		menu2._personalize.pressed.emit()
		_view = menu2._wardrobe
		_view._tabs[4].pressed.emit()
		await _shot("-acessorios")
		menu2.queue_free()
	if _shots == "":
		game._start("agencia")
		check(game.sim.boss.aparencia == saved, "perfil em jogo")
		var cast: Dictionary = game.story.arc.scene_cast(0)
		check(cast.boss.look == saved, "mesma aparência na história")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	print("Crachá | falhas ", failed)
	get_tree().quit(0 if failed == 0 else 1)
