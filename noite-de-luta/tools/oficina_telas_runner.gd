extends "res://tools/mods_shots_runner.gd"
## Telas da Oficina e da lista do mod.io, uma cena por vez para ser rápido.
## xvfb-run -a -s "-screen 0 600x1300x24" godot --audio-driver Dummy --fixed-fps 60 --path . --resolution 600x1300
##   --script res://tools/design_shots.gd -- --runner=oficina_telas_runner --out=DIR --cena=comunidade

const FAKE := [["Liga do Farol", "fulana", "Fighters"], ["Calções dos anos 90", "ze_do_ringue", "Shorts"], ["Circuito Asiático completo, com juízes e cinturões", "kimura77", "Leagues"],
	["Academias do Sul", "gaucho", "Gyms"], ["Rostos 4K", "pixelpunch", "Photos"], ["Pacote Total", "octaman", "Full pack"], ["Cinema Noir", "lenteazul", "Filters"]]


func _arg(key: String, other := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return other


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.appearance = "claro" if "--claro" in OS.get_cmdline_user_args() else "escuro"
	AppSettings.world_real = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	for scene: String in _arg("cena", "comunidade").split(","):
		await call("_cena_" + scene)
	print("Oficina na tela · %d falhas" % fails)
	get_tree().quit(int(fails > 0))


## A lista de verdade, lida agora do mod.io, e uma cheia, de mentira, para ver a grade.
func _cena_comunidade() -> void:
	UIManager.goto("mods", {"tab": "explorar"})
	for i in 1200:
		await get_tree().process_frame
		if not ModioHub.loading and i > 30:
			break
	await get_tree().create_timer(1.5).timeout
	await _shot("comunidade_real")
	print("mod.io: %d de %d · %s" % [ModioHub.rows.size(), ModioHub.total, ModioHub.problem])
	var shots := MenuShots.KEYS
	for i in FAKE.size():
		var url := "https://exemplo/%d.png" % i
		ModioHub._covers[url] = MenuShots.photo(shots[i % shots.size()]) if i != 3 else null
		ModioHub.rows.append({"id": 100 + i, "nome": FAKE[i][0], "autor": FAKE[i][1], "resumo": "Um pacote de exemplo para ver a folha do mod por inteiro.", "texto": "", "pagina": ModioHub.page(), "capa": url,
			"baixados": 1234 * (i + 1), "votos": 40, "gostaram": 93, "etiquetas": [FAKE[i][2]], "arquivo": {"id": 1, "nome": "x.cagemod", "tamanho": 2400000 * (i + 1), "versao": "1.0", "novidades": "", "md5": "", "link": "https://x", "vence": 0, "quando": 0}})
	await _frames(6)
	await _shot("comunidade_cheia")
	UIManager.current()._mod(ModioHub.rows[-5])
	await _shot("comunidade_folha")
	UIManager.close_all_modals()
	ModioHub.problem = ModioHub.OFFLINE
	ModioHub.rows = []
	UIManager.current().refresh()
	await _shot("comunidade_sem_rede")
