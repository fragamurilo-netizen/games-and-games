extends Node
## godot --headless --path . -- --tool=plantao_test
## Mesmo bairro sob garoa, chuva e temporal, com a escala de trabalho real.

class Block extends WorldData:
	func building(id: int) -> Dictionary:
		return {"id": id, "x": 0.0, "z": 0.0, "w": 8.0, "d": 9.0, "rot": 0.0}

	func height(_x: float, _z: float) -> float:
		return 0.0


class District extends RegionSim:
	func shop_front(_origin: Vector3) -> int:
		return 7


class Neighborhood extends Node:
	var camera: Node
	var npcs := NpcManager.new()


var checks := 0
var failures := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA: ", msg)


func _ready() -> void:
	_run.call_deferred()


func _arrival(sim: District) -> void:
	# O morador da praça aparece no fim da fila regional. Só há tempo para
	# uma atualização neste quadro, por isso a rua deve ter precedência.
	var game := Neighborhood.new()
	sim.game = game
	sim.cfg = {"max_corpos": 0, "orcamento_agenda_ms": 0.0}
	sim._center = CostaVerde.cell_of(Vector3.ZERO)
	sim._opening = false
	sim._last_min = Clock.minutes
	sim._jump_frame = Engine.get_process_frames()
	sim._body_t = 0.15
	for distance in [900, 4]:
		var p := Person.new()
		p.id = distance
		p.state = Person.ACT
		p.goal = {"act": "lugar"}
		p.sim_f = sim._jump_frame - 1
		p.pos = Vector3.RIGHT * distance
		p.set_meta("porta", p.pos)
		p.set_meta("plano", [Clock.day(), [[0.0, {"pos": p.pos, "nome": "casa", "dentro": true}]]])
		sim.people.append(p)
	sim._bodies()
	_check(sim._priority.size() == 1 and sim._priority[0].id == 4, "a fila do bairro não priorizou a praça")
	sim._process(0.016)
	_check(sim.people[1].state == Person.AWAY and sim.people[0].state == Person.ACT, "tratou a agenda distante antes da praça")
	game.npcs.free()
	game.free()


func _run() -> void:
	var sim := District.new()
	sim.data = Block.new()
	sim.routine = Routine.new()
	sim.routine.setup(sim)
	sim.place_life = PlaceLife.new()
	sim.place_life.setup(sim, sim.routine.cfg)
	var previous := Weather.current
	Weather.current = Weather.new()
	var time := Clock.minutes
	Clock.minutes = 2 * RegionSim.DAY + 195.0
	var shop := sim._door_by_id(7)
	var home := Vector3(0, 0, 150)
	var work := {"pos": shop, "nome": "torre", "dentro": true, "bid": 7}
	var duty := 0
	var shelter := 0
	var seller := {"faz": "vender", "pos": shop + Vector3.RIGHT * 30, "dentro": false}
	for id in 96:
		var p := Person.new()
		p.id = id
		p.job = "segurança"
		p.set_meta("porta", home)
		p.set_meta("trabalho", work)
		p.set_meta("noturno", {"inicio": 19.0 * 60.0, "horas": 12.0 * 60.0, "escala": "12x36"})
		p.set_meta("plano", [Clock.day(), sim.routine._base(p, Clock.day())])
		Weather.current.rain = 0.0
		sim._settle_now(p)
		if p.state == Person.ACT:
			duty += 1
			_check(id % 2 == 1 and p.in_uniform and p.goal.place.plantao, "ronda na folga ou sem uniforme")
			_check(p.pos.distance_to(shop) < 3.0 and p.pos.distance_to(shop) > 0.9, "bloqueou a porta ou saiu da fachada")
			_check(sim._now_place(p, p.act_until + 0.01)[0].dentro, "não voltou ao fim da ronda")
			Weather.current.rain = 0.6
			sim._settle_now(p)
			_check(p.state == Person.ACT and not sim._weather_changed(p.goal.place), "chuva interrompeu o plantão")
			Weather.current.rain = 1.0
			sim._settle_now(p)
			_check(p.state == Person.AWAY and p.pos == shop, "temporal deixou guarda na rua ou dispensou o serviço")
		var vendor := Person.new()
		vendor.id = id
		vendor.job = sim.routine.cfg.ambulante.empregos[0]
		vendor.set_meta("porta", home)
		Weather.current.rain = 0.6
		var slot := [seller, Clock.minutes + 40.0]
		var place: Dictionary = sim._rain_check(vendor, slot)[0]
		if not place.dentro:
			shelter += 1
			_check(place.abrigo and place.fachada == 7 and place.pos.distance_to(shop) < 4.0, "abrigo longe do comércio")
			_check(sim._rain_check(vendor, slot)[0].pos == place.pos, "abrigo mudou a cada consulta")
			var remote := seller.duplicate()
			remote.pos = home
			_check(sim._rain_check(vendor, [remote, slot[1]])[0].dentro, "atravessou o bairro por um abrigo distante")
			Weather.current.rain = 0.0
			_check(sim._weather_changed(place), "não retomou a atividade ao abrir o tempo")
		Weather.current.rain = 1.0
		_check(sim._rain_check(vendor, slot)[0].dentro, "temporal manteve vendedor na rua")
		Weather.current.rain = 0.22
		_check(sim._rain_check(vendor, slot)[0] == seller, "garoa encerrou o trabalho")
	_check(not seller.has("abrigo") and not work.has("plantao"), "alterou o plano original")
	_check(duty > 0 and duty < 48, "rondas não se alternaram")
	_check(shelter > 0 and shelter < 48, "todo mundo reagiu igual à chuva")
	_arrival(sim)
	print("plantao_test: %d verificações, %d falhas. %d de 48 em ronda, %d de 96 aguardando a chuva." % [checks, failures, duty, shelter])
	Clock.minutes = time
	Weather.current.free()
	Weather.current = previous
	sim.free()
	get_tree().quit(1 if failures else 0)
