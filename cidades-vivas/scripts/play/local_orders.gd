extends RefCounted
## Lojas, clientes e entregadores dos apps. Só procura locais ao consultar uma oferta.
## Os pontos persistentes usam três números para sobreviver à ida e volta pelo JSON.

var game: Node
var cfg: Dictionary


static func point(p: Vector3) -> Array:
	return [p.x, p.y, p.z]


static func distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _shop_type(bd: Dictionary) -> String:
	var streamer: InteriorStreamer = game.interiors
	var civic := streamer.civic.info(int(bd.id))
	if not civic.is_empty():
		return String(civic.uso)
	if streamer.commerce:
		var shop := streamer.commerce.kind_of(int(bd.id))
		if shop != "":
			return shop
	if bd.kind != WorldCell.K_COMERCIO:
		return ""
	# Reproduz a mesma escolha do salão comercial sem gerar nem mobiliar a loja.
	var c := InteriorGen.Ctx.new()
	c.spec = streamer.spec_for(bd)
	c.cls = String(c.spec.classe)
	c.rng.seed = int(c.spec.semente)
	InteriorGen._pick_era(c)
	return InteriorGen._pick_shop(c)


func _open(kind: String) -> bool:
	if not cfg.comercios.has(kind):
		return false
	var hours: Array = cfg.comercios[kind].horas
	return Clock.in_window(Clock.hour_f(), float(hours[0]), float(hours[1]))


