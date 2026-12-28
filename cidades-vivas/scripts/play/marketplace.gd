extends RefCounted
## Classificados (cap. 29). A compra de um carro estacionado transfere o
## próprio veículo. Um imóvel de renda conserva a família, o endereço e as
## fechaduras. O aluguel sai da carteira dos adultos que ainda moram lá.

const UI := preload("res://scripts/ui/aurora.gd")
var game: Node
var house: Node
var cfg: Dictionary
var fleet: Array[Vehicle] = []
var rents: Array = []
var orders := CarOrders.new()      ## compras em concessionária e financiamentos
var _customers: Dictionary = {}


func setup(account: Node) -> void:
	house = account
	game = account.game
	cfg = account.cfg.classificados
	orders.setup(self)


func _person(id: int) -> Person:
	if id < 0 or id >= game.sim.people.size():
		return null
	return game.sim.people[id]


func _seller(salt: int, except_house := -1) -> Person:
	var n: int = game.sim.people.size()
	for i in n:
		var person := _person(posmod(i + salt, n))
		if person.is_adult() and person.alive() and person.household != except_house:
			return person
	return null


func _name(v: Vehicle) -> String:
	return String(v.def.nome) + ("  ·  " + v.plate if v.plate != "" else "")


func _real_estate() -> Array:
	var offers: Array = []
	for family: Dictionary in game.sim.households:
		if offers.size() >= int(cfg.mostruario):
			break
		var id := int(family.id)
		if owns(id):
			continue
		var b: Building = game.city.index.building(int(family.bid))
		if not b or not b.units.has(family.unit):
			continue
		var sqm := 0
		for key: String in b.units[family.unit].rooms:
			if not b.rooms[key].externo:
				sqm += b.rooms[key].cells.size()
		if sqm <= 0:
			continue
		var floor_ := int(b.units[family.unit].floor)
		var price := roundi(sqm * float(cfg.preco_m2) * (1.0 + floor_ * 0.03))
		var seller := _seller(hash([id, "proprietario"]), id)
		if not seller:
			continue
		var label := b.display_name
		if b.kind == "apartamentos":
			label += "  ·  " + family.unit
		offers.append({"tipo": "imovel", "familia": id, "nome": label, "preco": price,
			"pos": b.entrance_world, "titular": seller.id, "area": sqm, "inquilino": family.name,
			"aluguel": roundi(price * float(cfg.aluguel))})
	return offers


func _pickup(p: Person) -> Vector3:
	var b: Building = game.city.index.building(p.home_bid)
	if not b:
		return Vector3.INF
	# Afastar o item da soleira e dos veículos que já ocupam a calçada.
	var side := b.global_basis.x
	for meters in [2.0, -2.0, 4.0, -4.0, 6.0, -6.0]:
		var pos: Vector3 = game.sidewalk_near(b.entrance_world + side * float(meters))
		if occupied(pos):
			continue
		var collision := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.1, pos + Vector3.DOWN * 1.8, 1 | 4)
		var hit := b.get_world_3d().direct_space_state.intersect_ray(collision)
		if hit.is_empty() or hit.normal.y < 0.9 or absf(hit.position.y - pos.y) > 0.42:
			continue
		return hit.position
	return Vector3.INF


func listings() -> Array:
	var offers: Array = []
	for kind: String in cfg.leves:
		if fleet.any(func(v: Vehicle) -> bool: return v.kind == kind):
			continue
		var seller := _seller(hash([kind, Clock.day()]))
		if not seller:
			continue
		var pos := _pickup(seller)
		if not pos.is_finite():
			continue
		var data: Dictionary = DB.vehicles[kind]
		offers.append({"tipo": "leve", "modelo": kind, "nome": data.nome, "titular": seller.id,
			"pos": pos, "preco": roundi(float(data.valor) * float(cfg.usado))})
	var candidates: Array = game.traffic.parked.duplicate()
	if game.region_traffic and game.region_traffic.parking:
		candidates.append_array(game.region_traffic.parking.vehicles())
	var origin: Vector3 = game.player.global_position
	var used: Array = []
	for v: Vehicle in candidates:
		if not is_instance_valid(v) or v in fleet or v.mode != Vehicle.PARKED or v.wrecked:
			continue
		if not v.def.classe in ["carro", "moto"] or v.service != "" or v.is_taxi or v.is_police or v.health < 40:
			continue
		var seller := _seller(hash([v.plate, v.kind, v.global_position]))
		if not seller or int(v.def.get("valor", 0)) <= 0:
			continue
		var price := roundi(float(v.def.valor) * float(cfg.usado) * v.health * 0.01)
		used.append({"tipo": "veiculo", "carro": v, "nome": _name(v), "titular": seller.id,
			"pos": v.global_position, "preco": price, "dist": v.global_position.distance_to(origin)})
	used.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dist < b.dist)
	offers.append_array(used.slice(0, int(cfg.mostruario)))
	offers.append_array(_real_estate())
	return offers


