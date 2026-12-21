extends Node
## --headless -- --tool=street_test [--empresa=agencia]
## Em Vulkan, --out=/...png grava a chegada ao térreo em uma partida real.

var game: Node
var lift: OfficeLift
var checks := 0
var failed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("STREET_FAIL " + label)


func _ride(stop: int) -> bool:
	if not lift.request_board():
		return false
	for i in 160:
		lift.step(0.05,false)
		if lift.phase == OfficeLift.Phase.PAINEL:
			lift.request_destination(stop)
		if lift.phase == OfficeLift.Phase.LIVRE:
			return lift.floor_id == stop
	return false


func _walk(to: Vector3) -> bool:
	var view := lift.active_navigation()
	for i in 1500:
		lift.step(0.05,false)
		game.boss_w.position = view.boss.pos
		if not view.boss.moving:
			return (view.boss.pos as Vector3).distance_to(to) <= 0.12
	return false


func _run() -> void:
	var company := "agencia"
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--empresa="):
			company = arg.trim_prefix("--empresa=")
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(company)
	lift = game.lift
	var office: OfficeSim = game.sim
	office._next_check = INF
	game.hud.set_speed(0)
	game.boss_w.position = lift.hall_point()
	office.boss.pos = lift.hall_point()
	_check(_ride(OfficeLift.Stop.TERREO), "chegada")
	if lift._street == null or lift._street.points.size() != 9:
		_check(false,"nove destinos")
		_finish(company)
		return
	for i in 15:
		game._process(0.05)
	if out:
		for i in 80:
			game._process(0.045)
			await RenderingServer.frame_post_draw
			if i > 5 and not lift._street._scene.life.people.actors.any(func(person: Dictionary) -> bool: return person.job != null):
				break
		get_viewport().get_texture().get_image().save_png(out)
		for id: String in ["coffee","fountain"]:
			for action: Dictionary in lift._street.points:
				if action.id != id:
					continue
				lift.navigate_to(action.spot)
				_check(_walk(action.spot),"visitar "+id)
				_check(lift.use_street(),"acionar "+id)
				var cafe := id == "coffee"
				game.rig.pitch = deg_to_rad(-14 if cafe else -26)
				game.rig.yaw = deg_to_rad(-39 if cafe else 9)
				game.rig.look_at_point(action.spot+Vector3(0,1.27,-0.5) if cafe else Vector3(21,1.21,24.8),4.55 if cafe else 14.7)
				game.rig.snap()
				for frame in 26:
					game._process(0.043)
				for frame in 3:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out.get_basename()+"-"+id+".png")
		_finish(company)
		return
	var view := lift.active_navigation()
	var floor_: Node = lift._street
	_check(view.breaks == office.breaks and is_equal_approx(view.breaks.pace(),office.breaks.pace()),"ritmo de caminhada no térreo")
	var layout := view.layout
	var hall := lift.hall_point()
	var street: Node = floor_._scene.life
	for i in 1200:
		if not street.people.actors.any(func(actor: Dictionary) -> bool: return actor.job != null):
			break
		lift.step(0.016,false)
		await get_tree().process_frame
	_check(street.people.actors.all(func(actor: Dictionary) -> bool: return actor.anim != null), "corpos da rua")
	var initial: Vector3 = street.people.actors.back().node.position
	var start := Time.get_ticks_usec()
	for i in 180:
		street.advance(1.0/60,hall)
	print("STREET_CPU_US ",(Time.get_ticks_usec()-start)/180.0)
	_check(initial.distance_to(street.people.actors.back().node.position) > 2.5,"pedestre anda")
	for x: int in [6,21,36,13,29]:
		_check(layout.nav.is_point_solid(layout.to_cell(Vector3(x,0,16))) == (x in [13,29]),"faixa %d" % x)
	var car: Node3D = floor_._scene._traffic._cars[0].node
	var original := car.position
	lift.step(0.2,true)
	_check(original == car.position, "trânsito parado durante modal")
	lift.step(0.2,false)
	_check(original != car.position, "trânsito em movimento")
	var e: Employee = office.staff[0]
	e.status = "presente"
	for entry: Dictionary in floor_.points:
		var target: Vector3 = entry.spot
		var path := layout.nav.get_id_path(layout.to_cell(hall),layout.to_cell(target))
		_check(not path.is_empty(),"rota " + entry.id)
		if entry.id == "coffee":
			_check(lift.street_click(game.rig.cam.unproject_position(entry.box.get_center())), "clique na vitrine")
		else:
			lift.navigate_to(target)
		_check(_walk(target),"caminhada " + entry.id)
		lift.step(0.04,false)
		if entry.id == "coffee":
			_check(is_equal_approx(game.rig.distance,5.0), "enquadrar o balcão ao chegar")
		var money := office.money
		if entry.id == "fruit":
			office.money = 1
			lift.use_street()
			_check(office.money == 1 and not floor_.visits.has("fruit"),"sem crédito")
			office.money = money
		_check(lift.use_street(),"interação " + entry.id)
		_check(office.has_meta("street_visit_" + entry.id),"memória " + entry.id)
		var life: Node = floor_._scene.life
		_check(life.current == entry.id, "reação " + entry.id)
		var stamp: float = life._clock
		lift.step(0.23,true)
		_check(life._clock == stamp,"reação congela no modal")
		lift.step(0.3,false)
		if life._pieces.has(entry.id):
			_check(life._pieces[entry.id][0].node.visible,"adereço visível " + entry.id)
		for i in 55:
			lift.step(0.05,false)
		_check(not view.boss.sentado,"levantar " + entry.id)
		if entry.id == "fountain":
			var mood := Campanha.need("humor")
			_check(lift.use_street() and life._effect_time == 0 and mood == Campanha.need("humor"),"reprise sem duplicar efeito")
		if entry.id == "fruit":
			lift.use_street()
			_check(office.money == money-48,"cobrança única")
	lift.request_access()
	_check(_walk(hall),"retorno ao elevador")
	_check(_ride(OfficeLift.Stop.ESCRITORIO),"viagem de volta")
	_check(game.sim == office and game.boss_w.sim == office and lift.active_navigation() == office,"partida preservada")
	_check(not floor_._scene._piano.playing,"o piano não segue a chefia até o escritório")
	_finish(company)


func _finish(company: String) -> void:
	game.queue_free()
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		# Na simulação acelerada a thread de áudio ainda precisa encerrar o último buffer.
		await get_tree().create_timer(0.12, true, false, true).timeout
	else:
		Mats._cache.clear()
		Mats._maps.clear()
		await RenderingServer.frame_post_draw
	print("STREET_REPORT ",company," checks ",checks," failed ",failed)
	get_tree().quit(1 if failed else 0)
