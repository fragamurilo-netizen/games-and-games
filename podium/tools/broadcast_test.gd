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
	_medals()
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


## Os três planos fechados precisam incluir o topo da cabeça e a medalha,
## mesmo com o modo tático ativo ou uma grande diferença de estatura.
func _medals() -> void:
	var game := preload("res://scripts/core/game.gd").new()
	var lens := TvCam.new()
	add_child(lens)
	game.back_cam = lens
	var old_mode := TvCam.mode
	var stable := TvCam.steady
	TvCam.steady = true
	for h: float in [1.45, 1.78, 2.19]:
		var athlete := Athlete.new()
		athlete.spec = {"altura":h}
		game.back_ath.append(athlete)
	for m in TvCam.MODES.size():
		TvCam.mode = m
		for i in 3:
			game.t = [8.6, 6.0, 3.4][i]
			game._pod_cam()
			lens.step(1.0 / 60.0)
			var attr := lens.attributes as CameraAttributesPractical
			check(not attr.dof_blur_far_enabled and not attr.dof_blur_near_enabled, "nitidez na entrega de medalhas")
			var origin := Podium.spot(game.POD, i)
			var h := (game.back_ath[i] as Athlete).height()
			for fraction: float in [0.65, 1.02]:
				var at := lens.to_local(origin + Vector3(0, fraction * h, 0.20))
				var y := 0.5 - 0.5 * at.y / (-at.z * tan(deg_to_rad(lens.fov) * 0.5))
				check(at.z < 0.0 and y >= 0.12 and y <= 0.79, "rosto e medalha entre cabeçalho e placar")
			check(lens.mao == 0.0, "câmera estável na cerimônia")
	TvCam.mode = old_mode
	TvCam.steady = stable
	for athlete: Athlete in game.back_ath:
		athlete.free()
	lens.free()
	game.free()
