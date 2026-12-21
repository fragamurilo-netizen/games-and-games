extends Node
## Fotos das ações livres dentro do jogo: --tool=zoeira_shot --out=DIR --cenas=torta,grito,...
## Cenas: qualquer ação de zoeira.json, e "paleta", "ajuda", "guerra".
var g: Node


func _ready() -> void:
	var opt := {"empresa": "agencia", "out": "user://", "cenas": "torta", "q": "media"}
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(opt.out)
	seed(5)
	GameOptions.set_value("qualidade", opt.q)
	g = load("res://scripts/game.gd").new()
	add_child(g)
	g._start(opt.empresa)
	if g._menu != null:
		g._menu.hide()
	GameOptions.set_value("tutorial_ok", opt.cenas.contains("tutorial") == false)
	g.hud.set_speed(0)
	while g.sim.hour < 9.6:
		_event()
		g.sim.tick(0.5)
	g.hud.set_speed(0)
	var t0 := Time.get_ticks_msec()
	var near := _crowd()[0] as Employee
	while Time.get_ticks_msec() - t0 < 50000 and g.workers.values().any(func(w: Worker) -> bool: return w.emp.present() and w.emp.pos.distance_to(near.pos) < 3.5 and w.anim == null):
		await get_tree().process_frame
	print("corpos em ", Time.get_ticks_msec() - t0)
	for id: String in str(opt.cenas).split(","):
		await _scene(id, opt.out)
	get_tree().quit()


func _event() -> void:
	if not g.sim.pending_event.is_empty():
		g.sim.choose(0)
	g.hud._modal.visible = false


func _look(at: Vector3, dist: float, yaw: float, pitch := -16.0) -> void:
	g.rig.follow = null
	g.rig.target = at
	g.rig.yaw = deg_to_rad(yaw)
	g.rig.pitch = deg_to_rad(pitch)
	g.rig.distance = dist
	g.rig.snap()


func _photo(path: String) -> void:
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path.get_file())


func _scene(id: String, out: String) -> void:
	var s: OfficeSim = g.sim
	_event()
	var crowd := _crowd()
	var e: Employee = crowd[0]
	if id in ["paleta", "ajuda", "tutorial", "geral"]:
		_look(Vector3(16, 0.5, 12.5), 24.0 if id != "geral" else 34.0, -28.0, -48.0)
		if id == "paleta":
			g._select(e.id)
			g.play.toggle_palette()
		if id == "ajuda":
			g.coach.toggle_help()
		g.coach._show_step()
		await _photo("%s/%s.png" % [out, id])
		g.coach.sheet.hide()
		g.play.palette.hide()
		return
	var spot := e.pos + Vector3(1.2, 0, 0.9)
	s.boss.pos = spot
	s.boss.yaw = atan2(e.pos.x - spot.x, e.pos.z - spot.z)
	if id == "guerra":
		s.free.chaos = 99.0
	var act := "bolinha" if id == "guerra" else id
	var a: Dictionary = s.free.actions[act]
	var why: String = s.free.perform(act, "" if a.alvo == "nao" else e.id)
	if why != "":
		print(id, ": ", why)
	_look((spot + e.pos) * 0.5 + Vector3(0, 0.95, 0), 4.2 if id != "guerra" else 9.0, rad_to_deg(s.boss.yaw) + 105.0, -15.0 if id != "guerra" else -32.0)
	var wait := 0.9 if id != "guerra" else 6.0
	var n := 0
	# Segundos de cena: 1,5 minuto do jogo por segundo.
	for part in 2:
		var left := wait if part == 0 else 0.9
		while left > 0.0:
			s.tick(0.1)
			g.free_fx.sync(0.066)
			left -= 0.0667
			n += 1
			if n % 3 == 0:
				await get_tree().process_frame
		await _photo("%s/%s_%d.png" % [out, id, part])
	for i in 60:
		_event()
		s.tick(0.2)


## Quem está presente, começando pelo canto mais cheio.
func _crowd() -> Array:
	var s: OfficeSim = g.sim
	var crowd: Array = s.staff.filter(func(e: Employee) -> bool: return s.free.reachable(e))
	var near := func(a: Employee) -> int: return crowd.filter(func(o: Employee) -> bool: return o.pos.distance_to(a.pos) < 3.5).size()
	crowd.sort_custom(func(a: Employee, b: Employee) -> bool: return near.call(a) > near.call(b))
	return crowd
