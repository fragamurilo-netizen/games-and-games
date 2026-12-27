extends Node
var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _ready() -> void:
	for id: String in ["agencia", "advocacia", "atendimento"]:
		_test(id)
	print("CLIMATE ", checks, " verificações. Falhas ", failures)
	get_tree().quit(1 if failures > 0 else 0)


func _test(id: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(id, "m", 353)
	var builder := OfficeBuilder.new()
	add_child(builder)
	builder.build(sim.layout, {})
	var objects := builder.objects
	var climate := sim.climate
	var unit: Dictionary = objects.air_units[0]
	var room: String = unit.room
	var start: Vector3 = sim.boss.pos
	print(id," | aparelhos ", objects.air_units.size())
	for ac in objects.air_units:
		sim.boss.pos = start
		check(objects.use(sim, ac.index).is_empty(), "Acesso " + ac.room)
		check(sim.boss.task.slot.room == ac.room, "Mesmo lado da parede")
		sim._boss_release_service()
		check(climate.is_on(ac.room), "Cancelar antes da chegada")
	check(objects.use(sim, unit.index).is_empty(), "Caminho do ar")
	sim._boss_update(30.0)
	objects.advance(sim, 1.0)
	check(not climate.is_on(room) and sim.boss.pose == "remote", "Desligar ao chegar")
	check(not unit.lamp.visible and unit.flap.transform.is_equal_approx(unit.rest), "Aleta e LED")
	check(climate.temperature(room) == 23.0, "Aquecimento gradual")
	sim.abs_min += 2.0
	sim._boss_update(0.5)
	check(sim.boss.task.is_empty(), "Liberar controle")
	var person: Employee = sim.staff[0]
	person.pos = sim.boss.pos
	person.status = "presente"
	person.phase = "fazendo"
	person.moving = false
	person.act = {"id":"trabalhar"}
	var stress := person.v("estresse")
	sim.hour = 13.0
	for i in 45:
		sim.abs_min += 0.5
		climate.tick(sim, 0.5)
	check(climate.temperature(room) > 30.0, "Aqueceu")
	check(climate.sweat(person.id) > 0.8 and climate.sweat("boss") > 0.8, "Suor")
	check(person.v("estresse") > stress and person.fala in climate.data.hot, "Reação individual")
	check(climate.drink_bonus(person.id, sim.abs_min) > 1.0, "Prioriza água")
	var hot := sim.ai.dialogue.talk(person,"Você tá com calor?")
	check(hot.intencao == "dialogo_climate_hot" and not hot.fala.contains("{"),"A conversa reconhece a sala quente")
	person.act = {"id":"agua"}
	climate.tick(sim, 0.5)
	check(climate.drink_bonus(person.id, sim.abs_min) == 0.0, "Água sem ciclos em sequência")
	person.act = {"id":"trabalhar"}
	person.fala = ""
	for other: String in sim.layout.rooms:
		if other != room:
			check(climate.is_on(other) and climate.temperature(other) == 23.0, "Sala independente")
	check(not climate.remote(sim).is_empty() and climate.is_on(room), "Religar pelo controle local")
	objects.advance(sim, 1.0)
	check(unit.lamp.visible and not unit.flap.transform.is_equal_approx(unit.rest), "Abrir aleta")
	var cooling := sim.ai.dialogue.talk(person,"E agora?")
	check(cooling.intencao == "dialogo_climate_cooling","Resposta durante a refrigeração")
	for i in 44:
		sim.abs_min += 0.5
		climate.tick(sim, 0.5)
	check(climate.sweat(person.id) == 0.0 and climate.sweat("boss") == 0.0, "O suor seca")
	check(climate.temperature(room) == 23.0, "Temperatura estabilizada")
	var relief := sim.ai.dialogue.talk(person,"Melhorou?")
	check(relief.intencao == "dialogo_climate_recovered","Retoma o assunto depois que esfriou")
	print("Clima ",hot.fala," / ",cooling.fala," / ",relief.fala)
	sim.boss.offsite = true
	check(climate.remote(sim).is_empty() and climate.is_on(room), "Sem controle na rua")
	builder.free()
