extends Node3D
const College := preload("res://scripts/play/college.gd")
## --tool=faculdade_test verifica os cursos em plantas reais dos campi.

var costa := CostaVerde.new()
var interiors := InteriorStreamer.new()
var player := Player.new()
var city := {"index": WorldIndex.new()}
var hud: Node
var waypoint := Vector3.INF
var checks := 0
var failures := 0
var college := College.new()
var locations := {}


func toast(message: String, _tag: String) -> void:
	print(message)


func set_waypoint(v: Vector3) -> void:
	waypoint = v


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha · ", message)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	hud = self
	Clock.paused = true
	Clock.minutes = 420
	player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	player.game = self
	if costa.data.load_all():
		interiors.costa = costa
		interiors.civic = CivicPlan.of(costa.data, InteriorStreamer.REGIONS)
		add_child(college)
		college.setup(self)
		_buildings()
	else:
		_check(false, "mapa ausente")
	player.free()
	interiors.free()
	costa.free()
	print("Faculdade · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _buildings() -> void:
	var cities := {}
	var tested := false
	var free := false
	Clock.advance(60)
	_check(college.options().size() == 3 and college.campus >= 0, "seleção automática do campus")
	for id: int in college.campuses:
		var site: Dictionary = college.campuses[id]
		cities[site.cidade] = true
		college.campus = id
		college.perform("gps")
		_check(waypoint == site.porta, "GPS de %s" % id)
		free = free or college._fee() == 0
		var bd := costa.data.building(id)
		var plan := InteriorGen.generate(interiors.spec_for(bd))
		var rooms := {}
		for c: Dictionary in plan.comodos.values():
			rooms[c.tipo] = true
		for name_ in college.cfg.ambientes:
			_check(rooms.has(name_), "%s em %s" % [name_, id])
		if not tested and college._fee() > 0:
			_enter(plan, site.porta)
			tested = true
	_check(tested and free, "alternativas públicas e particulares")
	_check(cities.size() == 5, "campi nas cinco cidades")
	print("Campi acessíveis · ", college.campuses.size(), " em ", cities.keys())


func _enter(plan: Dictionary, door: Vector3) -> void:
	var b := BuildingBuilder.build(plan, {"rot": 90, "pos": [door.x, door.y, door.z]}, 0, city.index)
	add_child(b)
	city.index.buildings = [b]
	for room: Dictionary in b.rooms.values():
		if not locations.has(room.tipo):
			locations[room.tipo] = room.center
	player.global_position = door + Vector3(100, 0, 0)
	college._take("matricular")
	_check(college.record.is_empty() and college.prompt() == "", "sem matrícula à distância")
	player.global_position = locations.recepcao
	if college.prompt().is_empty():
		_check(false, "recepção %s · %s %s %s" % [b.tags, b.hours, b.days, college._where()])
		b.free()
		return
	college.interact()
	_check(get_tree().paused and college._local_menu != null, "menu de matrícula")
	college._close()
	Game.money = 0
	college._take("matricular")
	_check(college.record.is_empty() and Game.money == 0, "matrícula particular exige saldo")
	for id in ["medico", "policial", "bombeiro", "jornalista"]:
		if college.course != id:
			college.perform("curso")
		_check(college.course == id, "troca de curso")
		_course(id)
	_check(college.diplomas.size() == 4, "histórico completo")
	b.free()


func _next_day() -> void:
	Clock.advance(1440 - Clock.minute_of_day() + 480)
	while Clock.is_weekend():
		Clock.advance(1440)


func _go(key: String, expected: String) -> bool:
	player.global_position = locations[key]
	var action := college._action(college._where())
	_check(action == expected, "%s · esperado %s, obtido %s" % [key, expected, action])
	return action == expected


func _course(id: String) -> void:
	Game.money = 500
	_go("recepcao", "matricular")
	college._take("matricular")
	college._take("matricular")
	_check(college.enrolled(id) and Game.money == 500 - college._fee(), "matrícula sem cobrança dupla")
	_check(college.careers.has(id) and not college.careers[id].get("livre", false), "vaga exige formação")
	if not college.enrolled(id):
		return
	if id == "policial":
		Clock.advance(7 * 1440)
		_check(not college.enrolled(id) and college.record.faltas == 3, "três faltas suspendem matrícula")
		_go("recepcao", "retomar")
		college._take("retomar")
		_check(college.enrolled(id), "retomada")
	elif id == "bombeiro":
		college.perform("trancar")
		college.perform("confirmar")
		Clock.advance(7 * 1440)
		_check(not college.enrolled(id) and college.record.faltas == 0, "trancamento sem chamadas")
		college._take("retomar")
	for i in 3:
		if i > 0:
			_next_day()
		_go("cantina", "grupo")
		college.interact()
		college._choose("grupo")
		_go("cantina", "")
		if id == "policial":
			_go("biblioteca", "repor")
			college._take("repor")
		elif i == 0:
			_go("biblioteca", "estudo")
			college._take("estudo")
		_go("biblioteca", "")
		college._take("aula")
		_check(not college.record.aula, "sem aula na biblioteca")
		if not _go("sala_aula_faculdade", "aula"):
			return
		if id == "medico" and i == 0:
			college._sync_class()
			var group := college._group
			_check(group.pending.size() == 3, "docente e colegas em sala")
			var timeout := Time.get_ticks_msec() + 15000
			while not group.pending.is_empty() and Time.get_ticks_msec() < timeout:
				OS.delay_msec(1)
				group._process(0.01)
			_check(group.seated.size() == 3, "corpos da turma")
			player.global_position = locations.cantina
			college._sync_class()
			_check(not group.visible, "sem turma fora da sala")
			player.global_position = locations.sala_aula_faculdade
		college._take("aula")
		var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(self)))
		_check(saved.has("faculdade"), "registro da faculdade na partida")
		college.restore({})
		SaveGame.apply(self, saved)
		_check(college.record.aula and college.record.presencas == i + 1, "restauração da chamada")
		_check(college.text_for().contains("laboratório"), "agenda")
		if not _go("laboratorio", "prova"):
			return
		var answer := int(college._unit().correta)
		if id == "medico" and i < 2:
			answer = (answer + 1) % 3
		college.interact()
		college._choose("prova", answer)
		_check(not get_tree().paused, "retorno à partida")
		_go("sala_aula_faculdade", "")
	college.perform("boletim")
	_check(college.text_for().contains("Histórico"), "acesso ao histórico")
	college.perform("voltar")
	if id == "medico":
		_go("recepcao", "")
		_next_day()
		_go("biblioteca", "revisar")
		college._take("revisar")
		_go("laboratorio", "recuperar")
		college._take("recuperar", int(college._course().unidades[0].correta))
	_check(college._attendance() == 100.0, "frequência sem faltas pendentes")
	_go("recepcao", "diploma")
	college._take("diploma")
	college.restore(JSON.parse_string(JSON.stringify(college.snapshot())))
	_check(college.graduated(id) and not college.enrolled(id), "diploma de %s" % id)
	_next_day()
