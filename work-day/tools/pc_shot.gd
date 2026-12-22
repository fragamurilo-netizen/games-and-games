extends Node
## Fotos de quem usa o computador para outra coisa (use --fixed-fps 15):
## --tool=pc_shot --out=DIR --apps=rede,serie,... [--lado=frente|costas] [--empresa=] [--q=]
## --painel=1 fotografa o flagra com a interface; --painel=mesa, a parede de telas no PC da chefia.
var g: Node
var opt := {"empresa": "agencia", "out": "user://", "apps": "rede,serie,futebol,blocos", "q": "media", "lado": "frente", "painel": ""}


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
	while g.sim.hour < 10.4:
		if not g.sim.pending_event.is_empty():
			g.sim.choose(0)
		g.sim.tick(0.5)
	g.hud._modal.visible = false
	g.sim._next_check = INF
	g.hud._root.visible = opt.painel != ""
	var apps: PackedStringArray = str(opt.apps).split(",")
	var seated: Array = g.sim.staff.filter(func(e: Employee) -> bool: return g.sim.pcs.at_desk(e))
	if opt.painel == "mesa":
		await _desk(seated, apps)
	else:
		for i in apps.size():
			var e: Employee = seated[i % seated.size()]
			if opt.painel != "":
				await _caught(e, apps[i])
			else:
				await _one(e, apps[i])
	get_tree().quit()


func _shoot(file: String) -> void:
	get_viewport().disable_3d = false
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [opt.out, file])
	get_viewport().disable_3d = true


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


## A chefia chega de fininho e a interface mostra o que ela viu.
func _caught(e: Employee, app: String) -> void:
	var s: OfficeSim = g.sim
	e.act_left = 999.0
	e.estado.medo = 5.0
	s.boss.sentado = false
	s.boss.task = {}
	s.boss.pos = e.pos - s.pcs._fwd(e) * 2.4
	s.pcs.card = {}
	if app != "nada":
		s.pcs.open(e, app, 999.0)
		s.pcs.use[e.id].since = s.abs_min - 17.0
	g.hud.set_speed(1)
	g.peek.peek(e.id)
	var t0 := Time.get_ticks_msec()
	while g.workers[e.id].anim == null and Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
	await _wait(70)
	await _shoot("flagra_%s" % app)
	print("flagra ", app, " ", e.apelido, " ", s.pcs.card.get("mode", ""))
	var o: Array = s.pcs.options()
	if not o.is_empty():
		g.peek.choose(o[mini(1, o.size() - 1)].id)
		await _wait(26)
		await _shoot("flagra_%s_depois" % app)
	s.pcs.card = {}


func _desk(seated: Array, apps: PackedStringArray) -> void:
	var s: OfficeSim = g.sim
	for i in mini(apps.size(), seated.size()):
		s.pcs.open(seated[i], apps[i], 999.0)
	s.pcs.monitor(true, false)
	var chair := s.layout.slot_of_owner("mesa_chefe", "chefe")
	s.boss.pos = chair.approach
	g._open_desk(DeskInteractions.OWN_DESK)
	await _wait(4)
	g._desk_overlay._pick("Telas da equipe")
	await _wait(40)
	await _shoot("mesa_telas")
	g._desk_overlay._body.get_child(2)._poke(seated[0].id)
	await _wait(8)
	g._desk_overlay._scroll.scroll_vertical = 0
	await _shoot("mesa_recado")
	g._desk_overlay._scroll.scroll_vertical = 5000
	await _wait(4)
	await _shoot("mesa_rede")


func _one(e: Employee, app: String) -> void:
	var s: OfficeSim = g.sim
	var w: Worker = g.workers[e.id]
	s.boss.pos = e.pos + Vector3(0, 0, 30)
	s.pcs.ills.clear()
	if app == "virus":
		s.pcs.infect(e, "adulto")
	else:
		s.pcs.open(e, app, 999.0)
	e.act_left = 999.0
	var t0 := Time.get_ticks_msec()
	while w.anim == null and Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
	var fwd := s.pcs._fwd(e)
	var back: bool = opt.lado == "costas"
	g.rig.follow = null
	g.rig.target = e.pos + (fwd * 0.55 + Vector3(0, 1.02, 0) if back else Vector3(0, 1.02, 0))
	g.rig.yaw = atan2(fwd.x, fwd.z) + (PI + 0.35 if back else 0.95)
	g.rig.pitch = deg_to_rad(-14.0)
	g.rig.distance = 1.7 if back else 2.1
	g.rig.snap()
	g.hud.set_speed(1)
	for i in 60:
		await get_tree().process_frame
	g.hud.set_speed(0)
	get_viewport().disable_3d = false
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [opt.out, app, opt.lado])
	get_viewport().disable_3d = true
	print("foto ", app, " ", e.apelido)
