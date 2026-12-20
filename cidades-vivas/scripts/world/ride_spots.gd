class_name RideSpots
extends Node3D
## Bicicletas, skates e pranchas soltos no mundo (data/rides.json, "pontos"):
##   · os do jogador na porta de casa (destrancados, sem custo);
##   · estação de bicicletas compartilhadas na orla (paga ao pegar);
##   · barraca de aluguel de pranchas junto de cada posto de salva-vidas;
##   · um skate largado aqui e ali (de alguém: levar é furto).
## Também monta as pistas de skate e os corrimãos (`SkatePark`).

var game: Node
var vehicles: Array = []


func setup(g: Node) -> void:
	game = g
	var pts: Dictionary = DB.rides.get("pontos", {})
	var spawn: Vector3 = game.city.spawn
	# do jogador, na porta de casa
	var home: Building = game.city.index.building(int(game.sim.player_home.get("bid", -1)))
	var door: Vector3 = home.entrance_world if home else spawn
	var base: Vector3 = game.sidewalk_near(door)
	var k := 0
	for id: String in pts.get("casa_do_jogador", []):
		if not DB.vehicles.has(id):
			continue
		var v := _spawn(id, base + Vector3(0.9 * k - 0.9, 0, 0.6), PI * 0.5, false)
		v.set_meta("dono", "jogador")
		k += 1
	# bicicletas compartilhadas
	var est: Dictionary = pts.get("estacao_bicicleta", {})
	if not est.is_empty():
		var at := spawn + Vector3(float(est["at"][0]), 0, float(est["at"][1]))
		for i in int(est.get("n", 4)):
			var v := _spawn(String(est.get("tipo", "bicicleta")), at + Vector3(0.75 * i, 0, 0), PI * 0.5 + 0.0, false)
			v.set_meta("aluguel", int(est.get("preco", 8)))
		_rack(at + Vector3(0.75 * (int(est.get("n", 4)) - 1) * 0.5, 0, -0.45), int(est.get("n", 4)) * 0.75 + 0.6)
	# aluguel de pranchas nos postos de salva-vidas
	var al: Dictionary = pts.get("aluguel_prancha", {})
	if not al.is_empty() and Ocean.current:
		var tipos: Array = al.get("tipos", ["prancha"])
		for uid in game.city.index.by_activity.get("vigiar_praia", []):
			var o: Dictionary = game.city.index.objects[uid]
			var p: Vector3 = o["pos"]
			for i in tipos.size():
				var at := p + Vector3(-4.0 - 0.8 * i, 0, -1.5)
				at.y = game.city.terrain.height(at.x, at.z)
				var v := _spawn(String(tipos[i]), at, 0.0, false)
				v.set_meta("aluguel", int(al.get("preco", 40)))
	# skates largados (de alguém)
	for a: Array in pts.get("skates_soltos", []):
		var v := _spawn("skate", spawn + Vector3(float(a[0]), 0, float(a[1])), 0.4, true)
		v.owner_id = 0
	SkatePark.build_all(self, game)


## O aluguel deixa de existir na prancha assim que ela é paga. Não apontar o GPS
## para alguém no mar ou para uma prancha que já foi largada em outro bairro.
func nearest_board_rental(origin: Vector3) -> Vehicle:
	var nearest: Vehicle
	var best := INF
	for v: Vehicle in vehicles:
		if not is_instance_valid(v) or not v.has_meta("aluguel") or not v.is_board():
			continue
		var d := origin.distance_squared_to(v.global_position)
		if d < best:
			nearest = v
			best = d
	return nearest


func _spawn(id: String, at: Vector3, yaw: float, locked: bool) -> Vehicle:
	var vd: Dictionary = DB.vehicles[id]
	var cols: Array = vd.get("cores", ["#cccccc"])
	var v := Vehicle.new()
	v.setup(vd, Color(String(cols[vehicles.size() % cols.size()])), {})
	add_child(v)
	at.y = _ground(at)
	v.global_position = at
	v.rotation.y = yaw
	v.locked = locked
	v.set_mode(Vehicle.PARKED)
	if v.ride is BikeRide:
		v.parts.root.rotation.z = -0.22    # apoiada no pezinho
	vehicles.append(v)
	return v


func _ground(at: Vector3) -> float:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 3.0, 0), at + Vector3(0, -6.0, 0), 1)
		var hit := space.intersect_ray(q)
		if hit:
			return (hit["position"] as Vector3).y
	return game.city.terrain.height(at.x, at.z) if game.city.terrain else at.y


## Paraciclo: arcos de ferro onde as bicicletas da estação ficam presas.
func _rack(center: Vector3, length: float) -> void:
	var b := MeshBatch.new()
	var m := Mats.painted(Color(0.2, 0.22, 0.24), 0.4, 0.7)
	var n := int(length / 0.75)
	for i in n + 1:
		var x := -length * 0.5 + i * 0.75
		var pts := PackedVector3Array()
		var rs := PackedFloat32Array()
		for kk in 9:
			var a := PI * kk / 8.0
			pts.append(Vector3(x, 0.75 * sin(a) if kk > 0 and kk < 8 else 0.0, 0.32 * cos(a)))
			rs.append(0.022)
		b.tube(pts, rs, m, Color.WHITE, 8)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(-length * 0.5 - 0.35, 1.0, 0)), Vector3(0.5, 0.7, 0.06), 0.02, Mats.painted(Color(0.85, 0.42, 0.08), 0.4))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	add_child(mi)
	center.y = _ground(center)
	mi.global_position = center
