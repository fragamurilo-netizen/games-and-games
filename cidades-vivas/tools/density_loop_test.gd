extends Node
## Compara o circuito Orla–Gaivotas pelo mesmo motor da partida.
## godot --headless --path . -- --tool=density_loop_test [--base]

const AREA := Rect2(-27.4, -119.4, 56.8, 141.1)
const PLAZA := Vector3(1.0, 0.0, -80.0)
const GATEWAYS := [Vector3(4.0, 0.0, 42.0), Vector3(1.0, 0.0, -55.0),
	PLAZA, Vector3(1.0, 0.0, -115.0), Vector3(27.5, 0.0, -115.0),
	Vector3(27.5, 0.0, -55.0), Vector3(27.5, 0.0, 18.0), Vector3(37.5, 0.0, 41.0),
	Vector3(4.0, 0.0, 42.0)]
const VENUES := ["feira_iracema", "cafe_gaivotas", "sala_jogos_gaivotas", "sala_leitura_gaivotas"]

var g: Node
var bad := 0
var baseline := false
var saw := {}
var visited := {}


func _ready() -> void:
	_run.call_deferred()


func _check(o: bool, txt: String) -> void:
	if not o:
		push_error(txt)
		bad += 1


func _run() -> void:
	baseline = "--base" in OS.get_cmdline_user_args()
	var main := get_parent()
	main.call("start_game")
	var start := Time.get_ticks_msec()
	while g == null or not bool(g.get("built")):
		await get_tree().process_frame
		g = main.get_node_or_null("Jogo")
		if Time.get_ticks_msec() - start > 90000:
			_check(false, "partida não abriu")
			get_tree().quit(1)
			return
	Clock.paused = true
	var nav: Nav = g.nav
	var index: WorldIndex = g.city.index
	var places := {}
	for b: Building in index.buildings:
		if b == null or b.kind not in ["comercio", "lazer", "servico"] or not _in_area(b.world_xf().origin):
			continue
		places[b.bid] = b
	var objs := {}
	for r: Dictionary in index.objects:
		if (int(r["building"]) in places or int(r["building"]) == -1 and _in_area(r["pos"])) and not (r["slots"] as Array).is_empty():
			objs[r["uid"]] = r
	await get_tree().physics_frame
	var t0 := Time.get_ticks_usec()
	var walked := 0.0
	for j in GATEWAYS.size() - 1:
		var arc := _path(nav, GATEWAYS[j], GATEWAYS[j + 1])
		_check(not arc.is_empty(), "circuito interrompido no trecho %d" % j)
		for i in range(1, arc.size()):
			walked += arc[i - 1].distance_to(arc[i])
	var d_count := 0
	var new_doors := 0
	for b: Building in places.values():
		var door_mapped := not b.plan.main_doors.is_empty() and not _path(nav, PLAZA, b.entrance_world).is_empty() and not _path(nav, b.entrance_world, b.entrance_inside).is_empty()
		d_count += int(door_mapped)
		if String(b.def.get("id", "")) in VENUES:
			new_doors += 1
			_check(b.plan.errors.is_empty() and door_mapped, "%s: rota para porta sem conexão" % b.display_name)
			_check(_link_works(b), "%s: a ligação não passa pela abertura física" % b.display_name)
	_check(baseline or new_doors == VENUES.size(), "destinos novos não foram todos montados")
	var actions := {}
	var targets := 0
	for o: Dictionary in objs.values():
		var usable := false
		for s: Dictionary in o["slots"]:
			if s["role"] != "funcionario" and not _path(nav, PLAZA, s["approach"]).is_empty():
				usable = true
				break
		if usable:
			targets += 1
			for a: String in o["activities"]:
				actions[a] = true
	print("CIRCUITO %.0f m ida e volta pela praça · %d destinos · %d portas ligadas · %d objetos alcançáveis com uso · %d tipos de atividade · sondagem %.1f ms" % [
		walked, places.size(), d_count, targets, actions.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	print("CARGA DA PARTIDA cidade=%d ms, navegação=%d ms · %d moradores na fatia" % [
		int(g.stage_ms.get("cidade", 0)), int(g.stage_ms.get("navegacao", 0)), g.sim.people.size()])
	_simulate(places, objs)
	if not baseline:
		for id: String in VENUES:
			_check(saw.has(id), "nenhum NPC ativo na amostra de %s" % id)
			_check(bool(visited.get(id, false)), "nenhum uso acionado com E em %s" % id)
		_check(bool(visited.get("feira_fechada", false)), "autoatendimento vendeu fora do horário")
	print("RESULTADO %d falhas" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _in_area(p: Vector3) -> bool:
	return AREA.has_point(Vector2(p.x, p.z))


func _path(nav: Nav, a: Vector3, b: Vector3) -> PackedVector2Array:
	var start := nav.cell_of(a)
	var end := nav.cell_of(b)
	if not nav.in_grid(start) or not nav.in_grid(end) or nav.grid.is_point_solid(start) or nav.grid.is_point_solid(end):
		return PackedVector2Array()
	return nav.grid.get_point_path(start, end, false)


func _link_works(b: Building) -> bool:
	var p: Player = g.player
	var s := p.get_world_3d().direct_space_state
	var axis := Vector3.UP * 1.05
	var a := b.entrance_world + axis
	var z := b.entrance_inside + axis
	var r := PhysicsRayQueryParameters3D.create(a, z, 1 | Door.LAYER_DOOR)
	return s.intersect_ray(r).is_empty() and bool(b.locate(b.entrance_inside + Vector3.UP * 0.3)["inside"])


func _simulate(places: Dictionary, objs: Dictionary) -> void:
	var sim: SimWorld = g.sim
	Clock.minutes = 6.0 * 60.0
	Clock.boost = 15.0
	var times: Array[float] = []
	for i in 960:
		Clock.advance(1.0)
		var t := Time.get_ticks_usec()
		sim._process(0.06)
		times.append((Time.get_ticks_usec() - t) / 1000.0)
		# Nenhum NPC perde seu lugar para o teste. Experimenta quando uma vaga se libera.
		if not baseline and Clock.in_window(Clock.hour_f(), 17.0, 21.5) and (i + 1) % 15 == 0 and not visited.get("sala_jogos_gaivotas", false):
			_play(places, "sala_jogos_gaivotas", "sinuca_lacerda", "usar", false)
		if Clock.hour() in [9, 13, 19, 21] and int(Clock.minute_of_day()) % 60 == 30:
			_sample(sim, places, objs)
			if not baseline:
				match Clock.hour():
					9:
						_play(places, "feira_iracema", "caixa_autoatendimento", "comprar")
						_play(places, "cafe_gaivotas", "balcao_cafe_gaivotas", "balcao")
						_play(places, "sala_leitura_gaivotas", "poltrona", "usar")
						var yard := Vector3(19.5, 0.0, -74.9)
						var played := false
						for o: Dictionary in g.city.index.near(yard, 1.0):
							if o["def"] == "barras_exercicio":
								played = _use_from("Praça das Gaivotas", PLAZA, o, "usar")
						_check(played, "barras da praça não funcionaram com E")
					19:
						_play(places, "feira_iracema", "caixa_autoatendimento", "fechado")
					21:
						if not visited.get("sala_jogos_gaivotas", false):
							_play(places, "sala_jogos_gaivotas", "mesa_bar", "usar")
	times.sort()
	print("SIMULAÇÃO 960 passos iguais, média %.2f ms, p95 %.2f ms" % [
		float(times.reduce(func(a: float, b: float) -> float: return a + b, 0.0)) / times.size(), times[int(times.size() * 0.95)]])
	Clock.boost = 1.0


func _sample(sim: SimWorld, places: Dictionary, objs: Dictionary) -> void:
	var live := {}
	var workers := 0
	var acts: Dictionary = {}
	var open := {}
	var new := {}
	for b: Building in places.values():
		if b.is_open_at(Clock.hour_f(), Clock.weekday()):
			open[b.bid] = true
	for o: Dictionary in objs.values():
		for s: Dictionary in o["slots"]:
			var uid := int(s["user"])
			if uid < 0 or sim.people[uid].state != Person.ACT:
				continue
			var p: Person = sim.people[uid]
			if not _in_area(p.pos):
				continue
			live[p.id] = p
			var a := String(p.goal.get("act", ""))
			acts[a] = int(acts.get(a, 0)) + 1
			if s["role"] == "funcionario":
				workers += 1
			var b: Building = places.get(o["building"])
			if b and open.has(b.bid):
				var id := String(b.def.get("id", ""))
				if id in VENUES:
					new[id] = int(new.get(id, 0)) + 1
	saw.merge(new, true)
	print("%s · %d estabelecimentos abertos · %d pessoas em atividade, %d funcionários · usos %s · novas fachadas %s" % [
		Clock.hhmm(), open.size(), live.size(), workers, str(acts), str(new)])


func _play(places: Dictionary, id: String, wanted: String, kind: String, required := true) -> void:
	var b: Building
	for place: Building in places.values():
		if place.def.get("id", "") == id:
			b = place
			break
	if b == null:
		return
	var any := false
	for uid: int in b.object_uids:
		var o: Dictionary = g.city.index.objects[uid]
		if o["def"] == wanted and _use_from(b.display_name, b.entrance_inside, o, kind):
			any = true
			break
	visited["feira_fechada" if kind == "fechado" else id] = any
	if required:
		_check(any, "%s: não acionou %s" % [id, kind])


func _use_from(label: String, start: Vector3, o: Dictionary, kind: String) -> bool:
	var pl: Player = g.player
	var nav: Nav = g.nav
	var from := pl.global_position
	var boost := Clock.boost
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_E
	var any := false
	for s: Dictionary in o["slots"]:
		if s["role"] == "funcionario" or (kind == "usar" and s["user"] != -1):
			continue
		var at: Vector3 = s["approach"]
		if _path(nav, start, at).is_empty():
			continue
		# Usa o mesmo seletor de interação do jogador, na posição indicada pela rota.
		pl.global_position = at
		pl._update_prompt()
		var money := Game.money
		var bag := pl.bag.size()
		var selected := pl.prompt
		if kind == "fechado" and selected == "Fechado agora":
			pl._unhandled_input(key)
			any = Game.money == money and pl.bag.size() == bag
		elif kind == "comprar" and selected.begins_with("E  Pagar"):
			pl._unhandled_input(key)
			any = Game.money < money and pl.bag.size() == bag + 1
		elif kind == "balcao" and selected.begins_with("E  Comprar"):
			pl._unhandled_input(key)
			any = Game.money < money
		elif kind == "usar" and selected.begins_with("E  "):
			pl._unhandled_input(key)
			any = pl.mode == Player.USE and pl._use_obj == int(o["uid"])
			if pl.mode == Player.USE:
				pl._stop_use()
		if any:
			print("%s · %s confirma %s no jogo" % [Clock.hhmm(), label, selected])
			break
	pl.global_position = from
	Clock.boost = boost
	return any
