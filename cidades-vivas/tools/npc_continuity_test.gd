extends Node3D
## godot --headless --path . -- --tool=npc_continuity_test

var _fails := 0
var npcs: NpcManager


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALHA: ", msg)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var rig := CameraRig.new()
	add_child(rig)
	rig.set_process(false)
	rig.pitch_deg = -16.0
	rig.yaw_deg = 0.0
	rig.zoom = 70.0
	rig._apply(true)
	var sim := SimWorld.new()
	add_child(sim)
	sim.set_process(false)
	var manager := NpcManager.new()
	add_child(manager)
	manager.set_process(false)
	manager.setup(sim, WorldIndex.new())
	var p := Person.new()
	p.looks = DB.characters["protagonista"]["aparencia"].duplicate(true)
	p.pos = Vector3(0, 0, -95)
	p.state = Person.WALK
	sim.people.append(p)
	_check(NpcManager.keep_in_view(rig.cam, p.pos, Vector3.ZERO, false), "pedestre no fundo da rua")
	_check(not NpcManager.keep_in_view(rig.cam, Vector3(0, 0, -300), Vector3.ZERO, true), "limite de distância")
	manager._process(0.13)
	_check(p.on_screen and manager._jobs.has(0), "montagem além do raio inicial")
	await _wait_for_mesh(manager)
	var nb := manager.body_of(p)
	_check(nb != null, "malha pronta")
	if nb:
		nb.set_process(false)
		rig.yaw_deg = 90.0
		rig.zoom = 9.0
		rig._apply(true)
		_check(not NpcManager.keep_in_view(rig.cam, p.pos, Vector3.ZERO, true), "fora do zoom")
		manager._process(0.13)
		_check(manager.body_of(p) == nb, "giro breve mantém o mesmo corpo")
		rig.yaw_deg = 0.0
		rig.zoom = 70.0
		rig._apply(true)
		for i in 15:
			manager._process(0.13)
		_check(manager.body_of(p) == nb and p.on_screen, "retorno ao zoom aberto")
		nb._street_target(0.016, true)
		p.pos.x += 0.8
		var step := nb._street_target(0.016, true)
		_check(step.x > 0 and step.x < 0.12, "correção curta sem salto")
		_check(nb._street_target(0.016, false) == p.pos, "entrada sem atraso")
		rig.zoom = 9.0
		rig._apply(true)
		for i in 15:
			manager._process(0.13)
		_check(manager.body_of(p) == null and not p.on_screen, "libera o corpo fora da tela")
	manager.focus = Vector3(0, 0, -4)
	manager._process(0.13)
	manager.focus = Vector3(0, 0, -10)
	manager._process(0.13)
	_check(p.on_screen, "monta adiante ao dirigir")
	p.state = Person.AWAY
	manager._process(0.13)
	_check(not p.on_screen, "viagem intencional prevalece")
	await _wait_for_mesh(manager)
	_check(manager._jobs.is_empty() and not manager.body_of(p), "descarta montagem após a viagem")
	_region_rotation(manager, rig)
	_capacity(sim, manager)
	print("Continuidade de moradores: ", _fails, " falhas")
	get_tree().quit(1 if _fails else 0)


## A montagem roda em outra thread. Em --fixed-fps centenas de quadros
## simulados podem passar em poucos milissegundos de tempo real.
func _wait_for_mesh(manager: NpcManager) -> void:
	var deadline := Time.get_ticks_msec() + 4000
	while not manager._jobs.is_empty() and Time.get_ticks_msec() < deadline:
		OS.delay_msec(1)
		await get_tree().process_frame
		manager._finish_jobs()


func _capacity(sim: SimWorld, manager: NpcManager) -> void:
	for i in NpcManager.MAX_BODIES:
		var p := Person.new()
		p.id = sim.people.size()
		p.pos = manager.focus
		if i == NpcManager.MAX_BODIES - 1:
			p.pos.x += 57.0
		sim.people.append(p)
		var nb := NpcBody.new()
		manager.add_child(nb)
		nb.set_process(false)
		nb.person = p
		manager.bodies[p.id] = nb
	var incoming := Person.new()
	incoming.id = sim.people.size()
	incoming.looks = sim.people[0].looks
	incoming.pos = manager.focus
	sim.people.append(incoming)
	manager._process(0.13)
	_check(manager._jobs.has(incoming.id), "reserva espaço para quem acaba de entrar")
	_check(manager.bodies.has(1) and not manager.bodies.has(NpcManager.MAX_BODIES), "só libera pessoa fora da câmera")



func _region_rotation(manager: NpcManager, rig: CameraRig) -> void:
	npcs = manager
	var reg := RegionSim.new()
	reg.game = self
	reg._opening = false
	reg._street_elapsed = 0.15
	add_child(reg)
	reg.set_process(false)
	var p := Person.new()
	p.id = RegionSim.ID0
	p.pos = Vector3(0, 0, -95)
	p.state = Person.WALK
	reg.people.append(p)
	reg.by_id[p.id] = p
	var nb := NpcBody.new()
	nb.person = p
	reg.add_child(nb)
	nb.set_process(false)
	manager.bodies[p.id] = nb
	rig.zoom = 70.0
	rig._apply(true)
	reg._bodies()
	rig.yaw_deg = 90.0
	rig._apply(true)
	for i in 5:
		reg._bodies()
	_check(manager.body_of(p) == nb and p.on_screen, "giro regional mantém o morador")
	rig.yaw_deg = 0.0
	rig._apply(true)
	reg._bodies()
	_check(nb.outside_time == 0.0, "tempo regional reiniciado ao voltar")
	rig.zoom = 9.0
	rig._apply(true)
	for i in 10:
		reg._bodies()
	_check(not p.on_screen and not manager.bodies.has(p.id), "liberação regional fora da tela")
	reg.free()
