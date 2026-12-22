extends Node
## Teleporte pelo mapa: vários pontos distantes, chão válido, célula carregada, sem cair no vazio
## e sem ficar dirigindo ou dentro de um prédio. Também confere o botão e o modo "clique no destino".
##   godot --headless --path . -- --tool=teleport_test

var g: Node
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	printerr("FALHA: " + msg)


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _spot(group: String, nome: String) -> Vector2:
	var meta: Dictionary = g.costa.data.meta
	for c in meta[group]:
		if String(c["nome"]) == nome:
			var a: Array = c["c"]
			return Vector2(float(a[0]), float(a[1]))
	_fail("não achei %s em %s" % [nome, group])
	return Vector2.ZERO


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	if g.costa == null or not g.costa.ready_ok or g.state_map == null or g.player == null:
		_fail("partida sem mapa ou jogador")
		_finish()
		return
	print("partida em %d ms" % (Time.get_ticks_msec() - t0))
	await _frames(8)
	_check_button()
	var centro := _spot("cidades", "Porto Aurora")
	var morro := _spot("bairros", "Morro do Farol")
	var costa := _spot("bairros", "Orla da Aurora")
	var rural := _spot("cidades", "Capim-Santo")
	var serra := _spot("cidades", "Porto Aurora")
	await _from_inside(centro)
	await _from_vehicle(morro)
	await _go("costa", costa, 180.0)
	await _go("rural", rural, 120.0)
	await _go("fatia", Vector2(30.0, -40.0), 40.0)
	await _from_water()
	await _from_map(serra)
	_finish()


func _finish() -> void:
	if _fails > 0:
		printerr("%d falha(s) no teleporte" % _fails)
		get_tree().quit(1)
	else:
		print("teleporte: ok")
		get_tree().quit(0)


func _check_button() -> void:
	var sm: StateMap = g.state_map
	sm.open()
	var btn := sm.get_node_or_null("Teleportar") as Button
	if btn == null or btn.text != "Teleportar":
		_fail("botão Teleportar não está na tela do mapa")
	elif not btn.visible:
		_fail("botão Teleportar está escondido")
	sm.press_teleport()
	if not sm.teleport_armed:
		_fail("Teleportar sem destino não armou o clique no mapa")
	elif not sm.destination_text().to_lower().contains("clique"):
		_fail("falta a indicação do modo teleporte: " + sm.destination_text())
	sm.press_teleport()
	if sm.teleport_armed:
		_fail("o segundo clique no botão não cancelou o modo")
	sm.center = _spot("cidades", "Capim-Santo")
	sm.zoom = 0.08
	sm._map_click(sm._to_screen(sm.center))
	if not sm.destination_text().contains("Capim-Santo"):
		_fail("clique no nome da cidade não marcou o destino: " + sm.destination_text())
	sm.close()
	if sm.visible or get_tree().paused:
		_fail("o mapa não fechou depois do teste do botão")


func _from_inside(xz: Vector2) -> void:
	var inside := _room_point()
	if inside == Vector3.INF:
		_fail("não achei um cômodo para sair antes do teleporte")
		await _go("centro", xz, 100.0)
		return
	var host: Building = g.city.index.building_at(inside)["building"]
	g.player.global_position = inside
	g.player.mode = Player.USE
	g._update_cut()
	if g._cut == null:
		_fail("o recorte do interior não ligou")
	await _go("centro", xz, 100.0)
	if g._cut != null:
		_fail("continuou dentro do prédio depois do teleporte")
	var back: Dictionary = g.city.index.building_at(g.player.global_position + Vector3(0, 0.4, 0))
	if host != null and back["building"] == host and bool(back["inside"]):
		_fail("o jogador ficou no mesmo prédio")
	if g.player.mode != Player.FOOT:
		_fail("não saiu do móvel ao teleportar")


func _room_point() -> Vector3:
	for b: Building in g.city.buildings:
		var pln: Plan = b.plan
		if pln == null or pln.floors.is_empty() or pln.w < 2 or pln.d < 2:
			continue
		var spots: Array[Vector2i] = [
			Vector2i(int(pln.w / 2), int(pln.d / 2)),
			Vector2i(1, 1),
			Vector2i(pln.w - 2, pln.d - 2),
		]
		for c: Vector2i in spots:
			if pln.kind(0, c.x, c.y) != Plan.ROOM:
				continue
			var local := pln.cell_center(c.x, c.y)
			local.y = pln.floor_y(0) + 0.4
			var wp: Vector3 = b.world_xf() * local
			var info: Dictionary = g.city.index.building_at(wp)
			if info["building"] == b and bool(info["inside"]):
				return wp
	return Vector3.INF


func _from_vehicle(xz: Vector2) -> void:
	var car: Vehicle = null
	for v in g.traffic.parked:
		var vv := v as Vehicle
		if is_instance_valid(vv) and vv.parts != null and String(vv.def.get("classe", "")) == "carro":
			car = vv
			break
	if car == null:
		_fail("não achei um carro estacionado para sair antes do teleporte")
	else:
		g.player.vehicle = car
		g.player.mode = Player.DRIVE
		g.player.body.visible = false
		car.set_mode(Vehicle.PLAYER)
	await _go("morro", xz, 120.0)
	if g.player.mode != Player.FOOT or g.player.vehicle != null:
		_fail("continuou no veículo depois do teleporte")
	elif not g.player.body.visible:
		_fail("o corpo sumiu depois de sair do carro")
	if car != null and car.mode == Vehicle.PLAYER:
		_fail("o carro ficou marcado como se o jogador ainda dirigisse")


