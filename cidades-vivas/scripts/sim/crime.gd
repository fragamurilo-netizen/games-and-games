class_name CrimeSystem
extends Node3D
## Crimes e polícia. Cada crime (data/crimes.json) tem estrelas e raio: se alguém viu (morador por
## perto ou policial), o jogador fica procurado. A polícia chega de viatura com sirene, os
## policiais descem e tentam prender. A reação armada depende do nível de ameaça. Some da vista deles por um tempo e as estrelas caem.

signal wanted_changed(level: int)

var game: Node
var wanted := 0
var cops: Array = []              # Cop
var cars: Array = []              # Vehicle (viaturas da perseguição)
var seen_t := 0.0                 # segundos desde que um policial viu o jogador
var searching := false
var last_pos := Vector3.ZERO
var _spawn_t := 0.0
var _sight_t := 0.0
var _last_seen := false
var _description := ""
var _evidence: Array = []


func setup(g: Node) -> void:
	game = g


func _central() -> Responders:
	return game.region_traffic.responders if game.get("region_traffic") else null


func dial(number: int) -> String:
	var central := _central()
	if not central or not game.get("player"):
		return "Central indisponível nesta área."
	return central.dial(number, game.player.global_position)


func phone_status() -> String:
	var central := _central()
	return central.phone_status() if central else ""


func snapshot() -> Dictionary:
	var central := _central()
	return {"historico": _evidence.duplicate(true), "descricao": _description,
		"busca": [last_pos.x, last_pos.y, last_pos.z], "tempo": seen_t,
		"central": central.snapshot() if central else {}}


func restore(data: Dictionary) -> void:
	var search: Array = data.get("busca", [])
	last_pos = Vector3(search[0], search[1], search[2]) if search.size() == 3 else game.player.global_position
	_description = str(data.get("descricao", ""))
	_evidence = data.get("historico", []).slice(-20)
	seen_t = maxf(float(data.get("tempo", 0.0)), 0.0)
	searching = wanted > 0 and seen_t > 4.0
	_last_seen = false
	_sight_t = 0.0
	var central := _central()
	if central:
		central.restore(data.get("central", {}))


func _appearance() -> String:
	var player: Player = game.player
	if player.mode == Player.DRIVE and is_instance_valid(player.vehicle):
		return str(player.vehicle.kind) + "|" + str(player.vehicle.plate)
	var look := player.looks
	return "%s|%s|%s|%s" % [look.get("blusa", ""), look.get("cor_blusa", ""), look.get("calca", ""), look.get("cor_calca", "")]


## Um disparo ouvido leva uma equipe à área. A identificação exige que
## alguém tenha visto o autor, inclusive quando a vítima está noutra sala.
func _saw(p: Person, pos: Vector3) -> bool:
	if not game.get("consequences"):
		return p.state not in [Person.DEAD, Person.AWAY, Person.RIDE]
	if not game.consequences.sees(p, pos):
		return false
	return game.player.global_position.distance_squared_to(pos) < 1.0 or game.consequences.sees(p, game.player.global_position)


func commit(kind: String, pos: Vector3, victim := -1) -> void:
	var cd: Dictionary = DB.crimes.get(kind, {})
	if cd.is_empty():
		return
	Bus.crime.emit(kind, pos, game.player, victim)
	var r := float(cd.get("raio", 12))
	var witnesses := 0
	var around: Array = game.sim.near(pos, r)
	if game.get("region") != null and game.region:
		around.append_array(game.region.near(pos, r))
	for p: Person in around:
		if p.id != victim and _saw(p, pos):
			witnesses += 1
			p.remember(Clock.minutes, "Viu: " + String(cd.get("nome", kind)))
	var cop_saw := _officer_sees(game.player.global_position, minf(40.0, r * 1.6))
	var identified := witnesses > 0 or cop_saw or kind == "ataque_policial"
	var record := {"crime": kind, "hora": Clock.minutes, "local": [pos.x, pos.y, pos.z],
		"testemunhas": witnesses, "flagrante": cop_saw, "identificado": identified}
	_evidence.append(record)
	if _evidence.size() > 20:
		_evidence.pop_front()
	var central := _central()
	if central and kind in ["homicidio", "disparo", "ataque_policial"]:
		central.call_for("policia", pos)
		if kind == "homicidio":
			central.call_for("socorro", pos)
	if not identified:
		game.hud.toast("%s · ninguém viu" % cd.get("nome", kind), "crime")
		return
	_description = _appearance()
	var stars := int(cd.get("estrelas", 1))
	var lvl := maxi(wanted, stars)
	if wanted > 0 and cd.get("grave", false):
		lvl = mini(maxi(wanted + 1, stars), 5)
	_set_wanted(lvl)
	last_pos = pos
	seen_t = 0.0
	searching = false
	if witnesses > 0:
		game.hud.toast("%s · %d testemunha%s" % [cd.get("nome", kind), witnesses, "" if witnesses == 1 else "s"], "crime")
	else:
		game.hud.toast(String(cd.get("nome", kind)), "crime")


