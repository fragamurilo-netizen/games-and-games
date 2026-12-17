extends Node
## godot --headless --path . -- --tool=bastos_test
## --rapido abre o título, renderiza a malha e verifica o jogo salvo sem montar
## a cidade. Sem a opção também entra no Mundo Livre pelo Main e confere a ficha
## usada pela campanha. Nenhum dos caminhos grava no perfil da pessoa.

const Profile = preload("res://scripts/actors/bastos_profile.gd")
const Editor = preload("res://scripts/ui/bastos_editor.gd")
const Campaign = preload("res://scripts/story/campaign.gd")
const GameRoot = preload("res://scripts/game_root.gd")

var failures := 0
var title: TitleScreen
var sample := "user://bastos_teste_%s_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("Bastos: " + msg)


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	get_viewport().push_input(event)
	event.pressed = false
	get_viewport().push_input(event)


func _open() -> Editor:
	for i in title._items.size():
		if title._items[title._sel][1] == "bastos":
			break
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	await get_tree().process_frame
	var menu := title.get_node_or_null("CriadorBastos") as Editor
	_check(menu != null and title._busy, "item inacessível no menu inicial")
	return menu


func _wait_for_model(menu: Editor) -> void:
	var start := Time.get_ticks_msec()
	while menu.preview._job or menu.preview.actor == null:
		if Time.get_ticks_msec() - start > 20000:
			_check(false, "a prévia 3D não ficou pronta")
			break
		await get_tree().process_frame
	await get_tree().process_frame


func _choice(menu: Editor, key: String, id: String) -> void:
	var pick: OptionButton = menu.controls[key]
	for i in pick.item_count:
		if pick.get_item_metadata(i) == id:
			pick.select(i)
			pick.item_selected.emit(i)
			return
	_check(false, "opção não encontrada: " + key + " / " + id)


func _invalid(base: Dictionary) -> void:
	var profile := Profile.new()
	_check(profile.active_looks(base) == base, "alterou Bastos sem perfil")
	var f := FileAccess.open(sample, FileAccess.WRITE)
	f.store_string("{inválido")
	f.close()
	_check(profile.active_looks(base) == base, "arquivo truncado mudou o padrão")
	var changes := {"idade": 10, "altura": 999, "pele": "ruim", "barba": [], "corpo.perna": -6,
		"rosto.macas": {}, "blusa": "nenhuma", "chave_abridor": false, "semente_visual": 0, "cinto": "sim"}
	f = FileAccess.open(sample, FileAccess.WRITE)
	f.store_string(JSON.stringify({"versao": 1, "ativo": 0, "perfis": [changes, {}, {}]}))
	f.close()
	var safe := profile.active_looks(base)
	_check(int(safe.idade) == 25 and is_equal_approx(safe.altura, 2.02) and safe.corpo.perna == -1, "limites numéricos")
	_check(safe.pele == base.pele and safe.blusa == base.blusa and safe.cinto == base.cinto, "valores inválidos aceitos")
	_check(safe.semente_visual == base.semente_visual and safe.chave_abridor, "alteração da identidade pelo arquivo")
	DirAccess.remove_absolute(sample)


