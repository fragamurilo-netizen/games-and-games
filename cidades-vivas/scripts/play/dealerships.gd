class_name Dealerships
extends Node3D
## As concessionárias do mapa: monta o prédio quando a loja entra na vista, põe os carros à venda,
## o vendedor e os visitantes quando o jogador chega perto, e cuida da conversa com o vendedor, da
## ficha de cada carro exposto e do test-drive.

const SHELL := 620.0          ## distância em que o prédio existe
const NEAR := 130.0           ## carros e gente
const SLACK := 45.0           ## folga antes de desmontar
const TALK := 2.3
const TRIAL_MIN := 12.0       ## minutos de jogo do test-drive

var game: Node
var shops: Dictionary = {}    ## id da loja -> Dealership
var trial: Dictionary = {}    ## {v, loja, ate, casa}
var window: CanvasLayer
var _t := 0.0
var _fill := 0.0
var _rng := RandomNumberGenerator.new()


func setup(g: Node) -> void:
	game = g
	window = preload("res://scripts/ui/store_window.gd").new()
	window.name = "Loja"
	add_child(window)
	window.setup(g, self)


func lots() -> Array:
	return DealershipPlan.of(game.costa.data).lots if game and game.get("costa") else []


func _process(delta: float) -> void:
	if not game or not game.player or not game.get("costa"):
		return
	var at: Vector3 = game.player.global_position
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_stream(at)
		_trial_tick()
	_fill -= delta
	var night := Clock.sun_height() < 0.12
	for id: String in shops:
		var s: Dealership = shops[id]
		var d := s.global_position.distance_to(at)
		if d < 60.0:
			var who: Array = [at]
			for p: Person in s.staff:
				who.append(p.pos)
			s.tick(delta, who, night)
		if d < NEAR and _fill <= 0.0 and _stock_one(s):
			_fill = 0.12


# ------------------------------------------------------------------ montar e desmontar

func _stream(at: Vector3) -> void:
	for l: Dictionary in lots():
		var id := String(l["loja"])
		var d := Vector2(float(l["x"]) - at.x, float(l["z"]) - at.z).length()
		if not shops.has(id):
			if d < SHELL:
				var s := Dealership.new()
				add_child(s)
				s.build_shell(l)
				shops[id] = s
				return            # um prédio por passada
			continue
		var s: Dealership = shops[id]
		if d > NEAR + SLACK:
			_empty(s)
		if d > SHELL + SLACK:
			shops.erase(id)
			s.queue_free()
			continue
		if d < NEAR:
			_people(s)


## Põe um carro por vez na vaga vazia. Verdadeiro se montou alguma coisa.
func _stock_one(s: Dealership) -> bool:
	var slots := s.slots()
	for i in slots.size():
		if s.shown.has(i):
			var v: Variant = s.shown[i]
			if is_instance_valid(v) and (v as Vehicle).mode == Vehicle.PARKED and not (v as Vehicle).wrecked:
				continue
			# saiu com alguém (test-drive ou roubo): a vaga fica vazia até a loja ser remontada
			continue
		var id: String = slots[i][1]
		if not DB.vehicles.has(id):
			s.shown[i] = null
			continue
		var cols := CarCatalog.colors(id)
		var v: Vehicle = game.traffic.make_vehicle(id, _paint(cols, id, i), {"placa": ""})
		v.set_mode(Vehicle.PARKED)
		var xf: Transform3D = s.global_transform * (slots[i][0] as Transform3D)
		v.global_position = xf.origin
		v.rotation.y = xf.basis.get_euler().y
		v.locked = true
		v.set_meta("loja", s.lot["loja"])
		v.set_meta("vaga", i)
		game.loose_vehicles.append(v)
		s.shown[i] = v
		return true
	return false


