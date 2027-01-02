extends "res://tools/career_diary_runner.gd"
## Perfil isolado: valida opções e o retorno ao menu nas duas direções da troca.

func _capture(page: String) -> void:
	await _frames(4)
	_fit(page)
	if DisplayServer.get_name() != "headless":
		for i in 120:
			if Portraits.pending() == 0:
				break
			await _frames(1)
		await _frames(4)
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(out_dir.path_join(page+".png")) == OK, page)


func _ready() -> void:
	if GameManager.any_save() or FileAccess.file_exists(AppSettings.PATH):
		push_error("Use perfil de teste vazio.")
		get_tree().quit(1)
		return
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(6)
	await UIManager.screens_ready()
	var pc: bool = main.desktop != null
	var f := Fighter.new()
	f.face_seed = 628401
	f.sex = "f"
	f.look = {"fem":1}
	f.division = "F57"
	var seed_data := f.look.duplicate(true)
	var previous := Portraits.spec_of(null,f)
	_check(previous.get("procedural",false), "Realista no primeiro uso")
	await _tap("Opções")
	await _capture("mundo")
	if AppSettings.only_3d():
		# 4.62: a edição de computador é só em 3D. Não há escolha de desenho, de luta em texto nem de vista 2D.
		for page: String in ["Tela", "Luta ao vivo"]:
			await _tap(page)
			for gone: String in ["Selecionar retrato", "2D", "Texto", "Só texto nas lutas"]:
				_check(_action(gone) == null, "Opção de 2D fora do PC: " + gone)
		_check(_action("Perto") != null, "Câmera de quem joga nas opções")
		var old := ConfigFile.new()
		old.load(AppSettings.PATH)
		old.set_value("jogo", "estilo_retratos", "2d")
		old.set_value("jogo", "fight_view", "texto")
		old.set_value("jogo", "no_rigs", true)
		old.save(AppSettings.PATH)
		AppSettings._read()
		_check(AppSettings.portrait_style == "realista" and AppSettings.fight_view == "octagon3d" and not AppSettings.no_rigs, "Preferência antiga de 2D vira 3D no PC")
		_check(Portraits.spec_of(null, f) == previous and f.look == seed_data, "Mesmo rosto com a preferência antiga")
		await _capture("retratos")
	else:
		# 4.26: no celular as Opções têm abas. Retratos fica em Tela, o mundo em Geral e os Mods em Dados.
		await _tap("Tela")
		await _capture("retratos")
		await _tap_prefix("Selecionar retrato 2D")
		_check(_action("2D").button_pressed, "Toque na imagem seleciona também a legenda")
		AppSettings._read()
		_check(AppSettings.portrait_style == "2d", "Desenho salvo")
		var draw := Portraits.spec_of(null, f)
		_check(not draw.get("procedural",false) and not draw.has("photo_path"), "Desenho sem foto")
		_check(Portraits.key_v(draw,2,Portraits.VERSION) != Portraits.key_v(previous,2,Portraits.VERSION), "Cache por estilo")
		_check(f.look == seed_data, "Atleta intacta")
		await _capture("retrato-2d")
		await _tap("Realista")
		await _tap("2D")
		_check(AppSettings.portrait_style == "2d", "Seleção pelo botão")
		await _tap_prefix("Selecionar retrato REALISTA")
		_check(_action("Realista").button_pressed, "Toque na imagem restaura o estilo realista")
		_check(Portraits.spec_of(null,f) == previous, "Mesmo rosto depois da troca")
	await _tap("Mundo" if pc else "Geral")
	await _tap("Mundo fictício")
	await _capture("afc")
	_check(not AppSettings.world_real, "Fictício selecionado")
	await _tap("Mods" if pc else "Dados")
	await _tap("Abrir Mods")
	await _tap("Instalados")
	await _capture("pacotes")
	_check(_action("Baixar Mundo Real") != null and _action("Instalar Mundo Real do arquivo") != null, "Instalação direta ou por arquivo")
	UIManager.back()
	UIManager.back()
	await _capture("capa-afc")
	# A galeria agora é a mesma no PC e no celular. Percorra todas
	# as capas fictícias, inclusive com os bonecos desativados.
	var menu := UIManager.current()
	var original := AppSettings.no_rigs
	for static_cast: bool in [false, true]:
		AppSettings.no_rigs = static_cast
		_check(menu.get("_cover") == 0, "Arte original na abertura")
		await _tap("Próxima capa")
		var duels := 0
		for node: Node in menu.find_children("*", "Control", true, false):
			if node is FighterStage and node.is_visible_in_tree():
				duels += 1
				_check(node._photos == static_cast and node._cast.size() == 2, "Dupla conforme as opções de vídeo")
				for athlete: Fighter in node._cast:
					_check(not RealPhotos.real_identity(athlete, node._world), "Identidade fictícia na galeria")
		_check(duels == 1 and menu.get("_cover") == 1, "Segunda capa com duelo fictício")
		for card: Array in menu.COVERS:
			_check(not _said(card[1]), "Sem atleta do acervo no fictício")
		await _tap("Próxima capa")
		_check(menu.get("_cover") == 0, "Galeria fictícia fecha em duas capas")
	AppSettings.no_rigs = original
	await _tap("Opções")
	await _tap("Mundo real")
	UIManager.back()
	await _capture("capa-real")
	_check(AppSettings.world_real, "Real reativado")
	_check(_action("Editor") != null, "Uma entrada de Editor")
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Opções e estilo • ",checks," verificações, ",fails," falhas")
	get_tree().quit(1 if fails else 0)
