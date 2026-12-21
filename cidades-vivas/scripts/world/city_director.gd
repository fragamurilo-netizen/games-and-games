extends Node3D
## Acontecimentos do quarteirão. O catálogo só observa os corpos já presentes
## e as áreas carregadas, sem forçar moradores a largarem a própria rotina.

var game: Node
var market := preload("res://scripts/world/street_vendor.gd").new()
var plaza := preload("res://scripts/world/plaza_life.gd").new()
var _tick := 0.0
var _clock := -1.0
var _wind := Vector2.ZERO
var _strike := 0
var _recent := -INF


func setup(g: Node) -> void:
	game = g
	var config: Dictionary = DB._read("events/rua.json", {})
	market.setup(g, config.comercio)
	add_child(plaza)
	plaza.setup(config.praca)
	Bus.noise.connect(_noise)


func _noise(pos: Vector3, radius: float, kind: String, _source: Node) -> void:
	if kind in ["batida", "disparo", "freada", "buzina", "latido", "explosao"]:
		plaza.flush(pos, minf(radius, 60.0))
	if kind in ["batida", "disparo", "explosao"] and game.player.global_position.distance_to(pos) <= radius:
		_recent = Clock.minutes


func _process(delta: float) -> void:
	if not game.built:
		return
	if game.camera.indoor:
		plaza.leave()
		_tick = 0.0
		return
	var at: Vector3 = game.player.global_position
	_tick -= delta
	if _tick <= 0.0 or at.distance_squared_to(plaza.global_position) > 9000.0 and plaza.visible:
		_tick = 0.33
		var wx := Weather.current
		var rain := wx.rain if wx else 0.0
		_wind = wx.wind_dir * wx.gust_wind if wx else Vector2.ZERO
		# Uma ocorrência próxima esvazia o comércio pelo menos até a rua acalmar.
		if Clock.minutes < _clock:
			_recent = -INF
			market._last = -INF
		_clock = Clock.minutes
		market.update(1.0 if _clock - _recent < 12.0 else rain)
		var a := _nearest(at)
		if a.is_empty():
			plaza.leave()
		else:
			plaza.settle(game.costa, a)
			plaza.refresh(Clock.hour_f(), rain, _wind.length(), wx.wet if wx else 0.0)
			if plaza.roosting():
				var radius := float(plaza.cfg.bando.susto)
				plaza.flush(at, radius + minf(3.0, game.player.velocity.length() * 0.4))
				for nb: NpcBody in game.npcs.bodies.values():
					if is_instance_valid(nb) and nb.visible and nb.person and nb.person.running and nb.person.bid < 0:
						plaza.flush(nb.global_position, radius + 0.9)
				if Atmosphere.current and Atmosphere.current.strikes > _strike:
					plaza.flush(plaza.flock_center, 1.0)
		if Atmosphere.current:
			_strike = Atmosphere.current.strikes
	plaza.step(delta, at, _wind)


func _nearest(at: Vector3) -> Dictionary:
	if not game.costa:
		return {}
	var cv: CostaVerde = game.costa
	var reach := float(plaza.cfg.raio)
	var best := reach * reach
	var selected := {}
	var lower := CostaVerde.cell_of(at - Vector3(reach, 0.0, reach))
	var upper := CostaVerde.cell_of(at + Vector3(reach, 0.0, reach))
	for z in range(lower.y, upper.y + 1):
		for x in range(lower.x, upper.x + 1):
			for a: Dictionary in cv.data.areas_in_cell(x, z):
				if a.tipo != "praca":
					continue
				var p := Vector3(a.x, 0.0, a.z)
				var distance := Vector2(p.x - at.x, p.z - at.z).length_squared()
				if distance < best and cv.cells.has(CostaVerde.cell_of(p)):
					selected = a
					best = distance
	return selected
