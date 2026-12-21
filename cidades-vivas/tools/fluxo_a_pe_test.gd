extends Node
## Godot --headless --path . -- --tool=fluxo_a_pe_test
## Mede a mesma vizinhança em horários diferentes e acompanha um corpo na divisa.

var npcs := NpcManager.new()
var region := RegionSim.new()
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		print("FALHA ", why)


func _run() -> void:
	var cv := CostaVerde.new()
	if not cv.data.load_all():
		get_tree().quit(1)
		return
	region.setup_region(self, cv, cv)
	var center := Vector3(380.5, 0.0, -540.0)
	Clock.minutes = 420.0
	region.prime(center)
	var population := region.people.size()
	var day := 0
	var night := 0
	for hour: float in [7.0, 9.5, 12.5, 16.5, 18.0, 20.0, 3.0]:
		Clock.minutes = hour * 60.0
		var walkers := 0
		var on_street := 0
		var fronts := 0
		for p: Person in region.people:
			region._settle_now(p)
			if p.state == Person.AWAY or region._passing(p):
				continue
			on_street += 1
			if p.state == Person.WALK:
				walkers += 1
				_check(p.path_i < p.path.size() and p.pos.is_finite(), "rota sem destino")
			elif p.goal.get("place", {}).has("fachada"):
				fronts += 1
		if hour == 3.0:
			night = walkers
		else:
			day += walkers
		print(Clock.hhmm(), " moradores=", population, " em área externa=", on_street, " a caminho=", walkers, " em fachadas=", fronts)
	_check(day > 20 and day > night * 6, "faltam deslocamentos reais ao abrir o bairro")
	Clock.minutes = 450.0
	_cross_cell(center)
	_check(region.people.size() == population, "mudou a população ao voltar para a célula")
	region.free()
	npcs.free()
	cv.free()
	print("FLUXO A PÉ ", "ok" if failures == 0 else "%d falhas" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _cross_cell(center: Vector3) -> void:
	var cell := CostaVerde.cell_of(center)
	var boundary := Vector3((cell.x + 1) * WorldData.CELL, 0, center.z)
	for p: Person in region.people:
		if region._home_cell(p).x != cell.x - 1:
			continue
		# A casa é real. Encenamos a passagem pela divisa, a dois metros da câmera.
		p.pos = boundary - Vector3.RIGHT
		p.state = Person.WALK
		p.path = PackedVector3Array([p.pos, boundary + Vector3.RIGHT * 15.0])
		p.path_i = 1
		p.on_screen = true
		region._near.append(p)
		var body := NpcBody.new()
		body.person = p
		npcs.bodies[p.id] = body
		region.prime(boundary + Vector3.RIGHT, 0.0)
		_check(region.people.has(p) and region._near.has(p) and npcs.bodies.get(p.id) == body, "sumiu ao trocar de célula")
		region.prime(center)
		_check(region.people.count(p) == 1 and region.by_id.get(p.id) == p, "pessoa duplicada ou trocada")
		_check(p.path_i == 1 and p.pos == boundary - Vector3.RIGHT, "perdeu a posição ao reativar a casa")
		npcs.bodies.erase(p.id)
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			body.free()
		return
	_check(false, "faltou morador para a travessia")