func shop(from: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var limit := float(cfg.bico.raio_busca)
	for b: Building in game.city.buildings:
		if not is_instance_valid(b):
			continue
		var d := distance(from, b.entrance_world)
		if d >= limit or not b.is_open_at(Clock.hour_f(), Clock.weekday()):
			continue
		for k: String in b.tags:
			if cfg.comercios.has(k):
				best = {"loja": b.display_name, "tipo": k, "retirada": point(b.entrance_world)}
				limit = d
				break
	if game.region and game.interiors:
		var region: RegionSim = game.region
		for b: Dictionary in region.data.nearby_buildings(from, limit, 96.0):
			var near := Vector2(float(b.x) - from.x, float(b.z) - from.z).length()
			if near > limit + float(b.d) * 0.5 + 1.2:
				continue
			var kind := _shop_type(b)
			if not _open(kind):
				continue
			var door := CivicService._door(region.data, b)
			var dist := distance(from, door)
			if dist >= limit or region.data.is_water(door.x, door.z):
				continue
			var civic: Dictionary = game.interiors.civic.info(int(b.id))
			var title := String(civic.get("nome", cfg.comercios[kind].nome))
			best = {"loja": title, "tipo": kind, "retirada": point(door)}
			limit = dist
	if not best.is_empty():
		var offer: Dictionary = cfg.comercios[best.tipo]
		var meal: Dictionary = DB.items[offer.item]
		best["item"] = meal.id
		best["produto"] = meal.nome
		best["preco"] = int(meal.preco) + int(offer.frete)
		best["frete"] = int(offer.frete)
		best["local"] = game.place_name(DB.v3(best.retirada))
	return best


static func path_length(start: Vector3, path: PackedVector3Array) -> float:
	var meters := 0.0
	for point_on_path: Vector3 in path:
		meters += distance(start, point_on_path)
		start = point_on_path
	return meters


func route_length(start: Vector3, end: Vector3) -> float:
	if not game.region or not game.region.graph:
		return distance(start, end)
	return path_length(start, game.region.graph.walk_path(start, end))


func customer(source: Dictionary, serial: int, except_id: int) -> Dictionary:
	if source.is_empty():
		return {}
	var start := DB.v3(source.retirada)
	var options: Array = []
	# A procura começa em outra posição da lista a cada serviço. Só usa moradores
	# adultos vivos com casa na área ativa, sem inventar um endereço no mapa.
	if game.region:
		options.append(game.region.people)
	options.append(game.sim.people)
	for residents: Array in options:
		var offset := posmod(hash(serial + Clock.day() * 119), maxi(residents.size(), 1))
		for i in residents.size():
			var p: Person = residents[(i + offset) % residents.size()]
			if p.id == except_id or not p.is_adult() or not p.alive() or p.state in [Person.FLEE, Person.RIDE]:
				continue
			var dest := Vector3.INF
			if p.has_meta("porta"):
				dest = p.get_meta("porta")
			elif p.home_bid >= 0:
				var building: Building = game.city.index.building(p.home_bid)
				if building:
					dest = building.entrance_world
			var meters := distance(start, dest)
			if not dest.is_finite() or meters < float(cfg.bico.min_rota) or meters > float(cfg.bico.max_rota):
				continue
			if distance(game.player.global_position, dest) > float(cfg.bico.raio_busca):
				continue
			if game.region and game.region.data.is_water(dest.x, dest.z):
				continue
			# O preço inclui as voltas da calçada. A busca barata em linha reta
			# filtra os demais moradores antes de consultar o grafo de ruas.
			meters = route_length(start, dest)
			if meters > float(cfg.bico.max_rota) * 2.0:
				continue
			var bid := source.duplicate()
			bid["cliente"] = p.full_name()
			bid["id_cliente"] = p.id
			bid["entrega"] = point(dest)
			bid["endereco"] = String(p.get_meta("endereco", ""))
			if bid.endereco == "":
				bid.endereco = game.place_name(dest)
			bid["metros"] = roundi(meters)
			var rain := Weather.current != null and Weather.current.rain >= 0.3
			bid["chuva"] = int(cfg.bico.adicional_chuva) if rain else 0
			bid["pagamento"] = int(cfg.bico.base) + roundi(meters / 100.0 * float(cfg.bico.por_100_m)) + int(bid.chuva)
			var route := route_length(game.player.global_position, start) + meters
			bid["prazo"] = ceili(route / float(cfg.bico.ritmo)) + int(cfg.bico.folga)
			return bid
	return {}


func courier(start: Vector3, except_id: int) -> Person:
	if not game.region or not game.region.graph:
		return null
	var best: Person
	var radius := float(cfg.rango.coleta_max)
	var home := String(game.region.routine.cfg.rotulos.casa)
	for p: Person in game.region.people:
		if p.state != Person.AWAY or not p.is_adult() or not p.alive() or p.id == except_id:
			continue
		if p.label != home or p.fear > 0.0 or p.act_until < Clock.minutes + 15.0:
			continue
		var meters := distance(p.pos, start)
		if meters < radius:
			best = p
			radius = meters
	return best


func dispatch(p: Person, order: Dictionary) -> void:
	# O morador sai da própria porta, passa pelo comércio e leva o pacote até
	# o ponto do pedido. A rotina e a construção do corpo ficam com RegionSim.
	var start := DB.v3(order.retirada)
	var end := DB.v3(order.entrega)
	var graph: StreetGraph = game.region.graph
	p.path = graph.walk_path(p.pos, start)
	p.path.append_array(graph.walk_path(start, end))
	p.path_i = 0
	if not order.has("vence"):
		var minutes := path_length(p.pos, p.path) / float(cfg.rango.ritmo)
		order["vence"] = Clock.minutes + float(cfg.rango.folga) + minutes
	p.goal = {"act": "entregar_pedido", "then": {"label": cfg.rango.espera,
		"pose": "em_pe", "mins": float(cfg.rango.expiracao)}}
	p.state = Person.WALK
	p.halt = false
	p.running = false
	p.label = cfg.rango.rotulo
	p.pose = "andar"
	p.seat = 0.0
	p.gait = 1.03
	p.sim_t = Clock.minutes
	p.sim_f = Engine.get_process_frames()
	order["id_entregador"] = p.id
	order["entregador"] = p.full_name()


func release(p: Person) -> void:
	if not p or not p.alive():
		return
	if (p.state == Person.WALK and p.goal.get("act") == "entregar_pedido") or (
			p.state == Person.ACT and p.label == cfg.rango.espera):
		p.path = PackedVector3Array()
		p.path_i = 0
		p.goal = {}
		p.state = Person.IDLE
		p.act_until = Clock.minutes
		p.pose = "em_pe"
		p.label = ""


func available(offer: Dictionary) -> bool:
	var from: Vector3 = game.player.global_position
	var door := DB.v3(offer.retirada)
	if distance(from, door) > float(cfg.bico.raio_busca):
		return false
	for b: Building in game.city.buildings:
		if is_instance_valid(b) and door.is_equal_approx(b.entrance_world):
			return b.is_open_at(Clock.hour_f(), Clock.weekday())
	return _open(offer.tipo)
