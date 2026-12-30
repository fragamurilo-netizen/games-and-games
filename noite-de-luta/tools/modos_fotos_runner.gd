extends "res://tools/modos_runner.gd"
## Fotos da Luta rápida e dos três modos, uma por tela, sem lutar nenhuma luta.
## xvfb-run godot --path . --resolution 540x1170 -s res://tools/design_shots.gd -- --runner=modos_fotos_runner --limpo --out=PASTA
## [--ficticio] [--tablet] [--so=menu,luta,competicao,noite,arcade]


func _photo(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await _settle()
	await _shot(name)
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	AppSettings.world_real = not "--ficticio" in OS.get_cmdline_user_args()
	AppSettings.fight_quality = 2
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	for path: String in [Cup.file(), Arcade.file(), Arcade.file(Arcade.SCORES), Builder.path(), Night.FILE, Select.PREFS]:
		if FileAccess.file_exists(path):
			if not "--limpo" in OS.get_cmdline_user_args():
				printerr("As fotos exigem um diretório de dados vazio.")
				get_tree().quit(1)
				return
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var only: PackedStringArray = "menu,luta,competicao,noite,arcade".split(",")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5).split(",")
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(6)
	if "menu" in only:
		await _photo("m1-menu")
	for part in only:
		UIManager.goto("menu")
		await _frames(3)
		match part:
			"luta":
				UIManager.push("quick_fight")
				var s := UIManager.current() as Select
				await _wait_ready(s)
				s._confirm(0)
				await _photo("s1-luta")
				_fits(s)
			"competicao":
				UIManager.push("cup")
				var c: Variant = UIManager.current()
				await _loaded(c)
				await _photo("c1-montar")
				c._mine = Roster.fighters("ufc", c._division)[5]
				c.refresh()
				await _tap("Começar competição")
				await _photo("c2-chave")
				c._simulate_others()
				for guard in 12:
					if c._run.finished():
						break
					c._run.simulate(c._pick)
					c._after()
				c.refresh()
				await _photo("c3-campeao")
				c._quit()
			"noite":
				UIManager.push("card_builder")
				var b := UIManager.current() as Builder
				await _loaded(b)
				b._complete(5)
				await _photo("n1-card")
				b._begin()
				await _frames(4)
				await _photo("n2-noite")
			"arcade":
				UIManager.push("arcade")
				var a: Variant = UIManager.current()
				await _loaded(a)
				await _photo("a1-abertura")
				a._run = Arcade.create(Roster.fighters("ufc", "M70")[12], "normal", 11)
				a.refresh()
				await _photo("a2-torre")
				_force(a._run, true)
				_force(a._run, false)
				a.refresh()
				await _photo("a3-continuar")
				a._quit()
	RenderingServer.render_loop_enabled = true
	await _close()