func portfolio() -> Array:
	var owned: Array = []
	for v: Vehicle in fleet:
		if is_instance_valid(v):
			var value := roundi(int(v.get_meta("compra")) * v.health / float(v.get_meta("estado")))
			owned.append({"nome": _name(v), "pos": v.global_position, "preco": value, "carro": v})
	for property: Dictionary in rents:
		var copy := property.duplicate()
		copy.pos = DB.v3(property.pos)
		owned.append(copy)
	return owned


func owns(id: int) -> bool:
	return rents.any(func(entry: Dictionary) -> bool: return int(entry.familia) == id)


func occupied(at: Vector3) -> bool:
	for v: Vehicle in fleet:
		if is_instance_valid(v) and v.global_position.distance_squared_to(at) < 9.0:
			return true
	return false


func _adopt(v: Vehicle, price: int, health: float) -> void:
	v.set_meta("compra", price)
	v.set_meta("estado", health)
	v.set_meta("dono", "jogador")
	v.owner_id = -2
	v.locked = false
	if game.region_traffic and game.region_traffic.parking:
		var parking: CurbParking = game.region_traffic.parking
		var key: Variant = parking.spots.find_key(v)
		if key != null:
			parking.spots.erase(key)
	if not v in game.traffic.parked:
		game.traffic.parked.append(v)
	if not v in game.loose_vehicles:
		game.loose_vehicles.append(v)
	fleet.append(v)


func buy(entry: Dictionary) -> String:
	if entry.is_empty() or not entry.has("titular"):
		return "Anúncio indisponível."
	var seller := _person(int(entry.titular))
	if not seller or not seller.alive() or not seller.is_adult():
		return "O vendedor não está disponível."
	var v: Vehicle
	match entry.tipo:
		"imovel":
			if owns(int(entry.familia)):
				return "Imóvel já registrado."
		"veiculo":
			if not is_instance_valid(entry.carro):
				return "O veículo saiu da vaga."
			v = entry.carro
			if v in fleet or v.mode != Vehicle.PARKED or v.wrecked or not v.global_position.is_equal_approx(entry.pos):
				return "O veículo não está mais disponível."
		"leve":
			if occupied(entry.pos) or fleet.any(func(item: Vehicle) -> bool: return item.kind == entry.modelo):
				return "Anúncio indisponível."
		_:
			return "Anúncio indisponível."
	if not house.move(-int(entry.preco), entry.nome):
		return "Saldo insuficiente."
	seller.money += int(entry.preco)
	_customers[str(seller.id)] = true
	if entry.tipo == "imovel":
		var deed := entry.duplicate()
		deed.pos = [entry.pos.x, entry.pos.y, entry.pos.z]
		rents.append(deed)
	else:
		if entry.tipo == "leve":
			v = game.traffic.make_vehicle(entry.modelo)
			v.global_position = entry.pos
			v.rotation.y = game.city.index.building(seller.home_bid).rotation.y + PI * 0.5
		_adopt(v, int(entry.preco), v.health)
	game.hud.set_waypoint(entry.pos)
	return "Compra registrada. Veja o endereço no GPS."


func _remove(v: Vehicle) -> void:
	fleet.erase(v)
	game.traffic.parked.erase(v)
	game.loose_vehicles.erase(v)
	v.queue_free()


func resale(entry: Dictionary) -> int:
	return roundi(int(entry.preco) * float(cfg.revenda))


