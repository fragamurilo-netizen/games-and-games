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


## Um ajuste da página aberta das Opções, pelo nome impresso.
func _row(title: String) -> OptionRow:
	for row: OptionRow in (UIManager.current().get("_list") as OptionList).rows():
		if row.title == title:
			return row
	return null


func _page(key: String) -> void:
	UIManager.current().call("_turn_to", key)
	await _frames(6)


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
	var f := Fighter.new()
	f.face_seed = 628401
	f.sex = "f"
	f.look = {"fem":1}
	f.division = "F57"
	var seed_data := f.look.duplicate(true)
	var previous := Portraits.spec_of(null,f)
	_check(previous.get("procedural",false), "Realista no primeiro uso")
	UIManager.goto("menu")
	await _frames(6)
	await _tap_prefix("Opções")
	_check(UIManager.current().screen_name == "settings", "Opções abre do menu")
	await _page("jogo")
	await _capture("mundo")
	if AppSettings.only_3d():
		# 4.62: a edição de computador é só em 3D. Não há escolha de desenho, de luta em texto nem de vista 2D.
		for page: String in ["graficos", "controles", "luta", "jogo"]:
			await _page(page)
			_check(_row("Retratos") == null, "Opção de desenho fora do PC: " + page)
			for row: OptionRow in (UIManager.current().get("_list") as OptionList).rows():
				for v: Array in row.values:
					_check(String(v[1]) not in ["2D", "Texto", "Só texto"], "Opção de 2D fora do PC: %s / %s" % [row.title, v[1]])
		var near := false
		for page: String in ["controles", "luta"]:
			await _page(page)
			var cam := _row("Câmera")
			near = near or (cam != null and cam.values.any(func(v: Array) -> bool: return String(v[1]) == "Perto"))
		_check(near, "Câmera de quem joga nas opções")
		await _page("jogo")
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
		# No celular os retratos desenhados seguem nas Opções, em Jogo.
		await _capture("retratos")
		_check(_row("Retratos").size.y >= 44, "Alvo de toque: Retratos")
		_row("Retratos").nudge(1)
		await _frames(4)
		_check(_row("Retratos").value() == "2d", "O ajuste mostra o desenho escolhido")
		AppSettings._read()
		_check(AppSettings.portrait_style == "2d", "Desenho salvo")
		var draw := Portraits.spec_of(null, f)
		_check(not draw.get("procedural",false) and not draw.has("photo_path"), "Desenho sem foto")
		_check(Portraits.key_v(draw,2,Portraits.VERSION) != Portraits.key_v(previous,2,Portraits.VERSION), "Cache por estilo")
		_check(f.look == seed_data, "Atleta intacta")
		await _capture("retrato-2d")
		_row("Retratos").nudge(-1)
		await _frames(4)
		_check(AppSettings.portrait_style == "realista", "A outra seta devolve o realista")
		_check(Portraits.spec_of(null,f) == previous, "Mesmo rosto depois da troca")
	_row("Mundo").nudge(1)
	await _frames(6)
	await _capture("afc")
	_check(not AppSettings.world_real, "Fictício selecionado")
	_check(_row("Mundo").value() == "ficticio", "O ajuste mostra o mundo escolhido")
	await _page("dados")
	_row("Mods").pressed.emit()
	await _frames(6)
	await _tap("Instalados")
	await _capture("pacotes")
	_check(_action("Baixar Mundo Real") != null and _action("Instalar Mundo Real do arquivo") != null, "Instalação direta ou por arquivo")
	UIManager.back()
	UIManager.back()
	await _capture("capa-afc")
	# As fotos do menu são do próprio jogo: nenhuma linha promete atleta do acervo no mundo fictício, com ou sem bonecos.
	var original := AppSettings.no_rigs
	for static_cast: bool in [false, true]:
		AppSettings.no_rigs = static_cast
		UIManager.goto("menu")
		await _frames(6)
		var menu := UIManager.current()
		var entries: Array = menu.get("_entries")
		_check(entries.size() >= 6, "Os modos estão no menu")
		for b: Button in entries:
			var art := String(b.get_meta(&"art", ""))
			_check(art == "" or MenuShots.photo(art) != null, "Foto da linha " + b.accessibility_name)
		for node: Node in menu.find_children("*", "Control", true, false):
			_check(not node is FighterStage and not node is Portrait, "O menu não monta atletas do acervo")
	AppSettings.no_rigs = original
	await _tap_prefix("Opções")
	await _page("jogo")
	_row("Mundo").nudge(1)
	await _frames(4)
	UIManager.back()
	await _capture("capa-real")
	_check(AppSettings.world_real, "Real reativado")
	_check(_action("Editor") != null or _action("Oficina") != null, "Uma entrada de Editor")
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Opções e estilo • ",checks," verificações, ",fails," falhas")
	get_tree().quit(1 if fails else 0)
