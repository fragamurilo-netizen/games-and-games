extends Node
## bash tools/run.sh arena24_test
## bash tools/run.sh --foto arena24_test --ev=fut_m,basq_m --sede=1,2,3,4 --out=C:/temp
## --hora=dia|tarde|noite escolhe o horário. Cada captura usa uma câmera fixa para comparar as sedes.
var checks := 0
var errors := 0
var after_build := {}


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("Arena: " + message)


func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			args[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	Save.dry = true
	# A altura da cadeira se soma ao piso da plataforma ou da lateral.
	var ringside := Build.new()
	var base := Props.xf(Vector3(5.0,0.70,1.60),-90.0)
	var seat := Props.chair(ringside,base)
	_check(is_equal_approx(seat.origin.y + 0.03,base.origin.y + 0.48),"oficial fora do assento")
	var sideline := Props.table(ringside,base,1.3,{"mon":0})
	_check(sideline.size() == 1 and is_equal_approx(sideline[0].origin.y,seat.origin.y),"altura do juiz de mesa")
	var photos := args.has("out") and DisplayServer.get_name() != "headless"
	Cast.stub = not photos
	Sport.draw_anim = photos
	Gfx.apply(int(args.get("q", 2 if photos else 0)))
	var ev := Roster.event("fut_m")
	_check(Lugares.resolve(ev, 0) == Lugares.PASADENA, "sede padrão do futebol")
	_check(Lugares.resolve(Roster.event("50livre"), 0) == Lugares.COAST, "sede automática da piscina")
	_check(Lugares.resolve(ev, -1) == Lugares.resolve(ev, 0), "opção inválida")
	_check(Lugares.resolve(ev, 5) == 0, "arquitetura clássica")
	_check(Lugares.ARENAS.size() == 6, "ordem das opções de sede")
	var names := {}
	for index in range(1, 5):
		_check(not names.has(Lugares.SIGNS[index]), "nome da sede repetido")
		names[Lugares.SIGNS[index]] = true
		var options := {"seed": 6}
		var stand := Lugares.stands(index, options)
		_check(options.size() == 1 and stand.seed == 6, "alterou o chamador")
		_check(stand.cobertura == (index == Lugares.TOKYO), "anel duplo da baía")
		_check(Lugares.resolve(Roster.event("basq_f"), index) == index, "basquete feminino")
	var grass_before := FieldWeather.surface(Grass.pitch(78), 0.45)
	for id in str(args.get("ev", "fut_m,basq_m")).split(",", false):
		for site in str(args.get("sede", "1,2,3,4")).split(",", false):
			await _mount(id, int(site), str(args.get("out", "")) if photos else "", str(args.get("hora", "dia")))
			_check(FieldWeather.surface(Grass.pitch(78), 0.45).is_equal_approx(grass_before), "a sede mudou a física")
	print("Arenas 2.4: %d verificações, %d falhas" % [checks, errors])
	get_tree().quit(1 if errors else 0)


func _mount(id: String, site: int, out: String, hour: String) -> void:
	Save.d["opcoes"]["sede_3d"] = site
	var ev := Roster.event(id).duplicate(true)
	if not ev.has("p"):
		ev["p"] = {}
	ev["p"]["hora"] = hour
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.visible = false
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	var label := "%s_%s" % [site, id]
	if not after_build.has(id):
		after_build[id] = s.rng.state
	_check(s.rng.state == after_build[id], label + " consumiu o gerador aleatório da partida")
	var expected := Lugares.resolve(ev, site)
	_check(Lugares.site_of(s) == expected, label + " sede ausente")
	var field := Lugares.familia(ev) in ["futebol", "hoquei", "lacrosse"]
	_check(Lugares.site_of(s, true) == (expected if field else 0), label + " tipo incorreto")
	if field and expected > 0:
		_check(s.has_node("Alameda"), label + " sem entorno")
		_check(s.has_node("Horizonte") == (expected in [Lugares.COAST, Lugares.TOKYO]), label + " marco urbano")
	elif not field:
		var roof := s.find_child("Pavilhao", true, false)
		_check(roof != null, label + " sem cobertura")
		if roof != null and expected > 0:
			_check(roof.get_meta("arena_roof") == ["", "espacial", "arco", "forro", "arco"][expected], label + " cobertura incorreta")
			if id == "50livre":
				_check(roof.get_meta("arena_plan") == "aquatico", label + " perdeu as paredes livres")
	if not out.is_empty():
		Ctl.clear()
		Ctl.bot_on = true
		for i in 12:
			s.step(1.0 / 60.0)
		_check(not s.find_children("*", "Label3D", true, false).is_empty(), label + " faltam placas")
		var cam := Camera3D.new()
		s.add_child(cam)
		cam.make_current()
		cam.fov = 53.0
		cam.far = 2400.0
		if field:
			cam.position = Vector3(18, 11, 53)
			cam.look_at(Vector3(-5, 6, -12))
		else:
			# Elevar a lente para incluir o placar suspenso sem encobrir
			# o círculo central com a tabela mais próxima da câmera.
			cam.position = Vector3(5, 4.6, 17)
			cam.look_at(Vector3(-3, 8.2, -4))
		await _capture(out.path_join(label + ".jpg"))
		if field:
			cam.position = Vector3(10, 0.64, 27)
			cam.look_at(Vector3(-2, 1.72, 5))
			cam.fov = 46.0
			await _capture(out.path_join(label + "_solo.jpg"))
	print("Montada ", label)
	s.queue_free()
	hud.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _capture(path: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_jpg(path, 0.95) == OK, path)
