extends Node
## --tool=armario_test valida o guarda-roupa no corpo real. --out grava a tela do provador.

const Closet := preload("res://scripts/ui/closet.gd")
const Wardrobe := preload("res://scripts/life/player_wardrobe.gd")
const Residents := preload("res://scripts/life/wardrobe.gd")
var failures := 0
var count := 0
var output := ""
var closet := Closet.new()


class GameScene:
	extends Node
	var profile := {}
	var world := Node3D.new()
	var player := Player.new()

	func equip(looks: Dictionary) -> void:
		player.looks = looks
		player.refresh_body()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			output = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("Falha · ", note)


func _shot(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while (closet._pending or closet._job) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	for i in 4:
		await get_tree().process_frame
	_check(closet._studio.figure != null and not closet._job, "Prévia " + id)
	_check(closet._screen.get_global_rect().encloses(closet._window.get_global_rect()), "Tela cortada " + id)
	if output != "":
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(output.path_join(id + ".png")) == OK, "Foto " + id)


func _run() -> void:
	var first: Dictionary = DB.characters.protagonista.aparencia.duplicate(true)
	var game := GameScene.new()
	add_child(game)
	game.add_child(game.world)
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	game.world.add_child(game.player)
	game.player.setup(game, first.duplicate(true))
	add_child(closet)
	closet.setup(game)
	closet.changed.connect(game.equip)
	var body := game.player.body
	_check(closet.open() and get_tree().paused, "Pausar")
	_check(not closet.open(), "Sem sobreposição")
	_check(closet._presets.casual.has_focus(), "Foco inicial")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.button_index = JOY_BUTTON_RIGHT_SHOULDER
	var start_angle := closet._angle
	closet._input(pad)
	_check(closet._angle > start_angle, "Giro no controle")
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	closet._input(pad)
	closet._switch("pijama")
	await _shot("pijama")
	closet._change("blusa", "pijama_curto")
	closet._change("calca", "short_pijama")
	closet._change("cor_calca", "#B93D36")
	closet._switch("banho")
	await _shot("banho")
	closet._wear()
	_check(not get_tree().paused and not closet.visible, "Retomar")
	_check(game.player.body != body and game.player.looks.blusa == "camisa_banho" and game.player.looks.calcado == "descalco", "Malha nova")
	_check(game.player.looks.rosto == first.rosto and game.player.looks.cabelo == first.cabelo, "Identidade")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(game)))
	_check(saved.perfil.armario.atual == "banho" and saved.perfil.aparencia.blusa == "camisa_banho", "Roupa na partida")
	game.profile = saved.perfil
	game.player.looks.peso_kg = 80
	game.player.looks.musculo = 0.59
	closet.open()
	_check(closet.pieces.selected == "banho", "Conjunto atual restaurado")
	closet._switch("casual")
	_check(closet.pieces.outfits.casual.blusa == first.blusa and closet.pieces.outfits.casual.cor_calca == first.cor_calca, "Roupa de criação")
	closet._switch("pijama")
	var next := closet.pieces.apply_to(game.player.looks)
	_check(next.calca == "short_pijama" and next.cor_calca == "#B93D36", "Personalização por ocasião")
	_check(next.peso_kg == 80 and is_equal_approx(next.musculo, 0.59), "Preservar treino")
	closet._change("blusa", "vestido_midi")
	_check(not closet._trousers.visible and closet.pieces.apply_to(first).calca == "nenhuma", "Peça única")
	closet._reset()
	_check(closet._trousers.visible and closet.pieces.apply_to(first).calca == "short_pijama", "Desfazer")
	closet._change("calcado", "tenis")
	pad.button_index = JOY_BUTTON_B
	closet._input(pad)
	_check(not get_tree().paused and not closet.visible, "Cancelar no controle")
	_check(game.profile.armario.conjuntos.pijama.calcado == "descalco" and game.player.looks.blusa == "camisa_banho", "Cancelar")
	game.player.mode = Player.DRIVE
	_check(not closet.open() and not get_tree().paused, "Sem troca ao volante")
	_catalog(first)
	_residents()
	await get_tree().process_frame
	print("Guarda-roupa · %d verificações · %d falhas" % [count, failures])
	get_tree().quit(1 if failures else 0)


func _catalog(base: Dictionary) -> void:
	var closet_data := Wardrobe.new()
	for sex: String in ["m", "f"]:
		var profile := base.duplicate(true)
		profile.sexo = sex
		closet_data.begin(profile, {})
		for id: String in closet_data.outfits:
			closet_data.selected = id
			var outfit := closet_data.apply_to(profile)
			_check(outfit.blusa in DB.clothes.pecas and outfit.calcado in DB.clothes.calcados, id + " catálogo")
			_check(outfit.calca in DB.clothes.pecas or closet_data.has_dress(), id + " parte de baixo")
			_check(HumanBuilder.build_arrays(outfit).surfaces.size() == 2, id + " montagem")
	for field: String in ["blusa", "calca", "calcado"]:
		for id: String in closet_data.catalog.opcoes[field]:
			var pool: Dictionary = DB.clothes.calcados if field == "calcado" else DB.clothes.pecas
			_check(pool.has(id), "Peça " + id)
	closet_data.begin(base, {"atual": "antigo", "conjuntos": {"casual": {"peso_kg": 30, "blusa": "removida"}}})
	_check(closet_data.selected == "casual" and closet_data.apply_to(base).peso_kg == base.peso_kg, "Migração")


func _residents() -> void:
	var p := Person.new()
	p.age = 41
	p.sex = "f"
	p.bid = 12
	p.home_bid = 12
	p.goal = {"act": "dormir"}
	_check(Residents.context(p).ocasiao == "pijama" and p.current_looks().blusa in ["pijama", "pijama_curto"], "Pijama em casa")
	p.bid = -1
	p.goal = {"act": "nadar"}
	_check(Residents.context(p).ocasiao == "banho", "Preparação antes de entrar na água")
	p.goal = {}
	p.swim = {"agua": true}
	_check(Residents.context(p).ocasiao == "banho" and p.current_looks().calcado == "descalco", "Roupa de banho")
