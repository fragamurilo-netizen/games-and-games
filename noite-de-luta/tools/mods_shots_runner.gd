extends "res://tools/menus_navegacao_runner.gd"
## Aba Mods pela tela: abrir pelo menu, recusar link ruim, instalar o pacote oficial, desligar,
## remover, e as telas da carreira com e sem o pacote. Use um XDG_DATA_HOME vazio.
## -- --runner=mods_shots_runner --out=DIR [--pacote=ARQUIVO.cagemod]


## Montar um pacote pelos botões: criar, editar um atleta, foto, colar lista, academia com cor, liga,
## voltar para a carreira com tudo trocado, prévia, ordem e o caminho pela ficha do atleta.
func _editor() -> void:
	var w := GameManager.world
	UIManager.goto("mods", {"tab": "criar"})
	await _shot("criar")
	await _tap("Como criar um mod")
	await _shot("guia_jogo")
	await _tap("No computador")
	await _shot("guia_computador")
	await _tap("Compartilhar")
	await _shot("guia_mandar")
	UIManager.back()
	await _frames(6)
	await _tap("Criar pacote")
	await _shot("criar_novo")
	await _tap("Criar")
	await _frames(6)
	var page := UIManager.current()
	_check(page.screen_name == "mod_editor", "o pacote novo abre no editor")
	await _shot("editor")
	var star: Dictionary = page._roster()[0]
	page._card(star.nome, star.id)
	await _frames(4)
	var sheet: Node = UIManager._modals.back()
	for item: Array in [["nome", "Tadeu Montanha"], ["apelido", "Bigorna"]]:
		var line := sheet.find_child(item[0], true, false) as LineEdit
		line.text = item[1]
		line.text_changed.emit(item[1])
	await _shot("editor_atleta")
	var face := Image.create(700, 900, false, Image.FORMAT_RGBA8)
	face.fill(Color("#336699"))
	face.fill_rect(Rect2i(200, 150, 300, 400), Color("#d9a679"))
	await _tap("Usar o visual desta carreira")
	_check(ModBuilder.mine()[0].atletas[star.nome].has("modelo"), "visual da carreira pelo botão")
	page._use_image("atletas", star.nome, star.id, face)
	await _frames(4)
	await _shot("editor_foto")
	await _tap("Salvar retrato")
	await _tap("Salvar")
	var second: Dictionary = page._roster()[1]
	page._result(ModBuilder.paste(page._id, "atletas", "%s = Raul Quintela (Trovão)\nNinguém = Nada" % second.nome))
	await _frames(4)
	_check(not UIManager._modals.is_empty(), "avisa o nome que não existe")
	await _shot("editor_sobras")
	UIManager.close_all_modals()
	await _shot("editor_alterados")
	await _tap("Em lote")
	await _shot("editor_lote")
	UIManager.close_all_modals()
	page.pick_section("academias")
	await _frames(6)
	var gym: Dictionary = page._roster()[0]
	page._card(gym.nome, gym.id)
	await _shot("editor_academia")
	(UIManager._modals.back().find_child("nome", true, false) as LineEdit).text_changed.emit("Casa do Vento")
	await _tap("#d41d38")
	await _tap("Salvar")
	page.pick_section("ligas")
	await _frames(6)
	await _shot("editor_ligas")
	page._card("VANTA")
	await _shot("editor_liga")
	(UIManager._modals.back().find_child("sigla", true, false) as LineEdit).text_changed.emit("FAROL")
	await _tap("#ff8c39")
	await _tap("Salvar")
	UIManager.back()
	for i in 600:
		await get_tree().process_frame
		if GameManager.world != w and UIManager.current() != null and UIManager.current().screen_name == "mods":
			break
	w = GameManager.world
	_check(w.fighter(star.id).display_name() == "Tadeu Montanha" and w.team(gym.id).name == "Casa do Vento", "sair do editor põe os nomes na carreira")
	await _shot("criar_pronto")
	await _tap("Instalados")
	await _shot("instalados")
	await _tap(String(ModBuilder.mine()[0].nome))
	await _shot("instalados_detalhe")
	await _tap("Ver o que muda")
	await _shot("instalados_muda")
	await _tap("Voltar")
	UIManager.goto("fighter", {"id": star.id})
	await _shot("editor_ficha")
	await _tap("Editar")
	await _tap("Visual e luta")
	await _tap("Levar ao meu pacote")
	await _frames(8)
	_check(UIManager.current().screen_name == "mod_editor" and not UIManager._modals.is_empty(), "da ficha do atleta para o pacote")
	await _shot("editor_da_ficha")
	UIManager.close_all_modals()
	UIManager.goto("academias")
	await _shot("editor_ficha_academia")
	UIManager.goto("rankings", {"div": "M93"})
	await _shot("editor_rankings")