## Cor de exposição: no salão, a mais viva da tabela; no pátio, variada.
func _paint(cols: Array, id: String, i: int) -> Color:
	if i >= Dealership.INSIDE.size() or i % 2 == 1:
		return cols[absi(hash(id + str(i))) % cols.size()]
	var best: Color = cols[0]
	for c: Color in cols:
		if c.s * c.v > best.s * best.v:
			best = c
	return best


func _empty(s: Dealership) -> void:
	for i: int in s.shown:
		var v: Variant = s.shown[i]
		if is_instance_valid(v) and (v as Vehicle).mode == Vehicle.PARKED and (v as Vehicle).has_meta("loja") and game.player.vehicle != v and trial.get("v") != v:
			game.loose_vehicles.erase(v)
			(v as Vehicle).queue_free()
	s.shown.clear()
	for p: Person in s.staff:
		_dismiss(p)
	s.staff.clear()


## Vendedor atrás do balcão e gente olhando os carros, no horário da loja.
func _people(s: Dealership) -> void:
	s.staff = s.staff.filter(func(p: Person) -> bool: return p.alive() and p.goal.get("loja", "") == s.lot["loja"])
	if not CarCatalog.open_now():
		for p: Person in s.staff:
			_dismiss(p)
		s.staff.clear()
		return
	if not s.staff.is_empty() or s.has_meta("abandonada"):
		return
	_rng.seed = hash([s.lot["loja"], Clock.day()])
	_place(s, "vendedor_loja", Dealership.SELLER, 0.0, "Vendendo na " + String(s.store["nome"]), 23, 58)
	for q: Vector3 in Dealership.VISITORS:
		if _rng.randf() < 0.65:
			_place(s, "", q, _rng.randf_range(-0.4, 0.4) + (PI if q.z < 0.0 else 0.0), "Olhando carros", 20, 66)


func _place(s: Dealership, job: String, at: Vector3, yaw: float, label: String, lo: int, hi: int) -> void:
	var p: Person = game.crew._get_visitor(job, lo, hi, game.crew._place_name())
	p.pos = s.global_transform * (at + Vector3(0, 0.03, 0))
	p.yaw = s.rotation.y + yaw
	p.bid = -1
	p.floor_i = 0
	p.path = PackedVector3Array()
	p.state = Person.ACT
	p.pose = "em_pe"
	p.label = label
	p.act_until = 1e12
	p.goal = {"act": "loja", "loja": s.lot["loja"], "vendedor": job != "", "pos": p.pos, "yaw": p.yaw, "bid": -1, "floor": 0}
	s.staff.append(p)


func _dismiss(p: Person) -> void:
	if not p.alive() or p.goal.get("act", "") != "loja":
		return
	p.state = Person.AWAY
	p.away_until = 1e12
	p.goal = {}
	p.label = "Fora da cidade (mora em %s)" % p.origin


# ------------------------------------------------------------------ conversa e ficha

func _seller_near() -> Dealership:
	var at: Vector3 = game.player.global_position
	for id: String in shops:
		for p: Person in (shops[id] as Dealership).staff:
			if p.goal.get("vendedor", false) and p.pos.distance_to(at) < TALK:
				return shops[id]
	return null


## Carro da loja ao alcance da mão.
func _car_near() -> Vehicle:
	var at: Vector3 = game.player.global_position
	var best: Vehicle = null
	var near := 1.5
	for id: String in shops:
		for v: Variant in (shops[id] as Dealership).shown.values():
			if not is_instance_valid(v) or (v as Vehicle).mode != Vehicle.PARKED or not (v as Vehicle).has_meta("loja"):
				continue
			var car := v as Vehicle
			var q := car.to_local(at)
			var d := Vector2(maxf(absf(q.x) - car.width * 0.5, 0.0), maxf(absf(q.z) - car.length * 0.5, 0.0)).length()
			if d < near and absf(q.y) < 1.5:
				near = d
				best = car
	return best


