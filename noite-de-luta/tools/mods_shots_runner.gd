extends "res://tools/menus_navegacao_runner.gd"
## Aba Mods pela tela: abrir pelo menu, recusar link ruim, instalar o pacote oficial, desligar,
## remover, e as telas da carreira com e sem o pacote. Use um XDG_DATA_HOME vazio.
## -- --runner=mods_shots_runner --out=DIR [--pacote=ARQUIVO.cagemod]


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
	await _tap("Opções")
	await _shot("opcoes")
	UIManager.back()
	await _frames(4)
	await _tap("Mods")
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
	UIManager.current()._picked(pack)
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
	UIManager.goto("mods")
	await _frames(4)
	await _tap(String(ModPacks.library()[0].nome))
	await _tap("Remover do aparelho")
	_check(ModPacks.library().is_empty(), "remover pela tela")
	print("Mods na tela · %d falhas" % fails)
	GameManager.close_career()
	get_tree().quit(int(fails > 0))