func _run() -> void:
	var prior := Profile.path
	Profile.path = sample
	var base: Dictionary = DB.cfg("jogador.aparencia").duplicate(true)
	_invalid(base)
	title = TitleScreen.new()
	title.main = get_parent()
	get_parent().add_child(title)
	await get_tree().process_frame
	var editor := await _open()
	if editor:
		await _exercise(editor, base)
	_check(DB.cfg("jogador.aparencia") == base, "editor contaminou o catálogo da cidade")
	if FileAccess.file_exists(sample):
		DirAccess.remove_absolute(sample)
	Profile.path = prior
	print("bastos_test ", "OK" if failures == 0 else "%d falhas" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _exercise(editor: Editor, base: Dictionary) -> void:
	editor.controls.altura.value = 1.88
	_key(KEY_ESCAPE)
	await get_tree().process_frame
	_check(not title._busy and not FileAccess.file_exists(sample), "cancelar gravou ou reteve o foco")
	editor = await _open()
	if editor == null:
		return
	await _wait_for_model(editor)
	var j: Dictionary = editor.preview.actor.get_meta("j")
	_check(is_equal_approx(j.H, base.altura), "prévia inicial não usa Bastos")
	var seen := {}
	for i in editor.profile.groups.size():
		editor._tabs[i].pressed.emit()
		await get_tree().process_frame
		for key: String in editor.controls:
			seen[key] = true
		_check(editor._fields.get_combined_minimum_size().x <= editor._scroll.size.x, "campos cortados: " + editor._heading.text)
		_check(editor.preview.size.x > 350 and editor.preview.size.y > 400, "prévia sem espaço")
	_check(seen.size() == editor.profile.fields.size() - 1, "controle ausente")
	editor._select_tab(0)
	_choice(editor, "sexo", "f")
	editor._select_tab(1)
	_check(editor.controls.has("corpo.busto"), "estrutura feminina sem ajuste")
	editor._select_tab(7)
	_check(not editor.controls.has("barba"), "barba sem efeito exibida")
	editor._reset_slot()
	editor._select_tab(0)
	editor.controls.altura.value = 1.68
	editor._slots[1].pressed.emit()
	editor.controls.altura.value = 1.91
	editor.controls.idade.value = 36
	editor.controls.peso.value = 0.55
	editor.controls.musculo.value = 0.81
	editor.controls.prenome.text_changed.emit("Ari")
	editor.controls.pele.color_changed.emit(Color("#704735"))
	editor._select_tab(1)
	editor.controls["corpo.ombros"].value = 0.71
	editor._select_tab(3)
	editor.controls["rosto.mandibula"].value = -0.45
	editor._select_tab(4)
	editor.controls["rosto.olho_d_cor"].color_changed.emit(Color("#478271"))
	editor._select_tab(7)
	_choice(editor, "cabelo", "cacheado_curto")
	_choice(editor, "barba", "cheia")
	editor._select_tab(8)
	_choice(editor, "blusa", "camisa_polo")
	_choice(editor, "estampa_blusa.tipo", "xadrez")
	_choice(editor, "calca", "bermuda_jeans")
	editor._select_tab(9)
	_choice(editor, "oculos", "redondo")
	_choice(editor, "calcado", "bota")
	editor._views[2].pressed.emit()
	editor.preview.turn(0.45)
	await _wait_for_model(editor)
	var actor := editor.preview.actor
	var rig: Dictionary = actor.get_meta("j")
	_check(is_equal_approx(rig.H, 1.91) and is_equal_approx(rig.mu, 0.81) and is_equal_approx(rig.wt, 0.55), "montagem assíncrona devolveu estado velho")
	_check(is_equal_approx(rig.b.ombros, 0.71) and is_equal_approx(rig.f.mandibula, -0.45), "proporções não chegaram à malha")
	_check(rig.textura == "cacheado" and rig.f.olho_d_cor == "#478271", "detalhes não chegaram à malha")
	_check(is_equal_approx(actor.rotation.y, 0.45) and editor.preview.view == 2, "giro/zoom perdidos durante a troca")
	_check(editor.preview._viewport.get_child_count() == 5 and not editor.preview.is_processing(), "modelo duplicado ou prévia ociosa em loop")
	print("Criador: %d seções, %d controles, modelo final %s m" % [editor.profile.groups.size(), editor.profile.fields.size(), rig.H])
	editor._save.pressed.emit()
	await get_tree().process_frame
	_check(not title._busy and FileAccess.file_exists(sample), "não gravou os perfis")
	var first := FileAccess.get_file_as_string(sample)
	editor = await _open()
	if editor == null:
		return
	_check(editor.profile.active == 1 and is_equal_approx(editor.controls.altura.value, 1.91), "não reabriu no perfil escolhido")
	editor._slots[0].pressed.emit()
	_check(is_equal_approx(editor.controls.altura.value, 1.68), "perfil 01 foi sobrescrito pelo 02")
	editor._reset_group()
	_check(is_equal_approx(editor.controls.altura.value, base.altura), "restaurar não repôs a seção")
	editor.cancel()
	await get_tree().process_frame
	_check(FileAccess.get_file_as_string(sample) == first, "cancelar alterou perfil persistente")
	var game := GameRoot.new()
	var look := game._player_looks()
	game.free()
	_check(look.nome == "Ari Bastos" and look.chave_abridor and look.semente_visual == base.semente_visual, "identidade perdida ao carregar")
	_check(look.estampa_blusa.tipo == "xadrez" and look.barba == "cheia" and look.oculos == "redondo" and look.calcado == "bota", "figurino perdido")
	var reopened := Profile.new()
	reopened.read()
	_check(reopened.save() == OK and reopened.active_looks(base) == look, "não substituiu o arquivo anterior")
	if "--rapido" not in OS.get_cmdline_user_args():
		await _enter_world(look)


func _enter_world(look: Dictionary) -> void:
	for i in title._items.size():
		if title._items[title._sel][1] == "livre":
			break
		_key(KEY_UP)
	_key(KEY_ENTER)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 120000:
		var game := get_parent().get_node_or_null("Jogo")
		if game and game.built:
			var player: Player = game.player
			_check(player.looks == look and player.age == 36 and is_equal_approx(player._walk_shape.height, 1.91), "perfil não chegou ao jogador jogável")
			var actor: Dictionary = player.body.get_meta("j")
			_check(is_equal_approx(actor.f.mandibula, -0.45), "corpo da rua diverge da prévia")
			var story := Campaign.new()
			story.game = game
			_check(story._appearance("protagonista") == look, "Maré Alta não usa o perfil")
			story.casting.free()
			story.free()
			print("Título > Mundo Livre > Player > Maré Alta: ", player.looks.nome, ", ", player.age, " anos")
			return
		await get_tree().process_frame
	_check(false, "cidade não ficou pronta")
