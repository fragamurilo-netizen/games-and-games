extends Node
## Verifica a captação no chão, estabilidade da lente, resolução dinâmica e troca de qualidade.
var bad := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FALHOU ", label)
		bad += 1


func _ready() -> void:
	var q := Gfx.level
	var probe := Gfx.new()
	for target in [30, 60, 120]:
		var dt := 1.0 / float(target)
		Gfx.apply(Gfx.ALTA, target)
		for i in target:
			Gfx.scale = probe.adapt(dt, 630.0 if i == 5 else 0.63 * dt * 1000.0)
		check(is_equal_approx(Gfx.scale, 1.0), "um pico isolado não reduz a escala")
		for i in target:
			Gfx.scale = probe.adapt(dt, dt * 1480.0)
		check(Gfx.scale >= Gfx.LOWEST and Gfx.scale < 0.96, "reduzir durante sobrecarga")
		var low := Gfx.scale
		for i in target / 2:
			Gfx.scale = probe.adapt(dt, dt * 480.0)
		check(is_equal_approx(Gfx.scale, low), "esperar pela recuperação")
		for i in 20 * target:
			Gfx.scale = probe.adapt(dt, dt * 440.0)
		check(is_equal_approx(Gfx.scale, 1.0), "voltar à escala da tela")
	probe.free()
	var person := {"atleta": 4}
	Gfx.apply(Gfx.MEDIA)
	var first := Cast._key(person)
	Gfx.apply(Gfx.ALTA)
	check(first != Cast._key(person), "recriar malha com extremidades detalhadas")
	var camera := TvCam.new()
	var ca := camera.attributes as CameraAttributesPractical
	camera.foco = 3.0
	camera._focus(3.0, 18.0, 0.0, true)
	check(ca.dof_blur_far_enabled, "foco de retrato")
	camera._focus(3.3, 18.0, 1.0 / 60.0, false)
	check(1.0 / camera._diopters > 3.0 and 1.0 / camera._diopters < 3.3, "acompanhar sem salto")
	for i in 30:
		var d := lerpf(3.0, 5.0, i / 29.0)
		camera._focus(d, 18.0, 1.0 / 60.0, false)
		check(ca.dof_blur_far_distance > d and ca.dof_blur_near_distance < d, "atleta em foco")
	camera._focus(7.0, 16.0, 0.0, true)
	check(is_equal_approx(1.0 / camera._diopters, 7.0), "corte sem atraso de foco")
	camera.subjective = true
	camera._focus(7.0, 16.0, 0.0, true)
	check(not ca.dof_blur_far_enabled and not ca.dof_blur_near_enabled, "campo de visão livre")
	camera.free()
	for sex in ["m", "f"]:
		var sand := Cenario.de(Roster.event("areia_" + sex))
		var wood := Cenario.de(Roster.event("futsal_" + sex))
		check(sand.piso == "passo_areia" and sand.fundo.has("mar"), "som do futebol de areia")
		check(wood.piso == "passo_madeira" and wood.sala == "ginasio", "som do futsal")
	var far := Vector3(30, 4, 0)
	check(Sfx.mic_distance(Vector3.ZERO, far, Vector3.ZERO, false) < 5.0, "microfone de campo")
	check(Sfx.mic_distance(Vector3.ZERO, far, Vector3.ZERO, true) >= 30.0, "audição em primeira pessoa")
	var sound := load("res://assets/sons/vinheta_medalhas.ogg") as AudioStreamOggVorbis
	check(sound != null and not sound.loop and absf(sound.get_length() - 3.2) < 0.1, "vinheta da cerimônia")
	Gfx.apply(q)
	print("Transmissão e escala · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(int(bad > 0))
