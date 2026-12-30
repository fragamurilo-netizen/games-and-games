extends "res://tools/momentos_runner.gd"
## Capturas e conferência do Laboratório (abas, ajustes que chegam à cena, original intacto com tudo em 100%).
## xvfb-run … --resolution 390x844 --script res://tools/design_shots.gd -- --runner=lab_shots_runner --out=DIR [--abas=luz,atleta] [--teste]


func _ready() -> void:
	AppSettings.fight_quality = 1
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RenderingServer.render_loop_enabled = false
	UIManager.push("laboratorio", {"aba": "luz"})
	await _frames(4)
	var lab := UIManager.current()
	LabTuning.reset_all()
	var view: FightView3D = lab._bench.view
	_check(view != null, "prévia montada")
	var before := [view._sun.light_energy, view._env.tonemap_exposure, (view._figs[0].body.surface as ShaderMaterial).get_shader_parameter("body_look")]
	await _frames(3)
	_check(view._sun.light_energy == before[0] and (view._figs[0].body.surface as ShaderMaterial).get_shader_parameter("body_look") == before[2], "com tudo em 100% nada muda")
	LabTuning.put("sol", 2.0)
	LabTuning.put("definicao", 1.5)
	await _frames(3)
	_check(is_equal_approx(view._sun.light_energy, before[0] * 2.0), "refletor dobrado sem acumular")
	_check(absf(float((view._figs[0].body.surface as ShaderMaterial).get_shader_parameter("body_look").x) - float(before[2].x) * 1.5) < 0.001, "definição muscular chega à pele")
	LabTuning.bypass = true
	await _frames(2)
	_check(is_equal_approx(view._sun.light_energy, before[0]), "comparar volta ao original")
	LabTuning.bypass = false
	LabTuning.reset_all()
	await _frames(2)
	_check(is_equal_approx(view._sun.light_energy, before[0]), "zerar volta ao original")
	for tab: String in _arg("abas", "teste,luz,atleta,roupa,ver").split(",", false):
		lab._tab = tab
		lab._overlay.bones = tab == "ver"
		lab._overlay.capsules = tab == "ver"
		lab.refresh()
		await _frames(2)
		await _shot("lab_" + tab)
	if "--teste" in OS.get_cmdline_user_args():
		RenderingServer.render_loop_enabled = true
		lab._tab = "teste"
		lab.test_frames = 3
		lab.level_frames = 2
		await lab._test()
		await _shot("lab_resultado")
		print(lab.text_of(lab._last))
	print("falhas: ", _bad)
	get_tree().quit(_bad)
