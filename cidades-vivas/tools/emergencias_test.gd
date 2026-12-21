extends Node
## Em uma quadra controlada, verifica central, depoimentos, triagem e rescaldo.
## godot --headless --path . -- --tool=emergencias_test

class Station:
	extends Node
	var world := Node3D.new()
	var player := Player.new()
	var crime := CrimeSystem.new()
	var sim := SimWorld.new()
	var life := LifeSystem.new()
	var region_traffic := RegionTraffic.new()
	var hud: Node
	var region: RegionSim
	var consequences: Node

	func toast(_text: String, _kind: String) -> void:
		pass


var errors := 0
var checks := 0
var g := Station.new()
var central := Responders.new()


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("Falha em ", message)


func _person(where: Vector3, health: float) -> Person:
	var p := Person.new()
	p.id = g.sim.people.size()
	p.age = 33
	p.health = health
	p.pos = where
	p.state = Person.ACT
	p.goal = {"act": "caido_chao" if health < 50 else "reacao"}
	g.sim.people.append(p)
	return p


func _run() -> void:
	add_child(g)
	g.process_mode = Node.PROCESS_MODE_DISABLED
	g.hud = g
	g.add_child(g.world)
	g.world.add_child(g.player)
	g.world.add_child(g.crime)
	g.add_child(g.life)
	g.add_child(g.sim)
	g.add_child(g.region_traffic)
	g.life.game = g
	g.region_traffic.responders = central
	g.region_traffic.cfg = DB._read("traffic/fluxo.json", {})
	g.region_traffic.add_child(central)
	central.setup(g, g.region_traffic)
	g.crime.setup(g)
	central._process(0.0)
	var origin := Vector3(2.0, 0.0, 2.0)
	g.player.global_position = origin
	g.crime.commit("disparo", origin)
	_check(g.crime.wanted == 0 and central.jobs.size() == 1, "barulho sem reconhecimento")
	_check(g.crime.phone_status().is_empty(), "privacidade do chamado alheio")
	var witness := _person(origin + Vector3.LEFT, 100.0)
	g.crime.commit("invasao", origin)
	_check(g.crime.wanted == 1 and not witness.memory.is_empty(), "reconhecimento")
	g.crime.clear()
	var first := g.crime.dial(190)
	_check(first.contains("#001") and g.crime.dial(190).contains("Já registrado"), "protocolo sem duplicata")
	var light := _person(origin + Vector3.RIGHT, 44.0)
	var critical := _person(origin + Vector3.BACK, 17.0)
	_check(g.crime.dial(192).contains("#002"), "SAMU")
	var med: Responders.Job = central.jobs.back()
	_check(med.victims.size() == 2 and med.victims[0] == critical, "ordem de gravidade")
	_check(g.crime.dial(193).contains("#003"), "bombeiros")
	_check(central.jobs.size() == 3 and g.crime.phone_status().contains("Bombeiros"), "três equipes")
	_check(g.crime.dial(195).contains("inválido"), "número inválido")
	var save: Dictionary = JSON.parse_string(JSON.stringify(g.crime.snapshot()))
	central.jobs.clear()
	g.crime.restore(save)
	_check(central.jobs.size() == 3 and central._protocol == 4, "retomada da fila")
	_check(g.crime.snapshot().historico.size() == 2, "histórico da investigação")
	central._noise(origin, 9, "disparo", g.player)
	_check(central._unsafe(origin) and not central._unsafe(origin + Vector3.RIGHT * 80), "isolamento do tiroteio")
	central._clock += 10.0
	_check(not central._unsafe(origin), "fim da ameaça")
	med = central.jobs[1]
	var medic := _person(origin + Vector3.LEFT * 10, 100.0)
	med.crew = [medic]
	central._triage(med)
	_check(med.treated.is_empty(), "sem atendimento à distância")
	medic.pos = origin
	medic.state = Person.ACT
	central._triage(med)
	_check(critical.state == Person.AWAY and critical.away_until > Clock.minutes, "internação")
	central._triage(med)
	_check(light.health >= 70 and central.stats.atendidos == 2, "curativo")
	central._triage(med)
	_check(central.stats.atendidos == 2, "paciente já atendido")
	g.player.health = 32.0
	central._triage(med)
	_check(g.player.health >= 80.0 and med.treated.has(-1), "socorro ao próprio jogador")
	var fire := FireArea.ignite(g.world, origin, 2.5, null)
	var rescue: Responders.Job = central.jobs[2]
	_check(rescue.calls >= 2 and central.jobs.size() == 3, "aviso de morador")
	rescue.crew = [_person(origin + Vector3.RIGHT * 6, 100.0)]
	central._extinguish(rescue)
	_check(rescue.water and rescue.water.mesh.get_surface_count() == 2 and fire.life < 6.0, "jato e redução das chamas")
	for tick in 14:
		central._extinguish(rescue)
	_check(central.stats.apagados == 1 and fire.life <= 0 and rescue.water == null, "rescaldo")
	var police: Responders.Job = central.jobs.front()
	police.state = Responders.DRIVE
	_check(central.approaching(origin) and not central.approaching(origin + Vector3.RIGHT * 95), "patrulha em deslocamento")
	var patrol := _person(origin + Vector3.BACK * 5.0, 94.0)
	patrol.job = "policial"
	police.crew = [patrol]
	central._patrol(police)
	var cop := police.officer
	_check(cop and patrol.state == Person.AWAY and patrol.has_meta("em_patrulha") and cop in g.crime.cops, "um único policial em perseguição")
	_check(cop.global_position == patrol.pos and cop.health == patrol.health, "posição e saúde do policial")
	var wall := StaticBody3D.new()
	wall.process_mode = Node.PROCESS_MODE_ALWAYS
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5, 3, 0.4)
	collider.shape = box
	wall.add_child(collider)
	g.world.add_child(wall)
	wall.global_position = origin + Vector3(0, 1.5, 2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not cop.can_see(origin), "parede bloqueia a visão da polícia")
	_check(cop.can_see(origin + Vector3.BACK * 3.4), "linha de visão livre")
	_check(not central._contact(origin + Vector3.BACK * 2.5, origin + Vector3.BACK * 1.5, 2.5), "socorro bloqueado pela parede")
	cop.health = 72
	central._rejoin(police)
	_check(patrol.health == 72 and patrol.state == Person.ACT and g.crime.cops.is_empty() and not patrol.has_meta("em_patrulha"), "policial de volta à equipe")
	save = JSON.parse_string(JSON.stringify(g.crime.snapshot()))
	central.jobs.clear()
	central._patients.clear()
	critical.state = Person.IDLE
	g.crime.restore(save)
	_check(critical.state == Person.AWAY and central._patients.has(critical.id), "internação após recarregar")
	Clock.minutes = central._patients[critical.id] + 1.0
	central._rounds()
	_check(critical.state == Person.IDLE and critical.health > 80 and central._patients.is_empty(), "alta hospitalar")
	print("Emergências · %d verificações, %d falhas" % [checks, errors])
	get_tree().quit(0 if errors == 0 else 1)
