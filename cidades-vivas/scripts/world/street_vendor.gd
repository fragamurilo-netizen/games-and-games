extends RefCounted
## Cada ambulante usa um tabuleiro suspenso no próprio corpo, inclusive ao andar
## entre dois pontos. Não é um vendedor criado à parte da população do bairro.

var game: Node
var cfg: Dictionary
var near: Person
var _set: Dictionary = {}
var _trays: Dictionary = {}
var _last := -INF
var sales := 0


func setup(g: Node, config: Dictionary) -> void:
	game = g
	cfg = config


func _stall(p: Person) -> Dictionary:
	return cfg.bancas[absi(hash(p.id)) % cfg.bancas.size()]


func _available(p: Person) -> bool:
	return p != null and p.on_screen and p.alive() and p.state == Person.ACT and p.goal.get("faz") == "vender" and p.bid < 0 and p.fear < 0.28 and p.ride.is_empty() and p.swim.is_empty()


func _active(body: NpcBody) -> bool:
	return is_instance_valid(body) and not body.is_queued_for_deletion() and body.person != null and not body.hidden_by_cut and body.is_visible_in_tree() and body.ragdoll == null


func update(rain: float) -> void:
	near = null
	var dist := float(cfg.raio) * float(cfg.raio)
	var seen := {}
	if rain < float(cfg.chuva_maxima):
		for nb: NpcBody in game.npcs.bodies.values():
			if not _active(nb):
				continue
			var seller := nb.person
			if seller.goal.get("faz") != "vender":
				continue
			if not _available(seller) and not (seller.alive() and seller.state == Person.WALK and seller.bid < 0 and seller.fear < 0.28):
				continue
			if not is_instance_valid(_set.get(seller.id)):
				var tray := MeshInstance3D.new()
				tray.name = "Tabuleiro"
				var profile := _stall(seller)
				seller.set_meta("pregao_rua", profile.pregao)
				var item: String = profile.produto
				if not _trays.has(item):
					_trays[item] = _make_tray(profile)
				tray.mesh = _trays[item]
				tray.position.y = nb.head_h * 0.55
				nb.add_child(tray)
				_set[seller.id] = tray
			seen[seller.id] = true
			if not _available(seller):
				continue
			var sq := seller.pos.distance_squared_to(game.player.global_position)
			if sq < dist and absf(seller.pos.y - game.player.global_position.y) < 0.85:
				near = seller
				dist = sq
			if sq < 625.0 and Clock.minutes >= _last + float(cfg.pausa_min):
				_offer(seller)
	for id in _set.keys():
		if not seen.has(id):
			if is_instance_valid(_set[id]):
				_set[id].queue_free()
			_set.erase(id)


func _offer(seller: Person) -> void:
	if seller.line_t > 0.0:
		return
	var item: Dictionary = DB.items[_stall(seller).produto]
	for nb: NpcBody in game.npcs.bodies.values():
		if not _active(nb):
			continue
		var p := nb.person
		if p == seller or p.state != Person.ACT or p.bid >= 0 or p.goal.get("act") != "lugar" or p.goal.get("faz") == "vender":
			continue
		if p.money < int(item.preco) or not p.is_adult() or p.fear > 0.2 or p.line_t > 0.0:
			continue
		if p.pos.distance_squared_to(seller.pos) > 3.61 or p.goal.has("roda_ativa") or p.seat > 0.0:
			continue
		if Clock.minutes < float(p.get_meta("lanche_rua", -INF)) or float(p.needs.get("fome", 1.0)) >= float(cfg.fome):
			continue
		p.money -= int(item.preco)
		p.needs.fome = minf(1.0, float(p.needs.fome) + float(item.fome))
		p.needs.energia = minf(1.0, float(p.needs.get("energia", 1.0)) + float(item.get("energia", 0.0)))
		p.set_meta("lanche_rua", Clock.minutes + 90.0)
		p.say(cfg.pedido[sales % cfg.pedido.size()], 1.9)
		p.yaw = atan2(seller.pos.x - p.pos.x, seller.pos.z - p.pos.z)
		var text: String = cfg.memoria % [String(item.nome).to_lower(), seller.first]
		p.remember(Clock.minutes, text)
		game.life.mind(p).remember(Clock.minutes, "compra_rua_%d" % seller.id, text, 0.14, 0.11, seller.id, p.pos)
		_sell(seller, p.pos, item)
		return


func _sell(seller: Person, pos: Vector3, item: Dictionary) -> void:
	_last = Clock.minutes
	seller.money += int(item.preco)
	seller.yaw = atan2(pos.x - seller.pos.x, pos.z - seller.pos.z)
	seller.say(cfg.agradecimento[sales % cfg.agradecimento.size()], 2.1)
	seller.remember(Clock.minutes, cfg.venda % String(item.nome).to_lower())
	sales += 1


func prompt() -> String:
	if not _available(near) or game.camera.indoor or game.player._armed() or Clock.minutes < _last + 0.8:
		return ""
	var nb: NpcBody = game.npcs.body_of(near)
	if not _active(nb) or near.pos.distance_to(game.player.global_position) > float(cfg.raio):
		return ""
	var item: Dictionary = DB.items[_stall(near).produto]
	return cfg.prompt % [item.nome, int(item.preco)]


func buy() -> String:
	if prompt().is_empty():
		return ""
	var profile := _stall(near)
	var item: Dictionary = DB.items[profile.produto]
	if Game.money < int(item.preco):
		return cfg.saldo % int(item.preco)
	Game.add_money(-int(item.preco))
	game.daily.metabolism.eat(profile.produto)
	_sell(near, game.player.global_position, item)
	return cfg.recibo % [item.nome, int(item.preco)]


static func _make_tray(profile: Dictionary) -> ArrayMesh:
	var batch := MeshBatch.new()
	var mat := AnimalBuilder.material()
	var tint := Color(profile.cor)
	var ivory := Color("fff6df")
	var pos := Vector3(0, 0.0, 0.31)
	batch.rbox(Transform3D(Basis.IDENTITY, pos), Vector3(0.56, 0.21, 0.32), 0.026, mat, tint)
	batch.rbox(Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.109), Vector3(0.575, 0.038, 0.338), 0.014, mat, ivory)
	batch.box_at(pos + Vector3(0, 0.01, 0.161), Vector3(0.49, 0.04, 0.004), mat, ivory)
	for side: int in [-1, 1]:
		var x := side * 0.135
		batch.tube(PackedVector3Array([Vector3(x, 0.32, -0.09), Vector3(x, 0.45, 0.04), Vector3(x, 0.08, 0.205)]), PackedFloat32Array([0.014, 0.017, 0.014]), mat, tint.darkened(0.35), 6)
	for i in 3:
		var at := pos + Vector3((i - 1) * 0.155, 0.13, 0.0)
		match profile.modelo:
			"garrafa":
				var c := tint.darkened(0.24) if i % 2 else Color("444040")
				batch.cyl(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.1), 0.058, 0.052, 0.2, mat, c, 10)
				batch.cyl(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.215), 0.042, 0.039, 0.03, mat, ivory, 10)
			"coco":
				batch.sphere(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.063), Vector3(0.075, 0.089, 0.075), mat, Color("85af38"), 6, 10)
				batch.cyl(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.15), 0.034, 0.026, 0.013, mat, ivory, 8)
			"salgado":
				for z: float in [-0.06, 0.06]:
					at.z = pos.z + z
					batch.cyl(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.025), 0.048, 0.06, 0.05, mat, ivory, 8)
					batch.cyl(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.079), 0.056, 0.009, 0.061, mat, tint, 10)
	return batch.commit()