func sell(entry: Dictionary) -> String:
	if entry.has("carro"):
		var v: Vehicle = entry.carro
		if not is_instance_valid(v) or not v in fleet or v.mode != Vehicle.PARKED:
			return "Estacione o veículo antes de vender."
		if v.health <= 0 or v.wrecked:
			return "O veículo está sem condições de venda."
		# carro financiado: a venda quita o contrato antes de sobrar dinheiro
		var debt: int = orders.payoff(v.plate)
		if debt > 0:
			if resale(entry) + Game.money < debt:
				return "O valor da venda não quita o financiamento de R$ %s." % UI.amount(debt)
			orders.settle(v.plate)
			_remove(v)
			house.move(resale(entry) - debt, "Revenda e quitação  ·  " + entry.nome)
			return "Venda concluída e financiamento quitado  ·  R$ %s" % UI.amount(debt)
		_remove(v)
	else:
		if not owns(int(entry.familia)):
			return "Contrato indisponível."
		rents = rents.filter(func(r: Dictionary) -> bool: return int(r.familia) != int(entry.familia))
	var value := resale(entry)
	house.move(value, "Revenda  ·  " + entry.nome)
	return "Venda concluída  ·  R$ %s" % UI.amount(value)


func collect() -> int:
	var total := 0
	for property: Dictionary in rents:
		var balance := int(property.aluguel)
		var family: Dictionary = game.sim.households[int(property.familia)]
		for id in family.members:
			var tenant := _person(int(id))
			if not tenant or not tenant.alive() or not tenant.is_adult():
				continue
			var paid := clampi(tenant.money, 0, balance)
			tenant.money -= paid
			_customers[str(tenant.id)] = true
			total += paid
			balance -= paid
			if balance <= 0:
				break
		property.recebido = int(property.aluguel) - balance
	return total


func costs() -> int:
	var sum_ := 0
	for row: Dictionary in rents:
		sum_ += roundi(float(row.preco) * (float(cfg.iptu_ano) / 12 + float(cfg.manutencao_mes)))
	for v in fleet:
		if is_instance_valid(v) and not v.is_light():
			sum_ += roundi(int(v.get_meta("compra")) * float(cfg.ipva_ano) / 12)
	return sum_


func snapshot() -> Dictionary:
	var vehicles: Array = []
	for v in fleet:
		if not is_instance_valid(v):
			continue
		var p := v.global_position
		vehicles.append({"modelo": v.kind, "pos": [p.x, p.y, p.z], "rot": v.rotation.y,
			"cor": v.color.to_html(), "placa": v.plate, "vida": v.health,
			"preco": v.get_meta("compra"), "estado": v.get_meta("estado")})
	var accounts := {}
	for id: String in _customers:
		var p := _person(int(id))
		if p:
			accounts[id] = p.money
	return {"frota": vehicles, "imoveis": rents.duplicate(true), "pessoas": accounts, "lojas": orders.snapshot()}


func restore(data: Dictionary) -> void:
	for v in fleet.duplicate():
		if is_instance_valid(v):
			if game.player.vehicle == v:
				game.player.release_for_teleport()
			_remove(v)
	fleet.clear()
	rents.clear()
	orders.restore(data.get("lojas", {}))
	for row: Dictionary in data.get("imoveis", []):
		if int(row.familia) >= 0 and int(row.familia) < game.sim.households.size() and not owns(int(row.familia)):
			rents.append(row.duplicate(true))
	_customers.clear()
	for key: String in data.get("pessoas", {}):
		var p := _person(int(key))
		if p:
			p.money = int(data.pessoas[key])
			_customers[key] = true
	for row: Dictionary in data.get("frota", []):
		if not DB.vehicles.has(row.modelo):
			continue
		var pos := DB.v3(row.pos)
		# No início do jogo a vaga pode ter recebido um carro do gerador.
		var parked: Array = game.traffic.parked.duplicate()
		if game.region_traffic and game.region_traffic.parking:
			parked.append_array(game.region_traffic.parking.vehicles())
		for old: Vehicle in parked:
			if is_instance_valid(old) and old.mode == Vehicle.PARKED and not old in fleet and old.global_position.distance_squared_to(pos) < 2.25:
				if game.region_traffic and game.region_traffic.parking:
					var spots: Dictionary = game.region_traffic.parking.spots
					spots.erase(spots.find_key(old))
				_remove(old)
		var v: Vehicle = game.traffic.make_vehicle(row.modelo, Color(row.cor), {"placa": row.placa})
		v.global_position = pos
		v.rotation.y = float(row.rot)
		v.health = float(row.vida)
		_adopt(v, int(row.preco), float(row.estado))
