class_name CrimeSystem
extends Node3D
## Crimes e polícia. Cada crime (data/crimes.json) tem estrelas e raio: se alguém viu (morador por
## perto ou policial), o jogador fica procurado. A polícia chega de viatura com sirene, os
## policiais descem e correm atrás pelos caminhos da cidade: com 1 estrela tentam prender, com 2
## ou mais atiram. Some da vista deles por um tempo e as estrelas caem.

signal wanted_changed(level: int)

var game: Node
var wanted := 0
var cops: Array = []              # Cop
var cars: Array = []              # Vehicle (viaturas da perseguição)
var seen_t := 0.0                 # segundos desde que um policial viu o jogador
var searching := false
var last_pos := Vector3.ZERO
var _spawn_t := 0.0


func setup(g: Node) -> void:
	game = g


func commit(kind: String, pos: Vector3, victim := -1) -> void:
	var cd: Dictionary = DB.crimes.get(kind, {})
	if cd.is_empty():
		return
	var r := float(cd.get("raio", 12))
	var witnesses := 0
	var around: Array = game.sim.near(pos, r)
	if game.get("region") != null and game.region:
		around.append_array(game.region.near(pos, r))
	for p: Person in around:
		if p.alive() and p.id != victim and p.state != Person.AWAY:
			witnesses += 1
			p.remember(Clock.minutes, "Viu: " + String(cd.get("nome", kind)))
	var cop_saw := cop_near(pos, r * 1.6) != null
	if witnesses == 0 and not cop_saw and not kind in ["disparo", "homicidio", "ataque_policial"]:
		game.hud.toast("%s · ninguém viu" % cd.get("nome", kind), "crime")
		return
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
		for c: Cop in cops:
			c.calm = true
		for car: Vehicle in cars:
			if is_instance_valid(car):
				car.siren_on = false


func clear() -> void:
	_set_wanted(0)
	for c: Cop in cops:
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


func _process(delta: float) -> void:
	var pl: Player = game.player
	if wanted > 0:
		var seen := cop_near(pl.global_position, 32.0) != null
		if seen:
			seen_t = 0.0
			searching = false
			last_pos = pl.global_position
		else:
			seen_t += delta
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
	## Viatura para numa rua a uns 40 m do jogador, liga a sirene e dois policiais descem.
	var pl: Player = game.player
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