## Só desenha os quadros das capturas (muito mais rápido sem placa de vídeo). Rode com
## --fixed-fps 60 e tire esta troca se o jogo ganhar partículas na GPU.
func _shot(name: String) -> void:
	await _frames(6)
	for i in 600:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	await _frames(5)
	await super(name)
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.appearance = "escuro" if "--escuro" in OS.get_cmdline_user_args() else "claro"
	AppSettings.world_real = false
	var pack := "res://mods/oficial-1.cagemod"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pacote="):
			pack = a.substr(9)
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _shot("menu")
	UIManager.goto("mods", {"tab": "explorar"})
	await _shot("mods")
	var page := UIManager.current()
	page.get("_link").text = "ftp://nada"
	await _tap("Baixar")
	await _frames(20)
	_check(ModPacks.error != "" and ModPacks.library().is_empty(), "link ruim recusado")
	await _shot("mods_erro")
	UIManager.back()
	UIManager.push("new_career")
	await _shot("nova_carreira")
	var w: GameWorld = load("res://scripts/ui/screens/new_career_screen.gd")._make_world({"real": false, "top": true, "role": "presidente", "funds": 1, "seed": 2027})
	GameManager.start_career(w)
	Tutorial.skip(w)
	UIManager.goto("hub")
	await _shot("inicio")
	UIManager.goto("mods")
	await _frames(4)
	UIManager.current()._arrive(PackedStringArray([pack]))
	await _shot("mods_chegada")
	await _tap("Instalar")
	await _frames(6)
	_check(ModPacks.library().size() == 1, "pacote oficial pelo arquivo")
	await _shot("mods_instalado")
	await _tap(String(ModPacks.library()[0].nome))
	await _shot("mods_detalhe")
	await _tap("Voltar")
	w = GameManager.world
	var named := w.fighters.values().filter(func(f: Fighter) -> bool: return f.vida.has("apelido0") and not f.retired)
	_check(named.size() >= 60, "%d atletas com apelido do pacote na carreira aberta" % named.size())
	for code: String in ["jungle", "lfa"]:
		UIManager.goto("competicao", {"key": code, "id": code})
		await _shot("liga_" + code)
	UIManager.goto("fighter", {"id": (named[0] as Fighter).id})
	await _shot("ficha")
	UIManager.goto("rankings", {"div": "M93"})
	await _shot("rankings")
	UIManager.goto("history")
	await _shot("historia")
	UIManager.goto("events")
	await _shot("eventos")
	UIManager.goto("secoes")
	await _shot("secoes")
	for career in [true, false]:
		UIManager.goto("ufc_roster", {"career": career})
		await _frames(4)
		for section in ["next", "champs", "p4p", "all"]:
			UIManager.current()._section(section)
			await _shot("elenco_%s_%s" % ["carreira" if career else "consulta", section])
	await _editor()
	UIManager.goto("mods", {"tab": "instalados"})
	await _frames(4)
	await _tap("Pacote oficial")
	await _tap("Remover do aparelho")
	_check(ModPacks.installed("oficial").is_empty() and ModPacks.library().size() == 1, "remover pela tela")
	print("Mods na tela · %d falhas" % fails)
	GameManager.close_career()
	get_tree().quit(int(fails > 0))
