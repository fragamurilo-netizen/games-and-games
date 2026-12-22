extends Node
## Fotos de um conflito em cada fase (use --fixed-fps 15): --tool=briga_shot --out=DIR [--empresa=agencia] [--chefe=1] [--q=media]
var g: Node
var opt := {"empresa": "agencia", "out": "user://", "chefe": "0", "q": "media"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(opt.out)
	seed(5)
	GameOptions.set_value("tutorial_ok", true)
	GameOptions.set_value("qualidade", opt.q)
	get_viewport().disable_3d = true
	g = load("res://scripts/game.gd").new()
	add_child(g)
	g._start(opt.empresa)
	if g._menu != null:
		g._menu.hide()
	g.hud.set_speed(0)
	var s: OfficeSim = g.sim
	while s.hour < 10.1:
		_event()
		s.tick(0.25)
	g.hud.set_speed(0)
	var pick: Array = []
	for a: Employee in s.staff:
		for b: Employee in s.staff:
			if a != b and s.brawls.can(a) and s.brawls.can(b) and a.pos.distance_to(b.pos) < 12.0 and pick.is_empty():
				pick = [a, b]
	for e: Employee in pick:
		e.tracos.temperamento = 0.95
		e.tracos.empatia = 0.05
		e.estado.estresse = 90.0
	if opt.chefe == "1":
		s.boss.pos = s._spot_near(pick[0])
		s.brawls.against_boss(pick[0])
	else:
		s.brawls.provoke(pick[0], pick[1], "geladeira", 0.3)
		s.boss.pos = s._spot_near(pick[1]) + Vector3(1.2, 0, 1.2)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 70000 and g.workers.values().any(func(w: Worker) -> bool: return w.emp.present() and w.emp.pos.distance_to(pick[1].pos) < 6.0 and w.anim == null):
		await get_tree().process_frame
	print("corpos em ", Time.get_ticks_msec() - t0)
	g.hud.set_speed(1)
	var shots := {}
	var n := 0
	while n < 900 and shots.size() < 7:
		n += 1
		_event()
		await get_tree().process_frame
		var f: Dictionary = s.brawls.fight
		if f.is_empty():
			if n > 60:
				break
			continue
		var tag: String = f.stage
		if f.stage == "briga":
			tag = "briga%d" % mini(3, int(f.blows))
		if f.stage == "indo" or shots.has(tag):
			continue
		if tag == "bate_boca" and int(f.turn) < 2:
			continue
		var wait := 9 if f.stage == "bate_boca" else (7 if f.stage == "briga" else 12)
		shots[tag] = true
		for i in wait:
			await get_tree().process_frame
		await _photo(tag)
	get_tree().quit()


func _event() -> void:
	if not g.sim.pending_event.is_empty():
		g.sim.choose(0)
	g.hud._modal.visible = false


func _photo(tag: String) -> void:
	var s: OfficeSim = g.sim
	if s.brawls.fight.is_empty():
		return
	var a: Vector3 = s.brawls._at(s.brawls.fight.a)
	var b: Vector3 = s.brawls._at(s.brawls.fight.b)
	var d := b - a
	g.rig.follow = null
	g.rig.target = (a + b) * 0.5 + Vector3(0, 0.98, 0)
	g.rig.yaw = atan2(d.x, d.z) + deg_to_rad(82.0)
	g.rig.pitch = deg_to_rad(-12.0)
	g.rig.distance = 3.3
	g.rig.snap()
	get_viewport().disable_3d = false
	for i in 2:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [opt.out, tag])
	get_viewport().disable_3d = true
	print("foto ", tag, " ", Time.get_ticks_msec() / 1000, " ", s.brawls.fight.get("stage", ""), " ", s.brawls.fight.get("heat", 0))
