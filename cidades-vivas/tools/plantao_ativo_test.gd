extends Node
## --tool=plantao_ativo_test. Exercita o extintor, a triagem local e as
## interrupções com o mesmo jogador, atores e central da partida.


class Scene:
	extends Node
	var world := Node3D.new()
	var player := Player.new()
	var crime := CrimeSystem.new()
	var sim := SimWorld.new()
	var life := LifeSystem.new()
	var npcs := NpcManager.new()
	var region_traffic := RegionTraffic.new()
	var region: RegionSim
	var hud: Node
	var careers := preload("res://scripts/play/careers.gd").new()
	var phone: Phone
	var notice := ""

	func toast(value: String, _kind: String) -> void:
		notice = value


var g := Scene.new()
var duty := g.careers.duty
var central := Responders.new()
var checks := 0
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha · ", title)


func _patient(pos: Vector3, hp: float) -> NpcBody:
	var p := Person.new()
	p.id = g.sim.people.size()
	p.pos = pos
	p.health = hp
	p.first = "Vítima"
	p.state = Person.ACT
	p.goal = {"act": "ferido_grave" if hp < 35.0 else "caido_chao"}
	g.sim.people.append(p)
	var nb := NpcBody.new()
	g.npcs.add_child(nb)
	nb.person = p
	nb.sim = g.sim
	nb.global_position = pos
	g.npcs.bodies[p.id] = nb
	return nb


func _begin() -> bool:
	return duty.interact(g, g.careers.shift)


func _press() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	g.player._unhandled_input(event)


func _advance(frames: int) -> void:
	for i in frames:
		if duty.active():
			duty._action._physics_process(1.0 / 60.0)


func _run() -> void:
	var controls: Node = load("res://scripts/game_root.gd").new()
	controls._inputs()
	controls.free()
	g.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(g)
	g.hud = g
	g.add_child(g.world)
	g.add_child(g.careers)
	g.careers.setup(g)
	g.world.add_child(g.player)
	g.player.setup(g, DB.characters.protagonista.aparencia)
	g.world.add_child(g.npcs)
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
	var wall := StaticBody3D.new()
	wall.process_mode = Node.PROCESS_MODE_ALWAYS
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.0, 3.0, 0.2)
	collider.shape = box
	wall.add_child(collider)
	g.world.add_child(wall)
	wall.global_position = Vector3(0.0, 1.5, 0.8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fire := FireArea.ignite(g.world, Vector3.BACK * 4.0, 2.5, null)
	var fire_job := central.call_for("bombeiros", fire.global_position)
	var shift := {"id":"bombeiro", "etapa":-1, "limite":Clock.minutes + 60,
		"rua":{}, "base":{"porta":[900, 0, 900]}}
	g.careers.shift = shift
	g.player.global_position = Vector3.BACK * 1.2
	_check(not _begin(), "Reserva sem turno iniciado")
	shift.etapa = 0
	shift.id = "policial"
	_check(not _begin(), "Plantão de outro serviço")
	shift.id = "bombeiro"
	g.player.global_position = Vector3.ZERO
	_check(not _begin(), "Parede bloqueia extintor")
	g.player.global_position = Vector3.BACK * 12.0
	_check(not _begin(), "Fora do alcance do extintor")
	g.player.global_position = Vector3.BACK * 1.2
	g.player.mode = Player.DRIVE
	_check(not _begin(), "Dentro do carro")
	g.player.mode = Player.FOOT
	g.player.weapon = "pe_de_cabra"
	_check(not _begin(), "Mãos ocupadas")
	g.player.weapon = "punhos"
	_check("extintor" in g.player._find_interaction()[0], "Oferta de extintor no mundo")
	_press()
	_check(duty.active(), "Extintor com E")
	var life := fire.life
	_advance(6)
	_check(duty.active() and duty.pose() == "trabalhar" and fire.life < life and fire.life > 0.0, "Fogo diminui gradualmente")
	_check(duty.active() and duty._action.spray.emitting and not "extintor" in g.player.weapons, "Jato sem adicionar uma arma")
	_press()
	_check(not duty.active(), "Cancelar com E")
	_check(_begin(), "Retomar")
	g.player.global_position = Vector3.ZERO
	_advance(5)
	_check(not duty.active() and fire.life > 0.0, "Parede interrompe jato")
	g.player.global_position = Vector3.BACK * 1.2
	_begin()
	_advance(240)
	_check(fire.life <= 0.0 and fire_job.extinguished == 1 and central.stats.apagados == 1, "Registro de rescaldo")
	_check(not _begin() and shift.get("socorros") == 1 and shift.etapa == 0, "Contabilizar uma vez sem pular tarefa")
	g.player.global_position = Vector3.ZERO
	shift.id = "medico"
	var minor := _patient(Vector3.BACK * 1.5, 45.0)
	_check(not _begin(), "Parede bloqueia socorro")
	var critical := _patient(Vector3.FORWARD * 1.2, 9.0)
	critical.hidden_by_cut = true
	_check(not _begin(), "Paciente oculto")
	critical.hidden_by_cut = false
	critical.person.state = Person.DEAD
	_check(not _begin(), "Óbito")
	critical.person.state = Person.ACT
	critical.person.age = 14
	_check(not _begin(), "Restrições de idade")
	critical.person.age = 36
	minor.person.pos = Vector3.LEFT
	minor.global_position = minor.person.pos
	var wounds := Wounds.of(critical)
	wounds.bleed = 0.5
	wounds.shock = 0.8
	_press()
	_check(duty.active() and duty.pose() == "agachado" and duty._action.target == critical, "Gravidade vence distância")
	_advance(15)
	_check("Cancelar" in duty.prompt(g, shift), "Progresso da ação")
	g.careers.shift = shift.duplicate()
	_advance(180)
	_check(not duty.active() and critical.person.health == 9.0 and wounds.bleed > 0, "Troca de turno cancela sem curar")
	g.careers.shift = shift
	_begin()
	_advance(70)
	g.player.global_position = Vector3.RIGHT * 6
	_advance(180)
	_check(not duty.active() and critical.person.health == 9.0, "Afastamento interrompe")
	g.player.global_position = Vector3.ZERO
	_begin()
	_advance(150)
	_check(wounds.bleed == 0.0 and wounds.shock < 0.5 and critical.person.health == 20, "Estabilização")
	_check(central.jobs.size() == 2 and critical.person in central.jobs.back().victims, "Acionar ambulância")
	_check(not critical.person.memory.is_empty() and critical.person.state != Person.AWAY, "Lembrança e espera presencial")
	_check(_begin() and duty._action.target == minor, "Paciente seguinte")
	_advance(150)
	_check(minor.person.health == 70.0 and central.jobs.back().treated.has(minor.person.id), "Curativo sem duplicação")
	_check(not _begin() and shift.get("socorros") == 3, "Atendidos não reaparecem")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(g.careers.snapshot()))
	_check(int(saved.escala.socorros) == 3 and int(saved.escala.etapa) == 0, "Registro no salvamento")
	critical.person.health = 11.0
	_check(_begin(), "Nova lesão permite novo atendimento")
	shift.limite = Clock.minutes - 1.0
	_advance(150)
	_check(not duty.active() and critical.person.health == 11.0 and not _begin(), "Expiração interrompe")
	print("Plantão ativo · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