func _from_water() -> void:
	var coast := _spot("bairros", "Orla da Aurora")
	var wet := Vector2.INF
	for dist: float in [500.0, 900.0, 1500.0, 2500.0, 4000.0]:
		for i in 10:
			var ang := TAU * float(i) / 10.0
			var p := coast + Vector2(cos(ang), sin(ang)) * dist
			if g.costa.data.is_water(p.x, p.y):
				wet = p
				break
		if wet != Vector2.INF:
			break
	if wet == Vector2.INF:
		_fail("não achei um ponto no mar para o teleporte evitar")
		return
	await _go("mar", wet, 2200.0)
	var pl: Player = g.player
	var sea: float = g.costa.data.sea_level
	if g.costa.data.is_water(pl.global_position.x, pl.global_position.z) and pl.global_position.y < sea + 0.8:
		_fail("nasceu na água (y %.2f, mar %.2f)" % [pl.global_position.y, sea])


func _from_map(xz: Vector2) -> void:
	var sm: StateMap = g.state_map
	var before: Vector3 = g.player.global_position
	sm.open()
	sm.mark_world(xz)
	if sm.pin_world() != xz:
		_fail("o mapa não guardou o destino")
	var txt := sm.destination_text()
	if not (txt.contains("m") or txt.contains("km")) or txt.to_lower().contains("clique no mapa para marcar"):
		_fail("indicação do destino pouco clara: " + txt)
	else:
		print("indicação: ", txt)
	if not sm.confirm_teleport():
		_fail("Teleportar com destino marcado não levou")
	if sm.visible or get_tree().paused:
		_fail("o mapa não fechou depois do teleporte")
	await _frames(24)
	_check_land("mapa", xz, 140.0)
	if g.player.global_position.distance_to(before) < 400.0:
		_fail("o botão não moveu o jogador")
	if g.camera.target != g.player:
		_fail("a câmera não voltou para o jogador")
	# modo "botão e depois o clique"
	sm.open()
	sm.press_teleport()
	if not sm.teleport_armed:
		_fail("não deu para armar o teleporte de novo")
	sm.click_world(xz + Vector2(40.0, -25.0))
	if sm.visible or get_tree().paused:
		_fail("o clique no destino não fechou o mapa")
	await _frames(20)
	_check_land("clique", xz + Vector2(40.0, -25.0), 160.0)
	if g.camera.target != g.player or g.player.mode != Player.FOOT:
		_fail("controles não voltaram depois do clique no mapa")


func _go(tag: String, xz: Vector2, max_shift: float) -> void:
	if get_tree().paused:
		_fail("%s: o jogo estava pausado" % tag)
		get_tree().paused = false
	var t0 := Time.get_ticks_msec()
	g.teleport_player(xz)
	var ms := Time.get_ticks_msec() - t0
	print("%s: teleporte em %d ms" % [tag, ms])
	if ms > 12000:
		_fail("%s: demorou %d ms (travou?)" % [tag, ms])
	await _frames(24)
	_check_land(tag, xz, max_shift)


func _check_land(tag: String, asked: Vector2, max_shift: float) -> void:
	var pl: Player = g.player
	var p := pl.global_position
	var shift := Vector2(p.x, p.z).distance_to(asked)
	var gy: float = g.costa.ground_height(p.x, p.z)
	if g.costa.in_handmade_slice(p):
		gy = g.nav.ground_height(p)
	var cell := CostaVerde.cell_of(p)
	print("  %s em (%.0f, %.2f, %.0f), chão %.2f, desvio %.0f m, vy %.2f, célula %s" % [
		tag, p.x, p.y, p.z, gy, shift, pl.velocity.y, cell])
	if shift > max_shift:
		_fail("%s: pousou a %.0f m do ponto pedido" % [tag, shift])
	if p.y < gy - 1.2:
		_fail("%s: abaixo do chão (y %.2f, chão %.2f)" % [tag, p.y, gy])
	if p.y > gy + 12.0 and absf(pl.velocity.y) > 3.0:
		_fail("%s: alto demais e ainda caindo (y %.2f, chão %.2f)" % [tag, p.y, gy])
	if absf(pl.velocity.y) > 8.0:
		_fail("%s: ainda caindo (vy %.1f)" % [tag, pl.velocity.y])
	if p.y < -80.0:
		_fail("%s: caiu no vazio (y %.1f)" % [tag, p.y])
	if not g.costa.cells.has(cell):
		_fail("%s: célula %s não carregou" % [tag, cell])
	if pl.mode != Player.FOOT:
		_fail("%s: modo %d" % [tag, pl.mode])
	var sea: float = g.costa.data.sea_level
	if g.costa.data.is_water(p.x, p.z) and p.y < sea + 0.45:
		_fail("%s: na água (y %.2f, mar %.2f)" % [tag, p.y, sea])