## Uma testemunha ligou para a polícia (LifeSystem): o jogador passa a ser procurado ali, mesmo
## que ninguém fardado tenha visto.
func reported(pos: Vector3, stars := 1) -> void:
	last_pos = pos
	if game.get("player"):
		_description = _appearance()
	if wanted < stars:
		_set_wanted(stars)
		seen_t = 0.0
		searching = false
		if game.hud:
			game.hud.toast("Alguém chamou a polícia", "crime")


func _set_wanted(v: int) -> void:
	v = clampi(v, 0, 5)
	if v == wanted:
		return
	wanted = v
	Game.wanted = v
	Bus.wanted_changed.emit(v)
	wanted_changed.emit(v)
	if v == 0:
		_description = ""
		_last_seen = false
		searching = false
		for c: Cop in cops:
			if is_instance_valid(c):
				c.calm = true
		for car: Vehicle in cars:
			if is_instance_valid(car):
				car.siren_on = false


func clear() -> void:
	_set_wanted(0)
	for c: Cop in cops:
		if is_instance_valid(c):
			c.queue_free()
	cops.clear()
	for car: Vehicle in cars:
		if is_instance_valid(car):
			car.queue_free()
	cars.clear()


func cop_near(pos: Vector3, r: float) -> Node:
	for c: Cop in cops:
		if is_instance_valid(c) and c.alive() and c.global_position.distance_to(pos) < r:
			return c
	return null


func _officer_sees(at: Vector3, distance: float) -> bool:
	for c: Cop in cops:
		if is_instance_valid(c) and c.alive() and not c.calm and c.global_position.distance_squared_to(at) <= distance * distance and c.can_see(at):
			return true
	return false


func _process(delta: float) -> void:
	var pl: Player = game.player
	if wanted > 0:
		_sight_t -= delta
		if _sight_t <= 0.0:
			_sight_t = 0.18
			_last_seen = _officer_sees(pl.global_position, 32.0)
		if _last_seen:
			_description = _appearance()
			seen_t = 0.0
			searching = false
			last_pos = pl.global_position
		else:
			# Mudar a descrição só reduz a busca depois de perder contato visual.
			var lost := searching and not _description.is_empty() and _description != _appearance()
			var central := _central()
			var approaching := central and central.approaching(last_pos)
			seen_t += delta * (1.6 if lost else 1.0) * (0.3 if approaching else 1.0)
			searching = seen_t > 4.0
			if seen_t > 14.0 + wanted * 7.0:
				seen_t = 0.0
				_set_wanted(wanted - 1)
				game.hud.toast("A polícia perdeu você de vista" if wanted == 0 else "Procurado: %d estrela%s" % [wanted, "" if wanted == 1 else "s"], "info")
		_spawn_t -= delta
		var alive := cops.filter(func(c: Cop) -> bool: return is_instance_valid(c) and c.alive()).size()
		if _spawn_t <= 0.0 and alive < mini(wanted * 2, 8):
			_spawn_t = 9.0
			_dispatch()
	# limpa quem ficou longe ou morreu há tempo
	var keep: Array = []
	for c: Cop in cops:
		if not is_instance_valid(c):
			continue
		if c.gone or (wanted == 0 and c.global_position.distance_to(pl.global_position) > 70.0):
			c.queue_free()
		else:
			keep.append(c)
	cops = keep
	var keep_cars: Array = []
	for car: Vehicle in cars:
		if is_instance_valid(car) and (wanted > 0 or car.global_position.distance_to(pl.global_position) < 90.0) and car.mode != Vehicle.PLAYER:
			keep_cars.append(car)
		elif is_instance_valid(car) and car.mode != Vehicle.PLAYER:
			car.queue_free()
	cars = keep_cars


func _dispatch() -> void:
	## A equipe em trânsito desembarca no último ponto confirmado. A
	## viatura local continua disponível no modo sem mapa regional.
	var central := _central()
	if central:
		central.pursuit(last_pos)
		return
	var net: RoadNet = game.city.net
	var spot := Vector3.ZERO
	var yaw := 0.0
	for k in 10:
		var a: float = game.rng.randf() * TAU
		var q: Vector3 = last_pos + Vector3(cos(a), 0, sin(a)) * game.rng.randf_range(32, 48)
		var r := net.nearest_lane(q, 25.0)
		if int(r[0]) >= 0:
			var e: RoadNet.Edge = net.edges[r[0]]
			spot = e.point_at(float(r[1]))
			var tg := e.tangent_at(float(r[1]))
			yaw = atan2(tg.x, tg.z)
			break
	if spot == Vector3.ZERO:
		return
	var car := Vehicle.new()
	car.setup(DB.vehicles["viatura"], Color.WHITE)
	game.world.add_child(car)
	car.global_position = spot
	car.rotation.y = yaw
	car.siren_on = true
	car.locked = false
	car.set_lights(true)
	cars.append(car)
	var side := car.global_transform.basis.x
	for s: float in [-1.0, 1.0]:
		var c := Cop.new()
		game.world.add_child(c)
		c.setup(game, self, game.rng.randi())
		c.global_position = spot + side * s * 1.6
		cops.append(c)
	game.hud.toast("Polícia chegando!", "crime")
