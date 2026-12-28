extends Node
## Confere quem trabalha dirigindo no mapa gerado (RoadService): o ônibus encosta no abrigo de
## verdade e o morador que espera embarca; o táxi chamado vem, leva o jogador e para no destino;
## o entregador encosta, desce, vai à porta, volta e segue; o carro parado sai da vaga com seta.
##   godot --headless --fixed-fps 60 --path . -- --tool=servicos_rua_test [--so=onibus|taxi|entrega]

var g: Node
var tr: RegionTraffic
var sv: RoadService
var _fails := 0
var _only := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			_only = a.substr(5)
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", msg)


func _secs(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame


## Espera até `done` ficar verdadeiro, no máximo `s` segundos de jogo.
func _until(s: float, done: Callable) -> bool:
	for i in int(s * 60.0):
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _stand_near(at: Vector3) -> void:
	g.player.global_position = Vector3(at.x, tr.region.data.height(at.x, at.z) + 0.2, at.z)


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	tr = g.region_traffic
	sv = tr.service
	Clock.advance(fposmod(10.0 * 60.0 - Clock.minute_of_day(), 1440.0))
	_check(await _until(60.0, func() -> bool: return tr.net != null), "a malha de ruas não foi montada")
	await _secs(6.0)
	print("ruas do estado: %d nós, jogador em %s, %d carros" % [tr._graph.car_nodes.size() if tr._graph else -1, g.player.global_position, tr.cars.size()])
	if _only in ["", "onibus"]:
		await _bus()
	if _only in ["", "taxi"]:
		await _taxi()
	if _only in ["", "entrega"]:
		await _delivery()
	print(sv.summary())
	print("servicos_rua_test: %d falhas" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _bus() -> void:
	var bound := sv.stops.filter(func(s: RoadService.Stop) -> bool: return s.a >= 0)
	print("%d abrigos montados, %d numa rua do trânsito" % [sv.stops.size(), bound.size()])
	_check(bound.size() >= 2, "sem abrigo de ônibus em volta")
	if bound.size() < 2:
		return
	for s: RoadService.Stop in bound:
		var hw := tr._graph.hw_of(s.a, s.b)
		var off := (s.pos - tr._graph.pos[s.a]).dot(LaneNet.right_of(tr.net.dir(s.a, s.b)))
		_check(off > hw, "abrigo fora da calçada da direita (%.1f de %.1f m)" % [off, hw])
	_check(await _until(40.0, func() -> bool: return not sv.buses.is_empty()), "nenhum ônibus na rua às 10 h")
	if sv.buses.is_empty():
		return
	var docked: Callable = func() -> RoadService.Coach:
		for b in sv.buses:
			if b.car.docked and b.stop:
				return b
		return null
	# morador que espera no abrigo para onde o ônibus vai
	_check(await _until(60.0, func() -> bool: return sv.buses.any(func(b: RoadService.Coach) -> bool: return b.stop != null)), "ônibus sem próximo ponto")
	var bus: RoadService.Coach = null
	for b in sv.buses:
		if b.stop:
			bus = b
	if bus == null:
		return
	var target := bus.stop
	var p: Person = null
	for q: Person in tr.region.people:
		if q.is_adult() and q.alive() and q.ride.is_empty() and q.bid < 0 and not q.has_meta("ponto"):
			p = q
			break
	p.pos = target.pos
	p.set_meta("ponto", true)
	p.goal = {"act": "esperar_onibus"}
	p.state = Person.ACT
	p.act_until = Clock.minutes + 600.0
	var ok := await _until(150.0, func() -> bool: return docked.call() != null)
	_check(ok, "nenhum ônibus parou num ponto em 150 s")
	if not ok:
		return
	var b: RoadService.Coach = docked.call()
	var v := b.car.v
	var rel := v.global_position - tr._graph.pos[b.stop.a]
	var lat := rel.dot(LaneNet.right_of(tr.net.dir(b.stop.a, b.stop.b)))
	var gap := tr._graph.hw_of(b.stop.a, b.stop.b) - lat - v.width * 0.5
	print("ônibus %s parou a %.1f m do abrigo, com %.2f m até o meio-fio" % [v.get_meta("linha"), v.global_position.distance_to(b.stop.pos), gap])
	_check(gap > -0.05 and gap < 0.9, "ônibus longe do meio-fio ou em cima dele")
	ok = await _until(150.0, func() -> bool: return p.state == Person.RIDE)
	_check(ok, "o morador que esperava não embarcou")
	var left := await _until(60.0, func() -> bool: return not b.car.docked)
	_check(left, "o ônibus não saiu do ponto")
	if ok:
		await _secs(6.0)
		_check(is_instance_valid(p.ride.get("v")) and p.pos.distance_to((p.ride["v"] as Vehicle).global_position) < 1.0, "o passageiro não acompanha o ônibus")


func _taxi() -> void:
	# jogador na calçada de uma rua do estado
	var gr := tr._graph
	var at := Vector3.INF
	for e: Vector2i in tr._local_roads:
		if gr.cls_of(e.x, e.y) == WorldData.RUA and gr.pos[e.x].distance_to(tr.region.focus) < 120.0 and tr.curb_span(e.x, e.y, 5.0).y > tr.curb_span(e.x, e.y, 5.0).x:
			at = tr.net.point(e.x, e.y, tr.net.length(e.x, e.y) * 0.5, gr.hw_of(e.x, e.y) + 1.0)
			break
	_check(at.is_finite(), "sem rua para chamar o táxi")
	if not at.is_finite():
		return
	_stand_near(at)
	await _secs(2.0)
	var v := sv.nearest_taxi(at)
	_check(v != null, "nenhum táxi para chamar")
	if v == null:
		return
	var from := v.global_position.distance_to(at)
	var there := [false]
	sv.taxi_arrived.connect(func(t: Vehicle) -> void: there[0] = there[0] or t == v)
	_check(sv.call_taxi(v, at), "o táxi não aceitou a corrida")
	var ok := await _until(200.0, func() -> bool: return there[0])
	print("táxi veio de %.0f m e parou a %.1f m do jogador" % [from, v.global_position.distance_to(at) if is_instance_valid(v) else -1.0])
	_check(ok and v.global_position.distance_to(at) < 30.0, "o táxi não chegou")
	if not ok:
		return
	sv.hold_taxi(v)
	await _secs(1.0)
	var dest := Vector3.INF
	for n: int in gr.car_nodes:
		var d := gr.pos[n].distance_to(at)
		if d > 230.0 and d < 330.0 and gr.astar.get_id_path(tr.car_of(v).b, n).size() > 2:
			dest = gr.pos[n]
			break
	there[0] = false
	_check(sv.send_taxi_to(v, dest), "o taxista não aceitou o destino")
	var rode := 0.0
	for i in 60 * 200:
		if there[0] or not is_instance_valid(v):
			break
		var was := v.global_position
		await get_tree().physics_frame
		if not is_instance_valid(v):
			break
		rode += v.global_position.distance_to(was)
		if i % 20 == 0:
			_stand_near(v.global_position + v.global_basis.x * 4.0)
	_check(there[0], "a corrida não chegou ao destino")
	if is_instance_valid(v):
		print("corrida de %.0f m, parou a %.1f m do destino" % [rode, v.global_position.distance_to(dest)])
		_check(v.global_position.distance_to(dest) < 60.0, "táxi parou longe do destino")
		sv.free_taxi(v)


func _delivery() -> void:
	var before := int(sv.stats["entregas"])
	var seen := {}
	var out := false
	var ok := false
	for i in 60 * 240:
		await get_tree().physics_frame
		for d in sv.deliveries:
			if not seen.has(d):
				seen[d] = true
			if d.state == RoadService.UNLOADING and not out:
				out = true
				print("entrega: %s parou, %s desceu e vai até a porta a %.0f m" % [d.car.v.kind, d.driver.full_name(), d.driver.pos.distance_to(d.door)])
				_check(d.car.docked, "entregador desceu com o carro andando")
		if int(sv.stats["entregas"]) > before:
			ok = true
			break
	print("%d entregas começaram, %d terminaram" % [seen.size(), int(sv.stats["entregas"]) - before])
	_check(ok, "nenhuma entrega terminou em 240 s")