func prompt() -> String:
	if shops.is_empty() or window.visible or game.player.mode != Player.FOOT:
		return ""
	var s := _seller_near()
	if s:
		return "E  Ver os carros da %s" % s.store["nome"]
	var v := _car_near()
	if v:
		return "E  Ver a ficha: %s, R$ %s" % [CarCatalog.full_name(v.kind), CarOrders.UI.amount(CarCatalog.price(v.kind))]
	return ""


func interact() -> void:
	var s := _seller_near()
	if s:
		window.open(String(s.lot["loja"]))
		return
	var v := _car_near()
	if v:
		window.open(String(v.get_meta("loja")), v)


# ------------------------------------------------------------------ test-drive

## Motivo para não emprestar (vazio = pode).
func trial_refusal(v: Vehicle) -> String:
	if not trial.is_empty():
		return "Devolva o carro que está com você primeiro."
	if not CarCatalog.open_now():
		return "O test-drive só sai com a loja aberta."
	if Game.wanted > 0:
		return "A loja não empresta carro agora."
	return "" if is_instance_valid(v) else "Este carro não está no pátio."


func start_trial(v: Vehicle) -> String:
	var no := trial_refusal(v)
	if no != "":
		return no
	trial = {"v": v, "loja": String(v.get_meta("loja")), "ate": Clock.minutes + TRIAL_MIN, "casa": v.global_transform, "avisou": false}
	v.locked = false
	v.set_meta("test_drive", true)
	# carro da vitrine sai pela cobertura de entrega, já virado para a rua
	var s: Dealership = shops.get(trial["loja"])
	if s and int(v.get_meta("vaga", 9)) < Dealership.INSIDE.size():
		var q: Vector2 = Dealership.PICKUP[1]
		v.global_position = s.global_transform * Vector3(q.x, 0.05, q.y)
		v.rotation.y = s.rotation.y
	return "Chave liberada por %d minutos. Traga o carro de volta ao pátio." % int(TRIAL_MIN)


func _trial_tick() -> void:
	if trial.is_empty():
		return
	var v: Variant = trial["v"]
	if not is_instance_valid(v) or (v as Vehicle).wrecked:
		_end_trial(false)
		return
	var car := v as Vehicle
	var home: Transform3D = trial["casa"]
	var driving: bool = game.player.vehicle == car
	if not driving and car.has_meta("rodou") and car.global_position.distance_to(home.origin) < 34.0:
		car.set_mode(Vehicle.PARKED)
		car.global_transform = home
		car.locked = true
		car.remove_meta("test_drive")
		car.remove_meta("rodou")
		var worn := roundi((100.0 - car.health) * 0.004 * CarCatalog.price(car.kind))
		trial = {}
		if worn > 0:
			worn = mini(worn, Game.money)
			game.household.move(-worn, "Reparo do test-drive")
			car.health = 100.0
			game.hud.toast("Carro devolvido com avaria. A loja cobrou R$ %s." % CarOrders.UI.amount(worn), "info")
		else:
			game.hud.toast("Carro devolvido. Obrigado pela visita.", "info")
		return
	if driving:
		car.set_meta("rodou", true)
	var left := float(trial["ate"]) - Clock.minutes
	if left < 3.0 and not trial["avisou"]:
		trial["avisou"] = true
		game.hud.toast("O test-drive acaba em 3 minutos. Volte para a loja.", "info")
		game.hud.set_waypoint_named(home.origin, "Devolver o carro")
	if left <= 0.0:
		_end_trial(true)


## Prazo vencido com o carro na rua: a loja registra o furto. Carro que nem saiu volta a ser da loja.
func _end_trial(late: bool) -> void:
	var v: Variant = trial.get("v")
	trial = {}
	if not is_instance_valid(v):
		return
	var car := v as Vehicle
	car.remove_meta("test_drive")
	if late and not car.has_meta("rodou"):
		car.locked = true
		return
	car.remove_meta("loja")
	if late:
		game.crime.reported(car.global_position)
		game.hud.toast("A loja deu queixa do carro que não voltou.", "crime")
